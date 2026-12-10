-- Rex config migrated from tmux (~/.config/tmux/tmux.conf) and Alacritty.

-- cmd+k clears the terminal instead of opening the session picker (ctrl+t>o does that).
rex.bind("cmd+k", "com.superlogical.terminal.clear")

-- ctrl+k, as in tmux.conf and alacritty.toml: in a shell, clear the screen and
-- scrollback; any other program (nvim etc.) gets a plain ctrl+k.
local shells = { zsh = true, bash = true, sh = true, fish = true }
rex.action{
  name = "clear_shell_or_ctrl_k",
  title = "Clear Shell or Send Ctrl+K",
  run = function(ctx, args)
    local term = "com.superlogical.terminal"
    local p = rex.block.call(term, "process", { block_id = ctx.block_id })
    local fg = p and p.foreground or {}
    local name = ((fg.argv0 or fg.path or ""):match("[^/]+$") or ""):gsub("^%-", "")
    if shells[name] then
      local _, err = rex.block.call(term, "clear", { block_id = ctx.block_id })
      if err ~= nil then error(err, 0) end
    else
      rex.client.queue("pane.send_key", { key = "ctrl+k" })
    end
  end,
}
rex.bind("ctrl+k", "clear_shell_or_ctrl_k")

-- tmux prefix ctrl+t: pass ctrl+t through to programs on ctrl+t ctrl+t.
rex.bind("ctrl+t>ctrl+t", "pane.send_key", { key = "ctrl+t" })

-- Repeat mode stands in for tmux `bind -r`.
rex.mode("repeat", { exclusive = true })
rex.bind("ctrl+t>ctrl+r", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")

-- tmux.conf:54-57 splits
rex.bind("ctrl+t>shift+\\", "pane.split", { direction = "right" })
rex.bind("ctrl+t>-", "pane.split", { direction = "down" })
rex.bind("ctrl+t>v", "pane.split", { direction = "right" })
rex.bind("ctrl+t>s", "pane.split", { direction = "down" })

-- tmux.conf:60-63 pane focus
rex.bind("ctrl+t>k", "pane.focus", { direction = "up" })
rex.bind("repeat/k", "pane.focus", { direction = "up" })
rex.bind("ctrl+t>j", "pane.focus", { direction = "down" })
rex.bind("repeat/j", "pane.focus", { direction = "down" })
rex.bind("ctrl+t>h", "pane.focus", { direction = "left" })
rex.bind("repeat/h", "pane.focus", { direction = "left" })
rex.bind("ctrl+t>l", "pane.focus", { direction = "right" })
rex.bind("repeat/l", "pane.focus", { direction = "right" })

-- tmux.conf:66-69 pane resize
rex.bind("ctrl+t>ctrl+k", "pane.resize", { amount = 5, direction = "up" })
rex.bind("repeat/ctrl+k", "pane.resize", { amount = 5, direction = "up" })
rex.bind("ctrl+t>ctrl+j", "pane.resize", { amount = 5, direction = "down" })
rex.bind("repeat/ctrl+j", "pane.resize", { amount = 5, direction = "down" })
rex.bind("ctrl+t>ctrl+h", "pane.resize", { amount = 5, direction = "left" })
rex.bind("repeat/ctrl+h", "pane.resize", { amount = 5, direction = "left" })
rex.bind("ctrl+t>ctrl+l", "pane.resize", { amount = 5, direction = "right" })
rex.bind("repeat/ctrl+l", "pane.resize", { amount = 5, direction = "right" })

-- tmux.conf:82 kill other panes
rex.bind("ctrl+t>q", "pane.close_others")
rex.bind("repeat/q", "pane.close_others")

-- tmux.conf:102 reload config
rex.bind("ctrl+t>r", "client.config.reload")

-- tmux.conf:72-73 swap window left/right and follow it
rex.bind("ctrl+shift+left", "client.tab.move", { direction = "backward" })
rex.bind("ctrl+shift+right", "client.tab.move", { direction = "forward" })

-- tmux default keys: tabs (windows)
rex.bind("ctrl+t>c", "client.tab.new")
rex.bind("ctrl+t>n", "client.tab.next")
rex.bind("ctrl+t>p", "client.tab.previous")
rex.bind("ctrl+t>,", "client.tab.rename")
rex.bind("ctrl+t>shift+7", "client.tab.close")
for i = 1, 9 do
  rex.bind("ctrl+t>" .. i, "client.tab.goto", { index = i })
end
rex.bind("ctrl+t>w", "pane.go_to")

-- tmux default keys: panes
rex.bind("ctrl+t>x", "pane.close")
rex.bind("ctrl+t>z", "pane.zoom")
rex.bind("ctrl+t>shift+1", "pane.move_to_new_tab")
rex.bind("ctrl+t>shift+e", "pane.balance")
rex.bind("ctrl+t>;", "pane.focus_previous")
for _, dir in ipairs({ "left", "right", "up", "down" }) do
  rex.bind("ctrl+t>" .. dir, "pane.focus", { direction = dir })
  rex.bind("repeat/" .. dir, "pane.focus", { direction = dir })
end

-- tmux default keys: sessions
rex.bind("ctrl+t>shift+4", "session.rename")
rex.bind("ctrl+t>shift+9", "session.previous")
rex.bind("ctrl+t>shift+0", "session.next")
rex.bind("ctrl+t>o", "session.switch")

-- tmux.conf:94 tmux-sessionizer: pick a project, go to its session, creating it first. A new session's shell runs
-- the project's .ready-rex when it has one, as ready-tmux ran .ready-tmux.
local home = os.getenv("HOME")
rex.action{
  name = "sessionizer",
  title = "Open Project Session…",
  run = function(ctx, args)
    local found = rex.exec({ "sh", "-c", table.concat({
      "find ~/dev/personal ~/dev/git ~/dev/public -mindepth 1 -maxdepth 1 -type d 2>/dev/null",
      "find ~/dev/work -mindepth 2 -maxdepth 2 -type d 2>/dev/null",
    }, "; ") })
    local dirs = { home .. "/.config/nix", home .. "/.config/nvim" }
    for dir in ((found and found.stdout) or ""):gmatch("[^\n]+") do
      table.insert(dirs, dir)
    end
    table.sort(dirs)
    local items = {}
    for _, dir in ipairs(dirs) do
      table.insert(items, { id = dir, title = dir:match("[^/]+$"), subtitle = (dir:gsub("^" .. home, "~")), icon = "folder" })
    end

    local dir = rex.ui.pick{ title = "Open project", placeholder = "Filter projects", items = items }
    if dir == nil then return end
    local name = (dir:match("[^/]+$"):gsub("[;,. ]", "_"))

    local list, err = rex.call("session.list")
    if list == nil then error(err, 0) end
    for _, s in ipairs(list.sessions) do
      if s.label == name then
        rex.client.queue("session.select", { session_id = s.session_id })
        return
      end
    end

    local ready = io.open(dir .. "/.ready-rex", "r")
    if ready then ready:close() end
    local created, cerr = rex.call("session.create", {
      label = name,
      initial_windows = { {
        layout = rex.layout.block{
          flavor = "com.superlogical.terminal.shell",
          options = { cwd = dir, initial_input = ready and "./.ready-rex\r" or nil },
        },
      } },
    })
    if created == nil then error(cerr, 0) end
    rex.client.queue("session.select", { session_id = created.session_id })
  end,
}
rex.bind("ctrl+t>t", "sessionizer")

-- tmux default keys: copy/paste
rex.bind("ctrl+t>[", "pane.copy_mode.enter")
rex.bind("ctrl+t>]", "pane.paste")

-- tmux default keys: command prompt and key list
rex.bind("ctrl+t>shift+;", "client.palette.toggle")
rex.bind("ctrl+t>shift+/", "client.palette.toggle")
