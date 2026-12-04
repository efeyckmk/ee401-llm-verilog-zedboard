module TopModule(
    input clk,
    input reset,
    input [15:0] cur_alt,
    input [15:0] trg_alt,
    input [11:0] eng0_tmp,
    input [11:0] eng1_tmp,
    output reg [3:0] eng0_pow,
    output reg [3:0] eng1_pow,
    output reg disengage
);
    reg sd0, sd1;
    reg [6:0] cnt;

    wire [16:0] err = {1'b0, trg_alt} - {1'b0, cur_alt};
    wire [12:0] d   = err[16:4];

    wire sd0n = sd0 | (eng0_tmp > 12'd1600);
    wire sd1n = sd1 | (eng1_tmp > 12'd1600);
    wire both = ~sd0n & ~sd1n;

    wire [12:0] dh   = d + {12'd0, d[12]};
    wire [12:0] half = {dh[12], dh[12:1]};
    wire [12:0] s    = both ? half : d;

    wire inr = (s[12:4] == 9'h000) | (s[12:4] == 9'h1ff);

    function [3:0] upd;
        input [3:0] p;
        input [12:0] sv;
        input in_range;
        reg [5:0] t;
        begin
            t = {2'b00, p} + {sv[4], sv[4:0]};
            if (!in_range)
                upd = sv[12] ? 4'd0 : 4'd15;
            else if (t[5])
                upd = 4'd0;
            else if (t[4])
                upd = 4'd15;
            else
                upd = t[3:0];
        end
    endfunction

    wire big = err[16] ? (err[15:0] < 16'd65036) : (err[15:0] > 16'd500);
    wire [6:0] cnt_n = big ? (cnt + 7'd1) : 7'd0;

    always @(posedge clk) begin
        if (reset) begin
            sd0 <= 1'b0;
            sd1 <= 1'b0;
            cnt <= 7'd0;
            eng0_pow <= 4'd0;
            eng1_pow <= 4'd0;
            disengage <= 1'b0;
        end else begin
            sd0 <= sd0n;
            sd1 <= sd1n;
            cnt <= cnt_n;
            eng0_pow <= sd0n ? 4'd0 : upd(eng0_pow, s, inr);
            eng1_pow <= sd1n ? 4'd0 : upd(eng1_pow, s, inr);
            if (cnt_n > 7'd100)
                disengage <= 1'b1;
        end
    end
endmodule
