/*
 *Author: vani2620
 *Date created: 27012025
*/

`default_nettype none
// verilog_lint: waive-start line-length
// verilog_lint: waive-start parameter-name-style

module fifo_queue #(
    parameter int FIFO_DATA_WIDTH = 16,
    parameter int FIFO_DEPTH = 128
)(
    input wire clk,
    input wire clk_en,
    input wire sync_rst_n,

    input wire wr_en,
    input wire [FIFO_DATA_WIDTH-1:0] data_in,

    input wire rd_en,

    output reg [FIFO_DATA_WIDTH-1:0] data_out,
    output reg full,
    output reg empty
);

localparam int PTR_WIDTH = $clog2(FIFO_DEPTH);
reg [FIFO_DATA_WIDTH-1:0] fifo_queue [FIFO_DEPTH];

reg [PTR_WIDTH:0] wr_ptr, rd_ptr;
wire empty_msb_cmp = wr_ptr[PTR_WIDTH] ^ rd_ptr[PTR_WIDTH];
wire low_empty_chk = wr_ptr[PTR_WIDTH-1:0] == rd_ptr[PTR_WIDTH-1:0];
wire full_chk = low_empty_chk && empty_msb_cmp;
wire empty_chk = low_empty_chk && !empty_msb_cmp;

wire wr_chk = clk_en && wr_en && !full_chk;
wire wr_ptr_update = ~sync_rst_n || wr_chk;
wire [PTR_WIDTH:0] wr_ptr_next = ~sync_rst_n ? 0 : wr_ptr + 1'b1;
always_ff @(posedge clk) begin : update_wr_ptr
    if (wr_ptr_update) wr_ptr <= wr_ptr_next;
end

always_ff @(posedge clk) begin
    if (wr_chk) begin
        fifo_queue[wr_ptr[PTR_WIDTH-1:0]] <= data_in;
    end
end

wire rd_ptr_update = ~sync_rst_n || (clk_en && rd_en && !empty_chk);
wire [PTR_WIDTH:0] rd_ptr_next = ~sync_rst_n ? 0 : rd_ptr + 1'b1;
wire [FIFO_DATA_WIDTH-1:0] rd_data_next = ~sync_rst_n ? 0 : fifo_queue[rd_ptr[PTR_WIDTH-1:0]];
always_ff @(posedge clk) begin
    if (rd_ptr_update) begin
       data_out <= rd_data_next; 
       rd_ptr <= rd_ptr_next;
    end
end


assign full = full_chk;
assign empty = empty_chk;

endmodule
`default_nettype wire
