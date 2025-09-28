// 顶层冒烟TB：NV_nvdla + 片上SRAM + DBBIF桩
// 仅做复位与时钟推进，不进行功能编程；用于确认连线与编译完整性
`timescale 1ns/1ps

module tb_nvdla_soc_smoke;
    // clocks and resets
    logic dla_core_clk = 0;
    logic dla_csb_clk  = 0;
    logic dla_reset_rstn = 0;   // active-low
    logic direct_reset_  = 0;   // active-low in NVDLA, but passed as direct_reset_

    // clocks
    always #5  dla_core_clk = ~dla_core_clk; // 100 MHz
    always #5  dla_csb_clk  = ~dla_csb_clk;  // 100 MHz

`ifdef FSDB
    initial begin
        $fsdbDumpfile("waves_top.fsdb");
        $fsdbDumpvars(0, tb_nvdla_soc_smoke);
    end
`elsif DUMP_VCD
    initial begin
        $dumpfile("waves_top.vcd");
        $dumpvars(0, tb_nvdla_soc_smoke);
    end
`endif

    // DUT
    wire dla_intr;
    nvdla_sram_soc_top dut (
        .dla_core_clk(dla_core_clk),
        .dla_csb_clk (dla_csb_clk),
        .dla_reset_rstn(dla_reset_rstn),
        .direct_reset_ (direct_reset_),
        .global_clk_ovr_on(1'b0),
        .tmc2slcg_disable_clock_gating(1'b0),
        .test_mode(1'b0),
        // CSB idle (no real programming in smoke)
        .csb2nvdla_valid(1'b0),
        .csb2nvdla_ready(),
        .csb2nvdla_addr  (16'h0),
        .csb2nvdla_wdat  (32'h0),
        .csb2nvdla_write (1'b0),
        .csb2nvdla_nposted(1'b0),
        .nvdla2csb_valid(),
        .nvdla2csb_data(),
        .nvdla2csb_wr_complete(),
        // Power bus tie-offs
        .nvdla_pwrbus_ram_c_pd (32'h0),
        .nvdla_pwrbus_ram_ma_pd(32'h0),
        .nvdla_pwrbus_ram_mb_pd(32'h0),
        .nvdla_pwrbus_ram_p_pd (32'h0),
        .nvdla_pwrbus_ram_o_pd (32'h0),
        .nvdla_pwrbus_ram_a_pd (32'h0),
        .dla_intr(dla_intr)
    );

    // reset and simple run
    initial begin
        repeat (8) @(posedge dla_core_clk);
        dla_reset_rstn = 1'b1;
        direct_reset_  = 1'b1;
        // run some cycles; no functional checks here
        repeat (200) @(posedge dla_core_clk);
        $display("[SMOKE] nvdla_sram_soc_top elaborated and ran clocks.");
        $finish;
    end
endmodule
