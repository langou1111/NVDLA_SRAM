On‑Chip SRAM (OC‑SRAM) ｜ 片上SRAM模块

概览（中文）

- 面向 NVDLA 初期联调的简易、可综合片上SRAM实现。
- 提供参数化的请求/响应接口，支持按字节写使能，读数据固定1拍返回。
- 提供单端口（`oc_sram_sp`）与真实双端口（`oc_sram_dp`）两种RTL。
- 另提供 AXI4 版本和 NVDLA 端口名兼容的薄封装，方便直接对接。

AXI4 变体（对接 NVDLA）

- `oc_sram_axi_slave.sv`：AXI4 从设备RAM（支持 INCR 突发；读/写各1个在飞）。
- `nvdla_cvsram_sram.sv`：与 `NV_nvdla` 的 `nvdla_core2cvsram_*` 端口同名的薄封装，直接连线即可。
- `nvdla_dbbif_stub.sv`：DBBIF 的桩模块；写直通应答、读返回0，避免阻塞。

顶层接口（SP/DP通用）

常用参数

- `DATA_WIDTH`：数据位宽（默认64）。
- `DEPTH`：存储深度（按“字”计数，默认16384）。
- `ADDR_WIDTH`：由实现推导，覆盖 `DEPTH` 所需的索引位数（字节地址）。
- `INIT_HEX`：可选的HEX初始化文件路径（留空则不初始化）。

握手信号（DP的A/B端口相同；SP仅暴露A口语义）：

- `req_valid`：主设备发起请求。
- `req_ready`：SRAM可接收（本实现一次仅1个在飞请求）。
- `req_write`：1为写、0为读。
- `req_addr`：字节地址。内部按字寻址（`ADDR_LSB = $clog2(DATA_WIDTH/8)`）。
- `req_wstrb`：按字节写使能（读操作忽略）。
- `req_wdata`：写数据。
- `rsp_valid`：响应有效，读数据或写ACK。
- `rsp_rdata`：读数据。
- `rsp_err`：本最简实现恒0（无保护/越界检查）。

与 NVDLA SRAMIF 的映射

NVDLA 对外通常暴露一组 SRAMIF：请求通道（地址、读写、掩码、数据）+ ready/valid，
以及数据响应通道。与本OC‑SRAM映射建议：

- 请求valid/ready → `req_valid`/`req_ready`
- 地址（字节）   → `req_addr`
- 写使能/掩码    → `req_wstrb`
- 写数据         → `req_wdata`
- 读写选择       → `req_write`
- 读数据/响应    → `rsp_rdata`/`rsp_valid`

注意事项

- 本简化版本（非AXI）不支持突发，一次仅1个在飞请求；AXI版支持 INCR burst。
- 读为同步1拍延迟。
- 小端序，写使能从低字节到高字节。
- 小规模bring‑up可先用SP；DP版便于NVDLA与CPU/DMAC并发访问。

直接接到 `NV_nvdla`

- 片上SRAM请实例化 `nvdla_cvsram_sram.sv`，连到 `nvdla_core2cvsram_*`：
  - 连接 `dla_core_clk` 与 `dla_reset_rstn`；
  - `aw/w/b/ar/r` 信号一一对应。
- DBBIF 在bring‑up阶段使用 `nvdla_dbbif_stub.sv`：
  - 与 `nvdla_core2dbb_*` 直接同名相连；写立即应答、读返回0，避免核心等待外部存储。

仿真

- 可通过参数 `INIT_HEX` 指定HEX文件并使用 `$readmemh` 初始化内容。
- 存储以packed数组建模，便于仿真与综合。

编译建议（通用 Verilog/SystemVerilog）

- 最小NVDLA+SRAM联调所需：
  - `rtl/oc_sram/oc_sram_axi_slave.sv`
  - `rtl/oc_sram/nvdla_cvsram_sram.sv`
  - 可选：`rtl/oc_sram/nvdla_dbbif_stub.sv`

示例顶层

- `rtl/oc_sram/nvdla_sram_soc_top.sv`：一个可直接实例化的顶层示例，将
  `NV_nvdla`、片上 `SRAM` 与 `DBBIF stub` 连接在一起：
  - 顶层引出 `CSB`、`pwrbus`、`dla_core_clk/csb_clk` 和 `dla_reset_rstn`；
  - 参数 `ADDR_WIDTH/DATA_WIDTH/ID_WIDTH/DEPTH` 可按你的 NVDLA 配置调整；
  - `INIT_HEX` 可用于仿真时预装权重/输入数据。

English (brief)

- Simple, synthesizable on‑chip SRAM for early NVDLA bring‑up. SP/DP variants.
- AXI4 slave (`oc_sram_axi_slave.sv`) with a wrapper matching `nvdla_core2cvsram_*`.
- DBBIF stub returns zero on reads and acks writes to prevent stalls.

VCS/Verdi Simulation (Linux)

- Quick SARMIF ↔ On‑Chip SRAM test (no NVDLA):
  - `bash OcSram/sim/vcs_build_sarmif.sh`
  - Expect: `[TB] SARMIF <-> On-Chip SRAM PASS` in console.
  - Waves: `waves.fsdb` if `VERDI_HOME` is set, or compile with `+define+DUMP_VCD` to get VCD.
- Full top smoke (NV_nvdla + SRAM + DBBIF stub):
  - `bash OcSram/sim/vcs_build_top_smoke.sh`
  - Runs reset and clocks to check wiring/compilation. Open `waves_top.fsdb` in Verdi.
