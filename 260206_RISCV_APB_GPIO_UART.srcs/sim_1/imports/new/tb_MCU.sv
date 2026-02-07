`timescale 1ns / 1ps


module tb_MCU ();
    logic       clk;
    logic       reset;
    logic       Tx;
    logic       Rx;

    tri   [7:0] gpioa;  // ⭐ 핵심
    logic [7:0] gpioa_drv;  // TB에서 밀어주는 값
    logic       gpioa_oe;  // TB output enable

    tri   [7:0] gpiob;  // ⭐ 핵심
    logic [7:0] gpiob_drv;  // TB에서 밀어주는 값
    logic       gpiob_oe;  // TB output enable

    // TB → DUT drive
    assign gpioa = gpioa_oe ? gpioa_drv : 'z;
    assign gpiob = gpiob_oe ? gpiob_drv : 'z;


    parameter CLK_SIZE = 1000_000_000;
    parameter BPS = CLK_SIZE / 9600;


    MCU dut (.*);

    always #5 clk = ~clk;

    initial begin
        clk = 0;
        reset = 1;
        Rx = 1;
        // gpiob_drv = 8'h20;
        gpiob_oe = 0;
        gpioa_oe = 0;
        #10 reset = 0;
        send_rx(8'h01);
        #30;
        send_rx(8'h02);
        #30;
        send_rx(8'h03);
        #30;
        send_rx(8'h04);
        #30;
        send_rx(8'h01);
        #30;
        send_rx(8'h02);
        #30;
        send_rx(8'h06);
        #30;
        send_rx(8'h07);
        #10000;
        $stop;

    end

    task send_rx(logic [7:0] str);
        Rx = 0;
        #(BPS);

        for (int i = 0; i < 8; i++) begin
            Rx = str[i];
            #(BPS);
        end
        Rx = 1;
        #(BPS);
    endtask  //

endmodule
