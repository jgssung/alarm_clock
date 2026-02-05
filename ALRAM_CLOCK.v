module ALRAM_CLOCK(
	input RESETN, CLK, CLK2,
	input c_set_mode, a_set_mode,
	input btn_c, btn_b, btn_a,
	input [9:0] Button,
	input [2:0] KEY,
	output wire LCD_E,
	output reg LCD_RS, LCD_RW,
	output reg [7:0] LCD_DATA,
	output reg [2:0] O,
	output PIEZO
);

// Internal registers
reg [6:0] HOUR, MIN, SEC;
reg [6:0] C_HOUR, C_MIN, C_SEC;
reg [6:0] A_HOUR, A_MIN, A_SEC;
reg ALRAM_ON;
reg BUFFER;
reg [2:0] cursor;
reg [2:0] STATE;
reg CLK_100HZ;

// Internal wires
wire [7:0] BUFF;
wire [7:0] BUFF1;
wire [7:0] BUFF2;
wire [7:0] BUFF3;
wire [7:0] BUFF4;
wire [7:0] BUFF5;
wire [7:0] C_BUFF;
wire [7:0] C_BUFF1;
wire [7:0] C_BUFF2;
wire [7:0] C_BUFF3;
wire [7:0] C_BUFF4;
wire [7:0] C_BUFF5;
wire [7:0] A_BUFF;
wire [7:0] A_BUFF1;
wire [7:0] A_BUFF2;
wire [7:0] A_BUFF3;
wire [7:0] A_BUFF4;
wire [7:0] A_BUFF5;
wire [3:0] H10, H1, M10, M1, S10, S1;
wire [3:0] C_H10, C_H1, C_M10, C_M1, C_S10, C_S1;
wire [3:0] A_H10, A_H1, A_M10, A_M1, A_S10, A_S1;

// Parameters
parameter DELAY = 3'b000, 
	FUNCTION_SET = 3'b001, 
	ENTRY_MODE = 3'b010, 
	DISP_ONOFF = 3'b011, 
	LINE1 = 3'b100, 
	LINE2 = 3'b101;

// Internal variables
integer CNT1;
integer CNT_SCAN;
integer CNT;
integer flag;
integer CNT_100HZ;
integer mode;
integer CNT_SOUND;
integer LIMIT;
integer sound_mode;
integer k[8];
integer len[8];
integer index;
integer cnt;

// Random number generator for alarm dismissal
reg [3:0] random_num;
always @(posedge CLK or negedge RESETN) begin
    if (!RESETN) begin
        random_num <= 4'd0;
    end else if (ALRAM_ON) begin
        random_num <= (random_num + 1) % 10;
    end
end

// Alarm dismissal logic
reg alarm_dismissed;
always @(posedge CLK or negedge RESETN) begin
    if (!RESETN) begin
        alarm_dismissed <= 1'b0;
    end else if (ALRAM_ON && Button[random_num]) begin
        alarm_dismissed <= 1'b1;
    end else if (!ALRAM_ON) begin
        alarm_dismissed <= 1'b0;
    end
end

// Cursor movement logic
reg [2:0] cursor_pos;
always @(posedge CLK or negedge RESETN) begin
    if (!RESETN) begin
        cursor_pos <= 3'd0;
    end else if (btn_a || btn_b || btn_c) begin
        cursor_pos <= (cursor_pos + 1) % 8;
    end else if (mode == 1 || mode == 2) begin
        cursor_pos <= 3'd0;
    end
end

always @(negedge RESETN or posedge CLK) 
begin 
	if (RESETN == 1'b0) 
		begin 
			CNT_100HZ = 0; 
			CLK_100HZ = 1'b0; 
		end 
	else 
		if (CNT_100HZ >= 4) 
			begin 
				CNT_100HZ = 0;
				CLK_100HZ = ~ CLK_100HZ; 
			end 
		else 
			CNT_100HZ = CNT_100HZ + 1; 
end

always @(negedge RESETN or posedge CLK_100HZ) 
begin 
	if (RESETN == 1'b0) 
		begin
			STATE = DELAY; 
			flag = 0;
		end	
	else 
		begin 
			case (STATE) 
				DELAY : 
					if (CNT == 70) STATE = FUNCTION_SET; 
				FUNCTION_SET : 
					if (CNT == 30) STATE = DISP_ONOFF; 
				DISP_ONOFF : 
					if (CNT == 30) STATE = ENTRY_MODE; 
				ENTRY_MODE : 
					if (CNT == 30) 
						begin
							STATE = LINE1; 
							flag = 1;
						end
					else
						flag = 0;
				LINE1 : 
					if (CNT == 20) STATE = LINE2; 
				LINE2 : 
					if (CNT == 20) STATE = LINE1; 
				default : STATE = DELAY; 
			endcase 
		end 
end

always @(negedge RESETN or posedge CLK_100HZ) 
begin 
	if (RESETN == 1'b0) 
		CNT = 0; 
	else 
		begin 
			case (STATE) 
				DELAY : 
					if (CNT >= 70) CNT = 0; 
					else CNT = CNT + 1;
				FUNCTION_SET : 
					if (CNT >= 30) CNT = 0; 
					else CNT = CNT + 1; 
				DISP_ONOFF : 
					if (CNT >= 30) CNT = 0; 
					else CNT = CNT + 1; 
				ENTRY_MODE : 
					if (CNT >= 30) CNT = 0; 
					else CNT = CNT + 1; 
				LINE1 : 
					if (CNT >= 20) CNT = 0; 
					else CNT = CNT + 1; 
				LINE2 : 
					if (CNT >= 20) CNT = 0; 
					else CNT = CNT + 1; 
				default : CNT = 0;
			endcase
		end
end

always @(posedge CLK)
begin
	if(~RESETN)
		mode = 0;
	else
		begin
			if(c_set_mode && ~a_set_mode)
				mode = 1;
			else if(~c_set_mode && a_set_mode)
				mode = 2;
			else
				begin
					mode = 0;
				end
		end
end

always @(posedge CLK)
begin
	if(RESETN == 1'b0)
		begin
			C_HOUR = 0;
			C_MIN = 0;
			C_SEC = 0;
			A_HOUR = 0;
			A_MIN = 0;
			A_SEC = 0;
		end
	else
		begin
			case(Button)
				10'b0000000001:  // 1
					begin
						if(mode == 1)
							begin
								case(cursor)
									0: C_HOUR = 10 + C_HOUR % 10;  // 10의 자리
									1: C_HOUR = C_HOUR / 10 * 10 + 1;  // 1의 자리
									2: C_MIN = 10 + C_MIN % 10;    // 분 10의 자리
									3: C_MIN = C_MIN / 10 * 10 + 1;   // 분 1의 자리
									4: C_SEC = 10 + C_SEC % 10;    // 초 10의 자리
									5: C_SEC = C_SEC / 10 * 10 + 1;   // 초 1의 자리
								endcase
							end
						else if(mode == 2)
							begin
								case(cursor)
									0: A_HOUR = 10 + A_HOUR % 10;
									1: A_HOUR = A_HOUR / 10 * 10 + 1;
									2: A_MIN = 10 + A_MIN % 10;
									3: A_MIN = A_MIN / 10 * 10 + 1;
									4: A_SEC = 10 + A_SEC % 10;
									5: A_SEC = A_SEC / 10 * 10 + 1;
								endcase
							end
					end
				10'b0000000010:  // 2
					begin
						if(mode == 1)
							begin
								case(cursor)
									0: C_HOUR = 20 + C_HOUR % 10;
									1: C_HOUR = C_HOUR / 10 * 10 + 2;
									2: C_MIN = 20 + C_MIN % 10;
									3: C_MIN = C_MIN / 10 * 10 + 2;
									4: C_SEC = 20 + C_SEC % 10;
									5: C_SEC = C_SEC / 10 * 10 + 2;
								endcase
							end
						else if(mode == 2)
							begin
								case(cursor)
									0: A_HOUR = 20 + A_HOUR % 10;
									1: A_HOUR = A_HOUR / 10 * 10 + 2;
									2: A_MIN = 20 + A_MIN % 10;
									3: A_MIN = A_MIN / 10 * 10 + 2;
									4: A_SEC = 20 + A_SEC % 10;
									5: A_SEC = A_SEC / 10 * 10 + 2;
								endcase
							end
					end
				10'b0000000100:  // 3
					begin
						if(mode == 1)
							begin
								case(cursor)
									0: C_HOUR = 30 + C_HOUR % 10;
									1: C_HOUR = C_HOUR / 10 * 10 + 3;
									2: C_MIN = 30 + C_MIN % 10;
									3: C_MIN = C_MIN / 10 * 10 + 3;
									4: C_SEC = 30 + C_SEC % 10;
									5: C_SEC = C_SEC / 10 * 10 + 3;
								endcase
							end
						else if(mode == 2)
							begin
								case(cursor)
									0: A_HOUR = 30 + A_HOUR % 10;
									1: A_HOUR = A_HOUR / 10 * 10 + 3;
									2: A_MIN = 30 + A_MIN % 10;
									3: A_MIN = A_MIN / 10 * 10 + 3;
									4: A_SEC = 30 + A_SEC % 10;
									5: A_SEC = A_SEC / 10 * 10 + 3;
								endcase
							end
					end
				10'b0000001000:  // 4
					begin
						if(mode == 1)
							begin
								case(cursor)
									0: C_HOUR = 40 + C_HOUR % 10;
									1: C_HOUR = C_HOUR / 10 * 10 + 4;
									2: C_MIN = 40 + C_MIN % 10;
									3: C_MIN = C_MIN / 10 * 10 + 4;
									4: C_SEC = 40 + C_SEC % 10;
									5: C_SEC = C_SEC / 10 * 10 + 4;
								endcase
							end
						else if(mode == 2)
							begin
								case(cursor)
									0: A_HOUR = 40 + A_HOUR % 10;
									1: A_HOUR = A_HOUR / 10 * 10 + 4;
									2: A_MIN = 40 + A_MIN % 10;
									3: A_MIN = A_MIN / 10 * 10 + 4;
									4: A_SEC = 40 + A_SEC % 10;
									5: A_SEC = A_SEC / 10 * 10 + 4;
								endcase
							end
					end
				10'b0000010000:  // 5
					begin
						if(mode == 1)
							begin
								case(cursor)
									0: C_HOUR = 50 + C_HOUR % 10;
									1: C_HOUR = C_HOUR / 10 * 10 + 5;
									2: C_MIN = 50 + C_MIN % 10;
									3: C_MIN = C_MIN / 10 * 10 + 5;
									4: C_SEC = 50 + C_SEC % 10;
									5: C_SEC = C_SEC / 10 * 10 + 5;
								endcase
							end
						else if(mode == 2)
							begin
								case(cursor)
									0: A_HOUR = 50 + A_HOUR % 10;
									1: A_HOUR = A_HOUR / 10 * 10 + 5;
									2: A_MIN = 50 + A_MIN % 10;
									3: A_MIN = A_MIN / 10 * 10 + 5;
									4: A_SEC = 50 + A_SEC % 10;
									5: A_SEC = A_SEC / 10 * 10 + 5;
								endcase
							end
					end
				10'b0000100000:  // 6
					begin
						if(mode == 1)
							begin
								case(cursor)
									0: C_HOUR = 60 + C_HOUR % 10;
									1: C_HOUR = C_HOUR / 10 * 10 + 6;
									2: C_MIN = 60 + C_MIN % 10;
									3: C_MIN = C_MIN / 10 * 10 + 6;
									4: C_SEC = 60 + C_SEC % 10;
									5: C_SEC = C_SEC / 10 * 10 + 6;
								endcase
							end
						else if(mode == 2)
							begin
								case(cursor)
									0: A_HOUR = 60 + A_HOUR % 10;
									1: A_HOUR = A_HOUR / 10 * 10 + 6;
									2: A_MIN = 60 + A_MIN % 10;
									3: A_MIN = A_MIN / 10 * 10 + 6;
									4: A_SEC = 60 + A_SEC % 10;
									5: A_SEC = A_SEC / 10 * 10 + 6;
								endcase
							end
					end
				10'b0001000000:  // 7
					begin
						if(mode == 1)
							begin
								case(cursor)
									0: C_HOUR = 70 + C_HOUR % 10;
									1: C_HOUR = C_HOUR / 10 * 10 + 7;
									2: C_MIN = 70 + C_MIN % 10;
									3: C_MIN = C_MIN / 10 * 10 + 7;
									4: C_SEC = 70 + C_SEC % 10;
									5: C_SEC = C_SEC / 10 * 10 + 7;
								endcase
							end
						else if(mode == 2)
							begin
								case(cursor)
									0: A_HOUR = 70 + A_HOUR % 10;
									1: A_HOUR = A_HOUR / 10 * 10 + 7;
									2: A_MIN = 70 + A_MIN % 10;
									3: A_MIN = A_MIN / 10 * 10 + 7;
									4: A_SEC = 70 + A_SEC % 10;
									5: A_SEC = A_SEC / 10 * 10 + 7;
								endcase
							end
					end
				10'b0010000000:  // 8
					begin
						if(mode == 1)
							begin
								case(cursor)
									0: C_HOUR = 80 + C_HOUR % 10;
									1: C_HOUR = C_HOUR / 10 * 10 + 8;
									2: C_MIN = 80 + C_MIN % 10;
									3: C_MIN = C_MIN / 10 * 10 + 8;
									4: C_SEC = 80 + C_SEC % 10;
									5: C_SEC = C_SEC / 10 * 10 + 8;
								endcase
							end
						else if(mode == 2)
							begin
								case(cursor)
									0: A_HOUR = 80 + A_HOUR % 10;
									1: A_HOUR = A_HOUR / 10 * 10 + 8;
									2: A_MIN = 80 + A_MIN % 10;
									3: A_MIN = A_MIN / 10 * 10 + 8;
									4: A_SEC = 80 + A_SEC % 10;
									5: A_SEC = A_SEC / 10 * 10 + 8;
								endcase
							end
					end
				10'b0100000000:  // 9
					begin
						if(mode == 1)
							begin
								case(cursor)
									0: C_HOUR = 90 + C_HOUR % 10;
									1: C_HOUR = C_HOUR / 10 * 10 + 9;
									2: C_MIN = 90 + C_MIN % 10;
									3: C_MIN = C_MIN / 10 * 10 + 9;
									4: C_SEC = 90 + C_SEC % 10;
									5: C_SEC = C_SEC / 10 * 10 + 9;
								endcase
							end
						else if(mode == 2)
							begin
								case(cursor)
									0: A_HOUR = 90 + A_HOUR % 10;
									1: A_HOUR = A_HOUR / 10 * 10 + 9;
									2: A_MIN = 90 + A_MIN % 10;
									3: A_MIN = A_MIN / 10 * 10 + 9;
									4: A_SEC = 90 + A_SEC % 10;
									5: A_SEC = A_SEC / 10 * 10 + 9;
								endcase
							end
					end
				10'b1000000000:  // 0
					begin
						if(mode == 1)
							begin
								case(cursor)
									0: C_HOUR = 0 + C_HOUR % 10;
									1: C_HOUR = C_HOUR / 10 * 10 + 0;
									2: C_MIN = 0 + C_MIN % 10;
									3: C_MIN = C_MIN / 10 * 10 + 0;
									4: C_SEC = 0 + C_SEC % 10;
									5: C_SEC = C_SEC / 10 * 10 + 0;
								endcase
							end
						else if(mode == 2)
							begin
								case(cursor)
									0: A_HOUR = 0 + A_HOUR % 10;
									1: A_HOUR = A_HOUR / 10 * 10 + 0;
									2: A_MIN = 0 + A_MIN % 10;
									3: A_MIN = A_MIN / 10 * 10 + 0;
									4: A_SEC = 0 + A_SEC % 10;
									5: A_SEC = A_SEC / 10 * 10 + 0;
								endcase
							end
					end
			endcase
		end
end

always @(posedge CLK or negedge RESETN)
begin
    if(!RESETN)
        cursor <= 0;
    else if(Button[1])  // 오른쪽 버튼
        begin
            if(cursor < 5)  // 최대값 체크 수정
                cursor <= cursor + 1;
        end
    else if(Button[2])  // 왼쪽 버튼
        begin
            if(cursor > 0)  // 최소값 체크 수정
                cursor <= cursor - 1;
        end
end

always @(posedge mode or negedge RESETN) begin
    if (!RESETN)
        cursor <= 0;
    else if (mode == 1 || mode == 2)
        cursor <= 0;
end

always @(cursor)
begin
    if(mode != 0)
        begin
            case(cursor)
                0: O <= 3'b000;
                1: O <= 3'b001;
                2: O <= 3'b010;
                3: O <= 3'b011;
                4: O <= 3'b100;
                5: O <= 3'b101;
                default: O <= 3'b000;
            endcase
        end
    else
        O <= 3'b000;
end

always @(KEY) 
begin 
	if(~RESETN)
		begin
			ALRAM_ON = 0;
		end
	else
		begin
			case(KEY)
				3'b010: 
					begin
						if(mode == 2)
							ALRAM_ON = 1;
					end
				3'b100:
					ALRAM_ON = 0;
			endcase
		end
	k[0] = 1910;
	k[1] = 1701;
	k[2] = 1516;
	k[3] = 1431;
	k[4] = 1275;
	k[5] = 1135;
	k[6] = 1011;
	k[7] = 955; 
	len[0] = 333;
	len[1] = 373;
	len[2] = 419;
	len[3] = 479;
	len[4] = 498;
	len[5] = 560;
	len[6] = 629;
	len[7] = 666;
end

always @(negedge RESETN or posedge CLK_100HZ) 
begin 
	if (RESETN == 1'b0) 
		begin 
			LCD_RS = 1'b1; 
			LCD_RW = 1'b1; 
			LCD_DATA = 8'b00000000; 
		end 
	else 
		begin 
			case (STATE) 
				FUNCTION_SET : 
					begin 
						LCD_RS = 1'b0; 
						LCD_RW = 1'b0; 
						LCD_DATA = 8'b00111100; 
					end 
				DISP_ONOFF : 
					begin 
						LCD_RS = 1'b0; 
						LCD_RW = 1'b0; 
						LCD_DATA = 8'b00001100; 
					end 
				ENTRY_MODE : 
					begin 
						LCD_RS = 1'b0; 
						LCD_RW = 1'b0; 
						LCD_DATA = 8'b00000110;
					end 
				LINE1 : 
					begin 
						 
						LCD_RW = 1'b0; 
						 
						case (CNT) 
							0 : 
								begin 
									LCD_RS = 1'b0; 
									LCD_DATA = 8'b10000000; 
								end 
							1 : 
								begin 
									LCD_RS = 1'b1; 
									LCD_DATA = 8'b00100000; // 
								end 
							2 : 
								begin 
									LCD_RS = 1'b1;
									if(mode == 0)
										LCD_DATA = 8'b00100000;
									else
										LCD_DATA = 8'b01011011; // space or [
								end 
							3 : 
								begin 
									LCD_RS = 1'b1; 
									if(mode == 0)
										LCD_DATA = 8'b01011011;
									else if(mode == 1)
										LCD_DATA = 8'b01000011;
									else if(mode == 2)
										LCD_DATA = 8'b01000001; // [ or C or A
								end 
							4 : 
								begin 
									LCD_RS = 1'b1; 
									if(mode == 0)
										LCD_DATA = 8'b01000011;
									else if(mode == 1)
										LCD_DATA = 8'b01010101;
									else if(mode == 2)
										LCD_DATA = 8'b01001100; // C pr U or L
								end           
							5 :              
								begin         
									LCD_RS = 1'b1; 
									if(mode == 0)
										LCD_DATA = 8'b01001100;
									else if(mode == 1)
										LCD_DATA = 8'b01010010;
									else if(mode == 2)
										LCD_DATA = 8'b01010010; // L pr R or R
								end           
							6 :              
								begin         
									LCD_RS = 1'b1;
									if(mode == 0)
										LCD_DATA = 8'b01001111;
									else
										LCD_DATA = 8'b00100000; // O pr Space
								end           
							7 :              
								begin         
									LCD_RS = 1'b1; 
									if(mode == 0)
										LCD_DATA = 8'b01000011;
									else
										LCD_DATA = 8'b01010011; // C or S
								end           
							8 :              
								begin         
									LCD_RS = 1'b1; 
									if(mode == 0)
										LCD_DATA = 8'b01001011;
									else
										LCD_DATA = 8'b01000101; // K or E
								end           
							9 :              
								begin         
									LCD_RS = 1'b1; 
									if(mode == 0)
										LCD_DATA = 8'b00100000;
									else
										LCD_DATA = 8'b01010100; // space or T
								end           
							10 :             
								begin         
									LCD_RS = 1'b1; 
									if(mode == 0)
										LCD_DATA = 8'b01001101;
									else
										LCD_DATA = 8'b00100000; // M or space
								end           
							11 :             
								begin         
									LCD_RS = 1'b1; 
									if(mode == 0)
										LCD_DATA = 8'b01001111;
									else
										LCD_DATA = 8'b01001101; // O or M
								end           
							12 :             
								begin         
									LCD_RS = 1'b1; 
									if(mode == 0)
										LCD_DATA = 8'b01000100;
									else
										LCD_DATA = 8'b01001111; // D or O
								end           
							13 :             
								begin         
									LCD_RS = 1'b1; 
									if(mode == 0)
										LCD_DATA = 8'b01000101;
									else
										LCD_DATA = 8'b01000100; // E or D
								end           
							14 :             
								begin         
									LCD_RS = 1'b1; 
									if(mode == 0)
										LCD_DATA = 8'b01011101;
									else
										LCD_DATA = 8'b01000101; // ] or E
								end           
							15 :             
								begin         
									LCD_RS = 1'b1; 
									if(mode == 0)
										LCD_DATA = 8'b00100000;
									else
										LCD_DATA = 8'b01011101; // space or ]
								end 
							16 : 
								begin 
									LCD_RS = 1'b1; 
									LCD_DATA = 8'b00100000; 
								end 
							default : 
								begin 
									LCD_RS = 1'b1; 
									LCD_DATA = 8'b00100000; 
								end 
						endcase 
						 
					end 
	 
				LINE2 : 
					begin 
						 
						LCD_RW = 1'b0; 
						 
						case (CNT) 
							0 : 
								begin 
									LCD_RS = 1'b0; 
									LCD_DATA = 8'b11000000; 
								end 
							1 : 
								begin 
									LCD_RS = 1'b1; 
									LCD_DATA = 8'b00100000; 
								end 
							2 : 
								begin 
									LCD_RS = 1'b1; 
									LCD_DATA = 8'b00100000; 
								end 
							3 : 
								begin 
									LCD_RS = 1'b1; 
									LCD_DATA = 8'b00100000; 
								end 
							4 : 
								begin 
									LCD_RS = 1'b1; 
									LCD_DATA = 8'b00100000; //
								end 
							5 : 
								begin 
									LCD_RS = 1'b1; 
									if(mode == 0)
										LCD_DATA = BUFF;
									else if(mode == 1)
										LCD_DATA = C_BUFF;
									else if(mode == 2)
										LCD_DATA = A_BUFF;	// H10
								end           
							6 :              
								begin         
									LCD_RS = 1'b1; 
									if(mode == 0)
										LCD_DATA = BUFF1;
									else if(mode == 1)
										LCD_DATA = C_BUFF1;
									else if(mode == 2)
										LCD_DATA = A_BUFF1;	// H1
								end           
							7 :              
								begin         
									LCD_RS = 1'b1; 
									LCD_DATA = 8'b00111010; // :
								end           
							8 :              
								begin         
									LCD_RS = 1'b1; 
									if(mode == 0)
										LCD_DATA = BUFF2;
									else if(mode == 1)
										LCD_DATA = C_BUFF2;
									else if(mode == 2)
										LCD_DATA = A_BUFF2; // M10
								end           
							9 :              
								begin         
									LCD_RS = 1'b1; 
									if(mode == 0)
										LCD_DATA = BUFF3;
									else if(mode == 1)
										LCD_DATA = C_BUFF3;
									else if(mode == 2)
										LCD_DATA = A_BUFF3; // M1
								end           
							10 :             
								begin         
									LCD_RS = 1'b1; 
									LCD_DATA = 8'b00111010;	// :
								end           
							11 :             
								begin         
									LCD_RS = 1'b1; 
									if(mode == 0)
										LCD_DATA = BUFF4;
									else if(mode == 1)
										LCD_DATA = C_BUFF4;
									else if(mode == 2)
										LCD_DATA = A_BUFF4; // S10
								end           
							12 :             
								begin         
									LCD_RS = 1'b1; 
									if(mode == 0)
										LCD_DATA = BUFF5;
									else if(mode == 1)
										LCD_DATA = C_BUFF5;
									else if(mode == 2)
										LCD_DATA = A_BUFF5; // S1
								end 
							13 : 
								begin 
									LCD_RS = 1'b1; 
									LCD_DATA = 8'b00100000;
								end 
							14 : 
								begin 
									LCD_RS = 1'b1; 
									if(ALRAM_ON == 0)
										LCD_DATA = 8'b01001111; 
									else if(ALRAM_ON == 1)
										LCD_DATA = 8'b00100000; 
								end 
							15 : 
								begin 
									LCD_RS = 1'b1; 
									if(ALRAM_ON == 0)
										LCD_DATA = 8'b01000110; 
									else if(ALRAM_ON == 1)
										LCD_DATA = 8'b01001111; 
								end 
							16 : 
								begin 
									LCD_RS = 1'b1; 
									if(ALRAM_ON == 0)
										LCD_DATA = 8'b01000110; 
									else if(ALRAM_ON == 1)
										LCD_DATA = 8'b01001110;
								end 
							default : 
								begin 
									LCD_RS = 1'b1; 
									LCD_DATA = 8'b00100000; 
								end 
						endcase 
						 
					end 
				default : 
					begin 
						LCD_RS = 1'b1; 
						LCD_RW = 1'b1; 
						LCD_DATA = 8'b00000000; 
					end 
			endcase 
		end 
end

always @(posedge CLK2) 
begin 
	if (~RESETN) 
		begin 
			BUFFER = 1'b0; 
			CNT_SOUND = 0; 
			index = 0;
			cnt = 0;
		end 
	else 
		begin 
			if(ALRAM_ON == 1)
				begin
					if(sound_mode == 1)
						begin
							if(index >= 8)
								index = 0;
							LIMIT = k[index];
							
							if (CNT_SOUND >= LIMIT) 
								begin 
									CNT_SOUND = 0; 
									BUFFER = ~ BUFFER; 
									if(cnt == len[index])
										begin
											cnt = 0;
											if(index >= 8)
												index = 0;
											else
												index = index + 1;
										end
									else
										cnt = cnt + 1;
								end 
							else 
								CNT_SOUND = CNT_SOUND + 1; 
						end
					else
						begin
							BUFFER = 1'b0; 
							CNT_SOUND = 0; 
							index = 0;
							cnt = 0;
						end
				end
		end 
end

always@(posedge CLK)
begin
	if(~RESETN)
		begin
			CNT1 = 0;
			sound_mode = 0;
		end
	else
		begin
			if(flag == 1)
				begin
					if(mode == 1)
						CNT1 = 0;
					else if(mode == 0)
						begin
							if(ALRAM_ON == 1)
								begin
									if((HOUR == A_HOUR) && (A_MIN < MIN && MIN <= A_MIN + 1))
										sound_mode = 1;
									else if((HOUR == A_HOUR) && (A_MIN == MIN) && (A_SEC <= SEC))
										sound_mode = 1;
									else
										sound_mode = 0;
								end
							else
								sound_mode = 0;
						end
					if(CNT1 >= 999)
						CNT1 = 0;
					else
						CNT1 = CNT1 + 1;
				end
		end
end

always@(posedge CLK)
begin
	if(~RESETN)
		SEC = 0;
	else
		begin
			if (mode == 1)
				SEC = C_SEC;
			else if(CNT1 >= 999)
				begin
					if(SEC >= 59)
						SEC = 0;
					else
						SEC = SEC + 1;
				end
			else if(SEC >= 60)
				SEC = 0;
		end
end

always@(posedge CLK)
begin
	if(~RESETN)
		MIN = 0;
	else
		begin
			if (mode == 1)
				MIN = C_MIN;
			else if((CNT1 >= 999) && (SEC == 59))
				begin
					if(MIN >= 59)
						MIN = 0;
					else
						MIN = MIN + 1;
				end
			else if(MIN >= 60)
				MIN = 0;
		end
end

always@(posedge CLK)
begin
	if(~RESETN)
		HOUR = 0;
	else
		begin
			if (mode == 1)
				HOUR = C_HOUR;
			else if((CNT1 >= 999) && (MIN == 59) && (SEC == 59))
				begin
					if(HOUR >= 23)
						HOUR = 0;
					else
						HOUR = HOUR + 1;
				end
			else if(HOUR >= 24)
				HOUR = 0;
		end
end

SEP S_SEP(SEC, S10, S1);
SEP M_SEP(MIN, M10, M1);
SEP H_SEP(HOUR, H10, H1);

SEP C_S_SEP(C_SEC, C_S10, C_S1);
SEP C_M_SEP(C_MIN, C_M10, C_M1);
SEP C_H_SEP(C_HOUR, C_H10, C_H1);

SEP A_S_SEP(A_SEC, A_S10, A_S1);
SEP A_M_SEP(A_MIN, A_M10, A_M1);
SEP A_H_SEP(A_HOUR, A_H10, A_H1);

DECODER S1_DECODE(BUFF5, S1);
DECODER S10_DECODE(BUFF4, S10);
DECODER M1_DECODE(BUFF3, M1);
DECODER M10_DECODE(BUFF2, M10);
DECODER H1_DECODE(BUFF1, H1);
DECODER H10_DECODE(BUFF, H10);

DECODER C_S1_DECODE(C_BUFF5, C_S1);
DECODER C_S10_DECODE(C_BUFF4, C_S10);
DECODER C_M1_DECODE(C_BUFF3, C_M1);
DECODER C_M10_DECODE(C_BUFF2, C_M10);
DECODER C_H1_DECODE(C_BUFF1, C_H1);
DECODER C_H10_DECODE(C_BUFF, C_H10);


DECODER A_S1_DECODE(A_BUFF5, A_S1);
DECODER A_S10_DECODE(A_BUFF4, A_S10);
DECODER A_M1_DECODE(A_BUFF3, A_M1);
DECODER A_M10_DECODE(A_BUFF2, A_M10);
DECODER A_H1_DECODE(A_BUFF1, A_H1);
DECODER A_H10_DECODE(A_BUFF, A_H10);

assign LCD_E = CLK_100HZ;
assign PIEZO = BUFFER; 

endmodule