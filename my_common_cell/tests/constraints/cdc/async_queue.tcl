# A small hierarchical timing database exercises selection and guards without
# prescribing how an implementation tool represents its collections.
proc get_object_name {x} {return $x}
proc sizeof_collection {x} {llength $x}
interp alias {} foreach_in_collection {} foreach
proc add_to_collection {items item} {concat $items [list $item]}
proc all_registers {option clock kind} {return [dict get $::registers $clock]}
set root [file normalize [file join [file dirname [info script]] ../../..]]
set api [source [file join $root constraints ip.tcl]]
set scope block/fifo/queue
set gray $scope/wp_sclk_gray_ff_reg
set row block/fifo/ram_reg
set registers [dict create s [list $gray $row] d [list $scope/rp_dclk_gray_ff_reg]]
proc describe {cell} {
    {*}[dict get $::api describe] block/fifo s d [dict create cell $cell max_delay 0.5 depth 8]
}
set reg [describe AsyncQueue]
set ram [describe RamAsyncQueue]
set forward [lindex [dict get $reg paths] 0]
if {[dict get $forward payload] ne $row} {error "missing register-array payload"}
set forward [lindex [dict get $ram paths] 0]
if {[dict exists $forward payload] || [dict get $forward from] ne $gray} {error "wrong RAM controller paths"}
if {[dict get $reg chains] ne [dict get $ram chains]} {error "Gray controller differs"}
dict set registers s [list $gray]
if {![catch {describe AsyncQueue}]} {error "absent payload matched"}
describe RamAsyncQueue
dict set registers s [list $row]
if {![catch {describe RamAsyncQueue}]} {error "absent Gray launch matched"}
puts "ASYNC_QUEUE_CONSTRAINT_BINDINGS_PASS"
