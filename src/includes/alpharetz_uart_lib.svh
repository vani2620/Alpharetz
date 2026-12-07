/*
 *Author: vani2620
 *Date created: 24012025
*/

// verilog_lint: waive-start macro-name-style
// verilog_lint: waive-start parameter-name-style

`ifndef alpharetz_uart_lib
`define alpharetz_uart_lib
parameter int UART_DATA_WIDTH = 8; // Width of data word
parameter int MAIN_CLK = 100_000_000; // FPGA clock
parameter int UART_FIFO_DEPTH = 128;
parameter bit UART_PARITY_EN = 1'b0;
`ifdef SIMULATION
    parameter int UART_CLK_RATIO = 16;
`else
    parameter shortint UART_BAUD_RATE = 9600;
    parameter int UART_CLK_RATIO = $floor(MAIN_CLK/UART_BAUD_RATE);
`endif
`endif
