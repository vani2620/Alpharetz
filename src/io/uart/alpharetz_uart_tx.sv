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
    output wire end_tx
);

wire cpol = 0;
`ifdef FORMAL
    wire [15:0] uart_tx_clk_ratio = 16'(4);
`else
    wire [15:0] uart_tx_clk_ratio = 16'(UART_CLK_RATIO);
`endif
localparam int UART_COUNTER_WIDTH = $clog2(UART_DATA_WIDTH);

reg start_tx_prev;
wire start_tx_curr = ~sync_rst_n ? 1'b0 : start_tx;
always_ff @(posedge sys_clk) begin
    if (sys_clk_en) start_tx_prev <= start_tx_curr;
end
wire start_tx_pulse = sys_clk_en & start_tx & ~start_tx_prev;


//? State logic
        //* Control wires
        wire uart_tx_clk_maxed_la;
        wire uart_tx_clk_maxed = uart_tx_clk_maxed_la && sys_clk_en; //state transitions
        reg [UART_COUNTER_WIDTH-1:0] tx_bit_counter; //controls data transmission
        wire tx_bit_counter_maxed = tx_bit_counter == UART_COUNTER_WIDTH'($unsigned(UART_DATA_WIDTH-1));
        //* State machine
        typedef enum bit [2:0] {IDLE=3'b000, START=3'b001, DATA=3'b010, PARITY=3'b011, STOP=3'b100} uart_tx_state_t;
        uart_tx_state_t curr_tx_state;
        logic [3:0] state_tracker;
        always_comb begin : state_update
            case(curr_tx_state)
                IDLE: state_tracker = {start_tx_pulse, START};
                START: state_tracker = {uart_tx_clk_maxed, DATA};
                DATA: state_tracker = {tx_bit_counter_maxed & uart_tx_clk_maxed, UART_PARITY_EN ? PARITY : STOP};
                PARITY: state_tracker = {uart_tx_clk_maxed, STOP};
                STOP: state_tracker = {uart_tx_clk_maxed, IDLE};
                default: state_tracker = {1'b1, IDLE};
            endcase
        end
        wire [2:0] next_state = ~sync_rst_n ? 'b0 : state_tracker[2:0];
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
    .active_out(),
    .first_center(),
    .first_edge(),
    .second_center(),
    .second_edge(),
    .first_center_la(),
    .first_edge_la(),
    .second_center_la(),
    .second_edge_la(uart_tx_clk_maxed_la)
);

reg [UART_DATA_WIDTH-1:0] shift_reg;
reg parity_reg;
wire parity_bit = ~sync_rst_n ? 1'b0 : ^tx_data;
wire load_start = (curr_tx_state ==  IDLE) && start_tx_pulse;
wire write_parity = ~sync_rst_n || (sys_clk_en && load_start);
always_ff @(posedge sys_clk) begin
    if (write_parity) parity_reg <= parity_bit;
end
wire regwrite = ~sync_rst_n || (sys_clk_en &&
                (load_start || ((curr_tx_state == DATA) 
                 && uart_tx_clk_maxed)));
logic [UART_DATA_WIDTH-1:0] data;
always_comb begin : update_shift_reg
    case(curr_tx_state)
        IDLE: data = tx_data;
        DATA: data = shift_reg >> 1;
        default: data = 0;
    endcase
end
always_ff @(posedge sys_clk) begin : store_data
    if (regwrite) begin
        shift_reg <= data;
    end
end

wire [UART_COUNTER_WIDTH-1:0] count = (~sync_rst_n || (curr_tx_state == START) || curr_tx_state == IDLE) ? 
                                        'd0 : tx_bit_counter + 1'b1;
wire counter_trigger = ~sync_rst_n || (sys_clk_en & (
                    (curr_tx_state == START) ||
                    (curr_tx_state == IDLE) ||
                    (curr_tx_state == DATA) & uart_tx_clk_maxed));
always_ff @(posedge sys_clk) begin : update_count
    if (counter_trigger) begin
        tx_bit_counter <= count;
    end
end

logic tx_comb;
always_comb begin: tx_mux
    if (~sync_rst_n) begin 
        tx_comb = 1'b1;
    end else begin
        case(curr_tx_state)
            IDLE:       tx_comb = 1'b1; //idle high
            START:      tx_comb = 1'b0;
            DATA:       tx_comb = shift_reg[0];
            PARITY:     tx_comb = parity_reg;
            STOP:       tx_comb = 1'b1; //again, idle high
            default:    tx_comb = 1'b1; //say it with me folks:
                                        //idle high
        endcase
    end
end

reg end_tx_reg;
wire end_tx_next = ~sync_rst_n ? 1'b0 : (curr_tx_state == STOP) && uart_tx_clk_maxed;
wire end_tx_trigger = ~sync_rst_n || sys_clk_en;
always_ff @(posedge sys_clk) begin
    if (end_tx_trigger) end_tx_reg <= end_tx_next;
end


reg busy_reg;
wire busy_trigger = ~sync_rst_n || sys_clk_en;
wire busy_next = ~sync_rst_n ? 1'b0 : 
                 (start_tx_pulse | (busy_reg & ~end_tx_reg));
always_ff @(posedge sys_clk) begin
    if (busy_trigger) busy_reg <= busy_next;
end

assign uart_tx = tx_comb;
assign end_tx = end_tx_reg;
assign busy = (busy_reg | start_tx_pulse) & ~end_tx_reg;

`ifdef FORMAL
    reg f_past_valid = 0;
    always @(posedge sys_clk) f_past_valid <= 1'b1;

    initial begin
        assume(!sync_rst_n);
    end

    always @(posedge sys_clk) begin
        if (!f_past_valid) begin
            assume(curr_tx_state == IDLE);
            assume(tx_bit_counter == 'd0);
            assume(!start_tx_prev);
            assume(busy_reg == 0);
            assume(end_tx_reg == 0);
            assume(!parity_reg);
        end
    end

    always @(posedge sys_clk) begin
        assume(uart_tx_clk_ratio >= 'd4);
        if (f_past_valid) begin 
            if (~($past(sync_rst_n))) assume(!start_tx);
            if (sys_clk_en) begin
                if (start_tx) assume(!($past(start_tx)));
                if (start_tx_pulse) assume(curr_tx_state == IDLE);
            end
            if (!sys_clk_en) begin
                assume($stable(start_tx));
            end
        end
    end
    always @(posedge sys_clk) begin
        if (f_past_valid) begin
            if (!($past(sys_clk_en)) && !sys_clk_en && sync_rst_n && $past(sync_rst_n)) begin
                assert($stable(curr_tx_state));
                assert($stable(tx_bit_counter));
                assert($stable(start_tx_prev));
                assert($stable(shift_reg));
                assert($stable(uart_tx));
                assert($stable(parity_reg));
            end
            if (sync_rst_n && $past(sync_rst_n)) begin
                    assert(curr_tx_state <= STOP);
                    assert((curr_tx_state == DATA) || (tx_bit_counter == 'd0));
                    assert((curr_tx_state == IDLE) || (busy_reg && !end_tx_reg));
                if (sys_clk_en) begin
                    if ((curr_tx_state == START) || (curr_tx_state == DATA) 
                        || (curr_tx_state == PARITY) || (curr_tx_state == STOP)) assert(busy);
                    case ($past(curr_tx_state))
                    IDLE: 
                        begin
                            assert(tx_bit_counter == 'd0);
                            assert($past(start_tx_pulse) ? (curr_tx_state == START) : (curr_tx_state == IDLE));
                            assert($past(uart_tx) == 1'b1);
                        end
                    START: 
                        begin
                            assert(tx_bit_counter == 'd0);
                            assert($past(uart_tx_clk_maxed) ? (curr_tx_state == DATA) : (curr_tx_state == START));
                            assert($stable(shift_reg));
                            assert($past(uart_tx) == 1'b0);
                        end
                    DATA: 
                        begin
                            if ($past(uart_tx_clk_maxed)) begin
                                if ($past(tx_bit_counter_maxed)) begin
                                    assert(UART_PARITY_EN ? (curr_tx_state == PARITY) : (curr_tx_state == STOP));
                                    assert(tx_bit_counter == 0);
                                    assert($past(uart_tx) == $past(shift_reg[0]));
                                end else begin
                                    assert(curr_tx_state == DATA);
                                    assert(tx_bit_counter == ($past(tx_bit_counter) + 1'b1));
                                    assert($past(uart_tx) == $past(shift_reg[0]));
                                end
                                assert(shift_reg == $past(shift_reg) >> 1);
                            end
                        end
                    PARITY: 
                        begin
                            assert(tx_bit_counter == 'd0);
                            assert($past(uart_tx_clk_maxed) ? (curr_tx_state == STOP) : (curr_tx_state == PARITY));
                            assert($past(uart_tx) == parity_reg);
                        end
                    STOP:  
                        begin
                            assert(tx_bit_counter == 'd0);
                            assert($past(uart_tx_clk_maxed) ? (curr_tx_state == IDLE) : (curr_tx_state == STOP));
                            if ($past(uart_tx_clk_maxed)) assert(end_tx);
                            assert($past(uart_tx) == 1'b1);
                        end
                    default: 
                        begin
                            assert(tx_bit_counter == 'd0);
                            assert(curr_tx_state == IDLE);
                            assert($past(uart_tx) == 1'b1);
                        end
                    endcase
                    if (end_tx && $past(sys_clk_en)) begin 
                        assert($past(curr_tx_state == STOP) && $past(uart_tx_clk_maxed));
                        assert(!busy);
                    end
                    if ($past(curr_tx_state == STOP) && $past(uart_tx_clk_maxed)) assert(end_tx);
                    if ($past(end_tx) && $past(sys_clk_en)) assert(!end_tx);
                    if (!($past(uart_tx_clk_maxed)) && !($past(load_start))) begin
                        assert($stable(shift_reg));
                        if ($past(curr_tx_state) == DATA 
                            || $past(curr_tx_state) == PARITY 
                            || $past(curr_tx_state) == STOP) assert($stable(tx_bit_counter));
                    end
                end
            end
            if (~($past(sync_rst_n))) begin
                assert(curr_tx_state == IDLE);
                assert(!parity_reg);
                assert(!end_tx);
                assert(!busy);
                assert(!tx_bit_counter);
            end
        end
    end
    always @(posedge sys_clk) begin
        if (sync_rst_n && f_past_valid) begin
            cover(start_tx);
            cover(curr_tx_state == IDLE);
            cover(curr_tx_state == DATA);
            cover(curr_tx_state == STOP);
            cover(UART_PARITY_EN ? (curr_tx_state == PARITY) : 1'b1);
            cover(uart_tx_clk_maxed && curr_tx_state == STOP);
            cover(end_tx);
        end
    end
`endif

endmodule

`default_nettype wire
