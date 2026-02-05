module DECODER( 
 BUFF1, BCD
); 

input [3:0] BCD; 
output [7:0] BUFF1;
wire [7:0] BUFF1;
reg [7:0] BUFF; 

always @(BCD) 
begin 
	case (BCD) 
		4'b0000 : BUFF = 8'b00110000; //0 
		4'b0001 : BUFF = 8'b00110001; //1 
		4'b0010 : BUFF = 8'b00110010; //2 
		4'b0011 : BUFF = 8'b00110011; //3 
		4'b0100 : BUFF = 8'b00110100; //4 
		4'b0101 : BUFF = 8'b00110101; //5 
		4'b0110 : BUFF = 8'b00110110; //6 
		4'b0111 : BUFF = 8'b00110111; //7 
		4'b1000 : BUFF = 8'b00111000; //8 
		4'b1001 : BUFF = 8'b00111001; //9 
		default : BUFF = 8'b00110000; //NULL 
	endcase 
end
 
assign BUFF1 = BUFF;
 
endmodule
