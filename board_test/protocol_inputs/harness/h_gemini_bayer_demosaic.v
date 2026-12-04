module harness_core #(parameter N = 1048576) (input clk, input rst, output reg done, output reg [31:0] sig);
    reg [63:0] l0;
    reg [20:0] cnt;
    reg [4:0] rc;
    reg [1:0] st;
    reg [12:0] pc;
    reg [9:0] gc;
    reg pv, fs; reg [7:0] px;
    wire rgb_valid; wire [7:0] r, g, b;
    TopModule dut(.clk(clk), .reset(rst | (rc != 0)), .pixel_valid(pv), .pixel(px), .frame_start(fs), .rgb_valid(rgb_valid), .r(r), .g(g), .b(b));
    wire [31:0] fold = {7'd0, rgb_valid, rgb_valid ? {r, g, b} : 24'd0};
    always @(posedge clk) begin
        if (rst) begin
            l0 <= 64'h9e3779b97f4a7c15; cnt <= 0; rc <= 5'd16; sig <= 32'hFFFFFFFF; done <= 1'b0;
            st <= 0; pc <= 0; gc <= 0; pv <= 0; fs <= 0; px <= 0;
        end else if (!done) begin
            l0 <= {l0[62:0], l0[63] ^ l0[62] ^ l0[60] ^ l0[59]};
            if (rc != 0) rc <= rc - 1'b1;
            else begin
                sig <= {sig[30:0], sig[31] ^ sig[21] ^ sig[1] ^ sig[0]} ^ fold;
                case (st)
                    0: begin fs <= 1'b1; pv <= 1'b0; st <= 1; pc <= 0; end
                    1: begin fs <= 1'b0; pv <= 1'b1; px <= l0[7:0]; pc <= pc + 1'b1;
                             if (pc == 13'd4095) begin st <= 2; gc <= {1'b0, l0[16:8]}; end end
                    2: begin pv <= 1'b0; px <= l0[7:0];
                             if (gc == 0) st <= 0; else gc <= gc - 1'b1; end
                    default: st <= 0;
                endcase
            end
            cnt <= cnt + 1'b1;
            if (cnt == N - 1) done <= 1'b1;
        end
    end
endmodule
