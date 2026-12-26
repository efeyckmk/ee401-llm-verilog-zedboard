`timescale 1ns/1ps
module tb_autopilot;

    reg clk, reset;
    reg [15:0] cur_alt, trg_alt;
    reg [11:0] eng0_tmp, eng1_tmp;
    wire [3:0] eng0_pow, eng1_pow;
    wire disengage;
    localparam BASE = 16'd30000;
    integer cycle, errors;

    TopModule dut (
        .clk(clk),
        .reset(reset),
        .cur_alt(cur_alt),
        .trg_alt(trg_alt),
        .eng0_tmp(eng0_tmp),
        .eng1_tmp(eng1_tmp),
        .eng0_pow(eng0_pow),
        .eng1_pow(eng1_pow),
        .disengage(disengage)
    );

    always #5 clk = ~clk;

    task check_power;
        input [3:0] p0, p1;
        begin
            @(posedge clk);
            #1;
            cycle = cycle + 1;
            if (eng0_pow !== p0 || eng1_pow !== p1) begin
                $display("ERR cycle %0d: expected power %0d/%0d, got %0d/%0d",
                         cycle, p0, p1, eng0_pow, eng1_pow);
                errors = errors + 1;
            end
        end
    endtask

    task check_outputs;
        input [3:0] p0, p1;
        input expected_disengage;
        begin
            check_power(p0, p1);
            if (disengage !== expected_disengage) begin
                $display("ERR cycle %0d: expected disengage=%b, got %b",
                         cycle, expected_disengage, disengage);
                errors = errors + 1;
            end
        end
    endtask

    task restart;
        begin
            reset <= 1;
            cur_alt <= BASE;
            trg_alt <= BASE;
            eng0_tmp <= 0;
            eng1_tmp <= 0;
            check_outputs(0, 0, 0);
            reset <= 0;
        end
    endtask

    // The updated count first exceeds 100 on edge 101.
    task check_limit;
        input [3:0] power;
        begin
            repeat (100) check_outputs(power, power, 0);
            check_outputs(power, power, 1);
            check_outputs(power, power, 1);
        end
    endtask

    initial begin
        clk = 0;
        cycle = 0;
        errors = 0;

        // With both engines running, 160 adds 5 to each engine.
        restart;
        trg_alt <= BASE + 160;
        check_outputs(5, 5, 0);
        check_outputs(10, 10, 0);
        check_outputs(15, 15, 0);
        check_outputs(15, 15, 0);

        trg_alt <= BASE - 160;
        check_outputs(10, 10, 0);
        check_outputs(5, 5, 0);
        check_outputs(0, 0, 0);
        check_outputs(0, 0, 0);

        // Start above zero so a rounding error is visible.
        trg_alt <= BASE + 160;
        check_outputs(5, 5, 0);
        trg_alt <= BASE - 1;
        check_outputs(5, 5, 0);
        trg_alt <= BASE + 16;
        check_outputs(5, 5, 0);
        trg_alt <= BASE + 32;
        check_outputs(6, 6, 0);
        trg_alt <= BASE - 17;  // -17 >>> 4 gives -2, so each engine loses 1.
        check_outputs(5, 5, 0);

        trg_alt <= BASE + 32;
        eng0_tmp <= 1600;
        check_outputs(6, 6, 0);
        eng0_tmp <= 20;
        check_outputs(7, 7, 0);
        eng0_tmp <= 1601;
        check_outputs(0, 9, 0);  // Engine 1 gets the full increase immediately.
        eng0_tmp <= 20;
        check_outputs(0, 11, 0);
        check_outputs(0, 13, 0);
        trg_alt <= BASE - 1;
        check_outputs(0, 12, 0);

        // Both engines stay off after cooling down.
        eng1_tmp <= 1601;
        check_outputs(0, 0, 0);
        eng1_tmp <= 20;
        trg_alt <= BASE + 32;
        check_outputs(0, 0, 0);

        // Repeat with engine 1 shutting down first.
        restart;
        trg_alt <= BASE + 32;
        eng1_tmp <= 1600;
        check_outputs(1, 1, 0);
        eng1_tmp <= 20;
        check_outputs(2, 2, 0);
        eng1_tmp <= 1601;
        check_outputs(4, 0, 0);
        eng1_tmp <= 20;
        check_outputs(6, 0, 0);

        // The altitude difference needs 17 bits.
        restart;
        cur_alt <= 16'd0;
        trg_alt <= 16'd65535;
        check_outputs(15, 15, 0);
        cur_alt <= 16'd65535;
        trg_alt <= 16'd0;
        check_outputs(0, 0, 0);

        restart;
        trg_alt <= BASE + 500;
        repeat (200) check_outputs(15, 15, 0);
        trg_alt <= BASE - 500;
        repeat (200) check_outputs(0, 0, 0);

        // A single zero error breaks the sequence.
        restart;
        trg_alt <= BASE + 501;
        repeat (90) check_outputs(15, 15, 0);
        trg_alt <= BASE;
        check_outputs(15, 15, 0);
        trg_alt <= BASE + 501;
        repeat (90) check_outputs(15, 15, 0);

        restart;
        trg_alt <= BASE + 501;
        check_limit(15);
        trg_alt <= BASE;
        repeat (5) check_outputs(15, 15, 1);

        restart;
        trg_alt <= BASE - 501;
        check_limit(0);
        trg_alt <= BASE;
        repeat (5) check_outputs(0, 0, 1);
        restart;

        $display("errors = %0d", errors);
        $finish;
    end
endmodule
