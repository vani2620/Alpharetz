/**
 * Author: vani2620
 * Date created: 04012025
 * Major overhaul: 12022025
 * Identical to Capo's clock divider design
**/

`default_nettype none

// verilog_lint: waive-start line-length
// verilog_lint: waive-start parameter-name-style

module clock_divider (
    input wire clk_in,
    input wire clk_en,
    input wire sync_rst_n,

    input wire [15:0] clk_divisor,
    input wire default_cpol, //Default value of output wire

    input wire start_polarity, // 0: Low -> rising -> high -> falling
    input wire end_polarity,   // 1: High -> falling -> low -> rising
    input wire start_clk, 
    input wire stop_clk,

    output reg clk_out,

    output reg first_center,
    output reg first_edge,
    output reg second_center,
    output reg second_edge
);

//? Divisor control
    //                                                                                //
    //* Buffer the divisor into register
        reg [15:0] div_buf;
        wire [15:0] div_next = ~sync_rst_n ? 0 : clk_divisor;
        wire wr_buf = ~sync_rst_n || (clk_en && start_clk);
        always_ff @(posedge clk_in) begin : buffer_divisor
            if (wr_buf) div_buf <= div_next;
        end
    //                                                                                //
    //* Quarter-period markers
        wire [15:0] quarter_divisor = {2'b0, div_buf[15:2]};
        wire [15:0] half_divisor = {1'b0, div_buf[15:1]};

        // How many quarter-periods have passed?
        wire [15:0] first_quarter = quarter_divisor - 16'd1; // first level
        wire [15:0] second_quarter = half_divisor - 16'd1; // first edge
        wire [15:0] third_quarter = half_divisor + quarter_divisor - 16'd1; // second level
        wire [15:0] fourth_quarter = div_buf - 16'd1; // second edge
    //                                                                                //
//?

//? State control
    //                                                                                //
    //* Common connections
        wire first_edge_chk;
        wire second_edge_chk;
    //                                                                                //
    //* Activation controls
        reg active;
        wire active_next = sync_rst_n && (start_clk || (active && ~stop_clk));
        wire active_trigger = ~sync_rst_n
                              || (clk_en && start_clk)
                              || (clk_en && stop_clk);
        always_ff @(posedge clk_in) begin : update_status
            if(active_trigger) active <= active_next;
        end
    //                                                                                //
    //* Cycle counter
        reg [15:0] cycle_counter;
        wire [15:0] cycle_counter_next = (~sync_rst_n || start_clk || second_edge_chk)
                                       ? 0 : cycle_counter + 16'd1;
        wire cycle_counter_trigger = ~sync_rst_n || (clk_en && (active || start_clk));
        always_ff @( posedge  clk_in ) begin : count_cycles
            if (cycle_counter_trigger) cycle_counter <= cycle_counter_next;
        end
    //                                                                                 //
    //* Clock state
        reg clk_state;
        wire clk_state_next = (~sync_rst_n && default_cpol)  ||
                            (sync_rst_n && start_polarity && start_clk) ||
                            (sync_rst_n && end_polarity && stop_clk) ||
                            (sync_rst_n && active && ~clk_state);
        wire edge_check = first_edge_chk || second_edge_chk;
        wire clk_state_trigger = ~sync_rst_n  ||
                                 (clk_en && edge_check && active) ||
                                 (clk_en && start_clk) ||
                                 (clk_en && stop_clk);
        always_ff @(posedge clk_in) begin : clock_state_update
            if (clk_state_trigger) clk_state <= clk_state_next;
        end
        assign clk_out = clk_state;
    //                                                                                //
    //* Event buffers
        wire first_lvl_chk = cycle_counter == first_quarter;
        assign first_edge_chk = cycle_counter == second_quarter;
        wire second_lvl_chk = cycle_counter == third_quarter;
        assign second_edge_chk = cycle_counter == fourth_quarter;

        reg [3:0] event_buf;
        wire [3:0] event_buf_next = ~sync_rst_n ?
                                    0 :
                                    {first_lvl_chk, first_edge_chk,
                                    second_lvl_chk, second_edge_chk};
        wire event_update = ~sync_rst_n ||
                            (clk_en && active);
        always_ff @( posedge clk_in ) begin : update_event_buffer
            if (event_update) event_buf <= event_buf_next;
        end

        assign {first_center, first_edge, second_center, second_edge} = event_buf;
    //                                                                                //
endmodule

`default_nettype wire
