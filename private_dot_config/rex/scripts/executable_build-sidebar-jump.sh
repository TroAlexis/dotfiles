#!/usr/bin/env bash
set -euo pipefail

SRC="${HOME}/.config/rex/scripts/sidebar-jump.swift"
OUT_DIR="${HOME}/.local/share/rex/bin"
OUT="${OUT_DIR}/rex-sidebar-jump"

mkdir -p "${OUT_DIR}"

pick_sdk() {
  if [[ -n "${SDKROOT:-}" && -d "${SDKROOT}" ]]; then
    echo "${SDKROOT}"
    return 0
  fi

  local candidates=()
  local default_sdk
  if default_sdk="$(xcrun --show-sdk-path 2>/dev/null)" && [[ -d "${default_sdk}" ]]; then
    candidates+=("${default_sdk}")
  fi

  local clt_dir="/Library/Developer/CommandLineTools/SDKs"
  if [[ -d "${clt_dir}/MacOSX.sdk" ]]; then
    candidates+=("${clt_dir}/MacOSX.sdk")
  fi
  for d in "${clt_dir}"/MacOSX*.sdk; do
    [[ -d "${d}" ]] && candidates+=("${d}")
  done

  for sdk in "${candidates[@]}"; do
    if printf 'import Cocoa\n' | swiftc -sdk "${sdk}" -typecheck - >/dev/null 2>&1; then
      echo "${sdk}"
      return 0
    fi
  done

  echo "error: no compatible macOS SDK found for swiftc ($(swiftc --version | head -n1))" >&2
  return 1
}

SDK="$(pick_sdk)"
echo "Building rex-sidebar-jump with SDK: ${SDK}"
swiftc -sdk "${SDK}" -O "${SRC}" -o "${OUT}"
chmod +x "${OUT}"
echo "Built: ${OUT}"
