module TopModule (
    input        clk,
    input        reset,
    input  [7:0] temperature,
    input  [7:0] humidity,
    output [1:0] fan_speed,
    output       heater,
    output       vent
);
    localparam [1:0] S_NOMINAL = 2'b00;

    wire       hum_gt_70 = (humidity > 8'd70);
    wire       hum_lt_30 = (humidity < 8'd30);
    wire       tmp_lt_15 = (temperature < 8'd15);
    wire       tmp_gt_28 = (temperature > 8'd28);

    wire [1:0] target;
    assign target[1] = hum_gt_70 | (~hum_lt_30 & tmp_gt_28);
    assign target[0] = ~hum_gt_70 & (tmp_lt_15 | hum_lt_30 | tmp_gt_28);

    reg  [1:0] state;
    reg  [1:0] prev_target;
    reg        prev_match;

    wire       prev_ne_state  = (prev_target != state);
    wire       target_eq_prev = (target == prev_target);

    always @(posedge clk) begin
        if (reset) begin
            state       <= S_NOMINAL;
            prev_target <= S_NOMINAL;
            prev_match  <= 1'b0;
        end else begin
            prev_target <= target;
            prev_match  <= prev_ne_state & target_eq_prev & ~prev_match;
            if (target_eq_prev & prev_match) begin
                state <= prev_target;
            end
        end
    end

    assign vent         = state[1];
    assign fan_speed[1] = state[1];
    assign fan_speed[0] = ~state[1] & ~state[0];
    assign heater       = ~state[1] & state[0];
endmodule
