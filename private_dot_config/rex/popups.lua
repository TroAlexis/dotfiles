-- ~/.config/rex/popups.lua
-- Session-scoped native floating-layer popups (replaces tmux-toggle-popup & display-popup).
-- Toggleable popups stay alive when minimized and move to the active tab when summoned from another tab.

local util = require("util")
local HOME = os.getenv("HOME") or ""

local M = {}

local function find_floating_in_session(view, label)
  if not view or not view.windows then return nil, nil, nil end
  local fallback_layer, fallback_win, fallback_block
  for _, w in ipairs(view.windows) do
    if w.layers then
      for _, layer in ipairs(w.layers) do
        if layer.kind == "floating" and layer.blocks then
          for _, b in ipairs(layer.blocks) do
            if b.label == label then
              if w.window_id == view.active_window_id then
                return layer, w, b
              end
              fallback_layer, fallback_win, fallback_block = layer, w, b
            end
          end
        end
      end
    end
  end
  return fallback_layer, fallback_win, fallback_block
end

local function layer_is_focused(layer, win)
  if not layer or not win or not win.focused_block_id or not layer.blocks then return false end
  for _, b in ipairs(layer.blocks) do
    if b.block_id == win.focused_block_id then return true end
  end
  return false
end

function M.open_floating(ctx, opts)
  local block_opts = {}
  if opts.command then block_opts.command = opts.command end
  local cwd = opts.cwd or util.block_cwd(ctx.block_id)
  if cwd then block_opts.cwd = cwd end

  local res, err = rex.session.new_layer({
    bounds = opts.bounds or { 0.05, 0.05, 0.9, 0.9 },
    focus = true,
    layout = rex.layout.block({
      flavor = util.SHELL,
      label = opts.label,
      options = block_opts,
    }),
  })
  if not res then error(err or "failed to open floating layer", 0) end
  return res
end

function M.toggle_floating(ctx, opts)
  local view, err = rex.session.view({})
  if not view then error(err or "failed to read session view", 0) end

  local active_win = util.active_window(view)
  local layer, win, block = find_floating_in_session(view, opts.label)

  if layer and win and active_win then
    if win.window_id == active_win.window_id then
      -- Already in the active tab: minimize only if visible and focused; otherwise raise & focus.
      local should_minimize = (layer.state ~= "minimized") and layer_is_focused(layer, win)
      local req = {
        layer_id = layer.layer_id,
        state = should_minimize and "minimized" or "normal",
      }
      if not should_minimize then
        req.focus = true
      end
      local _, serr = rex.session.set_layer_state(req)
      if serr then error(serr, 0) end
      return
    end

    -- Exists in another tab of this session: move the live block into a floating layer on the active tab.
    local anchor_id = util.first_tiled_block_id(active_win)
    if anchor_id and block then
      local _, merr = rex.session.move_block({
        block_id = block.block_id,
        anchor_block_id = anchor_id,
        direction = "vertical",
      })
      if merr then error(merr, 0) end

      local fres, ferr = rex.session.float_block({
        block_id = block.block_id,
        bounds = opts.bounds or { 0.05, 0.05, 0.9, 0.9 },
      })
      if ferr then error(ferr, 0) end

      if fres and fres.layer_id then rex.session.raise_layer({ layer_id = fres.layer_id }) end
      rex.session.focus_block({ block_id = block.block_id })
      return
    end
  end

  M.open_floating(ctx, opts)
end

-- Named toggleable TUI popup actions (bound in the `tools` key mode in keys.lua
-- and also directly searchable in the Command Palette).
local FULL = { 0.05, 0.05, 0.9, 0.9 }

local tools = {
  {
    name = "popup_lazygit",
    title = "Toggle Lazygit",
    keywords = "git lazygit tui",
    label = "popup:lazygit",
    command = {
      "env",
      "LG_CONFIG_FILE=" .. HOME .. "/.config/lazygit/config.yml," .. HOME .. "/.cache/nvim/lazygit-theme.yml",
      "lazygit",
    },
  },
  {
    name = "popup_lazydocker",
    title = "Toggle Lazydocker",
    keywords = "docker lazydocker tui",
    label = "popup:lazydocker",
    command = { "lazydocker" },
  },
  {
    name = "popup_lazyssh",
    title = "Toggle Lazyssh",
    keywords = "ssh lazyssh tui",
    label = "popup:lazyssh",
    command = { "lazyssh" },
  },
  {
    name = "popup_yazi",
    title = "Toggle Yazi",
    keywords = "files yazi tui",
    label = "popup:yazi",
    command = { "yazi" },
  },
  {
    name = "popup_glab",
    title = "Toggle Glab TUI",
    keywords = "gitlab glab tui",
    label = "popup:glab-tui",
    command = { "glab-tui" },
  },
  {
    name = "popup_taproom",
    title = "Toggle Taproom",
    keywords = "brew homebrew taproom tui",
    label = "popup:taproom",
    command = { "taproom" },
  },
}

for _, t in ipairs(tools) do
  rex.action({
    name = t.name,
    title = t.title,
    category = "Tools",
    keywords = t.keywords,
    run = function(ctx)
      M.toggle_floating(ctx, {
        label = t.label,
        bounds = FULL,
        command = t.command,
      })
    end,
  })
end

return M
