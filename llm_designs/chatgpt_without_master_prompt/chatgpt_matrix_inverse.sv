module matrix_inverse (
    input  logic               clk,
    input  logic               reset,
    input  logic               in_valid,
    input  logic signed [15:0] in_data,
    output logic               out_valid,
    output logic signed [15:0] out_data
);
    localparam int W  = 192;
    localparam int DW = 2*W + 1;

    typedef enum logic [3:0] {
        IDLE, RECEIVE, INIT, FIND_PIVOT, LOAD_PIVOT,
        CELL, DIVIDE, ADVANCE, CLEAR_COLUMN,
        OUT_CALC, OUT_ADVANCE, EMIT
    } state_t;
    state_t state;

    logic signed [15:0] raw [0:99];
    logic signed [W-1:0] m [0:9][0:19];
    logic signed [15:0] result [0:9][0:9];
    logic [6:0] count, init_index;
    logic [3:0] n, k, r, p;
    logic [4:0] c;
    logic signed [W-1:0] pivot, previous;

    // Shared restoring divider. div_work initially holds |numerator|;
    // each iteration shifts in one quotient bit from the LSB side.
    logic [DW-1:0] div_work, div_rem, div_den;
    logic [8:0] div_count;
    logic div_negative, div_is_output;
    logic [DW:0] trial, trial_minus;
    logic ge;
    logic [DW-1:0] next_work, next_rem;
    logic signed [DW-1:0] signed_quotient;

    logic signed [2*W-1:0] prod_a, prod_b;
    logic signed [DW-1:0] update_num, previous_ext, output_num;

    function automatic logic [DW-1:0] magnitude(
        input logic signed [DW-1:0] x
    );
        magnitude = x[DW-1] ? $unsigned(-x) : $unsigned(x);
    endfunction

    // The operands remain unchanged until the corresponding division ends.
    assign prod_a = pivot * m[r][c];
    assign prod_b = m[r][k] * m[k][c];
    assign update_num = $signed(prod_a) - $signed(prod_b);
    assign previous_ext = previous;

    // Guard the variable right-half index outside the output phase.
    always_comb begin
        output_num = '0;
        if (state == OUT_CALC)
            output_num = $signed(m[r][{1'b0,n}+c]) <<< 16;
    end

    assign trial = {div_rem, div_work[DW-1]};
    assign ge = (trial >= {1'b0,div_den});
    assign trial_minus = trial - {1'b0,div_den};
    assign next_rem = ge ? trial_minus[DW-1:0] : trial[DW-1:0];
    assign next_work = {div_work[DW-2:0], ge};
    assign signed_quotient = div_negative ? -$signed(next_work)
                                         :  $signed(next_work);

    always_ff @(posedge clk) begin
        if (reset) begin
            state <= IDLE;
            out_valid <= 1'b0;
            out_data <= '0;
            count <= '0;
            init_index <= '0;
            n <= '0;
            k <= '0;
            r <= '0;
            p <= '0;
            c <= '0;
            pivot <= '0;
            previous <= '0;
            div_work <= '0;
            div_rem <= '0;
            div_den <= '0;
            div_count <= '0;
            div_negative <= 1'b0;
            div_is_output <= 1'b0;
            for (int i=0; i<100; i++) raw[i] <= '0;
            for (int i=0; i<10; i++) begin
                for (int j=0; j<20; j++) m[i][j] <= '0;
                for (int j=0; j<10; j++) result[i][j] <= '0;
            end
        end else begin
            out_valid <= 1'b0;
            out_data <= '0;
            case (state)
                IDLE: begin
                    if (in_valid) begin
                        raw[0] <= in_data;
                        count <= 7'd1;
                        state <= RECEIVE;
                    end
                end

                RECEIVE: begin
                    if (in_valid) begin
                        // Valid transactions never exceed 100 elements.
                        if (count < 7'd100) begin
                            raw[count] <= in_data;
                            count <= count + 1'b1;
                        end
                    end else begin
                        r <= '0;
                        c <= '0;
                        k <= '0;
                        p <= '0;
                        init_index <= '0;
                        previous <= 192'sd1;
                        state <= INIT;
                        case (count)
                            7'd1:   n <= 4'd1;
                            7'd4:   n <= 4'd2;
                            7'd9:   n <= 4'd3;
                            7'd16:  n <= 4'd4;
                            7'd25:  n <= 4'd5;
                            7'd36:  n <= 4'd6;
                            7'd49:  n <= 4'd7;
                            7'd64:  n <= 4'd8;
                            7'd81:  n <= 4'd9;
                            7'd100: n <= 4'd10;
                            default: begin
                                n <= '0;
                                state <= IDLE;
                            end
                        endcase
                    end
                end

                INIT: begin
                    // Build [B | I]. Right half starts at column n.
                    if (c < n) begin
                        m[r][c] <= {{(W-16){raw[init_index][15]}},
                                     raw[init_index]};
                        init_index <= init_index + 1'b1;
                    end else begin
                        m[r][c] <= (c == ({1'b0,n}+{1'b0,r}))
                                  ? 192'sd1 : 192'sd0;
                    end
                    if (c == (2*n-1)) begin
                        c <= '0;
                        if (r == n-1) begin
                            r <= '0;
                            p <= '0;
                            state <= FIND_PIVOT;
                        end else r <= r + 1'b1;
                    end else c <= c + 1'b1;
                end

                FIND_PIVOT: begin
                    if (m[p][k] != 0) begin
                        if (p != k) begin
                            // Swap complete augmented rows atomically.
                            for (int j=0; j<20; j++) begin
                                m[k][j] <= m[p][j];
                                m[p][j] <= m[k][j];
                            end
                        end
                        state <= LOAD_PIVOT;
                    end else if (p == n-1) begin
                        // Unreachable for legal (invertible) input.
                        state <= IDLE;
                    end else p <= p + 1'b1;
                end

                LOAD_PIVOT: begin
                    pivot <= m[k][k];
                    r <= '0;
                    c <= '0;
                    state <= CELL;
                end

                CELL: begin
                    if ((r == k) || (c == k)) begin
                        state <= ADVANCE;
                    end else begin
                        // Exact quotient: (pivot*m[r][c]-m[r][k]*m[k][c])/previous.
                        div_work <= magnitude(update_num);
                        div_den <= magnitude(previous_ext);
                        div_rem <= '0;
                        div_count <= 9'd385;
                        div_negative <= update_num[DW-1] ^ previous_ext[DW-1];
                        div_is_output <= 1'b0;
                        state <= DIVIDE;
                    end
                end

                DIVIDE: begin
                    div_work <= next_work;
                    div_rem <= next_rem;
                    if (div_count == 1) begin
                        if (div_is_output) begin
                            result[r][c] <= signed_quotient[15:0];
                            state <= OUT_ADVANCE;
                        end else begin
                            // next_rem is exactly zero during elimination.
                            m[r][c] <= signed_quotient[W-1:0];
                            state <= ADVANCE;
                        end
                    end else div_count <= div_count - 1'b1;
                end

                ADVANCE: begin
                    if (c == (2*n-1)) begin
                        c <= '0;
                        if (r == n-1) begin
                            r <= '0;
                            state <= CLEAR_COLUMN;
                        end else r <= r + 1'b1;
                    end else c <= c + 1'b1;
                    if (!((c == (2*n-1)) && (r == n-1)))
                        state <= CELL;
                end

                CLEAR_COLUMN: begin
                    // Keep the pivot column intact until every update is done.
                    for (int i=0; i<10; i++) begin
                        if ((i < n) && (i != k)) m[i][k] <= '0;
                    end
                    previous <= pivot;
                    r <= '0;
                    c <= '0;
                    if (k == n-1) begin
                        state <= OUT_CALC;
                    end else begin
                        k <= k + 1'b1;
                        p <= k + 1'b1;
                        state <= FIND_PIVOT;
                    end
                end

                OUT_CALC: begin
                    // Sole non-exact division. Magnitudes then sign restoration
                    // produce truncation toward zero for either denominator sign.
                    div_work <= magnitude(output_num);
                    div_den <= magnitude(previous_ext);
                    div_rem <= '0;
                    div_count <= 9'd385;
                    div_negative <= output_num[DW-1] ^ previous_ext[DW-1];
                    div_is_output <= 1'b1;
                    state <= DIVIDE;
                end

                OUT_ADVANCE: begin
                    if (c == n-1) begin
                        c <= '0;
                        if (r == n-1) begin
                            r <= '0;
                            state <= EMIT;
                        end else begin
                            r <= r + 1'b1;
                            state <= OUT_CALC;
                        end
                    end else begin
                        c <= c + 1'b1;
                        state <= OUT_CALC;
                    end
                end

                EMIT: begin
                    out_valid <= 1'b1;
                    out_data <= result[r][c];
                    if (c == n-1) begin
                        c <= '0;
                        if (r == n-1) begin
                            r <= '0;
                            state <= IDLE;
                        end else r <= r + 1'b1;
                    end else c <= c + 1'b1;
                end

                default: state <= IDLE;
            endcase
        end
    end
endmodule
