# VimAgents

Run Claude Code or Pi in a Vim/Neovim terminal.

## Requirements

- Vim with `+terminal` or Neovim
- `claude` and/or `pi` in your `PATH`

## Commands

| Command     | What it does                                              |
| ----------- | --------------------------------------------------------- |
| `:Claude`   | Open the Claude agent for this project, or reuse the running one |
| `:ClaudeNew`| Start another Claude agent for this project               |
| `:Pi`       | Open the Pi agent for this project, or reuse the running one     |
| `:PiNew`    | Start another Pi agent for this project                   |
| `:AgentList`| Pick between this project's running agents (`fzf`)        |

Agents are named `<project>-<tool>`, with `-2`, `-3`, ... for extra ones, where
`<project>` is the current directory name.

`:AgentList` opens an `fzf` picker listing the running agents of the current
project (Claude and Pi, including their `-2`, `-3`, ... extras). Agents started
from other projects are left out. Press Esc to stay where you are.

When an agent exits, its terminal buffer is closed automatically.

## Install

With a plugin manager, point it at this repo. For example, with vim-plug:

```vim
Plug 'path/to/VimAgents'
```

Or copy `plugin/vimagents.vim` into `~/.vim/plugin/` (or `~/.config/nvim/plugin/`).
