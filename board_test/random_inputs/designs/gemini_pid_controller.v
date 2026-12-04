module TopModule (
    input         clk,
    input         reset,
    input  [15:0] setpoint,
    input  [15:0] measured,
    output [15:0] control
);
    reg [13:0] integ;
    reg [14:0] e_prev;
    reg [11:0] control_q;

    wire [14:0] e = setpoint[14:0] - measured[14:0];

    wire [15:0] integ_ext = {{2{integ[13]}}, integ};
    wire [15:0] meas_inv  = ~measured;
    wire [15:0] isum_s    = integ_ext ^ setpoint ^ meas_inv;
    wire [15:0] isum_c    = {((integ_ext[14:0] & setpoint[14:0]) |
                              (integ_ext[14:0] & meas_inv[14:0]) |
                              (setpoint[14:0]  & meas_inv[14:0])), 1'b1};
    wire [15:0] integ_sum = isum_s + isum_c;

    wire        integ_ovf  = (|integ_sum[15:13]) & ~(&integ_sum[15:13]);
    wire [13:0] integ_next = {integ_sum[15],
                              integ_ovf ? {13{~integ_sum[15]}} : integ_sum[12:0]};

    wire [17:0] t1 = {e[14], e, 2'b01};
    wire [17:0] t2 = {{3{e[14]}}, e};
    wire [17:0] t3 = {{3{~e_prev[14]}}, ~e_prev};
    wire [17:0] t4 = {{9{integ_sum[15]}}, integ_next[12:4]};

    wire [17:0] csa1_s = t1 ^ t2 ^ t3;
    wire [17:0] csa1_c = {((t1[16:0] & t2[16:0]) |
                           (t1[16:0] & t3[16:0]) |
                           (t2[16:0] & t3[16:0])), 1'b0};

    wire [17:0] csa2_s = csa1_s ^ csa1_c ^ t4;
    wire [17:0] csa2_c = {((csa1_s[16:0] & csa1_c[16:0]) |
                           (csa1_s[16:0] & t4[16:0])     |
                           (csa1_c[16:0] & t4[16:0])), 1'b0};

    wire [17:0] ctrl_sum = csa2_s + csa2_c;

    wire        ctrl_ovf     = (|ctrl_sum[17:11]) & ~(&ctrl_sum[17:11]);
    wire [11:0] control_next = {ctrl_sum[17],
                                ctrl_ovf ? {11{~ctrl_sum[17]}} : ctrl_sum[10:0]};

    always @(posedge clk) begin
        if (reset) begin
            integ     <= 14'd0;
            e_prev    <= 15'd0;
            control_q <= 12'd0;
        end else begin
            integ     <= integ_next;
            e_prev    <= e;
            control_q <= control_next;
        end
    end

    assign control = {{4{control_q[11]}}, control_q};
endmodule
