`timescale 1ns/1ps
`default_nettype none

// Simulation wrapper. Fetch and data use independent byte address spaces.
// The harness samples fault flags at the clock edge, outside reset.
module rv32_system (
    input  wire clk, rst,
    output wire illegal, imem_fault, dmem_fault
);
    wire [31:0] pc, instr, dmem_addr, dmem_wdata, dmem_rdata;
    wire dmem_re, dmem_we;

    imem rom (.addr(pc), .instr(instr), .fault(imem_fault));

    rv32_core cpu (
        .clk(clk), .rst(rst), .instr(instr), .pc(pc),
        .dmem_addr(dmem_addr), .dmem_wdata(dmem_wdata), .dmem_rdata(dmem_rdata),
        .dmem_re(dmem_re), .dmem_we(dmem_we), .illegal(illegal)
    );

    dmem ram (
        .clk(clk), .re(dmem_re), .we(dmem_we), .addr(dmem_addr),
        .wdata(dmem_wdata), .rdata(dmem_rdata), .fault(dmem_fault)
    );
endmodule

`default_nettype wire
