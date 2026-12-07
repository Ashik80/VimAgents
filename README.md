# VimAgents

Run Claude Code, Pi or any other terminal agent in a Vim/Neovim terminal.

## Requirements

- Vim with `+terminal` or Neovim
- The agent itself in your `PATH` (e.g. `claude`, `pi`, `codex`)

## Commands

| Command              | What it does                                                     |
| -------------------- | ---------------------------------------------------------------- |
| `:VimAgent claude`   | Open the Claude agent for this project, or reuse the running one |
| `:VimAgentNew claude`| Start another Claude agent for this project                      |
| `:VimAgent pi`       | Open the Pi agent for this project, or reuse the running one     |
| `:VimAgentNew pi`    | Start another Pi agent for this project                          |
| `:VimAgent codex`    | Same, for any other agent in your `PATH`                         |
| `:VimAgentList`      | Pick between this project's running agents (`fzf`)               |

Agents are named `<project>-<tool>`, with `-2`, `-3`, ... for extra ones, where
`<project>` is the current directory name.

`:VimAgentList` opens an `fzf` picker listing the running agents of the current
project (every tool, including their `-2`, `-3`, ... extras). Agents started
from other projects are left out. Press Esc to stay where you are.

When an agent exits, its terminal buffer is closed automatically.

## Install

With a plugin manager, point it at this repo. For example, with vim-plug:

```vim
Plug 'path/to/VimAgents'
```

Or copy `plugin/vimagents.vim` into `~/.vim/plugin/` (or `~/.config/nvim/plugin/`).
