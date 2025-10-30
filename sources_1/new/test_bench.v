// src_code_tb.v
`timescale 1ns / 1ps

module src_code_tb;

    // 1. Declare signals that connect to the Device Under Test (DUT)
    reg clk;
    reg rst;
    reg btn_pause;
    reg btn_next;
    wire [7:0] an;
    wire [7:0] seg;
    wire led_boarding;

    // 2. Instantiate the Device Under Test (DUT)
    src_code DUT (
        .clk(clk),
        .rst(rst),
        .btn_pause(btn_pause),
        .btn_next(btn_next),
        .an(an),
        .seg(seg),
        .led_boarding(led_boarding)
    );

    // 3. Clock Generation (Needed for sequential logic)
    localparam CLOCK_PERIOD = 10; // 10 ns for 100 MHz

    initial begin
        clk = 0;
        forever #(CLOCK_PERIOD / 2) clk = ~clk;
    end

    // 4. Stimulus Generation (The actual test sequence)
    initial begin
        // Initialize inputs
        rst = 1;
        btn_pause = 0;
        btn_next = 0;

        // Apply Reset for a short duration
        #100 rst = 0;

        // Wait for the system to run for 20 seconds
        $display("--- Running Initial Countdown (Train 101, 5 min) ---");
        // FIX: Using exponent notation (20e9 = 20 * 10^9 ns = 20 seconds)
        #20e9; 

        // Test btn_next pulse
        $display("--- Pressing NEXT button ---");
        btn_next = 1;
        #200; // Hold button for 200 ns
        btn_next = 0;
        
        // Wait for the next schedule to start (Train 24, 12 min)
        // Wait 20 seconds
        #20e9; 

        // Test btn_pause pulse
        $display("--- Pressing PAUSE button ---");
        btn_pause = 1;
        #200; 
        btn_pause = 0;

        $display("--- PAUSED for 5 seconds ---");
        // FIX: Using exponent notation (5e9 = 5 * 10^9 ns = 5 seconds)
        #5e9; 

        // Test btn_pause again to resume
        $display("--- Pressing PAUSE button to RESUME ---");
        btn_pause = 1;
        #200; 
        btn_pause = 0;

        // Finish the simulation
        #20e9;
        $finish; 
    end
    
    // Optional: Monitor key state changes in the console
    always @(posedge clk) begin
        if (rst) $display("@%0t: System Reset", $time);
    end

endmodule