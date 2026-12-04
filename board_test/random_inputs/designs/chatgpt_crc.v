module TopModule (
    input  wire       clk,
    input  wire       reset,
    input  wire       byte_valid,
    input  wire [7:0] byte_in,
    input  wire       last_byte,
    output reg        crc_valid,
    output reg  [7:0] crc_out
);

    reg [7:0] crc_reg;
    reg       pending;
    reg       clear_valid;

    wire [7:0] x;
    wire [7:0] crc_next;
    wire a, b, c, d, e, f;

    assign x = byte_in ^ (crc_reg & {8{~pending}});

    assign a = x[0] ^ x[3] ^ x[6];
    assign b = x[1] ^ x[4];
    assign c = x[2] ^ x[5];
    assign d = x[0] ^ b;
    assign e = b ^ x[7];
    assign f = d ^ x[7];

    assign crc_next[0] = c ^ x[4];
    assign crc_next[1] = a ^ x[5];
    assign crc_next[2] = f ^ x[6];
    assign crc_next[3] = f;
    assign crc_next[4] = d;
    assign crc_next[5] = c ^ x[1];
    assign crc_next[6] = a ^ x[2];
    assign crc_next[7] = e ^ x[3];

    always @(posedge clk) begin
        if (reset) begin
            crc_reg     <= 8'h00;
            crc_out     <= 8'h00;
            crc_valid   <= 1'b0;
            pending     <= 1'b0;
            clear_valid <= 1'b0;
        end else begin
            pending     <= byte_valid & last_byte;
            clear_valid <= pending & byte_valid;

            if (byte_valid)
                crc_reg <= crc_next;
            else if (pending)
                crc_reg <= 8'h00;

            if (pending) begin
                crc_out   <= crc_reg;
                crc_valid <= 1'b1;
            end else if (byte_valid || clear_valid) begin
                crc_valid <= 1'b0;
            end
        end
    end

endmodule
