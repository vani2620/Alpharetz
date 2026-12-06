/*
 *Author: vani2620
 *Date created: 08012025
 */

`include "alpharetz_spi_lib.svh"
`default_nettype none
// verilog_lint: waive-start line-length
// verilog_lint: waive-start parameter-name-style

module alpharetz_spi_config (
    input wire sys_clk,
    input wire sys_clk_en,
    input wire sync_rst,

    input wire configure,

    input wire cpol_in,
    input wire cpha,
    input wire p_clk_start_pol,

    output reg cpol_out,
    output reg update_on_first_edge // if 0, updates one clock edge AFTER
                                    // first edge of p_clk
    
);

endmodule
`default_nettype wire
