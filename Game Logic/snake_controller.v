module snake_controller#(
    parameter MAX_LEN = 64,
    parameter INIT_LEN = 7'd3,

    parameter INIT_HEAD_X = 6'd22,
    parameter INIT_HEAD_Y = 5'd15,

    parameter DIR_RIGHT = 2'b00,
    parameter DIR_LEFT  = 2'b01,
    parameter DIR_UP    = 2'b10,
    parameter DIR_DOWN  = 2'b11,

    parameter GRID_COLS = 40,
    parameter GRID_ROWS = 30
)(
    input clk,
    input rst,

    input st_init,
    input st_play,

    input tick_pulse,
    input [1:0] dir_in,

    input [5:0] food_x,
    input [4:0] food_y,

    output reg [5:0] head_x_out,
    output reg [4:0] head_y_out,

    output reg [MAX_LEN*6-1:0] body_x,
    output reg [MAX_LEN*5-1:0] body_y,

    output reg [6:0] snake_len,
    output reg ate_food,
    output reg collision_wall,
    output reg collision_self,
    output reg init_done
);

// HEAD
// Lay toa do dau ran tu phan tu dau tien cua mang body
wire [5:0] bx0 = body_x[5:0];
wire [4:0] by0 = body_y[4:0];

always @(*) begin
    head_x_out = bx0;
    head_y_out = by0;
end

// DIRECTION
// Luu huong hien tai va huong tiep theo cua ran
reg [1:0] cur_dir, nxt_dir;

function valid_dir;
    input [1:0] n, c;
    begin
        case (c)
            DIR_RIGHT: valid_dir = (n != DIR_LEFT);
            DIR_LEFT : valid_dir = (n != DIR_RIGHT);
            DIR_UP   : valid_dir = (n != DIR_DOWN);
            DIR_DOWN : valid_dir = (n != DIR_UP);
            default  : valid_dir = 1'b1;
        endcase
    end
endfunction

always @(posedge clk or posedge rst) begin
    if (rst) begin
        cur_dir <= DIR_RIGHT;
        nxt_dir <= DIR_RIGHT;
    end 
    else if (st_init) begin
        cur_dir <= DIR_RIGHT;
        nxt_dir <= DIR_RIGHT;
    end 
    else begin
        // O chu ky co tick, huong vua di se la nxt_dir: so sanh voi huong do
        if (valid_dir(dir_in, (tick_pulse && st_play) ? nxt_dir : cur_dir))
            nxt_dir <= dir_in;

        if (tick_pulse && st_play)
            cur_dir <= nxt_dir;
    end
end

// NEXT HEAD
// Tinh toa do moi cua dau ran theo huong se di (nxt_dir), de lenh doi huong
// co tac dung ngay o tick ke tiep. cur_dir la huong vua di, dung de chan
// quay dau 180 do trong valid_dir.
reg [5:0] new_hx;
reg [4:0] new_hy;

always @(*) begin
    new_hx = bx0;
    new_hy = by0;

    case (nxt_dir)
        DIR_RIGHT: new_hx = bx0 + 6'd1;
        DIR_LEFT : new_hx = bx0 - 6'd1;
        DIR_UP   : new_hy = by0 - 5'd1;
        DIR_DOWN : new_hy = by0 + 5'd1;
    endcase
end

// WALL COLLISION
// Kiem tra va cham bien man hinh
wire wall_hit = (new_hx >= GRID_COLS) || (new_hy >= GRID_ROWS) ||
                (bx0 == 0 && nxt_dir == DIR_LEFT) ||
                (by0 == 0 && nxt_dir == DIR_UP);

// FOOD CHECK
// Kiem tra ran co an moi hay khong
wire food_eat = (new_hx == food_x) && (new_hy == food_y);

// SELF COLLISION
// Kiem tra dau ran co cham vao than hay khong
reg self_hit;
integer j;

always @(*) begin
    self_hit = 1'b0;

    // Dot duoi se roi di trong tick nay neu ran khong an moi, nen dau ran
    // duoc phep di vao o duoi. Khi an moi (va ran con dai them duoc) thi duoi giu nguyen.
    for (j = 1; j < MAX_LEN; j = j + 1) begin
        if ((j < snake_len - 7'd1) ||
            (food_eat && (snake_len < MAX_LEN) && (j == snake_len - 7'd1))) begin
            if ((body_x[j*6 +: 6] == new_hx) &&
                (body_y[j*5 +: 5] == new_hy))
                self_hit = 1'b1;
        end
    end
end

// MAIN FSM
// Xu ly khoi tao, di chuyen, an moi va va cham
integer i;
reg init_flag;

always @(posedge clk or posedge rst) begin
    if (rst) begin
        snake_len      <= INIT_LEN;
        ate_food       <= 1'b0;
        collision_wall <= 1'b0;
        collision_self <= 1'b0;
        init_done      <= 1'b0;
        init_flag      <= 1'b0;

        // Khoi tao ran nam ngang, dau ran o ben phai
        for (i = 0; i < MAX_LEN; i = i + 1) begin
            if (i < INIT_LEN)
                body_x[i*6 +: 6] <= INIT_HEAD_X - i[5:0]; 
            else
                body_x[i*6 +: 6] <= 6'd0;
            
            body_y[i*5 +: 5] <= INIT_HEAD_Y;
        end
    end
    else begin
        // ate_food chi len 1 trong dung 1 chu ky clock, de an 2 moi o 2 tick
        // lien tiep van tao 2 canh len (cong diem va sinh moi ca 2 lan)
        ate_food <= 1'b0;

        // INIT
        // Khoi tao lai du lieu cho van choi moi
        if (st_init && !init_flag) begin
            init_flag <= 1'b1;
            init_done <= 1'b1;

            snake_len <= INIT_LEN;

            collision_wall <= 1'b0;
            collision_self <= 1'b0;

            for (i = 0; i < MAX_LEN; i = i + 1) begin
                if (i < INIT_LEN)
                    body_x[i*6 +: 6] <= INIT_HEAD_X - i[5:0];
                else
                    body_x[i*6 +: 6] <= 6'd0;

                body_y[i*5 +: 5] <= INIT_HEAD_Y;
            end
        end 

        // PLAY
        // Cap nhat ran moi khi co tick_pulse
        else if (st_play && tick_pulse) begin
            collision_wall <= 1'b0;
            collision_self <= 1'b0;

            if (wall_hit)
                collision_wall <= 1'b1;

            else if (self_hit)
                collision_self <= 1'b1;

            else begin
                // SHIFT BODY
                // Dich than ran theo vi tri phan tu phia truoc
                for (i = MAX_LEN-1; i > 0; i = i - 1) begin
                    body_x[i*6 +: 6] <= body_x[(i-1)*6 +: 6];
                    body_y[i*5 +: 5] <= body_y[(i-1)*5 +: 5];
                end

                // NEW HEAD
                // Gan toa do moi cho dau ran
                body_x[0 +: 6] <= new_hx;
                body_y[0 +: 5] <= new_hy;

                // FOOD
                // Tang chieu dai ran khi an moi
                if (food_eat) begin
                    ate_food <= 1'b1;

                    if (snake_len < MAX_LEN)
                        snake_len <= snake_len + 7'd1;
                end
            end
        end 

        // RESET INIT FLAG
        // Xoa co init khi thoat khoi trang thai st_init
        else if (!st_init) begin
            init_flag <= 1'b0;
            init_done <= 1'b0;
        end
    end
end

endmodule
