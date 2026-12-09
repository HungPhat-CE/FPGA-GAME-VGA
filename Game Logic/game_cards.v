// =====================================================================
// game_cards: game 4 "MEMORY CARDS" - lat the tim cap.
//
// 16 la bai up (4 x 4), moi hinh co 2 la. Phim mui ten di chuyen khung chon,
// SW0 (gat bat ky chieu) / Enter / Space lat la duoc chon.
// - Lat 2 la cung hinh: giu ngua, +2 diem, cong them 1 cho moi cap dung lien
//   tiep (toi da +7).
// - Khac hinh: de ngua mot luc roi up lai.
// - Tim het 8 cap: +10, len level, chia bai moi.
// - Thanh thoi gian o tren: het gio la thua. Moi level bot 5 giay; toc do
//   menu cao thi it thoi gian hon va bai sai up lai nhanh hon.
// Bai duoc tron bang 64 lan doi cho ngau nhien (LFSR) khi bat dau moi level.
// Mau pixel tinh qua 3 tang thanh ghi tu toa do som 2 chu ky (ra o tang 1
// cua renderer).
// =====================================================================
module game_cards (
    input  wire        clk,
    input  wire        rst,
    input  wire        frame_pulse,
    input  wire        st_init,
    input  wire        st_play,
    input  wire [3:0]  speed,
    input  wire        dir_valid,
    input  wire [1:0]  dir_req,
    input  wire [3:0]  hold,        // khong dung
    input  wire        act,         // nut lat bai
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

// Bo cuc: 4 x 4 la 96 x 96, cach nhau 12
localparam [9:0] X0 = 10'd110, Y0 = 10'd52, PITCH = 10'd108, CW = 10'd96;

// ---------------------------------------------------------------------
// 8 hinh 16 x 16, 1 bit / pixel
// ---------------------------------------------------------------------
function sym_px;
    input [2:0] s;
    input [3:0] r;
    input [3:0] c;
    reg [15:0] b;
    begin
        case ({s, r})
            {3'd0, 4'd0}: b = 16'b0000000000000000; // ................
            {3'd0, 4'd1}: b = 16'b0000011111100000; // .....######.....
            {3'd0, 4'd2}: b = 16'b0001111111111000; // ...##########...
            {3'd0, 4'd3}: b = 16'b0011111111111100; // ..############..
            {3'd0, 4'd4}: b = 16'b0011111111111100; // ..############..
            {3'd0, 4'd5}: b = 16'b0111111111111110; // .##############.
            {3'd0, 4'd6}: b = 16'b0111111111111110; // .##############.
            {3'd0, 4'd7}: b = 16'b0111111111111110; // .##############.
            {3'd0, 4'd8}: b = 16'b0111111111111110; // .##############.
            {3'd0, 4'd9}: b = 16'b0111111111111110; // .##############.
            {3'd0, 4'd10}: b = 16'b0111111111111110; // .##############.
            {3'd0, 4'd11}: b = 16'b0011111111111100; // ..############..
            {3'd0, 4'd12}: b = 16'b0011111111111100; // ..############..
            {3'd0, 4'd13}: b = 16'b0001111111111000; // ...##########...
            {3'd0, 4'd14}: b = 16'b0000011111100000; // .....######.....
            {3'd0, 4'd15}: b = 16'b0000000000000000; // ................
            {3'd1, 4'd0}: b = 16'b0000000000000000; // ................
            {3'd1, 4'd1}: b = 16'b0000000000000000; // ................
            {3'd1, 4'd2}: b = 16'b0011111111111100; // ..############..
            {3'd1, 4'd3}: b = 16'b0011111111111100; // ..############..
            {3'd1, 4'd4}: b = 16'b0011111111111100; // ..############..
            {3'd1, 4'd5}: b = 16'b0011111111111100; // ..############..
            {3'd1, 4'd6}: b = 16'b0011111111111100; // ..############..
            {3'd1, 4'd7}: b = 16'b0011111111111100; // ..############..
            {3'd1, 4'd8}: b = 16'b0011111111111100; // ..############..
            {3'd1, 4'd9}: b = 16'b0011111111111100; // ..############..
            {3'd1, 4'd10}: b = 16'b0011111111111100; // ..############..
            {3'd1, 4'd11}: b = 16'b0011111111111100; // ..############..
            {3'd1, 4'd12}: b = 16'b0011111111111100; // ..############..
            {3'd1, 4'd13}: b = 16'b0011111111111100; // ..############..
            {3'd1, 4'd14}: b = 16'b0000000000000000; // ................
            {3'd1, 4'd15}: b = 16'b0000000000000000; // ................
            {3'd2, 4'd0}: b = 16'b0000000000000000; // ................
            {3'd2, 4'd1}: b = 16'b0000000000000000; // ................
            {3'd2, 4'd2}: b = 16'b0000000110000000; // .......##.......
            {3'd2, 4'd3}: b = 16'b0000000110000000; // .......##.......
            {3'd2, 4'd4}: b = 16'b0000001111000000; // ......####......
            {3'd2, 4'd5}: b = 16'b0000001111000000; // ......####......
            {3'd2, 4'd6}: b = 16'b0000011111100000; // .....######.....
            {3'd2, 4'd7}: b = 16'b0000111111110000; // ....########....
            {3'd2, 4'd8}: b = 16'b0000111111110000; // ....########....
            {3'd2, 4'd9}: b = 16'b0001111111111000; // ...##########...
            {3'd2, 4'd10}: b = 16'b0001111111111000; // ...##########...
            {3'd2, 4'd11}: b = 16'b0011111111111100; // ..############..
            {3'd2, 4'd12}: b = 16'b0011111111111100; // ..############..
            {3'd2, 4'd13}: b = 16'b0111111111111110; // .##############.
            {3'd2, 4'd14}: b = 16'b0000000000000000; // ................
            {3'd2, 4'd15}: b = 16'b0000000000000000; // ................
            {3'd3, 4'd0}: b = 16'b0000000000000000; // ................
            {3'd3, 4'd1}: b = 16'b0000000110000000; // .......##.......
            {3'd3, 4'd2}: b = 16'b0000001111000000; // ......####......
            {3'd3, 4'd3}: b = 16'b0000011111100000; // .....######.....
            {3'd3, 4'd4}: b = 16'b0000111111110000; // ....########....
            {3'd3, 4'd5}: b = 16'b0001111111111000; // ...##########...
            {3'd3, 4'd6}: b = 16'b0011111111111100; // ..############..
            {3'd3, 4'd7}: b = 16'b0111111111111110; // .##############.
            {3'd3, 4'd8}: b = 16'b0111111111111110; // .##############.
            {3'd3, 4'd9}: b = 16'b0011111111111100; // ..############..
            {3'd3, 4'd10}: b = 16'b0001111111111000; // ...##########...
            {3'd3, 4'd11}: b = 16'b0000111111110000; // ....########....
            {3'd3, 4'd12}: b = 16'b0000011111100000; // .....######.....
            {3'd3, 4'd13}: b = 16'b0000001111000000; // ......####......
            {3'd3, 4'd14}: b = 16'b0000000110000000; // .......##.......
            {3'd3, 4'd15}: b = 16'b0000000000000000; // ................
            {3'd4, 4'd0}: b = 16'b0000000000000000; // ................
            {3'd4, 4'd1}: b = 16'b0000000110000000; // .......##.......
            {3'd4, 4'd2}: b = 16'b0000000110000000; // .......##.......
            {3'd4, 4'd3}: b = 16'b0000001111000000; // ......####......
            {3'd4, 4'd4}: b = 16'b0000001111000000; // ......####......
            {3'd4, 4'd5}: b = 16'b1111111111111111; // ################
            {3'd4, 4'd6}: b = 16'b0111111111111110; // .##############.
            {3'd4, 4'd7}: b = 16'b0011111111111100; // ..############..
            {3'd4, 4'd8}: b = 16'b0001111111111000; // ...##########...
            {3'd4, 4'd9}: b = 16'b0000111111110000; // ....########....
            {3'd4, 4'd10}: b = 16'b0000111111110000; // ....########....
            {3'd4, 4'd11}: b = 16'b0001111001111000; // ...####..####...
            {3'd4, 4'd12}: b = 16'b0001110000111000; // ...###....###...
            {3'd4, 4'd13}: b = 16'b0011000000001100; // ..##........##..
            {3'd4, 4'd14}: b = 16'b0000000000000000; // ................
            {3'd4, 4'd15}: b = 16'b0000000000000000; // ................
            {3'd5, 4'd0}: b = 16'b0000000000000000; // ................
            {3'd5, 4'd1}: b = 16'b0000000000000000; // ................
            {3'd5, 4'd2}: b = 16'b0011110000111100; // ..####....####..
            {3'd5, 4'd3}: b = 16'b0111111001111110; // .######..######.
            {3'd5, 4'd4}: b = 16'b1111111111111111; // ################
            {3'd5, 4'd5}: b = 16'b1111111111111111; // ################
            {3'd5, 4'd6}: b = 16'b1111111111111111; // ################
            {3'd5, 4'd7}: b = 16'b0111111111111110; // .##############.
            {3'd5, 4'd8}: b = 16'b0011111111111100; // ..############..
            {3'd5, 4'd9}: b = 16'b0001111111111000; // ...##########...
            {3'd5, 4'd10}: b = 16'b0000111111110000; // ....########....
            {3'd5, 4'd11}: b = 16'b0000011111100000; // .....######.....
            {3'd5, 4'd12}: b = 16'b0000001111000000; // ......####......
            {3'd5, 4'd13}: b = 16'b0000000110000000; // .......##.......
            {3'd5, 4'd14}: b = 16'b0000000000000000; // ................
            {3'd5, 4'd15}: b = 16'b0000000000000000; // ................
            {3'd6, 4'd0}: b = 16'b0000000000000000; // ................
            {3'd6, 4'd1}: b = 16'b0000001111000000; // ......####......
            {3'd6, 4'd2}: b = 16'b0000001111000000; // ......####......
            {3'd6, 4'd3}: b = 16'b0000001111000000; // ......####......
            {3'd6, 4'd4}: b = 16'b0000001111000000; // ......####......
            {3'd6, 4'd5}: b = 16'b0000001111000000; // ......####......
            {3'd6, 4'd6}: b = 16'b0111111111111110; // .##############.
            {3'd6, 4'd7}: b = 16'b0111111111111110; // .##############.
            {3'd6, 4'd8}: b = 16'b0111111111111110; // .##############.
            {3'd6, 4'd9}: b = 16'b0111111111111110; // .##############.
            {3'd6, 4'd10}: b = 16'b0000001111000000; // ......####......
            {3'd6, 4'd11}: b = 16'b0000001111000000; // ......####......
            {3'd6, 4'd12}: b = 16'b0000001111000000; // ......####......
            {3'd6, 4'd13}: b = 16'b0000001111000000; // ......####......
            {3'd6, 4'd14}: b = 16'b0000001111000000; // ......####......
            {3'd6, 4'd15}: b = 16'b0000000000000000; // ................
            {3'd7, 4'd0}: b = 16'b0000000000000000; // ................
            {3'd7, 4'd1}: b = 16'b0000111111110000; // ....########....
            {3'd7, 4'd2}: b = 16'b0001111111111000; // ...##########...
            {3'd7, 4'd3}: b = 16'b0011111111111100; // ..############..
            {3'd7, 4'd4}: b = 16'b0111110000111110; // .#####....#####.
            {3'd7, 4'd5}: b = 16'b0111100000011110; // .####......####.
            {3'd7, 4'd6}: b = 16'b0111000000001110; // .###........###.
            {3'd7, 4'd7}: b = 16'b0111000000001110; // .###........###.
            {3'd7, 4'd8}: b = 16'b0111000000001110; // .###........###.
            {3'd7, 4'd9}: b = 16'b0111000000001110; // .###........###.
            {3'd7, 4'd10}: b = 16'b0111100000011110; // .####......####.
            {3'd7, 4'd11}: b = 16'b0111110000111110; // .#####....#####.
            {3'd7, 4'd12}: b = 16'b0011111111111100; // ..############..
            {3'd7, 4'd13}: b = 16'b0001111111111000; // ...##########...
            {3'd7, 4'd14}: b = 16'b0000111111110000; // ....########....
            {3'd7, 4'd15}: b = 16'b0000000000000000; // ................
            default: b = 16'd0;
        endcase
        sym_px = b[4'd15 - c];
    end
endfunction

// ---------------------------------------------------------------------
// Trang thai
// ---------------------------------------------------------------------
reg [2:0]  sym [0:15];          // hinh cua tung la
reg [15:0] faceup;              // dang ngua (ke ca da ghep)
reg [15:0] matched;             // da ghep cap
reg [3:0]  cur;                 // la dang chon
reg [3:0]  ca, cb;              // 2 la vua lat
reg [2:0]  streak;              // so cap dung lien tiep
reg [6:0]  secs;                // thoi gian con lai (giay)
reg [5:0]  sub;                 // dem khung hinh trong 1 giay
reg [5:0]  wait_t;              // dem cho (de ngua bai sai / qua man)
reg [3:0]  anim_t;              // hieu ung lat: 8..1, 0 = khong
reg [3:0]  anim_a, anim_b;      // la dang lat
reg        anim_two;            // lat ca 2 la
reg [15:0] lfsr;
reg [6:0]  shuf;                // buoc tron bai
reg        act_req;

localparam G_SHUF = 3'd0, G_PICK0 = 3'd1, G_PICK1 = 3'd2, G_SHOW = 3'd3,
           G_MISS = 3'd4, G_CLEAR = 3'd5;
reg [2:0] gs;

// Thoi gian moi level: 90 - 5 * level - 3 * toc do (giay)
wire [6:0] t_level = 7'd90 - {1'b0, level, 2'b00} - {3'd0, level} -
                     {2'd0, speed, 1'b0} - {3'd0, speed};
// Thoi gian de ngua bai sai: 64 - 4 * toc do (khung hinh)
wire [5:0] t_peek  = 6'd63 - {speed, 2'b00};

wire       cur_free = !faceup[cur];
// Ghep cap / het bai: ca, cb, matched khong doi trong luc lat (it nhat 1
// khung hinh truoc G_SHOW), nen tinh truoc qua thanh ghi
reg        pair_ok, all_done;
always @(posedge clk) begin
    pair_ok  <= (sym[ca] == sym[cb]);
    all_done <= ((matched | (16'd1 << ca) | (16'd1 << cb)) == 16'hFFFF);
end

reg        add_go;
reg  [3:0] add_n;
integer    k;

always @(posedge clk or posedge rst) begin
    if (rst) begin
        init_done <= 1'b0;
        over      <= 1'b0;
        level     <= 4'd1;
        faceup    <= 16'd0;
        matched   <= 16'd0;
        cur       <= 4'd0;
        ca        <= 4'd0;
        cb        <= 4'd0;
        streak    <= 3'd0;
        secs      <= 7'd0;
        sub       <= 6'd0;
        wait_t    <= 6'd0;
        anim_t    <= 4'd0;
        anim_two  <= 1'b0;
        anim_a    <= 4'd0;
        anim_b    <= 4'd0;
        lfsr      <= 16'hC0DE;
        shuf      <= 7'd0;
        act_req   <= 1'b0;
        gs        <= G_SHUF;
        add_go    <= 1'b0;
        add_n     <= 4'd0;
        {ev_point, ev_bonus, ev_level, ev_die} <= 4'b0000;
        for (k = 0; k < 16; k = k + 1)
            sym[k] <= k[3:1];
    end else begin
        add_go <= 1'b0;
        {ev_point, ev_bonus, ev_level, ev_die} <= 4'b0000;
        lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
        if (!st_init) init_done <= 1'b0;

        if (st_init && !init_done) begin
            // Chia bai: dat lai roi tron 64 lan, xong moi bao san sang
            if (shuf == 7'd0) begin
                over    <= 1'b0;
                level   <= 4'd1;
                faceup  <= 16'd0;
                matched <= 16'd0;
                cur     <= 4'd0;
                streak  <= 3'd0;
                anim_t  <= 4'd0;
                act_req <= 1'b0;
                sub     <= 6'd0;
                for (k = 0; k < 16; k = k + 1)
                    sym[k] <= k[3:1];
                shuf    <= 7'd1;
            end else if (shuf[6]) begin
                secs      <= t_level;
                shuf      <= 7'd0;
                gs        <= G_PICK0;
                init_done <= 1'b1;
            end else begin
                sym[shuf[3:0]] <= sym[lfsr[3:0]];
                sym[lfsr[3:0]] <= sym[shuf[3:0]];
                shuf <= shuf + 7'd1;
            end
        end else if (st_play && !over) begin
            if (act) act_req <= 1'b1;

            // Di chuyen khung chon (khong vong)
            if (dir_valid) case (dir_req)
                DIR_RIGHT: if (cur[1:0] != 2'd3) cur <= cur + 4'd1;
                DIR_LEFT:  if (cur[1:0] != 2'd0) cur <= cur - 4'd1;
                DIR_UP:    if (cur[3:2] != 2'd0) cur <= cur - 4'd4;
                default:   if (cur[3:2] != 2'd3) cur <= cur + 4'd4;
            endcase

            case (gs)
            G_SHUF: begin
                // Chia bai moi khi qua man
                if (shuf == 7'd0) begin
                    faceup  <= 16'd0;
                    matched <= 16'd0;
                    for (k = 0; k < 16; k = k + 1)
                        sym[k] <= k[3:1];
                    shuf    <= 7'd1;
                end else if (shuf[6]) begin
                    secs <= t_level;
                    sub  <= 6'd0;
                    shuf <= 7'd0;
                    gs   <= G_PICK0;
                end else begin
                    sym[shuf[3:0]] <= sym[lfsr[3:0]];
                    sym[lfsr[3:0]] <= sym[shuf[3:0]];
                    shuf <= shuf + 7'd1;
                end
            end

            G_PICK0: if (act_req) begin
                act_req <= 1'b0;
                if (cur_free) begin
                    faceup[cur] <= 1'b1;
                    ca          <= cur;
                    anim_a      <= cur;
                    anim_t      <= 4'd8;
                    anim_two    <= 1'b0;
                    gs          <= G_PICK1;
                end
            end

            G_PICK1: if (act_req) begin
                act_req <= 1'b0;
                if (cur_free) begin
                    faceup[cur] <= 1'b1;
                    cb          <= cur;
                    anim_a      <= cur;
                    anim_t      <= 4'd8;
                    anim_two    <= 1'b0;
                    gs          <= G_SHOW;
                end
            end

            G_SHOW: if (anim_t == 4'd0) begin
                act_req <= 1'b0;
                if (pair_ok) begin
                    matched[ca] <= 1'b1;
                    matched[cb] <= 1'b1;
                    add_go      <= 1'b1;
                    add_n       <= 4'd2 + {1'b0, streak};
                    ev_point    <= (streak == 3'd0);
                    ev_bonus    <= (streak != 3'd0);
                    if (streak != 3'd5) streak <= streak + 3'd1;
                    if (all_done) begin
                        wait_t <= 6'd50;
                        gs     <= G_CLEAR;
                    end else
                        gs     <= G_PICK0;
                end else begin
                    streak <= 3'd0;
                    wait_t <= t_peek;
                    gs     <= G_MISS;
                end
            end

            G_MISS: if (wait_t == 6'd0) begin
                faceup[ca] <= 1'b0;
                faceup[cb] <= 1'b0;
                anim_a     <= ca;
                anim_b     <= cb;
                anim_t     <= 4'd8;
                anim_two   <= 1'b1;
                act_req    <= 1'b0;
                gs         <= G_PICK0;
            end

            G_CLEAR: if (wait_t == 6'd0) begin
                add_go   <= 1'b1;
                add_n    <= 4'd10;
                if (level != 4'd9) level <= level + 4'd1;
                ev_level <= 1'b1;
                act_req  <= 1'b0;
                gs       <= G_SHUF;
            end

            default: gs <= G_PICK0;
            endcase

            // Dong ho va hieu ung, moi khung hinh 1 lan
            if (frame_pulse) begin
                if (anim_t != 4'd0) anim_t <= anim_t - 4'd1;
                if (wait_t != 6'd0) wait_t <= wait_t - 6'd1;
                if (gs != G_CLEAR && gs != G_SHUF) begin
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
// px, py la toa do som 3 chu ky (xem vga_sync): mau tinh qua 4 tang thanh
// ghi A0 -> A -> B -> rgb, ra dung luc renderer o tang 1.
//
// Tang A: hinh hoc chi phu thuoc toa do (o dang ve, vi tri trong o, khung chon)
// Tang A0 (tu toa do som px, py): cot / hang theo so sanh, phan bu cot*108
// tra bang, khung chon, thanh thoi gian. Tang A chi con 1 phep tru.
function [9:0] mul108; input [1:0] k;
    case (k)
        2'd0: mul108 = 10'd0;   2'd1: mul108 = 10'd108;
        2'd2: mul108 = 10'd216; default: mul108 = 10'd324;
    endcase
endfunction
wire [9:0] gx = px - X0;
wire [9:0] gy = py - Y0;
wire [1:0] col = (gx < PITCH) ? 2'd0 : (gx < 2 * PITCH) ? 2'd1 : (gx < 3 * PITCH) ? 2'd2 : 2'd3;
wire [1:0] row = (gy < PITCH) ? 2'd0 : (gy < 2 * PITCH) ? 2'd1 : (gy < 3 * PITCH) ? 2'd2 : 2'd3;
// Khung chon: vien 4 pixel ngoai la dang chon (trong khe 12 pixel)
wire [9:0] sx  = px + 10'd6 - X0;
wire [9:0] sy  = py + 10'd6 - Y0;
wire [1:0] scol = (sx < PITCH) ? 2'd0 : (sx < 2 * PITCH) ? 2'd1 : (sx < 3 * PITCH) ? 2'd2 : 2'd3;
wire [1:0] srow = (sy < PITCH) ? 2'd0 : (sy < 2 * PITCH) ? 2'd1 : (sy < 3 * PITCH) ? 2'd2 : 2'd3;
// Thanh thoi gian
wire [9:0] tx   = px - X0;

reg  [9:0] z_gx, z_gy, z_sx, z_sy, z_ox, z_oy, z_osx, z_osy;
reg  [1:0] z_col, z_row, z_scol, z_srow;
reg        z_in, z_sin, z_t, z_chk;
always @(posedge clk) begin
    z_gx   <= gx;
    z_gy   <= gy;
    z_col  <= col;
    z_row  <= row;
    z_ox   <= mul108(col);
    z_oy   <= mul108(row);
    z_in   <= (px >= X0) && (py >= Y0) && (gx < 4 * PITCH) && (gy < 4 * PITCH);
    z_sx   <= sx;
    z_sy   <= sy;
    z_scol <= scol;
    z_srow <= srow;
    z_osx  <= mul108(scol);
    z_osy  <= mul108(srow);
    z_sin  <= (px + 10'd6 >= X0) && (py + 10'd6 >= Y0) && (sx < 4 * PITCH) && (sy < 4 * PITCH);
    z_t    <= (py >= 10'd38) && (py < 10'd44) && (px >= X0) && (tx < {1'b0, secs, 2'b00});
    z_chk  <= px[3] ^ py[3];
end

// Tang A: vi tri trong o / trong khung chon
wire [9:0] dx  = z_gx - z_ox;
wire [9:0] dy  = z_gy - z_oy;
wire [9:0] sdx = z_sx - z_osx;
wire [9:0] sdy = z_sy - z_osy;
wire       sel_geo = z_sin && (sdx < 10'd108) && (sdy < 10'd108) &&
                     !((sdx >= 10'd4) && (sdx < 10'd104) && (sdy >= 10'd4) && (sdy < 10'd104));

reg  [3:0] a_ci, a_sci;
reg  [6:0] a_dx, a_dy;              // vi tri trong o (0..107)
reg        a_card, a_sel, a_t, a_red, a_chk;
always @(posedge clk) begin
    a_ci   <= {z_row, z_col};
    a_dx   <= dx[6:0];
    a_dy   <= dy[6:0];
    a_card <= z_in && (dx < CW) && (dy < CW);
    a_sci  <= {z_srow, z_scol};
    a_sel  <= sel_geo;
    a_t    <= z_t;
    a_red  <= (secs < 7'd10);
    a_chk  <= z_chk;
end

// Tang B: trang thai cua la (lat, ngua / up, hinh), toa do trong hinh
wire [9:0] bdx = {3'd0, a_dx};
wire [9:0] bdy = {3'd0, a_dy};
// Hieu ung lat: la hep lai (mat cu) roi rong ra (mat moi)
wire       in_anim = (anim_t != 4'd0) && (a_ci == anim_a || (anim_two && a_ci == anim_b));
wire [3:0] as   = 4'd8 - anim_t;                         // 0..7
wire [5:0] hw   = (as < 4'd4) ? 6'd48 - {as[1:0], 3'b000} - {1'b0, as[1:0], 2'b00}
                              : 6'd12 + {as[1:0], 3'b000} + {1'b0, as[1:0], 2'b00};
wire       a_in = !in_anim || ((bdx + {4'd0, hw} >= 10'd48) && (bdx < 10'd48 + {4'd0, hw}));
wire       show_face = in_anim ? (faceup[a_ci] ^ (as < 4'd4)) : faceup[a_ci];

// Hinh tren mat la: 16 x 16 phong 3 lan o giua la (24..71)
wire [9:0] ux  = bdx - 10'd24;
wire [9:0] uy  = bdy - 10'd24;
wire       u_in = (bdx >= 10'd24) && (ux < 10'd48) && (bdy >= 10'd24) && (uy < 10'd48);
// chia 3 (dung cho 0..47): bang div3 ben duoi

// (bdx - 24) / 3 lay 4 bit (giong uy43[10:7]) tra bang theo vi tri 7 bit
function [3:0] div3;
    input [6:0] d;
    case (d)
        7'd0: div3 = 4'd13;
        7'd1: div3 = 4'd13;
        7'd2: div3 = 4'd14;
        7'd3: div3 = 4'd14;
        7'd4: div3 = 4'd14;
        7'd5: div3 = 4'd15;
        7'd6: div3 = 4'd15;
        7'd7: div3 = 4'd15;
        7'd8: div3 = 4'd0;
        7'd9: div3 = 4'd0;
        7'd10: div3 = 4'd0;
        7'd11: div3 = 4'd1;
        7'd12: div3 = 4'd1;
        7'd13: div3 = 4'd1;
        7'd14: div3 = 4'd2;
        7'd15: div3 = 4'd2;
        7'd16: div3 = 4'd2;
        7'd17: div3 = 4'd3;
        7'd18: div3 = 4'd3;
        7'd19: div3 = 4'd3;
        7'd20: div3 = 4'd4;
        7'd21: div3 = 4'd4;
        7'd22: div3 = 4'd4;
        7'd23: div3 = 4'd5;
        7'd24: div3 = 4'd0;
        7'd25: div3 = 4'd0;
        7'd26: div3 = 4'd0;
        7'd27: div3 = 4'd1;
        7'd28: div3 = 4'd1;
        7'd29: div3 = 4'd1;
        7'd30: div3 = 4'd2;
        7'd31: div3 = 4'd2;
        7'd32: div3 = 4'd2;
        7'd33: div3 = 4'd3;
        7'd34: div3 = 4'd3;
        7'd35: div3 = 4'd3;
        7'd36: div3 = 4'd4;
        7'd37: div3 = 4'd4;
        7'd38: div3 = 4'd4;
        7'd39: div3 = 4'd5;
        7'd40: div3 = 4'd5;
        7'd41: div3 = 4'd5;
        7'd42: div3 = 4'd6;
        7'd43: div3 = 4'd6;
        7'd44: div3 = 4'd6;
        7'd45: div3 = 4'd7;
        7'd46: div3 = 4'd7;
        7'd47: div3 = 4'd7;
        7'd48: div3 = 4'd8;
        7'd49: div3 = 4'd8;
        7'd50: div3 = 4'd8;
        7'd51: div3 = 4'd9;
        7'd52: div3 = 4'd9;
        7'd53: div3 = 4'd9;
        7'd54: div3 = 4'd10;
        7'd55: div3 = 4'd10;
        7'd56: div3 = 4'd10;
        7'd57: div3 = 4'd11;
        7'd58: div3 = 4'd11;
        7'd59: div3 = 4'd11;
        7'd60: div3 = 4'd12;
        7'd61: div3 = 4'd12;
        7'd62: div3 = 4'd12;
        7'd63: div3 = 4'd13;
        7'd64: div3 = 4'd13;
        7'd65: div3 = 4'd13;
        7'd66: div3 = 4'd14;
        7'd67: div3 = 4'd14;
        7'd68: div3 = 4'd14;
        7'd69: div3 = 4'd15;
        7'd70: div3 = 4'd15;
        7'd71: div3 = 4'd15;
        7'd72: div3 = 4'd0;
        7'd73: div3 = 4'd0;
        7'd74: div3 = 4'd0;
        7'd75: div3 = 4'd1;
        7'd76: div3 = 4'd1;
        7'd77: div3 = 4'd1;
        7'd78: div3 = 4'd2;
        7'd79: div3 = 4'd2;
        7'd80: div3 = 4'd2;
        7'd81: div3 = 4'd3;
        7'd82: div3 = 4'd3;
        7'd83: div3 = 4'd3;
        7'd84: div3 = 4'd4;
        7'd85: div3 = 4'd4;
        7'd86: div3 = 4'd4;
        7'd87: div3 = 4'd5;
        7'd88: div3 = 4'd0;
        7'd89: div3 = 4'd0;
        7'd90: div3 = 4'd0;
        7'd91: div3 = 4'd1;
        7'd92: div3 = 4'd1;
        7'd93: div3 = 4'd1;
        7'd94: div3 = 4'd2;
        7'd95: div3 = 4'd2;
        7'd96: div3 = 4'd2;
        7'd97: div3 = 4'd3;
        7'd98: div3 = 4'd3;
        7'd99: div3 = 4'd3;
        7'd100: div3 = 4'd4;
        7'd101: div3 = 4'd4;
        7'd102: div3 = 4'd4;
        7'd103: div3 = 4'd5;
        7'd104: div3 = 4'd5;
        7'd105: div3 = 4'd5;
        7'd106: div3 = 4'd6;
        7'd107: div3 = 4'd6;
        7'd108: div3 = 4'd6;
        7'd109: div3 = 4'd7;
        7'd110: div3 = 4'd7;
        7'd111: div3 = 4'd7;
        7'd112: div3 = 4'd8;
        7'd113: div3 = 4'd8;
        7'd114: div3 = 4'd8;
        7'd115: div3 = 4'd9;
        7'd116: div3 = 4'd9;
        7'd117: div3 = 4'd9;
        7'd118: div3 = 4'd10;
        7'd119: div3 = 4'd10;
        7'd120: div3 = 4'd10;
        7'd121: div3 = 4'd11;
        7'd122: div3 = 4'd11;
        7'd123: div3 = 4'd11;
        7'd124: div3 = 4'd12;
        7'd125: div3 = 4'd12;
        7'd126: div3 = 4'd12;
        7'd127: div3 = 4'd13;
    endcase
endfunction

// Mat lung: xanh dam, hoa van tham cheo, vien sang
wire [9:0] bd = bdx + bdy;
wire [9:0] be = bdx - bdy;

reg        b_draw, b_face, b_bedge, b_bpat, b_fedge, b_uin, b_dim, b_sel, b_t, b_red, b_chk;
reg  [2:0] b_sym;
reg  [3:0] b_ur, b_uc;
always @(posedge clk) begin
    b_sel   <= a_sel && (a_sci == cur);
    b_draw  <= a_card && a_in;
    b_face  <= show_face;
    b_bedge <= (bdx < 10'd3) || (bdx >= CW - 10'd3) || (bdy < 10'd3) || (bdy >= CW - 10'd3);
    b_bpat  <= (bd[3:0] == 4'd0) || (be[3:0] == 4'd0);
    b_fedge <= (bdx == 10'd0) || (bdx == CW - 10'd1) || (bdy == 10'd0) || (bdy == CW - 10'd1);
    b_uin   <= u_in;
    b_ur    <= div3(a_dy);
    b_uc    <= div3(a_dx);
    b_sym   <= sym[a_ci];
    b_dim   <= matched[a_ci] && !in_anim;
    b_t     <= a_t;
    b_red   <= a_red;
    b_chk   <= a_chk;
end

// Tang C: diem cua hinh, mau
wire g_on = b_uin && sym_px(b_sym, b_ur, b_uc);

reg [23:0] s_col;
always @(*) begin
    case (b_sym)
        3'd0: s_col = 24'hE04848;
        3'd1: s_col = 24'h3C8CF0;
        3'd2: s_col = 24'h40B850;
        3'd3: s_col = 24'hF0A028;
        3'd4: s_col = 24'hE8C020;
        3'd5: s_col = 24'hE0509C;
        3'd6: s_col = 24'h8C5CE0;
        default: s_col = 24'h28B8B0;
    endcase
end

always @(posedge clk) begin
    if (b_sel)
        rgb <= 24'hFFD840;
    else if (b_draw) begin
        if (!b_face)
            rgb <= b_bedge ? 24'hC8D8F0 : b_bpat ? 24'h3A5AB0 : 24'h24408C;
        else if (b_fedge)
            rgb <= 24'h808890;
        else if (g_on)
            rgb <= b_dim ? {1'b0, s_col[23:17], 1'b0, s_col[15:9], 1'b0, s_col[7:1]} + 24'h303030
                         : s_col;
        else
            rgb <= b_dim ? 24'hA8B0B4 : 24'hF4F2EC;
    end
    else if (b_t)
        rgb <= b_red ? 24'hF04030 : 24'h50C878;
    else
        rgb <= b_chk ? 24'h163430 : 24'h1A3A36;
end

endmodule
