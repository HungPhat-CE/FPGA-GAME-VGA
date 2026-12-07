// =====================================================================
// snake: top-level cua game Snake tren VGA (DE2, Cyclone II).
//
// Dieu khien:
//   KEY0..3 / phim mui ten / W A S D : phai, trai, len, xuong
//     (o man hinh cho: len/xuong de chon toc do 1..9)
//   SW0 / Enter / Space : bat dau          SW1 / P   : tam dung
//   SW2 / Esc           : ve man hinh chinh SW16     : tat tieng
//   SW17                : reset toan bo
// Hien thi: man hinh VGA 640x480, HEX0-3 diem, HEX4-7 diem cao nhat,
// LEDR thanh level, LEDG nhay khi an moi.
// =====================================================================
module snake(
    input  wire        CLOCK_50,
    input  wire [3:0]  KEY,
    input  wire [17:0] SW,

    input  wire        PS2_CLK,
    input  wire        PS2_DAT,

    output wire        VGA_HS, VGA_VS,
    output wire        VGA_BLANK, VGA_SYNC, VGA_CLK,
    output wire [9:0]  VGA_R, VGA_G, VGA_B,

    output wire [6:0]  HEX0, HEX1, HEX2, HEX3, HEX4, HEX5, HEX6, HEX7,
    output wire [17:0] LEDR,
    output wire [8:0]  LEDG,

    output wire        I2C_SCLK,
    inout  wire        I2C_SDAT,
    output wire        AUD_XCK,
    output wire        AUD_BCLK,
    output wire        AUD_DACLRCK,
    output wire        AUD_DACDAT
);

// 1. RESET + CLOCK
// Reset tu SW[17] (muc cao): bat ngay (bat dong bo), nha ra dong bo qua
// 2 flip-flop trong tung mien clock.
reg [1:0] rst_sync_50;
always @(posedge CLOCK_50 or posedge SW[17]) begin
    if (SW[17]) rst_sync_50 <= 2'b11;
    else        rst_sync_50 <= {rst_sync_50[0], 1'b0};
end
wire rst_50 = rst_sync_50[1];

wire clk_25M;
clk_divider u_clk_div (
    .clk_50M (CLOCK_50),
    .rst     (rst_50),
    .clk_25M (clk_25M)
);

reg [1:0] rst_sync_25;
always @(posedge clk_25M or posedge SW[17]) begin
    if (SW[17]) rst_sync_25 <= 2'b11;
    else        rst_sync_25 <= {rst_sync_25[0], 1'b0};
end
wire rst = rst_sync_25[1];

// 2. VGA SYNC
wire [9:0] pixel_x, pixel_y;
wire       video_on, frame_pulse;

vga_sync u_vga_sync (
    .clk_25M     (clk_25M),
    .rst         (rst),
    .hsync       (VGA_HS),
    .vsync       (VGA_VS),
    .pixel_x     (pixel_x),
    .pixel_y     (pixel_y),
    .video_on    (video_on),
    .frame_pulse (frame_pulse),
    .VGA_BLANK_N (VGA_BLANK),
    .VGA_SYNC_N  (VGA_SYNC),
    .VGA_CLK     (VGA_CLK)
);

// 3. INPUT: nut KEY/SW va ban phim PS/2
wire       sw_start, sw_pause, sw_menu;
wire       key_valid;
wire [1:0] key_req;

input_controller u_input (
    .clk       (clk_25M),
    .rst       (rst),
    .key_raw   (KEY),
    .sw_raw    ({1'b0, SW[2:0]}),
    .cmd_start (sw_start),
    .cmd_pause (sw_pause),
    .cmd_reset (sw_menu),
    .dir_valid (key_valid),
    .dir_req   (key_req)
);

wire       kb_start, kb_pause, kb_menu;
wire       kb_valid;
wire [1:0] kb_req;

ps2_keyboard u_ps2 (
    .clk       (clk_25M),
    .rst       (rst),
    .ps2_clk   (PS2_CLK),
    .ps2_dat   (PS2_DAT),
    .dir_valid (kb_valid),
    .dir_req   (kb_req),
    .cmd_start (kb_start),
    .cmd_pause (kb_pause),
    .cmd_menu  (kb_menu)
);

wire       dir_valid = key_valid | kb_valid;
wire [1:0] dir_req   = key_valid ? key_req : kb_req;

// 4. GAME FSM
wire [2:0] game_state;
wire       st_idle, st_init, st_play;
wire       init_done, dead;

game_fsm u_fsm (
    .clk            (clk_25M),
    .rst            (rst),
    .cmd_start      (sw_start | kb_start),
    .cmd_pause      (sw_pause | kb_pause),
    .cmd_reset      (sw_menu  | kb_menu),
    .init_done      (init_done),
    .collision_wall (dead),
    .collision_self (1'b0),
    .game_state     (game_state),
    .st_idle        (st_idle),
    .st_init        (st_init),
    .st_play        (st_play),
    .st_pause       (),
    .st_gameover    ()
);

// TOC DO: chon o man hinh cho bang phim len/xuong (1..9), giu nguyen ca van
// va qua cac van sau (cho den khi reset).
localparam DIR_UP = 2'b10, DIR_DOWN = 2'b11;
reg [3:0] speed;
always @(posedge clk_25M or posedge rst) begin
    if (rst)
        speed <= 4'd4;
    else if (st_idle && dir_valid) begin
        if (dir_req == DIR_UP && speed != 4'd9)
            speed <= speed + 4'd1;
        else if (dir_req == DIR_DOWN && speed != 4'd1)
            speed <= speed - 4'd1;
    end
end

// 5. GAME ENGINE + BAN DO LUOI
wire [10:0] ram_addr_a, ram_addr_b;
wire        ram_we_a;
wire [7:0]  ram_din_a, ram_dout_a, ram_dout_b;

grid_ram u_grid (
    .clk    (clk_25M),
    .addr_a (ram_addr_a),
    .we_a   (ram_we_a),
    .din_a  (ram_din_a),
    .dout_a (ram_dout_a),
    .addr_b (ram_addr_b),
    .dout_b (ram_dout_b)
);

wire [5:0]  head_x, tail_x, ghost_x, food_x, big_x;
wire [4:0]  head_y, tail_y, ghost_y, food_y, big_y;
wire [1:0]  head_dir, ghost_dir;
wire        ghost_valid, ghost_s, food_valid, big_valid;
wire [4:0]  move_off;
wire [3:0]  big_pts, level;
wire [15:0] score_bcd, hi_bcd;
wire        new_hi, level_up_show;
wire        ev_eat, ev_big, ev_level, ev_die;

game_engine u_engine (
    .clk           (clk_25M),
    .rst           (rst),
    .frame_pulse   (frame_pulse),
    .st_init       (st_init),
    .st_play       (st_play),
    .speed         (speed),
    .dir_valid     (dir_valid),
    .dir_req       (dir_req),
    .ram_addr      (ram_addr_a),
    .ram_we        (ram_we_a),
    .ram_din       (ram_din_a),
    .ram_dout      (ram_dout_a),
    .init_done     (init_done),
    .dead          (dead),
    .head_x        (head_x),
    .head_y        (head_y),
    .head_dir      (head_dir),
    .tail_x        (tail_x),
    .tail_y        (tail_y),
    .ghost_valid   (ghost_valid),
    .ghost_x       (ghost_x),
    .ghost_y       (ghost_y),
    .ghost_dir     (ghost_dir),
    .ghost_s       (ghost_s),
    .move_off      (move_off),
    .food_valid    (food_valid),
    .food_x        (food_x),
    .food_y        (food_y),
    .big_valid     (big_valid),
    .big_x         (big_x),
    .big_y         (big_y),
    .big_pts       (big_pts),
    .level         (level),
    .score_bcd     (score_bcd),
    .hi_bcd        (hi_bcd),
    .new_hi        (new_hi),
    .level_up_show (level_up_show),
    .ev_eat        (ev_eat),
    .ev_big        (ev_big),
    .ev_level      (ev_level),
    .ev_die        (ev_die)
);

// 6. RENDERER
wire [7:0] vga_r, vga_g, vga_b;

renderer u_renderer (
    .clk           (clk_25M),
    .rst           (rst),
    .video_on      (video_on),
    .pixel_x       (pixel_x),
    .pixel_y       (pixel_y),
    .frame_pulse   (frame_pulse),
    .game_state    (game_state),
    .cell_addr     (ram_addr_b),
    .cell_data     (ram_dout_b),
    .dead          (dead),
    .head_x        (head_x),
    .head_y        (head_y),
    .head_dir      (head_dir),
    .tail_x        (tail_x),
    .tail_y        (tail_y),
    .ghost_valid   (ghost_valid),
    .ghost_x       (ghost_x),
    .ghost_y       (ghost_y),
    .ghost_dir     (ghost_dir),
    .ghost_s       (ghost_s),
    .move_off      (move_off),
    .food_valid    (food_valid),
    .food_x        (food_x),
    .food_y        (food_y),
    .big_valid     (big_valid),
    .big_x         (big_x),
    .big_y         (big_y),
    .big_pts       (big_pts),
    .level         (level),
    .speed         (speed),
    .score_bcd     (score_bcd),
    .hi_bcd        (hi_bcd),
    .new_hi        (new_hi),
    .level_up_show (level_up_show),
    .vga_r         (vga_r),
    .vga_g         (vga_g),
    .vga_b         (vga_b)
);

// DAC ADV7123 10 bit: lap lai 2 bit cao vao 2 bit thap
assign VGA_R = {vga_r, vga_r[7:6]};
assign VGA_G = {vga_g, vga_g[7:6]};
assign VGA_B = {vga_b, vga_b[7:6]};

// 7. AM THANH
wire audio_ready;

wm8731_config u_codec_cfg (
    .clk      (clk_25M),
    .rst      (rst),
    .i2c_sclk (I2C_SCLK),
    .i2c_sdat (I2C_SDAT),
    .done     (audio_ready)
);

audio_sfx u_sfx (
    .clk         (clk_25M),
    .rst         (rst),
    .frame_pulse (frame_pulse),
    .mute        (SW[16]),
    .ev_eat      (ev_eat),
    .ev_big      (ev_big),
    .ev_level    (ev_level),
    .ev_die      (ev_die),
    .aud_xck     (AUD_XCK),
    .aud_bclk    (AUD_BCLK),
    .aud_daclrck (AUD_DACLRCK),
    .aud_dacdat  (AUD_DACDAT)
);

// 8. LED 7 DOAN VA LED DON
hex7seg u_hex0 (.d(score_bcd[3:0]),   .seg(HEX0));
hex7seg u_hex1 (.d(score_bcd[7:4]),   .seg(HEX1));
hex7seg u_hex2 (.d(score_bcd[11:8]),  .seg(HEX2));
hex7seg u_hex3 (.d(score_bcd[15:12]), .seg(HEX3));
hex7seg u_hex4 (.d(hi_bcd[3:0]),      .seg(HEX4));
hex7seg u_hex5 (.d(hi_bcd[7:4]),      .seg(HEX5));
hex7seg u_hex6 (.d(hi_bcd[11:8]),     .seg(HEX6));
hex7seg u_hex7 (.d(hi_bcd[15:12]),    .seg(HEX7));

// LEDR: thanh level (2 LED moi level)
genvar i;
generate
    for (i = 0; i < 18; i = i + 1) begin : LV_BAR
        assign LEDR[i] = ({1'b0, level, 1'b0} > i);
    end
endgenerate

// LEDG: nhay ~0.25 s moi khi an moi; LEDG8 sang khi codec da cau hinh xong
reg [3:0] eat_flash;
always @(posedge clk_25M or posedge rst) begin
    if (rst)
        eat_flash <= 4'd0;
    else if (ev_eat || ev_big)
        eat_flash <= 4'd15;
    else if (frame_pulse && eat_flash != 4'd0)
        eat_flash <= eat_flash - 4'd1;
end
assign LEDG[7:0] = (eat_flash != 4'd0) ? (eat_flash[1] ? 8'b10101010 : 8'b01010101) : 8'b0;
assign LEDG[8]   = audio_ready;

endmodule
