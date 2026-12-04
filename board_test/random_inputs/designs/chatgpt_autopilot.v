module TopModule (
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

    reg shutdown0;
    reg shutdown1;
    reg [6:0] err_count;

    wire [16:0] err;
    assign err = {1'b0, trg_alt} - {1'b0, cur_alt};

    wire stop0, stop1, both_running;

    assign stop0 = shutdown0 | (eng0_tmp > 12'd1600);
    assign stop1 = shutdown1 | (eng1_tmp > 12'd1600);
    assign both_running = ~(stop0 | stop1);

    wire negative;
    wire upper_zero, upper_ones;

    assign negative = err[16];
    assign upper_zero = ~|err[15:9];
    assign upper_ones = &err[15:9];

    wire [3:0] share_low;
    wire correction;
    wire share_large;

    assign share_low = both_running ? err[8:5] : err[7:4];
    assign correction = both_running & negative & err[4];

    assign share_large = negative
                       ? (~upper_ones | (~both_running & ~err[8]))
                       : (~upper_zero | (~both_running &  err[8]));

    wire [3:0] current_power;
    wire [4:0] power_sum;
    wire [3:0] next_power;

    assign current_power = eng0_pow | eng1_pow;

    assign power_sum = {1'b0, current_power}
                     + {1'b0, share_low}
                     + {4'b0000, correction};

    assign next_power = (share_large | (power_sum[4] ^ negative))
                      ? {4{~negative}}
                      : power_sum[3:0];

    wire excessive_error;

    assign excessive_error = negative
                           ? (~upper_ones | (err[8:0] < 9'd12))
                           : (~upper_zero | (err[8:0] > 9'd500));

    always @(posedge clk) begin
        if (reset) begin
            shutdown0 <= 1'b0;
            shutdown1 <= 1'b0;
            eng0_pow  <= 4'd0;
            eng1_pow  <= 4'd0;
            err_count <= 7'd0;
            disengage <= 1'b0;
        end else begin
            shutdown0 <= stop0;
            shutdown1 <= stop1;

            eng0_pow <= stop0 ? 4'd0 : next_power;
            eng1_pow <= stop1 ? 4'd0 : next_power;

            if (!excessive_error)
                err_count <= 7'd0;
            else if (err_count != 7'd101)
                err_count <= err_count + 7'd1;

            if (excessive_error && (err_count == 7'd100))
                disengage <= 1'b1;
        end
    end

endmodule
