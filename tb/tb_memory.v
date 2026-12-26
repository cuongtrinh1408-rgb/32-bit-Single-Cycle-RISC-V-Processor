`timescale 1ns/1ps
`default_nettype none

// First write all data words, then read them back in reverse order.
// Different signatures in the two arrays expose aliasing and swapped ports.
module tb_memory;
    reg clk = 0;
    reg re, we;
    reg [31:0] addr, wdata;
    wire [31:0] instr, rdata;
    wire im_fault, dm_fault;
    integer i, guards;

    imem rom (.addr(addr), .instr(instr), .fault(im_fault));
    dmem ram (.clk(clk), .re(re), .we(we), .addr(addr), .wdata(wdata),
              .rdata(rdata), .fault(dm_fault));
    always #5 clk = ~clk;

    function automatic [31:0] pattern;
        input [31:0] n;
        pattern = 32'ha5c3_007b ^ (n * 32'h0101_0101);
    endfunction

    // Here the instruction port is active at every address. The data port
    // can be idle. No guard case below may update the stored data.
    task automatic blocked;
        input [31:0] address;
        input rd, wr, expect_ifault, expect_dfault;
        begin
            addr = address;
            re = rd;
            we = wr;
            wdata = 32'hbad0_cafe;
            #2;
            if (im_fault !== expect_ifault || dm_fault !== expect_dfault ||
                rdata !== 0 || (expect_ifault && instr !== 0) ||
                ram.read_ok !== 0 || ram.write_ok !== 0)
                $fatal(1, "Guard %0d: addr=%h re=%b we=%b IF=%b DF=%b",
                       guards+1, addr, re, we, im_fault, dm_fault);
            @(posedge clk);
            #1;
            if (ram.words[0] !== pattern(0) || ram.words[255] !== pattern(255))
                $fatal(1, "Guard %0d changed a boundary word", guards+1);
            guards = guards + 1;
            @(negedge clk);
        end
    endtask

    initial begin
        guards = 0;
        for (i = 0; i < 256; i = i + 1) begin
            rom.words[i] = ~pattern(i);
            ram.words[i] = 0;
        end
        re = 0;
        we = 1;
        for (i = 0; i < 256; i = i + 1) begin
            addr = i * 4;
            wdata = pattern(i);
            #2;
            if (ram.words[i] !== 0 || rdata !== 0 || dm_fault !== 0)
                $fatal(1, "Write changed word %0d before the rising edge", i);
            @(posedge clk);
            #1;
            if (ram.words[i] !== pattern(i))
                $fatal(1, "Bad write at index %0d", i);
            @(negedge clk);
        end

        // Arguments are byte address, RE, WE, expected IMEM and DMEM faults.
        blocked(1,            1, 0, 1, 1);
        blocked(2,            0, 1, 1, 1);
        blocked(3,            1, 0, 1, 1);
        blocked(1024,         1, 0, 1, 1);
        blocked(1024,         0, 1, 1, 1);
        blocked(32'hffff_fffc,0, 1, 1, 1);
        blocked(0,            1, 1, 0, 1);
        blocked(1020,         1, 1, 0, 1);
        blocked(1024,         0, 0, 1, 0);
        blocked(0,            0, 0, 0, 0);
`ifndef VERILATOR
        // X and Z require a four-state simulator such as Icarus.
        blocked(32'h0000_00x0, 1, 0, 1, 1);
        blocked(32'h0000_00z0, 0, 1, 1, 1);
        blocked(32'hxxxx_xxxx, 0, 0, 1, 0);
        blocked(0, 1'bx, 0, 0, 1);
`endif
        re = 1;
        we = 0;
        for (i = 255; i >= 0; i = i - 1) begin
            addr = i * 4;
            #2;
            if (im_fault !== 0 || instr !== ~pattern(i) ||
                dm_fault !== 0 || rdata !== pattern(i))
                $fatal(1, "Read mismatch at index %0d", i);
            @(negedge clk);
        end
        $display("PASS | memory | 256 IMEM reads | 256 DMEM writes + reads | %0d guard checks", guards);
        $finish;
    end

    initial begin
        #6000;
        $fatal(1, "Memory sweep timed out");
    end
endmodule

`default_nettype wire
