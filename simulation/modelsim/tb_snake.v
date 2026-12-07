`timescale 1ns / 1ps

// =====================================================================
// Testbench he thong cho top "snake" (tu kiem tra, in PASS/FAIL).
//
// De mo phong nhanh:
//  - DEBOUNCE_LIM cua input_controller giam tu 500000 xuong 50 chu ky.
//  - tick_frames cua game_tick bi force = 1: ran di 1 o moi khung hinh
//    (16.8 ms) thay vi 12..30 khung hinh.
// Moi thong so khac (VGA 640x480, LFSR, va cham, diem...) giu nguyen.
//
// Dieu khien tren kit DE2 (nut KEY tich cuc muc thap):
//   KEY[0] = RIGHT, KEY[1] = LEFT, KEY[2] = UP, KEY[3] = DOWN
//   SW[0]  = Start, SW[1] = Pause, SW[2] = Reset game, SW[17] = Reset toan cuc
// =====================================================================
module tb_snake;

    // ================= INPUT =================
    reg CLOCK_50;
    reg [3:0] KEY;
    reg [17:0] SW;

    // ================= OUTPUT =================
    wire VGA_HS, VGA_VS;
    wire VGA_BLANK, VGA_SYNC, VGA_CLK;
    wire [9:0] VGA_R, VGA_G, VGA_B;
    wire [6:0] HEX0, HEX1, HEX2, HEX3;

    // ================= UUT =================
    snake uut (
        .CLOCK_50(CLOCK_50),
        .KEY(KEY),
        .SW(SW),
        .VGA_HS(VGA_HS),
        .VGA_VS(VGA_VS),
        .VGA_BLANK(VGA_BLANK),
        .VGA_SYNC(VGA_SYNC),
        .VGA_CLK(VGA_CLK),
        .VGA_R(VGA_R),
        .VGA_G(VGA_G),
        .VGA_B(VGA_B),
        .HEX0(HEX0),
        .HEX1(HEX1),
        .HEX2(HEX2),
        .HEX3(HEX3)
    );

    defparam uut.u_input.DEBOUNCE_LIM = 20'd50;

    // ================= CLOCK 50MHz =================
    initial begin
        CLOCK_50 = 0;
        forever #10 CLOCK_50 = ~CLOCK_50; // 20ns period
    end

    // ================= HELPERS =================
    localparam S_IDLE = 3'd0, S_PLAY = 3'd2, S_PAUSE = 3'd3, S_GAME_OVER = 3'd4;

    wire [5:0] head_x = uut.body_x[5:0];
    wire [4:0] head_y = uut.body_y[4:0];
    wire [2:0] state  = uut.game_state;

    integer errors = 0;

    task check(input cond, input [8*64-1:0] msg);
        begin
            if (cond) $display("[%0t] PASS  %0s", $time, msg);
            else begin
                $display("[%0t] FAIL  %0s (state=%0d head=(%0d,%0d) score=%0d)",
                         $time, msg, state, head_x, head_y, uut.score_bin);
                errors = errors + 1;
            end
        end
    endtask

    task wait_clk(input integer n);
        begin repeat (n) @(posedge uut.clk_25M); end
    endtask

    // Cho n lan ran di chuyen, roi cho them 2 chu ky de body_x/body_y cap nhat
    task wait_ticks(input integer n);
        begin
            repeat (n) @(posedge uut.tick_pulse);
            wait_clk(2);
        end
    endtask

    // Bam va nha mot nut KEY (giu lau hon thoi gian chong doi)
    task press_key(input integer k);
        begin
            KEY[k] = 1'b0; wait_clk(200);
            KEY[k] = 1'b1; wait_clk(200);
        end
    endtask

    // Gat switch len (lenh Start/Pause/Reset nhan o canh len)
    task sw_on(input integer k);  begin SW[k] = 1'b1; wait_clk(200); end endtask
    task sw_off(input integer k); begin SW[k] = 1'b0; wait_clk(200); end endtask

    // Dat moi ngay o phia truoc dau ran (ghi thang vao thanh ghi cua food_generator)
    task put_food(input [5:0] x, input [4:0] y);
        begin
            @(negedge uut.clk_25M);
            uut.u_food.food_x_reg = x;
            uut.u_food.food_y_reg = y;
        end
    endtask

    // ================= VGA TIMING CHECK =================
    time t_hs_fall, t_hs_rise, t_hs_fall2;
    task check_vga_timing;
        begin
            @(negedge VGA_HS) t_hs_fall  = $time;
            @(posedge VGA_HS) t_hs_rise  = $time;
            @(negedge VGA_HS) t_hs_fall2 = $time;
            check((t_hs_fall2 - t_hs_fall) == 32000, "HSYNC period = 800 px (32 us)");
            check((t_hs_rise  - t_hs_fall) == 3840,  "HSYNC low = 96 px (3.84 us)");
        end
    endtask

    // ================= TEST SCENARIO =================
    initial begin
        KEY = 4'b1111;   // Active LOW
        SW  = 18'b0;

        // ===== RESET (SW[17], active HIGH) =====
        SW[17] = 1'b1;
        #200;
        SW[17] = 1'b0;
        wait_clk(10);
        check(state == S_IDLE, "After reset: state = IDLE");

        check_vga_timing;

        // Tang toc: ran di 1 o moi khung hinh
        force uut.u_game_tick.tick_frames = 6'd1;

        // ===== START GAME =====
        $display("[%0t] START GAME", $time);
        sw_on(0);
        check(state == S_PLAY, "SW[0] up: state = PLAY");
        check(head_x == 22 && head_y == 15, "Snake starts at (22,15)");

        wait_ticks(1);
        check(head_x == 23 && head_y == 15, "Moves RIGHT by default");

        // ===== EAT FOOD =====
        put_food(head_x + 6'd1, head_y);
        wait_ticks(1);
        wait_clk(5);
        check(uut.score_bin == 1, "Ate food: score = 1");
        check(uut.snake_len == 4, "Ate food: length = 4");
        check(HEX0 == 7'b1111001, "HEX0 shows 1");
        wait_clk(100);
        check(uut.food_valid, "New food placed after eating");

        // ===== MOVE UP (KEY[2]) =====
        $display("[%0t] MOVE UP", $time);
        press_key(2);
        wait_ticks(1);
        check(head_y == 14, "KEY[2] = UP: head moves up");

        // ===== 180-DEGREE TURN IS BLOCKED (DOWN while going UP) =====
        press_key(3);
        wait_ticks(1);
        check(head_y == 13, "KEY[3] = DOWN ignored while going UP");

        // ===== MOVE LEFT (KEY[1]) =====
        $display("[%0t] MOVE LEFT", $time);
        press_key(1);
        wait_ticks(1);
        check(head_x == 23 && head_y == 13, "KEY[1] = LEFT: head moves left");

        // ===== PAUSE / RESUME (SW[1]) =====
        $display("[%0t] PAUSE", $time);
        sw_on(1);
        check(state == S_PAUSE, "SW[1] up: state = PAUSE");
        repeat (3) @(posedge VGA_VS);
        check(head_x == 23 && head_y == 13, "Snake does not move while paused");
        sw_off(1);
        sw_on(1);
        check(state == S_PLAY, "SW[1] down-up again: back to PLAY");
        sw_off(1);

        // ===== WALL COLLISION =====
        $display("[%0t] RUN INTO THE LEFT WALL", $time);
        wait (state == S_GAME_OVER);
        wait_clk(2);
        check(head_x == 0, "Game over when the head reaches the left wall");

        // ===== NEW GAME: direction and score are reset =====
        $display("[%0t] NEW GAME", $time);
        sw_off(0);
        sw_on(0);
        check(state == S_PLAY, "SW[0] again: new game starts");
        check(uut.score_bin == 0 && HEX0 == 7'b1000000, "Score reset to 0");
        wait_ticks(2);
        check(head_x == 24 && head_y == 15, "New game moves RIGHT (old direction not kept)");

        // ===== RESET GAME (SW[2]) =====
        sw_on(2);
        check(state == S_IDLE, "SW[2] up: back to IDLE");

        // ===== RESULT =====
        if (errors == 0) $display("[%0t] ALL TESTS PASSED", $time);
        else             $display("[%0t] %0d TEST(S) FAILED", $time, errors);
        $stop;
    end

endmodule
