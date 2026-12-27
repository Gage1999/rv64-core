#!/bin/bash
# Run LibreLane in Docker on the synthesis top: run.sh sta | pnr
# sta stops after synthesis and the timing estimate, pnr runs through to GDS and signoff
# Needs PDK_ROOT, BUILD and LIBRELANE_IMAGE in the environment, normally set by make

set -euo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd)
mode=${1:?usage: run.sh sta|pnr}
: "${PDK_ROOT:?set PDK_ROOT to the folder that holds sky130A}"
: "${LIBRELANE_IMAGE:?set LIBRELANE_IMAGE}"
: "${BUILD:?set BUILD to the output folder}"

case "$mode" in
  sta) extra=(--to OpenROAD.STAPrePNR) ;;
  pnr) extra=() ;;
  *) echo "usage: run.sh sta|pnr" >&2; exit 2 ;;
esac

run_dir=$(realpath -m "$BUILD")/sky130/$mode
rm -rf "$run_dir/run"
mkdir -p "$run_dir/run"
# LibreLane reads the sources in order, so they come from the shared list and not a glob
{
  echo "VERILOG_FILES:"
  sed -E '/^\/\/|^[[:space:]]*$/d' "$repo/rtl/files.f" | sed "s|^|  - $repo/rtl/|"
} > "$run_dir/files.yaml"
echo "sky130 $mode, output in $run_dir"
docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp -e PDK_ROOT=/pdk \
  -v "$repo:$repo:ro" -v "$PDK_ROOT:/pdk" -v "$run_dir:$run_dir" -w "$run_dir" \
  "$LIBRELANE_IMAGE" librelane --pdk sky130A --design-dir "$repo/pnr/sky130" \
  --force-run-dir "$run_dir/run" ${extra[@]+"${extra[@]}"} "$repo/pnr/sky130/config.yaml" "$run_dir/files.yaml" \
  2>&1 | tee "$run_dir/flow.log" | grep -vE '^\s*$' | tail -40
