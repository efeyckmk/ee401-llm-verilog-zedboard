module TopModule (
    input  wire               clk,
    input  wire               reset,
    input  wire signed [15:0] setpoint,
    input  wire signed [15:0] measured,
    output wire signed [15:0] control
);

    reg signed [14:0] e_prev;
    reg signed [13:0] integ;
    reg signed [11:0] control_reg;

    wire signed [31:0] e_full =
        $signed(setpoint) - $signed(measured);

    wire signed [14:0] e = e_full[14:0];

    wire signed [31:0] integ_sum =
        $signed(integ) + $signed(e);

    wire integ_fits =
        (~|integ_sum[15:13]) | (&integ_sum[15:13]);

    wire signed [13:0] integ_next =
        integ_fits ? integ_sum[13:0] :
        integ_sum[15] ? 14'sh2000 : 14'sh1FFF;

    wire signed [9:0] i_term = integ_next[13:4];

    wire signed [31:0] control_sum =
        ($signed(e) <<< 2) + $signed(e)
        - $signed(e_prev) + $signed(i_term);

    wire control_fits =
        (~|control_sum[17:11]) | (&control_sum[17:11]);

    wire signed [11:0] control_next =
        control_fits ? control_sum[11:0] :
        control_sum[17] ? 12'sh800 : 12'sh7FF;

    always @(posedge clk) begin
        if (reset) begin
            e_prev      <= 15'sd0;
            integ       <= 14'sd0;
            control_reg <= 12'sd0;
        end else begin
            e_prev      <= e;
            integ       <= integ_next;
            control_reg <= control_next;
        end
    end

    assign control = {{4{control_reg[11]}}, control_reg};

endmodule
