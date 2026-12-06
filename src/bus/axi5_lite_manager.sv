/*
 * Author: vani2620
 * Date created: 20261204
*/

`default_nettype none
`include "alpharetz_axi5_lib.svh"

module axi5_lite_manager (
    input wire sys_clk,
    input wire sys_clk_en,
    input wire sync_rst_n,

    axi5_lite_if.manager m_axi,

    input wire mem_req,
    input wire mem_we,
    input wire [AXI_ADDR_WIDTH-1:0] mem_addr,
    input wire [AXI_DATA_WIDTH-1:0] mem_wdata,
    output reg [AXI_DATA_WIDTH-1:0] mem_rdata,
    output reg mem_ready
);

//? State logic
    //                                                                                                              //
    //* State tracker
        typedef enum bit [2:0] {
            IDLE = 3'b000, 
            WRITE_ADDR = 3'b001, 
            WRITE_RESP = 3'b010, 
            READ_ADDR = 3'b011, 
            READ_DATA = 3'b100
        } axi_mgr_state_t;
        axi_mgr_state_t curr_axi_state;
        logic [3:0] axi_state_tracker;
    //                                                                                                              //
    //* AXI Handshake signals
        assign m_axi.awvalid = (curr_axi_state == WRITE_ADDR);
        assign m_axi.wvalid = (curr_axi_state == WRITE_ADDR);
        assign m_axi.bready = (curr_axi_state == WRITE_RESP);
        assign m_axi.arvalid = (curr_axi_state == READ_ADDR);
        assign m_axi.rready = (curr_axi_state == READ_DATA);

        assign m_axi.awprot = '0;
        assign m_axi.arprot = '0;
        assign m_axi.awaddr = mem_addr;
        assign m_axi.wdata = mem_wdata;
        assign m_axi.araddr = mem_addr;
        assign m_axi.wstrb = {(AXI_BYTE_WIDTH){1'b1}};
    //                                                                                                              //
    //* State transition table
        always_comb begin
            case (curr_axi_state)
                IDLE: axi_state_tracker = {mem_req, mem_we ? WRITE_ADDR : READ_ADDR};
                WRITE_ADDR: axi_state_tracker = {m_axi.awready && m_axi.wready, WRITE_RESP};
                WRITE_RESP: axi_state_tracker = {m_axi.bvalid, IDLE};
                READ_ADDR: axi_state_tracker = {m_axi.arready, READ_DATA};
                READ_DATA: axi_state_tracker = {m_axi.rvalid, IDLE};
                default: axi_state_tracker = 0;
            endcase
        end

        wire [2:0] next_axi_state = ~sync_rst_n ? 3'b000 : axi_state_tracker[2:0];
        wire change_state = ~sync_rst_n || (sys_clk_en && axi_state_tracker[3]);
        always_ff @(posedge sys_clk) begin
            if (change_state) curr_axi_state <= axi_mgr_state_t'(next_axi_state);
        end
    //                                                                                                              //
//? CPU handshaking
    //* Memory signalling
        wire mem_ready_trigger = ~sync_rst_n || sys_clk_en;
        wire mem_ready_next = ~sync_rst_n ? 1'b0 :
                              (((curr_axi_state == WRITE_RESP) ||
                               (curr_axi_state == READ_DATA)) &&
                               (axi_mgr_state_t'(next_axi_state) == IDLE));
        always_ff @(posedge sys_clk) begin
            if (mem_ready_trigger) mem_ready <= mem_ready_next;
        end
    //                                                                                                              //
    //* Read data capture
        wire rdata_trigger = ~sync_rst_n || (sys_clk_en && 
                              (curr_axi_state == READ_DATA) && m_axi.rvalid);
        always_ff @(posedge sys_clk) begin
            if (rdata_trigger) mem_rdata <= ~sync_rst_n ? '0 : m_axi.rdata;
        end

endmodule
`default_nettype wire
