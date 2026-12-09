// =====================================================================
// game_duel: game 6 "SNAKE DUEL" - 2 nguoi choi tren cung 1 man.
//
// - P1 (xanh la) xuat phat o tren, di sang phai: KEY0..3 / phim mui ten.
//   P2 (xanh duong) xuat phat o duoi, di sang trai: W A S D.
// - 2 ran di cung luc, moi buoc theo toc do chon o menu.
// - Ran dam vao mep man hinh, than ran (ca cua minh lan cua doi thu) hay
//   dau doi thu thi thua hiep do; ca 2 cung dam thi hoa (khong ai duoc).
// - An moi: dai them 1 dot. Moi chi de dua chieu dai, khong tinh diem.
// - Thang 3 hiep truoc la thang tran. Giua 2 hiep nghi ~1.5 s (ran thua
//   nhap nhay) roi ~0.75 s cho san sang.
// - score = {0, so hiep P1 thang, 0, so hiep P2 thang} (BCD), level = hiep.
//
// Ban do 40 x 28 o (16 x 16 pixel, man choi y 32..479) luu trong 2 khoi
// RAM giong nhau (2048 x 4 bit, dia chi {y, x}): 1 cho logic doc / ghi,
// 1 cho renderer doc. Moi o: {loai (0 trong, 1 P1, 2 P2), huong ve phia
// dau ran}. Duoi ran di theo huong do nen do dai khong bi gioi han.
// Mau pixel tinh o tang 0, lay qua thanh ghi ra tang 1 cua renderer.
//
// Huong: 00 RIGHT, 01 LEFT, 10 UP, 11 DOWN
// =====================================================================
module game_duel (
    input  wire        clk,
    input  wire        rst,
    input  wire        frame_pulse,
    input  wire        st_init,
    input  wire        st_play,
    input  wire [3:0]  speed,
    input  wire        dir_valid,   // P1
    input  wire [1:0]  dir_req,
    input  wire        p2_valid,    // P2
    input  wire [1:0]  p2_req,
    input  wire [9:0]  px,          // toa do pixel tang 0
    input  wire [9:0]  py,

    output reg         init_done,
    output reg         over,
    output wire [15:0] score,
    output wire [3:0]  level,
    output reg  [23:0] rgb,         // mau pixel, co o tang 1
    output reg         ev_point,
    output reg         ev_bonus,
    output reg         ev_level,
    output reg         ev_die
);

localparam DIR_RIGHT = 2'b00, DIR_LEFT = 2'b01, DIR_UP = 2'b10, DIR_DOWN = 2'b11;
localparam T_EMPTY = 2'b00, T_P1 = 2'b01, T_P2 = 2'b10;
localparam [5:0] GW = 6'd40;
localparam [4:0] GH = 5'd28;
localparam [1:0] WIN = 2'd3;                 // so hiep thang de thang tran
localparam [9:0] Y0 = 10'd32;                // man choi bat dau o y = 32

// Vi tri xuat phat: P1 hang 6, x 4..7 (dau o 7); P2 hang 21, x 35..32 (dau o 32)
localparam [4:0] P1_Y = 5'd6,  P2_Y = 5'd21;
localparam [5:0] P1_T = 6'd4,  P2_T = 6'd35;

function [1:0] rev;
    input [1:0] d;
    rev = {d[1], ~d[0]};
endfunction

// So khung hinh cho moi buoc theo toc do (giong game Snake)
function [3:0] frames_per_step;
    input [3:0] sp;
    case (sp)
        4'd1:    frames_per_step = 4'd12;
        4'd2:    frames_per_step = 4'd10;
        4'd3:    frames_per_step = 4'd9;
        4'd4:    frames_per_step = 4'd8;
        4'd5:    frames_per_step = 4'd7;
        4'd6:    frames_per_step = 4'd6;
        4'd7:    frames_per_step = 4'd5;
        4'd8:    frames_per_step = 4'd4;
        default: frames_per_step = 4'd3;
    endcase
endfunction

// ---------------------------------------------------------------------
// Ban do: 2 ban sao (logic / renderer), ghi chung
// ---------------------------------------------------------------------
reg [3:0]  map_g [0:2047];
reg [3:0]  map_r [0:2047];
reg        we;
reg [10:0] wa;
reg [3:0]  wd;
reg [10:0] ra;
reg [3:0]  q;                   // map_g[ra], tre 1 chu ky
wire [10:0] rra;
reg [3:0]  rq;                  // map_r[rra]

always @(posedge clk) begin
    if (we) map_g[wa] <= wd;
    q <= map_g[ra];
end
always @(posedge clk) begin
    if (we) map_r[wa] <= wd;
    rq <= map_r[rra];
end

// ---------------------------------------------------------------------
// LFSR 16 bit chay lien tuc
// ---------------------------------------------------------------------
reg [15:0] lfsr;
always @(posedge clk or posedge rst) begin
    if (rst) lfsr <= 16'hBEEF;
    else     lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
end
wire [5:0] lx_rand = lfsr[5:0];
wire [4:0] ly_rand = lfsr[12:8];

// ---------------------------------------------------------------------
// Trang thai
// ---------------------------------------------------------------------
reg [5:0]  h1x, t1x, h2x, t2x, n1x, n2x, fx, cfx;
reg [4:0]  h1y, t1y, h2y, t2y, n1y, n2y, fy, cfy;
reg [1:0]  d1, d2;              // huong dau ran
reg [1:0]  m1, m2;              // huong cua buoc dang tinh
reg        o1, o2;              // dau moi ra ngoai man
reg        e1, e2;              // dau moi an moi
reg [1:0]  c1, c2;              // loai o dau moi sap vao
reg        k1, k2;              // ran da dam (hiep vua ket thuc)
reg        fv;                  // co moi
reg [1:0]  w1, w2;              // so hiep thang
reg [3:0]  round;
reg        rover;               // hiep da ket thuc, dang nghi
reg [6:0]  wait_t;              // so khung hinh con nghi
reg [3:0]  f_cnt;
reg [7:0]  fc;                  // dem khung hinh (nhap nhay)
reg [10:0] cnt;

// Hang doi 2 lenh re cho moi nguoi choi
reg [1:0]  qa0, qa1, qan;
reg [1:0]  qb0, qb1, qbn;
wire [1:0] qa_ref = (qan == 2'd0) ? d1 : (qan == 2'd1) ? qa0 : qa1;
wire [1:0] qb_ref = (qbn == 2'd0) ? d2 : (qbn == 2'd1) ? qb0 : qb1;

assign score = {6'd0, w1, 6'd0, w2};
assign level = round;

wire [3:0] n_frames = frames_per_step(speed);

localparam S_IDLE = 5'd0,  S_CLR  = 5'd1,  S_PUT  = 5'd2,
           S_FOOD = 5'd3,  S_FD_W = 5'd4,  S_FD_C = 5'd5,
           S_STEP = 5'd6,  S_NEXT = 5'd7,  S_RD1  = 5'd8,
           S_RD2  = 5'd9,  S_GET1 = 5'd10, S_GET2 = 5'd11,
           S_EVAL = 5'd12,
           S_T1   = 5'd13, S_T1_W = 5'd14, S_T1_C = 5'd15,
           S_T2   = 5'd16, S_T2_W = 5'd17, S_T2_C = 5'd18,
           S_H1   = 5'd19, S_H2   = 5'd20, S_H3   = 5'd21, S_H4 = 5'd22,
           S_DONE = 5'd23;
reg [4:0] st;

// Ket qua cua buoc (tinh o S_EVAL tu c1, c2)
wire occ1 = (c1 != T_EMPTY) && !(!e1 && n1x == t1x && n1y == t1y) &&
                               !(!e2 && n1x == t2x && n1y == t2y);
wire occ2 = (c2 != T_EMPTY) && !(!e1 && n2x == t1x && n2y == t1y) &&
                               !(!e2 && n2x == t2x && n2y == t2y);
wire same = !o1 && !o2 && (n1x == n2x) && (n1y == n2y);
wire hit1 = o1 || occ1 || same;
wire hit2 = o2 || occ2 || same;

always @(posedge clk or posedge rst) begin
    if (rst) begin
        st <= S_IDLE;
        we <= 1'b0; wa <= 11'd0; wd <= 4'd0; ra <= 11'd0;
        init_done <= 1'b0; over <= 1'b0;
        h1x <= P1_T + 6'd3; h1y <= P1_Y; t1x <= P1_T; t1y <= P1_Y;
        h2x <= P2_T - 6'd3; h2y <= P2_Y; t2x <= P2_T; t2y <= P2_Y;
        n1x <= 6'd0; n1y <= 5'd0; n2x <= 6'd0; n2y <= 5'd0;
        fx <= 6'd0; fy <= 5'd0; cfx <= 6'd0; cfy <= 5'd0;
        d1 <= DIR_RIGHT; d2 <= DIR_LEFT; m1 <= DIR_RIGHT; m2 <= DIR_LEFT;
        o1 <= 1'b0; o2 <= 1'b0; e1 <= 1'b0; e2 <= 1'b0;
        c1 <= T_EMPTY; c2 <= T_EMPTY; k1 <= 1'b0; k2 <= 1'b0;
        fv <= 1'b0; w1 <= 2'd0; w2 <= 2'd0; round <= 4'd1;
        rover <= 1'b0; wait_t <= 7'd0; f_cnt <= 4'd0; cnt <= 11'd0;
        qa0 <= 2'd0; qa1 <= 2'd0; qan <= 2'd0;
        qb0 <= 2'd0; qb1 <= 2'd0; qbn <= 2'd0;
        ev_point <= 1'b0; ev_bonus <= 1'b0; ev_level <= 1'b0; ev_die <= 1'b0;
    end else begin
        we       <= 1'b0;
        ev_point <= 1'b0;
        ev_bonus <= 1'b0;
        ev_level <= 1'b0;
        ev_die   <= 1'b0;

        if (!st_init)
            init_done <= 1'b0;

        // Nhan lenh re (bo qua lenh trung huong hoac quay dau 180)
        if (st_play && dir_valid && st != S_STEP && qan != 2'd2 &&
            dir_req != qa_ref && dir_req != rev(qa_ref)) begin
            if (qan == 2'd0) qa0 <= dir_req;
            else             qa1 <= dir_req;
            qan <= qan + 2'd1;
        end
        if (st_play && p2_valid && st != S_STEP && qbn != 2'd2 &&
            p2_req != qb_ref && p2_req != rev(qb_ref)) begin
            if (qbn == 2'd0) qb0 <= p2_req;
            else             qb1 <= p2_req;
            qbn <= qbn + 2'd1;
        end

        case (st)
        // -------------------------------------------------------------
        S_IDLE: begin
            if (st_init && !init_done) begin
                // Tran moi
                over   <= 1'b0;
                w1     <= 2'd0;
                w2     <= 2'd0;
                round  <= 4'd1;
                rover  <= 1'b0;
                k1     <= 1'b0;
                k2     <= 1'b0;
                wait_t <= 7'd0;
                cnt    <= 11'd0;
                st     <= S_CLR;
            end else if (frame_pulse && st_play && !over) begin
                if (wait_t != 7'd0)
                    wait_t <= wait_t - 7'd1;
                else if (rover) begin
                    // Hiep moi: ve lai man, cho ~0.75 s roi moi di
                    rover  <= 1'b0;
                    k1     <= 1'b0;
                    k2     <= 1'b0;
                    if (round != 4'd9) round <= round + 4'd1;
                    wait_t <= 7'd45;
                    cnt    <= 11'd0;
                    st     <= S_CLR;
                end else if (f_cnt >= n_frames - 4'd1)
                    st <= S_STEP;
                else
                    f_cnt <= f_cnt + 4'd1;
            end
        end

        // -------------------------------------------------------------
        // Ve man cho hiep moi
        S_CLR: begin
            we  <= 1'b1;
            wa  <= cnt;
            wd  <= 4'd0;
            cnt <= cnt + 11'd1;
            if (cnt == 11'd2047) begin
                cnt <= 11'd0;
                st  <= S_PUT;
            end
        end

        S_PUT: begin
            we <= 1'b1;
            if (cnt[2] == 1'b0) begin
                wa <= {P1_Y, P1_T + {4'd0, cnt[1:0]}};
                wd <= {T_P1, DIR_RIGHT};
            end else begin
                wa <= {P2_Y, P2_T - {4'd0, cnt[1:0]}};
                wd <= {T_P2, DIR_LEFT};
            end
            cnt <= cnt + 11'd1;
            if (cnt == 11'd7) begin
                h1x <= P1_T + 6'd3; h1y <= P1_Y; t1x <= P1_T; t1y <= P1_Y; d1 <= DIR_RIGHT;
                h2x <= P2_T - 6'd3; h2y <= P2_Y; t2x <= P2_T; t2y <= P2_Y; d2 <= DIR_LEFT;
                qan   <= 2'd0;
                qbn   <= 2'd0;
                f_cnt <= 4'd0;
                fv    <= 1'b0;
                cnt   <= 11'd0;
                st    <= S_FOOD;
            end
        end

        // -------------------------------------------------------------
        // Dat moi o o trong ngau nhien
        S_FOOD: begin
            if (fv || cnt[7:0] == 8'hFF) begin
                cnt <= 11'd0;
                st  <= S_DONE;
            end else begin
                cnt <= cnt + 11'd1;
                if (lx_rand < GW && ly_rand < GH) begin
                    cfx <= lx_rand;
                    cfy <= ly_rand;
                    ra  <= {ly_rand, lx_rand};
                    st  <= S_FD_W;
                end
            end
        end

        S_FD_W: st <= S_FD_C;

        S_FD_C: begin
            if (q[3:2] == T_EMPTY) begin
                fx <= cfx;
                fy <= cfy;
                fv <= 1'b1;
            end
            st <= S_FOOD;
        end

        S_DONE: begin
            if (st_init) init_done <= 1'b1;
            st <= S_IDLE;
        end

        // -------------------------------------------------------------
        // Mot buoc: ca 2 ran cung di
        S_STEP: begin
            if (qan != 2'd0) begin m1 <= qa0; qa0 <= qa1; qan <= qan - 2'd1; end
            else                   m1 <= d1;
            if (qbn != 2'd0) begin m2 <= qb0; qb0 <= qb1; qbn <= qbn - 2'd1; end
            else                   m2 <= d2;
            st <= S_NEXT;
        end

        S_NEXT: begin
            case (m1)
                DIR_RIGHT: begin n1x <= h1x + 6'd1; n1y <= h1y;        o1 <= (h1x == GW - 6'd1); end
                DIR_LEFT : begin n1x <= h1x - 6'd1; n1y <= h1y;        o1 <= (h1x == 6'd0);      end
                DIR_UP   : begin n1x <= h1x;        n1y <= h1y - 5'd1; o1 <= (h1y == 5'd0);      end
                default  : begin n1x <= h1x;        n1y <= h1y + 5'd1; o1 <= (h1y == GH - 5'd1); end
            endcase
            case (m2)
                DIR_RIGHT: begin n2x <= h2x + 6'd1; n2y <= h2y;        o2 <= (h2x == GW - 6'd1); end
                DIR_LEFT : begin n2x <= h2x - 6'd1; n2y <= h2y;        o2 <= (h2x == 6'd0);      end
                DIR_UP   : begin n2x <= h2x;        n2y <= h2y - 5'd1; o2 <= (h2y == 5'd0);      end
                default  : begin n2x <= h2x;        n2y <= h2y + 5'd1; o2 <= (h2y == GH - 5'd1); end
            endcase
            st <= S_RD1;
        end

        // Doc 2 o dau moi: ra -> (1 chu ky) -> q
        S_RD1: begin
            ra <= {n1y, n1x};
            e1 <= fv && !o1 && (n1x == fx) && (n1y == fy);
            e2 <= fv && !o2 && (n2x == fx) && (n2y == fy);
            st <= S_RD2;
        end

        S_RD2: begin
            ra <= {n2y, n2x};
            st <= S_GET1;
        end

        S_GET1: begin
            c1 <= q[3:2];               // map_g[n1]
            st <= S_GET2;
        end

        S_GET2: begin
            c2 <= q[3:2];               // map_g[n2]
            st <= S_EVAL;
        end

        S_EVAL: begin
            if (hit1 || hit2) begin
                // Hiep ket thuc
                k1     <= hit1;
                k2     <= hit2;
                rover  <= 1'b1;
                wait_t <= 7'd90;
                f_cnt  <= 4'd0;
                if (hit1 && !hit2) begin
                    w2 <= w2 + 2'd1;
                    if (w2 == WIN - 2'd1) begin over <= 1'b1; ev_die <= 1'b1; end
                    else                         ev_bonus <= 1'b1;
                end else if (hit2 && !hit1) begin
                    w1 <= w1 + 2'd1;
                    if (w1 == WIN - 2'd1) begin over <= 1'b1; ev_die <= 1'b1; end
                    else                         ev_bonus <= 1'b1;
                end else
                    ev_die <= 1'b1;         // hoa
                st <= S_IDLE;
            end else
                st <= S_T1;
        end

        // Duoi P1 rut lai (tru khi vua an moi)
        S_T1: begin
            if (e1)
                st <= S_T2;
            else begin
                ra <= {t1y, t1x};
                st <= S_T1_W;
            end
        end

        S_T1_W: st <= S_T1_C;

        S_T1_C: begin
            we <= 1'b1;
            wa <= {t1y, t1x};
            wd <= 4'd0;
            case (q[1:0])
                DIR_RIGHT: t1x <= t1x + 6'd1;
                DIR_LEFT : t1x <= t1x - 6'd1;
                DIR_UP   : t1y <= t1y - 5'd1;
                default  : t1y <= t1y + 5'd1;
            endcase
            st <= S_T2;
        end

        S_T2: begin
            if (e2)
                st <= S_H1;
            else begin
                ra <= {t2y, t2x};
                st <= S_T2_W;
            end
        end

        S_T2_W: st <= S_T2_C;

        S_T2_C: begin
            we <= 1'b1;
            wa <= {t2y, t2x};
            wd <= 4'd0;
            case (q[1:0])
                DIR_RIGHT: t2x <= t2x + 6'd1;
                DIR_LEFT : t2x <= t2x - 6'd1;
                DIR_UP   : t2y <= t2y - 5'd1;
                default  : t2y <= t2y + 5'd1;
            endcase
            st <= S_H1;
        end

        // Dau cu thanh than (ghi huong moi), ghi dau moi
        S_H1: begin
            we <= 1'b1; wa <= {h1y, h1x}; wd <= {T_P1, m1};
            st <= S_H2;
        end
        S_H2: begin
            we <= 1'b1; wa <= {n1y, n1x}; wd <= {T_P1, m1};
            h1x <= n1x; h1y <= n1y; d1 <= m1;
            st <= S_H3;
        end
        S_H3: begin
            we <= 1'b1; wa <= {h2y, h2x}; wd <= {T_P2, m2};
            st <= S_H4;
        end
        S_H4: begin
            we <= 1'b1; wa <= {n2y, n2x}; wd <= {T_P2, m2};
            h2x <= n2x; h2y <= n2y; d2 <= m2;
            if (e1 || e2) begin
                fv       <= 1'b0;
                ev_point <= 1'b1;
            end
            f_cnt <= 4'd0;
            cnt   <= 11'd0;
            st    <= S_FOOD;
        end

        default: st <= S_IDLE;
        endcase
    end
end

// Dem khung hinh cho hieu ung nhap nhay
always @(posedge clk or posedge rst) begin
    if (rst)              fc <= 8'd0;
    else if (frame_pulse) fc <= fc + 8'd1;
end

// ---------------------------------------------------------------------
// Ve (tang 0 -> thanh ghi -> tang 1)
// ---------------------------------------------------------------------
// Doc ban do cho pixel ke tiep: du lieu ra dung luc pixel do o tang 0
wire [9:0] nx = px + 10'd1;
wire [9:0] ly = py - Y0;
assign rra = {ly[8:4], nx[9:4]};

wire       in_f = (py >= Y0);
wire [5:0] cx   = px[9:4];
wire [4:0] cy   = ly[8:4];
wire [3:0] ox   = px[3:0];
wire [3:0] oy   = ly[3:0];
wire [1:0] tp   = rq[3:2];

// Dot ran: o vuong 14 x 14 bo goc
wire       sn_in   = (ox != 4'd0) && (ox != 4'd15) && (oy != 4'd0) && (oy != 4'd15) &&
                     !((ox == 4'd1 || ox == 4'd14) && (oy == 4'd1 || oy == 4'd14));
wire       sn_edge = (ox == 4'd1) || (ox == 4'd14) || (oy == 4'd1) || (oy == 4'd14);

// Dau ran va mat (2 mat o phia truoc theo huong di)
wire       is_h1 = (tp == T_P1) && (cx == h1x) && (cy == h1y);
wire       is_h2 = (tp == T_P2) && (cx == h2x) && (cy == h2y);
wire [1:0] hd    = is_h1 ? d1 : d2;
wire [3:0] e_f   = hd[1] ? oy : ox;              // truc theo huong di
wire [3:0] e_s   = hd[1] ? ox : oy;              // truc ngang
wire       eye   = (e_f[3:1] == ((hd[1] == hd[0]) ? 3'd5 : 3'd2)) &&
                   (e_s[3:1] == 3'd2 || e_s[3:1] == 3'd5);

// Ran thua nhap nhay trong luc nghi giua 2 hiep
wire       blink1 = rover && k1 && fc[3];
wire       blink2 = rover && k2 && fc[3];

// Moi: hinh tron ban kinh 6
wire [3:0] cdx = ox[3] ? ox - 4'd8 : 4'd7 - ox;
wire [3:0] cdy = oy[3] ? oy - 4'd8 : 4'd7 - oy;
wire [7:0] cd2 = cdx * cdx + cdy * cdy;
wire       food_on = fv && (cx == fx) && (cy == fy) && (cd2 < 8'd36);
wire       food_hl = (ox[3:1] == 3'd2) && (oy[3:1] == 3'd2);

// Vien man choi
wire       border = (cx == 6'd0 && ox == 4'd0) || (cx == GW - 6'd1 && ox == 4'd15) ||
                    (cy == 5'd0 && oy == 4'd0) || (cy == GH - 5'd1 && oy == 4'd15);

always @(posedge clk or posedge rst) begin
    if (rst)
        rgb <= 24'h000000;
    else if (!in_f)
        rgb <= 24'h000000;
    else if (food_on)
        rgb <= food_hl ? 24'hFFC0B8 : 24'hE83838;
    else if (tp == T_P1 && sn_in)
        rgb <= blink1                ? 24'h505860 :
               (is_h1 && eye)        ? 24'h000000 :
               sn_edge               ? 24'h2A8A2A :
               is_h1                 ? 24'h88F888 : 24'h48C848;
    else if (tp == T_P2 && sn_in)
        rgb <= blink2                ? 24'h505860 :
               (is_h2 && eye)        ? 24'h000000 :
               sn_edge               ? 24'h2860B0 :
               is_h2                 ? 24'h98D0FF : 24'h4898F0;
    else if (border)
        rgb <= 24'h50607C;
    else
        rgb <= (cx[0] ^ cy[0]) ? 24'h141C2C : 24'h101726;
end

endmodule
