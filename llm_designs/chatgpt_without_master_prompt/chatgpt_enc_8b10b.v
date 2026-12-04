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

    // Running disparity: 0 = RD-, 1 = RD+
    reg rd;

    // Input pipeline registers
    reg       valid_reg;
    reg [7:0] data_reg;
    reg       k_reg;

    wire [4:0] x;
    wire [2:0] y;

    assign x = data_reg[4:0];
    assign y = data_reg[7:5];

    // Combinational encoding signals
    reg [5:0] code6;
    reg [3:0] code4;
    reg [9:0] encoded;
    reg       rd_mid;
    reg       rd_next;
    reg       invalid_k;

    // Update disparity after a 6-bit sub-block
    function update_rd6;
        input       rd_in;
        input [5:0] bits;

        integer i;
        integer ones;

        begin
            ones = 0;

            for (i = 0; i < 6; i = i + 1)
                ones = ones + bits[i];

            if (ones > 3)
                update_rd6 = 1'b1;
            else if (ones < 3)
                update_rd6 = 1'b0;
            else
                update_rd6 = rd_in;
        end
    endfunction

    // Update disparity after a 4-bit sub-block
    function update_rd4;
        input       rd_in;
        input [3:0] bits;

        integer i;
        integer ones;

        begin
            ones = 0;

            for (i = 0; i < 4; i = i + 1)
                ones = ones + bits[i];

            if (ones > 2)
                update_rd4 = 1'b1;
            else if (ones < 2)
                update_rd4 = 1'b0;
            else
                update_rd4 = rd_in;
        end
    endfunction

    // Combinational 8b10b encoder
    always @(*) begin

        code6     = 6'b000000;
        code4     = 4'b0000;
        encoded   = 10'b0000000000;
        rd_mid    = rd;
        rd_next   = rd;
        invalid_k = 1'b0;

        if (k_reg) begin

            // Control characters: RD- codewords
            // Output format: {fghj, abcdei}
            case (data_reg)

                // K.28.0 through K.28.7
                8'h1C: encoded = 10'b0100_001111;
                8'h3C: encoded = 10'b1001_001111;
                8'h5C: encoded = 10'b0101_001111;
                8'h7C: encoded = 10'b0011_001111;
                8'h9C: encoded = 10'b0010_001111;
                8'hBC: encoded = 10'b1010_001111;
                8'hDC: encoded = 10'b0110_001111;
                8'hFC: encoded = 10'b1000_001111;

                // Other valid control characters
                8'hF7: encoded = 10'b1000_111010;
                8'hFB: encoded = 10'b1000_110110;
                8'hFD: encoded = 10'b1000_101110;
                8'hFE: encoded = 10'b1000_011110;

                default: begin
                    encoded   = 10'b0000000000;
                    invalid_k = 1'b1;
                end

            endcase

            if (!invalid_k) begin

                // RD+ control codewords are complements
                if (rd)
                    encoded = ~encoded;

                // Update running disparity
                rd_mid  = update_rd6(rd, encoded[5:0]);
                rd_next = update_rd4(rd_mid, encoded[9:6]);

            end

        end else begin

            // Standard 5b/6b encoding table
            case (x)

                5'd0:  code6 = rd ? 6'b011000 : 6'b100111;
                5'd1:  code6 = rd ? 6'b100010 : 6'b011101;
                5'd2:  code6 = rd ? 6'b010010 : 6'b101101;
                5'd3:  code6 = 6'b110001;
                5'd4:  code6 = rd ? 6'b001010 : 6'b110101;
                5'd5:  code6 = 6'b101001;
                5'd6:  code6 = 6'b011001;
                5'd7:  code6 = rd ? 6'b000111 : 6'b111000;
                5'd8:  code6 = rd ? 6'b000110 : 6'b111001;
                5'd9:  code6 = 6'b100101;
                5'd10: code6 = 6'b010101;
                5'd11: code6 = 6'b110100;
                5'd12: code6 = 6'b001101;
                5'd13: code6 = 6'b101100;
                5'd14: code6 = 6'b011100;
                5'd15: code6 = rd ? 6'b101000 : 6'b010111;
                5'd16: code6 = rd ? 6'b100100 : 6'b011011;
                5'd17: code6 = 6'b100011;
                5'd18: code6 = 6'b010011;
                5'd19: code6 = 6'b110010;
                5'd20: code6 = 6'b001011;
                5'd21: code6 = 6'b101010;
                5'd22: code6 = 6'b011010;
                5'd23: code6 = rd ? 6'b000101 : 6'b111010;
                5'd24: code6 = rd ? 6'b001100 : 6'b110011;
                5'd25: code6 = 6'b100110;
                5'd26: code6 = 6'b010110;
                5'd27: code6 = rd ? 6'b001001 : 6'b110110;
                5'd28: code6 = 6'b001110;
                5'd29: code6 = rd ? 6'b010001 : 6'b101110;
                5'd30: code6 = rd ? 6'b100001 : 6'b011110;
                5'd31: code6 = rd ? 6'b010100 : 6'b101011;

                default: code6 = 6'b000000;

            endcase

            // Intra-symbol disparity propagation
            rd_mid = update_rd6(rd, code6);

            // Standard 3b/4b encoding table
            // Uses updated disparity from the 5b/6b stage
            case (y)

                3'd0: code4 = rd_mid ? 4'b0100 : 4'b1011;
                3'd1: code4 = 4'b1001;
                3'd2: code4 = 4'b0101;
                3'd3: code4 = rd_mid ? 4'b0011 : 4'b1100;
                3'd4: code4 = rd_mid ? 4'b0010 : 4'b1101;
                3'd5: code4 = 4'b1010;
                3'd6: code4 = 4'b0110;

                3'd7: begin

                    if ((!rd_mid &&
                         ((x == 5'd17) ||
                          (x == 5'd18) ||
                          (x == 5'd20))) ||

                        (rd_mid &&
                         ((x == 5'd11) ||
                          (x == 5'd13) ||
                          (x == 5'd14)))) begin

                        // Alternate A7 encoding
                        code4 = rd_mid ? 4'b1000 : 4'b0111;

                    end else begin

                        // Primary P7 encoding
                        code4 = rd_mid ? 4'b0001 : 4'b1110;

                    end
                end

                default: code4 = 4'b0000;

            endcase

            // Final running disparity
            rd_next = update_rd4(rd_mid, code4);

            // Required output bit mapping
            encoded = {code4, code6};

        end
    end

    // Sequential logic: input capture and registered output
    always @(posedge clk) begin

        if (reset) begin

            rd            <= 1'b0;
            valid_reg     <= 1'b0;
            data_reg      <= 8'b0;
            k_reg         <= 1'b0;

            code_valid    <= 1'b0;
            code_out      <= 10'b0;
            disparity_err <= 1'b0;

        end else begin

            // Stage 1: capture current input at edge T
            valid_reg <= data_valid;

            if (data_valid) begin
                data_reg <= data_in;
                k_reg    <= is_k_char;
            end

            // Stage 2: register encoded result at edge T+1
            code_valid    <= valid_reg;
            disparity_err <= 1'b0;

            if (valid_reg) begin

                code_out      <= encoded;
                disparity_err <= invalid_k;

                // Invalid K characters must not modify RD
                if (!invalid_k)
                    rd <= rd_next;

            end
        end
    end

endmodule
