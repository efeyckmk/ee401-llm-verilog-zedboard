`timescale 1ns/1ps
module tb_bayer_demosaic;

    reg clk, reset, pixel_valid, frame_start;
    reg [7:0] pixel;
    wire rgb_valid;
    wire [7:0] r, g, b;
    integer cycle, errors, sent, received, first_deadline;

    localparam GRAY = 0, COLOR = 1, RAMP = 2;
    integer column, i, extra;
    reg ramp_test;
    reg [7:0] expected;

    TopModule dut (
        .clk(clk), .reset(reset),
        .pixel_valid(pixel_valid), .pixel(pixel),
        .frame_start(frame_start), .rgb_valid(rgb_valid),
        .r(r), .g(g), .b(b)
    );

    always #5 clk = ~clk;

    // Check the output while the next pixels are still arriving.
    task tick;
        begin
            @(posedge clk);
            #1;
            cycle = cycle + 1;

            if (reset) begin
                sent = 0;
                received = 0;
                first_deadline = -1;
            end
            else if (pixel_valid)
                sent = sent + 1;

            if (rgb_valid === 1 && received < sent) begin
                if (ramp_test) begin
                    column = received % 64;
                    expected = column[5:0] * 4;
                    // Only interior columns have equal RGB values.
                    if (column > 0 && column < 63 &&
                        (r !== expected || g !== expected || b !== expected)) begin
                        $display("ERR cycle %0d col %0d: expected all %0d, got %0d/%0d/%0d",
                                 cycle, column, expected, r, g, b);
                        errors = errors + 1;
                    end
                end
                else if (received < 4096) begin
                    if (r !== 100 || g !== 100 || b !== 100) begin
                        $display("ERR cycle %0d: expected 100/100/100, got %0d/%0d/%0d", cycle, r, g, b);
                        errors = errors + 1;
                    end
                end
                else if (r !== 200 || g !== 100 || b !== 50) begin
                    $display("ERR cycle %0d: expected 200/100/50, got %0d/%0d/%0d", cycle, r, g, b);
                    errors = errors + 1;
                end
                received = received + 1;
            end
            else if (rgb_valid !== 0) begin
                $display("ERR cycle %0d: expected rgb_valid=0, got %b", cycle, rgb_valid);
                errors = errors + 1;
            end

            // Frame 2 has already started when frame 1 reaches its deadline.
            if (cycle == first_deadline && received < 4096) begin
                $display("ERR cycle %0d: expected at least 4096 results, got %0d", cycle, received);
                errors = errors + 1;
            end
        end
    endtask

    task restart;
        begin
            reset <= 1;
            pixel_valid <= 0;
            frame_start <= 0;
            tick;
            reset <= 0;
            repeat (3) tick;
        end
    endtask

    task send_frame;
        input integer image;
        input integer rows;
        integer row, col;
        begin
            frame_start <= 1;
            pixel_valid <= 0;
            tick;
            frame_start <= 0;
            pixel_valid <= 1;

            for (row = 0; row < rows; row = row + 1) begin
                for (col = 0; col < 64; col = col + 1) begin
                    if (image == GRAY)
                        pixel <= 100;
                    else if (image == RAMP)
                        pixel <= col[5:0] * 4;
                    else if (row % 2 == 0 && col % 2 == 0)
                        pixel <= 200;  // Red
                    else if (row % 2 == 1 && col % 2 == 1)
                        pixel <= 50;   // Blue
                    else
                        pixel <= 100;  // Green
                    tick;
                end
            end
        end
    endtask

    initial begin
        clk = 0;
        cycle = 0;
        errors = 0;
        pixel = 0;
        ramp_test = 0;
        restart;

        // Interrupt a gray frame halfway through.
        send_frame(GRAY, 32);
        restart;

        // One gray frame followed immediately by one RGGB frame.
        send_frame(GRAY, 64);
        first_deadline = cycle + 200;
        send_frame(COLOR, 64);
        pixel_valid <= 0;
        repeat (200) tick;

        if (received != 8192) begin
            $display("ERR cycle %0d: expected 8192 results, got %0d", cycle, received);
            errors = errors + 1;
        end
        repeat (3) tick;
        // Check horizontal order with a separate frame.
        restart;
        ramp_test = 1;
        send_frame(RAMP, 64);
        pixel_valid <= 0;
        repeat (200) tick;
        if (received != 4096) begin
            $display("ERR cycle %0d: expected 4096 results, got %0d", cycle, received);
            errors = errors + 1;
        end
        repeat (3) tick;

        // Diagnostic only: interrupt a frame and omit the next frame_start.
        restart;
        ramp_test = 0;
        send_frame(GRAY, 32);
        restart;
        extra = 0;
        pixel_valid <= 1;
        pixel <= 100;
        for (i = 1; i <= 4296; i = i + 1) begin
            @(posedge clk);
            #1;
            if (i == 4096) pixel_valid <= 0;
            if (rgb_valid === 1) extra = extra + 1;
        end
        $display("INFO results without frame_start = %0d", extra);
        $display("errors = %0d", errors);
        $finish;
    end
endmodule
