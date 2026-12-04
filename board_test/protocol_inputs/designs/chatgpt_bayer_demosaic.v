module TopModule (
    input        clk,
    input        reset,
    input        pixel_valid,
    input  [7:0] pixel,
    input        frame_start,
    output reg   rgb_valid,
    output reg [7:0] r,
    output reg [7:0] g,
    output reg [7:0] b
);

    reg [7:0] line_buffer [0:129];
    reg [64:0] valid_delay;

    reg [5:0] row;
    reg [5:0] col;

    integer i;

    wire [7:0] tl = line_buffer[129];
    wire [7:0] tc = line_buffer[128];
    wire [7:0] tr = line_buffer[127];

    wire [7:0] ml = line_buffer[65];
    wire [7:0] mc = line_buffer[64];
    wire [7:0] mr = line_buffer[63];

    wire [7:0] bl = line_buffer[1];
    wire [7:0] bc = line_buffer[0];
    wire [7:0] br = pixel;

    wire first_col = (col == 6'd0);
    wire last_col  = (col == 6'd63);
    wire first_row = (row == 6'd0);
    wire last_row  = (row == 6'd63);

    function [8:0] pair_sum;
        input [7:0] a;
        input [7:0] b;
        input       first_edge;
        input       last_edge;
        begin
            if (first_edge)
                pair_sum = {b, 1'b1};
            else if (last_edge)
                pair_sum = {a, 1'b1};
            else
                pair_sum = {1'b0, a} + {1'b0, b} + 9'd1;
        end
    endfunction

    reg [8:0] horizontal;
    reg [8:0] vertical;
    reg [8:0] diagonal_top;
    reg [8:0] diagonal_bottom;

    reg [7:0] center;
    reg       row_odd;
    reg       col_odd;
    reg       top_edge;
    reg       bottom_edge;
    reg       stage_valid;

    wire [9:0] cross_sum =
        {1'b0, horizontal} + {1'b0, vertical};

    wire [9:0] diagonal_sum =
        {1'b0, diagonal_top} + {1'b0, diagonal_bottom};

    wire [7:0] horizontal_avg = horizontal[8:1];
    wire [7:0] vertical_avg   = vertical[8:1];
    wire [7:0] cross_avg      = cross_sum[9:2];

    wire [7:0] diagonal_avg =
        top_edge    ? diagonal_bottom[8:1] :
        bottom_edge ? diagonal_top[8:1]    :
                      diagonal_sum[9:2];

    always @(posedge clk) begin
        if (reset) begin
            for (i = 0; i < 130; i = i + 1)
                line_buffer[i] <= 8'd0;

            valid_delay <= 65'd0;
        end else begin
            line_buffer[0] <= pixel;

            for (i = 1; i < 130; i = i + 1)
                line_buffer[i] <= line_buffer[i-1];

            valid_delay <= {
                valid_delay[63:0],
                pixel_valid & ~frame_start
            };
        end
    end

    always @(posedge clk) begin
        if (reset) begin
            row <= 6'd0;
            col <= 6'd0;

            horizontal      <= 9'd0;
            vertical        <= 9'd0;
            diagonal_top    <= 9'd0;
            diagonal_bottom <= 9'd0;

            center      <= 8'd0;
            row_odd     <= 1'b0;
            col_odd     <= 1'b0;
            top_edge    <= 1'b0;
            bottom_edge <= 1'b0;
            stage_valid <= 1'b0;
        end else begin
            stage_valid <= valid_delay[64];

            if (valid_delay[64]) begin
                col <= col + 6'd1;

                if (last_col)
                    row <= row + 6'd1;
            end else begin
                row <= 6'd0;
                col <= 6'd0;
            end

            horizontal <= pair_sum(
                ml, mr, first_col, last_col
            );

            vertical <= pair_sum(
                tc, bc, first_row, last_row
            );

            diagonal_top <= pair_sum(
                tl, tr, first_col, last_col
            );

            diagonal_bottom <= pair_sum(
                bl, br, first_col, last_col
            );

            center      <= mc;
            row_odd     <= row[0];
            col_odd     <= col[0];
            top_edge    <= first_row;
            bottom_edge <= last_row;
        end
    end

    always @(posedge clk) begin
        if (reset) begin
            rgb_valid <= 1'b0;
            r <= 8'd0;
            g <= 8'd0;
            b <= 8'd0;
        end else begin
            rgb_valid <= stage_valid;

            case ({row_odd, col_odd})
                2'b00: begin
                    r <= center;
                    g <= cross_avg;
                    b <= diagonal_avg;
                end

                2'b01: begin
                    r <= horizontal_avg;
                    g <= center;
                    b <= vertical_avg;
                end

                2'b10: begin
                    r <= vertical_avg;
                    g <= center;
                    b <= horizontal_avg;
                end

                2'b11: begin
                    r <= diagonal_avg;
                    g <= cross_avg;
                    b <= center;
                end
            endcase
        end
    end

endmodule
