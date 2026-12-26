`timescale 1ns/1ps
`default_nettype none

// Combinational decoder for the 15 instructions in docs/architecture.md.
// The core is responsible for reset, x0 protection and the next PC.
module control (
    input  wire [31:0] instr,
    output reg  [3:0]  alu_op,
    output reg  [1:0]  imm_sel,
    output reg  [1:0]  branch,
    output reg         alu_src_imm,
    output reg         reg_write,
    output reg         mem_read,
    output reg         mem_write,
    output reg         illegal
);
    wire [6:0] opcode = instr[6:0];
    wire [2:0] funct3 = instr[14:12];
    wire [6:0] funct7 = instr[31:25];

    localparam [3:0] ADD  = 4'd0, SUB  = 4'd1, AND  = 4'd2, OR  = 4'd3,
                     XOR  = 4'd4, SLL  = 4'd5, SRL  = 4'd6, SRA = 4'd7,
                     SLT  = 4'd8, SLTU = 4'd9;
    localparam [1:0] IMM_NONE = 2'b00, IMM_I = 2'b01, IMM_S = 2'b10, IMM_B = 2'b11;
    localparam [1:0] BR_NONE  = 2'b00, BR_EQ = 2'b01, BR_NE = 2'b10;

    always @* begin
        // All unmatched encodings are inert, including unsupported funct fields.
        alu_op      = ADD;
        imm_sel     = IMM_NONE;
        branch      = BR_NONE;
        alu_src_imm = 1'b0;
        reg_write   = 1'b0;
        mem_read    = 1'b0;
        mem_write   = 1'b0;
        illegal     = 1'b1;

        case (opcode)
            7'b0110011: begin // Register-register. Check every bit of funct7.
                illegal = 1'b0;
                case ({funct7, funct3})
                    10'b0000000_000: alu_op = ADD;
                    10'b0100000_000: alu_op = SUB;
                    10'b0000000_111: alu_op = AND;
                    10'b0000000_110: alu_op = OR;
                    10'b0000000_100: alu_op = XOR;
                    10'b0000000_001: alu_op = SLL;
                    10'b0000000_101: alu_op = SRL;
                    10'b0100000_101: alu_op = SRA;
                    10'b0000000_010: alu_op = SLT;
                    10'b0000000_011: alu_op = SLTU;
                    default: illegal = 1'b1;
                endcase
                reg_write = !illegal;
            end

            // In the following formats, instr[31:25] is part of the immediate.
            7'b0010011: if (funct3 == 3'b000) begin // ADDI
                illegal     = 1'b0;
                imm_sel     = IMM_I;
                alu_src_imm = 1'b1;
                reg_write   = 1'b1;
            end
            7'b0000011: if (funct3 == 3'b010) begin // LW
                illegal     = 1'b0;
                imm_sel     = IMM_I;
                alu_src_imm = 1'b1;
                reg_write   = 1'b1;
                mem_read    = 1'b1;
            end
            7'b0100011: if (funct3 == 3'b010) begin // SW
                illegal     = 1'b0;
                imm_sel     = IMM_S;
                alu_src_imm = 1'b1;
                mem_write   = 1'b1;
            end
            7'b1100011: if ((funct3 == 3'b000) || (funct3 == 3'b001)) begin
                illegal     = 1'b0;
                alu_op      = SUB;
                imm_sel     = IMM_B;
                branch      = (funct3 == 3'b000) ? BR_EQ : BR_NE;
            end
            default: illegal = 1'b1;
        endcase
    end
endmodule

`default_nettype wire
