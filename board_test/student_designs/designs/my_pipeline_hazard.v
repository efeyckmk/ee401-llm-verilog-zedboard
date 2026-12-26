module TopModule (
    input clk,
    input reset,
    input [4:0] id_ex_rs, id_ex_rt,
    input [4:0] ex_mem_rd, mem_wb_rd,
    input ex_mem_regwrite,
    input mem_wb_regwrite,
    input ex_mem_memread,
    output reg [1:0] forward_a, forward_b,
    output reg stall
);

    wire ex_write, wb_write;
    assign ex_write = ex_mem_regwrite && ex_mem_rd != 0;
    assign wb_write = mem_wb_regwrite && mem_wb_rd != 0;

    always @(posedge clk) begin
        if (reset) begin
            forward_a <= 2'b00;
            forward_b <= 2'b00;
            stall <= 0;
        end
        else begin
            if (ex_write && ex_mem_rd == id_ex_rs)
                forward_a <= 2'b01;
            else if (wb_write && mem_wb_rd == id_ex_rs)
                forward_a <= 2'b10;
            else
                forward_a <= 2'b00;

            if (ex_write && ex_mem_rd == id_ex_rt)
                forward_b <= 2'b01;
            else if (wb_write && mem_wb_rd == id_ex_rt)
                forward_b <= 2'b10;
            else
                forward_b <= 2'b00;

            stall <= ex_mem_memread && ex_mem_rd != 0 &&
                     (ex_mem_rd == id_ex_rs || ex_mem_rd == id_ex_rt);
        end
    end
endmodule
