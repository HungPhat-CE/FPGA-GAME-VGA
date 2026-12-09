# External clock from DE2
create_clock -name CLOCK_50 -period 20.000 [get_ports {CLOCK_50}]

# PLL outputs: clk_25M = 50 MHz / 2 (0 deg), clk_vga = 25 MHz at 180 deg
create_generated_clock -name clk_25M -source [get_pins -compatibility_mode {*u_pll*|pll|inclk[0]}] -divide_by 2 [get_pins -compatibility_mode {*u_pll*|pll|clk[0]}]
create_generated_clock -name clk_vga -source [get_pins -compatibility_mode {*u_pll*|pll|inclk[0]}] -divide_by 2 -phase 180 [get_pins -compatibility_mode {*u_pll*|pll|clk[1]}]

# Clock jitter and uncertainty
derive_clock_uncertainty

# Push buttons and switches are asynchronous to every clock: they pass through
# 2-flop synchronizers (input_controller, reset synchronizer in snake.v)
set_false_path -from [get_ports {KEY[*] SW[*]}]

# PS/2 keyboard lines are asynchronous and synchronized in ps2_keyboard
set_false_path -from [get_ports {PS2_CLK PS2_DAT I2C_SDAT}]

# 7-segment displays are static, slow-changing outputs
set_false_path -to [get_ports {HEX0[*] HEX1[*] HEX2[*] HEX3[*] HEX4[*] HEX5[*] HEX6[*] HEX7[*]}]

# LEDs are static, slow-changing outputs
set_false_path -to [get_ports {LEDR[*] LEDG[*]}]

# Audio codec: I2C runs at ~100 kHz; the I2S lines (XCK, BCLK, LRCK, DACDAT)
# are all registered on clk_25M and change together, so their relative skew
# is a few ns against a 320 ns BCLK period.
set_false_path -to [get_ports {I2C_SCLK I2C_SDAT AUD_XCK AUD_BCLK AUD_DACLRCK AUD_DACDAT}]

# VGA outputs (R/G/B, HS, VS, BLANK) are latched by the ADV7123 DAC on the
# rising edge of VGA_CLK (clk_vga, the PLL output at 180 deg), half a pixel
# clock after they change.
# They are not constrained here; the half-cycle margin (20 ns) covers the
# board and pad delays of the DE2.
set_false_path -to [get_ports {VGA_R[*] VGA_G[*] VGA_B[*] VGA_HS VGA_VS VGA_BLANK VGA_SYNC VGA_CLK}]

# Fitter only: aim for about 167 MHz (6 ns) instead of 25 MHz so the fitter keeps
# improving the slowest paths; timing sign-off (quartus_sta) still uses the
# real 40 ns period above.
if {$::quartus(nameofexecutable) == "quartus_fit"} {
    set_clock_uncertainty -setup -add -from [get_clocks clk_25M] -to [get_clocks clk_25M] 34.000
}
