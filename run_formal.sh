#!/bin/bash

# Usage: run_formal.sh <sby_file> [task] [--wave]
#   task: optional; if omitted, sby uses the .sby file's implicit/explicit task
#   --wave: open counterexample trace in gtkwave on failure
#
# Log/outdir are named after the .sby basename only — no task suffix.
# This assumes each .sby has a single task (e.g. clock_divider_prove.sby
# has [tasks] prove). For multi-task .sby files, rename the file to
# disambiguate runs.

SBY_FILE=""
TASK=""
OPEN_WAVE=false

for arg in "$@"; do
    case "$arg" in
        --wave|-w)              OPEN_WAVE=true ;;
        *.sby)                  SBY_FILE="$arg" ;;
        prove|cover|bmc|live)   TASK="$arg" ;;
        -h|--help)
            echo "Usage: $0 <path_to_sby_file> [task] [--wave]"
            echo "  task: prove, cover, bmc, live (optional)"
            echo "  --wave: open counterexample trace in gtkwave"
            exit 0
            ;;
        *)
            echo "Unknown argument: $arg"
            echo "Usage: $0 <path_to_sby_file> [task] [--wave]"
            exit 1
            ;;
    esac
done

if [ -z "$SBY_FILE" ]; then
    echo "Usage: $0 <path_to_sby_file> [task] [--wave]"
    exit 1
fi

TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
BASE_NAME=$(basename "$SBY_FILE" .sby)
LOG_FILE="formal_${BASE_NAME}_${TIMESTAMP}.log"
OUT_DIR="formal/${BASE_NAME}_out"

echo "=================================================="
echo "Starting formal verification: $SBY_FILE"
echo "Task: ${TASK:-<implicit>}"
echo "Output directory: $OUT_DIR"
echo "Log file: $LOG_FILE"
echo "=================================================="

if [ -z "$TASK" ]; then
    sby -d "$OUT_DIR" "$SBY_FILE" -f 2>&1 | tee "$LOG_FILE"
else
    sby -d "$OUT_DIR" "$SBY_FILE" "$TASK" -f 2>&1 | tee "$LOG_FILE"
fi

SBY_STATUS=${PIPESTATUS[0]}

echo "=================================================="
if [ $SBY_STATUS -eq 0 ]; then
    echo "[SUCCESS] Verification PASSED."
    echo "Log saved to: $LOG_FILE"
else
    echo "[FAILURE] Verification FAILED or ERRORED."
    echo "Check $LOG_FILE for details."

    if [ "$OPEN_WAVE" = true ]; then
        TRACE_FILE=""
        if [ -f "$OUT_DIR/engine_0/trace_induct.vcd" ]; then
            TRACE_FILE="$OUT_DIR/engine_0/trace_induct.vcd"
        elif [ -f "$OUT_DIR/engine_0/trace.vcd" ]; then
            TRACE_FILE="$OUT_DIR/engine_0/trace.vcd"
        fi

        if [ -n "$TRACE_FILE" ]; then
            echo "[WAVE] Opening counterexample trace: $TRACE_FILE"
            gtkwave "$TRACE_FILE" &
        else
            echo "[WARN] No waveform trace found in $OUT_DIR/engine_0/"
        fi
    else
        if [ -f "$OUT_DIR/engine_0/trace.vcd" ]; then
            echo "Counterexample trace: $OUT_DIR/engine_0/trace.vcd"
        fi
    fi
fi
echo "=================================================="

exit $SBY_STATUS