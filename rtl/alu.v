`timescale 1ns/1ps
`default_nettype none

module alu (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [3:0]  alu_op,
    output reg  [31:0] result,
    output wire        zero
);
    // These select the ALU function inside the core.
    localparam [3:0] ADD  = 4'b0000,
                     SUB  = 4'b0001,
                     AND  = 4'b0010,
                     OR   = 4'b0011,
                     XOR  = 4'b0100,
                     SLL  = 4'b0101,
                     SRL  = 4'b0110,
                     SRA  = 4'b0111,
                     SLT  = 4'b1000,
                     SLTU = 4'b1001;

    wire [4:0] shamt = b[4:0];

    always @* begin
        case (alu_op)
            ADD:  result = a + b;
            SUB:  result = a - b;
            AND:  result = a & b;
            OR:   result = a | b;
            XOR:  result = a ^ b;
            SLL:  result = a << shamt;
            SRL:  result = a >> shamt;
            SRA:  result = $signed(a) >>> shamt;
            SLT:  result = {31'b0, ($signed(a) < $signed(b))};
            SLTU: result = {31'b0, (a < b)};
            default: result = 32'b0;
        endcase
    end

    // BEQ and BNE will use this flag with SUB selected.
    assign zero = (result == 32'b0);
endmodule

`default_nettype wire
