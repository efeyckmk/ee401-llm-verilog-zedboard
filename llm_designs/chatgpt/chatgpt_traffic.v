module TopModule (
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

    assign west_green   = east_green;
    assign west_yellow  = east_yellow;
    assign west_red     = east_red;
    assign south_green  = north_green;
    assign south_yellow = north_yellow;
    assign south_red    = north_red;

    wire ew_waiting = east_sensor | west_sensor;
    wire ns_waiting = north_sensor | south_sensor;

    wire ew_skip = ns_waiting & ~ew_waiting;
    wire ns_skip = ew_waiting & ~ns_waiting;

    wire green_active = east_green | north_green;
    wire all_red = east_red & north_red;
    wire cond = (east_green & ew_skip) |
                (north_green & ns_skip);

    reg [4:0] count;
    reg cutoff;

    wire min_elapsed = count[4] | count[3] | (&count[2:0]);
    wire nominal_end = (count == 5'd19);
    wire green_end = nominal_end |
                     (min_elapsed & (cutoff | cond));

    always @(posedge clk) begin
        if (reset) begin
            {east_green, east_yellow, east_red} <= 3'b100;
            {north_green, north_yellow, north_red} <= 3'b001;
            count <= 5'd0;
            cutoff <= 1'b0;
        end else begin
            count <= count + 5'd1;
            cutoff <= green_active & (cutoff | cond);

            if (all_red) begin
                if (count[2]) begin
                    count <= 5'd0;
                    {east_green, east_yellow, east_red}
                        <= {~ew_skip, ew_skip, 1'b0};
                    {north_green, north_yellow, north_red}
                        <= 3'b001;
                end
            end else if (emergency) begin
                {east_green, east_yellow, east_red} <= 3'b001;
                {north_green, north_yellow, north_red} <= 3'b001;
                count <= 5'd0;
                cutoff <= 1'b0;
            end else if (green_active) begin
                if (green_end) begin
                    east_green <= 1'b0;
                    north_green <= 1'b0;
                    east_yellow <= east_green;
                    north_yellow <= north_green;
                    count <= 5'd0;
                    cutoff <= 1'b0;
                end
            end else if (count[1:0] == 2'd2) begin
                count <= 5'd0;

                if (east_yellow) begin
                    {east_green, east_yellow, east_red}
                        <= 3'b001;
                    {north_green, north_yellow, north_red}
                        <= {~ns_skip, ns_skip, 1'b0};
                end else begin
                    {east_green, east_yellow, east_red}
                        <= {~ew_skip, ew_skip, 1'b0};
                    {north_green, north_yellow, north_red}
                        <= 3'b001;
                end
            end
        end
    end

endmodule
