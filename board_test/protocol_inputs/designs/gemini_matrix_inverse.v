module TopModule (
    input wire clk,
    input wire reset,
    input wire in_valid,
    input wire signed [15:0] in_data,
    output reg out_valid,
    output reg signed [15:0] out_data
);
    localparam [4:0]
        S_IDLE       = 5'd0,
        S_LOAD       = 5'd1,
        S_PIV_FIND   = 5'd2,
        S_SWAP_RD_K  = 5'd3,
        S_SWAP_RD_P  = 5'd4,
        S_SWAP_WR_P  = 5'd5,
        S_LOAD_AIK   = 5'd6,
        S_LOAD_AIJ   = 5'd7,
        S_MUL1       = 5'd8,
        S_LOAD_AKJ   = 5'd9,
        S_MUL2       = 5'd10,
        S_COMB_LO    = 5'd11,
        S_COMB_HI    = 5'd12,
        S_NEG_LO     = 5'd13,
        S_NEG_HI     = 5'd14,
        S_DIV        = 5'd15,
        S_STORE_RES  = 5'd16,
        S_COL_UPDATE = 5'd17,
        S_NEXT_K     = 5'd18,
        S_FINAL_LOAD = 5'd19,
        S_OUTPUT     = 5'd20;

    reg [4:0] state;

    reg [167:0] M [0:99];
    reg [3:0] perm [0:9];

    reg [167:0] d_reg;
    reg [166:0] div_d;
    reg         d_sign;

    reg [166:0] piv_mag;
    reg         piv_sign;
    reg [166:0] aik_mag;
    reg         aik_sign;

    reg [166:0] mcand;
    reg [166:0] acc_hi;
    reg [166:0] acc_lo;
    reg [166:0] p1_hi;
    reg [166:0] p1_lo;
    reg [167:0] tmp_reg;

    reg s1;
    reg s2n;
    reg n_sign;
    reg carry_reg;
    reg final_mode;

    reg [3:0] n_reg;
    reg [6:0] cnt;
    reg [3:0] k_idx;
    reg [3:0] i_idx;
    reg [3:0] j_idx;
    reg [3:0] p_idx;
    reg [6:0] row_k_base;
    reg [6:0] row_i_base;
    reg [6:0] row_p_base;
    reg [7:0] bit_cnt;

    reg [3:0] out_col;
    always @(*) begin
        out_col = 4'd0;
        if (perm[0] == j_idx)      out_col = 4'd0;
        else if (perm[1] == j_idx) out_col = 4'd1;
        else if (perm[2] == j_idx) out_col = 4'd2;
        else if (perm[3] == j_idx) out_col = 4'd3;
        else if (perm[4] == j_idx) out_col = 4'd4;
        else if (perm[5] == j_idx) out_col = 4'd5;
        else if (perm[6] == j_idx) out_col = 4'd6;
        else if (perm[7] == j_idx) out_col = 4'd7;
        else if (perm[8] == j_idx) out_col = 4'd8;
        else if (perm[9] == j_idx) out_col = 4'd9;
    end

    reg [6:0] m_rd_addr;
    always @(*) begin
        m_rd_addr = 7'd0;
        case (state)
            S_PIV_FIND:   m_rd_addr = row_p_base + {3'b0, k_idx};
            S_SWAP_RD_K:  m_rd_addr = row_k_base + {3'b0, j_idx};
            S_SWAP_RD_P:  m_rd_addr = row_p_base + {3'b0, j_idx};
            S_LOAD_AIK:   m_rd_addr = row_i_base + {3'b0, k_idx};
            S_LOAD_AIJ:   m_rd_addr = row_i_base + {3'b0, j_idx};
            S_LOAD_AKJ:   m_rd_addr = row_k_base + {3'b0, j_idx};
            S_COL_UPDATE: m_rd_addr = row_i_base + {3'b0, k_idx};
            S_FINAL_LOAD: m_rd_addr = row_i_base + {3'b0, j_idx};
            S_OUTPUT:     m_rd_addr = row_i_base + {3'b0, out_col};
            default:      m_rd_addr = 7'd0;
        endcase
    end

    wire [167:0] m_rd_data = M[m_rd_addr];

    reg [168:0] alu_a;
    reg [168:0] alu_b;
    reg         alu_sub;
    reg         alu_cin;

    always @(*) begin
        alu_a   = 169'd0;
        alu_b   = 169'd0;
        alu_sub = 1'b0;
        alu_cin = 1'b0;
        case (state)
            S_PIV_FIND,
            S_LOAD_AIK,
            S_LOAD_AIJ,
            S_LOAD_AKJ,
            S_COL_UPDATE,
            S_FINAL_LOAD: begin
                alu_a   = 169'd0;
                alu_b   = {1'b0, m_rd_data};
                alu_sub = 1'b1;
                alu_cin = 1'b1;
            end
            S_MUL1,
            S_MUL2: begin
                alu_a   = {2'b0, acc_hi};
                alu_b   = acc_lo[0] ? {2'b0, mcand} : 169'd0;
                alu_sub = 1'b0;
                alu_cin = 1'b0;
            end
            S_COMB_LO: begin
                alu_a   = {2'b0, p1_lo};
                alu_b   = {2'b0, acc_lo};
                alu_sub = (s1 != s2n);
                alu_cin = (s1 != s2n);
            end
            S_COMB_HI: begin
                alu_a   = {2'b0, p1_hi};
                alu_b   = {2'b0, acc_hi};
                alu_sub = (s1 != s2n);
                alu_cin = (s1 != s2n) ? ~carry_reg : carry_reg;
            end
            S_NEG_LO: begin
                alu_a   = 169'd0;
                alu_b   = {2'b0, acc_lo};
                alu_sub = 1'b1;
                alu_cin = 1'b1;
            end
            S_NEG_HI: begin
                alu_a   = 169'd0;
                alu_b   = {2'b0, acc_hi};
                alu_sub = 1'b1;
                alu_cin = ~carry_reg;
            end
            S_DIV: begin
                alu_a   = {1'b0, acc_hi, acc_lo[166]};
                alu_b   = {2'b0, div_d};
                alu_sub = 1'b1;
                alu_cin = 1'b1;
            end
            S_STORE_RES: begin
                alu_a   = 169'd0;
                alu_b   = {2'b0, acc_lo};
                alu_sub = 1'b1;
                alu_cin = 1'b1;
            end
            S_NEXT_K: begin
                alu_a   = 169'd0;
                alu_b   = {2'b0, piv_mag};
                alu_sub = 1'b1;
                alu_cin = 1'b1;
            end
            default: begin
                alu_a   = 169'd0;
                alu_b   = 169'd0;
                alu_sub = 1'b0;
                alu_cin = 1'b0;
            end
        endcase
    end

    wire [168:0] alu_b_eff = alu_sub ? ~alu_b : alu_b;
    wire [168:0] alu_res   = alu_a + alu_b_eff + {168'd0, alu_cin};

    wire [166:0] rd_mag     = m_rd_data[167] ? alu_res[166:0] : m_rd_data[166:0];
    wire         res_sign   = n_sign ^ d_sign;
    wire [167:0] res_signed = res_sign ? alu_res[167:0] : {1'b0, acc_lo};

    wire [3:0] next_j = ((j_idx + 4'd1) == k_idx) ? (j_idx + 4'd2) : (j_idx + 4'd1);
    wire [3:0] next_i = ((i_idx + 4'd1) == k_idx) ? (i_idx + 4'd2) : (i_idx + 4'd1);

    reg         m_we;
    reg [6:0]   m_wr_addr;
    reg [167:0] m_wr_data;

    always @(*) begin
        m_we      = 1'b0;
        m_wr_addr = 7'd0;
        m_wr_data = 168'd0;
        case (state)
            S_IDLE: begin
                if (in_valid) begin
                    m_we      = 1'b1;
                    m_wr_addr = 7'd0;
                    m_wr_data = {{152{in_data[15]}}, in_data};
                end
            end
            S_LOAD: begin
                if (in_valid) begin
                    m_we      = 1'b1;
                    m_wr_addr = cnt;
                    m_wr_data = {{152{in_data[15]}}, in_data};
                end
            end
            S_SWAP_RD_P: begin
                m_we      = 1'b1;
                m_wr_addr = row_k_base + {3'b0, j_idx};
                m_wr_data = m_rd_data;
            end
            S_SWAP_WR_P: begin
                m_we      = 1'b1;
                m_wr_addr = row_p_base + {3'b0, j_idx};
                m_wr_data = tmp_reg;
            end
            S_STORE_RES: begin
                m_we      = 1'b1;
                m_wr_addr = row_i_base + {3'b0, j_idx};
                m_wr_data = res_signed;
            end
            S_COL_UPDATE: begin
                m_we      = 1'b1;
                m_wr_addr = row_i_base + {3'b0, k_idx};
                m_wr_data = (i_idx == k_idx) ? d_reg : alu_res[167:0];
            end
            default: begin
                m_we      = 1'b0;
                m_wr_addr = 7'd0;
                m_wr_data = 168'd0;
            end
        endcase
    end

    integer idx;
    always @(posedge clk) begin
        if (reset) begin
            state      <= S_IDLE;
            out_valid  <= 1'b0;
            out_data   <= 16'sd0;
            d_reg      <= 168'd1;
            div_d      <= 167'd1;
            d_sign     <= 1'b0;
            piv_mag    <= 167'd0;
            piv_sign   <= 1'b0;
            aik_mag    <= 167'd0;
            aik_sign   <= 1'b0;
            mcand      <= 167'd0;
            acc_hi     <= 167'd0;
            acc_lo     <= 167'd0;
            p1_hi      <= 167'd0;
            p1_lo      <= 167'd0;
            tmp_reg    <= 168'd0;
            s1         <= 1'b0;
            s2n        <= 1'b0;
            n_sign     <= 1'b0;
            carry_reg  <= 1'b0;
            final_mode <= 1'b0;
            n_reg      <= 4'd1;
            cnt        <= 7'd0;
            k_idx      <= 4'd0;
            i_idx      <= 4'd0;
            j_idx      <= 4'd0;
            p_idx      <= 4'd0;
            row_k_base <= 7'd0;
            row_i_base <= 7'd0;
            row_p_base <= 7'd0;
            bit_cnt    <= 8'd0;
            for (idx = 0; idx < 10; idx = idx + 1) begin
                perm[idx] <= idx[3:0];
            end
        end else begin
            if (m_we) begin
                M[m_wr_addr] <= m_wr_data;
            end

            case (state)
                S_IDLE: begin
                    out_valid <= 1'b0;
                    out_data  <= 16'sd0;
                    if (in_valid) begin
                        cnt   <= 7'd1;
                        state <= S_LOAD;
                    end
                end

                S_LOAD: begin
                    if (in_valid) begin
                        cnt <= cnt + 7'd1;
                    end else begin
                        case (cnt)
                            7'd1:    n_reg <= 4'd1;
                            7'd4:    n_reg <= 4'd2;
                            7'd9:    n_reg <= 4'd3;
                            7'd16:   n_reg <= 4'd4;
                            7'd25:   n_reg <= 4'd5;
                            7'd36:   n_reg <= 4'd6;
                            7'd49:   n_reg <= 4'd7;
                            7'd64:   n_reg <= 4'd8;
                            7'd81:   n_reg <= 4'd9;
                            default: n_reg <= 4'd10;
                        endcase
                        for (idx = 0; idx < 10; idx = idx + 1) begin
                            perm[idx] <= idx[3:0];
                        end
                        d_reg      <= 168'd1;
                        div_d      <= 167'd1;
                        d_sign     <= 1'b0;
                        k_idx      <= 4'd0;
                        row_k_base <= 7'd0;
                        p_idx      <= 4'd0;
                        row_p_base <= 7'd0;
                        final_mode <= 1'b0;
                        state      <= S_PIV_FIND;
                    end
                end

                S_PIV_FIND: begin
                    if (m_rd_data != 168'd0) begin
                        if (p_idx == k_idx) begin
                            piv_sign <= m_rd_data[167];
                            piv_mag  <= rd_mag;
                            if (n_reg == 4'd1) begin
                                i_idx      <= 4'd0;
                                row_i_base <= 7'd0;
                                state      <= S_COL_UPDATE;
                            end else begin
                                if (k_idx == 4'd0) begin
                                    i_idx      <= 4'd1;
                                    row_i_base <= {3'b0, n_reg};
                                end else begin
                                    i_idx      <= 4'd0;
                                    row_i_base <= 7'd0;
                                end
                                state <= S_LOAD_AIK;
                            end
                        end else begin
                            perm[k_idx] <= perm[p_idx];
                            perm[p_idx] <= perm[k_idx];
                            j_idx       <= 4'd0;
                            state       <= S_SWAP_RD_K;
                        end
                    end else begin
                        p_idx      <= p_idx + 4'd1;
                        row_p_base <= row_p_base + {3'b0, n_reg};
                    end
                end

                S_SWAP_RD_K: begin
                    tmp_reg <= m_rd_data;
                    state   <= S_SWAP_RD_P;
                end

                S_SWAP_RD_P: begin
                    state <= S_SWAP_WR_P;
                end

                S_SWAP_WR_P: begin
                    if (j_idx == (n_reg - 4'd1)) begin
                        p_idx      <= k_idx;
                        row_p_base <= row_k_base;
                        state      <= S_PIV_FIND;
                    end else begin
                        j_idx <= j_idx + 4'd1;
                        state <= S_SWAP_RD_K;
                    end
                end

                S_LOAD_AIK: begin
                    aik_sign <= m_rd_data[167];
                    aik_mag  <= rd_mag;
                    j_idx    <= (k_idx == 4'd0) ? 4'd1 : 4'd0;
                    state    <= S_LOAD_AIJ;
                end

                S_LOAD_AIJ: begin
                    mcand   <= piv_mag;
                    acc_hi  <= 167'd0;
                    acc_lo  <= rd_mag;
                    s1      <= piv_sign ^ m_rd_data[167];
                    bit_cnt <= 8'd0;
                    state   <= S_MUL1;
                end

                S_MUL1: begin
                    acc_hi <= alu_res[167:1];
                    acc_lo <= {alu_res[0], acc_lo[166:1]};
                    if (bit_cnt == 8'd166) begin
                        state <= S_LOAD_AKJ;
                    end else begin
                        bit_cnt <= bit_cnt + 8'd1;
                    end
                end

                S_LOAD_AKJ: begin
                    p1_hi   <= acc_hi;
                    p1_lo   <= acc_lo;
                    mcand   <= aik_mag;
                    acc_hi  <= 167'd0;
                    acc_lo  <= rd_mag;
                    s2n     <= ~(aik_sign ^ m_rd_data[167]);
                    bit_cnt <= 8'd0;
                    state   <= S_MUL2;
                end

                S_MUL2: begin
                    acc_hi <= alu_res[167:1];
                    acc_lo <= {alu_res[0], acc_lo[166:1]};
                    if (bit_cnt == 8'd166) begin
                        state <= S_COMB_LO;
                    end else begin
                        bit_cnt <= bit_cnt + 8'd1;
                    end
                end

                S_COMB_LO: begin
                    acc_lo    <= alu_res[166:0];
                    carry_reg <= alu_res[167];
                    state     <= S_COMB_HI;
                end

                S_COMB_HI: begin
                    acc_hi <= alu_res[166:0];
                    if ((s1 != s2n) && alu_res[167]) begin
                        n_sign <= s2n;
                        state  <= S_NEG_LO;
                    end else begin
                        n_sign  <= s1;
                        bit_cnt <= 8'd0;
                        state   <= S_DIV;
                    end
                end

                S_NEG_LO: begin
                    acc_lo    <= alu_res[166:0];
                    carry_reg <= alu_res[167];
                    state     <= S_NEG_HI;
                end

                S_NEG_HI: begin
                    acc_hi  <= alu_res[166:0];
                    bit_cnt <= 8'd0;
                    state   <= S_DIV;
                end

                S_DIV: begin
                    if (!alu_res[168]) begin
                        acc_hi <= alu_res[166:0];
                        acc_lo <= {acc_lo[165:0], 1'b1};
                    end else begin
                        acc_hi <= {acc_hi[165:0], acc_lo[166]};
                        acc_lo <= {acc_lo[165:0], 1'b0};
                    end
                    if (bit_cnt == 8'd166) begin
                        state <= S_STORE_RES;
                    end else begin
                        bit_cnt <= bit_cnt + 8'd1;
                    end
                end

                S_STORE_RES: begin
                    if (!final_mode) begin
                        if (next_j < n_reg) begin
                            j_idx <= next_j;
                            state <= S_LOAD_AIJ;
                        end else if (next_i < n_reg) begin
                            i_idx      <= next_i;
                            row_i_base <= ((i_idx + 4'd1) == k_idx) ?
                                          (row_i_base + {2'b0, n_reg, 1'b0}) :
                                          (row_i_base + {3'b0, n_reg});
                            state      <= S_LOAD_AIK;
                        end else begin
                            i_idx      <= 4'd0;
                            row_i_base <= 7'd0;
                            state      <= S_COL_UPDATE;
                        end
                    end else begin
                        if (j_idx < (n_reg - 4'd1)) begin
                            j_idx <= j_idx + 4'd1;
                            state <= S_FINAL_LOAD;
                        end else if (i_idx < (n_reg - 4'd1)) begin
                            j_idx      <= 4'd0;
                            i_idx      <= i_idx + 4'd1;
                            row_i_base <= row_i_base + {3'b0, n_reg};
                            state      <= S_FINAL_LOAD;
                        end else begin
                            i_idx      <= 4'd0;
                            j_idx      <= 4'd0;
                            row_i_base <= 7'd0;
                            state      <= S_OUTPUT;
                        end
                    end
                end

                S_COL_UPDATE: begin
                    if (i_idx == (n_reg - 4'd1)) begin
                        state <= S_NEXT_K;
                    end else begin
                        i_idx      <= i_idx + 4'd1;
                        row_i_base <= row_i_base + {3'b0, n_reg};
                    end
                end

                S_NEXT_K: begin
                    d_reg  <= piv_sign ? alu_res[167:0] : {1'b0, piv_mag};
                    div_d  <= piv_mag;
                    d_sign <= piv_sign;
                    if (k_idx == (n_reg - 4'd1)) begin
                        final_mode <= 1'b1;
                        i_idx      <= 4'd0;
                        j_idx      <= 4'd0;
                        row_i_base <= 7'd0;
                        state      <= S_FINAL_LOAD;
                    end else begin
                        k_idx      <= k_idx + 4'd1;
                        row_k_base <= row_k_base + {3'b0, n_reg};
                        p_idx      <= k_idx + 4'd1;
                        row_p_base <= row_k_base + {3'b0, n_reg};
                        state      <= S_PIV_FIND;
                    end
                end

                S_FINAL_LOAD: begin
                    n_sign  <= m_rd_data[167];
                    acc_hi  <= {151'd0, rd_mag[166:151]};
                    acc_lo  <= {rd_mag[150:0], 16'd0};
                    bit_cnt <= 8'd0;
                    state   <= S_DIV;
                end

                S_OUTPUT: begin
                    out_valid <= 1'b1;
                    out_data  <= m_rd_data[15:0];
                    if (j_idx < (n_reg - 4'd1)) begin
                        j_idx <= j_idx + 4'd1;
                    end else if (i_idx < (n_reg - 4'd1)) begin
                        j_idx      <= 4'd0;
                        i_idx      <= i_idx + 4'd1;
                        row_i_base <= row_i_base + {3'b0, n_reg};
                    end else begin
                        state <= S_IDLE;
                    end
                end

                default: begin
                    state <= S_IDLE;
                end
            endcase
        end
    end
endmodule
