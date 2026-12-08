// =====================================================================
// pll_25m (model mo phong): thay cho IP/pll_25m.v (altpll) khi chay
// testbench. Cung cong va cung hanh vi o muc chu ky: c0 = CLOCK_50 / 2,
// c1 = c0 dao pha (180 do), locked len 1 sau 16 chu ky clock vao.
// Model altpll cua altera_mf chinh xac hon nhung lam mo phong cham ~10 lan;
// chi dung file nay cho mo phong, Quartus luon dung IP/pll_25m.v.
// =====================================================================
module pll_25m (
    input  wire inclk0,
    output reg  c0,
    output wire c1,
    output reg  locked
);

reg [3:0] n;
initial begin
    c0     = 1'b0;
    locked = 1'b0;
    n      = 4'd0;
end

always @(posedge inclk0) begin
    c0 <= ~c0;
    if (n != 4'd15) n <= n + 4'd1;
    else            locked <= 1'b1;
end

assign c1 = ~c0;

endmodule
