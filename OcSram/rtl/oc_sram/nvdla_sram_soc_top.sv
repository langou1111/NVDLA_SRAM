// 顶层示例：NV_nvdla + 片上SRAM + DBBIF桩
// 作用：
// - 演示如何把 NVDLA 的 cvsram 主口接到本工程的 AXI4 SRAM；
// - 在尚未接入外部内存/总线时，用 DBBIF stub 占位避免阻塞；
// - CSB与电源域信号从顶层引出，便于后续挂 M0 或测试平台驱动。

`timescale 1ns/1ps

module nvdla_sram_soc_top #(
    parameter int ADDR_WIDTH = 32,   // 地址位宽（字节地址）
    parameter int DATA_WIDTH = 64,   // 数据位宽（需与NVDLA配置一致）
    parameter int ID_WIDTH   = 8,    // AXI ID位宽（需与NVDLA配置一致）
    parameter int DEPTH      = 32768,// SRAM深度（按字计）示例：256KB@64b → 32768
    parameter      INIT_HEX  = ""    // 可选初始化文件
) (
    // 时钟与复位
    input  wire                           dla_core_clk,
    input  wire                           dla_csb_clk,
    input  wire                           dla_reset_rstn,        // 低有效
    input  wire                           direct_reset_,          // 低有效直复位，透传至NVDLA

    // 时钟门控/测试（根据需要可常0）
    input  wire                           global_clk_ovr_on,
    input  wire                           tmc2slcg_disable_clock_gating,
    input  wire                           test_mode,

    // CSB（控制/寄存器总线）
    input  wire                           csb2nvdla_valid,
    output wire                           csb2nvdla_ready,
    input  wire [15:0]                    csb2nvdla_addr,   // 实际宽度以NVDLA为准
    input  wire [31:0]                    csb2nvdla_wdat,
    input  wire                           csb2nvdla_write,
    input  wire                           csb2nvdla_nposted,
    output wire                           nvdla2csb_valid,
    output wire [31:0]                    nvdla2csb_data,
    output wire                           nvdla2csb_wr_complete,

    // 电源域电源总线（透传）
    input  wire [31:0]                    nvdla_pwrbus_ram_c_pd,
    input  wire [31:0]                    nvdla_pwrbus_ram_ma_pd,
    input  wire [31:0]                    nvdla_pwrbus_ram_mb_pd,
    input  wire [31:0]                    nvdla_pwrbus_ram_p_pd,
    input  wire [31:0]                    nvdla_pwrbus_ram_o_pd,
    input  wire [31:0]                    nvdla_pwrbus_ram_a_pd,

    // 中断输出
    output wire                           dla_intr
);

    // -------------------------------
    // NVDLA ⇄ CVS-SRAM AXI连线信号
    // -------------------------------
    wire                                 nvdla_core2cvsram_aw_awvalid;
    wire                                 nvdla_core2cvsram_aw_awready;
    wire [ID_WIDTH-1:0]                  nvdla_core2cvsram_aw_awid;
    wire [7:0]                           nvdla_core2cvsram_aw_awlen;
    wire [ADDR_WIDTH-1:0]                nvdla_core2cvsram_aw_awaddr;

    wire                                 nvdla_core2cvsram_w_wvalid;
    wire                                 nvdla_core2cvsram_w_wready;
    wire [DATA_WIDTH-1:0]                nvdla_core2cvsram_w_wdata;
    wire [DATA_WIDTH/8-1:0]              nvdla_core2cvsram_w_wstrb;
    wire                                 nvdla_core2cvsram_w_wlast;

    wire                                 nvdla_core2cvsram_b_bvalid;
    wire                                 nvdla_core2cvsram_b_bready;
    wire [ID_WIDTH-1:0]                  nvdla_core2cvsram_b_bid;

    wire                                 nvdla_core2cvsram_ar_arvalid;
    wire                                 nvdla_core2cvsram_ar_arready;
    wire [ID_WIDTH-1:0]                  nvdla_core2cvsram_ar_arid;
    wire [7:0]                           nvdla_core2cvsram_ar_arlen;
    wire [ADDR_WIDTH-1:0]                nvdla_core2cvsram_ar_araddr;

    wire                                 nvdla_core2cvsram_r_rvalid;
    wire                                 nvdla_core2cvsram_r_rready;
    wire [ID_WIDTH-1:0]                  nvdla_core2cvsram_r_rid;
    wire                                 nvdla_core2cvsram_r_rlast;
    wire [DATA_WIDTH-1:0]                nvdla_core2cvsram_r_rdata;

    // -------------------------------
    // NVDLA ⇄ DBBIF AXI（连接到stub）
    // -------------------------------
    wire                                 nvdla_core2dbb_aw_awvalid;
    wire                                 nvdla_core2dbb_aw_awready;
    wire [ID_WIDTH-1:0]                  nvdla_core2dbb_aw_awid;
    wire [7:0]                           nvdla_core2dbb_aw_awlen;
    wire [ADDR_WIDTH-1:0]                nvdla_core2dbb_aw_awaddr;

    wire                                 nvdla_core2dbb_w_wvalid;
    wire                                 nvdla_core2dbb_w_wready;
    wire [DATA_WIDTH-1:0]                nvdla_core2dbb_w_wdata;
    wire [DATA_WIDTH/8-1:0]              nvdla_core2dbb_w_wstrb;
    wire                                 nvdla_core2dbb_w_wlast;

    wire                                 nvdla_core2dbb_b_bvalid;
    wire                                 nvdla_core2dbb_b_bready;
    wire [ID_WIDTH-1:0]                  nvdla_core2dbb_b_bid;

    wire                                 nvdla_core2dbb_ar_arvalid;
    wire                                 nvdla_core2dbb_ar_arready;
    wire [ID_WIDTH-1:0]                  nvdla_core2dbb_ar_arid;
    wire [7:0]                           nvdla_core2dbb_ar_arlen;
    wire [ADDR_WIDTH-1:0]                nvdla_core2dbb_ar_araddr;

    wire                                 nvdla_core2dbb_r_rvalid;
    wire                                 nvdla_core2dbb_r_rready;
    wire [ID_WIDTH-1:0]                  nvdla_core2dbb_r_rid;
    wire                                 nvdla_core2dbb_r_rlast;
    wire [DATA_WIDTH-1:0]                nvdla_core2dbb_r_rdata;

    // -------------------------------
    // NVDLA 实例
    // -------------------------------
    NV_nvdla u_nvdla (
        .dla_core_clk                  (dla_core_clk),
        .dla_csb_clk                   (dla_csb_clk),
        .global_clk_ovr_on             (global_clk_ovr_on),
        .tmc2slcg_disable_clock_gating (tmc2slcg_disable_clock_gating),
        .dla_reset_rstn                (dla_reset_rstn),
        .direct_reset_                 (direct_reset_),
        .test_mode                     (test_mode),

        // CSB
        .csb2nvdla_valid               (csb2nvdla_valid),
        .csb2nvdla_ready               (csb2nvdla_ready),
        .csb2nvdla_addr                (csb2nvdla_addr),
        .csb2nvdla_wdat                (csb2nvdla_wdat),
        .csb2nvdla_write               (csb2nvdla_write),
        .csb2nvdla_nposted             (csb2nvdla_nposted),
        .nvdla2csb_valid               (nvdla2csb_valid),
        .nvdla2csb_data                (nvdla2csb_data),
        .nvdla2csb_wr_complete         (nvdla2csb_wr_complete),

        // DBBIF (连到stub)
        .nvdla_core2dbb_aw_awvalid     (nvdla_core2dbb_aw_awvalid),
        .nvdla_core2dbb_aw_awready     (nvdla_core2dbb_aw_awready),
        .nvdla_core2dbb_aw_awid        (nvdla_core2dbb_aw_awid),
        .nvdla_core2dbb_aw_awlen       (nvdla_core2dbb_aw_awlen),
        .nvdla_core2dbb_aw_awaddr      (nvdla_core2dbb_aw_awaddr),
        .nvdla_core2dbb_w_wvalid       (nvdla_core2dbb_w_wvalid),
        .nvdla_core2dbb_w_wready       (nvdla_core2dbb_w_wready),
        .nvdla_core2dbb_w_wdata        (nvdla_core2dbb_w_wdata),
        .nvdla_core2dbb_w_wstrb        (nvdla_core2dbb_w_wstrb),
        .nvdla_core2dbb_w_wlast        (nvdla_core2dbb_w_wlast),
        .nvdla_core2dbb_b_bvalid       (nvdla_core2dbb_b_bvalid),
        .nvdla_core2dbb_b_bready       (nvdla_core2dbb_b_bready),
        .nvdla_core2dbb_b_bid          (nvdla_core2dbb_b_bid),
        .nvdla_core2dbb_ar_arvalid     (nvdla_core2dbb_ar_arvalid),
        .nvdla_core2dbb_ar_arready     (nvdla_core2dbb_ar_arready),
        .nvdla_core2dbb_ar_arid        (nvdla_core2dbb_ar_arid),
        .nvdla_core2dbb_ar_arlen       (nvdla_core2dbb_ar_arlen),
        .nvdla_core2dbb_ar_araddr      (nvdla_core2dbb_ar_araddr),
        .nvdla_core2dbb_r_rvalid       (nvdla_core2dbb_r_rvalid),
        .nvdla_core2dbb_r_rready       (nvdla_core2dbb_r_rready),
        .nvdla_core2dbb_r_rid          (nvdla_core2dbb_r_rid),
        .nvdla_core2dbb_r_rlast        (nvdla_core2dbb_r_rlast),
        .nvdla_core2dbb_r_rdata        (nvdla_core2dbb_r_rdata),

        // CVS-SRAM (连到本工程SRAM)
        .nvdla_core2cvsram_aw_awvalid  (nvdla_core2cvsram_aw_awvalid),
        .nvdla_core2cvsram_aw_awready  (nvdla_core2cvsram_aw_awready),
        .nvdla_core2cvsram_aw_awid     (nvdla_core2cvsram_aw_awid),
        .nvdla_core2cvsram_aw_awlen    (nvdla_core2cvsram_aw_awlen),
        .nvdla_core2cvsram_aw_awaddr   (nvdla_core2cvsram_aw_awaddr),
        .nvdla_core2cvsram_w_wvalid    (nvdla_core2cvsram_w_wvalid),
        .nvdla_core2cvsram_w_wready    (nvdla_core2cvsram_w_wready),
        .nvdla_core2cvsram_w_wdata     (nvdla_core2cvsram_w_wdata),
        .nvdla_core2cvsram_w_wstrb     (nvdla_core2cvsram_w_wstrb),
        .nvdla_core2cvsram_w_wlast     (nvdla_core2cvsram_w_wlast),
        .nvdla_core2cvsram_b_bvalid    (nvdla_core2cvsram_b_bvalid),
        .nvdla_core2cvsram_b_bready    (nvdla_core2cvsram_b_bready),
        .nvdla_core2cvsram_b_bid       (nvdla_core2cvsram_b_bid),
        .nvdla_core2cvsram_ar_arvalid  (nvdla_core2cvsram_ar_arvalid),
        .nvdla_core2cvsram_ar_arready  (nvdla_core2cvsram_ar_arready),
        .nvdla_core2cvsram_ar_arid     (nvdla_core2cvsram_ar_arid),
        .nvdla_core2cvsram_ar_arlen    (nvdla_core2cvsram_ar_arlen),
        .nvdla_core2cvsram_ar_araddr   (nvdla_core2cvsram_ar_araddr),
        .nvdla_core2cvsram_r_rvalid    (nvdla_core2cvsram_r_rvalid),
        .nvdla_core2cvsram_r_rready    (nvdla_core2cvsram_r_rready),
        .nvdla_core2cvsram_r_rid       (nvdla_core2cvsram_r_rid),
        .nvdla_core2cvsram_r_rlast     (nvdla_core2cvsram_r_rlast),
        .nvdla_core2cvsram_r_rdata     (nvdla_core2cvsram_r_rdata),

        // 中断与电源域
        .dla_intr                      (dla_intr),
        .nvdla_pwrbus_ram_c_pd         (nvdla_pwrbus_ram_c_pd),
        .nvdla_pwrbus_ram_ma_pd        (nvdla_pwrbus_ram_ma_pd),
        .nvdla_pwrbus_ram_mb_pd        (nvdla_pwrbus_ram_mb_pd),
        .nvdla_pwrbus_ram_p_pd         (nvdla_pwrbus_ram_p_pd),
        .nvdla_pwrbus_ram_o_pd         (nvdla_pwrbus_ram_o_pd),
        .nvdla_pwrbus_ram_a_pd         (nvdla_pwrbus_ram_a_pd)
    );

    // -------------------------------
    // 片上SRAM（接cvsram）
    // -------------------------------
    nvdla_cvsram_sram #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH),
        .ID_WIDTH  (ID_WIDTH),
        .DEPTH     (DEPTH),
        .INIT_HEX  (INIT_HEX)
    ) u_cvsram (
        .dla_core_clk                        (dla_core_clk),
        .dla_reset_rstn                      (dla_reset_rstn),
        .nvdla_core2cvsram_aw_awvalid        (nvdla_core2cvsram_aw_awvalid),
        .nvdla_core2cvsram_aw_awready        (nvdla_core2cvsram_aw_awready),
        .nvdla_core2cvsram_aw_awid           (nvdla_core2cvsram_aw_awid),
        .nvdla_core2cvsram_aw_awlen          (nvdla_core2cvsram_aw_awlen),
        .nvdla_core2cvsram_aw_awaddr         (nvdla_core2cvsram_aw_awaddr),
        .nvdla_core2cvsram_w_wvalid          (nvdla_core2cvsram_w_wvalid),
        .nvdla_core2cvsram_w_wready          (nvdla_core2cvsram_w_wready),
        .nvdla_core2cvsram_w_wdata           (nvdla_core2cvsram_w_wdata),
        .nvdla_core2cvsram_w_wstrb           (nvdla_core2cvsram_w_wstrb),
        .nvdla_core2cvsram_w_wlast           (nvdla_core2cvsram_w_wlast),
        .nvdla_core2cvsram_b_bvalid          (nvdla_core2cvsram_b_bvalid),
        .nvdla_core2cvsram_b_bready          (nvdla_core2cvsram_b_bready),
        .nvdla_core2cvsram_b_bid             (nvdla_core2cvsram_b_bid),
        .nvdla_core2cvsram_ar_arvalid        (nvdla_core2cvsram_ar_arvalid),
        .nvdla_core2cvsram_ar_arready        (nvdla_core2cvsram_ar_arready),
        .nvdla_core2cvsram_ar_arid           (nvdla_core2cvsram_ar_arid),
        .nvdla_core2cvsram_ar_arlen          (nvdla_core2cvsram_ar_arlen),
        .nvdla_core2cvsram_ar_araddr         (nvdla_core2cvsram_ar_araddr),
        .nvdla_core2cvsram_r_rvalid          (nvdla_core2cvsram_r_rvalid),
        .nvdla_core2cvsram_r_rready          (nvdla_core2cvsram_r_rready),
        .nvdla_core2cvsram_r_rid             (nvdla_core2cvsram_r_rid),
        .nvdla_core2cvsram_r_rlast           (nvdla_core2cvsram_r_rlast),
        .nvdla_core2cvsram_r_rdata           (nvdla_core2cvsram_r_rdata)
    );

    // -------------------------------
    // DBBIF 桩（返回0、写应答）
    // -------------------------------
    nvdla_dbbif_stub #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH),
        .ID_WIDTH  (ID_WIDTH)
    ) u_dbb_stub (
        .dla_core_clk                        (dla_core_clk),
        .dla_reset_rstn                      (dla_reset_rstn),
        .nvdla_core2dbb_aw_awvalid           (nvdla_core2dbb_aw_awvalid),
        .nvdla_core2dbb_aw_awready           (nvdla_core2dbb_aw_awready),
        .nvdla_core2dbb_aw_awid              (nvdla_core2dbb_aw_awid),
        .nvdla_core2dbb_aw_awlen             (nvdla_core2dbb_aw_awlen),
        .nvdla_core2dbb_aw_awaddr            (nvdla_core2dbb_aw_awaddr),
        .nvdla_core2dbb_w_wvalid             (nvdla_core2dbb_w_wvalid),
        .nvdla_core2dbb_w_wready             (nvdla_core2dbb_w_wready),
        .nvdla_core2dbb_w_wdata              (nvdla_core2dbb_w_wdata),
        .nvdla_core2dbb_w_wstrb              (nvdla_core2dbb_w_wstrb),
        .nvdla_core2dbb_w_wlast              (nvdla_core2dbb_w_wlast),
        .nvdla_core2dbb_b_bvalid             (nvdla_core2dbb_b_bvalid),
        .nvdla_core2dbb_b_bready             (nvdla_core2dbb_b_bready),
        .nvdla_core2dbb_b_bid                (nvdla_core2dbb_b_bid),
        .nvdla_core2dbb_ar_arvalid           (nvdla_core2dbb_ar_arvalid),
        .nvdla_core2dbb_ar_arready           (nvdla_core2dbb_ar_arready),
        .nvdla_core2dbb_ar_arid              (nvdla_core2dbb_ar_arid),
        .nvdla_core2dbb_ar_arlen             (nvdla_core2dbb_ar_arlen),
        .nvdla_core2dbb_ar_araddr            (nvdla_core2dbb_ar_araddr),
        .nvdla_core2dbb_r_rvalid             (nvdla_core2dbb_r_rvalid),
        .nvdla_core2dbb_r_rready             (nvdla_core2dbb_r_rready),
        .nvdla_core2dbb_r_rid                (nvdla_core2dbb_r_rid),
        .nvdla_core2dbb_r_rlast              (nvdla_core2dbb_r_rlast),
        .nvdla_core2dbb_r_rdata              (nvdla_core2dbb_r_rdata)
    );

endmodule

