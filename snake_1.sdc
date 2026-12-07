# External clock from DE2
create_clock -name CLOCK_50 -period 20.000 [get_ports {CLOCK_50}]

# Generated clock: 50 MHz / 2 = 25 MHz
create_generated_clock     -name clk_25M     -source [get_ports {CLOCK_50}]     -divide_by 2     [get_registers {clk_divider:u_clk_div|clk_25M}]

# Clock jitter and uncertainty
derive_clock_uncertainty

# Push buttons and switches are asynchronous to every clock: they pass through
# 2-flop synchronizers (input_controller, reset synchronizer in snake.v)
set_false_path -from [get_ports {KEY[*] SW[*]}]

# 7-segment displays are static, slow-changing outputs
set_false_path -to [get_ports {HEX0[*] HEX1[*] HEX2[*] HEX3[*]}]

# VGA outputs (R/G/B, HS, VS, BLANK) are latched by the ADV7123 DAC on the
# rising edge of VGA_CLK = ~clk_25M, half a pixel clock after they change.
# They are not constrained here; the half-cycle margin (20 ns) covers the
# board and pad delays of the DE2.
set_false_path -to [get_ports {VGA_R[*] VGA_G[*] VGA_B[*] VGA_HS VGA_VS VGA_BLANK VGA_SYNC VGA_CLK}]
