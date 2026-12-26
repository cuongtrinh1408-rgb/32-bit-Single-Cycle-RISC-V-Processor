`timescale 1ns/1ps
`default_nettype none

// All 32 bits are unconstrained. The specification is independent of the RTL.
module check_control (input wire [31:0] instr);
    wire [3:0] alu_op;
    wire [1:0] imm_sel, branch;
    wire alu_src_imm, reg_write, mem_read, mem_write, illegal;
    wire [12:0] expected;
    wire [12:0] actual = {alu_op, imm_sel, branch, alu_src_imm,
                          reg_write, mem_read, mem_write, illegal};

    control dut (
        .instr(instr), .alu_op(alu_op), .imm_sel(imm_sel), .branch(branch),
        .alu_src_imm(alu_src_imm), .reg_write(reg_write),
        .mem_read(mem_read), .mem_write(mem_write), .illegal(illegal)
    );
    control_spec spec (.instr(instr), .expected(expected));

    always @* begin
        assert(actual == expected);
        assert(!(mem_read && mem_write));
        if (illegal)
            assert(actual[12:1] == 12'b0);
        if (mem_read)
            assert(reg_write && alu_src_imm && (imm_sel == 2'b01));
        if (mem_write)
            assert(!reg_write && alu_src_imm && (imm_sel == 2'b10));
        if (branch != 2'b00) begin
            assert(!reg_write && !mem_read && !mem_write && !alu_src_imm);
            assert((alu_op == 4'd1) && (imm_sel == 2'b11));
        end
    end
endmodule

`default_nettype wire
