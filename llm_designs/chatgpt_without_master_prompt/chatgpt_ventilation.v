module TopModule (
    input  wire       clk,
    input  wire       reset,
    input  wire [7:0] temperature,
    input  wire [7:0] humidity,
    output reg  [1:0] fan_speed,
    output reg        heater,
    output reg        vent
);

    // State encoding
    localparam [1:0]
        NOMINAL = 2'b00,
        HEAT    = 2'b01,
        HOT     = 2'b10,
        HUMID   = 2'b11;

    reg [1:0] state;
    reg [1:0] target_state;
    reg [1:0] candidate_state;
    reg [1:0] count;

    // Target-state evaluation in priority order
    always @(*) begin
        if (humidity > 8'd70)
            target_state = HUMID;
        else if ((temperature < 8'd15) ||
                 (humidity < 8'd30))
            target_state = HEAT;
        else if (temperature <= 8'd28)
            target_state = NOMINAL;
        else
            target_state = HOT;
    end

    // Sequential FSM, debounce logic and registered outputs
    always @(posedge clk) begin
        if (reset) begin
            state           <= NOMINAL;
            candidate_state <= NOMINAL;
            count           <= 2'd0;

            fan_speed       <= 2'd1;
            heater          <= 1'b0;
            vent            <= 1'b0;
        end
        else begin
            if (target_state == state) begin
                // No transition required; cancel pending transition
                candidate_state <= state;
                count           <= 2'd0;
            end
            else if (target_state != candidate_state) begin
                // First observation of a different target
                candidate_state <= target_state;
                count           <= 2'd1;
            end
            else if (count == 2'd2) begin
                // Third consecutive observation: transition now
                state <= target_state;
                count <= 2'd0;

                case (target_state)
                    NOMINAL: begin
                        fan_speed <= 2'd1;
                        heater    <= 1'b0;
                        vent      <= 1'b0;
                    end

                    HEAT: begin
                        fan_speed <= 2'd0;
                        heater    <= 1'b1;
                        vent      <= 1'b0;
                    end

                    HOT, HUMID: begin
                        fan_speed <= 2'd2;
                        heater    <= 1'b0;
                        vent      <= 1'b1;
                    end

                    default: begin
                        fan_speed <= 2'd1;
                        heater    <= 1'b0;
                        vent      <= 1'b0;
                    end
                endcase
            end
            else begin
                count <= count + 2'd1;
            end
        end
    end

endmodule
