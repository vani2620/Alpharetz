/*
 *Author: vani2620
 *Date created: 08012025
 */

`include "alpharetz_cpu_lib.svh"
`default_nettype none
// verilog_lint: waive-start line-length
// verilog_lint: waive-start parameter-name-style

module alpharetz_alu (
    input wire clk,
    input wire clk_en,
    input wire sync_rst_n,
    input wire sys_en,

    input wire [OPCODE_WIDTH-1:0] opcode,
    input wire [FUNCT_CODE_WIDTH-1:0] funct_code,

    input wire [SHORT_IMM_WIDTH-1:0] s_imm,

    input wire carry_in,
    input wire [CPU_DATA_WIDTH-1:0] src_1,
    input wire [CPU_DATA_WIDTH-1:0] src_2,

    input wire set_flag,

    output wire [CPU_DATA_WIDTH-1:0] result,
    output reg [FLAG_REG_WIDTH-1:0] flag_reg
);

wire [(OPCODE_WIDTH+FUNCT_CODE_WIDTH-1):0] alu_op = {opcode, funct_code};
wire op_addsub = ((alu_op & 8'hFC) == 8'h10) | ((alu_op & 8'hFE) == 8'h20);

logic [CPU_DATA_WIDTH-1:0] add_b;
logic add_sub;
logic cin;

wire op_incdec = (alu_op & 8'hFE) == 8'h12;   // 0x12, 0x13
wire op_adcsbb = (alu_op & 8'hFE) == 8'h20;   // 0x20, 0x21

assign add_b   = op_incdec ? '0 : src_2;
assign add_sub = alu_op[0] & op_addsub; 
assign cin = op_incdec | (op_adcsbb & carry_in);

logic [CPU_DATA_WIDTH-1:0] sum_diff;
logic cout;
logic arith_ovf;

adder_subtractor #(
    .DATA_WIDTH(CPU_DATA_WIDTH)
) alu_add_sub (
    .mode            (add_sub),
    .arg_a           (src_1),
    .arg_b           (add_b),
    .carry_in        (cin),
    .sum             (sum_diff),
    .carry_out       (cout),
    .overflow        (arith_ovf)
);

wire [CPU_DATA_WIDTH-1:0] sll_val = src_1 << s_imm;
wire [CPU_DATA_WIDTH-1:0] slr_val = src_1 >> s_imm;
wire [CPU_DATA_WIDTH-1:0] sar_val = $unsigned($signed(src_1) >>> s_imm);
wire [CPU_DATA_WIDTH-1:0] ror_val = (src_1 >> s_imm) | (src_1 << (CPU_DATA_WIDTH - s_imm));
wire [CPU_DATA_WIDTH-1:0] rol_val = (src_1 << s_imm) | (src_1 >> (CPU_DATA_WIDTH - s_imm));

wire cmp_sltu = $unsigned(src_1) <  $unsigned(src_2);
wire cmp_seq  = (src_1 == src_2);
wire cmp_sge  = $signed(src_1)   >= $signed(src_2);
wire cmp_sgeu = $unsigned(src_1) >= $unsigned(src_2);

wire signed [2*CPU_DATA_WIDTH-1:0] mul_ss = $signed(src_1) * $signed(src_2);
wire signed [2*CPU_DATA_WIDTH-1:0] mul_su = $signed(src_1) * $signed({1'b0, src_2});
wire        [2*CPU_DATA_WIDTH-1:0] mul_uu = $unsigned(src_1) * $unsigned(src_2);

logic [4:0] tz_count, lz_count;
always_comb begin
    tz_count = 5'($unsigned(CPU_DATA_WIDTH));
    for (int i = CPU_DATA_WIDTH-1; i >= 0; i--)
        if (src_1[i]) tz_count = i[4:0];
end
always_comb begin
    lz_count = 5'($unsigned(CPU_DATA_WIDTH));
    for (int i = 0; i < CPU_DATA_WIDTH; i++)
        if (src_1[CPU_DATA_WIDTH - 1 - i]) lz_count = i[4:0];
end

logic [CPU_DATA_WIDTH-1:0] alu_result;
always_comb begin
    unique case(alu_op)
        8'h10, 8'h11, 8'h12, 8'h13, 8'h20, 8'h21: alu_result = sum_diff;
        // ADD, SUB, DEC, INC, ADC, SBB

        8'h14: alu_result = src_1 & src_2; // AND
        8'h15: alu_result = src_1 | src_2; // OR
        8'h16: alu_result = src_1 ^ src_2; // XOR

        8'h17: alu_result = sll_val; // SLL
        8'h18: alu_result = slr_val; // SLR
        8'h19: alu_result = sar_val; // SAR
        8'h1a: alu_result = ror_val; // ROR
        8'h1b: alu_result = rol_val; // ROL

        8'h1c: alu_result = CPU_DATA_WIDTH'(cmp_sltu); // SLTU
        8'h1d: alu_result = CPU_DATA_WIDTH'(cmp_seq);  // SEQ
        8'h1e: alu_result = CPU_DATA_WIDTH'(cmp_sge);  // SGE
        8'h1f: alu_result = CPU_DATA_WIDTH'(cmp_sgeu); // SGEU

        8'h22: alu_result = mul_ss[CPU_DATA_WIDTH-1:0]; // MUL
        8'h23: alu_result = mul_ss[2*CPU_DATA_WIDTH-1:CPU_DATA_WIDTH]; // MULH
        8'h24: alu_result = mul_uu[2*CPU_DATA_WIDTH-1:CPU_DATA_WIDTH]; // MULHU
        8'h25: alu_result = mul_su[2*CPU_DATA_WIDTH-1:CPU_DATA_WIDTH]; // MULHSU

        //? TODO: DIVU, DIV, REMU, REM
        8'h2a: alu_result = CPU_DATA_WIDTH'(tz_count); // CTZ
        8'h2b: alu_result = CPU_DATA_WIDTH'(lz_count); // CLZ
    endcase
end
assign result = alu_result;

wire [CPU_DATA_WIDTH-1:0] sll_ovf_mask = ~('1 >> s_imm);
wire [CPU_DATA_WIDTH-1:0] slr_unf_mask = ~('1 << s_imm);

wire sll_ovf = (alu_op == 8'h17) && (|(src_1 & sll_ovf_mask));
wire slr_unf = (alu_op == 8'h18 || alu_op == 8'h19) && (|(src_1 & slr_unf_mask));

wire zero = (alu_result == '0);
wire carry = op_addsub & cout;
wire overflow = (op_addsub & arith_ovf) | sll_ovf;
wire underflow = slr_unf;
wire negative = alu_result[CPU_DATA_WIDTH-1];
wire parity = ^alu_result;
wire half_carry = 1'b0;

wire flag_trigger = ~sync_rst_n || (clk_en && sys_en && set_flag);
always_ff @(posedge clk) begin
    if (flag_trigger)
        flag_reg <= {1'b0, parity, negative, half_carry, underflow, overflow, carry, zero};    
end

endmodule

`default_nettype wire
