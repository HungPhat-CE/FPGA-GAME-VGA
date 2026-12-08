// =====================================================================
// grid_ram: ban do luoi cua man choi, nam trong bo nho M4K.
//
// Dia chi = {y[4:0], x[5:0]} (2048 o, dung 40 x 28 o).
// Moi o 8 bit:
//   [7:6] loai o : 00 trong, 01 than ran, 10 tuong
//   [5:4] huong ve phia dau ran (front)
//   [3:2] huong ve phia duoi ran (back)
//   [1]   vet "moi dang nuot" (bulge) di chuyen doc than ran
//   [0]   soc mau xen ke giua cac dot
//
// Cong A: game_engine doc/ghi, doc co thanh ghi (tre 1 chu ky).
// Cong B: renderer chi doc, them thanh ghi ra trong M4K (tre 2 chu ky) de
// duong tu RAM sang logic ve ngan lai; renderer gui dia chi som 1 pixel.
// =====================================================================
module grid_ram (
    input  wire        clk,

    input  wire [10:0] addr_a,
    input  wire        we_a,
    input  wire [7:0]  din_a,
    output reg  [7:0]  dout_a,

    input  wire [10:0] addr_b,
    output reg  [7:0]  dout_b
);

reg [7:0] mem [0:2047];

// Gia tri ban dau: tat ca o deu trong (Quartus nap vao M4K khi cau hinh FPGA)
integer k;
initial begin
    for (k = 0; k < 2048; k = k + 1)
        mem[k] = 8'h00;
end

always @(posedge clk) begin
    if (we_a)
        mem[addr_a] <= din_a;
    dout_a <= mem[addr_a];
end

reg [7:0] q_b;
always @(posedge clk) begin
    q_b    <= mem[addr_b];
    dout_b <= q_b;
end

endmodule
