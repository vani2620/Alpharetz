/*
 *Author: vani2620
 *Date created: 06022025
 */

`default_nettype none
`include "alpharetz_uart_lib.svh"

module alpharetz_uart_rx (
    input wire sys_clk,
    input wire sys_clk_en,
    input wire sync_rst_n,

    // From CPU
    input wire start_rx, // allow data
    
    // From device
    input wire uart_rx, // serial data input

    // To CPU
    output reg [UART_DATA_WIDTH-1:0] rx_data,
    output reg parity_err,
    output reg busy,
    output reg end_rx,
    output reg frame_err
);


//? Clock div control
    //                                                                                                              //
    //* Control wires
        localparam int UART_COUNTER_WIDTH = $clog2(UART_DATA_WIDTH);
        wire cpol = 0;                          // clock polarity
        wire [15:0] uart_rx_clk_divisor = 16'(UART_CLK_RATIO);
        wire uart_rx_1_4_clk, uart_rx_half_clk, uart_rx_3_4_clk;
        //   1st quarter,     mid-bit,          3rd quarter,     bit end
        reg rx_sample_1, rx_sample_2, rx_sample_3;     
    //                                                                                                       //
    //* Input sync (CDC) & start-bit detection
        reg uart_rx_meta, uart_rx_sync, uart_rx_prev;
        wire uart_rx_data = ~sync_rst_n ? 1'b1 : uart_rx; 
        wire sync_trigger = ~sync_rst_n || sys_clk_en;
        always_ff @(posedge sys_clk) begin: sync_uart_rx
            if (sync_trigger) begin
                uart_rx_meta <= uart_rx_data;
                uart_rx_sync <= uart_rx_meta;
                uart_rx_prev <= uart_rx_sync;
            end
        end
        // Detect falling edge
        // RX line must be low on curr & high on prev
        wire rx_falling_edge = uart_rx_prev & ~uart_rx_sync;
    //* Sample capture
    always_ff @(posedge sys_clk) begin
        if (sys_clk_en) begin
            if (uart_rx_1_4_clk) rx_sample_1 <= uart_rx_sync;
            if (uart_rx_half_clk) rx_sample_2 <= uart_rx_sync;
            if (uart_rx_3_4_clk) rx_sample_3 <= uart_rx_sync;
        end
    end
    //                                                                                                      //
    typedef enum bit [2:0] {
            IDLE        = 3'b000,
            START_TEST  = 3'b001,
            DATA        = 3'b010,
            PARITY      = 3'b011,
            STOP        = 3'b100} uart_rx_state_t;
        uart_rx_state_t curr_rx_state;
        wire active = |curr_rx_state;
    
    //* Majority vote on bbit sample
        wire maj_vote = (rx_sample_1 & rx_sample_2) |
                        (rx_sample_2 & rx_sample_3) |
                        (rx_sample_3 & rx_sample_1);
        wire sample_pulse = uart_rx_3_4_clk;
    //                                                                                                      //
    //* Start & stop pulses for divider
        wire rx_start_pulse = (curr_rx_state == IDLE) && start_rx && rx_falling_edge;
        wire rx_stop_pulse = (curr_rx_state == STOP && sample_pulse) ||
                             (curr_rx_state == START_TEST && uart_rx_sync && sample_pulse);
    //                                                                                                      //
    //* Divider instance
        clock_divider uart_rx_clk_div (
            .clk_in(sys_clk),
            .clk_en(sys_clk_en),
            .sync_rst_n(sync_rst_n),
            .clk_divisor(uart_rx_clk_divisor),
            .default_cpol(cpol),
            .start_polarity(1'b0),
            .end_polarity(1'b0),
            .start_clk(rx_start_pulse),
            .stop_clk(rx_stop_pulse),
            .clk_out(),
            .active_out(),
            .first_center(uart_rx_1_4_clk),
            .first_edge(uart_rx_half_clk),
            .second_center(uart_rx_3_4_clk),
            .second_edge(),
            .first_edge_la(),
            .first_center_la(),
            .second_center_la(),
            .second_edge_la()
        );
    //                                                                                                     //

//? State logic
    //                                                                                                     //
    //* Bit counter
        reg [UART_COUNTER_WIDTH-1:0] rx_bit_counter;
        wire rx_bit_counter_maxed = rx_bit_counter == UART_COUNTER_WIDTH'($unsigned(UART_DATA_WIDTH-1));
    //                                                                                                      //
    //* State transition table
        logic [3:0] rx_state_tracker;
        always_comb begin: state_update
            case(curr_rx_state)
                IDLE:       rx_state_tracker = {rx_start_pulse, START_TEST};
                START_TEST: rx_state_tracker = {sample_pulse, maj_vote ? IDLE : DATA};
                DATA:       rx_state_tracker = {sample_pulse && rx_bit_counter_maxed,
                                                UART_PARITY_EN ? PARITY : STOP};
                PARITY:     rx_state_tracker = {sample_pulse, STOP};
                STOP:       rx_state_tracker = {sample_pulse, IDLE};
                default: rx_state_tracker = {1'b1, IDLE};                                                             
            endcase
        end
        wire [2:0] next_rx_state = ~sync_rst_n ? 3'b000 : rx_state_tracker[2:0];
        wire change_state = ~sync_rst_n || (sys_clk_en & rx_state_tracker[3]);

        always_ff @(posedge sys_clk) begin
            if (change_state) begin
                // DEBUG
                if (curr_rx_state == START_TEST && next_rx_state == IDLE) begin
                    $display("[RX DEBUG] ABORTED START_TEST at %t. (uart_rx_sync=%b, maj_vote=%b)", $time, uart_rx_sync, maj_vote);
                end
                if (curr_rx_state == DATA && uart_rx_state_t'(next_rx_state) == STOP) begin
                    $display("[RX DEBUG] FINISHED DATA at %t", $time);
                end
                // End DEBUG
                curr_rx_state <= uart_rx_state_t'(next_rx_state);
            end
        end
    //                                                                                                      //
    //* Bit counter
        wire [UART_COUNTER_WIDTH-1:0] count = (~sync_rst_n || curr_rx_state != DATA) ? '0 : rx_bit_counter + 1;
        wire counter_trigger = ~sync_rst_n || (sys_clk_en &
                                ((curr_rx_state != DATA) ||
                                (sample_pulse && !rx_bit_counter_maxed)));
        always_ff @(posedge sys_clk) begin: counter_update
            if (counter_trigger) begin
                rx_bit_counter <= count;
            end
        end
    //                                                                                                      //
//? Data capture
    //                                                                                                      //
    //*  Shift reg
        reg  [UART_DATA_WIDTH-1:0] shift_reg;
        wire regwrite = ~sync_rst_n || (sys_clk_en && curr_rx_state == DATA && sample_pulse);
        wire [UART_DATA_WIDTH-1:0] shift_data = ~sync_rst_n ? '0 : {maj_vote, shift_reg[UART_DATA_WIDTH-1:1]};
        always_ff @(posedge sys_clk) begin
            if (regwrite) begin
                shift_reg <= shift_data;
            end
        end
    //                                                                                                      //
//? Error handling
    //* Parity check
        reg rx_parity_bit;
        wire expected_parity = ^shift_reg;
        wire parity_capture = ~sync_rst_n || (sys_clk_en && curr_rx_state == PARITY && sample_pulse);
        wire rx_parity_next = ~sync_rst_n ? 1'b0 : maj_vote;
        // Capture parity bit
        always_ff @(posedge sys_clk) begin
            if (parity_capture) begin
                rx_parity_bit <= rx_parity_next;
            end
        end
        // Check against expected parity
        wire rx_stop = ~sync_rst_n ? 1'b0 : (curr_rx_state == STOP) && sample_pulse;
        wire parity_err_trigger = ~sync_rst_n || (sys_clk_en &&
                                  (curr_rx_state == IDLE || 
                                  rx_stop));
        wire parity_err_next = ~sync_rst_n ? 1'b0 : 
                               (curr_rx_state == STOP) ? ((rx_parity_bit != expected_parity) && UART_PARITY_EN) : 1'b0;
        always_ff @(posedge sys_clk) begin
            if (parity_err_trigger) begin
                parity_err <= parity_err_next;
            end
        end

    //* Frame check
        wire frame_err_trigger = ~sync_rst_n || (sys_clk_en &&
                                 (curr_rx_state == IDLE || rx_stop));
        wire frame_err_next = ~sync_rst_n ? 1'b0 : curr_rx_state == IDLE ? 
                              1'b0 : (rx_stop && ~maj_vote);
        always_ff @(posedge sys_clk) begin
            if (frame_err_trigger) frame_err <= frame_err_next;
        end
    //                                                                                                      //
//? Output capture
    wire out_reg_trigger = ~sync_rst_n || sys_clk_en;
    wire is_busy = ~sync_rst_n ? '0 : active;
    // if reset pulled low, set 0
    // otherwise check state--hold previous data if STOP, otherwise capture data
    // from shift reg
    wire [UART_DATA_WIDTH-1:0] rx_curr = ~sync_rst_n ? '0 : 
                                         (rx_stop ? shift_reg : rx_data);
    always_ff @(posedge sys_clk) begin
        if (out_reg_trigger) begin
            end_rx <= rx_stop;
            busy <= is_busy;
            rx_data <= rx_curr;
        end
    end                       

endmodule
`default_nettype wire
