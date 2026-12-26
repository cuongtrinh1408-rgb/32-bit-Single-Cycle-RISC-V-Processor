`timescale 1ns/1ps
`default_nettype none

// Directed datapath probes. Only pc and instr are driven by the test sequence.
// One simulated data word lives at byte address 12. No instruction fetch yet.
module tb_control_path;
    reg clk = 0;
    reg [31:0] pc, instr;
    reg [31:0] data_word;
    integer checks;
    wire [3:0] alu_op;
    wire [1:0] imm_sel, branch;
    wire alu_src_imm, reg_write, mem_read, mem_write, illegal;
    wire [31:0] imm, rdata1, rdata2, result;
    wire zero;
    wire [4:0] rd = instr[11:7];
    wire [31:0] alu_b = alu_src_imm ? imm : rdata2;
    wire [31:0] wb_data = mem_read ? data_word : result;
    wire rf_we = reg_write && !illegal && (rd != 5'd0);
    wire take_branch = ((branch == 2'b01) && zero) ||
                       ((branch == 2'b10) && !zero);
    wire [31:0] pc_next = illegal ? pc : (take_branch ? pc + imm : pc + 32'd4);

    control decode (
        .instr(instr), .alu_op(alu_op), .imm_sel(imm_sel), .branch(branch),
        .alu_src_imm(alu_src_imm), .reg_write(reg_write),
        .mem_read(mem_read), .mem_write(mem_write), .illegal(illegal)
    );
    imm_gen gen_imm (.instr(instr), .imm_sel(imm_sel), .imm(imm));
    regfile rf (
        .clk(clk), .we(rf_we), .rs1(instr[19:15]), .rs2(instr[24:20]),
        .rd(rd), .wdata(wb_data), .rdata1(rdata1), .rdata2(rdata2)
    );
    alu op (.a(rdata1), .b(alu_b), .alu_op(alu_op), .result(result), .zero(zero));

    always #5 clk = ~clk;
    always @(posedge clk) begin
        if (mem_write && !illegal)
            data_word <= rdata2;
    end

    // The data field means write-back value for a register write, store data
    // for SW and the subtraction result for branches. It is ignored on illegal.
    localparam [3:0] REG = 4'b1000, STORE = 4'b0010, LOAD = 4'b1100,
                     BR  = 4'b0000, BAD   = 4'b0001;
    task automatic probe;
        input [31:0] at_pc, word;
        input [3:0] flags;
        input [31:0] data, next_addr;
        begin
            pc = at_pc;
            instr = word;
            #1; // Read settled controls and operands before the rising edge.
            if ({rf_we, mem_read, mem_write, illegal} !== flags || pc_next !== next_addr)
                $fatal(1, "pc=%h instr=%h flags=%b next=%h expected flags=%b next=%h",
                       pc, instr, {rf_we,mem_read,mem_write,illegal}, pc_next, flags, next_addr);
            if ((mem_read || mem_write) && result !== 32'd12)
                $fatal(1, "Bad data address %h", result);
            if (rf_we && wb_data !== data)
                $fatal(1, "x%0d got %h expected %h", rd, wb_data, data);
            if (mem_write && rdata2 !== data)
                $fatal(1, "Store got %h expected %h", rdata2, data);
            if ((flags == BR) && ((result !== data) || (zero !== (data == 0))))
                $fatal(1, "Branch comparison failed at pc=%h", pc);
            @(posedge clk);
            #1;
            if ((flags == STORE) && (data_word !== data))
                $fatal(1, "Store did not update the memory word");
            checks = checks + 1;
            @(negedge clk);
        end
    endtask

    initial begin
        checks = 0;
        if ($test$plusargs("dump")) begin
            $dumpfile("sim/control_path.vcd");
            $dumpvars(0, tb_control_path);
        end

        // Replay the first five words of tests/sum_1_to_10.hex.
        //    PC        instruction   kind    data  next PC
        probe(32'h00, 32'h00a0_0093, REG,     10, 32'h04); // ADDI x1,x0,10
        probe(32'h04, 32'h0000_0113, REG,      0, 32'h08); // ADDI x2,x0,0
        probe(32'h08, 32'h0011_0133, REG,     10, 32'h0c); // ADD  x2,x2,x1
        probe(32'h0c, 32'hfff0_8093, REG,      9, 32'h10); // ADDI x1,x1,-1
        probe(32'h10, 32'hfe00_9ce3, BR,       9, 32'h08); // BNE  x1,x0,-8, taken

        // Separate probes use the state above. The bench supplies each PC.
        probe(32'h20, 32'h0020_2623, STORE,   10, 32'h24); // SW   x2,12(x0)
        probe(32'h24, 32'h00c0_2183, LOAD,    10, 32'h28); // LW   x3,12(x0)
        probe(32'h28, 32'h0021_8463, BR,       0, 32'h30); // BEQ  x3,x2,+8, taken
        probe(32'h30, 32'h0021_9463, BR,       0, 32'h34); // BNE  x3,x2,+8, fall through
        probe(32'h34, 32'h0011_8463, BR,       1, 32'h38); // BEQ  x3,x1,+8, fall through
        probe(32'h38, 32'h0220_81b3, BAD,      0, 32'h38); // MUL  x3,x1,x2, unsupported

        // Inject a final SUB independently to confirm that x3 is still 10.
        probe(32'h40, 32'h4011_8233, REG,      1, 32'h44); // SUB  x4,x3,x1
        if (checks != 12)
            $fatal(1, "Incomplete test: %0d checks", checks);
        $display("PASS | control + imm_gen + regfile + alu | %0d checks", checks);
        $finish;
    end
endmodule

`default_nettype wire
