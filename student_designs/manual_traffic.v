module TopModule(
    input clk,
    input reset,
    input east_sensor,
    input west_sensor,
    input north_sensor,
    input south_sensor,
    input emergency,
    output reg east_green,
    output west_green,
    output reg north_green,
    output south_green,
    output reg east_yellow,
    output west_yellow,
    output reg north_yellow,
    output south_yellow,
    output reg east_red,
    output west_red,
    output reg north_red,
    output south_red
);
    localparam EW_GREEN = 3'd0,
               EW_YELLOW = 3'd1,
               NS_GREEN = 3'd2,
               NS_YELLOW = 3'd3,
               ALL_RED = 3'd4;

    reg [2:0] state, next_state;
    reg [4:0] count;
    reg cutoff;

    wire ew_waiting, ns_waiting;
    wire ew_cut, ns_cut;

    assign ew_waiting = east_sensor | west_sensor;
    assign ns_waiting = north_sensor | south_sensor;

    assign ew_cut = ns_waiting && !ew_waiting;
    assign ns_cut = ew_waiting && !ns_waiting;

    assign west_green = east_green;
    assign west_yellow = east_yellow;
    assign west_red = east_red;
    assign south_green = north_green;
    assign south_yellow = north_yellow;
    assign south_red = north_red;

    always @(*) begin
        next_state = state;

        if (emergency && state != ALL_RED)
            next_state = ALL_RED;
        else begin
            case (state)
                EW_GREEN:
                    if (count == 20 || ((cutoff || ew_cut) && count >= 8))
                        next_state = EW_YELLOW;
                EW_YELLOW:
                    if (count == 3)
                        next_state = ns_cut ? NS_YELLOW : NS_GREEN;
                NS_GREEN:
                    if (count == 20 || ((cutoff || ns_cut) && count >= 8))
                        next_state = NS_YELLOW;
                NS_YELLOW:
                    if (count == 3)
                        next_state = ew_cut ? EW_YELLOW : EW_GREEN;
                ALL_RED:
                    if (count == 5)
                        next_state = ew_cut ? EW_YELLOW : EW_GREEN;
                default:
                    next_state = EW_GREEN;
            endcase
        end
    end

    always @(posedge clk) begin
        if (reset) begin
            state <= EW_GREEN;
            count <= 1;
            cutoff <= 0;
            east_green <= 1;
            east_yellow <= 0;
            east_red <= 0;
            north_green <= 0;
            north_yellow <= 0;
            north_red <= 1;
        end else begin
            state <= next_state;

            if (next_state != state) begin
                count <= 1;
                cutoff <= 0;
            end else begin
                count <= count + 1'b1;

                if ((state == EW_GREEN && ew_cut) ||
                    (state == NS_GREEN && ns_cut))
                    cutoff <= 1;
            end

            east_green <= (next_state == EW_GREEN);
            east_yellow <= (next_state == EW_YELLOW);
            east_red <= (next_state != EW_GREEN &&
                         next_state != EW_YELLOW);

            north_green <= (next_state == NS_GREEN);
            north_yellow <= (next_state == NS_YELLOW);
            north_red <= (next_state != NS_GREEN &&
                          next_state != NS_YELLOW);
        end
    end
endmodule