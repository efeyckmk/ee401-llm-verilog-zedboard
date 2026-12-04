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
    wire exm_rs = ex_mem_regwrite && ex_mem_rd != 0 && ex_mem_rd == id_ex_rs;
    wire exm_rt = ex_mem_regwrite && ex_mem_rd != 0 && ex_mem_rd == id_ex_rt;
    wire wbm_rs = mem_wb_regwrite && mem_wb_rd != 0 && mem_wb_rd == id_ex_rs;
    wire wbm_rt = mem_wb_regwrite && mem_wb_rd != 0 && mem_wb_rd == id_ex_rt;

    assign forward_a = reset ? 2'b00 : exm_rs ? 2'b01 : wbm_rs ? 2'b10 : 2'b00;
    assign forward_b = reset ? 2'b00 : exm_rt ? 2'b01 : wbm_rt ? 2'b10 : 2'b00;
    assign stall = reset ? 1'b0 : ex_mem_memread && ex_mem_rd != 0 && (ex_mem_rd == id_ex_rs || ex_mem_rd == id_ex_rt);

endmodule
