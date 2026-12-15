-- ~/.config/rex/util.lua
-- Shared helpers for Rex Lua modules.

local M = {}

M.TERMINAL = "com.superlogical.terminal"
M.SHELL = "com.superlogical.terminal.shell"

function M.decode_file_url(url)
  if type(url) ~= "string" or url == "" then return nil end
  local path = url:gsub("^file://[^/]*", "")
  path = path:gsub("%%(%x%x)", function(hex)
    return string.char(tonumber(hex, 16))
  end)
  return path ~= "" and path or nil
end

function M.block_cwd(block_id)
  if not block_id then return nil end
  local res = rex.block.call(M.TERMINAL, "pwd", { block_id = block_id })
  local path = res and M.decode_file_url(res.pwd)
  if path then return path end
  local proc = rex.block.call(M.TERMINAL, "process", { block_id = block_id })
  if proc and proc.foreground and proc.foreground.cwd and proc.foreground.cwd ~= "" then
    return proc.foreground.cwd
  end
  return nil
end

function M.active_window(view)
  if not view or not view.windows then return nil end
  for _, w in ipairs(view.windows) do
    if w.window_id == view.active_window_id then return w end
  end
  return view.windows[1]
end

function M.first_tiled_block_id(win)
  if not win or not win.layers then return nil end
  for _, layer in ipairs(win.layers) do
    if layer.kind == "tiled" and layer.blocks and layer.blocks[1] then
      return layer.blocks[1].block_id
    end
  end
  return nil
end

return M
