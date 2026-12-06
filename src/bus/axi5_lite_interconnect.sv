/*
 * Author: vani2620
 * Date created: 2026120
*/

`default_nettype none
`include "alpharetz_axi5_lib.svh"

module axi5_lite_interconnect (
    // Interconnect interfaces as subordinate to CPU
    axi5_lite_if.subordinate cpu,

    // and as manager to peripherals
    axi5_lite_if.manager ram,
    axi5_lite_if.manager uart,
    axi5_lite_if.manager spi,
    axi5_lite_if.manager i2c
);

//? Address decoding 
    wire [AXI_ADDR_WIDTH-1:0] target_addr = cpu.awvalid ? cpu.awaddr : cpu.araddr;
    wire sel_ram = (target_addr[15] == 1'b0);
    wire sel_uart = (target_addr[15:4] == 12'h800);
    wire sel_spi = (target_addr[15:4] == 12'h801);
    wire sel_i2c = (target_addr[15:4] == 12'h802);

//? MGR -> SUB signal routing
    assign ram.awaddr = cpu.awaddr; assign ram.wdata = cpu.wdata; assign ram.wstrb = cpu.wstrb;
    assign uart.awaddr = cpu.awaddr; assign uart.wdata = cpu.wdata; assign uart.wstrb = cpu.wstrb;
    assign spi.awaddr = cpu.awaddr; assign spi.wdata = cpu.wdata; assign spi.wstrb = cpu.wstrb;
    assign i2c.awaddr = cpu.awaddr; assign i2c.wdata = cpu.wdata; assign i2c.wstrb = cpu.wstrb;

    assign ram.araddr = cpu.araddr; assign ram.awprot = cpu.awprot; assign ram.arprot = cpu.arprot;
    assign uart.araddr = cpu.araddr; assign uart.awprot = cpu.awprot; assign uart.arprot = cpu.arprot;
    assign spi.araddr = cpu.araddr; assign spi.awprot = cpu.awprot; assign spi.arprot = cpu.arprot;
    assign i2c.araddr = cpu.araddr; assign i2c.awprot = cpu.awprot; assign i2c.arprot = cpu.arprot;

    assign ram.awvalid = cpu.awvalid && sel_ram; assign ram.wvalid = cpu.wvalid && sel_ram; assign ram.arvalid = cpu.arvalid && sel_ram;
    assign uart.awvalid = cpu.awvalid && sel_uart; assign uart.wvalid = cpu.wvalid && sel_uart; assign uart.arvalid = cpu.arvalid && sel_uart;
    assign spi.awvalid = cpu.awvalid && sel_spi; assign spi.wvalid = cpu.wvalid && sel_spi; assign spi.arvalid = cpu.arvalid && sel_spi;
    assign i2c.awvalid = cpu.awvalid && sel_i2c; assign i2c.wvalid = cpu.wvalid && sel_i2c; assign i2c.arvalid = cpu.arvalid && sel_i2c;

    assign ram.bready = cpu.bready; assign ram.rready = cpu.rready;
    assign uart.bready = cpu.bready; assign uart.rready = cpu.rready;
    assign spi.bready = cpu.bready; assign spi.rready = cpu.rready;
    assign i2c.bready = cpu.bready; assign i2c.rready = cpu.rready;

//? SUB -> MGR response routing
    always_comb begin
        case (target_addr)
            2'd0: //RAM 
                begin
                    cpu.awready = ram.awready; cpu.wready = ram.wready; cpu.arready = ram.arready;
                    cpu.bvalid = ram.bvalid; cpu.bresp = ram.bresp;
                    cpu.rvalid = ram.rvalid; cpu.rdata = ram.rdata; cpu.rresp = ram.rresp;
                end
            2'd1: //UART
                begin
                    cpu.awready = uart.awready; cpu.wready = uart.wready; cpu.arready = uart.arready;
                    cpu.bvalid = uart.bvalid; cpu.bresp = uart.bresp;
                    cpu.rvalid = uart.rvalid; cpu.rdata = uart.rdata; cpu.rresp = uart.rresp;
                end
            2'd2: //SPI
                begin
                    cpu.awready = spi.awready; cpu.wready = spi.wready; cpu.arready = spi.arready;
                    cpu.bvalid = spi.bvalid; cpu.bresp = spi.bresp;
                    cpu.rvalid = spi.rvalid; cpu.rdata = spi.rdata; cpu.rresp = spi.rresp;
                end
            2'd3: //I2C
                begin
                    cpu.awready = i2c.awready; cpu.wready = i2c.wready; cpu.arready = i2c.arready;
                    cpu.bvalid = i2c.bvalid; cpu.bresp = i2c.bresp;
                    cpu.rvalid = i2c.rvalid; cpu.rdata = i2c.rdata; cpu.rresp = i2c.rresp;
                end
            default: 
                begin
                    cpu.awready = 1'b0; cpu.wready = 1'b0; cpu.arready = 1'b0;
                    cpu.bvalid = 1'b0; cpu.bresp = 2'b00;
                    cpu.rvalid = 1'b0; cpu.rdata = '0; cpu.rresp = 2'b00;
                end
        endcase
    end

endmodule
`default_nettype wire
