// =====================================================================
// game_maze: game 5 "MAZE ESCAPE" - me cung.
//
// Me cung 19 x 13 o (39 x 27 vien 16 pixel, ke ca tuong) sinh ngau nhien
// bang phan cung: di ngau nhien (Aldous-Broder), gap o chua tham thi duc
// tuong giua 2 o. Ket qua la me cung hoan hao: giua 2 o bat ky co dung
// 1 duong di.
// - Phim mui ten (giu de di tiep) dua nguoi choi tu goc trai tren toi cua
//   ra o goc phai duoi.
// - 5 vien ngoc rai ngau nhien o 5 o khac nhau: +2 moi vien.
// - Toi cua ra: +5 va thuong theo thoi gian con lai, len level, me cung moi.
// - Tu level 3 chi nhin thay quanh nguoi choi, vung nhin hep dan.
// - Thanh thoi gian o duoi: het gio la thua.
// Ban do luu trong 2 khoi M4K giong nhau (2048 x 1 bit, dia chi {y, x}):
// 1 cho logic game doc / ghi, 1 cho renderer doc.
// Mau pixel tinh qua 3 tang thanh ghi tu toa do som 2 chu ky (ra o tang 1
// cua renderer).
// =====================================================================
module game_maze (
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

localparam DIR_RIGHT = 2'b00, DIR_LEFT = 2'b01, DIR_UP = 2'b10, DIR_DOWN = 2'b11;
localparam [9:0] X0 = 10'd8, Y0 = 10'd40;        // goc trai tren me cung
localparam [5:0] EX_X = 6'd37;                   // cua ra (vien)
localparam [4:0] EX_Y = 5'd25;
localparam [7:0] N_CELLS = 8'd247;               // 19 x 13

// ---------------------------------------------------------------------
// Ban do: 1 = loi di, 0 = tuong
// ---------------------------------------------------------------------
reg        map_g [0:2047];
reg        map_r [0:2047];
reg        we;
reg [10:0] wa;
reg        wd;
reg [10:0] ra;
reg        q;                   // map_g[ra], tre 1 chu ky
reg        qd;                  // q qua them 1 thanh ghi (cho buoc di cua nguoi choi)
wire [10:0] rra;
reg        rq;                  // map_r[rra]

always @(posedge clk) begin
    if (we) map_g[wa] <= wd;
    q <= map_g[ra];
    qd <= q;
end
always @(posedge clk) begin
    if (we) map_r[wa] <= wd;
    rq <= map_r[rra];
end

// ---------------------------------------------------------------------
// Trang thai
// ---------------------------------------------------------------------
reg [15:0] lfsr;
reg [11:0] clr;                 // dem xoa ban do
reg [4:0]  ci;                  // o hien tai cua phep di ngau nhien (0..18)
reg [3:0]  cj;                  // (0..12)
reg [4:0]  ni;
reg [3:0]  nj;
reg [7:0]  visited;
reg [2:0]  gem_i;               // vien ngoc dang dat
reg [5:0]  gx [0:4];            // vien ngoc (toa do vien)
reg [4:0]  gy [0:4];
reg [4:0]  gv;                  // con ngoc
reg [5:0]  tx;                  // nguoi choi (toa do vien)
reg [4:0]  ty;
reg [5:0]  mx;                  // o dang thu buoc toi
reg [4:0]  my;
reg        pend;                // co lenh di tu 1 lan bam
reg [1:0]  pend_dir;
reg [4:0]  rep;                 // dem lap khi giu phim
reg [6:0]  secs;
reg [5:0]  sub;
reg [7:0]  fc;
reg        gen;                 // dang sinh me cung (man hinh toi)
reg        igo;                 // da bat dau sinh cho van moi

localparam S_CLR = 4'd0, S_PICK = 4'd1, S_WAIT = 4'd2, S_CHK = 4'd3, S_W2 = 4'd4,
           S_GEMS = 4'd5, S_DONE = 4'd6, S_IDLE = 4'd7, S_MWAIT = 4'd8, S_MCHK = 4'd9,
           S_MW2 = 4'd10;
reg [3:0] st;

// Thoi gian moi level: 99 - 4 * level - 2 * toc do (giay)
wire [6:0] t_level = 7'd99 - {1'b0, level, 2'b00} - {2'd0, speed, 1'b0};
// Lap khi giu phim: 13 - toc do khung hinh
wire [4:0] t_rep   = 5'd13 - {1'b0, speed};

// Buoc di ngau nhien
wire [1:0] wdir = lfsr[1:0];
wire       w_ok = (wdir == DIR_RIGHT) ? (ci != 5'd18) :
                  (wdir == DIR_LEFT)  ? (ci != 5'd0)  :
                  (wdir == DIR_UP)    ? (cj != 4'd0)  : (cj != 4'd12);
wire [4:0] wi = (wdir == DIR_RIGHT) ? ci + 5'd1 : (wdir == DIR_LEFT) ? ci - 5'd1 : ci;
wire [3:0] wj = (wdir == DIR_DOWN)  ? cj + 4'd1 : (wdir == DIR_UP)   ? cj - 4'd1 : cj;

// Vien cua o (i, j): (2i + 1, 2j + 1); vien giua 2 o: (i + i' + 1, j + j' + 1)
function [10:0] cell_addr;
    input [4:0] i;
    input [3:0] j;
    begin
        cell_addr = {j, 1'b1, i, 1'b1};
    end
endfunction
// Vien giua o cu va o moi: tinh trong S_WAIT (ci, ni da on dinh), dung o S_CHK
reg  [5:0] bx;
reg  [4:0] by;
always @(posedge clk) begin
    bx     <= {1'b0, ci} + {1'b0, ni} + 6'd1;
    by     <= {1'b0, cj} + {1'b0, nj} + 5'd1;
end

// Vi tri ngau nhien cho ngoc: tinh tu gia tri ke tiep cua lfsr qua thanh ghi
// (lfsr doi moi chu ky nen r_i, r_j luon ung voi lfsr hien tai)
wire [15:0] lfsr_nx = {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
reg  [4:0] r_i;
reg  [3:0] r_j;
always @(posedge clk) begin
    r_i <= (lfsr_nx[4:0] > 5'd18) ? lfsr_nx[4:0] - 5'd16 : lfsr_nx[4:0];
    r_j <= (lfsr_nx[8:5] > 4'd12) ? lfsr_nx[8:5] - 4'd8  : lfsr_nx[8:5];
end

// Vi tri ngoc moi trung vien ngoc da dat (chi so < gem_i) thi bo, chon lai
wire [5:0] r_gx = {r_i, 1'b1};
wire [4:0] r_gy = {r_j, 1'b1};
wire       r_dup = ((gem_i > 3'd0) && gx[0] == r_gx && gy[0] == r_gy) ||
                   ((gem_i > 3'd1) && gx[1] == r_gx && gy[1] == r_gy) ||
                   ((gem_i > 3'd2) && gx[2] == r_gx && gy[2] == r_gy) ||
                   ((gem_i > 3'd3) && gx[3] == r_gx && gy[3] == r_gy);

// Huong di cua nguoi choi
wire [1:0] hdir = hold[0] ? DIR_RIGHT : hold[1] ? DIR_LEFT : hold[2] ? DIR_UP : DIR_DOWN;
wire       h_on = (hold != 4'd0);
wire [1:0] mdir = pend ? pend_dir : hdir;
wire [5:0] mtx  = (mdir == DIR_RIGHT) ? tx + 6'd1 : (mdir == DIR_LEFT) ? tx - 6'd1 : tx;
wire [4:0] mty  = (mdir == DIR_DOWN)  ? ty + 5'd1 : (mdir == DIR_UP)   ? ty - 5'd1 : ty;

// Ngoc o vi tri moi
wire [4:0] gem_hit;
genvar gk;
generate
    for (gk = 0; gk < 5; gk = gk + 1) begin : G_GEM
        assign gem_hit[gk] = gv[gk] && (gx[gk] == mx) && (gy[gk] == my);
    end
endgenerate
// Cac co cua o dang thu buoc toi, tinh trong S_MWAIT (mx, my, gv, secs da
// on dinh), dung o S_MCHK cung du lieu ban do
reg  [4:0] m_hit;
reg        m_exit;
reg  [3:0] m_bonus;
always @(posedge clk) begin
    m_hit   <= gem_hit;
    m_exit  <= (mx == EX_X) && (my == EX_Y);
    m_bonus <= 4'd5 + ((secs[6:3] > 4'd10) ? 4'd10 : secs[6:3]);
end

reg        add_go;
reg  [3:0] add_n;

always @(posedge clk or posedge rst) begin
    if (rst) begin
        init_done <= 1'b0;
        over      <= 1'b0;
        level     <= 4'd1;
        lfsr      <= 16'h3A5C;
        clr       <= 12'd0;
        ci        <= 5'd0;
        cj        <= 4'd0;
        ni        <= 5'd0;
        nj        <= 4'd0;
        visited   <= 8'd0;
        gem_i     <= 3'd0;
        gv        <= 5'd0;
        tx        <= 6'd1;
        ty        <= 5'd1;
        mx        <= 6'd1;
        my        <= 5'd1;
        pend      <= 1'b0;
        pend_dir  <= 2'd0;
        rep       <= 5'd0;
        secs      <= 7'd0;
        sub       <= 6'd0;
        fc        <= 8'd0;
        gen       <= 1'b1;
        igo       <= 1'b0;
        st        <= S_DONE;
        we        <= 1'b0;
        wa        <= 11'd0;
        wd        <= 1'b0;
        ra        <= 11'd0;
        add_go    <= 1'b0;
        add_n     <= 4'd0;
        {ev_point, ev_bonus, ev_level, ev_die} <= 4'b0000;
        gx[0] <= 6'd1; gx[1] <= 6'd1; gx[2] <= 6'd1; gx[3] <= 6'd1; gx[4] <= 6'd1;
        gy[0] <= 5'd1; gy[1] <= 5'd1; gy[2] <= 5'd1; gy[3] <= 5'd1; gy[4] <= 5'd1;
    end else begin
        we     <= 1'b0;
        add_go <= 1'b0;
        {ev_point, ev_bonus, ev_level, ev_die} <= 4'b0000;
        lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
        if (!st_init) begin
            init_done <= 1'b0;
            igo       <= 1'b0;
        end

        if (st_init && !init_done && !igo) begin
            // Bat dau van moi: sinh me cung, xong thi S_DONE bao san sang
            over    <= 1'b0;
            level   <= 4'd1;
            gen     <= 1'b1;
            igo     <= 1'b1;
            clr     <= 12'd0;
            st      <= S_CLR;
        end else if (st_init && !init_done && st == S_DONE) begin
            init_done <= 1'b1;
            gen       <= 1'b0;
            tx        <= 6'd1;
            ty        <= 5'd1;
            pend      <= 1'b0;
            rep       <= 5'd0;
            secs      <= t_level;
            sub       <= 6'd0;
            st        <= S_IDLE;
        end else if (st_init || (st_play && !over)) begin
            if (st_play && dir_valid) begin
                pend     <= 1'b1;
                pend_dir <= dir_req;
            end

            case (st)
            // ---- Sinh me cung ----
            S_CLR: begin
                we  <= 1'b1;
                wa  <= clr[10:0];
                wd  <= 1'b0;
                clr <= clr + 12'd1;
                if (clr[11]) begin
                    wa      <= cell_addr(5'd0, 4'd0);
                    wd      <= 1'b1;
                    ci      <= 5'd0;
                    cj      <= 4'd0;
                    visited <= 8'd1;
                    st      <= S_PICK;
                end
            end

            S_PICK: if (w_ok) begin
                ni <= wi;
                nj <= wj;
                ra <= cell_addr(wi, wj);
                st <= S_WAIT;
            end

            S_WAIT: st <= S_CHK;

            S_CHK: begin
                if (!q) begin
                    // O chua tham: duc tuong giua 2 o
                    we      <= 1'b1;
                    wa      <= {by, bx};
                    wd      <= 1'b1;
                    visited <= visited + 8'd1;
                    st      <= S_W2;
                end else
                    st      <= S_PICK;
                ci <= ni;
                cj <= nj;
            end

            S_W2: begin
                we <= 1'b1;
                wa <= cell_addr(ci, cj);
                wd <= 1'b1;
                if (visited == N_CELLS) begin
                    gem_i <= 3'd0;
                    st    <= S_GEMS;
                end else
                    st    <= S_PICK;
            end

            S_GEMS: begin
                // Dat 5 vien ngoc o 5 o khac nhau, khong o o xuat phat hay cua ra
                if (gem_i == 3'd5)
                    st <= S_DONE;
                else if (!((r_i == 5'd0 && r_j == 4'd0) || (r_i == 5'd18 && r_j == 4'd12) || r_dup)) begin
                    gx[gem_i] <= r_gx;
                    gy[gem_i] <= r_gy;
                    gv[gem_i] <= 1'b1;
                    gem_i     <= gem_i + 3'd1;
                end
            end

            S_DONE: if (st_play) begin
                // Me cung moi khi qua man
                gen  <= 1'b0;
                tx   <= 6'd1;
                ty   <= 5'd1;
                pend <= 1'b0;
                rep  <= 5'd0;
                secs <= t_level;
                sub  <= 6'd0;
                st   <= S_IDLE;
            end

            // ---- Choi ----
            S_IDLE: if (frame_pulse && st_play) begin
                fc <= fc + 8'd1;
                if (rep != 5'd0) rep <= rep - 5'd1;
                if (sub == 6'd59) begin
                    sub <= 6'd0;
                    if (secs == 7'd1) begin
                        secs   <= 7'd0;
                        over   <= 1'b1;
                        ev_die <= 1'b1;
                    end else
                        secs <= secs - 7'd1;
                end else
                    sub <= sub + 6'd1;
                if (pend || (h_on && rep == 5'd0)) begin
                    mx  <= mtx;
                    my  <= mty;
                    ra  <= {mty, mtx};
                    rep <= pend ? {t_rep[3:0], 1'b0} : t_rep;   // lan dau cho lau hon
                    pend <= 1'b0;
                    st  <= S_MWAIT;
                end
            end

            S_MWAIT: st <= S_MW2;       // doc ban do; m_hit, m_exit, m_bonus tinh o day
            S_MW2:   st <= S_MCHK;      // q -> qd

            S_MCHK: begin
                st <= S_IDLE;
                if (qd) begin
                    tx <= mx;
                    ty <= my;
                    if (m_hit != 5'd0) begin
                        gv       <= gv & ~m_hit;
                        add_go   <= 1'b1;
                        add_n    <= 4'd2;
                        ev_point <= 1'b1;
                    end
                    if (m_exit) begin
                        // Toi cua ra: +5 + (giay con lai / 8, toi da 10)
                        add_go   <= 1'b1;
                        add_n    <= m_bonus;
                        ev_level <= 1'b1;
                        if (level != 4'd9) level <= level + 4'd1;
                        gen      <= 1'b1;
                        clr      <= 12'd0;
                        st       <= S_CLR;
                    end
                end
            end

            default: st <= S_IDLE;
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
// Tang A: o dang ve, doc ban do (map_r ra o tang B), nguoi choi, ngoc, cua ra
wire [9:0] lx  = px0 - X0;
wire [9:0] ly  = py0 - Y0;
assign rra = {ly[8:4], lx[9:4]};
wire       in_maze = (px0 >= X0) && (lx < 10'd624) && (py0 >= Y0) && (ly < 10'd432);
wire [5:0] ptx = lx[9:4];
wire [4:0] pty = ly[8:4];
wire [3:0] ox  = lx[3:0];
wire [3:0] oy  = ly[3:0];

// Nguoi choi: hinh tron ban kinh 6 giua vien
wire [3:0] cdx = ox[3] ? ox - 4'd8 : 4'd7 - ox;   // 0..7 tu tam
wire [3:0] cdy = oy[3] ? oy - 4'd8 : 4'd7 - oy;
wire [7:0] cd2 = cdx * cdx + cdy * cdy;
wire       p_on = (ptx == tx) && (pty == ty) && (cd2 < 8'd36);
wire       p_hi = p_on && (ox[3:1] == 3'd2) && (oy[3:1] == 3'd2);

// Ngoc: hinh thoi
integer rk;
reg     g_here;
always @(*) begin
    g_here = 1'b0;
    for (rk = 0; rk < 5; rk = rk + 1)
        if (gv[rk] && gx[rk] == ptx && gy[rk] == pty) g_here = 1'b1;
end
wire       gem_on = g_here && (cdx + cdy < 4'd6);

// Cua ra: o vuong nhap nhay
wire       ex_on = (ptx == EX_X) && (pty == EX_Y) && (cdx < 4'd6) && (cdy < 4'd6);

// Tam nhin tu level 3: khoang cach xap xi max + min / 2. Hieu toa do theo
// 2 chieu tinh truoc tu toa do som (tang A0), tang A chi chon gia tri duong.
wire [9:0] pcx = {tx, 4'd8} + X0;
wire [9:0] pcy = {1'b0, ty, 4'd8} + Y0;
reg  [9:0] z_dxp, z_dxn, z_dyp, z_dyn;
reg        z_xge, z_yge;
always @(posedge clk) begin
    z_dxp <= px - pcx;
    z_dxn <= pcx - px;
    z_xge <= (px >= pcx);
    z_dyp <= py - pcy;
    z_dyn <= pcy - py;
    z_yge <= (py >= pcy);
end
wire [9:0] fdx = z_xge ? z_dxp : z_dxn;
wire [9:0] fdy = z_yge ? z_dyp : z_dyn;

// Thanh thoi gian
wire [9:0] bxx  = px0 - X0;
wire       t_on = (py0 >= 10'd474) && (py0 < 10'd478) && (px0 >= X0) && (bxx < {1'b0, secs, 2'b00});

reg        a_t, a_red, a_out, a_p, a_phi, a_gem, a_gem2, a_ex, a_exc, a_e0, a_e15, a_c8;
reg [10:0] a_fd1, a_fd2;
reg        a_xgy;
always @(posedge clk) begin
    a_t    <= t_on;
    a_red  <= (secs < 7'd10);
    a_out  <= !in_maze || gen;
    a_p    <= p_on;
    a_phi  <= p_hi;
    a_gem  <= gem_on;
    a_gem2 <= (cdx + cdy < 4'd2);
    a_ex   <= ex_on;
    a_exc  <= fc[4];
    a_e0   <= (ox == 4'd0 || oy == 4'd0);
    a_e15  <= (ox == 4'd15 || oy == 4'd15);
    a_c8   <= (ox == 4'd8 && oy == 4'd8);
    // fdist = max + min / 2: tinh san 2 tong, tang B chi chon
    a_fd1  <= {1'b0, fdx} + {2'b0, fdy[9:1]};       // khi fdx > fdy
    a_fd2  <= {1'b0, fdy} + {2'b0, fdx[9:1]};
    a_xgy  <= (fdx > fdy);
end

// Tang B: suong mu (tu level 3), o tuong / loi di (rq = map_r o pixel nay)
wire [10:0] fdist = a_xgy ? a_fd1 : a_fd2;
wire [10:0] frad  = 11'd200 - {3'd0, level, 4'd0};

reg        b_t, b_red, b_out, b_fog, b_dim, b_p, b_phi, b_gem, b_gem2, b_ex, b_exc, b_open, b_e0, b_e15, b_c8;
always @(posedge clk) begin
    b_t    <= a_t;
    b_red  <= a_red;
    b_out  <= a_out;
    b_fog  <= (level >= 4'd3) && (fdist > frad);
    b_dim  <= (level >= 4'd3) && (fdist + 11'd24 > frad);
    b_p    <= a_p;
    b_phi  <= a_phi;
    b_gem  <= a_gem;
    b_gem2 <= a_gem2;
    b_ex   <= a_ex;
    b_exc  <= a_exc;
    b_open <= rq;
    b_e0   <= a_e0;
    b_e15  <= a_e15;
    b_c8   <= a_c8;
end

// Tang C: chon mau
always @(posedge clk) begin
    if (b_t)
        rgb <= b_red ? 24'hF04030 : 24'h50C878;
    else if (b_out)
        rgb <= 24'h080A10;
    else if (b_fog)
        rgb <= 24'h000000;
    else if (b_p)
        rgb <= b_phi ? 24'hE8FCFF : 24'h38D8F8;
    else if (b_gem)
        rgb <= b_gem2 ? 24'hFFF4B0 : 24'hFFC830;
    else if (b_ex)
        rgb <= b_exc ? 24'h40E070 : 24'h28B050;
    else if (!b_open)
        // Tuong: da xam, canh tren / trai sang, duoi / phai toi
        rgb <= b_e0  ? (b_dim ? 24'h3C4250 : 24'h7C88A0) :
               b_e15 ? (b_dim ? 24'h1C2028 : 24'h363C4C) :
                       (b_dim ? 24'h2C3240 : 24'h5A6478);
    else
        rgb <= b_c8 ? 24'h262C3A : (b_dim ? 24'h0C0E14 : 24'h141822);
end

endmodule
