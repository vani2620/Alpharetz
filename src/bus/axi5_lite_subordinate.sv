/*
 * Author: vani2620
 * Date created: 20261204
*/

`default_nettype none
`include "alpharetz_axi5_lib.svh"

module axi5_lite_subordinate (
    input wire sys_clk,
    input wire sys_clk_en,
    input wire sync_rst_n,

    input wire [AXI_DATA_WIDTH-1:0] reg_rdata,

    axi5_lite_if s_axi,


    output wire [3:0] reg_addr,
    output reg [AXI_DATA_WIDTH-1:0] reg_wdata,
    output wire reg_we,
    output wire reg_re
);

//? State logic
    //                                                                                                              //
    //* State tracker
        typedef enum bit [2:0] {
            IDLE = 3'b000, 
            WAIT_W = 3'b001, 
            WAIT_AW = 3'b010, 
            WRITE_RESP = 3'b011, 
            READ_DATA = 3'b100
        } axi_sub_state_t;
        axi_sub_state_t curr_axi_state;
        logic [3:0] axi_state_tracker;
    //                                                                                                              //
    //* AXI handshake signals
        assign s_axi.awready = sys_clk_en && ((curr_axi_state == IDLE) || (curr_axi_state == WAIT_AW));
        assign s_axi.wready = sys_clk_en && ((curr_axi_state == IDLE) || (curr_axi_state == WAIT_W));
        assign s_axi.arready = sys_clk_en && ((curr_axi_state == IDLE) && !(s_axi.awvalid || s_axi.wvalid));

        assign s_axi.bvalid = (curr_axi_state == WRITE_RESP);
        assign s_axi.bresp = 2'b00;

        assign s_axi.rvalid = (curr_axi_state == READ_DATA);
        assign s_axi.rdata = reg_rdata;
        assign s_axi.rresp = 2'b00;
    //                                                                                                               //
    //* Control wiring for IDLE
        wire idle_trigger = s_axi.awvalid || s_axi.wvalid || s_axi.arvalid;
        wire [2:0] idle_next_state = (s_axi.awvalid && s_axi.wvalid) ? WRITE_RESP :
                                      s_axi.awvalid ? WAIT_W :
                                      s_axi.wvalid ? WAIT_AW : READ_DATA;
    //* State machine
        always_comb begin
            case (curr_axi_state)
                IDLE: axi_state_tracker = {idle_trigger, idle_next_state};
                WAIT_W: axi_state_tracker = {s_axi.wvalid, WRITE_RESP};
                WAIT_AW: axi_state_tracker = {s_axi.awvalid, WRITE_RESP};
                WRITE_RESP: axi_state_tracker = {s_axi.bready, IDLE};
                READ_DATA:  axi_state_tracker = {s_axi.rready, IDLE};
                default: axi_state_tracker = 0;
            endcase
        end

        wire [2:0] next_axi_state = ~sync_rst_n ? 3'b000 : axi_state_tracker[2:0];
        wire change_state = ~sync_rst_n || (sys_clk_en && axi_state_tracker[3]);
        always_ff @(posedge sys_clk) begin
            if (change_state) curr_axi_state <= axi_sub_state_t'(next_axi_state);
        end
    //                                                                                                              //
//? Register capture logic
    // Read and write enables to peripheral
        reg write_committed;
        wire write_commit = sys_clk_en && (curr_axi_state == WRITE_RESP) && !write_committed;
        assign reg_we = write_commit;

        wire write_committed_trigger = ~sync_rst_n || sys_clk_en;
        wire write_committed_next = ~sync_rst_n ? 1'b0 :
                                    (curr_axi_state != WRITE_RESP) ? 1'b0 :
                                    write_commit ? 1'b1 : write_committed;
        always_ff @(posedge sys_clk) begin
            if (write_committed_trigger) write_committed <= write_committed_next;
        end
        assign reg_re = sys_clk_en && (curr_axi_state == IDLE) && s_axi.arvalid 
                        && (axi_sub_state_t'(next_axi_state) == READ_DATA);
    //                                                                                                              //
    //* Address capture
    wire aw_capture = (curr_axi_state == IDLE || curr_axi_state == WAIT_AW) && s_axi.awvalid;
    wire ar_capture = (curr_axi_state == IDLE) && s_axi.arvalid && s_axi.arready;
    wire addr_trigger = ~sync_rst_n || (sys_clk_en && (aw_capture || ar_capture));
    wire [3:0] addr_next = aw_capture ? s_axi.awaddr[3:0] : s_axi.araddr[3:0];
    reg [3:0] addr_reg;
    always_ff @(posedge sys_clk) begin
        if (addr_trigger) addr_reg <= ~sync_rst_n ? 'b0 : addr_next;
    end
    assign reg_addr = (curr_axi_state == IDLE) ? addr_next : addr_reg;
    //                                                                                                              //
    //* Data capture
    wire w_capture = (curr_axi_state == IDLE || curr_axi_state == WAIT_W) && s_axi.wvalid;
    wire reg_wr = ~sync_rst_n || (sys_clk_en && w_capture);
    wire [AXI_DATA_WIDTH-1:0] wdata_next = s_axi.wdata;
    always_ff @(posedge sys_clk) begin
        if (reg_wr) reg_wdata <= ~sync_rst_n ? 'b0 : wdata_next;
    end
    //                                                                                                              //
endmodule
`default_nettype wire
