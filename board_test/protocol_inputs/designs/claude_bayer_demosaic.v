module TopModule (
    input            clk,
    input            reset,
    input            pixel_valid,
    input      [7:0] pixel,
    input            frame_start,
    output reg       rgb_valid,
    output reg [7:0] r,
    output reg [7:0] g,
    output reg [7:0] b
);

    // 130-pixel delay line (two rows + two pixels)
    reg [1039:0] sr;
    always @(posedge clk)
        sr <= {sr[1031:0], pixel};

    wire [7:0] BR = pixel;
    wire [7:0] BC = sr[7:0];
    wire [7:0] BL = sr[15:8];
    wire [7:0] MR = sr[511:504];
    wire [7:0] MC = sr[519:512];
    wire [7:0] ML = sr[527:520];
    wire [7:0] TR = sr[1023:1016];
    wire [7:0] TC = sr[1031:1024];
    wire [7:0] TL = sr[1039:1032];

    // control
    reg  [6:0]  dc;
    reg         go;
    reg  [12:0] k;

    always @(posedge clk) begin
        dc[5:0] <= frame_start ? 6'd0 : dc[5:0] + 6'd1;
        dc[6]   <= reset | (~frame_start & (dc[6] | (&dc[5:0])));
        go      <= ~reset & ~frame_start & ~dc[6] & (&dc[5:0]);
        k[11:0] <= go ? 12'd0 : k[11:0] + 12'd1;
        k[12]   <= reset | (~go & (k[12] | (&k[11:0])));
        rgb_valid <= ~reset & ~k[12];
    end

    wire c0  = ~|k[5:0];
    wire c63 =  &k[5:0];
    wire r0  = ~|k[11:6];
    wire r63 =  &k[11:6];

    wire [7:0] mL = c0  ? MR : ML;
    wire [7:0] mR = c63 ? ML : MR;
    wire [7:0] tL = c0  ? TR : TL;
    wire [7:0] tR = c63 ? TL : TR;
    wire [7:0] bL = c0  ? BR : BL;
    wire [7:0] bR = c63 ? BL : BR;

    wire [8:0] Sh = mL + mR;
    wire [8:0] HT = tL + tR;
    wire [8:0] HB = bL + bR;
    wire [9:0] Sc = (r0 ? HB : HT) + (r63 ? HT : HB);
    wire [8:0] Sv = (r0 ? BC : TC) + (r63 ? TC : BC);
    wire [9:0] Sx = Sh + Sv;

    wire [9:0] C4 = {MC, 2'b00};
    wire [9:0] H2 = {Sh, 1'b0};
    wire [9:0] V2 = {Sv, 1'b0};

    wire ro = k[6];
    wire co = k[0];

    wire [9:0] selR = ro ? (co ? Sc : V2) : (co ? H2 : C4);
    wire [9:0] selB = ro ? (co ? C4 : H2) : (co ? V2 : Sc);
    wire [9:0] selG = (ro ^ co) ? C4 : Sx;

    always @(posedge clk) begin
        r <= selR[9:2] + {7'd0, selR[1]};
        g <= selG[9:2] + {7'd0, selG[1]};
        b <= selB[9:2] + {7'd0, selB[1]};
    end

endmodule
