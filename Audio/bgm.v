// =====================================================================
// bgm: bo phat nhac nen 2 giong (giai dieu + bass) tu bgm_rom.
//
// Moi bai 64 buoc, moi buoc tempo(bai) khung hinh 60 Hz, phat lap vong.
// - Giai dieu: song vuong, bien do giam dan sau khi bat not (3 muc).
// - Bass: song tam giac.
// - Not moi: im 1 khung hinh dau de 2 not lien nhau nghe tach ra.
// play = 0: dung tai cho (tam dung), ra 0. restart hoac doi bai: ve buoc 0.
// Mau ra la so co dau 16 bit, cap nhat theo sample_tick (fs = 48.8 kHz).
// =====================================================================
module bgm (
    input  wire               clk,
    input  wire               rst,
    input  wire               frame_pulse,
    input  wire               sample_tick,
    input  wire               play,
    input  wire               restart,
    input  wire [2:0]         song,
    output reg  signed [15:0] smp
);

localparam [15:0] HOLD = 16'hFFFF;

reg  [5:0]  step;
reg  [3:0]  fcnt;               // khung hinh con lai cua buoc hien tai
reg  [2:0]  cur_song;
reg  [15:0] m_inc, b_inc;       // buoc pha, 0 = nghi
reg  [19:0] m_ph, b_ph;
reg  [3:0]  m_age, b_age;       // so khung hinh tu luc bat not (bao hoa 15)

wire [31:0] q;
bgm_rom u_rom (
    .clk  (clk),
    .addr ({song, step}),
    .q    (q)
);

wire [3:0] tempo;
bgm_tempo u_tempo (
    .song  (song),
    .tempo (tempo)
);

// Du lieu ROM qua them 1 thanh ghi: dia chi chi doi o frame_pulse, du lieu
// duoc dung o frame_pulse sau, nen tre 1 chu ky khong anh huong.
reg  [31:0] q_r;
always @(posedge clk) q_r <= q;
wire [15:0] q_m = q_r[31:16];
wire [15:0] q_b = q_r[15:0];

always @(posedge clk or posedge rst) begin
    if (rst) begin
        step     <= 6'd0;
        fcnt     <= 4'd0;
        cur_song <= 3'd7;
        m_inc    <= 16'd0;
        b_inc    <= 16'd0;
        m_ph     <= 20'd0;
        b_ph     <= 20'd0;
        m_age    <= 4'd0;
        b_age    <= 4'd0;
    end else if (restart || song != cur_song) begin
        step     <= 6'd0;
        fcnt     <= 4'd0;
        cur_song <= song;
        m_inc    <= 16'd0;
        b_inc    <= 16'd0;
    end else if (play) begin
        if (frame_pulse) begin
            if (fcnt == 4'd0) begin
                // Buoc moi: not moi hoac giu not cu
                if (q_m != HOLD) begin
                    m_inc <= q_m;
                    m_age <= 4'd0;
                end else if (m_age != 4'd15)
                    m_age <= m_age + 4'd1;
                if (q_b != HOLD) begin
                    b_inc <= q_b;
                    b_age <= 4'd0;
                end else if (b_age != 4'd15)
                    b_age <= b_age + 4'd1;
                step <= step + 6'd1;
                fcnt <= tempo - 4'd1;
            end else begin
                fcnt <= fcnt - 4'd1;
                if (m_age != 4'd15) m_age <= m_age + 4'd1;
                if (b_age != 4'd15) b_age <= b_age + 4'd1;
            end
        end
        if (sample_tick) begin
            m_ph <= m_ph + {4'd0, m_inc};
            b_ph <= b_ph + {4'd0, b_inc};
        end
    end
end

// Giai dieu: song vuong, bien do 0x0A00 -> 0x0780 -> 0x0500
wire [15:0] m_amp = (m_age <= 4'd4) ? 16'h0A00 : (m_age <= 4'd10) ? 16'h0780 : 16'h0500;
wire        m_on  = (m_inc != 16'd0) && (m_age != 4'd0);
wire signed [15:0] m_smp = !m_on ? 16'sd0 : m_ph[19] ? $signed(m_amp) : -$signed(m_amp);

// Bass: song tam giac +-0x0A00
wire [9:0]  b_tri = b_ph[19] ? ~b_ph[18:9] : b_ph[18:9];
wire        b_on  = (b_inc != 16'd0) && (b_age != 4'd0);
wire signed [15:0] b_smp = !b_on ? 16'sd0 :
                           $signed({4'd0, b_tri, 2'b00}) + $signed({6'd0, b_tri}) - 16'sd2560;

// Mau ra lay qua thanh ghi (pha chi doi o sample_tick nen gia tri khong doi)
always @(posedge clk or posedge rst) begin
    if (rst) smp <= 16'sd0;
    else     smp <= play ? (m_smp + b_smp) : 16'sd0;
end

endmodule
