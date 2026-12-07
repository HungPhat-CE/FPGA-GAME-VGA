module snake(
    input  wire        CLOCK_50,
    input  wire [3:0]  KEY,    
    input  wire [17:0] SW,

    output wire        VGA_HS, VGA_VS,
    output wire        VGA_BLANK, VGA_SYNC, VGA_CLK,
    output wire [9:0]  VGA_R, VGA_G, VGA_B,
    output wire [6:0]  HEX0, HEX1, HEX2, HEX3
);

localparam MAX_LEN = 64;

// 1. RESET + 2. CLOCK DIVIDER
// Lay tin hieu reset tu SW[17] (muc cao). Reset duoc bat ngay (bat dong bo),
// nhung chi duoc nha ra dong bo qua 2 flip-flop trong tung mien clock:
//  - rst_50 cho clk_divider (mien CLOCK_50)
//  - rst    cho toan bo game logic (mien clk_25M)
// Nhu vay khong co flip-flop nao bi nha reset sat canh clock (metastability).
reg [1:0] rst_sync_50;

always @(posedge CLOCK_50 or posedge SW[17]) begin
    if (SW[17])
        rst_sync_50 <= 2'b11;
    else
        rst_sync_50 <= {rst_sync_50[0], 1'b0};
end

wire rst_50 = rst_sync_50[1];

// Tao clk_25M cho VGA va game logic
wire clk_25M;

clk_divider u_clk_div (
    .clk_50M     (CLOCK_50),
    .rst         (rst_50),
    .clk_25M     (clk_25M)
);

reg [1:0] rst_sync_25;

always @(posedge clk_25M or posedge SW[17]) begin
    if (SW[17])
        rst_sync_25 <= 2'b11;
    else
        rst_sync_25 <= {rst_sync_25[0], 1'b0};
end

wire rst = rst_sync_25[1];

// 3. VGA SYNC
// Tao tin hieu dong bo VGA, toa do pixel va frame_pulse (~60Hz, 1 xung/khung hinh)
wire [9:0] pixel_x, pixel_y;
wire video_on;
wire hsync, vsync;
wire frame_pulse;

vga_sync u_vga_sync (
    .clk_25M     (clk_25M),
    .rst         (rst),
    .hsync       (hsync),
    .vsync       (vsync),
    .pixel_x     (pixel_x),
    .pixel_y     (pixel_y),
    .video_on    (video_on),
    .frame_pulse (frame_pulse),
    .VGA_BLANK_N (VGA_BLANK), 
    .VGA_SYNC_N  (VGA_SYNC),
    .VGA_CLK     (VGA_CLK)
);

// 4. INPUT CONTROLLER
// Xu ly nut nhan, switch va huong di chuyen
wire cmd_start, cmd_pause, cmd_reset;
wire [1:0] direction;
wire st_init, st_play;

input_controller u_input (
    .clk       (clk_25M),
    .rst       (rst),
    .dir_reset (st_init),
    .key_raw   (KEY),
    .sw_raw    ({1'b0, SW[2:0]}),
    .cmd_start (cmd_start),
    .cmd_pause (cmd_pause),
    .cmd_reset (cmd_reset),
    .direction (direction)
);

// 5. GAME FSM
// Quan ly trang thai cua game
wire [2:0] game_state;
wire init_done;
wire collision_wall, collision_self;

game_fsm u_fsm (
    .clk            (clk_25M),
    .rst            (rst),
    .cmd_start      (cmd_start),
    .cmd_pause      (cmd_pause),
    .cmd_reset      (cmd_reset),
    .init_done      (init_done),
    .collision_wall (collision_wall),
    .collision_self (collision_self),
    .game_state     (game_state),
    .st_idle        (),
    .st_init        (st_init),
    .st_play        (st_play),
    .st_pause       (),
    .st_gameover    ()
);

// 6. SCORE COUNTER
// Dem diem va hien thi len LED 7 doan
wire [9:0] score_bin;
wire ate_food;

score_counter u_score (
    .clk         (clk_25M),
    .rst         (rst),
    .score_inc   (ate_food),
    .score_reset (st_init),
    .score_bin   (score_bin),
    .score_bcd   (),
    .hex0        (HEX0),
    .hex1        (HEX1),
    .hex2        (HEX2),
    .hex3        (HEX3)
);

// 7. GAME TICK
// Tao xung dieu khien toc do di chuyen cua ran
wire tick_pulse;

game_tick u_game_tick (
    .clk         (clk_25M),
    .rst         (rst),
    .active      (st_play),
    .frame_pulse (frame_pulse),
    .score_bin   (score_bin),
    .tick_pulse  (tick_pulse)
);

// 8. SNAKE CONTROLLER
// Xu ly vi tri ran, an moi va va cham
wire [MAX_LEN*6-1:0] body_x;
wire [MAX_LEN*5-1:0] body_y;
wire [6:0] snake_len;

wire [5:0] food_x;
wire [4:0] food_y;
wire food_valid;

snake_controller #(.MAX_LEN(MAX_LEN)) u_snake (
    .clk            (clk_25M),
    .rst            (rst),
    .st_init        (st_init),
    .st_play        (st_play),
    .tick_pulse     (tick_pulse),
    .dir_in         (direction),
    .food_x         (food_x),
    .food_y         (food_y),
    .head_x_out     (),
    .head_y_out     (),
    .body_x         (body_x),
    .body_y         (body_y),
    .snake_len      (snake_len),
    .ate_food       (ate_food),
    .collision_wall (collision_wall),
    .collision_self (collision_self),
    .init_done      (init_done)
);

// 9. FOOD GENERATOR
// Tao vi tri moi va tranh trung voi than ran.
// Sinh moi moi khi ran an moi va khi bat dau van moi (st_init).
food_generator #(.Max_len(MAX_LEN)) u_food (
    .clk        (clk_25M),
    .rst        (rst),
    .spawn_req  (ate_food | st_init),
    .st_play    (st_play),
    .body_x     (body_x),
    .body_y     (body_y),
    .snake_len  (snake_len),
    .food_x     (food_x),
    .food_y     (food_y),
    .food_valid (food_valid)
);

// 10. RENDERER
// Ve ran, moi, chu va mau nen ra VGA
wire [3:0] vga_r, vga_g, vga_b;

renderer #(.MAX_LEN(MAX_LEN)) u_renderer (
    .clk        (clk_25M),
    .rst        (rst),
    .video_on   (video_on),
    .pixel_x    (pixel_x),
    .pixel_y    (pixel_y),
    .game_state (game_state),
    .body_x     (body_x),
    .body_y     (body_y),
    .snake_len  (snake_len),
    .food_x     (food_x),
    .food_y     (food_y),
    .food_valid (food_valid),
    .vga_r      (vga_r),
    .vga_g      (vga_g),
    .vga_b      (vga_b)
);

// 11. VGA OUTPUT
// Gan tin hieu dong bo va mau ra chan VGA.
// Renderer da tra mau 0 ngoai vung hien thi; mau, sync va VGA_BLANK deu
// tre 1 chu ky nen khop nhau theo tung pixel.
assign VGA_HS = hsync;
assign VGA_VS = vsync;

assign VGA_R = {vga_r, 6'b0};
assign VGA_G = {vga_g, 6'b0};
assign VGA_B = {vga_b, 6'b0};

endmodule