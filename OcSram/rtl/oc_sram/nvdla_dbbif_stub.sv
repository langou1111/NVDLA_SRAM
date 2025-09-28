// NVDLA DBBIF 的简易 AXI 从设备桩（stub）
// - 立即接受所有事务；
// - 写数据被忽略，仅返回写响应；
// - 读返回全0数据；
// - 读/写各允许1个在飞事务；用于早期bring‑up防止阻塞。

`timescale 1ns/1ps

module nvdla_dbbif_stub #(
    parameter integer ADDR_WIDTH = 32,
    parameter integer DATA_WIDTH = 64,
    parameter integer ID_WIDTH   = 8
) (
    input  wire                          dla_core_clk,   // NVDLA核心时钟
    input  wire                          dla_reset_rstn, // 低有效复位

    // 写地址通道
    input  wire                          nvdla_core2dbb_aw_awvalid,
    output wire                          nvdla_core2dbb_aw_awready,
    input  wire [ID_WIDTH-1:0]           nvdla_core2dbb_aw_awid,
    input  wire [7:0]                    nvdla_core2dbb_aw_awlen,
    input  wire [ADDR_WIDTH-1:0]         nvdla_core2dbb_aw_awaddr,

    // 写数据通道
    input  wire                          nvdla_core2dbb_w_wvalid,
    output wire                          nvdla_core2dbb_w_wready,
    input  wire [DATA_WIDTH-1:0]         nvdla_core2dbb_w_wdata,
    input  wire [DATA_WIDTH/8-1:0]       nvdla_core2dbb_w_wstrb,
    input  wire                          nvdla_core2dbb_w_wlast,

    // 写响应通道
    output reg                           nvdla_core2dbb_b_bvalid,
    input  wire                          nvdla_core2dbb_b_bready,
    output reg  [ID_WIDTH-1:0]           nvdla_core2dbb_b_bid,

    // 读地址通道
    input  wire                          nvdla_core2dbb_ar_arvalid,
    output wire                          nvdla_core2dbb_ar_arready,
    input  wire [ID_WIDTH-1:0]           nvdla_core2dbb_ar_arid,
    input  wire [7:0]                    nvdla_core2dbb_ar_arlen,
    input  wire [ADDR_WIDTH-1:0]         nvdla_core2dbb_ar_araddr,

    // 读数据通道
    output reg                           nvdla_core2dbb_r_rvalid,
    input  wire                          nvdla_core2dbb_r_rready,
    output reg  [ID_WIDTH-1:0]           nvdla_core2dbb_r_rid,
    output reg                           nvdla_core2dbb_r_rlast,
    output reg  [DATA_WIDTH-1:0]         nvdla_core2dbb_r_rdata
);

    // Simple counters for burst length tracking
    reg         w_active;
    reg [7:0]   w_beats_left;
    reg [ID_WIDTH-1:0] w_id_q;

    reg         r_active;
    reg [7:0]   r_beats_left;
    reg [ID_WIDTH-1:0] r_id_q;

    assign nvdla_core2dbb_aw_awready = ~w_active;
    assign nvdla_core2dbb_w_wready   = w_active;
    assign nvdla_core2dbb_ar_arready = ~r_active;

    always @(posedge dla_core_clk or negedge dla_reset_rstn) begin
        if (!dla_reset_rstn) begin
            w_active <= 1'b0; w_beats_left <= 8'd0; w_id_q <= '0;
            nvdla_core2dbb_b_bvalid <= 1'b0; nvdla_core2dbb_b_bid <= '0;
        end else begin
            if (nvdla_core2dbb_aw_awvalid && nvdla_core2dbb_aw_awready) begin
                w_active <= 1'b1; w_beats_left <= nvdla_core2dbb_aw_awlen + 8'd1; w_id_q <= nvdla_core2dbb_aw_awid;
            end

            if (nvdla_core2dbb_w_wvalid && nvdla_core2dbb_w_wready) begin
                if (w_beats_left != 0) w_beats_left <= w_beats_left - 8'd1;
                if (nvdla_core2dbb_w_wlast || (w_beats_left == 8'd1)) begin
                    nvdla_core2dbb_b_bvalid <= 1'b1;
                    nvdla_core2dbb_b_bid   <= w_id_q;
                    w_active <= 1'b0;
                end
            end

            if (nvdla_core2dbb_b_bvalid && nvdla_core2dbb_b_bready) begin
                nvdla_core2dbb_b_bvalid <= 1'b0;
            end
        end
    end

    always @(posedge dla_core_clk or negedge dla_reset_rstn) begin
        if (!dla_reset_rstn) begin
            r_active <= 1'b0; r_beats_left <= 8'd0; r_id_q <= '0;
            nvdla_core2dbb_r_rvalid <= 1'b0; nvdla_core2dbb_r_rlast <= 1'b0;
            nvdla_core2dbb_r_rid <= '0; nvdla_core2dbb_r_rdata <= '0;
        end else begin
            if (nvdla_core2dbb_ar_arvalid && nvdla_core2dbb_ar_arready) begin
                r_active <= 1'b1; r_beats_left <= nvdla_core2dbb_ar_arlen + 8'd1; r_id_q <= nvdla_core2dbb_ar_arid;
            end

            if (r_active && !(nvdla_core2dbb_r_rvalid && !nvdla_core2dbb_r_rready)) begin
                nvdla_core2dbb_r_rid   <= r_id_q;
                nvdla_core2dbb_r_rdata <= '0; // return zeros
                nvdla_core2dbb_r_rlast <= (r_beats_left == 8'd1);
                nvdla_core2dbb_r_rvalid<= 1'b1;
                if (nvdla_core2dbb_r_rready) begin
                    if (r_beats_left != 0) r_beats_left <= r_beats_left - 8'd1;
                    if (r_beats_left == 8'd1) r_active <= 1'b0;
                end
            end

            if (nvdla_core2dbb_r_rvalid && nvdla_core2dbb_r_rready) begin
                nvdla_core2dbb_r_rvalid <= 1'b0;
            end
        end
    end

endmodule
