module food_generator #(
    parameter Max_len = 64,
    parameter [5:0] MAP_W = 6'd40,
    parameter [4:0] MAP_H = 5'd30,
    parameter [7:0] MAX_TRY = 8'd20
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        spawn_req,
    input  wire        st_play,       

    input  wire [Max_len*6-1:0] body_x,
    input  wire [Max_len*5-1:0] body_y,
    input  wire [6:0]  snake_len,

    output wire [5:0]  food_x,       
    output wire [4:0]  food_y,
    output wire        food_valid     
);

// Luu toa do moi va trang thai san sang
reg [5:0] food_x_reg;
reg [4:0] food_y_reg;
reg       internal_ready;

// Moi chi hien thi khi da san sang va game dang chay
assign food_x     = food_x_reg;
assign food_y     = food_y_reg;
assign food_valid = internal_ready && st_play;

// 1. LFSR RANDOM
reg [15:0] lfsr_x, lfsr_y;
wire fb_x = lfsr_x[15] ^ lfsr_x[13] ^ lfsr_x[12] ^ lfsr_x[10];
wire fb_y = lfsr_y[15] ^ lfsr_y[13] ^ lfsr_y[12] ^ lfsr_y[10];

wire [15:0] next_x = {lfsr_x[14:0], fb_x};
wire [15:0] next_y = {lfsr_y[14:0], fb_y};

// 1.1. RANGE LIMITER
// Tao toa do nam trong vung choi x 1..38, y 1..28.
// Gia tri ngoai vung bi loai va lay so LFSR ke tiep (rejection sampling),
// nhu vay moi o trong vung choi co xac suat xuat hien nhu nhau.
localparam [5:0] PLAY_W = MAP_W - 6'd2;
localparam [4:0] PLAY_H = MAP_H - 5'd2;

wire [5:0] raw_x = next_x[5:0];
wire [4:0] raw_y = next_y[4:0];
wire       raw_in_range = (raw_x < PLAY_W) && (raw_y < PLAY_H);

// 2. EDGE DETECT
// Phat hien canh len cua spawn_req
reg spawn_d;
wire spawn_edge = spawn_req & ~spawn_d;

always @(posedge clk or posedge rst) begin
    if (rst)
        spawn_d <= 1'b0;
    else
        spawn_d <= spawn_req;
end

// 3. OVERLAP CHECK
// Kiem tra moi co trung voi than ran hay khong
reg [5:0] cand_x;
reg [4:0] cand_y;
reg       body_overlap;
integer i;

always @(*) begin
    body_overlap = 1'b0;

    for (i = 0; i < Max_len; i = i + 1) begin
        if (i < snake_len) begin
            if ((cand_x == body_x[i*6 +: 6]) &&
                (cand_y == body_y[i*5 +: 5]))
                body_overlap = 1'b1;
        end
    end
end

// 4. FSM
// Dieu khien qua trinh tim va dat vi tri moi
localparam IDLE   = 2'd0;
localparam SEARCH = 2'd1;
localparam CHECK  = 2'd2;
localparam PLACE  = 2'd3;

reg [1:0] state;
reg [7:0] try_cnt;

always @(posedge clk or posedge rst) begin
    if (rst) begin
        state          <= IDLE;
        food_x_reg     <= 6'd15;
        food_y_reg     <= 5'd15;
        internal_ready <= 1'b1;
        try_cnt        <= 0;
        cand_x         <= 0;
        cand_y         <= 0;
        lfsr_x         <= 16'hACE1;
        lfsr_y         <= 16'hBEEF;
    end else begin
        case (state)
            IDLE: begin
                if (spawn_edge) begin
                    internal_ready <= 1'b0;
                    try_cnt        <= 0;
                    state          <= SEARCH;
                end

                lfsr_x <= next_x;
                lfsr_y <= next_y;
            end

            SEARCH: begin
                lfsr_x <= next_x;
                lfsr_y <= next_y;

                // Chi nhan so ngau nhien nam trong vung choi
                if (raw_in_range) begin
                    cand_x <= raw_x + 6'd1;
                    cand_y <= raw_y + 5'd1;
                    state  <= CHECK;
                end
            end

            CHECK: begin
                if (!body_overlap) begin
                    state <= PLACE;
                end else if (try_cnt == MAX_TRY) begin
                    // Het so lan thu: thu vi tri mac dinh (10, 10), van kiem tra trung than ran
                    cand_x  <= 6'd10;
                    cand_y  <= 5'd10;
                    try_cnt <= try_cnt + 8'd1;
                end else if (try_cnt > MAX_TRY) begin
                    // Vi tri mac dinh cung trung than ran: tim lai tu dau
                    try_cnt <= 8'd0;
                    state   <= SEARCH;
                end else begin
                    try_cnt <= try_cnt + 8'd1;
                    state   <= SEARCH;
                end
            end

            PLACE: begin
                food_x_reg     <= cand_x;
                food_y_reg     <= cand_y;
                internal_ready <= 1'b1;
                state          <= IDLE;
            end

            default: begin
                state <= IDLE;
            end
        endcase
    end
end

endmodule
