`timescale 1ns/1ps
`default_nettype none

// Independent arithmetic reference for a single binary request.
// State retention, initialization and X/Z inputs are tested in simulation.
module check_mem_access (
    input wire [31:0] addr,
    input wire re, we
);
    wire [7:0] index;
    wire read_ok, write_ok, fault;
    mem_access dut (.addr(addr), .re(re), .we(we), .index(index),
                    .read_ok(read_ok), .write_ok(write_ok), .fault(fault));

    wire legal_word = (addr <= 32'd1020) && ((addr % 4) == 0);
    always @* begin
        assert(read_ok  == (re && !we && legal_word));
        assert(write_ok == (we && !re && legal_word));
        assert(fault == ((re && we) || ((re || we) && !legal_word)));
        assert(!(read_ok && write_ok));
        if (read_ok || write_ok)
            assert({22'b0, index, 2'b00} == addr);
    end
endmodule

`default_nettype wire
