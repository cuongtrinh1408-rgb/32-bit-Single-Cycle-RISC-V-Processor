`default_nettype none

// An independent model based on shifts and masks. All input bits are free.
// Bit positions are specified in the RV32I immediate encoding diagram.
module check_imm (
    input wire [31:0] instr,
    input wire [1:0]  imm_sel
);
    wire [31:0] imm;
    imm_gen dut (.instr(instr), .imm_sel(imm_sel), .imm(imm));

    // Sign-extend the upper 12 bits. I uses this value unchanged.
    wire [31:0] upper = $signed(instr) >>> 20;

    // S replaces bits 4:0 with the five bits above the opcode.
    wire [31:0] store_offset = (upper & 32'hffff_ffe0)
                             | ((instr >> 7) & 32'h1f);

    // B replaces bit 11 and bits 4:1. Bit 0 is always clear.
    wire [31:0] branch_offset = (upper & 32'hffff_f7e0)
                              | ((instr & 32'h80) << 4)
                              | ((instr >> 7) & 32'h1e);

    always @* begin
        case (imm_sel)
            2'd0: assert(imm == 32'd0);
            2'd1: assert(imm == upper);
            2'd2: assert(imm == store_offset);
            2'd3: assert(imm == branch_offset);
        endcase
    end
endmodule

`default_nettype wire
