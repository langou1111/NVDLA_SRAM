NVDLA + On‑Chip SRAM (SRAMIF bridge)

This folder provides simulation helpers (VCS/Verdi recommended) to elaborate
`nvdla_sram_soc_top.sv`, which wires NVDLA’s `SRAMIF` directly into the
on‑chip SRAM model, while DBBIF remains stubbed.

What’s included

- Bridge wrapper: `rtl/oc_sram/nvdla_cvsram_sram.sv`
- Simple AXI SRAM: `rtl/oc_sram/oc_sram_axi_slave.sv`
- DBBIF stub: `rtl/oc_sram/nvdla_dbbif_stub.sv`
- Top level: `rtl/oc_sram/nvdla_sram_soc_top.sv`

Quick start (Linux, VCS/Verdi)

1) Ensure VCS and optionally Verdi are installed and `VERDI_HOME` is set.
2) From this folder `OcSram/sim` run:
   - `make vcs_sarmif && make run_sarmif` for SARMIF↔SRAM quick test.
   - `make vcs_top && make run_top` for full-top smoke.

Notes

- No external memory bus is attached; DBBIF is intentionally stubbed.
- Adjust `DATA_WIDTH/ID_WIDTH/DEPTH` via parameters on the top if your NVDLA
  config differs. Defaults are suitable for the open small config.
- For functional simulation of NVDLA you still need a CSB driver and real
  stimulus. The smoke tests only reset and clock the top.

中文说明（VCS/Verdi）

- 目录用途：提供快速的仿真环境，将 NVDLA 的 `SRAMIF`（cvsram 端口）
  通过 `nvdla_cvsram_sram.sv` 直接接入片上 SRAM；`DBBIF` 使用桩模块
  `nvdla_dbbif_stub.sv` 悬空，便于早期 bring‑up。
- 推荐使用 Make：进入本目录后执行 `make help` 查看目标。
  - `make vcs_sarmif && make run_sarmif`：仅验证 SARMIF ↔ 片上SRAM 通路。
  - `make vcs_top && make run_top`：完整顶层冒烟（含 NV_nvdla、SRAM、DBBIF 桩）。
  - 若已设置 `VERDI_HOME`，自动链接 Verdi PLI 并生成 FSDB 波形。
