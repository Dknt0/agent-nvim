local M = {}

-- Per-agent terminal state: terms[agent_name] = { bufnr, job_id, winid }
local terms = {}

-- Defaults
local config = {
  command = "codex",
  default_agent = "codex",
  window = {
    position = "vertical botright", -- split command
    split_ratio = 0.3,
    enter_insert = true,
  },
  -- Extra command variants, e.g. { name = "AgentResume", args = "resume", agent = "codex" }
  command_variants = {
    { name = "AgentResume", args = "resume", agent = "codex" },
  },
  -- Named CLI harnesses managed by agent.nvim
  agents = {
    codex = {
      command = "codex",
      filetype = "codex",
      toggle_cmd = "Agent",
    },
    agy = {
      command = "agy",
      filetype = "agy",
      toggle_cmd = "Agy",
    },
  },
}

local function get_term(name)
  name = name or config.default_agent
  if not terms[name] then
    terms[name] = { bufnr = nil, job_id = nil, winid = nil }
  end
  return terms[name], name
end

local function get_agent_cfg(name)
  name = name or config.default_agent
  local cfg = config.agents[name]
  if cfg then
    return cfg, name
  end
  return { command = name, filetype = name, toggle_cmd = "Agent" }, name
end

local function is_open(name)
  local term = get_term(name)
  return term.bufnr ~= nil and vim.api.nvim_buf_is_valid(term.bufnr)
end

local function win_valid(name)
  local term = get_term(name)
  return term.winid ~= nil and vim.api.nvim_win_is_valid(term.winid)
end

local function in_agent_buffer(name)
  local term = get_term(name)
  return is_open(name) and vim.api.nvim_get_current_buf() == term.bufnr
end

local function resolve_cwd()
  -- Use git root when available, else file's dir, else cwd
  local buf = vim.api.nvim_get_current_buf()
  local path = vim.bo[buf].buftype == "" and vim.api.nvim_buf_get_name(buf) or ""
  local dir = path ~= "" and vim.fs.dirname(path) or vim.fn.getcwd()
  local root = vim.fs.root(dir or ".", ".git")
  return root or vim.fn.getcwd()
end

local function start_insert_if_terminal(name)
  if config.window.enter_insert and in_agent_buffer(name) then
    vim.cmd("startinsert")
  end
end

local function open(args, name)
  args = args or ""
  local term, agent_name = get_term(name)
  local agent_cfg = get_agent_cfg(agent_name)

  if is_open(agent_name) then
    -- Already running: just show the window
    if not win_valid(agent_name) then
      vim.cmd(config.window.position .. " " .. math.floor(vim.o.columns * config.window.split_ratio) .. "split")
      term.winid = vim.api.nvim_get_current_win()
      vim.api.nvim_win_set_buf(term.winid, term.bufnr)
      -- Pin the width so other splits (nvim-tree etc.) don't resize us
      vim.wo[term.winid].winfixwidth = true
    end
    vim.api.nvim_set_current_win(term.winid)
    start_insert_if_terminal(agent_name)
    return false
  end

  local cwd = resolve_cwd()
  local cmd = agent_cfg.command .. (args ~= "" and " " .. args or "")
  local shell_cmd = vim.o.shell .. " " .. vim.o.shellcmdflag .. " " .. vim.fn.shellescape(
    "cd " .. vim.fn.shellescape(cwd) .. " && " .. cmd
  )

  vim.cmd(config.window.position .. " " .. math.floor(vim.o.columns * config.window.split_ratio) .. "split")
  local bufnr = vim.api.nvim_create_buf(false, true)
  term.bufnr = bufnr
  term.winid = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_buf(term.winid, term.bufnr)
  vim.wo[term.winid].winfixwidth = true
  pcall(vim.api.nvim_buf_set_name, term.bufnr, "agent-nvim://" .. agent_name .. "/" .. cwd)

  -- buftype is set to "terminal" automatically by termopen
  vim.bo[term.bufnr].filetype = agent_cfg.filetype or agent_name

  term.job_id = vim.fn.termopen(shell_cmd, {
    cwd = cwd,
    on_exit = function(_, exit_code)
      if vim.api.nvim_buf_is_valid(bufnr) then
        vim.api.nvim_buf_delete(bufnr, { force = true })
      end
      if exit_code ~= 0 then
        vim.notify("[agent.nvim] " .. agent_name .. " exited with code " .. exit_code, vim.log.levels.WARN)
      end
      if term.bufnr == bufnr then
        term.bufnr = nil
        term.job_id = nil
        term.winid = nil
      end
    end,
  })

  local toggle_cmd = agent_cfg.toggle_cmd or "Agent"
  local opt = { noremap = true, silent = true, buffer = term.bufnr }
  vim.keymap.set("t", "<C-,>", [[<C-\><C-n>:]] .. toggle_cmd .. [[<CR>]], opt)
  vim.keymap.set("n", "<C-,>", ":" .. toggle_cmd .. "<CR>", opt)

  start_insert_if_terminal(agent_name)
  return true
end

function M.toggle(args, name)
  local term, agent_name = get_term(name)
  if win_valid(agent_name) then
    -- Visible: hide the window, keep the agent process alive. The next
    -- toggle re-shows the same buffer with its content intact.
    vim.api.nvim_win_close(term.winid, false)
    term.winid = nil
  else
    open(args, agent_name)
  end
end

function M.focus(name)
  local term, agent_name = get_term(name)
  if not win_valid(agent_name) then
    M.toggle(nil, agent_name)
    return
  end
  if vim.api.nvim_get_current_win() ~= term.winid then
    vim.api.nvim_set_current_win(term.winid)
  end
  start_insert_if_terminal(agent_name)
end

--- Send raw text to the agent terminal.
--- If submit is true, press Enter afterwards; otherwise leave the text in the
--- prompt so the user can edit it before sending. The cursor stays in the
--- original buffer. Note: only single-line text is supported (no \n), since
--- a bare CR would submit the prompt.
local function send_text(text, submit, name)
  local term, agent_name = get_term(name)
  if not is_open(agent_name) or not term.job_id or term.job_id <= 0 then
    vim.notify("[agent.nvim] " .. agent_name .. " is not running", vim.log.levels.WARN)
    return
  end
  local orig_win = vim.api.nvim_get_current_win()
  local orig_mode = vim.api.nvim_get_mode().mode
  if not win_valid(agent_name) then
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

--- Open (or focus) an agent and send a TUI slash command (e.g. "/resume", "/model").
--- If the agent was not running yet, waits until its prompt renders before sending.
function M.send_slash_command(slash_cmd, open_args, name)
  local term, agent_name = get_term(name)
  local was_open = is_open(agent_name)
  open(open_args or "", agent_name)
  if not term.job_id or term.job_id <= 0 then
    return
  end
  if was_open then
    vim.api.nvim_chan_send(term.job_id, "\5\21" .. slash_cmd .. "\r")
    return
  end

  local uv = vim.uv or vim.loop
  local timer = uv.new_timer()
  if not timer then
    return
  end
  local target_buf = term.bufnr
  local target_job = term.job_id
  local attempts = 0
  local max_attempts = 60 -- ~9 seconds
  local sent = false

  local function stop_timer()
    if not timer:is_closing() then
      timer:stop()
      timer:close()
    end
  end

  timer:start(150, 150, vim.schedule_wrap(function()
    if sent then
      stop_timer()
      return
    end
    attempts = attempts + 1
    if not target_buf or not vim.api.nvim_buf_is_valid(target_buf) or term.bufnr ~= target_buf then
      stop_timer()
      return
    end
    local lines = vim.api.nvim_buf_get_lines(target_buf, 0, -1, false)
    local ready = false
    for _, line in ipairs(lines) do
      if line:match("^>%s*$") then
        ready = true
        break
      end
    end
    if ready then
      sent = true
      stop_timer()
      vim.defer_fn(function()
        if target_buf and vim.api.nvim_buf_is_valid(target_buf) and term.job_id == target_job then
          vim.api.nvim_chan_send(target_job, slash_cmd .. "\r")
        end
      end, 150)
    elseif attempts >= max_attempts then
      stop_timer()
    end
  end))
end

local function line_ref(start_line, end_line)
  local bufname = vim.api.nvim_buf_get_name(0)
  if bufname == "" then
    return ""
  end
  local path = "@" .. vim.fn.fnamemodify(bufname, ":.")
  if start_line and end_line and start_line ~= end_line then
    return path .. "#L" .. start_line .. "-L" .. end_line .. " "
  elseif start_line then
    return path .. "#L" .. start_line .. " "
  end
  return path .. " "
end

--- Send visual selection as an @file#Lstart-Lend reference only (no content),
--- without submitting (mirrors claudecode.nvim's ClaudeCodeSend)
function M.send_selection(name, start_line, end_line)
  if not start_line or not end_line then
    local start_pos = vim.fn.getpos("v")
    local end_pos = vim.fn.getpos(".")
    start_line = math.min(start_pos[2], end_pos[2])
    end_line = math.max(start_pos[2], end_pos[2])
  end
  local ref = line_ref(start_line, end_line)
  if ref == "" then
    return
  end
  -- Exit visual/visual-line mode after grabbing the range
  local mode = vim.api.nvim_get_mode().mode
  if mode == "v" or mode == "V" or mode == "\22" then
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "n", true)
  end
  send_text(ref, false, name)
end

--- Send an @file header for the whole buffer, without content and without
--- submitting
function M.send_buffer(name)
  local ref = line_ref(nil, nil)
  if ref == "" then
    return
  end
  send_text(ref, false, name)
end

--- Mention a file in the agent prompt (like ClaudeCodeAdd): sends @file,
--- does not submit, and keeps the cursor in the current buffer
function M.add_file(path, name)
  if not path or path == "" or path == "%" then
    path = vim.api.nvim_buf_get_name(0)
  end
  if path == "" then
    return
  end
  send_text("@" .. vim.fn.fnamemodify(path, ":.") .. " ", false, name)
end

local function register_agent_commands(cmd_prefix, agent_name, label)
  vim.api.nvim_create_user_command(cmd_prefix, function(o)
    M.toggle(o.args, agent_name)
  end, { nargs = "*", desc = "Toggle " .. label .. " window" })

  vim.api.nvim_create_user_command(cmd_prefix .. "Focus", function()
    M.focus(agent_name)
  end, { desc = "Focus " .. label .. " window" })

  vim.api.nvim_create_user_command(cmd_prefix .. "Send", function(o)
    if o.range == 2 then
      M.send_selection(agent_name, o.line1, o.line2)
    else
      M.send_selection(agent_name)
    end
  end, { range = true, desc = "Send selection to " .. label })

  vim.api.nvim_create_user_command(cmd_prefix .. "SendBuffer", function()
    M.send_buffer(agent_name)
  end, { desc = "Send buffer to " .. label })

  vim.api.nvim_create_user_command(cmd_prefix .. "Add", function(o)
    M.add_file(o.args ~= "" and o.args or nil, agent_name)
  end, { nargs = "?", complete = "file", desc = "Add file to " .. label })
end

function M.setup(opts)
  config = vim.tbl_deep_extend("force", config, opts or {})
  if opts and opts.command and not (opts.agents and opts.agents.codex and opts.agents.codex.command) then
    config.agents.codex.command = opts.command
  end

  register_agent_commands("Agent", "codex", "codex")
  register_agent_commands("Agy", "agy", "agy")

  vim.api.nvim_create_user_command("AgyResume", function(o)
    M.send_slash_command("/resume", o.args ~= "" and o.args or "--dangerously-skip-permissions", "agy")
  end, { nargs = "*", desc = "Open agy conversation picker (/resume)" })

  vim.api.nvim_create_user_command("AgyModel", function(o)
    M.send_slash_command("/model", o.args ~= "" and o.args or "--dangerously-skip-permissions", "agy")
  end, { nargs = "*", desc = "Open agy model selector (/model)" })

  for _, variant in ipairs(config.command_variants) do
    local agent_name = variant.agent or config.default_agent
    vim.api.nvim_create_user_command(variant.name, function()
      open(variant.args, agent_name)
    end, { desc = agent_name .. " " .. variant.args })
  end

  -- Reload external changes made by any running agent
  vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI", "FocusGained" }, {
    group = vim.api.nvim_create_augroup("agent-nvim-refresh", { clear = true }),
    callback = function(args)
      local any_open = false
      for _, t in pairs(terms) do
        if t.bufnr and vim.api.nvim_buf_is_valid(t.bufnr) then
          if args.buf == t.bufnr then
            return
          end
          any_open = true
        end
      end
      if not any_open then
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
