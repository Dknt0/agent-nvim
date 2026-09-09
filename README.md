# agent.nvim

**agent.nvim** runs an AI coding agent CLI ([OpenAI Codex](https://github.com/openai/codex) by default) inside a Neovim terminal side window, with toggle/focus/send-selection workflows inspired by [claude-code.nvim](https://github.com/greggh/claude-code.nvim).

## Requirements

- Neovim >= 0.8
- `codex` CLI on your `PATH`

## Features

- Toggle a vertical side terminal running the agent at your project's git root
  - `<leader>ac` hides the window without killing the session; the next toggle restores it with the same content
- Window width is a fixed portion of the terminal and pinned with `winfixwidth`, so sidebars like nvim-tree don't shrink it; manual resize (`:vertical resize` or mouse drag) still works
- Send the visual selection as an `@file#L6-L8` reference into the prompt — no Enter pressed, cursor stays in your buffer
- Add the current buffer or any file as an `@file` mention
- `AgentResume` picker to resume previous sessions
- Auto `checktime` so buffers modified by the agent reload automatically

## Install

### lazy.nvim

```lua
{
  "dknt0/agent-nvim",
  name = "agent.nvim",
  config = function()
    require("agent").setup({})
  end,
}
```

With shortcuts (example uses `<leader>z`):

```lua
{
  "dknt0/agent-nvim",
  name = "agent.nvim",
  config = function()
    require("agent").setup({})
  end,
  keys = {
    { "<leader>z", nil, desc = "Agent" },
    { "<leader>zc", "<cmd>Agent<cr>", desc = "Toggle Agent" },
    { "<leader>zp", "<cmd>Agent --dangerously-bypass-approvals-and-sandbox<cr>", desc = "Toggle Agent (bypass perms)" },
    { "<leader>zf", "<cmd>AgentFocus<cr>", desc = "Focus Agent" },
    { "<leader>zr", "<cmd>AgentResume<cr>", desc = "Resume Agent" },
    { "<leader>zs", "<cmd>AgentSend<cr>", mode = "v", desc = "Send selection to Agent" },
    { "<leader>zb", "<cmd>AgentSendBuffer<cr>", desc = "Send buffer reference to Agent" },
    { "<leader>za", "<cmd>AgentAdd %<cr>", desc = "Add buffer to Agent" },
  },
}
```

## Commands

| Command | Description |
| --- | --- |
| `:Agent [args]` | Toggle the agent window (extra args are appended to the CLI, e.g. `--dangerously-bypass-approvals-and-sandbox`) |
| `:AgentFocus` | Focus the agent window |
| `:AgentSend` | Send visual selection to the agent prompt as `@file#Lstart-Lend ` (no Enter) |
| `:AgentSendBuffer` | Send `@file ` for the whole buffer to the prompt (no Enter) |
| `:AgentAdd [file]` | Add `@file ` to the prompt (no Enter) |
| `:AgentResume` | Open the `codex resume` session picker |

Notes:

- Reference sends (`AgentSend`, `AgentSendBuffer`, `AgentAdd`) paste the reference plus a trailing space into the agent prompt and leave it unsubmitted — type your question and press Enter yourself.
- The cursor always stays in your original buffer after a send.
- `AgentSend` exits visual mode after grabbing the line range.
- Inside the agent terminal, `<C-,>` toggles the window closed.

## Options

```lua
require("agent").setup({
  command = "codex",          -- CLI to run
  window = {
    position = "vertical botright", -- split command
    split_ratio = 0.4,             -- width as a fraction of &columns
    enter_insert = true,           -- start insert mode when focusing the terminal
  },
  -- Extra : commands; args are appended to the CLI
  command_variants = {
    { name = "AgentResume", args = "resume" },
  },
})
```

## Sharing `<leader>a` between Claude Code and agent.nvim

If you use both [claudecode.nvim](https://github.com/coder/claudecode.nvim) and agent.nvim, you can route a single set of `<leader>a` shortcuts to either backend. **Claude Code is the default backend**; press `<leader>at` to switch to agent.nvim (codex) for the current session:

```lua
-- lua/configs/ai_backend.lua
vim.g.ai_backend = "claude" -- default; set to "codex" to make agent.nvim the default

local actions = {
  c = { claude = "ClaudeCode", codex = "Agent" },
  P = { claude = "ClaudeCode --dangerously-skip-permissions", codex = "Agent --dangerously-bypass-approvals-and-sandbox" },
  f = { claude = "ClaudeCodeFocus", codex = "AgentFocus" },
  r = { claude = "ClaudeCode --resume", codex = "AgentResume" },
  C = { claude = "ClaudeCode --continue", codex = "Agent resume --last" },
  b = { claude = "ClaudeCodeAdd %", codex = "AgentAdd %" },
  s = { claude = "ClaudeCodeSend", codex = "AgentSend" }, -- visual mode
}

for key, map in pairs(actions) do
  vim.keymap.set("n", "<leader>a" .. key, function()
    local cmd = map[vim.g.ai_backend]
    if cmd and cmd ~= "" then
      vim.cmd(cmd)
    end
  end, { desc = "AI " .. key })
end
vim.keymap.set("v", "<leader>as", function()
  vim.cmd(actions.s[vim.g.ai_backend])
end, { desc = "Send selection to AI" })

-- <leader>at switches backend for this session
vim.keymap.set("n", "<leader>at", function()
  vim.g.ai_backend = vim.g.ai_backend == "claude" and "codex" or "claude"
  vim.notify("AI backend: " .. vim.g.ai_backend)
end, { desc = "Toggle AI backend (claude/codex)" })
```

## License

MIT — see [LICENSE](LICENSE).

## Authors

- **Dknt0** — https://github.com/Dknt0
- **ZCode** (coding agent powered by GLM, trained by Z.ai) — co-developed the plugin
