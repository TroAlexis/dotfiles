return {
  {
    "folke/snacks.nvim",
    opts = function()
      -- ponytail: local fix for https://github.com/folke/snacks.nvim/issues/2896
      -- drop once #2918/#2964 land upstream.
      -- A placement whose buffer leaves every window gets hidden, and nothing un-hides it
      -- on return, so the image comes back blank after switching files.
      -- Scheduled: placement loads snacks.image, which snapshots its config on load; requiring it
      -- here (before Snacks.setup) froze image opts at the defaults.
      vim.schedule(function()
        if not (Snacks and Snacks.image) then
          return
        end
        local P = require("snacks.image.placement")
        local update = P.update
        P.update = function(self)
          local away = #self:wins() == 0
          if not away and self._away then
            self.hidden = false
          end
          self._away = away
          return update(self)
        end
      end)
    end,
  },
  {
    "folke/snacks.nvim",
    keys = {
      {
        "<leader>sU",
        function()
          local root = vim.fn.systemlist("git rev-parse --show-toplevel")[1]
          if vim.v.shell_error ~= 0 then
            return vim.notify("not a git repo", vim.log.levels.WARN)
          end
          local files = vim.fn.systemlist(
            "cd "
              .. vim.fn.shellescape(root)
              .. " && { git diff --name-only --diff-filter=d HEAD; git ls-files --others --exclude-standard; } | sort -u"
          )
          if #files == 0 then
            return vim.notify("no uncommitted files", vim.log.levels.INFO)
          end
          Snacks.picker.grep({ cwd = root, dirs = files, title = "Grep (uncommitted)" })
        end,
        desc = "Grep (uncommitted files)",
      },
    },
    opts = {
      image = {
        enabled = true,
        -- Obsidian vault: ![[x.jpeg]] lives in <vault>/attachments, not next to the note
        resolve = function(file, src)
          local root = vim.fs.root(file, ".obsidian")
          local path = root and root .. "/attachments/" .. vim.trim(src)
          if path and vim.uv.fs_stat(path) then
            return path
          end
        end,
      },
      -- snacks derives lazygit's accent from MatchParen's fg, but Material's
      -- MATCHED_BRACE_ATTRIBUTES tints only the background, leaving nothing to
      -- derive. UiAccent is the palette's dedicated "active thing" colour.
      lazygit = {
        theme = {
          activeBorderColor = { fg = "UiAccent", bold = true },
          searchingActiveBorderColor = { fg = "UiAccent", bold = true },
        },
      },
      dashboard = {
        preset = {
          header = [[
                 ⠀⠀⠀⢀⣴⣆⠀⠀⠀⠀⠀⠀⠀⠀⣦⡀⠀⠀⠀                    
                 ⠀⢀⣴⡻⣜⣿⣧⡀⠀⠀⠀⠀⠀⠀⣿⣿⣦⡀⠀                    
                 ⠰⣉⢶⡹⣎⣿⣿⣷⡀⠀⠀⠀⠀⠀⣿⣿⣿⣿⣦                    
                 ⠰⡡⢆⠻⣜⣿⣿⣿⣿⣄⠀⠀⠀⠀⣿⣿⣿⣿⣿                    
                 ⠰⡑⢎⡱⣉⣿⣿⣿⣿⣿⣦⠀⠀⠀⣿⣿⣿⣿⣿                    
                 ⠰⣉⠦⡑⢦⠈⢿⣿⣿⣿⣿⣧⡀⠀⣿⣿⣿⣿⣿                    
                 ⠰⡡⢎⡱⢢⠀⠈⢻⣿⣿⣿⣿⣷⡄⣿⣿⣿⣿⣿                    
                 ⠰⡑⢎⡔⢣⠀⠀⠀⠹⣿⣿⣿⣿⣿⢻⣿⣿⣿⣿                    
                 ⠰⣉⠖⣌⢣⠀⠀⠀⠀⠘⣿⣿⣿⣿⢣⡟⣿⣿⣿                    
                 ⠰⣡⠚⡤⢣⠀⠀⠀⠀⠀⠈⢿⣿⣿⢣⡟⡼⢿⠟                    
                 ⠀⠀⠫⡔⢣⠀⠀⠀⠀⠀⠀⠀⢻⣿⢣⡟⠝⠁⠀                    
                 ⠀⠀⠀⠈⠣⠀⠀⠀⠀⠀⠀⠀⠀⠹⡷⠁⠀⠀⠀                    
 ⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣀⣀⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠿⠿⠇⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⢠⡀⢀⣠⣤⣤⣀⠀⠀⠀⠀⢀⣠⣤⣤⣀⠀⠀⠀⠀⢀⣠⣤⣤⣄⡀⠀⢲⣶⣦⠀⠀⠀⠀⢠⣶⣶⠂⣤⣤⡄⠀⣤⣤⢀⣤⣶⣶⣄⠀⣠⣴⣶⣦⣄⠀
⢸⡷⠋⠀⠀⠀⠙⣧⠀⠀⣴⠋⠀⠀⠀⠈⢳⡄⠀⣴⠏⠁⠀⠀⠈⠹⣦⠈⢿⣿⣇⠀⠀⠀⣾⣿⠇⠀⣿⣿⡇⠀⣿⣿⡟⠋⠉⢻⣿⣾⡟⠉⠙⢻⣿⣧
⢸⡇⠀⠀⠀⠀⠀⣿⠀⢸⣧⣤⣤⣤⣤⣤⣤⡇⢰⡏⠀⠀⠀⠀⠀⠀⢹⡇⠘⣿⣿⡄⠀⣼⣿⡟⠀⠀⣿⣿⡇⠀⣿⣿⡇⠀⠀⢸⣿⣿⠀⠀⠀⢸⣿⣿
⢸⡇⠀⠀⠀⠀⠀⣿⠀⢸⡇⠀⠀⠀⠀⠀⠀⠀⢸⡇⠀⠀⠀⠀⠀⠀⢸⡇⠀⠸⣿⣷⢰⣿⡿⠀⠀⠀⣿⣿⡇⠀⣿⣿⡇⠀⠀⢸⣿⣿⠀⠀⠀⢸⣿⣿
⢸⡇⠀⠀⠀⠀⠀⣿⠀⠈⢷⡀⠀⠀⠀⠀⢀⡀⠀⢿⡀⠀⠀⠀⠀⢠⡿⠁⠀⠀⢻⣿⣿⣿⠃⠀⠀⠀⣿⣿⡇⠀⣿⣿⡇⠀⠀⢸⣿⣿⠀⠀⠀⢸⣿⣿
⠸⠇⠀⠀⠀⠀⠀⠿⠀⠀⠀⠙⠳⠶⠶⠞⠋⠁⠀⠀⠙⠲⠶⠶⠞⠋⠀⠀⠀⠀⠀⠛⠛⠃⠀⠀⠀⠀⠛⠛⠃⠀⠛⠛⠃⠀⠀⠘⠛⠛⠀⠀⠀⠘⠛⠛
          ]],
        },
        sections = {
          { section = "header" },
          { icon = " ", title = "Keymaps", section = "keys", indent = 2, padding = 1 },
          { icon = " ", title = "Recent Files", section = "recent_files", indent = 2, padding = 1 },
          { icon = " ", title = "Projects", section = "projects", indent = 2, padding = 1 },
          { section = "startup" },
        },
      },
      picker = {
        formatters = {
          file = {
            filename_first = true,
            min_width = 80,
          },
        },
        sources = {
          explorer = {
            hidden = true,
            actions = {
              focus_editor = function(picker)
                picker:norm(function()
                  vim.api.nvim_set_current_win(picker.main)
                end)
              end,
            },
            win = {
              list = { keys = { ["<Esc>"] = "focus_editor" } },
              input = { keys = { ["<Esc>"] = { "focus_editor", mode = { "n", "i" } } } },
            },
          },
          files = { hidden = true },
          grep = { hidden = true },
          git_log_file = {
            actions = {
              git_restore_file = function(picker, item)
                picker:close()
                local out = vim.fn.system({ "git", "-C", item.cwd, "restore", "-s", item.commit, "--", item.file })
                if vim.v.shell_error ~= 0 then
                  return vim.notify(out, vim.log.levels.ERROR)
                end
                vim.cmd("checktime")
                vim.notify(("Restored %s from %s"):format(vim.fn.fnamemodify(item.file, ":t"), item.commit))
              end,
            },
            win = { input = { keys = { ["<C-r>"] = { "git_restore_file", mode = { "n", "i" } } } } },
          },
        },
      },
    },
  },
}
