// =====================================================================
// renderer: ve tung pixel cho man hinh 640x480.
//
// Bo cuc:  y 0..31   : thanh HUD (diem, level, thanh diem moi lon, diem cao)
//          y 32..479 : man choi 40 x 28 o, moi o 16 x 16 pixel
//
// Pipeline (vga_sync lam tre hsync/vsync/blank DLY = LA + 6 = 9 chu ky so
// voi toa do som pixel_x_e / pixel_y_e, LA = 3):
//   P0, P1, P2 (truoc tang 0, dung toa do som): thanh ghi toa do, chon dong
//           chu, toa do tuong doi so voi dau ran / moi lon / chu song, dia
//           chi o trong grid_ram va dia chi ROM chu (text_chars, tre 2).
//   Tang 0: khoang cach, vung HUD / man choi / khung.
//   Tang 1: co du lieu o luoi tu RAM va mau cua game khac (ext_rgb).
//   Tang 1b: chon mau nen; ma ky tu qua thanh ghi roi vao font_rom.
//   Tang 2: cac lop phu (dau ran, ghost, moi lon, chu LEVEL UP, ...).
//   Tang 3: font_rom tra bit (tre 2); tang o: chon bit font.
//   Thanh ghi ra (o I/O): mau VGA, cung luc voi hsync / vsync / blank.
//
// Ran truot muot: dau ran la 1 sprite 16x16 dich dan tu o cu sang o moi
// theo move_off; o duoi cu (ghost) rut ngan dan theo cung nhip.
// =====================================================================
module renderer #(
    parameter N_GAMES = 1           // so game da co trong menu (1..6)
)(
    input  wire        clk,
    input  wire        rst,

    input  wire        video_on,
    input  wire [9:0]  pixel_x,
    input  wire [9:0]  pixel_y,
    input  wire [9:0]  pixel_x_e,   // toa do som 3 chu ky (thang tu bo dem)
    input  wire [9:0]  pixel_y_e,
    input  wire        frame_pulse,

    input  wire [2:0]  game_state,
    input  wire [2:0]  game_sel,    // 0 = Snake, 1..5 = cac game khac
    input  wire [23:0] ext_rgb,     // mau man choi cua game khac (co o tang 1)

    // grid_ram cong B
    output wire [10:0] cell_addr,
    input  wire [7:0]  cell_data,

    // Trang thai game
    input  wire        dead,
    input  wire [5:0]  head_x,
    input  wire [4:0]  head_y,
    input  wire [1:0]  head_dir,
    input  wire [5:0]  tail_x,
    input  wire [4:0]  tail_y,
    input  wire        ghost_valid,
    input  wire [5:0]  ghost_x,
    input  wire [4:0]  ghost_y,
    input  wire [1:0]  ghost_dir,
    input  wire        ghost_s,
    input  wire [4:0]  move_off,
    input  wire        food_valid,
    input  wire [5:0]  food_x,
    input  wire [4:0]  food_y,
    input  wire        big_valid,
    input  wire [5:0]  big_x,
    input  wire [4:0]  big_y,
    input  wire [3:0]  big_pts,
    input  wire [3:0]  level,
    input  wire [3:0]  speed,
    input  wire [15:0] score_bcd,
    input  wire [15:0] hi_bcd,
    input  wire [95:0] hi_all,      // diem cao 6 game (dong menu)
    input  wire        new_hi,
    input  wire        level_up_show,

    output reg  [7:0]  vga_r,
    output reg  [7:0]  vga_g,
    output reg  [7:0]  vga_b
);

localparam S_IDLE = 3'd0, S_INIT = 3'd1, S_PLAY = 3'd2, S_PAUSE = 3'd3, S_OVER = 3'd4;
localparam DIR_RIGHT = 2'b00, DIR_LEFT = 2'b01, DIR_UP = 2'b10, DIR_DOWN = 2'b11;
localparam T_EMPTY = 2'b00, T_SNAKE = 2'b01, T_WALL = 2'b10;

wire st_idle  = (game_state == S_IDLE);
wire st_play  = (game_state == S_PLAY);
wire st_pause = (game_state == S_PAUSE);
wire st_over  = (game_state == S_OVER);

// ---------------------------------------------------------------------
// Bo dem khung hinh cho hoat anh
// ---------------------------------------------------------------------
reg [7:0] fc;          // dem khung hinh (nhap nhay, le ran, moi dap)
reg [9:0] tt;          // vi tri dau ran o man hinh chinh (0..895)
always @(posedge clk or posedge rst) begin
    if (rst) begin
        fc <= 8'd0;
        tt <= 10'd0;
    end else if (frame_pulse) begin
        fc <= fc + 8'd1;
        if (!st_idle || tt >= 10'd894) tt <= 10'd0;
        else                           tt <= tt + 10'd2;
    end
end

// Song sin bien do 20 pixel, chu ky 128 pixel (cho ran o man hinh chinh)
function signed [6:0] wave;
    input [5:0] i;
    reg [4:0] m;
    begin
        case (i[4:0])
            5'd0:  m = 5'd0;  5'd1:  m = 5'd2;  5'd2:  m = 5'd4;  5'd3:  m = 5'd6;
            5'd4:  m = 5'd8;  5'd5:  m = 5'd9;  5'd6:  m = 5'd11; 5'd7:  m = 5'd13;
            5'd8:  m = 5'd14; 5'd9:  m = 5'd15; 5'd10: m = 5'd17; 5'd11: m = 5'd18;
            5'd12: m = 5'd18; 5'd13: m = 5'd19; 5'd14: m = 5'd20; 5'd15: m = 5'd20;
            5'd16: m = 5'd20; 5'd17: m = 5'd20; 5'd18: m = 5'd20; 5'd19: m = 5'd19;
            5'd20: m = 5'd18; 5'd21: m = 5'd18; 5'd22: m = 5'd17; 5'd23: m = 5'd15;
            5'd24: m = 5'd14; 5'd25: m = 5'd13; 5'd26: m = 5'd11; 5'd27: m = 5'd9;
            5'd28: m = 5'd8;  5'd29: m = 5'd6;  5'd30: m = 5'd4;  default: m = 5'd2;
        endcase
        wave = i[5] ? -$signed({2'b00, m}) : $signed({2'b00, m});
    end
endfunction

// =====================================================================
// TANG TRUOC P0, P1, P2: tinh tu toa do som 3 chu ky (pixel_x_e, pixel_y_e).
// P0 chi lay toa do qua thanh ghi (giam fanout cua bo dem); thanh ghi P1
// giu gia tri cua pixel se vao tang 0 o chu ky sau, thanh ghi P2 giu gia
// tri cua pixel dang o tang 0. Cac phep tru toa do, chon dong chu va doc ROM
// chu duoc lam truoc o day nen tang 0 va 1 ngan hon.
// =====================================================================
reg  [9:0] p0_x, p0_y;
reg  signed [6:0] p0_wv;            // song sin cua x (cho ran o man hinh chinh)
always @(posedge clk) begin
    p0_x  <= pixel_x_e;
    p0_y  <= pixel_y_e;
    p0_wv <= wave(pixel_x_e[7:2]);
end
wire [9:0] ex = p0_x;
wire [9:0] ey = p0_y;

// --- Chu: chon dong theo trang thai va toa do y (som)
reg  [4:0]  ln;        // so dong (0 = khong co chu)
reg  [9:0]  lx0, ly0;  // goc trai tren
reg  [5:0]  llen;      // so ky tu
reg         lbig;      // 1: chu 32x32, 0: chu 16x16
always @(*) begin
    ln = 5'd0; lx0 = 10'd0; ly0 = 10'd0; llen = 6'd0; lbig = 1'b0;
    if (st_idle) begin
        // Menu chon game
        if      (ey >= 10'd40  && ey < 10'd72)  begin ln = 5'd2;  lx0 = 10'd160; ly0 = 10'd40;  llen = 6'd10; lbig = 1'b1; end
        else if (ey >= 10'd84  && ey < 10'd100) begin ln = 5'd3;  lx0 = 10'd192; ly0 = 10'd84;  llen = 6'd16; end
        else if (ey >= 10'd124 && ey < 10'd140) begin ln = 5'd5;                               lx0 = 10'd96;  ly0 = 10'd124; llen = 6'd28; end
        else if (ey >= 10'd148 && ey < 10'd164) begin ln = (N_GAMES > 1) ? 5'd6  : 5'd0; lx0 = 10'd96;  ly0 = 10'd148; llen = 6'd28; end
        else if (ey >= 10'd172 && ey < 10'd188) begin ln = (N_GAMES > 2) ? 5'd7  : 5'd0; lx0 = 10'd96;  ly0 = 10'd172; llen = 6'd28; end
        else if (ey >= 10'd196 && ey < 10'd212) begin ln = (N_GAMES > 3) ? 5'd20 : 5'd0; lx0 = 10'd96;  ly0 = 10'd196; llen = 6'd28; end
        else if (ey >= 10'd220 && ey < 10'd236) begin ln = (N_GAMES > 4) ? 5'd21 : 5'd0; lx0 = 10'd96;  ly0 = 10'd220; llen = 6'd28; end
        else if (ey >= 10'd244 && ey < 10'd260) begin ln = (N_GAMES > 5) ? 5'd22 : 5'd0; lx0 = 10'd96;  ly0 = 10'd244; llen = 6'd28; end
        else if (ey >= 10'd284 && ey < 10'd300) begin ln = 5'd18; lx0 = 10'd224; ly0 = 10'd284; llen = 6'd12; end
        else if (ey >= 10'd332 && ey < 10'd348) begin ln = 5'd23 + {2'b00, game_sel}; lx0 = 10'd64; ly0 = 10'd332; llen = 6'd32; end
        else if (ey >= 10'd364 && ey < 10'd380) begin ln = 5'd17; lx0 = 10'd80;  ly0 = 10'd364; llen = 6'd30; end
        else if (ey >= 10'd396 && ey < 10'd412) begin ln = fc[5] ? 5'd0 : 5'd4; lx0 = 10'd176; ly0 = 10'd396; llen = 6'd18; end
    end else begin
        if (ey >= 10'd8 && ey < 10'd24) begin
            ln = 5'd1; lx0 = 10'd0; ly0 = 10'd8; llen = 6'd40;
        end else if (st_pause) begin
            if      (ey >= 10'd208 && ey < 10'd240) begin ln = 5'd9;  lx0 = 10'd224; ly0 = 10'd208; llen = 6'd6; lbig = 1'b1; end
            else if (ey >= 10'd256 && ey < 10'd272) begin ln = 5'd10; lx0 = 10'd176; ly0 = 10'd256; llen = 6'd18; end
        end else if (st_over) begin
            if      (ey >= 10'd176 && ey < 10'd208) begin ln = 5'd11; lx0 = 10'd176; ly0 = 10'd176; llen = 6'd9; lbig = 1'b1; end
            else if (ey >= 10'd232 && ey < 10'd248) begin ln = 5'd12; lx0 = 10'd240; ly0 = 10'd232; llen = 6'd10; end
            else if (ey >= 10'd264 && ey < 10'd280) begin ln = (new_hi && !fc[4]) ? 5'd13 : 5'd0; lx0 = 10'd200; ly0 = 10'd264; llen = 6'd15; end
            else if (ey >= 10'd304 && ey < 10'd320) begin ln = 5'd14; lx0 = 10'd176; ly0 = 10'd304; llen = 6'd18; end
            else if (ey >= 10'd328 && ey < 10'd344) begin ln = 5'd15; lx0 = 10'd192; ly0 = 10'd328; llen = 6'd16; end
        end else if (st_play && level_up_show && !fc[3]) begin
            if (ey >= 10'd208 && ey < 10'd240) begin ln = 5'd16; lx0 = 10'd176; ly0 = 10'd208; llen = 6'd9; lbig = 1'b1; end
        end
    end
end


// grid_ram cong B co them thanh ghi ra (tre 2 chu ky): dia chi lay tu toa do
// som qua 1 thanh ghi = dia chi cua pixel ke tiep, du lieu o ra dung o tang 1.
wire [9:0]  efy = ey - 10'd32;
reg  [10:0] cell_addr_r;
always @(posedge clk) cell_addr_r <= {efy[8:4], ex[9:4]};
assign cell_addr = cell_addr_r;

// --- Thanh ghi P1
reg  [9:0]  p1_x, p1_y;
reg  [4:0]  p1_ln;
reg  [9:0]  p1_lx0, p1_ly0;
reg  [5:0]  p1_llen;
reg         p1_lbig;
reg  signed [10:0] p1_tyc;
reg  [10:0] p1_dxh, p1_dyh, p1_bxa, p1_bya;
always @(posedge clk) begin
    p1_x    <= ex;
    p1_y    <= ey;
    p1_ln   <= ln;
    p1_lx0  <= lx0;
    p1_ly0  <= ly0;
    p1_llen <= llen;
    p1_lbig <= lbig;
    // Ran o man hinh chinh: di theo duong sin co dinh, dau o x = tt
    p1_tyc  <= 11'sd446 + p0_wv;
    // Sprite dau ran va moi lon: toa do tuong doi
    p1_dxh  <= {1'b0, ex} - {1'b0, head_x, 4'b0000};
    p1_dyh  <= {1'b0, ey} - ({2'b00, head_y, 4'b0000} + 11'd32);
    p1_bxa  <= {1'b0, ex} - {1'b0, big_x, 4'b0000};
    p1_bya  <= {1'b0, ey} - ({2'b00, big_y, 4'b0000} + 11'd32);
end

// --- P2: vi tri ky tu trong dong, dia chi ROM chu (ky tu ra o tang 0 va
// qua them 1 thanh ghi trong text_chars, co o tang 1)
wire [10:0] trx    = {1'b0, p1_x} - {1'b0, p1_lx0};
wire [9:0]  try_   = p1_y - p1_ly0;
wire [5:0]  tidx_p = p1_lbig ? trx[10:5] : trx[9:4];
wire [2:0]  tcol_p = p1_lbig ? trx[4:2]  : trx[3:1];
wire [2:0]  trow_p = p1_lbig ? try_[4:2] : try_[3:1];
wire        ten_p  = (p1_ln != 5'd0) && !trx[10] && (tidx_p < p1_llen);
wire [7:0]  tch1;          // ma ky tu, co o tang 1

text_chars u_text (
    .clk       (clk),
    .line      (p1_ln),
    .idx       (tidx_p),
    .score_bcd (score_bcd),
    .hi_bcd    (hi_bcd),
    .hi_all    (hi_all),
    .level     (level),
    .speed     (speed),
    .game_sel  (game_sel),
    .ch        (tch1)
);

// Sprite dau ran: hp = vi tri doc theo huong di (0 = co, 15 = mom,
// 16..19 = luoi), hq = vi tri ngang. Hop sprite lui lai (16 - move_off).
wire [10:0] offw = {6'd0, move_off};

reg  [4:0]  p2_ln;
reg  [5:0]  p2_tidx;
reg  [2:0]  p2_tcol, p2_trow;
reg         p2_ten;
reg  [10:0] p2_tdy, p2_thx, p2_trel;
reg  [10:0] p2_hp0, p2_hq0;
reg         p2_bigin;
reg  [4:0]  p2_ba, p2_bb;
always @(posedge clk) begin
    p2_ln   <= p1_ln;
    p2_tidx <= tidx_p;
    p2_tcol <= tcol_p;
    p2_trow <= trow_p;
    p2_ten  <= ten_p;
    p2_tdy  <= {1'b0, p1_y} - p1_tyc;           // > 0: duoi duong tam
    p2_thx  <= {1'b0, p1_x} - {1'b0, tt};       // px - dau
    p2_trel <= {1'b0, tt} - {1'b0, p1_x};       // khoang cach toi dau
    case (head_dir)
        DIR_RIGHT: begin p2_hp0 <= p1_dxh + 11'd16 - offw; p2_hq0 <= p1_dyh; end
        DIR_LEFT : begin p2_hp0 <= 11'd31 - p1_dxh - offw; p2_hq0 <= p1_dyh; end
        DIR_UP   : begin p2_hp0 <= 11'd31 - p1_dyh - offw; p2_hq0 <= p1_dxh; end
        default  : begin p2_hp0 <= p1_dyh + 11'd16 - offw; p2_hq0 <= p1_dxh; end
    endcase
    p2_bigin <= big_valid && (p1_bxa < 11'd32) && (p1_bya < 11'd32);
    p2_ba    <= p1_bxa[4:0];
    p2_bb    <= p1_bya[4:0];
end

// Binh phuong so 5 bit bang bang tra (logic thuong, khong dung bo nhan)
function [9:0] sq5;
    input [4:0] a;
    case (a)
        5'd0: sq5 = 10'd0;
        5'd1: sq5 = 10'd1;
        5'd2: sq5 = 10'd4;
        5'd3: sq5 = 10'd9;
        5'd4: sq5 = 10'd16;
        5'd5: sq5 = 10'd25;
        5'd6: sq5 = 10'd36;
        5'd7: sq5 = 10'd49;
        5'd8: sq5 = 10'd64;
        5'd9: sq5 = 10'd81;
        5'd10: sq5 = 10'd100;
        5'd11: sq5 = 10'd121;
        5'd12: sq5 = 10'd144;
        5'd13: sq5 = 10'd169;
        5'd14: sq5 = 10'd196;
        5'd15: sq5 = 10'd225;
        5'd16: sq5 = 10'd256;
        5'd17: sq5 = 10'd289;
        5'd18: sq5 = 10'd324;
        5'd19: sq5 = 10'd361;
        5'd20: sq5 = 10'd400;
        5'd21: sq5 = 10'd441;
        5'd22: sq5 = 10'd484;
        5'd23: sq5 = 10'd529;
        5'd24: sq5 = 10'd576;
        5'd25: sq5 = 10'd625;
        5'd26: sq5 = 10'd676;
        5'd27: sq5 = 10'd729;
        5'd28: sq5 = 10'd784;
        5'd29: sq5 = 10'd841;
        5'd30: sq5 = 10'd900;
        5'd31: sq5 = 10'd961;
    endcase
endfunction

// =====================================================================
// TANG 0
// =====================================================================
wire [9:0]  px = pixel_x;
wire [9:0]  py = pixel_y;
wire [9:0]  fy = py - 10'd32;              // y trong man choi
wire [5:0]  cx0 = px[9:4];
wire [4:0]  cy0 = fy[8:4];

wire in_field0 = video_on && (py >= 10'd32);

// So am bi tran thanh so rat lon nen phep so sanh khong dau loai luon
wire head_in0 = in_field0 && (p2_hp0 < 11'd20) && (p2_hq0 < 11'd16);

// --- Moi lon 2x2 o (32x32 pixel): ban kinh binh phuong tinh truoc
wire big_in0 = in_field0 && p2_bigin;
wire [3:0] dba0 = p2_ba[4] ? p2_ba[3:0] : ~p2_ba[3:0];
wire [3:0] dbb0 = p2_bb[4] ? p2_bb[3:0] : ~p2_bb[3:0];
wire [10:0] br20 = {1'b0, sq5({dba0, 1'b1})} + {1'b0, sq5({dbb0, 1'b1})};   // |2a - 31|^2 + ...

// --- Qua tao: ban kinh binh phuong theo vi tri trong o
wire [3:0] u0  = px[3:0];
wire [3:0] v0  = py[3:0];
wire [2:0] du0 = u0[3] ? u0[2:0] : ~u0[2:0];
wire [4:0] fay0 = (v0 >= 4'd9) ? ({v0, 1'b0} - 5'd17) : (5'd17 - {v0, 1'b0});
wire [9:0] fr20 = sq5({du0, 1'b1}) + sq5(fay0);

// --- O dac biet
wire is_head0  = (cx0 == head_x) && (cy0 == head_y);
wire is_tail0  = (cx0 == tail_x) && (cy0 == tail_y);
wire is_ghost0 = ghost_valid && (cx0 == ghost_x) && (cy0 == ghost_y);
wire is_food0  = food_valid && (cx0 == food_x) && (cy0 == food_y);

// --- Ran o man hinh chinh: khoang cach tuyet doi toi duong tam va toi dau
wire [10:0] t_hd0  = p2_thx - 11'd4;
wire [10:0] t_ady0 = p2_tdy[10] ? (~p2_tdy + 11'd1) : p2_tdy;
wire [10:0] t_ahd0 = t_hd0[10]  ? (~t_hd0  + 11'd1) : t_hd0;
wire        t_near0 = (t_ady0 <= 11'd9) && (t_ahd0 <= 11'd9);
wire [7:0]  t_hr20  = sq5(t_ahd0[4:0]) + sq5(t_ady0[4:0]);   // dung khi t_near0

// --- Chu
wire t_en0 = video_on && p2_ten;

// Mau chu theo dong
reg [23:0] tcolor0;
always @(*) begin
    case (p2_ln)
        5'd1: begin
            if      (p2_tidx >= 6'd7  && p2_tidx <= 6'd10) tcolor0 = 24'hFFFFFF;  // diem
            else if (p2_tidx == 6'd14 || p2_tidx == 6'd19) tcolor0 = 24'h60E0FF;  // level, toc do
            else if (p2_tidx >= 6'd35)                  tcolor0 = 24'hFFB040;  // diem cao
            else                                     tcolor0 = 24'h90A4C8;
        end
        5'd2:  tcolor0 = (p2_trow <= 3'd2) ? 24'hA8F8A0 : (p2_trow <= 3'd5) ? 24'h48D848 : 24'h2A9A2A;
        5'd3:  tcolor0 = 24'h88A0B0;
        5'd4:  tcolor0 = 24'hFFE060;
        // Dong menu: game dang chon sang mau vang
        5'd5:  tcolor0 = (game_sel == 3'd0) ? 24'hFFE060 : 24'h90A4C8;
        5'd6:  tcolor0 = (game_sel == 3'd1) ? 24'hFFE060 : 24'h90A4C8;
        5'd7:  tcolor0 = (game_sel == 3'd2) ? 24'hFFE060 : 24'h90A4C8;
        5'd20: tcolor0 = (game_sel == 3'd3) ? 24'hFFE060 : 24'h90A4C8;
        5'd21: tcolor0 = (game_sel == 3'd4) ? 24'hFFE060 : 24'h90A4C8;
        5'd22: tcolor0 = (game_sel == 3'd5) ? 24'hFFE060 : 24'h90A4C8;
        5'd17: tcolor0 = 24'hA0A8B0;
        5'd8:  tcolor0 = 24'hFFB040;
        5'd9:  tcolor0 = 24'h60B0FF;
        5'd11: tcolor0 = 24'hFF5050;
        5'd12: tcolor0 = 24'hFFFFFF;
        5'd13: tcolor0 = 24'hFFD040;
        5'd14: tcolor0 = 24'hFFE060;
        5'd15: tcolor0 = 24'hA0A8B0;
        5'd16: tcolor0 = 24'hFFE040;
        5'd18: tcolor0 = (p2_tidx == 6'd9) ? 24'hFFFFFF : 24'h60E0FF;
        default: tcolor0 = 24'hC8D0D8;
    endcase
end

// --- Thanh ghi tang 0 -> 1
reg        s1_vid, s1_field;
reg [9:0]  s1_px, s1_py;
reg        s1_head_in;
reg [4:0]  s1_hp;
reg [3:0]  s1_hq;
reg        s1_big_in;
reg [4:0]  s1_ba, s1_bb;
reg        s1_is_head, s1_is_tail, s1_is_ghost, s1_is_food;
reg [10:0] s1_tdy, s1_trel, s1_thx, s1_tady;
reg        s1_tnear;
reg [7:0]  s1_thr2;
reg [9:0]  s1_fr2;
reg [10:0] s1_br2;
reg        s1_t_en;
reg [2:0]  s1_t_row, s1_t_col;
reg [23:0] s1_t_rgb;

always @(posedge clk or posedge rst) begin
    if (rst) begin
        s1_vid <= 1'b0; s1_field <= 1'b0;
        s1_px <= 10'd0; s1_py <= 10'd0;
        s1_head_in <= 1'b0; s1_hp <= 5'd0; s1_hq <= 4'd0;
        s1_big_in <= 1'b0; s1_ba <= 5'd0; s1_bb <= 5'd0;
        s1_is_head <= 1'b0; s1_is_tail <= 1'b0; s1_is_ghost <= 1'b0; s1_is_food <= 1'b0;
        s1_tdy <= 11'd0; s1_trel <= 11'd0; s1_thx <= 11'd0; s1_tady <= 11'd0;
        s1_tnear <= 1'b0; s1_thr2 <= 8'd0; s1_fr2 <= 10'd0; s1_br2 <= 11'd0;
        s1_t_en <= 1'b0; s1_t_row <= 3'd0; s1_t_col <= 3'd0;
        s1_t_rgb <= 24'd0;
    end else begin
        s1_vid      <= video_on;
        s1_field    <= in_field0;
        s1_px       <= px;
        s1_py       <= py;
        s1_head_in  <= head_in0;
        s1_hp       <= p2_hp0[4:0];
        s1_hq       <= p2_hq0[3:0];
        s1_big_in   <= big_in0;
        s1_ba       <= p2_ba;
        s1_bb       <= p2_bb;
        s1_br2      <= br20;
        s1_fr2      <= fr20;
        s1_is_head  <= is_head0;
        s1_is_tail  <= is_tail0;
        s1_is_ghost <= is_ghost0;
        s1_is_food  <= is_food0;
        s1_tdy      <= p2_tdy;
        s1_trel     <= p2_trel;
        s1_thx      <= p2_thx;
        s1_tady     <= t_ady0;
        s1_tnear    <= t_near0;
        s1_thr2     <= t_hr20;
        s1_t_en     <= t_en0;
        s1_t_row    <= p2_trow;
        s1_t_col    <= p2_tcol;
        s1_t_rgb    <= tcolor0;
    end
end

// =====================================================================
// TANG 1
// =====================================================================
wire [3:0] u  = s1_px[3:0];
wire [3:0] v  = s1_py[3:0];
wire [2:0] du = u[3] ? u[2:0] : ~u[2:0];   // khoang cach toi truc giua o (0..7)
wire [2:0] dv = v[3] ? v[2:0] : ~v[2:0];

function [2:0] min3; input [2:0] a, b; min3 = (a < b) ? a : b; endfunction
function [2:0] max3; input [2:0] a, b; max3 = (a > b) ? a : b; endfunction

// ---------------- Than ran (tu o luoi) ----------------
wire [1:0] ct = cell_data[7:6];
wire [1:0] cf = cell_data[5:4];
wire [1:0] cb = cell_data[3:2];
wire       c_bulge = cell_data[1];
wire       c_str   = cell_data[0];

wire [2:0] bw = c_bulge ? 3'd6 : 3'd5;      // nua be rong than
// O duoi chi noi sang o ghost khi ghost con dang rut
// (ghost_valid, move_off chi doi trong vung xoa doc ngay sau frame_pulse nen
// lay qua thanh ghi khong doi hinh)
reg  tail_link;
always @(posedge clk) tail_link <= ghost_valid && (move_off != 5'd16);
wire use_b     = !s1_is_tail || tail_link;

wire cR = (cf == DIR_RIGHT) || (use_b && cb == DIR_RIGHT);
wire cL = (cf == DIR_LEFT ) || (use_b && cb == DIR_LEFT );
wire cU = (cf == DIR_UP   ) || (use_b && cb == DIR_UP   );
wire cD = (cf == DIR_DOWN ) || (use_b && cb == DIR_DOWN );

wire inH = (cR &&  u[3] && dv <= bw) || (cL && !u[3] && dv <= bw);
wire inV = (cD &&  v[3] && du <= bw) || (cU && !v[3] && du <= bw);
wire [3:0] dsum = {1'b0, du} + {1'b0, dv};
wire [3:0] cut  = {bw, 1'b0} - 4'd2;        // bo goc tron
wire core = (du <= bw) && (dv <= bw) && (dsum <= cut);

wire body_hit = s1_field && (ct == T_SNAKE) && !s1_is_head && (core || inH || inV);
wire [2:0] bs = (inH && inV) ? min3(du, dv) :
                inH          ? dv :
                inV          ? du : max3(du, dv);
wire body_edge = (bs >= bw) || (!inH && !inV && dsum >= cut);

// ---------------- O duoi cu dang rut (ghost) ----------------
wire [3:0] pg = (ghost_dir == DIR_RIGHT) ? u :
                (ghost_dir == DIR_LEFT ) ? ~u :
                (ghost_dir == DIR_UP   ) ? ~v : v;
wire [2:0] gx  = ghost_dir[1] ? du : dv;   // khoang cach ngang so voi truc
wire [4:0] gd  = {1'b0, pg} - move_off;
wire       g_on = ({1'b0, pg} >= move_off);
wire [2:0] ghw = (gd[4:1] >= 4'd3) ? 3'd5 : (3'd2 + gd[3:1]);
wire ghost_hit  = s1_field && s1_is_ghost && g_on && (gx <= ghw);
wire ghost_edge = (gx == ghw);

// ---------------- Dau ran ----------------
wire [4:0] hp = s1_hp;
wire [3:0] hq = s1_hq;
wire [2:0] cq = hq[3] ? hq[2:0] : ~hq[2:0];
wire [4:0] dp = hp - 5'd8;
wire [6:0] hr2 = sq5({2'b00, dp[2:0]}) + sq5({2'b00, cq});
wire head_shape = s1_head_in &&
                  ((hp < 5'd2)  ? (cq <= 3'd5) :
                   (hp < 5'd4)  ? (cq <= 3'd6) :
                   (hp <= 5'd8) ? 1'b1 :
                   (hp <= 5'd15) && (hr2 <= 7'd52));
wire head_edge = (hp < 5'd2) ? (cq == 3'd5) : (hp < 5'd4) ? (cq == 3'd6) :
                 (hp <= 5'd8) ? (cq == 3'd7) : (hr2 >= 7'd37);
wire eye_w  = (hp >= 5'd7)  && (hp <= 5'd11) && (cq >= 3'd3) && (cq <= 3'd6);
wire eye_p  = (hp >= 5'd9)  && (hp <= 5'd11) && (cq >= 3'd4) && (cq <= 3'd5);
wire [2:0] xe_p = hp[2:0];                  // hp 8..12 -> 0..4
wire [2:0] xe_c = cq - 3'd2;                // cq 2..6 -> 0..4
wire eye_x  = (hp >= 5'd8) && (hp <= 5'd12) && (cq >= 3'd2) && (cq <= 3'd6) &&
              ((xe_p == xe_c) || (xe_p == 3'd4 - xe_c));
wire nostril = (hp == 5'd13) && (cq == 3'd2);
wire tongue_out = !dead && (fc[6:2] == 5'd0 || fc[6:2] == 5'd2);
wire tongue = s1_head_in && tongue_out &&
              (((hp >= 5'd15) && (hp <= 5'd18) && (cq == 3'd0)) ||
               ((hp == 5'd19) && (cq == 3'd1)));

// ---------------- Moi thuong (qua tao) ----------------
wire [4:0] fax = {du, 1'b1};                              // |2u - 15|
wire [4:0] fay = (v >= 4'd9) ? ({v, 1'b0} - 5'd17) : (5'd17 - {v, 1'b0});
wire [9:0] fr2 = s1_fr2;                                  // fax^2 + fay^2
reg  [9:0] fpulse;
always @(*) begin
    case (fc[5:3])
        3'd0: fpulse = 10'd132; 3'd1: fpulse = 10'd144; 3'd2: fpulse = 10'd156; 3'd3: fpulse = 10'd164;
        3'd4: fpulse = 10'd168; 3'd5: fpulse = 10'd164; 3'd6: fpulse = 10'd156; default: fpulse = 10'd144;
    endcase
end
wire food_on  = s1_field && s1_is_food;
wire apple    = food_on && (fr2 <= fpulse);
wire apple_e  = (fr2 + 10'd44 > fpulse);
wire apple_hl = (u >= 4'd4) && (u <= 4'd5) && (v >= 4'd6) && (v <= 4'd7);
wire stem     = food_on && (u == 4'd8) && (v >= 4'd1) && (v <= 4'd3);
wire leaf     = food_on && (((u == 4'd9) && (v == 4'd2)) || ((u == 4'd10) && (v >= 4'd1) && (v <= 4'd2)) ||
                            ((u == 4'd11) && (v == 4'd1)));

// ---------------- Moi lon (dong xu vang 32x32) ----------------
wire [10:0] br2 = s1_br2;                                // |2a - 31|^2 + |2b - 31|^2
wire big_blink = (big_pts <= 4'd3) && fc[3];
wire big_on   = s1_big_in && !big_blink && (br2 <= 11'd676);
wire big_edge = (br2 > 11'd560);
wire big_ring = (br2 >= 11'd300) && (br2 <= 11'd380);
wire big_hl   = (s1_ba >= 5'd8) && (s1_ba <= 5'd11) && (s1_bb >= 5'd8) && (s1_bb <= 5'd10);

// ---------------- Tuong gach ----------------
wire wall_on = s1_field && (ct == T_WALL);
wire mortar  = (v == 4'd0) || (v == 4'd8) || (!v[3] && u == 4'd0) || (v[3] && u == 4'd8);
reg [23:0] wall_rgb;
always @(*) begin
    if (mortar)                          wall_rgb = 24'h5A5048;
    else if (v == 4'd1 || v == 4'd9)     wall_rgb = 24'hD06A40;
    else if (v == 4'd7 || v == 4'd15)    wall_rgb = 24'h7A3418;
    else                                 wall_rgb = 24'hB4502D;
end

// ---------------- HUD ----------------
wire [9:0] hb_rel = s1_px - 10'd336;                      // thanh diem moi lon
wire       hb_in  = (game_sel == 3'd0) && big_valid && (s1_px >= 10'd336) && (s1_px < 10'd496) &&
                    (hb_rel[3:0] >= 4'd2) && (hb_rel[3:0] <= 4'd13) &&
                    (s1_py >= 10'd11) && (s1_py <= 10'd20);
wire       hb_lit = (hb_rel[7:4] < big_pts);

// ---------------- Ran o man hinh chinh ----------------
wire [10:0] t_ady  = s1_tady;                            // |py - duong tam|
wire [10:0] t_hx   = s1_thx;                             // px - dau
wire [3:0]  t_hw   = (s1_trel < 11'd200) ? 4'd7 : {1'b0, 3'd7 - s1_trel[5:3]};
wire        t_body = !s1_trel[10] && (s1_trel <= 11'd255) && (t_ady <= {7'd0, t_hw});
wire [7:0]  t_hr2  = s1_thr2;
wire        t_head = s1_tnear && (t_hr2 <= 8'd72);
wire        t_eye  = (t_hx >= 11'd6) && (t_hx <= 11'd7) && (s1_tdy == 11'h7FC || s1_tdy == 11'h7FB);
wire        t_tng  = fc[4] && (t_hx >= 11'd13) && (t_hx <= 11'd17) && (s1_tdy == 11'd0);

// ---------------- Ghep mau ----------------
localparam [23:0] C_BODY_A = 24'h3CC83C, C_BODY_B = 24'h30B030,
                  C_BULGE  = 24'h7CD840, C_HILITE = 24'h90F090,
                  C_EDGE   = 24'h1C6420, C_HEAD   = 24'h28A030;

function [23:0] dim; input [23:0] c; dim = {1'b0, c[23:17], 1'b0, c[15:9], 1'b0, c[7:1]}; endfunction

// --- Thanh ghi tang 1 -> 1b: cac co hinh dang da tinh xong, tang 1b chi
// con chon mau (chia tang 1 thanh 2 chu ky de tang Fmax)
reg        q_vid, q_field, q_brd, q_chk, q_hud30, q_hbin, q_hblit;
reg        q_ttng, q_thead, q_teye, q_thedge, q_tbody, q_tbedge, q_tbhl, q_tr3;
reg        q_tongue, q_hshape, q_eyex, q_eyep, q_eyew, q_nost, q_hedge, q_cq1;
reg        q_bigon, q_bighl, q_bigedge, q_bigring, q_big200;
reg        q_apple, q_applehl, q_applee, q_stem, q_leaf;
reg        q_body, q_bedge, q_bs1, q_bulge, q_str, q_ghost, q_gedge, q_gx1, q_wall;
reg        q_ov_in, q_ov_edge, q_pa_in, q_pa_edge, q_lv_band;
reg [23:0] q_wallrgb, q_ext;
reg        q_t_en;
reg [2:0]  q_t_row, q_t_col;
reg [23:0] q_t_rgb;
reg [7:0]  q_tch;
always @(posedge clk) begin
    q_vid     <= s1_vid;
    q_field   <= s1_field;
    q_brd     <= (s1_px < 10'd6 || s1_px >= 10'd634 || s1_py < 10'd6 || s1_py >= 10'd474);
    q_chk     <= s1_px[4] ^ s1_py[4];
    q_hud30   <= (s1_py >= 10'd30);
    q_hbin    <= hb_in;
    q_hblit   <= hb_lit;
    q_ttng    <= t_tng;
    q_thead   <= t_head;
    q_teye    <= t_eye;
    q_thedge  <= (t_hr2 >= 8'd50);
    q_tbody   <= t_body;
    q_tbedge  <= (t_ady >= {7'd0, t_hw});
    q_tbhl    <= (t_ady <= 11'd1);
    q_tr3     <= s1_trel[3];
    q_tongue  <= tongue;
    q_hshape  <= head_shape;
    q_eyex    <= eye_x;
    q_eyep    <= eye_p;
    q_eyew    <= eye_w;
    q_nost    <= nostril;
    q_hedge   <= head_edge;
    q_cq1     <= (cq <= 3'd1);
    q_bigon   <= big_on;
    q_bighl   <= big_hl;
    q_bigedge <= big_edge;
    q_bigring <= big_ring;
    q_big200  <= (br2 <= 11'd200);
    q_apple   <= apple;
    q_applehl <= apple_hl;
    q_applee  <= apple_e;
    q_stem    <= stem;
    q_leaf    <= leaf;
    q_body    <= body_hit;
    q_bedge   <= body_edge;
    q_bs1     <= (bs <= 3'd1);
    q_bulge   <= c_bulge;
    q_str     <= c_str;
    q_ghost   <= ghost_hit;
    q_gedge   <= ghost_edge;
    q_gx1     <= (gx <= 3'd1);
    q_wall    <= wall_on;
    q_wallrgb <= wall_rgb;
    q_ext     <= ext_rgb;
    q_ov_in   <= (s1_px >= 10'd144 && s1_px < 10'd496 && s1_py >= 10'd160 && s1_py < 10'd360);
    q_ov_edge <= (s1_px < 10'd147 || s1_px >= 10'd493 || s1_py < 10'd163 || s1_py >= 10'd357);
    q_pa_in   <= (s1_px >= 10'd160 && s1_px < 10'd480 && s1_py >= 10'd192 && s1_py < 10'd288);
    q_pa_edge <= (s1_px < 10'd163 || s1_px >= 10'd477 || s1_py < 10'd195 || s1_py >= 10'd285);
    q_lv_band <= (s1_py >= 10'd200 && s1_py < 10'd248);
    // Chu
    q_t_en    <= s1_t_en;
    q_t_row   <= s1_t_row;
    q_t_col   <= s1_t_col;
    q_t_rgb   <= s1_t_rgb;
    q_tch     <= tch1;                  // ma ky tu qua thanh ghi truoc ROM font
end

// =====================================================================
// TANG 1b: chon mau
// =====================================================================
reg [23:0] rgb1;
always @(*) begin
    rgb1 = 24'h000000;
    if (st_idle) begin
        // ---------------- Man hinh chinh ----------------
        if (q_brd)
            rgb1 = 24'h2E7D32;
        else if (q_chk)
            rgb1 = 24'h0E2014;
        else
            rgb1 = 24'h0C1A10;
        if (q_ttng)
            rgb1 = 24'hE03040;
        else if (q_thead)
            rgb1 = q_teye ? 24'h000000 : q_thedge ? C_EDGE : C_HEAD;
        else if (q_tbody)
            rgb1 = q_tbedge ? C_EDGE : q_tbhl ? C_HILITE :
                   q_tr3 ? C_BODY_B : C_BODY_A;
    end else if (!q_field) begin
        // ---------------- HUD ----------------
        if (q_hud30)
            rgb1 = 24'h2E4A7A;
        else if (q_hbin)
            rgb1 = !q_hblit ? 24'h303A48 : (big_pts <= 4'd3) ? 24'hFF6030 : 24'hFFC820;
        else
            rgb1 = 24'h0E1626;
    end else begin
        // ---------------- Man choi ----------------
        if (game_sel != 3'd0)
            rgb1 = q_ext;
        else if (q_tongue)
            rgb1 = 24'hE03040;
        else if (q_hshape) begin
            if (dead && q_eyex)       rgb1 = 24'h000000;
            else if (!dead && q_eyep) rgb1 = 24'h000000;
            else if (!dead && q_eyew) rgb1 = 24'hFFFFFF;
            else if (q_nost)          rgb1 = C_EDGE;
            else if (q_hedge)         rgb1 = C_EDGE;
            else if (q_cq1)           rgb1 = 24'h50C850;
            else                      rgb1 = dead ? 24'h88A060 : C_HEAD;
        end else if (q_bigon) begin
            if (q_bighl)              rgb1 = 24'hFFFFE0;
            else if (q_bigedge)       rgb1 = 24'hB07800;
            else if (q_bigring)       rgb1 = 24'hE0A010;
            else if (q_big200)        rgb1 = 24'hFFE680;
            else                      rgb1 = 24'hFFC820;
        end else if (q_apple)
            rgb1 = q_applehl ? 24'hFFC0C0 : q_applee ? 24'h981818 : 24'hE03030;
        else if (q_stem)
            rgb1 = 24'h6B4226;
        else if (q_leaf)
            rgb1 = 24'h50C850;
        else if (q_body)
            rgb1 = q_bedge ? C_EDGE : q_bs1 ? C_HILITE :
                   q_bulge ? C_BULGE : q_str ? C_BODY_B : C_BODY_A;
        else if (q_ghost)
            rgb1 = q_gedge ? C_EDGE : q_gx1 ? C_HILITE : ghost_s ? C_BODY_B : C_BODY_A;
        else if (q_wall)
            rgb1 = q_wallrgb;
        else if (q_chk)
            rgb1 = 24'h1C3C24;
        else
            rgb1 = 24'h18341F;

    end
end

// Font: ROM dong bo trong M4K co thanh ghi ra: dia chi (ky tu da qua
// thanh ghi) o tang 1b, bit font ra o tang 3.
wire [7:0] fbits;
font_rom u_font (
    .clk  (clk),
    .ch   (q_tch),
    .row  (q_t_row),
    .bits (fbits)
);

// --- Thanh ghi tang 1b -> 2
reg        s2_vid, s2_t_en, s2_pf;
reg [2:0]  s2_t_col;
reg [23:0] s2_rgb, s2_trgb;
reg        s2_ov_in, s2_ov_edge, s2_pa_in, s2_pa_edge, s2_lv_band;
always @(posedge clk or posedge rst) begin
    if (rst) begin
        s2_vid <= 1'b0; s2_t_en <= 1'b0; s2_t_col <= 3'd0; s2_pf <= 1'b0;
        s2_rgb <= 24'd0; s2_trgb <= 24'd0;
        s2_ov_in <= 1'b0; s2_ov_edge <= 1'b0; s2_pa_in <= 1'b0; s2_pa_edge <= 1'b0; s2_lv_band <= 1'b0;
    end else begin
        s2_vid     <= q_vid;
        s2_t_en    <= q_t_en;
        s2_t_col   <= q_t_col;
        s2_pf      <= !st_idle && q_field;
        s2_rgb     <= rgb1;
        s2_trgb    <= q_t_rgb;
        s2_ov_in   <= q_ov_in;
        s2_ov_edge <= q_ov_edge;
        s2_pa_in   <= q_pa_in;
        s2_pa_edge <= q_pa_edge;
        s2_lv_band <= q_lv_band;
    end
end

// =====================================================================
// TANG 2: lop phu (tam dung, ket thuc, len level)
// =====================================================================
reg [23:0] rgb2;
always @(*) begin
    rgb2 = s2_rgb;
    if (s2_pf) begin
        if (st_over) begin
            if (s2_ov_in)
                rgb2 = s2_ov_edge ? 24'hC03030 : 24'h101820;
            else
                rgb2 = dim(dim(s2_rgb));
        end else if (st_pause) begin
            if (s2_pa_in)
                rgb2 = s2_pa_edge ? 24'h3070C0 : 24'h101820;
            else
                rgb2 = dim(s2_rgb);
        end else if (st_play && level_up_show && s2_lv_band)
            rgb2 = dim(s2_rgb);
    end
end

// --- Thanh ghi tang 2 -> 3
reg        s3_vid, s3_t_en;
reg [2:0]  s3_t_col;
reg [23:0] s3_rgb, s3_trgb;
always @(posedge clk or posedge rst) begin
    if (rst) begin
        s3_vid <= 1'b0; s3_t_en <= 1'b0; s3_t_col <= 3'd0; s3_rgb <= 24'd0; s3_trgb <= 24'd0;
    end else begin
        s3_vid   <= s2_vid;
        s3_t_en  <= s2_t_en;
        s3_t_col <= s2_t_col;
        s3_rgb   <= rgb2;
        s3_trgb  <= s2_trgb;
    end
end

// =====================================================================
// TANG 3: bit chu tu font
// =====================================================================
reg        o_vid, o_ton;
reg [23:0] o_rgb, o_trgb;
always @(posedge clk or posedge rst) begin
    if (rst) begin
        o_vid <= 1'b0; o_ton <= 1'b0; o_rgb <= 24'd0; o_trgb <= 24'd0;
    end else begin
        o_vid  <= s3_vid;
        o_ton  <= s3_t_en && fbits[3'd7 - s3_t_col];
        o_rgb  <= s3_rgb;
        o_trgb <= s3_trgb;
    end
end

// =====================================================================
// TANG 4: chu de len hinh, xuat mau (0 ngoai vung hien thi). Thanh ghi ra
// nam trong o I/O (fast output register).
// =====================================================================
always @(posedge clk or posedge rst) begin
    if (rst) begin
        vga_r <= 8'd0; vga_g <= 8'd0; vga_b <= 8'd0;
    end else begin
        vga_r <= !o_vid ? 8'd0 : o_ton ? o_trgb[23:16] : o_rgb[23:16];
        vga_g <= !o_vid ? 8'd0 : o_ton ? o_trgb[15:8]  : o_rgb[15:8];
        vga_b <= !o_vid ? 8'd0 : o_ton ? o_trgb[7:0]   : o_rgb[7:0];
    end
end

endmodule
