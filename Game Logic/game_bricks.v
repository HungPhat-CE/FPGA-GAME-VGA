// =====================================================================
// game_bricks: game 1 "BRICK BREAKER" - pha gach.
//
// Man choi (y 32..479): 10 x 6 vien gach 64 x 16 pixel o y 80..175, thanh
// do 80 x 8 pixel o y 448, bong 8 x 8 pixel.
// - Giu trai/phai: di chuyen thanh do. Len: phong bong dang nam tren thanh.
// - Bong nay o thanh do theo vi tri cham: cang ra mep cang xien.
// - Moi lan trung gach +1 diem. Gach bac (cung) can 2 lan dap: lan dau
//   thanh gach thuong. Tu level 2 co 1 hang gach bac, toi da 3 hang.
// - Pha het gach: len level, +10 diem, bong nhanh hon.
// - 3 mang; bong roi khoi day man hinh la mat 1 mang.
// Trang thai chi doi o frame_pulse (vung xoa doc) nen moi khung hinh ve tu
// 1 trang thai duy nhat. Mau pixel tinh o tang 0, lay qua thanh ghi ra
// tang 1 cua renderer.
// =====================================================================
module game_bricks (
    input  wire        clk,
    input  wire        rst,
    input  wire        frame_pulse,
    input  wire        st_init,
    input  wire        st_play,
    input  wire [3:0]  speed,
    input  wire        dir_valid,
    input  wire [1:0]  dir_req,
    input  wire [3:0]  hold,        // {DOWN, UP, LEFT, RIGHT}
    input  wire [9:0]  px,          // toa do pixel tang 0
    input  wire [9:0]  py,

    output reg         init_done,
    output reg         over,
    output wire [15:0] score,
    output reg  [3:0]  level,
    output reg  [23:0] rgb,         // mau pixel, co o tang 1
    output reg         ev_point,
    output reg         ev_bonus,
    output reg         ev_level,
    output reg         ev_die
);

localparam DIR_UP = 2'b10;
localparam [9:0] BRICK_Y = 10'd80;  // hang gach dau tien
localparam [9:0] PAD_Y   = 10'd448; // mat tren thanh do
localparam [9:0] PAD_W   = 10'd80;

// ---------------------------------------------------------------------
// Trang thai
// ---------------------------------------------------------------------
reg [59:0] alive;       // gach con (chi so = hang * 10 + cot)
reg [59:0] hard;        // gach bac chua bi dap lan nao
// Ban doc 64 bit: chi so 60..63 (ngoai vung gach) doc ra 0, khong vuot mang
wire [63:0] alive_rd = {4'b0000, alive};
wire [63:0] hard_rd  = {4'b0000, hard};
reg [9:0]  pad;         // canh trai thanh do (0..560)
reg [9:0]  bx, by;      // goc trai tren cua bong
reg signed [4:0] vx, vy;// van toc (pixel / khung hinh)
reg        stuck;       // bong nam tren thanh do, cho phong
reg        launch;      // da bam len, phong o khung hinh toi
reg [1:0]  lives;

// Do lon van toc doc: theo toc do chon o menu va level
wire [3:0] spd3 = (speed >= 4'd7) ? 4'd2 : (speed >= 4'd4) ? 4'd1 : 4'd0;
wire [3:0] lvl3 = (level >= 4'd6) ? 4'd2 : (level >= 4'd3) ? 4'd1 : 4'd0;
wire [3:0] vmag = 4'd3 + spd3 + lvl3;                  // 3..7
wire [9:0] pad_step = 10'd6 + {8'd0, speed[3:2]};      // 6..8 pixel

// Hang gach bac theo level: level 1: 0 hang, 2: 1, 3: 2, >=4: 3
function [59:0] hard_rows;
    input [3:0] lv;
    begin
        if (lv >= 4'd4)      hard_rows = {30'd0, {30{1'b1}}};
        else if (lv == 4'd3) hard_rows = {40'd0, {20{1'b1}}};
        else if (lv == 4'd2) hard_rows = {50'd0, {10{1'b1}}};
        else                 hard_rows = 60'd0;
    end
endfunction

// Van toc ngang theo vi tri cham tren thanh do (8 vung 10 pixel)
function signed [4:0] bounce_vx;
    input [2:0] z;
    case (z)
        3'd0: bounce_vx = -5'sd4;  3'd1: bounce_vx = -5'sd3;
        3'd2: bounce_vx = -5'sd2;  3'd3: bounce_vx = -5'sd1;
        3'd4: bounce_vx =  5'sd1;  3'd5: bounce_vx =  5'sd2;
        3'd6: bounce_vx =  5'sd3;  default: bounce_vx = 5'sd4;
    endcase
endfunction

// ---------------------------------------------------------------------
// Buoc di chuyen bong (to hop, dung o frame_pulse)
// ---------------------------------------------------------------------
wire signed [11:0] sx = $signed({2'b00, bx}) + vx;
wire signed [11:0] sy = $signed({2'b00, by}) + vy;

// Va tuong trai / phai / tren
wire hit_l = (sx < 0);
wire hit_r = (sx > 12'sd632);
wire hit_t = (sy < 12'sd32);
wire [10:0] rx = 11'd1264 - sx[10:0];                  // phan xa o canh phai x = 632
wire [9:0] wx = hit_l ? -sx[9:0] : hit_r ? rx[9:0] : sx[9:0];
wire [9:0] wy = hit_t ? (10'd64 - sy[9:0]) : sy[9:0];
wire signed [4:0] wvx = (hit_l || hit_r) ? -vx : vx;
wire signed [4:0] wvy = hit_t ? -vy : vy;

// Gach o tam bong moi
wire [9:0] ncx = wx + 10'd4;
wire [9:0] ncy = wy + 10'd4;
wire [9:0] nry = ncy - BRICK_Y;
wire       n_in  = (ncy >= BRICK_Y) && (ncy < BRICK_Y + 10'd96) && (ncx < 10'd640);
wire [2:0] n_row = nry[6:4];
wire [3:0] n_col = ncx[9:6];
wire [5:0] n_idx = {n_row, 3'b000} + {2'b00, n_row, 1'b0} + {2'b00, n_col};
wire       hit_b = n_in && alive_rd[n_idx];
// Tam bong cu cung hang voi o moi: bong vao tu canh ben -> doi chieu ngang
wire [9:0] ocy  = by + 10'd4;
wire [9:0] ory  = ocy - BRICK_Y;
wire       same_row = (ocy >= BRICK_Y) && (ocy < BRICK_Y + 10'd96) && (ory[6:4] == n_row);

// Thanh do: bong dang roi, mep duoi cat qua mat thanh, trung chieu ngang
wire [9:0] wy_b = wy + 10'd8;
wire       hit_p = (vy > 0) && (by + 10'd8 <= PAD_Y) && (wy_b > PAD_Y) &&
                   (wx + 10'd8 > pad) && (wx < pad + PAD_W);
wire [9:0] prel  = wx + 10'd4 - pad;                    // 0..87 khi trung
wire [6:0] pz7   = prel[6:0] / 7'd10;
wire [2:0] pzone = (prel >= 10'd70) ? 3'd7 : pz7[2:0];

wire miss = (wy >= 10'd480) && !hit_p;

wire [59:0] alive_hit = alive & ~(60'd1 << n_idx);
wire        cleared   = hit_b && !hard_rd[n_idx] && (alive_hit == 60'd0);

// ---------------------------------------------------------------------
// Logic game
// ---------------------------------------------------------------------
reg        add_go;
reg  [3:0] add_n;

always @(posedge clk or posedge rst) begin
    if (rst) begin
        init_done <= 1'b0;
        over      <= 1'b0;
        level     <= 4'd1;
        alive     <= 60'd0;
        hard      <= 60'd0;
        pad       <= 10'd280;
        bx        <= 10'd316;
        by        <= PAD_Y - 10'd8;
        vx        <= 5'sd0;
        vy        <= 5'sd0;
        stuck     <= 1'b1;
        launch    <= 1'b0;
        lives     <= 2'd3;
        add_go    <= 1'b0;
        add_n     <= 4'd0;
        {ev_point, ev_bonus, ev_level, ev_die} <= 4'b0000;
    end else begin
        add_go <= 1'b0;
        {ev_point, ev_bonus, ev_level, ev_die} <= 4'b0000;
        if (!st_init) init_done <= 1'b0;

        if (st_init && !init_done) begin
            // Van moi
            init_done <= 1'b1;
            over      <= 1'b0;
            level     <= 4'd1;
            alive     <= {60{1'b1}};
            hard      <= hard_rows(4'd1);
            pad       <= 10'd280;
            stuck     <= 1'b1;
            launch    <= 1'b0;
            lives     <= 2'd3;
        end else if (st_play) begin
            if (dir_valid && dir_req == DIR_UP && stuck)
                launch <= 1'b1;

            if (frame_pulse) begin
                // Thanh do
                if (hold[1] && !hold[0])
                    pad <= (pad > pad_step) ? pad - pad_step : 10'd0;
                else if (hold[0] && !hold[1])
                    pad <= (pad + pad_step < 10'd560) ? pad + pad_step : 10'd560;

                if (stuck) begin
                    // Bong theo thanh do cho toi khi phong
                    bx <= pad + 10'd36;
                    by <= PAD_Y - 10'd8;
                    if (launch) begin
                        stuck  <= 1'b0;
                        launch <= 1'b0;
                        vx     <= pad[4] ? -5'sd2 : 5'sd2;
                        vy     <= -$signed({1'b0, vmag});
                    end
                end else if (miss) begin
                    // Mat 1 mang
                    ev_die <= 1'b1;
                    if (lives == 2'd1) begin
                        lives <= 2'd0;
                        over  <= 1'b1;
                    end else begin
                        lives <= lives - 2'd1;
                        stuck <= 1'b1;
                    end
                end else if (hit_b) begin
                    // Trung gach: gach bac -> gach thuong, gach thuong -> vo
                    add_go   <= 1'b1;
                    add_n    <= 4'd1;
                    ev_point <= 1'b1;
                    if (hard[n_idx])
                        hard[n_idx] <= 1'b0;
                    else
                        alive[n_idx] <= 1'b0;
                    if (same_row) begin
                        // vao tu canh ben: giu x cu, doi chieu ngang
                        vx <= -wvx;
                        by <= wy;
                        vy <= wvy;
                    end else begin
                        bx <= wx;
                        vx <= wvx;
                        vy <= -wvy;
                    end
                    if (cleared) begin
                        // Qua man: +1 cho vien gach + 10 thuong, gach moi,
                        // bong ve thanh do
                        add_n    <= 4'd11;
                        ev_point <= 1'b0;
                        ev_level <= 1'b1;
                        if (level != 4'd9) level <= level + 4'd1;
                        alive <= {60{1'b1}};
                        hard  <= hard_rows((level != 4'd9) ? level + 4'd1 : level);
                        stuck <= 1'b1;
                    end
                end else if (hit_p) begin
                    bx <= wx;
                    by <= PAD_Y - 10'd8;
                    vx <= bounce_vx(pzone);
                    vy <= -$signed({1'b0, vmag});
                end else begin
                    bx <= wx;
                    by <= wy;
                    vx <= wvx;
                    vy <= wvy;
                end
            end
        end
    end
end

score_ctr u_score (
    .clk    (clk),
    .rst    (rst),
    .clr    (st_init),
    .add_go (add_go),
    .add_n  (add_n),
    .score  (score)
);

// ---------------------------------------------------------------------
// Ve (tang 0 -> thanh ghi -> tang 1)
// ---------------------------------------------------------------------
// Gach
wire [9:0] gy   = py - BRICK_Y;
wire       g_in = (py >= BRICK_Y) && (py < BRICK_Y + 10'd96);
wire [2:0] g_row = gy[6:4];
wire [3:0] g_col = px[9:6];
wire [5:0] g_idx = {g_row, 3'b000} + {2'b00, g_row, 1'b0} + {2'b00, g_col};
wire [5:0] gu   = px[5:0];
wire [3:0] gv   = gy[3:0];
wire       g_on = g_in && alive_rd[g_idx] && (gu >= 6'd2) && (gu <= 6'd61) &&
                  (gv >= 4'd1) && (gv <= 4'd14);
reg  [23:0] g_col_rgb;
always @(*) begin
    if (hard_rd[g_idx]) g_col_rgb = 24'hB8C0CC;
    else case (g_row)
        3'd0:    g_col_rgb = 24'hE04848;
        3'd1:    g_col_rgb = 24'hF08830;
        3'd2:    g_col_rgb = 24'hE8C838;
        3'd3:    g_col_rgb = 24'h58C858;
        3'd4:    g_col_rgb = 24'h40B0E0;
        default: g_col_rgb = 24'h7070F0;
    endcase
end
// Vien sang o tren, toi o duoi
function [23:0] light; input [23:0] c;
    light = {1'b1, c[23:17], 1'b1, c[15:9], 1'b1, c[7:1]};
endfunction
function [23:0] dark; input [23:0] c;
    dark = {1'b0, c[23:17], 1'b0, c[15:9], 1'b0, c[7:1]};
endfunction

// Thanh do
wire [9:0] pdx  = px - pad;
wire [9:0] pdy  = py - PAD_Y;
wire       p_on = (px >= pad) && (pdx < PAD_W) && (py >= PAD_Y) && (pdy < 10'd8) &&
                  !(((pdx < 10'd2) || (pdx > 10'd77)) && ((pdy == 10'd0) || (pdy == 10'd7)));

// Bong 8 x 8 bo tron
wire [9:0] bdx  = px - bx;
wire [9:0] bdy  = py - by;
reg  [7:0] bmask;
always @(*) begin
    case (bdy[2:0])
        3'd0, 3'd7: bmask = 8'b00111100;
        3'd1, 3'd6: bmask = 8'b01111110;
        default:    bmask = 8'b11111111;
    endcase
end
wire b_on = (px >= bx) && (bdx < 10'd8) && (py >= by) && (bdy < 10'd8) && bmask[3'd7 - bdx[2:0]];

// Mang con lai: cac bong nho o goc trai tren man choi
wire [9:0] lx  = px - 10'd8;
wire       l_on = (py >= 10'd38) && (py < 10'd44) && (px >= 10'd8) && (lx < 10'd36) &&
                  (lx[3:0] < 4'd6) && (lx[5:4] < lives);

always @(posedge clk or posedge rst) begin
    if (rst)
        rgb <= 24'h000000;
    else if (b_on)
        rgb <= (bdy[2:0] <= 3'd2 && bdx[2:0] <= 3'd3) ? 24'hFFFFFF : 24'hE0E8F0;
    else if (p_on)
        rgb <= (pdy == 10'd0 || pdy == 10'd1) ? 24'hB0F4FF : (pdy == 10'd7) ? 24'h1880A8 : 24'h40C8F0;
    else if (g_on)
        rgb <= (gv == 4'd1) ? light(g_col_rgb) : (gv == 4'd14) ? dark(g_col_rgb) : g_col_rgb;
    else if (l_on)
        rgb <= 24'hE0E8F0;
    else if (px[4:0] == 5'd0 || py[4:0] == 5'd0)
        rgb <= 24'h182238;
    else
        rgb <= 24'h101828;
end

endmodule
