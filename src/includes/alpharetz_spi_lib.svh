/*
 *Author: vani2620
 *Date created: 08012025
*/

// verilog_lint: waive-start macro-name-style
// verilog_lint: waive-start parameter-name-style

`ifndef spi_lib
`define spi_lib
parameter int MAX_SPI_DATA_WIDTH = 32;
parameter int CHIP_CNT = 8;
localparam int C_ADDR_WIDTH = $clog2(CHIP_CNT);
parameter bit CPOL = 0;
parameter bit CPHA = 0;
parameter int SPI_FIFO_WIDTH = 128;
`endif
