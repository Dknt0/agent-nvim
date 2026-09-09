local M = {}

-- State
local term = {
  bufnr = nil,
  job_id = nil,
  winid = nil,
}

-- Defaults
local config = {
  command = "codex",
  window = {
    position = "vertical botright", -- split command
    split_ratio = 0.3,
    enter_insert = true,
  },
  -- Extra command variants, e.g. { name = "AgentResume", args = "resume" }
  command_variants = {
    { name = "AgentResume", args = "resume" },
  },
}

local function is_open()
  return term.bufnr ~= nil and vim.api.nvim_buf_is_valid(term.bufnr)
end

local function win_valid()
  return term.winid ~= nil and vim.api.nvim_win_is_valid(term.winid)
end

local function in_codex_buffer()
  return is_open() and vim.api.nvim_get_current_buf() == term.bufnr
end

local function resolve_cwd()
  -- Use git root when available, else file's dir, else cwd
  local buf = vim.api.nvim_get_current_buf()
  local path = vim.api.nvim_buf_get_name(buf)
  local dir = vim.fs.dirname(path ~= "" and path or vim.fn.getcwd())
  local root = vim.fs.root(dir or ".", ".git")
  return root or vim.fn.getcwd()
end

local function start_insert_if_terminal()
  if config.window.enter_insert and in_codex_buffer() then
    vim.cmd("startinsert")
  end
end

local function open(args)
  args = args or ""
  if is_open() then
    -- Already running: just show the window
    if not win_valid() then
      vim.cmd(config.window.position .. " " .. math.floor(vim.o.columns * config.window.split_ratio) .. "split")
      term.winid = vim.api.nvim_get_current_win()
      vim.api.nvim_win_set_buf(term.winid, term.bufnr)
      -- Pin the width so other splits (nvim-tree etc.) don't resize us
      vim.wo[term.winid].winfixwidth = true
    end
    vim.api.nvim_set_current_win(term.winid)
    start_insert_if_terminal()
    return
  end

  local cwd = resolve_cwd()
  local cmd = config.command .. (args ~= "" and " " .. args or "")
  local shell_cmd = vim.o.shell .. " " .. vim.o.shellcmdflag .. " " .. vim.fn.shellescape(
    "cd " .. vim.fn.shellescape(cwd) .. " && " .. cmd
  )

  vim.cmd(config.window.position .. " " .. math.floor(vim.o.columns * config.window.split_ratio) .. "split")
  term.bufnr = vim.api.nvim_create_buf(false, true)
  term.winid = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_buf(term.winid, term.bufnr)
  vim.wo[term.winid].winfixwidth = true
  vim.api.nvim_buf_set_name(term.bufnr, "agent-nvim://" .. cwd)

  -- buftype is set to "terminal" automatically by termopen
  vim.bo[term.bufnr].filetype = "codex"

  term.job_id = vim.fn.termopen(shell_cmd, {
    cwd = cwd,
    on_exit = function(_, exit_code)
      if term.bufnr and vim.api.nvim_buf_is_valid(term.bufnr) then
        vim.api.nvim_buf_delete(term.bufnr, { force = true })
      end
      if exit_code ~= 0 then
        vim.notify("[agent.nvim] codex exited with code " .. exit_code, vim.log.levels.WARN)
      end
      term.bufnr = nil
      term.job_id = nil
      term.winid = nil
    end,
  })

  local opt = { noremap = true, silent = true, buffer = term.bufnr }
  vim.keymap.set("t", "<C-,>", [[<C-\><C-n>:Agent<CR>]], opt)
  vim.keymap.set("n", "<C-,>", ":Agent<CR>", opt)

  start_insert_if_terminal()
end

function M.toggle(args)
  if win_valid() then
    -- Visible: hide the window, keep the codex process alive. The next
    -- toggle re-shows the same buffer with its content intact.
    vim.api.nvim_win_close(term.winid, false)
    term.winid = nil
  else
    open(args)
  end
end

function M.focus()
  if not win_valid() then
    M.toggle()
    return
  end
  if vim.api.nvim_get_current_win() ~= term.winid then
    vim.api.nvim_set_current_win(term.winid)
  end
  start_insert_if_terminal()
end

--- Send raw text to the codex terminal.
--- If submit is true, press Enter afterwards; otherwise leave the text in the
--- prompt so the user can edit it before sending. The cursor stays in the
--- original buffer. Note: only single-line text is supported (no \n), since
--- a bare CR would submit the prompt.
local function send_text(text, submit)
  if not is_open() or not term.job_id or term.job_id <= 0 then
    vim.notify("[agent.nvim] codex is not running", vim.log.levels.WARN)
    return
  end
  local orig_win = vim.api.nvim_get_current_win()
  local orig_mode = vim.api.nvim_get_mode().mode
  if not win_valid() then
    -- Re-show the window without leaving the current buffer focused
    vim.cmd(config.window.position .. " " .. math.floor(vim.o.columns * config.window.split_ratio) .. "split")
    term.winid = vim.api.nvim_get_current_win()
    vim.api.nvim_win_set_buf(term.winid, term.bufnr)
    vim.wo[term.winid].winfixwidth = true
  end
  vim.api.nvim_chan_send(term.job_id, text)
  if submit then
    vim.api.nvim_chan_send(term.job_id, "\r")
  end
  -- Keep the cursor in the original buffer/window
  if vim.api.nvim_win_is_valid(orig_win) and orig_win ~= term.winid then
    vim.api.nvim_set_current_win(orig_win)
    if orig_mode:match("^[iR]") then
      vim.cmd("startinsert")
    end
  end
end

local function line_ref(start_line, end_line)
  local bufname = vim.api.nvim_buf_get_name(0)
  if bufname == "" then
    return ""
  end
  local path = "@" .. vim.fn.fnamemodify(bufname, ":.")
  if start_line and end_line and start_line ~= end_line then
    return path .. "#L" .. start_line .. " " .. "-L" .. end_line .. " "
  elseif start_line then
    return path .. "#L" .. start_line .. " "
  end
  return path .. " "
end

--- Send visual selection as an @file#Lstart-Lend reference only (no content),
--- without submitting (mirrors claudecode.nvim's ClaudeCodeSend)
function M.send_selection()
  local start_pos = vim.fn.getpos("v")
  local end_pos = vim.fn.getpos(".")
  local start_line = math.min(start_pos[2], end_pos[2])
  local end_line = math.max(start_pos[2], end_pos[2])
  local ref = line_ref(start_line, end_line)
  if ref == "" then
    return
  end
  -- Exit visual/visual-line mode after grabbing the range
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "n", true)
  send_text(ref, false)
end

--- Send an @file header for the whole buffer, without content and without
--- submitting
function M.send_buffer()
  local ref = line_ref(nil, nil)
  if ref == "" then
    return
  end
  send_text(ref, false)
end

--- Mention a file in the codex prompt (like ClaudeCodeAdd): sends @file,
--- does not submit, and keeps the cursor in the current buffer
function M.add_file(path)
  path = path or vim.api.nvim_buf_get_name(0)
  if path == "" then
    return
  end
  send_text("@" .. vim.fn.fnamemodify(path, ":.") .. " ", false)
end

function M.setup(opts)
  config = vim.tbl_deep_extend("force", config, opts or {})

  vim.api.nvim_create_user_command("Agent", function(opts)
    M.toggle(opts.args)
  end, { nargs = "*", desc = "Toggle codex window" })

  vim.api.nvim_create_user_command("AgentFocus", function()
    M.focus()
  end, { desc = "Focus codex window" })

  vim.api.nvim_create_user_command("AgentSend", function()
    M.send_selection()
  end, { range = true, desc = "Send selection to codex" })

  vim.api.nvim_create_user_command("AgentSendBuffer", function()
    M.send_buffer()
  end, { desc = "Send buffer to codex" })

  vim.api.nvim_create_user_command("AgentAdd", function(opts)
    M.add_file(opts.args ~= "" and opts.args or nil)
  end, { nargs = "?", complete = "file", desc = "Add file to codex" })

  for _, variant in ipairs(config.command_variants) do
    vim.api.nvim_create_user_command(variant.name, function()
      open(variant.args)
    end, { desc = "codex " .. variant.args })
  end

  -- Reload external changes made by codex
  vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI", "FocusGained" }, {
    group = vim.api.nvim_create_augroup("agent-nvim-refresh", { clear = true }),
    callback = function(args)
      if not is_open() or args.buf == term.bufnr then
        return
      end
      local buftype = vim.bo[args.buf].buftype
      if buftype ~= "" or not vim.bo[args.buf].modifiable then
        return
      end
      vim.defer_fn(function()
        if args.buf and vim.api.nvim_buf_is_valid(args.buf) then
          vim.api.nvim_buf_call(args.buf, function()
            vim.cmd("checktime")
          end)
        end
      end, 10)
    end,
  })
end

return M
