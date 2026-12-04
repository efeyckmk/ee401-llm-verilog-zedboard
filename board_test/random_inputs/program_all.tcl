set here [file dirname [file normalize [info script]]]
set fh [open [file join $here build summary.csv] r]; set lines [split [string trim [read $fh]] "\n"]; close $fh
set res [open [file join $here board_results.csv] w]
puts $res "design,clock_MHz,expected,result"; flush $res
open_hw_manager
connect_hw_server
open_hw_target
set dev [lindex [get_hw_devices xc7z020*] 0]
current_hw_device $dev
foreach line [lrange $lines 1 end] {
    set c [split $line ","]
    set name [lindex $c 0]; set exp [lindex $c 1]; set mhz [lindex $c 3]; set st [lindex $c 9]
    set bit [file join $here build $name $name.bit]
    if {![file exists $bit]} { puts $res "$name,,$exp,NOT_BUILT ($st)"; flush $res; continue }
    set_property PROGRAM.FILE $bit $dev
    program_hw_devices $dev
    after 1000
    scan [string index $exp end] %x nib
    set pat ""
    foreach b {3 2 1 0} { append pat [expr {($nib >> $b) & 1}] }
    puts ""
    puts "############################################################"
    puts "  $name  yuklendi ($mhz MHz)"
    puts "  LD0 yanik olmali (bitti). LD1 yanik = PASS, LD2 yanik = FAIL"
    puts "  Ek kontrol: LD7 LD6 LD5 LD4 = $pat olmali (1 = yanik)"
    puts "############################################################"
    puts -nonewline "  Sonuc? p = PASS, f = FAIL, x = LED'ler garip / bitmedi : "
    flush stdout
    set a [string tolower [string trim [gets stdin]]]
    switch -- $a { p { set r PASS } f { set r FAIL } default { set r UNCLEAR } }
    puts $res "$name,$mhz,$exp,$r"; flush $res
}
close $res
puts "BITTI: board_results.csv"
exit
