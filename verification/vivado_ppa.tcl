set dir [lindex $argv 0]
set period 10.0
set out [open [file join $dir ppa_results.csv] w]
puts $out "design,LUT,FF,BRAM,DSP,WNS_ns,Fmax_MHz"
foreach f [lsort [glob -nocomplain [file join $dir *.v]]] {
    set name [file rootname [file tail $f]]
    close_project -quiet
    create_project -in_memory -part xc7z020clg484-1
    if {[catch {read_verilog $f; synth_design -top TopModule -mode out_of_context -flatten_hierarchy full} err]} {
        puts $out "$name,SYNTH_ERROR,,,,,"
        continue
    }
    if {[llength [get_ports -quiet clk]]} { create_clock -period $period [get_ports clk] }
    opt_design -quiet; place_design -quiet; route_design -quiet
    set u [report_utilization -return_string]
    regexp {Slice LUTs\*?\s*\|\s*(\d+)} $u -> lut
    regexp {Slice Registers\s*\|\s*(\d+)} $u -> ff
    regexp {Block RAM Tile\s*\|\s*([\d.]+)} $u -> bram
    regexp {DSPs\s*\|\s*(\d+)} $u -> dsp
    set paths [get_timing_paths -quiet -max_paths 1 -group [get_clocks -quiet clk]]
    if {[llength $paths]} {
        set wns [get_property SLACK $paths]
        set fmax [format %.1f [expr {1000.0 / ($period - $wns)}]]
    } else { set wns "-"; set fmax "comb" }
    puts $out "$name,$lut,$ff,$bram,$dsp,$wns,$fmax"
    flush $out
}
close $out
