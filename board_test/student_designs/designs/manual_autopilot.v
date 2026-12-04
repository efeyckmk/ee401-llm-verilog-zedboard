module TopModule(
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
    reg shutdown0, shutdown1;
    reg [6:0] count;

    wire running0, running1;
    wire signed [16:0] err, d, share;
    wire signed [16:0] power0, power1;

    assign err = trg_alt - cur_alt;
    assign d = err >>> 4;

    assign running0 = !shutdown0 && eng0_tmp <= 1600;
    assign running1 = !shutdown1 && eng1_tmp <= 1600;

    assign share = (running0 && running1) ? d / 2 : d;

    assign power0 = eng0_pow + share;
    assign power1 = eng1_pow + share;

    always @(posedge clk) begin
        if (reset) begin
            eng0_pow <= 0;
            eng1_pow <= 0;
            shutdown0 <= 0;
            shutdown1 <= 0;
            disengage <= 0;
            count <= 0;
        end else begin
            if (eng0_tmp > 1600)
                shutdown0 <= 1;
            if (eng1_tmp > 1600)
                shutdown1 <= 1;

            if (!running0 || power0 < 0)
                eng0_pow <= 0;
            else if (power0 > 15)
                eng0_pow <= 15;
            else
                eng0_pow <= power0;

            if (!running1 || power1 < 0)
                eng1_pow <= 0;
            else if (power1 > 15)
                eng1_pow <= 15;
            else
                eng1_pow <= power1;

            if (err > 500 || err < -500) begin
                if (count == 100)
                    disengage <= 1;
                else
                    count <= count + 1'b1;
            end else
                count <= 0;
        end
    end
endmodule