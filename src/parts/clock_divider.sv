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

    output wire clk_out,
    output wire active_out,

    output reg first_center,
    output reg first_edge,
    output reg second_center,
    output reg second_edge,

    output reg first_center_la,
    output reg first_edge_la,
    output reg second_center_la,
    output reg second_edge_la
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
        wire first_lvl_chk;
        wire first_edge_chk;
        wire second_lvl_chk;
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
        assign active_out = active;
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
        assign first_lvl_chk = cycle_counter == first_quarter;
        assign first_edge_chk = cycle_counter == second_quarter;
        assign second_lvl_chk = cycle_counter == third_quarter;
        assign second_edge_chk = cycle_counter == fourth_quarter;

        reg [3:0] event_buf;
        wire [3:0] event_buf_next = (~sync_rst_n || !active || start_clk) ?
                                    0 :
                                    {first_lvl_chk, first_edge_chk,
                                    second_lvl_chk, second_edge_chk};
        wire event_update = ~sync_rst_n || clk_en;
        always_ff @( posedge clk_in ) begin : update_event_buffer
            if (event_update) event_buf <= event_buf_next;
        end

        assign {first_center, first_edge, second_center, second_edge} = event_buf;

    //* Lookahead buffers, fire one cycle prior to event buffers
        wire [15:0] counter_la = (~sync_rst_n || start_clk || (cycle_counter == fourth_quarter))
                                  ? 16'd0 : (cycle_counter + 16'd1);
        wire first_lvl_chk_la = (counter_la == first_quarter);
        wire first_edge_chk_la = (counter_la == second_quarter);
        wire second_lvl_chk_la = (counter_la == third_quarter);
        wire second_edge_chk_la = (counter_la == fourth_quarter);
        reg [3:0] event_buf_la;
        wire [3:0] event_buf_la_next = (~sync_rst_n || !active || start_clk) ? 
                                        0 : 
                                        {first_lvl_chk_la, first_edge_chk_la,
                                        second_lvl_chk_la, second_edge_chk_la};
        always_ff @(posedge clk_in) begin
            if (event_update) event_buf_la <= event_buf_la_next;
        end
        assign {first_center_la, first_edge_la, second_center_la, second_edge_la} = event_buf_la;
    //                                                                                //

`ifdef FORMAL
    reg f_past_valid = 0;
    always @(posedge clk_in) f_past_valid <= 1'b1;

    always @(posedge clk_in) begin
        assume(clk_divisor >= 'd4);
        assume(!(start_clk && stop_clk));
        assume(!event_buf || $past(active));
        assume(!event_buf_la || $past(active));
        if (f_past_valid) begin
            assume($onehot0(event_buf));
            assume($onehot0(event_buf_la));
            assume(!active || div_buf >= 'd4);
            if (start_clk) assume(!($past(start_clk)));
            if (stop_clk) assume(!($past(stop_clk))); 
            if (clk_en) begin // Tie events to counter markers
                if (cycle_counter == first_quarter) assume(!first_center);
                if (cycle_counter == second_quarter) assume(!first_edge);
                if (cycle_counter == third_quarter) assume(!second_center);
                if (cycle_counter == fourth_quarter) assume(!second_edge);
            end
        end
    end
    
    always @(posedge clk_in) begin
        if (!f_past_valid) begin 
            assume(!active);
            assume(event_buf == 'd0);
        end
    end

    initial begin
        assume(!sync_rst_n);
    end

    always @(posedge clk_in) begin
        if (f_past_valid && sync_rst_n && $past(sync_rst_n)) begin
            // Divisor buffer remains constant during operation
            if ($past(active) && !($past(start_clk))) begin
                assert(div_buf ==$past(div_buf));
            end

            // Start and stop signals work properly
            if ($past(start_clk) && $past(clk_en)) begin
                assert(active);
            end
            if ($past(stop_clk) && $past(clk_en)) begin
                assert(!active);
            end

            // Check counter is bounded and resets properly
            if (active) begin
                assert(cycle_counter < div_buf);
                assert(counter_la < div_buf);
            end
            if ($past(start_clk) && $past(clk_en)) begin
                assert(cycle_counter == 'd0);
            end
            
            // Counter increments properly
            if ($past(clk_en) && $past(active) && !($past(start_clk)) && !($past(second_edge_chk))) begin
                assert(cycle_counter == ($past(cycle_counter) + 1'b1));
            end
            if ($past(clk_en) && $past(active) && !($past(start_clk)) && $past(second_edge_chk)) begin
                assert($past(counter_la) == cycle_counter);
            end

            // Counter wraps back to 0 after last quarter
            if ($past(clk_en) && $past(active) && $past(second_edge_chk) 
                && !($past(start_clk)) && !($past(stop_clk))) begin
                assert($past(cycle_counter) == (div_buf - 1'b1));
                assert(cycle_counter == 0);
            end

            // Events align with past counter values
            if ($past(clk_en) && $past(active) && !($past(start_clk)) && !($past(stop_clk))) begin
                assert(first_center == ($past(cycle_counter) == first_quarter));
                assert(first_edge == ($past(cycle_counter) == second_quarter));
                assert(second_center == ($past(cycle_counter) == third_quarter));
                assert(second_edge == ($past(cycle_counter) == fourth_quarter));
            end
            if ($past(clk_en, 2) && $past(clk_en) && clk_en 
                && $past(active) 
                && !($past(start_clk, 2)) && !($past(start_clk)) 
                && !($past(stop_clk, 2)) && !($past(stop_clk))) begin
                assert($past(first_center_la) == first_center);
                assert($past(first_edge_la) == first_edge);
                assert($past(second_center_la) == second_center);
                assert($past(second_edge_la) == second_edge);
            end

            // Events are pulsed for 1 cycle only
            if ($past(clk_en) && $past(active) && clk_en) begin
                if ($past(first_center)) assert(!first_center);
                if ($past(first_edge)) assert(!first_edge);
                if ($past(second_center)) assert(!second_center);
                if ($past(second_edge)) assert(!second_edge);
            end

            // Clock toggles exactly on edges
            if ($past(clk_en) && $past(active) && ($past(first_edge_chk) ^ $past(second_edge_chk))
                && !($past(start_clk)) && !($past(stop_clk)) && !start_clk && !stop_clk) begin
                assert(clk_out == ~($past(clk_out)));
            end
        end
    end
    always @(posedge clk_in) begin
        if (sync_rst_n && f_past_valid) begin
            cover(active);
            cover(first_center);
            cover(first_edge);
            cover(second_center);
            cover(second_edge);
            cover(first_center_la);
            cover(first_edge_la);
            cover(second_center_la);
            cover(second_edge_la);
            cover(clk_state == 1);
            cover(clk_state == 0);
            cover(cycle_counter == first_quarter);
            cover(cycle_counter == second_quarter);
            cover(cycle_counter == third_quarter);
            cover(cycle_counter == fourth_quarter);
            cover(counter_la == first_quarter);
            cover(counter_la == second_quarter);
            cover(counter_la == third_quarter);
            cover(counter_la == fourth_quarter);
        end
    end
`endif
endmodule

`default_nettype wire
