module TopModule (
    input        clk,
    input        reset,
    input  [4:0] id_ex_rs,
    input  [4:0] id_ex_rt,
    input  [4:0] ex_mem_rd,
    input  [4:0] mem_wb_rd,
    input        ex_mem_regwrite,
    input        mem_wb_regwrite,
    input        ex_mem_memread,
    output [1:0] forward_a,
    output [1:0] forward_b,
    output       stall
);

    wire active    = ~reset;
    wire ex_rd_nz  = |ex_mem_rd;
    wire wb_rd_nz  = |mem_wb_rd;

    wire ex_valid  = active & ex_rd_nz;
    wire ex_fwd_en = ex_valid & ex_mem_regwrite;
    wire wb_fwd_en = active & wb_rd_nz & mem_wb_regwrite;

    wire ex_eq_rs  = (ex_mem_rd == id_ex_rs);
    wire ex_eq_rt  = (ex_mem_rd == id_ex_rt);
    wire wb_eq_rs  = (mem_wb_rd == id_ex_rs);
    wire wb_eq_rt  = (mem_wb_rd == id_ex_rt);

    wire exm_a     = ex_fwd_en & ex_eq_rs;
    wire exm_b     = ex_fwd_en & ex_eq_rt;
    wire wbm_a     = wb_fwd_en & wb_eq_rs;
    wire wbm_b     = wb_fwd_en & wb_eq_rt;

    assign forward_a = {wbm_a & ~exm_a, exm_a};
    assign forward_b = {wbm_b & ~exm_b, exm_b};
    assign stall     = ex_valid & ex_mem_memread & (ex_eq_rs | ex_eq_rt);

endmodule
