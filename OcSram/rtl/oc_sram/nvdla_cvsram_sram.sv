// 薄封装：将 NV_nvdla 的 cvsram 主口 直接连接到 oc_sram_axi_slave
// 端口名称与 NV_nvdla 完全一致，便于即插即用接线。

`timescale 1ns/1ps

module nvdla_cvsram_sram #(
    parameter integer ADDR_WIDTH = 32,
    parameter integer DATA_WIDTH = 64,
    parameter integer ID_WIDTH   = 8,
    parameter integer DEPTH      = 16384,
    parameter        INIT_HEX    = ""
) (
    input  wire                          dla_core_clk,   // NVDLA核心时钟
    input  wire                          dla_reset_rstn, // 低有效复位

    // 写地址通道
    input  wire                          nvdla_core2cvsram_aw_awvalid,
    output wire                          nvdla_core2cvsram_aw_awready,
    input  wire [ID_WIDTH-1:0]           nvdla_core2cvsram_aw_awid,
    input  wire [7:0]                    nvdla_core2cvsram_aw_awlen,
    input  wire [ADDR_WIDTH-1:0]         nvdla_core2cvsram_aw_awaddr,

    // 写数据通道
    input  wire                          nvdla_core2cvsram_w_wvalid,
    output wire                          nvdla_core2cvsram_w_wready,
    input  wire [DATA_WIDTH-1:0]         nvdla_core2cvsram_w_wdata,
    input  wire [DATA_WIDTH/8-1:0]       nvdla_core2cvsram_w_wstrb,
    input  wire                          nvdla_core2cvsram_w_wlast,

    // 写响应通道
    output wire                          nvdla_core2cvsram_b_bvalid,
    input  wire                          nvdla_core2cvsram_b_bready,
    output wire [ID_WIDTH-1:0]           nvdla_core2cvsram_b_bid,

    // 读地址通道
    input  wire                          nvdla_core2cvsram_ar_arvalid,
    output wire                          nvdla_core2cvsram_ar_arready,
    input  wire [ID_WIDTH-1:0]           nvdla_core2cvsram_ar_arid,
    input  wire [7:0]                    nvdla_core2cvsram_ar_arlen,
    input  wire [ADDR_WIDTH-1:0]         nvdla_core2cvsram_ar_araddr,

    // 读数据通道
    output wire                          nvdla_core2cvsram_r_rvalid,
    input  wire                          nvdla_core2cvsram_r_rready,
    output wire [ID_WIDTH-1:0]           nvdla_core2cvsram_r_rid,
    output wire                          nvdla_core2cvsram_r_rlast,
    output wire [DATA_WIDTH-1:0]         nvdla_core2cvsram_r_rdata
);

    oc_sram_axi_slave #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH),
        .ID_WIDTH  (ID_WIDTH),
        .DEPTH     (DEPTH),
        .INIT_HEX  (INIT_HEX)
    ) u_sram (
        .clk      (dla_core_clk),
        .rst_n    (dla_reset_rstn),

        .s_awvalid(nvdla_core2cvsram_aw_awvalid),
        .s_awready(nvdla_core2cvsram_aw_awready),
        .s_awid   (nvdla_core2cvsram_aw_awid),
        .s_awlen  (nvdla_core2cvsram_aw_awlen),
        .s_awaddr (nvdla_core2cvsram_aw_awaddr),

        .s_wvalid (nvdla_core2cvsram_w_wvalid),
        .s_wready (nvdla_core2cvsram_w_wready),
        .s_wdata  (nvdla_core2cvsram_w_wdata),
        .s_wstrb  (nvdla_core2cvsram_w_wstrb),
        .s_wlast  (nvdla_core2cvsram_w_wlast),

        .s_bvalid (nvdla_core2cvsram_b_bvalid),
        .s_bready (nvdla_core2cvsram_b_bready),
        .s_bid    (nvdla_core2cvsram_b_bid),

        .s_arvalid(nvdla_core2cvsram_ar_arvalid),
        .s_arready(nvdla_core2cvsram_ar_arready),
        .s_arid   (nvdla_core2cvsram_ar_arid),
        .s_arlen  (nvdla_core2cvsram_ar_arlen),
        .s_araddr (nvdla_core2cvsram_ar_araddr),

        .s_rvalid (nvdla_core2cvsram_r_rvalid),
        .s_rready (nvdla_core2cvsram_r_rready),
        .s_rid    (nvdla_core2cvsram_r_rid),
        .s_rlast  (nvdla_core2cvsram_r_rlast),
        .s_rdata  (nvdla_core2cvsram_r_rdata)
    );

endmodule
