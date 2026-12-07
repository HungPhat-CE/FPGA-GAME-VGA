module renderer #(
    parameter MAX_LEN = 64,

    parameter S_IDLE      = 3'd0,
    parameter S_INIT      = 3'd1,
    parameter S_PLAY      = 3'd2,
    parameter S_PAUSE     = 3'd3,
    parameter S_GAME_OVER = 3'd4
)(
    input wire clk,
    input wire rst,
    input wire video_on,

    input wire [9:0] pixel_x,
    input wire [9:0] pixel_y,

    input wire [2:0] game_state,

    input wire [MAX_LEN*6-1:0] body_x,
    input wire [MAX_LEN*5-1:0] body_y,
    input wire [6:0] snake_len,

    input wire [5:0] food_x,
    input wire [4:0] food_y,
    input wire food_valid,

    output reg [3:0] vga_r,
    output reg [3:0] vga_g,
    output reg [3:0] vga_b
);

// 1. BLINK
// Tao hieu ung nhap nhay theo frame
reg [5:0] frame_cnt; 

always @(posedge clk or posedge rst) begin
    if (rst) 
        frame_cnt <= 0;
    else if (pixel_x == 0 && pixel_y == 0)
        frame_cnt <= frame_cnt + 6'd1;
end

wire blink = frame_cnt[5];

// 2. GAME GRID
// Chia man hinh thanh luoi 16x16 cho ran va moi
wire [5:0] cell_x = pixel_x[9:4];
wire [4:0] cell_y = pixel_y[8:4];

// 3. TEXT RENDERER
// Dung luoi 8x8 de ve chu nho va ro hon
wire [6:0] text_x = pixel_x[9:3];
wire [5:0] text_y = pixel_y[8:3];

// START
wire in_start_y = (text_y >= 26) && (text_y <= 32);
wire [5:0] dy_s = text_y - 6'd26;
wire [4:0] ly_s = in_start_y ? dy_s[4:0] : 5'd31;

wire [6:0] lx_S = text_x - 7'd26;
wire is_S_s = (text_x >= 26 && text_x <= 30) && (
    (ly_s == 0 || ly_s == 3 || ly_s == 6) ||
    (lx_S == 0 && ly_s <= 3) ||
    (lx_S == 4 && ly_s >= 3)
);

wire [6:0] lx_T1 = text_x - 7'd32;
wire is_T1_s = (text_x >= 32 && text_x <= 36) && (
    (ly_s == 0) || (lx_T1 == 2)
);

wire [6:0] lx_A = text_x - 7'd38;
wire is_A_s = (text_x >= 38 && text_x <= 42) && (
    (ly_s == 0 || ly_s == 3) || (lx_A == 0 || lx_A == 4)
);

wire [6:0] lx_R = text_x - 7'd44;
wire is_R_s = (text_x >= 44 && text_x <= 48) && (
    (ly_s == 0 || ly_s == 3) ||
    (lx_R == 0) ||
    (lx_R == 4 && ly_s <= 3) || 
    (lx_R == 2 && ly_s == 4) ||
    (lx_R == 3 && ly_s == 5) ||
    (lx_R == 4 && ly_s == 6)
);

wire [6:0] lx_T2 = text_x - 7'd50;
wire is_T2_s = (text_x >= 50 && text_x <= 54) && (
    (ly_s == 0) || (lx_T2 == 2)
);

wire draw_START = in_start_y && (is_S_s || is_T1_s || is_A_s || is_R_s || is_T2_s);

// GAME
wire in_game_y = (text_y >= 21) && (text_y <= 27);
wire [5:0] dy_g = text_y - 6'd21;
wire [4:0] ly_g = in_game_y ? dy_g[4:0] : 5'd31;

wire [6:0] lx_G = text_x - 7'd28;
wire is_G_g = (text_x >= 28 && text_x <= 32) && (
    (lx_G == 0) ||
    (ly_g == 0) ||
    (ly_g == 6) ||
    (lx_G == 4 && ly_g >= 3) ||
    (lx_G >= 2 && ly_g == 3)
);

wire [6:0] lx_A_go = text_x - 7'd34;
wire is_A_go = (text_x >= 34 && text_x <= 38) && (
    (ly_g == 0 || ly_g == 3) || (lx_A_go == 0 || lx_A_go == 4)
);

wire [6:0] lx_M = text_x - 7'd40;
wire is_M_g = (text_x >= 40 && text_x <= 44) && (
    (lx_M == 0 || lx_M == 4) ||
    (lx_M == 1 && ly_g == 1) ||
    (lx_M == 2 && ly_g == 2) ||
    (lx_M == 3 && ly_g == 1)
);

wire [6:0] lx_E1 = text_x - 7'd46;
wire is_E1_g = (text_x >= 46 && text_x <= 50) && (
    (lx_E1 == 0) ||
    (ly_g == 0) ||
    (ly_g == 3 && lx_E1 <= 3) ||
    (ly_g == 6)
);

wire draw_GAME = in_game_y && (is_G_g || is_A_go || is_M_g || is_E1_g);

// OVER
wire in_over_y = (text_y >= 31) && (text_y <= 37);
wire [5:0] dy_o = text_y - 6'd31;
wire [4:0] ly_o = in_over_y ? dy_o[4:0] : 5'd31;

wire [6:0] lx_O = text_x - 7'd28;
wire is_O_g = (text_x >= 28 && text_x <= 32) && (
    (lx_O == 0) || (lx_O == 4) || (ly_o == 0) || (ly_o == 6)
);

wire [6:0] lx_V = text_x - 7'd34;
wire is_V_g = (text_x >= 34 && text_x <= 38) && (
    (lx_V == 0 && ly_o <= 4) ||
    (lx_V == 4 && ly_o <= 4) ||
    (lx_V == 1 && ly_o == 5) ||
    (lx_V == 3 && ly_o == 5) ||
    (lx_V == 2 && ly_o == 6)
);

wire [6:0] lx_E2 = text_x - 7'd40;
wire is_E2_g = (text_x >= 40 && text_x <= 44) && (
    (lx_E2 == 0) ||
    (ly_o == 0) ||
    (ly_o == 3 && lx_E2 <= 3) ||
    (ly_o == 6)
);

wire [6:0] lx_R_go = text_x - 7'd46;
wire is_R_go = (text_x >= 46 && text_x <= 50) && (
    (ly_o == 0 || ly_o == 3) ||
    (lx_R_go == 0) ||
    (lx_R_go == 4 && ly_o <= 3) ||
    (lx_R_go == 2 && ly_o == 4) ||
    (lx_R_go == 3 && ly_o == 5) ||
    (lx_R_go == 4 && ly_o == 6)
);

wire draw_OVER = in_over_y && (is_O_g || is_V_g || is_E2_g || is_R_go);
wire draw_GAMEOVER = draw_GAME || draw_OVER;

// PAUSE
wire in_pause_y = (text_y >= 26) && (text_y <= 32);
wire [5:0] dy_p = text_y - 6'd26;
wire [4:0] ly_p = in_pause_y ? dy_p[4:0] : 5'd31;

wire [6:0] lx_P = text_x - 7'd26;
wire is_P_p = (text_x >= 26 && text_x <= 30) && (
    (lx_P == 0) || (ly_p == 0) || (ly_p == 3) || (lx_P == 4 && ly_p <= 3)
);

wire [6:0] lx_A_p = text_x - 7'd32;
wire is_A_p = (text_x >= 32 && text_x <= 36) && (
    (ly_p == 0 || ly_p == 3) || (lx_A_p == 0 || lx_A_p == 4)
);

wire [6:0] lx_U = text_x - 7'd38;
wire is_U_p = (text_x >= 38 && text_x <= 42) && (
    (lx_U == 0) || (lx_U == 4) || (ly_p == 6)
);

wire [6:0] lx_S_p = text_x - 7'd44;
wire is_S_p = (text_x >= 44 && text_x <= 48) && (
    (ly_p == 0 || ly_p == 3 || ly_p == 6) ||
    (lx_S_p == 0 && ly_p <= 3) ||
    (lx_S_p == 4 && ly_p >= 3)
);

wire [6:0] lx_E_p = text_x - 7'd50;
wire is_E_p = (text_x >= 50 && text_x <= 54) && (
    (lx_E_p == 0) ||
    (ly_p == 0) ||
    (ly_p == 3 && lx_E_p <= 3) ||
    (ly_p == 6)
);

wire draw_PAUSE = in_pause_y && (is_P_p || is_A_p || is_U_p || is_S_p || is_E_p);

// 4. HEAD BODY FOOD
// Kiem tra vi tri dau ran, than ran va moi tren game grid
wire [5:0] head_x = body_x[0 +: 6];
wire [4:0] head_y = body_y[0 +: 5];
wire is_head = (cell_x == head_x) && (cell_y == head_y);

reg is_body;
integer i;

always @(*) begin
    is_body = 1'b0;

    for (i = 1; i < MAX_LEN; i = i + 1) begin
        if (i < snake_len &&
            (cell_x == body_x[i*6 +: 6]) &&
            (cell_y == body_y[i*5 +: 5])) begin
            is_body = 1'b1;
        end
    end
end

wire is_food = food_valid && (cell_x == food_x) && (cell_y == food_y);

// 5. COLOR LOGIC
// Xuat mau VGA theo trang thai game
always @(posedge clk or posedge rst) begin
    if (rst) begin
        {vga_r, vga_g, vga_b} <= 12'h000;
    end
    else if (!video_on) begin
        {vga_r, vga_g, vga_b} <= 12'h000;
    end
    else begin
        case (game_state)

            S_IDLE: begin
                if (draw_START)
                    {vga_r, vga_g, vga_b} <= 12'hFFF;
                else
                    {vga_r, vga_g, vga_b} <= 12'h00A;
            end

            S_INIT: begin
                {vga_r, vga_g, vga_b} <= (blink) ? 12'h031 : 12'h000;
            end

            S_PLAY: begin
                if (is_head)
                    {vga_r, vga_g, vga_b} <= 12'h0F8;
                else if (is_body)
                    {vga_r, vga_g, vga_b} <= 12'h0A5;
                else if (is_food)
                    {vga_r, vga_g, vga_b} <= 12'hF33;
                else
                    {vga_r, vga_g, vga_b} <= 12'h010; 
            end

            S_PAUSE: begin
                if (draw_PAUSE && blink)
                    {vga_r, vga_g, vga_b} <= 12'hFF0;
                else if (is_head || is_body)
                    {vga_r, vga_g, vga_b} <= 12'h444;
                else
                    {vga_r, vga_g, vga_b} <= 12'h001;
            end

            S_GAME_OVER: begin
                if (draw_GAMEOVER && blink)
                    {vga_r, vga_g, vga_b} <= 12'hFFF;
                else if (is_head || is_body)
                    {vga_r, vga_g, vga_b} <= 12'hF00;
                else
                    {vga_r, vga_g, vga_b} <= 12'h010;
            end

            default: begin
                {vga_r, vga_g, vga_b} <= 12'h000;
            end

        endcase
    end
end

endmodule
