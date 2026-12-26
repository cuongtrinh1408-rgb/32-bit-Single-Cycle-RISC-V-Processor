`timescale 1ns/1ps
`default_nettype none

// Two asynchronous reads and one rising-edge write.
// x0 reads as zero. Software initializes x1 through x31 before use.
module regfile (
    input  wire        clk,
    input  wire        we,
    input  wire [4:0]  rs1,
    input  wire [4:0]  rs2,
    input  wire [4:0]  rd,
    input  wire [31:0] wdata,
    output wire [31:0] rdata1,
    output wire [31:0] rdata2
);
    reg [31:0] regs [1:31];

    assign rdata1 = (rs1 == 5'd0) ? 32'd0 : regs[rs1];
    assign rdata2 = (rs2 == 5'd0) ? 32'd0 : regs[rs2];

    always @(posedge clk) begin
        if (we && (rd != 5'd0))
            regs[rd] <= wdata;
    end
endmodule

`default_nettype wire
