#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if ! command -v iverilog >/dev/null || ! command -v vvp >/dev/null; then
  echo "Install Icarus Verilog (iverilog, vvp) to run the tests" >&2
  exit 2
fi
tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT
for module in line_search mecanum_mix motor_driver gamepad_mode_control controller_cdc pad_decode; do
  case "$module" in
    motor_driver) source_file="src/motor_4_banh_doc_lap.v";;
    gamepad_mode_control) source_file="src/gamepad_mode_control.v src/mecanum_mix.v";;
    *) source_file="src/${module}.v";;
  esac
  # Word-splitting is intentional for test benches needing extra source files.
  read -r -a sources <<< "$source_file"
  iverilog -g2012 -s "tb_${module}" -o "$tmp_dir/${module}.vvp" "sim/tb_${module}.v" "${sources[@]}"
  vvp "$tmp_dir/${module}.vvp"
done
