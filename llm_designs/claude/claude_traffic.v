module TopModule (
    input  clk,
    input  reset,
    input  east_sensor,
    input  west_sensor,
    input  north_sensor,
    input  south_sensor,
    input  emergency,
    output east_green,
    output west_green,
    output north_green,
    output south_green,
    output east_yellow,
    output west_yellow,
    output north_yellow,
    output south_yellow,
    output east_red,
    output west_red,
    output north_red,
    output south_red
);

    reg ewg, ewy, nsg, nsy, flag;
    reg [4:0] cnt;

    wire eww   = east_sensor | west_sensor;
    wire nsw   = north_sensor | south_sensor;
    wire cE    = nsw & ~eww;
    wire cN    = eww & ~nsw;
    wire ar    = ~(ewg | ewy | nsg | nsy);
    wire green = ewg | nsg;
    wire condP = ewg ? cE : cN;

    wire ge7    = cnt[4] | cnt[3] | (cnt[2] & cnt[1] & cnt[0]);
    wire gexit  = (cnt[4] & cnt[1] & cnt[0]) | (ge7 & (condP | flag));
    wire yexit  = cnt[1];
    wire arexit = cnt[2];
    wire trans  = (green & gexit) | ((ewy | nsy) & yexit) | (ar & arexit);

    always @(posedge clk) begin
        if (reset) begin
            ewg  <= 1'b1;
            ewy  <= 1'b0;
            nsg  <= 1'b0;
            nsy  <= 1'b0;
            cnt  <= 5'd0;
            flag <= 1'b0;
        end else if (emergency & ~ar) begin
            ewg  <= 1'b0;
            ewy  <= 1'b0;
            nsg  <= 1'b0;
            nsy  <= 1'b0;
            cnt  <= 5'd0;
            flag <= 1'b0;
        end else begin
            ewg  <= (ewg & ~gexit) | (nsy & yexit & ~cE) | (ar & arexit);
            ewy  <= (ewg & gexit) | (ewy & ~yexit) | (nsy & yexit & cE);
            nsg  <= (nsg & ~gexit) | (ewy & yexit & ~cN);
            nsy  <= (nsg & gexit) | (nsy & ~yexit) | (ewy & yexit & cN);
            cnt  <= trans ? 5'd0 : cnt + 5'd1;
            flag <= green & ~gexit & (flag | condP);
        end
    end

    assign east_green   = ewg;
    assign west_green   = ewg;
    assign north_green  = nsg;
    assign south_green  = nsg;
    assign east_yellow  = ewy;
    assign west_yellow  = ewy;
    assign north_yellow = nsy;
    assign south_yellow = nsy;
    assign east_red     = ~(ewg | ewy);
    assign west_red     = ~(ewg | ewy);
    assign north_red    = ~(nsg | nsy);
    assign south_red    = ~(nsg | nsy);

endmodule
