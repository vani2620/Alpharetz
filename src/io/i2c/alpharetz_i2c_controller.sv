/*
 *Author: vani2620
 *Date created: 06022025
 */

`default_nettype none

module alpharetz_i2c_controller (
    input wire sys_clk,
    input wire sync_rst_n,
    input wire sys_clk_en,

    input wire tx,
    input wire [15:0] clock_ratio,

    input wire [6:0] p_addr,
    input wire [7:0] tx_data,

    inout wire pck,
    inout wire pda
);

clock_divider i2c_clk_div (
    .clk_in(sys_clk),
    .clk_en(sys_clk_en),
    .sync_rst_n(sync_rst_n),

    .clk_divisor(clock_ratio),
    .default_cpol(1'b1),
    .start_polarity(1'b1),
    .end_polarity(1'b1),
    .start_clk(),
    .stop_clk(),
    .clk_out(),
    .first_center(),
    .first_edge(),
    .second_center(),
    .second_edge()
);

endmodule
`default_nettype wire
