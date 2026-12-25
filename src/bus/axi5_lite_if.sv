/*
 *Author: vani2620
 *Date created: 20261202
*/

`include "alpharetz_axi5_lib.svh"

interface axi5_lite_if;
    logic [AXI_ID_WIDTH-1:0] awid;
    logic [AXI_ADDR_WIDTH-1:0] awaddr;
    logic [AXI_SIZE_WIDTH-1:0] awsize;
    logic [2:0] awprot;
    logic awvalid;
    logic awready;
    
    logic [AXI_DATA_WIDTH-1:0] wdata;
    logic [AXI_DATA_WIDTH/8-1:0] wstrb;
    logic wvalid;
    logic wready;

    logic [AXI_ID_WIDTH-1:0] bid;
    logic [1:0] bresp;
    logic bvalid;
    logic bready;

    logic [AXI_ID_WIDTH-1:0] arid;
    logic [AXI_ADDR_WIDTH-1:0] araddr;
    logic [AXI_SIZE_WIDTH-1:0] arsize;
    logic [2:0] arprot;
    logic arvalid;
    logic arready;

    logic [AXI_ID_WIDTH-1:0] rid;
    logic [AXI_DATA_WIDTH-1:0] rdata;
    logic [1:0] rresp;
    logic rvalid;
    logic rready;

    modport manager (
        output awid, awaddr, awsize, awprot, awvalid, 
               wdata, wstrb, wvalid, 
               bready, 
               arid, araddr, arsize, arprot, arvalid, 
               rready,
        input awready, 
              wready, 
              bid, bresp, bvalid, 
              arready, 
              rid, rdata, rresp, rvalid
    );

    modport subordinate (
        input awid, awaddr, awsize, awprot, awvalid, 
              wdata, wstrb, wvalid, 
              bready, 
              arid, araddr, arsize, arprot, arvalid, 
              rready,
        output awready, 
               wready, 
               bid, bresp, bvalid, 
               arready, 
               rid, rdata, rresp, rvalid
    );
endinterface
