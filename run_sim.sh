#!/bin/bash

# 1. Generate the timestamp
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
COMPILE_LOG="compile_${TIMESTAMP}.log"
SIM_LOG="sim_${TIMESTAMP}.log"
WAVE_FILE="uart_waveform_${TIMESTAMP}.vcd"

echo "=================================================="
echo "Starting compilation at ${TIMESTAMP}..."
echo "Logs will be saved to: $COMPILE_LOG"

# 2. Run Verilator compilation and redirect stdout/stderr to the compile log
~/lib/oss-cad-suite/bin/verilator --binary --timing -Wno-fatal --timescale 1ns/1ps \
    -f uart_sim.f \
    --top-module alpharetz_uart_tb \
    --Mdir obj_dir \
    --trace \
    +define+WAVE_FILE=\"${WAVE_FILE}\" > $COMPILE_LOG 2>&1

# Check if compilation failed
if [ $? -ne 0 ]; then
    echo "[ERROR] Compilation failed! Check $COMPILE_LOG for details."
    exit 1
fi
echo "[SUCCESS] Compilation successful."

# 3. Run the simulation and redirect stdout/stderr to the sim log
echo "=================================================="
echo "Starting simulation..."
./obj_dir/Valpharetz_uart_tb > $SIM_LOG 2>&1

# Check if simulation passed
if [ $? -ne 0 ]; then
    echo "[ERROR] Simulation failed or assertions triggered! Check $SIM_LOG for details."
    echo "        Waveform saved as: $WAVE_FILE"
else
    echo "[SUCCESS] Simulation passed! All tests successful."
    echo "          Log: $SIM_LOG"
    echo "          Waveform: $WAVE_FILE"
fi
echo "=================================================="
# Optional: Automatically open GTKWave if you pass the -w flag
if [ "$1" == "-w" ]; then
    ~/lib/oss-cad-suite/bin/gtkwave "${WAVE_FILE}" &
fi