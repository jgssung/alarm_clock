// melody_player.v
// Plays simplified version of "Für Elise" using piezo buzzer

module melody_player(
    input clk,            // 1MHz clock
    input resetn,         // Active-low reset
    output piezo          // Output to piezo buzzer
);

    reg [7:0] note_index;
    reg [23:0] delay_counter;
    reg [15:0] note_divider;
    wire [15:0] current_divider;

    reg [7:0] melody [0:23];
    reg [23:0] durations [0:23];

    // Instantiate melody ROM
    melody_rom rom (
        .note_code(melody[note_index]),
        .divider(current_divider)
    );

    // Instantiate buzzer driver
    buzzer_driver buzzer_unit (
        .clk(clk),
        .resetn(resetn),
        .divider(current_divider),
        .piezo(piezo)
    );

    initial begin
        melody[0] = 8'd2;  // E5
        melody[1] = 8'd255; // rest
        melody[2] = 8'd1;  // D#5
        melody[3] = 8'd255; // rest
        melody[4] = 8'd2;  // E5
        melody[5] = 8'd255; // rest
        melody[6] = 8'd1;  // D#5
        melody[7] = 8'd255; // rest
        melody[8] = 8'd2;  // E5
        melody[9] = 8'd255; // rest
        melody[10] = 8'd9;  // B4
        melody[11] = 8'd11; // D5
        melody[12] = 8'd10; // C5
        melody[13] = 8'd7;  // A4
        melody[14] = 8'd255; // rest
        melody[15] = 8'd0;  // C4
        melody[16] = 8'd4;  // E4
        melody[17] = 8'd7;  // A4
        melody[18] = 8'd9;  // B4
        melody[19] = 8'd4;  // E4
        melody[20] = 8'd8;  // G#4
        melody[21] = 8'd9;  // B4
        melody[22] = 8'd10; // C5
        melody[23] = 8'd255; // final rest

        durations[0] = 24'd500_000;
        durations[1] = 24'd100_000;
        durations[2] = 24'd500_000;
        durations[3] = 24'd100_000;
        durations[4] = 24'd500_000;
        durations[5] = 24'd100_000;
        durations[6] = 24'd500_000;
        durations[7] = 24'd100_000;
        durations[8] = 24'd500_000;
        durations[9] = 24'd100_000;
        durations[10] = 24'd500_000;
        durations[11] = 24'd500_000;
        durations[12] = 24'd500_000;
        durations[13] = 24'd500_000;
        durations[14] = 24'd100_000;
        durations[15] = 24'd500_000;
        durations[16] = 24'd500_000;
        durations[17] = 24'd500_000;
        durations[18] = 24'd500_000;
        durations[19] = 24'd500_000;
        durations[20] = 24'd500_000;
        durations[21] = 24'd500_000;
        durations[22] = 24'd500_000;
        durations[23] = 24'd200_000;
    end

    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            note_index <= 0;
            delay_counter <= 0;
        end else begin
            if (delay_counter >= durations[note_index]) begin
                delay_counter <= 0;
                note_index <= (note_index == 23) ? 0 : note_index + 1;
            end else begin
                delay_counter <= delay_counter + 1;
            end
        end
    end
endmodule