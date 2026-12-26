`timescale 1ns/1ps
`default_nettype none

// The decoder selects the format. All offsets are in bytes.
module imm_gen (
    input  wire [31:0] instr,
    input  wire [1:0]  imm_sel,
    output reg  [31:0] imm
);
    localparam [1:0] IMM_NONE = 2'b00,
                     IMM_I    = 2'b01,
                     IMM_S    = 2'b10,
                     IMM_B    = 2'b11;

    always @* begin
        case (imm_sel)
            IMM_NONE: imm = 32'd0;
            IMM_I:    imm = {{20{instr[31]}}, instr[31:20]};
            IMM_S:    imm = {{20{instr[31]}}, instr[31:25], instr[11:7]};
            // Bit 7 becomes imm[11]. The appended zero already scales the offset.
            IMM_B:    imm = {{19{instr[31]}}, instr[31], instr[7],
                             instr[30:25], instr[11:8], 1'b0};
            default:  imm = 32'd0;
        endcase
    end
endmodule

`default_nettype wire
