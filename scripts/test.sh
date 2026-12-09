#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-$(command -v godot || echo /home/binia/Apps/godot-4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64)}"

run_suite() {
  local fps="$1"
  echo "=== Running headless test suite (--fixed-fps ${fps}) ==="
  local out=""
  local status=0
  out="$("${GODOT_BIN}" --headless --path "${ROOT_DIR}/game" --fixed-fps "${fps}" --script res://tests/run_tests.gd 2>&1)" || status=$?
  echo "${out}"
  if [ "${status}" -ne 0 ]; then
    echo "Godot exited with status ${status} at --fixed-fps ${fps}" >&2
    return 1
  fi
  if echo "${out}" | grep -qE '^(FAIL )|SCRIPT ERROR|Parse Error|ERROR:'; then
    echo "Test suite failed at --fixed-fps ${fps}" >&2
    return 1
  fi
  if ! echo "${out}" | grep -q 'ALL TESTS PASSED'; then
    echo "Test suite did not print ALL TESTS PASSED at --fixed-fps ${fps}" >&2
    return 1
  fi
}

run_suite 60
run_suite 20
