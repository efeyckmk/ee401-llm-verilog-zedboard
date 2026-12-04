module TopModule(
    input clk,
    input reset,
    input [15:0] setpoint,
    input [15:0] measured,
    output [15:0] control
);
    reg signed [13:0] integ;
    reg signed [16:0] e_prev;
    reg [11:0] ctrl;

    wire signed [16:0] e = $signed({setpoint[15], setpoint}) - $signed({measured[15], measured});
    wire signed [17:0] s = integ + e;
    wire ov1 = ~(&s[17:13] | ~(|s[17:13]));
    wire signed [13:0] integn = ov1 ? {s[17], {13{~s[17]}}} : s[13:0];
    wire signed [9:0] ish = integn[13:4];
    wire signed [19:0] sum = (e <<< 2) + e - e_prev + ish;
    wire ov2 = ~(&sum[19:11] | ~(|sum[19:11]));
    wire [11:0] cn = ov2 ? {sum[19], {11{~sum[19]}}} : sum[11:0];

    always @(posedge clk) begin
        if (reset) begin
            integ <= 14'sd0;
            e_prev <= 17'sd0;
            ctrl <= 12'd0;
        end else begin
            integ <= integn;
            e_prev <= e;
            ctrl <= cn;
        end
    end

    assign control = {{4{ctrl[11]}}, ctrl};
endmodule
