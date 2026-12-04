module TopModule (
    input clk,
    input reset,
    input east_sensor,
    input west_sensor,
    input north_sensor,
    input south_sensor,
    input emergency,
    output east_green,
    output west_green,
    output north_green,
    output south_green,
    output east_yellow,
    output west_yellow,
    output north_yellow,
    output south_yellow,
    output east_red,
    output west_red,
    output north_red,
    output south_red
);

    reg [2:0] state;
    reg [4:0] cnt;

    wire ew_waiting = east_sensor | west_sensor;
    wire ns_waiting = north_sensor | south_sensor;

    wire is_green  = ~state[1];
    wire is_yellow = state[1] & ~state[0];
    wire is_all_r  = state[1] & state[0];

    wire sel_ns = state[2] ^ is_yellow;
    wire cond   = sel_ns ? (ew_waiting & ~ns_waiting) : (ns_waiting & ~ew_waiting);

    wire cnt_ge_7   = cnt[4] | cnt[3] | (&cnt[2:0]);
    wire green_done = (cnt[4] & cnt[1] & cnt[0]) | ((state[0] | cond) & cnt_ge_7);
    wire phase_done = is_green  ? green_done :
                      is_yellow ? cnt[1]     :
                                  cnt[2];

    always @(posedge clk) begin
        if (reset) begin
            state <= 3'b000;
            cnt   <= 5'd0;
        end else if (emergency && !is_all_r) begin
            state <= 3'b011;
            cnt   <= 5'd0;
        end else if (phase_done) begin
            state <= {sel_ns, is_green | cond, 1'b0};
            cnt   <= 5'd0;
        end else begin
            cnt      <= cnt + 5'd1;
            state[0] <= state[0] | (is_green & cond);
        end
    end

    wire ew_g = ~state[2] & ~state[1];
    wire ew_y = ~state[2] & is_yellow;
    wire ew_r =  state[2] | is_all_r;
    wire ns_g =  state[2] & ~state[1];
    wire ns_y =  state[2] &  state[1];
    wire ns_r = ~state[2];

    assign east_green   = ew_g;
    assign west_green   = ew_g;
    assign north_green  = ns_g;
    assign south_green  = ns_g;
    assign east_yellow  = ew_y;
    assign west_yellow  = ew_y;
    assign north_yellow = ns_y;
    assign south_yellow = ns_y;
    assign east_red     = ew_r;
    assign west_red     = ew_r;
    assign north_red    = ns_r;
    assign south_red    = ns_r;

endmodule
