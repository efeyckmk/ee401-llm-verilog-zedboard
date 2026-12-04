module TopModule (
    input  wire       clk,
    input  wire       reset,
    input  wire       byte_valid,
    input  wire [7:0] byte_in,
    input  wire       last_byte,
    output reg        crc_valid,
    output reg  [7:0] crc_out
);

    reg [7:0] crc;
    reg       pending;

    reg [7:0] c;
    integer   i;

    always @* begin
        c = ((pending | crc_valid) ? 8'h00 : crc) ^ byte_in;
        for (i = 0; i < 8; i = i + 1)
            c = c[0] ? ((c >> 1) ^ 8'h8C) : (c >> 1);
    end

    always @(posedge clk) begin
        if (reset) begin
            crc       <= 8'h00;
            pending   <= 1'b0;
            crc_valid <= 1'b0;
            crc_out   <= 8'h00;
        end else begin
            pending <= byte_valid & last_byte;
            if (byte_valid)
                crc <= c;
            if (pending) begin
                crc_out   <= crc;
                crc_valid <= 1'b1;
            end else if (byte_valid) begin
                crc_valid <= 1'b0;
            end
        end
    end

endmodule
