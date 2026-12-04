module harness_core #(parameter N = 1048576) (input clk, input rst, output reg done, output reg [31:0] sig);
    reg [63:0] l0;
    reg [20:0] cnt;
    reg [4:0] rc;
    wire [63:0] rnd = {l0};
    wire dut_rst = rst | (rc != 0) | (&l0[63:56]);
    wire [4:0] o;
    TopModule dut(.clk(clk), .reset(dut_rst), .id_ex_rs(rnd[4:0]), .id_ex_rt(rnd[9:5]), .ex_mem_rd(rnd[14:10]), .mem_wb_rd(rnd[19:15]), .ex_mem_regwrite(rnd[20:20]), .mem_wb_regwrite(rnd[21:21]), .ex_mem_memread(rnd[22:22]), .forward_a(o[4:3]), .forward_b(o[2:1]), .stall(o[0:0]));
    wire [31:0] fold = {27'd0, o[4:0]};
    always @(posedge clk) begin
        if (rst) begin
            l0 <= 64'h9e3779b97f4a7c15;
            cnt <= 0; rc <= 5'd16; sig <= 32'hFFFFFFFF; done <= 1'b0;
        end else if (!done) begin
            l0 <= {l0[62:0], l0[63] ^ l0[62] ^ l0[60] ^ l0[59]};
            if (rc != 0) rc <= rc - 1'b1;
            if (rc == 0) sig <= {sig[30:0], sig[31] ^ sig[21] ^ sig[1] ^ sig[0]} ^ fold;
            cnt <= cnt + 1'b1;
            if (cnt == N - 1) done <= 1'b1;
        end
    end
endmodule
