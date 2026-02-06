`timescale 1ns / 1ps

module APB_RAM (
    // global signals
    input  logic        PCLK,
    // APB Interface Signals
    input  logic [31:0] PADDR,
    input  logic        PWRITE,
    input  logic        PENABLE,
    input  logic [31:0] PWDATA,
    input  logic        PSEL,
    output logic [31:0] PRDATA,
    output logic        PREADY
);
    logic [31:0] mem[0:2**12-1];  // range : 0x0000 ~ 0x0fff

    always_ff @(posedge PCLK) begin
        PREADY <= 0;
        if (PSEL & PENABLE) begin
            PREADY <= 1;
            if (PWRITE) mem[PADDR[11:2]] <= PWDATA;
            else PRDATA <= mem[PADDR[11:2]];
        end
    end

endmodule
