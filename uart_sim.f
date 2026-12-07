// uart_sim.f
+incdir+src/includes/
+define+SIMULATION


src/bus/axi5_lite_if.sv

src/parts/clock_divider.sv
src/parts/fifo_queue.sv

src/bus/axi5_lite_subordinate.sv

src/io/uart/alpharetz_uart_csr.sv
src/io/uart/alpharetz_uart_tx.sv
src/io/uart/alpharetz_uart_rx.sv
src/io/uart/alpharetz_uart.sv

tb/io/alpharetz_uart_tb.sv
