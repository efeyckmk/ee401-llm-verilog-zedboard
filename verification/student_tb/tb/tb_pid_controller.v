`timescale 1ns/1ps
module tb_pid_controller;

    reg clk, reset;
    reg signed [15:0] setpoint, measured;
    wire signed [15:0] control;

    integer cycle, errors;
    integer target, actual, e, prev_e, integ;
    integer p_term, i_term, d_term, expected;
    integer i, seed;

    TopModule dut (
        .clk(clk),
        .reset(reset),
        .setpoint(setpoint),
        .measured(measured),
        .control(control)
    );

    always #5 clk = ~clk;

    task check_control;
        input integer sp, value, answer;
        begin
            setpoint <= sp[15:0];
            measured <= value[15:0];
            @(posedge clk);
            #1;
            cycle = cycle + 1;

            if (control !== answer[15:0]) begin
                $display("ERR cycle %0d: setpoint=%0d measured=%0d expected=%0d got=%0d",
                         cycle, sp, value, answer, control);
                errors = errors + 1;
            end
        end
    endtask

    task restart;
        begin
            reset <= 1;
            check_control(256, 0, 0);
            reset <= 0;
            integ = 0;
            prev_e = 0;
        end
    endtask

    initial begin
        clk = 0;
        cycle = 0;
        errors = 0;
        seed = 401;

        // Each line gives the setpoint, measured value and expected control.
        restart;
        check_control(256, 0, 1296);
        check_control(256, 0, 1056);
        check_control(256, 0, 1072);
        check_control(256, 0, 1088);

        // With e = -1, the integral term rounds down to -1.
        restart;
        check_control(0, 1, -6);
        check_control(0, 1, -5);

        // Upper limits. The first zero still gives a large negative D term.
        restart;
        repeat (10) check_control(16000, 0, 2047);
        check_control(0, 0, -2048);
        check_control(0, 0, 511);
        check_control(0, 15, 436);  // 8191 - 15 = 8176
        check_control(0, 0, 526);

        // Lower limits
        restart;
        repeat (10) check_control(0, 16000, -2048);
        check_control(0, 0, 2047);
        check_control(0, 0, -512);
        check_control(15, 0, -437);
        check_control(0, 0, -527);

        // Signed inputs near both ends of the 16-bit range
        restart;
        check_control(32767, 32766, 5);
        check_control(-32768, -32767, -6);
        check_control(-128, 128, -1295);
        check_control(128, -128, 1536);

        restart;
        for (i = 0; i < 5000; i = i + 1) begin
            // Use small errors often so the output doesn't always hit a limit.
            actual = $random(seed) % 16001;
            if (i % 4 == 0)
                target = actual + ($random(seed) % 16001);
            else
                target = actual + ($random(seed) % 257);

            e = target - actual;
            integ = integ + e;
            if (integ > 8191)
                integ = 8191;
            if (integ < -8192)
                integ = -8192;

            p_term = (1024 * e) >>> 8;
            i_term = (16 * integ) >>> 8;
            d_term = (256 * (e - prev_e)) >>> 8;

            expected = p_term + i_term + d_term;
            if (expected > 2047)
                expected = 2047;
            if (expected < -2048)
                expected = -2048;

            check_control(target, actual, expected);
            prev_e = e;
        end

        $display("errors = %0d", errors);
        $finish;
    end
endmodule
