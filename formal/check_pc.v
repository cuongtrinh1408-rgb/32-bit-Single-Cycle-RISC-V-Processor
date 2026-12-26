`timescale 1ns/1ps
`default_nettype none

// The first state is unconstrained. Each following state must reflect
// the reset and next address sampled at the preceding rising edge.
module check_pc (
    input wire clk,
    input wire rst,
    input wire [31:0] pc_next
);
    wire [31:0] pc;
    pc_reg dut (.clk(clk), .rst(rst), .pc_next(pc_next), .pc(pc));

    reg have_sample = 1'b0;
    reg saved_rst;
    reg [31:0] saved_next;
    always @(posedge clk) begin
        have_sample <= 1'b1;
        saved_rst   <= rst;
        saved_next  <= pc_next;
    end

    always @* begin
        if (have_sample && saved_rst)
            assert(pc == 32'd0);
        if (have_sample && !saved_rst)
            assert(pc == saved_next);
    end
endmodule

`default_nettype wire
