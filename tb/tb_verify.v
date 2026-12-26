`timescale 1ns/1ps
`default_nettype none

// Observe the unmodified system. Do not drive the PC or instruction bus.
// Python checks each TRACE row independently against the input program.
module tb_verify;
    reg clk = 0;
    reg rst;
    wire illegal, imem_fault, dmem_fault;
    rv32_system sys (.clk(clk), .rst(rst), .illegal(illegal),
                     .imem_fault(imem_fault), .dmem_fault(dmem_fault));

    wire [31:0] pc = sys.pc, instr = sys.instr, pc_next = sys.cpu.pc_next;
    wire [31:0] x1 = sys.cpu.rf.regs[1], x2 = sys.cpu.rf.regs[2];
    wire [31:0] x3 = sys.cpu.rf.regs[3], x4 = sys.cpu.rf.regs[4];
    wire [31:0] x5 = sys.cpu.rf.regs[5], word0 = sys.ram.words[0];
    wire take_branch = sys.cpu.take_branch, rf_we = sys.cpu.rf_we;
    wire [4:0] rd = sys.cpu.rd;
    wire [31:0] wb_data = sys.cpu.wb_data;
    wire dmem_re = sys.dmem_re, dmem_we = sys.dmem_we;
    wire [31:0] dmem_addr = sys.dmem_addr;
    wire [31:0] dmem_wdata = sys.dmem_wdata, dmem_rdata = sys.dmem_rdata;

    // A second check confirms that the visible writes actually commit.
    // Ignore x1..x31 until their first write. RAM starts at zero in this bench.
    reg [31:0] shadow_rf [1:31];
    reg [31:0] shadow_ram [0:255];
    reg [31:0] valid_rf;
    reg [31:0] old_pc, ir, write_value, addr, transfer;
    reg [4:0] dest;
    reg wr, load, store, taken, bad;
    reg [1023:0] rom;
    integer i, steps, cycle, fd;
    always #5 clk = ~clk;

    initial begin
        rst = 1;
        valid_rf = 0;
        if (!$value$plusargs("rom=%s",rom)) $fatal(1,"Missing +rom");
        if (!$value$plusargs("steps=%d",steps) || steps < 1 || steps > 512)
            $fatal(1,"Expected +steps=1..512");
        fd = $fopen(rom, "r");
        if (fd == 0) $fatal(1,"Cannot open %0s",rom);
        $fclose(fd);
        $readmemh(rom, sys.rom.words, 0, 255);
        for (i=0; i<256; i=i+1) begin
            sys.ram.words[i] = 0;
            shadow_ram[i] = 0;
        end
        if ($test$plusargs("dump")) begin
            $dumpfile("sim/verify.vcd");
            $dumpvars(1, tb_verify);
        end
        @(posedge clk);
        #1;
        if (pc !== 0 || {rf_we,dmem_re,dmem_we} !== 3'b000)
            $fatal(1,"Reset failed");
        @(negedge clk);
        rst = 0;

        for (cycle=1; cycle<=steps; cycle=cycle+1) begin
            @(posedge clk);
            if ({imem_fault,dmem_fault} !== 2'b00)
                $fatal(1,"Access fault at step %0d PC=%h addr=%h",cycle,pc,dmem_addr);
            if (sys.cpu.rs1 == 0 && sys.cpu.rdata1 !== 0)
                $fatal(1,"x0 on port 1 at step %0d", cycle);
            if (sys.cpu.rs2 == 0 && sys.cpu.rdata2 !== 0)
                $fatal(1,"x0 on port 2 at step %0d", cycle);

            // Capture all requests before nonblocking assignments settle.
            old_pc = pc;
            ir = instr;
            taken = take_branch;
            bad = illegal;
            wr = rf_we;
            dest = wr ? rd : 0;
            write_value = wr ? wb_data : 0;
            load = dmem_re;
            store = dmem_we;
            addr = (load || store) ? dmem_addr : 0;
            transfer = store ? dmem_wdata : (load ? dmem_rdata : 0);

            if (wr) begin
                if (dest == 0) $fatal(1,"Write enable on x0 at step %0d",cycle);
                shadow_rf[dest] = write_value;
                valid_rf[dest] = 1'b1;
            end
            if (store) shadow_ram[addr[9:2]] = transfer;

            // The final PC below is the *registered* value after this edge.
            #1;
            $display("TRACE %08h %08h %08h %b %02h %08h %b %b %08h %08h %b %b",
                     old_pc,ir,pc,wr,dest,write_value,load,store,addr,transfer,taken,bad);
            for (i=1; i<32; i=i+1)
                if (valid_rf[i] && sys.cpu.rf.regs[i] !== shadow_rf[i])
                    $fatal(1,"Commit mismatch x%0d step %0d",i,cycle);
            for (i=0; i<256; i=i+1)
                if (sys.ram.words[i] !== shadow_ram[i])
                    $fatal(1,"Commit mismatch DMEM[%0d] step %0d",i,cycle);
        end
        @(negedge clk);
        $display("END %0d",steps);
        $finish;
    end

    initial begin
        #5200;
        $fatal(1,"Timeout");
    end
endmodule
`default_nettype wire
