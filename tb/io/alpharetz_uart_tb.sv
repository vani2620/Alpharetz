/*
 *Author: vani2620
 *Date created: 20261206
 */

`timescale 1ns/1ps
`include "alpharetz_uart_lib.svh"
`include "alpharetz_axi5_lib.svh"

module alpharetz_uart_tb();
//                                                                                                                  //
//? Signals & interface
    logic sys_clk;
    logic sys_clk_en = 1;
    logic sync_rst_n = 0;

    logic rx_data_in = 1;
    logic tx_data_out;
    logic uart_irq;

    axi5_lite_if axi_if();
//                                                                                                                  //
//? Device under testing
    alpharetz_uart dut (
        .sys_clk    (sys_clk),
        .sys_clk_en (sys_clk_en),
        .sync_rst_n (sync_rst_n),
        .s_axi      (axi_if),
        .rx_data_in (rx_data_in),
        .tx_data_out(tx_data_out),
        .uart_irq   (uart_irq)
    );
//                                                                                                                  //
//? Generate clock
    always #5 sys_clk = ~sys_clk; //100MHz
//                                                                                                                  //
//? AXI manager tasks
    //* Write
        task axi_write(input [AXI_ADDR_WIDTH-1:0] addr, input [AXI_DATA_WIDTH-1:0] data);
            // Address  & data valid
            @(negedge sys_clk);
            axi_if.awaddr = addr;
            axi_if.awvalid = 1;
            axi_if.wdata = data;
            axi_if.wvalid = 1;

            // Wait for ready signals
            @(posedge sys_clk);
            while(!(axi_if.awready && axi_if.wready)) @(posedge sys_clk);
            @(negedge sys_clk)
            axi_if.awvalid = 0;
            axi_if.wvalid = 0;

            // Wait for write responses
            axi_if.bready = 1;
            @(posedge sys_clk);
            while (!axi_if.bvalid) @(posedge sys_clk);
            @(negedge sys_clk);
            axi_if.bready = 0;
            $display("[AXI WRITE] Addr: 0x%04X, Data: 0x%04X", addr, data);
        endtask

    //* Read
        task axi_read(input [AXI_ADDR_WIDTH-1:0] addr, output [AXI_DATA_WIDTH-1:0] data);
            // Address valid
            @(negedge sys_clk)
            axi_if.araddr = addr;
            axi_if.arvalid = 1;

            // Wait for ready signals
            @(posedge sys_clk);
            while (!axi_if.arready) @(posedge sys_clk);
            @(negedge sys_clk);
            axi_if.arvalid = 0;

            // Wait for read data
            axi_if.rready = 1;
            @(posedge sys_clk);
            while(!axi_if.rvalid) @(posedge sys_clk);
            data = axi_if.rdata;
            @(negedge sys_clk);
            axi_if.rready = 0;
            $display("[AXI READ] Addr: 0x%04X, Data: 0x%04X", addr, data);
        endtask
//                                                                                                                  //
//? UART serial tasks
        localparam int BIT_PERIOD = 16 * 10;

    //* RX byte transmit task
        task uart_send_byte(input [UART_DATA_WIDTH-1:0] data);
            $display("[UART RX] Sending byte: 0x%02X", data);
            rx_data_in = 0; // Start bit
            #(BIT_PERIOD);

            for (int i = 0; i < 8; i++) begin
                rx_data_in = data[i];
                #(BIT_PERIOD);
            end

            if (UART_PARITY_EN) begin
                rx_data_in = ^data;
                #(BIT_PERIOD);
            end

            rx_data_in = 1; // Stop bit
            #(BIT_PERIOD);
        endtask
    //* TX byte receive task
        task uart_receive_byte(output [UART_DATA_WIDTH-1:0] data);
            // Wait for start bit
            wait(tx_data_out == 0);
            #(BIT_PERIOD * 1.5); // Center of first data bit
            
            for (int i = 0; i < 8; i++) begin
                data[i] = tx_data_out;
                #(BIT_PERIOD);
            end

            if (UART_PARITY_EN) #(BIT_PERIOD);
            #(BIT_PERIOD);
            $display("[UART TX] Received byte: 0x%02X", data);
        endtask
//? Testing
    //* Testing wires
        logic [AXI_DATA_WIDTH-1:0] read_val;
        logic [UART_DATA_WIDTH-1:0] tx_byte;

        initial begin
            `ifdef WAVE_FILE
                $dumpfile(`WAVE_FILE);
            `else
                $dumpfile("uart_waveform.vcd");
            `endif
            $dumpvars(0, alpharetz_uart_tb);
            $display("=== Starting UART Testbench ===");

            // AXI initialization
            axi_if.awvalid = 0; axi_if.wvalid = 0;
            axi_if.bready = 0;
            axi_if.arvalid = 0; axi_if.rready = 0;
            axi_if.awprot = 3'b000;
            axi_if.arprot = 3'b000;
            axi_if.wstrb = 2'b11;

            // Reset wire
            #100;
            sync_rst_n = 1;
            #50;

            // Test CSR
            $display("'\n--- Test 1: Control register config ---");
            // Enable TX, RX, & IRQ
            axi_write(16'h000c, 16'h0007);

            // Write to TX FIFO & verify TX output
            $display("'\n--- Test 2: UART transmission ---");
            axi_write(16'h0000, 16'h0041);

            uart_receive_byte(tx_byte);
            if (tx_byte !== 8'h41) $error("TX Failed! Expected 0x41, got 0x%02X", tx_byte);

            #(BIT_PERIOD);
            if (uart_irq !== 1) $error("TX IRQ failed to fire!");
            $display("[IRQ] TX IRQ fired correctly.");

            // Read from RX FIFO
            $display("'\n--- Test 3: UART reception ---");
            uart_send_byte(8'h42);

            #(BIT_PERIOD);

            if (uart_irq !== 1) $error("RX IRQ failed to fire!");
            $display("[IRQ] RX IRQ fired correctly.");

            axi_read(16'h0008, read_val);
            if (read_val[0] !== 1'b1) $error("STATUS: RX ready bit not set!");

            axi_read(16'h0004, read_val);
            if (read_val[UART_DATA_WIDTH-1:0] !== 8'h42) begin 
                $error("RX Failed! Expected 0x42, got 0x%02X", read_val[UART_DATA_WIDTH-1:0]);
            end
            $display("RX data verified correctly.");

            // Test FIFO overflow
            $display("'\n--- Test 4: RX FIFO capacity errors ---");
            for (logic[7:0] i = 0; i < 17; i++) begin
                uart_send_byte(8'hA0 + i);
                #(BIT_PERIOD * 2);
            end
            #(BIT_PERIOD * 5);

            $display("Time: %t, FIFO Full: %b, Overrun: %b", $time, dut.rx_fifo_full, dut.rx_overrun);
            axi_read(16'h0008, read_val);
            if(read_val[5] !== 1'b1) $error("STATUS: Overrun error flag failed to trigger.");
            $display("Overrun verified correctly");
            
            axi_write(16'h000C, 16'h0008);
            $display("\n=== Testing complete ===");
            $finish;
        end

 endmodule

