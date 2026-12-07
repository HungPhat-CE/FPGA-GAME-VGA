// =====================================================================
// wm8731_config: cau hinh codec am thanh WM8731 tren DE2 qua I2C (~100 kHz)
// mot lan sau reset.
//
// Moi lenh ghi gom 3 byte: dia chi chip 0x34 (ghi), 2 byte = {thanh ghi 7 bit,
// du lieu 9 bit}. Bo qua bit ACK (codec tren kit luon tra loi).
//
// Cau hinh: tat line-in/mic/ADC, bat DAC -> headphone/line-out, giao tiep
// I2S 16 bit, codec o che do slave (FPGA cap AUD_XCK, BCLK, LRCK).
// =====================================================================
module wm8731_config #(
    parameter DIV      = 6'd62,         // 25 MHz / 4 / 63 ~ 99 kHz SCL
    parameter WAIT_LOG = 20             // cho ~42 ms sau reset truoc khi ghi
)(
    input  wire clk,
    input  wire rst,
    output reg  i2c_sclk,
    inout  wire i2c_sdat,
    output reg  done
);

function [15:0] cfg_word;
    input [3:0] i;
    case (i)
        4'd0:    cfg_word = 16'h1E00;   // R15 reset
        4'd1:    cfg_word = 16'h0080;   // R0  tat line-in trai
        4'd2:    cfg_word = 16'h0280;   // R1  tat line-in phai
        4'd3:    cfg_word = 16'h0570;   // R2  headphone 2 kenh, -9 dB
        4'd4:    cfg_word = 16'h0812;   // R4  DAC -> out, tat mic
        4'd5:    cfg_word = 16'h0A00;   // R5  bo mute DAC
        4'd6:    cfg_word = 16'h0C67;   // R6  tat nguon line-in, mic, ADC, osc, clkout
        4'd7:    cfg_word = 16'h0E02;   // R7  I2S, 16 bit, slave
        4'd8:    cfg_word = 16'h1000;   // R8  che do thuong, 256 fs
        default: cfg_word = 16'h1201;   // R9  kich hoat
    endcase
endfunction
localparam N_WORDS = 4'd10;

reg sda_rel;                            // 1: tha noi (len 1 nho dien tro keo)
assign i2c_sdat = sda_rel ? 1'bz : 1'b0;

localparam ST_WAIT = 3'd0, ST_START = 3'd1, ST_BITS = 3'd2,
           ST_STOP = 3'd3, ST_GAP = 3'd4, ST_DONE = 3'd5;

reg [2:0]  st;
reg [5:0]  div;
reg [1:0]  ph;
reg [3:0]  widx;
reg [4:0]  bidx;
reg [WAIT_LOG-1:0] wcnt;

wire [15:0] w     = cfg_word(widx);
// 27 bit: dia chi, ACK, byte cao, ACK, byte thap, ACK (ACK = tha noi)
wire [26:0] frame = {8'h34, 1'b1, w[15:8], 1'b1, w[7:0], 1'b1};
wire        tick  = (div == DIV);

always @(posedge clk or posedge rst) begin
    if (rst) begin
        st       <= ST_WAIT;
        div      <= 6'd0;
        ph       <= 2'd0;
        widx     <= 4'd0;
        bidx     <= 5'd0;
        wcnt     <= {WAIT_LOG{1'b0}};
        i2c_sclk <= 1'b1;
        sda_rel  <= 1'b1;
        done     <= 1'b0;
    end else begin
        div <= tick ? 6'd0 : div + 6'd1;
        case (st)
            ST_WAIT: begin
                wcnt <= wcnt + 1'b1;
                if (&wcnt) st <= ST_START;
            end
            ST_START: if (tick) begin
                ph <= ph + 2'd1;
                case (ph)
                    2'd0: begin i2c_sclk <= 1'b1; sda_rel <= 1'b1; end
                    2'd1: sda_rel  <= 1'b0;             // START: SDA xuong khi SCL cao
                    2'd2: i2c_sclk <= 1'b0;
                    default: begin ph <= 2'd0; bidx <= 5'd0; st <= ST_BITS; end
                endcase
            end
            ST_BITS: if (tick) begin
                ph <= ph + 2'd1;
                case (ph)
                    2'd0: sda_rel  <= frame[5'd26 - bidx];
                    2'd1: i2c_sclk <= 1'b1;
                    2'd2: ;
                    default: begin
                        i2c_sclk <= 1'b0;
                        if (bidx == 5'd26) st <= ST_STOP;
                        else               bidx <= bidx + 5'd1;
                    end
                endcase
            end
            ST_STOP: if (tick) begin
                ph <= ph + 2'd1;
                case (ph)
                    2'd0: sda_rel  <= 1'b0;
                    2'd1: i2c_sclk <= 1'b1;
                    2'd2: sda_rel  <= 1'b1;             // STOP: SDA len khi SCL cao
                    default: begin ph <= 2'd0; bidx <= 5'd0; st <= ST_GAP; end
                endcase
            end
            ST_GAP: if (tick) begin
                bidx <= bidx + 5'd1;
                if (bidx == 5'd31) begin
                    if (widx == N_WORDS - 4'd1) st <= ST_DONE;
                    else begin
                        widx <= widx + 4'd1;
                        st   <= ST_START;
                    end
                end
            end
            default: done <= 1'b1;
        endcase
    end
end

endmodule
