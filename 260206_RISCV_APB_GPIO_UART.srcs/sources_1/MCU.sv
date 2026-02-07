`timescale 1ns / 1ps

module MCU (
    input  logic       clk,
    input  logic       reset,
    inout  logic [7:0] gpioa,
    inout  logic [7:0] gpiob,
    output logic       Tx,
    input  logic       Rx
    // output logic [7:0] gpiob,
    // input  logic [7:0] gpioc,
    // inout  logic [7:0] gpiod
);

    // ROM side signals  
    logic [31:0] instrCode;
    logic [31:0] instrMemAddr;

    // global signals
    wire         PCLK = clk;
    wire         PRESET = reset;
    // APB Interface Signals
    logic [31:0] PADDR;
    logic        PWRITE;
    logic        PENABLE;
    logic [31:0] PWDATA;

    logic        PSEL_RAM;
    logic        PSEL_GPIOA;
    logic        PSEL_GPIOB;
    logic        PSEL_GPIOC;
    logic        PSEL_UARTD;

    logic [31:0] PRDATA_RAM;
    logic [31:0] PRDATA_GPIOA;
    logic [31:0] PRDATA_GPIOB;
    logic [31:0] PRDATA_GPIOC;
    logic [31:0] PRDATA_UARTD;

    logic        PREADY_RAM;
    logic        PREADY_GPIOA;
    logic        PREADY_GPIOB;
    logic        PREADY_UARTD;
    // Internal Interface Signals
    logic        transfer;
    logic        ready;
    logic        write;
    logic [31:0] addr;
    logic [31:0] wdata;
    logic [31:0] rdata;

    ROM U_ROM (
        .addr(instrMemAddr),
        .data(instrCode)
    );

    CPU_RV32I U_RV32I_CORE (
        .clk         (clk),
        .reset       (reset),
        .instrCode   (instrCode),
        .instrMemAddr(instrMemAddr),
        .busWe       (write),
        .busAddr     (addr),
        .busWData    (wdata),
        .busRData    (rdata),
        .transfer    (transfer),
        .ready       (ready)
    );

    APB_Master U_APB_Master (
        // global signals
        .*,
        // APB Interface Signals
        .PSEL0(PSEL_RAM),
        .PSEL1(PSEL_GPIOA),
        .PSEL2(PSEL_GPIOB),
        .PSEL3(PSEL_GPIOC),
        .PSEL4(PSEL_UARTD),

        .PRDATA0(PRDATA_RAM),
        .PRDATA1(PRDATA_GPIOA),
        .PRDATA2(PRDATA_GPIOB),
        .PRDATA3(PRDATA_GPIOC),
        .PRDATA4(PRDATA_UARTD),

        .PREADY0(PREADY_RAM),
        .PREADY1(PREADY_GPIOA),
        .PREADY2(PREADY_GPIOB),
        .PREADY3(PREADY_GPIOC),
        .PREADY4(PREADY_UARTD)
    );

    APB_RAM U_APB_RAM (
        .*,
        .PSEL  (PSEL_RAM),
        .PRDATA(PRDATA_RAM),
        .PREADY(PREADY_RAM)
    );

    GPIO_Periph U_GPIOA (
        .*,
        .PSEL  (PSEL_GPIOA),
        .PRDATA(PRDATA_GPIOA),
        .PREADY(PREADY_GPIOA),
        .gpio  (gpioa)
    );
    GPIO_Periph U_GPIOB (
        .*,
        .PSEL  (PSEL_GPIOB),
        .PRDATA(PRDATA_GPIOB),
        .PREADY(PREADY_GPIOB),
        .gpio  (gpiob)
    );

    // GPIO_Periph U_GPIOC (
    //     .*,
    //     .PSEL(PSEL_GPIOC),
    //     .PRDATA(PRDATA_GPIOC),
    //     .PREADY(PREADY_GPIOC),
    //     .gpi(gpioc)
    // );

    UART_Periph UART_Periph (
        .*,
        .PSEL(PSEL_UARTD),
        .PRDATA(PRDATA_UARTD),
        .PREADY(PREADY_UARTD),
        // External Signals
        .rx(Rx),
        .tx(Tx)
    );

    // GPIO_Periph U_GPIOD (
    //     .*,
    //     .PSEL  (PSEL_UARTD),
    //     .PRDATA(PRDATA_UARTD),
    //     .PREADY(PREADY_UARTD),
    //     .gpio  (gpiod)
    // );


    // APB_Slave U_APB_Slave2 (
    //     .*,
    //     .PSEL  (PSEL_SLAVE2),
    //     .PRDATA(PRDATA_SLAVE2),
    //     .PREADY(PREADY_SLAVE2)
    // );

    // APB_Slave U_APB_Slave3 (
    //     .*,
    //     .PSEL  (PSEL_GPIOC),
    //     .PRDATA(PRDATA_GPIOC),
    //     .PREADY(PREADY_GPIOC)
    // );

endmodule

