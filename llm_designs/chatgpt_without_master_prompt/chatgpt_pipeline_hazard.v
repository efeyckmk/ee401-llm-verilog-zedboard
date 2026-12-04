module forwarding_hazard_unit (
    input  wire       clk,
    input  wire       reset,
    input  wire [4:0] id_ex_rs,
    input  wire [4:0] id_ex_rt,
    input  wire [4:0] ex_mem_rd,
    input  wire [4:0] mem_wb_rd,
    input  wire       ex_mem_regwrite,
    input  wire       mem_wb_regwrite,
    input  wire       ex_mem_memread,
    output reg  [1:0] forward_a,
    output reg  [1:0] forward_b,
    output reg        stall
);

    always @(posedge clk) begin
        if (reset) begin
            forward_a <= 2'b00;
            forward_b <= 2'b00;
            stall     <= 1'b0;
        end else begin

            // Forwarding for operand A (rs)
            if (ex_mem_regwrite &&
                (ex_mem_rd != 5'd0) &&
                (ex_mem_rd == id_ex_rs))
                forward_a <= 2'b01;
            else if (mem_wb_regwrite &&
                     (mem_wb_rd != 5'd0) &&
                     (mem_wb_rd == id_ex_rs))
                forward_a <= 2'b10;
            else
                forward_a <= 2'b00;

            // Forwarding for operand B (rt)
            if (ex_mem_regwrite &&
                (ex_mem_rd != 5'd0) &&
                (ex_mem_rd == id_ex_rt))
                forward_b <= 2'b01;
            else if (mem_wb_regwrite &&
                     (mem_wb_rd != 5'd0) &&
                     (mem_wb_rd == id_ex_rt))
                forward_b <= 2'b10;
            else
                forward_b <= 2'b00;

            // Load-use hazard detection
            stall <= ex_mem_memread &&
                     (ex_mem_rd != 5'd0) &&
                     ((ex_mem_rd == id_ex_rs) ||
                      (ex_mem_rd == id_ex_rt));
        end
    end

endmodule
