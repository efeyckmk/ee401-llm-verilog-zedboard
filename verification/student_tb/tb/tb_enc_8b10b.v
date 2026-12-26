`timescale 1ns/1ps
module tb_enc_8b10b;

    reg clk, reset, data_valid, is_k_char;
    reg [7:0] data_in;
    wire code_valid, disparity_err;
    wire [9:0] code_out;

    integer cycle, errors;
    reg prev_valid, prev_err;
    reg [9:0] prev_code;

    TopModule dut (
        .clk(clk),
        .reset(reset),
        .data_valid(data_valid),
        .data_in(data_in),
        .is_k_char(is_k_char),
        .code_valid(code_valid),
        .code_out(code_out),
        .disparity_err(disparity_err)
    );

    always #5 clk = ~clk;

    // Send the next input and check the result of the previous one.
    // Arguments: valid, K flag, input byte, expected code, expected error
    task step;
        input valid, k;
        input [7:0] data;
        input [9:0] code;
        input err;
        begin
            data_valid <= valid;
            is_k_char <= k;
            data_in <= data;
            @(posedge clk);
            #1;
            cycle = cycle + 1;

            if (reset) begin
                prev_valid = 0;
                prev_err = 0;
            end

            if (code_valid !== prev_valid || disparity_err !== prev_err) begin
                $display("ERR cycle %0d: expected valid/error=%b/%b, got %b/%b",
                         cycle, prev_valid, prev_err, code_valid, disparity_err);
                errors = errors + 1;
            end
            else if (prev_valid && !prev_err && code_out !== prev_code) begin
                $display("ERR cycle %0d: expected %b, got %b",
                         cycle, prev_code, code_out);
                errors = errors + 1;
            end

            prev_valid = valid && !reset;
            prev_err = err && !reset;
            prev_code = code;
        end
    endtask

    task idle;
        begin
            step(0, 0, 0, 0, 0);
        end
    endtask

    task restart;
        begin
            reset <= 1;
            idle;
            reset <= 0;
        end
    endtask

    initial begin
        clk = 0;
        cycle = 0;
        errors = 0;

        // D.0.0 after reset. The result should appear on the first idle edge.
        restart;
        step(1, 0, 8'h00, 10'b0100_100111, 0);
        idle;
        idle;

        // Four consecutive K.28.5 characters
        step(1, 1, 8'hBC, 10'b1010_001111, 0);
        step(1, 1, 8'hBC, 10'b0101_110000, 0);
        step(1, 1, 8'hBC, 10'b1010_001111, 0);
        step(1, 1, 8'hBC, 10'b0101_110000, 0);

        // D.17.7 uses A7 on the first input and P7 on the second.
        step(1, 0, 8'hF1, 10'b0111_100011, 0);
        step(1, 0, 8'hF1, 10'b0001_100011, 0);

        // Invalid K.0.0 must leave RD unchanged for both starting signs.
        step(1, 1, 8'h00, 0, 1);
        step(1, 0, 8'h00, 10'b0100_100111, 0);
        step(1, 1, 8'hBC, 10'b1010_001111, 0);
        step(1, 1, 8'h00, 0, 1);
        step(1, 0, 8'h00, 10'b1011_011000, 0);
        step(1, 0, 8'hB5, 10'b1010_101010, 0);
        idle;
        idle;

        // Reset from RD+ and check that D.0.0 uses RD- again.
        restart;
        step(1, 0, 8'h00, 10'b0100_100111, 0);
        idle;
        idle;

        $display("errors = %0d", errors);
        $finish;
    end
endmodule
