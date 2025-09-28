# Simulation Makefile (VCS + Verdi)
# 仿真统一脚本：支持接口级 SARMIF 测试、NV_nvdla 顶层冒烟，以及后续 Cortex-M0+NVDLA SoC 联调。
# 使用前确保 VCS、Verdi 环境变量已配置；Windows/WSL 环境需要 find/sed 等 GNU 工具。

# 找不到 Verdi 时可通过 VERDI=<自定义命令> 覆盖，默认 "verdi"。
VERDI      ?= verdi

# 是否通过 LSF(bsub) 提交任务。USE_BSUB=0 表示本地运行。
USE_BSUB   ?= 1
BSUB       ?= bsub -Is
BSUB_OPTS  ?= -env "all"

# VCS 调试数据库配置，可按需覆盖。
VCS_DBG    ?= -debug_access+all
VCS_KDB    ?= 1
VCS_KDB_FL := $(if $(filter 1,$(VCS_KDB)),-kdb,)

.PHONY: help vcs_sarmif run_sarmif vcs_top run_top vcs_soc run_soc wave clean

# 工程路径：ROOT_DIR 指向仓库根目录，VMOD 为官方 NVDLA RTL 路径。
ROOT_DIR := $(abspath $(CURDIR)/../..)
VMOD     := $(ROOT_DIR)/hw-nvdlav1/vmod

# 后续在 SoC 集成阶段可覆盖 SOC_RTL/SOC_TB 指向新的目录。
SOC_RTL  ?= $(ROOT_DIR)/OcSram/rtl
SOC_TB   ?= $(ROOT_DIR)/OcSram/tb

# 固定文件表：包含 OC-SRAM 相关 RTL 与默认 testbench。
LOCAL_FL ?= filelist.f

# 自定义顶层时可额外指定文件列表（例如 Cortex-M0 子系统的 filelist）。
SOC_FILELIST ?=

# 默认仿真顶层与生成的可执行文件名。
TOP        ?= tb_nvdla_soc_smoke
SIMV_NAME  ?= simv_top

# NVDLA 源码预处理目录（用于把 #ifdef 转换成 `ifdef）。
PP_DIR  := nvdla_vpp
PP_ABS  := $(abspath $(PP_DIR))

# 设置 VERDI_HOME 后自动启用 FSDB。未设置时仍可使用 +define+DUMP_VCD。
ifdef VERDI_HOME
PLI_ARGS := -P $(VERDI_HOME)/share/PLI/VCS/LINUX64/novas.tab \
            $(VERDI_HOME)/share/PLI/VCS/LINUX64/pli.a +define+FSDB
endif

help:
	@echo "可用目标："
	@echo "  make vcs_sarmif [USE_BSUB=0]  # 编译 SARMIF↔SRAM 接口级仿真 (simv_sarmif)"
	@echo "  make run_sarmif               # 运行接口级仿真"
	@echo "  make vcs_top [USE_BSUB=0]     # 编译默认顶层 (NV_nvdla+SRAM+DBBIF stub)"
	@echo "  make run_top                  # 运行默认顶层冒烟"
	@echo "  make vcs_soc TOP=<tb> SOC_FILELIST=<flist> SIMV_NAME=<exe>  # SoC 联调自定义入口"
	@echo "  make run_soc                  # 运行自定义顶层"
	@echo "  make wave                     # 打开最新波形 (FSDB/VCD)"
	@echo "  make clean                    # 清理缓存与输出"
	@echo "常用变量：USE_BSUB=0 表示本地执行；TOP/SOC_FILELIST 可扩展到 Cortex-M0 SoC 工程。"

# ---------------------------------------------
# 1. SARMIF ↔ On-Chip SRAM 接口级验证
# ---------------------------------------------
SIMV_SARMIF := simv_sarmif

vcs_sarmif: $(SIMV_SARMIF)

$(SIMV_SARMIF): $(LOCAL_FL)
	@echo "[VCS] Build $@ (SARMIF<->SRAM)"
	@if [ "$(USE_BSUB)" = "1" ]; then \
		$(BSUB) $(BSUB_OPTS) bash -lc 'vcs -full64 -sverilog -timescale=1ns/1ps $(VCS_DBG) $(VCS_KDB_FL) \
			-l vcs_sarmif.log -top tb_sarmif_sram_top -o $@ $(PLI_ARGS) -f $(LOCAL_FL)'; \
	else \
		vcs -full64 -sverilog -timescale=1ns/1ps $(VCS_DBG) $(VCS_KDB_FL) \
			-l vcs_sarmif.log -top tb_sarmif_sram_top -o $@ $(PLI_ARGS) -f $(LOCAL_FL); \
	fi

run_sarmif: $(SIMV_SARMIF)
	@if [ "$(USE_BSUB)" = "1" ]; then \
		$(BSUB) $(BSUB_OPTS) bash -lc './$(SIMV_SARMIF) | tee run_sarmif.log'; \
	else \
		./$(SIMV_SARMIF) | tee run_sarmif.log; \
	fi
	@echo "波形：waves.fsdb (启用 FSDB 时) 或 waves.vcd。"

# -------------------------------------------------
# 2. 默认顶层：NV_nvdla + On-Chip SRAM + DBBIF Stub
# -------------------------------------------------
FILELIST_NVDLA    := filelist_nvdla.f
FILELIST_NVDLA_PP := filelist_nvdla_pp.f

$(FILELIST_NVDLA):
	@echo "[gen] $@"
	@find $(VMOD) -type f \( -name '*.v' -o -name '*.sv' -o -name '*.vlib' \) | sort > $@

# 预处理 NVDLA 源码：将 #ifdef 转换为 `ifdef，并生成绝对路径列表。
$(FILELIST_NVDLA_PP): $(FILELIST_NVDLA)
	@echo "[pp] Preprocess NVDLA sources -> $(PP_DIR) & $@"
	@rm -rf $(PP_DIR); mkdir -p $(PP_DIR)
	@> $@
	@pp_abs=$(PP_ABS); \
	while IFS= read -r f; do \
		rel=$${f#$(ROOT_DIR)/}; \
		out=$$pp_abs/$$rel; \
		mkdir -p "$$(dirname "$$out")"; \
		sed -E 's/^#(ifdef|ifndef|else|endif)/`\1/g' "$$f" > "$$out"; \
		echo "$$out" >> $@; \
	done < $<

vcs_top: $(FILELIST_NVDLA_PP) $(LOCAL_FL)
	@echo "[VCS] Build simv_top (NV_nvdla + SRAM)"
	@if [ "$(USE_BSUB)" = "1" ]; then \
		$(BSUB) $(BSUB_OPTS) bash -lc 'vcs -full64 -sverilog -timescale=1ns/1ps $(VCS_DBG) $(VCS_KDB_FL) \
			+define+SYNTHESIS +define+NO_PLI +define+NO_PLI_OR_EMU +define+DESIGNWARE_NOEXIST \
			+incdir+$(VMOD)/include +incdir+$(VMOD)/vlibs +incdir+$(VMOD)/rams/synth \
			-I$(VMOD)/include -I$(VMOD)/vlibs -I$(VMOD)/rams/synth \
			-l vcs_top.log -f $(LOCAL_FL) -f $(FILELIST_NVDLA_PP) -top tb_nvdla_soc_smoke \
			-o simv_top $(PLI_ARGS)'; \
	else \
		vcs -full64 -sverilog -timescale=1ns/1ps $(VCS_DBG) $(VCS_KDB_FL) \
			+define+SYNTHESIS +define+NO_PLI +define+NO_PLI_OR_EMU +define+DESIGNWARE_NOEXIST \
			+incdir+$(VMOD)/include +incdir+$(VMOD)/vlibs +incdir+$(VMOD)/rams/synth \
			-I$(VMOD)/include -I$(VMOD)/vlibs -I$(VMOD)/rams/synth \
			-l vcs_top.log -f $(LOCAL_FL) -f $(FILELIST_NVDLA_PP) -top tb_nvdla_soc_smoke \
			-o simv_top $(PLI_ARGS); \
	fi

run_top: vcs_top
	@if [ "$(USE_BSUB)" = "1" ]; then \
		$(BSUB) $(BSUB_OPTS) bash -lc './simv_top | tee run_top.log'; \
	else \
		./simv_top | tee run_top.log; \
	fi
	@echo "波形：waves_top.fsdb 或 waves_top.vcd。"

# -------------------------------------------------
# 3. SoC 自定义入口：例如 Cortex-M0 + NVDLA + SRAM
# -------------------------------------------------
vcs_soc:
	@echo "[VCS] Build $(SIMV_NAME) (TOP=$(TOP))"
	@if [ "$(USE_BSUB)" = "1" ]; then \
		$(BSUB) $(BSUB_OPTS) bash -lc 'vcs -full64 -sverilog -timescale=1ns/1ps $(VCS_DBG) $(VCS_KDB_FL) \
			+define+SYNTHESIS +define+NO_PLI +define+NO_PLI_OR_EMU +define+DESIGNWARE_NOEXIST \
			+incdir+$(VMOD)/include +incdir+$(VMOD)/vlibs +incdir+$(VMOD)/rams/synth \
			+incdir+$(SOC_RTL) +incdir+$(SOC_TB) \
			-I$(VMOD)/include -I$(VMOD)/vlibs -I$(VMOD)/rams/synth \
			-l vcs_soc.log -f $(LOCAL_FL) $(if $(SOC_FILELIST),-f $(SOC_FILELIST),) \
			$(if $(wildcard $(FILELIST_NVDLA_PP)),-f $(FILELIST_NVDLA_PP),) \
			-top $(TOP) -o $(SIMV_NAME) $(PLI_ARGS)'; \
	else \
		vcs -full64 -sverilog -timescale=1ns/1ps $(VCS_DBG) $(VCS_KDB_FL) \
			+define+SYNTHESIS +define+NO_PLI +define+NO_PLI_OR_EMU +define+DESIGNWARE_NOEXIST \
			+incdir+$(VMOD)/include +incdir+$(VMOD)/vlibs +incdir+$(VMOD)/rams/synth \
			+incdir+$(SOC_RTL) +incdir+$(SOC_TB) \
			-I$(VMOD)/include -I$(VMOD)/vlibs -I$(VMOD)/rams/synth \
			-l vcs_soc.log -f $(LOCAL_FL) $(if $(SOC_FILELIST),-f $(SOC_FILELIST),) \
			$(if $(wildcard $(FILELIST_NVDLA_PP)),-f $(FILELIST_NVDLA_PP),) \
			-top $(TOP) -o $(SIMV_NAME) $(PLI_ARGS); \
	fi

run_soc: vcs_soc
	@if [ "$(USE_BSUB)" = "1" ]; then \
		$(BSUB) $(BSUB_OPTS) bash -lc './$(SIMV_NAME) | tee run_soc.log'; \
	else \
		./$(SIMV_NAME) | tee run_soc.log; \
	fi
	@echo "波形：waves_soc.fsdb 或 waves_soc.vcd（视 testbench 而定）。"

# ---------------------------------------------
# Verdi 波形打开助手
# ---------------------------------------------
WAVE_SARMIF := waves.fsdb
WAVE_TOP    := waves_top.fsdb
WAVE_SOC    := waves_soc.fsdb

wave:
	@if [ -z "$(VERDI_HOME)" ] && ! command -v $(VERDI) >/dev/null 2>&1; then \
		echo "[ERR] 未找到 Verdi，请设置 VERDI_HOME 或将命令加入 PATH"; exit 1; \
	fi
	@WF=""; DB=""; TOPMOD="$(TOP)"; \
	if [ -d "$(SIMV_NAME).daidir" ] && [ -f "$(WAVE_SOC)" ]; then \
		DB="$(SIMV_NAME).daidir"; WF="$(WAVE_SOC)"; \
	elif [ -d "simv_top.daidir" ] && [ -f "$(WAVE_TOP)" ]; then \
		DB="simv_top.daidir"; WF="$(WAVE_TOP)"; TOPMOD=tb_nvdla_soc_smoke; \
	elif [ -d "simv_sarmif.daidir" ] && [ -f "$(WAVE_SARMIF)" ]; then \
		DB="simv_sarmif.daidir"; WF="$(WAVE_SARMIF)"; TOPMOD=tb_sarmif_sram_top; \
	elif [ -f "$(WAVE_SOC)" ]; then \
		WF="$(WAVE_SOC)"; \
	elif [ -f "$(WAVE_TOP)" ]; then \
		WF="$(WAVE_TOP)"; TOPMOD=tb_nvdla_soc_smoke; \
	elif [ -f "$(WAVE_SARMIF)" ]; then \
		WF="$(WAVE_SARMIF)"; TOPMOD=tb_sarmif_sram_top; \
	elif [ -f "waves_soc.vcd" ]; then \
		WF="waves_soc.vcd"; \
	elif [ -f "waves_top.vcd" ]; then \
		WF="waves_top.vcd"; TOPMOD=tb_nvdla_soc_smoke; \
	elif [ -f "waves.vcd" ]; then \
		WF="waves.vcd"; TOPMOD=tb_sarmif_sram_top; \
	else \
		echo "[ERR] 没有找到波形文件，请先运行一次仿真"; exit 1; \
	fi; \
	if [ -n "$$DB" ]; then \
		CMD="$(VERDI) -dbdir $$DB -ssf $$WF"; \
	else \
		CMD="$(VERDI) -sv -f $(LOCAL_FL) $(if $(SOC_FILELIST),-f $(SOC_FILELIST),) -top $$TOPMOD -ssf $$WF"; \
	fi; \
	echo "[VERDI] $$CMD"; \
	if [ "$(USE_BSUB)" = "1" ]; then \
		$(BSUB) $(BSUB_OPTS) bash -lc "$$CMD"; \
	else \
		$$CMD & \
	fi

clean:
	@rm -rf simv_* *.log *.key *.daidir csrc ucli.key \
		filelist_nvdla.f filelist_nvdla_pp.f $(PP_DIR) \
		waves*.fsdb waves*.vcd run_*.log
