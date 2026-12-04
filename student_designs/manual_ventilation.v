module TopModule(
    input clk,
    input reset,
    input [7:0] temperature,
    input [7:0] humidity,
    output reg [1:0] fan_speed,
    output reg heater,
    output reg vent
);
    localparam NOMINAL = 2'b00,
               HEAT = 2'b01,
               HUMID = 2'b10,
               HOT = 2'b11;

    reg [1:0] state;
    reg [1:0] target;
    reg [1:0] previous_target;
    reg [1:0] count;

    always @(*) begin
        if (humidity > 70)
            target = HUMID;
        else if (temperature < 15 || humidity < 30)
            target = HEAT;
        else if (temperature <= 28)
            target = NOMINAL;
        else
            target = HOT;
    end

    always @(posedge clk) begin
        if (reset) begin
            state <= NOMINAL;
            previous_target <= NOMINAL;
            count <= 0;
            fan_speed <= 1;
            heater <= 0;
            vent <= 0;
        end else begin
            previous_target <= target;
            if (target == state)
                count <= 0;
            else if (target != previous_target)
                count <= 1;
            else if (count == 2) begin
                state <= target;
                count <= 0;
                case (target)
                    NOMINAL: begin
                        fan_speed <= 1;
                        heater <= 0;
                        vent <= 0;
                    end
                    HEAT: begin
                        fan_speed <= 0;
                        heater <= 1;
                        vent <= 0;
                    end
                    HUMID, HOT: begin
                        fan_speed <= 2;
                        heater <= 0;
                        vent <= 1;
                    end
                endcase
            end else
                count <= count + 1'b1;
        end
    end
endmodule