module vga_sync(
    input  wire clk_25M,    // Dung chung clk_25M tu module Top
    input  wire rst,        // Dung chung tin hieu reset tu module Top

    output reg  hsync,
    output reg  vsync,
    output reg  VGA_BLANK_N,
    output wire VGA_SYNC_N,
    output wire VGA_CLK,

    output wire [9:0] pixel_x,
    output wire [9:0] pixel_y,
    output wire video_on,
    output wire frame_pulse     // Xung 1 chu ky o cuoi moi khung hinh (~59.5 Hz)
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
// Xac dinh vung hien thi va toa do pixel hien tai (dua cho renderer)
assign video_on = (h_count_reg < HD) && (v_count_reg < VD);
assign pixel_x  = h_count_reg;
assign pixel_y  = v_count_reg;

// FRAME PULSE
// Xung bao het mot khung hinh, dung lam nhip cho game_tick
assign frame_pulse = (h_count_reg == HMAX) && (v_count_reg == VMAX);

// SYNC SIGNAL VA BLANK
// Tin hieu dong bo ngang va doc (active low) cung VGA_BLANK_N duoc lay qua
// thanh ghi: renderer xuat mau qua thanh ghi (tre 1 chu ky) nen sync va blank
// cung tre 1 chu ky de khop dung tung pixel, dong thoi khong bi glitch.
wire hsync_nxt = ~((h_count_reg >= (HD + HF)) &&
                   (h_count_reg <  (HD + HF + HR)));
wire vsync_nxt = ~((v_count_reg >= (VD + VF)) &&
                   (v_count_reg <  (VD + VF + VR)));

always @(posedge clk_25M or posedge rst) begin
    if (rst) begin
        hsync       <= 1'b1;
        vsync       <= 1'b1;
        VGA_BLANK_N <= 1'b0;
    end else begin
        hsync       <= hsync_nxt;
        vsync       <= vsync_nxt;
        VGA_BLANK_N <= video_on;
    end
end

// DE2 DAC SIGNAL
// Tao cac tin hieu dieu khien cho mach VGA DAC tren kit DE2
assign VGA_SYNC_N  = 1'b0;
// Dao pha: DAC ADV7123 chot du lieu o canh len cua VGA_CLK, giua chu ky
// du lieu mau (doi o canh len cua clk_25M) de co du setup/hold
assign VGA_CLK     = ~clk_25M;

endmodule
