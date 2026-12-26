`timescale 1ns/1ps
`default_nettype none

// Simulation model with a combinational read and a rising-edge write.
// The testbench initializes the array. CPU reset does not clear data memory.
module dmem (
    input  wire        clk,
    input  wire        re,
    input  wire        we,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    output wire [31:0] rdata,
    output wire        fault
);
    reg [31:0] words [0:255];
    wire [7:0] index;
    wire read_ok, write_ok;

    mem_access guard (
        .addr(addr), .re(re), .we(we), .index(index),
        .read_ok(read_ok), .write_ok(write_ok), .fault(fault)
    );

    assign rdata = read_ok ? words[index] : 32'd0;
    always @(posedge clk)
        if (write_ok)
            words[index] <= wdata;
endmodule

`default_nettype wire
