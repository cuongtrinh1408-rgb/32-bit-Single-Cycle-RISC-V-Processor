`timescale 1ns/1ps
`default_nettype none

// Read-only simulation model. The testbench loads words before reset ends.
module imem (
    input  wire [31:0] addr,
    output wire [31:0] instr,
    output wire        fault
);
    reg [31:0] words [0:255];
    wire [7:0] index;
    wire read_ok;

    mem_access guard (
        .addr(addr), .re(1'b1), .we(1'b0), .index(index),
        .read_ok(read_ok), .write_ok(), .fault(fault)
    );
    assign instr = read_ok ? words[index] : 32'd0;
endmodule

`default_nettype wire
