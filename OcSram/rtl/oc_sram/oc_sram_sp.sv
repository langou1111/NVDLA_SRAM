// 简单的单端口片上SRAM（ready/valid握手）
// 说明：
// - 同步读，固定1拍延迟；
// - 按字节写使能；
// - 仅支持单一在飞事务（不支持突发），用于早期联调/跑通；
// - 接口风格便于映射到 NVDLA 的 SRAMIF 或其他简易总线。

`timescale 1ns/1ps

module oc_sram_sp #(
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

    // 请求通道（主设备→SRAM）
    input  wire                       req_valid,      // 请求有效
    output wire                       req_ready,      // SRAM可接收
    input  wire                       req_write,      // 1=写，0=读
    input  wire [ADDR_WIDTH-1:0]      req_addr,       // 字节地址（内部按字寻址）
    input  wire [STRB_WIDTH-1:0]      req_wstrb,      // 按字节写使能
    input  wire [DATA_WIDTH-1:0]      req_wdata,      // 写数据

    // 响应通道（SRAM→主设备）
    output reg                        rsp_valid,      // 响应有效（读数据或写ACK）
    output reg  [DATA_WIDTH-1:0]      rsp_rdata,      // 读数据
    output wire                       rsp_err         // 错误信号：最简实现恒为0
);

    // 存储阵列：DEPTH个DATA_WIDTH宽度的字
    reg [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    // 内部流水/状态
    reg                  busy_q;       // 是否存在在飞事务
    reg                  wr_q;         // 记录是读还是写
    reg [ADDR_WIDTH-1:0] addr_q;       // 锁存的字节地址
    reg [DATA_WIDTH-1:0] wdata_q;
    reg [STRB_WIDTH-1:0] wstrb_q;

    // 从字节地址得到字索引
    wire [$clog2(DEPTH)-1:0] word_idx_req = req_addr[ADDR_LSB +: $clog2(DEPTH)];
    wire [$clog2(DEPTH)-1:0] word_idx_q   = addr_q  [ADDR_LSB +: $clog2(DEPTH)];

    // 非忙时接受新请求
    assign req_ready = ~busy_q;

    // 最简版本不做越界/错误检查
    assign rsp_err = 1'b0;

    integer i;

    // 可选：从HEX文件初始化存储
    generate if (INIT_HEX != "") begin : g_init
        initial $readmemh(INIT_HEX, mem);
    end endgenerate

    // 接受请求并在同拍执行写操作；读在下一拍返回
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            busy_q   <= 1'b0;
            wr_q     <= 1'b0;
            addr_q   <= {ADDR_WIDTH{1'b0}};
            wdata_q  <= {DATA_WIDTH{1'b0}};
            wstrb_q  <= {STRB_WIDTH{1'b0}};
        end else begin
            if (req_valid && req_ready) begin
                busy_q  <= 1'b1;
                wr_q    <= req_write;
                addr_q  <= req_addr;
                wdata_q <= req_wdata;
                wstrb_q <= req_wstrb;
                // 写：在接受当拍按字节更新
                if (req_write) begin
                    for (i = 0; i < STRB_WIDTH; i = i + 1) begin
                        if (req_wstrb[i]) begin
                            mem[word_idx_req][8*i +: 8] <= req_wdata[8*i +: 8];
                        end
                    end
                end
            end else if (rsp_valid) begin
                // 响应发出后，事务结束
                busy_q <= 1'b0;
            end
        end
    end

    // 读数据与响应valid的生成（固定1拍延迟）
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rsp_valid <= 1'b0;
            rsp_rdata <= {DATA_WIDTH{1'b0}};
        end else begin
            // 默认拉低valid，除非有在飞事务
            rsp_valid <= 1'b0;

            if (busy_q) begin
                // 对上一拍接受的请求给出数据/ACK
                if (!wr_q) begin
                    rsp_rdata <= mem[word_idx_q];
                end
                rsp_valid <= 1'b1; // 读/写均拉高作为返回/ACK
            end
        end
    end

endmodule
