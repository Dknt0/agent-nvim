-- Unified <leader>a dispatcher for claudecode.nvim and agent.nvim (codex, agy).
-- vim.g.ai_backend ("claude" | "codex" | "agy") picks the target of every
-- <leader>a* mapping:
--   <leader>atc -> claude (default)
--   <leader>atg -> codex (gpt)
--   <leader>ata -> agy
local M = {}

M.config = {
  prefix = "<leader>a",
  switch_prefix = "t",
  default_backend = "claude",
  backends = {
    c = { name = "claude", label = "Claude Code" },
    g = { name = "codex", label = "Codex (GPT)" },
    a = { name = "agy", label = "Antigravity CLI (agy)" },
  },
}

M.actions = {
  c = {
    claude = "ClaudeCode --dangerously-skip-permissions",
    codex = "Agent --dangerously-bypass-approvals-and-sandbox",
    agy = "Agy --dangerously-skip-permissions",
  },
  P = {
    claude = "ClaudeCode --dangerously-skip-permissions",
    codex = "Agent --dangerously-bypass-approvals-and-sandbox",
    agy = "Agy --dangerously-skip-permissions",
  },
  f = {
    claude = "ClaudeCodeFocus",
    codex = "AgentFocus",
    agy = "AgyFocus",
  },
  r = {
    claude = "ClaudeCode --resume",
    codex = "AgentResume",
    agy = "AgyResume",
  },
  C = {
    claude = "ClaudeCode --continue",
    codex = "Agent resume --last",
    agy = "Agy --dangerously-skip-permissions --continue",
  },
  b = {
    claude = "ClaudeCodeAdd %",
    codex = "AgentAdd %",
    agy = "AgyAdd %",
  },
  s = {
    claude = "ClaudeCodeSend",
    codex = "AgentSend",
    agy = "AgySend",
  }, -- visual mode
  -- claude-only: a/d = diff accept/deny; m = model select (claude/agy)
  a = { claude = "ClaudeCodeDiffAccept", codex = "", agy = "" },
  d = { claude = "ClaudeCodeDiffDeny", codex = "", agy = "" },
  m = { claude = "ClaudeCodeSelectModel", codex = "", agy = "AgyModel" },
}

local descs = {
  c = "Toggle AI panel (bypass perms)",
  P = "Toggle AI (bypass perms)",
  f = "Focus AI panel",
  r = "Resume AI session",
  C = "Continue AI session",
  b = "Add buffer to AI",
  s = "Send selection to AI",
  a = "Accept diff (claude only)",
  d = "Deny diff (claude only)",
  m = "Select model (claude/agy)",
}

local backend_order = { "claude", "codex", "agy" }

local function run(key)
  local action = M.actions[key]
  if not action then
    return
  end
  local cmd = action[vim.g.ai_backend]
  if cmd and cmd ~= "" then
    vim.cmd(cmd)
  else
    vim.notify("[agent.nvim] no " .. vim.g.ai_backend .. " binding for " .. M.config.prefix .. key, vim.log.levels.INFO)
  end
end

function M.set_backend(name)
  vim.g.ai_backend = name
  vim.notify("AI backend: " .. vim.g.ai_backend)
end

function M.toggle_backend()
  for i, name in ipairs(backend_order) do
    if vim.g.ai_backend == name then
      local next_name = backend_order[(i % #backend_order) + 1]
      M.set_backend(next_name)
      return
    end
  end
  M.set_backend(M.config.default_backend)
end

function M.setup(opts)
  M.config = vim.tbl_deep_extend("force", M.config, opts or {})
  vim.g.ai_backend = vim.g.ai_backend or M.config.default_backend
  for key, _ in pairs(M.actions) do
    vim.keymap.set("n", M.config.prefix .. key, function()
      run(key)
    end, { desc = descs[key] or ("AI " .. key) })
  end
  -- visual-mode send
  vim.keymap.set("v", M.config.prefix .. "s", function()
    run("s")
  end, { desc = descs.s })
  -- switch backend (<leader>atc / <leader>atg / <leader>ata)
  local switch_prefix = M.config.prefix .. M.config.switch_prefix
  local ok_wk, wk = pcall(require, "which-key")
  if ok_wk and wk.add then
    pcall(wk.add, { { switch_prefix, group = "Switch AI backend" } })
  end
  for subkey, spec in pairs(M.config.backends) do
    vim.keymap.set("n", switch_prefix .. subkey, function()
      M.set_backend(spec.name)
    end, { desc = "Switch AI backend to " .. spec.label })
  end
end

return M
