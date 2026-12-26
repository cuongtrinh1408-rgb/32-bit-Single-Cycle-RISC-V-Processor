`timescale 1ns/1ps
`default_nettype none

// Store a 32-bit byte address. Next-address selection belongs to the datapath.
module pc_reg (
    input  wire        clk,
    input  wire        rst,
    input  wire [31:0] pc_next,
    output reg  [31:0] pc
);
    // Active-high synchronous reset takes priority over pc_next.
    always @(posedge clk) begin
        if (rst)
            pc <= 32'd0;
        else
            pc <= pc_next;
    end
endmodule

`default_nettype wire
