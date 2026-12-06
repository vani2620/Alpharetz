/*
 *Author: vani2620
 *Date created: 20261121
 */
`default_nettype none
`include "alpharetz_uart_lib.svh"
`include "alpharetz_cpu_lib.svh"

module alpharetz_uart (
    input wire sys_clk,
    input wire sys_clk_en,
    input wire sync_rst_n,

    axi5_lite_if.subordinate s_axi,

    input wire rx_data_in,
    output wire tx_data_out,

    output wire uart_irq
);

//                                                                                                     //
//? Internal signals
    //* UART RX (+ FIFO buffer)
        wire [UART_DATA_WIDTH-1:0] rx_byte;
        wire rx_byte_valid, rx_parity_err, rx_frame_err, rx_active;
        wire [UART_DATA_WIDTH-1:0] rx_buf_data;
        wire rx_buf_empty, rx_buf_full, rx_buf_rd_en;
    //* UART TX (+ FIFO buffer)
        wire [UART_DATA_WIDTH-1:0] tx_buf_data;
        wire tx_buf_empty, tx_buf_full, tx_buf_wr_en, tx_buf_rd_en;
        wire tx_active, tx_complete, tx_start;
    //* CSR & status indicators
        reg ctrl_rx_en, ctrl_tx_en, ctrl_irq_en;
        reg rx_overrun;
        reg [CPU_DATA_WIDTH-1:0] rx_data_reg;
    //* AXI registers
        reg [CPU_DATA_WIDTH-1:0] axi_rdata;
        reg axi_rvalid;
        reg axi_bvalid; 
        reg [1:0] axi_state;




endmodule
`default_nettype wire
