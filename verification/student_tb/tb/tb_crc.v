`timescale 1ns/1ps
module tb_crc;

    reg clk, reset;
    reg byte_valid, last_byte;
    reg [7:0] byte_in;
    wire crc_valid;
    wire [7:0] crc_out;

    integer i, msg, length, cycle, errors;
    integer random_num;
    reg [7:0] expected_crc;

    TopModule dut (
        .clk(clk),
        .reset(reset),
        .byte_valid(byte_valid),
        .byte_in(byte_in),
        .last_byte(last_byte),
        .crc_valid(crc_valid),
        .crc_out(crc_out)
    );

    always #5 clk = ~clk;

    // Calculate the expected CRC one byte at a time.
    function [7:0] crc8;
        input [7:0] crc, data;
        integer k;
        reg [7:0] temp;
        begin
            temp = crc ^ data;
            for (k = 0; k < 8; k = k + 1) begin
                if (temp[0] == 1)
                    temp = (temp >> 1) ^ 8'h8C;
                else
                    temp = temp >> 1;
            end
            crc8 = temp;
        end
    endfunction

    task check_crc;
        input expected_valid;
        input [7:0] expected;
        begin
            @(posedge clk);
            #1;
            cycle = cycle + 1;

            if (crc_valid !== expected_valid) begin
                $display("ERR cycle %0d: expected crc_valid=%b, got %b",
                         cycle, expected_valid, crc_valid);
                errors = errors + 1;
            end
            else if (expected_valid && crc_out !== expected) begin
                $display("ERR cycle %0d: expected CRC=%h, got %h",
                         cycle, expected, crc_out);
                errors = errors + 1;
            end
        end
    endtask

    task send_byte;
        input [7:0] data;
        input last;
        begin
            byte_in <= data;
            byte_valid <= 1;
            last_byte <= last;
            // Even on the last byte, the result is not ready yet.
            check_crc(0, 0);
        end
    endtask

    task read_result;
        input [7:0] expected;
        begin
            byte_valid <= 0;
            last_byte <= 0;
            check_crc(1, expected);
        end
    endtask

    initial begin
        clk = 0;
        reset = 1;
        byte_valid = 0;
        last_byte = 0;
        byte_in = 0;
        cycle = 0;
        errors = 0;

        repeat (2) check_crc(0, 0);
        reset <= 0;

        // Send "123456789" twice without a reset.
        repeat (2) begin
            for (i = 1; i <= 9; i = i + 1)
                send_byte(8'h30 + i[7:0], i == 9);

            read_result(8'hA1);
            repeat (10) check_crc(1, 8'hA1);
        end

        // Same message with 1, 2 or 3 idle cycles between bytes.
        for (i = 1; i <= 8; i = i + 1) begin
            send_byte(8'h30 + i[7:0], 0);
            byte_valid <= 0;
            byte_in <= 8'hFF;
            last_byte <= 1;  // Ignored because byte_valid is low.
            repeat (1 + (i % 3)) check_crc(0, 0);
        end
        send_byte(8'h39, 1);
        read_result(8'hA1);

        // Clear a valid result, then interrupt a message with reset.
        reset <= 1;
        check_crc(0, 0);
        reset <= 0;

        send_byte(8'h31, 0);
        send_byte(8'h32, 0);
        byte_valid <= 0;
        reset <= 1;
        check_crc(0, 0);
        reset <= 0;

        for (i = 1; i <= 9; i = i + 1)
            send_byte(8'h30 + i[7:0], i == 9);
        read_result(8'hA1);

        // One byte, value zero.
        send_byte(8'h00, 1);
        read_result(8'h00);

        // 200 random messages, 1 to 32 bytes each.
        for (msg = 0; msg < 200; msg = msg + 1) begin
            expected_crc = 0;
            random_num = $random;
            length = 1 + (random_num & 31);

            for (i = 1; i <= length; i = i + 1) begin
                random_num = $random;
                expected_crc = crc8(expected_crc, random_num[7:0]);
                send_byte(random_num[7:0], i == length);
            end
            read_result(expected_crc);
        end

        $display("errors = %0d", errors);
        $finish;
    end
endmodule
