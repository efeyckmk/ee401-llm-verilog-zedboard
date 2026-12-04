module harness_core #(parameter N = 1048576) (input clk, input rst, output reg done, output reg [31:0] sig);
    reg [63:0] l0;
    reg [20:0] cnt;
    reg [4:0] rc;
    wire [63:0] rnd = {l0};
    wire dut_rst = rst | (rc != 0) | (&l0[63:56]);
    wire [11:0] o;
    TopModule dut(.clk(clk), .reset(dut_rst), .east_sensor(rnd[0:0]), .west_sensor(rnd[1:1]), .north_sensor(rnd[2:2]), .south_sensor(rnd[3:3]), .emergency(rnd[4:4]), .east_green(o[11:11]), .west_green(o[10:10]), .north_green(o[9:9]), .south_green(o[8:8]), .east_yellow(o[7:7]), .west_yellow(o[6:6]), .north_yellow(o[5:5]), .south_yellow(o[4:4]), .east_red(o[3:3]), .west_red(o[2:2]), .north_red(o[1:1]), .south_red(o[0:0]));
    wire [31:0] fold = {20'd0, o[11:0]};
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
