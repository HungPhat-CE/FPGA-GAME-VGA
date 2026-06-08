module game_tick #(
    // Mac dinh 60Hz / 30 = 2 buoc/giay
    parameter TICK_FRAMES = 6'd30
)(
    input  wire        clk,         // 25MHz clock
    input  wire        rst,
    input  wire        active,      // game dang chay
    input  wire        frame_pulse, // xung 60Hz
    input  wire [9:0]  score_bin,

    output reg         tick_pulse   // xung di chuyen 1 chu ky
);

// 1. LOOK-UP TABLE
// Chon so frame cho moi lan ran di chuyen
reg [5:0] tick_frames;

always @(posedge clk or posedge rst) begin
    if (rst)
        tick_frames <= TICK_FRAMES;
    else begin
        case (score_bin)
            10'd0:   tick_frames <= 6'd30; // 2 buoc/s
            10'd1:   tick_frames <= 6'd20; // 3 buoc/s
            10'd2:   tick_frames <= 6'd15; // 4 buoc/s
            default: tick_frames <= 6'd12; // 5 buoc/s
        endcase
    end
end

// 2. GAME COUNTER
// Chi dem khi co frame_pulse
reg [5:0] frame_counter;

always @(posedge clk or posedge rst) begin
    if (rst) begin
        frame_counter <= 6'd0;
        tick_pulse    <= 1'b0;
    end
    else if (!active) begin
        frame_counter <= 6'd0;
        tick_pulse    <= 1'b0;
    end
    else begin
        tick_pulse <= 1'b0;

        if (frame_pulse) begin
            if (frame_counter >= tick_frames - 6'd1) begin
                frame_counter <= 6'd0;
                tick_pulse    <= 1'b1;
            end
            else begin
                frame_counter <= frame_counter + 6'd1;
            end
        end
    end
end

endmodule
