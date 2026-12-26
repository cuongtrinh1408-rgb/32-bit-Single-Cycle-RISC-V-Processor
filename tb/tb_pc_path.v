`timescale 1ns/1ps
`default_nettype none

// Five RTL blocks in a feedback loop. Only clk and rst are driven by the bench.
// This small, combinational instruction lookup is local to the demonstration.
module tb_pc_path;
    reg clk = 0;
    reg rst;
    wire [31:0] pc, pc_next;
    integer checks;

    // Shortened version of the lesson 1 loop. x1 counts from 2 down to 0.
    // Addresses 0x14 onward exercise both BEQ outcomes and the illegal hold.
    function automatic [31:0] demo_word;
        input [31:0] addr;
        begin
            case (addr)
                32'h00: demo_word = 32'h0020_0093; // ADDI x1,x0,2
                32'h04: demo_word = 32'h0000_0113; // ADDI x2,x0,0
                32'h08: demo_word = 32'h0011_0133; // ADD  x2,x2,x1
                32'h0c: demo_word = 32'hfff0_8093; // ADDI x1,x1,-1
                32'h10: demo_word = 32'hfe00_9ce3; // BNE  x1,x0,-8
                32'h14: demo_word = 32'h0020_8463; // BEQ  x1,x2,+8 (not taken)
                32'h18: demo_word = 32'h0000_0463; // BEQ  x0,x0,+8 (taken)
                32'h1c: demo_word = 32'h0630_0113; // ADDI x2,x0,99 (must skip)
                32'h20: demo_word = 32'h0220_81b3; // MUL  x3,x1,x2 (unsupported)
                default: demo_word = 32'h0000_0000;
            endcase
        end
    endfunction

    wire [31:0] instr = demo_word(pc);
    wire [3:0] alu_op;
    wire [1:0] imm_sel, branch;
    wire alu_src_imm, reg_write, mem_read, mem_write, illegal;
    wire [31:0] imm, rdata1, rdata2, result;
    wire zero;
    wire [4:0] rd = instr[11:7];
    wire [31:0] alu_b = alu_src_imm ? imm : rdata2;
    wire rf_we = !rst && !illegal && reg_write && (rd != 5'd0);
    wire take_branch = ((branch == 2'b01) && zero) ||
                       ((branch == 2'b10) && !zero);

    // The immediate is already a signed byte displacement.
    assign pc_next = illegal ? pc : (take_branch ? pc + imm : pc + 32'd4);

    pc_reg addr_reg (.clk(clk), .rst(rst), .pc_next(pc_next), .pc(pc));
    control decode (
        .instr(instr), .alu_op(alu_op), .imm_sel(imm_sel), .branch(branch),
        .alu_src_imm(alu_src_imm), .reg_write(reg_write),
        .mem_read(mem_read), .mem_write(mem_write), .illegal(illegal)
    );
    imm_gen gen_imm (.instr(instr), .imm_sel(imm_sel), .imm(imm));
    regfile rf (
        .clk(clk), .we(rf_we), .rs1(instr[19:15]), .rs2(instr[24:20]),
        .rd(rd), .wdata(result), .rdata1(rdata1), .rdata2(rdata2)
    );
    alu op (.a(rdata1), .b(alu_b), .alu_op(alu_op), .result(result), .zero(zero));

    always #5 clk = ~clk;

    // PC values below are expectations only. They never drive the circuit.
    // A zero destination here means there must be no register write.
    task automatic step;
        input [31:0] here, next_addr;
        input taken, bad;
        input [4:0] dest;
        input [31:0] value;
        begin
            #1;
            if (pc !== here || pc_next !== next_addr)
                $fatal(1, "pc=%h next=%h expected %h -> %h", pc, pc_next, here, next_addr);
            if ({take_branch,illegal,mem_read,mem_write} !== {taken,bad,2'b00})
                $fatal(1, "pc=%h branch=%b illegal=%b mem=%b%b",
                       pc, take_branch, illegal, mem_read, mem_write);
            if ((rf_we !== (dest != 0)) || ((dest != 0) && (rd !== dest || result !== value)))
                $fatal(1, "pc=%h we=%b rd=%0d result=%h", pc, rf_we, rd, result);
            @(posedge clk);
            #1;
            if (pc !== next_addr)
                $fatal(1, "PC after edge=%h expected=%h", pc, next_addr);
            checks = checks + 1;
            @(negedge clk);
        end
    endtask

    initial begin
        checks = 0;
        rst = 1;
        if ($test$plusargs("dump")) begin
            $dumpfile("sim/pc_path.vcd");
            $dumpvars(0, tb_pc_path);
        end
        @(posedge clk);
        #1;
        if (pc !== 0 || rf_we !== 0)
            $fatal(1, "Startup reset failed");
        checks = checks + 1;
        @(negedge clk);
        rst = 0;

        //    pc       next    take bad  rd value       rising edge
        step(32'h00, 32'h04,   0,   0,   1,   2); //  15 ns
        step(32'h04, 32'h08,   0,   0,   2,   0); //  25 ns
        step(32'h08, 32'h0c,   0,   0,   2,   2); //  35 ns
        step(32'h0c, 32'h10,   0,   0,   1,   1); //  45 ns
        step(32'h10, 32'h08,   1,   0,   0,   0); //  55 ns BNE taken
        step(32'h08, 32'h0c,   0,   0,   2,   3); //  65 ns
        step(32'h0c, 32'h10,   0,   0,   1,   0); //  75 ns
        step(32'h10, 32'h14,   0,   0,   0,   0); //  85 ns BNE falls through
        step(32'h14, 32'h18,   0,   0,   0,   0); //  95 ns BEQ falls through
        step(32'h18, 32'h20,   1,   0,   0,   0); // 105 ns BEQ skips 0x1c
        step(32'h20, 32'h20,   0,   1,   0,   0); // 115 ns illegal hold

        // Assert reset at 120 ns. A synchronous reset waits until 125 ns.
        rst = 1;
        #2;
        if (pc !== 32'h20)
            $fatal(1, "PC reset before rising edge");
        @(posedge clk);
        #1;
        if (pc !== 0 || rf_we !== 0)
            $fatal(1, "Recovery reset failed");
        checks = checks + 1;
        @(negedge clk);
        if (checks != 13)
            $fatal(1, "Incomplete test: %0d checks", checks);
        $display("PASS | pc_path | %0d checks", checks);
        $finish;
    end

    initial begin
        #200;
        $fatal(1, "PC demo timed out");
    end
endmodule

`default_nettype wire
