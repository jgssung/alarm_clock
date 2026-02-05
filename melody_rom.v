// melody_rom.v
// Converts note code to clock divider
module melody_rom(
    input [7:0] note_code,
    output reg [15:0] divider
);
    always @(*) begin
        case (note_code)
            8'd0: divider = 16'd1911;  // C4 ~ 261.6 Hz
            8'd1: divider = 16'd803;   // D#5 ~ 622.25 Hz
            8'd2: divider = 16'd758;   // E5 ~ 659.25 Hz
            8'd4: divider = 16'd1517;  // E4 ~ 329.63 Hz
            8'd7: divider = 16'd1136;  // A4 ~ 440 Hz
            8'd8: divider = 16'd1204;  // G#4 ~ 415.30 Hz
            8'd9: divider = 16'd1012;  // B4 ~ 493.88 Hz
            8'd10: divider = 16'd954;  // C5 ~ 523.25 Hz
            8'd11: divider = 16'd851;  // D5 ~ 587.33 Hz
            8'd255: divider = 16'd0;   // Rest
            default: divider = 16'd0;
        endcase
    end
endmodule