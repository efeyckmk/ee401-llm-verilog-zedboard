module TopModule (
    input        clk,
    input        reset,
    input  [7:0] temperature,
    input  [7:0] humidity,
    output [1:0] fan_speed,
    output       heater,
    output       vent
);
    wire h70 = (humidity > 8'd70);
    wire h30 = (humidity < 8'd30);
    wire t15 = (temperature < 8'd15);
    wire t28 = (temperature > 8'd28);

    // target code {p,q}: HUMID=11, HEAT=01, NOMINAL=00, HOT=10
    wire p = h70 | (t28 & ~h30);
    wire q = h70 | t15 | h30;

    reg h, v;          // state: NOMINAL=00, HEAT=h, VENT group (HUMID/HOT)=v
    reg c1, c0;        // previous target
    reg b;             // previous two observations matched

    wire eq_state = v ? p : (~p & (q == h));
    wire m        = (p == c1) & (q == c0);
    wire go       = ~eq_state & m;

    always @(posedge clk) begin
        if (reset) begin
            h  <= 1'b0;
            v  <= 1'b0;
            c1 <= 1'b0;
            c0 <= 1'b0;
            b  <= 1'b0;
        end else begin
            c1 <= p;
            c0 <= q;
            b  <= go & ~b;
            if (go & b) begin
                h <= ~p & q;
                v <= p;
            end
        end
    end

    assign heater    = h;
    assign vent      = v;
    assign fan_speed = {v, ~(h | v)};
endmodule
