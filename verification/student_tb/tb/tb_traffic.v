`timescale 1ns/1ps
module tb_traffic;

    reg clk, reset, emergency;
    reg east_sensor, west_sensor, north_sensor, south_sensor;
    wire [2:0] east, west, north, south;
    integer cycle, errors;

    // Each direction uses the order green, yellow, red.
    localparam GREEN  = 3'b100;
    localparam YELLOW = 3'b010;
    localparam RED    = 3'b001;

    TopModule dut (
        .clk(clk),
        .reset(reset),
        .emergency(emergency),
        .east_sensor(east_sensor),
        .west_sensor(west_sensor),
        .north_sensor(north_sensor),
        .south_sensor(south_sensor),
        .east_green(east[2]),   .east_yellow(east[1]),   .east_red(east[0]),
        .west_green(west[2]),   .west_yellow(west[1]),   .west_red(west[0]),
        .north_green(north[2]), .north_yellow(north[1]), .north_red(north[0]),
        .south_green(south[2]), .south_yellow(south[1]), .south_red(south[0])
    );

    always #5 clk = ~clk;

    task check_lights;
        input [2:0] ew, ns;
        begin
            @(posedge clk);
            #1;
            cycle = cycle + 1;

            if (east !== ew || west !== ew || north !== ns || south !== ns) begin
                $display("ERR cycle %0d: expected EW=%b NS=%b, got E=%b W=%b N=%b S=%b",
                         cycle, ew, ns, east, west, north, south);
                errors = errors + 1;
            end
        end
    endtask

    task normal_cycle;
        begin
            repeat (20) check_lights(GREEN, RED);
            repeat (3)  check_lights(YELLOW, RED);
            repeat (20) check_lights(RED, GREEN);
            repeat (3)  check_lights(RED, YELLOW);
        end
    endtask

    initial begin
        clk = 0;
        reset = 1;
        emergency = 0;
        east_sensor = 0;
        west_sensor = 0;
        north_sensor = 0;
        south_sensor = 0;
        cycle = 0;
        errors = 0;

        repeat (2) check_lights(GREEN, RED);
        reset <= 0;
        check_lights(GREEN, RED);

        // Start counting full phases from the end of all-red.
        emergency <= 1;
        check_lights(RED, RED);
        emergency <= 0;
        repeat (4) check_lights(RED, RED);

        // No cars, then cars on both roads.
        normal_cycle;
        east_sensor <= 1;
        west_sensor <= 1;
        north_sensor <= 1;
        south_sensor <= 1;
        normal_cycle;

        // Only east is waiting when NS green would start.
        repeat (20) check_lights(GREEN, RED);
        check_lights(YELLOW, RED);
        west_sensor <= 0;
        north_sensor <= 0;
        south_sensor <= 0;
        repeat (2) check_lights(YELLOW, RED);
        repeat (3) check_lights(RED, YELLOW);

        // A request during green cycle 3 shortens EW green to 8 cycles.
        east_sensor <= 0;
        repeat (3) check_lights(GREEN, RED);
        north_sensor <= 1;
        repeat (5) check_lights(GREEN, RED);
        repeat (3) check_lights(YELLOW, RED);

        // Check the same 8-cycle minimum in the other direction.
        north_sensor <= 0;
        repeat (3) check_lights(RED, GREEN);
        west_sensor <= 1;
        repeat (5) check_lights(RED, GREEN);
        repeat (3) check_lights(RED, YELLOW);

        // A late request makes cycle 12 the last green cycle.
        west_sensor <= 0;
        repeat (12) check_lights(GREEN, RED);
        south_sensor <= 1;
        repeat (3) check_lights(YELLOW, RED);
        repeat (12) check_lights(RED, GREEN);
        south_sensor <= 0;
        east_sensor <= 1;
        repeat (3) check_lights(RED, YELLOW);

        // Interrupt EW green. A second request must not restart the timer.
        east_sensor <= 0;
        repeat (6) check_lights(GREEN, RED);
        emergency <= 1;
        check_lights(RED, RED);
        emergency <= 0;
        check_lights(RED, RED);
        emergency <= 1;
        check_lights(RED, RED);
        emergency <= 0;
        repeat (2) check_lights(RED, RED);
        normal_cycle;

        // Interrupt NS green for two clocks. Only north is waiting at exit.
        repeat (20) check_lights(GREEN, RED);
        repeat (3) check_lights(YELLOW, RED);
        repeat (4) check_lights(RED, GREEN);
        emergency <= 1;
        repeat (2) check_lights(RED, RED);
        emergency <= 0;
        repeat (3) check_lights(RED, RED);
        north_sensor <= 1;
        repeat (3) check_lights(YELLOW, RED);
        check_lights(RED, GREEN);

        // Reset in the middle of NS green.
        north_sensor <= 0;
        reset <= 1;
        check_lights(GREEN, RED);
        reset <= 0;
        check_lights(GREEN, RED);

        $display("errors = %0d", errors);
        $finish;
    end
endmodule
