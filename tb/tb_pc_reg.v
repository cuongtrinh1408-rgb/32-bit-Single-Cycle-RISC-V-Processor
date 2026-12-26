`timescale 1ns/1ps
`default_nettype none

module tb_pc_reg;
    reg clk = 0;
    reg rst;
    reg [31:0] pc_next, expected;
    wire [31:0] pc;
    integer checks, bit_index;

    pc_reg dut (.clk(clk), .rst(rst), .pc_next(pc_next), .pc(pc));
    always #5 clk = ~clk;

    // Each trial checks stability, the rising edge and the falling edge.
    task automatic trial;
        input reset_in;
        input [31:0] word;
        begin
            rst = reset_in;
            pc_next = word;
            #2;
            if (checks != 0 && pc !== expected)
                $fatal(1, "Trial %0d: PC changed before rising edge", checks);
            @(posedge clk);
            #1;
            expected = reset_in ? 32'd0 : word;
            if (pc !== expected)
                $fatal(1, "Trial %0d: rst=%b got=%h expected=%h", checks, rst, pc, expected);

            // Deliberately change the input while clk is still high.
            pc_next = ~word;
            #2;
            if (pc !== expected)
                $fatal(1, "Trial %0d: PC followed the input between edges", checks);
            @(negedge clk);
            #1;
            if (pc !== expected)
                $fatal(1, "Trial %0d: PC changed on falling edge", checks);
            checks = checks + 1;
        end
    endtask

    initial begin
        checks = 0;
        if ($test$plusargs("dump")) begin
            $dumpfile("sim/pc_reg.vcd");
            $dumpvars(0, tb_pc_reg);
        end
        trial(1, 32'hdead_beef);
        trial(1, 32'h0000_0004);
        trial(0, 32'h0000_0004);
        trial(0, 32'h0000_0008);
        trial(0, 32'hffff_fffc);
        trial(1, 32'h1234_5678);
        trial(0, 32'h0000_0010);
        trial(0, 32'h0000_0010);

        // Test every storage bit. These are raw data patterns, not fetches.
        for (bit_index = 0; bit_index < 32; bit_index = bit_index + 1) begin
            trial(0,   32'd1 << bit_index);
            trial(0, ~(32'd1 << bit_index));
        end
        if (checks != 72)
            $fatal(1, "Incomplete test: %0d checks", checks);
        $display("PASS | pc_reg | %0d checks", checks);
        $finish;
    end
endmodule

`default_nettype wire
