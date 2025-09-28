# oc_sram_axi_slave 综合说明

目录结构：
  syn/
    constraints/
      oc_sram_axi_slave.sdc      # 基本时序/电气约束（100MHz 时钟、2ns IO 时延等）
    scripts/
      fc_run_oc_sram_axi_slave.tcl # Fusion Compiler / Design Compiler 示例脚本

使用步骤：
1. 在综合环境中设定 ROOT_DIR 指向 NV2OCS 仓库根目录，例如：
       setenv ROOT_DIR /home/.../NV2OCS
2. 准备工艺库（.db/.lib），在执行脚本前设置 set target_libs {...} 或导出环境变量。
3. 进入综合工具，执行：
       source /OcSram/syn/scripts/fc_run_oc_sram_axi_slave.tcl
   脚本会：
     - 读取 RTL：tl/oc_sram/oc_sram_axi_slave.sv
     - 应用 syn/constraints/oc_sram_axi_slave.sdc
     - 运行 compile_ultra
     - 输出网表、SDC、报告到 ./results/oc_sram_axi_slave/
4. 根据 SoC 需求调整 SDC（时钟频率、IO 时延、set_case_analysis 等），或在脚本中添加更多库/时序分析选项。

若使用其他工具（如 Innovus/Genus），可重用同一份 SDC，并将上述脚本作为参考修改。
