module TopModule (
    input clk,
    input reset,
    input [15:0] cur_alt, trg_alt,
    input [11:0] eng0_tmp, eng1_tmp,
    output reg [3:0] eng0_pow, eng1_pow,
    output reg disengage
);

    reg off0, off1;
    reg [6:0] count;
    wire stop0, stop1;
    wire signed [16:0] err, d, share;

    assign err = {1'b0, trg_alt} - {1'b0, cur_alt};
    assign d = err >>> 4;

    assign stop0 = off0 || eng0_tmp > 1600;
    assign stop1 = off1 || eng1_tmp > 1600;
    assign share = (stop0 || stop1) ? d : d / 17'sd2;

    function [3:0] clamp;
        input signed [16:0] power;
        begin
            if (power < 0)
                clamp = 0;
            else if (power > 15)
                clamp = 15;
            else
                clamp = power[3:0];
        end
    endfunction

    always @(posedge clk) begin
        if (reset) begin
            off0 <= 0;
            off1 <= 0;
            eng0_pow <= 0;
            eng1_pow <= 0;
            count <= 0;
            disengage <= 0;
        end
        else begin
            off0 <= stop0;
            off1 <= stop1;

            if (stop0)
                eng0_pow <= 0;
            else
                eng0_pow <= clamp({13'b0, eng0_pow} + share);

            if (stop1)
                eng1_pow <= 0;
            else
                eng1_pow <= clamp({13'b0, eng1_pow} + share);

            if (err > 500 || err < -500) begin
                if (count == 100)
                    disengage <= 1;
                else
                    count <= count + 1;
            end
            else
                count <= 0;
        end
    end
endmodule
