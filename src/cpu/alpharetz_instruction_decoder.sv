/*
 *Author: vani2620
 *Date created: 06022025
 */

`include "alpharetz_cpu_lib.svh"
`default_nettype none

module alpharetz_instruction_decoder (
    input wire clk,
    input wire clk_en,
    input wire sync_rst_n,
    input wire sys_en,

    input wire [CPU_INST_WIDTH-1:0] instruction,

    output logic [OPCODE_WIDTH-1:0] opcode,
    output logic [OPCODE_WIDTH-1:0] func_code,

    output logic jump_en,
    output logic branch_en,
    output logic [SHORT_IMM_WIDTH-1:0] jump_branch_offset, // imm[4:0]

    output logic u_imm_en, // enable imm[15:8]
    output logic l_imm_en, // enable imm[7:0]
    output logic [LONG_IMM_WIDTH-1:0] immediate,

    output logic wr_en,
    output logic [REG_ADDR_WIDTH-1:0] wr_addr,
    output logic rd_en_a,
    output logic [REG_ADDR_WIDTH-1:0] rd_addr_a,    
    output logic rd_en_b,
    output logic [REG_ADDR_WIDTH-1:0] rd_addr_b,

    output logic ld_en,
    output logic st_en
);



always_comb begin: decode
    opcode = instruction[3:0];
    func_code = instruction[15:12];

    jump_en = 1'b0;
    branch_en = 1'b0;
    jump_branch_offset = 0;
    u_imm_en = 1'b0;
    l_imm_en = 1'b0;
    wr_en = 1'b0;
end

endmodule
`default_nettype wire
