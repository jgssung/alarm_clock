module ALARM(
    input CLK, CLK2, RESETN,
    input [9:0] button,
    input [1:0] bus_switch,
    input button_a, button_f,
    input ALARM_SW,  // New input for alarm ON/OFF control (PIN_92)
    output wire LCD_E, LCD_RS, LCD_RW,
    output reg [7:0] LCD_DATA,
    output PIEZO,
    output reg [6:0] fnd_seg,
    output reg [3:0] fnd_com,
    output wire [6:0] fnd_sensor  // FND sensor output (7-segment)
);

    // Register declarations
    reg [6:0] HOUR, MIN, SEC;
    reg [6:0] C_HOUR, C_MIN, C_SEC;
    reg [6:0] A_HOUR, A_MIN, A_SEC;
    reg [1:0] mode;  // 0: Clock, 1: Current Time Setting, 2: Alarm Setting
    reg alarm_on;
    reg [3:0] fnd0, fnd1, fnd2, fnd3;
    reg [1:0] fnd_cnt;
    reg [3:0] fnd_data;
    reg [3:0] fnd_sel;
    reg [19:0] lcd_cnt;
    reg [3:0] lcd_state;
    reg [9:0] button_prev;
    wire [9:0] button_db;
    reg CLK_100HZ;
    integer CNT_100HZ;
    reg [7:0] BUFF, BUFF1, BUFF2, BUFF3, BUFF4, BUFF5;
    reg [7:0] C_BUFF, C_BUFF1, C_BUFF2, C_BUFF3, C_BUFF4, C_BUFF5;
    reg [7:0] A_BUFF, A_BUFF1, A_BUFF2, A_BUFF3, A_BUFF4, A_BUFF5;
    reg [3:0] H10, H1, M10, M1, S10, S1;
    reg [3:0] C_H10, C_H1, C_M10, C_M1, C_S10, C_S1;
    reg [3:0] A_H10, A_H1, A_M10, A_M1, A_S10, A_S1;
    reg LCD_RS_reg, LCD_RW_reg;
    reg flag;
    reg time_valid;  // Time validity check result
    reg time_checked;  // Whether time validity was checked with A key
    reg fnd_clear_flag;  // FND clear flag
    reg alarm_ringing;  // Alarm ringing state
    reg f_key_used;  // F key usage status
    reg use_delayed_time;  // Whether to use delayed time
    reg [6:0] DELAYED_A_HOUR, DELAYED_A_MIN, DELAYED_A_SEC;  // Alarm time delayed by F key

    // Parameters
    parameter DELAY = 3'b000, 
        FUNCTION_SET = 3'b001, 
        ENTRY_MODE = 3'b010, 
        DISP_ONOFF = 3'b011, 
        LINE1 = 3'b100, 
        LINE2 = 3'b101;

    // LCD control signal assignments
    assign LCD_E = CLK_100HZ;
    assign LCD_RS = LCD_RS_reg;
    assign LCD_RW = LCD_RW_reg;

    // Generate 100Hz clock
    always @(posedge CLK or negedge RESETN) begin
        if (!RESETN) begin
            CNT_100HZ = 0;
            CLK_100HZ = 1'b0;
        end
        else begin
            if (CNT_100HZ >= 4) begin  // 1kHz/100Hz = 10, 10/2 = 5
                CNT_100HZ = 0;
                CLK_100HZ = ~CLK_100HZ;
            end
            else begin
                CNT_100HZ = CNT_100HZ + 1;
            end
        end
    end

    // Second counter (100Hz to 1Hz)
    reg [6:0] sec_cnt;
    wire sec_pulse;

    always @(posedge CLK_100HZ or negedge RESETN) begin
        if (!RESETN) begin
            sec_cnt <= 0;
        end
        else begin
            if (sec_cnt >= 99) begin  // 100Hz/1Hz = 100
                sec_cnt <= 0;
            end
            else begin
                sec_cnt <= sec_cnt + 1;
            end
        end
    end

    assign sec_pulse = (sec_cnt == 99);

    // Button debouncing
    genvar i;
    generate
        for (i = 0; i < 10; i = i + 1) begin : gen_debounce
            debounce db_inst(
                .clk(CLK),
                .resetn(RESETN),
                .noisy_in(button[i]),
                .clean_out(button_db[i])
            );
        end
    endgenerate

    // Mode control
    always @(posedge CLK or negedge RESETN) begin
        if (!RESETN) begin
            mode <= 2'b00;  // Initialize to clock mode
        end
        else begin
            if (bus_switch[0] && bus_switch[1]) mode <= 2'b00;  // Clock mode when both switches are ON
            else if (bus_switch[0]) mode <= 2'b01;  // Current time setting mode
            else if (bus_switch[1]) mode <= 2'b10;  // Alarm setting mode
            else mode <= 2'b00;  // Clock mode
        end
    end

    // Time control and FND clear control
    always @(posedge CLK_100HZ or negedge RESETN) begin
        if (!RESETN) begin
            SEC <= 0;
            MIN <= 0;
            HOUR <= 0;
            time_valid <= 0;
            time_checked <= 0;
            fnd_clear_flag <= 0;
        end
        else begin
            if (mode == 2'b00) begin  // Clock mode
                if (time_checked && time_valid) begin
                    HOUR <= fnd3 * 10 + fnd2;
                    MIN <= fnd1 * 10 + fnd0;
                    SEC <= 0;
                    time_checked <= 0;
                    time_valid <= 0;
                    fnd_clear_flag <= 1;  // Time updated, set FND clear flag
                end
                else if (sec_pulse) begin  // Normal time counting
                    if (SEC == 59) begin
                        SEC <= 0;
                        if (MIN == 59) begin
                            MIN <= 0;
                            if (HOUR == 23)
                                HOUR <= 0;
                            else
                                HOUR <= HOUR + 1;
                        end
                        else
                            MIN <= MIN + 1;
                    end
                    else
                        SEC <= SEC + 1;
                end
            end
            else if (mode == 2'b01) begin  // Time setting mode
                if (button_a) begin  // Time validity check with A key
                    if (fnd3 * 10 + fnd2 < 24 && fnd1 * 10 + fnd0 < 60) begin
                        time_valid <= 1;
                        time_checked <= 1;
                        HOUR <= fnd3 * 10 + fnd2;
                        MIN <= fnd1 * 10 + fnd0;
                        SEC <= 0;
                    end
                    else begin
                        time_valid <= 0;
                        time_checked <= 0;
                    end
                end
            end
        end
    end

    // Alarm status control (ringing, delay, F key usage)
    always @(posedge CLK or negedge RESETN) begin
        if (!RESETN) begin
            alarm_ringing <= 1'b0;
            f_key_used <= 0;
            use_delayed_time <= 0;
        end else begin
            // Start alarm ringing
            if (alarm_on && !use_delayed_time && (HOUR == A_HOUR) && (MIN == A_MIN) && (SEC == A_SEC)) begin
                alarm_ringing <= 1'b1;  // Start ringing at original alarm time
                f_key_used <= 0;  // Reset F key usage flag when new alarm starts
            end else if (alarm_on && use_delayed_time && (HOUR == DELAYED_A_HOUR) && (MIN == DELAYED_A_MIN) && (SEC == DELAYED_A_SEC)) begin
                alarm_ringing <= 1'b1;  // Start ringing at delayed alarm time
                f_key_used <= 0;  // Reset F key usage flag when new alarm starts
            end
            // Stop alarm
            else if (alarm_ringing && button_db[random_num]) begin  // When button corresponding to random number is pressed
                alarm_ringing <= 1'b0;  // Stop alarm
                use_delayed_time <= 0;  // Don't use delayed time
            end
            // Delay with F key
            else if (alarm_ringing && button_f && !f_key_used) begin  // Only when F key hasn't been used yet
                alarm_ringing <= 1'b0;  // Stop current alarm
                f_key_used <= 1;  // Mark F key as used
                use_delayed_time <= 1;  // Use delayed time
            end
        end
    end

    // Alarm time setting
    always @(posedge CLK or negedge RESETN) begin
        if (!RESETN) begin
            A_HOUR <= 0;
            A_MIN <= 0;
            A_SEC <= 0;
        end else begin
            if (mode == 2'b10) begin  // Alarm setting mode
                if (button_a) begin  // Time validity check with A key
                    if (fnd3 * 10 + fnd2 < 24 && fnd1 * 10 + fnd0 < 60) begin
                        A_HOUR <= fnd3 * 10 + fnd2;
                        A_MIN <= fnd1 * 10 + fnd0;
                        A_SEC <= 0;
                    end
                end
            end
        end
    end

    // Delay alarm time with F key
    always @(posedge CLK or negedge RESETN) begin
        if (!RESETN) begin
            DELAYED_A_HOUR <= 0;
            DELAYED_A_MIN <= 0;
            DELAYED_A_SEC <= 0;
        end else begin
            if (alarm_ringing && button_f && !f_key_used) begin  // Only when F key hasn't been used yet
                if (A_MIN >= 55) begin  // If minute is 55 or higher
                    DELAYED_A_HOUR <= (A_HOUR == 23) ? 0 : A_HOUR + 1;  // Increment hour
                    DELAYED_A_MIN <= (A_MIN + 5) % 60;  // Add 5 minutes
                end else begin
                    DELAYED_A_HOUR <= A_HOUR;  // Keep hour the same
                    DELAYED_A_MIN <= A_MIN + 5;  // Add 5 minutes
                end
                DELAYED_A_SEC <= 0;  // Reset seconds to 0
            end
        end
    end

    // FND array control
    always @(posedge CLK or negedge RESETN) begin
        if (!RESETN) begin
            fnd0 <= 4'd15;  // Blank
            fnd1 <= 4'd15;  // Blank
            fnd2 <= 4'd15;  // Blank
            fnd3 <= 4'd15;  // Blank
            button_prev <= 10'd0;
        end else begin
            button_prev <= button_db;
            
            if (mode == 2'b00) begin  // Clock mode
                if (!time_valid && !time_checked) begin
                    fnd3 <= 4'd15;  // Blank
                    fnd2 <= 4'd15;  // Blank
                    fnd1 <= 4'd15;  // Blank
                    fnd0 <= 4'd15;  // Blank
                end else begin
                    fnd3 <= HOUR / 10;
                    fnd2 <= HOUR % 10;
                    fnd1 <= MIN / 10;
                    fnd0 <= MIN % 10;
                end
            end else if (mode == 2'b01) begin  // Time setting mode
                if (!time_checked) begin
                    if (button_db[0] && !button_prev[0]) begin
                        fnd3 <= fnd2;
                        fnd2 <= fnd1;
                        fnd1 <= fnd0;
                        fnd0 <= 4'd0;
                    end else if (button_db[1] && !button_prev[1]) begin
                        fnd3 <= fnd2;
                        fnd2 <= fnd1;
                        fnd1 <= fnd0;
                        fnd0 <= 4'd1;
                    end else if (button_db[2] && !button_prev[2]) begin
                        fnd3 <= fnd2;
                        fnd2 <= fnd1;
                        fnd1 <= fnd0;
                        fnd0 <= 4'd2;
                    end else if (button_db[3] && !button_prev[3]) begin
                        fnd3 <= fnd2;
                        fnd2 <= fnd1;
                        fnd1 <= fnd0;
                        fnd0 <= 4'd3;
                    end else if (button_db[4] && !button_prev[4]) begin
                        fnd3 <= fnd2;
                        fnd2 <= fnd1;
                        fnd1 <= fnd0;
                        fnd0 <= 4'd4;
                    end else if (button_db[5] && !button_prev[5]) begin
                        fnd3 <= fnd2;
                        fnd2 <= fnd1;
                        fnd1 <= fnd0;
                        fnd0 <= 4'd5;
                    end else if (button_db[6] && !button_prev[6]) begin
                        fnd3 <= fnd2;
                        fnd2 <= fnd1;
                        fnd1 <= fnd0;
                        fnd0 <= 4'd6;
                    end else if (button_db[7] && !button_prev[7]) begin
                        fnd3 <= fnd2;
                        fnd2 <= fnd1;
                        fnd1 <= fnd0;
                        fnd0 <= 4'd7;
                    end else if (button_db[8] && !button_prev[8]) begin
                        fnd3 <= fnd2;
                        fnd2 <= fnd1;
                        fnd1 <= fnd0;
                        fnd0 <= 4'd8;
                    end else if (button_db[9] && !button_prev[9]) begin
                        fnd3 <= fnd2;
                        fnd2 <= fnd1;
                        fnd1 <= fnd0;
                        fnd0 <= 4'd9;
                    end
                end
            end else if (mode == 2'b10) begin  // Alarm setting mode
                if (!time_checked) begin
                    if (button_db[0] && !button_prev[0]) begin
                        fnd3 <= fnd2;
                        fnd2 <= fnd1;
                        fnd1 <= fnd0;
                        fnd0 <= 4'd0;
                    end else if (button_db[1] && !button_prev[1]) begin
                        fnd3 <= fnd2;
                        fnd2 <= fnd1;
                        fnd1 <= fnd0;
                        fnd0 <= 4'd1;
                    end else if (button_db[2] && !button_prev[2]) begin
                        fnd3 <= fnd2;
                        fnd2 <= fnd1;
                        fnd1 <= fnd0;
                        fnd0 <= 4'd2;
                    end else if (button_db[3] && !button_prev[3]) begin
                        fnd3 <= fnd2;
                        fnd2 <= fnd1;
                        fnd1 <= fnd0;
                        fnd0 <= 4'd3;
                    end else if (button_db[4] && !button_prev[4]) begin
                        fnd3 <= fnd2;
                        fnd2 <= fnd1;
                        fnd1 <= fnd0;
                        fnd0 <= 4'd4;
                    end else if (button_db[5] && !button_prev[5]) begin
                        fnd3 <= fnd2;
                        fnd2 <= fnd1;
                        fnd1 <= fnd0;
                        fnd0 <= 4'd5;
                    end else if (button_db[6] && !button_prev[6]) begin
                        fnd3 <= fnd2;
                        fnd2 <= fnd1;
                        fnd1 <= fnd0;
                        fnd0 <= 4'd6;
                    end else if (button_db[7] && !button_prev[7]) begin
                        fnd3 <= fnd2;
                        fnd2 <= fnd1;
                        fnd1 <= fnd0;
                        fnd0 <= 4'd7;
                    end else if (button_db[8] && !button_prev[8]) begin
                        fnd3 <= fnd2;
                        fnd2 <= fnd1;
                        fnd1 <= fnd0;
                        fnd0 <= 4'd8;
                    end else if (button_db[9] && !button_prev[9]) begin
                        fnd3 <= fnd2;
                        fnd2 <= fnd1;
                        fnd1 <= fnd0;
                        fnd0 <= 4'd9;
                    end
                end
            end
        end
    end

    // FND array segment decoder
    function [6:0] decode_7seg;
        input [3:0] val;
        begin
            case (val)
                4'd0: decode_7seg = 7'b0111111;  // 0
                4'd1: decode_7seg = 7'b0000110;  // 1
                4'd2: decode_7seg = 7'b1011011;  // 2
                4'd3: decode_7seg = 7'b1001111;  // 3
                4'd4: decode_7seg = 7'b1100110;  // 4
                4'd5: decode_7seg = 7'b1101101;  // 5
                4'd6: decode_7seg = 7'b1111101;  // 6
                4'd7: decode_7seg = 7'b0000111;  // 7
                4'd8: decode_7seg = 7'b1111111;  // 8
                4'd9: decode_7seg = 7'b1101111;  // 9
                4'd15: decode_7seg = 7'b0000000;  // Blank
                default: decode_7seg = 7'b0000000;  // Blank
            endcase
        end
    endfunction

    // FND sensor display control
    wire [6:0] fnd_sensor_pattern;
    reg [6:0] fnd_sensor_temp;
    
    always @(*) begin
        if (alarm_ringing) begin
            case (random_num)
                4'd0: fnd_sensor_temp = 7'b0111111; // 0
                4'd1: fnd_sensor_temp = 7'b0000110; // 1
                4'd2: fnd_sensor_temp = 7'b1011011; // 2
                4'd3: fnd_sensor_temp = 7'b1001111; // 3
                4'd4: fnd_sensor_temp = 7'b1100110; // 4
                4'd5: fnd_sensor_temp = 7'b1101101; // 5
                4'd6: fnd_sensor_temp = 7'b1111101; // 6
                4'd7: fnd_sensor_temp = 7'b0000111; // 7
                4'd8: fnd_sensor_temp = 7'b1111111; // 8
                4'd9: fnd_sensor_temp = 7'b1101111; // 9
                default: fnd_sensor_temp = 7'b0000000; // Blank
            endcase
        end else begin
            fnd_sensor_temp = 7'b0000000; // Blank when alarm is not ringing
        end
    end

    assign fnd_sensor_pattern = fnd_sensor_temp;
    assign fnd_sensor = fnd_sensor_pattern;

    // FND array scan
    always @(posedge CLK or negedge RESETN) begin
        if (!RESETN) begin
            fnd_cnt <= 0;
            fnd_com <= 4'b1111;
            fnd_seg <= 7'b0000000;
        end
        else begin
            fnd_cnt <= fnd_cnt + 1;
            case (fnd_cnt)
                2'b00: begin 
                    fnd_com <= 4'b0111; 
                    fnd_seg <= decode_7seg(fnd0);
                end
                2'b01: begin 
                    fnd_com <= 4'b1011; 
                    fnd_seg <= decode_7seg(fnd1);
                end
                2'b10: begin 
                    fnd_com <= 4'b1101; 
                    fnd_seg <= decode_7seg(fnd2);
                end
                2'b11: begin 
                    fnd_com <= 4'b1110; 
                    fnd_seg <= decode_7seg(fnd3);
                end
            endcase
        end
    end

    // LCD control state machine
    always @(posedge CLK_100HZ or negedge RESETN) begin
        if (!RESETN) begin
            lcd_state <= DELAY;
            lcd_cnt <= 0;
        end
        else begin
            case (lcd_state)
                DELAY: begin
                    if (lcd_cnt == 70) begin
                        lcd_state <= FUNCTION_SET;
                        lcd_cnt <= 0;
                    end
                    else lcd_cnt <= lcd_cnt + 1;
                end
                FUNCTION_SET: begin
                    if (lcd_cnt == 30) begin
                        lcd_state <= DISP_ONOFF;
                        lcd_cnt <= 0;
                    end
                    else lcd_cnt <= lcd_cnt + 1;
                end
                DISP_ONOFF: begin
                    if (lcd_cnt == 30) begin
                        lcd_state <= ENTRY_MODE;
                        lcd_cnt <= 0;
                    end
                    else lcd_cnt <= lcd_cnt + 1;
                end
                ENTRY_MODE: begin
                    if (lcd_cnt == 30) begin
                        lcd_state <= LINE1;
                        lcd_cnt <= 0;
                    end
                    else lcd_cnt <= lcd_cnt + 1;
                end
                LINE1: begin
                    if (lcd_cnt == 20) begin
                        lcd_state <= LINE2;
                        lcd_cnt <= 0;
                    end
                    else lcd_cnt <= lcd_cnt + 1;
                end
                LINE2: begin
                    if (lcd_cnt == 20) begin
                        lcd_state <= LINE1;
                        lcd_cnt <= 0;
                    end
                    else lcd_cnt <= lcd_cnt + 1;
                end
                default: begin
                    lcd_state <= DELAY;
                    lcd_cnt <= 0;
                end
            endcase
        end
    end

    // LCD data control
    always @(posedge CLK_100HZ or negedge RESETN) begin
        if (!RESETN) begin
            LCD_RS_reg <= 1'b1;
            LCD_RW_reg <= 1'b1;
            LCD_DATA <= 8'b00000000;
        end
        else begin
            case (lcd_state)
                FUNCTION_SET: begin
                    LCD_RS_reg <= 1'b0;
                    LCD_RW_reg <= 1'b0;
                    LCD_DATA <= 8'b00111100;  // 8-bit, 2-line, 5x7 dots
                end
                DISP_ONOFF: begin
                    LCD_RS_reg <= 1'b0;
                    LCD_RW_reg <= 1'b0;
                    LCD_DATA <= 8'b00001100;  // Display ON, Cursor OFF
                end
                ENTRY_MODE: begin
                    LCD_RS_reg <= 1'b0;
                    LCD_RW_reg <= 1'b0;
                    LCD_DATA <= 8'b00000110;  // Increment, No Display Shift
                end
                LINE1: begin
                    LCD_RW_reg <= 1'b0;
                    case (lcd_cnt)
                        0: begin
                            LCD_RS_reg <= 1'b0;
                            LCD_DATA <= 8'b10000000;  // Set DDRAM address to first line
                        end
                        1: begin
                            LCD_RS_reg <= 1'b1;
                            LCD_DATA <= 8'b00100000;  // Space
                        end
                        2: begin
                            LCD_RS_reg <= 1'b1;
                            if (mode == 0)
                                LCD_DATA <= 8'b00100000;  // Space
                            else
                                LCD_DATA <= 8'b01011011;  // [
                        end
                        3: begin
                            LCD_RS_reg <= 1'b1;
                            if (mode == 0)
                                LCD_DATA <= 8'b01011011;  // [
                            else if (mode == 1)
                                LCD_DATA <= 8'b01000011;  // C
                            else if (mode == 2)
                                LCD_DATA <= 8'b01000001;  // A
                        end
                        4: begin
                            LCD_RS_reg <= 1'b1;
                            if (mode == 0)
                                LCD_DATA <= 8'b01000011;  // C
                            else if (mode == 1)
                                LCD_DATA <= 8'b01010101;  // U
                            else if (mode == 2)
                                LCD_DATA <= 8'b01001100;  // L
                        end
                        5: begin
                            LCD_RS_reg <= 1'b1;
                            if (mode == 0)
                                LCD_DATA <= 8'b01001100;  // L
                            else if (mode == 1)
                                LCD_DATA <= 8'b01010010;  // R
                            else if (mode == 2)
                                LCD_DATA <= 8'b01010010;  // R
                        end
                        6: begin
                            LCD_RS_reg <= 1'b1;
                            if (mode == 0)
                                LCD_DATA <= 8'b01001111;  // O
                            else
                                LCD_DATA <= 8'b00100000;  // Space
                        end
                        7: begin
                            LCD_RS_reg <= 1'b1;
                            if (mode == 0)
                                LCD_DATA <= 8'b01000011;  // C
                            else
                                LCD_DATA <= 8'b01010011;  // S
                        end
                        8: begin
                            LCD_RS_reg <= 1'b1;
                            if (mode == 0)
                                LCD_DATA <= 8'b01001011;  // K
                            else
                                LCD_DATA <= 8'b01000101;  // E
                        end
                        9: begin
                            LCD_RS_reg <= 1'b1;
                            if (mode == 0)
                                LCD_DATA <= 8'b00100000;  // Space
                            else
                                LCD_DATA <= 8'b01010100;  // T
                        end
                        10: begin
                            LCD_RS_reg <= 1'b1;
                            if (mode == 0)
                                LCD_DATA <= 8'b01001101;  // M
                            else
                                LCD_DATA <= 8'b00100000;  // Space
                        end
                        11: begin
                            LCD_RS_reg <= 1'b1;
                            if (mode == 0)
                                LCD_DATA <= 8'b01001111;  // O
                            else
                                LCD_DATA <= 8'b01001101;  // M
                        end
                        12: begin
                            LCD_RS_reg <= 1'b1;
                            if (mode == 0)
                                LCD_DATA <= 8'b01000100;  // D
                            else
                                LCD_DATA <= 8'b01001111;  // O
                        end
                        13: begin
                            LCD_RS_reg <= 1'b1;
                            if (mode == 0)
                                LCD_DATA <= 8'b01000101;  // E
                            else
                                LCD_DATA <= 8'b01000100;  // D
                        end
                        14: begin
                            LCD_RS_reg <= 1'b1;
                            if (mode == 0)
                                LCD_DATA <= 8'b01011101;  // ]
                            else
                                LCD_DATA <= 8'b01000101;  // E
                        end
                        15: begin
                            LCD_RS_reg <= 1'b1;
                            if (mode == 0)
                                LCD_DATA <= 8'b00100000;  // Space
                            else
                                LCD_DATA <= 8'b01011101;  // ]
                        end
                        16: begin
                            LCD_RS_reg <= 1'b1;
                            LCD_DATA <= 8'b00100000;  // Space
                        end
                        default: begin
                            LCD_RS_reg <= 1'b1;
                            LCD_DATA <= 8'b00100000;  // Space
                        end
                    endcase
                end
                LINE2: begin
                    LCD_RW_reg <= 1'b0;
                    case (lcd_cnt)
                        0: begin
                            LCD_RS_reg <= 1'b0;
                            LCD_DATA <= 8'b11000000;  // Set DDRAM address to second line
                        end
                        1: begin
                            LCD_RS_reg <= 1'b1;
                            LCD_DATA <= 8'b00100000;  // Space
                        end
                        2: begin
                            LCD_RS_reg <= 1'b1;
                            LCD_DATA <= 8'b00100000;  // Space
                        end
                        3: begin
                            LCD_RS_reg <= 1'b1;
                            LCD_DATA <= 8'b00100000;  // Space
                        end
                        4: begin
                            LCD_RS_reg <= 1'b1;
                            LCD_DATA <= 8'b00100000;  // Space
                        end
                        5: begin
                            LCD_RS_reg <= 1'b1;
                            if (mode == 0)
                                LCD_DATA <= BUFF;  // H10
                            else if (mode == 1)
                                LCD_DATA <= C_BUFF;
                            else if (mode == 2)
                                LCD_DATA <= A_BUFF;
                        end
                        6: begin
                            LCD_RS_reg <= 1'b1;
                            if (mode == 0)
                                LCD_DATA <= BUFF1;  // H1
                            else if (mode == 1)
                                LCD_DATA <= C_BUFF1;
                            else if (mode == 2)
                                LCD_DATA <= A_BUFF1;
                        end
                        7: begin
                            LCD_RS_reg <= 1'b1;
                            LCD_DATA <= 8'b00111010;  // :
                        end
                        8: begin
                            LCD_RS_reg <= 1'b1;
                            if (mode == 0)
                                LCD_DATA <= BUFF2;  // M10
                            else if (mode == 1)
                                LCD_DATA <= C_BUFF2;
                            else if (mode == 2)
                                LCD_DATA <= A_BUFF2;
                        end
                        9: begin
                            LCD_RS_reg <= 1'b1;
                            if (mode == 0)
                                LCD_DATA <= BUFF3;  // M1
                            else if (mode == 1)
                                LCD_DATA <= C_BUFF3;
                            else if (mode == 2)
                                LCD_DATA <= A_BUFF3;
                        end
                        10: begin
                            LCD_RS_reg <= 1'b1;
                            LCD_DATA <= 8'b00111010;  // :
                        end
                        11: begin
                            LCD_RS_reg <= 1'b1;
                            if (mode == 0)
                                LCD_DATA <= BUFF4;  // S10
                            else if (mode == 1)
                                LCD_DATA <= C_BUFF4;
                            else if (mode == 2)
                                LCD_DATA <= A_BUFF4;
                        end
                        12: begin
                            LCD_RS_reg <= 1'b1;
                            if (mode == 0)
                                LCD_DATA <= BUFF5;  // S1
                            else if (mode == 1)
                                LCD_DATA <= C_BUFF5;
                            else if (mode == 2)
                                LCD_DATA <= A_BUFF5;
                        end
                        13: begin
                            LCD_RS_reg <= 1'b1;
                            LCD_DATA <= 8'b00100000;  // Space
                        end
                        14: begin
                            LCD_RS_reg <= 1'b1;
                            if (alarm_on == 0)
                                LCD_DATA <= 8'b01001111;  // O
                            else if (alarm_on == 1)
                                LCD_DATA <= 8'b00100000;  // Space
                        end
                        15: begin
                            LCD_RS_reg <= 1'b1;
                            if (alarm_on == 0)
                                LCD_DATA <= 8'b01000110;  // F
                            else if (alarm_on == 1)
                                LCD_DATA <= 8'b01001111;  // O
                        end
                        16: begin
                            LCD_RS_reg <= 1'b1;
                            if (alarm_on == 0)
                                LCD_DATA <= 8'b01000110;  // F
                            else if (alarm_on == 1)
                                LCD_DATA <= 8'b01001110;  // N
                        end
                        default: begin
                            LCD_RS_reg <= 1'b1;
                            LCD_DATA <= 8'b00100000;  // Space
                        end
                    endcase
                end
                default: begin
                    LCD_RS_reg <= 1'b1;
                    LCD_RW_reg <= 1'b1;
                    LCD_DATA <= 8'b00000000;
                end
            endcase
        end
    end

    // Time separation
    always @(*) begin
        H10 = HOUR / 10;
        H1 = HOUR % 10;
        M10 = MIN / 10;
        M1 = MIN % 10;
        S10 = SEC / 10;
        S1 = SEC % 10;
        
        C_H10 = C_HOUR / 10;
        C_H1 = C_HOUR % 10;
        C_M10 = C_MIN / 10;
        C_M1 = C_MIN % 10;
        C_S10 = C_SEC / 10;
        C_S1 = C_SEC % 10;
        
        A_H10 = A_HOUR / 10;
        A_H1 = A_HOUR % 10;
        A_M10 = A_MIN / 10;
        A_M1 = A_MIN % 10;
        A_S10 = A_SEC / 10;
        A_S1 = A_SEC % 10;
    end

    // Number decoder
    always @(*) begin
        case (H10)
            0: BUFF = 8'b00110000;  // 0
            1: BUFF = 8'b00110001;  // 1
            2: BUFF = 8'b00110010;  // 2
            default: BUFF = 8'b00110000;  // 0
        endcase
        
        case (H1)
            0: BUFF1 = 8'b00110000;  // 0
            1: BUFF1 = 8'b00110001;  // 1
            2: BUFF1 = 8'b00110010;  // 2
            3: BUFF1 = 8'b00110011;  // 3
            4: BUFF1 = 8'b00110100;  // 4
            5: BUFF1 = 8'b00110101;  // 5
            6: BUFF1 = 8'b00110110;  // 6
            7: BUFF1 = 8'b00110111;  // 7
            8: BUFF1 = 8'b00111000;  // 8
            9: BUFF1 = 8'b00111001;  // 9
            default: BUFF1 = 8'b00110000;  // 0
        endcase
        
        case (M10)
            0: BUFF2 = 8'b00110000;  // 0
            1: BUFF2 = 8'b00110001;  // 1
            2: BUFF2 = 8'b00110010;  // 2
            3: BUFF2 = 8'b00110011;  // 3
            4: BUFF2 = 8'b00110100;  // 4
            5: BUFF2 = 8'b00110101;  // 5
            default: BUFF2 = 8'b00110000;  // 0
        endcase
        
        case (M1)
            0: BUFF3 = 8'b00110000;  // 0
            1: BUFF3 = 8'b00110001;  // 1
            2: BUFF3 = 8'b00110010;  // 2
            3: BUFF3 = 8'b00110011;  // 3
            4: BUFF3 = 8'b00110100;  // 4
            5: BUFF3 = 8'b00110101;  // 5
            6: BUFF3 = 8'b00110110;  // 6
            7: BUFF3 = 8'b00110111;  // 7
            8: BUFF3 = 8'b00111000;  // 8
            9: BUFF3 = 8'b00111001;  // 9
            default: BUFF3 = 8'b00110000;  // 0
        endcase
        
        case (S10)
            0: BUFF4 = 8'b00110000;  // 0
            1: BUFF4 = 8'b00110001;  // 1
            2: BUFF4 = 8'b00110010;  // 2
            3: BUFF4 = 8'b00110011;  // 3
            4: BUFF4 = 8'b00110100;  // 4
            5: BUFF4 = 8'b00110101;  // 5
            default: BUFF4 = 8'b00110000;  // 0
        endcase
        
        case (S1)
            0: BUFF5 = 8'b00110000;  // 0
            1: BUFF5 = 8'b00110001;  // 1
            2: BUFF5 = 8'b00110010;  // 2
            3: BUFF5 = 8'b00110011;  // 3
            4: BUFF5 = 8'b00110100;  // 4
            5: BUFF5 = 8'b00110101;  // 5
            6: BUFF5 = 8'b00110110;  // 6
            7: BUFF5 = 8'b00110111;  // 7
            8: BUFF5 = 8'b00111000;  // 8
            9: BUFF5 = 8'b00111001;  // 9
            default: BUFF5 = 8'b00110000;  // 0
        endcase
    end

    // Current time setting mode decoder
    always @(*) begin
        case (C_H10)
            0: C_BUFF = 8'b00110000;  // 0
            1: C_BUFF = 8'b00110001;  // 1
            2: C_BUFF = 8'b00110010;  // 2
            default: C_BUFF = 8'b00110000;  // 0
        endcase
        
        case (C_H1)
            0: C_BUFF1 = 8'b00110000;  // 0
            1: C_BUFF1 = 8'b00110001;  // 1
            2: C_BUFF1 = 8'b00110010;  // 2
            3: C_BUFF1 = 8'b00110011;  // 3
            4: C_BUFF1 = 8'b00110100;  // 4
            5: C_BUFF1 = 8'b00110101;  // 5
            6: C_BUFF1 = 8'b00110110;  // 6
            7: C_BUFF1 = 8'b00110111;  // 7
            8: C_BUFF1 = 8'b00111000;  // 8
            9: C_BUFF1 = 8'b00111001;  // 9
            default: C_BUFF1 = 8'b00110000;  // 0
        endcase
        
        case (C_M10)
            0: C_BUFF2 = 8'b00110000;  // 0
            1: C_BUFF2 = 8'b00110001;  // 1
            2: C_BUFF2 = 8'b00110010;  // 2
            3: C_BUFF2 = 8'b00110011;  // 3
            4: C_BUFF2 = 8'b00110100;  // 4
            5: C_BUFF2 = 8'b00110101;  // 5
            default: C_BUFF2 = 8'b00110000;  // 0
        endcase
        
        case (C_M1)
            0: C_BUFF3 = 8'b00110000;  // 0
            1: C_BUFF3 = 8'b00110001;  // 1
            2: C_BUFF3 = 8'b00110010;  // 2
            3: C_BUFF3 = 8'b00110011;  // 3
            4: C_BUFF3 = 8'b00110100;  // 4
            5: C_BUFF3 = 8'b00110101;  // 5
            6: C_BUFF3 = 8'b00110110;  // 6
            7: C_BUFF3 = 8'b00110111;  // 7
            8: C_BUFF3 = 8'b00111000;  // 8
            9: C_BUFF3 = 8'b00111001;  // 9
            default: C_BUFF3 = 8'b00110000;  // 0
        endcase
        
        case (C_S10)
            0: C_BUFF4 = 8'b00110000;  // 0
            1: C_BUFF4 = 8'b00110001;  // 1
            2: C_BUFF4 = 8'b00110010;  // 2
            3: C_BUFF4 = 8'b00110011;  // 3
            4: C_BUFF4 = 8'b00110100;  // 4
            5: C_BUFF4 = 8'b00110101;  // 5
            default: C_BUFF4 = 8'b00110000;  // 0
        endcase
        
        case (C_S1)
            0: C_BUFF5 = 8'b00110000;  // 0
            1: C_BUFF5 = 8'b00110001;  // 1
            2: C_BUFF5 = 8'b00110010;  // 2
            3: C_BUFF5 = 8'b00110011;  // 3
            4: C_BUFF5 = 8'b00110100;  // 4
            5: C_BUFF5 = 8'b00110101;  // 5
            6: C_BUFF5 = 8'b00110110;  // 6
            7: C_BUFF5 = 8'b00110111;  // 7
            8: C_BUFF5 = 8'b00111000;  // 8
            9: C_BUFF5 = 8'b00111001;  // 9
            default: C_BUFF5 = 8'b00110000;  // 0
        endcase
    end

    // Alarm time setting mode decoder
    always @(*) begin
        case (A_H10)
            0: A_BUFF = 8'b00110000;  // 0
            1: A_BUFF = 8'b00110001;  // 1
            2: A_BUFF = 8'b00110010;  // 2
            default: A_BUFF = 8'b00110000;  // 0
        endcase
        
        case (A_H1)
            0: A_BUFF1 = 8'b00110000;  // 0
            1: A_BUFF1 = 8'b00110001;  // 1
            2: A_BUFF1 = 8'b00110010;  // 2
            3: A_BUFF1 = 8'b00110011;  // 3
            4: A_BUFF1 = 8'b00110100;  // 4
            5: A_BUFF1 = 8'b00110101;  // 5
            6: A_BUFF1 = 8'b00110110;  // 6
            7: A_BUFF1 = 8'b00110111;  // 7
            8: A_BUFF1 = 8'b00111000;  // 8
            9: A_BUFF1 = 8'b00111001;  // 9
            default: A_BUFF1 = 8'b00110000;  // 0
        endcase
        
        case (A_M10)
            0: A_BUFF2 = 8'b00110000;  // 0
            1: A_BUFF2 = 8'b00110001;  // 1
            2: A_BUFF2 = 8'b00110010;  // 2
            3: A_BUFF2 = 8'b00110011;  // 3
            4: A_BUFF2 = 8'b00110100;  // 4
            5: A_BUFF2 = 8'b00110101;  // 5
            default: A_BUFF2 = 8'b00110000;  // 0
        endcase
        
        case (A_M1)
            0: A_BUFF3 = 8'b00110000;  // 0
            1: A_BUFF3 = 8'b00110001;  // 1
            2: A_BUFF3 = 8'b00110010;  // 2
            3: A_BUFF3 = 8'b00110011;  // 3
            4: A_BUFF3 = 8'b00110100;  // 4
            5: A_BUFF3 = 8'b00110101;  // 5
            6: A_BUFF3 = 8'b00110110;  // 6
            7: A_BUFF3 = 8'b00110111;  // 7
            8: A_BUFF3 = 8'b00111000;  // 8
            9: A_BUFF3 = 8'b00111001;  // 9
            default: A_BUFF3 = 8'b00110000;  // 0
        endcase
        
        case (A_S10)
            0: A_BUFF4 = 8'b00110000;  // 0
            1: A_BUFF4 = 8'b00110001;  // 1
            2: A_BUFF4 = 8'b00110010;  // 2
            3: A_BUFF4 = 8'b00110011;  // 3
            4: A_BUFF4 = 8'b00110100;  // 4
            5: A_BUFF4 = 8'b00110101;  // 5
            default: A_BUFF4 = 8'b00110000;  // 0
        endcase
        
        case (A_S1)
            0: A_BUFF5 = 8'b00110000;  // 0
            1: A_BUFF5 = 8'b00110001;  // 1
            2: A_BUFF5 = 8'b00110010;  // 2
            3: A_BUFF5 = 8'b00110011;  // 3
            4: A_BUFF5 = 8'b00110100;  // 4
            5: A_BUFF5 = 8'b00110101;  // 5
            6: A_BUFF5 = 8'b00110110;  // 6
            7: A_BUFF5 = 8'b00110111;  // 7
            8: A_BUFF5 = 8'b00111000;  // 8
            9: A_BUFF5 = 8'b00111001;  // 9
            default: A_BUFF5 = 8'b00110000;  // 0
        endcase
    end

    // Random number generation
    reg [3:0] random_num;
    reg [7:0] random_cnt;  // Counter for 149 clocks

    always @(posedge CLK or negedge RESETN) begin
        if (!RESETN) begin
            random_num <= 4'd0;
            random_cnt <= 8'd0;
        end else if (!alarm_ringing) begin  // Increment number when alarm is not ringing
            if (random_cnt == 8'd149) begin  // Every 149 clocks
                random_cnt <= 8'd0;
                if (random_num == 4'd9)  // Cycle from 9 to 0
                    random_num <= 4'd0;
                else
                    random_num <= random_num + 1'b1;
            end else begin
                random_cnt <= random_cnt + 1'b1;
            end
        end
    end

    // melody_player instance
    wire melody_piezo;
    melody_player melody_inst(
        .clk(CLK2),            // 1MHz clock
        .resetn(RESETN),       // Active-low reset
        .piezo(melody_piezo)   // Output to piezo buzzer
    );

    // Alarm sound output
    assign PIEZO = alarm_ringing ? melody_piezo : 1'b0;

    // Alarm ON/OFF control
    always @(posedge CLK or negedge RESETN) begin
        if (!RESETN) begin
            alarm_on <= 0;
        end
        else begin
            if (ALARM_SW) alarm_on <= 1;  // Alarm ON
            else alarm_on <= 0;  // Alarm OFF
        end
    end

endmodule

// Debounce module
module debounce(
    input clk,
    input resetn,
    input noisy_in,
    output reg clean_out
);
    reg [2:0] shift;

    always @(posedge clk or negedge resetn) begin
        if (!resetn)
            shift <= 3'b000;
        else
            shift <= {shift[1:0], noisy_in};
    end

    always @(posedge clk or negedge resetn) begin
        if (!resetn)
            clean_out <= 1'b0;
        else if (shift == 3'b111)
            clean_out <= 1'b1;
        else if (shift == 3'b000)
            clean_out <= 1'b0;
    end
endmodule 