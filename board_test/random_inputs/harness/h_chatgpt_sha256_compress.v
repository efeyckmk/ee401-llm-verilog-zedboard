module harness_core #(parameter N = 1048576) (input clk, input rst, output reg done, output reg [31:0] sig);
    reg [63:0] l0;
    reg [20:0] cnt;
    reg [4:0] rc;
    wire [63:0] rnd = {l0};
    wire dut_rst = rst | (rc != 0) | (&l0[63:56]);
    wire [257:0] o;
    TopModule dut(.clk(clk), .reset(dut_rst), .start(rnd[0:0]), .round_idx(rnd[6:1]), .w_value(rnd[38:7]), .input_valid(rnd[39:39]), .busy(o[257:257]), .done(o[256:256]), .hash0(o[255:224]), .hash1(o[223:192]), .hash2(o[191:160]), .hash3(o[159:128]), .hash4(o[127:96]), .hash5(o[95:64]), .hash6(o[63:32]), .hash7(o[31:0]));
    wire [31:0] fold = o[31:0] ^ o[63:32] ^ o[95:64] ^ o[127:96] ^ o[159:128] ^ o[191:160] ^ o[223:192] ^ o[255:224] ^ {30'd0, o[257:256]};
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
