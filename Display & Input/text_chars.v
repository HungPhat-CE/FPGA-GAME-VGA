// =====================================================================
// text_chars: noi dung cac dong chu tren man hinh.
// line = so thu tu dong chu (renderer chon theo trang thai va toa do),
// idx  = vi tri ky tu trong dong. Tra ve ma ASCII (dau cach = o trong).
//
// ROM dong bo trong M4K (1024 x 8 bit), ky tu ra tre 1 chu ky so voi
// line/idx. Dia chi = {dong, idx[4:0]}; phan idx 32..39 cua dong 1 (diem
// cao) nam o dong 19. Byte >= 8'h80 la cho chua so thay doi: 4 bit thap
// chon nguon (0-3 diem, 4-7 diem cao, 8 level, 9 toc do).
// File nay duoc sinh tu dong bang script; cac dong chu:
//    1: " SCORE abcd LVl SPDs            HI efgh"
//    2: "SNAKE"
//    3: "CE213 - FPGA DE2"
//    4: "PRESS SW0 OR ENTER"
//    5: "MOVE   KEY0-3 ARROWS WASD"
//    6: "PAUSE  SW1 OR P"
//    7: "MENU   SW2 OR ESC"
//    8: "HI efgh"
//    9: "PAUSED"
//   10: "SW1 OR P TO RESUME"
//   11: "GAME OVER"
//   12: "SCORE abcd"
//   13: "NEW HIGH SCORE!"
//   14: "PRESS SW0 OR ENTER"
//   15: "SW2 OR ESC  MENU"
//   16: "LEVEL UP!"
//   17: "SPEED  UP / DOWN"
//   18: "SPEED  < s >"
// =====================================================================
module text_chars (
    input  wire        clk,
    input  wire [4:0]  line,
    input  wire [5:0]  idx,
    input  wire [15:0] score_bcd,
    input  wire [15:0] hi_bcd,
    input  wire [3:0]  level,
    input  wire [3:0]  speed,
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
    mem[64] = 8'h53; // line  2,  0: 'S'
    mem[65] = 8'h4E; // line  2,  1: 'N'
    mem[66] = 8'h41; // line  2,  2: 'A'
    mem[67] = 8'h4B; // line  2,  3: 'K'
    mem[68] = 8'h45; // line  2,  4: 'E'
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
    mem[160] = 8'h4D; // line  5,  0: 'M'
    mem[161] = 8'h4F; // line  5,  1: 'O'
    mem[162] = 8'h56; // line  5,  2: 'V'
    mem[163] = 8'h45; // line  5,  3: 'E'
    mem[167] = 8'h4B; // line  5,  7: 'K'
    mem[168] = 8'h45; // line  5,  8: 'E'
    mem[169] = 8'h59; // line  5,  9: 'Y'
    mem[170] = 8'h30; // line  5, 10: '0'
    mem[171] = 8'h2D; // line  5, 11: '-'
    mem[172] = 8'h33; // line  5, 12: '3'
    mem[174] = 8'h41; // line  5, 14: 'A'
    mem[175] = 8'h52; // line  5, 15: 'R'
    mem[176] = 8'h52; // line  5, 16: 'R'
    mem[177] = 8'h4F; // line  5, 17: 'O'
    mem[178] = 8'h57; // line  5, 18: 'W'
    mem[179] = 8'h53; // line  5, 19: 'S'
    mem[181] = 8'h57; // line  5, 21: 'W'
    mem[182] = 8'h41; // line  5, 22: 'A'
    mem[183] = 8'h53; // line  5, 23: 'S'
    mem[184] = 8'h44; // line  5, 24: 'D'
    mem[192] = 8'h50; // line  6,  0: 'P'
    mem[193] = 8'h41; // line  6,  1: 'A'
    mem[194] = 8'h55; // line  6,  2: 'U'
    mem[195] = 8'h53; // line  6,  3: 'S'
    mem[196] = 8'h45; // line  6,  4: 'E'
    mem[199] = 8'h53; // line  6,  7: 'S'
    mem[200] = 8'h57; // line  6,  8: 'W'
    mem[201] = 8'h31; // line  6,  9: '1'
    mem[203] = 8'h4F; // line  6, 11: 'O'
    mem[204] = 8'h52; // line  6, 12: 'R'
    mem[206] = 8'h50; // line  6, 14: 'P'
    mem[224] = 8'h4D; // line  7,  0: 'M'
    mem[225] = 8'h45; // line  7,  1: 'E'
    mem[226] = 8'h4E; // line  7,  2: 'N'
    mem[227] = 8'h55; // line  7,  3: 'U'
    mem[231] = 8'h53; // line  7,  7: 'S'
    mem[232] = 8'h57; // line  7,  8: 'W'
    mem[233] = 8'h32; // line  7,  9: '2'
    mem[235] = 8'h4F; // line  7, 11: 'O'
    mem[236] = 8'h52; // line  7, 12: 'R'
    mem[238] = 8'h45; // line  7, 14: 'E'
    mem[239] = 8'h53; // line  7, 15: 'S'
    mem[240] = 8'h43; // line  7, 16: 'C'
    mem[256] = 8'h48; // line  8,  0: 'H'
    mem[257] = 8'h49; // line  8,  1: 'I'
    mem[259] = 8'h84; // line  8,  3: hi_bcd[15:12]
    mem[260] = 8'h85; // line  8,  4: hi_bcd[11:8]
    mem[261] = 8'h86; // line  8,  5: hi_bcd[7:4]
    mem[262] = 8'h87; // line  8,  6: hi_bcd[3:0]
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
    mem[544] = 8'h53; // line 17,  0: 'S'
    mem[545] = 8'h50; // line 17,  1: 'P'
    mem[546] = 8'h45; // line 17,  2: 'E'
    mem[547] = 8'h45; // line 17,  3: 'E'
    mem[548] = 8'h44; // line 17,  4: 'D'
    mem[551] = 8'h55; // line 17,  7: 'U'
    mem[552] = 8'h50; // line 17,  8: 'P'
    mem[554] = 8'h2F; // line 17, 10: '/'
    mem[556] = 8'h44; // line 17, 12: 'D'
    mem[557] = 8'h4F; // line 17, 13: 'O'
    mem[558] = 8'h57; // line 17, 14: 'W'
    mem[559] = 8'h4E; // line 17, 15: 'N'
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
end

wire [4:0] aline = (line == 5'd1 && idx[5]) ? 5'd19 : line;
wire [9:0] addr  = {aline, idx[4:0]};

reg [7:0] q;
always @(posedge clk)
    q <= mem[addr];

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
        default: dig = speed;
    endcase
end
assign ch = q[7] ? {4'h3, dig} : q;

endmodule
