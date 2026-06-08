module vga_sync(
    input  wire clk_25M,    // Dung chung clk_25M tu module Top
    input  wire rst,        // Dung chung tin hieu reset tu module Top

    output wire hsync,
    output wire vsync,
    output wire VGA_BLANK_N,
    output wire VGA_SYNC_N,
    output wire VGA_CLK,

    output wire [9:0] pixel_x,
    output wire [9:0] pixel_y,
    output wire video_on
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
                v_count_reg <= v_count_reg + 1;
        end
        else begin
            h_count_reg <= h_count_reg + 1;
        end
    end
end

// SYNC SIGNAL
// Tao tin hieu dong bo ngang va doc, active low
assign hsync = ~((h_count_reg >= (HD + HF)) &&
                 (h_count_reg <  (HD + HF + HR)));

assign vsync = ~((v_count_reg >= (VD + VF)) &&
                 (v_count_reg <  (VD + VF + VR)));

// VIDEO ON VA PIXEL POSITION
// Xac dinh vung hien thi va toa do pixel hien tai
assign video_on = (h_count_reg < HD) && (v_count_reg < VD);
assign pixel_x  = h_count_reg;
assign pixel_y  = v_count_reg;

// DE2 DAC SIGNAL
// Tao cac tin hieu dieu khien cho mach VGA DAC tren kit DE2
assign VGA_BLANK_N = video_on; 
assign VGA_SYNC_N  = 1'b0;     
assign VGA_CLK     = clk_25M;

endmodule
