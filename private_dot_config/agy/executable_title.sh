#!/bin/sh
set -eu

data=$(cat)
title=$(printf '%s' "$data" | jq -r '.conversation_title // empty')
cwd=$(printf '%s' "$data" | jq -r '.workspace.project_dir // .cwd // empty')
dir=$(basename "${cwd:-$PWD}")

if [ -n "$title" ]; then
  printf 'Antigravity - %s - %s\n' "$title" "$dir"
else
  printf 'Antigravity - %s\n' "$dir"
fi
