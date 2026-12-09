// =====================================================================
// text_chars: noi dung cac dong chu tren man hinh.
// line = so thu tu dong chu (renderer chon theo trang thai va toa do),
// idx  = vi tri ky tu trong dong. Tra ve ma ASCII (dau cach = o trong).
//
// ROM dong bo trong M4K (1024 x 8 bit), ky tu ra tre 1 chu ky so voi
// line/idx. Dia chi = {dong, idx[4:0]}; phan idx 32..39 cua dong 1 (diem
// cao) nam o dong 19. Byte 8'h80..8'h8E la cho chua so thay doi: 4 bit thap
// chon nguon (0-3 diem, 4-7 diem cao, 8 level, 9 toc do, 10-13 diem cao cua
// game o dong menu dang doc, 14 nguoi thang Snake Duel). Byte 8'hC0 + n la dau chon cua dong menu:
// hien '>' khi game n dang duoc chon.
//
// FILE NAY DUOC SINH BOI tools/gen_text_rom.py: sua noi dung o do roi chay
// lai script, khong sua tay. Cac dong chu:
//    1: " SCORE abcd LVl SPDs            HI efgh"
//    2: "MINI GAMES"
//    3: "CE213 - FPGA DE2"
//    4: "PRESS SW0 OR ENTER"
//    5: "@ 1  SNAKE           HI wxyz"
//    6: "@ 2  BRICK BREAKER   HI wxyz"
//    7: "@ 3  METEOR SHOOTER  HI wxyz"
//    8: "@ 7  SNAKE DUEL      2 PLAYER"
//    9: "PAUSED"
//   10: "SW1 OR P TO RESUME"
//   11: "GAME OVER"
//   12: "SCORE abcd"
//   13: "NEW HIGH SCORE!"
//   14: "PRESS SW0 OR ENTER"
//   15: "SW2 OR ESC  MENU"
//   16: "LEVEL UP!"
//   17: "UP DOWN GAME  LEFT RIGHT SPEED"
//   18: "SPEED  < s >"
//   20: "@ 4  PIPE GLIDER     HI wxyz"
//   21: "@ 5  MEMORY CARDS    HI wxyz"
//   22: "@ 6  MAZE ESCAPE     HI wxyz"
//   23: "     ARROWS TURN THE SNAKE"
//   24: "  LEFT RIGHT MOVE   UP LAUNCH"
//   25: "   LEFT RIGHT MOVE   UP FIRE"
//   26: "       UP FLAPS THE WINGS"
//   27: " ARROWS MOVE  SW0 OR ENTER FLIP"
//   28: "  ARROWS MOVE   FIND THE EXIT"
//   29: "    P1 ARROWS     P2 W A S D"
//   30: " P1 WINS b   ROUND l   P2 WINS d"
//   31: "PLAYER v WINS!"
// =====================================================================
module text_chars (
    input  wire        clk,
    input  wire [4:0]  line,
    input  wire [5:0]  idx,
    input  wire [15:0] score_bcd,
    input  wire [15:0] hi_bcd,
    input  wire [95:0] hi_all,     // diem cao 6 game {game 5, ..., game 0}
    input  wire [3:0]  level,
    input  wire [3:0]  speed,
    input  wire [2:0]  game_sel,
    output wire [7:0]  ch
);

(* romstyle = "M4K" *) reg [7:0] mem [0:1023];

integer k;
initial begin
    for (k = 0; k < 1024; k = k + 1)
        mem[k] = 8'h20;
    mem[33] = 8'h53; // line  1,  1: 'S'
    mem[34] = 8'h43; // line  1,  2: 'C'
    mem[35] = 8'h4F; // line  1,  3: 'O'
    mem[36] = 8'h52; // line  1,  4: 'R'
    mem[37] = 8'h45; // line  1,  5: 'E'
    mem[39] = 8'h80; // line  1,  7: score_bcd[15:12]
    mem[40] = 8'h81; // line  1,  8: score_bcd[11:8]
    mem[41] = 8'h82; // line  1,  9: score_bcd[7:4]
    mem[42] = 8'h83; // line  1, 10: score_bcd[3:0]
    mem[44] = 8'h4C; // line  1, 12: 'L'
    mem[45] = 8'h56; // line  1, 13: 'V'
    mem[46] = 8'h88; // line  1, 14: level
    mem[48] = 8'h53; // line  1, 16: 'S'
    mem[49] = 8'h50; // line  1, 17: 'P'
    mem[50] = 8'h44; // line  1, 18: 'D'
    mem[51] = 8'h89; // line  1, 19: speed
    mem[64] = 8'h4D; // line  2,  0: 'M'
    mem[65] = 8'h49; // line  2,  1: 'I'
    mem[66] = 8'h4E; // line  2,  2: 'N'
    mem[67] = 8'h49; // line  2,  3: 'I'
    mem[69] = 8'h47; // line  2,  5: 'G'
    mem[70] = 8'h41; // line  2,  6: 'A'
    mem[71] = 8'h4D; // line  2,  7: 'M'
    mem[72] = 8'h45; // line  2,  8: 'E'
    mem[73] = 8'h53; // line  2,  9: 'S'
    mem[96] = 8'h43; // line  3,  0: 'C'
    mem[97] = 8'h45; // line  3,  1: 'E'
    mem[98] = 8'h32; // line  3,  2: '2'
    mem[99] = 8'h31; // line  3,  3: '1'
    mem[100] = 8'h33; // line  3,  4: '3'
    mem[102] = 8'h2D; // line  3,  6: '-'
    mem[104] = 8'h46; // line  3,  8: 'F'
    mem[105] = 8'h50; // line  3,  9: 'P'
    mem[106] = 8'h47; // line  3, 10: 'G'
    mem[107] = 8'h41; // line  3, 11: 'A'
    mem[109] = 8'h44; // line  3, 13: 'D'
    mem[110] = 8'h45; // line  3, 14: 'E'
    mem[111] = 8'h32; // line  3, 15: '2'
    mem[128] = 8'h50; // line  4,  0: 'P'
    mem[129] = 8'h52; // line  4,  1: 'R'
    mem[130] = 8'h45; // line  4,  2: 'E'
    mem[131] = 8'h53; // line  4,  3: 'S'
    mem[132] = 8'h53; // line  4,  4: 'S'
    mem[134] = 8'h53; // line  4,  6: 'S'
    mem[135] = 8'h57; // line  4,  7: 'W'
    mem[136] = 8'h30; // line  4,  8: '0'
    mem[138] = 8'h4F; // line  4, 10: 'O'
    mem[139] = 8'h52; // line  4, 11: 'R'
    mem[141] = 8'h45; // line  4, 13: 'E'
    mem[142] = 8'h4E; // line  4, 14: 'N'
    mem[143] = 8'h54; // line  4, 15: 'T'
    mem[144] = 8'h45; // line  4, 16: 'E'
    mem[145] = 8'h52; // line  4, 17: 'R'
    mem[160] = 8'hC0; // line  5,  0: dau chon game 0
    mem[162] = 8'h31; // line  5,  2: '1'
    mem[165] = 8'h53; // line  5,  5: 'S'
    mem[166] = 8'h4E; // line  5,  6: 'N'
    mem[167] = 8'h41; // line  5,  7: 'A'
    mem[168] = 8'h4B; // line  5,  8: 'K'
    mem[169] = 8'h45; // line  5,  9: 'E'
    mem[181] = 8'h48; // line  5, 21: 'H'
    mem[182] = 8'h49; // line  5, 22: 'I'
    mem[184] = 8'h8A; // line  5, 24: menu hi[15:12]
    mem[185] = 8'h8B; // line  5, 25: menu hi[11:8]
    mem[186] = 8'h8C; // line  5, 26: menu hi[7:4]
    mem[187] = 8'h8D; // line  5, 27: menu hi[3:0]
    mem[192] = 8'hC1; // line  6,  0: dau chon game 1
    mem[194] = 8'h32; // line  6,  2: '2'
    mem[197] = 8'h42; // line  6,  5: 'B'
    mem[198] = 8'h52; // line  6,  6: 'R'
    mem[199] = 8'h49; // line  6,  7: 'I'
    mem[200] = 8'h43; // line  6,  8: 'C'
    mem[201] = 8'h4B; // line  6,  9: 'K'
    mem[203] = 8'h42; // line  6, 11: 'B'
    mem[204] = 8'h52; // line  6, 12: 'R'
    mem[205] = 8'h45; // line  6, 13: 'E'
    mem[206] = 8'h41; // line  6, 14: 'A'
    mem[207] = 8'h4B; // line  6, 15: 'K'
    mem[208] = 8'h45; // line  6, 16: 'E'
    mem[209] = 8'h52; // line  6, 17: 'R'
    mem[213] = 8'h48; // line  6, 21: 'H'
    mem[214] = 8'h49; // line  6, 22: 'I'
    mem[216] = 8'h8A; // line  6, 24: menu hi[15:12]
    mem[217] = 8'h8B; // line  6, 25: menu hi[11:8]
    mem[218] = 8'h8C; // line  6, 26: menu hi[7:4]
    mem[219] = 8'h8D; // line  6, 27: menu hi[3:0]
    mem[224] = 8'hC2; // line  7,  0: dau chon game 2
    mem[226] = 8'h33; // line  7,  2: '3'
    mem[229] = 8'h4D; // line  7,  5: 'M'
    mem[230] = 8'h45; // line  7,  6: 'E'
    mem[231] = 8'h54; // line  7,  7: 'T'
    mem[232] = 8'h45; // line  7,  8: 'E'
    mem[233] = 8'h4F; // line  7,  9: 'O'
    mem[234] = 8'h52; // line  7, 10: 'R'
    mem[236] = 8'h53; // line  7, 12: 'S'
    mem[237] = 8'h48; // line  7, 13: 'H'
    mem[238] = 8'h4F; // line  7, 14: 'O'
    mem[239] = 8'h4F; // line  7, 15: 'O'
    mem[240] = 8'h54; // line  7, 16: 'T'
    mem[241] = 8'h45; // line  7, 17: 'E'
    mem[242] = 8'h52; // line  7, 18: 'R'
    mem[245] = 8'h48; // line  7, 21: 'H'
    mem[246] = 8'h49; // line  7, 22: 'I'
    mem[248] = 8'h8A; // line  7, 24: menu hi[15:12]
    mem[249] = 8'h8B; // line  7, 25: menu hi[11:8]
    mem[250] = 8'h8C; // line  7, 26: menu hi[7:4]
    mem[251] = 8'h8D; // line  7, 27: menu hi[3:0]
    mem[256] = 8'hC6; // line  8,  0: dau chon game 6
    mem[258] = 8'h37; // line  8,  2: '7'
    mem[261] = 8'h53; // line  8,  5: 'S'
    mem[262] = 8'h4E; // line  8,  6: 'N'
    mem[263] = 8'h41; // line  8,  7: 'A'
    mem[264] = 8'h4B; // line  8,  8: 'K'
    mem[265] = 8'h45; // line  8,  9: 'E'
    mem[267] = 8'h44; // line  8, 11: 'D'
    mem[268] = 8'h55; // line  8, 12: 'U'
    mem[269] = 8'h45; // line  8, 13: 'E'
    mem[270] = 8'h4C; // line  8, 14: 'L'
    mem[277] = 8'h32; // line  8, 21: '2'
    mem[279] = 8'h50; // line  8, 23: 'P'
    mem[280] = 8'h4C; // line  8, 24: 'L'
    mem[281] = 8'h41; // line  8, 25: 'A'
    mem[282] = 8'h59; // line  8, 26: 'Y'
    mem[283] = 8'h45; // line  8, 27: 'E'
    mem[284] = 8'h52; // line  8, 28: 'R'
    mem[288] = 8'h50; // line  9,  0: 'P'
    mem[289] = 8'h41; // line  9,  1: 'A'
    mem[290] = 8'h55; // line  9,  2: 'U'
    mem[291] = 8'h53; // line  9,  3: 'S'
    mem[292] = 8'h45; // line  9,  4: 'E'
    mem[293] = 8'h44; // line  9,  5: 'D'
    mem[320] = 8'h53; // line 10,  0: 'S'
    mem[321] = 8'h57; // line 10,  1: 'W'
    mem[322] = 8'h31; // line 10,  2: '1'
    mem[324] = 8'h4F; // line 10,  4: 'O'
    mem[325] = 8'h52; // line 10,  5: 'R'
    mem[327] = 8'h50; // line 10,  7: 'P'
    mem[329] = 8'h54; // line 10,  9: 'T'
    mem[330] = 8'h4F; // line 10, 10: 'O'
    mem[332] = 8'h52; // line 10, 12: 'R'
    mem[333] = 8'h45; // line 10, 13: 'E'
    mem[334] = 8'h53; // line 10, 14: 'S'
    mem[335] = 8'h55; // line 10, 15: 'U'
    mem[336] = 8'h4D; // line 10, 16: 'M'
    mem[337] = 8'h45; // line 10, 17: 'E'
    mem[352] = 8'h47; // line 11,  0: 'G'
    mem[353] = 8'h41; // line 11,  1: 'A'
    mem[354] = 8'h4D; // line 11,  2: 'M'
    mem[355] = 8'h45; // line 11,  3: 'E'
    mem[357] = 8'h4F; // line 11,  5: 'O'
    mem[358] = 8'h56; // line 11,  6: 'V'
    mem[359] = 8'h45; // line 11,  7: 'E'
    mem[360] = 8'h52; // line 11,  8: 'R'
    mem[384] = 8'h53; // line 12,  0: 'S'
    mem[385] = 8'h43; // line 12,  1: 'C'
    mem[386] = 8'h4F; // line 12,  2: 'O'
    mem[387] = 8'h52; // line 12,  3: 'R'
    mem[388] = 8'h45; // line 12,  4: 'E'
    mem[390] = 8'h80; // line 12,  6: score_bcd[15:12]
    mem[391] = 8'h81; // line 12,  7: score_bcd[11:8]
    mem[392] = 8'h82; // line 12,  8: score_bcd[7:4]
    mem[393] = 8'h83; // line 12,  9: score_bcd[3:0]
    mem[416] = 8'h4E; // line 13,  0: 'N'
    mem[417] = 8'h45; // line 13,  1: 'E'
    mem[418] = 8'h57; // line 13,  2: 'W'
    mem[420] = 8'h48; // line 13,  4: 'H'
    mem[421] = 8'h49; // line 13,  5: 'I'
    mem[422] = 8'h47; // line 13,  6: 'G'
    mem[423] = 8'h48; // line 13,  7: 'H'
    mem[425] = 8'h53; // line 13,  9: 'S'
    mem[426] = 8'h43; // line 13, 10: 'C'
    mem[427] = 8'h4F; // line 13, 11: 'O'
    mem[428] = 8'h52; // line 13, 12: 'R'
    mem[429] = 8'h45; // line 13, 13: 'E'
    mem[430] = 8'h21; // line 13, 14: '!'
    mem[448] = 8'h50; // line 14,  0: 'P'
    mem[449] = 8'h52; // line 14,  1: 'R'
    mem[450] = 8'h45; // line 14,  2: 'E'
    mem[451] = 8'h53; // line 14,  3: 'S'
    mem[452] = 8'h53; // line 14,  4: 'S'
    mem[454] = 8'h53; // line 14,  6: 'S'
    mem[455] = 8'h57; // line 14,  7: 'W'
    mem[456] = 8'h30; // line 14,  8: '0'
    mem[458] = 8'h4F; // line 14, 10: 'O'
    mem[459] = 8'h52; // line 14, 11: 'R'
    mem[461] = 8'h45; // line 14, 13: 'E'
    mem[462] = 8'h4E; // line 14, 14: 'N'
    mem[463] = 8'h54; // line 14, 15: 'T'
    mem[464] = 8'h45; // line 14, 16: 'E'
    mem[465] = 8'h52; // line 14, 17: 'R'
    mem[480] = 8'h53; // line 15,  0: 'S'
    mem[481] = 8'h57; // line 15,  1: 'W'
    mem[482] = 8'h32; // line 15,  2: '2'
    mem[484] = 8'h4F; // line 15,  4: 'O'
    mem[485] = 8'h52; // line 15,  5: 'R'
    mem[487] = 8'h45; // line 15,  7: 'E'
    mem[488] = 8'h53; // line 15,  8: 'S'
    mem[489] = 8'h43; // line 15,  9: 'C'
    mem[492] = 8'h4D; // line 15, 12: 'M'
    mem[493] = 8'h45; // line 15, 13: 'E'
    mem[494] = 8'h4E; // line 15, 14: 'N'
    mem[495] = 8'h55; // line 15, 15: 'U'
    mem[512] = 8'h4C; // line 16,  0: 'L'
    mem[513] = 8'h45; // line 16,  1: 'E'
    mem[514] = 8'h56; // line 16,  2: 'V'
    mem[515] = 8'h45; // line 16,  3: 'E'
    mem[516] = 8'h4C; // line 16,  4: 'L'
    mem[518] = 8'h55; // line 16,  6: 'U'
    mem[519] = 8'h50; // line 16,  7: 'P'
    mem[520] = 8'h21; // line 16,  8: '!'
    mem[544] = 8'h55; // line 17,  0: 'U'
    mem[545] = 8'h50; // line 17,  1: 'P'
    mem[547] = 8'h44; // line 17,  3: 'D'
    mem[548] = 8'h4F; // line 17,  4: 'O'
    mem[549] = 8'h57; // line 17,  5: 'W'
    mem[550] = 8'h4E; // line 17,  6: 'N'
    mem[552] = 8'h47; // line 17,  8: 'G'
    mem[553] = 8'h41; // line 17,  9: 'A'
    mem[554] = 8'h4D; // line 17, 10: 'M'
    mem[555] = 8'h45; // line 17, 11: 'E'
    mem[558] = 8'h4C; // line 17, 14: 'L'
    mem[559] = 8'h45; // line 17, 15: 'E'
    mem[560] = 8'h46; // line 17, 16: 'F'
    mem[561] = 8'h54; // line 17, 17: 'T'
    mem[563] = 8'h52; // line 17, 19: 'R'
    mem[564] = 8'h49; // line 17, 20: 'I'
    mem[565] = 8'h47; // line 17, 21: 'G'
    mem[566] = 8'h48; // line 17, 22: 'H'
    mem[567] = 8'h54; // line 17, 23: 'T'
    mem[569] = 8'h53; // line 17, 25: 'S'
    mem[570] = 8'h50; // line 17, 26: 'P'
    mem[571] = 8'h45; // line 17, 27: 'E'
    mem[572] = 8'h45; // line 17, 28: 'E'
    mem[573] = 8'h44; // line 17, 29: 'D'
    mem[576] = 8'h53; // line 18,  0: 'S'
    mem[577] = 8'h50; // line 18,  1: 'P'
    mem[578] = 8'h45; // line 18,  2: 'E'
    mem[579] = 8'h45; // line 18,  3: 'E'
    mem[580] = 8'h44; // line 18,  4: 'D'
    mem[583] = 8'h3C; // line 18,  7: '<'
    mem[585] = 8'h89; // line 18,  9: speed
    mem[587] = 8'h3E; // line 18, 11: '>'
    mem[608] = 8'h48; // line  1, 32: 'H'
    mem[609] = 8'h49; // line  1, 33: 'I'
    mem[611] = 8'h84; // line  1, 35: hi_bcd[15:12]
    mem[612] = 8'h85; // line  1, 36: hi_bcd[11:8]
    mem[613] = 8'h86; // line  1, 37: hi_bcd[7:4]
    mem[614] = 8'h87; // line  1, 38: hi_bcd[3:0]
    mem[640] = 8'hC3; // line 20,  0: dau chon game 3
    mem[642] = 8'h34; // line 20,  2: '4'
    mem[645] = 8'h50; // line 20,  5: 'P'
    mem[646] = 8'h49; // line 20,  6: 'I'
    mem[647] = 8'h50; // line 20,  7: 'P'
    mem[648] = 8'h45; // line 20,  8: 'E'
    mem[650] = 8'h47; // line 20, 10: 'G'
    mem[651] = 8'h4C; // line 20, 11: 'L'
    mem[652] = 8'h49; // line 20, 12: 'I'
    mem[653] = 8'h44; // line 20, 13: 'D'
    mem[654] = 8'h45; // line 20, 14: 'E'
    mem[655] = 8'h52; // line 20, 15: 'R'
    mem[661] = 8'h48; // line 20, 21: 'H'
    mem[662] = 8'h49; // line 20, 22: 'I'
    mem[664] = 8'h8A; // line 20, 24: menu hi[15:12]
    mem[665] = 8'h8B; // line 20, 25: menu hi[11:8]
    mem[666] = 8'h8C; // line 20, 26: menu hi[7:4]
    mem[667] = 8'h8D; // line 20, 27: menu hi[3:0]
    mem[672] = 8'hC4; // line 21,  0: dau chon game 4
    mem[674] = 8'h35; // line 21,  2: '5'
    mem[677] = 8'h4D; // line 21,  5: 'M'
    mem[678] = 8'h45; // line 21,  6: 'E'
    mem[679] = 8'h4D; // line 21,  7: 'M'
    mem[680] = 8'h4F; // line 21,  8: 'O'
    mem[681] = 8'h52; // line 21,  9: 'R'
    mem[682] = 8'h59; // line 21, 10: 'Y'
    mem[684] = 8'h43; // line 21, 12: 'C'
    mem[685] = 8'h41; // line 21, 13: 'A'
    mem[686] = 8'h52; // line 21, 14: 'R'
    mem[687] = 8'h44; // line 21, 15: 'D'
    mem[688] = 8'h53; // line 21, 16: 'S'
    mem[693] = 8'h48; // line 21, 21: 'H'
    mem[694] = 8'h49; // line 21, 22: 'I'
    mem[696] = 8'h8A; // line 21, 24: menu hi[15:12]
    mem[697] = 8'h8B; // line 21, 25: menu hi[11:8]
    mem[698] = 8'h8C; // line 21, 26: menu hi[7:4]
    mem[699] = 8'h8D; // line 21, 27: menu hi[3:0]
    mem[704] = 8'hC5; // line 22,  0: dau chon game 5
    mem[706] = 8'h36; // line 22,  2: '6'
    mem[709] = 8'h4D; // line 22,  5: 'M'
    mem[710] = 8'h41; // line 22,  6: 'A'
    mem[711] = 8'h5A; // line 22,  7: 'Z'
    mem[712] = 8'h45; // line 22,  8: 'E'
    mem[714] = 8'h45; // line 22, 10: 'E'
    mem[715] = 8'h53; // line 22, 11: 'S'
    mem[716] = 8'h43; // line 22, 12: 'C'
    mem[717] = 8'h41; // line 22, 13: 'A'
    mem[718] = 8'h50; // line 22, 14: 'P'
    mem[719] = 8'h45; // line 22, 15: 'E'
    mem[725] = 8'h48; // line 22, 21: 'H'
    mem[726] = 8'h49; // line 22, 22: 'I'
    mem[728] = 8'h8A; // line 22, 24: menu hi[15:12]
    mem[729] = 8'h8B; // line 22, 25: menu hi[11:8]
    mem[730] = 8'h8C; // line 22, 26: menu hi[7:4]
    mem[731] = 8'h8D; // line 22, 27: menu hi[3:0]
    mem[741] = 8'h41; // line 23,  5: 'A'
    mem[742] = 8'h52; // line 23,  6: 'R'
    mem[743] = 8'h52; // line 23,  7: 'R'
    mem[744] = 8'h4F; // line 23,  8: 'O'
    mem[745] = 8'h57; // line 23,  9: 'W'
    mem[746] = 8'h53; // line 23, 10: 'S'
    mem[748] = 8'h54; // line 23, 12: 'T'
    mem[749] = 8'h55; // line 23, 13: 'U'
    mem[750] = 8'h52; // line 23, 14: 'R'
    mem[751] = 8'h4E; // line 23, 15: 'N'
    mem[753] = 8'h54; // line 23, 17: 'T'
    mem[754] = 8'h48; // line 23, 18: 'H'
    mem[755] = 8'h45; // line 23, 19: 'E'
    mem[757] = 8'h53; // line 23, 21: 'S'
    mem[758] = 8'h4E; // line 23, 22: 'N'
    mem[759] = 8'h41; // line 23, 23: 'A'
    mem[760] = 8'h4B; // line 23, 24: 'K'
    mem[761] = 8'h45; // line 23, 25: 'E'
    mem[770] = 8'h4C; // line 24,  2: 'L'
    mem[771] = 8'h45; // line 24,  3: 'E'
    mem[772] = 8'h46; // line 24,  4: 'F'
    mem[773] = 8'h54; // line 24,  5: 'T'
    mem[775] = 8'h52; // line 24,  7: 'R'
    mem[776] = 8'h49; // line 24,  8: 'I'
    mem[777] = 8'h47; // line 24,  9: 'G'
    mem[778] = 8'h48; // line 24, 10: 'H'
    mem[779] = 8'h54; // line 24, 11: 'T'
    mem[781] = 8'h4D; // line 24, 13: 'M'
    mem[782] = 8'h4F; // line 24, 14: 'O'
    mem[783] = 8'h56; // line 24, 15: 'V'
    mem[784] = 8'h45; // line 24, 16: 'E'
    mem[788] = 8'h55; // line 24, 20: 'U'
    mem[789] = 8'h50; // line 24, 21: 'P'
    mem[791] = 8'h4C; // line 24, 23: 'L'
    mem[792] = 8'h41; // line 24, 24: 'A'
    mem[793] = 8'h55; // line 24, 25: 'U'
    mem[794] = 8'h4E; // line 24, 26: 'N'
    mem[795] = 8'h43; // line 24, 27: 'C'
    mem[796] = 8'h48; // line 24, 28: 'H'
    mem[803] = 8'h4C; // line 25,  3: 'L'
    mem[804] = 8'h45; // line 25,  4: 'E'
    mem[805] = 8'h46; // line 25,  5: 'F'
    mem[806] = 8'h54; // line 25,  6: 'T'
    mem[808] = 8'h52; // line 25,  8: 'R'
    mem[809] = 8'h49; // line 25,  9: 'I'
    mem[810] = 8'h47; // line 25, 10: 'G'
    mem[811] = 8'h48; // line 25, 11: 'H'
    mem[812] = 8'h54; // line 25, 12: 'T'
    mem[814] = 8'h4D; // line 25, 14: 'M'
    mem[815] = 8'h4F; // line 25, 15: 'O'
    mem[816] = 8'h56; // line 25, 16: 'V'
    mem[817] = 8'h45; // line 25, 17: 'E'
    mem[821] = 8'h55; // line 25, 21: 'U'
    mem[822] = 8'h50; // line 25, 22: 'P'
    mem[824] = 8'h46; // line 25, 24: 'F'
    mem[825] = 8'h49; // line 25, 25: 'I'
    mem[826] = 8'h52; // line 25, 26: 'R'
    mem[827] = 8'h45; // line 25, 27: 'E'
    mem[839] = 8'h55; // line 26,  7: 'U'
    mem[840] = 8'h50; // line 26,  8: 'P'
    mem[842] = 8'h46; // line 26, 10: 'F'
    mem[843] = 8'h4C; // line 26, 11: 'L'
    mem[844] = 8'h41; // line 26, 12: 'A'
    mem[845] = 8'h50; // line 26, 13: 'P'
    mem[846] = 8'h53; // line 26, 14: 'S'
    mem[848] = 8'h54; // line 26, 16: 'T'
    mem[849] = 8'h48; // line 26, 17: 'H'
    mem[850] = 8'h45; // line 26, 18: 'E'
    mem[852] = 8'h57; // line 26, 20: 'W'
    mem[853] = 8'h49; // line 26, 21: 'I'
    mem[854] = 8'h4E; // line 26, 22: 'N'
    mem[855] = 8'h47; // line 26, 23: 'G'
    mem[856] = 8'h53; // line 26, 24: 'S'
    mem[865] = 8'h41; // line 27,  1: 'A'
    mem[866] = 8'h52; // line 27,  2: 'R'
    mem[867] = 8'h52; // line 27,  3: 'R'
    mem[868] = 8'h4F; // line 27,  4: 'O'
    mem[869] = 8'h57; // line 27,  5: 'W'
    mem[870] = 8'h53; // line 27,  6: 'S'
    mem[872] = 8'h4D; // line 27,  8: 'M'
    mem[873] = 8'h4F; // line 27,  9: 'O'
    mem[874] = 8'h56; // line 27, 10: 'V'
    mem[875] = 8'h45; // line 27, 11: 'E'
    mem[878] = 8'h53; // line 27, 14: 'S'
    mem[879] = 8'h57; // line 27, 15: 'W'
    mem[880] = 8'h30; // line 27, 16: '0'
    mem[882] = 8'h4F; // line 27, 18: 'O'
    mem[883] = 8'h52; // line 27, 19: 'R'
    mem[885] = 8'h45; // line 27, 21: 'E'
    mem[886] = 8'h4E; // line 27, 22: 'N'
    mem[887] = 8'h54; // line 27, 23: 'T'
    mem[888] = 8'h45; // line 27, 24: 'E'
    mem[889] = 8'h52; // line 27, 25: 'R'
    mem[891] = 8'h46; // line 27, 27: 'F'
    mem[892] = 8'h4C; // line 27, 28: 'L'
    mem[893] = 8'h49; // line 27, 29: 'I'
    mem[894] = 8'h50; // line 27, 30: 'P'
    mem[898] = 8'h41; // line 28,  2: 'A'
    mem[899] = 8'h52; // line 28,  3: 'R'
    mem[900] = 8'h52; // line 28,  4: 'R'
    mem[901] = 8'h4F; // line 28,  5: 'O'
    mem[902] = 8'h57; // line 28,  6: 'W'
    mem[903] = 8'h53; // line 28,  7: 'S'
    mem[905] = 8'h4D; // line 28,  9: 'M'
    mem[906] = 8'h4F; // line 28, 10: 'O'
    mem[907] = 8'h56; // line 28, 11: 'V'
    mem[908] = 8'h45; // line 28, 12: 'E'
    mem[912] = 8'h46; // line 28, 16: 'F'
    mem[913] = 8'h49; // line 28, 17: 'I'
    mem[914] = 8'h4E; // line 28, 18: 'N'
    mem[915] = 8'h44; // line 28, 19: 'D'
    mem[917] = 8'h54; // line 28, 21: 'T'
    mem[918] = 8'h48; // line 28, 22: 'H'
    mem[919] = 8'h45; // line 28, 23: 'E'
    mem[921] = 8'h45; // line 28, 25: 'E'
    mem[922] = 8'h58; // line 28, 26: 'X'
    mem[923] = 8'h49; // line 28, 27: 'I'
    mem[924] = 8'h54; // line 28, 28: 'T'
    mem[932] = 8'h50; // line 29,  4: 'P'
    mem[933] = 8'h31; // line 29,  5: '1'
    mem[935] = 8'h41; // line 29,  7: 'A'
    mem[936] = 8'h52; // line 29,  8: 'R'
    mem[937] = 8'h52; // line 29,  9: 'R'
    mem[938] = 8'h4F; // line 29, 10: 'O'
    mem[939] = 8'h57; // line 29, 11: 'W'
    mem[940] = 8'h53; // line 29, 12: 'S'
    mem[946] = 8'h50; // line 29, 18: 'P'
    mem[947] = 8'h32; // line 29, 19: '2'
    mem[949] = 8'h57; // line 29, 21: 'W'
    mem[951] = 8'h41; // line 29, 23: 'A'
    mem[953] = 8'h53; // line 29, 25: 'S'
    mem[955] = 8'h44; // line 29, 27: 'D'
    mem[961] = 8'h50; // line 30,  1: 'P'
    mem[962] = 8'h31; // line 30,  2: '1'
    mem[964] = 8'h57; // line 30,  4: 'W'
    mem[965] = 8'h49; // line 30,  5: 'I'
    mem[966] = 8'h4E; // line 30,  6: 'N'
    mem[967] = 8'h53; // line 30,  7: 'S'
    mem[969] = 8'h81; // line 30,  9: score_bcd[11:8]
    mem[973] = 8'h52; // line 30, 13: 'R'
    mem[974] = 8'h4F; // line 30, 14: 'O'
    mem[975] = 8'h55; // line 30, 15: 'U'
    mem[976] = 8'h4E; // line 30, 16: 'N'
    mem[977] = 8'h44; // line 30, 17: 'D'
    mem[979] = 8'h88; // line 30, 19: level
    mem[983] = 8'h50; // line 30, 23: 'P'
    mem[984] = 8'h32; // line 30, 24: '2'
    mem[986] = 8'h57; // line 30, 26: 'W'
    mem[987] = 8'h49; // line 30, 27: 'I'
    mem[988] = 8'h4E; // line 30, 28: 'N'
    mem[989] = 8'h53; // line 30, 29: 'S'
    mem[991] = 8'h83; // line 30, 31: score_bcd[3:0]
    mem[992] = 8'h50; // line 31,  0: 'P'
    mem[993] = 8'h4C; // line 31,  1: 'L'
    mem[994] = 8'h41; // line 31,  2: 'A'
    mem[995] = 8'h59; // line 31,  3: 'Y'
    mem[996] = 8'h45; // line 31,  4: 'E'
    mem[997] = 8'h52; // line 31,  5: 'R'
    mem[999] = 8'h8E; // line 31,  7: duel winner
    mem[1001] = 8'h57; // line 31,  9: 'W'
    mem[1002] = 8'h49; // line 31, 10: 'I'
    mem[1003] = 8'h4E; // line 31, 11: 'N'
    mem[1004] = 8'h53; // line 31, 12: 'S'
    mem[1005] = 8'h21; // line 31, 13: '!'
end

wire [4:0] aline = (line == 5'd1 && idx[5]) ? 5'd19 : line;
wire [9:0] addr  = {aline, idx[4:0]};

reg [7:0] q;
reg [4:0] qline;                // dong cua ky tu q
always @(posedge clk) begin
    q     <= mem[addr];
    qline <= line;
end

// Dong menu -> game: 5, 6, 7 -> 0, 1, 2; 20, 21, 22 -> 3, 4, 5
reg [15:0] mhi;
always @(*) begin
    case (qline)
        5'd5:    mhi = hi_all[15:0];
        5'd6:    mhi = hi_all[31:16];
        5'd7:    mhi = hi_all[47:32];
        5'd20:   mhi = hi_all[63:48];
        5'd21:   mhi = hi_all[79:64];
        default: mhi = hi_all[95:80];
    endcase
end

// Cho chua so: lay chu so tu diem / diem cao / level / toc do
reg [3:0] dig;
always @(*) begin
    case (q[3:0])
        4'd0: dig = score_bcd[15:12];
        4'd1: dig = score_bcd[11:8];
        4'd2: dig = score_bcd[7:4];
        4'd3: dig = score_bcd[3:0];
        4'd4: dig = hi_bcd[15:12];
        4'd5: dig = hi_bcd[11:8];
        4'd6: dig = hi_bcd[7:4];
        4'd7: dig = hi_bcd[3:0];
        4'd8: dig = level;
        4'd9: dig = speed;
        4'd10: dig = mhi[15:12];
        4'd11: dig = mhi[11:8];
        4'd12: dig = mhi[7:4];
        4'd13: dig = mhi[3:0];
        // Snake Duel: score = {0, P1 thang, 0, P2 thang}
        4'd14: dig = (score_bcd[11:8] > score_bcd[3:0]) ? 4'd1 : 4'd2;
        default: dig = 4'd0;
    endcase
end
assign ch = !q[7] ? q :
            q[6]  ? ((q[2:0] == game_sel) ? 8'h3E : 8'h20) :
                    {4'h3, dig};

endmodule
