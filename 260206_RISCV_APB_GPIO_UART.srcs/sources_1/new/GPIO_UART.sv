`timescale 1ns / 1ps
// 8'b0000_0000 : led 0 on
// 8'b0000_0001 : led 1 on
// 8'b0000_0002 : led 0 off
// 8'b0000_0003 : led 1 off
// 8'b0000_0006 : 원래 켜져 있던거 다 끄고 0부터 led left shift
// 8'b0000_0007 : 원래 켜져 있던거 다 끄고 7부터 led right shift

module GPIO_UART (
    input  logic [7:0] moder,
    output logic [7:0] idr,
    input  logic [7:0] odr,
    inout  logic [7:0] gpio
);

    genvar i;
    generate
        for (i = 0; i < 8; i++) begin
            assign gpio[i] = moder[i] ? odr[i] : 1'bz;
            assign idr[i]  = moder[i] ? 1'bz : gpio[i];
        end
    endgenerate

endmodule

module APB_SlaveIntrf_GPIO_UART (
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
    output logic [ 7:0] moder,
    input  logic [ 7:0] idr,
    output logic [ 7:0] odr
);

    logic [31:0] slv_reg0, slv_reg1, slv_reg2, slv_reg3, slv_reg4;

    assign moder = slv_reg0[7:0];
    assign odr   = slv_reg2[7:0];
    // assign slv_reg1 = {{28{1'b0}}, idr};

    always_ff @(posedge PCLK, posedge PRESET) begin
        if (PRESET) begin
            slv_reg0 <= 0;
            slv_reg1 <= 0;
            slv_reg2 <= 0;
            slv_reg3 <= 0;
        end else begin
            PREADY <= 1'b0;
            if (PSEL & PENABLE) begin
                PREADY <= 1'b1;
                if (PWRITE) begin
                    case (PADDR[3:2])
                        2'd0: slv_reg0 <= PWDATA;
                        2'd1: slv_reg1 <= PWDATA;
                        2'd2: slv_reg2 <= PWDATA;
                        2'd3: slv_reg3 <= PWDATA;
                    endcase
                end else begin
                    case (PADDR[3:2])
                        2'd0: PRDATA <= slv_reg0;  // moder
                        2'd1: PRDATA <= {{24{1'b0}}, idr};  //{28'b0, idr};
                        2'd2: PRDATA <= slv_reg2;  // odr
                        2'd3: PRDATA <= slv_reg3;  // control register
                    endcase
                end
            end
        end
    end

    // always_comb begin
    //         if (moder == 8'd0) begin
    //             case (idr)

    //             endcase
    //         end

    //     end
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
    input logic clk,
    input logic reset,
    input logic start_trigger,
    input logic baud_tick,
    input logic [7:0] data_in,
    output logic tx,
    output logic tx_busy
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
                    n_state    = START;
                    n_data_reg = data_in;
                    n_tx_busy = 1;
                end
            end
            WAIT: begin
                if (baud_tick) begin
                    n_state <= START;
                end
            end

            START: begin
                n_tx = 0;
                if (baud_tick) begin
                    if (c_baud_tick_cnt == 16 - 1) begin
                        n_data_idx = 0;
                        n_baud_tick_cnt = 0;
                        n_state <= DATA;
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

    logic c_data_idx, n_data_idx;

    logic [7:0] n_data_reg, c_data_reg;

    logic n_rx_done;

    always_ff @(posedge clk, posedge reset) begin
        if (reset) begin
            c_state <= IDLE;
            c_baud_tick_cnt <= 0;
            rx_done <= 0;
        end else begin
            c_state <= n_state;
            c_baud_tick_cnt <= n_baud_tick_cnt;
            rx_done <= n_rx_done;
        end
    end

    always_comb begin
        n_state = c_state;
        n_baud_tick_cnt = c_baud_tick_cnt;
        n_rx_done = rx_done;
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
