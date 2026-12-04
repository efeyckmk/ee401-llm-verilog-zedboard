module TopModule (
    input  wire       clk,
    input  wire       reset,
    input  wire       byte_valid,
    input  wire [7:0] byte_in,
    input  wire       last_byte,
    output reg        crc_valid,
    output reg  [7:0] crc_out
);

    localparam IDLE    = 2'b00;
    localparam RECEIVE = 2'b01;
    localparam REPORT  = 2'b10;

    reg [1:0] state;
    reg [7:0] crc_reg;

    function [7:0] crc8_update;
        input [7:0] crc;
        input [7:0] data;

        reg [7:0] temp;
        integer i;

        begin
            temp = crc ^ data;

            for (i = 0; i < 8; i = i + 1) begin
                if (temp[0])
                    temp = (temp >> 1) ^ 8'h8C;
                else
                    temp = temp >> 1;
            end

            crc8_update = temp;
        end
    endfunction

    always @(posedge clk) begin
        if (reset) begin
            state     <= IDLE;
            crc_reg   <= 8'h00;
            crc_out   <= 8'h00;
            crc_valid <= 1'b0;
        end
        else begin
            case (state)

                IDLE: begin
                    if (byte_valid) begin
                        crc_reg   <= crc8_update(8'h00, byte_in);
                        crc_valid <= 1'b0;

                        if (last_byte)
                            state <= REPORT;
                        else
                            state <= RECEIVE;
                    end
                end

                RECEIVE: begin
                    crc_valid <= 1'b0;

                    if (byte_valid) begin
                        crc_reg <= crc8_update(crc_reg, byte_in);

                        if (last_byte)
                            state <= REPORT;
                    end
                end

                REPORT: begin
                    crc_out   <= crc_reg;
                    crc_valid <= 1'b1;

                    if (byte_valid) begin
                        crc_reg <= crc8_update(8'h00, byte_in);

                        if (last_byte)
                            state <= REPORT;
                        else
                            state <= RECEIVE;
                    end
                    else begin
                        state <= IDLE;
                    end
                end

                default: begin
                    state     <= IDLE;
                    crc_reg   <= 8'h00;
                    crc_out   <= 8'h00;
                    crc_valid <= 1'b0;
                end

            endcase
        end
    end

endmodule
