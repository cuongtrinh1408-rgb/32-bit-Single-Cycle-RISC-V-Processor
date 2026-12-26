`timescale 1ns/1ps
`default_nettype none

// 256 aligned words in a 1 KiB byte-addressed window. An idle data port
// ignores the address, even when the ALU is computing an out-of-range value.
module mem_access (
    input  wire [31:0] addr,
    input  wire        re,
    input  wire        we,
    output wire [7:0]  index,
    output reg         read_ok,
    output reg         write_ok,
    output reg         fault
);
    wire aligned = (addr[1:0] == 2'b00);
    wire in_range = (addr[31:10] == 22'd0);
`ifdef SYNTHESIS
    wire known = 1'b1;  // The synthesis and SAT runs use binary inputs.
`else
    wire known = (^addr !== 1'bx); // Reject X/Z even in the eight index bits.
`endif
    wire valid = known && aligned && in_range;
    assign index = addr[9:2];

    always @* begin
        read_ok = 1'b0;
        write_ok = 1'b0;
        fault = 1'b0;
        case ({re, we})
            2'b00: ; // No access
            2'b10: if (valid) read_ok  = 1'b1; else fault = 1'b1;
            2'b01: if (valid) write_ok = 1'b1; else fault = 1'b1;
            default: fault = 1'b1; // Conflicting or unknown enables
        endcase
    end
endmodule

`default_nettype wire
