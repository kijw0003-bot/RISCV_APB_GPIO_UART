`timescale 1ns / 1ps

// 8'd0000_0000 : led 0 on
// 8'd0000_0001 : led 1 on
// 8'd0000_0002 : led 0 off
// 8'd0000_0003 : led 1 off
// 8'd0000_0006 : 원래 켜져 있던거 다 끄고 0부터 led left shift
// 8'd0000_0007 : 원래 켜져 있던거 다 끄고 7부터 led right shift

module UART_Periph (
    // global signals
    input  logic        PCLK,
    input  logic        PRESET,
    // APB Interface Signals
    input  logic [31:0] PADDR,
    input  logic        PWRITE,
    input  logic        PENABLE,
    input  logic [31:0] PWDATA,
    input  logic        PSEL,
    output logic [31:0] PRDATA,
    output logic        PREADY,
    // External Signals
    input  logic        rx,
    output logic        tx
);
    logic [7:0] idr;
    logic [7:0] odr;
    logic [3:0] cr;

    APB_SlaveIntrf_UART U_APB_SlaveIntrf_GPIO (.*);
    UART U_UART (.*);

endmodule

module UART (
    input logic PCLK,
    input logic PRESET,

    input  logic        PREADY,
    input  logic [31:0] PADDR,
    input  logic        PWRITE,
    input  logic        PENABLE,
    input  logic        PSEL,
    // Internal Signals
    output logic [ 3:0] cr,
    output logic [ 7:0] idr,
    input  logic [ 7:0] odr,
    // External Signals
    input  logic        rx,
    output logic        tx
);

    logic [7:0] tx_fifo_rdata;
    logic [7:0] rx_data_out;
    logic baud_tick;
    logic tx_busy, rx_done;
    logic [7:0] idr_buf;
    wire tx_fifo_write = PREADY & PSEL & (PADDR[3:2] == 2'd2);
    wire rx_fifo_read = ~rx_fifo_empty & ~PENABLE & PSEL & (PADDR[3:2] == 2'd1);

    assign cr = {tx_fifo_full, tx_fifo_empty, rx_fifo_full, rx_fifo_empty};

    always_ff @(posedge PCLK, posedge PRESET) begin
        if (PRESET) begin
            idr <= 0;
        end else begin
            if (rx_fifo_read) begin
                idr <= idr_buf;
            end

        end
    end

    fifo_8bit u_tx_fifo_8bit (
        .clk  (PCLK),
        .reset(PRESET),
        .wdata(odr),
        .wr   (tx_fifo_write),
        .rd   (~tx_busy),
        .full (tx_fifo_full),
        .empty(tx_fifo_empty),
        .rdata(tx_fifo_rdata)
    );

    tick_generator #(
        .TICK_RATE(9600 * 16)
    ) u_baud_tick_generator (
        .clk  (PCLK),
        .reset(PRESET),
        .tick (baud_tick)
    );

    uart_tx U_uart_tx (
        .clk          (PCLK),
        .reset        (PRESET),
        .start_trigger(~tx_fifo_empty),
        .baud_tick    (baud_tick),
        .data_in      (tx_fifo_rdata),
        .tx           (tx),
        .tx_busy      (tx_busy)
    );

    uart_rx U_uart_rx (
        .clk      (PCLK),
        .reset    (PRESET),
        .baud_tick(baud_tick),
        .rx       (rx),
        .data_out (rx_data_out),
        .rx_done  (rx_done)
    );

    fifo_8bit u_rx_fifo_8bit (
        .clk  (PCLK),
        .reset(PRESET),
        .wdata(rx_data_out),
        .wr   (rx_done),
        .rd   (rx_fifo_read),
        .full (rx_fifo_full),
        .empty(rx_fifo_empty),
        .rdata(idr_buf)
    );

endmodule

module APB_SlaveIntrf_UART (
    // global signals
    input  logic        PCLK,
    input  logic        PRESET,
    // APB Interface Signals
    input  logic [31:0] PADDR,
    input  logic        PWRITE,
    input  logic        PENABLE,
    input  logic [31:0] PWDATA,
    input  logic        PSEL,
    output logic [31:0] PRDATA,
    output logic        PREADY,
    // Internal Signals
    input  logic [ 7:0] idr,
    output logic [ 7:0] odr,
    input  logic [ 3:0] cr
);

    logic [31:0] slv_reg0, slv_reg1, slv_reg2, slv_reg3, slv_reg4;
    assign odr = slv_reg2[7:0];
    // assign slv_reg1 = {{28{1'b0}}, idr};


    always_ff @(posedge PCLK, posedge PRESET) begin
        if (PRESET) begin
            slv_reg0 <= 0;
            slv_reg2 <= 0;
            slv_reg3 <= 0;
            PREADY   <= 0;
        end else begin
            PREADY <= 1'b0;
            if (PSEL & PENABLE) begin
                PREADY <= 1'b1;
                PRDATA <= 0;
                if (PWRITE) begin
                    case (PADDR[3:2])
                        2'd0: slv_reg0 <= PWDATA;
                        2'd1: slv_reg1 <= PWDATA;
                        2'd2: slv_reg2 <= PWDATA;  // odr
                        2'd3: slv_reg3 <= PWDATA;  // control register
                    endcase
                end else begin
                    case (PADDR[3:2])
                        2'd0: PRDATA <= slv_reg0;
                        2'd1: PRDATA <= {{24{1'b0}}, idr};  //{28'b0, idr};
                        2'd2: PRDATA <= slv_reg2;  // odr
                        2'd3: PRDATA <= {{28{1'b0}}, cr};  // control register
                    endcase
                end
            end
        end
    end


endmodule

module fifo_8bit (
    input        clk,
    input        reset,
    input  [7:0] wdata,
    input        wr,
    input        rd,
    output       full,
    output       empty,
    output [7:0] rdata
);

    wire [3:0] w_wptr, w_rptr;
    wire w_empty, w_full;
    sram u_sram (
        .clk(clk),
        .wptr(w_wptr),
        .rptr(w_rptr),
        .wdata(wdata),
        .wr(wr & ~w_full),
        .rdata(rdata)
    );

    sram_control_unit u_sram_control_unit (
        .clk(clk),
        .reset(reset),
        .wr(wr),
        .rd(rd),
        .full(w_full),
        .empty(w_empty),
        .wptr(w_wptr),
        .rptr(w_rptr)
    );

    assign full  = w_full;
    assign empty = w_empty;

endmodule

module sram (
    input        clk,
    input  [3:0] wptr,
    input  [3:0] rptr,
    input  [7:0] wdata,
    input        wr,
    output [7:0] rdata
);

    logic [7:0] c_data_reg[0:15], n_data_reg[0:15];

    always_ff @(posedge clk) begin
        c_data_reg <= n_data_reg;
    end

    always_comb begin
        n_data_reg = c_data_reg;
        if (wr) begin
            n_data_reg[wptr] = wdata;
        end
    end
    // output CL
    assign rdata = c_data_reg[rptr];
endmodule


module sram_control_unit (
    input clk,
    input reset,
    input wr,
    input rd,
    output full,
    output empty,
    output [3:0] wptr,
    output [3:0] rptr
);

    logic [3:0] c_wptr, n_wptr, c_rptr, n_rptr;
    logic c_empty, n_empty, c_full, n_full;

    assign full  = c_full;
    assign empty = c_empty;
    assign wptr  = c_wptr;
    assign rptr  = c_rptr;

    always_ff @(posedge clk, posedge reset) begin
        if (reset) begin
            c_empty <= 1'b1;
            c_full  <= 1'b0;
            c_wptr  <= 4'd0;
            c_rptr  <= 4'd0;
        end else begin
            c_empty <= n_empty;
            c_full  <= n_full;
            c_wptr  <= n_wptr;
            c_rptr  <= n_rptr;
        end
    end

    always_comb begin
        n_empty = c_empty;
        n_full  = c_full;
        n_wptr  = c_wptr;
        n_rptr  = c_rptr;
        case ({
            wr, rd
        })
            2'b10: begin  // write
                n_empty = 0;
                if (!c_full) begin
                    n_wptr = c_wptr + 1;
                    if (n_wptr == c_rptr) begin
                        n_full = 1;
                    end else begin
                        n_full = 0;
                    end
                end
            end

            2'b01: begin  // read
                n_full = 0;
                if (!c_empty) begin
                    n_rptr = c_rptr + 1;
                    if (n_rptr == c_wptr) begin
                        n_empty = 1;
                    end else begin
                        n_empty = 0;
                    end
                end
            end

            2'b11: begin  // write & read
                n_empty = 0;
                n_full  = 0;
                if (!c_full && !c_empty) begin  // write & read
                    n_wptr = c_wptr + 1;
                    n_rptr = c_rptr + 1;
                end else if (c_full) begin  // read
                    n_rptr = c_rptr + 1;
                end
                if (c_empty) begin  // write
                    n_wptr = c_wptr + 1;
                end
            end
        endcase
    end
endmodule




module tick_generator #(
    parameter TICK_RATE = 9600 * 16
) (
    input  logic clk,
    input  logic reset,
    output logic tick
);

    localparam COUNT_SIZE = 100_000_000 / TICK_RATE;

    logic [$clog2(COUNT_SIZE)-1:0] count;

    always_ff @(posedge clk, posedge reset) begin
        if (reset) begin
            count <= 0;
            tick  <= 0;
        end else begin
            if (count == COUNT_SIZE - 1) begin
                tick  <= 1;
                count <= 0;
            end else begin
                tick  <= 0;
                count <= count + 1;
            end
        end
    end

endmodule

module uart_tx (
    input  logic       clk,
    input  logic       reset,
    input  logic       start_trigger,
    input  logic       baud_tick,
    input  logic [7:0] data_in,
    output logic       tx,
    output logic       tx_busy
);
    typedef enum logic [2:0] {
        IDLE,
        WAIT,
        START,
        DATA,
        STOP
    } state_t;

    state_t c_state, n_state;

    logic [3:0] c_baud_tick_cnt, n_baud_tick_cnt;

    logic [7:0] c_data_reg, n_data_reg;
    logic [2:0] c_data_idx, n_data_idx;
    logic n_tx;
    logic n_tx_busy;

    always_ff @(posedge clk, posedge reset) begin
        if (reset) begin
            c_state         <= IDLE;
            tx              <= 1;
            c_data_reg      <= 0;
            c_data_idx      <= 0;
            tx_busy         <= 0;
            c_baud_tick_cnt <= 0;
        end else begin
            c_state         <= n_state;
            tx              <= n_tx;
            c_data_reg      <= n_data_reg;
            c_data_idx      <= n_data_idx;
            tx_busy         <= n_tx_busy;
            c_baud_tick_cnt <= n_baud_tick_cnt;
        end
    end

    always_comb begin
        n_state = c_state;
        n_tx = tx;
        n_baud_tick_cnt = c_baud_tick_cnt;
        n_data_reg = c_data_reg;
        n_data_idx = c_data_idx;
        n_tx_busy = tx_busy;
        case (c_state)
            IDLE: begin
                n_tx = 1;
                n_tx_busy = 0;
                if (start_trigger) begin
                    n_state    = WAIT;
                    n_data_reg = data_in;
                    n_tx_busy = 1;
                end
            end
            WAIT: begin
                if (baud_tick) begin
                    n_state = START;
                    n_baud_tick_cnt = 0;
                end
            end

            START: begin
                n_tx = 0;
                if (baud_tick) begin
                    if (c_baud_tick_cnt == 16 - 1) begin
                        n_data_idx = 0;
                        n_baud_tick_cnt = 0;
                        n_state = DATA;
                    end else begin
                        n_baud_tick_cnt = n_baud_tick_cnt + 1;
                    end
                end
            end
            DATA: begin
                n_tx = c_data_reg[c_data_idx];
                if (baud_tick) begin
                    if (c_baud_tick_cnt == 16 - 1) begin
                        n_baud_tick_cnt = 0;
                        if (c_data_idx == 7) begin
                            n_state = STOP;
                        end else begin
                            n_data_idx++;
                        end
                    end else begin
                        n_baud_tick_cnt = n_baud_tick_cnt + 1;
                    end
                end
            end
            STOP: begin
                n_tx = 1;
                if (baud_tick) begin
                    if (c_baud_tick_cnt == 16 - 1) begin
                        n_state   = IDLE;
                        n_tx_busy = 0;
                    end else begin
                        n_baud_tick_cnt = n_baud_tick_cnt + 1;
                    end
                end
            end
        endcase
    end
endmodule

module uart_rx (
    input  logic       clk,
    input  logic       reset,
    input  logic       baud_tick,
    input  logic       rx,
    output logic [7:0] data_out,
    output logic       rx_done
);

    typedef enum logic [1:0] {
        IDLE,
        START,
        DATA,
        STOP
    } state_t;

    state_t c_state, n_state;
    logic [4:0] c_baud_tick_cnt, n_baud_tick_cnt;

    logic [2:0] c_data_idx, n_data_idx;

    logic [7:0] n_data_reg, c_data_reg;

    logic n_rx_done;

    assign data_out = c_data_reg;

    always_ff @(posedge clk, posedge reset) begin
        if (reset) begin
            c_state <= IDLE;
            c_baud_tick_cnt <= 0;
            rx_done <= 0;
            c_data_idx <= 0;
            c_data_reg <= 0;
        end else begin
            c_state <= n_state;
            c_baud_tick_cnt <= n_baud_tick_cnt;
            rx_done <= n_rx_done;
            c_data_idx <= n_data_idx;
            c_data_reg <= n_data_reg;
        end
    end

    always_comb begin
        n_state = c_state;
        n_baud_tick_cnt = c_baud_tick_cnt;
        n_rx_done = rx_done;
        n_data_reg = c_data_reg;
        n_data_idx = c_data_idx;
        case (c_state)
            IDLE: begin
                n_rx_done = 0;
                if (!rx) begin
                    n_baud_tick_cnt = 0;
                    n_state = START;
                end
            end
            START: begin
                if (baud_tick) begin
                    if (c_baud_tick_cnt == 24 - 1) begin
                        n_baud_tick_cnt = 0;
                        n_data_idx = 0;
                        n_state = DATA;
                    end else begin
                        n_baud_tick_cnt = n_baud_tick_cnt + 1;
                    end
                end
            end
            DATA: begin
                if (baud_tick) begin
                    if (c_baud_tick_cnt == 0) begin
                        n_data_reg[c_data_idx] = rx;
                    end
                    if (c_baud_tick_cnt == 16 - 1) begin
                        n_baud_tick_cnt = 0;
                        if (c_data_idx == 8 - 1) begin
                            n_state = STOP;
                        end else begin
                            n_data_idx = n_data_idx + 1;
                        end
                    end else begin
                        n_baud_tick_cnt = n_baud_tick_cnt + 1;
                    end
                end

            end
            STOP: begin
                if (baud_tick) begin
                    n_rx_done = 1;
                    n_state   = IDLE;
                end
            end

        endcase
    end

endmodule
