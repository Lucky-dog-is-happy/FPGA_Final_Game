# ==============================================================================
# Vivado 2023.2 Project Creation & Build Script for A7 V1.1 3-in-1 NES Multicart
# Usage: /opt/Xilinx/Vivado/2023.2/bin/vivado -mode batch -source build.tcl
# ==============================================================================

set proj_name "A7_NES_Mario"
set part_name "xc7a35tftg256-1"
set script_dir [file dirname [file normalize [info script]]]
set proj_dir   [file join $script_dir "vivado_proj"]

file mkdir $proj_dir
create_project -force $proj_name $proj_dir -part $part_name

# Add RTL sources & memory initialization files
add_files -fileset sources_1 [list \
    [file join $script_dir "src/nes/cart/rom_cfg.vh"] \
    [file join $script_dir "rom/prg_rom.mem"] \
    [file join $script_dir "rom/chr_rom.mem"] \
    [file join $script_dir "src/nes/cmn/block_ram.v"] \
    [file join $script_dir "src/nes/cmn/vga_sync.v"] \
    [file join $script_dir "src/nes/cart/cart.v"] \
    [file join $script_dir "src/nes/input/keypad_4x4_nes.v"] \
    [file join $script_dir "src/nes/wram.v"] \
    [file join $script_dir "src/nes/vram.v"] \
    [file join $script_dir "src/nes/cpu/cpu.v"] \
    [file join $script_dir "src/nes/cpu/jp.v"] \
    [file join $script_dir "src/nes/cpu/sprdma.v"] \
    [file join $script_dir "src/nes/cpu/apu/apu_div.v"] \
    [file join $script_dir "src/nes/cpu/apu/apu_envelope_generator.v"] \
    [file join $script_dir "src/nes/cpu/apu/apu_frame_counter.v"] \
    [file join $script_dir "src/nes/cpu/apu/apu_length_counter.v"] \
    [file join $script_dir "src/nes/cpu/apu/apu_mixer.v"] \
    [file join $script_dir "src/nes/cpu/apu/apu_noise.v"] \
    [file join $script_dir "src/nes/cpu/apu/apu_pulse.v"] \
    [file join $script_dir "src/nes/cpu/apu/apu_triangle.v"] \
    [file join $script_dir "src/nes/cpu/apu/apu.v"] \
    [file join $script_dir "src/nes/cpu/rp2a03.v"] \
    [file join $script_dir "src/nes/ppu/ppu_bg.v"] \
    [file join $script_dir "src/nes/ppu/ppu_ri.v"] \
    [file join $script_dir "src/nes/ppu/ppu_spr.v"] \
    [file join $script_dir "src/nes/ppu/ppu_vga.v"] \
    [file join $script_dir "src/nes/ppu/ppu.v"] \
    [file join $script_dir "src/a7_nes_top.v"] \
]
set_property top a7_nes_top [current_fileset]

# Add Constraints
add_files -fileset constrs_1 [file join $script_dir "xdc/a7_vga.xdc"]

# Add Simulation Testbench
add_files -fileset sim_1 [file join $script_dir "sim/tb_a7_3in1.v"]
set_property top tb_a7_3in1 [get_fileset sim_1]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

# Run Synthesis
launch_runs synth_1 -jobs 4
wait_on_run synth_1
if {[get_property PROGRESS [get_runs synth_1]] != "100%"} {
    error "ERROR: Synthesis failed!"
}

# Run Implementation & Bitstream
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] != "100%"} {
    error "ERROR: Implementation / Bitstream failed!"
}

# Generate reports & copy bitstream to output/
open_run impl_1
set out_dir [file join $script_dir "output"]
file mkdir $out_dir
report_timing_summary -file [file join $out_dir "timing_summary.rpt"]
report_utilization    -file [file join $out_dir "utilization.rpt"]
write_cfgmem -force -format bin -size 8 -interface SPIx4 -loadbit "up 0x0 [file join $proj_dir "${proj_name}.runs/impl_1/a7_nes_top.bit"]" -file [file join $out_dir "a7_nes_top.bin"]
file copy -force [file join $proj_dir "${proj_name}.runs/impl_1/a7_nes_top.bit"] [file join $out_dir "a7_nes_top.bit"]

puts "BUILD_SUCCESS: Project=${proj_dir}/${proj_name}.xpr Bitstream=${out_dir}/a7_nes_top.bit"
close_project
