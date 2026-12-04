module TopModule (
    input clk,
    input reset,
    input east_sensor,
    input west_sensor,
    input north_sensor,
    input south_sensor,
    input emergency,

    output reg east_green,
    output reg west_green,
    output reg north_green,
    output reg south_green,

    output reg east_yellow,
    output reg west_yellow,
    output reg north_yellow,
    output reg south_yellow,

    output reg east_red,
    output reg west_red,
    output reg north_red,
    output reg south_red
);

    localparam EW_GREEN  = 3'd0,
               EW_YELLOW = 3'd1,
               NS_GREEN  = 3'd2,
               NS_YELLOW = 3'd3,
               ALL_RED   = 3'd4;

    reg [2:0] state, next_state;
    reg [4:0] count, next_count;

    reg cutoff, next_cutoff;

    wire ew_waiting;
    wire ns_waiting;
    wire ew_cond;
    wire ns_cond;
    wire active_cond;

    assign ew_waiting = east_sensor | west_sensor;
    assign ns_waiting = north_sensor | south_sensor;

    assign ew_cond = ns_waiting & ~ew_waiting;
    assign ns_cond = ew_waiting & ~ns_waiting;

    assign active_cond = (state == EW_GREEN)
                       ? ew_cond : ns_cond;

    // Next-state and counter logic
    always @(*) begin
        next_state  = state;
        next_count  = count;
        next_cutoff = cutoff;

        // Highest priority: synchronous reset
        if (reset) begin
            next_state  = EW_GREEN;
            next_count  = 5'd1;
            next_cutoff = 1'b0;
        end

        // Emergency is ignored while already in ALL_RED
        else if (emergency && state != ALL_RED) begin
            next_state  = ALL_RED;
            next_count  = 5'd1;
            next_cutoff = 1'b0;
        end

        else begin
            case (state)

                EW_GREEN, NS_GREEN: begin

                    // Finish after 20 cycles normally,
                    // or after at least 8 cycles if cutoff
                    // has been requested.
                    if ((count == 5'd20) ||
                        ((count >= 5'd8) &&
                         (cutoff || active_cond))) begin

                        if (state == EW_GREEN)
                            next_state = EW_YELLOW;
                        else
                            next_state = NS_YELLOW;

                        next_count  = 5'd1;
                        next_cutoff = 1'b0;
                    end
                    else begin
                        next_count = count + 5'd1;

                        // Remember an early cutoff request,
                        // even if sensors subsequently change.
                        if (active_cond)
                            next_cutoff = 1'b1;
                    end
                end

                EW_YELLOW: begin
                    if (count == 5'd3) begin

                        // Entry skip for NS green
                        if (ns_cond)
                            next_state = NS_YELLOW;
                        else
                            next_state = NS_GREEN;

                        next_count  = 5'd1;
                        next_cutoff = 1'b0;
                    end
                    else begin
                        next_count = count + 5'd1;
                    end
                end

                NS_YELLOW: begin
                    if (count == 5'd3) begin

                        // Entry skip for EW green
                        if (ew_cond)
                            next_state = EW_YELLOW;
                        else
                            next_state = EW_GREEN;

                        next_count  = 5'd1;
                        next_cutoff = 1'b0;
                    end
                    else begin
                        next_count = count + 5'd1;
                    end
                end

                ALL_RED: begin
                    if (count == 5'd5) begin

                        // Restart EW phase with entry-skip rule
                        if (ew_cond)
                            next_state = EW_YELLOW;
                        else
                            next_state = EW_GREEN;

                        next_count  = 5'd1;
                        next_cutoff = 1'b0;
                    end
                    else begin
                        next_count = count + 5'd1;
                    end
                end

                default: begin
                    next_state  = EW_GREEN;
                    next_count  = 5'd1;
                    next_cutoff = 1'b0;
                end

            endcase
        end
    end

    // State registers and registered traffic-light outputs
    always @(posedge clk) begin
        state  <= next_state;
        count  <= next_count;
        cutoff <= next_cutoff;

        east_green  <= (next_state == EW_GREEN);
        west_green  <= (next_state == EW_GREEN);
        north_green <= (next_state == NS_GREEN);
        south_green <= (next_state == NS_GREEN);

        east_yellow  <= (next_state == EW_YELLOW);
        west_yellow  <= (next_state == EW_YELLOW);
        north_yellow <= (next_state == NS_YELLOW);
        south_yellow <= (next_state == NS_YELLOW);

        east_red <= (next_state != EW_GREEN) &&
                    (next_state != EW_YELLOW);

        west_red <= (next_state != EW_GREEN) &&
                    (next_state != EW_YELLOW);

        north_red <= (next_state != NS_GREEN) &&
                     (next_state != NS_YELLOW);

        south_red <= (next_state != NS_GREEN) &&
                     (next_state != NS_YELLOW);
    end

endmodule
