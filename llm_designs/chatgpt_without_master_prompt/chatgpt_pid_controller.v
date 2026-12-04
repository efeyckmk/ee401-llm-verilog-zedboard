module pid_controller (
    input  wire               clk,
    input  wire               reset,
    input  wire signed [15:0] setpoint,
    input  wire signed [15:0] measured,
    output reg  signed [15:0] control
);

    // Internal state registers
    reg signed [31:0] integ;
    reg signed [31:0] e_prev;

    // Full-precision intermediate signals
    wire signed [31:0] e;
    wire signed [31:0] integ_sum;
    wire signed [31:0] integ_next;
    wire signed [31:0] p_term;
    wire signed [31:0] i_term;
    wire signed [31:0] d_term;
    wire signed [31:0] control_sum;
    wire signed [31:0] control_next;

    // Error calculation with explicit sign extension
    assign e = $signed({{16{setpoint[15]}}, setpoint})
             - $signed({{16{measured[15]}}, measured});

    // Integrator accumulation and saturation
    assign integ_sum = integ + e;

    assign integ_next =
        (integ_sum >  32'sd8191) ?  32'sd8191 :
        (integ_sum < -32'sd8192) ? -32'sd8192 :
        integ_sum;

    // PID terms
    assign p_term = (32'sd1024 * e) >>> 8;
    assign i_term = (32'sd16 * integ_next) >>> 8;
    assign d_term = (32'sd256 * (e - e_prev)) >>> 8;

    // Control summation and saturation
    assign control_sum = p_term + i_term + d_term;

    assign control_next =
        (control_sum >  32'sd2047) ?  32'sd2047 :
        (control_sum < -32'sd2048) ? -32'sd2048 :
        control_sum;

    // Sequential state update with synchronous reset
    always @(posedge clk) begin
        if (reset) begin
            integ   <= 32'sd0;
            e_prev  <= 32'sd0;
            control <= 16'sd0;
        end else begin
            integ   <= integ_next;
            e_prev  <= e;
            control <= control_next[15:0];
        end
    end

endmodule
