/*
 * Author: vani2620
 * Date created: 2026120
*/

`default_nettype none
`include "alpharetz_axi5_lib.svh"

module axi5_lite_interconnect (
    input wire sys_clk,
    input wire sys_clk_en,
    input wire sync_rst_n,
    // Interconnect interfaces as subordinate to CPU
    axi5_lite_if.subordinate cpu,

    // and as manager to peripherals
    axi5_lite_if.manager ram,
    axi5_lite_if.manager uart,
    axi5_lite_if.manager spi,
    axi5_lite_if.manager i2c
);

//? Address decoding 
    //* Write channel decode
        wire [AXI_ADDR_WIDTH-1:0] aw_addr = cpu.awaddr;
        wire aw_sel_ram  = (aw_addr[15] == 1'b0);
        wire aw_sel_uart = (aw_addr[15:4] == 12'h800);
        wire aw_sel_spi  = (aw_addr[15:4] == 12'h801);
        wire aw_sel_i2c  = (aw_addr[15:4] == 12'h802);
        wire aw_addr_valid = aw_sel_ram || aw_sel_uart || aw_sel_spi || aw_sel_i2c;
        wire [1:0] aw_sub = aw_sel_ram  ? 2'd0 :
                              aw_sel_uart ? 2'd1 :
                              aw_sel_spi  ? 2'd2 : 2'd3;
    //                                                                                                              //
    //* Read channel decode
        wire [AXI_ADDR_WIDTH-1:0] ar_addr = cpu.araddr;
        wire ar_sel_ram  = (ar_addr[15] == 1'b0);
        wire ar_sel_uart = (ar_addr[15:4] == 12'h800);
        wire ar_sel_spi  = (ar_addr[15:4] == 12'h801);
        wire ar_sel_i2c  = (ar_addr[15:4] == 12'h802);
        wire [1:0] ar_sub = ar_sel_ram  ? 2'd0 :
                              ar_sel_uart ? 2'd1 :
                              ar_sel_spi  ? 2'd2 : 2'd3;
    //                                                                                                              //
//? Transaction tracking
    //                                                                                                              //
    //* Write sub tracker
        reg [1:0] wr_sub;
        wire wr_sub_trigger = ~sync_rst_n || (sys_clk_en && cpu.awvalid && cpu.awready);
        always_ff @(posedge sys_clk) begin
            if (wr_sub_trigger) wr_sub <= ~sync_rst_n ? 2'd0 : aw_sub;
        end
    //                                                                                                              //
    //* Read sub tracker
        reg [1:0] rd_sub;
        wire rd_sub_trigger = ~sync_rst_n || (sys_clk_en && cpu.arvalid && cpu.arready);
        always_ff @(posedge sys_clk) begin
            if (rd_sub_trigger) rd_sub <= ~sync_rst_n ? 2'd0 : ar_sub;
        end
    //                                                                                                              //
//? MGR -> SUB signal routing
    //                                                                                                              //
    //* ID & size broadcast
        assign ram.awid = cpu.awid; assign ram.awsize = cpu.awsize;
        assign uart.awid = cpu.awid; assign uart.awsize = cpu.awsize;
        assign spi.awid = cpu.awid; assign spi.awsize = cpu.awsize;
        assign i2c.awid = cpu.awid; assign i2c.awsize = cpu.awsize;

        assign ram.arid = cpu.arid; assign ram.arsize = cpu.arsize;
        assign uart.arid = cpu.arid; assign uart.arsize = cpu.arsize;
        assign spi.arid = cpu.arid; assign spi.arsize = cpu.arsize;
        assign i2c.arid = cpu.arid; assign i2c.arsize = cpu.arsize;
    //                                                                                                              //
    //* Address & write data broadcast
        assign ram.awaddr = cpu.awaddr; assign ram.wdata = cpu.wdata; assign ram.wstrb = cpu.wstrb;
        assign uart.awaddr = cpu.awaddr; assign uart.wdata = cpu.wdata; assign uart.wstrb = cpu.wstrb;
        assign spi.awaddr = cpu.awaddr; assign spi.wdata = cpu.wdata; assign spi.wstrb = cpu.wstrb;
        assign i2c.awaddr = cpu.awaddr; assign i2c.wdata = cpu.wdata; assign i2c.wstrb = cpu.wstrb;

        assign ram.araddr = cpu.araddr; assign ram.awprot = cpu.awprot; assign ram.arprot = cpu.arprot;
        assign uart.araddr = cpu.araddr; assign uart.awprot = cpu.awprot; assign uart.arprot = cpu.arprot;
        assign spi.araddr = cpu.araddr; assign spi.awprot = cpu.awprot; assign spi.arprot = cpu.arprot;
        assign i2c.araddr = cpu.araddr; assign i2c.awprot = cpu.awprot; assign i2c.arprot = cpu.arprot;
    //                                                                                                              //
    //* AW channel
        assign ram.awvalid = cpu.awvalid && aw_sel_ram;
        assign uart.awvalid = cpu.awvalid && aw_sel_uart;
        assign spi.awvalid = cpu.awvalid && aw_sel_spi;
        assign i2c.awvalid = cpu.awvalid && aw_sel_i2c;
    //                                                                                                              //
    //* W channel
        wire [1:0] w_sub = cpu.awvalid ? aw_sub : wr_sub;
        wire w_sub_valid = cpu.awvalid ? aw_addr_valid : 1'b1;
        assign ram.wvalid = cpu.wvalid && w_sub_valid && (w_sub == 2'd0);
        assign uart.wvalid = cpu.wvalid && w_sub_valid && (w_sub == 2'd1);
        assign spi.wvalid = cpu.wvalid && w_sub_valid && (w_sub == 2'd2);
        assign i2c.wvalid = cpu.wvalid && w_sub_valid && (w_sub == 2'd3);
    //                                                                                                              //
    //* AR channel
        assign ram.arvalid = cpu.arvalid && ar_sel_ram;
        assign uart.arvalid = cpu.arvalid && ar_sel_uart;
        assign spi.arvalid = cpu.arvalid && ar_sel_spi;
        assign i2c.arvalid = cpu.arvalid && ar_sel_i2c;
    //                                                                                                              //
    //* B and R ready
        assign ram.bready = cpu.bready && (wr_sub == 2'd0);
        assign uart.bready = cpu.bready && (wr_sub == 2'd1);
        assign spi.bready = cpu.bready && (wr_sub == 2'd2);
        assign i2c.bready = cpu.bready && (wr_sub == 2'd3);

        assign ram.rready = cpu.rready && (rd_sub == 2'd0);
        assign uart.rready = cpu.rready && (rd_sub == 2'd1);
        assign spi.rready = cpu.rready && (rd_sub == 2'd2);
        assign i2c.rready = cpu.rready && (rd_sub == 2'd3);
    //                                                                                                              //

//? SUB -> MGR response routing
    //* AW ready
        always_comb begin
            if (aw_sel_ram)       cpu.awready = ram.awready;
            else if (aw_sel_uart) cpu.awready = uart.awready;
            else if (aw_sel_spi)  cpu.awready = spi.awready;
            else if (aw_sel_i2c)  cpu.awready = i2c.awready;
            else                  cpu.awready = 1'b0;
        end
    //                                                                                                              //
    //* W ready
        always_comb begin
            if (!w_sub_valid)       cpu.wready = 1'b0;
            else if (w_sub == 2'd0) cpu.wready = ram.wready;
            else if (w_sub == 2'd1) cpu.wready = uart.wready;
            else if (w_sub == 2'd2) cpu.wready = spi.wready;
            else                      cpu.wready = i2c.wready;
        end
    //                                                                                                              //
    //* AR ready
        always_comb begin
            if (ar_sel_ram)       cpu.arready = ram.arready;
            else if (ar_sel_uart) cpu.arready = uart.arready;
            else if (ar_sel_spi)  cpu.arready = spi.arready;
            else if (ar_sel_i2c)  cpu.arready = i2c.arready;
            else                  cpu.arready = 1'b0;
        end
    //                                                                                                              //
    //* B response
        always_comb begin
            case (wr_sub)
                2'd0: 
                    begin 
                        cpu.bvalid = ram.bvalid;  cpu.bresp = ram.bresp; cpu.bid = ram.bid;
                    end
                2'd1: 
                    begin 
                        cpu.bvalid = uart.bvalid; cpu.bresp = uart.bresp; cpu.bid = uart.bid;
                    end
                2'd2: 
                    begin 
                        cpu.bvalid = spi.bvalid;  cpu.bresp = spi.bresp; cpu.bid = spi.bid;
                    end
                2'd3:
                    begin 
                        cpu.bvalid = i2c.bvalid;  cpu.bresp = i2c.bresp; cpu.bid = i2c.bid;
                    end
                default: {cpu.bvalid, cpu.bresp, cpu.bid} = '0;
            endcase
        end
    //                                                                                                              //
    //* R response
        always_comb begin
            case (rd_sub)
                2'd0: 
                    begin 
                        cpu.rvalid = ram.rvalid;  cpu.rdata = ram.rdata;  cpu.rresp = ram.rresp;
                        cpu.rid = ram.rid;  
                    end
                2'd1:
                    begin 
                        cpu.rvalid = uart.rvalid; cpu.rdata = uart.rdata; cpu.rresp = uart.rresp;
                        cpu.rid = uart.rid;
                    end
                2'd2: 
                    begin 
                        cpu.rvalid = spi.rvalid;  cpu.rdata = spi.rdata;  cpu.rresp = spi.rresp;  
                        cpu.rid = spi.rid;
                    end
                2'd3:
                    begin 
                        cpu.rvalid = i2c.rvalid;  cpu.rdata = i2c.rdata;  cpu.rresp = i2c.rresp;
                        cpu.rid = i2c.rid;
                    end
                default: {cpu.rvalid, cpu.rdata, cpu.rresp, cpu.rid} = '0;
            endcase
        end
    //                                                                                                              //

endmodule
`default_nettype wire
