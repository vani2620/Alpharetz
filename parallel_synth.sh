#!/bin/bash
for top in alpharetz_uart_top cpu_core_top spi_top; do
    vivado -mode batch -source synth_one.tcl -tclargs $top &
done
wait
echo "All synthesis jobs complete"
