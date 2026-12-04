module altitude_hold_controller (
    input clk,
    input reset,
    input [15:0] cur_alt,
    input [15:0] trg_alt,
    input [11:0] eng0_tmp,
    input [11:0] eng1_tmp,
    output reg [3:0] eng0_pow,
    output reg [3:0] eng1_pow,
    output reg disengage
);

    reg eng0_shutdown;
    reg eng1_shutdown;
    reg [6:0] count;

    wire signed [16:0] err;
    wire signed [16:0] d;
    wire signed [16:0] share;

    wire eng0_running;
    wire eng1_running;

    wire signed [16:0] next_pow0;
    wire signed [16:0] next_pow1;

    // 1. Calculate altitude error
    assign err = $signed({1'b0, trg_alt}) -
                 $signed({1'b0, cur_alt});

    assign d = err >>> 4;

    // 2. Determine which engines are running
    assign eng0_running = !eng0_shutdown &&
                          (eng0_tmp <= 12'd1600);

    assign eng1_running = !eng1_shutdown &&
                          (eng1_tmp <= 12'd1600);

    // 3. Calculate shared power adjustment
    assign share = (eng0_running && eng1_running)
                   ? d / 17'sd2 : d;

    assign next_pow0 = $signed({13'b0, eng0_pow}) + share;
    assign next_pow1 = $signed({13'b0, eng1_pow}) + share;

    // Clamp power between 0 and 15
    function [3:0] clamp;
        input signed [16:0] power;
        begin
            if (power < 17'sd0)
                clamp = 4'd0;
            else if (power > 17'sd15)
                clamp = 4'd15;
            else
                clamp = power[3:0];
        end
    endfunction

    always @(posedge clk) begin
        if (reset) begin
            eng0_pow      <= 4'd0;
            eng1_pow      <= 4'd0;
            eng0_shutdown <= 1'b0;
            eng1_shutdown <= 1'b0;
            count         <= 7'd0;
            disengage     <= 1'b0;
        end
        else begin

            // Engine 0 shutdown and power update
            if (!eng0_running) begin
                eng0_shutdown <= 1'b1;
                eng0_pow <= 4'd0;
            end
            else
                eng0_pow <= clamp(next_pow0);

            // Engine 1 shutdown and power update
            if (!eng1_running) begin
                eng1_shutdown <= 1'b1;
                eng1_pow <= 4'd0;
            end
            else
                eng1_pow <= clamp(next_pow1);

            // 4. Disengagement logic
            if ((err > 17'sd500) ||
                (err < -17'sd500)) begin

                if (count < 7'd101)
                    count <= count + 7'd1;

                if (count >= 7'd100)
                    disengage <= 1'b1;
            end
            else
                count <= 7'd0;

        end
    end

endmodule
