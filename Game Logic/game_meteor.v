// =====================================================================
// game_meteor: game 2 "METEOR SHOOTER" - ban thien thach.
//
// Phi thuyen 32 x 32 pixel o day man hinh (y 432..463), thien thach roi tu
// tren xuong: loai nho 16 x 16 (1 phat, +1 diem) va loai lon 32 x 32 (2 phat,
// +3 diem, xuat hien tu level 2).
// - Giu trai/phai: di chuyen. Len: ban 1 phat; giu len: ban lien tuc.
// - Toi da 8 thien thach va 4 vien dan cung luc.
// - Thien thach trung phi thuyen: mat 1 mang, nhap nhay 1.5 giay khong bi
//   trung them. 3 mang.
// - Moi 12 thien thach bi pha: len level, roi nhanh va day hon.
// Cap nhat o frame_pulse bang 1 FSM nho: di chuyen, xet tung cap dan /
// thien thach (32 chu ky), xet va cham phi thuyen (8 chu ky), sinh thien
// thach moi va dan moi. Tat ca xong trong vung xoa doc.
// Mau pixel tinh qua 3 tang thanh ghi tu toa do som 2 chu ky (ra o tang 1
// cua renderer).
// =====================================================================
module game_meteor (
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
localparam [9:0] SHIP_Y = 10'd432;

// ---------------------------------------------------------------------
// Hinh ve 16 x 16, 2 bit / pixel (sinh tu bang ky tu)
// ---------------------------------------------------------------------
function [1:0] meteor_px;
    input [3:0] r;
    input [3:0] c;
    reg [31:0] b;
    begin
        case (r)
            4'd0: b = 32'b00000000000000010100000000000000; // .......oo.......
            4'd1: b = 32'b00000000010101010101010100000000; // ....oooooooo....
            4'd2: b = 32'b00000001010101010101010101000000; // ...oooooooooo...
            4'd3: b = 32'b00000101011101010101010101010000; // ..ooo+oooooooo..
            4'd4: b = 32'b00010101111111010110101001010100; // .ooo+++ooxxxooo.
            4'd5: b = 32'b00010111111111110110101001010100; // .oo+++++oxxxooo.
            4'd6: b = 32'b00010101111111010110101001010100; // .ooo+++ooxxxooo.
            4'd7: b = 32'b01010101011101010101010101010110; // ooooo+ooooooooox
            4'd8: b = 32'b01010101010101010101010101011010; // ooooooooooooooxx
            4'd9: b = 32'b00010101101010100101010101101000; // .oooxxxxoooooxx.
            4'd10: b = 32'b00010101101010100101101010101000; // .oooxxxxooxxxxx.
            4'd11: b = 32'b00010101101010100101101010101000; // .oooxxxxooxxxxx.
            4'd12: b = 32'b00000101010101010101101010100000; // ..ooooooooxxxx..
            4'd13: b = 32'b00000001010101010110101010000000; // ...ooooooxxxx...
            4'd14: b = 32'b00000000010101011010101000000000; // ....ooooxxxx....
            4'd15: b = 32'b00000000000000101000000000000000; // .......xx.......
            default: b = 32'd0;
        endcase
        meteor_px = b[5'd31 - {c, 1'b0} -: 2];
    end
endfunction

function [1:0] ship_px;
    input [3:0] r;
    input [3:0] c;
    reg [31:0] b;
    begin
        case (r)
            4'd0: b = 32'b00000000000000010100000000000000; // .......11.......
            4'd1: b = 32'b00000000000001101001000000000000; // ......1221......
            4'd2: b = 32'b00000000000001101001000000000000; // ......1221......
            4'd3: b = 32'b00000000000101101001010000000000; // .....112211.....
            4'd4: b = 32'b00000000000101010101010000000000; // .....111111.....
            4'd5: b = 32'b00000000010101010101010100000000; // ....11111111....
            4'd6: b = 32'b00000000010101010101010100000000; // ....11111111....
            4'd7: b = 32'b00000001010101010101010101000000; // ...1111111111...
            4'd8: b = 32'b00000101010101010101010101010000; // ..111111111111..
            4'd9: b = 32'b00010101110101010101011101010100; // .11131111113111.
            4'd10: b = 32'b01010101110101010101011101010101; // 1111311111131111
            4'd11: b = 32'b01010101010101010101010101010101; // 1111111111111111
            4'd12: b = 32'b01010001010101010101010101000101; // 11.1111111111.11
            4'd13: b = 32'b01000000010100000000010100000001; // 1...11....11...1
            4'd14: b = 32'b00000000111100000000111100000000; // ....33....33....
            4'd15: b = 32'b00000000001100000000110000000000; // .....3....3.....
            default: b = 32'd0;
        endcase
        ship_px = b[5'd31 - {c, 1'b0} -: 2];
    end
endfunction

// ---------------------------------------------------------------------
// Trang thai
// ---------------------------------------------------------------------
reg [9:0]  ship_x;              // canh trai phi thuyen (0..608)
reg [1:0]  lives;
reg [6:0]  invul;               // so khung hinh con nhap nhay
reg [3:0]  cool;                // cho ban tiep (giu len)
reg        fire_req;
reg [15:0] lfsr;
reg [5:0]  spawn_t;
reg [3:0]  kills;               // thien thach pha duoc trong level nay
reg [10:0] fc;                  // dem khung hinh (sao troi, lua dong co)

reg [9:0]  mx [0:7];            // thien thach: goc trai tren
reg [9:0]  my [0:7];
reg [2:0]  msp [0:7];           // toc do roi (pixel / khung hinh)
reg [7:0]  mv, mbig, mhp2;      // con / loai lon / lon con 2 mau

reg [9:0]  ux [0:3];            // dan: goc trai tren, 4 x 10 pixel
reg [9:0]  uy [0:3];
reg [3:0]  uv;

reg [9:0]  ex, ey;              // vu no: tam
reg [3:0]  et;                  // so khung hinh con lai

// Cac gia tri chi phu thuoc toc do / level / lfsr duoc tinh truoc qua thanh
// ghi (level chi doi o F_HIT, it nhat 8 chu ky truoc F_SPAWN).
// Toc do roi co ban: theo toc do menu va level (1..5)
reg  [2:0] base_sp;
// Khoang cach giua 2 lan sinh: 56 - 3 * level - 2 * speed (11..51 khung hinh)
reg  [7:0] spawn_iv;
reg  [9:0] ship_step;
always @(posedge clk) begin
    base_sp   <= 3'd1 + {2'b00, speed >= 4'd4} + {2'b00, speed >= 4'd7} +
                 {2'b00, level >= 4'd4} + {2'b00, level >= 4'd7};
    spawn_iv  <= 8'd56 - {4'd0, level} - {3'd0, level, 1'b0} - {3'd0, speed, 1'b0};
    ship_step <= 10'd5 + {8'd0, speed[3:2]};
end

// O trong dau tien
wire [7:0] m_free = ~mv;
wire       m_any  = (m_free != 8'd0);
wire [2:0] m_slot = m_free[0] ? 3'd0 : m_free[1] ? 3'd1 : m_free[2] ? 3'd2 : m_free[3] ? 3'd3 :
                    m_free[4] ? 3'd4 : m_free[5] ? 3'd5 : m_free[6] ? 3'd6 : 3'd7;
wire [3:0] u_free = ~uv;
wire       u_any  = (u_free != 4'd0);
wire [1:0] u_slot = u_free[0] ? 2'd0 : u_free[1] ? 2'd1 : u_free[2] ? 2'd2 : 2'd3;

// Vi tri x ngau nhien cho thien thach moi. lfsr doi moi chu ky, nen thanh
// ghi duoc tinh tu gia tri ke tiep cua lfsr: new_big, rx luon ung voi lfsr
// hien tai (giong het tinh to hop).
wire [15:0] lfsr_nx = {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
wire        nb_nx   = (level >= 4'd2) && (lfsr_nx[3:0] < {1'b0, level[3:1]} + 4'd1);
reg         new_big;
reg  [9:0]  rx;
always @(posedge clk) begin
    new_big <= nb_nx;
    rx      <= (lfsr_nx[15:6] > (nb_nx ? 10'd608 : 10'd624)) ? lfsr_nx[15:6] - 10'd512 : lfsr_nx[15:6];
end

// ---------------------------------------------------------------------
// FSM cap nhat moi khung hinh
// ---------------------------------------------------------------------
localparam F_IDLE = 3'd0, F_MOVE = 3'd1, F_HIT = 3'd2, F_SHIP = 3'd3, F_SPAWN = 3'd4;
reg [2:0] fs;
reg [5:0] c;

// Va cham xet tung cap qua 3 chu ky (de tang Fmax):
//   chu ky 1: c chon thien thach i = c[2:0], dan j = c[4:3] -> thanh ghi q1
//   chu ky 2: phep so sanh chong lan -> thanh ghi q2
//   chu ky 3: ap dung cho cap q2 voi mv / uv / mhp2 / invul hien tai
// Cac cap van xu ly lan luot theo dung thu tu cu, nen ket qua giong het.
// Vi tri (mx, my, ux, uy, ship_x) khong doi trong F_HIT / F_SHIP.
reg        q1_v, q2_v;
reg  [4:0] q1_c, q2_c;
reg  [9:0] q1_mx, q1_my, q1_ux, q1_uy, q1_msz;
reg  [9:0] q1_ex, q1_ey;
reg        q2_ovu, q2_ovs;
reg  [9:0] q2_ex, q2_ey;
wire [2:0] c_i = c[2:0];
wire [1:0] c_j = c[4:3];
always @(posedge clk) begin
    q1_v   <= (fs == F_HIT) ? (c < 6'd32) : (fs == F_SHIP) ? (c < 6'd8) : 1'b0;
    q1_c   <= c[4:0];
    q1_mx  <= mx[c_i];
    q1_my  <= my[c_i];
    q1_ux  <= ux[c_j];
    q1_uy  <= uy[c_j];
    q1_msz <= mbig[c_i] ? 10'd32 : 10'd16;
    q1_ex  <= mx[c_i] + (mbig[c_i] ? 10'd16 : 10'd8);
    q1_ey  <= my[c_i] + (mbig[c_i] ? 10'd16 : 10'd8);

    q2_v   <= q1_v && (fs == F_HIT || fs == F_SHIP);
    q2_c   <= q1_c;
    // Dan j trung thien thach i
    q2_ovu <= (q1_ux < q1_mx + q1_msz) && (q1_mx < q1_ux + 10'd4) &&
              (q1_uy < q1_my + q1_msz) && (q1_my < q1_uy + 10'd10);
    // Thien thach i trung vung trung cua phi thuyen (20 x 28)
    q2_ovs <= (ship_x + 10'd6 < q1_mx + q1_msz) && (q1_mx < ship_x + 10'd26) &&
              (SHIP_Y + 10'd4 < q1_my + q1_msz) && (q1_my < SHIP_Y + 10'd32);
    q2_ex  <= q1_ex;
    q2_ey  <= q1_ey;
end

// Cap dang ap dung: thien thach hi_i, dan hj
wire [2:0] hi_i = q2_c[2:0];
wire [1:0] hj   = q2_c[4:3];
wire hit_ub = q2_v && mv[hi_i] && uv[hj] && q2_ovu;
wire hit_sh = q2_v && mv[hi_i] && (invul == 7'd0) && q2_ovs;

reg        add_go;
reg  [3:0] add_n;
integer    k;

always @(posedge clk or posedge rst) begin
    if (rst) begin
        init_done <= 1'b0;
        over      <= 1'b0;
        level     <= 4'd1;
        ship_x    <= 10'd304;
        lives     <= 2'd3;
        invul     <= 7'd0;
        cool      <= 4'd0;
        fire_req  <= 1'b0;
        lfsr      <= 16'h5EED;
        spawn_t   <= 6'd0;
        kills     <= 4'd0;
        fc        <= 11'd0;
        mv        <= 8'd0;
        mbig      <= 8'd0;
        mhp2      <= 8'd0;
        uv        <= 4'd0;
        et        <= 4'd0;
        ex        <= 10'd0;
        ey        <= 10'd0;
        fs        <= F_IDLE;
        c         <= 6'd0;
        add_go    <= 1'b0;
        add_n     <= 4'd0;
        {ev_point, ev_bonus, ev_level, ev_die} <= 4'b0000;
        for (k = 0; k < 8; k = k + 1) begin
            mx[k] <= 10'd0; my[k] <= 10'd0; msp[k] <= 3'd1;
        end
        for (k = 0; k < 4; k = k + 1) begin
            ux[k] <= 10'd0; uy[k] <= 10'd0;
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
            ship_x    <= 10'd304;
            lives     <= 2'd3;
            invul     <= 7'd0;
            cool      <= 4'd0;
            fire_req  <= 1'b0;
            spawn_t   <= 6'd30;
            kills     <= 4'd0;
            mv        <= 8'd0;
            uv        <= 4'd0;
            et        <= 4'd0;
            fs        <= F_IDLE;
        end else if (st_play) begin
            if (dir_valid && dir_req == DIR_UP)
                fire_req <= 1'b1;

            case (fs)
            F_IDLE: if (frame_pulse && !over) fs <= F_MOVE;

            F_MOVE: begin
                fc <= fc + 11'd1;
                // Phi thuyen
                if (hold[1] && !hold[0])
                    ship_x <= (ship_x > ship_step) ? ship_x - ship_step : 10'd0;
                else if (hold[0] && !hold[1])
                    ship_x <= (ship_x + ship_step < 10'd608) ? ship_x + ship_step : 10'd608;
                // Thien thach roi; ra khoi day thi mat
                for (k = 0; k < 8; k = k + 1)
                    if (mv[k]) begin
                        if (my[k] >= 10'd470) mv[k] <= 1'b0;
                        else                  my[k] <= my[k] + {7'd0, msp[k]};
                    end
                // Dan bay len 8 pixel / khung hinh
                for (k = 0; k < 4; k = k + 1)
                    if (uv[k]) begin
                        if (uy[k] < 10'd40) uv[k] <= 1'b0;
                        else                uy[k] <= uy[k] - 10'd8;
                    end
                if (invul   != 7'd0) invul   <= invul - 7'd1;
                if (cool    != 4'd0) cool    <= cool - 4'd1;
                if (et      != 4'd0) et      <= et - 4'd1;
                if (spawn_t != 6'd0) spawn_t <= spawn_t - 6'd1;
                c  <= 6'd0;
                fs <= F_HIT;
            end

            F_HIT: begin
                if (hit_ub) begin
                    uv[hj] <= 1'b0;
                    if (mbig[hi_i] && mhp2[hi_i]) begin
                        mhp2[hi_i] <= 1'b0;             // lon: trung lan dau
                    end else begin
                        mv[hi_i]  <= 1'b0;
                        add_go    <= 1'b1;
                        add_n     <= mbig[hi_i] ? 4'd3 : 4'd1;
                        ev_point  <= !mbig[hi_i];
                        ev_bonus  <= mbig[hi_i];
                        ex        <= q2_ex;
                        ey        <= q2_ey;
                        et        <= 4'd15;
                        if (kills == 4'd11) begin
                            kills <= 4'd0;
                            if (level != 4'd9) begin
                                level    <= level + 4'd1;
                                ev_level <= 1'b1;
                            end
                        end else
                            kills <= kills + 4'd1;
                    end
                end
                c <= c + 6'd1;
                if (q2_v && q2_c == 5'd31) begin
                    c  <= 6'd0;
                    fs <= F_SHIP;
                end
            end

            F_SHIP: begin
                if (hit_sh) begin
                    mv[hi_i]   <= 1'b0;
                    ev_die     <= 1'b1;
                    ex         <= ship_x + 10'd16;
                    ey         <= SHIP_Y + 10'd16;
                    et         <= 4'd15;
                    if (lives == 2'd1) begin
                        lives <= 2'd0;
                        over  <= 1'b1;
                    end else begin
                        lives <= lives - 2'd1;
                        invul <= 7'd90;
                    end
                end
                c <= c + 6'd1;
                if (q2_v && q2_c[2:0] == 3'd7) fs <= F_SPAWN;
            end

            F_SPAWN: begin
                // Thien thach moi
                if (spawn_t == 6'd0 && m_any) begin
                    mv[m_slot]   <= 1'b1;
                    mbig[m_slot] <= new_big;
                    mhp2[m_slot] <= new_big;
                    mx[m_slot]   <= rx;
                    my[m_slot]   <= new_big ? 10'd0 : 10'd16;
                    msp[m_slot]  <= base_sp + {2'b00, lfsr[4]};
                    spawn_t      <= spawn_iv[5:0];
                end
                // Dan moi
                if ((fire_req || (hold[2] && cool == 4'd0)) && u_any) begin
                    uv[u_slot] <= 1'b1;
                    ux[u_slot] <= ship_x + 10'd14;
                    uy[u_slot] <= SHIP_Y - 10'd6;
                    cool       <= 4'd12;
                end
                fire_req <= 1'b0;
                fs       <= F_IDLE;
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
// Tang A: xet tung thien thach / dan / phi thuyen / vu no / sao voi pixel
integer    rk;
reg  [7:0] a_mhit;                  // thien thach k chua pixel
reg  [3:0] a_mr [0:7];              // hang / cot trong hinh 16 x 16
reg  [3:0] a_mc [0:7];
reg  [7:0] a_mred;
reg        a_u, a_sin, a_l, a_star, a_sh5, a_flame;
reg  [3:0] a_sr, a_sc;
reg  [9:0] a_edx, a_edy;
reg        a_eon;
reg  [10:0] a_erad;

reg  [9:0] mdx, mdy;
reg        u_on;
always @(*) begin
    u_on = 1'b0;
    for (rk = 0; rk < 4; rk = rk + 1)
        if (uv[rk] && (px0 >= ux[rk]) && (px0 < ux[rk] + 10'd4) && (py0 >= uy[rk]) && (py0 < uy[rk] + 10'd10))
            u_on = 1'b1;
end

// Phi thuyen 32 x 32 (hinh 16 x 16 phong 2 lan), nhap nhay khi vua bi trung
wire [9:0] sdx  = px0 - ship_x;
wire [9:0] sdy  = py0 - SHIP_Y;
wire       s_in = (px0 >= ship_x) && (sdx < 10'd32) && (py0 >= SHIP_Y) && (sdy < 10'd32) &&
                  !(invul != 7'd0 && invul[2]);

// Mang con lai
wire [9:0] lx   = px0 - 10'd8;
wire       l_on = (py0 >= 10'd38) && (py0 < 10'd44) && (px0 >= 10'd8) && (lx < 10'd36) &&
                  (lx[3:0] < 4'd6) && (lx[5:4] < lives);

// Sao troi xuong cham (cuon theo khung hinh)
wire [9:0] sy   = py0 - fc[10:1];             // cuon 1024 dong: lien mach
wire [6:0] sh   = px0[9:3] ^ {sy[6:3], sy[9:7]} ^ {sy[3], px0[5:3], sy[9:7]};
wire       star = (px0[2:0] == 3'd3) && (sy[2:0] == 3'd5) && (sh[4:0] == 5'd9);

always @(posedge clk) begin
    for (rk = 0; rk < 8; rk = rk + 1) begin
        mdx = px0 - mx[rk];
        mdy = py0 - my[rk];
        a_mhit[rk] <= mv[rk] && (px0 >= mx[rk]) && (py0 >= my[rk]) &&
                      (mdx < (mbig[rk] ? 10'd32 : 10'd16)) && (mdy < (mbig[rk] ? 10'd32 : 10'd16));
        a_mr[rk]   <= mbig[rk] ? mdy[4:1] : mdy[3:0];
        a_mc[rk]   <= mbig[rk] ? mdx[4:1] : mdx[3:0];
        a_mred[rk] <= mbig[rk] && !mhp2[rk];
    end
    a_u     <= u_on;
    a_sin   <= s_in;
    a_sr    <= sdy[4:1];
    a_sc    <= sdx[4:1];
    a_flame <= fc[1];
    a_l     <= l_on;
    a_star  <= star;
    a_sh5   <= sh[5];
    // Vu no: vong thoi phong ra tu tam
    a_edx   <= (px0 >= ex) ? px0 - ex : ex - px0;
    a_edy   <= (py0 >= ey) ? py0 - ey : ey - py0;
    a_eon   <= (et != 4'd0);
    a_erad  <= {5'd0, 4'd15 - et, 2'b00} + 11'd4;      // 4..64
end

// Tang B: thien thach dau tien (chi so nho nhat) chua pixel, hinh phi thuyen
reg        m_hit, m_red;
reg  [3:0] m_r, m_c;
always @(*) begin
    m_hit = 1'b0; m_r = 4'd0; m_c = 4'd0; m_red = 1'b0;
    for (rk = 7; rk >= 0; rk = rk - 1)
        if (a_mhit[rk]) begin
            m_hit = 1'b1;
            m_r   = a_mr[rk];
            m_c   = a_mc[rk];
            m_red = a_mred[rk];
        end
end
wire [10:0] esum = {1'b0, a_edx} + {1'b0, a_edy};

reg        b_mhit, b_mred, b_u, b_e, b_sdraw, b_l, b_star, b_sh5;
reg  [3:0] b_mr, b_mc;
reg  [1:0] b_spix;
wire [1:0] s_pix = ship_px(a_sr, a_sc);
always @(posedge clk) begin
    b_mhit  <= m_hit;
    b_mr    <= m_r;
    b_mc    <= m_c;
    b_mred  <= m_red;
    b_u     <= a_u;
    b_e     <= a_eon && (esum <= a_erad) && (esum + 11'd5 > a_erad);
    b_spix  <= s_pix;
    b_sdraw <= a_sin && s_pix != 2'd0 && !(s_pix == 2'd3 && !a_flame && a_sr >= 4'd14);
    b_l     <= a_l;
    b_star  <= a_star;
    b_sh5   <= a_sh5;
end

// Tang C: hinh thien thach va chon mau
wire [1:0] m_pix = meteor_px(b_mr, b_mc);

always @(posedge clk) begin
    if (b_e)
        rgb <= 24'hFFA030;
    else if (b_u)
        rgb <= 24'hFFE860;
    else if (b_sdraw)
        rgb <= (b_spix == 2'd1) ? 24'hD0D8E0 : (b_spix == 2'd2) ? 24'h40C8F0 : 24'hF06030;
    else if (b_mhit && m_pix != 2'd0)
        rgb <= (m_pix == 2'd3) ? (b_mred ? 24'hE09070 : 24'hC0A888) :
               (m_pix == 2'd2) ? (b_mred ? 24'h702818 : 24'h4A3C30) :
                                 (b_mred ? 24'hB04828 : 24'h8A7058);
    else if (b_l)
        rgb <= 24'hD0D8E0;
    else if (b_star)
        rgb <= b_sh5 ? 24'hFFFFFF : 24'h8090B0;
    else
        rgb <= 24'h060A18;
end

endmodule
