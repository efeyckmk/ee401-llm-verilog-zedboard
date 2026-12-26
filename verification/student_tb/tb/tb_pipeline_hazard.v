`timescale 1ns/1ps
module tb_pipeline_hazard;

    reg clk, reset;
    reg [4:0] id_ex_rs, id_ex_rt;
    reg [4:0] ex_mem_rd, mem_wb_rd;
    reg ex_mem_regwrite, mem_wb_regwrite, ex_mem_memread;
    wire [1:0] forward_a, forward_b;
    wire stall;

    integer cycle, errors;
    reg [31:0] random_num;
    reg expected_stall;

    localparam NO_FWD = 2'b00;
    localparam FROM_EX = 2'b01;
    localparam FROM_WB = 2'b10;

    TopModule dut (
        .clk(clk),
        .reset(reset),
        .id_ex_rs(id_ex_rs),
        .id_ex_rt(id_ex_rt),
        .ex_mem_rd(ex_mem_rd),
        .mem_wb_rd(mem_wb_rd),
        .ex_mem_regwrite(ex_mem_regwrite),
        .mem_wb_regwrite(mem_wb_regwrite),
        .ex_mem_memread(ex_mem_memread),
        .forward_a(forward_a),
        .forward_b(forward_b),
        .stall(stall)
    );

    always #5 clk = ~clk;

    task set_registers;
        input [4:0] rs, rt, ex_rd, wb_rd;
        begin
            id_ex_rs <= rs;
            id_ex_rt <= rt;
            ex_mem_rd <= ex_rd;
            mem_wb_rd <= wb_rd;
        end
    endtask

    task check_outputs;
        input [1:0] expected_a, expected_b;
        input expected_s;
        begin
            @(posedge clk);
            #1;
            cycle = cycle + 1;
            if (forward_a !== expected_a || forward_b !== expected_b ||
                stall !== expected_s) begin
                $display("ERR cycle %0d: expected A/B/stall=%b/%b/%b, got %b/%b/%b",
                         cycle, expected_a, expected_b, expected_s,
                         forward_a, forward_b, stall);
                errors = errors + 1;
            end
        end
    endtask

    // Used for both source registers in the random tests.
    function [1:0] fwd;
        input [4:0] source;
        begin
            if (source == 0)
                fwd = NO_FWD;
            else if (ex_mem_regwrite && ex_mem_rd == source)
                fwd = FROM_EX;
            else if (mem_wb_regwrite && mem_wb_rd == source)
                fwd = FROM_WB;
            else
                fwd = NO_FWD;
        end
    endfunction

    initial begin
        clk = 0;
        reset = 1;
        cycle = 0;
        errors = 0;
        ex_mem_regwrite = 1;
        mem_wb_regwrite = 1;
        ex_mem_memread = 1;

        // Register order: rs, rt, EX/MEM destination, MEM/WB destination
        set_registers(5, 8, 5, 8);
        repeat (2) check_outputs(NO_FWD, NO_FWD, 0);
        reset <= 0;
        check_outputs(FROM_EX, FROM_WB, 1);

        // Register zero cannot cause forwarding or a stall.
        set_registers(0, 0, 0, 0);
        check_outputs(NO_FWD, NO_FWD, 0);

        ex_mem_memread <= 0;
        set_registers(0, 8, 8, 0);
        check_outputs(NO_FWD, FROM_EX, 0);

        // Both stages write register 5. EX/MEM has priority.
        set_registers(5, 5, 5, 5);
        check_outputs(FROM_EX, FROM_EX, 0);

        ex_mem_regwrite <= 0;
        check_outputs(FROM_WB, FROM_WB, 0);

        mem_wb_regwrite <= 0;
        check_outputs(NO_FWD, NO_FWD, 0);

        // A load can cause a stall even with both write signals low.
        set_registers(5, 8, 5, 8);
        ex_mem_memread <= 1;
        check_outputs(NO_FWD, NO_FWD, 1);

        // Swap the two destinations and check each operand.
        ex_mem_memread <= 0;
        ex_mem_regwrite <= 1;
        mem_wb_regwrite <= 1;
        check_outputs(FROM_EX, FROM_WB, 0);
        set_registers(5, 8, 8, 5);
        check_outputs(FROM_WB, FROM_EX, 0);

        // First rt matches the load, then neither source matches.
        ex_mem_memread <= 1;
        check_outputs(FROM_WB, FROM_EX, 1);
        set_registers(5, 8, 9, 5);
        check_outputs(FROM_WB, NO_FWD, 0);

        set_registers(31, 31, 31, 31);
        check_outputs(FROM_EX, FROM_EX, 1);
        reset <= 1;
        check_outputs(NO_FWD, NO_FWD, 0);
        reset <= 0;

        repeat (10000) begin
            random_num = $random;
            set_registers(random_num[4:0], random_num[9:5],
                          random_num[14:10], random_num[19:15]);
            ex_mem_regwrite <= random_num[20];
            mem_wb_regwrite <= random_num[21];
            ex_mem_memread <= random_num[22];

            // Wait for the new inputs before calculating the expected outputs.
            @(negedge clk);
            expected_stall = ex_mem_memread && ex_mem_rd != 0 &&
                             (ex_mem_rd == id_ex_rs || ex_mem_rd == id_ex_rt);
            check_outputs(fwd(id_ex_rs), fwd(id_ex_rt), expected_stall);
        end

        $display("errors = %0d", errors);
        $finish;
    end
endmodule
