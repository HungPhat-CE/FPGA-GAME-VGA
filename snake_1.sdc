# External clock from DE2
create_clock -name CLOCK_50 -period 20.000 [get_ports {CLOCK_50}]

# Generated clock: 50 MHz / 2 = 25 MHz
create_generated_clock \
    -name clk_25M \
    -source [get_ports {CLOCK_50}] \
    -divide_by 2 \
    [get_registers {clk_divider:u_clk_div|clk_25M}]