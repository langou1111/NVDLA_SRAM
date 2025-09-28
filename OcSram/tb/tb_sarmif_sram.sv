// 测试平台（TB）：仅把 NVDLA 的 SRAMIF（cvsram AXI）当作“接口规范”来驱动，
// 用一个极简 AXI 主设备状态机对片上 SRAM 进行写入/读回校验。
// 不实例化 NVDLA 核，仅验证桥接与 SRAM 功能是否跑通。
// Testbench: Use NVDLA SRAMIF (cvsram AXI) as an interface-only
// AXI master to access on-chip SRAM. No NVDLA core is used here.
`timescale 1ns/1ps

module tb_sarmif_sram (
    input  logic clk,
    input  logic rst_n   // active-low
);
    // 波形转储：优先 FSDB（需链接 Verdi PLI 并带 +define+FSDB），否则可用 VCD
`ifdef FSDB
    initial begin
        $fsdbDumpfile("waves.fsdb");
        $fsdbDumpvars(0, tb_sarmif_sram_top);
    end
`elsif DUMP_VCD
    initial begin
        $dumpfile("waves.vcd");
        $dumpvars(0, tb_sarmif_sram_top);
    end
`endif
    localparam int ADDR_WIDTH = 32;
    localparam int DATA_WIDTH = 64;
    localparam int ID_WIDTH   = 8;
    localparam int DEPTH      = 32768; // words

    // cvsram AXI signals (master side)
    logic                          awvalid, awready;
    logic [ID_WIDTH-1:0]           awid;
    logic [7:0]                    awlen;
    logic [ADDR_WIDTH-1:0]         awaddr;

    logic                          wvalid, wready;
    logic [DATA_WIDTH-1:0]         wdata;
    logic [DATA_WIDTH/8-1:0]       wstrb;
    logic                          wlast;

    logic                          bvalid, bready;
    logic [ID_WIDTH-1:0]           bid;

    logic                          arvalid, arready;
    logic [ID_WIDTH-1:0]           arid;
    logic [7:0]                    arlen;
    logic [ADDR_WIDTH-1:0]         araddr;

    logic                          rvalid, rready;
    logic [ID_WIDTH-1:0]           rid;
    logic                          rlast;
    logic [DATA_WIDTH-1:0]         rdata;

    // 被测对象（DUT）：SARMIF 封装 -> 片上SRAM（AXI从设备）
    nvdla_cvsram_sram #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH),
        .ID_WIDTH  (ID_WIDTH),
        .DEPTH     (DEPTH),
        .INIT_HEX  ("")
    ) dut (
        .dla_core_clk(clk),
        .dla_reset_rstn(rst_n),
        .nvdla_core2cvsram_aw_awvalid(awvalid),
        .nvdla_core2cvsram_aw_awready(awready),
        .nvdla_core2cvsram_aw_awid   (awid),
        .nvdla_core2cvsram_aw_awlen  (awlen),
        .nvdla_core2cvsram_aw_awaddr (awaddr),
        .nvdla_core2cvsram_w_wvalid  (wvalid),
        .nvdla_core2cvsram_w_wready  (wready),
        .nvdla_core2cvsram_w_wdata   (wdata),
        .nvdla_core2cvsram_w_wstrb   (wstrb),
        .nvdla_core2cvsram_w_wlast   (wlast),
        .nvdla_core2cvsram_b_bvalid  (bvalid),
        .nvdla_core2cvsram_b_bready  (bready),
        .nvdla_core2cvsram_b_bid     (bid),
        .nvdla_core2cvsram_ar_arvalid(arvalid),
        .nvdla_core2cvsram_ar_arready(arready),
        .nvdla_core2cvsram_ar_arid   (arid),
        .nvdla_core2cvsram_ar_arlen  (arlen),
        .nvdla_core2cvsram_ar_araddr (araddr),
        .nvdla_core2cvsram_r_rvalid  (rvalid),
        .nvdla_core2cvsram_r_rready  (rready),
        .nvdla_core2cvsram_r_rid     (rid),
        .nvdla_core2cvsram_r_rlast   (rlast),
        .nvdla_core2cvsram_r_rdata   (rdata)
    );

    // 简单 AXI 主设备状态机：先写后读并逐拍比对
    typedef enum logic [2:0] {
        S_IDLE, S_AW, S_W, S_B, S_AR, S_R, S_PASS
    } state_e;
    state_e state;

    localparam int BEATS = 4;
    localparam logic [ID_WIDTH-1:0] MID = 8'h1;
    localparam logic [ADDR_WIDTH-1:0] BASE = 32'h0000_0100;

    int beat_cnt;
    logic [DATA_WIDTH-1:0] exp_data;

    // 生成可预期的数据模式，便于回读校验
    function automatic [DATA_WIDTH-1:0] patt(input int idx);
        patt = 64'hA5A5_5A5A_0000_0000 ^ (64'(idx) * 64'h0000_0000_0000_000F);
    endfunction

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state   <= S_IDLE;
            // defaults
            awvalid <= 0; awid <= MID; awlen <= BEATS-1; awaddr <= BASE;
            wvalid  <= 0; wdata <= '0; wstrb <= {DATA_WIDTH/8{1'b1}}; wlast <= 0;
            bready  <= 0;
            arvalid <= 0; arid <= MID; arlen <= BEATS-1; araddr <= BASE;
            rready  <= 0;
            beat_cnt<= 0; exp_data <= '0;
        end else begin
            unique case (state)
            S_IDLE: begin
                // start write burst
                awvalid <= 1'b1; awaddr <= BASE; awlen <= BEATS-1; awid <= MID;
                beat_cnt <= 0;
                state <= S_AW;
            end

            S_AW: begin
                if (awvalid && awready) begin
                    awvalid <= 1'b0;
                    // start W channel
                    wvalid <= 1'b1; wdata <= patt(0); wlast <= (BEATS==1);
                    beat_cnt <= 1;
                    state <= S_W;
                end
            end

            S_W: begin
                if (wvalid && wready) begin
                    if (beat_cnt == BEATS) begin
                        // last accepted beat -> wait for B
                        wvalid <= 1'b0; wlast <= 1'b0;
                        bready <= 1'b1;
                        state  <= S_B;
                    end else begin
                        wdata <= patt(beat_cnt);
                        wlast <= (beat_cnt == BEATS-1);
                        beat_cnt <= beat_cnt + 1;
                    end
                end
            end

            S_B: begin
                if (bvalid && bready) begin
                    bready <= 1'b0;
                    // start read burst
                    arvalid <= 1'b1; araddr <= BASE; arlen <= BEATS-1; arid <= MID;
                    beat_cnt <= 0; exp_data <= patt(0);
                    rready <= 1'b1;
                    state <= S_AR;
                end
            end

            S_AR: begin
                if (arvalid && arready) begin
                    arvalid <= 1'b0;
                    state <= S_R;
                end
            end

            S_R: begin
                if (rvalid && rready) begin
                    if (rdata !== exp_data) begin
                        $error("Readback mismatch beat %0d: exp=%h got=%h", beat_cnt, exp_data, rdata);
                        $fatal(1);
                    end
                    beat_cnt <= beat_cnt + 1;
                    exp_data <= patt(beat_cnt+1);
                    if (rlast) begin
                        rready <= 1'b0;
                        state <= S_PASS;
                    end
                end
            end

            S_PASS: begin
                $display("[TB] SARMIF <-> On-Chip SRAM PASS");
                $finish;
            end
            endcase
        end
    end

endmodule

// 自驱动封装顶层：产生时钟与复位，实例化 tb_sarmif_sram
module tb_sarmif_sram_top;
    logic clk = 0;
    logic rst_n = 0;
    always #5 clk = ~clk; // 100MHz
    initial begin
        repeat (6) @(posedge clk);
        rst_n = 1'b1;
    end

    tb_sarmif_sram u_tb (
        .clk  (clk),
        .rst_n(rst_n)
    );
endmodule
