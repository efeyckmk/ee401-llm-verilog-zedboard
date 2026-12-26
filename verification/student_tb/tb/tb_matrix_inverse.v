`timescale 1ns/1ps
module tb_matrix_inverse;

    reg clk, reset, in_valid;
    reg signed [15:0] in_data;
    wire out_valid;
    wire signed [15:0] out_data;
    integer cycle, errors, n;

    TopModule dut (
        .clk(clk),
        .reset(reset),
        .in_valid(in_valid),
        .in_data(in_data),
        .out_valid(out_valid),
        .out_data(out_data)
    );

    always #5 clk = ~clk;

    task tick;
        begin
            @(posedge clk);
            #1;
            cycle = cycle + 1;
        end
    endtask

    task check_idle;
        begin
            if (out_valid !== 0) begin
                $display("ERR cycle %0d: expected out_valid=0, got %b", cycle, out_valid);
                errors = errors + 1;
            end
        end
    endtask

    task restart;
        begin
            reset <= 1;
            in_valid <= 0;
            tick;
            check_idle;
            reset <= 0;
            tick;
            check_idle;
        end
    endtask

    task send_value;
        input signed [15:0] value;
        begin
            in_valid <= 1;
            in_data <= value;
            tick;
            check_idle;
        end
    endtask

    task wait_for_output;
        integer count;
        begin
            in_valid <= 0;
            tick;
            for (count = 1; count < 1000000 && out_valid !== 1; count = count + 1) begin
                check_idle;
                tick;
            end

            if (out_valid !== 1) begin
                $display("ERR cycle %0d: expected out_valid=1 by now, got %b", cycle, out_valid);
                errors = errors + 1;
                $display("errors = %0d", errors);
                $finish;
            end
        end
    endtask

    // Check the current output, then move to the next element.
    task check_value;
        input signed [15:0] expected;
        begin
            if (out_valid !== 1 || out_data !== expected) begin
                $display("ERR cycle %0d: expected valid/data=1/%0d, got %b/%0d",
                         cycle, expected, out_valid, out_data);
                errors = errors + 1;
            end
            tick;
        end
    endtask

    task test_diagonal;
        input integer size;
        input signed [15:0] value, inverse;
        integer row, col;
        begin
            for (row = 0; row < size; row = row + 1)
                for (col = 0; col < size; col = col + 1)
                    if (row == col)
                        send_value(value);
                    else
                        send_value(0);

            wait_for_output;

            for (row = 0; row < size; row = row + 1)
                for (col = 0; col < size; col = col + 1)
                    if (row == col)
                        check_value(inverse);
                    else
                        check_value(0);
            check_idle;
        end
    endtask

    initial begin
        clk = 0;
        in_data = 0;
        cycle = 0;
        errors = 0;
        restart;

        // Q8.8: 256 represents 1.0.
        test_diagonal(1, 768, 85);
        test_diagonal(1, -768, -85);
        test_diagonal(1, 1024, 64);
        test_diagonal(1, -512, -128);

        // [1 2] and [3 4] in row order
        send_value(256);
        send_value(512);
        send_value(768);
        send_value(1024);
        wait_for_output;
        check_value(-512);
        check_value(256);
        check_value(384);
        check_value(-128);
        check_idle;

        // Upper triangular matrix with rows [3, 1] and [0, 2].
        send_value(768);
        send_value(256);
        send_value(0);
        send_value(512);
        wait_for_output;
        check_value(85);
        check_value(-42);  // -1/6
        check_value(0);
        check_value(128);
        check_idle;

        for (n = 1; n <= 10; n = n + 1) begin
            test_diagonal(n, 256, 256);
            test_diagonal(n, 512, 128);
        end

        // Reset halfway through entering a 2x2 matrix.
        send_value(256);
        send_value(512);
        restart;
        test_diagonal(2, 256, 256);

        // End the input, allow one processing cycle, then reset.
        send_value(256);
        send_value(512);
        send_value(768);
        send_value(1024);
        in_valid <= 0;
        tick;
        if (out_valid === 1)
            check_value(-512);
        else check_idle;
        restart;
        test_diagonal(2, 256, 256);

        // Reset during the output stream.
        send_value(256);
        send_value(512);
        send_value(768);
        send_value(1024);
        wait_for_output;
        check_value(-512);
        check_value(256);
        restart;
        test_diagonal(2, 256, 256);

        $display("errors = %0d", errors);
        $finish;
    end
endmodule
