module TopModule (
    input            clk,
    input            reset,
    input            byte_valid,
    input      [7:0] byte_in,
    input            last_byte,
    output reg       crc_valid,
    output reg [7:0] crc_out
);
    reg [7:0] crc;
    reg       pending;
    reg       in_msg;

    wire [7:0] d    = ({8{in_msg}} & crc) ^ byte_in;
    wire       t41  = d[4] ^ d[1];
    wire       t52  = d[5] ^ d[2];
    wire       t60  = d[6] ^ d[0];
    wire       t73  = d[7] ^ d[3];
    wire       t76  = d[7] ^ d[6];
    wire       t630 = t60  ^ d[3];
    wire       c4   = t41  ^ d[0];

    wire [7:0] crc_next;
    assign crc_next[0] = t52  ^ d[4];
    assign crc_next[1] = t630 ^ d[5];
    assign crc_next[2] = c4   ^ t76;
    assign crc_next[3] = c4   ^ d[7];
    assign crc_next[4] = c4;
    assign crc_next[5] = t52  ^ d[1];
    assign crc_next[6] = t630 ^ d[2];
    assign crc_next[7] = t41  ^ t73;

    always @(posedge clk) begin
        if (reset) begin
            crc       <= 8'h00;
            crc_out   <= 8'h00;
            crc_valid <= 1'b0;
            pending   <= 1'b0;
            in_msg    <= 1'b0;
        end else begin
            pending   <= byte_valid & last_byte;
            crc_valid <= pending | (crc_valid & ~byte_valid & ~in_msg);
            if (pending) begin
                crc_out <= crc;
            end
            if (byte_valid) begin
                crc    <= crc_next;
                in_msg <= ~last_byte;
            end
        end
    end
endmodule
