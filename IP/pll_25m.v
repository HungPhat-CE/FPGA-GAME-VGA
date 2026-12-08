// =====================================================================
// pll_25m: PLL cua Cyclone II tao clock 25 MHz tu CLOCK_50.
//   c0: 25 MHz, pha 0     -> clock cho toan bo thiet ke (clk_25M)
//   c1: 25 MHz, pha 180   -> VGA_CLK cho DAC ADV7123: DAC chot du lieu o
//                            canh len cua c1, giua chu ky du lieu mau
//   locked: 1 khi PLL da khoa pha; giu reset cho den luc nay
// Thay cho flip-flop chia 2: clock ra tu PLL co jitter thap, pha co dinh so
// voi CLOCK_50 va di thang vao mang clock toan cuc.
// =====================================================================
module pll_25m (
    input  wire inclk0,     // 50 MHz
    output wire c0,
    output wire c1,
    output wire locked
);

wire [5:0] clk;
assign c0 = clk[0];
assign c1 = clk[1];

altpll #(
    .intended_device_family  ("Cyclone II"),
    .lpm_type                ("altpll"),
    .operation_mode          ("NORMAL"),
    .compensate_clock        ("CLK0"),
    .inclk0_input_frequency  (20000),       // ps
    .clk0_multiply_by        (1),
    .clk0_divide_by          (2),
    .clk0_duty_cycle         (50),
    .clk0_phase_shift        ("0"),
    .clk1_multiply_by        (1),
    .clk1_divide_by          (2),
    .clk1_duty_cycle         (50),
    .clk1_phase_shift        ("20000"),     // nua chu ky 40 ns = 180 do
    .port_inclk0             ("PORT_USED"),
    .port_clk0               ("PORT_USED"),
    .port_clk1               ("PORT_USED"),
    .port_clk2               ("PORT_UNUSED"),
    .port_locked             ("PORT_USED"),
    .port_areset             ("PORT_UNUSED"),
    .port_pfdena             ("PORT_UNUSED")
) altpll_component (
    .inclk  ({1'b0, inclk0}),
    .clk    (clk),
    .locked (locked)
);

endmodule
