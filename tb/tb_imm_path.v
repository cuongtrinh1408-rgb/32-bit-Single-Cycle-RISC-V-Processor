`timescale 1ns/1ps
`default_nettype none

// Seven directed probes. The bench supplies control and PC values.
// There is no instruction fetch, decoder or data memory in this test.
module tb_imm_path;
    localparam [1:0] NONE = 2'b00, I = 2'b01, S = 2'b10, B = 2'b11;
    reg clk = 0;
    reg [31:0] instr, pc;
    reg [1:0] imm_sel;
    reg we;
    integer checks;

    wire [31:0] imm, rdata1, rdata2, alu_b, result, target;
    wire [4:0] rs1 = instr[19:15];
    // I-format instructions do not consume a second register.
    wire [4:0] rs2 = (imm_sel == I) ? 5'd0 : instr[24:20];
    wire [4:0] rd  = instr[11:7];
    wire use_imm = (imm_sel == I) || (imm_sel == S);
    wire [3:0] alu_op = (imm_sel == B) ? 4'd1 : 4'd0;
    wire zero;

    assign alu_b  = use_imm ? imm : rdata2;
    assign target = (imm_sel == B) ? pc + imm : 32'd0;

    imm_gen gen_imm (.instr(instr), .imm_sel(imm_sel), .imm(imm));
    regfile rf (
        .clk(clk), .we(we), .rs1(rs1), .rs2(rs2), .rd(rd),
        .wdata(result), .rdata1(rdata1), .rdata2(rdata2)
    );
    alu op (.a(rdata1), .b(alu_b), .alu_op(alu_op), .result(result), .zero(zero));

    always #5 clk = ~clk;

    task automatic probe;
        input [31:0] at_pc, word;
        input [1:0] fmt;
        input write_en;
        input [31:0] want_imm, want_result, want_target, want_rdata2;
        begin
            pc = at_pc;
            instr = word;
            imm_sel = fmt;
            we = write_en;
            #1; // Sample before write-back, including when rd equals rs1.
            if ({imm, result, target, rdata2, zero} !==
                {want_imm, want_result, want_target, want_rdata2, (want_result == 0)})
                $fatal(1, "instr=%h imm=%h result=%h target=%h rdata2=%h zero=%b",
                       instr, imm, result, target, rdata2, zero);
            checks = checks + 1;
            @(negedge clk);
        end
    endtask

    initial begin
        checks = 0;
        if ($test$plusargs("dump")) begin
            $dumpfile("sim/imm_path.vcd");
            $dumpvars(0, tb_imm_path);
        end
        // First five words of the lesson 1 sum program, through the first BNE.
        //     PC    instruction    fmt we  imm   ALU target rs2_data
        probe(32'h00, 32'h00a0_0093, I,   1,  10,  10,     0,  0); // ADDI x1,x0,10
        probe(32'h04, 32'h0000_0113, I,   1,   0,   0,     0,  0); // ADDI x2,x0,0
        probe(32'h08, 32'h0011_0133, NONE,1,   0,  10,     0, 10); // ADD x2,x2,x1
        probe(32'h0c, 32'hfff0_8093, I,   1,  -1,   9,     0,  0); // ADDI x1,x1,-1
        probe(32'h10, 32'hfe00_9ce3, B,   0,  -8,   9,     8,  0); // BNE x1,x0,-8

        // Independent address probes. No store or load is committed.
        probe(32'h20, 32'h0020_2623, S,   0,  12,  12,     0, 10); // SW x2,12(x0)
        probe(32'h24, 32'h00c0_2183, I,   0,  12,  12,     0,  0); // LW x3,12(x0)
        if (checks != 7)
            $fatal(1, "Incomplete test: %0d checks", checks);
        $display("PASS | imm_gen + regfile + alu | %0d checks", checks);
        $finish;
    end
endmodule

`default_nettype wire
