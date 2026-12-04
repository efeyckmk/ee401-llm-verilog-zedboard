module TopModule (
    input  wire        clk,
    input  wire        reset,
    input  wire        start,
    input  wire [5:0]  round_idx,
    input  wire [31:0] w_value,
    input  wire        input_valid,

    output reg         busy,
    output reg         done,
    output wire [31:0] hash0,
    output wire [31:0] hash1,
    output wire [31:0] hash2,
    output wire [31:0] hash3,
    output wire [31:0] hash4,
    output wire [31:0] hash5,
    output wire [31:0] hash6,
    output wire [31:0] hash7
);

    // SHA-256 working registers
    reg [31:0] a, b, c, d, e, f, g, h;

    assign hash0 = a;
    assign hash1 = b;
    assign hash2 = c;
    assign hash3 = d;
    assign hash4 = e;
    assign hash5 = f;
    assign hash6 = g;
    assign hash7 = h;

    // FSM states
    localparam [1:0] IDLE    = 2'd0,
                     STAGE1  = 2'd1,
                     STAGE2  = 2'd2,
                     STAGE3  = 2'd3;

    reg [1:0] state;

    // Sampled request registers
    reg [5:0]  round_reg;
    reg [31:0] w_reg;

    // Intermediate datapath registers
    reg [31:0] partial1;
    reg [31:0] partial2;
    reg [31:0] temp1;
    reg [31:0] temp2;

    // 32-bit rotate right
    function [31:0] rotr;
        input [31:0] x;
        input integer n;
        begin
            rotr = (x >> n) | (x << (32 - n));
        end
    endfunction

    // SHA-256 round constant ROM
    function [31:0] get_k;
        input [5:0] idx;
        begin
            case (idx)
                6'd0:  get_k = 32'h428a2f98;
                6'd1:  get_k = 32'h71374491;
                6'd2:  get_k = 32'hb5c0fbcf;
                6'd3:  get_k = 32'he9b5dba5;
                6'd4:  get_k = 32'h3956c25b;
                6'd5:  get_k = 32'h59f111f1;
                6'd6:  get_k = 32'h923f82a4;
                6'd7:  get_k = 32'hab1c5ed5;
                6'd8:  get_k = 32'hd807aa98;
                6'd9:  get_k = 32'h12835b01;
                6'd10: get_k = 32'h243185be;
                6'd11: get_k = 32'h550c7dc3;
                6'd12: get_k = 32'h72be5d74;
                6'd13: get_k = 32'h80deb1fe;
                6'd14: get_k = 32'h9bdc06a7;
                6'd15: get_k = 32'hc19bf174;
                6'd16: get_k = 32'he49b69c1;
                6'd17: get_k = 32'hefbe4786;
                6'd18: get_k = 32'h0fc19dc6;
                6'd19: get_k = 32'h240ca1cc;
                6'd20: get_k = 32'h2de92c6f;
                6'd21: get_k = 32'h4a7484aa;
                6'd22: get_k = 32'h5cb0a9dc;
                6'd23: get_k = 32'h76f988da;
                6'd24: get_k = 32'h983e5152;
                6'd25: get_k = 32'ha831c66d;
                6'd26: get_k = 32'hb00327c8;
                6'd27: get_k = 32'hbf597fc7;
                6'd28: get_k = 32'hc6e00bf3;
                6'd29: get_k = 32'hd5a79147;
                6'd30: get_k = 32'h06ca6351;
                6'd31: get_k = 32'h14292967;
                6'd32: get_k = 32'h27b70a85;
                6'd33: get_k = 32'h2e1b2138;
                6'd34: get_k = 32'h4d2c6dfc;
                6'd35: get_k = 32'h53380d13;
                6'd36: get_k = 32'h650a7354;
                6'd37: get_k = 32'h766a0abb;
                6'd38: get_k = 32'h81c2c92e;
                6'd39: get_k = 32'h92722c85;
                6'd40: get_k = 32'ha2bfe8a1;
                6'd41: get_k = 32'ha81a664b;
                6'd42: get_k = 32'hc24b8b70;
                6'd43: get_k = 32'hc76c51a3;
                6'd44: get_k = 32'hd192e819;
                6'd45: get_k = 32'hd6990624;
                6'd46: get_k = 32'hf40e3585;
                6'd47: get_k = 32'h106aa070;
                6'd48: get_k = 32'h19a4c116;
                6'd49: get_k = 32'h1e376c08;
                6'd50: get_k = 32'h2748774c;
                6'd51: get_k = 32'h34b0bcb5;
                6'd52: get_k = 32'h391c0cb3;
                6'd53: get_k = 32'h4ed8aa4a;
                6'd54: get_k = 32'h5b9cca4f;
                6'd55: get_k = 32'h682e6ff3;
                6'd56: get_k = 32'h748f82ee;
                6'd57: get_k = 32'h78a5636f;
                6'd58: get_k = 32'h84c87814;
                6'd59: get_k = 32'h8cc70208;
                6'd60: get_k = 32'h90befffa;
                6'd61: get_k = 32'ha4506ceb;
                6'd62: get_k = 32'hbef9a3f7;
                6'd63: get_k = 32'hc67178f2;
                default: get_k = 32'h00000000;
            endcase
        end
    endfunction

    // SHA-256 combinational functions
    wire [31:0] S0, S1, ch, maj;

    assign S0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
    assign S1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);

    assign ch  = (e & f) ^ ((~e) & g);
    assign maj = (a & b) ^ (a & c) ^ (b & c);

    // Sequential control and datapath
    always @(posedge clk) begin
        if (reset) begin
            a <= 32'h6a09e667;
            b <= 32'hbb67ae85;
            c <= 32'h3c6ef372;
            d <= 32'ha54ff53a;
            e <= 32'h510e527f;
            f <= 32'h9b05688c;
            g <= 32'h1f83d9ab;
            h <= 32'h5be0cd19;

            state <= IDLE;
            busy  <= 1'b0;
            done  <= 1'b0;

            round_reg <= 6'd0;
            w_reg     <= 32'd0;

            partial1 <= 32'd0;
            partial2 <= 32'd0;
            temp1    <= 32'd0;
            temp2    <= 32'd0;

        end else begin

            // Default: done is a single-cycle pulse
            done <= 1'b0;

            case (state)

                IDLE: begin
                    busy <= 1'b0;

                    // Posedge N: accept and sample request
                    if (start && input_valid) begin
                        round_reg <= round_idx;
                        w_reg     <= w_value;

                        busy  <= 1'b1;
                        state <= STAGE1;
                    end
                end

                STAGE1: begin
                    // Posedge N+1: compute partial sums
                    partial1 <= h + S1 + ch;
                    partial2 <= get_k(round_reg) + w_reg;
                    temp2    <= S0 + maj;

                    busy  <= 1'b1;
                    state <= STAGE2;
                end

                STAGE2: begin
                    // Posedge N+2: complete temp1
                    temp1 <= partial1 + partial2;

                    busy  <= 1'b1;
                    state <= STAGE3;
                end

                STAGE3: begin
                    // Posedge N+3: commit round results
                    a <= temp1 + temp2;
                    b <= a;
                    c <= b;
                    d <= c;
                    e <= d + temp1;
                    f <= e;
                    g <= f;
                    h <= g;

                    busy  <= 1'b0;
                    done  <= 1'b1;
                    state <= IDLE;
                end

                default: begin
                    state <= IDLE;
                    busy  <= 1'b0;
                    done  <= 1'b0;
                end

            endcase
        end
    end

endmodule
