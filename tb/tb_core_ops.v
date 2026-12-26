`timescale 1ns/1ps
`default_nettype none

// Probe one instruction per rising edge. Unlike tb_core_sum, this test
// supplies the instruction directly so that it can recover after an illegal one.
module tb_core_ops;
    localparam [2:0] RESET = 0, ALU = 1, LOAD = 2, STORE = 3,
                     TAKEN = 4, SKIP = 5, BAD = 6;
    reg clk = 0;
    reg rst;
    reg [31:0] instr;
    wire [31:0] pc, dmem_addr, dmem_wdata;
    wire dmem_re, dmem_we, illegal;
    reg [31:0] word12 = 32'hcafe_babe;
    wire [31:0] dmem_rdata = (dmem_re && dmem_addr == 12) ? word12 : 32'd0;
    integer checks;

    rv32_core dut (
        .clk(clk), .rst(rst), .instr(instr), .dmem_rdata(dmem_rdata),
        .pc(pc), .dmem_addr(dmem_addr), .dmem_wdata(dmem_wdata),
        .dmem_re(dmem_re), .dmem_we(dmem_we), .illegal(illegal)
    );

    always #5 clk = ~clk;
    always @(posedge clk)
        if (dmem_we && dmem_addr == 12)
            word12 <= dmem_wdata;

    reg [31:0] snapshot [1:31];
    task automatic probe;
        input [31:0] insn;
        input [2:0] action;
        input [4:0] dest;
        input [31:0] value, next_pc;
        integer i;
        reg [31:0] expected_word;
        begin
            rst = (action == RESET);
            instr = insn;
            expected_word = (action == STORE) ? value : word12;
            for (i = 1; i <= 31; i = i + 1)
                snapshot[i] = dut.rf.regs[i];
            if (dest != 0)
                snapshot[dest] = value;

            @(posedge clk);
            if ({illegal,dmem_re,dmem_we,dut.rf_we,dut.take_branch} !==
                {action == BAD,action == LOAD,action == STORE,dest != 0,action == TAKEN})
                $fatal(1, "Probe %0d: incorrect controls for %h", checks+1, instr);
            if (dest != 0 && (dut.rd !== dest || dut.wb_data !== value))
                $fatal(1, "Probe %0d: expected x%0d=%h, got x%0d=%h",
                       checks+1, dest, value, dut.rd, dut.wb_data);
            if ((dmem_re || dmem_we) && dmem_addr !== 12)
                $fatal(1, "Probe %0d: address %h, expected 12", checks+1, dmem_addr);
            if (dmem_we && dmem_wdata !== value)
                $fatal(1, "Probe %0d: wrong SW data %h", checks+1, dmem_wdata);
            if (dmem_re && dmem_rdata !== value)
                $fatal(1, "Probe %0d: wrong LW data %h", checks+1, dmem_rdata);

            #1;
            if (pc !== next_pc || word12 !== expected_word)
                $fatal(1, "Probe %0d: pc=%h, word12=%h", checks+1, pc, word12);
            for (i = 1; i <= 31; i = i + 1)
                if (dut.rf.regs[i] !== snapshot[i])
                    $fatal(1, "Probe %0d: x%0d=%h, expected %h",
                           checks+1, i, dut.rf.regs[i], snapshot[i]);
            checks = checks + 1;
            @(negedge clk);
        end
    endtask

    initial begin
        checks = 0;
        //    instruction   action rd  data          next PC
        probe(32'h00002623, RESET,  0, 32'h00000000, 32'h00); // SW during reset
        probe(32'h00c02183, RESET,  0, 32'h00000000, 32'h00); // LW during reset
        probe(32'h00500213, RESET,  0, 32'h00000000, 32'h00); // ADDI during reset

        probe(32'hff800093, ALU,    1, 32'hfffffff8, 32'h04); // ADDI x1,x0,-8
        probe(32'h00100113, ALU,    2, 32'h00000001, 32'h08); // ADDI x2,x0,1
        probe(32'h02100193, ALU,    3, 32'h00000021, 32'h0c); // ADDI x3,x0,33
        probe(32'h01000213, ALU,    4, 32'h00000010, 32'h10); // ADDI x4,x0,16
        probe(32'h002082b3, ALU,    5, 32'hfffffff9, 32'h14); // ADD x5,x1,x2
        probe(32'h40110333, ALU,    6, 32'h00000009, 32'h18); // SUB x6,x2,x1
        probe(32'h0030f3b3, ALU,    7, 32'h00000020, 32'h1c); // AND x7,x1,x3
        probe(32'h0020e433, ALU,    8, 32'hfffffff9, 32'h20); // OR x8,x1,x2
        probe(32'h0030c4b3, ALU,    9, 32'hffffffd9, 32'h24); // XOR x9,x1,x3
        probe(32'h00311533, ALU,   10, 32'h00000002, 32'h28); // SLL x10,x2,x3
        probe(32'h0030d5b3, ALU,   11, 32'h7ffffffc, 32'h2c); // SRL x11,x1,x3
        probe(32'h4030d633, ALU,   12, 32'hfffffffc, 32'h30); // SRA x12,x1,x3
        probe(32'h0020a6b3, ALU,   13, 32'h00000001, 32'h34); // SLT x13,x1,x2
        probe(32'h0020b733, ALU,   14, 32'h00000000, 32'h38); // SLTU x14,x1,x2

        probe(32'hfe622e23, STORE,  0, 32'h00000009, 32'h3c); // SW x6,-4(x4)
        probe(32'hffc22783, LOAD,  15, 32'h00000009, 32'h40); // LW x15,-4(x4)
        probe(32'h00278833, ALU,   16, 32'h0000000a, 32'h44); // ADD x16,x15,x2
        probe(32'h01002623, STORE,  0, 32'h0000000a, 32'h48); // SW x16,12(x0)
        probe(32'h00c02003, LOAD,   0, 32'h0000000a, 32'h4c); // LW x0,12(x0)
        probe(32'h07b00013, ALU,    0, 32'h00000000, 32'h50); // ADDI x0,x0,123
        probe(32'h00700893, ALU,   17, 32'h00000007, 32'h54); // ADDI x17,x0,7

        probe(32'h00f30463, TAKEN,  0, 32'h00000000, 32'h5c); // BEQ x6,x15,+8
        probe(32'h00f80463, SKIP,   0, 32'h00000000, 32'h60); // BEQ x16,x15,+8
        probe(32'hfef81ce3, TAKEN,  0, 32'h00000000, 32'h58); // BNE x16,x15,-8
        probe(32'hfef31ce3, SKIP,   0, 32'h00000000, 32'h5c); // BNE x6,x15,-8
        probe(32'h02208333, BAD,    0, 32'h00000000, 32'h5c); // MUL x6,x1,x2
        probe(32'h00021303, BAD,    0, 32'h00000000, 32'h5c); // LH x6,0(x4)
        probe(32'h00002623, RESET,  0, 32'h00000000, 32'h00); // Block store, return PC to zero
        probe(32'h00c02903, LOAD,  18, 32'h0000000a, 32'h04); // LW x18,12(x0)
        if (checks != 32)
            $fatal(1, "Incomplete test: %0d probes", checks);
        $display("PASS | core_ops | %0d checks", checks);
        $finish;
    end

    initial begin
        #400;
        $fatal(1, "Core probes timed out");
    end
endmodule

`default_nettype wire
