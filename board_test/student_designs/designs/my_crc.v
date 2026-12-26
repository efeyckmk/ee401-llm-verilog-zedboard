module TopModule (
    input clk,
    input reset,
    input byte_valid,
    input [7:0] byte_in,
    input last_byte,
    output reg crc_valid,
    output reg [7:0] crc_out
);

    reg [7:0] crc, next_crc;
    reg pending;
    integer i;

    always @(*) begin
        if (pending)
            next_crc = byte_in;
        else
            next_crc = crc ^ byte_in;

        for (i = 0; i < 8; i = i + 1) begin
            if (next_crc[0])
                next_crc = (next_crc >> 1) ^ 8'h8C;
            else
                next_crc = next_crc >> 1;
        end
    end

    always @(posedge clk) begin
        if (reset) begin
            crc <= 0;
            pending <= 0;
            crc_valid <= 0;
            crc_out <= 0;
        end
        else begin
            pending <= byte_valid && last_byte;

            if (pending) begin
                crc_out <= crc;
                crc_valid <= 1;
                crc <= 0;
            end

            if (byte_valid) begin
                crc <= next_crc;
                crc_valid <= 0;
            end
        end
    end
endmodule
