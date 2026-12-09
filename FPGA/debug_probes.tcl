# Attach the ILA after synthesis, before opt_design.
set core arcade_ila
create_debug_core $core ila
set_property C_DATA_DEPTH 1024 [get_debug_cores $core]
set_property C_INPUT_PIPE_STAGES 2 [get_debug_cores $core]
set_property C_EN_STRG_QUAL false [get_debug_cores $core]

set system_bufg [get_cells -hier -filter {REF_NAME == BUFG}]
if {[llength $system_bufg] != 1} {error "Expected a single global system clock"}
set clock_pin [get_pins -of_objects $system_bufg -filter {REF_PIN_NAME == O}]
connect_debug_port [get_debug_ports $core/clk] [get_nets -of_objects $clock_pin]

# Keep the bits in ascending order so probe bit numbers match the Verilog.
set pin_index 0
foreach {name width} {
    filtered 8
    controls 8
    tilt_status 8
    sound_enabled 1
    hearing 1
    sound_pulse 1
    sound_jump 1
    mic_level 26
} {
    set nets {}
    for {set bit 0} {$bit < $width} {incr bit} {
        set net_name $name
        if {$width > 1} {set net_name [format {%s[%d]} $name $bit]}
        set net [get_nets -quiet $net_name]
        if {[llength $net] != 1} {error "Missing ILA net $net_name"}
        lappend nets $net
    }
    if {$pin_index > 0} {create_debug_port $core probe}
    set port [get_debug_ports "$core/probe$pin_index"]
    set_property port_width $width $port
    connect_debug_port $port $nets
    incr pin_index
}

