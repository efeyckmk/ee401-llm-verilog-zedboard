module TopModule (
    input            clk,
    input            reset,
    input            data_valid,
    input      [7:0] data_in,
    input            is_k_char,
    output reg       code_valid,
    output reg [9:0] code_out,
    output reg       disparity_err
);

    wire [4:0] x = data_in[4:0];
    wire [2:0] y = data_in[7:5];

    reg  [5:0] enc6_rdm_d;
    reg        comp6_d;
    reg        flip6_d;

    always @(*) begin
        case (x)
            5'd0:  {enc6_rdm_d, comp6_d, flip6_d} = {6'b100111, 1'b1, 1'b1};
            5'd1:  {enc6_rdm_d, comp6_d, flip6_d} = {6'b011101, 1'b1, 1'b1};
            5'd2:  {enc6_rdm_d, comp6_d, flip6_d} = {6'b101101, 1'b1, 1'b1};
            5'd3:  {enc6_rdm_d, comp6_d, flip6_d} = {6'b110001, 1'b0, 1'b0};
            5'd4:  {enc6_rdm_d, comp6_d, flip6_d} = {6'b110101, 1'b1, 1'b1};
            5'd5:  {enc6_rdm_d, comp6_d, flip6_d} = {6'b101001, 1'b0, 1'b0};
            5'd6:  {enc6_rdm_d, comp6_d, flip6_d} = {6'b011001, 1'b0, 1'b0};
            5'd7:  {enc6_rdm_d, comp6_d, flip6_d} = {6'b111000, 1'b1, 1'b0};
            5'd8:  {enc6_rdm_d, comp6_d, flip6_d} = {6'b111001, 1'b1, 1'b1};
            5'd9:  {enc6_rdm_d, comp6_d, flip6_d} = {6'b100101, 1'b0, 1'b0};
            5'd10: {enc6_rdm_d, comp6_d, flip6_d} = {6'b010101, 1'b0, 1'b0};
            5'd11: {enc6_rdm_d, comp6_d, flip6_d} = {6'b110100, 1'b0, 1'b0};
            5'd12: {enc6_rdm_d, comp6_d, flip6_d} = {6'b001101, 1'b0, 1'b0};
            5'd13: {enc6_rdm_d, comp6_d, flip6_d} = {6'b101100, 1'b0, 1'b0};
            5'd14: {enc6_rdm_d, comp6_d, flip6_d} = {6'b011100, 1'b0, 1'b0};
            5'd15: {enc6_rdm_d, comp6_d, flip6_d} = {6'b010111, 1'b1, 1'b1};
            5'd16: {enc6_rdm_d, comp6_d, flip6_d} = {6'b011011, 1'b1, 1'b1};
            5'd17: {enc6_rdm_d, comp6_d, flip6_d} = {6'b100011, 1'b0, 1'b0};
            5'd18: {enc6_rdm_d, comp6_d, flip6_d} = {6'b010011, 1'b0, 1'b0};
            5'd19: {enc6_rdm_d, comp6_d, flip6_d} = {6'b110010, 1'b0, 1'b0};
            5'd20: {enc6_rdm_d, comp6_d, flip6_d} = {6'b001011, 1'b0, 1'b0};
            5'd21: {enc6_rdm_d, comp6_d, flip6_d} = {6'b101010, 1'b0, 1'b0};
            5'd22: {enc6_rdm_d, comp6_d, flip6_d} = {6'b011010, 1'b0, 1'b0};
            5'd23: {enc6_rdm_d, comp6_d, flip6_d} = {6'b111010, 1'b1, 1'b1};
            5'd24: {enc6_rdm_d, comp6_d, flip6_d} = {6'b110011, 1'b1, 1'b1};
            5'd25: {enc6_rdm_d, comp6_d, flip6_d} = {6'b100110, 1'b0, 1'b0};
            5'd26: {enc6_rdm_d, comp6_d, flip6_d} = {6'b010110, 1'b0, 1'b0};
            5'd27: {enc6_rdm_d, comp6_d, flip6_d} = {6'b110110, 1'b1, 1'b1};
            5'd28: {enc6_rdm_d, comp6_d, flip6_d} = {6'b001110, 1'b0, 1'b0};
            5'd29: {enc6_rdm_d, comp6_d, flip6_d} = {6'b101110, 1'b1, 1'b1};
            5'd30: {enc6_rdm_d, comp6_d, flip6_d} = {6'b011110, 1'b1, 1'b1};
            5'd31: {enc6_rdm_d, comp6_d, flip6_d} = {6'b101011, 1'b1, 1'b1};
        endcase
    end

    wire is_x28   = (x == 5'd28);
    wire is_kx7_x = (x == 5'd23) | (x == 5'd27) | (x == 5'd29) | (x == 5'd30);
    wire is_y7    = (y == 3'd7);
    wire k_valid  = is_x28 | (is_y7 & is_kx7_x);
    wire k_err    = is_k_char & ~k_valid;

    wire a7_m = (x == 5'd17) | (x == 5'd18) | (x == 5'd20);
    wire a7_p = (x == 5'd11) | (x == 5'd13) | (x == 5'd14);

    wire [5:0] enc6_rdm = {enc6_rdm_d[5:1], enc6_rdm_d[0] | (is_k_char & is_x28)};
    wire       comp6    = comp6_d | is_k_char;
    wire       flip6    = flip6_d | is_k_char;

    wire y_bal_nocomp = y[1] ^ y[0];
    wire use_a7_mid0  = is_k_char | a7_m;

    reg [3:0] enc4_mid0_d;

    always @(*) begin
        case (y)
            3'd0: enc4_mid0_d = 4'b1011;
            3'd1: enc4_mid0_d = 4'b1001;
            3'd2: enc4_mid0_d = 4'b0101;
            3'd3: enc4_mid0_d = 4'b1100;
            3'd4: enc4_mid0_d = 4'b1101;
            3'd5: enc4_mid0_d = 4'b1010;
            3'd6: enc4_mid0_d = 4'b0110;
            3'd7: enc4_mid0_d = use_a7_mid0 ? 4'b0111 : 4'b1110;
        endcase
    end

    wire [3:0] enc4_mid0 = enc4_mid0_d ^ {4{is_k_char & y_bal_nocomp}};
    wire       comp_gh   = is_k_char | ~y_bal_nocomp;
    wire       comp_fj   = is_k_char | (~y_bal_nocomp & ~(is_y7 & (a7_m | a7_p)));
    wire       flip4     = (~y[1] & ~y[0]) | (y[2] & y[1] & y[0]);
    wire       flip_rd   = flip6 ^ flip4;

    reg       s1_valid;
    reg       s1_err;
    reg [5:0] s1_enc6_rdm;
    reg       s1_comp6;
    reg       s1_flip6;
    reg [3:0] s1_enc4_mid0;
    reg       s1_comp_gh;
    reg       s1_comp_fj;
    reg       s1_flip_rd;

    always @(posedge clk) begin
        if (reset) begin
            s1_valid     <= 1'b0;
            s1_err       <= 1'b0;
            s1_enc6_rdm  <= 6'b0;
            s1_comp6     <= 1'b0;
            s1_flip6     <= 1'b0;
            s1_enc4_mid0 <= 4'b0;
            s1_comp_gh   <= 1'b0;
            s1_comp_fj   <= 1'b0;
            s1_flip_rd   <= 1'b0;
        end else begin
            s1_valid     <= data_valid;
            s1_err       <= data_valid & k_err;
            s1_enc6_rdm  <= enc6_rdm;
            s1_comp6     <= comp6;
            s1_flip6     <= flip6;
            s1_enc4_mid0 <= enc4_mid0;
            s1_comp_gh   <= comp_gh;
            s1_comp_fj   <= comp_fj;
            s1_flip_rd   <= flip_rd;
        end
    end

    reg rd;

    wire       rd_mid = rd ^ s1_flip6;
    wire       inv6   = rd & s1_comp6;
    wire       inv_gh = rd_mid & s1_comp_gh;
    wire       inv_fj = rd_mid & s1_comp_fj;

    wire [5:0] next_abcdei = s1_enc6_rdm ^ {6{inv6}};
    wire [3:0] next_fghj   = {
        s1_enc4_mid0[3] ^ inv_fj,
        s1_enc4_mid0[2] ^ inv_gh,
        s1_enc4_mid0[1] ^ inv_gh,
        s1_enc4_mid0[0] ^ inv_fj
    };

    always @(posedge clk) begin
        if (reset) begin
            rd            <= 1'b0;
            code_valid    <= 1'b0;
            disparity_err <= 1'b0;
            code_out      <= 10'b0;
        end else begin
            code_valid    <= s1_valid;
            disparity_err <= s1_err;
            code_out      <= {next_fghj, next_abcdei};
            rd            <= rd ^ (s1_valid & ~s1_err & s1_flip_rd);
        end
    end

endmodule
