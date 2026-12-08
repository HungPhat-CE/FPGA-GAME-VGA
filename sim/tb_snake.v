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
    wire [15:0] score  = uut.u_engine.score_bcd;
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
    reg [15:0] sc0;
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

        capture("frame_title.txt");

        // ---------- 2. Bat dau ----------
        toggle_sw(0);
        wait (state == S_PLAY);
        wait_clk(5);
        check(hx == 7 && hy == 13 && hdir == R, "start: head (7,13) moving right");
        check(uut.u_engine.tail_x == 4 && score == 16'h0000 && level == 1, "start: tail x=4, score 0, level 1");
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

        $display("============================================");
        if (errors == 0) $display("ALL TESTS PASSED");
        else             $display("%0d TEST(S) FAILED", errors);
        $display("============================================");
        $finish;
    end

    // Chan thoi gian
    initial begin
        #(64'd3000000000);
        $display("TIMEOUT");
        $finish;
    end

endmodule
