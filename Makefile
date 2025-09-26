MAX_BITBYTES=16384
FAB_PROJ_ROOT=.
BUILD_DIR=build
DESIGN=sequential_16bit_en
TESTBENCH=${DESIGN}_tb
TOP_WRAPPER=top_wrapper

FABRIC_FILES_DIR=./fabric_files
USER_DESIGN_DIR=${FAB_PROJ_ROOT}/user_design
USER_DESIGN_VERILOG=${USER_DESIGN_DIR}/${DESIGN}.v
TOP_WRAPPER_VERILOG=${USER_DESIGN_DIR}/${TOP_WRAPPER}.v
#WAVEFORM_TYPE=fst

PLUS_ARGS=
#PLUS_ARGS+=+output_waveform=${BUILD_DIR}/${DESIGN}.${WAVEFORM_TYPE}
PLUS_ARGS+=+bitstream_hex=${BUILD_DIR}/${DESIGN}.hex

ifeq ($(WAVEFORM_TYPE),fst)
    VVP_ARGS+=-fst
endif

#only add if custom_prims.v exists
ifneq ($(wildcard ${USER_DESIGN_DIR}/custom_prims.v),)
		CUSTOM_PRIMS=-extra-plib ${USER_DESIGN_DIR}/custom_prims.v
endif

.PHONY: all build_test_design sim mkdir_build clean

sim: build_test_design run_simulation

build_test_design: run_yosys run_nextpnr run_bitgen

run_yosys: mkdir_build
	yosys -p "synth_fabulous -top ${TOP_WRAPPER} -json ${BUILD_DIR}/${DESIGN}.json ${CUSTOM_PRIMS}" ${USER_DESIGN_VERILOG} ${TOP_WRAPPER_VERILOG}

run_nextpnr: mkdir_build
	FAB_ROOT=${FAB_PROJ_ROOT} nextpnr-generic --uarch fabulous --json ${BUILD_DIR}/${DESIGN}.json -o fasm=${BUILD_DIR}/${DESIGN}.fasm

run_bitgen: mkdir_build
	bit_gen.py -genBitstream ${BUILD_DIR}/${DESIGN}.fasm ${FAB_PROJ_ROOT}/.FABulous/bitStreamSpec.bin ${BUILD_DIR}/${DESIGN}.bin
	python3 makehex.py ${BUILD_DIR}/${DESIGN}.bin ${MAX_BITBYTES} ${BUILD_DIR}/${DESIGN}.hex

mkdir_build:
	mkdir -p ${BUILD_DIR}
	mkdir -p ${FABRIC_FILES_DIR}

run_simulation:
	time iverilog -s ${TESTBENCH} -o ${BUILD_DIR}/${DESIGN}.vvp ${FABRIC_FILES_DIR}/* ${USER_DESIGN_VERILOG} ${TESTBENCH}.v -g2012
	time vvp ${BUILD_DIR}/${DESIGN}.vvp $(PLUS_ARGS) ${VVP_ARGS}

run_verilator:
	mkdir -p $(BUILD_DIR)
	time verilator --cc --main --exe --timing -Wno-fatal --top $(TESTBENCH) -Mdir $(BUILD_DIR)/$(DESIGN) --prefix Vsim $(FABRIC_FILES_DIR)/* $(USER_DESIGN_VERILOG) $(TESTBENCH).v --stats -fno-dfg-break-cycles
	time make -j $(shell nproc) -C $(BUILD_DIR)/$(DESIGN) -f Vsim.mk
	time $(BUILD_DIR)/$(DESIGN)/Vsim $(PLUS_ARGS)

run_emulation:
	iverilog -D EMULATION -s ${TESTBENCH} -o ${BUILD_DIR}/${DESIGN}.vvp ${BUILD_DIR}/${DESIGN}.vh ${FABRIC_FILES_DIR}/* ${USER_DESIGN_VERILOG} ${TESTBENCH}.v -g2012
	vvp ${BUILD_DIR}/${DESIGN}.vvp ${VVP_ARGS}

run_GTKWave:
	gtkwave ${BUILD_DIR}/${DESIGN}.${WAVEFORM_TYPE}

clean:
	rm -rf ${BUILD_DIR}
