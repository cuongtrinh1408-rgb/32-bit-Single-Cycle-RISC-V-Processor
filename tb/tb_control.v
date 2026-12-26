`timescale 1ns/1ps
`default_nettype none

module tb_control;
    reg [31:0] instr;
    wire [3:0] alu_op;
    wire [1:0] imm_sel, branch;
    wire alu_src_imm, reg_write, mem_read, mem_write, illegal;
    wire [12:0] expected;
    wire [12:0] actual = {alu_op, imm_sel, branch, alu_src_imm,
                          reg_write, mem_read, mem_write, illegal};
    integer key, valid_count;

    control dut (
        .instr(instr), .alu_op(alu_op), .imm_sel(imm_sel), .branch(branch),
        .alu_src_imm(alu_src_imm), .reg_write(reg_write),
        .mem_read(mem_read), .mem_write(mem_write), .illegal(illegal)
    );
    control_spec spec (.instr(instr), .expected(expected));

    initial begin
        valid_count = 0;
        // Vary all combinations of bits 31:25, 14:12 and 6:0.
        // The other 15 bits are fixed here and free in the formal check.
        for (key = 0; key < 131072; key = key + 1) begin
            instr = {key[16:10], 5'd2, 5'd1, key[9:7], 5'd3, key[6:0]};
            #1;
            if (actual !== expected)
                $fatal(1, "instr=%08h got=%013b expected=%013b", instr, actual, expected);
            if (!illegal)
                valid_count = valid_count + 1;
        end
        // Ten R keys. Five other operations accept all 128 upper fields.
        if (valid_count != 650)
            $fatal(1, "Expected 650 accepted keys, got %0d", valid_count);
        $display("PASS | control | %0d checks", key);
        $display("Decode keys | %0d accepted | %0d rejected", valid_count, key-valid_count);
        $finish;
    end
endmodule

`default_nettype wire
