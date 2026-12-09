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
    input  wire [9:0]  px,          // toa do pixel som 3 chu ky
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
// Buoc di chuyen bong, dung o frame_pulse.
// bx, by, vx, vy, pad, alive, hard chi doi o frame_pulse, nen buoc ke tiep
// duoc tinh lien tuc qua 4 tang thanh ghi (P0 -> P1 -> P2 -> P3): toi frame_pulse
// sau, ket qua da on dinh tu lau. Chia nho nhu vay de tang Fmax.
// ---------------------------------------------------------------------
// P0: vi tri moi chua xet tuong
reg signed [11:0] sx, sy;
reg signed [4:0]  p0_vx, p0_vy;
always @(posedge clk) begin
    sx    <= $signed({2'b00, bx}) + vx;
    sy    <= $signed({2'b00, by}) + vy;
    p0_vx <= vx;
    p0_vy <= vy;
end

// P1: phan xa o tuong trai / phai / tren
wire hit_l = (sx < 0);
wire hit_r = (sx > 12'sd632);
wire hit_t = (sy < 12'sd32);
wire [10:0] rx = 11'd1264 - sx[10:0];                  // phan xa o canh phai x = 632

reg  [9:0] wx, wy;
reg signed [4:0] wvx, wvy;
always @(posedge clk) begin
    wx  <= hit_l ? -sx[9:0] : hit_r ? rx[9:0] : sx[9:0];
    wy  <= hit_t ? (10'd64 - sy[9:0]) : sy[9:0];
    wvx <= (hit_l || hit_r) ? -p0_vx : p0_vx;
    wvy <= hit_t ? -p0_vy : p0_vy;
end

// P2: o gach o tam bong moi, thanh do, roi xuong day
wire [9:0] ncx = wx + 10'd4;
wire [9:0] ncy = wy + 10'd4;
wire [9:0] nry = ncy - BRICK_Y;
wire [2:0] n_row_c = nry[6:4];
wire [3:0] n_col_c = ncx[9:6];
// Tam bong cu cung hang voi o moi: bong vao tu canh ben -> doi chieu ngang
wire [9:0] ocy  = by + 10'd4;
wire [9:0] ory  = ocy - BRICK_Y;
// Thanh do: bong dang roi, mep duoi cat qua mat thanh, trung chieu ngang
wire [9:0] wy_b = wy + 10'd8;
wire       hit_p_c = (vy > 0) && (by + 10'd8 <= PAD_Y) && (wy_b > PAD_Y) &&
                     (wx + 10'd8 > pad) && (wx < pad + PAD_W);

reg        n_in, same_row, hit_p, miss;
reg  [5:0] n_idx;
reg  [9:0] prel;                                        // 0..87 khi trung thanh do
always @(posedge clk) begin
    n_in     <= (ncy >= BRICK_Y) && (ncy < BRICK_Y + 10'd96) && (ncx < 10'd640);
    n_idx    <= {n_row_c, 3'b000} + {2'b00, n_row_c, 1'b0} + {2'b00, n_col_c};
    same_row <= (ocy >= BRICK_Y) && (ocy < BRICK_Y + 10'd96) && (ory[6:4] == n_row_c);
    hit_p    <= hit_p_c;
    miss     <= (wy >= 10'd480) && !hit_p_c;
    prel     <= wx + 10'd4 - pad;
end

// P3: gach con khong, qua man khong, vung tren thanh do
wire [59:0] alive_hit = alive & ~(60'd1 << n_idx);

reg        hit_b, cleared;
reg  [2:0] pzone;
always @(posedge clk) begin
    hit_b   <= n_in && alive_rd[n_idx];
    cleared <= n_in && alive_rd[n_idx] && !hard_rd[n_idx] && (alive_hit == 60'd0);
    // prel / 10, gioi han 7 (so sanh song song thay cho phep chia)
    pzone   <= (prel >= 10'd70) ? 3'd7 : (prel >= 10'd60) ? 3'd6 : (prel >= 10'd50) ? 3'd5 :
               (prel >= 10'd40) ? 3'd4 : (prel >= 10'd30) ? 3'd3 : (prel >= 10'd20) ? 3'd2 :
               (prel >= 10'd10) ? 3'd1 : 3'd0;
end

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
// px, py la toa do som 3 chu ky (xem vga_sync): qua 1 thanh ghi vao (px0,
// py0) roi mau tinh qua 3 tang thanh ghi A -> B -> rgb, ra dung luc renderer
// o tang 1.
reg  [9:0] px0, py0;
always @(posedge clk) begin
    px0 <= px;
    py0 <= py;
end
//
// Tang A: hinh hoc theo toa do (o gach, thanh do, bong, mang, luoi nen)
// Gach
wire [9:0] gy   = py0 - BRICK_Y;
wire       g_in = (py0 >= BRICK_Y) && (py0 < BRICK_Y + 10'd96);
wire [2:0] g_row = gy[6:4];
wire [3:0] g_col = px0[9:6];
wire [5:0] g_idx = {g_row, 3'b000} + {2'b00, g_row, 1'b0} + {2'b00, g_col};
wire [5:0] gu   = px0[5:0];
wire [3:0] gv   = gy[3:0];
// Vien sang o tren, toi o duoi
function [23:0] light; input [23:0] c;
    light = {1'b1, c[23:17], 1'b1, c[15:9], 1'b1, c[7:1]};
endfunction
function [23:0] dark; input [23:0] c;
    dark = {1'b0, c[23:17], 1'b0, c[15:9], 1'b0, c[7:1]};
endfunction

// Thanh do
wire [9:0] pdx  = px0 - pad;
wire [9:0] pdy  = py0 - PAD_Y;
wire       p_on = (px0 >= pad) && (pdx < PAD_W) && (py0 >= PAD_Y) && (pdy < 10'd8) &&
                  !(((pdx < 10'd2) || (pdx > 10'd77)) && ((pdy == 10'd0) || (pdy == 10'd7)));

// Bong 8 x 8 bo tron
wire [9:0] bdx  = px0 - bx;
wire [9:0] bdy  = py0 - by;
reg  [7:0] bmask;
always @(*) begin
    case (bdy[2:0])
        3'd0, 3'd7: bmask = 8'b00111100;
        3'd1, 3'd6: bmask = 8'b01111110;
        default:    bmask = 8'b11111111;
    endcase
end
wire b_on = (px0 >= bx) && (bdx < 10'd8) && (py0 >= by) && (bdy < 10'd8) && bmask[3'd7 - bdx[2:0]];

// Mang con lai: cac bong nho o goc trai tren man choi
wire [9:0] lx  = px0 - 10'd8;
wire       l_on = (py0 >= 10'd38) && (py0 < 10'd44) && (px0 >= 10'd8) && (lx < 10'd36) &&
                  (lx[3:0] < 4'd6) && (lx[5:4] < lives);

reg        a_gin, a_b, a_bhl, a_p, a_l, a_grid;
reg  [5:0] a_gidx;
reg  [2:0] a_grow;
reg  [1:0] a_gv;                    // 1: vien tren, 2: vien duoi, 0: giua
reg  [1:0] a_pc;                    // 1: vien sang, 2: vien toi, 0: giua
always @(posedge clk) begin
    a_gin  <= g_in && (gu >= 6'd2) && (gu <= 6'd61) && (gv >= 4'd1) && (gv <= 4'd14);
    a_gidx <= g_idx;
    a_grow <= g_row;
    a_gv   <= (gv == 4'd1) ? 2'd1 : (gv == 4'd14) ? 2'd2 : 2'd0;
    a_b    <= b_on;
    a_bhl  <= (bdy[2:0] <= 3'd2 && bdx[2:0] <= 3'd3);
    a_p    <= p_on;
    a_pc   <= (pdy == 10'd0 || pdy == 10'd1) ? 2'd1 : (pdy == 10'd7) ? 2'd2 : 2'd0;
    a_l    <= l_on;
    a_grid <= (px0[4:0] == 5'd0 || py0[4:0] == 5'd0);
end

// Tang B: gach con / gach bac, mau gach
reg  [23:0] g_col_rgb;
always @(*) begin
    if (hard_rd[a_gidx]) g_col_rgb = 24'hB8C0CC;
    else case (a_grow)
        3'd0:    g_col_rgb = 24'hE04848;
        3'd1:    g_col_rgb = 24'hF08830;
        3'd2:    g_col_rgb = 24'hE8C838;
        3'd3:    g_col_rgb = 24'h58C858;
        3'd4:    g_col_rgb = 24'h40B0E0;
        default: g_col_rgb = 24'h7070F0;
    endcase
end

reg        b_g, b_b, b_bhl, b_p, b_l, b_grid;
reg  [1:0] b_gv, b_pc;
reg  [23:0] b_gc;
always @(posedge clk) begin
    b_g    <= a_gin && alive_rd[a_gidx];
    b_gc   <= g_col_rgb;
    b_gv   <= a_gv;
    b_b    <= a_b;
    b_bhl  <= a_bhl;
    b_p    <= a_p;
    b_pc   <= a_pc;
    b_l    <= a_l;
    b_grid <= a_grid;
end

// Tang C: chon mau
always @(posedge clk) begin
    if (b_b)
        rgb <= b_bhl ? 24'hFFFFFF : 24'hE0E8F0;
    else if (b_p)
        rgb <= (b_pc == 2'd1) ? 24'hB0F4FF : (b_pc == 2'd2) ? 24'h1880A8 : 24'h40C8F0;
    else if (b_g)
        rgb <= (b_gv == 2'd1) ? light(b_gc) : (b_gv == 2'd2) ? dark(b_gc) : b_gc;
    else if (b_l)
        rgb <= 24'hE0E8F0;
    else if (b_grid)
        rgb <= 24'h182238;
    else
        rgb <= 24'h101828;
end

endmodule
