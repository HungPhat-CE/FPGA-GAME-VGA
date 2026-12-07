module clk_divider (
    input  wire clk_50M,
    input  wire rst,

    output reg  clk_25M
);

// 25MHz CLOCK
// Dung cho VGA pixel clock va toan bo game logic.
// Xung nhip theo khung hinh (frame_pulse) nay do vga_sync tao ra, de nhip
// game trung khop voi tung khung hinh VGA.
always @(posedge clk_50M or posedge rst) begin
    if (rst)
        clk_25M <= 0;
    else
        clk_25M <= ~clk_25M;
end

endmodule
