// =====================================================================
// ps2_keyboard: nhan ma phim tu ban phim PS/2 (scan code set 2) va doi
// thanh lenh cho game. Lenh tao tu ma nhan phim (make); ma nha (F0 xx)
// chi dung de biet phim huong con dang giu (hold).
//
//   Mui ten / W A S D : doi huong (game Duel: mui ten P1, W A S D P2)
//   Enter / Space     : Start
//   P                 : Pause
//   Esc               : ve man hinh chinh (menu)
//
// Khung PS/2: 1 bit start (0), 8 bit du lieu (LSB truoc), 1 bit parity le,
// 1 bit stop (1). Ban phim dua du lieu, FPGA doc o canh xuong cua PS2_CLK.
// =====================================================================
module ps2_keyboard #(
    parameter TIMEOUT = 16'd25000          // 1 ms o 25 MHz: bo khung bi dut
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       ps2_clk,
    input  wire       ps2_dat,

    output reg        dir_valid,
    output reg  [1:0] dir_req,
    output reg        dir_wasd,       // lenh huong vua roi la tu W A S D (P2 game Duel)
    output reg        cmd_start,
    output reg        cmd_pause,
    output reg        cmd_menu,
    // Phim huong dang giu {DOWN, UP, LEFT, RIGHT} (mui ten hoac W A S D)
    output reg  [3:0] hold
);

localparam DIR_RIGHT = 2'b00, DIR_LEFT = 2'b01, DIR_UP = 2'b10, DIR_DOWN = 2'b11;

// Dong bo PS2_CLK va PS2_DAT vao mien clk (3 flip-flop cho clock de bat canh)
reg [2:0] clk_s;
reg [1:0] dat_s;
always @(posedge clk or posedge rst) begin
    if (rst) begin
        clk_s <= 3'b111;
        dat_s <= 2'b11;
    end else begin
        clk_s <= {clk_s[1:0], ps2_clk};
        dat_s <= {dat_s[0], ps2_dat};
    end
end
wire fall = clk_s[2] & ~clk_s[1];

// Nhan 11 bit
reg [3:0]  bit_cnt;
reg [9:0]  shreg;
reg [15:0] idle_cnt;
reg        byte_ok;
reg [7:0]  byte_val;

always @(posedge clk or posedge rst) begin
    if (rst) begin
        bit_cnt  <= 4'd0;
        shreg    <= 10'd0;
        idle_cnt <= 16'd0;
        byte_ok  <= 1'b0;
        byte_val <= 8'd0;
    end else begin
        byte_ok <= 1'b0;
        if (fall) begin
            idle_cnt <= 16'd0;
            if (bit_cnt == 4'd10) begin
                bit_cnt <= 4'd0;
                // shreg = {parity, d7..d0, start}; bit hien tai la stop
                if (shreg[0] == 1'b0 && dat_s[1] == 1'b1 && (^shreg[9:1]) == 1'b1) begin
                    byte_ok  <= 1'b1;
                    byte_val <= shreg[8:1];
                end
            end else begin
                bit_cnt <= bit_cnt + 4'd1;
                shreg   <= {dat_s[1], shreg[9:1]};
            end
        end else if (idle_cnt == TIMEOUT) begin
            bit_cnt <= 4'd0;
        end else begin
            idle_cnt <= idle_cnt + 16'd1;
        end
    end
end

// Giai ma
reg ext, brk;
always @(posedge clk or posedge rst) begin
    if (rst) begin
        ext       <= 1'b0;
        brk       <= 1'b0;
        dir_valid <= 1'b0;
        dir_req   <= DIR_RIGHT;
        dir_wasd  <= 1'b0;
        cmd_start <= 1'b0;
        cmd_pause <= 1'b0;
        cmd_menu  <= 1'b0;
        hold      <= 4'b0000;
    end else begin
        dir_valid <= 1'b0;
        cmd_start <= 1'b0;
        cmd_pause <= 1'b0;
        cmd_menu  <= 1'b0;
        if (byte_ok) begin
            if (byte_val == 8'hE0)
                ext <= 1'b1;
            else if (byte_val == 8'hF0)
                brk <= 1'b1;
            else begin
                ext <= 1'b0;
                brk <= 1'b0;
                // Giu / nha phim huong
                case ({ext, byte_val})
                    {1'b1, 8'h74}, {1'b0, 8'h23}: hold[0] <= !brk;
                    {1'b1, 8'h6B}, {1'b0, 8'h1C}: hold[1] <= !brk;
                    {1'b1, 8'h75}, {1'b0, 8'h1D}: hold[2] <= !brk;
                    {1'b1, 8'h72}, {1'b0, 8'h1B}: hold[3] <= !brk;
                    default: ;
                endcase
                if (!brk) begin
                    dir_wasd <= !ext;       // W A S D khong co ma E0, mui ten co
                    case ({ext, byte_val})
                        {1'b1, 8'h75}, {1'b0, 8'h1D}: begin dir_valid <= 1'b1; dir_req <= DIR_UP;    end
                        {1'b1, 8'h72}, {1'b0, 8'h1B}: begin dir_valid <= 1'b1; dir_req <= DIR_DOWN;  end
                        {1'b1, 8'h6B}, {1'b0, 8'h1C}: begin dir_valid <= 1'b1; dir_req <= DIR_LEFT;  end
                        {1'b1, 8'h74}, {1'b0, 8'h23}: begin dir_valid <= 1'b1; dir_req <= DIR_RIGHT; end
                        {1'b0, 8'h5A}, {1'b1, 8'h5A},
                        {1'b0, 8'h29}:                cmd_start <= 1'b1;
                        {1'b0, 8'h4D}:                cmd_pause <= 1'b1;
                        {1'b0, 8'h76}:                cmd_menu  <= 1'b1;
                        default: ;
                    endcase
                end
            end
        end
    end
end

endmodule
