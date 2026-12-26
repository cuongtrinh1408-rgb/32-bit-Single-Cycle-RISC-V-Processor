`timescale 1ns/1ps
`default_nettype none

module tb_regfile;
    reg clk = 0;
    reg we;
    reg [4:0] rs1, rs2, rd;
    reg [31:0] wdata;
    wire [31:0] rdata1, rdata2;
    integer i, j, checks;

    regfile dut (
        .clk(clk), .we(we), .rs1(rs1), .rs2(rs2), .rd(rd),
        .wdata(wdata), .rdata1(rdata1), .rdata2(rdata2)
    );

    always #5 clk = ~clk;

    // One check compares both ports. Unknown data on either port fails.
    task automatic check_pair;
        input [31:0] want1, want2;
        begin
            if ((rdata1 !== want1) || (rdata2 !== want2))
                $fatal(1, "At %0t: x%0d=%h expected %h, x%0d=%h expected %h",
                       $time, rs1, rdata1, want1, rs2, rdata2, want2);
            checks = checks + 1;
        end
    endtask

    // Drive on the falling edge (or at t=0), sample before and after the rise.
    task automatic cycle;
        input enable;
        input [4:0] dst;
        input [31:0] data;
        input [4:0] src1, src2;
        input [31:0] pre1, pre2, post1, post2;
        begin
            we = enable;
            rd = dst;
            wdata = data;
            rs1 = src1;
            rs2 = src2;
            #1;
            check_pair(pre1, pre2);
            @(posedge clk);
            #1;
            check_pair(post1, post2);
            @(negedge clk);
        end
    endtask

    // Distinct known values across the whole register bank.
    function automatic [31:0] pattern;
        input [4:0] addr;
        begin
            pattern = {27'b0, addr} * 32'h1020_4081;
        end
    endfunction

    initial begin
        checks = 0;
        if ($test$plusargs("dump")) begin
            $dumpfile("sim/regfile.vcd");
            $dumpvars(0, tb_regfile);
        end

        //    we  rd  data         rs1 rs2  before    after
        cycle(1,   0, 32'hdeadbeef, 0,  0,  0, 0,     0, 0);  // x0 ignores writes
        cycle(1,   5, 7,            0,  0,  0, 0,     0, 0);  // initialize x5
        cycle(1,   6, 5,            5,  0,  7, 0,     7, 0);  // initialize x6
        cycle(0,   5, 99,           5,  6,  7, 5,     7, 5);  // write disabled
        cycle(1,   5, 12,           5,  6,  7, 5,    12, 5);  // x5 changes at 45 ns
        cycle(0,   0, 0,            6,  5,  5, 12,    5, 12); // swap read ports

        // Fill every writable address before testing all 32 x 32 read pairs.
        rs1 = 0;
        rs2 = 0;
        we = 1;
        for (i = 1; i < 32; i = i + 1) begin
            rd = i[4:0];
            wdata = pattern(i[4:0]);
            @(negedge clk);
        end

        we = 0;
        rd = 0;
        wdata = 0;
        for (i = 0; i < 32; i = i + 1) begin
            for (j = 0; j < 32; j = j + 1) begin
                rs1 = i[4:0];
                rs2 = j[4:0];
                #1;
                check_pair(pattern(rs1), pattern(rs2));
            end
        end

        if (checks != 1036)
            $fatal(1, "Incomplete test: %0d checks", checks);
        $display("PASS | regfile | %0d checks", checks);
        $finish;
    end
endmodule

`default_nettype wire
