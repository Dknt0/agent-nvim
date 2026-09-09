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

If you use both [claudecode.nvim](https://github.com/coder/claudecode.nvim) and agent.nvim, the built-in `agent.backend` module routes a single set of `<leader>a` shortcuts to either backend. **Claude Code is the default backend**; press `<leader>at` to switch to agent.nvim (codex) for the current session:

```lua
require("agent").setup({})
require("agent.backend").setup({}) -- uses <leader>a; default backend: claude

-- options (all optional):
-- require("agent.backend").setup({
--   prefix = "<leader>a",       -- keymap prefix
--   toggle_key = "t",           -- prefix + this toggles the backend
--   default_backend = "claude", -- "claude" | "codex"
-- })
```

Mapped keys:

| Key | Claude Code | agent.nvim (codex) |
| --- | --- | --- |
| `<leader>ac` | `ClaudeCode` | `Agent` |
| `<leader>aP` | `ClaudeCode --dangerously-skip-permissions` | `Agent --dangerously-bypass-approvals-and-sandbox` |
| `<leader>af` | `ClaudeCodeFocus` | `AgentFocus` |
| `<leader>ar` | `ClaudeCode --resume` | `AgentResume` |
| `<leader>aC` | `ClaudeCode --continue` | `Agent resume --last` |
| `<leader>ab` | `ClaudeCodeAdd %` | `AgentAdd %` |
| `<leader>as` (visual) | `ClaudeCodeSend` | `AgentSend` |
| `<leader>aa` / `<leader>ad` / `<leader>am` | diff accept/deny, model select | notify (claude only) |
| `<leader>at` | toggle backend for this session | |

## License

MIT — see [LICENSE](LICENSE).

## Authors

- **Dknt0** — https://github.com/Dknt0
- **ZCode** (coding agent powered by GLM, trained by Z.ai) — co-developed the plugin
