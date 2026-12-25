# Alpharetz

This is a softcore CPU project I'm doing after realizing that my first one was...more than a little too ambitious for what I am capable of.

The CPU will be a pipelined 16-bit core, with a 16-bit address space, and 16 registers, targeting a Nexys A7-100T FPGA board.

The goal is to be able to run the original Final Fantasy on the core. How I'll achieve that, I have yet to figure out. Stay tuned.

As of Christmas 2026:
- ALU and register file mostly complete, with exception of the divider and flag-handling issues
- UART module completed and verified in simulation with a subset of AXI-5
    - TX and CSR modules formally verified using SVA and SymbiYosys, pending further testing and debugging
    - needs to be debugged and re-verified against most recent changes to AXI interface modules
- Clock divider and FIFO qeues complete and formally verified using SVA
    - verification in simulation pending (though arguably covered by aforementioned UART top-level TB)
- Outstanding
    - revision of UART against changes to AXI interface, testing against specified peripheral target
    - SPI, I2C modules: TX/RX, control and status registers, AXI interfacing, testing against specified peripheral target
    - CPU: instruction fetch, instruction decoder, program counter, branch unit, load-store unit, direct memory access, pipeline registers, forwarding paths, pipeline hazards, control & status registers, ROM
        - simulation & verification of all the above
    - RAM access
    - design constraints & pin-mapping onto Nexys A7 board
    - implementation & flashing
    - everything else up to and including actually running the game

Also, a huge shoutout to LordDeCapo and the LTDS server for mentoring me throughout the course of my journey of learning SystemVerilog. I would highly recommend all who encounter this project to check out his [ProcessORC CPU](https://github.com/LTDS-Capo/ProcessORC), as well as Slicudis' [SRM](https://github.com/SLicudis/SRM) and martandrMC's [PHINIX+](https://github.com/phinixplus).