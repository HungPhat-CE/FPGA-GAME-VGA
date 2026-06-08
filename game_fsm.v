module game_fsm(
    input  wire clk, rst,
    input  wire cmd_start, cmd_pause, cmd_reset, 
    input  wire init_done, 
    input  wire collision_wall, collision_self, 
    output wire [2:0] game_state,
    output wire st_idle, st_init, st_play, st_pause, st_gameover
);

// STATE DEFINE
localparam S_IDLE      = 3'd0;
localparam S_INIT      = 3'd1;
localparam S_PLAY      = 3'd2;
localparam S_PAUSE     = 3'd3;
localparam S_GAME_OVER = 3'd4;

reg [2:0] state_cur, state_nxt;

// 1. SEQUENTIAL
always @(posedge clk or posedge rst) begin
    if (rst)
        state_cur <= S_IDLE;
    else
        state_cur <= state_nxt;
end

// 2. NEXT STATE LOGIC
always @(*) begin
    state_nxt = state_cur; // Mac dinh giu nguyen trang thai

    // cmd_reset co uu tien cao nhat
    if (cmd_reset) begin
        state_nxt = S_IDLE;
    end 
    else begin
        case(state_cur)
            S_IDLE: begin
                if (cmd_start)
                    state_nxt = S_INIT;
            end

            S_INIT: begin
                // Cho snake_controller khoi tao xong du lieu van choi
                if (init_done)
                    state_nxt = S_PLAY;
            end

            S_PLAY: begin
                if (collision_self || collision_wall)
                    state_nxt = S_GAME_OVER;
                else if (cmd_pause)
                    state_nxt = S_PAUSE;
            end

            S_PAUSE: begin
                // Nhan them xung cmd_pause de tiep tuc choi
                if (cmd_pause) 
                    state_nxt = S_PLAY;
            end

            S_GAME_OVER: begin
                if (cmd_start)
                    state_nxt = S_INIT;
            end

            default: begin
                state_nxt = S_IDLE;
            end
        endcase
    end
end

// OUTPUT
assign game_state  = state_cur;
assign st_idle     = (state_cur == S_IDLE);
assign st_init     = (state_cur == S_INIT);
assign st_play     = (state_cur == S_PLAY);
assign st_pause    = (state_cur == S_PAUSE);
assign st_gameover = (state_cur == S_GAME_OVER);

endmodule
