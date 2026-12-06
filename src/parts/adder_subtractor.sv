/*
 *Author: vani2620
 *Date created: 30012025
 */


`default_nettype none
// verilog_lint: waive-start line-length
// verilog_lint: waive-start parameter-name-style

module adder_subtractor #(
    parameter int DATA_WIDTH = 16
)(
    input wire mode,

    input wire [DATA_WIDTH-1:0] arg_a,
    input wire [DATA_WIDTH-1:0] arg_b,
    input wire carry_in,

    output wire [DATA_WIDTH-1:0] sum,
    output wire carry_out,
    output wire overflow
);

wire [DATA_WIDTH:0] zext_arg_a = {1'b0, arg_a};
wire [DATA_WIDTH:0] zext_arg_b = {1'b0, arg_b};
wire [DATA_WIDTH:0] zext_carry_in = {{DATA_WIDTH{1'b0}}, carry_in};
wire [DATA_WIDTH:0] result = mode ? (zext_arg_a - zext_arg_b - zext_carry_in) :
                                     (zext_arg_a + zext_arg_b + zext_carry_in);

wire msb_a = arg_a[DATA_WIDTH-1];
wire msb_b = arg_b[DATA_WIDTH-1];
wire msb_r = result[DATA_WIDTH-1];
assign overflow = mode ? (msb_a != msb_b) && (msb_r != msb_a)
                       : (msb_a == msb_b) && (msb_r != msb_a);

assign {carry_out, sum} = result;

endmodule

`default_nettype wire
