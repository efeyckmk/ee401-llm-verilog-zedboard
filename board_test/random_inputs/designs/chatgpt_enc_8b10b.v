module TopModule (
    input  wire       clk,
    input  wire       reset,
    input  wire       data_valid,
    input  wire [7:0] data_in,
    input  wire       is_k_char,
    output reg        code_valid,
    output reg  [9:0] code_out,
    output reg        disparity_err
);

    wire [4:0] x = data_in[4:0];
    wire [2:0] y = data_in[7:5];

    reg rd;

    reg [5:0] base6;
    reg       flip6;
    reg [3:0] primary4;

    wire y7 = &y;

    wire k28 = (x == 5'd28);

    wire k_other = (x == 5'd23) |
                   (x == 5'd27) |
                   (x == 5'd29) |
                   (x == 5'd30);

    wire invalid_k = is_k_char &
                     ~(k28 | (y7 & k_other));

    wire alt_neg = (x == 5'd17) |
                   (x == 5'd18) |
                   (x == 5'd20);

    wire alt_pos = (x == 5'd11) |
                   (x == 5'd13) |
                   (x == 5'd14);

    always @* begin
        case (x)
            5'd0:  base6 = 6'b100111;
            5'd1:  base6 = 6'b011101;
            5'd2:  base6 = 6'b101101;
            5'd3:  base6 = 6'b110001;
            5'd4:  base6 = 6'b110101;
            5'd5:  base6 = 6'b101001;
            5'd6:  base6 = 6'b011001;
            5'd7:  base6 = 6'b111000;
            5'd8:  base6 = 6'b111001;
            5'd9:  base6 = 6'b100101;
            5'd10: base6 = 6'b010101;
            5'd11: base6 = 6'b110100;
            5'd12: base6 = 6'b001101;
            5'd13: base6 = 6'b101100;
            5'd14: base6 = 6'b011100;
            5'd15: base6 = 6'b010111;
            5'd16: base6 = 6'b011011;
            5'd17: base6 = 6'b100011;
            5'd18: base6 = 6'b010011;
            5'd19: base6 = 6'b110010;
            5'd20: base6 = 6'b001011;
            5'd21: base6 = 6'b101010;
            5'd22: base6 = 6'b011010;
            5'd23: base6 = 6'b111010;
            5'd24: base6 = 6'b110011;
            5'd25: base6 = 6'b100110;
            5'd26: base6 = 6'b010110;
            5'd27: base6 = 6'b110110;
            5'd28: base6 = {5'b00111, is_k_char};
            5'd29: base6 = 6'b101110;
            5'd30: base6 = 6'b011110;
            5'd31: base6 = 6'b101011;
            default: base6 = 6'b000000;
        endcase
    end

    always @* begin
        case (x)
            5'd0,  5'd1,  5'd2,  5'd4,
            5'd8,  5'd15, 5'd16, 5'd23,
            5'd24, 5'd27, 5'd29, 5'd30,
            5'd31: flip6 = 1'b1;

            5'd28: flip6 = is_k_char;

            default: flip6 = 1'b0;
        endcase
    end

    always @* begin
        case (y)
            3'd0: primary4 = 4'b1011;
            3'd1: primary4 = 4'b1001;
            3'd2: primary4 = 4'b0101;
            3'd3: primary4 = 4'b1100;
            3'd4: primary4 = 4'b1101;
            3'd5: primary4 = 4'b1010;
            3'd6: primary4 = 4'b0110;
            3'd7: primary4 = 4'b1110;
            default: primary4 = 4'b0000;
        endcase
    end

    wire flip4 = (~y[1] & ~y[0]) | y7;

    wire comp6 = flip6 | (x == 5'd7);

    wire data_comp4 = ~(y[1] ^ y[0]);

    wire comp4 = data_comp4 | is_k_char;

    wire invert_base4 = flip6 & data_comp4;

    wire use_alt_base = y7 & (is_k_char | alt_neg);

    wire fixed_fj = y7 & ~is_k_char &
                    (alt_neg | alt_pos);

    wire [3:0] base4 =
        primary4 ^
        {4{invert_base4}} ^
        {use_alt_base, 2'b00, use_alt_base};

    reg [5:0] stage6;
    reg [3:0] stage4;

    reg stage_comp6;
    reg stage_comp4_mid;
    reg stage_comp4_outer;

    reg stage_valid;
    reg stage_error;
    reg stage_toggle;

    wire invert6 = rd & stage_comp6;
    wire invert4_mid = rd & stage_comp4_mid;
    wire invert4_outer = rd & stage_comp4_outer;

    always @(posedge clk) begin
        stage6 <= base6;
        stage4 <= base4;

        stage_comp6       <= comp6;
        stage_comp4_mid   <= comp4;
        stage_comp4_outer <= comp4 & ~fixed_fj;

        code_out <= {
            stage4 ^ {
                invert4_outer,
                invert4_mid,
                invert4_mid,
                invert4_outer
            },
            stage6 ^ {6{invert6}}
        };

        if (reset) begin
            rd            <= 1'b0;
            stage_valid   <= 1'b0;
            stage_error   <= 1'b0;
            stage_toggle  <= 1'b0;
            code_valid    <= 1'b0;
            disparity_err <= 1'b0;
        end else begin
            stage_valid  <= data_valid;
            stage_error  <= data_valid & invalid_k;
            stage_toggle <= data_valid & ~invalid_k &
                            (flip6 ^ flip4);

            code_valid    <= stage_valid;
            disparity_err <= stage_error;

            rd <= rd ^ stage_toggle;
        end
    end

endmodule
