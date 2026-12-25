# The information in this document is outdated and deprecated

Specs
- 16 bit data width
- 16 bit address width
- 16 registers
- 2 operand
- flags

Instructions
- ALU
	- ADD, SUB
		- dest ±= src
	- MUL
		- dest *= src
		- lower 16 bits of multiplication
	- MULH
		- upper 16 bits of signed-signed multiplication
	- MULHSU
		- upper 16 bits of signed-unsigned multiplication
	- MULHU
		- store upper 16 bits of unsigned-unsigned multiplication
	- AND, OR, XOR
		- see above
	- SLL, SLR, SAR, ROR, ROL
		- field src replaced by sh_amt
	- SLT(U), SEQ, SGE(U)
		- dest = (dest CMP src)
- Control flow
	- JL
		- dest = pc + 2
		- pc += src
	- BZR, BNZ
- Memory
	- LDB, LDW, LDD, LDQ
	- STB, STW, STD, STQ
- Misc
	- LDI