// =====================================================================
// snake: top-level cua bo MINI GAMES tren VGA (DE2, Cyclone II).
//
// Menu chon game (man hinh cho):
//   len / xuong : chon game        trai / phai : toc do (do kho) 1..9
//   SW0 / Enter / Space : bat dau
// Trong game:
//   KEY0..3 / phim mui ten / W A S D : phai, trai, len, xuong
//   (Snake Duel: KEY / mui ten cho P1, W A S D cho P2)
//   gat SW0 / Enter / Space : nut hanh dong (game lat the)
//   SW1 / P : tam dung    SW2 / Esc : ve menu
//   SW15    : tat nhac nen    SW16 : tat het am thanh
//   SW17    : reset toan bo
// Hien thi: man hinh VGA 640x480, HEX0-3 diem (Duel: so hiep thang P1, P2),
// HEX4-7 diem cao nhat cua game dang chon, LEDR thanh level, LEDG nhay khi ghi diem.
//
// Game: 0 Snake, 1 Brick Breaker, 2 Meteor Shooter, 3 Pipe Glider,
//       4 Memory Cards, 5 Maze Escape, 6 Snake Duel (2 nguoi choi).
// Moi game la 1 module rieng cung giao dien: nhan trang thai (khoi tao /
// dang choi), nut bam, toc do, toa do pixel; tra ve mau pixel man choi,
// diem, level, co thua va cac xung su kien am thanh. Module nay chon tin
// hieu cua game dang chon; phan chu, HUD, menu, lop phu ve chung.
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

localparam [2:0] N_GAMES = 3'd7;   // so game da co trong menu
localparam [2:0] G_LAST  = N_GAMES - 3'd1;
localparam G_SNAKE = 3'd0;
localparam G_DUEL  = 3'd6;         // game 2 nguoi choi: khong co diem cao

// 1. RESET + CLOCK
// PLL tao clk_25M (pha 0) cho toan thiet ke va VGA_CLK (pha 180) cho DAC.
// Reset khi SW[17] bat (muc cao) hoac PLL chua khoa pha: bat ngay (bat dong
// bo), nha ra dong bo qua 2 flip-flop.
wire clk_25M, pll_locked;
pll_25m u_pll (
    .inclk0 (CLOCK_50),
    .c0     (clk_25M),
    .c1     (VGA_CLK),
    .locked (pll_locked)
);

wire rst_req = SW[17] | ~pll_locked;
reg [1:0] rst_sync_25;
always @(posedge clk_25M or posedge rst_req) begin
    if (rst_req) rst_sync_25 <= 2'b11;
    else         rst_sync_25 <= {rst_sync_25[0], 1'b0};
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
    .VGA_SYNC_N  (VGA_SYNC)
);

// 3. INPUT: nut KEY/SW va ban phim PS/2
wire       sw_start, sw_pause, sw_menu, sw_act;
wire       key_valid;
wire [1:0] key_req;
wire [3:0] key_hold;

input_controller u_input (
    .clk       (clk_25M),
    .rst       (rst),
    .key_raw   (KEY),
    .sw_raw    ({1'b0, SW[2:0]}),
    .cmd_start (sw_start),
    .cmd_pause (sw_pause),
    .cmd_reset (sw_menu),
    .dir_valid (key_valid),
    .dir_req   (key_req),
    .key_hold  (key_hold),
    .cmd_act   (sw_act)
);

wire       kb_start, kb_pause, kb_menu;
wire       kb_valid, kb_wasd;
wire [1:0] kb_req;
wire [3:0] kb_hold;

ps2_keyboard u_ps2 (
    .clk       (clk_25M),
    .rst       (rst),
    .ps2_clk   (PS2_CLK),
    .ps2_dat   (PS2_DAT),
    .dir_valid (kb_valid),
    .dir_req   (kb_req),
    .dir_wasd  (kb_wasd),
    .cmd_start (kb_start),
    .cmd_pause (kb_pause),
    .cmd_menu  (kb_menu),
    .hold      (kb_hold)
);

wire       dir_valid = key_valid | kb_valid;
wire [1:0] dir_req   = key_valid ? key_req : kb_req;
wire [3:0] hold      = key_hold | kb_hold;     // {DOWN, UP, LEFT, RIGHT}
wire       act       = sw_act | kb_start;      // nut hanh dong trong game

// Snake Duel: P1 = KEY + mui ten, P2 = W A S D
wire       p1_valid  = key_valid | (kb_valid & ~kb_wasd);
wire       p2_valid  = kb_valid & kb_wasd;

// 4. GAME FSM
wire [2:0] game_state;
wire       st_idle, st_init, st_play;
wire       init_done, game_over;

game_fsm u_fsm (
    .clk            (clk_25M),
    .rst            (rst),
    .cmd_start      (sw_start | kb_start),
    .cmd_pause      (sw_pause | kb_pause),
    .cmd_reset      (sw_menu  | kb_menu),
    .init_done      (init_done),
    .game_over      (game_over),
    .game_state     (game_state),
    .st_idle        (st_idle),
    .st_init        (st_init),
    .st_play        (st_play),
    .st_pause       (),
    .st_gameover    ()
);

// MENU: len/xuong chon game (vong tron), trai/phai chon toc do 1..9.
// Toc do la do kho chung cho moi game, giu nguyen qua cac van.
localparam DIR_RIGHT = 2'b00, DIR_LEFT = 2'b01, DIR_UP = 2'b10, DIR_DOWN = 2'b11;
reg [2:0] game_sel;
reg [3:0] speed;
always @(posedge clk_25M or posedge rst) begin
    if (rst) begin
        game_sel <= G_SNAKE;
        speed    <= 4'd4;
    end else if (st_idle && dir_valid) begin
        case (dir_req)
            DIR_UP:    game_sel <= (game_sel == 3'd0) ? G_LAST : game_sel - 3'd1;
            DIR_DOWN:  game_sel <= (game_sel == G_LAST) ? 3'd0 : game_sel + 3'd1;
            DIR_RIGHT: if (speed != 4'd9) speed <= speed + 4'd1;
            default:   if (speed != 4'd1) speed <= speed - 4'd1;
        endcase
    end
end

// Trang thai khoi tao / dang choi chi gui toi game dang chon
wire [6:0] g_on;
genvar gi;
generate
    for (gi = 0; gi < 7; gi = gi + 1) begin : G_ON
        assign g_on[gi] = (game_sel == gi);
    end
endgenerate

// 5. GAME 0: SNAKE (game_engine + ban do luoi)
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
wire [3:0]  big_pts;
wire        s_init_done, s_dead, s_lvl_show;
wire [15:0] s_score;
wire [3:0]  s_level;
wire        s_eat, s_big, s_lvl, s_die;

game_engine u_engine (
    .clk           (clk_25M),
    .rst           (rst),
    .frame_pulse   (frame_pulse),
    .st_init       (st_init & g_on[0]),
    .st_play       (st_play & g_on[0]),
    .speed         (speed),
    .dir_valid     (dir_valid),
    .dir_req       (dir_req),
    .ram_addr      (ram_addr_a),
    .ram_we        (ram_we_a),
    .ram_din       (ram_din_a),
    .ram_dout      (ram_dout_a),
    .init_done     (s_init_done),
    .dead          (s_dead),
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
    .level         (s_level),
    .score_bcd     (s_score),
    .level_up_show (s_lvl_show),
    .ev_eat        (s_eat),
    .ev_big        (s_big),
    .ev_level      (s_lvl),
    .ev_die        (s_die)
);

// 6. GAME 1..6: cung giao dien (xem cac module trong "Game Logic")
// Moi game: init_done, game_over, score (BCD), level, mau pixel (tang 1),
// su kien {point, bonus, level, die}.
wire [6:0]  m_init_done, m_over;
wire [15:0] m_score [0:6];
wire [3:0]  m_level [0:6];
wire [23:0] m_rgb   [0:6];
wire [3:0]  m_ev    [0:6];      // {die, level, bonus, point}

assign m_init_done[0] = s_init_done;
assign m_over[0]      = s_dead;
assign m_score[0]     = s_score;
assign m_level[0]     = s_level;
assign m_rgb[0]       = 24'h000000;        // Snake ve trong renderer
assign m_ev[0]        = {s_die, s_lvl, s_big, s_eat};

// Game 1: BRICK BREAKER
wire        b_init_done, b_over;
wire [15:0] b_score;
wire [3:0]  b_level;
wire [23:0] b_rgb;
wire        b_point, b_bonus, b_lvl, b_die;

game_bricks u_bricks (
    .clk         (clk_25M),
    .rst         (rst),
    .frame_pulse (frame_pulse),
    .st_init     (st_init & g_on[1]),
    .st_play     (st_play & g_on[1]),
    .speed       (speed),
    .dir_valid   (dir_valid),
    .dir_req     (dir_req),
    .hold        (hold),
    .px          (pixel_x),
    .py          (pixel_y),
    .init_done   (b_init_done),
    .over        (b_over),
    .score       (b_score),
    .level       (b_level),
    .rgb         (b_rgb),
    .ev_point    (b_point),
    .ev_bonus    (b_bonus),
    .ev_level    (b_lvl),
    .ev_die      (b_die)
);
assign m_init_done[1] = b_init_done;
assign m_over[1]      = b_over;
assign m_score[1]     = b_score;
assign m_level[1]     = b_level;
assign m_rgb[1]       = b_rgb;
assign m_ev[1]        = {b_die, b_lvl, b_bonus, b_point};

// Game 2: METEOR SHOOTER
wire        t_init_done, t_over;
wire [15:0] t_score;
wire [3:0]  t_level;
wire [23:0] t_rgb;
wire        t_point, t_bonus, t_lvl, t_die;

game_meteor u_meteor (
    .clk         (clk_25M),
    .rst         (rst),
    .frame_pulse (frame_pulse),
    .st_init     (st_init & g_on[2]),
    .st_play     (st_play & g_on[2]),
    .speed       (speed),
    .dir_valid   (dir_valid),
    .dir_req     (dir_req),
    .hold        (hold),
    .px          (pixel_x),
    .py          (pixel_y),
    .init_done   (t_init_done),
    .over        (t_over),
    .score       (t_score),
    .level       (t_level),
    .rgb         (t_rgb),
    .ev_point    (t_point),
    .ev_bonus    (t_bonus),
    .ev_level    (t_lvl),
    .ev_die      (t_die)
);
assign m_init_done[2] = t_init_done;
assign m_over[2]      = t_over;
assign m_score[2]     = t_score;
assign m_level[2]     = t_level;
assign m_rgb[2]       = t_rgb;
assign m_ev[2]        = {t_die, t_lvl, t_bonus, t_point};

// Game 3: PIPE GLIDER
wire        gl_init_done, gl_over;
wire [15:0] gl_score;
wire [3:0]  gl_level;
wire [23:0] gl_rgb;
wire        gl_point, gl_bonus, gl_lvl, gl_die;

game_glider u_glider (
    .clk         (clk_25M),
    .rst         (rst),
    .frame_pulse (frame_pulse),
    .st_init     (st_init & g_on[3]),
    .st_play     (st_play & g_on[3]),
    .speed       (speed),
    .dir_valid   (dir_valid),
    .dir_req     (dir_req),
    .hold        (hold),
    .px          (pixel_x),
    .py          (pixel_y),
    .init_done   (gl_init_done),
    .over        (gl_over),
    .score       (gl_score),
    .level       (gl_level),
    .rgb         (gl_rgb),
    .ev_point    (gl_point),
    .ev_bonus    (gl_bonus),
    .ev_level    (gl_lvl),
    .ev_die      (gl_die)
);
assign m_init_done[3] = gl_init_done;
assign m_over[3]      = gl_over;
assign m_score[3]     = gl_score;
assign m_level[3]     = gl_level;
assign m_rgb[3]       = gl_rgb;
assign m_ev[3]        = {gl_die, gl_lvl, gl_bonus, gl_point};

// Game 4: MEMORY CARDS
wire        mc_init_done, mc_over;
wire [15:0] mc_score;
wire [3:0]  mc_level;
wire [23:0] mc_rgb;
wire        mc_point, mc_bonus, mc_lvl, mc_die;

game_cards u_cards (
    .clk         (clk_25M),
    .rst         (rst),
    .frame_pulse (frame_pulse),
    .st_init     (st_init & g_on[4]),
    .st_play     (st_play & g_on[4]),
    .speed       (speed),
    .dir_valid   (dir_valid),
    .dir_req     (dir_req),
    .hold        (hold),
    .act         (act),
    .px          (pixel_x),
    .py          (pixel_y),
    .init_done   (mc_init_done),
    .over        (mc_over),
    .score       (mc_score),
    .level       (mc_level),
    .rgb         (mc_rgb),
    .ev_point    (mc_point),
    .ev_bonus    (mc_bonus),
    .ev_level    (mc_lvl),
    .ev_die      (mc_die)
);
assign m_init_done[4] = mc_init_done;
assign m_over[4]      = mc_over;
assign m_score[4]     = mc_score;
assign m_level[4]     = mc_level;
assign m_rgb[4]       = mc_rgb;
assign m_ev[4]        = {mc_die, mc_lvl, mc_bonus, mc_point};

// Game 5: MAZE ESCAPE
wire        mz_init_done, mz_over;
wire [15:0] mz_score;
wire [3:0]  mz_level;
wire [23:0] mz_rgb;
wire        mz_point, mz_bonus, mz_lvl, mz_die;

game_maze u_maze (
    .clk         (clk_25M),
    .rst         (rst),
    .frame_pulse (frame_pulse),
    .st_init     (st_init & g_on[5]),
    .st_play     (st_play & g_on[5]),
    .speed       (speed),
    .dir_valid   (dir_valid),
    .dir_req     (dir_req),
    .hold        (hold),
    .px          (pixel_x),
    .py          (pixel_y),
    .init_done   (mz_init_done),
    .over        (mz_over),
    .score       (mz_score),
    .level       (mz_level),
    .rgb         (mz_rgb),
    .ev_point    (mz_point),
    .ev_bonus    (mz_bonus),
    .ev_level    (mz_lvl),
    .ev_die      (mz_die)
);
assign m_init_done[5] = mz_init_done;
assign m_over[5]      = mz_over;
assign m_score[5]     = mz_score;
assign m_level[5]     = mz_level;
assign m_rgb[5]       = mz_rgb;
assign m_ev[5]        = {mz_die, mz_lvl, mz_bonus, mz_point};

// Game 6: SNAKE DUEL (2 nguoi choi)
wire        du_init_done, du_over;
wire [15:0] du_score;
wire [3:0]  du_level;
wire [23:0] du_rgb;
wire        du_point, du_bonus, du_lvl, du_die;

game_duel u_duel (
    .clk         (clk_25M),
    .rst         (rst),
    .frame_pulse (frame_pulse),
    .st_init     (st_init & g_on[6]),
    .st_play     (st_play & g_on[6]),
    .speed       (speed),
    .dir_valid   (p1_valid),
    .dir_req     (dir_req),
    .p2_valid    (p2_valid),
    .p2_req      (kb_req),
    .px          (pixel_x),
    .py          (pixel_y),
    .init_done   (du_init_done),
    .over        (du_over),
    .score       (du_score),
    .level       (du_level),
    .rgb         (du_rgb),
    .ev_point    (du_point),
    .ev_bonus    (du_bonus),
    .ev_level    (du_lvl),
    .ev_die      (du_die)
);
assign m_init_done[6] = du_init_done;
assign m_over[6]      = du_over;
assign m_score[6]     = du_score;
assign m_level[6]     = du_level;
assign m_rgb[6]       = du_rgb;
assign m_ev[6]        = {du_die, du_lvl, du_bonus, du_point};

// Tin hieu cua game dang chon
assign init_done = m_init_done[game_sel];
assign game_over = m_over[game_sel];
wire [15:0] score_bcd = m_score[game_sel];
wire [3:0]  level     = m_level[game_sel];
wire [23:0] ext_rgb   = m_rgb[game_sel];
wire [3:0]  ev        = m_ev[game_sel];
wire        ev_point = ev[0], ev_bonus = ev[1], ev_level = ev[2], ev_die = ev[3];

// Diem cao nhat rieng cho tung game (giu den khi tat nguon / reset).
// Snake Duel la tran dau 2 nguoi nen khong co diem cao (hi_mem[6] luon 0).
reg [15:0] hi_mem [0:6];
reg        new_hi;
wire [15:0] hi_bcd = hi_mem[game_sel];
always @(posedge clk_25M or posedge rst) begin
    if (rst) begin
        hi_mem[0] <= 16'h0000; hi_mem[1] <= 16'h0000; hi_mem[2] <= 16'h0000;
        hi_mem[3] <= 16'h0000; hi_mem[4] <= 16'h0000; hi_mem[5] <= 16'h0000;
        hi_mem[6] <= 16'h0000;
        new_hi <= 1'b0;
    end else if (st_init) begin
        new_hi <= 1'b0;
    end else if (game_sel != G_DUEL && score_bcd > hi_bcd) begin
        hi_mem[game_sel] <= score_bcd;
        new_hi           <= 1'b1;
    end
end

// Dong chu LEVEL UP: Snake tu dem; cac game khac dung bo dem chung
reg [6:0] lvl_flash;
always @(posedge clk_25M or posedge rst) begin
    if (rst)
        lvl_flash <= 7'd0;
    else if (st_init)
        lvl_flash <= 7'd0;
    else if (ev_level)
        lvl_flash <= 7'd120;
    else if (frame_pulse && st_play && lvl_flash != 7'd0)
        lvl_flash <= lvl_flash - 7'd1;
end
wire level_up_show = g_on[0] ? s_lvl_show : (lvl_flash != 7'd0);

// 7. RENDERER
wire [7:0] vga_r, vga_g, vga_b;

renderer #(.N_GAMES(N_GAMES)) u_renderer (
    .clk           (clk_25M),
    .rst           (rst),
    .video_on      (video_on),
    .pixel_x       (pixel_x),
    .pixel_y       (pixel_y),
    .frame_pulse   (frame_pulse),
    .game_state    (game_state),
    .game_sel      (game_sel),
    .ext_rgb       (ext_rgb),
    .cell_addr     (ram_addr_b),
    .cell_data     (ram_dout_b),
    .dead          (s_dead),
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
    .hi_all        ({hi_mem[5], hi_mem[4], hi_mem[3], hi_mem[2], hi_mem[1], hi_mem[0]}),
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

// 8. AM THANH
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
    .music_off   (SW[15]),
    .music_play  (st_idle | st_play),      // menu: bai rieng; tam dung / thua: im
    .music_restart (st_init),
    .music_song  (st_idle ? 3'd6 : (game_sel == G_DUEL) ? 3'd7 : game_sel),
    .ev_eat      (ev_point),
    .ev_big      (ev_bonus),
    .ev_level    (ev_level),
    .ev_die      (ev_die),
    .aud_xck     (AUD_XCK),
    .aud_bclk    (AUD_BCLK),
    .aud_daclrck (AUD_DACLRCK),
    .aud_dacdat  (AUD_DACDAT)
);

// 9. LED 7 DOAN VA LED DON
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

// LEDG: nhay ~0.25 s moi khi ghi diem; LEDG8 sang khi codec da cau hinh xong
reg [3:0] eat_flash;
always @(posedge clk_25M or posedge rst) begin
    if (rst)
        eat_flash <= 4'd0;
    else if (ev_point || ev_bonus)
        eat_flash <= 4'd15;
    else if (frame_pulse && eat_flash != 4'd0)
        eat_flash <= eat_flash - 4'd1;
end
assign LEDG[7:0] = (eat_flash != 4'd0) ? (eat_flash[1] ? 8'b10101010 : 8'b01010101) : 8'b0;
assign LEDG[8]   = audio_ready;

endmodule
