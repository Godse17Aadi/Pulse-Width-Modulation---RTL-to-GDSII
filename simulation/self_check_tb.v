`timescale 1ns / 1ps
module self_check_tb;

    reg clk;
    reg rst;
    reg [2:0] sw;
    wire pwm_out;


    pwm uut (
        .clk(clk),
        .rst(rst),
        .sw(sw),
        .pwm_out(pwm_out)
    );
        
    integer errors = 0;
    integer checks = 0;

    //50MHz clock
    initial clk = 1'b0;
    always #10 clk = ~clk;

    //Waveform Dump
    initial begin
        $dumpfile("pwm_tb.vcd");
        $dumpvars(0, self_check_tb); /// Sets your testbench module as the top-level root for dumping
    end

    //Pauses this specific block for 200,000 simulation time units 
    initial begin
        #200000
        $display("[FAIL] Watchdog timeout");
        $finish;
    end

    //Checker task
    task check(input condition, input [8*64-1:0] msg); //[8*64-1:0] means 8 bits × 64 characters = 512 bits, so the message can hold up to 64 characters
        begin 
            checks=checks+1;
            if(!condition) begin
                errors = errors + 1;
                $display("FAIL: t=%0t : %0s",$time,msg);
            end
        end
    endtask

    //Measure High and rising edges
    task measure(input integer nper, output integer highs, output integer rises);
        integer i;
        reg prev;
        begin
            highs=0;
            rises=0;
            prev = pwm_out;
            for(i=0; i<nper*10; i=i+1) begin  //Counting the values 0 through 9 gives 10 values. Each value lasts exactly one clock cycle, so one full trip around the counter takes 10 clock cycles.
                @(posedge clk); #1;//Samples 1 ns after each clock edge so the DUT outputs have settled
                if (pwm_out === 1'b1) highs = highs + 1;
                if (pwm_out === 1'b1 && prev !== 1'b1) rises = rises + 1;
                prev = pwm_out;
            end
        end
    endtask

    //Duty Test, verify duty and epriod

    task test_duty(input [2:0] s);
        integer h, r;
        integer expected_high;

        begin
            sw=s;
            repeat(12)@(posedge clk);
            measure(3,h,r);  //looking at 3 full periods i.e. 30 cycles

            expected_high=3*(s+1);
            
            check(h===expected_high, "high cycle count wrong (duty cycle)");
            check(r===3, "rising edge count wrong (period !=10 clks)");

            $display( "INFO sw=%b high=%0d (exp %0d), rising edges = %0d (exp 3)" , s,h, expected_high,r);

        end
    endtask
    
    
    //main

    integer k;
    initial begin
        rst=1'b0;
        sw=3'b000;

        //test 1 power up , reset

        #5 rst=1'b1;
        #1 check(pwm_out===1'b0,"pwm_out is not 0 during the reset phase");

        repeat(3) @(posedge clk);

        #1 check(pwm_out===1'b0,"pwm_out not held 0 while rst is high");
        @(negedge clk) rst = 1'b0; 
        //test 2 - checking switch combiation

        for (k = 0; k < 8; k = k + 1)
            test_duty(k[2:0]); //A bug like a typo in one case branch (say 3'b101: duty_cycle <= 7; instead of 6) would be caught, because only that iteration would produce the wrong highs count.

         //test 3 - checking random switch changes

         for(k=0;k<20; k=k+1)
            test_duty($random);   

         //test 4 asynchronous rest in mid of work

         sw=3'b111;
         repeat(25) @(posedge clk);
         #3 rst=1'b1;
         #1 check(pwm_out===1'b0,"asnychronus reset did not clear pwm_out immediately");//If the reset were synchronous, the output would still be high at this moment and the check would fail.

         repeat(15) begin
            @(posedge clk); #1;
            check(pwm_out===1'b0, "pwm_out went high while rst asserted");//This holds reset for 15 clocks and checks the output on every clock, not just once. That confirms reset holds the output low and doesn't just glitch it low for an instant.
        end
        @(negedge clk) rst=1'b0;

        //test 5 -recovery after reset

        test_duty(3'b100); //50%

        //finally
        $display("**---SUMMARYY---**");
        $display("checks run - %0d   errors - %0d", checks, errors);

        if(errors==0) $display("-----TEST PASSED----");
        else $display("----TEST FAILED----");

        $display("**----END----**");
        $finish;

    end
endmodule


    
    