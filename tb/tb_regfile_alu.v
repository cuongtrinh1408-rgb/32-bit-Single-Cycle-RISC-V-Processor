`timescale 1ns/1ps
`default_nettype none

// Drive the controls directly. No decoder or instruction memory is required.
// Seed x5 and x6, then select the ALU output for register write-back.
module tb_regfile_alu;
    reg clk = 0;
    reg we, seed;
    reg [4:0] rs1, rs2, rd;
    reg [3:0] alu_op;
    reg [31:0] seed_data;
    wire [31:0] rdata1, rdata2, result;
    wire [31:0] wdata = seed ? seed_data : result;
    wire zero;
    integer checks;

    regfile rf (
        .clk(clk), .we(we), .rs1(rs1), .rs2(rs2), .rd(rd),
        .wdata(wdata), .rdata1(rdata1), .rdata2(rdata2)
    );
    alu op (
        .a(rdata1), .b(rdata2), .alu_op(alu_op), .result(result), .zero(zero)
    );

    always #5 clk = ~clk;

    // Check visible ports only. No hierarchical reads of the register array.
    task automatic check_path;
        input [31:0] a, b, y, wd;
        begin
            if ({rdata1, rdata2, result, wdata, zero} !== {a, b, y, wd, (y == 0)})
                $fatal(1, "At %0t: got a=%h b=%h result=%h wdata=%h zero=%b. Expected %h %h %h %h %b",
                       $time, rdata1, rdata2, result, wdata, zero, a, b, y, wd, y == 0);
            checks = checks + 1;
        end
    endtask

    initial begin
        checks = 0;
        if ($test$plusargs("dump")) begin
            $dumpfile("sim/regfile_alu.vcd");
            $dumpvars(0, tb_regfile_alu);
        end

        // 0-20 ns. Direct writes from the bench, while both reads select x0.
        we = 1; seed = 1; alu_op = 0; rs1 = 0; rs2 = 0;
        rd = 5; seed_data = 7;
        #1; check_path(0, 0, 0, 7);
        @(negedge clk);
        rd = 6; seed_data = 5;
        #1; check_path(0, 0, 0, 5);

        // 20-30 ns. ADD x7, x5, x6. The sum is written at 25 ns.
        @(negedge clk);
        seed = 0; rs1 = 5; rs2 = 6; rd = 7; alu_op = 0;
        #1; check_path(7, 5, 12, 12);

        // 30-40 ns. Read x7 and use it in SUB x8, x7, x5.
        @(negedge clk);
        rs1 = 7; rs2 = 5; rd = 8; alu_op = 1;
        #1; check_path(12, 7, 5, 5);

        // 40-50 ns. SUB x0, x7, x8 produces 7. x0 must remain zero.
        @(negedge clk);
        rs1 = 7; rs2 = 8; rd = 0; alu_op = 1;
        #1; check_path(12, 5, 7, 7);

        // 50-60 ns. Read back x0. Disable writes while observing x0 + x7.
        @(negedge clk);
        we = 0; rs1 = 0; rs2 = 7; rd = 5; alu_op = 0;
        #1; check_path(0, 12, 12, 12);

        // 60-70 ns. x5 is still 7. Equal inputs produce zero on subtraction.
        @(negedge clk);
        rs1 = 5; rs2 = 5; rd = 0; alu_op = 1;
        #1; check_path(7, 7, 0, 0);
        @(negedge clk);
        $display("PASS | regfile + alu | %0d checks", checks);
        $finish;
    end
endmodule

`default_nettype wire
