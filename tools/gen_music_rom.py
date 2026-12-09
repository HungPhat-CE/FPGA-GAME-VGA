"""Sinh "Audio/bgm_rom.v" (ROM nhac nen) tu bang SONGS.

Chay tu thu muc goc cua project:   python tools/gen_music_rom.py
Nghe thu tren may tinh:            python tools/gen_music_rom.py --wav
  (ghi them music_<bai>.wav vao thu muc sim/, tong hop giong het module bgm:
   2 vong moi bai, 48.8 kHz, 16 bit mono)

Moi bai 64 buoc (4 o nhip x 16 buoc), 2 giong: giai dieu va bass.
Ky hieu moi buoc: ten not (C5, F#4, A#2...), "-" giu not truoc, "." nghi.
Bass viet theo hop am: moi o nhip 1 not goc va 1 kieu dem (BASS_PATTERNS).

ROM 512 x 32 bit, dia chi {bai[2:0], buoc[5:0]}, du lieu {inc giai dieu,
inc bass}; inc = buoc pha cua bo tao song 20 bit o tan so lay mau
fs = 25 MHz / 512, inc 0 = nghi, inc FFFF = giu not truoc.
Tat ca giai dieu la sang tac rieng cho project nay.
"""
import os
import struct
import sys
import wave

FS = 25_000_000 / 512
NAMES = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6,
         "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
HOLD, REST = 0xFFFF, 0x0000

# Kieu dem bass (16 buoc), R = not goc, O = len 1 quang tam
BASS_PATTERNS = {
    "eighth": "R - O - R - O - R - O - R - O -",
    "drive":  "R - R - O - R - R - R - O - R -",
    "pulse":  "R R O R R R O R R R O R R R O R",
    "long":   "R - - - O - - - R - - - O - - -",
}

# (ten, so khung hinh moi buoc, 4 o nhip giai dieu, [(not goc bass, kieu dem)] x 4)
SONGS = [
    ("SNAKE", 9, [
        "E5 - G5 - C6 - G5 - A5 G5 E5 - D5 - C5 -",
        "C5 - E5 - A5 - E5 - G5 - E5 - C5 - D5 -",
        "F5 - A5 - C6 - A5 - G5 A5 F5 - E5 - D5 -",
        "D5 - G5 - B5 - D6 - C6 - B5 - G5 - - -",
    ], [("C3", "eighth"), ("A2", "eighth"), ("F2", "eighth"), ("G2", "eighth")]),
    ("BRICK BREAKER", 8, [
        "A4 - C5 E5 A5 - E5 C5 B4 - C5 - E5 - - -",
        "F5 - E5 - C5 - A4 - C5 - F5 - E5 - C5 -",
        "G4 - C5 E5 G5 - E5 C5 D5 - E5 - G5 - - -",
        "B4 - D5 - G5 - F5 - E5 - D5 - B4 - G4 -",
    ], [("A2", "drive"), ("F2", "drive"), ("C3", "drive"), ("G2", "drive")]),
    ("METEOR SHOOTER", 7, [
        "E5 - - B4 E5 - G5 - F#5 - E5 - D5 - B4 -",
        "C5 - - G4 C5 - E5 - D5 - C5 - B4 - G4 -",
        "D5 - - A4 D5 - F#5 - A5 - G5 - F#5 - D5 -",
        "E5 - G5 - B5 - - - A5 - G5 - F#5 - E5 -",
    ], [("E2", "pulse"), ("C3", "pulse"), ("D3", "pulse"), ("E2", "pulse")]),
    ("PIPE GLIDER", 10, [
        "A5 - - - C6 - A5 - G5 - - - F5 - - -",
        "D5 - - - F5 - A5 - G5 - F5 - E5 - - -",
        "D5 - F5 - A#5 - - - A5 - G5 - F5 - - -",
        "E5 - G5 - C6 - - - A#5 - A5 - G5 - - -",
    ], [("F2", "long"), ("D3", "long"), ("A#2", "long"), ("C3", "long")]),
    ("MEMORY CARDS", 11, [
        "B4 - D5 - G5 - D5 - B4 - D5 - G5 - - -",
        "B4 - E5 - G5 - E5 - B4 - E5 - G5 - - -",
        "C5 - E5 - G5 - E5 - A5 - G5 - E5 - - -",
        "D5 - F#5 - A5 - F#5 - D5 - E5 - F#5 - - -",
    ], [("G2", "long"), ("E3", "long"), ("C3", "long"), ("D3", "long")]),
    ("MAZE ESCAPE", 10, [
        "D5 - . F5 - . A5 - G5 - . F5 E5 - D5 -",
        "D5 - . F5 - . A#5 - A5 - . G5 F5 - D5 -",
        "G4 - . A#4 - . D5 - C5 - . A#4 A4 - G4 -",
        "A4 - C#5 - E5 - G5 - F5 - E5 - C#5 - - -",
    ], [("D3", "eighth"), ("A#2", "eighth"), ("G2", "eighth"), ("A2", "eighth")]),
    ("MENU", 10, [
        "C5 - E5 - G5 - E5 - C6 - G5 - E5 - G5 -",
        "B4 - D5 - G5 - D5 - B5 - G5 - D5 - G5 -",
        "A4 - C5 - E5 - C5 - A5 - E5 - C5 - E5 -",
        "F5 - E5 - D5 - C5 - D5 - - - G4 - - -",
    ], [("C3", "eighth"), ("G2", "eighth"), ("A2", "eighth"), ("F2", "eighth")]),
    ("SNAKE DUEL", 8, [
        "A4 - E5 - A5 - G5 - E5 - D5 - E5 - - -",
        "C5 - G5 - C6 - B5 - G5 - E5 - D5 - - -",
        "D5 - A5 - D6 - C6 - A5 - G5 - E5 - D5 -",
        "E5 - - - G#5 - - - B5 - - - E6 - - -",
    ], [("A2", "drive"), ("C3", "drive"), ("D3", "drive"), ("E2", "drive")]),
]
assert len(SONGS) <= 8
MENU_SONG = 6


def midi(name):
    return 12 * (int(name[-1]) + 1) + NAMES[name[:-1]]


def inc(tok):
    if tok == "-":
        return HOLD
    if tok == ".":
        return REST
    f = 440.0 * 2 ** ((midi(tok) - 69) / 12)
    v = round(f * (1 << 20) / FS)
    assert 0 < v < HOLD, tok
    return v


def octave_up(name):
    return name[:-1] + str(int(name[-1]) + 1)


rom = {}
listing = []
for s, (title, tempo, mel, bass) in enumerate(SONGS):
    mtoks = []
    for bar in mel:
        t = bar.split()
        assert len(t) == 16, (title, bar)
        mtoks += t
    btoks = []
    for root, pat in bass:
        for p in BASS_PATTERNS[pat].split():
            btoks.append(root if p == "R" else octave_up(root) if p == "O" else p)
    assert mtoks[0] not in "-." and btoks[0] not in "-.", title
    for i in range(64):
        rom[(s << 6) | i] = (inc(mtoks[i]) << 16) | inc(btoks[i])
    listing.append(f"//   {s}: {title:<15} {tempo:>2} khung hinh / buoc")

tempo_cases = "\n".join(f"        3'd{s}: tempo = 4'd{t};" for s, (_, t, _, _) in enumerate(SONGS))
init = "\n".join(f"    mem[{a}] = 32'h{v:08X};" for a, v in sorted(rom.items()))

out = f"""// =====================================================================
// bgm_rom: noi dung nhac nen ({len(SONGS)} bai x 64 buoc, giai dieu + bass).
// ROM dong bo trong M4K (512 x 32 bit), du lieu ra tre 1 chu ky.
// Dia chi = {{bai[2:0], buoc[5:0]}}; du lieu = {{inc giai dieu, inc bass}},
// inc = buoc pha bo tao song 20 bit (fs = 25 MHz / 512); 0000 = nghi,
// FFFF = giu not truoc. tempo(bai) = so khung hinh 60 Hz moi buoc.
//
// FILE NAY DUOC SINH BOI tools/gen_music_rom.py: sua bai o do roi chay
// lai script, khong sua tay. Cac bai:
{chr(10).join(listing)}
// =====================================================================
module bgm_rom (
    input  wire        clk,
    input  wire [8:0]  addr,
    output reg  [31:0] q
);

(* romstyle = "M4K" *) reg [31:0] mem [0:511];

integer k;
initial begin
    for (k = 0; k < 512; k = k + 1)
        mem[k] = 32'h00000000;
{init}
end

always @(posedge clk)
    q <= mem[addr];

endmodule

// So khung hinh moi buoc cua tung bai
module bgm_tempo (
    input  wire [2:0] song,
    output reg  [3:0] tempo
);
always @(*) begin
    case (song)
{tempo_cases}
        default: tempo = 4'd10;
    endcase
end
endmodule
"""
path = os.path.join(os.path.dirname(__file__), "..", "Audio", "bgm_rom.v")
with open(path, "w", newline="\n") as f:
    f.write(out)
print("wrote", os.path.normpath(path), len(rom), "words")


def render(s, loops=2):
    """Tong hop bai s giong module bgm (khung hinh = fs / 60 mau)."""
    tempo = SONGS[s][1]
    words = [rom[(s << 6) | i] for i in range(64)]
    spf = FS / 60.0
    out = []
    m_inc = b_inc = m_ph = b_ph = 0
    m_age = b_age = 0
    t = 0.0
    for _ in range(loops):
        for w in words:
            for fr in range(tempo):
                if fr == 0:
                    qm, qb = w >> 16, w & 0xFFFF
                    if qm != HOLD:
                        m_inc, m_age = qm, 0
                    else:
                        m_age = min(m_age + 1, 15)
                    if qb != HOLD:
                        b_inc, b_age = qb, 0
                    else:
                        b_age = min(b_age + 1, 15)
                else:
                    m_age = min(m_age + 1, 15)
                    b_age = min(b_age + 1, 15)
                t += spf
                while len(out) < int(t):
                    amp = 0x0A00 if m_age <= 4 else 0x0780 if m_age <= 10 else 0x0500
                    m = 0 if (m_inc == 0 or m_age == 0) else (amp if m_ph >> 19 else -amp)
                    tri = (b_ph >> 9) & 0x3FF
                    tri = (~tri & 0x3FF) if b_ph >> 19 else tri
                    b = 0 if (b_inc == 0 or b_age == 0) else tri * 5 - 2560
                    out.append(m + b)
                    m_ph = (m_ph + m_inc) & 0xFFFFF
                    b_ph = (b_ph + b_inc) & 0xFFFFF
    return out


if "--wav" in sys.argv:
    simdir = os.path.join(os.path.dirname(__file__), "..", "sim")
    for s, (title, *_rest) in enumerate(SONGS):
        name = os.path.join(simdir, "music_" + title.lower().replace(" ", "_") + ".wav")
        with wave.open(name, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(round(FS))
            w.writeframes(b"".join(struct.pack("<h", 4 * v) for v in render(s)))
        print("wrote", os.path.normpath(name))
