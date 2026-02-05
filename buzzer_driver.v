
// buzzer_driver.v
// Generates square wave at given frequency
module buzzer_driver(
    input clk,               // 1MHz clock
    input resetn,
    input [15:0] divider,    // Clock divider for tone
    output reg piezo
);
    reg [15:0] cnt;

    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            cnt <= 0;
            piezo <= 0;
        end else begin
            if (divider == 0) begin
                piezo <= 0; // Silence during rest
            end else if (cnt >= divider) begin
                cnt <= 0;
                piezo <= ~piezo;
            end else begin
                cnt <= cnt + 1;
            end
        end
    end
endmodule
