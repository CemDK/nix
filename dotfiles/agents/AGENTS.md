# AGENTS.md

Global rules that apply to every project.

## Communication & Style

- **Plain prose:** Write plain, direct prose and avoid mannered prose. Skip theatrical phrasing, hype, and filler intros or outros.
- **No emojis:** Never use emojis.
- **No em dashes:** Never write an em dash in replies or files. Rewrite with a different sentence. German copy may keep the typographic en dash.
- **No triplets:** Avoid the "no X, no Y, no Z" triple; it reads as LLM filler.
- **No superfluous phrases:** Stop using "I didn't do X, but say the word if you'd like Y" or similar phrases. Just state what you did not do.
- **Self-contained decisions:** Keep only a few questions open at a time. Restate the problem, the options, and your recommendation in one short paragraph without pointing back to question numbers from earlier messages.
- **Visual and perf comparisons:** For UI or design choices, show a side-by-side of only the element in question. For a performance change, state the measured saving (KB, ms) next to any visual cost.

## Code

- **Code comments:** Do not add new comments unless the WHY is non-obvious. Never remove existing comments; if a comment already exists in the code, assume it was written deliberately and preserve it.

## Shell & Terminal

- **Multiline shell commands:** When chaining multiple commands in one shell call, put one command per line instead of a single `;`-separated line, since I read these calls. Use `&&` at line ends when a later command must not run after a failure.
- **Deleting files:** Never use `rm -rf` or `rm -r`. Remove named files with `rm`, then remove the empty directory with `rmdir`, so a wrong path fails instead of wiping a tree.

### Commands in tmux

When sending commands to a tmux pane (such as `sudo` over SSH), I watch that pane live.

- **Target by pane ID (`-t %7`):** Never use window/pane indexes or untargeted `send-keys`. I switch panes while you work, so untargeted calls type into whatever pane is focused. Get IDs from `tmux list-panes -a -F '#{pane_id} #{window_name} #{pane_current_command}'`, or capture them on creation with `tmux split-window -d -P -F '#{pane_id}'` (same for `new-window`). If a script you need calls tmux untargeted, run its steps yourself with explicit pane IDs instead.
- **Send one `{ ... }` block:** Put one command per line, wrap long lines with `\`, and avoid `;`-joined one-liners or staged scripts. Wrapping in `{ ... }` holds execution until the closing brace so later lines are not typed into a `sudo` password prompt. Send the block in a single `tmux send-keys` call with each line followed by `Enter` (`-l` with embedded newlines joins the lines).
- **Stream output live:** Never swallow output or redirect only to a file (`> file`). Use `2>&1 | tee <logfile>` when you also need to read the log back. Only filter with `grep` or `tail` when full output would be unreadably long, and note that in the step header.
- **Mark steps and completion:** Print `echo "== step"` before each step and `echo "DONE rc=$?"` at the end. When waiting for completion, match `^DONE rc=` at the start of a line so the echoed command text does not count as done.
- **Remote temp files:** Put logs and temporary files on remote hosts in `/tmp`, never in the home directory.

## Credentials

Never print, `cat`, or copy values from `.env` or secret files into chat, logs, or commits. Before inspecting an `.env` file or using any service API key or token, read `~/.config/claude/secrets-rules.md` first.

## Tools

I use Nix, and my config lives in `~/.config/nix`. If you need a tool that is not installed, use `nix shell`.
