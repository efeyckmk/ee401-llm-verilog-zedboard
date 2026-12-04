module TopModule(
    input clk,
    input reset,
    input signed [15:0] setpoint,
    input signed [15:0] measured,
    output reg signed [15:0] control
);
    reg signed [13:0] integ;
    reg signed [14:0] e_prev;

    wire signed [31:0] e;
    wire signed [31:0] integ_sum;
    wire signed [31:0] next_integ;
    wire signed [31:0] result;

    assign e = setpoint - measured;
    assign integ_sum = integ + e;

    assign next_integ = (integ_sum > 32'sd8191) ? 32'sd8191 :
                        (integ_sum < -32'sd8192) ? -32'sd8192 :
                        integ_sum;

    assign result = (e <<< 2) + (next_integ >>> 4) + (e - e_prev);

    always @(posedge clk) begin
        if (reset) begin
            integ <= 0;
            e_prev <= 0;
            control <= 0;
        end else begin
            integ <= next_integ;
            e_prev <= e;

            if (result > 32'sd2047)
                control <= 16'sd2047;
            else if (result < -32'sd2048)
                control <= -16'sd2048;
            else
                control <= result;
        end
    end
endmodule