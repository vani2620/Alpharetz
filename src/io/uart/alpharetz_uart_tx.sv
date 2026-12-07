/*
 *Author: vani2620
 *Date created: 24012025
*/

`include "alpharetz_uart_lib.svh"

`default_nettype none
// verilog_lint: waive-start line-length
// verilog_lint: waive-start parameter-name-style

module alpharetz_uart_tx(
    input wire sys_clk,
    input wire sys_clk_en,
    input wire sync_rst_n,

    // From CPU
    input wire [UART_DATA_WIDTH-1:0] tx_data,
    input wire start_tx,

    // To device
    output wire uart_tx,

    //To CPU
    output wire busy,
    output reg end_tx
);

wire cpol = 0;
wire [15:0] uart_tx_clk_ratio = 16'(UART_CLK_RATIO);

localparam int UART_COUNTER_WIDTH = $clog2(UART_DATA_WIDTH);

reg start_tx_prev;
always_ff @(posedge sys_clk) begin
    if (sys_clk_en) start_tx_prev <= start_tx;
end
wire start_tx_pulse = start_tx & ~start_tx_prev;


//? State logic
        //* Control wires
        wire uart_tx_clk_maxed; //state transitions
        reg [UART_COUNTER_WIDTH-1:0] tx_bit_counter; //controls data transmission
        wire tx_bit_counter_maxed = tx_bit_counter == UART_COUNTER_WIDTH'($unsigned(UART_DATA_WIDTH-1));
        //* State machine
        typedef enum bit [2:0] {IDLE=3'b000, START=3'b001, DATA=3'b010, PARITY=3'b011, STOP=3'b100} uart_tx_state_t;
        uart_tx_state_t curr_tx_state;
        wire active = |curr_tx_state;
        logic [3:0] state_tracker;
        always_comb begin : state_update
            case(curr_tx_state)
                IDLE: state_tracker = {start_tx_pulse, START};
                START: state_tracker = {uart_tx_clk_maxed, DATA};
                DATA: state_tracker = {tx_bit_counter_maxed & uart_tx_clk_maxed, UART_PARITY_EN ? PARITY : STOP};
                PARITY: state_tracker = {uart_tx_clk_maxed, STOP};
                STOP: state_tracker = {uart_tx_clk_maxed, IDLE};
                default: state_tracker = 0;
            endcase
        end
        wire [2:0] next_state = ~sync_rst_n ? 0 : state_tracker[2:0];
        wire change_state = ~sync_rst_n || sys_clk_en & state_tracker[3];
        always_ff @(posedge sys_clk) begin
            if (change_state) begin
                curr_tx_state <= uart_tx_state_t'(next_state);
            end
        end

clock_divider uart_tx_clk_div (
    .clk_in(sys_clk),
    .clk_en(sys_clk_en),
    .sync_rst_n(sync_rst_n),
    .clk_divisor(uart_tx_clk_ratio),
    .default_cpol(cpol),
    .start_polarity(1'b0),
    .end_polarity(1'b0),
    .start_clk(start_tx_pulse),
    .stop_clk(curr_tx_state == STOP && uart_tx_clk_maxed),
    .clk_out(),
    .first_center(),
    .first_edge(),
    .second_center(),
    .second_edge(uart_tx_clk_maxed)
);

reg [UART_DATA_WIDTH-1:0] shift_reg;
wire regwrite = ~sync_rst_n || (sys_clk_en &&
                ((curr_tx_state == START) 
                || ((curr_tx_state == DATA) && uart_tx_clk_maxed)));
wire parity_bit = ^tx_data;
logic [UART_DATA_WIDTH-1:0] data;
always_comb begin : update_shift_reg
    case(curr_tx_state)
        START: data = tx_data;
        DATA: data = shift_reg >> 1;
        default: data = 0;
    endcase
end
always_ff @(posedge sys_clk) begin : store_data
    if (regwrite) begin
        shift_reg <= data;
    end
end

wire [UART_COUNTER_WIDTH-1:0] count = (~sync_rst_n || curr_tx_state == START) ? 0 : tx_bit_counter + 1'b1;
wire counter_trigger = ~sync_rst_n || (sys_clk_en & (
                    (curr_tx_state == START) ||
                    (curr_tx_state == DATA) & uart_tx_clk_maxed));
always_ff @(posedge sys_clk) begin : update_count
    if (counter_trigger) begin
        tx_bit_counter <= count;
    end
end

wire transmit_en = ~sync_rst_n || sys_clk_en & active;
logic tx_comb;
always_comb begin: tx_mux
    case(curr_tx_state)
        IDLE:       tx_comb = 1'b1; //idle high
        START:      tx_comb = 1'b0;
        DATA:       tx_comb = shift_reg[0];
        PARITY:     tx_comb = parity_bit;
        STOP:       tx_comb = 1'b1; //again, idle high
        default:    tx_comb = 1'b1; //say it with me folks:
                                    //idle high
    endcase
end
reg tx_reg;
wire tx_final = ~sync_rst_n ? 1'b1 : tx_comb;
always_ff @(posedge sys_clk) begin : transmit
    if (transmit_en) begin
        tx_reg <= tx_final;
    end
end

wire end_tx_next = ~sync_rst_n ? 1'b0 : (curr_tx_state == STOP) && uart_tx_clk_maxed;
wire end_tx_trigger = ~sync_rst_n || sys_clk_en;
always_ff @(posedge sys_clk) begin
    if (end_tx_trigger) end_tx <= end_tx_next;
end

assign uart_tx = tx_reg;
assign busy = active;

endmodule

`default_nettype wire
