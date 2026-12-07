# External clock from DE2
create_clock -name CLOCK_50 -period 20.000 [get_ports {CLOCK_50}]

# Generated clock: 50 MHz / 2 = 25 MHz
create_generated_clock     -name clk_25M     -source [get_ports {CLOCK_50}]     -divide_by 2     [get_registers {clk_divider:u_clk_div|clk_25M}]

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
# rising edge of VGA_CLK = ~clk_25M, half a pixel clock after they change.
# They are not constrained here; the half-cycle margin (20 ns) covers the
# board and pad delays of the DE2.
set_false_path -to [get_ports {VGA_R[*] VGA_G[*] VGA_B[*] VGA_HS VGA_VS VGA_BLANK VGA_SYNC VGA_CLK}]
