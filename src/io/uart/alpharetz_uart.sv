/*
 *Author: vani2620
 *Date created: 20261121
 */
`default_nettype none
`include "alpharetz_uart_lib.svh"
`include "alpharetz_axi5_lib.svh"
//! WARNING: Deprecated due to changes in AXI modules! Needs updating!

module alpharetz_uart (
    input wire sys_clk,
    input wire sys_clk_en,
    input wire sync_rst_n,

    axi5_lite_if s_axi,

    input wire rx_data_in,
    output wire tx_data_out,

    output wire uart_irq
);

//                                                                                                     //
//? Internal signals
    wire [3:0] reg_addr;
    wire [AXI_DATA_WIDTH-1:0] reg_wdata, reg_rdata;
    wire reg_re, reg_we;

    wire ctrl_clr_err, ctrl_rx_en, ctrl_tx_en, ctrl_irq_en;
    wire tx_fifo_wr_en, rx_fifo_rd_en;
    wire [UART_DATA_WIDTH-1:0] tx_fifo_wdata, rx_fifo_rdata;
    reg tx_irq_flag;

    wire rx_fifo_empty, tx_fifo_full;
    wire rx_parity_err, rx_frame_err; 
    reg rx_overrun;
    wire tx_busy, rx_busy;

    wire [UART_DATA_WIDTH-1:0] rx_byte;
    wire rx_byte_valid;
    wire [UART_DATA_WIDTH-1:0] tx_fifo_data_out;
    wire tx_fifo_empty, tx_fifo_rd_en;
    wire tx_start_pulse, tx_complete;
    wire rx_fifo_full;
//? AXI sub
    axi5_lite_subordinate uart_axi_sub (
        .sys_clk   (sys_clk),
        .sys_clk_en(sys_clk_en),
        .sync_rst_n(sync_rst_n),
        .reg_rdata (reg_rdata),
        .s_axi     (s_axi),
        .reg_addr  (reg_addr),
        .reg_wdata (reg_wdata),
        .reg_we    (reg_we),
        .reg_re    (reg_re)
    );
//? CSR
    alpharetz_uart_csr uart_csr (
        .sys_clk      (sys_clk),
        .sys_clk_en   (sys_clk_en),
        .sync_rst_n   (sync_rst_n),
        .rx_fifo_empty(rx_fifo_empty),
        .tx_fifo_full (tx_fifo_full),
        .rx_parity_err(rx_parity_err),
        .rx_frame_err (rx_frame_err),
        .rx_overrun   (rx_overrun),
        .tx_busy      (tx_busy),
        .tx_irq       (tx_irq_flag),
        .rx_busy      (rx_busy),
        .reg_addr     (reg_addr),
        .reg_wdata    (reg_wdata),
        .reg_we       (reg_we),
        .reg_re       (reg_re),
        .reg_rdata    (reg_rdata),
        .ctrl_clr_err (ctrl_clr_err),
        .ctrl_rx_en   (ctrl_rx_en),
        .ctrl_tx_en   (ctrl_tx_en),
        .ctrl_irq_en  (ctrl_irq_en),
        .tx_fifo_wr_en(tx_fifo_wr_en),
        .tx_fifo_wdata(tx_fifo_wdata),
        .rx_fifo_rd_en(rx_fifo_rd_en),
        .rx_fifo_rdata(rx_fifo_rdata)
    );
//? RX & RX FIFO
    alpharetz_uart_rx uart_rx_inst (
        .sys_clk   (sys_clk),
        .sys_clk_en(sys_clk_en),
        .sync_rst_n(sync_rst_n),
        .start_rx  (ctrl_rx_en),
        .uart_rx   (rx_data_in),
        .rx_data   (rx_byte),
        .parity_err(rx_parity_err),
        .busy      (rx_busy),
        .end_rx    (rx_byte_valid),
        .frame_err (rx_frame_err)
    );

    fifo_queue #(
        .FIFO_DATA_WIDTH(UART_DATA_WIDTH),
        .FIFO_DEPTH     (16)
     ) rx_fifo (
        .clk       (sys_clk),
        .clk_en    (sys_clk_en),
        .sync_rst_n(sync_rst_n),
        .wr_en     (rx_byte_valid),
        .data_in   (rx_byte),
        .rd_en     (rx_fifo_rd_en),
        .data_out  (rx_fifo_rdata),
        .full      (rx_fifo_full),
        .empty     (rx_fifo_empty)
    );
    //* Overrun detection
        wire overrun_trigger = ~sync_rst_n || (sys_clk_en && (rx_byte_valid || (ctrl_clr_err)));
        wire overrun_next = ~sync_rst_n ? 1'b0 :
                            (rx_byte_valid && rx_fifo_full) ? 1'b1 :
                            ctrl_clr_err ? 1'b0 : rx_overrun;
        always_ff @(posedge sys_clk) begin
            if (overrun_trigger) rx_overrun <= overrun_next;
        end
//? TX & TX FIFO
    fifo_queue #(
        .FIFO_DATA_WIDTH(UART_DATA_WIDTH),
        .FIFO_DEPTH     (16)
    ) tx_fifo (
        .clk       (sys_clk),
        .clk_en    (sys_clk_en),
        .sync_rst_n(sync_rst_n),
        .wr_en     (tx_fifo_wr_en),
        .data_in   (tx_fifo_wdata),
        .rd_en     (tx_fifo_rd_en),
        .data_out  (tx_fifo_data_out),
        .full      (tx_fifo_full),
        .empty     (tx_fifo_empty)
    );

    alpharetz_uart_tx uart_tx_inst (
        .sys_clk   (sys_clk),
        .sys_clk_en(sys_clk_en),
        .sync_rst_n(sync_rst_n),
        .tx_data   (tx_fifo_data_out),
        .start_tx  (tx_start_pulse),
        .uart_tx   (tx_data_out),
        .busy      (tx_busy),
        .end_tx    (tx_complete)
    );

    //* Auto-transmit logic
    reg tx_start_pending;
    assign tx_fifo_rd_en = ctrl_tx_en && !tx_busy && !tx_fifo_empty && !tx_start_pending;
    assign tx_start_pulse = tx_start_pending;

    always_ff @(posedge sys_clk) begin
        if (~sync_rst_n) tx_start_pending <= 1'b0;
        else if (sys_clk_en) begin
            if (tx_fifo_rd_en) tx_start_pending <= 1'b1;
            else if (tx_start_pending) tx_start_pending <= 1'b0;
        end
    end
//? Interrupt logic
    wire tx_irq_set = tx_complete && tx_fifo_empty;
    wire tx_irq_clr = tx_fifo_wr_en || (reg_re && reg_addr[3:2] == 2'b10);
    wire tx_irq_trigger = ~sync_rst_n || (sys_clk_en && (tx_irq_set || tx_irq_clr));
    wire tx_irq_next = ~sync_rst_n ? 1'b0 :
                          tx_irq_set ? 1'b1 :
                          tx_irq_clr ? 1'b0 : tx_irq_flag;
    always_ff @(posedge sys_clk) begin
        if (tx_irq_trigger) tx_irq_flag <= tx_irq_next;
    end

    wire irq_rx_ready = !rx_fifo_empty;
    wire irq_error = rx_overrun || rx_parity_err || rx_frame_err;
    wire irq_tx_done = tx_irq_flag;

    assign uart_irq = ctrl_irq_en && (irq_rx_ready || irq_error || irq_tx_done);

endmodule
`default_nettype wire
