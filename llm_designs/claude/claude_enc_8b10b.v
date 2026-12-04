module TopModule (
    input        clk,
    input        reset,
    input        data_valid,
    input  [7:0] data_in,
    input        is_k_char,
    output reg       code_valid,
    output reg [9:0] code_out,
    output reg       disparity_err
);
    reg rd;
    wire ai = data_in[0], bi = data_in[1], ci = data_in[2], di = data_in[3], ei = data_in[4];
    wire fi = data_in[5], gi = data_in[6], hi = data_in[7];
    wire ki = is_k_char;

    wire aeqb = ~(ai ^ bi);
    wire ceqd = ~(ci ^ di);
    wire l22 = (ai & bi & ~ci & ~di) | (ci & di & ~ai & ~bi) | (~aeqb & ~ceqd);
    wire l40 = ai & bi & ci & di;
    wire l04 = ~ai & ~bi & ~ci & ~di;
    wire l13 = (~aeqb & ~ci & ~di) | (~ceqd & ~ai & ~bi);
    wire l31 = (~aeqb & ci & di) | (~ceqd & ai & bi);

    wire ao = ai;
    wire bo = (bi & ~l40) | l04;
    wire co = l04 | ci | (ei & di & ~ci & ~bi & ~ai);
    wire do_ = di & ~(ai & bi & ci);
    wire eo = (ei | l13) & ~(ei & di & ~ci & ~bi & ~ai);
    wire io = (l22 & ~ei) | (ei & ~di & ~ci & ~(ai & bi)) | (ei & l40) |
              (ki & ei & di & ci & ~bi & ~ai) | (ei & ~di & ci & ~bi & ~ai);

    wire pd1s6 = (ei & di & ~ci & ~bi & ~ai) | (~ei & ~l22 & ~l31);
    wire nd1s6 = ki | (ei & ~l22 & ~l13) | (~ei & ~di & ci & bi & ai);
    wire ndos6 = pd1s6;
    wire pdos6 = ki | (ei & ~l22 & ~l13);

    wire alt7 = fi & gi & hi & (ki | (rd ? (~ei & di & l31) : (ei & ~di & l13)));
    wire fo = fi & ~alt7;
    wire go = gi | (~fi & ~gi & ~hi);
    wire ho = hi;
    wire jo = (~hi & (gi ^ fi)) | alt7;
    wire nd1s4 = fi & gi;
    wire pd1s4 = (~fi & ~gi) | (ki & (fi ^ gi));
    wire ndos4 = ~fi & ~gi;
    wire pdos4 = fi & gi & hi;

    wire compls6 = rd ? nd1s6 : pd1s6;
    wire disp6 = rd ^ (ndos6 | pdos6);
    wire compls4 = disp6 ? nd1s4 : pd1s4;
    wire rdn = disp6 ^ (ndos4 | pdos4);

    wire k_ok = (ei & di & ci & ~bi & ~ai) |
                (fi & gi & hi & ei & (ai | bi) & ((ai & bi) ? (ci ^ di) : (ci & di)));
    wire err = ki & ~k_ok;

    always @(posedge clk) begin
        if (reset) begin
            rd            <= 1'b0;
            code_valid    <= 1'b0;
            disparity_err <= 1'b0;
        end else begin
            code_valid    <= data_valid;
            disparity_err <= data_valid & err;
            if (data_valid & ~err)
                rd <= rdn;
        end
        if (data_valid)
            code_out <= {fo ^ compls4, go ^ compls4, ho ^ compls4, jo ^ compls4,
                         ao ^ compls6, bo ^ compls6, co ^ compls6, do_ ^ compls6, eo ^ compls6, io ^ compls6};
    end
endmodule
