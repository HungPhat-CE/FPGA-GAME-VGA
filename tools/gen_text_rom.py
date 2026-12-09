"""Sinh "Display & Input/text_chars.v" (ROM chu tren man hinh) tu bang LINES.

Chay tu thu muc goc cua project:   python tools/gen_text_rom.py

Quy uoc trong chuoi:
  chu HOA, so, dau cach, ! - : / < >  : ky tu that
  a b c d : 4 chu so diem      e f g h : 4 chu so diem cao
  l       : level              s       : toc do
  @       : dau chon '>' cua dong menu (so thu tu game ghi o cot 3)
  w x y z : 4 chu so diem cao cua game o dong menu nay
  v       : nguoi thang tran Snake Duel (1 hoac 2)
"""
import os

# Dong menu: "@ n  TEN GAME        HI wxyz" (28 ky tu)
def menu_line(n, name):
    return f"@ {n}  {name:<14}  HI wxyz"


# (so dong, noi dung, game cua dau chon @ hoac None)
LINES = [
    (1,  " SCORE abcd LVl SPDs            HI efgh", None),
    (2,  "MINI GAMES", None),
    (3,  "CE213 - FPGA DE2", None),
    (4,  "PRESS SW0 OR ENTER", None),
    (5,  menu_line(1, "SNAKE"), 0),
    (6,  menu_line(2, "BRICK BREAKER"), 1),
    (7,  menu_line(3, "METEOR SHOOTER"), 2),
    (8,  f"@ 7  {'SNAKE DUEL':<14}  2 PLAYER", 6),
    (9,  "PAUSED", None),
    (10, "SW1 OR P TO RESUME", None),
    (11, "GAME OVER", None),
    (12, "SCORE abcd", None),
    (13, "NEW HIGH SCORE!", None),
    (14, "PRESS SW0 OR ENTER", None),
    (15, "SW2 OR ESC  MENU", None),
    (16, "LEVEL UP!", None),
    (17, "UP DOWN GAME  LEFT RIGHT SPEED", None),
    (18, "SPEED  < s >", None),
    (20, menu_line(4, "PIPE GLIDER"), 3),
    (21, menu_line(5, "MEMORY CARDS"), 4),
    (22, menu_line(6, "MAZE ESCAPE"), 5),
    # Snake Duel: dong HUD (thay dong 1) va dong ket qua o man hinh ket thuc
    (30, " P1 WINS b   ROUND l   P2 WINS d", None),
    (31, "PLAYER v WINS!", None),
]

# Dong huong dan cua tung game (dong 23 + so game), canh giua trong 32 o
HELP = [
    "ARROWS TURN THE SNAKE",
    "LEFT RIGHT MOVE   UP LAUNCH",
    "LEFT RIGHT MOVE   UP FIRE",
    "UP FLAPS THE WINGS",
    "ARROWS MOVE  SW0 OR ENTER FLIP",
    "ARROWS MOVE   FIND THE EXIT",
    "P1 ARROWS     P2 W A S D",
]
HELP_W = 32
for g, t in enumerate(HELP):
    assert len(t) <= HELP_W, t
    pad = (HELP_W - len(t)) // 2
    LINES.append((23 + g, " " * pad + t, None))

DIGITS = {"a": 0, "b": 1, "c": 2, "d": 3, "e": 4, "f": 5, "g": 6, "h": 7, "l": 8, "s": 9,
          "w": 10, "x": 11, "y": 12, "z": 13, "v": 14}
DIGIT_NAME = ["score_bcd[15:12]", "score_bcd[11:8]", "score_bcd[7:4]", "score_bcd[3:0]",
              "hi_bcd[15:12]", "hi_bcd[11:8]", "hi_bcd[7:4]", "hi_bcd[3:0]", "level", "speed",
              "menu hi[15:12]", "menu hi[11:8]", "menu hi[7:4]", "menu hi[3:0]", "duel winner"]


def addr(line, idx):
    # Dong 1 dai 40 ky tu: phan 32..39 nam o dong 19
    if line == 1 and idx >= 32:
        return (19 << 5) | (idx - 32)
    assert idx < 32 and line != 19, (line, idx)
    return (line << 5) | idx


entries = {}
for line, text, game in LINES:
    for i, c in enumerate(text):
        if c == " ":
            continue
        if c in DIGITS:
            k = DIGITS[c]
            entries[addr(line, i)] = (0x80 | k, f"line {line:>2}, {i:>2}: {DIGIT_NAME[k]}")
        elif c == "@":
            entries[addr(line, i)] = (0xC0 | game, f"line {line:>2}, {i:>2}: dau chon game {game}")
        else:
            assert c.isupper() or c.isdigit() or c in "!-:/<>", c
            entries[addr(line, i)] = (ord(c), f"line {line:>2}, {i:>2}: '{c}'")

listing = "\n".join(f"//   {n:>2}: \"{t}\"" for n, t, _ in sorted(LINES))
init = "\n".join(f"    mem[{a}] = 8'h{v:02X}; // {c}" for a, (v, c) in sorted(entries.items()))

out = f"""// =====================================================================
// text_chars: noi dung cac dong chu tren man hinh.
// line = so thu tu dong chu (renderer chon theo trang thai va toa do),
// idx  = vi tri ky tu trong dong. Tra ve ma ASCII (dau cach = o trong).
//
// ROM dong bo trong M4K (1024 x 8 bit), ky tu ra tre 1 chu ky so voi
// line/idx. Dia chi = {{dong, idx[4:0]}}; phan idx 32..39 cua dong 1 (diem
// cao) nam o dong 19. Byte 8'h80..8'h8E la cho chua so thay doi: 4 bit thap
// chon nguon (0-3 diem, 4-7 diem cao, 8 level, 9 toc do, 10-13 diem cao cua
// game o dong menu dang doc, 14 nguoi thang Snake Duel). Byte 8'hC0 + n la dau chon cua dong menu:
// hien '>' khi game n dang duoc chon.
//
// FILE NAY DUOC SINH BOI tools/gen_text_rom.py: sua noi dung o do roi chay
// lai script, khong sua tay. Cac dong chu:
{listing}
// =====================================================================
module text_chars (
    input  wire        clk,
    input  wire [4:0]  line,
    input  wire [5:0]  idx,
    input  wire [15:0] score_bcd,
    input  wire [15:0] hi_bcd,
    input  wire [95:0] hi_all,     // diem cao 6 game {{game 5, ..., game 0}}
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
{init}
end

wire [4:0] aline = (line == 5'd1 && idx[5]) ? 5'd19 : line;
wire [9:0] addr  = {{aline, idx[4:0]}};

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
        // Snake Duel: score = {{0, P1 thang, 0, P2 thang}}
        4'd14: dig = (score_bcd[11:8] > score_bcd[3:0]) ? 4'd1 : 4'd2;
        default: dig = 4'd0;
    endcase
end
assign ch = !q[7] ? q :
            q[6]  ? ((q[2:0] == game_sel) ? 8'h3E : 8'h20) :
                    {{4'h3, dig}};

endmodule
"""

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
path = os.path.join(root, "Display & Input", "text_chars.v")
with open(path, "w", newline="\n") as f:
    f.write(out)
print(f"wrote {path}: {len(entries)} characters")
