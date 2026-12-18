-- ~/.config/rex/integrations.lua
-- sesh and workmux integrations for Rex (requires Settings > General > Remote Control).

local util = require("util")
local popups = require("popups")

local HOME = os.getenv("HOME") or ""
local REX_BIN_DIR = HOME .. "/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS"
local EXEC_PATH = HOME .. "/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:" .. REX_BIN_DIR

-- --- sesh ---

rex.action({
  name = "sesh_pick",
  title = "Sesh: Pick Session",
  category = "Sessions",
  keywords = "sesh session project zoxide",
  run = function(ctx)
    popups.open_floating(ctx, {
      bounds = { 0.1, 0.1, 0.8, 0.8 },
      command = { "env", "SESH_REX_CLIENT=" .. (ctx.client_id or ""), "/opt/homebrew/bin/sesh", "picker", "-i" },
    })
  end,
})

rex.action({
  name = "sesh_last",
  title = "Sesh: Last Session",
  category = "Sessions",
  keywords = "sesh previous last session",
  run = function(ctx)
    local r, err = rex.exec({ "/opt/homebrew/bin/sesh", "last" }, {
      env = {
        HOME = HOME,
        PATH = EXEC_PATH,
        REX_BLOCK = ctx.block_id or "rex",
        SESH_REX_CLIENT = ctx.client_id or "",
      },
      timeout = 10,
    })
    if not r then error(err or "sesh last failed", 0) end
    if not r.ok then error(r.stderr ~= "" and r.stderr or "sesh last failed", 0) end
  end,
})

-- --- workmux ---

local WORKMUX_SCRIPT = HOME .. "/.config/tmux/scripts/workmux.sh"
local SIDEBAR_JUMP_BIN = HOME .. "/.local/share/rex/bin/rex-sidebar-jump"

-- --- sidebar-jump ---

rex.action({
  name = "sidebar_jump",
  title = "Sidebar: Quick Jump",
  category = "Navigation",
  keywords = "sidebar jump session window tab activity hint",
  run = function()
    local h, err = rex.exec.start({ SIDEBAR_JUMP_BIN }, {
      detach = true,
      stdout = false,
      stderr = false,
    })
    if not h then
      error((err or "failed to launch rex-sidebar-jump") .. " (build with ~/.config/rex/scripts/build-sidebar-jump.sh)", 0)
    end
  end,
})

rex.action({
  name = "workmux_dashboard",
  title = "Workmux: Dashboard",
  category = "Workmux",
  keywords = "workmux agent dashboard worktree",
  run = function(ctx)
    popups.toggle_floating(ctx, {
      label = "popup:workmux-dashboard",
      bounds = { 0.05, 0.05, 0.9, 0.9 },
      command = { "workmux", "dashboard" },
    })
  end,
})

rex.action({
  name = "workmux_sidebar",
  title = "Workmux: Toggle Sidebar",
  category = "Workmux",
  keywords = "workmux agent sidebar worktree",
  run = function(ctx)
    local r, err = rex.exec({ HOME .. "/.local/bin/workmux", "sidebar", "--session" }, {
      cwd = util.block_cwd(ctx.block_id),
      env = {
        HOME = HOME,
        PATH = EXEC_PATH,
        REX_BLOCK = ctx.block_id or "",
        REX_SESSION = ctx.session_id or "",
        REX_SERVER = os.getenv("REX_SERVER") or ("unix://" .. HOME .. "/Library/Application Support/rex/server.sock"),
      },
      timeout = 10,
    })
    if not r then error(err or "workmux sidebar failed", 0) end
    if not r.ok then error(r.stderr ~= "" and r.stderr or "workmux sidebar failed", 0) end
  end,
})

local workmux_popups = {
  { name = "workmux_add", title = "Workmux: Add Worktree", action = "add", bounds = { 0.1, 0.4, 0.8, 0.2 } },
  { name = "workmux_branch", title = "Workmux: Add w/ Branch", action = "branch", bounds = { 0.1, 0.2, 0.8, 0.6 } },
  { name = "workmux_prompt", title = "Workmux: Add w/ Prompt", action = "prompt", bounds = { 0.1, 0.4, 0.8, 0.2 } },
  { name = "workmux_open", title = "Workmux: Open Worktree", action = "open", bounds = { 0.1, 0.2, 0.8, 0.6 } },
  { name = "workmux_close", title = "Workmux: Close Worktree Tab", action = "close", bounds = { 0.1, 0.2, 0.8, 0.6 } },
  { name = "workmux_remove", title = "Workmux: Remove Worktree", action = "remove", bounds = { 0.1, 0.2, 0.8, 0.6 } },
}

for _, w in ipairs(workmux_popups) do
  rex.action({
    name = w.name,
    title = w.title,
    category = "Workmux",
    keywords = "workmux git worktree " .. w.action,
    run = function(ctx)
      popups.open_floating(ctx, {
        command = { WORKMUX_SCRIPT, w.action },
        bounds = w.bounds,
        cwd = util.block_cwd(ctx.block_id),
      })
    end,
  })
end
