module score_counter (
    input  wire        clk,
    input  wire        rst,          
    input  wire        score_inc,
    input  wire        score_reset,

    output reg  [9:0]  score_bin,
    output wire [15:0] score_bcd,     

    output wire [6:0]  hex0,
    output wire [6:0]  hex1,
    output wire [6:0]  hex2,
    output wire [6:0]  hex3
);

// EDGE DETECT
// Phat hien canh len cua score_inc
reg score_inc_d;

always @(posedge clk or posedge rst) begin
    if (rst)
        score_inc_d <= 1'b0;
    else
        score_inc_d <= score_inc;
end

wire score_inc_pulse = score_inc & ~score_inc_d;

// Diem toi da la 999: ca diem nhi phan lan BCD deu dung o 999
wire score_max = (score_bin == 10'd999);

// BINARY SCORE
// Luu diem dang nhi phan cho game logic
always @(posedge clk or posedge rst) begin
    if (rst)
        score_bin <= 10'd0;
    else if (score_reset)
        score_bin <= 10'd0;
    else if (score_inc_pulse && !score_max)
        score_bin <= score_bin + 10'd1;
end

// BCD SCORE
// Luu diem dang BCD de hien thi LED 7 doan
reg [3:0] d0, d1, d2, d3;

always @(posedge clk or posedge rst) begin
    if (rst) begin
        d0 <= 0;
        d1 <= 0;
        d2 <= 0;
        d3 <= 0;
    end
    else if (score_reset) begin
        d0 <= 0;
        d1 <= 0;
        d2 <= 0;
        d3 <= 0;
    end
    else if (score_inc_pulse && !score_max) begin
        if (d0 == 9) begin
            d0 <= 0;

            if (d1 == 9) begin
                d1 <= 0;

                if (d2 == 9) begin
                    d2 <= 0;

                    if (d3 < 9)
                        d3 <= d3 + 4'd1;
                end
                else begin
                    d2 <= d2 + 4'd1;
                end
            end
            else begin
                d1 <= d1 + 4'd1;
            end
        end
        else begin
            d0 <= d0 + 4'd1;
        end
    end
end

assign score_bcd = {d3, d2, d1, d0};

// 7-SEG
// Giai ma BCD sang LED 7 doan
function [6:0] seg;
    input [3:0] b;
    begin
        case (b)
            0:       seg = 7'b1000000;
            1:       seg = 7'b1111001;
            2:       seg = 7'b0100100;
            3:       seg = 7'b0110000;
            4:       seg = 7'b0011001;
            5:       seg = 7'b0010010;
            6:       seg = 7'b0000010;
            7:       seg = 7'b1111000;
            8:       seg = 7'b0000000;
            9:       seg = 7'b0010000;
            default: seg = 7'b1111111;
        endcase
    end
endfunction

assign hex0 = seg(d0);
assign hex1 = seg(d1);
assign hex2 = seg(d2);
assign hex3 = seg(d3);

endmodule
