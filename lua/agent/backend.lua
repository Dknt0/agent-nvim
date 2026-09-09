-- Unified <leader>a dispatcher for claudecode.nvim and agent.nvim (codex).
-- vim.g.ai_backend ("claude" | "codex") picks the target of every
-- <leader>a* mapping; <leader>at toggles it for the current session.
-- Claude Code is the default backend.
local M = {}

M.config = {
  prefix = "<leader>a",
  toggle_key = "t",
  default_backend = "claude",
}

M.actions = {
  c = { claude = "ClaudeCode", codex = "Agent" },
  P = { claude = "ClaudeCode --dangerously-skip-permissions", codex = "Agent --dangerously-bypass-approvals-and-sandbox" },
  f = { claude = "ClaudeCodeFocus", codex = "AgentFocus" },
  r = { claude = "ClaudeCode --resume", codex = "AgentResume" },
  C = { claude = "ClaudeCode --continue", codex = "Agent resume --last" },
  b = { claude = "ClaudeCodeAdd %", codex = "AgentAdd %" },
  s = { claude = "ClaudeCodeSend", codex = "AgentSend" }, -- visual mode
  -- claude-only: a/d = diff accept/deny, m = model select
  a = { claude = "ClaudeCodeDiffAccept", codex = "" },
  d = { claude = "ClaudeCodeDiffDeny", codex = "" },
  m = { claude = "ClaudeCodeSelectModel", codex = "" },
}

local descs = {
  c = "Toggle AI panel",
  P = "Toggle AI (bypass perms)",
  f = "Focus AI panel",
  r = "Resume AI session",
  C = "Continue AI session",
  b = "Add buffer to AI",
  s = "Send selection to AI",
  a = "Accept diff (claude only)",
  d = "Deny diff (claude only)",
  m = "Select model (claude only)",
}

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

function M.toggle_backend()
  vim.g.ai_backend = vim.g.ai_backend == "claude" and "codex" or "claude"
  vim.notify("AI backend: " .. vim.g.ai_backend)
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
  -- switch backend
  vim.keymap.set("n", M.config.prefix .. M.config.toggle_key, M.toggle_backend, {
    desc = "Toggle AI backend (claude/codex)",
  })
end

return M
