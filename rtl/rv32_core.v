`timescale 1ns/1ps
`default_nettype none

// Single-cycle core for the 15 instructions in docs/architecture.md.
// Addresses are in bytes. Both external read ports must respond in this cycle.
module rv32_core (
    input  wire        clk,
    input  wire        rst,
    input  wire [31:0] instr,
    input  wire [31:0] dmem_rdata,
    output wire [31:0] pc,
    output wire [31:0] dmem_addr,
    output wire [31:0] dmem_wdata,
    output wire        dmem_re,
    output wire        dmem_we,
    output wire        illegal
);
    localparam [1:0] BR_EQ = 2'b01, BR_NE = 2'b10;
    wire [4:0] rs1 = instr[19:15];
    wire [4:0] rs2 = instr[24:20];
    wire [4:0] rd  = instr[11:7];

    wire [3:0] alu_op;
    wire [1:0] imm_sel, branch;
    wire alu_src_imm, reg_write, mem_read, mem_write;
    wire [31:0] imm, rdata1, rdata2, alu_b, result, wb_data, pc_next;
    wire zero, take_branch, active, rf_we;

    control decode (
        .instr(instr), .alu_op(alu_op), .imm_sel(imm_sel), .branch(branch),
        .alu_src_imm(alu_src_imm), .reg_write(reg_write),
        .mem_read(mem_read), .mem_write(mem_write), .illegal(illegal)
    );

    imm_gen gen_imm (.instr(instr), .imm_sel(imm_sel), .imm(imm));

    regfile rf (
        .clk(clk), .we(rf_we), .rs1(rs1), .rs2(rs2), .rd(rd),
        .wdata(wb_data), .rdata1(rdata1), .rdata2(rdata2)
    );

    assign alu_b = alu_src_imm ? imm : rdata2;
    alu execute (
        .a(rdata1), .b(alu_b), .alu_op(alu_op), .result(result), .zero(zero)
    );

    // For SW, the immediate goes to the ALU and rs2 goes to the data port.
    assign active     = !rst && !illegal;
    assign dmem_addr  = result;
    assign dmem_wdata = rdata2;
    assign dmem_re    = active && mem_read;
    assign dmem_we    = active && mem_write;

    // LW writes the returned word. Arithmetic instructions write the ALU result.
    assign wb_data = mem_read ? dmem_rdata : result;
    assign rf_we   = active && reg_write && (rd != 5'd0);

    // imm_gen already produces a signed displacement in bytes.
    assign take_branch = ((branch == BR_EQ) && zero) ||
                         ((branch == BR_NE) && !zero);
    assign pc_next = illegal ? pc : (take_branch ? pc + imm : pc + 32'd4);
    pc_reg fetch (.clk(clk), .rst(rst), .pc_next(pc_next), .pc(pc));
endmodule

`default_nettype wire
