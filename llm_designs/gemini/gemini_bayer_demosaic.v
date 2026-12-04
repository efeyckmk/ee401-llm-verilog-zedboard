module TopModule (
    input clk,
    input reset,
    input pixel_valid,
    input [7:0] pixel,
    input frame_start,
    output reg rgb_valid,
    output reg [7:0] r,
    output reg [7:0] g,
    output reg [7:0] b
);

    reg [7:0] sr [0:129];
    integer i;

    reg armed;
    reg start_pending;
    reg [5:0] start_cnt;

    reg out_active;
    reg [11:0] out_cnt;

    reg pipe_valid;
    reg pipe_r0;
    reg pipe_c0;
    reg [8:0] sum_h_q;
    reg [8:0] sum_v_q;
    reg [8:0] sum_d0_q;
    reg [8:0] sum_d2_q;

    wire [5:0] out_r = out_cnt[11:6];
    wire [5:0] out_c = out_cnt[5:0];

    wire top_edge   = (out_r == 6'd0);
    wire bot_edge   = (out_r == 6'd63);
    wire left_edge  = (out_c == 6'd0);
    wire right_edge = (out_c == 6'd63);

    wire [7:0] w00 = sr[129];
    wire [7:0] w01 = sr[128];
    wire [7:0] w02 = sr[127];
    wire [7:0] w10 = sr[65];
    wire [7:0] w12 = sr[63];
    wire [7:0] w20 = sr[1];
    wire [7:0] w21 = sr[0];
    wire [7:0] w22 = pixel;

    wire [7:0] p10 = left_edge  ? w12 : w10;
    wire [7:0] p12 = right_edge ? w10 : w12;
    wire [7:0] p01 = top_edge   ? w21 : w01;
    wire [7:0] p21 = bot_edge   ? w01 : w21;

    wire [8:0] sum_h_raw = {1'b0, p10} + {1'b0, p12} + 9'd1;
    wire [8:0] sum_v_raw = {1'b0, p01} + {1'b0, p21} + 9'd1;

    wire [7:0] d0_l = left_edge  ? w02 : w00;
    wire [7:0] d0_r = right_edge ? w00 : w02;
    wire [7:0] d2_l = left_edge  ? w22 : w20;
    wire [7:0] d2_r = right_edge ? w20 : w22;

    wire [8:0] sum_d0_raw = {1'b0, d0_l} + {1'b0, d0_r} + 9'd1;
    wire [8:0] sum_d2_raw = {1'b0, d2_l} + {1'b0, d2_r} + 9'd1;

    wire [8:0] sum_d0_m = top_edge ? sum_d2_raw : sum_d0_raw;
    wire [8:0] sum_d2_m = bot_edge ? sum_d0_raw : sum_d2_raw;

    wire [9:0] sum_cross = {1'b0, sum_h_q}  + {1'b0, sum_v_q};
    wire [9:0] sum_diag  = {1'b0, sum_d0_q} + {1'b0, sum_d2_q};

    wire [7:0] avg_h     = sum_h_q[8:1];
    wire [7:0] avg_v     = sum_v_q[8:1];
    wire [7:0] avg_cross = sum_cross[9:2];
    wire [7:0] avg_diag  = sum_diag[9:2];
    wire [7:0] center_p  = sr[65];

    always @(posedge clk) begin
        if (reset) begin
            for (i = 0; i < 130; i = i + 1) begin
                sr[i] <= 8'd0;
            end
            armed         <= 1'b0;
            start_pending <= 1'b0;
            start_cnt     <= 6'd0;
            out_active    <= 1'b0;
            out_cnt       <= 12'd0;
            pipe_valid    <= 1'b0;
            pipe_r0       <= 1'b0;
            pipe_c0       <= 1'b0;
            sum_h_q       <= 9'd0;
            sum_v_q       <= 9'd0;
            sum_d0_q      <= 9'd0;
            sum_d2_q      <= 9'd0;
            rgb_valid     <= 1'b0;
            r             <= 8'd0;
            g             <= 8'd0;
            b             <= 8'd0;
        end else begin
            sr[0] <= pixel;
            for (i = 1; i < 130; i = i + 1) begin
                sr[i] <= sr[i - 1];
            end

            if (frame_start) begin
                armed <= 1'b1;
            end else if (pixel_valid) begin
                armed <= 1'b0;
            end

            if (armed && pixel_valid) begin
                start_pending <= 1'b1;
                start_cnt     <= 6'd63;
            end else if (start_pending) begin
                if (start_cnt == 6'd0) begin
                    start_pending <= 1'b0;
                end else begin
                    start_cnt <= start_cnt - 6'd1;
                end
            end

            if (start_pending && (start_cnt == 6'd0)) begin
                out_active <= 1'b1;
                out_cnt    <= 12'd0;
            end else if (out_active) begin
                if (&out_cnt) begin
                    out_active <= 1'b0;
                    out_cnt    <= 12'd0;
                end else begin
                    out_cnt <= out_cnt + 12'd1;
                end
            end

            pipe_valid <= out_active;
            pipe_r0    <= out_r[0];
            pipe_c0    <= out_c[0];
            sum_h_q    <= sum_h_raw;
            sum_v_q    <= sum_v_raw;
            sum_d0_q   <= sum_d0_m;
            sum_d2_q   <= sum_d2_m;

            rgb_valid <= pipe_valid;
            case ({pipe_r0, pipe_c0})
                2'b00: begin
                    r <= center_p;
                    g <= avg_cross;
                    b <= avg_diag;
                end
                2'b01: begin
                    r <= avg_h;
                    g <= center_p;
                    b <= avg_v;
                end
                2'b10: begin
                    r <= avg_v;
                    g <= center_p;
                    b <= avg_h;
                end
                2'b11: begin
                    r <= avg_diag;
                    g <= avg_cross;
                    b <= center_p;
                end
            endcase
        end
    end

endmodule
