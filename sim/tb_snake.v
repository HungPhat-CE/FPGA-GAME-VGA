`timescale 1ns / 1ps

// =====================================================================
// Testbench he thong cho top "snake" (tu kiem tra, in PASS/FAIL).
//
// De mo phong nhanh:
//  - DEBOUNCE_LIM cua input_controller giam xuong 50 chu ky.
//  - Thoi gian cho truoc khi cau hinh codec giam xuong 1024 chu ky.
//  - n_frames cua game_engine bi force = 1: ran di 1 o moi khung hinh
//    (tru luc chup anh ran dang truot).
// Moi va moi lon duoc dat truoc dau ran bang force/release de an chac chan.
//
// Testbench con ghi 4 khung hinh VGA ra file frame_*.txt (moi dong 1 pixel
// RRGGBB) de xem lai bang anh.
// =====================================================================
module tb_snake;

    reg        CLOCK_50;
    reg [3:0]  KEY;
    reg [17:0] SW;
    reg        PS2_CLK, PS2_DAT;

    wire       VGA_HS, VGA_VS, VGA_BLANK, VGA_SYNC, VGA_CLK;
    wire [9:0] VGA_R, VGA_G, VGA_B;
    wire [6:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5, HEX6, HEX7;
    wire [17:0] LEDR;
    wire [8:0]  LEDG;
    wire       I2C_SCLK, I2C_SDAT;
    wire       AUD_XCK, AUD_BCLK, AUD_DACLRCK, AUD_DACDAT;

    pullup (I2C_SDAT);

    snake uut (
        .CLOCK_50 (CLOCK_50), .KEY (KEY), .SW (SW),
        .PS2_CLK (PS2_CLK), .PS2_DAT (PS2_DAT),
        .VGA_HS (VGA_HS), .VGA_VS (VGA_VS), .VGA_BLANK (VGA_BLANK),
        .VGA_SYNC (VGA_SYNC), .VGA_CLK (VGA_CLK),
        .VGA_R (VGA_R), .VGA_G (VGA_G), .VGA_B (VGA_B),
        .HEX0 (HEX0), .HEX1 (HEX1), .HEX2 (HEX2), .HEX3 (HEX3),
        .HEX4 (HEX4), .HEX5 (HEX5), .HEX6 (HEX6), .HEX7 (HEX7),
        .LEDR (LEDR), .LEDG (LEDG),
        .I2C_SCLK (I2C_SCLK), .I2C_SDAT (I2C_SDAT),
        .AUD_XCK (AUD_XCK), .AUD_BCLK (AUD_BCLK),
        .AUD_DACLRCK (AUD_DACLRCK), .AUD_DACDAT (AUD_DACDAT)
    );

    defparam uut.u_input.DEBOUNCE_LIM    = 20'd50;
    defparam uut.u_codec_cfg.WAIT_LOG    = 10;

    initial begin
        CLOCK_50 = 1'b0;
        forever #10 CLOCK_50 = ~CLOCK_50;
    end

    // ================= HELPERS =================
    localparam S_IDLE = 3'd0, S_PLAY = 3'd2, S_PAUSE = 3'd3, S_OVER = 3'd4;
    localparam R = 2'b00, L = 2'b01, U = 2'b10, D = 2'b11;

    wire [2:0]  state  = uut.game_state;
    wire [5:0]  hx     = uut.u_engine.head_x;
    wire [4:0]  hy     = uut.u_engine.head_y;
    wire [1:0]  hdir   = uut.u_engine.head_dir;
    wire [15:0] score  = uut.score_bcd;      // diem cua game dang chon
    wire [15:0] hi     = uut.hi_bcd;
    wire [3:0]  level  = uut.u_engine.level;

    integer errors = 0;

    task check(input cond, input [8*64-1:0] msg);
        begin
            if (cond) $display("[%0t] PASS  %0s", $time, msg);
            else begin
                $display("[%0t] FAIL  %0s (state=%0d head=(%0d,%0d) dir=%0d score=%h lv=%0d)",
                         $time, msg, state, hx, hy, hdir, score, level);
                errors = errors + 1;
            end
        end
    endtask

    task wait_clk(input integer n);
        begin repeat (n) @(posedge uut.clk_25M); end
    endtask

    // Cho 1 buoc di chuyen xong (engine ve lai ST_IDLE sau frame_pulse)
    task wait_step;
        begin
            @(posedge uut.frame_pulse);
            wait_clk(2);
            wait (uut.u_engine.state == 5'd0);
            wait_clk(40);
        end
    endtask

    // Snake Duel: cho 1 buoc cua ca 2 ran xong (FSM ve S_IDLE)
    task d_step;
        begin
            @(posedge uut.frame_pulse);
            wait_clk(2);
            wait (uut.u_duel.st == 5'd0);
            wait_clk(20);
        end
    endtask

    // Snake Duel: dem so o cua P1 / P2 tren ban do logic
    task d_count(output integer n1, output integer n2);
        integer xx, yy;
        begin
            n1 = 0; n2 = 0;
            for (yy = 0; yy < 28; yy = yy + 1)
                for (xx = 0; xx < 40; xx = xx + 1) begin
                    if (uut.u_duel.map_g[{yy[4:0], xx[5:0]}][3:2] == 2'd1) n1 = n1 + 1;
                    if (uut.u_duel.map_g[{yy[4:0], xx[5:0]}][3:2] == 2'd2) n2 = n2 + 1;
                end
        end
    endtask

    // Cho 1 khung hinh: cac game cap nhat o frame_pulse
    task wait_frame;
        begin
            @(posedge uut.frame_pulse);
            wait_clk(5);
        end
    endtask

    // Dat bong cua game pha gach (co hieu luc toi frame_pulse ke tiep)
    task put_ball(input [9:0] x, input [9:0] y, input signed [4:0] vxi, input signed [4:0] vyi);
        begin
            force uut.u_bricks.bx = x;
            force uut.u_bricks.by = y;
            force uut.u_bricks.vx = vxi;
            force uut.u_bricks.vy = vyi;
            force uut.u_bricks.stuck = 1'b0;
            wait_clk(1);
            release uut.u_bricks.bx;
            release uut.u_bricks.by;
            release uut.u_bricks.vx;
            release uut.u_bricks.vy;
            release uut.u_bricks.stuck;
        end
    endtask

    // Game ban thien thach: dat trang thai giua 2 khung hinh (FSM dang nghi)
    // Cho FSM cua game ban thien thach xong viec cua khung hinh
    task m_frame;
        begin
            wait_frame;
            wait_clk(50);
        end
    endtask

    task m_idle;
        begin
            wait (uut.u_meteor.fs == 3'd0 && !uut.frame_pulse);
            @(negedge uut.clk_25M);
        end
    endtask

    task m_clear;
        begin
            m_idle;
            uut.u_meteor.mv      = 8'd0;
            uut.u_meteor.uv      = 4'd0;
            uut.u_meteor.spawn_t = 6'd63;       // chua sinh thien thach moi
        end
    endtask

    task put_meteor(input integer i, input [9:0] x, input [9:0] y, input big);
        begin
            uut.u_meteor.mx[i]   = x;
            uut.u_meteor.my[i]   = y;
            uut.u_meteor.msp[i]  = 3'd1;
            uut.u_meteor.mbig[i] = big;
            uut.u_meteor.mhp2[i] = big;
            uut.u_meteor.mv[i]   = 1'b1;
        end
    endtask

    task put_shot(input integer i, input [9:0] x, input [9:0] y);
        begin
            uut.u_meteor.ux[i] = x;
            uut.u_meteor.uy[i] = y;
            uut.u_meteor.uv[i] = 1'b1;
        end
    endtask

    // Game tau luon: dat trang thai khi FSM dang nghi
    task g_idle;
        begin
            wait (uut.u_glider.fs == 2'd0 && !uut.frame_pulse);
            @(negedge uut.clk_25M);
        end
    endtask

    // Game lat the: dua khung chon toi la i roi gat SW0 (1 lan = 1 lat)
    task flip(input integer i);
        begin
            @(negedge uut.clk_25M);
            uut.u_cards.cur = i;
            SW[0] = ~SW[0];
            wait_clk(300);
        end
    endtask

    // La chua ghep dau tien, la cung hinh voi la a
    function integer first_free(input dummy);
        integer t;
        begin
            first_free = -1;
            for (t = 15; t >= 0; t = t - 1)
                if (!uut.u_cards.matched[t]) first_free = t;
        end
    endfunction

    function integer partner(input integer a);
        integer t;
        begin
            partner = -1;
            for (t = 0; t < 16; t = t + 1)
                if (t != a && uut.u_cards.sym[t] == uut.u_cards.sym[a]) partner = t;
        end
    endfunction

    // Game me cung: o (x, y) la loi di?
    function maze_open(input integer x, input integer y);
        reg [10:0] a;
        begin
            a = {y[4:0], x[5:0]};
            maze_open = uut.u_maze.map_g[a];
        end
    endfunction

    task press_key(input integer k);
        begin
            KEY[k] = 1'b0; wait_clk(200);
            KEY[k] = 1'b1; wait_clk(200);
        end
    endtask

    task toggle_sw(input integer k);
        begin
            SW[k] = 1'b1; wait_clk(200);
            SW[k] = 1'b0; wait_clk(200);
        end
    endtask

    // Dat moi thuong tai (x, y)
    task put_food(input [5:0] x, input [4:0] y);
        begin
            force uut.u_engine.food_x = x;
            force uut.u_engine.food_y = y;
            force uut.u_engine.food_valid = 1'b1;
            wait_clk(1);
            release uut.u_engine.food_x;
            release uut.u_engine.food_y;
            release uut.u_engine.food_valid;
        end
    endtask

    task put_big(input [5:0] x, input [4:0] y);
        begin
            force uut.u_engine.big_x = x;
            force uut.u_engine.big_y = y;
            wait_clk(1);
            release uut.u_engine.big_x;
            release uut.u_engine.big_y;
        end
    endtask

    // Gui 1 byte tu ban phim PS/2 (ban phim cap clock ~12.5 kHz)
    task ps2_byte(input [7:0] b);
        integer i;
        reg [10:0] fr;
        begin
            fr = {1'b1, ~^b, b, 1'b0};          // stop, parity le, data, start
            for (i = 0; i < 11; i = i + 1) begin
                PS2_DAT = fr[i];
                #20000 PS2_CLK = 1'b0;
                #40000 PS2_CLK = 1'b1;
                #20000;
            end
            #100000;
        end
    endtask

    // Ghi 1 khung hinh: cac pixel co VGA_BLANK = 1, lay o canh len VGA_CLK
    task capture(input [8*24-1:0] name);
        integer f, n;
        begin
            f = $fopen(name, "w");
            @(negedge VGA_VS);
            n = 0;
            while (n < 640 * 480) begin
                @(posedge VGA_CLK);
                if (VGA_BLANK) begin
                    $fwrite(f, "%h%h%h\n", VGA_R[9:2], VGA_G[9:2], VGA_B[9:2]);
                    n = n + 1;
                end
            end
            $fclose(f);
            $display("[%0t] frame saved: %0s", $time, name);
        end
    endtask

    // ================= I2C MONITOR (cau hinh codec) =================
    integer    i2c_words = 0;
    integer    i2c_bad   = 0;
    // 27 bit du lieu + 1 canh len SCL cua dieu kien STOP = 28 lan lay mau
    reg [27:0] i2c_sh;
    integer    i2c_n = 0;
    reg [15:0] i2c_first, i2c_last;
    always @(negedge I2C_SDAT) if (I2C_SCLK === 1'b1) i2c_n = 0;           // START
    always @(posedge I2C_SCLK) begin i2c_sh = {i2c_sh[26:0], I2C_SDAT}; i2c_n = i2c_n + 1; end
    // (bo qua canh len luc bat dau mo phong, khi SDA tu z len 1)
    always @(posedge I2C_SDAT) if (I2C_SCLK === 1'b1 && i2c_n != 0) begin   // STOP
        if (i2c_n != 28 || i2c_sh[27:20] != 8'h34) i2c_bad = i2c_bad + 1;
        if (i2c_words == 0) i2c_first = {i2c_sh[18:11], i2c_sh[9:2]};
        i2c_last  = {i2c_sh[18:11], i2c_sh[9:2]};
        i2c_words = i2c_words + 1;
    end

    // Dem su kien
    integer n_eat = 0, n_big = 0, n_lvl = 0, n_die = 0;
    always @(posedge uut.clk_25M) begin
        if (uut.ev_point) n_eat = n_eat + 1;
        if (uut.ev_bonus) n_big = n_big + 1;
        if (uut.ev_level) n_lvl = n_lvl + 1;
        if (uut.ev_die)   n_die = n_die + 1;
    end

    function integer bcd2bin(input [15:0] b);
        bcd2bin = b[15:12] * 1000 + b[11:8] * 100 + b[7:4] * 10 + b[3:0];
    endfunction

    integer   k;
    reg [3:0] pts;
    reg [15:0] sc0, sc1, sc2, sc3, sc4, sc5;
    integer    dn1, dn2;
    reg [5:0]  mst;
    reg [3:0]  mfc;
    integer    mnz, mout;
    integer   mzx, mzy, mzb;
    integer   ca0, cb0, cn;
    reg [5:0] hx0;
    reg [4:0] hy0;
    reg [5:0] tx0;
    reg [4:0] ty0;

    // ================= KICH BAN =================
    initial begin
        KEY = 4'b1111;
        SW  = 18'd0;
        PS2_CLK = 1'b1;
        PS2_DAT = 1'b1;
        force uut.u_engine.n_frames = 4'd1;
        force uut.u_duel.n_frames   = 4'd1;

        SW[17] = 1'b1; #200; SW[17] = 1'b0;

        // ---------- 1. Cau hinh codec ----------
        wait (uut.audio_ready == 1'b1);
        wait_clk(10);
        $display("  i2c: words=%0d bad=%0d first=%h last=%h", i2c_words, i2c_bad, i2c_first, i2c_last);
        check(i2c_words == 10 && i2c_bad == 0, "codec: 10 I2C writes to 0x34");
        check(i2c_first == 16'h1E00 && i2c_last == 16'h1201, "codec: reset first, activate last");
        check(state == S_IDLE, "title screen after reset");

        // ---------- Chon toc do o menu (trai / phai) ----------
        check(uut.speed == 4'd4 && uut.game_sel == 3'd0, "menu: default speed 4, Snake selected");
        for (k = 0; k < 7; k = k + 1) press_key(0);     // RIGHT x7
        check(uut.speed == 4'd9, "speed up stops at 9");
        for (k = 0; k < 10; k = k + 1) press_key(1);    // LEFT x10
        check(uut.speed == 4'd1, "speed down stops at 1");
        for (k = 0; k < 3; k = k + 1) press_key(0);
        check(uut.speed == 4'd4 && state == S_IDLE, "speed back to 4, still on menu");

        // ---------- Nhac nen o menu ----------
        repeat (25) wait_frame;
        check(uut.u_sfx.u_bgm.cur_song == 3'd6 && uut.u_sfx.u_bgm.step >= 6'd2,
              "music: menu tune plays and advances");
        mnz = 0;
        repeat (4000) begin
            @(posedge uut.clk_25M);
            if (uut.u_sfx.sample != 16'd0) mnz = mnz + 1;
        end
        check(mnz > 0, "music: menu tune reaches the I2S sample");

        capture("frame_title.txt");

        // SW15 tat nhac nen: bgm van chay nhung mau ra bang 0
        SW[15] = 1'b1;
        mnz = 0; mout = 0;
        repeat (1300000) begin          // ~3 khung hinh
            @(posedge uut.clk_25M);
            if (uut.u_sfx.bgm_smp != 16'd0) mnz  = mnz + 1;
            if (uut.u_sfx.mus_smp != 16'd0) mout = mout + 1;
        end
        SW[15] = 1'b0;
        check(mnz > 0 && mout == 0, "music: SW15 silences the music");

        // ---------- 2. Bat dau ----------
        toggle_sw(0);
        wait (state == S_PLAY);
        wait_clk(5);
        check(hx == 7 && hy == 13 && hdir == R, "start: head (7,13) moving right");
        check(uut.u_engine.tail_x == 4 && score == 16'h0000 && level == 1, "start: tail x=4, score 0, level 1");
        check(uut.u_sfx.u_bgm.cur_song == 3'd0 && uut.u_sfx.u_bgm.step <= 6'd1,
              "music: Snake tune starts from the beginning");
        put_food(6'd0, 5'd0);

        wait_step; wait_step; wait_step;
        check(hx == 10 && hy == 13, "moves 1 cell per step");
        check(uut.u_engine.tail_x == 7, "tail follows");

        // ---------- 3. Re va hang doi lenh ----------
        press_key(2);                       // UP
        wait_step;
        check(hx == 10 && hy == 12 && hdir == U, "turn up");

        press_key(1); press_key(3);         // LEFT roi DOWN trong cung 1 buoc
        wait_step;
        check(hx == 9 && hy == 12 && hdir == L, "queued turn 1: left");
        wait_step;
        check(hx == 9 && hy == 13 && hdir == D && state == S_PLAY,
              "queued turn 2: down into the tail cell (tail moves away)");

        press_key(2);                       // UP khi dang DOWN: bi bo qua
        wait_step;
        check(hx == 9 && hy == 14 && hdir == D, "180-degree turn ignored");
        wait_step;
        press_key(0);                       // RIGHT
        wait_step;
        check(hx == 10 && hy == 15 && hdir == R, "turn right");

        // ---------- 4. An 10 moi thuong ----------
        for (k = 0; k < 10; k = k + 1) begin
            sc0 = score;
            put_food(hx + 6'd1, hy);
            wait_step;
            wait_clk(20);
            if (k == 4) put_big(6'd0, 5'd26);   // dua moi lon ra goc de khong an nham
        end
        check(n_eat == 10 && score == 16'h0010, "10 foods: score 10");
        check(level == 3 && n_lvl == 2, "level up every 5 foods");
        check(uut.u_engine.big_valid && uut.u_engine.big_pts == 4'd10, "big food spawned after 5 foods");
        check(!uut.u_engine.big_req, "no big food request left pending");
        check(hi == 16'h0010 && uut.new_hi, "high score follows score");
        check(uut.u_grid.mem[{5'd6, 6'd12}] == 8'h80 && uut.u_grid.mem[{5'd21, 6'd27}] == 8'h80,
              "level 3 walls placed");
        check(uut.u_sfx.fx != 3'd0, "sound effect playing");
        check(LEDR == 18'b000000000000111111, "LEDR shows level 3");

        // ---------- 5. Anh luc ran dang truot (toc do that) ----------
        put_food(6'd30, 5'd9);
        put_big(6'd24, 5'd17);
        release uut.u_engine.n_frames;
        wait_step;
        wait (uut.u_engine.f_cnt == 4'd2);
        wait_clk(2);                        // move_off lay qua thanh ghi
        check(uut.u_engine.move_off == 5'd6, "smooth offset: 3/8 of a cell = 6 px");
        capture("frame_play.txt");
        force uut.u_engine.n_frames = 4'd1;
        wait_step;

        // ---------- 6. An moi lon ----------
        put_big(hx + 6'd1, hy);
        tx0 = uut.u_engine.tail_x;
        ty0 = uut.u_engine.tail_y;
        pts = uut.u_engine.big_pts;
        sc0 = score;
        wait_step;
        wait_clk(40);
        check(n_big == 1 && !uut.u_engine.big_valid, "big food eaten");
        $display("  big: score=%h before=%h pts=%0d", score, sc0, pts);
        check(bcd2bin(score) == bcd2bin(sc0) + pts, "big food adds its remaining points");
        check(pts >= 4'd8, "big food points counted down from 10");
        check(uut.u_engine.tail_x == tx0 && uut.u_engine.tail_y == ty0 &&
              uut.u_engine.grow_pend == 4'd0, "big food grows the snake by 1");
        wait_step;
        check(uut.u_engine.tail_x != tx0 || uut.u_engine.tail_y != ty0, "tail moves again after growing 1");

        // ---------- 7. Tam dung ----------
        toggle_sw(1);
        check(state == S_PAUSE, "pause");
        hx0 = hx;
        wait_step; wait_step;
        check(hx == hx0, "snake frozen while paused");
        capture("frame_pause.txt");
        mst = uut.u_sfx.u_bgm.step; mfc = uut.u_sfx.u_bgm.fcnt;
        repeat (12) wait_frame;
        check(uut.u_sfx.u_bgm.step == mst && uut.u_sfx.u_bgm.fcnt == mfc && uut.u_sfx.u_bgm.smp == 16'd0,
              "music: stops and holds its place while paused");
        toggle_sw(1);
        check(state == S_PLAY, "resume");

        // ---------- 8. Dam vao tuong / mep man hinh ----------
        press_key(2);                       // UP
        for (k = 0; k < 20 && state == S_PLAY; k = k + 1)
            wait_step;
        check(state == S_OVER && uut.u_engine.dead && n_die == 1, "hit wall/edge: game over");
        capture("frame_over.txt");

        // ---------- 9. Ban phim PS/2 ----------
        sc0 = hi;
        ps2_byte(8'h5A);                    // Enter: choi lai
        wait (state == S_PLAY);
        wait_clk(5);
        check(score == 16'h0000 && level == 1 && hi == sc0, "restart: score reset, high score kept");
        put_food(6'd0, 5'd0);
        ps2_byte(8'hE0); ps2_byte(8'h75);   // mui ten len
        ps2_byte(8'hE0); ps2_byte(8'hF0); ps2_byte(8'h75);
        wait_step;
        check(hdir == U, "PS/2 up arrow turns the snake");
        ps2_byte(8'h1C);                    // A: sang trai
        ps2_byte(8'hF0); ps2_byte(8'h1C);   // nha A
        wait_step;
        check(hdir == L, "PS/2 A key turns left");
        ps2_byte(8'h4D);                    // P
        check(state == S_PAUSE, "PS/2 P pauses");
        ps2_byte(8'h76);                    // Esc
        check(state == S_IDLE, "PS/2 Esc returns to title");

        // ---------- 10. HEX ----------
        check(HEX4 != 7'b1111111 && HEX0 == 7'b1000000, "HEX0 shows score 0, HEX4-7 high score");

        // ---------- 11. Dam vao than ran ----------
        // Ran moi: o (4..7, 13), dau (7,13) di sang phai.
        // a) Di vao o duoi khi ran dang dai ra: duoi dung yen nen bi chet.
        toggle_sw(0);
        wait (state == S_PLAY);
        wait_clk(5);
        put_food(6'd0, 5'd0);
        press_key(2); wait_step;            // UP   -> (7,12), duoi (5,13)
        press_key(1); wait_step;            // LEFT -> (6,12), duoi (6,13)
        force uut.u_engine.grow_pend = 4'd1;
        wait_clk(1);
        release uut.u_engine.grow_pend;
        press_key(3); wait_step;            // DOWN -> o duoi (6,13)
        wait_clk(5);
        check(state == S_OVER && n_die == 2 && hx == 6 && hy == 12,
              "into the tail cell while growing: game over");

        // b) An 1 moi (dai 5) roi quay vong: dau can vao than.
        toggle_sw(0);
        wait (state == S_PLAY);
        wait_clk(5);
        put_food(6'd8, 5'd13);
        wait_step;                          // an -> (8,13), ran o (4..8, 13)
        put_food(6'd0, 5'd0);
        press_key(2); wait_step;            // UP   -> (8,12), duoi (5,13)
        press_key(1); wait_step;            // LEFT -> (7,12), duoi (6,13)
        check(state == S_PLAY && score == 16'h0001 && uut.u_engine.tail_x == 6,
              "ate 1 food, length 5 loop: still alive");
        press_key(3); wait_step;            // DOWN -> (7,13): than ran
        wait_clk(5);
        check(state == S_OVER && n_die == 3 && hx == 7 && hy == 12,
              "bit its own body: game over");

        // ================= GAME 2: BRICK BREAKER =================
        toggle_sw(2);                       // ve menu
        wait (state == S_IDLE);
        press_key(3);                       // xuong: game 2
        check(uut.game_sel == 3'd1, "menu: Down selects game 2");
        sc0 = uut.hi_mem[0];
        toggle_sw(0);
        wait (state == S_PLAY);
        wait_frame;
        check(uut.u_bricks.alive == {60{1'b1}} && uut.u_bricks.hard == 60'd0 &&
              uut.u_bricks.lives == 2'd3 && uut.u_bricks.stuck && score == 16'h0000,
              "bricks: 60 bricks, 3 lives, ball on the paddle");

        // Giu phai 3 khung hinh: 3 x 7 pixel (toc do 4)
        KEY[0] = 1'b0;
        wait_frame; wait_frame; wait_frame;
        KEY[0] = 1'b1;
        wait_frame;
        check(uut.u_bricks.pad == 10'd301 && uut.u_bricks.bx == 10'd337,
              "bricks: holding Right moves the paddle, ball follows");

        press_key(2);                       // len: phong bong
        wait_frame; wait_frame;
        check(!uut.u_bricks.stuck && uut.u_bricks.vy == -5'sd4, "bricks: Up launches the ball");

        // Bong roi trung giua thanh do -> nay len, xien nhe sang phai
        put_ball(uut.u_bricks.pad + 10'd36, 10'd440, 5'sd0, 5'sd4);
        wait_frame;
        check(uut.u_bricks.vy == -5'sd4 && uut.u_bricks.vx == 5'sd1 &&
              uut.u_bricks.by == 10'd440, "bricks: ball bounces off the paddle");

        // Bong bay len trung gach hang 5 cot 1 (chi so 51)
        put_ball(10'd100, 10'd175, 5'sd0, -5'sd4);
        wait_frame;
        wait_clk(5);
        check(!uut.u_bricks.alive[51] && uut.u_bricks.vy == 5'sd4 && score == 16'h0001,
              "bricks: hitting a brick breaks it, +1, ball turns back");
        capture("frame_bricks.txt");

        // Gach cuoi cung: qua man, level 2 co 1 hang gach bac
        force uut.u_bricks.alive = 60'd1 << 51;
        wait_clk(1);
        release uut.u_bricks.alive;
        put_ball(10'd100, 10'd175, 5'sd0, -5'sd4);
        wait_frame;
        wait_clk(20);
        check(uut.u_bricks.level == 4'd2 && uut.u_bricks.alive == {60{1'b1}} &&
              uut.u_bricks.hard == {50'd0, {10{1'b1}}} && uut.u_bricks.stuck &&
              score == 16'h0012, "bricks: last brick clears the level (+1 +10)");

        // Gach bac: lan dau chi mat lop bac
        put_ball(10'd100, 10'd99, 5'sd0, -5'sd4);   // tam moi y 99: hang 1 (y 96..111)
        wait_frame;
        check(!uut.u_bricks.alive[11], "bricks: normal brick in row 1 breaks");
        put_ball(10'd100, 10'd83, 5'sd0, -5'sd4);   // tam moi y 83: hang 0 (gach bac)
        wait_frame;
        check(uut.u_bricks.alive[1] && !uut.u_bricks.hard[1], "bricks: silver brick needs 2 hits");

        // Bong roi khoi day man hinh 3 lan: het mang
        k = n_die;
        put_ball(10'd600, 10'd478, 5'sd0, 5'sd4);
        wait_frame;
        check(uut.u_bricks.lives == 2'd2 && uut.u_bricks.stuck && state == S_PLAY,
              "bricks: missed ball costs a life");
        put_ball(10'd600, 10'd478, 5'sd0, 5'sd4);
        wait_frame;
        put_ball(10'd600, 10'd478, 5'sd0, 5'sd4);
        wait_frame;
        wait_clk(5);
        check(state == S_OVER && uut.u_bricks.lives == 2'd0 && n_die == k + 3,
              "bricks: no lives left: game over");
        check(uut.hi_mem[1] == score && uut.hi_mem[0] == sc0 && uut.new_hi,
              "high score kept per game");

        // ================= GAME 3: METEOR SHOOTER =================
        toggle_sw(2);                       // ve menu
        wait (state == S_IDLE);
        press_key(3);                       // xuong: game 3
        check(uut.game_sel == 3'd2, "menu: Down selects game 3");
        sc1 = uut.hi_mem[1];
        toggle_sw(0);
        wait (state == S_PLAY);
        m_frame;
        check(uut.u_meteor.ship_x == 10'd304 && uut.u_meteor.lives == 2'd3 &&
              uut.u_meteor.mv == 8'd0 && uut.u_meteor.uv == 4'd0 && score == 16'h0000,
              "meteor: ship centered, 3 lives, empty sky");
        for (k = 0; k < 32; k = k + 1) m_frame;
        check(uut.u_meteor.mv != 8'd0, "meteor: meteors start falling");

        // Giu phai 3 khung hinh: 3 x 6 pixel (toc do 4)
        m_clear;
        KEY[0] = 1'b0;
        m_frame; m_frame; m_frame;
        KEY[0] = 1'b1;
        m_frame;
        check(uut.u_meteor.ship_x == 10'd322, "meteor: holding Right moves the ship");

        m_clear;
        press_key(2);                       // len: ban
        m_frame; m_frame;
        check(uut.u_meteor.uv == 4'b0001 && uut.u_meteor.ux[0] == 10'd336 &&
              uut.u_meteor.uy[0] == 10'd418, "meteor: Up fires a shot");

        // Dan trung thien thach nho: +1
        m_clear;
        put_meteor(0, 10'd200, 10'd200, 1'b0);
        put_shot(0, 10'd206, 10'd220);
        m_frame;
        check(uut.u_meteor.mv == 8'd0 && uut.u_meteor.uv == 4'd0 && score == 16'h0001,
              "meteor: shot breaks a small meteor, +1");

        // Thien thach lon: 2 phat, +3
        m_clear;
        put_meteor(3, 10'd200, 10'd200, 1'b1);
        put_shot(1, 10'd210, 10'd225);
        m_frame;
        check(uut.u_meteor.mv[3] && !uut.u_meteor.mhp2[3] && uut.u_meteor.uv == 4'd0 &&
              score == 16'h0001, "meteor: big meteor survives the first shot");
        k = n_big;
        m_idle;
        uut.u_meteor.spawn_t = 6'd63;
        put_shot(2, 10'd210, 10'd225);
        m_frame;
        check(!uut.u_meteor.mv[3] && score == 16'h0004 && n_big == k + 1,
              "meteor: second shot breaks it, +3");

        // 12 thien thach: len level
        m_clear;
        k = n_lvl;
        uut.u_meteor.kills = 4'd11;
        put_meteor(5, 10'd400, 10'd100, 1'b0);
        put_shot(0, 10'd406, 10'd120);
        m_frame;
        check(uut.u_meteor.level == 4'd2 && uut.u_meteor.kills == 4'd0 && n_lvl == k + 1 &&
              score == 16'h0005, "meteor: level up every 12 meteors");

        // Hinh man choi: vai thien thach, dan, vu no
        m_clear;
        put_meteor(0, 10'd120, 10'd150, 1'b0);
        put_meteor(1, 10'd300, 10'd220, 1'b1);
        put_meteor(2, 10'd480, 10'd90,  1'b1);
        uut.u_meteor.mhp2[2] = 1'b0;
        put_meteor(4, 10'd560, 10'd300, 1'b0);
        put_shot(0, 10'd336, 10'd380);
        put_shot(1, 10'd336, 10'd330);
        uut.u_meteor.ex = 10'd200; uut.u_meteor.ey = 10'd320; uut.u_meteor.et = 4'd10;
        capture("frame_meteor.txt");

        // Thien thach dam vao phi thuyen: mat mang, roi nhap nhay
        m_clear;
        k = n_die;
        put_meteor(0, uut.u_meteor.ship_x + 10'd8, 10'd425, 1'b0);
        m_frame;
        check(uut.u_meteor.lives == 2'd2 && uut.u_meteor.invul != 7'd0 && n_die == k + 1 &&
              state == S_PLAY, "meteor: hit by a meteor costs a life");
        m_clear;
        put_meteor(0, uut.u_meteor.ship_x + 10'd8, 10'd425, 1'b0);
        m_frame;
        check(uut.u_meteor.lives == 2'd2 && n_die == k + 1, "meteor: blinking ship cannot be hit");
        m_clear;
        uut.u_meteor.invul = 7'd0;
        uut.u_meteor.lives = 2'd1;
        put_meteor(0, uut.u_meteor.ship_x + 10'd8, 10'd425, 1'b0);
        m_frame;
        check(state == S_OVER && uut.u_meteor.lives == 2'd0 && n_die == k + 2,
              "meteor: last life lost: game over");
        check(uut.hi_mem[2] == score && uut.hi_mem[1] == sc1, "meteor: own high score");

        // ================= GAME 4: PIPE GLIDER =================
        toggle_sw(2);                       // ve menu
        wait (state == S_IDLE);
        press_key(3);                       // xuong: game 4
        check(uut.game_sel == 3'd3, "menu: Down selects game 4");
        sc2 = uut.hi_mem[2];
        toggle_sw(0);
        wait (state == S_PLAY);
        m_frame; m_frame; m_frame;
        check(uut.u_glider.ready && uut.u_glider.pxo[0] == 11'd624 && !uut.u_glider.over &&
              score == 16'h0000, "glider: waits for the first flap, pipes still");

        press_key(2);                       // len: vut len
        m_frame;
        check(!uut.u_glider.ready && uut.u_glider.vy == -10'sd80, "glider: Up flaps");
        k = uut.u_glider.gy;
        m_frame;
        check(uut.u_glider.vy == -10'sd75 && uut.u_glider.gy == k - 80 &&
              uut.u_glider.pxo[0] == 11'd622, "glider: rises, gravity pulls, pipes scroll");

        // Qua 1 cot: +1
        g_idle;
        uut.u_glider.pxo[0]    = 11'd177;
        uut.u_glider.passed[0] = 1'b0;
        uut.u_glider.gt[0]     = uut.u_glider.gy[13:4] - 10'd40;
        uut.u_glider.vy        = -10'sd8;
        m_frame;
        check(score == 16'h0001 && uut.u_glider.passed[0] && !uut.u_glider.over,
              "glider: passing a pipe scores 1");

        // Cot thu 10 cua level: len level
        g_idle;
        k = n_lvl;
        uut.u_glider.passed_n  = 4'd9;
        uut.u_glider.pxo[1]    = 11'd177;
        uut.u_glider.passed[1] = 1'b0;
        uut.u_glider.gt[1]     = uut.u_glider.gy[13:4] - 10'd40;
        uut.u_glider.vy        = -10'sd8;
        m_frame;
        check(uut.u_glider.level == 4'd2 && n_lvl == k + 1 && score == 16'h0002,
              "glider: level up every 10 pipes");

        // Hinh man choi: 1 cot ngay truoc tau
        g_idle;
        uut.u_glider.pxo[0] = 11'd420;
        uut.u_glider.gt[0]  = 10'd150;
        uut.u_glider.pxo[1] = 11'd644;
        uut.u_glider.gt[1]  = 10'd250;
        uut.u_glider.pxo[2] = 11'd868;
        uut.u_glider.gy     = 14'd220 << 4;
        uut.u_glider.vy     = -10'sd60;
        capture("frame_glider.txt");

        // Roi cham dat: thua
        g_idle;
        k = n_die;
        uut.u_glider.gy = 14'd418 << 4;
        uut.u_glider.vy = 10'sd64;
        m_frame;
        m_frame;
        check(state == S_OVER && uut.u_glider.over && n_die == k + 1, "glider: hitting the ground ends the game");

        // Choi lai: dam vao cot
        toggle_sw(0);
        wait (state == S_PLAY);
        check(uut.u_glider.ready && score == 16'h0000 && uut.u_glider.level == 4'd1,
              "glider: play again resets the game");
        press_key(2);
        m_frame;
        g_idle;
        uut.u_glider.pxo[0] = 11'd240;
        uut.u_glider.gt[0]  = uut.u_glider.gy[13:4] + 10'd20;
        m_frame;
        check(state == S_OVER && n_die == k + 2, "glider: hitting a pipe ends the game");
        check(uut.hi_mem[3] == 16'h0002 && uut.hi_mem[2] == sc2, "glider: own high score");

        // ================= GAME 5: MEMORY CARDS =================
        toggle_sw(2);                       // ve menu
        wait (state == S_IDLE);
        press_key(3);                       // xuong: game 5
        check(uut.game_sel == 3'd4, "menu: Down selects game 5");
        sc3 = uut.hi_mem[3];
        SW[0] = ~SW[0];                     // gat 1 lan: bat dau
        wait (state == S_PLAY);
        wait_clk(300);
        cn = 0; ca0 = 0;
        for (k = 0; k < 16; k = k + 1) begin
            if (partner(k) >= 0) cn = cn + 1;
            if (uut.u_cards.sym[k] != k / 2) ca0 = ca0 + 1;
        end
        check(cn == 16 && ca0 != 0 && uut.u_cards.faceup == 16'd0 && uut.u_cards.matched == 16'd0 &&
              uut.u_cards.secs == 7'd73 && uut.u_cards.cur == 4'd0 && score == 16'h0000,
              "cards: 8 shuffled pairs face down, 73 s on the clock");

        press_key(0); press_key(3);         // phai, xuong
        check(uut.u_cards.cur == 4'd5, "cards: arrows move the cursor");
        SW[0] = ~SW[0];
        wait_clk(300);
        check(uut.u_cards.faceup == 16'h0020, "cards: SW0 flips the selected card");

        k = n_eat;
        cb0 = partner(5);
        flip(cb0);
        repeat (10) m_frame;
        check(uut.u_cards.matched[5] && uut.u_cards.matched[cb0] && score == 16'h0002 && n_eat == k + 1,
              "cards: a matching pair stays face up, +2");

        // Cap sai: ngua mot luc roi up lai
        ca0 = first_free(0);
        cb0 = -1;
        for (k = 15; k >= 0; k = k - 1)
            if (!uut.u_cards.matched[k] && uut.u_cards.sym[k] != uut.u_cards.sym[ca0]) cb0 = k;
        flip(ca0);
        flip(cb0);
        repeat (10) m_frame;
        check(uut.u_cards.faceup[ca0] && uut.u_cards.faceup[cb0] && uut.u_cards.gs == 3'd4,
              "cards: a wrong pair is shown for a moment");
        repeat (50) m_frame;
        check(!uut.u_cards.faceup[ca0] && !uut.u_cards.faceup[cb0] && score == 16'h0002 &&
              uut.u_cards.streak == 3'd0, "cards: then it turns face down, no points");

        // Cap dung lien tiep: +2, +3, +4
        k = n_big;
        ca0 = first_free(0); flip(ca0); flip(partner(ca0));
        repeat (10) m_frame;
        ca0 = first_free(0); flip(ca0); flip(partner(ca0));
        repeat (10) m_frame;
        check(score == 16'h0007 && n_big == k + 1, "cards: pairs in a row score more (+2 +3)");
        ca0 = first_free(0); flip(ca0);
        repeat (9) m_frame;
        capture("frame_cards.txt");
        flip(partner(ca0));
        repeat (10) m_frame;
        check(score == 16'h0011, "cards: third pair in a row +4");

        // Cap cuoi: qua man (+5, roi +10), chia bai moi, it thoi gian hon
        ca0 = first_free(0);
        cb0 = partner(ca0);
        @(negedge uut.clk_25M);
        uut.u_cards.matched = ~((16'd1 << ca0) | (16'd1 << cb0));
        uut.u_cards.faceup  = ~((16'd1 << ca0) | (16'd1 << cb0));
        k = n_lvl;
        flip(ca0); flip(cb0);
        repeat (10) m_frame;
        check(uut.u_cards.matched == 16'hFFFF && score == 16'h0016, "cards: last pair found");
        repeat (55) m_frame;
        check(uut.u_cards.level == 4'd2 && n_lvl == k + 1 && score == 16'h0026 &&
              uut.u_cards.matched == 16'd0 && uut.u_cards.faceup == 16'd0 &&
              uut.u_cards.secs == 7'd68, "cards: board cleared: +10, level 2, new deal, 68 s");

        // Het gio: thua
        k = n_die;
        @(negedge uut.clk_25M);
        uut.u_cards.secs = 7'd1;
        uut.u_cards.sub  = 6'd55;            // con ~5 khung hinh la het giay cuoi
        repeat (8) m_frame;
        check(state == S_OVER && n_die == k + 1, "cards: time out ends the game");
        check(uut.hi_mem[4] == 16'h0026 && uut.hi_mem[3] == sc3, "cards: own high score");
        SW[0] = 1'b0;                       // dua SW0 ve vi tri thap (sau so lan gat le)
        wait_clk(300);

        // ================= GAME 6: MAZE ESCAPE =================
        toggle_sw(2);                       // ve menu
        wait (state == S_IDLE);
        press_key(3);                       // xuong: game 6
        check(uut.game_sel == 3'd5, "menu: Down selects game 6");
        press_key(3);
        check(uut.game_sel == 3'd6, "menu: Down selects game 7");
        press_key(3);
        check(uut.game_sel == 3'd0, "menu: Down from the last game wraps to Snake");
        press_key(2);
        check(uut.game_sel == 3'd6, "menu: Up from Snake wraps to the last game");
        press_key(2);
        check(uut.game_sel == 3'd5, "menu: Up goes back to game 6");
        sc4 = uut.hi_mem[4];
        toggle_sw(0);
        wait (state == S_PLAY);
        wait_clk(10);
        // Me cung hoan hao: 247 o + 246 lo thong, vien ngoai la tuong, 2 ban do giong nhau
        cn = 0; mzb = 0; ca0 = 0;
        for (mzy = 0; mzy < 27; mzy = mzy + 1)
            for (mzx = 0; mzx < 39; mzx = mzx + 1) begin
                if (maze_open(mzx, mzy)) cn = cn + 1;
                if ((mzx % 2 == 1) && (mzy % 2 == 1) && !maze_open(mzx, mzy)) mzb = mzb + 1;
                if ((mzx == 0 || mzx == 38 || mzy == 0 || mzy == 26) && maze_open(mzx, mzy)) mzb = mzb + 1;
                if (uut.u_maze.map_r[{mzy[4:0], mzx[5:0]}] !== uut.u_maze.map_g[{mzy[4:0], mzx[5:0]}]) ca0 = ca0 + 1;
            end
        $display("  maze: %0d open tiles", cn);
        check(cn == 493 && mzb == 0 && ca0 == 0, "maze: perfect 19 x 13 maze generated");
        check(uut.u_maze.tx == 6'd1 && uut.u_maze.ty == 5'd1 && uut.u_maze.gv == 5'b11111 &&
              uut.u_maze.secs == 7'd87 && score == 16'h0000, "maze: start top left, 5 gems, 87 s");
        // 5 vien ngoc o 5 o khac nhau
        cn = 0;
        for (mzx = 0; mzx < 5; mzx = mzx + 1)
            for (mzy = mzx + 1; mzy < 5; mzy = mzy + 1)
                if (uut.u_maze.gx[mzx] == uut.u_maze.gx[mzy] && uut.u_maze.gy[mzx] == uut.u_maze.gy[mzy])
                    cn = cn + 1;
        check(cn == 0, "maze: the 5 gems are on 5 different cells");

        // Tuong chan: ben trai o xuat phat la vien ngoai
        press_key(1);
        m_frame; m_frame;
        check(uut.u_maze.tx == 6'd1 && uut.u_maze.ty == 5'd1, "maze: walls block the player");

        // Buoc vao loi di (phai hoac xuong), co ngoc o do: +2
        k = n_eat;
        @(negedge uut.clk_25M);
        if (maze_open(2, 1)) begin
            uut.u_maze.gx[0] = 6'd2; uut.u_maze.gy[0] = 5'd1;
            press_key(0);
            mzx = 2; mzy = 1;
        end else begin
            uut.u_maze.gx[0] = 6'd1; uut.u_maze.gy[0] = 5'd2;
            press_key(3);
            mzx = 1; mzy = 2;
        end
        m_frame; m_frame;
        check(uut.u_maze.tx == mzx && uut.u_maze.ty == mzy && !uut.u_maze.gv[0] &&
              score == 16'h0002 && n_eat == k + 1, "maze: arrows move, a gem gives +2");
        capture("frame_maze.txt");

        // Ngay canh cua ra: buoc vao cua -> +5 +10, level 2, me cung moi
        k = n_lvl;
        wait (uut.u_maze.st == 4'd7 && !uut.frame_pulse);
        @(negedge uut.clk_25M);
        if (maze_open(36, 25)) begin
            uut.u_maze.tx = 6'd36; uut.u_maze.ty = 5'd25;
            press_key(0);
        end else begin
            uut.u_maze.tx = 6'd37; uut.u_maze.ty = 5'd24;
            press_key(3);
        end
        m_frame; m_frame;
        wait (uut.u_maze.st == 4'd7);       // me cung moi xong
        m_frame;
        check(uut.u_maze.level == 4'd2 && n_lvl == k + 1 && score == 16'h0017 &&
              uut.u_maze.tx == 6'd1 && uut.u_maze.ty == 5'd1 && uut.u_maze.secs == 7'd83,
              "maze: exit reached: +15, level 2, new maze");

        // Het gio
        k = n_die;
        @(negedge uut.clk_25M);
        uut.u_maze.secs = 7'd1;
        uut.u_maze.sub  = 6'd55;            // con ~5 khung hinh la het giay cuoi
        repeat (8) m_frame;
        check(state == S_OVER && n_die == k + 1, "maze: time out ends the game");
        check(uut.hi_mem[5] == 16'h0017 && uut.hi_mem[4] == sc4, "maze: own high score");
        check(uut.u_sfx.u_bgm.smp == 16'd0, "music: silent on the game-over screen");

        // ================= GAME 7: SNAKE DUEL =================
        toggle_sw(2);                       // ve menu
        wait (state == S_IDLE);
        press_key(3);                       // xuong: game 7
        check(uut.game_sel == 3'd6, "menu: Down selects Snake Duel");
        sc5 = uut.hi_mem[5];
        toggle_sw(0);
        wait (state == S_PLAY);
        wait_clk(10);
        d_count(dn1, dn2);
        check(uut.u_duel.h1x == 6'd7  && uut.u_duel.h1y == 5'd6  && uut.u_duel.d1 == 2'd0 &&
              uut.u_duel.t1x == 6'd4  && uut.u_duel.h2x == 6'd32 && uut.u_duel.h2y == 5'd21 &&
              uut.u_duel.d2 == 2'd1   && uut.u_duel.t2x == 6'd35 && dn1 == 4 && dn2 == 4,
              "duel: P1 top moving right, P2 bottom moving left, 4 cells each");
        check(score == 16'h0000 && uut.level == 4'd1 && uut.u_duel.fv &&
              uut.u_duel.map_g[{uut.u_duel.fy, uut.u_duel.fx}] == 4'd0,
              "duel: score 0-0, round 1, food on an empty cell");
        check(uut.u_sfx.u_bgm.cur_song == 3'd7, "music: Snake Duel has its own tune");

        d_step;
        check(uut.u_duel.h1x == 6'd8 && uut.u_duel.t1x == 6'd5 &&
              uut.u_duel.h2x == 6'd31 && uut.u_duel.t2x == 6'd34, "duel: both snakes move at once");

        // P1: KEY xuong; P2: W len (tu ban phim), mui ten phai chi cho P1
        press_key(3);
        d_step;
        check(uut.u_duel.d1 == 2'd3 && uut.u_duel.h1y == 5'd7 && uut.u_duel.d2 == 2'd1,
              "duel: KEY turns P1 only");
        ps2_byte(8'h1D);                    // W: P2 len
        ps2_byte(8'hE0); ps2_byte(8'h74);   // mui ten phai: P1
        d_step;
        check(uut.u_duel.d2 == 2'd2 && uut.u_duel.h2y == 5'd20 && uut.u_duel.d1 == 2'd0,
              "duel: W A S D turn P2, arrow keys turn P1");

        // An moi: dai them 1
        k = n_eat;
        @(negedge uut.clk_25M);
        uut.u_duel.fx = uut.u_duel.h1x + 6'd1;
        uut.u_duel.fy = uut.u_duel.h1y;
        uut.u_duel.fv = 1'b1;
        tx0 = uut.u_duel.t1x; ty0 = uut.u_duel.t1y;
        d_step;
        d_count(dn1, dn2);
        check(n_eat == k + 1 && uut.u_duel.t1x == tx0 && uut.u_duel.t1y == ty0 && dn1 == 5 && dn2 == 4 &&
              uut.u_duel.fv, "duel: food makes the snake 1 longer, new food");

        // P2 re phai (D) va dam vao mep phai: P1 thang hiep 1
        k = n_big;
        ps2_byte(8'h23);
        for (cn = 0; cn < 20 && !uut.u_duel.rover; cn = cn + 1) d_step;
        capture("frame_duel.txt");
        check(uut.u_duel.rover && uut.u_duel.k2 && !uut.u_duel.k1 && score == 16'h0100 &&
              n_big == k + 1 && state == S_PLAY, "duel: P2 hits the edge, round to P1 (1-0)");

        // Hiep 2 (rut ngan thoi gian nghi)
        @(negedge uut.clk_25M);
        uut.u_duel.wait_t = 7'd1;
        repeat (3) m_frame;
        d_count(dn1, dn2);
        check(uut.level == 4'd2 && !uut.u_duel.rover && !uut.u_duel.k2 && uut.u_duel.h1x == 6'd7 &&
              uut.u_duel.h2x == 6'd32 && dn1 == 4 && dn2 == 4, "duel: round 2 starts from the start positions");
        @(negedge uut.clk_25M);
        uut.u_duel.wait_t = 7'd1;
        repeat (2) m_frame;

        // Ca 2 cung dam mep (P1 len, P2 xuong, cung 7 buoc): hoa
        k = n_die;
        press_key(2);                       // P1 len
        ps2_byte(8'h1B);                    // S: P2 xuong
        @(negedge uut.clk_25M);
        uut.u_duel.fv = 1'b0;               // khong co moi tren duong di
        for (cn = 0; cn < 20 && !uut.u_duel.rover; cn = cn + 1) d_step;
        check(uut.u_duel.k1 && uut.u_duel.k2 && score == 16'h0100 && n_die == k + 1,
              "duel: both crash in the same step: draw, no point");

        // Hiep 3: P1 an 1 moi roi tu can vao than minh
        @(negedge uut.clk_25M);
        uut.u_duel.wait_t = 7'd1;
        repeat (3) m_frame;
        check(uut.level == 4'd3, "duel: round 3");
        @(negedge uut.clk_25M);
        uut.u_duel.wait_t = 7'd0;           // buoc ngay o khung hinh ke tiep
        uut.u_duel.fx = 6'd8; uut.u_duel.fy = 5'd6; uut.u_duel.fv = 1'b1;
        d_step;                             // (8,6): an moi, dai 5
        press_key(3); d_step;               // (8,7)
        press_key(1); d_step;               // (7,7)
        press_key(2); d_step;               // (7,6): than P1
        check(uut.u_duel.rover && uut.u_duel.k1 && !uut.u_duel.k2 && score == 16'h0101,
              "duel: P1 runs into its own body, round to P2 (1-1)");

        // Hiep 4: P1 da 2 hiep, P2 dam mep duoi -> P1 thang tran
        @(negedge uut.clk_25M);
        uut.u_duel.wait_t = 7'd1;
        repeat (3) m_frame;
        @(negedge uut.clk_25M);
        uut.u_duel.wait_t = 7'd0;
        uut.u_duel.w1 = 2'd2;
        k = n_die;
        ps2_byte(8'h1B);                    // S: P2 xuong
        for (cn = 0; cn < 20 && state == S_PLAY; cn = cn + 1) d_step;
        wait_clk(10);
        check(state == S_OVER && score == 16'h0301 && n_die == k + 1, "duel: 3 rounds won ends the match (3-1)");
        check(uut.hi_mem[6] == 16'h0000 && uut.hi_bcd == 16'h0000 && uut.hi_mem[5] == sc5,
              "duel: no high score for a 2-player match");
        capture("frame_duel_over.txt");

        // ---------- Ve menu: diem cao cua ca 6 game ----------
        toggle_sw(2);
        check(state == S_IDLE, "back to the menu");
        repeat (3) wait_frame;
        check(uut.u_sfx.u_bgm.cur_song == 3'd6, "music: menu tune again");
        capture("frame_menu.txt");

        $display("============================================");
        if (errors == 0) $display("ALL TESTS PASSED");
        else             $display("%0d TEST(S) FAILED", errors);
        $display("============================================");
        $finish;
    end

    // Chan thoi gian
    initial begin
        #(64'd10000000000);
        $display("TIMEOUT");
        $finish;
    end

endmodule
