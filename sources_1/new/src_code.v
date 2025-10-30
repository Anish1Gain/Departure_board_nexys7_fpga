// =================================================================================
// Project: train_departure_board
// Author: Anish Gain
// =================================================================================
module src_code(
    // --- Inputs ---
    input clk,          // Main 100 MHz clock from the Nexys A7 board
    input rst,          // Reset signal to initialize the system
    input btn_pause,    // Pushbutton to pause/resume the countdown
    input btn_next,     // Pushbutton to skip to the next train schedule
    
    // --- Outputs ---
    output reg [7:0] an,    // 8-bit output to control the 8 anodes of the seven-segment display (active-low)
    output reg [7:0] seg,   // 8-bit output to control the 7 segments + decimal point (active-low)
    output led_boarding    // Single LED to indicate boarding status
    );

    // =================================================================================
    // Parameters and Constants
    // Using parameters makes the code readable, maintainable, and easy to modify.
    // =================================================================================
    localparam CLOCK_FREQUENCY = 100_000_000; // 100 MHz
    localparam NUM_TRAINS      = 4;

    // Counter limits to generate tick signals
    localparam TICK_1S_LIMIT   = CLOCK_FREQUENCY - 1;
    localparam TICK_2HZ_LIMIT  = (CLOCK_FREQUENCY / 2) - 1;
    localparam TICK_1KHZ_LIMIT = (CLOCK_FREQUENCY / 1000) - 1;

    // =================================================================================
    // Clock Tick Generation
    // =================================================================================
    reg [26:0] counter_1s = 0;
    wire       tick_1s;
    assign     tick_1s = (counter_1s == TICK_1S_LIMIT);

    reg [25:0] counter_2hz = 0;
    wire       tick_2hz;
    assign     tick_2hz = (counter_2hz == TICK_2HZ_LIMIT);

    reg [16:0] counter_1khz = 0;
    wire       tick_1khz;
    assign     tick_1khz = (counter_1khz == TICK_1KHZ_LIMIT);

    always @(posedge clk) begin
        counter_1s   <= tick_1s   ? 0 : counter_1s + 1;
        counter_2hz  <= tick_2hz  ? 0 : counter_2hz + 1;
        counter_1khz <= tick_1khz ? 0 : counter_1khz + 1;
    end
    
    // =================================================================================
    // Button Debouncing and Pulse Generation
    // =================================================================================
    reg [2:0]  pause_sync, next_sync;
    wire       debounced_pause, debounced_next;
    reg        prev_pause_state, prev_next_state;
    wire       pause_pulse, next_pulse;
    
    always @(posedge clk) begin
        if(tick_1khz) begin
            pause_sync <= {pause_sync[1:0], btn_pause};
            next_sync  <= {next_sync[1:0], btn_next};
        end
    end
    
    assign debounced_pause = (pause_sync == 3'b111);
    assign debounced_next  = (next_sync == 3'b111);
    
    always @(posedge clk) begin
        prev_pause_state <= debounced_pause;
        prev_next_state  <= debounced_next;
    end
    
    assign pause_pulse = debounced_pause && !prev_pause_state;
    assign next_pulse  = debounced_next && !prev_next_state;

    // =================================================================================
    // Main Controller FSM and Data Logic
    // =================================================================================
    localparam S_RUN   = 1'b0;
    localparam S_PAUSE = 1'b1;
    reg        state   = S_RUN;

    reg [15:0] schedule [0:NUM_TRAINS-1];
    initial begin
        schedule[0] <= {8'd101, 8'd5};
        schedule[1] <= {8'd24,  8'd12};
        schedule[2] <= {8'd7,   8'd2};
        schedule[3] <= {8'd315, 8'd30};
    end

    reg [$clog2(NUM_TRAINS)-1:0] train_index = 0;
    reg [7:0]  current_line = 0;
    reg [6:0]  time_min = 0;
    reg [5:0]  time_sec = 0;
    
    // Registers to hold pre-calculated BCD values for the display
    reg [3:0] display_line_d2, display_line_d1, display_line_d0;
    reg [3:0] display_time_d1, display_time_d0;

    wire [$clog2(NUM_TRAINS)-1:0] next_train_index;
    assign next_train_index = (train_index == NUM_TRAINS - 1) ? 0 : train_index + 1;

    wire boarding_active = (time_min < 2) || (time_min == 2 && time_sec == 0);

    always @(posedge clk) begin
        if (rst) begin
            state        <= S_RUN;
            train_index  <= 0;
            current_line <= schedule[0][15:8];
            time_min     <= schedule[0][7:0];
            time_sec     <= 0;
            // Pre-calculate BCD on reset
            display_line_d2 <= schedule[0][15:8] / 100;
            display_line_d1 <= (schedule[0][15:8] % 100) / 10;
            display_line_d0 <= schedule[0][15:8] % 10;
            display_time_d1 <= schedule[0][7:0] / 10;
            display_time_d0 <= schedule[0][7:0] % 10;
        end else begin
            if (pause_pulse) begin
                state <= ~state;
            end

            if (next_pulse) begin
                train_index  <= next_train_index;
                current_line <= schedule[next_train_index][15:8];
                time_min     <= schedule[next_train_index][7:0];
                time_sec     <= 0;
                state        <= S_RUN;
                // Pre-calculate BCD for next train
                display_line_d2 <= schedule[next_train_index][15:8] / 100;
                display_line_d1 <= (schedule[next_train_index][15:8] % 100) / 10;
                display_line_d0 <= schedule[next_train_index][15:8] % 10;
                display_time_d1 <= schedule[next_train_index][7:0] / 10;
                display_time_d0 <= schedule[next_train_index][7:0] % 10;
            end

            if (tick_1s && state == S_RUN) begin
                if (time_sec > 0) begin
                    time_sec <= time_sec - 1;
                end else begin
                    if (time_min > 0) begin
                        time_min    <= time_min - 1;
                        time_sec    <= 59;
                        // Pre-calculate BCD for next minute
                        display_time_d1 <= (time_min - 1) / 10;
                        display_time_d0 <= (time_min - 1) % 10;
                    end else begin
                        train_index  <= next_train_index;
                        current_line <= schedule[next_train_index][15:8];
                        time_min     <= schedule[next_train_index][7:0];
                        time_sec     <= 0;
                        // Pre-calculate BCD for next train
                        display_line_d2 <= schedule[next_train_index][15:8] / 100;
                        display_line_d1 <= (schedule[next_train_index][15:8] % 100) / 10;
                        display_line_d0 <= schedule[next_train_index][15:8] % 10;
                        display_time_d1 <= schedule[next_train_index][7:0] / 10;
                        display_time_d0 <= schedule[next_train_index][7:0] % 10;
                    end
                end
            end
        end
    end

    // =================================================================================
    // LED Control Logic
    // =================================================================================
    reg led_state = 0;
    always @(posedge clk) begin
        if (rst || !boarding_active) begin
            led_state <= 1'b0;
        end else if (tick_2hz) begin
            led_state <= ~led_state;
        end
    end
    assign led_boarding = led_state;

    // =================================================================================
    // Seven-Segment Display Driver
    // =================================================================================
    reg [2:0]  digit_select = 0;
    reg [3:0]  display_data_bcd;
    
    always @(posedge clk) begin
        if (tick_1khz) begin
            digit_select <= digit_select + 1;
        end
    end
    
    always @(*) begin
        case(digit_select)
            3'b000: display_data_bcd = display_time_d0;
            3'b001: display_data_bcd = display_time_d1;
            3'b010: display_data_bcd = 11; // Code for 't'
            3'b011: display_data_bcd = 12; // Code for blank
            3'b100: display_data_bcd = 12;
            3'b101: display_data_bcd = display_line_d0;
            3'b110: display_data_bcd = display_line_d1;
            3'b111: display_data_bcd = 10; // Code for 'L'
            default: display_data_bcd = 12;
        endcase
    end
    
    always @(*) begin
        case(display_data_bcd)
            0:  seg = 8'hC0; 1:  seg = 8'hF9; 2:  seg = 8'hA4; 3:  seg = 8'hB0;
            4:  seg = 8'h99; 5:  seg = 8'h92; 6:  seg = 8'h82; 7:  seg = 8'hF8;
            8:  seg = 8'h80; 9:  seg = 8'h90; 10: seg = 8'hC7; // L
            11: seg = 8'h87; // t
            12: seg = 8'hFF; // Blank
            default: seg = 8'hFF;
        endcase
    end

    always @(*) begin
        case(digit_select)
            3'b000: an = 8'b11111110; 3'b001: an = 8'b11111101;
            3'b010: an = 8'b11111011; 3'b011: an = 8'b11110111;
            3'b100: an = 8'b11101111; 3'b101: an = 8'b11011111;
            3'b110: an = 8'b10111111; 3'b111: an = 8'b01111111;
            default: an = 8'hFF;
        endcase
    end

endmodule

