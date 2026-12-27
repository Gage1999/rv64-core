#!/bin/bash
# Synthesize rv64_asic_top with Design Compiler, output in $BUILD/syn/<period>ns
# Needs SAED32_LIB, the lib folder of the SAED32 EDK
# Optional: PERIOD in ns, CORNER, VT as a list such as rvt,lvt, and BUILD

set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
: "${SAED32_LIB:?set SAED32_LIB in config.mk to the lib folder of the SAED32 EDK}"
export SAED32_LIB
export PERIOD=${PERIOD:-2.0}
# The SRAM macros have no 0.75 V corner: the cells must use 0.95 V to match them
export CORNER=${CORNER:-ss0p95v125c}
export VT=${VT:-rvt,lvt,hvt}
export RTL_DIR=$repo/rtl
export OUT_DIR=$(realpath -m "${BUILD:-$repo/build}")/syn/${PERIOD}ns

mkdir -p "$OUT_DIR"
cd "$OUT_DIR"
echo "period $PERIOD ns, corner $CORNER, VT $VT, output in $OUT_DIR"
dc_shell -f "$repo/syn/syn.tcl" | tee syn.log
