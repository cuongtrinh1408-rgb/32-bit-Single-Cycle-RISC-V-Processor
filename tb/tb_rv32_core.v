`timescale 1ns/1ps
`default_nettype none

// System-level tests. Use +roundtrip for the boundary program, otherwise
// run the original sum program. Both tests require the external hex file.
module tb_rv32_core;
    reg clk = 0;
    reg rst;
    wire illegal, imem_fault, dmem_fault;
    rv32_system sys (.clk(clk), .rst(rst), .illegal(illegal),
                     .imem_fault(imem_fault), .dmem_fault(dmem_fault));

    // Probes for the saved GTKWave layout.
    wire [31:0] pc = sys.pc;
    wire [31:0] instr = sys.instr;
    wire [31:0] dmem_addr = sys.dmem_addr;
    wire [31:0] dmem_wdata = sys.dmem_wdata;
    wire [31:0] dmem_rdata = sys.dmem_rdata;
    wire dmem_re = sys.dmem_re;
    wire dmem_we = sys.dmem_we;
    wire [31:0] x3 = sys.cpu.rf.regs[3];
    wire [31:0] x4 = sys.cpu.rf.regs[4];
    wire [31:0] x5 = sys.cpu.rf.regs[5];
    wire [31:0] word0 = sys.ram.words[0];
    wire [31:0] word255 = sys.ram.words[255];
    wire [31:0] instr0 = sys.rom.words[0];
    wire take_branch = sys.cpu.take_branch;

    integer i, fd, step, branches, taken;
    reg roundtrip;
    always #5 clk = ~clk;

    // Check the current fetch and only enabled data transactions. Sample
    // before the PC and memory contents change at a rising edge.
    always @(posedge clk) begin
        if (!rst) begin
            if (imem_fault !== 0 || illegal !== 0 || ^instr === 1'bx)
                $fatal(1, "Bad instruction fetch: pc=%h instr=%h", pc, instr);
            if (dmem_fault !== 0 || (dmem_we && ^dmem_wdata === 1'bx) ||
                (dmem_re && ^dmem_rdata === 1'bx))
                $fatal(1, "Bad data access: pc=%h addr=%h re=%b we=%b",
                       pc, dmem_addr, dmem_re, dmem_we);
        end
    end

    task automatic run_sum;
        begin
            branches = 0;
            taken = 0;
            for (step = 1; step <= 33; step = step + 1) begin
                @(posedge clk);
                if (dmem_re !== 0 || dmem_we !== (step == 33))
                    $fatal(1, "Unexpected data access at step %0d", step);
                if (pc == 32'h10) begin
                    branches = branches + 1;
                    if (take_branch) taken = taken + 1;
                end
                if (step == 33 && (pc !== 32'h14 || dmem_addr !== 0 ||
                                    dmem_wdata !== 55 || word0 !== 0))
                    $fatal(1, "Expected the first store of 55 at PC 0x14");
                #1;
            end
            if (pc !== 24 || word0 !== 55 || instr0 !== 32'h00a0_0093 ||
                branches != 10 || taken != 9)
                $fatal(1, "Bad sum, branch count or instruction memory");
            $display("PASS | sum | step 33 | DMEM[0] = %0d | BNE taken %0d/%0d",
                     word0, taken, branches);
        end
    endtask

    // One entry per executed instruction. The values are expectations only.
    task automatic retire;
        input [31:0] here, next_pc;
        input read_req, write_req;
        input [31:0] address, data;
        begin
            @(posedge clk);
            if (pc !== here || {dmem_re,dmem_we} !== {read_req,write_req})
                $fatal(1, "Expected PC %h, saw PC %h, re=%b we=%b", here, pc, dmem_re, dmem_we);
            if ((read_req || write_req) && dmem_addr !== address)
                $fatal(1, "PC %h: address %h, expected %h", pc, dmem_addr, address);
            if ((read_req && dmem_rdata !== data) || (write_req && dmem_wdata !== data))
                $fatal(1, "PC %h: wrong transfer data, expected %h", pc, data);
            #1;
            if (pc !== next_pc || instr0 !== 32'h4000_0093)
                $fatal(1, "Wrong next PC or IMEM[0] changed after PC %h", here);
        end
    endtask

    task automatic run_roundtrip;
        begin
            //     PC  next  R  W  byte address  data
            retire( 0,   4,  0, 0,    0,          0); // base = 1024
            retire( 4,   8,  0, 0,    0,          0); // value = 41
            retire( 8,  12,  0, 1, 1020,         41); // SW
            if (word255 !== 41 || word0 !== 0) $fatal(1, "Last word write failed");
            retire(12,  16,  1, 0, 1020,         41); // LW
            if (x3 !== 41) $fatal(1, "Load into x3 failed");
            retire(16,  20,  0, 0,    0,          0); // ADDI
            if (x4 !== 42) $fatal(1, "Immediate use of loaded value failed");
            retire(20,  24,  0, 1,    0,         42); // SW
            if (word0 !== 42 || word255 !== 41) $fatal(1, "First word write failed");
            retire(24,  28,  1, 0,    0,         42); // LW
            if (x5 !== 42) $fatal(1, "Load into x5 failed");
            retire(28,  36,  0, 0,    0,          0); // skip the destructive store
            retire(36,  36,  0, 0,    0,          0); // self-loop
            if (word255 !== 41 || word0 !== 42) $fatal(1, "Final data mismatch");
            for (i = 1; i < 255; i = i + 1)
                if (sys.ram.words[i] !== 0) $fatal(1, "Unexpected write at index %0d", i);
            $display("PASS | roundtrip | DMEM[255] = %0d | DMEM[0] = %0d | x5 = %0d",
                     word255, word0, x5);
        end
    endtask

    initial begin
        rst = 1;
        roundtrip = $test$plusargs("roundtrip");
        for (i = 0; i < 256; i = i + 1) begin
            sys.rom.words[i] = 0;
            sys.ram.words[i] = 0;
        end
        if (roundtrip) begin
            fd = $fopen("tests/mem_roundtrip.hex", "r");
            if (fd == 0) $fatal(1, "Missing tests/mem_roundtrip.hex");
            $fclose(fd);
            $readmemh("tests/mem_roundtrip.hex", sys.rom.words, 0, 9);
            $display("ROM | tests/mem_roundtrip.hex");
            if ($test$plusargs("dump")) $dumpfile("sim/memory.vcd");
        end else begin
            fd = $fopen("tests/sum_1_to_10.hex", "r");
            if (fd == 0) $fatal(1, "Missing tests/sum_1_to_10.hex");
            $fclose(fd);
            $readmemh("tests/sum_1_to_10.hex", sys.rom.words, 0, 6);
            $display("ROM | tests/sum_1_to_10.hex");
            if ($test$plusargs("dump")) $dumpfile("sim/memory_sum.vcd");
        end
        if ($test$plusargs("dump")) $dumpvars(1, tb_rv32_core);
        @(posedge clk);
        #1;
        if (pc !== 0 || {dmem_we,dmem_re} !== 0) $fatal(1, "Reset failed");
        @(negedge clk);
        rst = 0;
        if (roundtrip) run_roundtrip();
        else run_sum();
        @(negedge clk);
        $finish;
    end

    initial begin
        #650;
        $fatal(1, "Timeout after 64 active cycles");
    end
endmodule

`default_nettype wire
