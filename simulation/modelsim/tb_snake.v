`timescale 1ns / 1ps

module tb_snake;

    // ================= INPUT =================
    reg CLOCK_50;
    reg [3:0] KEY;
    reg [17:0] SW;      // SW[17] = reset (active HIGH), SW[2:0] = dieu khien game

    // ================= OUTPUT =================
    wire VGA_HS;
    wire VGA_VS;
    wire VGA_BLANK;
    wire VGA_SYNC;
    wire VGA_CLK;
    wire [9:0] VGA_R;
    wire [9:0] VGA_G;
    wire [9:0] VGA_B;
    wire [6:0] HEX0;
    wire [6:0] HEX1;
    wire [6:0] HEX2;
    wire [6:0] HEX3;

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

    // ================= CLOCK 50MHz =================
    initial begin
        CLOCK_50 = 0;
        forever #10 CLOCK_50 = ~CLOCK_50; // 20ns period
    end

    // ================= TEST SCENARIO =================
    initial begin
        // Init
        KEY   = 4'b1111;   // Active LOW
        SW    = 18'b0;

        // ===== RESET (SW[17], active HIGH) =====
        #20;
        SW[17] = 1;

        #100;
        SW[17] = 0;

        // Chờ ổn định
        #200;

        // ===== START GAME =====
        $display("[%0t] START GAME", $time);
        SW[0] = 1;
        #200;
        SW[0] = 0;

        // Chờ game chạy
        #2000;

        // ===== MOVE UP =====
        $display("[%0t] MOVE UP", $time);
        KEY[3] = 0;
        #200;
        KEY[3] = 1;

        #2000;

        // ===== MOVE RIGHT =====
        $display("[%0t] MOVE RIGHT", $time);
        KEY[0] = 0;
        #200;
        KEY[0] = 1;

        #2000;

        // ===== MOVE DOWN =====
        $display("[%0t] MOVE DOWN", $time);
        KEY[1] = 0;
        #200;
        KEY[1] = 1;

        #2000;

        // ===== MOVE LEFT =====
        $display("[%0t] MOVE LEFT", $time);
        KEY[2] = 0;
        #200;
        KEY[2] = 1;

        // ===== RUN MORE =====
        #10000;

        $display("[%0t] END SIMULATION", $time);
        $stop;
    end

endmodule