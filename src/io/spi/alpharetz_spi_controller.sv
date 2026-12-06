/*
 *Author: vani2620
 *Date created: 08012025
 */

`include "alpharetz_spi_lib.svh"
`default_nettype none
// verilog_lint: waive-start line-length
// verilog_lint: waive-start parameter-name-style
module alpharetz_spi_controller(
    input wire sys_clk,
    input wire sys_clk_en,
    input wire sync_rst_n,

    //From CPU
    input wire [MAX_SPI_DATA_WIDTH-1:0] tx_data,
    input wire psel_spi, //DATA VALID
    input wire [C_ADDR_WIDTH-1:0] c_addr,
    input wire [15:0] p_clk_divisor,

    //From peripheral
    input wire cipo,

    //To peripheral
    output reg copi,
    output wire p_clk,
    output reg [CHIP_CNT-1:0] c_sel_n,

    //To CPU
    output reg [MAX_SPI_DATA_WIDTH-1:0] rx_data,
    output reg end_txn, //DATA VALID
    output reg busy
);

wire cpol = CPOL;
reg p_clk_reg;
reg [15:0] clk_counter;
wire spi_clk_half;

localparam int BITCOUNT = $clog2(MAX_SPI_DATA_WIDTH);
//? State Logic
    
    //* State control signals
    wire spi_clk_maxed; // Controls P_CLK
    reg [BITCOUNT-1:0] spi_bit_counter;
    wire spi_cnt_maxed = spi_bit_counter == MAX_SPI_DATA_WIDTH-1; // Controls shifting
    reg [CHIP_CNT-1:0] c_sel_n_reg; // Starts transfer of data
    wire chip_selected = current_state != IDLE;
    reg rx_data_valid; // Signifies end of transaction
    reg psel_spi_prev;
    always_ff @(posedge sys_clk) begin
        if (sys_clk_en) psel_spi_prev <= psel_spi;
    end
    wire psel_spi_pulse = psel_spi & ~psel_spi_prev; // Generate pulse for clock divider

    //* State Machine
    typedef enum bit [1:0] {IDLE = 2'b00, INIT = 2'b01, TXF = 2'b10, STOP = 2'b11} spi_state_t;
    reg [1:0] current_state;
    wire active = |current_state;
    logic [2:0] state_tracker;
    always_comb begin : track_state
        case (current_state)
        IDLE: state_tracker = {psel_spi_pulse, INIT};
        INIT: state_tracker = {chip_selected, TXF};
        TXF: state_tracker = {spi_cnt_maxed & spi_clk_maxed, STOP};
        STOP: state_tracker = {rx_data_valid, IDLE};
        default: state_tracker = 0;
        endcase
    end
    
    wire [1:0] next_state = ~sync_rst_n ? 0 : state_tracker[1:0];
    wire state_trigger = ~sync_rst_n || sys_clk_en && state_tracker[2];
    always_ff @( posedge sys_clk ) begin : update_state
        if (state_trigger) current_state <= next_state;
    end

clock_divider spi_clk_div (
    .clk_in(sys_clk),
    .clk_en(sys_clk_en),
    .sync_rst_n(sync_rst_n),
    .clk_divisor(p_clk_divisor),
    .default_cpol(cpol),
    .start_polarity(cpol),
    .end_polarity(cpol),
    .start_clk(psel_spi_pulse),
    .stop_clk(current_state == STOP),
    .clk_out(p_clk_reg),
    .first_center(),
    .first_edge(spi_clk_half),
    .second_center(),
    .second_edge(spi_clk_maxed)
);

wire p_decode_en = ~sync_rst_n || (sys_clk_en && (current_state == IDLE || (current_state == INIT && spi_bit_counter == 0)));;
logic [CHIP_CNT-1:0] chip_selector_next;
always_comb begin : decode_peripheral_select
    chip_selector_next = (~sync_rst_n || current_state == IDLE) ? {CHIP_CNT{1'b1}} : ~(1 << c_addr);
end
always_ff @(posedge sys_clk) begin
    if (p_decode_en) c_sel_n_reg <= chip_selector_next;
end

reg [MAX_SPI_DATA_WIDTH-1:0] shift_buffer;
wire buf_en = current_state == INIT || current_state == TXF;
wire regwrite = ~sync_rst_n || sys_clk_en && buf_en && chip_selected;
wire sample_edge = (CPHA == 0) ? spi_clk_half : spi_clk_maxed;
logic [MAX_SPI_DATA_WIDTH-1:0] buf_data;
always_comb begin : set_data
    case(current_state)
    INIT: buf_data = tx_data;
    TXF: buf_data = sample_edge ? {cipo, shift_buffer[MAX_SPI_DATA_WIDTH-1:1]} : shift_buffer;
    default: buf_data = 0;
    endcase
end
always_ff @(posedge sys_clk) begin : update_buffer
    if (regwrite) shift_buffer <= buf_data;
end
wire copi_data = ~sync_rst_n ? 0 : shift_buffer[0];
wire shift_edge = (CPHA == 0) ? spi_clk_maxed : spi_clk_half;
wire copi_trigger = ~sync_rst_n || (sys_clk_en && (current_state == INIT || (current_state == TXF && shift_edge)));
always_ff @(posedge sys_clk) begin
    if (copi_trigger) copi <= copi_data;
end

wire [BITCOUNT-1:0] bit_count = (~sync_rst_n || current_state == INIT) ? 0 : spi_bit_counter + 'd1;
wire cnt_trigger = ~sync_rst_n || (sys_clk_en && spi_clk_maxed && chip_selected);
always_ff @(posedge sys_clk) begin
    if (cnt_trigger) spi_bit_counter <= bit_count;
end

wire rx_dv = ~sync_rst_n ? 0 : spi_cnt_maxed;
wire rx_data_trigger = ~sync_rst_n || (sys_clk_en && spi_cnt_maxed && spi_clk_maxed);
wire rx_data_next = ~sync_rst_n ? 0 : shift_buffer;
always_ff @(posedge sys_clk) begin
    if (rx_data_trigger) begin
        rx_data_valid <= rx_dv;
        rx_data <= rx_data_next;
    end
end

assign end_txn = rx_data_valid;
assign busy = active;
assign p_clk = p_clk_reg;
assign c_sel_n = c_sel_n_reg;

endmodule

`ifdef FORMAL
reg last_clk;
initial last_clk = 1'b0;
always @($global_clock) begin
    assume(sys_clk != last_clk);
    last_clk = sys_clk;
end
`endif

`default_nettype wire
