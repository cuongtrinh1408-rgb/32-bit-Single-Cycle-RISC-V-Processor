`timescale 1ns/1ps
`default_nettype none

// Test-only specification. Match complete instruction words under ISA masks.
// Each row is {ALU, immediate, branch, use_imm, reg_write, read, write, illegal}.
module control_spec (
    input  wire [31:0] instr,
    output reg  [12:0] expected
);
    wire [31:0] reg_key   = instr & 32'hfe00_707f;
    wire [31:0] other_key = instr & 32'h0000_707f;

    always @* begin
        case (reg_key)
            32'h0000_0033: expected = 13'b0000_00_00_0100_0; // ADD
            32'h4000_0033: expected = 13'b0001_00_00_0100_0; // SUB
            32'h0000_7033: expected = 13'b0010_00_00_0100_0; // AND
            32'h0000_6033: expected = 13'b0011_00_00_0100_0; // OR
            32'h0000_4033: expected = 13'b0100_00_00_0100_0; // XOR
            32'h0000_1033: expected = 13'b0101_00_00_0100_0; // SLL
            32'h0000_5033: expected = 13'b0110_00_00_0100_0; // SRL
            32'h4000_5033: expected = 13'b0111_00_00_0100_0; // SRA
            32'h0000_2033: expected = 13'b1000_00_00_0100_0; // SLT
            32'h0000_3033: expected = 13'b1001_00_00_0100_0; // SLTU
            default: case (other_key)
                32'h0000_0013: expected = 13'b0000_01_00_1100_0; // ADDI
                32'h0000_2003: expected = 13'b0000_01_00_1110_0; // LW
                32'h0000_2023: expected = 13'b0000_10_00_1001_0; // SW
                32'h0000_0063: expected = 13'b0001_11_01_0000_0; // BEQ
                32'h0000_1063: expected = 13'b0001_11_10_0000_0; // BNE
                default:       expected = 13'b0000_00_00_0000_1;
            endcase
        endcase
    end
endmodule

`default_nettype wire
