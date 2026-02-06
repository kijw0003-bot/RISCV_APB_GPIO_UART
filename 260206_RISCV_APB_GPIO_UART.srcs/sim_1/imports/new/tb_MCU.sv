`timescale 1ns / 1ps


module tb_MCU ();
    logic       clk;
    logic       reset;
    logic [3:0] gpoa;
    logic [3:0] gpob;
    logic [3:0] gpic;

    tri   [3:0] gpiod;  // ⭐ 핵심
    logic [3:0] gpiod_drv;  // TB에서 밀어주는 값
    logic       gpiod_oe;  // TB output enable

    // TB → DUT drive
    assign gpiod = gpiod_oe ? gpiod_drv : 'z;


    MCU dut (.*);

    always #5 clk = ~clk;

    initial begin
        clk = 0;
        reset = 1;
        gpic = 1;
        gpiod_drv = 8;
        gpiod_oe = 1;
        #10 reset = 0;
        #10000;
        $stop;

    end

endmodule
