// filelist.f — 本工程固定文件表（供 VCS 使用）
// 说明：
// - 仅包含 OC‑SRAM 相关 RTL 与两个测试平台（SARMIF快测/顶层冒烟）。
// - NVDLA 大量源文件不在此文件中，由构建系统额外提供（见 Makefile 生成的 filelist_nvdla.f）。

// 搜索路径（可按需追加）
+incdir+../rtl/oc_sram
+incdir+../tb

// 片上SRAM与桥接/桩
../rtl/oc_sram/oc_sram_axi_slave.sv
../rtl/oc_sram/nvdla_cvsram_sram.sv
../rtl/oc_sram/nvdla_dbbif_stub.sv

// 顶层（含 NV_nvdla 端口，真正编译时需叠加 NVDLA 源文件）
../rtl/oc_sram/nvdla_sram_soc_top.sv

// 测试平台（任选其一作为 -top）
../tb/tb_sarmif_sram.sv
../tb/tb_nvdla_soc_smoke.sv

