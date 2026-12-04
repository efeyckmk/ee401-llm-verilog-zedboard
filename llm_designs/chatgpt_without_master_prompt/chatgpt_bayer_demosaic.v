module TopModule (
    input wire clk,
    input wire reset,
    input wire pixel_valid,
    input wire [7:0] pixel,
    input wire frame_start,

    output reg rgb_valid,
    output reg [7:0] r,
    output reg [7:0] g,
    output reg [7:0] b
);

    // Three rotating row buffers, each containing 64 pixels.
    reg [7:0] buffer [0:191];

    // Input state
    reg [5:0] in_row;
    reg [5:0] in_col;
    reg [1:0] wr_bank;
    reg in_active;

    // Output state
    reg [5:0] out_row;
    reg [5:0] out_col;
    reg [1:0] out_bank;
    reg out_active;

    integer i;

    // Circular buffer bank selection
    function [1:0] next_bank;
        input [1:0] bank;
        begin
            next_bank = (bank == 2'd2) ? 2'd0 : bank + 2'd1;
        end
    endfunction

    function [1:0] prev_bank;
        input [1:0] bank;
        begin
            prev_bank = (bank == 2'd0) ? 2'd2 : bank - 2'd1;
        end
    endfunction

    // Two-pixel average with round-half-up
    function [7:0] avg2;
        input [7:0] a, b;
        reg [8:0] sum;
        begin
            sum = {1'b0, a} + {1'b0, b} + 9'd1;
            avg2 = sum >> 1;
        end
    endfunction

    // Four-pixel average with round-half-up
    function [7:0] avg4;
        input [7:0] a, b, c, d;
        reg [9:0] sum;
        begin
            sum = {2'b00, a} + {2'b00, b}
                + {2'b00, c} + {2'b00, d} + 10'd2;

            avg4 = sum >> 2;
        end
    endfunction

    // Mirrored horizontal coordinates
    wire [5:0] left_col;
    wire [5:0] right_col;

    assign left_col = (out_col == 6'd0)
                    ? 6'd1 : out_col - 6'd1;

    assign right_col = (out_col == 6'd63)
                     ? 6'd62 : out_col + 6'd1;

    // Mirrored vertical coordinates
    wire [1:0] top_bank;
    wire [1:0] bottom_bank;

    assign top_bank = (out_row == 6'd0)
                    ? next_bank(out_bank)
                    : prev_bank(out_bank);

    assign bottom_bank = (out_row == 6'd63)
                       ? prev_bank(out_bank)
                       : next_bank(out_bank);

    // 3x3 interpolation window
    wire [7:0] tl, tc, tr;
    wire [7:0] ml, mc, mr;
    wire [7:0] bl, bc, br;

    assign tl = buffer[{top_bank, left_col}];
    assign tc = buffer[{top_bank, out_col}];
    assign tr = buffer[{top_bank, right_col}];

    assign ml = buffer[{out_bank, left_col}];
    assign mc = buffer[{out_bank, out_col}];
    assign mr = buffer[{out_bank, right_col}];

    assign bl = buffer[{bottom_bank, left_col}];
    assign bc = buffer[{bottom_bank, out_col}];
    assign br = buffer[{bottom_bank, right_col}];

    always @(posedge clk) begin
        if (reset) begin
            rgb_valid <= 1'b0;

            r <= 8'd0;
            g <= 8'd0;
            b <= 8'd0;

            in_row <= 6'd0;
            in_col <= 6'd0;
            wr_bank <= 2'd0;
            in_active <= 1'b0;

            out_row <= 6'd0;
            out_col <= 6'd0;
            out_bank <= 2'd0;
            out_active <= 1'b0;

            for (i = 0; i < 192; i = i + 1)
                buffer[i] <= 8'd0;

        end else begin

            rgb_valid <= 1'b0;

            // ---------------------------------
            // Input pixel processing
            // ---------------------------------

            if (frame_start) begin
                in_row <= 6'd0;
                in_col <= 6'd0;
                in_active <= 1'b1;

                // Preserve wr_bank and pending output state
                // so the previous frame can finish.

            end else if (pixel_valid && in_active) begin

                buffer[{wr_bank, in_col}] <= pixel;

                // First complete mirrored window is available
                // after receiving row 1, column 1.
                if (in_row == 6'd1 && in_col == 6'd1) begin
                    out_active <= 1'b1;
                    out_row <= 6'd0;
                    out_col <= 6'd0;
                    out_bank <= prev_bank(wr_bank);
                end

                // Advance input coordinates
                if (in_col == 6'd63) begin
                    in_col <= 6'd0;
                    wr_bank <= next_bank(wr_bank);

                    if (in_row == 6'd63) begin
                        in_active <= 1'b0;
                    end else begin
                        in_row <= in_row + 6'd1;
                    end

                end else begin
                    in_col <= in_col + 6'd1;
                end
            end

            // ---------------------------------
            // RGB output processing
            // ---------------------------------

            if (out_active) begin

                rgb_valid <= 1'b1;

                case ({out_row[0], out_col[0]})

                    // R: even row, even column
                    2'b00: begin
                        r <= mc;
                        g <= avg4(ml, mr, tc, bc);
                        b <= avg4(tl, tr, bl, br);
                    end

                    // G: even row, odd column
                    2'b01: begin
                        r <= avg2(ml, mr);
                        g <= mc;
                        b <= avg2(tc, bc);
                    end

                    // G: odd row, even column
                    2'b10: begin
                        r <= avg2(tc, bc);
                        g <= mc;
                        b <= avg2(ml, mr);
                    end

                    // B: odd row, odd column
                    2'b11: begin
                        r <= avg4(tl, tr, bl, br);
                        g <= avg4(ml, mr, tc, bc);
                        b <= mc;
                    end

                endcase

                // Advance output coordinates
                if (out_col == 6'd63) begin
                    out_col <= 6'd0;

                    if (out_row == 6'd63) begin
                        out_active <= 1'b0;
                    end else begin
                        out_row <= out_row + 6'd1;
                        out_bank <= next_bank(out_bank);
                    end

                end else begin
                    out_col <= out_col + 6'd1;
                end
            end
        end
    end

endmodule
