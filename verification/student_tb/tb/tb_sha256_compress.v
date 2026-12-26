`timescale 1ns/1ps
module tb_sha256_compress;

    reg clk, reset, start, input_valid;
    reg [5:0] round_idx;
    reg [5:0] current_round;
    reg [31:0] w_value;
    wire busy, done;
    wire [31:0] hash0, hash1, hash2, hash3, hash4, hash5, hash6, hash7;
    wire [255:0] state_out;
    reg [31:0] a, b, c, d, e, f, g, h;
    wire [255:0] expected;
    assign expected = {a, b, c, d, e, f, g, h};
    reg [255:0] digest;
    integer cycle, errors;

    localparam IV = 256'h6a09e667_bb67ae85_3c6ef372_a54ff53a_510e527f_9b05688c_1f83d9ab_5be0cd19;
    localparam ABC = 256'hba7816bf_8f01cfea_414140de_5dae2223_b00361a3_96177a9c_b410ff61_f20015ad;

    TopModule dut (
        .clk(clk), .reset(reset),
        .start(start), .input_valid(input_valid),
        .round_idx(round_idx), .w_value(w_value),
        .busy(busy), .done(done),
        .hash0(hash0), .hash1(hash1),
        .hash2(hash2), .hash3(hash3),
        .hash4(hash4), .hash5(hash5),
        .hash6(hash6), .hash7(hash7)
    );

    assign state_out = {hash0, hash1, hash2, hash3, hash4, hash5, hash6, hash7};
    always #5 clk = ~clk;

    task check_outputs;
        input expected_busy, expected_done;
        begin
            @(posedge clk);
            #1;
            cycle = cycle + 1;

            if (busy !== expected_busy || done !== expected_done) begin
                $display("ERR cycle %0d round %0d: expected busy/done=%b/%b, got %b/%b",
                         cycle, current_round, expected_busy, expected_done, busy, done);
                errors = errors + 1;
            end
            if (state_out !== expected) begin
                $display("ERR cycle %0d round %0d: expected %h, got %h", cycle, current_round, expected, state_out);
                errors = errors + 1;
            end
        end
    endtask

    task run_round;
        input [5:0] number;
        input [31:0] word_in, new_a, new_e;
        begin
            current_round = number;
            round_idx <= number;
            w_value <= word_in;
            start <= 1;
            input_valid <= 1;
            check_outputs(1, 0);  // N

            start <= 0;
            input_valid <= 0;
            check_outputs(1, 0);  // N+1

            // Try to start a different round while round 0 is busy.
            if (number == 0) begin
                start <= 1;
                input_valid <= 1;
                round_idx <= 63;
                w_value <= 32'hffffffff;
            end
            check_outputs(1, 0);  // N+2

            start <= 0;
            input_valid <= 0;
            // Copy from the end so we keep the old values until we use them.
            h = g;
            g = f;
            f = e;
            e = new_e;
            d = c;
            c = b;
            b = a;
            a = new_a;
            check_outputs(0, 1);  // N+3
            check_outputs(0, 0);  // done must go low again
        end
    endtask

    initial begin
        clk = 0;
        cycle = 0;
        errors = 0;
        reset = 1;
        start = 0;
        input_valid = 0;
        round_idx = 0;
        current_round = 0;
        w_value = 0;
        {a, b, c, d, e, f, g, h} = IV;
        repeat (2) check_outputs(0, 0);
        reset <= 0;

        // Neither input should start a round on its own.
        start <= 1;
        check_outputs(0, 0);
        start <= 0;
        input_valid <= 1;
        check_outputs(0, 0);
        input_valid <= 0;
        check_outputs(0, 0);

        // SHA-256 of "abc": round number, W, expected a, expected e
        run_round( 0, 32'h61626380, 32'h5d6aebcd, 32'hfa2a4622);
        run_round( 1, 32'h00000000, 32'h5a6ad9ad, 32'h78ce7989);
        run_round( 2, 32'h00000000, 32'hc8c347a7, 32'hf92939eb);
        run_round( 3, 32'h00000000, 32'hd550f666, 32'h24e00850);
        run_round( 4, 32'h00000000, 32'h04409a6a, 32'h43ada245);
        run_round( 5, 32'h00000000, 32'h2b4209f5, 32'h714260ad);
        run_round( 6, 32'h00000000, 32'he5030380, 32'h9b27a401);
        run_round( 7, 32'h00000000, 32'h85a07b5f, 32'h0c657a79);
        run_round( 8, 32'h00000000, 32'h8e04ecb9, 32'h32ca2d8c);
        run_round( 9, 32'h00000000, 32'h8c87346b, 32'h1cc92596);
        run_round(10, 32'h00000000, 32'h4798a3f4, 32'h436b23e8);
        run_round(11, 32'h00000000, 32'hf71fc5a9, 32'h816fd6e9);
        run_round(12, 32'h00000000, 32'h87912990, 32'h1e578218);
        run_round(13, 32'h00000000, 32'hd932eb16, 32'h745a48de);
        run_round(14, 32'h00000000, 32'hc0645fde, 32'h0b92f20c);
        run_round(15, 32'h00000018, 32'hb0fa238e, 32'h07590dcd);
        run_round(16, 32'h61626380, 32'h21da9a9b, 32'h8034229c);
        run_round(17, 32'h000f0000, 32'hc2fbd9d1, 32'h846ee454);
        run_round(18, 32'h7da86405, 32'hfe777bbf, 32'hcc899961);
        run_round(19, 32'h600003c6, 32'he1f20c33, 32'hb0638179);
        run_round(20, 32'h3e9d7b78, 32'h9dc68b63, 32'h8ada8930);
        run_round(21, 32'h0183fc00, 32'hc2606d6d, 32'he1257970);
        run_round(22, 32'h12dcbfdb, 32'ha7a3623f, 32'h49f5114a);
        run_round(23, 32'he2e2c38e, 32'hc5d53d8d, 32'haa47c347);
        run_round(24, 32'hc8215c1a, 32'h1c2c2838, 32'h2823ef91);
        run_round(25, 32'hb73679a2, 32'hcde8037d, 32'h14383d8e);
        run_round(26, 32'he5bc3909, 32'hb62ec4bc, 32'hc74c6516);
        run_round(27, 32'h32663c5b, 32'h77d37528, 32'hedffbff8);
        run_round(28, 32'h9d209d67, 32'h363482c9, 32'h6112a3b7);
        run_round(29, 32'hec8726cb, 32'ha0060b30, 32'hade79437);
        run_round(30, 32'h702138a4, 32'hea992a22, 32'h0109ab3a);
        run_round(31, 32'hd3b7973b, 32'h73b33bf5, 32'hba591112);
        run_round(32, 32'h93f5997f, 32'h98e12507, 32'h9cd9f5f6);
        run_round(33, 32'h3b68ba73, 32'hfe604df5, 32'h59249dd3);
        run_round(34, 32'haff4ffc1, 32'ha9a7738c, 32'h085f3833);
        run_round(35, 32'hf10a5c62, 32'h65a0cfe4, 32'hf4b002d6);
        run_round(36, 32'h0a8b3996, 32'h41a65cb1, 32'h0772a26b);
        run_round(37, 32'h72af830a, 32'h34df1604, 32'ha507a53d);
        run_round(38, 32'h9409e33e, 32'h6dc57a8a, 32'hf0781bc8);
        run_round(39, 32'h24641522, 32'h79ea687a, 32'h1efbc0a0);
        run_round(40, 32'h9f47bf94, 32'hd6670766, 32'h26352d63);
        run_round(41, 32'hf0a64f5a, 32'hdf46652f, 32'h838b2711);
        run_round(42, 32'h3e246a79, 32'h17aa0dfe, 32'hdecd4715);
        run_round(43, 32'h27333ba3, 32'h9d4baf93, 32'hfda24c2e);
        run_round(44, 32'h0c4763f2, 32'h26628815, 32'ha80f11f0);
        run_round(45, 32'h840abf27, 32'h72ab4b91, 32'hb7755da1);
        run_round(46, 32'h7a290d5d, 32'ha14c14b0, 32'hd57b94a9);
        run_round(47, 32'h065c43da, 32'h4172328d, 32'hfecf0bc6);
        run_round(48, 32'hfb3e89cb, 32'h05757ceb, 32'hbd714038);
        run_round(49, 32'hcc7617db, 32'hf11bfaa8, 32'h6e5c390c);
        run_round(50, 32'hb9e66c34, 32'h7a0508a1, 32'h52f1ccf7);
        run_round(51, 32'ha9993667, 32'h886e7a22, 32'h49231c1e);
        run_round(52, 32'h84badedd, 32'h101fd28f, 32'h529e7d00);
        run_round(53, 32'hc21462bc, 32'hf5702fdb, 32'h9f4787c3);
        run_round(54, 32'h1487472c, 32'h3ec45cdb, 32'he50e1b4f);
        run_round(55, 32'hb20f7a99, 32'h38cc9913, 32'h54cb266b);
        run_round(56, 32'hef57b9cd, 32'hfcd1887b, 32'h9b5e906c);
        run_round(57, 32'hebe6b238, 32'hc062d46f, 32'h7e44008e);
        run_round(58, 32'h9fe3095e, 32'hffb70472, 32'h6d83bfc6);
        run_round(59, 32'h78bc8d4b, 32'hb6ae8fff, 32'hb21bad3d);
        run_round(60, 32'ha43fcf15, 32'hb85e2ce9, 32'h961f4894);
        run_round(61, 32'h668b2ff8, 32'h04d24d6c, 32'h948d25b6);
        run_round(62, 32'heeaba2cc, 32'hd39a2165, 32'hfb121210);
        run_round(63, 32'h12b1edeb, 32'h506e3058, 32'h5ef50f24);

        // Add the original IV to each 32-bit word separately.
        digest = {hash0 + 32'h6a09e667, hash1 + 32'hbb67ae85,
                  hash2 + 32'h3c6ef372, hash3 + 32'ha54ff53a,
                  hash4 + 32'h510e527f, hash5 + 32'h9b05688c,
                  hash6 + 32'h1f83d9ab, hash7 + 32'h5be0cd19};

        if (digest !== ABC) begin
            $display("ERR cycle %0d: expected digest %h, got %h", cycle, ABC, digest);
            errors = errors + 1;
        end

        reset <= 1;
        {a, b, c, d, e, f, g, h} = IV;
        check_outputs(0, 0);
        $display("errors = %0d", errors);
        $finish;
    end
endmodule
