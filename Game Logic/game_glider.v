// =====================================================================
// game_glider: game 3 "PIPE GLIDER" - tau luon bay qua khe ong.
//
// Tau luon giay o x = 160 roi tu do theo trong luc; moi lan bam Len no
// vut len. Cac cot ong troi tu phai sang trai, moi cot co 1 khe ho; bay qua
// khe duoc 1 diem. Cham ong hoac cham dat la thua (1 mang).
// - Truoc lan bam Len dau tien tau dung yen, ong chua chay.
// - Moi 10 cot: len level, khe hep lai 6 pixel; tu level 5 ong chay nhanh hon.
// - Toc do menu: toc do troi cua ong (2..4 pixel / khung hinh).
// Vi tri y tinh bang so co dinh 1/16 pixel. Cap nhat o frame_pulse:
// 1 chu ky di chuyen, 1 chu ky xet va cham va tinh diem.
// Mau pixel tinh qua 3 tang thanh ghi tu toa do som 2 chu ky (ra o tang 1
// cua renderer).
// =====================================================================
module game_glider (
    input  wire        clk,
    input  wire        rst,
    input  wire        frame_pulse,
    input  wire        st_init,
    input  wire        st_play,
    input  wire [3:0]  speed,
    input  wire        dir_valid,
    input  wire [1:0]  dir_req,
    input  wire [3:0]  hold,        // {DOWN, UP, LEFT, RIGHT} (khong dung)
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
localparam [9:0]  GX      = 10'd160;          // canh trai tau
localparam [9:0]  GROUND  = 10'd448;          // mat dat
localparam [13:0] Y_START = 14'd224 << 4;
localparam [13:0] Y_TOP   = 14'd36 << 4;
localparam signed [9:0] FLAP = -10'sd80;      // -5 pixel / khung hinh
localparam signed [9:0] GRAV = 10'sd5;        // +5/16 pixel / khung hinh^2
localparam signed [9:0] VMAX = 10'sd128;      // roi toi da 8 pixel / khung hinh

// ---------------------------------------------------------------------
// Hinh ve 16 x 16, 2 bit / pixel
// ---------------------------------------------------------------------
function [1:0] glider_px;
    input [3:0] r;
    input [3:0] c;
    reg [31:0] b;
    begin
        case (r)
            4'd0: b = 32'b00000000000000000000000000000000; // ................
            4'd1: b = 32'b00000000000000000000000000000000; // ................
            4'd2: b = 32'b00000000000000000000000000000000; // ................
            4'd3: b = 32'b01000000000000000000000000000000; // 1...............
            4'd4: b = 32'b01010000000000000000000000000000; // 11..............
            4'd5: b = 32'b01100100000000000000000000000000; // 121.............
            4'd6: b = 32'b01101001000000000000000000000000; // 1221............
            4'd7: b = 32'b01101010010101010000000000000000; // 12221111........
            4'd8: b = 32'b01101010101010100101010100000000; // 122222221111....
            4'd9: b = 32'b01101010101010101010101001010101; // 1222222222221111
            4'd10: b = 32'b00010101010101010101010101010100; // .11111111111111.
            4'd11: b = 32'b00001111111111111111111111110000; // ..333333333333..
            4'd12: b = 32'b00000000111111111111111100000000; // ....33333333....
            4'd13: b = 32'b00000000000011111111000000000000; // ......3333......
            4'd14: b = 32'b00000000000000000000000000000000; // ................
            4'd15: b = 32'b00000000000000000000000000000000; // ................
            default: b = 32'd0;
        endcase
        glider_px = b[5'd31 - {c, 1'b0} -: 2];
    end
endfunction

// ---------------------------------------------------------------------
// Trang thai
// ---------------------------------------------------------------------
reg [13:0]       gy;            // canh tren tau, 1/16 pixel
reg signed [9:0] vy;            // van toc, 1/16 pixel / khung hinh
reg              ready;         // cho lan bam Len dau tien
reg              flap_req;
reg [15:0]       lfsr;
reg [7:0]        fc;            // dem khung hinh
reg [10:0]       gscr;          // cuon mat dat va doi (2048 = boi so chu ky doi)
reg [3:0]        passed_n;      // so cot qua duoc trong level nay

reg [10:0] pxo [0:2];           // canh trai cot + 64 (de khong bi am)
reg [9:0]  gt  [0:2];           // y dau khe
reg [7:0]  gs  [0:2];           // chieu cao khe
reg [2:0]  passed;

wire [9:0] gy_px = gy[13:4];

// Cac gia tri theo toc do / level / lfsr tinh truoc qua thanh ghi: level chi
// doi o F_CHECK, duoc dung o F_MOVE cua khung hinh sau. lfsr doi moi chu ky
// nen gt_new tinh tu gia tri ke tiep cua lfsr (giong het tinh to hop).
reg  [2:0] scroll;
reg  [7:0] gap_size;                // 140 - 6 * level
reg  [9:0] gt_new;
// Cac cot cach nhau 224 pixel: cot ra khoi man hinh thi dich lui 3 x 224.
// y dau khe ngau nhien: 56 .. 432 - gap
wire [15:0] lfsr_nx = {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
wire [7:0]  gap_c   = 8'd140 - {3'd0, level, 1'b0} - {2'd0, level, 2'b00};
wire [9:0]  gt_max  = 10'd432 - {2'd0, gap_c};
wire [9:0]  gt_raw  = 10'd56 + {2'd0, lfsr_nx[7:0]};
always @(posedge clk) begin
    scroll   <= 3'd2 + {1'b0, speed[3:2] == 2'd2} + {2'b00, speed[3]} + {2'b00, level >= 4'd5};
    gap_size <= gap_c;
    gt_new   <= (gt_raw > gt_max) ? gt_raw - 10'd128 : gt_raw;
end

// y moi va van toc moi
// gy, vy chi doi o F_MOVE (1 lan moi khung hinh) nen tinh truoc qua thanh ghi
reg  signed [14:0] gy_next;
reg  signed [9:0]  vy_next;
always @(posedge clk) begin
    gy_next <= $signed({1'b0, gy}) + {{5{vy[9]}}, vy};
    vy_next <= (vy + GRAV > VMAX) ? VMAX : vy + GRAV;
end

// Va cham voi cot i: vung trung cua tau x 164..187, y gy+8 .. gy+25
function hit_pipe;
    input [10:0] po;
    input [9:0]  t;
    input [7:0]  s;
    input [9:0]  y;
    begin
        hit_pipe = (po > 11'd180) && (po < 11'd252) &&
                   ((y + 10'd8 < t) || (y + 10'd26 > t + {2'd0, s}));
    end
endfunction

localparam F_IDLE = 2'd0, F_MOVE = 2'd1, F_CHECK = 2'd2;
reg [1:0] fs;

reg        add_go;
reg  [3:0] add_n;
integer    k;

always @(posedge clk or posedge rst) begin
    if (rst) begin
        init_done <= 1'b0;
        over      <= 1'b0;
        level     <= 4'd1;
        gy        <= Y_START;
        vy        <= 10'sd0;
        ready     <= 1'b1;
        flap_req  <= 1'b0;
        lfsr      <= 16'hACE1;
        fc        <= 8'd0;
        gscr      <= 11'd0;
        passed_n  <= 4'd0;
        passed    <= 3'b000;
        fs        <= F_IDLE;
        add_go    <= 1'b0;
        add_n     <= 4'd0;
        {ev_point, ev_bonus, ev_level, ev_die} <= 4'b0000;
        pxo[0] <= 11'd624;
        pxo[1] <= 11'd848;
        pxo[2] <= 11'd1072;
        for (k = 0; k < 3; k = k + 1) begin
            gt[k]  <= 10'd160;
            gs[k]  <= 8'd134;
        end
    end else begin
        add_go <= 1'b0;
        {ev_point, ev_bonus, ev_level, ev_die} <= 4'b0000;
        lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
        if (!st_init) init_done <= 1'b0;

        if (st_init && !init_done) begin
            init_done <= 1'b1;
            over      <= 1'b0;
            level     <= 4'd1;
            gy        <= Y_START;
            vy        <= 10'sd0;
            ready     <= 1'b1;
            flap_req  <= 1'b0;
            passed_n  <= 4'd0;
            passed    <= 3'b000;
            fs        <= F_IDLE;
            pxo[0] <= 11'd624;
            pxo[1] <= 11'd848;
            pxo[2] <= 11'd1072;
            gt[0]  <= 10'd160;
            gt[1]  <= 10'd208;
            gt[2]  <= 10'd128;
            gs[0]  <= 8'd134;
            gs[1]  <= 8'd134;
            gs[2]  <= 8'd134;
        end else if (st_play) begin
            if (dir_valid && dir_req == DIR_UP)
                flap_req <= 1'b1;

            case (fs)
            F_IDLE: if (frame_pulse && !over) fs <= F_MOVE;

            F_MOVE: begin
                fc <= fc + 8'd1;
                if (ready) begin
                    // Dung cho: tau nhun nhe len xuong
                    gy <= Y_START + {6'd0, fc[5] ? ~fc[4:2] : fc[4:2], 4'd0} ;
                    if (flap_req) begin
                        ready <= 1'b0;
                        vy    <= FLAP;
                    end
                end else begin
                    vy <= flap_req ? FLAP : vy_next;
                    if (gy_next < $signed({1'b0, Y_TOP})) begin
                        gy <= Y_TOP;                    // cham tran: dung lai
                        if (!flap_req) vy <= 10'sd0;
                    end else
                        gy <= gy_next[13:0];
                    gscr <= gscr + {8'd0, scroll};
                    for (k = 0; k < 3; k = k + 1)
                        if (pxo[k] <= 11'd16) begin
                            // Cot ra khoi trai man hinh: dua ve sau cung, khe moi
                            pxo[k]    <= pxo[k] + 11'd672 - {8'd0, scroll};
                            gt[k]     <= gt_new;
                            gs[k]     <= gap_size;
                            passed[k] <= 1'b0;
                        end else
                            pxo[k] <= pxo[k] - {8'd0, scroll};
                end
                flap_req <= 1'b0;
                fs       <= F_CHECK;
            end

            F_CHECK: begin
                // Qua cot: canh phai cot (pxo - 16) qua canh trai tau
                for (k = 0; k < 3; k = k + 1)
                    if (!passed[k] && pxo[k] < GX + 11'd16) begin
                        passed[k] <= 1'b1;
                        add_go    <= 1'b1;
                        add_n     <= 4'd1;
                        ev_point  <= 1'b1;
                    end
                if (!passed[0] && pxo[0] < GX + 11'd16 ||
                    !passed[1] && pxo[1] < GX + 11'd16 ||
                    !passed[2] && pxo[2] < GX + 11'd16) begin
                    if (passed_n == 4'd9) begin
                        passed_n <= 4'd0;
                        if (level != 4'd9) begin
                            level    <= level + 4'd1;
                            ev_level <= 1'b1;
                        end
                    end else
                        passed_n <= passed_n + 4'd1;
                end
                if (!ready && ((gy_px + 10'd26 >= GROUND) ||
                    hit_pipe(pxo[0], gt[0], gs[0], gy_px) ||
                    hit_pipe(pxo[1], gt[1], gs[1], gy_px) ||
                    hit_pipe(pxo[2], gt[2], gs[2], gy_px))) begin
                    over   <= 1'b1;
                    ev_die <= 1'b1;
                end
                fs <= F_IDLE;
            end

            default: fs <= F_IDLE;
            endcase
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
// Cot ong thep: than rong 48 co khoanh noi moi 32 pixel, mieng ong rong 56 cao 12 o 2 dau khe
integer    rk;

// Cac moc y cua khe, tinh truoc tu trang thai (trang thai chi doi trong vung
// xoa doc nen tre 1 chu ky khong anh huong hinh)
reg [9:0]  gtm1 [0:2];          // gt - 1
reg [9:0]  gbot [0:2];          // day khe = gt + gs
reg [9:0]  gb11 [0:2];          // gbot + 11
reg [9:0]  gb12 [0:2];          // gbot + 12
always @(posedge clk) begin
    for (rk = 0; rk < 3; rk = rk + 1) begin
        gtm1[rk] <= gt[rk] - 10'd1;
        gbot[rk] <= gt[rk] + {2'd0, gs[rk]};
        gb11[rk] <= gt[rk] + {2'd0, gs[rk]} + 10'd11;
        gb12[rk] <= gt[rk] + {2'd0, gs[rk]} + 10'd12;
    end
end

// Tang A: so sanh pixel voi tung cot ong, tau, doi, mat dat
reg [10:0] prel, crel;
reg [2:0]  a_cx, a_cy, a_ce, a_c8, a_c44;      // mieng ong
reg [2:0]  a_bx, a_by, a_be, a_b8, a_b38;      // than ong
reg        a_sky, a_sin, a_gnd, a_g4, a_g6, a_gs3, a_y5;
reg [3:0]  a_sr, a_sc;
reg [6:0]  a_tr1;
reg [7:0]  a_tr2;
reg [9:0]  a_py;
reg [23:0] a_skyc;

// Tau 32 x 32 (hinh 16 x 16 phong 2 lan)
wire [9:0] sdx  = px0 - GX;
wire [9:0] sdy  = py0 - gy_px;
wire       s_in = (px0 >= GX) && (sdx < 10'd32) && (py0 >= gy_px) && (sdy < 10'd32);

// Doi xa va doi gan (song tam giac), troi cham hon ong
wire [9:0] hx1  = px0 + {1'b0, gscr[9:1]};
wire [6:0] tr1  = hx1[7] ? ~hx1[6:0] : hx1[6:0];
wire [9:0] hx2  = px0 + {1'b0, gscr[10:2]};
wire [7:0] tr2  = hx2[8] ? ~hx2[7:0] : hx2[7:0];

// Mat dat: co o tren, dat soc cheo cuon theo ong
wire [9:0] gsum = px0 + gscr[9:0] + py0;

always @(posedge clk) begin
    for (rk = 0; rk < 3; rk = rk + 1) begin
        prel = {1'b0, px0} + 11'd64 - pxo[rk];
        crel = {1'b0, px0} + 11'd68 - pxo[rk];
        a_cx[rk]  <= ({1'b0, px0} + 11'd68 >= pxo[rk]) && (crel < 11'd56);
        a_cy[rk]  <= ((py0 + 10'd12 >= gt[rk]) && (py0 < gt[rk])) || ((py0 >= gbot[rk]) && (py0 < gb12[rk]));
        a_ce[rk]  <= (crel == 11'd0 || crel == 11'd55 || py0 + 10'd12 == gt[rk] ||
                      py0 == gtm1[rk] || py0 == gbot[rk] || py0 == gb11[rk]);
        a_c8[rk]  <= (crel < 11'd8);
        a_c44[rk] <= (crel >= 11'd44);
        a_bx[rk]  <= ({1'b0, px0} + 11'd64 >= pxo[rk]) && (prel < 11'd48);
        a_by[rk]  <= (py0 < gt[rk]) || (py0 >= gbot[rk]);
        a_be[rk]  <= (prel == 11'd0 || prel == 11'd47);
        a_b8[rk]  <= (prel < 11'd8);
        a_b38[rk] <= (prel >= 11'd38);
    end
    a_sky  <= (py0 < GROUND);
    a_sin  <= s_in;
    a_sr   <= sdy[4:1];
    a_sc   <= sdx[4:1];
    a_tr1  <= tr1;
    a_tr2  <= tr2;
    a_py   <= py0;
    a_gnd  <= (py0 >= GROUND);
    a_g4   <= (py0 < GROUND + 10'd4);
    a_g6   <= (py0 < GROUND + 10'd6);
    a_gs3  <= gsum[3];
    a_y5   <= (py0[4:0] == 5'd0);
    a_skyc <= {8'h48 + {2'd0, py0[9:4]}, 8'h90 + {2'd0, py0[9:4]}, 8'hD8 + {3'd0, py0[9:5]}};
end

// Tang B: cot ong nao (cot sau ghi de cot truoc), hinh tau, doi
reg        p_on;
reg [1:0]  p_tone;              // 0 than, 1 sang, 2 toi, 3 vien
always @(*) begin
    p_on = 1'b0; p_tone = 2'd0;
    for (rk = 0; rk < 3; rk = rk + 1) begin
        if (a_sky) begin
            if (a_cx[rk] && a_cy[rk]) begin
                p_on   = 1'b1;
                p_tone = a_ce[rk] ? 2'd3 : a_c8[rk] ? 2'd1 : a_c44[rk] ? 2'd2 : 2'd0;
            end else if (a_bx[rk] && a_by[rk]) begin
                p_on   = 1'b1;
                p_tone = a_be[rk] ? 2'd3 : a_b8[rk] ? 2'd1 : a_b38[rk] ? 2'd2 : 2'd0;
            end
        end
    end
end
wire [1:0] s_pix = glider_px(a_sr, a_sc);

reg        b_s, b_p, b_h1, b_h2, b_gnd, b_g4, b_g6, b_gs3, b_y5;
reg [1:0]  b_spix, b_tone;
reg [23:0] b_skyc;
always @(posedge clk) begin
    b_s    <= a_sin && s_pix != 2'd0;
    b_spix <= s_pix;
    b_p    <= p_on;
    b_tone <= p_tone;
    b_h1   <= (a_py + 10'd40 + {4'd0, a_tr1[6:1]} >= GROUND);
    b_h2   <= (a_py + 10'd72 + {3'd0, a_tr2[7:1]} >= GROUND + 10'd30);
    b_gnd  <= a_gnd;
    b_g4   <= a_g4;
    b_g6   <= a_g6;
    b_gs3  <= a_gs3;
    b_y5   <= a_y5;
    b_skyc <= a_skyc;
end

// Tang C: chon mau
always @(posedge clk) begin
    if (b_s)
        rgb <= (b_spix == 2'd1) ? 24'hF4F6FA : (b_spix == 2'd2) ? 24'hB0CCEA : 24'h6A86A8;
    else if (b_gnd)
        rgb <= b_g4 ? 24'h5CB844 : b_g6 ? 24'h3C8A30 : b_gs3 ? 24'hD8B470 : 24'hC8A05C;
    else if (b_p)
        rgb <= (b_tone == 2'd3) ? 24'h23344A : (b_tone == 2'd1) ? 24'hB4CCDC :
               (b_tone == 2'd2) ? 24'h40586E : b_y5 ? 24'h56728C : 24'h7090AA;
    else if (b_h1)
        rgb <= 24'h74BC7C;
    else if (b_h2)
        rgb <= 24'hA4CCB8;
    else
        rgb <= b_skyc;
end

endmodule
