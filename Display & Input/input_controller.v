module input_controller #(
    parameter DEBOUNCE_LIM = 20'd500_000,
    parameter DIR_RIGHT = 2'b00,
    parameter DIR_LEFT  = 2'b01,
    parameter DIR_UP    = 2'b10,
    parameter DIR_DOWN  = 2'b11
)(
    input clk, rst,
    input [3:0] key_raw,
    input [3:0] sw_raw,
    output reg         cmd_start,
    output reg         cmd_pause,
    output reg         cmd_reset,
    // Moi lan bam 1 nut KEY tao 1 xung yeu cau doi huong. game_engine xep
    // toi da 2 lenh re vao hang doi va tu chan quay dau 180 do.
    output reg         dir_valid,
    output reg  [1:0]  dir_req,
    // Muc giu nut sau loc nhieu {DOWN, UP, LEFT, RIGHT}: cho thanh do,
    // phi thuyen... di chuyen lien tuc khi giu nut
    output wire [3:0]  key_hold,
    // Xung khi gat SW0 theo bat ky chieu nao: nut "hanh dong" trong game
    output reg         cmd_act
);

//SYNC (Dong bo tin hieu, chong hien tuong metastability)
reg [3:0] key_s0, key_s1;
reg [3:0] sw_s0,  sw_s1;

always @(posedge clk or posedge rst) begin
    if (rst) begin
        // KEY tich cuc muc thap: reset ve trang thai nha (1) de khong tao
        // lenh bam gia ngay sau reset
        {key_s1, key_s0} <= 8'hFF;
        {sw_s1,  sw_s0}  <= 0;
    end else begin
        key_s0 <= key_raw; key_s1 <= key_s0;
        sw_s0  <= sw_raw;  sw_s1  <= sw_s0;
    end
end

//DEBOUNCE (Loc nhieu cho 7 switch/nut nhan)
// Nhan thay doi ngay lap tuc, sau do khoa khoang DEBOUNCE_LIM chu ky (20 ms)
// de bo qua cac lan doi trang thai do tiep diem nay. Nut phan hoi tuc thi,
// khong phai cho 20 ms nhu cach doi tin hieu on dinh.
// Ca 7 kenh dung chung 1 bo dem tao nhip DEBOUNCE_LIM/16 (1.25 ms); moi kenh
// chi can bo dem 4 bit dem 15 nhip (khoa 18.75..20 ms).
localparam [19:0] TICK_LIM = DEBOUNCE_LIM >> 4;   // /16, toi da 32767

reg [14:0] tick_cnt;
reg        tick;
always @(posedge clk or posedge rst) begin
    if (rst) begin
        tick_cnt <= 15'd0;
        tick     <= 1'b0;
    end else if (tick_cnt >= TICK_LIM[14:0] - 15'd1) begin
        tick_cnt <= 15'd0;
        tick     <= 1'b1;
    end else begin
        tick_cnt <= tick_cnt + 15'd1;
        tick     <= 1'b0;
    end
end

reg [3:0] cnt [0:6];
reg [6:0] db;

wire [6:0] raw = {sw_s1[2:0], ~key_s1[3:0]}; 

genvar g;
generate
    for (g = 0; g < 7; g = g + 1) begin : DB_GEN
        always @(posedge clk or posedge rst) begin
            if (rst) begin
                cnt[g] <= 4'd0;
                db[g]  <= 1'b0;
            end else if (cnt[g] != 4'd0) begin
                if (tick) cnt[g] <= cnt[g] - 4'd1;
            end else if (raw[g] != db[g]) begin
                db[g]  <= raw[g];
                cnt[g] <= 4'd15;
            end
        end
    end
endgenerate

//MAP (Anh xa cac bit da debounce ra ten tin hieu)
wire key_down  = db[3]; // KEY[3] la DOWN
wire key_up    = db[2]; // KEY[2] la UP
wire key_left  = db[1]; // KEY[1] la LEFT
wire key_right = db[0]; // KEY[0] la RIGHT

wire sw_start = db[4];
wire sw_pause = db[5];
wire sw_reset = db[6];

//SW EDGE DETECT (Tao xung 1 chu ky cho lenh Start/Pause/Reset)
reg [2:0] sw_prev;
// Sau reset, cac thanh ghi dong bo / loc nhieu bat dau tu 0 roi moi nhan vi
// tri that cua cong tac: neu SW0 dang gat len luc reset thi se co 1 canh len
// gia (tu bat dau game). 8 chu ky dau chi theo doi, khong tao lenh.
reg [2:0] arm_cnt;
wire      armed = (arm_cnt == 3'd7);
always @(posedge clk or posedge rst) begin
    if (rst)         arm_cnt <= 3'd0;
    else if (!armed) arm_cnt <= arm_cnt + 3'd1;
end

always @(posedge clk or posedge rst) begin
    if (rst) begin
        sw_prev <= 0;
        {cmd_start, cmd_pause, cmd_reset, cmd_act} <= 0;
    end else if (!armed) begin
        sw_prev <= {sw_reset, sw_pause, sw_start};
        {cmd_start, cmd_pause, cmd_reset, cmd_act} <= 0;
    end else begin
        sw_prev <= {sw_reset, sw_pause, sw_start};
        cmd_start <= sw_start & ~sw_prev[0];
        cmd_pause <= sw_pause & ~sw_prev[1];
        cmd_reset <= sw_reset & ~sw_prev[2];
        cmd_act   <= sw_start ^ sw_prev[0];
    end
end

//KEY EDGE DETECT (Tao xung 1 chu ky khi bam nut doi huong)
reg [3:0] key_prev;
wire [3:0] key_now  = {key_down, key_up, key_left, key_right};
assign key_hold = key_now;
wire [3:0] key_edge = key_now & ~key_prev;

always @(posedge clk or posedge rst) begin
    if (rst) begin
        key_prev  <= 4'b0;
        dir_valid <= 1'b0;
        dir_req   <= DIR_RIGHT;
    end else begin
        key_prev  <= key_now;
        dir_valid <= |key_edge;
        if      (key_edge[2]) dir_req <= DIR_UP;
        else if (key_edge[3]) dir_req <= DIR_DOWN;
        else if (key_edge[1]) dir_req <= DIR_LEFT;
        else if (key_edge[0]) dir_req <= DIR_RIGHT;
    end
end

endmodule
