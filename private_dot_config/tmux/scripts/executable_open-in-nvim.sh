#!/bin/bash
# Open FILE... in the nvim pane of the active Rex or tmux session, or start nvim
# for the project when there is none. Used by Raycast (Finder) and yazi.

export PATH="/opt/homebrew/bin:$HOME/.local/bin:$PATH"
REX_BIN_DIR="$HOME/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS"
[ -d "$REX_BIN_DIR" ] && export PATH="$REX_BIN_DIR:$PATH"

files=("$@")
[ ${#files[@]} -eq 0 ] && { echo "usage: open-in-nvim.sh FILE..." >&2; exit 1; }

find_nvim_socket() {
  local root_pid="$1"
  local pids="$root_pid $(pgrep -P "$root_pid" 2>/dev/null)"
  local p sock
  for p in $pids; do pids="$pids $(pgrep -P "$p" 2>/dev/null)"; done
  for p in $pids; do
    sock=$(ls "${TMPDIR:-$(getconf DARWIN_USER_TEMP_DIR)}"nvim."$USER"/*/nvim."$p".0 2>/dev/null | head -1)
    if [ -n "$sock" ] && nvim --server "$sock" --remote-expr 1 >/dev/null 2>&1 </dev/null; then
      printf '%s\n' "$sock"
      return 0
    fi
  done
  return 1
}

project_dir_and_name() {
  local dir="${files[0]}"
  [ -d "$dir" ] || dir="$(dirname "$dir")"
  dir="$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null || echo "$dir")"
  local name
  name=$(sesh list -c -j 2>/dev/null | jq -r --arg d "$dir" 'first(.[] | select(.Path == $d) | .Name) // empty')
  [ -n "$name" ] || name="$(basename "$dir" | tr '.:' '__')"
  printf '%s\t%s\n' "$dir" "$name"
}

open_in_rex() {
  local found session_id block_id pid sock
  found=$(rex do -e '
    local res = rex.call("session.list")
    if not res or not res.sessions then return end
    for _, s in ipairs(res.sessions) do
      local view = rex.session.view({ session_id = s.session_id })
      if view and view.windows then
        for _, w in ipairs(view.windows) do
          if w.layers then
            for _, layer in ipairs(w.layers) do
              if layer.blocks then
                for _, b in ipairs(layer.blocks) do
                  local proc = rex.block.call("com.superlogical.terminal", "process", {
                    session_id = s.session_id,
                    block_id = b.block_id,
                  })
                  local fg = proc and proc.foreground
                  if fg and ((fg.name or ""):match("^n?vim") or ((fg.argv0 or ""):match("[^/]*$") or ""):match("^n?vim")) then
                    print(s.session_id .. "\t" .. b.block_id .. "\t" .. tostring(fg.pid or ""))
                    return
                  end
                end
              end
            end
          end
        end
      end
    end
  ' 2>/dev/null | head -1)

  if [ -n "$found" ]; then
    IFS=$'\t' read -r session_id block_id pid <<<"$found"
    if [ -n "$pid" ] && sock=$(find_nvim_socket "$pid"); then
      nvim --server "$sock" --remote "${files[@]}"
      rex focus -s "$session_id" -b "$block_id" >/dev/null 2>&1 || true
      open -a Rex
      exit 0
    fi
  fi

  local dir name existing_sid
  IFS=$'\t' read -r dir name <<<"$(project_dir_and_name)"
  existing_sid=$(rex ls --json 2>/dev/null | jq -r --arg n "$name" 'first(.sessions[] | select(.label == $n) | .session_id) // empty')
  if [ -n "$existing_sid" ]; then
    rex run -s "$existing_sid" --cwd "$dir" -- nvim "${files[@]}" >/dev/null 2>&1 || true
  else
    rex new "$name" --cwd "$dir" -- nvim "${files[@]}" >/dev/null 2>&1 || true
  fi
  open -a Rex
  exit 0
}

open_in_tmux() {
  # nvim pane in the attached session: active window/pane first, then most recent activity
  local pane pane_id pane_pid sock
  pane=$(tmux list-panes -a -f '#{&&:#{session_attached},#{==:#{pane_current_command},nvim}}' \
    -F '#{window_active}#{pane_active} #{window_activity} #{pane_id} #{pane_pid}' 2>/dev/null | sort -r | head -1)

  if [ -n "$pane" ]; then
    read -r _ _ pane_id pane_pid <<<"$pane"
    if sock=$(find_nvim_socket "$pane_pid"); then
      nvim --server "$sock" --remote "${files[@]}"
      tmux switch-client -t "$pane_id"
      open -a Ghostty
      exit 0
    fi
  fi

  local dir name target
  IFS=$'\t' read -r dir name <<<"$(project_dir_and_name)"

  # Typed into a shell like sesh's startup_command, so quitting nvim leaves the pane open
  if tmux has-session -t "=$name" 2>/dev/null; then
    target=$(tmux new-window -P -F '#{pane_id}' -t "=$name:" -c "$dir")
  else
    target=$(tmux new-session -d -P -F '#{pane_id}' -s "$name" -c "$dir")
  fi
  tmux send-keys -t "$target" "nvim $(printf '%q ' "${files[@]}")" Enter

  if [ -n "$(tmux list-clients 2>/dev/null)" ]; then
    tmux switch-client -t "$target"
    open -a Ghostty
  else
    open -na Ghostty --args -e tmux attach -t "$target"
  fi
}

# Pick Rex when inside Rex (without tmux) or when invoked externally while Rex.app is running.
if [ -n "${REX_BLOCK:-}" ] && [ -z "${TMUX:-}" ]; then
  open_in_rex
elif [ -n "${TMUX:-}" ]; then
  open_in_tmux
elif pgrep -x Rex >/dev/null 2>&1 && command -v rex >/dev/null 2>&1; then
  open_in_rex
else
  open_in_tmux
fi
