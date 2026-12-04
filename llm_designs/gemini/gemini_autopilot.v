module TopModule (
    input         clk,
    input         reset,
    input  [15:0] cur_alt,
    input  [15:0] trg_alt,
    input  [11:0] eng0_tmp,
    input  [11:0] eng1_tmp,
    output [3:0]  eng0_pow,
    output [3:0]  eng1_pow,
    output reg    disengage
);
    reg [3:0] active_pow;
    reg       eng0_shut;
    reg       eng1_shut;
    reg [6:0] err_cnt;

    wire [16:0] err = {1'b0, trg_alt} - {1'b0, cur_alt};

    wire eng0_over = eng0_tmp[11] | (eng0_tmp[10] & eng0_tmp[9] & (eng0_tmp[8] | eng0_tmp[7] | (eng0_tmp[6] & (|eng0_tmp[5:0]))));
    wire eng1_over = eng1_tmp[11] | (eng1_tmp[10] & eng1_tmp[9] & (eng1_tmp[8] | eng1_tmp[7] | (eng1_tmp[6] & (|eng1_tmp[5:0]))));

    wire eng0_shut_next = eng0_shut | eng0_over;
    wire eng1_shut_next = eng1_shut | eng1_over;
    wire both_running   = ~eng0_shut_next & ~eng1_shut_next;

    wire hi_or  = |err[15:9];
    wire hi_and = &err[15:9];

    wire share_sat_pos = ~err[16] & (hi_or  | (~both_running &  err[8]));
    wire share_sat_neg =  err[16] & (~hi_and | (~both_running & ~err[8]));

    wire [4:0] d_half  = err[9:5] + {4'b0, (err[9] & err[4])};
    wire [4:0] share5  = both_running ? d_half : err[8:4];
    wire [5:0] pow_sum = {2'b00, active_pow} + {share5[4], share5};

    wire       clamp_zero = share_sat_neg | (~share_sat_pos & pow_sum[5]);
    wire       clamp_max  = share_sat_pos | pow_sum[4];
    wire [3:0] next_pow   = ({4{clamp_max}} | pow_sum[3:0]) & {4{~clamp_zero}};

    wire err_pos_gt_500 = ~err[16] & (hi_or  | ((&err[8:4]) & (err[3] | (err[2] & (err[1] | err[0])))));
    wire err_neg_gt_500 =  err[16] & (~hi_and | (~(|err[8:4]) & ~(err[3] & err[2])));
    wire err_gt_500     = err_pos_gt_500 | err_neg_gt_500;

    wire cnt_at_100 = err_cnt[6] & err_cnt[5] & err_cnt[2];

    assign eng0_pow = eng0_shut ? 4'd0 : active_pow;
    assign eng1_pow = eng1_shut ? 4'd0 : active_pow;

    always @(posedge clk) begin
        if (reset) begin
            active_pow <= 4'd0;
            eng0_shut  <= 1'b0;
            eng1_shut  <= 1'b0;
            err_cnt    <= 7'd0;
            disengage  <= 1'b0;
        end else begin
            active_pow <= next_pow;
            eng0_shut  <= eng0_shut_next;
            eng1_shut  <= eng1_shut_next;
            err_cnt    <= err_gt_500 ? (err_cnt + 7'd1) : 7'd0;
            disengage  <= disengage | (err_gt_500 & cnt_at_100);
        end
    end
endmodule
