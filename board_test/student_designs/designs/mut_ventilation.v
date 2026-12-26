module TopModule (
    input clk,
    input reset,
    input [7:0] temperature, humidity,
    output reg [1:0] fan_speed,
    output reg heater,
    output reg vent
);

    localparam [1:0] NOMINAL = 0, HEAT = 1, HUMID = 2, HOT = 3;

    reg [1:0] target, previous, older;

    always @(*) begin
        if (humidity >= 70)
            target = HUMID;
        else if (temperature < 15 || humidity < 30)
            target = HEAT;
        else if (temperature > 28)
            target = HOT;
        else
            target = NOMINAL;
    end

    always @(posedge clk) begin
        if (reset) begin
            previous <= NOMINAL;
            older <= NOMINAL;
            fan_speed <= 1;
            heater <= 0;
            vent <= 0;
        end
        else begin
            older <= previous;
            previous <= target;

            if (target == previous && target == older) begin
                heater <= (target == HEAT);
                vent <= (target == HUMID || target == HOT);

                if (target == NOMINAL)
                    fan_speed <= 1;
                else if (target == HEAT)
                    fan_speed <= 0;
                else
                    fan_speed <= 2;
            end
        end
    end
endmodule
