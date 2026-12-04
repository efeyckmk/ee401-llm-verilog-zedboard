module TopModule (
    input  wire               clk,
    input  wire               reset,
    input  wire               in_valid,
    input  wire signed [15:0] in_data,
    output wire               out_valid,
    output wire signed [15:0] out_data
);
    localparam W  = 168;
    localparam AW = W + 2;

    localparam ST_IDLE  = 5'd0,  ST_LOAD  = 5'd1,  ST_XWAIT = 5'd2,  ST_XWR  = 5'd3,
               ST_PSRCH = 5'd4,  ST_PLOAD = 5'd5,  ST_OFIX  = 5'd6,  ST_FSEL = 5'd7,
               ST_FLOAD = 5'd8,  ST_MUL   = 5'd10, ST_WB   = 5'd11,
               ST_FNEG  = 5'd12, ST_RLOAD = 5'd13, ST_RABS  = 5'd14, ST_DIV  = 5'd15,
               ST_RWR   = 5'd16, ST_OWAIT = 5'd17, ST_OUT   = 5'd18;

    reg [4:0]  st;
    reg [7:0]  ph;
    reg [6:0]  ptr;
    reg        run, half;
    reg [3:0]  n, k, r, c, q, i, j;
    reg [6:0]  e, nn;
    reg [9:0]  used;
    reg [39:0] rho, rinv;
    reg [7:0]  s, t, skip, dleft;
    reg        seen, osign, sS, sd;

    reg [W-1:0]  P, F, O, dacc, Q;
    reg [AW-1:0] acc;
    reg [15:0]   V, Qm;

    reg [1599:0]  Bf;
    wire [15:0]   B0 = Bf[15:0];
    reg [100*W-1:0] S;

    wire ph0    = (ph == 8'd0);
    wire phlast = (ph == W - 1);

    wire [99:0] heads;
    genvar g;
    generate
        for (g = 0; g < 100; g = g + 1) begin : hd
            assign heads[g] = S[g*W];
        end
    endgenerate

    wire [3:0] rho_i  = rho[i*4 +: 4];
    wire [3:0] rinv_j = rinv[j*4 +: 4];

    reg  [3:0] xr, xc;
    reg  [6:0] waddr;
    reg        we, wbit;
    wire [6:0] xaddr = xr * 4'd10 + xc;
    wire [6:0] yaddr = q * 4'd10 + c;
    wire       xbit  = heads[xaddr];
    wire       ybit  = heads[yaddr];

    wire act_rot = run | ph0;
    wire act_ps  = ~used[r] & act_rot;

    wire          lastb = ~half & phlast;
    wire          xe    = (st == ST_MUL) & act_rot & ~half & xbit;
    wire          ye    = (st == ST_MUL) & act_rot & ~half & ybit;
    wire [AW-1:0] Pe    = {{2{P[W-1]}}, P};
    wire [AW-1:0] Fe    = {{2{F[W-1]}}, F};
    wire [AW-1:0] tA    = xe ? (lastb ? ~Pe : Pe) : {AW{1'b0}};
    wire [AW-1:0] tB    = ye ? (lastb ? Fe : ~Fe) : {AW{1'b0}};
    wire          cA    = xe & lastb;
    wire          cB    = ye & ~lastb;
    wire [AW-1:0] msum  = acc + tA + tB + {{(AW-1){1'b0}}, cA} + {{(AW-1){1'b0}}, cB};
    wire          tbit  = msum[0];

    wire          qb    = dacc[0] ^ tbit;
    wire [W-1:0]  dsum  = dacc + (qb ? O : {W{1'b0}});
    wire          dstep = (skip == 8'd0) & (dleft != 8'd0);

    wire [W:0] subA = (st == ST_DIV) ? {1'b0, F[W-2:0], 1'b0} : {(W+1){1'b0}};
    wire [W:0] subB = (st == ST_RABS) ? {F[W-1], F} : {P[W-1], P};
    wire [W:0] sub  = subA - subB;
    wire [15:0] res = (sS ^ sd) ? (16'd0 - Qm) : Qm;

    always @* begin
        xr = r; xc = k; waddr = 7'd0; we = 1'b0; wbit = 1'b0;
        case (st)
            ST_XWR:   begin waddr = i * 4'd10 + j; we = act_rot; wbit = V[0]; end
            ST_PSRCH: begin xr = r; xc = k; end
            ST_PLOAD: begin xr = q; xc = k; waddr = q * 4'd10 + k; we = act_rot; wbit = P[0]; end
            ST_FLOAD: begin xr = r; xc = k; waddr = r * 4'd10 + k; we = act_rot; wbit = xbit ^ seen; end
            ST_MUL:   begin xr = r; xc = c; end
            ST_WB:    begin waddr = r * 4'd10 + c; we = act_rot; wbit = Q[0]; end
            ST_RLOAD: begin xr = rho_i; xc = rinv_j; end
            default:  ;
        endcase
    end

    integer x;
    always @(posedge clk) begin
        for (x = 0; x < 100; x = x + 1)
            S[x*W +: W] <= {((we && waddr == x) ? wbit : S[x*W]), S[x*W+1 +: W-1]};
    end

    always @(posedge clk) begin
        if (in_valid)
            Bf <= {in_data, Bf[1599:16]};
        else if (st == ST_RWR && ptr == e)
            Bf <= {res, Bf[1599:16]};
        else
            Bf <= {B0, Bf[1599:16]};
    end

    assign out_valid = (st == ST_OUT);
    assign out_data  = out_valid ? B0 : 16'sd0;

    always @(posedge clk) begin
        case (st)
            ST_XWAIT: if (ptr == e) V <= B0;
            ST_XWR:   if (act_rot) V <= {V[15], V[15:1]};
            ST_PSRCH: ;
            ST_PLOAD: if (act_rot) begin
                          P <= {xbit, P[W-1:1]};
                          if (seen | P[0]) O <= {P[0], O[W-1:1]};
                      end
            ST_OFIX:  if (t != 8'd0) O <= {osign, O[W-1:1]};
            ST_FLOAD: begin
                          if (act_rot) F <= {xbit, F[W-1:1]};
                          acc <= {AW{1'b0}}; dacc <= {W{1'b0}};
                      end
            ST_MUL:   if (act_rot) begin
                          acc <= {msum[AW-1], msum[AW-1:1]};
                          if (dstep) begin
                              dacc <= {1'b0, dsum[W-1:1]};
                              Q    <= {qb, Q[W-1:1]};
                          end
                      end
            ST_WB:    begin
                          if (act_rot) Q <= {1'b0, Q[W-1:1]};
                          acc <= {AW{1'b0}}; dacc <= {W{1'b0}};
                      end
            ST_FNEG:  if (P[W-1]) P <= sub[W-1:0];
            ST_RLOAD: if (act_rot) F <= {xbit, F[W-1:1]};
            ST_RABS:  if (F[W-1]) F <= sub[W-1:0];
            ST_DIV:   if (t != 8'd0) begin
                          if (!sub[W]) F <= sub[W-1:0];
                          else         F <= {F[W-2:0], 1'b0};
                          Qm <= {Qm[14:0], ~sub[W]};
                      end
            default:  ;
        endcase
        if (st == ST_XWR && act_rot && phlast && e == nn - 7'd1)
            P <= {{(W-1){1'b0}}, 1'b1};
    end

    wire [3:0] c0 = (k == 4'd0) ? 4'd1 : 4'd0;
    wire [3:0] c1 = c + 4'd1;
    wire [3:0] cn = (c1 == k) ? c + 4'd2 : c1;

    always @(posedge clk) begin
        if (reset) begin
            st <= ST_IDLE; ph <= 8'd0; ptr <= 7'd0; run <= 1'b0; half <= 1'b0;
            n <= 4'd0; k <= 4'd0; r <= 4'd0; c <= 4'd0; q <= 4'd0; i <= 4'd0; j <= 4'd0;
            e <= 7'd0; nn <= 7'd0; used <= 10'd0; rho <= 40'd0; rinv <= 40'd0;
            s <= 8'd0; t <= 8'd0; skip <= 8'd0; dleft <= 8'd0;
            seen <= 1'b0; osign <= 1'b0; sS <= 1'b0; sd <= 1'b0;
        end else begin
            ph  <= phlast ? 8'd0 : ph + 8'd1;
            ptr <= (ptr == 7'd99) ? 7'd0 : ptr + 7'd1;
            case (st)
                ST_IDLE: if (in_valid) begin
                    ptr <= 7'd1; e <= 7'd1; st <= ST_LOAD;
                end
                ST_LOAD: if (in_valid) e <= e + 7'd1;
                else begin
                    nn <= e;
                    case (e)
                        7'd1:  n <= 4'd1;  7'd4:  n <= 4'd2;  7'd9:  n <= 4'd3;
                        7'd16: n <= 4'd4;  7'd25: n <= 4'd5;  7'd36: n <= 4'd6;
                        7'd49: n <= 4'd7;  7'd64: n <= 4'd8;  7'd81: n <= 4'd9;
                        default: n <= 4'd10;
                    endcase
                    e <= 7'd0; i <= 4'd0; j <= 4'd0; st <= ST_XWAIT;
                end
                ST_XWAIT: if (ptr == e) st <= ST_XWR;
                ST_XWR: if (act_rot) begin
                    run <= 1'b1;
                    if (phlast) begin
                        run <= 1'b0;
                        if (j == n - 4'd1) begin j <= 4'd0; i <= i + 4'd1; end
                        else j <= j + 4'd1;
                        if (e == nn - 7'd1) begin
                            k <= 4'd0; r <= 4'd0; used <= 10'd0; st <= ST_PSRCH;
                        end else begin
                            e <= e + 7'd1; st <= ST_XWAIT;
                        end
                    end
                end
                ST_PSRCH: begin
                    if (used[r]) begin
                        r <= (r == n - 4'd1) ? 4'd0 : r + 4'd1;
                    end else if (act_ps) begin
                        run  <= 1'b1;
                        seen <= seen | xbit;
                        if (phlast) begin
                            run <= 1'b0; seen <= 1'b0;
                            if (seen | xbit) begin
                                q <= r; s <= 8'd0; st <= ST_PLOAD;
                            end else
                                r <= (r == n - 4'd1) ? 4'd0 : r + 4'd1;
                        end
                    end
                end
                ST_PLOAD: if (act_rot) begin
                    run  <= 1'b1;
                    seen <= seen | P[0];
                    if (!(seen | P[0])) s <= s + 8'd1;
                    if (phlast) begin
                        run <= 1'b0; seen <= 1'b0; osign <= P[0];
                        t <= (seen | P[0]) ? s : s + 8'd1;
                        used[q] <= 1'b1;
                        rho[k*4 +: 4]  <= q;
                        rinv[q*4 +: 4] <= k;
                        st <= ST_OFIX;
                    end
                end
                ST_OFIX: if (t != 8'd0) t <= t - 8'd1;
                else begin r <= 4'd0; st <= ST_FSEL; end
                ST_FSEL: begin
                    if (r == n) begin
                        if (k == n - 4'd1) st <= ST_FNEG;
                        else begin k <= k + 4'd1; r <= 4'd0; st <= ST_PSRCH; end
                    end else if (r == q) r <= r + 4'd1;
                    else begin seen <= 1'b0; st <= ST_FLOAD; end
                end
                ST_FLOAD: if (act_rot) begin
                    run  <= 1'b1;
                    seen <= seen | xbit;
                    if (phlast) begin
                        run <= 1'b0; seen <= 1'b0;
                        c <= c0; skip <= s; dleft <= W; half <= 1'b0; st <= ST_MUL;
                    end
                end
                ST_MUL: if (act_rot) begin
                    run <= 1'b1;
                    if (skip != 8'd0) skip <= skip - 8'd1;
                    else if (dleft != 8'd0) dleft <= dleft - 8'd1;
                    if (phlast) begin
                        if (half) begin run <= 1'b0; half <= 1'b0; st <= ST_WB; end
                        else half <= 1'b1;
                    end
                end
                ST_WB: if (act_rot) begin
                    run <= 1'b1;
                    if (phlast) begin
                        run <= 1'b0;
                        if (cn >= n) begin r <= r + 4'd1; st <= ST_FSEL; end
                        else begin c <= cn; skip <= s; dleft <= W; half <= 1'b0; st <= ST_MUL; end
                    end
                end
                ST_FNEG: begin
                    sd <= P[W-1]; i <= 4'd0; j <= 4'd0; e <= 7'd0; st <= ST_RLOAD;
                end
                ST_RLOAD: if (act_rot) begin
                    run <= 1'b1;
                    if (phlast) begin run <= 1'b0; st <= ST_RABS; end
                end
                ST_RABS: begin sS <= F[W-1]; t <= 8'd16; st <= ST_DIV; end
                ST_DIV: if (t != 8'd0) t <= t - 8'd1;
                else st <= ST_RWR;
                ST_RWR: if (ptr == e) begin
                    if (j == n - 4'd1) begin j <= 4'd0; i <= i + 4'd1; end
                    else j <= j + 4'd1;
                    if (e == nn - 7'd1) st <= ST_OWAIT;
                    else begin e <= e + 7'd1; st <= ST_RLOAD; end
                end
                ST_OWAIT: if (ptr == 7'd99) begin e <= 7'd0; st <= ST_OUT; end
                ST_OUT: begin
                    if (e == nn - 7'd1) st <= ST_IDLE;
                    else e <= e + 7'd1;
                end
                default: st <= ST_IDLE;
            endcase
        end
    end
endmodule
