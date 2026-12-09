// =====================================================================
// game_engine: toan bo logic tro choi.
//
// - Ran duoc luu trong grid_ram: moi dot la 1 o, ghi huong ve phia dau
//   (front) va phia duoi (back). Duoi ran di theo huong front cua chinh no,
//   nen do dai ran khong bi gioi han boi so thanh ghi.
// - Moi buoc di chuyen, sinh moi, dat tuong deu chay tuan tu ngay sau
//   frame_pulse (dau vung xoa doc cua VGA), xong truoc khi ve khung hinh moi.
// - move_off (0..16 pixel) cho renderer ve ran truot muot giua 2 buoc.
// - Moi thuong: +1 diem, dai them 1. Cu 5 moi thuong thi len 1 level va
//   xuat hien 1 moi lon 2x2: diem tu 10 giam dan ve 1 trong ~5 giay, dai them 1.
// - Toc do 1..9 do nguoi choi chon o man hinh cho, giu nguyen ca van.
//   Level 1..9 chi them tuong chuong ngai vat (tu level 3).
//
// Huong: 00 RIGHT, 01 LEFT, 10 UP, 11 DOWN
// =====================================================================
module game_engine #(
    parameter GW = 40,              // so cot cua man choi
    parameter GH = 28               // so hang cua man choi
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        frame_pulse, // 1 xung o dau moi vung xoa doc (~60 Hz)
    input  wire        st_init,
    input  wire        st_play,
    input  wire [3:0]  speed,       // toc do 1..9 chon o man hinh cho

    input  wire        dir_valid,   // xung yeu cau doi huong
    input  wire [1:0]  dir_req,

    // Cong A cua grid_ram
    output reg  [10:0] ram_addr,
    output reg         ram_we,
    output reg  [7:0]  ram_din,
    input  wire [7:0]  ram_dout,

    output reg         init_done,
    output reg         dead,

    // Trang thai cho renderer
    output reg  [5:0]  head_x,
    output reg  [4:0]  head_y,
    output reg  [1:0]  head_dir,
    output reg  [5:0]  tail_x,
    output reg  [4:0]  tail_y,
    output reg         ghost_valid, // o duoi cu dang rut dan
    output reg  [5:0]  ghost_x,
    output reg  [4:0]  ghost_y,
    output reg  [1:0]  ghost_dir,
    output reg         ghost_s,     // soc mau cua o duoi cu
    output reg  [4:0]  move_off,    // 0..16: dau ran da truot vao o moi bao nhieu pixel

    output reg         food_valid,
    output reg  [5:0]  food_x,
    output reg  [4:0]  food_y,
    output reg         big_valid,
    output reg  [5:0]  big_x,
    output reg  [4:0]  big_y,
    output reg  [3:0]  big_pts,     // diem cua moi lon luc nay (10..1)

    output reg  [3:0]  level,
    output reg  [15:0] score_bcd,
    output wire        level_up_show,

    output reg         ev_eat,
    output reg         ev_big,
    output reg         ev_level,
    output reg         ev_die
);

localparam DIR_RIGHT = 2'b00, DIR_LEFT = 2'b01, DIR_UP = 2'b10, DIR_DOWN = 2'b11;
localparam T_EMPTY = 2'b00, T_SNAKE = 2'b01, T_WALL = 2'b10;

localparam [5:0] INIT_TAIL_X = 6'd4;
localparam [4:0] INIT_Y      = 5'd13;

function [1:0] rev;
    input [1:0] d;
    rev = {d[1], ~d[0]};
endfunction

// So khung hinh cho moi buoc di chuyen theo toc do (60 Hz / N buoc/giay)
function [3:0] frames_per_step;
    input [3:0] sp;
    case (sp)
        4'd1:    frames_per_step = 4'd12; //  5 buoc/s
        4'd2:    frames_per_step = 4'd10; //  6
        4'd3:    frames_per_step = 4'd9;  //  6.7
        4'd4:    frames_per_step = 4'd8;  //  7.5
        4'd5:    frames_per_step = 4'd7;  //  8.6
        4'd6:    frames_per_step = 4'd6;  // 10
        4'd7:    frames_per_step = 4'd5;  // 12
        4'd8:    frames_per_step = 4'd4;  // 15
        default: frames_per_step = 4'd3;  // 20
    endcase
endfunction

// Ban do tuong chuong ngai vat, cong don theo level
function wall_pat;
    input [3:0] lv;
    input [5:0] x;
    input [4:0] y;
    reg l3, l4, l5, l6, l7;
    begin
        l3 = (y == 5'd6 || y == 5'd21) && (x >= 6'd12 && x <= 6'd27);
        l4 = (x == 6'd6 || x == 6'd33) && (y >= 5'd9 && y <= 5'd18);
        l5 = ((y == 5'd2  || y == 5'd25) && ((x >= 6'd2 && x <= 6'd6) || (x >= 6'd33 && x <= 6'd37))) ||
             ((x == 6'd2  || x == 6'd37) && ((y >= 5'd2 && y <= 5'd6) || (y >= 5'd21 && y <= 5'd25)));
        l6 = ((x == 6'd19 || x == 6'd20) && (y >= 5'd10 && y <= 5'd17)) ||
             ((y == 5'd13 || y == 5'd14) && (x >= 6'd16 && x <= 6'd23));
        l7 = (y == 5'd13 || y == 5'd14) && ((x >= 6'd10 && x <= 6'd12) || (x >= 6'd27 && x <= 6'd29));
        wall_pat = (lv >= 4'd3 && l3) || (lv >= 4'd4 && l4) || (lv >= 4'd5 && l5) ||
                   (lv >= 4'd6 && l6) || (lv >= 4'd7 && l7);
    end
endfunction

// ---------------------------------------------------------------------
// LFSR 16 bit chay lien tuc (thoi diem nguoi choi bam lam gia tri ngau nhien)
// ---------------------------------------------------------------------
reg [15:0] lfsr;
always @(posedge clk or posedge rst) begin
    if (rst) lfsr <= 16'hACE1;
    else     lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
end

// ---------------------------------------------------------------------
// Nhip di chuyen va do truot
// ---------------------------------------------------------------------
reg  [3:0] f_cnt;     // so khung hinh tu buoc truoc
reg        moved;     // da di it nhat 1 buoc trong van nay
wire [3:0] n_frames = frames_per_step(speed);
// Do truot = (f_cnt+1) * 16 / n_frames, lam tron xuong. Tra bang thay cho
// phep chia (n_frames chi co 10 gia tri), gia tri cuoi moi nhip la 16.
function [4:0] off_tab;
    input [3:0] n;
    input [3:0] f;
    case ({n, f})
        {4'd3, 4'd0}: off_tab = 5'd5;
        {4'd3, 4'd1}: off_tab = 5'd10;
        {4'd4, 4'd0}: off_tab = 5'd4;
        {4'd4, 4'd1}: off_tab = 5'd8;
        {4'd4, 4'd2}: off_tab = 5'd12;
        {4'd5, 4'd0}: off_tab = 5'd3;
        {4'd5, 4'd1}: off_tab = 5'd6;
        {4'd5, 4'd2}: off_tab = 5'd9;
        {4'd5, 4'd3}: off_tab = 5'd12;
        {4'd6, 4'd0}: off_tab = 5'd2;
        {4'd6, 4'd1}: off_tab = 5'd5;
        {4'd6, 4'd2}: off_tab = 5'd8;
        {4'd6, 4'd3}: off_tab = 5'd10;
        {4'd6, 4'd4}: off_tab = 5'd13;
        {4'd7, 4'd0}: off_tab = 5'd2;
        {4'd7, 4'd1}: off_tab = 5'd4;
        {4'd7, 4'd2}: off_tab = 5'd6;
        {4'd7, 4'd3}: off_tab = 5'd9;
        {4'd7, 4'd4}: off_tab = 5'd11;
        {4'd7, 4'd5}: off_tab = 5'd13;
        {4'd8, 4'd0}: off_tab = 5'd2;
        {4'd8, 4'd1}: off_tab = 5'd4;
        {4'd8, 4'd2}: off_tab = 5'd6;
        {4'd8, 4'd3}: off_tab = 5'd8;
        {4'd8, 4'd4}: off_tab = 5'd10;
        {4'd8, 4'd5}: off_tab = 5'd12;
        {4'd8, 4'd6}: off_tab = 5'd14;
        {4'd9, 4'd0}: off_tab = 5'd1;
        {4'd9, 4'd1}: off_tab = 5'd3;
        {4'd9, 4'd2}: off_tab = 5'd5;
        {4'd9, 4'd3}: off_tab = 5'd7;
        {4'd9, 4'd4}: off_tab = 5'd8;
        {4'd9, 4'd5}: off_tab = 5'd10;
        {4'd9, 4'd6}: off_tab = 5'd12;
        {4'd9, 4'd7}: off_tab = 5'd14;
        {4'd10, 4'd0}: off_tab = 5'd1;
        {4'd10, 4'd1}: off_tab = 5'd3;
        {4'd10, 4'd2}: off_tab = 5'd4;
        {4'd10, 4'd3}: off_tab = 5'd6;
        {4'd10, 4'd4}: off_tab = 5'd8;
        {4'd10, 4'd5}: off_tab = 5'd9;
        {4'd10, 4'd6}: off_tab = 5'd11;
        {4'd10, 4'd7}: off_tab = 5'd12;
        {4'd10, 4'd8}: off_tab = 5'd14;
        {4'd12, 4'd0}: off_tab = 5'd1;
        {4'd12, 4'd1}: off_tab = 5'd2;
        {4'd12, 4'd2}: off_tab = 5'd4;
        {4'd12, 4'd3}: off_tab = 5'd5;
        {4'd12, 4'd4}: off_tab = 5'd6;
        {4'd12, 4'd5}: off_tab = 5'd8;
        {4'd12, 4'd6}: off_tab = 5'd9;
        {4'd12, 4'd7}: off_tab = 5'd10;
        {4'd12, 4'd8}: off_tab = 5'd12;
        {4'd12, 4'd9}: off_tab = 5'd13;
        {4'd12, 4'd10}: off_tab = 5'd14;
        default: off_tab = 5'd16;
    endcase
endfunction
wire [4:0] off_lut = off_tab(n_frames, f_cnt);          // 1..16
// Lay qua thanh ghi: move_off chi doi trong vung xoa doc nen tre 1 chu ky
// khong anh huong hinh anh.
always @(posedge clk or posedge rst) begin
    if (rst) move_off <= 5'd16;
    else     move_off <= (moved && !dead) ? off_lut : 5'd16;
end

reg [6:0] lvl_flash;  // so khung hinh con hien "LEVEL UP"
assign level_up_show = (lvl_flash != 7'd0);

// ---------------------------------------------------------------------
// FSM chinh
// ---------------------------------------------------------------------
localparam ST_IDLE      = 5'd0,
           ST_CLR       = 5'd1,
           ST_SNAKE     = 5'd2,
           ST_STEP      = 5'd3,
           ST_STEP_RD   = 5'd4,
           ST_STEP_WAIT = 5'd5,
           ST_STEP_CHK  = 5'd6,
           ST_TAIL_WAIT = 5'd7,
           ST_TAIL_CHK  = 5'd8,
           ST_OLD_HEAD  = 5'd9,
           ST_NEW_HEAD  = 5'd10,
           ST_POST      = 5'd11,
           ST_LVL       = 5'd12,
           ST_LVL_WAIT  = 5'd13,
           ST_LVL_CHK   = 5'd14,
           ST_FOOD      = 5'd15,
           ST_FOOD_WAIT = 5'd16,
           ST_FOOD_CHK  = 5'd17,
           ST_BIG       = 5'd18,
           ST_BIG_RD    = 5'd19,
           ST_BIG_WAIT  = 5'd20,
           ST_BIG_CHK   = 5'd21,
           ST_DONE      = 5'd22;

reg [4:0]  state;
reg [10:0] cnt;          // bo dem quet dia chi / so lan thu

// Hang doi 2 lenh re
reg [1:0]  q0, q1;
reg [1:0]  qn;
wire [1:0] q_ref = (qn == 2'd0) ? head_dir : (qn == 2'd1) ? q0 : q1;

// Thong tin dau ran (de ghi lai o dau cu khi ran di tiep)
reg [1:0]  hb;           // huong back cua o dau
reg        hs;           // soc mau cua o dau
reg        hbulge;       // o dau co vet nuot moi

// Buoc hien tai
reg [1:0]  mv;
reg [5:0]  nhx;
reg [4:0]  nhy;
reg        oob;
reg        ate_food, ate_big;
reg [3:0]  grow_pend;
reg [2:0]  normal_cnt;
reg        big_req;
reg        lvl_up;
reg [4:0]  score_add;     // so diem cong them o buoc vua xong
reg        score_go;      // xung bao co diem can cong

// Moi lon dem nguoc
reg [4:0]  big_sub;

// Ung vien vi tri moi
reg [5:0]  cx;
reg [4:0]  cy;
reg [1:0]  bk;           // o thu may trong 4 o cua moi lon

wire [5:0] lx_rand = lfsr[5:0];
wire [4:0] ly_rand = lfsr[12:8];

// Khoang cach Manhattan tu o dang quet toi dau ran
wire [5:0] sw_x = ram_addr[5:0];
wire [4:0] sw_y = ram_addr[10:6];
wire [5:0] dxa  = (sw_x > head_x) ? (sw_x - head_x) : (head_x - sw_x);
wire [4:0] dya  = (sw_y > head_y) ? (sw_y - head_y) : (head_y - sw_y);
wire       near_head = ({1'b0, dxa} + {2'b0, dya}) <= 7'd4;

function in_big;
    input [5:0] x; input [4:0] y;
    input [5:0] bx; input [4:0] by;
    in_big = (x == bx || x == bx + 6'd1) && (y == by || y == by + 5'd1);
endfunction

// Tong do dai can tang them o buoc nay
wire [3:0] add_now = grow_pend + (ate_food ? 4'd1 : 4'd0) + (ate_big ? 4'd1 : 4'd0);

// Cac dieu kien khong phu thuoc du lieu RAM duoc tinh truoc qua thanh ghi
// (de tang Fmax): o trang thai doc RAM, chung da on dinh tu chu ky truoc.
//  - ST_STEP_CHK (chu ky thu 2): ran khong dai them va dau moi vao o duoi
//    sap roi di -> khong tinh la can than; do dai con cho sau buoc nay
//  - ST_LVL_CHK: o (cnt) hop le de dat tuong (tru dieu kien o trong)
//  - ST_IDLE: da du so khung hinh cho buoc tiep theo
reg        an_zero, tail_free, lvl_cand, step_due;
reg [3:0]  gp_next;
always @(posedge clk) begin
    an_zero   <= (add_now == 4'd0);
    tail_free <= (add_now == 4'd0) && nhx == tail_x && nhy == tail_y;
    gp_next   <= (add_now == 4'd0) ? 4'd0 : add_now - 4'd1;
    lvl_cand  <= cnt[5:0] < GW && cnt[10:6] < GH &&
                 wall_pat(level, cnt[5:0], cnt[10:6]) && !near_head &&
                 !(food_valid && cnt[5:0] == food_x && cnt[10:6] == food_y) &&
                 !(big_valid && in_big(cnt[5:0], cnt[10:6], big_x, big_y));
    step_due  <= (f_cnt >= n_frames - 4'd1);
end

always @(posedge clk or posedge rst) begin
    if (rst) begin
        state       <= ST_IDLE;
        cnt         <= 11'd0;
        ram_addr    <= 11'd0;
        ram_we      <= 1'b0;
        ram_din     <= 8'd0;
        init_done   <= 1'b0;
        dead        <= 1'b0;
        head_x      <= INIT_TAIL_X + 6'd3;
        head_y      <= INIT_Y;
        head_dir    <= DIR_RIGHT;
        tail_x      <= INIT_TAIL_X;
        tail_y      <= INIT_Y;
        ghost_valid <= 1'b0;
        ghost_x     <= 6'd0;
        ghost_y     <= 5'd0;
        ghost_dir   <= DIR_RIGHT;
        ghost_s     <= 1'b0;
        food_valid  <= 1'b0;
        food_x      <= 6'd0;
        food_y      <= 5'd0;
        big_valid   <= 1'b0;
        big_x       <= 6'd0;
        big_y       <= 5'd0;
        big_pts     <= 4'd0;
        big_sub     <= 5'd0;
        level       <= 4'd1;
        f_cnt       <= 4'd0;
        moved       <= 1'b0;
        lvl_flash   <= 7'd0;
        q0 <= 2'd0; q1 <= 2'd0; qn <= 2'd0;
        hb <= DIR_LEFT; hs <= 1'b1; hbulge <= 1'b0;
        mv <= DIR_RIGHT; nhx <= 6'd0; nhy <= 5'd0; oob <= 1'b0;
        ate_food <= 1'b0; ate_big <= 1'b0;
        grow_pend   <= 4'd0;
        normal_cnt  <= 3'd0;
        big_req     <= 1'b0;
        lvl_up      <= 1'b0;
        score_add   <= 5'd0;
        score_go    <= 1'b0;
        cx <= 6'd0; cy <= 5'd0; bk <= 2'd0;
        ev_eat <= 1'b0; ev_big <= 1'b0; ev_level <= 1'b0; ev_die <= 1'b0;
    end else begin
        ram_we   <= 1'b0;
        score_go <= 1'b0;
        ev_eat   <= 1'b0;
        ev_big   <= 1'b0;
        ev_level <= 1'b0;
        ev_die   <= 1'b0;

        if (!st_init)
            init_done <= 1'b0;

        // Nhan lenh re vao hang doi (bo qua lenh trung huong hoac quay dau 180)
        if (st_play && dir_valid && state != ST_STEP && qn != 2'd2 &&
            dir_req != q_ref && dir_req != rev(q_ref)) begin
            if (qn == 2'd0) q0 <= dir_req;
            else            q1 <= dir_req;
            qn <= qn + 2'd1;
        end

        // Diem moi lon va dong chu LEVEL UP giam theo tung khung hinh choi
        if (frame_pulse && st_play) begin
            if (lvl_flash != 7'd0)
                lvl_flash <= lvl_flash - 7'd1;
            if (big_valid) begin
                if (big_sub == 5'd0) begin
                    big_sub <= 5'd29;
                    if (big_pts == 4'd1) big_valid <= 1'b0;
                    else                 big_pts   <= big_pts - 4'd1;
                end else
                    big_sub <= big_sub - 5'd1;
            end
        end

        case (state)
        // -------------------------------------------------------------
        ST_IDLE: begin
            if (st_init && !init_done) begin
                // Van moi: xoa toan bo ban do
                dead        <= 1'b0;
                cnt         <= 11'd0;
                level       <= 4'd1;
                f_cnt       <= 4'd0;
                moved       <= 1'b0;
                lvl_flash   <= 7'd0;
                qn          <= 2'd0;
                grow_pend   <= 4'd0;
                normal_cnt  <= 3'd0;
                big_req     <= 1'b0;
                food_valid  <= 1'b0;
                big_valid   <= 1'b0;
                ghost_valid <= 1'b0;
                state       <= ST_CLR;
            end else if (frame_pulse && st_play && !dead) begin
                if (step_due)
                    state <= ST_STEP;
                else
                    f_cnt <= f_cnt + 4'd1;
            end
        end

        // -------------------------------------------------------------
        // Khoi tao van moi
        ST_CLR: begin
            ram_addr <= cnt;
            ram_din  <= 8'h00;
            ram_we   <= 1'b1;
            cnt      <= cnt + 11'd1;
            if (cnt == 11'd2047) begin
                cnt   <= 11'd0;
                state <= ST_SNAKE;
            end
        end

        ST_SNAKE: begin
            // Ran dai 4 dot o hang 13, x = 4..7, dang di sang phai
            ram_addr <= {INIT_Y, INIT_TAIL_X + cnt[5:0]};
            ram_din  <= {T_SNAKE, DIR_RIGHT, DIR_LEFT, 1'b0, cnt[0]};
            ram_we   <= 1'b1;
            cnt      <= cnt + 11'd1;
            if (cnt == 11'd3) begin
                head_x   <= INIT_TAIL_X + 6'd3;
                head_y   <= INIT_Y;
                head_dir <= DIR_RIGHT;
                tail_x   <= INIT_TAIL_X;
                tail_y   <= INIT_Y;
                hb       <= DIR_LEFT;
                hs       <= 1'b1;
                hbulge   <= 1'b0;
                cnt      <= 11'd0;
                state    <= ST_FOOD;
            end
        end

        // -------------------------------------------------------------
        // Mot buoc di chuyen
        ST_STEP: begin
            if (qn != 2'd0) begin
                mv <= q0;
                q0 <= q1;
                qn <= qn - 2'd1;
            end else
                mv <= head_dir;
            state <= ST_STEP_RD;
        end

        ST_STEP_RD: begin
            case (mv)
                DIR_RIGHT: begin nhx <= head_x + 6'd1; nhy <= head_y;        oob <= (head_x == GW - 1); end
                DIR_LEFT : begin nhx <= head_x - 6'd1; nhy <= head_y;        oob <= (head_x == 6'd0);   end
                DIR_UP   : begin nhx <= head_x;        nhy <= head_y - 5'd1; oob <= (head_y == 5'd0);   end
                default  : begin nhx <= head_x;        nhy <= head_y + 5'd1; oob <= (head_y == GH - 1); end
            endcase
            state <= ST_STEP_WAIT;
        end

        ST_STEP_WAIT: begin
            // Doc o ma dau ran sap di vao
            ram_addr <= {nhy, nhx};
            ate_food <= food_valid && (nhx == food_x) && (nhy == food_y);
            ate_big  <= big_valid  && in_big(nhx, nhy, big_x, big_y);
            cnt      <= 11'd0;
            state    <= ST_STEP_CHK;
        end

        ST_STEP_CHK: begin
            // cho 1 chu ky de du lieu RAM san sang
            if (cnt == 11'd0) begin
                cnt <= 11'd1;
            end else begin
                if (oob ||
                    ram_dout[7:6] == T_WALL ||
                    (ram_dout[7:6] == T_SNAKE && !tail_free)) begin
                    // Va cham: ket thuc van
                    dead   <= 1'b1;
                    ev_die <= 1'b1;
                    state  <= ST_IDLE;
                end else begin
                    grow_pend <= gp_next;
                    if (an_zero) begin
                        ram_addr <= {tail_y, tail_x};
                        state    <= ST_TAIL_WAIT;
                    end else begin
                        ghost_valid <= 1'b0;
                        state       <= ST_OLD_HEAD;
                    end
                end
            end
        end

        ST_TAIL_WAIT: begin
            state <= ST_TAIL_CHK;
        end

        ST_TAIL_CHK: begin
            // Xoa o duoi cu, duoi moi la o phia front cua no
            ghost_valid <= 1'b1;
            ghost_x     <= tail_x;
            ghost_y     <= tail_y;
            ghost_dir   <= ram_dout[5:4];
            ghost_s     <= ram_dout[0];
            ram_addr    <= {tail_y, tail_x};
            ram_din     <= 8'h00;
            ram_we      <= 1'b1;
            case (ram_dout[5:4])
                DIR_RIGHT: tail_x <= tail_x + 6'd1;
                DIR_LEFT : tail_x <= tail_x - 6'd1;
                DIR_UP   : tail_y <= tail_y - 5'd1;
                default  : tail_y <= tail_y + 5'd1;
            endcase
            state <= ST_OLD_HEAD;
        end

        ST_OLD_HEAD: begin
            // O dau cu tro thanh than: ghi huong front moi
            ram_addr <= {head_y, head_x};
            ram_din  <= {T_SNAKE, mv, hb, hbulge, hs};
            ram_we   <= 1'b1;
            state    <= ST_NEW_HEAD;
        end

        ST_NEW_HEAD: begin
            ram_addr <= {nhy, nhx};
            ram_din  <= {T_SNAKE, mv, rev(mv), (ate_food | ate_big), ~hs};
            ram_we   <= 1'b1;
            head_x   <= nhx;
            head_y   <= nhy;
            head_dir <= mv;
            hb       <= rev(mv);
            hs       <= ~hs;
            hbulge   <= ate_food | ate_big;
            f_cnt    <= 4'd0;
            moved    <= 1'b1;
            state    <= ST_POST;
        end

        ST_POST: begin
            lvl_up <= 1'b0;
            score_add <= (ate_food ? 5'd1 : 5'd0) + (ate_big ? {1'b0, big_pts} : 5'd0);
            score_go  <= ate_food | ate_big;
            if (ate_food) begin
                food_valid <= 1'b0;
                ev_eat     <= 1'b1;
                if (normal_cnt == 3'd4) begin
                    normal_cnt <= 3'd0;
                    if (big_valid) begin
                        // Moi lon cu van con: nap lai du 10 diem
                        big_pts <= 4'd10;
                        big_sub <= 5'd29;
                    end else
                        big_req <= 1'b1;
                    if (level != 4'd9) begin
                        level     <= level + 4'd1;
                        lvl_up    <= 1'b1;
                        lvl_flash <= 7'd120;
                        ev_level  <= 1'b1;
                    end
                end else
                    normal_cnt <= normal_cnt + 3'd1;
            end
            if (ate_big) begin
                big_valid <= 1'b0;
                ev_big    <= 1'b1;
            end
            cnt   <= 11'd0;
            state <= ST_LVL;
        end

        // -------------------------------------------------------------
        // Them tuong cua level moi (bo qua o gan dau ran, o co moi)
        ST_LVL: begin
            if (!lvl_up || level < 4'd3) begin
                cnt   <= 11'd0;
                state <= ST_FOOD;
            end else begin
                ram_addr <= cnt;
                state    <= ST_LVL_WAIT;
            end
        end

        ST_LVL_WAIT: begin
            state <= ST_LVL_CHK;
        end

        ST_LVL_CHK: begin
            if (lvl_cand && ram_dout[7:6] == T_EMPTY) begin
                ram_din <= {T_WALL, 6'd0};
                ram_we  <= 1'b1;
            end
            if (cnt[10:6] == GH - 1 && cnt[5:0] == GW - 1) begin
                lvl_up <= 1'b0;
                cnt    <= 11'd0;
                state  <= ST_FOOD;
            end else begin
                cnt   <= (cnt[5:0] == GW - 1) ? {cnt[10:6] + 5'd1, 6'd0} : cnt + 11'd1;
                state <= ST_LVL;
            end
        end

        // -------------------------------------------------------------
        // Sinh moi thuong o o trong ngau nhien
        ST_FOOD: begin
            if (food_valid || cnt[7:0] == 8'hFF) begin
                // Da co moi, hoac (rat hiem) khong tim duoc o trong: thu lai o buoc sau
                cnt   <= 11'd0;
                state <= ST_BIG;
            end else begin
                cnt <= cnt + 11'd1;
                if (lx_rand < GW && ly_rand < GH &&
                    !(big_valid && in_big(lx_rand, ly_rand, big_x, big_y))) begin
                    cx       <= lx_rand;
                    cy       <= ly_rand;
                    ram_addr <= {ly_rand, lx_rand};
                    state    <= ST_FOOD_WAIT;
                end
            end
        end

        ST_FOOD_WAIT: begin
            state <= ST_FOOD_CHK;
        end

        ST_FOOD_CHK: begin
            if (ram_dout[7:6] == T_EMPTY) begin
                food_x     <= cx;
                food_y     <= cy;
                food_valid <= 1'b1;
            end
            state <= ST_FOOD;
        end

        // -------------------------------------------------------------
        // Sinh moi lon 2x2 (4 o deu phai trong)
        ST_BIG: begin
            if (!big_req || big_valid || cnt[7:0] == 8'hFF) begin
                // Khong can moi lon, hoac het so lan thu (thu lai o buoc sau)
                cnt   <= 11'd0;
                state <= ST_DONE;
            end else begin
                cnt <= cnt + 11'd1;
                if (lx_rand < GW - 1 && ly_rand < GH - 1 &&
                    !(food_valid && in_big(food_x, food_y, lx_rand, ly_rand))) begin
                    cx    <= lx_rand;
                    cy    <= ly_rand;
                    bk    <= 2'd0;
                    state <= ST_BIG_RD;
                end
            end
        end

        ST_BIG_RD: begin
            ram_addr <= {cy + {4'd0, bk[1]}, cx + {5'd0, bk[0]}};
            state    <= ST_BIG_WAIT;
        end

        ST_BIG_WAIT: begin
            state <= ST_BIG_CHK;
        end

        ST_BIG_CHK: begin
            if (ram_dout[7:6] != T_EMPTY) begin
                state <= ST_BIG;          // trung: tim vi tri khac
            end else if (bk == 2'd3) begin
                big_x     <= cx;
                big_y     <= cy;
                big_valid <= 1'b1;
                big_pts   <= 4'd10;
                big_sub   <= 5'd29;
                big_req   <= 1'b0;
                state     <= ST_DONE;
            end else begin
                bk    <= bk + 2'd1;
                state <= ST_BIG_RD;
            end
        end

        ST_DONE: begin
            if (st_init) init_done <= 1'b1;
            state <= ST_IDLE;
        end

        default: state <= ST_IDLE;
        endcase
    end
end

// ---------------------------------------------------------------------
// Diem (BCD 4 chu so, toi da 9999). Diem cao nhat cua tung game do module
// top (snake.v) giu.
// Diem cua moi buoc duoc cong vao add_left, roi cong vao BCD tung diem mot.
// ---------------------------------------------------------------------
reg [5:0] add_left;

function [15:0] bcd_inc;
    input [15:0] v;
    reg [3:0] d0, d1, d2, d3;
    begin
        d0 = v[3:0]; d1 = v[7:4]; d2 = v[11:8]; d3 = v[15:12];
        if (d0 != 4'd9) d0 = d0 + 4'd1;
        else begin
            d0 = 4'd0;
            if (d1 != 4'd9) d1 = d1 + 4'd1;
            else begin
                d1 = 4'd0;
                if (d2 != 4'd9) d2 = d2 + 4'd1;
                else begin
                    d2 = 4'd0;
                    d3 = d3 + 4'd1;
                end
            end
        end
        bcd_inc = {d3, d2, d1, d0};
    end
endfunction

wire add_dec = (add_left != 6'd0);

always @(posedge clk or posedge rst) begin
    if (rst) begin
        score_bcd <= 16'h0000;
        add_left  <= 6'd0;
    end else if (state == ST_CLR) begin
        score_bcd <= 16'h0000;
        add_left  <= 6'd0;
    end else begin
        add_left <= add_left - {5'd0, add_dec} + (score_go ? {1'b0, score_add} : 6'd0);
        if (add_dec && score_bcd != 16'h9999)
            score_bcd <= bcd_inc(score_bcd);
    end
end

endmodule
