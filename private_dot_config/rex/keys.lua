-- ~/.config/rex/keys.lua
-- Uses W3C physical keycodes ([KeyA], [KeyH], etc.) so every shortcut works
-- identically on US and Russian (ЙЦУКЕН) keyboard layouts.

local TERMINAL = "com.superlogical.terminal"
local PREFIX = "ctrl+[KeyA]"

-- --- smart-splits (Alt+h/j/k/l focus, Alt+Shift+h/j/k/l resize) ---

local function is_vim(ctx)
  local proc = rex.block.call(TERMINAL, "process", { block_id = ctx.block_id })
  local fg = proc and proc.foreground
  if not fg then return false end
  for _, s in ipairs({ fg.name or "", (fg.argv0 or ""):match("[^/]*$") or "" }) do
    if s:match("^n?vim") then return true end
  end
  return false
end

rex.action({
  name = "smart_splits_resize",
  title = "Smart Splits: Resize Pane",
  category = "Pane",
  repeats = true,
  args = { direction = "string", key = "string", amount = "number?" },
  run = function(ctx, args)
    if is_vim(ctx) then
      rex.client.queue("pane.send_key", { key = args.key })
    else
      rex.client.queue("pane.resize", { direction = args.direction, amount = args.amount or 3 })
    end
  end,
})

local dirs = {
  { code = "[KeyH]", key = "h", dir = "left" },
  { code = "[KeyJ]", key = "j", dir = "down" },
  { code = "[KeyK]", key = "k", dir = "up" },
  { code = "[KeyL]", key = "l", dir = "right" },
}

for _, d in ipairs(dirs) do
  -- Alt+h/j/k/l: pass through to Neovim; otherwise move across Rex panes (stops at edge & unzooms).
  rex.bind("alt+" .. d.code, function(ctx)
    if is_vim(ctx) then return false end
    rex.session.focus_direction({ direction = d.dir })
    return true
  end)

  -- Alt+Shift+h/j/k/l: resize Neovim split or Rex pane.
  rex.bind("alt+shift+" .. d.code, "smart_splits_resize", {
    direction = d.dir,
    key = "alt+shift+" .. d.key,
    amount = 3,
  })
end

-- --- Prefix (Ctrl+A) sequences ---

-- Send literal Ctrl+A
rex.bind(PREFIX .. ">" .. PREFIX, "pane.send_key", { key = "ctrl+a" })

-- Pane navigation (stop at edge)
rex.bind(PREFIX .. ">[KeyH]", "pane.focus", { direction = "left", wrap = false })
rex.bind(PREFIX .. ">[KeyJ]", "pane.focus", { direction = "down", wrap = false })
rex.bind(PREFIX .. ">[KeyK]", "pane.focus", { direction = "up", wrap = false })
rex.bind(PREFIX .. ">[KeyL]", "pane.focus", { direction = "right", wrap = false })

-- Splits & windows (tabs)
rex.bind(PREFIX .. ">[KeyV]", "pane.split", { direction = "right" })
rex.bind(PREFIX .. ">[KeyS]", "pane.split", { direction = "down" })
rex.bind(PREFIX .. ">[KeyC]", "client.tab.new")
rex.bind(PREFIX .. ">[KeyX]", "pane.close")
rex.bind(PREFIX .. ">[KeyZ]", "pane.zoom")

-- Tabs navigation
rex.bind(PREFIX .. ">[KeyN]", "client.tab.next")
rex.bind(PREFIX .. ">[KeyP]", "client.tab.previous")
rex.bind(PREFIX .. ">ctrl+[KeyN]", "client.tab.next")
rex.bind(PREFIX .. ">ctrl+[KeyP]", "client.tab.previous")
rex.bind(PREFIX .. ">[KeyA]", "client.navigate.back")
rex.bind(PREFIX .. ">[Comma]", "client.tab.rename")
rex.bind(PREFIX .. ">[KeyW]", "pane.go_to")
rex.bind(PREFIX .. ">shift+[KeyW]", "pane.view_activity")
rex.bind(PREFIX .. ">[KeyB]", "sidebar_jump")

-- Numbered tabs (1-9)
for i = 1, 9 do
  rex.bind(PREFIX .. ">[Digit" .. i .. "]", "client.tab.goto", { index = i })
end

-- Copy mode
rex.bind(PREFIX .. ">[BracketLeft]", "pane.copy_mode.enter")

-- Layouts, popups, TUI tools mode
rex.bind(PREFIX .. ">shift+[KeyP]", "agentic_layout")
rex.bind(PREFIX .. ">ctrl+[KeyT]", "client.quick_terminal.toggle")
rex.bind("ctrl+[Backquote]", "client.quick_terminal.toggle") -- global Quick Terminal hotkey (US/RU layout-safe)
rex.bind(PREFIX .. ">space", "client.mode.enter", { name = "tools", once = true })
rex.bind(PREFIX .. ">[KeyD]", "pane.minimize_floating")

-- One-shot TUI tools mode (Ctrl+A -> Space -> g/d/s/y/l/t, Esc/q to cancel).
-- Uses a key mode instead of rex.ui.pick so Command Palette dismissal never steals focus from the floating layer.
rex.mode("tools", { exclusive = true })
rex.bind("tools/[KeyG]", "popup_lazygit")
rex.bind("tools/[KeyD]", "popup_lazydocker")
rex.bind("tools/[KeyS]", "popup_lazyssh")
rex.bind("tools/[KeyY]", "popup_yazi")
rex.bind("tools/[KeyL]", "popup_glab")
rex.bind("tools/[KeyT]", "popup_taproom")
rex.bind("tools/[KeyQ]", "client.mode.exit")

-- sesh & workmux
rex.bind(PREFIX .. ">[KeyT]", "sesh_pick")
rex.bind(PREFIX .. ">ctrl+[KeyL]", "sesh_last")
rex.bind(PREFIX .. ">ctrl+[KeyW]", "client.mode.enter", { name = "workmux", once = true })
rex.bind(PREFIX .. ">ctrl+[KeyS]", "workmux_dashboard")

-- One-shot workmux mode (Ctrl+A -> Ctrl+W -> a/b/p/o/c/r/d/s, Esc/q to cancel)
rex.mode("workmux", { exclusive = true })
rex.bind("workmux/[KeyA]", "workmux_add")
rex.bind("workmux/[KeyB]", "workmux_branch")
rex.bind("workmux/[KeyP]", "workmux_prompt")
rex.bind("workmux/[KeyO]", "workmux_open")
rex.bind("workmux/[KeyC]", "workmux_close")
rex.bind("workmux/[KeyR]", "workmux_remove")
rex.bind("workmux/[KeyD]", "workmux_dashboard")
rex.bind("workmux/[KeyS]", "workmux_sidebar")
rex.bind("workmux/[KeyQ]", "client.mode.exit")

-- Config reload & command palette
rex.bind(PREFIX .. ">[KeyR]", "client.config.reload")
rex.bind(PREFIX .. ">shift+[Slash]", "client.palette.toggle")

-- --- Resize mode (replaces tmux repeatable -r H/J/K/L) ---
-- Enter with Ctrl+A then Shift+R; Ctrl+A then Shift+H/J/K/L does a single big resize step.
rex.mode("resize", { exclusive = true })
rex.bind(PREFIX .. ">shift+[KeyR]", "client.mode.enter", { name = "resize" })

for _, d in ipairs(dirs) do
  rex.bind("resize/" .. d.code, "pane.resize", { direction = d.dir, amount = 5 })
  rex.bind("resize/shift+" .. d.code, "pane.resize", { direction = d.dir, amount = 10 })
  -- Direct prefix+H/J/K/L still works for single big resizes too
  rex.bind(PREFIX .. ">shift+" .. d.code, "pane.resize", { direction = d.dir, amount = 10 })
end
rex.bind("resize/[Equal]", "pane.balance")
rex.bind("resize/enter", "client.mode.exit")
rex.bind("resize/[KeyQ]", "client.mode.exit")
