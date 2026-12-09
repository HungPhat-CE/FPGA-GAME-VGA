// =====================================================================
// audio_sfx: tao hieu ung am thanh (song vuong) va xuat ra WM8731 qua I2S.
//
// Dong ho (clk = 25 MHz):
//   AUD_XCK   = 12.5 MHz  (MCLK cua codec, 256 fs)
//   AUD_BCLK  = 3.125 MHz (32 bit moi kenh)
//   AUD_DACLRCK = 48.8 kHz (tan so lay mau fs)
//
// Hieu ung (moi su kien bat dau 1 chuoi toi da 4 not, thoi gian tinh bang
// so khung hinh 60 Hz). Uu tien: thua > len level > moi lon > moi thuong.
// Nhac nen (module bgm) tron chung, nho di 1 nua khi co hieu ung.
// mute tat het; music_off chi tat nhac nen.
// =====================================================================
module audio_sfx (
    input  wire clk,
    input  wire rst,
    input  wire frame_pulse,
    input  wire mute,
    input  wire music_off,
    input  wire music_play,     // dang phat nhac nen (dung tai cho khi = 0)
    input  wire music_restart,  // ve dau bai
    input  wire [2:0] music_song,

    input  wire ev_eat,
    input  wire ev_big,
    input  wire ev_level,
    input  wire ev_die,

    output reg  aud_xck,
    output reg  aud_bclk,
    output reg  aud_daclrck,
    output reg  aud_dacdat
);

// ---------------------------------------------------------------------
// Bang not: {buoc pha (tan so = inc * fs / 65536), so khung hinh}
// inc = f * 65536 / 48828
// ---------------------------------------------------------------------
localparam FX_NONE = 3'd0, FX_EAT = 3'd1, FX_BIG = 3'd2, FX_LEVEL = 3'd3, FX_DIE = 3'd4;

function [17:0] note;                   // {inc[11:0], frames[5:0]}, inc = 0: het
    input [2:0] fx;
    input [1:0] n;
    case ({fx, n})
        {FX_EAT,   2'd0}: note = {12'd1770, 6'd3};   // E6
        {FX_EAT,   2'd1}: note = {12'd2362, 6'd4};   // A6
        {FX_BIG,   2'd0}: note = {12'd1405, 6'd3};   // C6
        {FX_BIG,   2'd1}: note = {12'd1770, 6'd3};   // E6
        {FX_BIG,   2'd2}: note = {12'd2105, 6'd3};   // G6
        {FX_BIG,   2'd3}: note = {12'd2809, 6'd8};   // C7
        {FX_LEVEL, 2'd0}: note = {12'd1052, 6'd6};   // G5
        {FX_LEVEL, 2'd1}: note = {12'd1405, 6'd6};   // C6
        {FX_LEVEL, 2'd2}: note = {12'd1770, 6'd6};   // E6
        {FX_LEVEL, 2'd3}: note = {12'd2105, 6'd14};  // G6
        {FX_DIE,   2'd0}: note = {12'd591,  6'd8};   // A4
        {FX_DIE,   2'd1}: note = {12'd468,  6'd8};   // F4
        {FX_DIE,   2'd2}: note = {12'd395,  6'd8};   // D4
        {FX_DIE,   2'd3}: note = {12'd295,  6'd20};  // A3
        default:          note = 18'd0;
    endcase
endfunction

reg [2:0]  fx;
reg [1:0]  ni;
reg [5:0]  nf;          // so khung hinh con lai cua not hien tai
reg [11:0] inc;
reg [15:0] phase;

wire [17:0] nt_first = note(ev_die ? FX_DIE : ev_level ? FX_LEVEL : ev_big ? FX_BIG : FX_EAT, 2'd0);
wire [17:0] nt_next  = note(fx, ni + 2'd1);

// Bo dem chia clock cho I2S
reg [8:0] cnt;
wire sample_tick = (cnt == 9'd511);

always @(posedge clk or posedge rst) begin
    if (rst) begin
        fx <= FX_NONE; ni <= 2'd0; nf <= 6'd0; inc <= 12'd0; phase <= 16'd0;
    end else begin
        if (ev_die || ev_level || ev_big || ev_eat) begin
            // su kien moi; khong de hieu ung thua bi ngat boi hieu ung khac
            if (fx != FX_DIE || ev_die) begin
                fx  <= ev_die ? FX_DIE : ev_level ? FX_LEVEL : ev_big ? FX_BIG : FX_EAT;
                ni  <= 2'd0;
                inc <= nt_first[17:6];
                nf  <= nt_first[5:0];
            end
        end else if (frame_pulse && fx != FX_NONE) begin
            if (nf > 6'd1)
                nf <= nf - 6'd1;
            else if (ni != 2'd3 && nt_next[17:6] != 12'd0) begin
                ni  <= ni + 2'd1;
                inc <= nt_next[17:6];
                nf  <= nt_next[5:0];
            end else begin
                fx  <= FX_NONE;
                inc <= 12'd0;
            end
        end
        if (sample_tick)
            phase <= phase + {4'd0, inc};
    end
end

// Nhac nen
wire signed [15:0] bgm_smp;
bgm u_bgm (
    .clk         (clk),
    .rst         (rst),
    .frame_pulse (frame_pulse),
    .sample_tick (sample_tick),
    .play        (music_play),
    .restart     (music_restart),
    .song        (music_song),
    .smp         (bgm_smp)
);

// Mau 16 bit: hieu ung song vuong +-0x1800 cong nhac nen (toi da +-0x1400,
// nho 1 nua khi co hieu ung); tong toi da +-0x2200, khong tran
wire        sound_on = (fx != FX_NONE) && !mute;
wire signed [15:0] fx_smp  = !sound_on ? 16'sd0 : phase[15] ? 16'sh1800 : -16'sh1800;
wire signed [15:0] mus_smp = (mute || music_off) ? 16'sd0 :
                             (fx != FX_NONE) ? (bgm_smp >>> 1) : bgm_smp;
wire [15:0] sample = fx_smp + mus_smp;

// ---------------------------------------------------------------------
// I2S: LRCK thap = kenh trai. Bit MSB ra sau canh LRCK 1 chu ky BCLK,
// du lieu doi o canh xuong BCLK, codec lay mau o canh len.
// ---------------------------------------------------------------------
reg  [15:0] smp_hold;
wire [4:0]  k = cnt[7:3];               // so thu tu chu ky BCLK trong nua khung
wire [3:0]  bi = 4'd15 - (k[3:0] - 4'd1); // bit gui o chu ky k (k = 1..16 -> bit 15..0)

always @(posedge clk or posedge rst) begin
    if (rst) begin
        cnt         <= 9'd0;
        smp_hold    <= 16'd0;
        aud_xck     <= 1'b0;
        aud_bclk    <= 1'b0;
        aud_daclrck <= 1'b0;
        aud_dacdat  <= 1'b0;
    end else begin
        cnt         <= cnt + 9'd1;
        if (sample_tick)
            smp_hold <= sample;
        aud_xck     <= ~cnt[0];
        aud_bclk    <= cnt[2];
        aud_daclrck <= cnt[8];
        aud_dacdat  <= (k >= 5'd1 && k <= 5'd16) ? smp_hold[bi] : 1'b0;
    end
end

endmodule
