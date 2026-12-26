`timescale 1ns/1ps
`default_nettype none

// Check the public ports with arbitrary initial state and unconstrained inputs.
// On BEQ/BNE the core exposes the subtraction result on the idle address bus.
// This checks branch selection given that result. The benches independently
// check comparisons against register values and verify register write-back.
module check_core (
    input wire clk, rst,
    input wire [31:0] instr, dmem_rdata
);
    wire [31:0] pc, dmem_addr, dmem_wdata;
    wire dmem_re, dmem_we, illegal;
    rv32_core dut (
        .clk(clk), .rst(rst), .instr(instr), .dmem_rdata(dmem_rdata),
        .pc(pc), .dmem_addr(dmem_addr), .dmem_wdata(dmem_wdata),
        .dmem_re(dmem_re), .dmem_we(dmem_we), .illegal(illegal)
    );

    wire [12:0] spec;
    control_spec ref_decode (.instr(instr), .expected(spec));
    wire bad = spec[0];
    wire is_lw  = (instr & 32'h707f) == 32'h2003;
    wire is_sw  = (instr & 32'h707f) == 32'h2023;
    wire is_beq = (instr & 32'h707f) == 32'h0063;
    wire is_bne = (instr & 32'h707f) == 32'h1063;
    wire [31:0] offset = {{20{instr[31]}}, instr[7], instr[30:25],
                          instr[11:8], 1'b0};
    wire jump = (is_beq && dmem_addr == 0) || (is_bne && dmem_addr != 0);

    reg sampled = 0;
    reg [31:0] expected_pc;
    always @(posedge clk) begin
        sampled <= 1;
        if (rst)        expected_pc <= 0;
        else if (bad)   expected_pc <= pc;
        else if (jump)  expected_pc <= pc + offset;
        else            expected_pc <= pc + 4;
    end

    always @* begin
        assert(illegal == bad);
        assert(dmem_re == (!rst && is_lw));
        assert(dmem_we == (!rst && is_sw));
        assert(!(dmem_re && dmem_we));
        if (sampled)
            assert(pc == expected_pc);
    end
endmodule

`default_nettype wire
