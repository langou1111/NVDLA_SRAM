// AXI4 片上SRAM从设备：简单、可综合的RAM实现
// 功能特性：
// - 支持 INCR 突发（连续地址），读/写各允许1个在飞事务；
// - 读数据路径同步1拍；
// - 支持按字节写使能；
// - 最简检查：不处理保护/独占/响应码，适合早期联调。

`timescale 1ns/1ps

module oc_sram_axi_slave #(
    parameter integer ADDR_WIDTH = 32,
    parameter integer DATA_WIDTH = 64,
    parameter integer ID_WIDTH   = 8,
    parameter integer DEPTH      = 16384,  // words of DATA_WIDTH
    parameter        INIT_HEX    = ""
) (
    input  wire                         clk,   // 时钟
    input  wire                         rst_n, // 低有效复位

    // AXI4 写地址通道
    input  wire                         s_awvalid,
    output wire                         s_awready,
    input  wire [ID_WIDTH-1:0]          s_awid,
    input  wire [7:0]                   s_awlen,   // beats-1
    input  wire [ADDR_WIDTH-1:0]        s_awaddr,

    // AXI4 写数据通道
    input  wire                         s_wvalid,
    output wire                         s_wready,
    input  wire [DATA_WIDTH-1:0]        s_wdata,
    input  wire [DATA_WIDTH/8-1:0]      s_wstrb,
    input  wire                         s_wlast,

    // AXI4 写响应通道（仅返回valid与ID，恒视为OK）
    output reg                          s_bvalid,
    input  wire                         s_bready,
    output reg  [ID_WIDTH-1:0]          s_bid,

    // AXI4 读地址通道
    input  wire                         s_arvalid,
    output wire                         s_arready,
    input  wire [ID_WIDTH-1:0]          s_arid,
    input  wire [7:0]                   s_arlen,
    input  wire [ADDR_WIDTH-1:0]        s_araddr,

    // AXI4 读数据通道（仅输出valid/last/ID/数据）
    output reg                          s_rvalid,
    input  wire                         s_rready,
    output reg  [ID_WIDTH-1:0]          s_rid,
    output reg                          s_rlast,
    output reg  [DATA_WIDTH-1:0]        s_rdata
);

    localparam integer STRB_WIDTH = DATA_WIDTH/8;
    localparam integer ADDR_LSB   = $clog2(STRB_WIDTH);
    localparam integer DEPTH_BITS = $clog2(DEPTH);

    // 存储阵列
    reg [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    generate if (INIT_HEX != "") begin : g_init
        initial $readmemh(INIT_HEX, mem);
    end endgenerate

    // ------------------------
    // 写通道
    // ------------------------
    reg                   w_active;
    reg  [ID_WIDTH-1:0]   w_id_q;
    reg  [7:0]            w_beats_left; // beats remaining (including current)
    reg  [ADDR_WIDTH-1:0] w_addr_q;     // byte address

    wire [DEPTH_BITS-1:0] w_word_idx = w_addr_q[ADDR_LSB +: DEPTH_BITS];
    wire [DEPTH_BITS-1:0] aw_word_idx = s_awaddr[ADDR_LSB +: DEPTH_BITS];

    // 闲置时接收AW
    assign s_awready = ~w_active;
    // 只有在写突发激活时才接收W
    assign s_wready  = w_active;

    integer i;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            w_active     <= 1'b0;
            w_id_q       <= {ID_WIDTH{1'b0}};
            w_beats_left <= 8'd0;
            w_addr_q     <= {ADDR_WIDTH{1'b0}};
            s_bvalid     <= 1'b0;
            s_bid        <= {ID_WIDTH{1'b0}};
        end else begin
            // 接受AW
            if (s_awvalid && s_awready) begin
                w_active     <= 1'b1;
                w_id_q       <= s_awid;
                w_beats_left <= s_awlen + 8'd1;
                w_addr_q     <= s_awaddr;
            end

            // 接受W并执行写入
            if (s_wvalid && s_wready) begin
                for (i = 0; i < STRB_WIDTH; i = i + 1) begin
                    if (s_wstrb[i]) begin
                        mem[w_word_idx][8*i +: 8] <= s_wdata[8*i +: 8];
                    end
                end

                // 地址按字宽递增，剩余拍数减1
                if (w_beats_left != 8'd0) begin
                    w_beats_left <= w_beats_left - 8'd1;
                    w_addr_q     <= w_addr_q + STRB_WIDTH[ADDR_WIDTH-1:0];
                end

                // 最后一拍写入后产生B响应
                if (s_wlast || (w_beats_left == 8'd1)) begin
                    s_bvalid <= 1'b1;
                    s_bid    <= w_id_q;
                    w_active <= 1'b0;
                end
            end

            // B通道握手
            if (s_bvalid && s_bready) begin
                s_bvalid <= 1'b0;
            end
        end
    end

    // ------------------------
    // 读通道
    // ------------------------
    reg                   r_active;
    reg  [ID_WIDTH-1:0]   r_id_q;
    reg  [7:0]            r_beats_left;
    reg  [ADDR_WIDTH-1:0] r_addr_q;

    wire [DEPTH_BITS-1:0] r_word_idx = r_addr_q[ADDR_LSB +: DEPTH_BITS];

    assign s_arready = ~r_active; // 仅允许1个在飞读事务

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            r_active     <= 1'b0;
            r_id_q       <= {ID_WIDTH{1'b0}};
            r_beats_left <= 8'd0;
            r_addr_q     <= {ADDR_WIDTH{1'b0}};
            s_rvalid     <= 1'b0;
            s_rlast      <= 1'b0;
            s_rid        <= {ID_WIDTH{1'b0}};
            s_rdata      <= {DATA_WIDTH{1'b0}};
        end else begin
            // 接受AR
            if (s_arvalid && s_arready) begin
                r_active     <= 1'b1;
                r_id_q       <= s_arid;
                r_beats_left <= s_arlen + 8'd1;
                r_addr_q     <= s_araddr;
            end

            // 默认在已输出一拍且未被接收时保持，不然拉低
            if (s_rvalid && s_rready) begin
                s_rvalid <= 1'b0;
            end

            // 在激活且未被backpressure时，输出下一拍数据
            if (r_active && !(s_rvalid && !s_rready)) begin
                s_rid   <= r_id_q;
                s_rdata <= mem[r_word_idx];
                s_rlast <= (r_beats_left == 8'd1);
                s_rvalid<= 1'b1;

                // 被接收后推进到下一拍
                if (s_rready) begin
                    if (r_beats_left != 8'd0) begin
                        r_beats_left <= r_beats_left - 8'd1;
                        r_addr_q     <= r_addr_q + STRB_WIDTH[ADDR_WIDTH-1:0];
                    end
                    if (r_beats_left == 8'd1) begin
                        r_active <= 1'b0;
                    end
                end
            end
        end
    end

endmodule
