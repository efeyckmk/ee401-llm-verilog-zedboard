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
    wire ex_nz = |ex_mem_rd;
    wire wb_nz = |mem_wb_rd;

    wire ex_rs = (ex_mem_rd == id_ex_rs);
    wire ex_rt = (ex_mem_rd == id_ex_rt);
    wire wb_rs = (mem_wb_rd == id_ex_rs);
    wire wb_rt = (mem_wb_rd == id_ex_rt);

    wire ex_ok = ex_mem_regwrite & ex_nz & ~reset;
    wire wb_ok = mem_wb_regwrite & wb_nz & ~reset;

    wire exm_a = ex_ok & ex_rs;
    wire exm_b = ex_ok & ex_rt;

    assign forward_a = {~exm_a & wb_ok & wb_rs, exm_a};
    assign forward_b = {~exm_b & wb_ok & wb_rt, exm_b};

    assign stall = ex_mem_memread & ex_nz & ~reset & (ex_rs | ex_rt);
endmodule
