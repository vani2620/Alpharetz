/*
 *Author: vani2620
 *Date created: 20261204
*/

`ifndef alpharetz_axi5_lib
`define alpharetz_axi5_lib
parameter int AXI_DATA_WIDTH = 16;
parameter int AXI_ADDR_WIDTH = 16;
parameter int AXI_BYTE_WIDTH = AXI_DATA_WIDTH/8;
parameter int AXI_ID_WIDTH = 1; // Only 1 outstanding transaction allowed
parameter int AXI_SIZE_WIDTH = 3;
parameter logic [AXI_SIZE_WIDTH-1:0] AXI_TX_SIZE = AXI_SIZE_WIDTH'($clog2(AXI_BYTE_WIDTH));
`endif


