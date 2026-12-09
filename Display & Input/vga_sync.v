module vga_sync(
    input  wire clk_25M,    // Dung chung clk_25M tu module Top
    input  wire rst,        // Dung chung tin hieu reset tu module Top

    output reg  hsync,
    output reg  vsync,
    output reg  VGA_BLANK_N,
    output wire VGA_SYNC_N,

    output reg  [9:0] pixel_x,      // toa do cho renderer (tre LA chu ky)
    output reg  [9:0] pixel_y,
    output reg  video_on,
    output wire [9:0] pixel_x_e,    // toa do som LA chu ky cho cac game: moi game
    output wire [9:0] pixel_y_e,    // co LA + 1 tang pipeline de tinh mau pixel
    output wire frame_pulse     // Xung 1 chu ky o dau vung xoa doc (~59.5 Hz)
);

// THONG SO VGA 640x480 60Hz
localparam HD = 640;
localparam HF = 16;
localparam HB = 48;
localparam HR = 96;
localparam HMAX = 800 - 1;

localparam VD = 480;
localparam VF = 10;
localparam VB = 33;
localparam VR = 2;
localparam VMAX = 525 - 1;

// COUNTER
// Dem vi tri pixel theo chieu ngang va chieu doc
reg [9:0] h_count_reg = 0;
reg [9:0] v_count_reg = 0;

always @(posedge clk_25M or posedge rst) begin
    if (rst) begin
        h_count_reg <= 0;
        v_count_reg <= 0;
    end 
    else begin
        if (h_count_reg == HMAX) begin
            h_count_reg <= 0;

            if (v_count_reg == VMAX)
                v_count_reg <= 0;
            else
                v_count_reg <= v_count_reg + 10'd1;
        end
        else begin
            h_count_reg <= h_count_reg + 10'd1;
        end
    end
end

// VIDEO ON VA PIXEL POSITION
// Cac game nhan toa do som (thang tu bo dem) va tinh mau pixel qua LA + 1
// tang thanh ghi (renderer cung dung toa do som cho LA tang truoc tang 0);
// renderer nhan toa do tre LA chu ky, nen mau cua game toi
// dung luc renderer o tang 1 nhu cu. Nho vay duong tinh mau dai cua moi game
// duoc chia ra nhieu chu ky (tang Fmax) ma hinh anh khong doi.
localparam LA = 3;
wire video_on_e = (h_count_reg < HD) && (v_count_reg < VD);
assign pixel_x_e = h_count_reg;
assign pixel_y_e = v_count_reg;

reg [9:0] px_d1, py_d1, px_d2, py_d2;
reg       von_d1, von_d2;
always @(posedge clk_25M or posedge rst) begin
    if (rst) begin
        px_d1 <= 10'd0; py_d1 <= 10'd0; von_d1 <= 1'b0;
        px_d2 <= 10'd0; py_d2 <= 10'd0; von_d2 <= 1'b0;
        pixel_x <= 10'd0; pixel_y <= 10'd0; video_on <= 1'b0;
    end else begin
        px_d1    <= h_count_reg;
        py_d1    <= v_count_reg;
        von_d1   <= video_on_e;
        px_d2    <= px_d1;
        py_d2    <= py_d1;
        von_d2   <= von_d1;
        pixel_x  <= px_d2;
        pixel_y  <= py_d2;
        video_on <= von_d2;
    end
end

// FRAME PULSE
// Xung o cuoi dong hien thi cuoi cung (dau vung xoa doc): game_engine cap
// nhat trang thai trong luc khong ve, nen moi khung hinh deu ve tu 1 trang
// thai duy nhat (khong bi xe hinh, khong nhay buoc).
// Lay qua thanh ghi (so sanh som 1 chu ky) vi xung nay noi toi cho phep ghi
// cua hau het thanh ghi trang thai game: tranh duong so sanh 20 bit + fanout lon.
reg frame_pulse_r;
always @(posedge clk_25M or posedge rst) begin
    if (rst) frame_pulse_r <= 1'b0;
    else     frame_pulse_r <= (h_count_reg == HMAX - 1) && (v_count_reg == VD - 1);
end
assign frame_pulse = frame_pulse_r;

// SYNC SIGNAL VA BLANK
// Tin hieu dong bo ngang va doc (active low) cung VGA_BLANK_N duoc lay qua
// thanh ghi: renderer co pipeline 6 tang sau toa do tre LA chu ky (mau ra tre
// LA + 6 chu ky so voi bo dem) nen sync va blank cung tre LA + 6 chu ky.
wire hsync_nxt = ~((h_count_reg >= (HD + HF)) &&
                   (h_count_reg <  (HD + HF + HR)));
wire vsync_nxt = ~((v_count_reg >= (VD + VF)) &&
                   (v_count_reg <  (VD + VF + VR)));

localparam DLY = LA + 6;
reg [DLY-2:0] hs_d, vs_d, bl_d;

always @(posedge clk_25M or posedge rst) begin
    if (rst) begin
        hs_d        <= {(DLY-1){1'b1}};
        vs_d        <= {(DLY-1){1'b1}};
        bl_d        <= {(DLY-1){1'b0}};
        hsync       <= 1'b1;
        vsync       <= 1'b1;
        VGA_BLANK_N <= 1'b0;
    end else begin
        hs_d        <= {hs_d[DLY-3:0], hsync_nxt};
        vs_d        <= {vs_d[DLY-3:0], vsync_nxt};
        bl_d        <= {bl_d[DLY-3:0], video_on_e};
        hsync       <= hs_d[DLY-2];
        vsync       <= vs_d[DLY-2];
        VGA_BLANK_N <= bl_d[DLY-2];
    end
end

// DE2 DAC SIGNAL
// Tao cac tin hieu dieu khien cho mach VGA DAC tren kit DE2
assign VGA_SYNC_N  = 1'b0;
// VGA_CLK lay tu ngo ra pha 180 cua PLL (pll_25m, noi o module top): DAC
// ADV7123 chot du lieu o canh len cua VGA_CLK, giua chu ky du lieu mau.

endmodule
