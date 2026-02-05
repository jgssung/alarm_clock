//==========================
// Top Module: LCD_COUNTER_REFACTORED
//==========================

module LCD_COUNTER(
    input clk,
    input resetn,
    input [9:0] btn,
    input key_a,
    output [6:0] fnd_seg,
    output [3:0] fnd_com,
    output lcd_e,
    output [7:0] lcd_data,
    output lcd_rs,
    output lcd_rw
);

    wire [3:0] fnd_val0, fnd_val1, fnd_val2, fnd_val3;
    wire [4:0] hour_set;
    wire [5:0] min_set;
    wire [4:0] hour;
    wire [5:0] min, sec;
    wire clk_100hz;

    // LCD initialization FSM
    reg [2:0] lcd_state;
    reg [8:0] lcd_cnt;
    reg [7:0] lcd_data_reg;
    reg lcd_rs_reg, lcd_rw_reg;
    reg lcd_e_reg;
    reg [15:0] clk_div_cnt;
    reg clk_100hz_reg;

    assign lcd_data = lcd_data_reg;
    assign lcd_rs = lcd_rs_reg;
    assign lcd_rw = lcd_rw_reg;
    assign lcd_e = clk_100hz_reg;

    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            clk_div_cnt <= 0;
            clk_100hz_reg <= 0;
        end else if (clk_div_cnt >= 4999) begin
            clk_div_cnt <= 0;
            clk_100hz_reg <= ~clk_100hz_reg;
        end else begin
            clk_div_cnt <= clk_div_cnt + 1;
        end
    end

    // LCD initialization FSM (simplified placeholder)
    always @(posedge clk_100hz_reg or negedge resetn) begin
        if (!resetn) begin
            lcd_state <= 0;
            lcd_cnt <= 0;
            lcd_data_reg <= 8'h00;
            lcd_rs_reg <= 1'b0;
            lcd_rw_reg <= 1'b0;
        end else begin
            lcd_cnt <= lcd_cnt + 1;
            case (lcd_state)
                0: begin lcd_data_reg <= 8'b00111100; lcd_rs_reg <= 0; lcd_rw_reg <= 0; if (lcd_cnt > 30) begin lcd_cnt <= 0; lcd_state <= 1; end end
                1: begin lcd_data_reg <= 8'b00001100; lcd_rs_reg <= 0; lcd_rw_reg <= 0; if (lcd_cnt > 30) begin lcd_cnt <= 0; lcd_state <= 2; end end
                2: begin lcd_data_reg <= 8'b00000110; lcd_rs_reg <= 0; lcd_rw_reg <= 0; if (lcd_cnt > 30) begin lcd_cnt <= 0; lcd_state <= 3; end end
                3: begin lcd_data_reg <= 8'b10000000; lcd_rs_reg <= 0; lcd_rw_reg <= 0; if (lcd_cnt > 30) begin lcd_cnt <= 0; lcd_state <= 4; end end
                4: begin lcd_data_reg <= 8'h30; lcd_rs_reg <= 1; lcd_rw_reg <= 0; end
                default: begin lcd_data_reg <= 8'h20; lcd_rs_reg <= 1; lcd_rw_reg <= 0; end
            endcase
        end
    end

    // Button input handler
    wire [9:0] btn_clean;
    reg [3:0] input_vals[3:0];
    reg [3:0] current_idx;
    reg [9:0] btn_prev;

    integer i;
    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            input_vals[0] <= 4'd15;
            input_vals[1] <= 4'd15;
            input_vals[2] <= 4'd15;
            input_vals[3] <= 4'd15;
            current_idx <= 0;
            btn_prev <= 0;
        end else begin
            for (i = 0; i < 10; i = i + 1) begin
                if (btn[i] && !btn_prev[i]) begin
                    input_vals[3] <= input_vals[2];
                    input_vals[2] <= input_vals[1];
                    input_vals[1] <= input_vals[0];
                    input_vals[0] <= i[3:0];
                end
            end
            btn_prev <= btn;
        end
    end

    assign fnd_val0 = input_vals[0];
    assign fnd_val1 = input_vals[1];
    assign fnd_val2 = input_vals[2];
    assign fnd_val3 = input_vals[3];

endmodule
