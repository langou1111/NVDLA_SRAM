// 真实双端口片上SRAM（A/B端口独立）
// 每个端口：ready/valid握手、1拍同步读、按字节写使能、各自仅1个在飞事务

`timescale 1ns/1ps

module oc_sram_dp #(
    parameter integer DATA_WIDTH = 64,
    parameter integer DEPTH      = 16384,
    parameter        INIT_HEX    = "",
    // Derived parameters exposed for port sizing
    parameter integer STRB_WIDTH = DATA_WIDTH/8,
    parameter integer ADDR_LSB   = $clog2(STRB_WIDTH),
    parameter integer ADDR_WIDTH = $clog2(DEPTH*STRB_WIDTH)
) (
    input  wire                       clk,   // 时钟
    input  wire                       rst_n, // 低有效复位

    // 端口A
    input  wire                       a_req_valid,
    output wire                       a_req_ready,
    input  wire                       a_req_write,
    input  wire [ADDR_WIDTH-1:0]      a_req_addr,
    input  wire [STRB_WIDTH-1:0]      a_req_wstrb,
    input  wire [DATA_WIDTH-1:0]      a_req_wdata,
    output reg                        a_rsp_valid,
    output reg  [DATA_WIDTH-1:0]      a_rsp_rdata,
    output wire                       a_rsp_err,

    // 端口B
    input  wire                       b_req_valid,
    output wire                       b_req_ready,
    input  wire                       b_req_write,
    input  wire [ADDR_WIDTH-1:0]      b_req_addr,
    input  wire [STRB_WIDTH-1:0]      b_req_wstrb,
    input  wire [DATA_WIDTH-1:0]      b_req_wdata,
    output reg                        b_rsp_valid,
    output reg  [DATA_WIDTH-1:0]      b_rsp_rdata,
    output wire                       b_rsp_err
);

    reg [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    // 可选：从HEX文件初始化存储
    generate if (INIT_HEX != "") begin : g_init
        initial $readmemh(INIT_HEX, mem);
    end endgenerate

    // 端口状态
    reg                       a_busy_q, b_busy_q;
    reg                       a_wr_q,   b_wr_q;
    reg  [ADDR_WIDTH-1:0]     a_addr_q, b_addr_q;

    // 从字节地址得到字索引
    wire [$clog2(DEPTH)-1:0] a_word_idx_req = a_req_addr[ADDR_LSB +: $clog2(DEPTH)];
    wire [$clog2(DEPTH)-1:0] b_word_idx_req = b_req_addr[ADDR_LSB +: $clog2(DEPTH)];
    wire [$clog2(DEPTH)-1:0] a_word_idx_q   = a_addr_q [ADDR_LSB +: $clog2(DEPTH)];
    wire [$clog2(DEPTH)-1:0] b_word_idx_q   = b_addr_q [ADDR_LSB +: $clog2(DEPTH)];

    assign a_req_ready = ~a_busy_q;
    assign b_req_ready = ~b_busy_q;
    assign a_rsp_err   = 1'b0;
    assign b_rsp_err   = 1'b0;

    integer i;

    // 接受请求并在同拍执行写；1拍后给出读/写响应
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            a_busy_q <= 1'b0; a_wr_q <= 1'b0; a_addr_q <= {ADDR_WIDTH{1'b0}};
            b_busy_q <= 1'b0; b_wr_q <= 1'b0; b_addr_q <= {ADDR_WIDTH{1'b0}};
        end else begin
            if (a_req_valid && a_req_ready) begin
                a_busy_q <= 1'b1; a_wr_q <= a_req_write; a_addr_q <= a_req_addr;
                if (a_req_write) begin
                    for (i=0; i<STRB_WIDTH; i=i+1) begin
                        if (a_req_wstrb[i])
                            mem[a_word_idx_req][8*i +: 8] <= a_req_wdata[8*i +: 8];
                    end
                end
            end else if (a_rsp_valid) begin
                a_busy_q <= 1'b0;
            end

            if (b_req_valid && b_req_ready) begin
                b_busy_q <= 1'b1; b_wr_q <= b_req_write; b_addr_q <= b_req_addr;
                if (b_req_write) begin
                    for (i=0; i<STRB_WIDTH; i=i+1) begin
                        if (b_req_wstrb[i])
                            mem[b_word_idx_req][8*i +: 8] <= b_req_wdata[8*i +: 8];
                    end
                end
            end else if (b_rsp_valid) begin
                b_busy_q <= 1'b0;
            end
        end
    end

    // 读数据与响应
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            a_rsp_valid <= 1'b0; a_rsp_rdata <= {DATA_WIDTH{1'b0}};
            b_rsp_valid <= 1'b0; b_rsp_rdata <= {DATA_WIDTH{1'b0}};
        end else begin
            a_rsp_valid <= 1'b0; b_rsp_valid <= 1'b0;
            if (a_busy_q) begin
                if (!a_wr_q) a_rsp_rdata <= mem[a_word_idx_q];
                a_rsp_valid <= 1'b1;
            end
            if (b_busy_q) begin
                if (!b_wr_q) b_rsp_rdata <= mem[b_word_idx_q];
                b_rsp_valid <= 1'b1;
            end
        end
    end

endmodule
