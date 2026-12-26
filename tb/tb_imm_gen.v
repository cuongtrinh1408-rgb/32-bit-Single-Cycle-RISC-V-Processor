`timescale 1ns/1ps
`default_nettype none

module tb_imm_gen;
    reg  [31:0] instr;
    reg  [1:0]  imm_sel;
    wire [31:0] imm;
    integer checks, k, offset;

    imm_gen dut (.instr(instr), .imm_sel(imm_sel), .imm(imm));

    // Start with a known mathematical value and encode it into an instruction.
    // The expected result is the original value, independent of RTL extraction.
    task automatic check;
        input [1:0] fmt;
        input [31:0] word;
        input integer expected;
        begin
            instr = word;
            imm_sel = fmt;
            #1;
            if (imm !== expected)
                $fatal(1, "imm_sel=%b instr=%08h expected=%0d got=%08h",
                       fmt, word, expected, imm);
            checks = checks + 1;
        end
    endtask

    initial begin
        checks = 0;
        check(2'b00, 32'h0000_0000, 0);
        check(2'b00, 32'hffff_ffff, 0);
        for (k = -2048; k < 2048; k = k + 1) begin
            // ADDI x5, x3, k
            check(2'b01, {k[11:0], 5'd3, 3'b000, 5'd5, 7'b0010011}, k);
            // SW x9, k(x3)
            check(2'b10, {k[11:5], 5'd9, 5'd3, 3'b010, k[4:0], 7'b0100011}, k);
            // BNE x3, x9, offset. Test every even byte displacement.
            offset = 2 * k;
            check(2'b11, {offset[12], offset[10:5], 5'd9, 5'd3, 3'b001,
                          offset[4:1], offset[11], 7'b1100011}, offset);
        end
        if (checks != 12290)
            $fatal(1, "Incomplete test: %0d checks", checks);
        $display("PASS | imm_gen | %0d checks", checks);
        $finish;
    end
endmodule

`default_nettype wire
