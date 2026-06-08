module clk_divider (
    input  wire clk_50M,
    input  wire rst,

    output reg  clk_25M,
    output reg  frame_pulse 
);

// 25MHz CLOCK
// Dung cho VGA pixel clock va toan bo game logic
always @(posedge clk_50M or posedge rst) begin
    if (rst)
        clk_25M <= 0;
    else
        clk_25M <= ~clk_25M;
end

// 60Hz FRAME PULSE
// Dem tren clk_25M de dong bo voi VGA va game logic
reg [18:0] counter; // 19 bit du de chua gia tri 416666

always @(posedge clk_25M or posedge rst) begin
    if (rst) begin
        counter     <= 0;
        frame_pulse <= 0;
    end else begin
        if (counter == 19'd416666) begin
            counter     <= 0;
            frame_pulse <= 1'b1;
        end else begin
            counter     <= counter + 1;
            frame_pulse <= 0;
        end
    end
end

endmodule
