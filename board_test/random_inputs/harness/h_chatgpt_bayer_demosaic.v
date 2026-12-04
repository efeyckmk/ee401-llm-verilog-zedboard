module harness_core #(parameter N = 1048576) (input clk, input rst, output reg done, output reg [31:0] sig);
    reg [63:0] l0;
    reg [20:0] cnt;
    reg [4:0] rc;
    wire [63:0] rnd = {l0};
    wire dut_rst = rst | (rc != 0) | (&l0[63:44]);
    wire [24:0] o;
    TopModule dut(.clk(clk), .reset(dut_rst), .pixel_valid(rnd[0:0]), .pixel(rnd[8:1]), .frame_start(rnd[9:9]), .rgb_valid(o[24:24]), .r(o[23:16]), .g(o[15:8]), .b(o[7:0]));
    wire [31:0] fold = {7'd0, o[24:0]};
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
