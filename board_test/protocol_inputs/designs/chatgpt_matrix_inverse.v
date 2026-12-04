module TopModule (
    input  wire                     clk,
    input  wire                     reset,
    input  wire                     in_valid,
    input  wire signed [15:0]       in_data,
    output wire                     out_valid,
    output wire signed [15:0]       out_data
);

    localparam W  = 168;
    localparam RW = 151;
    localparam PW = 2 * W;

    localparam [4:0]
        S_RECV       = 5'd0,
        S_INIT       = 5'd1,
        S_SCAN       = 5'd2,
        S_CHECK      = 5'd3,
        S_ROW        = 5'd4,
        S_FACTOR     = 5'd5,
        S_READ_A     = 5'd6,
        S_CAPTURE_A  = 5'd7,
        S_MUL1       = 5'd8,
        S_MUL2       = 5'd9,
        S_NUM        = 5'd10,
        S_ABS        = 5'd11,
        S_DIV        = 5'd12,
        S_WRITE      = 5'd13,
        S_CONV_READ  = 5'd14,
        S_CONV_LOAD  = 5'd15,
        S_CONV_DIV   = 5'd16,
        S_CONV_WRITE = 5'd17,
        S_PREFETCH   = 5'd18,
        S_OUT        = 5'd19;

    reg [4:0] state;

    reg [W-1:0]  left_mem  [0:99];
    reg [RW-1:0] right_mem [0:99];

    reg [6:0] row_map [0:9];
    reg [9:0] used_rows;

    reg [6:0] count;
    reg [3:0] n;
    reg [3:0] k;

    reg [6:0] init_idx;
    reg [3:0] init_row;
    reg [3:0] init_col;

    reg [3:0] scan_row;
    reg [6:0] scan_base;

    reg [6:0] pivot_base;
    reg [3:0] work_row;
    reg [6:0] work_base;

    reg [3:0] col;
    reg       right_side;

    reg [6:0] conv_idx;
    reg [3:0] out_row;
    reg [3:0] out_col;

    reg [W-1:0] pivot_mag;
    reg         pivot_sign;

    reg [W-1:0] prev_mag;
    reg         prev_sign;

    reg [W-1:0] factor_mag;
    reg         factor_sign;

    reg [W-1:0] mul_operand;
    reg [PW-1:0] mul_reg;
    reg [PW-1:0] product1;

    reg product1_sign;
    reg product2_sign;
    reg div_negative;

    reg [W-1:0] div_rem;
    reg [8:0] bit_count;

    reg mem_re;
    reg mem_we;
    reg mem_side;
    reg [6:0] mem_addr;
    reg [W-1:0] mem_wdata;
    reg [W-1:0] mem_rdata;

    wire [W-1:0] read_mag;
    wire [W-1:0] quotient_word;

    assign read_mag =
        mem_rdata[W-1] ? -mem_rdata : mem_rdata;

    assign quotient_word =
        div_negative ? -mul_reg[W-1:0] :
                         mul_reg[W-1:0];

    wire div_mode;

    assign div_mode =
        (state == S_DIV) || (state == S_CONV_DIV);

    wire [W:0] alu_a;
    wire [W:0] alu_b;
    wire [W:0] alu_result;

    assign alu_a =
        div_mode ? {div_rem, mul_reg[PW-1]} :
                   {1'b0, mul_reg[PW-1:W]};

    assign alu_b =
        div_mode   ? {1'b0, prev_mag} :
        mul_reg[0] ? {1'b0, mul_operand} :
                     {(W+1){1'b0}};

    assign alu_result =
        alu_a + (alu_b ^ {(W+1){div_mode}}) + div_mode;

    wire [PW-1:0] mul_step;
    wire          div_bit;
    wire [PW-1:0] div_step;
    wire [W-1:0]  rem_step;

    assign mul_step =
        {alu_result, mul_reg[W-1:1]};

    assign div_bit = !alu_result[W];

    assign div_step =
        {mul_reg[PW-2:0], div_bit};

    assign rem_step =
        div_bit ? alu_result[W-1:0] :
                  {div_rem[W-2:0], mul_reg[PW-1]};

    wire wide_sub;
    wire [PW-1:0] wide_a;
    wire [PW-1:0] wide_result;

    assign wide_sub =
        (state == S_ABS) ||
        (product1_sign == product2_sign);

    assign wide_a =
        (state == S_ABS) ? {PW{1'b0}} : product1;

    assign wide_result =
        wide_a + (mul_reg ^ {PW{wide_sub}}) + wide_sub;

    assign out_valid = (state == S_OUT);

    assign out_data =
        out_valid ? $signed(mem_rdata[15:0]) : 16'sd0;

    always @* begin
        mem_re    = 1'b0;
        mem_we    = 1'b0;
        mem_side  = 1'b0;
        mem_addr  = 7'd0;
        mem_wdata = {W{1'b0}};

        if (!reset) begin
            case (state)

                S_RECV: begin
                    if (in_valid) begin
                        mem_we    = 1'b1;
                        mem_addr  = count;
                        mem_wdata =
                            {{(W-16){in_data[15]}}, in_data};
                    end
                end

                S_INIT: begin
                    mem_we    = 1'b1;
                    mem_side  = 1'b1;
                    mem_addr  = init_idx;
                    mem_wdata =
                        {{(W-1){1'b0}}, (init_row == init_col)};
                end

                S_SCAN: begin
                    if (scan_row < n) begin
                        if (!used_rows[scan_row]) begin
                            mem_re   = 1'b1;
                            mem_addr = scan_base + k;
                        end
                    end
                end

                S_ROW: begin
                    if ((work_row < n) &&
                        (work_base != pivot_base)) begin
                        mem_re   = 1'b1;
                        mem_addr = work_base + k;
                    end
                end

                S_READ_A: begin
                    mem_re   = 1'b1;
                    mem_side = right_side;
                    mem_addr = work_base + col;
                end

                S_CAPTURE_A: begin
                    mem_re   = 1'b1;
                    mem_side = right_side;
                    mem_addr = pivot_base + col;
                end

                S_WRITE: begin
                    mem_we    = 1'b1;
                    mem_side  = right_side;
                    mem_addr  = work_base + col;
                    mem_wdata = quotient_word;
                end

                S_CONV_READ: begin
                    mem_re   = 1'b1;
                    mem_side = 1'b1;
                    mem_addr = conv_idx;
                end

                S_CONV_WRITE: begin
                    mem_we    = 1'b1;
                    mem_side  = 1'b1;
                    mem_addr  = conv_idx;
                    mem_wdata = quotient_word;
                end

                S_PREFETCH: begin
                    mem_re   = 1'b1;
                    mem_side = 1'b1;
                    mem_addr = row_map[0];
                end

                S_OUT: begin
                    mem_side = 1'b1;

                    if (out_col != n - 1'b1) begin
                        mem_re   = 1'b1;
                        mem_addr =
                            row_map[out_row] + out_col + 7'd1;
                    end
                    else if (out_row != n - 1'b1) begin
                        mem_re   = 1'b1;
                        mem_addr = row_map[out_row + 1'b1];
                    end
                end

                default: begin
                end

            endcase
        end
    end

    always @(posedge clk) begin
        if (mem_we && !mem_side)
            left_mem[mem_addr] <= mem_wdata;

        if (mem_we && mem_side)
            right_mem[mem_addr] <= mem_wdata[RW-1:0];

        if (reset) begin
            mem_rdata <= {W{1'b0}};
        end
        else if (mem_re) begin
            if (mem_side)
                mem_rdata <=
                    {{(W-RW){right_mem[mem_addr][RW-1]}},
                     right_mem[mem_addr]};
            else
                mem_rdata <= left_mem[mem_addr];
        end
    end

    always @(posedge clk) begin
        if (!reset && state == S_CHECK &&
            mem_rdata != {W{1'b0}})
            row_map[k] <= scan_base;
    end

    always @(posedge clk) begin
        if (reset) begin
            state         <= S_RECV;

            count         <= 7'd0;
            n             <= 4'd0;
            k             <= 4'd0;

            used_rows     <= 10'd0;

            init_idx      <= 7'd0;
            init_row      <= 4'd0;
            init_col      <= 4'd0;

            scan_row      <= 4'd0;
            scan_base     <= 7'd0;
            pivot_base    <= 7'd0;

            work_row      <= 4'd0;
            work_base     <= 7'd0;

            col           <= 4'd0;
            right_side    <= 1'b0;

            conv_idx      <= 7'd0;
            out_row       <= 4'd0;
            out_col       <= 4'd0;

            pivot_mag     <= {W{1'b0}};
            pivot_sign    <= 1'b0;

            prev_mag      <= {{(W-1){1'b0}}, 1'b1};
            prev_sign     <= 1'b0;

            factor_mag    <= {W{1'b0}};
            factor_sign   <= 1'b0;

            mul_operand   <= {W{1'b0}};
            mul_reg       <= {PW{1'b0}};
            product1      <= {PW{1'b0}};

            product1_sign <= 1'b0;
            product2_sign <= 1'b0;
            div_negative  <= 1'b0;

            div_rem       <= {W{1'b0}};
            bit_count     <= 9'd0;
        end
        else begin
            case (state)

                S_RECV: begin
                    if (in_valid) begin
                        count <= count + 7'd1;
                    end
                    else if (count != 7'd0) begin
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
                            default: n <= 4'd1;
                        endcase

                        init_idx  <= 7'd0;
                        init_row  <= 4'd0;
                        init_col  <= 4'd0;

                        k         <= 4'd0;
                        used_rows <= 10'd0;

                        prev_mag  <= {{(W-1){1'b0}}, 1'b1};
                        prev_sign <= 1'b0;

                        state     <= S_INIT;
                    end
                end

                S_INIT: begin
                    if (init_idx == count - 7'd1) begin
                        scan_row  <= 4'd0;
                        scan_base <= 7'd0;
                        state     <= S_SCAN;
                    end
                    else begin
                        init_idx <= init_idx + 7'd1;

                        if (init_col == n - 1'b1) begin
                            init_col <= 4'd0;
                            init_row <= init_row + 4'd1;
                        end
                        else begin
                            init_col <= init_col + 4'd1;
                        end
                    end
                end

                S_SCAN: begin
                    if (scan_row < n) begin
                        if (used_rows[scan_row]) begin
                            scan_row  <= scan_row + 4'd1;
                            scan_base <= scan_base + n;
                        end
                        else begin
                            state <= S_CHECK;
                        end
                    end
                end

                S_CHECK: begin
                    if (mem_rdata != {W{1'b0}}) begin
                        pivot_mag           <= read_mag;
                        pivot_sign          <= mem_rdata[W-1];
                        pivot_base          <= scan_base;
                        used_rows[scan_row] <= 1'b1;

                        work_row            <= 4'd0;
                        work_base           <= 7'd0;

                        state               <= S_ROW;
                    end
                    else begin
                        scan_row  <= scan_row + 4'd1;
                        scan_base <= scan_base + n;
                        state     <= S_SCAN;
                    end
                end

                S_ROW: begin
                    if (work_row == n) begin
                        prev_mag  <= pivot_mag;
                        prev_sign <= pivot_sign;

                        if (k == n - 1'b1) begin
                            conv_idx <= 7'd0;
                            state    <= S_CONV_READ;
                        end
                        else begin
                            k         <= k + 4'd1;
                            scan_row  <= 4'd0;
                            scan_base <= 7'd0;
                            state     <= S_SCAN;
                        end
                    end
                    else if (work_base == pivot_base) begin
                        work_row  <= work_row + 4'd1;
                        work_base <= work_base + n;
                    end
                    else begin
                        state <= S_FACTOR;
                    end
                end

                S_FACTOR: begin
                    factor_mag  <= read_mag;
                    factor_sign <= mem_rdata[W-1];

                    if (k == n - 1'b1) begin
                        col        <= 4'd0;
                        right_side <= 1'b1;
                    end
                    else begin
                        col        <= k + 4'd1;
                        right_side <= 1'b0;
                    end

                    state <= S_READ_A;
                end

                S_READ_A: begin
                    state <= S_CAPTURE_A;
                end

                S_CAPTURE_A: begin
                    mul_reg       <= {{W{1'b0}}, read_mag};
                    mul_operand   <= pivot_mag;
                    product1_sign <= mem_rdata[W-1] ^ pivot_sign;

                    bit_count     <= W - 1;
                    state         <= S_MUL1;
                end

                S_MUL1: begin
                    if (bit_count == 9'd0) begin
                        product1      <= mul_step;

                        mul_reg       <= {{W{1'b0}}, read_mag};
                        mul_operand   <= factor_mag;
                        product2_sign <=
                            mem_rdata[W-1] ^ factor_sign;

                        if (factor_mag == {W{1'b0}} ||
                            mem_rdata == {W{1'b0}}) begin
                            mul_reg <= {PW{1'b0}};
                            state   <= S_NUM;
                        end
                        else begin
                            bit_count <= W - 1;
                            state     <= S_MUL2;
                        end
                    end
                    else begin
                        mul_reg   <= mul_step;
                        bit_count <= bit_count - 9'd1;
                    end
                end

                S_MUL2: begin
                    mul_reg <= mul_step;

                    if (bit_count == 9'd0) begin
                        state <= S_NUM;
                    end
                    else begin
                        bit_count <= bit_count - 9'd1;
                    end
                end

                S_NUM: begin
                    mul_reg      <= wide_result;
                    div_negative <= product1_sign ^
                                    prev_sign ^
                                    wide_result[PW-1];

                    div_rem      <= {W{1'b0}};
                    bit_count    <= PW - 1;

                    if (wide_result[PW-1]) begin
                        state <= S_ABS;
                    end
                    else if (prev_mag ==
                             {{(W-1){1'b0}}, 1'b1} ||
                             wide_result == {PW{1'b0}}) begin
                        state <= S_WRITE;
                    end
                    else begin
                        state <= S_DIV;
                    end
                end

                S_ABS: begin
                    mul_reg <= wide_result;

                    if (prev_mag == {{(W-1){1'b0}}, 1'b1})
                        state <= S_WRITE;
                    else
                        state <= S_DIV;
                end

                S_DIV: begin
                    mul_reg <= div_step;
                    div_rem <= rem_step;

                    if (bit_count == 9'd0) begin
                        state <= S_WRITE;
                    end
                    else begin
                        bit_count <= bit_count - 9'd1;
                    end
                end

                S_WRITE: begin
                    if (col == n - 1'b1) begin
                        if (!right_side) begin
                            col        <= 4'd0;
                            right_side <= 1'b1;
                            state      <= S_READ_A;
                        end
                        else begin
                            work_row  <= work_row + 4'd1;
                            work_base <= work_base + n;
                            state     <= S_ROW;
                        end
                    end
                    else begin
                        col   <= col + 4'd1;
                        state <= S_READ_A;
                    end
                end

                S_CONV_READ: begin
                    state <= S_CONV_LOAD;
                end

                S_CONV_LOAD: begin
                    mul_reg <=
                        {{(W-16){1'b0}}, read_mag, 16'b0};

                    div_negative <= mem_rdata[W-1] ^ prev_sign;
                    div_rem      <= {W{1'b0}};
                    bit_count    <= PW - 1;

                    if (prev_mag == {{(W-1){1'b0}}, 1'b1} ||
                        mem_rdata == {W{1'b0}})
                        state <= S_CONV_WRITE;
                    else
                        state <= S_CONV_DIV;
                end

                S_CONV_DIV: begin
                    mul_reg <= div_step;
                    div_rem <= rem_step;

                    if (bit_count == 9'd0) begin
                        state <= S_CONV_WRITE;
                    end
                    else begin
                        bit_count <= bit_count - 9'd1;
                    end
                end

                S_CONV_WRITE: begin
                    if (conv_idx == count - 7'd1) begin
                        out_row <= 4'd0;
                        out_col <= 4'd0;
                        state   <= S_PREFETCH;
                    end
                    else begin
                        conv_idx <= conv_idx + 7'd1;
                        state    <= S_CONV_READ;
                    end
                end

                S_PREFETCH: begin
                    state <= S_OUT;
                end

                S_OUT: begin
                    if (out_col == n - 1'b1) begin
                        out_col <= 4'd0;

                        if (out_row == n - 1'b1) begin
                            out_row <= 4'd0;
                            count   <= 7'd0;
                            state   <= S_RECV;
                        end
                        else begin
                            out_row <= out_row + 4'd1;
                        end
                    end
                    else begin
                        out_col <= out_col + 4'd1;
                    end
                end

                default: begin
                    count <= 7'd0;
                    state <= S_RECV;
                end

            endcase
        end
    end

endmodule