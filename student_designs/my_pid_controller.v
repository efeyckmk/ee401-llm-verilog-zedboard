module TopModule (
    input clk,
    input reset,
    input signed [15:0] setpoint, measured,
    output reg signed [15:0] control
);

    reg signed [31:0] integral, prev_error;
    reg signed [31:0] error, next_integral;
    reg signed [31:0] p, i, d, total;

    always @(*) begin
        error = setpoint - measured;
        next_integral = integral + error;

        if (next_integral > 8191)
            next_integral = 8191;
        else if (next_integral < -8192)
            next_integral = -8192;

        p = (1024 * error) >>> 8;
        i = (16 * next_integral) >>> 8;
        d = (256 * (error - prev_error)) >>> 8;
        total = p + i + d;
    end

    always @(posedge clk) begin
        if (reset) begin
            integral <= 0;
            prev_error <= 0;
            control <= 0;
        end
        else begin
            integral <= next_integral;
            prev_error <= error;

            if (total > 2047)
                control <= 2047;
            else if (total < -2048)
                control <= -2048;
            else
                control <= total[15:0];
        end
    end
endmodule
