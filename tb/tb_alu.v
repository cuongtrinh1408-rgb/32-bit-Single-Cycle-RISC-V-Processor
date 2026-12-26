`timescale 1ns/1ps
`default_nettype none

module tb_alu;
    reg  [31:0] a, b;
    reg  [3:0]  alu_op;
    wire [31:0] result;
    wire        zero;
    integer     checks;

    alu dut (
        .a(a), .b(b), .alu_op(alu_op),
        .result(result), .zero(zero)
    );

    task automatic check;
        input [3:0]  op;
        input [31:0] lhs, rhs, expected;
        begin
            alu_op = op;
            a = lhs;
            b = rhs;
            #10;
            checks = checks + 1;
            if ((result !== expected) || (zero !== (expected == 32'd0)))
                $fatal(1, "FAIL #%0d: op=%h a=%h b=%h got=%h zero=%b expected=%h zero=%b",
                       checks, op, a, b, result, zero, expected, expected == 32'd0);
        end
    endtask

    initial begin
        checks = 0;
        if ($test$plusargs("dump")) begin
            $dumpfile("sim/alu.vcd");
            $dumpvars(0, tb_alu);
        end

        // First three intervals show addition, equality and underflow.
        check(4'h0, 32'd7,         32'd5,         32'd12);
        check(4'h1, 32'd7,         32'd7,         32'd0);
        check(4'h1, 32'd0,         32'd1,         32'hffff_ffff);

        // The same bits represent different values in signed operations.
        check(4'h6, 32'h8000_0000, 32'd1,         32'h4000_0000); // SRL
        check(4'h7, 32'h8000_0000, 32'd1,         32'hc000_0000); // SRA
        check(4'h8, 32'hffff_ffff, 32'd1,         32'd1);         // SLT
        check(4'h9, 32'hffff_ffff, 32'd1,         32'd0);         // SLTU

        // ADD and SUB keep the low 32 bits.
        check(4'h0, 32'hffff_ffff, 32'd1,         32'd0);
        check(4'h0, 32'h7fff_ffff, 32'd1,         32'h8000_0000);
        check(4'h1, 32'h8000_0000, 32'd1,         32'h7fff_ffff);

        // Bitwise logic.
        check(4'h2, 32'hc,         32'ha,         32'h8);
        check(4'h3, 32'hc,         32'ha,         32'he);
        check(4'h4, 32'hc,         32'ha,         32'h6);
        check(4'h2, 32'haaaa_aaaa, 32'h5555_5555, 32'd0);
        check(4'h3, 32'haaaa_aaaa, 32'h5555_5555, 32'hffff_ffff);
        check(4'h4, 32'hdead_beef, 32'hdead_beef, 32'd0);

        // Only b[4:0] selects the shift distance.
        check(4'h5, 32'd1,         32'd31,        32'h8000_0000);
        check(4'h5, 32'd1,         32'd33,        32'd2);
        check(4'h5, 32'h8000_0000, 32'd1,         32'd0);
        check(4'h6, 32'h8000_0000, 32'd31,        32'd1);
        check(4'h6, 32'h1234_5678, 32'd32,        32'h1234_5678);
        check(4'h7, 32'h8000_0000, 32'd31,        32'hffff_ffff);
        check(4'h7, 32'h7fff_ffff, 32'd1,         32'h3fff_ffff);

        // Strict comparison and the signed boundary.
        check(4'h8, 32'h8000_0000, 32'h7fff_ffff, 32'd1);
        check(4'h8, 32'h8000_0000, 32'h8000_0000, 32'd0);
        check(4'h9, 32'd1,         32'hffff_ffff, 32'd1);

        // Reserved internal ALU selectors. The decoder handles illegal instructions.
        check(4'ha, 32'd1, 32'd2, 32'd0);
        check(4'hb, 32'd1, 32'd2, 32'd0);
        check(4'hc, 32'd1, 32'd2, 32'd0);
        check(4'hd, 32'd1, 32'd2, 32'd0);
        check(4'he, 32'd1, 32'd2, 32'd0);
        check(4'hf, 32'd1, 32'd2, 32'd0);

        $display("PASS | alu | %0d checks", checks);
        $finish;
    end
endmodule

`default_nettype wire
