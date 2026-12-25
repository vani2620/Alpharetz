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
            WRITE_AW_DONE = 3'b010,
            WRITE_W_DONE = 3'b011,
            WRITE_RESP = 3'b100, 
            READ_ADDR = 3'b101, 
            READ_DATA = 3'b110
        } axi_mgr_state_t;
        axi_mgr_state_t curr_axi_state;
        logic [3:0] axi_state_tracker;
    //                                                                                                              //
    //* Address & write data regiters
        reg [AXI_ADDR_WIDTH-1:0] addr_reg;
        reg [AXI_DATA_WIDTH-1:0] wdata_reg;
    //                                                                                                              //
    //* AXI Handshake signals
        assign m_axi.awvalid = (curr_axi_state == WRITE_ADDR) || (curr_axi_state == WRITE_W_DONE);
        assign m_axi.wvalid = (curr_axi_state == WRITE_ADDR) || (curr_axi_state == WRITE_AW_DONE);
        assign m_axi.bready = sys_clk_en && (curr_axi_state == WRITE_RESP);
        assign m_axi.arvalid = (curr_axi_state == READ_ADDR);
        assign m_axi.rready = sys_clk_en && (curr_axi_state == READ_DATA);

        assign m_axi.awprot = '0;
        assign m_axi.arprot = '0;
        assign m_axi.awaddr = addr_reg;
        assign m_axi.wdata = wdata_reg;
        assign m_axi.araddr = addr_reg;
        assign m_axi.wstrb = {(AXI_BYTE_WIDTH){1'b1}};

        assign m_axi.awid = {AXI_ID_WIDTH{1'b0}};
        assign m_axi.arid = {AXI_ID_WIDTH{1'b0}};

        assign m_axi.awsize = AXI_TX_SIZE;
        assign m_axi.arsize = AXI_TX_SIZE;
    //                                                                                                              //
    //* State transition table

        always_comb begin
            case (curr_axi_state)
                IDLE: axi_state_tracker = {mem_req && sys_clk_en, mem_we ? WRITE_ADDR : READ_ADDR};
                WRITE_ADDR: axi_state_tracker = {m_axi.awready || m_axi.wready,
                                                (m_axi.awready && m_axi.wready) ? WRITE_RESP :
                                                m_axi.awready ? WRITE_AW_DONE : WRITE_W_DONE};
                WRITE_AW_DONE: axi_state_tracker = {m_axi.wready, WRITE_RESP};
                WRITE_W_DONE: axi_state_tracker = {m_axi.awready, WRITE_RESP};
                WRITE_RESP: axi_state_tracker = {m_axi.bvalid && m_axi.bready, IDLE};
                READ_ADDR: axi_state_tracker = {m_axi.arready, READ_DATA};
                READ_DATA: axi_state_tracker = {m_axi.rvalid && m_axi.rready, IDLE};
                default: axi_state_tracker = 0;
            endcase
        end

        wire [2:0] next_axi_state = ~sync_rst_n ? 3'b000 : axi_state_tracker[2:0];
        wire change_state = ~sync_rst_n ||axi_state_tracker[3];
        always_ff @(posedge sys_clk) begin
            if (change_state) curr_axi_state <= axi_mgr_state_t'(next_axi_state);
        end
    //                                                                                                              //
//? Address & data registers
    //                                                                                                              //
    //* Address register
        wire addr_trigger = ~sync_rst_n || (sys_clk_en && (curr_axi_state == IDLE) && mem_req);
        always_ff @(posedge sys_clk) begin
            if (addr_trigger) addr_reg <= ~sync_rst_n ? '0 : mem_addr;
        end
    //* Write data register
        wire wdata_trigger = ~sync_rst_n || (sys_clk_en && (curr_axi_state == IDLE) && mem_req && mem_we);
        always_ff @(posedge sys_clk) begin
            if (wdata_trigger) wdata_reg <=  ~sync_rst_n ? '0 : mem_wdata;
        end
    //                                                                                                              //
//? CPU handshaking
    //                                                                                                              //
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
        wire rdata_trigger = ~sync_rst_n || (m_axi.rready && m_axi.rvalid);
        always_ff @(posedge sys_clk) begin
            if (rdata_trigger) mem_rdata <= ~sync_rst_n ? '0 : m_axi.rdata;
        end
    //                                                                                                              //
endmodule
`default_nettype wire
