/*
 *Author: vani2620
 *Date created: 10022025
 */

`default_nettype none

module bin2bcd #(
    parameter int DATA_WIDTH = 8,
    parameter int BCD_WIDTH = ((DATA_WIDTH + 4*(DATA_WIDTH/3))-1)
)(
    input wire clk,
    input wire sync_rst,

    input wire [DATA_WIDTH-1:0] data_in,
    input wire data_valid,

    output reg [BCD_WIDTH-1:0] bcd_out
);



endmodule

`default_nettype wire
