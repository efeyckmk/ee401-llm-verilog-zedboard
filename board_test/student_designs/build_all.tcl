set here [file dirname [file normalize [info script]]]
set fh [open [file join $here expected.csv] r]; set lines [split [string trim [read $fh]] "\n"]; close $fh
file mkdir [file join $here build]
set sum [open [file join $here build summary.csv] w]
puts $sum "design,expected,DIV,clock_MHz,WNS_ns,LUT,FF,BRAM,DSP,status"; flush $sum
set tmpl {module board_top (input GCLK, input BTNC, output [7:0] LD);
    localparam [31:0] EXPECTED = 32'h@EXP@;
    wire fb, c0, clk, locked;
    MMCME2_BASE #(.CLKIN1_PERIOD(10.0), .CLKFBOUT_MULT_F(10.0), .CLKOUT0_DIVIDE_F(@DIV@.0)) mmcm (
        .CLKIN1(GCLK), .CLKFBIN(fb), .CLKFBOUT(fb), .CLKOUT0(c0), .RST(1'b0), .PWRDWN(1'b0),
        .LOCKED(locked), .CLKOUT0B(), .CLKOUT1(), .CLKOUT1B(), .CLKOUT2(), .CLKOUT2B(), .CLKOUT3(), .CLKOUT3B(),
        .CLKOUT4(), .CLKOUT5(), .CLKOUT6(), .CLKFBOUTB());
    BUFG bg (.I(c0), .O(clk));
    reg [2:0] s = 3'b111;
    always @(posedge clk) s <= {s[1:0], BTNC | ~locked};
    wire done; wire [31:0] sig;
    harness_core core (.clk(clk), .rst(s[2]), .done(done), .sig(sig));
    reg [25:0] hb = 26'd0;
    always @(posedge clk) hb <= hb + 1'b1;
    assign LD[0] = done;
    assign LD[1] = done & (sig == EXPECTED);
    assign LD[2] = done & (sig != EXPECTED);
    assign LD[3] = hb[25];
    assign LD[7:4] = done ? sig[3:0] : 4'd0;
endmodule
}
foreach line [lrange $lines 1 end] {
    lassign [split $line ","] name exp
    set out [file join $here build $name]; file mkdir $out
    set status "IMPL_FAIL"
    foreach div {10 20 40} {
        close_project -quiet
        set top [file join $out board_top.v]
        set f [open $top w]; puts $f [string map [list @EXP@ $exp @DIV@ $div] $tmpl]; close $f
        if {[catch {
            create_project -in_memory -part xc7z020clg484-1
            read_verilog [list [file join $here designs $name.v] [file join $here harness h_$name.v] $top]
            read_xdc [list [file join $here board.xdc]]
            synth_design -top board_top
            opt_design; place_design; route_design
        } err]} { puts "ERROR $name DIV=$div: $err"; set status "IMPL_FAIL"; break }
        set wns [get_property SLACK [get_timing_paths -max_paths 1 -setup]]
        set u [report_utilization -return_string]
        set lut ""; set ff ""; set bram ""; set dsp ""
        regexp {Slice LUTs\*?\s*\|\s*(\d+)} $u -> lut
        regexp {Slice Registers\s*\|\s*(\d+)} $u -> ff
        regexp {Block RAM Tile\s*\|\s*([\d.]+)} $u -> bram
        regexp {DSPs\s*\|\s*(\d+)} $u -> dsp
        if {$wns >= 0 || $div == 40} {
            report_timing_summary -file [file join $out timing.rpt]
            report_utilization -hierarchical -file [file join $out util.rpt]
            write_bitstream -force [file join $out $name.bit]
            set status [expr {$wns >= 0 ? "OK" : "TIMING_FAIL"}]
            break
        }
        puts "INFO $name: WNS=$wns at DIV=$div, retrying slower"
    }
    if {$status eq "IMPL_FAIL"} {
        puts $sum "$name,$exp,,,,,,,,IMPL_FAIL"
    } else {
        puts $sum "$name,$exp,$div,[expr {1000/$div}],$wns,$lut,$ff,$bram,$dsp,$status"
    }
    flush $sum
    puts "=== $name: $status ([expr {1000/$div}] MHz) ==="
}
close $sum
close_project -quiet
puts "BITTI: build/summary.csv"
