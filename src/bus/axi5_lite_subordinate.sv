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
    output wire [AXI_BYTE_WIDTH-1:0] reg_wstrb,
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
        reg aw_size_err, ar_size_err;
        reg [AXI_BYTE_WIDTH-1:0] wstrb_reg;
        assign s_axi.awready = sys_clk_en && ((curr_axi_state == IDLE) || (curr_axi_state == WAIT_AW));
        assign s_axi.wready = sys_clk_en && ((curr_axi_state == IDLE) || (curr_axi_state == WAIT_W));
        assign s_axi.arready = sys_clk_en && ((curr_axi_state == IDLE) && !(s_axi.awvalid || s_axi.wvalid));

        assign s_axi.bvalid = (curr_axi_state == WRITE_RESP);
        assign s_axi.bresp = aw_size_err ? 2'b10 : 2'b00;

        assign s_axi.rvalid = (curr_axi_state == READ_DATA);
        assign s_axi.rdata = reg_rdata;
        assign s_axi.rresp = ar_size_err ? 2'b10 : 2'b00;
    //                                                                                                               //
    //* ID capture & size check
        wire aw_capture, ar_capture;
        // Capture IDs on handshake
        wire awid_trigger = ~sync_rst_n || aw_capture;
        wire arid_trigger = ~sync_rst_n || ar_capture;
        reg [AXI_ID_WIDTH-1:0] awid_reg, arid_reg;
        always_ff @(posedge sys_clk) begin
            if (awid_trigger) awid_reg <= ~sync_rst_n ? '0 : s_axi.awid;
            if (arid_trigger) arid_reg <= ~sync_rst_n ? '0 : s_axi.arid;
        end
        // Latch size mismatch flags
        always_ff @(posedge sys_clk) begin
            if (awid_trigger) aw_size_err <= ~sync_rst_n ? '0 : (s_axi.awsize != AXI_TX_SIZE);
            if (arid_trigger) ar_size_err <= ~sync_rst_n ? '0 : (s_axi.arsize != AXI_TX_SIZE);
        end
        // Echo IDs on response
        assign s_axi.bid = awid_reg;
        assign s_axi.rid = arid_reg;
    //                                                                                                               //
    //* Control wiring for IDLE
        wire aw_handshake = s_axi.awvalid && s_axi.awready;
        wire w_handshake = s_axi.wvalid && s_axi.wready;
        wire b_handshake = s_axi.bvalid && s_axi.bready;
        wire ar_handshake = s_axi.arvalid && s_axi.arready;
        wire r_handshake = s_axi.rvalid && s_axi.rready;
        wire idle_trigger = aw_handshake || w_handshake || ar_handshake;
        wire [2:0] idle_next_state = (aw_handshake && w_handshake) ? WRITE_RESP :
                                      aw_handshake ? WAIT_W :
                                      w_handshake ? WAIT_AW : READ_DATA;
    //* State machine
        always_comb begin
            case (curr_axi_state)
                IDLE: axi_state_tracker = {idle_trigger, idle_next_state};
                WAIT_W: axi_state_tracker = {w_handshake, WRITE_RESP};
                WAIT_AW: axi_state_tracker = {aw_handshake, WRITE_RESP};
                WRITE_RESP: axi_state_tracker = {b_handshake, IDLE};
                READ_DATA:  axi_state_tracker = {r_handshake, IDLE};
                default: axi_state_tracker = 0;
            endcase
        end

        wire [2:0] next_axi_state = ~sync_rst_n ? 3'b000 : axi_state_tracker[2:0];
        wire change_state = ~sync_rst_n || axi_state_tracker[3];
        always_ff @(posedge sys_clk) begin
            if (change_state) curr_axi_state <= axi_sub_state_t'(next_axi_state);
        end
    //                                                                                                              //
//? Register capture logic
    // Read and write enables to peripheral
        reg write_committed;
        wire write_commit = (curr_axi_state == WRITE_RESP) && !write_committed 
                            && !aw_size_err && (|wstrb_reg);
        assign reg_we = write_commit;

        wire write_committed_next = ~sync_rst_n ? 1'b0 :
                                    (curr_axi_state == WRITE_RESP) && (write_committed || write_commit);
        always_ff @(posedge sys_clk) begin
            if (~sync_rst_n) write_committed <= 1'b0;
            else write_committed <= write_committed_next;
        end
        assign reg_re = (curr_axi_state == IDLE) && ar_handshake 
                        && (axi_sub_state_t'(next_axi_state) == READ_DATA)
                        && (s_axi.arsize == AXI_TX_SIZE);
    //                                                                                                              //
    //* Address capture
    assign aw_capture = (curr_axi_state == IDLE || curr_axi_state == WAIT_AW) && aw_handshake;
    assign ar_capture = (curr_axi_state == IDLE) && ar_handshake;
    wire addr_trigger = ~sync_rst_n || (aw_capture || ar_capture);
    wire [3:0] addr_next = aw_capture ? s_axi.awaddr[3:0] : s_axi.araddr[3:0];
    reg [3:0] addr_reg;
    always_ff @(posedge sys_clk) begin
        if (addr_trigger) addr_reg <= ~sync_rst_n ? 'b0 : addr_next;
    end
    assign reg_addr = (curr_axi_state == IDLE) ? addr_next : addr_reg;
    //                                                                                                              //
    //* Data and strobe capture
    wire w_capture = (curr_axi_state == IDLE || curr_axi_state == WAIT_W) && w_handshake;
    wire reg_wr = ~sync_rst_n || w_capture;
    wire [AXI_DATA_WIDTH-1:0] wdata_next = ~sync_rst_n ? '0 : s_axi.wdata;
    wire [AXI_BYTE_WIDTH-1:0] wstrb_next = ~sync_rst_n ? '0 : s_axi.wstrb;
    always_ff @(posedge sys_clk) begin
        if (reg_wr) begin
            reg_wdata <= wdata_next;
            wstrb_reg <= wstrb_next;
        end
    end
    assign reg_wstrb = wstrb_reg;
    //                                                                                                              //
endmodule
`default_nettype wire
