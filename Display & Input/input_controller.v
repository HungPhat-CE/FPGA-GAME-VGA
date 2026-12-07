module input_controller #(
    parameter DEBOUNCE_LIM = 20'd500_000,
    parameter DIR_RIGHT = 2'b00,
    parameter DIR_LEFT  = 2'b01,
    parameter DIR_UP    = 2'b10,
    parameter DIR_DOWN  = 2'b11
)(
    input clk, rst,
    input dir_reset,            // Dat lai huong ve RIGHT khi bat dau van moi (st_init)
    input [3:0] key_raw,
    input [3:0] sw_raw,
    output reg         cmd_start,
    output reg         cmd_pause,
    output reg         cmd_reset,
    output reg  [1:0]  direction
);

//SYNC (Dong bo tin hieu, chong hien tuong metastability)
reg [3:0] key_s0, key_s1;
reg [3:0] sw_s0,  sw_s1;

always @(posedge clk or posedge rst) begin
    if (rst) begin
        {key_s1, key_s0} <= 0;
        {sw_s1,  sw_s0}  <= 0;
    end else begin
        key_s0 <= key_raw; key_s1 <= key_s0;
        sw_s0  <= sw_raw;  sw_s1  <= sw_s0;
    end
end

//DEBOUNCE (Loc nhieu cho 7 switch/nut nhan)
reg [19:0] cnt [0:6];
reg [6:0] db;

wire [6:0] raw = {sw_s1[2:0], ~key_s1[3:0]}; 

genvar g;
generate
    for (g = 0; g < 7; g = g + 1) begin : DB_GEN
        always @(posedge clk or posedge rst) begin
            if (rst) begin
                cnt[g] <= 0;
                db[g]  <= 0;
            end else begin
                if (raw[g] != db[g]) begin
                    if (cnt[g] >= DEBOUNCE_LIM) begin
                        db[g]  <= raw[g];
                        cnt[g] <= 0;
                    end else cnt[g] <= cnt[g] + 20'd1;
                end else cnt[g] <= 0;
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
always @(posedge clk or posedge rst) begin
    if (rst) begin
        sw_prev <= 0;
        {cmd_start, cmd_pause, cmd_reset} <= 0;
    end else begin
        sw_prev <= {sw_reset, sw_pause, sw_start};
        cmd_start <= sw_start & ~sw_prev[0];
        cmd_pause <= sw_pause & ~sw_prev[1];
        cmd_reset <= sw_reset & ~sw_prev[2];
    end
end

//DIRECTION LOGIC (Chan quay dau 180 do)
always @(posedge clk or posedge rst) begin
    if(rst) begin
        direction <= DIR_RIGHT;
    end else if (dir_reset) begin
        // Van moi: ran bat dau di sang phai, khong giu huong cua van truoc
        direction <= DIR_RIGHT;
    end else begin
        if      (key_up    && (direction != DIR_DOWN))  direction <= DIR_UP;
        else if (key_down  && (direction != DIR_UP))    direction <= DIR_DOWN;
        else if (key_left  && (direction != DIR_RIGHT)) direction <= DIR_LEFT;
        else if (key_right && (direction != DIR_LEFT))  direction <= DIR_RIGHT;
    end
end

endmodule
