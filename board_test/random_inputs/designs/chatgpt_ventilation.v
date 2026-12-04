module TopModule (
    input        clk,
    input        reset,
    input  [7:0] temperature,
    input  [7:0] humidity,
    output reg [1:0] fan_speed,
    output       heater,
    output       vent
);

    wire humid;
    wire heat_req;
    wire hot_req;
    wire [1:0] target;
    wire same_target;

    reg [1:0] prev_target;
    reg prev_match;

    assign humid    = humidity > 8'd70;
    assign heat_req = (temperature < 8'd15) |
                      (humidity < 8'd30);
    assign hot_req  = temperature > 8'd28;

    // NOMINAL = 00, HEAT = 01, HOT = 10, HUMID = 11
    assign target[1] = humid | (hot_req & ~heat_req);
    assign target[0] = humid | heat_req;

    assign same_target = (target == prev_target);

    assign heater = ~|fan_speed;
    assign vent   = fan_speed[1];

    always @(posedge clk) begin
        if (reset) begin
            prev_target <= 2'b00;
            prev_match  <= 1'b0;
            fan_speed   <= 2'b01;
        end else begin
            prev_target <= target;
            prev_match  <= same_target;

            if (same_target && prev_match) begin
                fan_speed[1] <= target[1];
                fan_speed[0] <= ~|target;
            end
        end
    end

endmodule
