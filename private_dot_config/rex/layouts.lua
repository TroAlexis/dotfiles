-- ~/.config/rex/layouts.lua
-- Agentic layout: ensure at least 2 panes exist, then set the main horizontal
-- split to 65% left / 35% right.

local util = require("util")

local function first_block_id(node)
  if not node then return nil end
  if node.block_id then return node.block_id end
  if node.block and node.block.block_id then return node.block.block_id end
  if node.before then return first_block_id(node.before) end
  if node.split and node.split.before then return first_block_id(node.split.before) end
  return nil
end

local function find_tiled_root(view)
  local win = util.active_window(view)
  if not win then return nil end
  if win.layers then
    for _, layer in ipairs(win.layers) do
      if layer.kind == "tiled" then
        return layer.layout or layer.root
      end
    end
  end
  return win.layout
end

rex.action({
  name = "agentic_layout",
  title = "Agentic Layout (65% / 35%)",
  category = "Layout",
  keywords = "agent split 65 35",
  run = function(ctx)
    local view, err = rex.session.view({})
    if not view then error(err or "failed to read session view", 0) end

    local root = find_tiled_root(view)
    if not root then return end

    local split = root.split or (root.direction and root)
    if split and split.direction == "horizontal" then
      local left_id = first_block_id(split.before)
      local right_id = first_block_id(split.after)
      if left_id and right_id then
        local _, rerr = rex.session.resize_pane({
          direction = "horizontal",
          before_block_id = left_id,
          after_block_id = right_id,
          ratio = 0.65,
        })
        if rerr then error(rerr, 0) end
        return
      end
    end

    -- Single pane (or non-horizontal root): split right with 65% left / 35% right.
    local opts = {}
    local cwd = util.block_cwd(ctx.block_id)
    if cwd then opts.cwd = cwd end

    local _, serr = rex.session.new_split({
      anchor_id = ctx.block_id,
      direction = "horizontal",
      side = "after",
      ratio = 0.65,
      focus = false,
      layout = rex.layout.block({
        flavor = util.SHELL,
        options = opts,
      }),
    })
    if serr then error(serr, 0) end
  end,
})
