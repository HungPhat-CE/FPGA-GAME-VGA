// =====================================================================
// score_ctr: diem BCD 4 chu so (toi da 9999) dung chung cho cac game.
// add_go cong add_n (0..15) diem; diem duoc cong vao BCD tung diem mot moi
// chu ky, nen nhieu lan cong lien tiep khong bi mat.
// =====================================================================
module score_ctr (
    input  wire        clk,
    input  wire        rst,
    input  wire        clr,        // ve 0 (luc khoi tao van moi)
    input  wire        add_go,
    input  wire [3:0]  add_n,
    output reg  [15:0] score
);

function [15:0] bcd_inc;
    input [15:0] v;
    reg [3:0] d0, d1, d2, d3;
    begin
        d0 = v[3:0]; d1 = v[7:4]; d2 = v[11:8]; d3 = v[15:12];
        if (d0 != 4'd9) d0 = d0 + 4'd1;
        else begin
            d0 = 4'd0;
            if (d1 != 4'd9) d1 = d1 + 4'd1;
            else begin
                d1 = 4'd0;
                if (d2 != 4'd9) d2 = d2 + 4'd1;
                else begin
                    d2 = 4'd0;
                    d3 = d3 + 4'd1;
                end
            end
        end
        bcd_inc = {d3, d2, d1, d0};
    end
endfunction

reg [6:0] left;                     // diem con cho cong
wire      dec = (left != 7'd0);

always @(posedge clk or posedge rst) begin
    if (rst) begin
        score <= 16'h0000;
        left  <= 7'd0;
    end else if (clr) begin
        score <= 16'h0000;
        left  <= 7'd0;
    end else begin
        left <= left - {6'd0, dec} + (add_go ? {3'd0, add_n} : 7'd0);
        if (dec && score != 16'h9999)
            score <= bcd_inc(score);
    end
end

endmodule
