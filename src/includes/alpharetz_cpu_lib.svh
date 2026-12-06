/*
 *Author: vani2620
 *Date created: 18012025
*/

// verilog_lint: waive-start macro-name-style
// verilog_lint: waive-start parameter-name-style
`ifndef alpharetz_cpu_lib
`define alpharetz_cpu_lib
parameter int CPU_DATA_WIDTH = 16;
parameter int CPU_REG_COUNT = 16;
localparam int REG_ADDR_WIDTH = $clog2(CPU_REG_COUNT);
parameter int OPCODE_WIDTH = 4;
parameter int FUNCT_CODE_WIDTH = 4;
parameter int CPU_INST_WIDTH = 16;
parameter int LONG_IMM_WIDTH = 8;
parameter int SHORT_IMM_WIDTH = 4;
parameter int FLAG_REG_WIDTH = 8;
typedef enum bit [OPCODE_WIDTH-1:0] {
    ALU_SIMPLE = 4'h1,
    ALU_COMPLEX = 4'h2,
    MEM = 4'h3,
    BZR = 4'h4,
    BNZ = 4'h5,
    JAL = 4'h6,
    LLI = 4'h7,
    LUI = 4'h8,
    AUIPC = 4'h9
} cpu_op_e;

`endif
