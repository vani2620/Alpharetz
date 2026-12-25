/*
 * Author: vani2620
 * Date created: 20261206
*/
//! WARNING: Deprecated due to changes to AXI interface

`default_nettype none
`include "alpharetz_axi5_lib.svh"
`include "alpharetz_uart_lib.svh"

module alpharetz_uart_csr (
    input wire sys_clk,
    input wire sys_clk_en,
    input wire sync_rst_n,

    // Status flags
    input wire rx_fifo_empty,
    input wire tx_fifo_full,
    input wire rx_parity_err,
    input wire rx_frame_err,
    input wire rx_overrun,
    input wire tx_busy,
    input wire tx_irq,
    input wire rx_busy,

    // UART <-> AXI sub
    input wire [3:0] reg_addr,
    input wire [AXI_DATA_WIDTH-1:0] reg_wdata,
    input wire reg_we,
    input wire reg_re,
    output logic [AXI_DATA_WIDTH-1:0] reg_rdata,

    // UART Control signalling
    output logic ctrl_clr_err,
    output logic ctrl_rx_en,
    output logic ctrl_tx_en,
    output logic ctrl_irq_en,

    output logic tx_fifo_wr_en,
    output logic [UART_DATA_WIDTH-1:0] tx_fifo_wdata,

    output logic rx_fifo_rd_en,
    input wire [UART_DATA_WIDTH-1:0] rx_fifo_rdata
);

//? Control signals
    reg ctrl_clr_err_reg, ctrl_rx_en_reg, ctrl_tx_en_reg, ctrl_irq_en_reg;

    wire ctrl_reg_trigger = ~sync_rst_n || (sys_clk_en && reg_we && (reg_addr[3:2] == 2'b11));
    wire [3:0] ctrl_reg_next = ~sync_rst_n ? 4'b000 : reg_wdata[3:0];
    always_ff @(posedge sys_clk) begin
        if (ctrl_reg_trigger) begin
            {ctrl_clr_err_reg, ctrl_irq_en_reg, ctrl_tx_en_reg, ctrl_rx_en_reg} <= ctrl_reg_next;
        end else if (sys_clk_en) begin
            ctrl_clr_err_reg <= 1'b0;
        end
    end
    assign {ctrl_clr_err, ctrl_irq_en, ctrl_tx_en, ctrl_rx_en} = 
           {ctrl_clr_err_reg, ctrl_irq_en_reg, ctrl_tx_en_reg, ctrl_rx_en_reg};
//? FIFO control
    //* TX FIFO
        assign tx_fifo_wr_en = reg_we && (reg_addr[3:2] ==  2'b00);
        assign tx_fifo_wdata = reg_wdata[UART_DATA_WIDTH-1:0];
    //* RX FIFO
        assign rx_fifo_rd_en = reg_re && (reg_addr[3:2] == 2'b01);
    always_comb begin
        case (reg_addr[3:2])
            2'b00: reg_rdata = 16'h0;
            2'b01: reg_rdata = AXI_DATA_WIDTH'(rx_fifo_rdata);
            2'b10:
                begin
                    reg_rdata = AXI_DATA_WIDTH'({
                        tx_irq,
                        rx_frame_err,
                        rx_parity_err,
                        rx_overrun,
                        tx_busy,
                        rx_busy,
                        tx_fifo_full,
                        rx_fifo_empty,
                        ~rx_fifo_empty
                    });
                end
            2'b11: reg_rdata = AXI_DATA_WIDTH'({ctrl_clr_err, ctrl_irq_en, ctrl_tx_en, ctrl_rx_en});
            default: reg_rdata = 16'h0;
        endcase
    end

`ifdef FORMAL
    reg f_past_valid = 0;
    always @(posedge sys_clk) f_past_valid <= 1'b1;

    initial begin
        assume(!sync_rst_n);
        assume(AXI_DATA_WIDTH >= 16);
    end

    always @(posedge sys_clk) begin
        if (!f_past_valid) begin
            assume(ctrl_clr_err_reg == 1'b0);
            assume(ctrl_irq_en_reg == 1'b0);
            assume(ctrl_rx_en_reg == 1'b0);
            assume(ctrl_tx_en_reg == 1'b0);
        end
        if (f_past_valid) begin
            assume(!(reg_we && reg_re));
            assume(!reg_we || sys_clk_en);
            assume(!reg_re || sys_clk_en); 
            if (!sync_rst_n) assume(!reg_we && !reg_re);
            // Currently vacuous due to re/we being single-cycle pulses
            // Kept for future use.
            if ($past(reg_we) && reg_we) assume($stable(reg_addr) && $stable(reg_wdata));
            if ($past(reg_re) && reg_re) assume($stable(reg_addr));
        end
    end

    always_comb begin
        unique case(reg_addr[3:2])
            2'b00: assert(reg_rdata == '0);
            2'b01: assert(reg_rdata == AXI_DATA_WIDTH'(rx_fifo_rdata));
            2'b10: assert(reg_rdata[AXI_DATA_WIDTH-1:0] == {
                        7'd0, 
                        tx_irq,
                        rx_frame_err,
                        rx_parity_err,
                        rx_overrun,
                        tx_busy,
                        rx_busy,
                        tx_fifo_full,
                        rx_fifo_empty,
                        ~rx_fifo_empty});
            2'b11: assert(reg_rdata[AXI_DATA_WIDTH-1:0] == {
                        12'd0,
                        ctrl_clr_err,
                        ctrl_irq_en,
                        ctrl_tx_en,
                        ctrl_rx_en});
        endcase
    end

    always_comb begin
        assert(tx_fifo_wr_en == (reg_we && (reg_addr[3:2] == 2'b00)));
        assert(rx_fifo_rd_en == (reg_re && (reg_addr[3:2] == 2'b01)));
        if (tx_fifo_wr_en) assert(tx_fifo_wdata == reg_wdata[UART_DATA_WIDTH-1:0]);
    end

    always @(posedge sys_clk) begin
        if (f_past_valid) begin
            if (!($past(sync_rst_n))) begin
                assert(ctrl_clr_err_reg == 1'b0);
                assert(ctrl_irq_en_reg == 1'b0);
                assert(ctrl_rx_en_reg == 1'b0);
                assert(ctrl_tx_en_reg == 1'b0);
            end
            else if ($past(sys_clk_en) && $past(sync_rst_n)) begin 
                if($past(reg_we) && ($past(reg_addr[3:2]) == 2'b11)) begin
                assert({ctrl_clr_err_reg, ctrl_irq_en_reg, ctrl_tx_en_reg, ctrl_rx_en_reg} ==
                        $past(reg_wdata[3:0]));
                end else begin
                    assert(ctrl_clr_err_reg == 1'b0);
                    assert($stable(ctrl_irq_en_reg));
                    assert($stable(ctrl_rx_en_reg));
                    assert($stable(ctrl_tx_en_reg));
                end
            end
            else if (!($past(sys_clk_en)) && $past(sync_rst_n)) begin
                assert($stable(ctrl_clr_err_reg));
                assert($stable(ctrl_irq_en_reg));
                assert($stable(ctrl_rx_en_reg));
                assert($stable(ctrl_tx_en_reg));
            end
        end
    end

    always_comb begin
        assert(ctrl_clr_err == ctrl_clr_err_reg);
        assert(ctrl_irq_en  == ctrl_irq_en_reg);
        assert(ctrl_tx_en   == ctrl_tx_en_reg);
        assert(ctrl_rx_en   == ctrl_rx_en_reg);
    end

    always @(posedge sys_clk) begin
        if (f_past_valid && sync_rst_n) begin
            cover(ctrl_reg_trigger && sys_clk_en && reg_we && reg_addr[3:2] == 2'b11);
            cover(ctrl_clr_err_reg);
            cover(ctrl_irq_en_reg);
            cover(ctrl_tx_en_reg);
            cover(ctrl_rx_en_reg);
            cover(tx_fifo_wr_en);
            cover(rx_fifo_rd_en);
            cover(reg_addr[3:2] == 2'b10 && reg_re && rx_fifo_empty);
            cover(reg_addr[3:2] == 2'b10 && reg_re && !rx_fifo_empty);
            cover(reg_addr[3:2] == 2'b00 && reg_re); 
            cover(reg_addr[3:2] == 2'b10 && reg_re);
            cover(reg_addr[3:2] == 2'b11 && reg_re);            
        end
    end
`endif

endmodule

`default_nettype wire
