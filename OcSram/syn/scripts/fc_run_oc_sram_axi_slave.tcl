# fc_run_oc_sram_axi_slave.tcl
# Fusion Compiler / Design Compiler RTL-to-netlist example for oc_sram_axi_slave
# 使用前需要设置好以下环境变量：
#   LIB_FILES       -> 指向目标工艺的 .db/.lib 列表
#   TECH_LEF/TF 等  -> 若启用布局步骤
#   WORK_DIR        -> 输出目录 (可覆盖)
# 本脚本默认只做简单的 compile_ultra + SDC 约束，便于快速得到参考网表。

if {![info exists WORK_DIR]} {
    set WORK_DIR "./results/oc_sram_axi_slave"
}
file mkdir 
cd 

# --- 读入库文件（请替换为实际路径）
# 示例：set target_libs [list /path/to/slow.db]
if {![info exists target_libs]} {
    puts "[WARN] target_libs 未设置，请在执行前导出 set target_libs ..."
}
set_app_var target_library  
set_app_var link_library    "* "

# --- 读入 RTL
set RTL_ROOT   "/OcSram/rtl/oc_sram"
set DESIGN_NAME oc_sram_axi_slave

set_app_var hdlin_sv_enable true
read_verilog -sv "/oc_sram_axi_slave.sv"
# 如果还有其他模块，一并 read_verilog

# --- 设定顶层
current_design 
link_design -top 

# --- 读入约束
set SDC_FILE "/OcSram/syn/constraints/oc_sram_axi_slave.sdc"
if {[file exists ]} {
    read_sdc 
} else {
    puts "[WARN] 未找到 ，请自行提供时序约束"
}

check_design
# 可选：check_timing -include {no_clock unconstrained_endpoints}

# --- 综合
compile_ultra

# --- 输出网表/SDC/报告
write_file -format verilog -hierarchy -output .v
write_sdc  .sdc
report_timing -max_paths 10  > _timing.rpt
report_area                     > _area.rpt

puts "[INFO] Synthesis for  finished. Outputs in "
