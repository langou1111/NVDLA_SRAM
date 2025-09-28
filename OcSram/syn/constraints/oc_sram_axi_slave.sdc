# oc_sram_axi_slave.sdc
# 适用于初步综合 (Fusion Compiler / Design Compiler 均可)
# - 默认假设单时钟 100MHz (10ns)
# - 复位 rst_n 为异步低有效，作为 false_path 处理
# - 输入/输出假定 2ns 时序裕量，可根据 SoC 需求再调整

# 定义主时钟
create_clock -name clk -period 10.000 [get_ports clk]

# 复位信号不参与时序分析
set_false_path -from [get_ports rst_n]
set_clock_groups -asynchronous -group {clk} -group {rst_n}

# 默认输入/输出延迟 (相对 clock)
set_input_delay  2.0 -clock clk [remove_from_collection [all_inputs] [get_ports {clk rst_n}]]
set_output_delay 2.0 -clock clk [all_outputs]

# 常用设计约束，可根据单元库实际数据再调整
set_max_transition 0.30 [current_design]
set_max_fanout     16  [current_design]
set_max_capacitance 0.20 [current_design]

# 若某些握手信号需要固定值，可使用 set_case_analysis
# 例如：set_case_analysis 0 [get_ports s_bready]

# END
