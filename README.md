# agent.nvim

**agent.nvim** runs AI coding agent CLIs ([OpenAI Codex](https://github.com/openai/codex) and [Antigravity CLI (`agy`)](https://antigravity.google)) inside Neovim terminal side windows, with toggle/focus/send-selection workflows inspired by [claudecode.nvim](https://github.com/coder/claudecode.nvim).

## Requirements

- Neovim >= 0.8
- `codex` and/or `agy` CLI on your `PATH`

## Features

- Toggle a vertical side terminal running each agent (`codex`, `agy`) independently at your project's git root
  - `<leader>ac` hides the window without killing the session; the next toggle restores it with the same content
- Window width is a fixed portion of the terminal and pinned with `winfixwidth`, so sidebars like nvim-tree don't shrink it; manual resize (`:vertical resize` or mouse drag) still works
- Send the visual selection as an `@file#L6-L8` reference into the prompt — no Enter pressed, cursor stays in your buffer
- Add the current buffer or any file as an `@file` mention
- Session resume (`:AgentResume` for Codex, `:AgyResume` for `agy`) and model selection (`:AgyModel` for `agy`)
- Auto `checktime` so buffers modified by any running agent reload automatically

## Install

### lazy.nvim

```lua
{
  "Dknt0/agent-nvim",
  name = "agent.nvim",
  config = function()
    require("agent").setup({})
    require("agent.backend").setup({})
  end,
}
```

With standalone shortcuts for Codex (example uses `<leader>z`):

```lua
{
  "Dknt0/agent-nvim",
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
| `:Agent [args]` / `:Agy [args]` | Toggle the codex / agy window (extra args are appended to the CLI) |
| `:AgentFocus` / `:AgyFocus` | Focus the codex / agy window |
| `:AgentSend` / `:AgySend` | Send visual selection to the prompt as `@file#Lstart-Lend ` (no Enter) |
| `:AgentSendBuffer` / `:AgySendBuffer` | Send `@file ` for the whole buffer to the prompt (no Enter) |
| `:AgentAdd [file]` / `:AgyAdd [file]` | Add `@file ` to the prompt (no Enter) |
| `:AgentResume` | Open the `codex resume` session picker |
| `:AgyResume [args]` | Open the `agy` `/resume` conversation picker (starts `agy` with bypass permissions if not running) |
| `:AgyModel [args]` | Open the `agy` `/model` selector |

Notes:

- Reference sends (`*Send`, `*SendBuffer`, `*Add`) paste the reference plus a trailing space into the agent prompt and leave it unsubmitted — type your question and press Enter yourself.
- The cursor always stays in your original buffer after a send.
- `*Send` exits visual mode after grabbing the line range.
- Inside an agent terminal, `<C-,>` toggles the window closed.

## Options

```lua
require("agent").setup({
  command = "codex",          -- CLI to run for the default codex agent
  window = {
    position = "vertical botright", -- split command
    split_ratio = 0.3,             -- width as a fraction of &columns
    enter_insert = true,           -- start insert mode when focusing the terminal
  },
  -- Extra : commands; args are appended to the CLI
  command_variants = {
    { name = "AgentResume", args = "resume", agent = "codex" },
  },
  agents = {
    codex = { command = "codex", filetype = "codex", toggle_cmd = "Agent" },
    agy = { command = "agy", filetype = "agy", toggle_cmd = "Agy" },
  },
})
```

## Sharing `<leader>a` between Claude Code, Codex, and agy

If you use [claudecode.nvim](https://github.com/coder/claudecode.nvim) alongside Codex and Antigravity CLI (`agy`), the built-in `agent.backend` module routes a single set of `<leader>a` shortcuts to the active backend. **Claude Code is the default backend**; switch harnesses anytime with `<leader>atc` (Claude Code), `<leader>atg` (Codex / GPT), or `<leader>ata` (`agy`):

```lua
require("agent").setup({})
require("agent.backend").setup({}) -- uses <leader>a; default backend: claude

-- options (all optional):
-- require("agent.backend").setup({
--   prefix = "<leader>a",       -- keymap prefix
--   switch_prefix = "t",        -- prefix + this + c/g/a switches the backend
--   default_backend = "claude", -- "claude" | "codex" | "agy"
-- })
```

Mapped keys:

| Key | Claude Code (`<leader>atc`) | Codex (`<leader>atg`) | Antigravity CLI (`<leader>ata`) |
| --- | --- | --- | --- |
| `<leader>ac` | `ClaudeCode --dangerously-skip-permissions` | `Agent --dangerously-bypass-approvals-and-sandbox` | `Agy --dangerously-skip-permissions` |
| `<leader>aP` | `ClaudeCode --dangerously-skip-permissions` | `Agent --dangerously-bypass-approvals-and-sandbox` | `Agy --dangerously-skip-permissions` |
| `<leader>af` | `ClaudeCodeFocus` | `AgentFocus` | `AgyFocus` |
| `<leader>ar` | `ClaudeCode --resume` | `AgentResume` | `AgyResume` |
| `<leader>aC` | `ClaudeCode --continue` | `Agent resume --last` | `Agy --dangerously-skip-permissions --continue` |
| `<leader>ab` | `ClaudeCodeAdd %` | `AgentAdd %` | `AgyAdd %` |
| `<leader>as` (visual) | `ClaudeCodeSend` | `AgentSend` | `AgySend` |
| `<leader>aa` / `<leader>ad` | diff accept / deny | notify (claude only) | notify (claude only) |
| `<leader>am` | `ClaudeCodeSelectModel` | notify | `AgyModel` |
| `<leader>atc` / `<leader>atg` / `<leader>ata` | switch backend to `claude` (default) / `codex` / `agy` | | |

## License

MIT — see [LICENSE](LICENSE).

## Authors

- **Dknt0** — https://github.com/Dknt0
- **ZCode** (coding agent powered by GLM, trained by Z.ai) — co-developed the plugin
