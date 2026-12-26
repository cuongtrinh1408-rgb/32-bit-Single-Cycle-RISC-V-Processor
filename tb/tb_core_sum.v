`timescale 1ns/1ps
`default_nettype none

// PC-driven run of the original seven-word program. This bench only needs
// one data word. The reusable 256-word memory models belong to lesson 8.
module tb_core_sum;
    reg clk = 0;
    reg rst;
    reg [31:0] rom [0:6];
    reg [31:0] word0 = 0;
    wire [31:0] pc, dmem_addr, dmem_wdata;
    wire dmem_re, dmem_we, illegal;
    wire valid_pc = (pc[1:0] == 0) && (pc <= 32'h18);
    wire [31:0] instr = valid_pc ? rom[pc[4:2]] : 32'd0;
    wire [31:0] dmem_rdata = (dmem_re && dmem_addr == 0) ? word0 : 32'd0;

    rv32_core dut (
        .clk(clk), .rst(rst), .instr(instr), .dmem_rdata(dmem_rdata),
        .pc(pc), .dmem_addr(dmem_addr), .dmem_wdata(dmem_wdata),
        .dmem_re(dmem_re), .dmem_we(dmem_we), .illegal(illegal)
    );

    // Read-only probes. No testbench signal drives the PC or the register file.
    wire [31:0] x1 = dut.rf.regs[1];
    wire [31:0] x2 = dut.rf.regs[2];
    wire [31:0] pc_next = dut.pc_next;
    wire take_branch = dut.take_branch;
    wire rf_we = dut.rf_we;

    always #5 clk = ~clk;
    always @(posedge clk)
        if (dmem_we && dmem_addr == 0)
            word0 <= dmem_wdata;

    integer fd, step, branches, taken;
    reg [31:0] ref_pc, counter, total;
    reg expect_taken;
    initial begin
        rst = 1;
        fd = $fopen("tests/sum_1_to_10.hex", "r");
        if (fd != 0) begin
            $fclose(fd);
            $readmemh("tests/sum_1_to_10.hex", rom, 0, 6);
            $display("ROM | tests/sum_1_to_10.hex");
        end else begin
            // Fallback when the lesson 1 image is absent.
            $display("ROM | built-in copy of sum_1_to_10.hex");
            rom[0] = 32'h00a0_0093; // ADDI x1,x0,10
            rom[1] = 32'h0000_0113; // ADDI x2,x0,0
            rom[2] = 32'h0011_0133; // ADD  x2,x2,x1
            rom[3] = 32'hfff0_8093; // ADDI x1,x1,-1
            rom[4] = 32'hfe00_9ce3; // BNE  x1,x0,-8
            rom[5] = 32'h0020_2023; // SW   x2,0(x0)
            rom[6] = 32'h0000_0063; // BEQ  x0,x0,0
        end
        if ($test$plusargs("dump")) begin
            $dumpfile("sim/core_sum.vcd");
            $dumpvars(1, tb_core_sum);
        end
        ref_pc = 0;
        branches = 0;
        taken = 0;
        @(posedge clk);
        #1;
        if (pc !== 0 || {rf_we,dmem_re,dmem_we} !== 3'b000)
            $fatal(1, "Reset failed");
        @(negedge clk);
        rst = 0;

        for (step = 1; step <= 33; step = step + 1) begin
            // Sample the retiring instruction before the nonblocking updates.
            @(posedge clk);
            if (pc !== ref_pc || valid_pc !== 1 || illegal !== 0)
                $fatal(1, "Step %0d: pc=%h expected=%h instr=%h", step, pc, ref_pc, instr);
            if (dmem_re !== 0 || dmem_we !== (step == 33))
                $fatal(1, "Unexpected memory control at step %0d", step);
            if (rf_we !== (pc < 32'h10))
                $fatal(1, "Unexpected register write enable at step %0d", step);

            expect_taken = 0;
            case (ref_pc)
                32'h00: begin counter = 10; ref_pc = 4; end
                32'h04: begin total = 0; ref_pc = 8; end
                32'h08: begin total = total + counter; ref_pc = 12; end
                32'h0c: begin counter = counter - 1; ref_pc = 16; end
                32'h10: begin
                    branches = branches + 1;
                    expect_taken = (counter != 0);
                    if (expect_taken) taken = taken + 1;
                    ref_pc = expect_taken ? 8 : 20;
                end
                32'h14: begin
                    if (step != 33 || dmem_addr !== 0 || dmem_wdata !== 55)
                        $fatal(1, "Bad store at step %0d: [%h]=%h", step, dmem_addr, dmem_wdata);
                    ref_pc = 24;
                end
                default: $fatal(1, "Reference model left the program");
            endcase
            if (take_branch !== expect_taken || pc_next !== ref_pc)
                $fatal(1, "Incorrect next PC or branch at step %0d", step);

            // Check committed state after the clock edge. x2 starts at step 2.
            #1;
            if (pc !== ref_pc || x1 !== counter || (step >= 2 && x2 !== total))
                $fatal(1, "Step %0d: pc=%h x1=%h x2=%h", step, pc, x1, x2);
        end
        if (word0 !== 55 || pc !== 24 || branches != 10 || taken != 9)
            $fatal(1, "Incorrect signature or branch count");
        @(negedge clk);
        $display("PASS | core_sum | step 33 | SW [0x00000000] = %0d | BNE taken %0d/%0d",
                 word0, taken, branches);
        $finish;
    end

    initial begin
        #650;
        $fatal(1, "No result within 64 active cycles");
    end
endmodule

`default_nettype wire
