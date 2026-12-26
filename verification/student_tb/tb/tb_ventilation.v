`timescale 1ns/1ps
module tb_ventilation;

    reg clk, reset;
    reg [7:0] temperature, humidity;
    wire [1:0] fan_speed;
    wire heater, vent;
    integer cycle, errors;

    // Output order: fan_speed, heater, vent
    localparam NOMINAL = 4'b01_0_0;
    localparam HEAT    = 4'b00_1_0;
    localparam HUMID   = 4'b10_0_1;
    localparam HOT     = 4'b10_0_1;

    TopModule dut (
        .clk(clk),
        .reset(reset),
        .temperature(temperature),
        .humidity(humidity),
        .fan_speed(fan_speed),
        .heater(heater),
        .vent(vent)
    );

    always #5 clk = ~clk;

    task set_inputs;
        input [7:0] temp, hum;
        begin
            temperature <= temp;
            humidity <= hum;
        end
    endtask

    task check_outputs;
        input [3:0] expected;
        begin
            @(posedge clk);
            #1;
            cycle = cycle + 1;

            if ({fan_speed, heater, vent} !== expected) begin
                $display("ERR cycle %0d: temperature=%0d humidity=%0d",
                         cycle, temperature, humidity);
                $display("ERR fan/heater/vent: expected %b/%b/%b, got %b/%b/%b",
                         expected[3:2], expected[1], expected[0],
                         fan_speed, heater, vent);
                errors = errors + 1;
            end
        end
    endtask

    task check_change;
        input [3:0] old_output, new_output;
        begin
            repeat (2) check_outputs(old_output);
            check_outputs(new_output);
        end
    endtask

    initial begin
        clk = 0;
        reset = 1;
        temperature = 22;
        humidity = 50;
        cycle = 0;
        errors = 0;

        repeat (2) check_outputs(NOMINAL);
        reset <= 0;
        check_outputs(NOMINAL);

        // Humidity stays high for just one or two cycles.
        set_inputs(22, 80);
        check_outputs(NOMINAL);
        set_inputs(22, 50);
        check_outputs(NOMINAL);

        set_inputs(22, 80);
        repeat (2) check_outputs(NOMINAL);
        set_inputs(22, 50);
        check_outputs(NOMINAL);

        // This time the fan should speed up on the third edge.
        set_inputs(22, 80);
        repeat (2) check_outputs(NOMINAL);
        check_outputs(HUMID);
        check_outputs(HUMID);
        set_inputs(22, 50);
        check_change(HUMID, NOMINAL);

        // High humidity has priority even at 10 degrees.
        set_inputs(10, 80);
        check_change(NOMINAL, HUMID);
        set_inputs(10, 50);
        check_change(HUMID, HEAT);
        set_inputs(22, 50);
        check_change(HEAT, NOMINAL);

        // Humidity limits
        set_inputs(22, 70);
        repeat (3) check_outputs(NOMINAL);
        set_inputs(22, 71);
        check_change(NOMINAL, HUMID);
        set_inputs(22, 70);
        check_change(HUMID, NOMINAL);

        set_inputs(22, 30);
        repeat (3) check_outputs(NOMINAL);
        set_inputs(22, 29);
        check_change(NOMINAL, HEAT);
        set_inputs(22, 30);
        check_change(HEAT, NOMINAL);

        // Temperature limits
        set_inputs(15, 50);
        repeat (3) check_outputs(NOMINAL);
        set_inputs(14, 50);
        check_change(NOMINAL, HEAT);
        set_inputs(15, 50);
        check_change(HEAT, NOMINAL);

        set_inputs(28, 50);
        repeat (3) check_outputs(NOMINAL);
        set_inputs(29, 50);
        check_change(NOMINAL, HOT);
        set_inputs(28, 50);
        check_change(HOT, NOMINAL);

        // Two HUMID samples should not count towards HOT.
        set_inputs(22, 80);
        repeat (2) check_outputs(NOMINAL);
        set_inputs(32, 50);
        check_change(NOMINAL, HOT);
        set_inputs(22, 50);
        check_change(HOT, NOMINAL);

        // One normal reading breaks the run of cold readings.
        set_inputs(10, 50);
        repeat (2) check_outputs(NOMINAL);
        set_inputs(22, 50);
        check_outputs(NOMINAL);
        set_inputs(10, 50);
        check_change(NOMINAL, HEAT);

        // Reset just before the third HUMID sample.
        set_inputs(22, 80);
        repeat (2) check_outputs(HEAT);
        reset <= 1;
        check_outputs(NOMINAL);
        reset <= 0;
        check_change(NOMINAL, HUMID);

        // All three readings request HEAT for different input values.
        set_inputs(35, 20);
        check_outputs(HUMID);
        set_inputs(10, 50);
        check_outputs(HUMID);
        set_inputs(20, 25);
        check_outputs(HEAT);

        $display("errors = %0d", errors);
        $finish;
    end
endmodule
