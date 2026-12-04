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

  reg [31:0] a, b, c, d, e, f, g, h;
  reg [31:0] r0, r1;
  reg        st1, st2;

  assign hash0 = a;
  assign hash1 = b;
  assign hash2 = c;
  assign hash3 = d;
  assign hash4 = e;
  assign hash5 = f;
  assign hash6 = g;
  assign hash7 = h;

  wire go  = start & input_valid & ~busy;
  wire st0 = busy & ~st1 & ~st2;

  reg [31:0] k_val;
  always @(*) begin
    case (round_idx)
      6'd0 : k_val = 32'h428a2f98;
      6'd1 : k_val = 32'h71374491;
      6'd2 : k_val = 32'hb5c0fbcf;
      6'd3 : k_val = 32'he9b5dba5;
      6'd4 : k_val = 32'h3956c25b;
      6'd5 : k_val = 32'h59f111f1;
      6'd6 : k_val = 32'h923f82a4;
      6'd7 : k_val = 32'hab1c5ed5;
      6'd8 : k_val = 32'hd807aa98;
      6'd9 : k_val = 32'h12835b01;
      6'd10: k_val = 32'h243185be;
      6'd11: k_val = 32'h550c7dc3;
      6'd12: k_val = 32'h72be5d74;
      6'd13: k_val = 32'h80deb1fe;
      6'd14: k_val = 32'h9bdc06a7;
      6'd15: k_val = 32'hc19bf174;
      6'd16: k_val = 32'he49b69c1;
      6'd17: k_val = 32'hefbe4786;
      6'd18: k_val = 32'h0fc19dc6;
      6'd19: k_val = 32'h240ca1cc;
      6'd20: k_val = 32'h2de92c6f;
      6'd21: k_val = 32'h4a7484aa;
      6'd22: k_val = 32'h5cb0a9dc;
      6'd23: k_val = 32'h76f988da;
      6'd24: k_val = 32'h983e5152;
      6'd25: k_val = 32'ha831c66d;
      6'd26: k_val = 32'hb00327c8;
      6'd27: k_val = 32'hbf597fc7;
      6'd28: k_val = 32'hc6e00bf3;
      6'd29: k_val = 32'hd5a79147;
      6'd30: k_val = 32'h06ca6351;
      6'd31: k_val = 32'h14292967;
      6'd32: k_val = 32'h27b70a85;
      6'd33: k_val = 32'h2e1b2138;
      6'd34: k_val = 32'h4d2c6dfc;
      6'd35: k_val = 32'h53380d13;
      6'd36: k_val = 32'h650a7354;
      6'd37: k_val = 32'h766a0abb;
      6'd38: k_val = 32'h81c2c92e;
      6'd39: k_val = 32'h92722c85;
      6'd40: k_val = 32'ha2bfe8a1;
      6'd41: k_val = 32'ha81a664b;
      6'd42: k_val = 32'hc24b8b70;
      6'd43: k_val = 32'hc76c51a3;
      6'd44: k_val = 32'hd192e819;
      6'd45: k_val = 32'hd6990624;
      6'd46: k_val = 32'hf40e3585;
      6'd47: k_val = 32'h106aa070;
      6'd48: k_val = 32'h19a4c116;
      6'd49: k_val = 32'h1e376c08;
      6'd50: k_val = 32'h2748774c;
      6'd51: k_val = 32'h34b0bcb5;
      6'd52: k_val = 32'h391c0cb3;
      6'd53: k_val = 32'h4ed8aa4a;
      6'd54: k_val = 32'h5b9cca4f;
      6'd55: k_val = 32'h682e6ff3;
      6'd56: k_val = 32'h748f82ee;
      6'd57: k_val = 32'h78a5636f;
      6'd58: k_val = 32'h84c87814;
      6'd59: k_val = 32'h8cc70208;
      6'd60: k_val = 32'h90befffa;
      6'd61: k_val = 32'ha4506ceb;
      6'd62: k_val = 32'hbef9a3f7;
      6'd63: k_val = 32'hc67178f2;
      default: k_val = 32'h00000000;
    endcase
  end

  wire [31:0] s1  = {e[5:0],  e[31:6]}  ^ {e[10:0], e[31:11]} ^ {e[24:0], e[31:25]};
  wire [31:0] ch  = (e & f) | (~e & g);
  wire [31:0] s0  = {a[1:0],  a[31:2]}  ^ {a[12:0], a[31:13]} ^ {a[21:0], a[31:22]};
  wire [31:0] maj = (a & (b | c)) | (b & c);

  // 5-to-2 carry-save reduction for temp1 = h + w_value + ch + s1 + k_val
  wire [31:0] csa1_s  = h ^ w_value ^ ch;
  wire [30:0] csa1_co = (h[30:0] & w_value[30:0]) | (h[30:0] & ch[30:0]) | (w_value[30:0] & ch[30:0]);
  wire [31:0] csa1_c  = {csa1_co, 1'b0};

  wire [31:0] csa2_s  = csa1_s ^ csa1_c ^ s1;
  wire [30:0] csa2_co = (csa1_s[30:0] & csa1_c[30:0]) | (csa1_s[30:0] & s1[30:0]) | (csa1_c[30:0] & s1[30:0]);
  wire [31:0] csa2_c  = {csa2_co, 1'b0};

  wire [31:0] csa3_s  = csa2_s ^ csa2_c ^ k_val;
  wire [30:0] csa3_co = (csa2_s[30:0] & csa2_c[30:0]) | (csa2_s[30:0] & k_val[30:0]) | (csa2_c[30:0] & k_val[30:0]);
  wire [31:0] csa3_c  = {csa3_co, 1'b0};

  // 32-bit Han-Carlson parallel-prefix adder
  function [31:0] add32;
    input [31:0] x;
    input [31:0] y;
    reg [31:0] p, g;
    reg [31:0] g0, p0, g1, p1, g2, p2, g3, p3, g4, cy;
    integer i;
    begin
      p  = x ^ y;
      g  = x & y;
      g0 = 32'd0; p0 = 32'd0;
      g1 = 32'd0; p1 = 32'd0;
      g2 = 32'd0; p2 = 32'd0;
      g3 = 32'd0; p3 = 32'd0;
      g4 = 32'd0; cy = 32'd0;

      g0[1] = g[1] | (p[1] & g[0]);
      for (i = 3; i <= 29; i = i + 2) begin
        g0[i] = g[i] | (p[i] & g[i-1]);
        p0[i] = p[i] & p[i-1];
      end

      g1[1] = g0[1];
      g1[3] = g0[3] | (p0[3] & g0[1]);
      for (i = 5; i <= 29; i = i + 2) begin
        g1[i] = g0[i] | (p0[i] & g0[i-2]);
        p1[i] = p0[i] & p0[i-2];
      end

      g2[1] = g1[1];
      g2[3] = g1[3];
      g2[5] = g1[5] | (p1[5] & g1[1]);
      g2[7] = g1[7] | (p1[7] & g1[3]);
      for (i = 9; i <= 29; i = i + 2) begin
        g2[i] = g1[i] | (p1[i] & g1[i-4]);
        p2[i] = p1[i] & p1[i-4];
      end

      g3[1] = g2[1];
      g3[3] = g2[3];
      g3[5] = g2[5];
      g3[7] = g2[7];
      for (i = 9; i <= 15; i = i + 2) begin
        g3[i] = g2[i] | (p2[i] & g2[i-8]);
      end
      for (i = 17; i <= 29; i = i + 2) begin
        g3[i] = g2[i] | (p2[i] & g2[i-8]);
        p3[i] = p2[i] & p2[i-8];
      end

      for (i = 1; i <= 15; i = i + 2) begin
        g4[i] = g3[i];
      end
      for (i = 17; i <= 29; i = i + 2) begin
        g4[i] = g3[i] | (p3[i] & g3[i-16]);
      end

      cy[0] = g[0];
      for (i = 1; i <= 29; i = i + 2) begin
        cy[i] = g4[i];
      end
      for (i = 2; i <= 30; i = i + 2) begin
        cy[i] = g[i] | (p[i] & g4[i-1]);
      end

      add32[0] = p[0];
      for (i = 1; i <= 31; i = i + 1) begin
        add32[i] = p[i] ^ cy[i-1];
      end
    end
  endfunction

  wire [31:0] add1_out = add32(r0, r1);
  wire [31:0] add2_a   = st1 ? s0  : r0;
  wire [31:0] add2_b   = st1 ? maj : d;
  wire [31:0] add2_out = add32(add2_a, add2_b);

  always @(posedge clk) begin
    if (reset) begin
      a    <= 32'h6a09e667;
      b    <= 32'hbb67ae85;
      c    <= 32'h3c6ef372;
      d    <= 32'ha54ff53a;
      e    <= 32'h510e527f;
      f    <= 32'h9b05688c;
      g    <= 32'h1f83d9ab;
      h    <= 32'h5be0cd19;
      busy <= 1'b0;
      st1  <= 1'b0;
      st2  <= 1'b0;
      done <= 1'b0;
    end else begin
      busy <= go | (busy & ~st2);
      st1  <= st0;
      st2  <= st1;
      done <= st2;

      if (go) begin
        r0 <= csa3_s;
        r1 <= csa3_c;
      end else begin
        if (st0) begin
          r0 <= add1_out;
        end
        if (st1) begin
          r1 <= add2_out;
        end
      end

      if (st2) begin
        a <= add1_out;
        b <= a;
        c <= b;
        d <= c;
        e <= add2_out;
        f <= e;
        g <= f;
        h <= g;
      end
    end
  end

endmodule
