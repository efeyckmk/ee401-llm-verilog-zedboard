module TopModule (
    input clk,
    input reset,
    input [4:0] id_ex_rs,
    input [4:0] id_ex_rt,
    input [4:0] ex_mem_rd,
    input [4:0] mem_wb_rd,
    input ex_mem_regwrite,
    input mem_wb_regwrite,
    input ex_mem_memread,
    output [1:0] forward_a,
    output [1:0] forward_b,
    output stall
);

    wire ex_valid, wb_valid;
    wire ex_match_a, ex_match_b;
    wire ex_fwd_a, ex_fwd_b;

    assign ex_valid = (|ex_mem_rd) & ~reset;
    assign wb_valid = (|mem_wb_rd) & mem_wb_regwrite & ~reset;

    assign ex_match_a = ex_valid & (ex_mem_rd == id_ex_rs);
    assign ex_match_b = ex_valid & (ex_mem_rd == id_ex_rt);

    assign ex_fwd_a = ex_match_a & ex_mem_regwrite;
    assign ex_fwd_b = ex_match_b & ex_mem_regwrite;

    assign forward_a[0] = ex_fwd_a;
    assign forward_b[0] = ex_fwd_b;

    assign forward_a[1] = wb_valid & (mem_wb_rd == id_ex_rs) & ~ex_fwd_a;
    assign forward_b[1] = wb_valid & (mem_wb_rd == id_ex_rt) & ~ex_fwd_b;

    assign stall = ex_mem_memread & (ex_match_a | ex_match_b);

endmodule
