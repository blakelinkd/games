# WasteLegacy - Bootable Roguelike RPG Makefile
# "Plan for performance from day one" - John Carmack

# Build Configuration
ASM = nasm
LD = ld
CC = gcc
QEMU = qemu-system-x86_64

# Assembly flags
ASMFLAGS = -f elf64 -g -F dwarf
ASMFLAGS_BOOT = -f bin

# Linker flags
LDFLAGS = -nostdlib -static
LDFLAGS_BOOT = -Ttext 0x7c00 --oformat binary

# C compiler flags for tests
CFLAGS = -std=c99 -Wall -Wextra -g -I./tests/include -no-pie

# Directories
BOOT_DIR = boot
ENGINE_DIR = engine
GAME_DIR = game
TEST_DIR = tests
ASSET_DIR = assets
BUILD_DIR = build

# Source files
BOOT_SOURCES = $(wildcard $(BOOT_DIR)/*.asm)
ENGINE_SOURCES = $(wildcard $(ENGINE_DIR)/*/*.asm)
GAME_SOURCES = $(wildcard $(GAME_DIR)/*/*.asm)
KERNEL_ENTRY = kernel_entry.asm
TEST_SOURCES = $(TEST_DIR)/test_runner.c

# Object files
BOOT_OBJECTS = $(BOOT_SOURCES:$(BOOT_DIR)/%.asm=$(BUILD_DIR)/boot/%.o)
ENGINE_OBJECTS = $(ENGINE_SOURCES:%.asm=$(BUILD_DIR)/%.o)
GAME_OBJECTS = $(GAME_SOURCES:%.asm=$(BUILD_DIR)/%.o)
KERNEL_ENTRY_OBJECT = $(BUILD_DIR)/kernel_entry.o
TEST_OBJECTS = $(TEST_SOURCES:$(TEST_DIR)/%.c=$(BUILD_DIR)/tests/%.o)

# Targets
BOOTLOADER = $(BUILD_DIR)/bootloader.bin
KERNEL = $(BUILD_DIR)/wastelegacy.elf
DISK_IMAGE = $(BUILD_DIR)/wastelegacy.img
TEST_RUNNER = $(BUILD_DIR)/test_runner
INTEGRATION_TESTS = $(BUILD_DIR)/integration_tests
DEMO = $(BUILD_DIR)/demo

# Default target
all: $(DISK_IMAGE)

# Create build directories
$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)/boot
	mkdir -p $(BUILD_DIR)/engine/graphics $(BUILD_DIR)/engine/audio $(BUILD_DIR)/engine/input $(BUILD_DIR)/engine/memory $(BUILD_DIR)/engine/filesystem $(BUILD_DIR)/engine/debug
	mkdir -p $(BUILD_DIR)/game/world $(BUILD_DIR)/game/entities $(BUILD_DIR)/game/dialogue $(BUILD_DIR)/game/combat $(BUILD_DIR)/game/ui
	mkdir -p $(BUILD_DIR)/tests

# Bootloader (16-bit real mode)
$(BOOTLOADER): $(BOOT_DIR)/bootloader.asm | $(BUILD_DIR)
	$(ASM) $(ASMFLAGS_BOOT) $< -o $@

# Engine objects (64-bit)
$(BUILD_DIR)/engine/%.o: engine/%.asm | $(BUILD_DIR)
	mkdir -p $(dir $@)
	$(ASM) $(ASMFLAGS) $< -o $@

# Game objects (64-bit)
$(BUILD_DIR)/game/%.o: game/%.asm | $(BUILD_DIR)
	mkdir -p $(dir $@)
	$(ASM) $(ASMFLAGS) $< -o $@

# Test objects (C)
$(BUILD_DIR)/tests/%.o: $(TEST_DIR)/%.c | $(BUILD_DIR)
	mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -c $< -o $@

# Kernel entry object
$(KERNEL_ENTRY_OBJECT): $(KERNEL_ENTRY) | $(BUILD_DIR)
	$(ASM) $(ASMFLAGS) $< -o $@

# Link kernel (everything except bootloader)
$(KERNEL): $(KERNEL_ENTRY_OBJECT) $(ENGINE_OBJECTS) $(GAME_OBJECTS) | $(BUILD_DIR)
	$(LD) $(LDFLAGS) -Ttext 0x100000 -o $(BUILD_DIR)/wastelegacy.elf $^
	objcopy -O binary $(BUILD_DIR)/wastelegacy.elf $@

# Create bootable disk image (bootloader + kernel)
$(DISK_IMAGE): $(BOOTLOADER) $(KERNEL) | $(BUILD_DIR)
	dd if=/dev/zero of=$@ bs=1024 count=1440
	dd if=$(BOOTLOADER) of=$@ conv=notrunc
	dd if=$(KERNEL) of=$@ bs=512 seek=1 conv=notrunc

# Test runner (include game modules for testing)
$(TEST_RUNNER): $(TEST_OBJECTS) $(BUILD_DIR)/engine/input/keyboard.o $(BUILD_DIR)/engine/graphics/sprites.o $(BUILD_DIR)/engine/debug/serial.o $(BUILD_DIR)/game/world/main.o | $(BUILD_DIR)
	$(CC) $(CFLAGS) -o $@ $^

# Integration test runner (full game system integration)
$(INTEGRATION_TESTS): $(BUILD_DIR)/tests/integration_tests.o $(BUILD_DIR)/engine/input/keyboard.o $(BUILD_DIR)/engine/graphics/sprites.o $(BUILD_DIR)/engine/graphics/vga.o $(BUILD_DIR)/engine/debug/serial.o $(BUILD_DIR)/game/world/main.o | $(BUILD_DIR)
	$(CC) $(CFLAGS) -o $@ $^

# Integration test object
$(BUILD_DIR)/tests/integration_tests.o: $(TEST_DIR)/integration_tests.c | $(BUILD_DIR)
	$(CC) $(CFLAGS) -c $< -o $@

# Demo program
$(DEMO): demo.c $(BUILD_DIR)/engine/input/keyboard.o $(BUILD_DIR)/engine/graphics/sprites.o $(BUILD_DIR)/engine/graphics/vga.o $(BUILD_DIR)/engine/debug/serial.o $(BUILD_DIR)/game/world/main.o | $(BUILD_DIR)
	$(CC) $(CFLAGS) -o $@ $^

# QEMU testing targets
qemu: $(DISK_IMAGE)
	$(QEMU) -drive format=raw,file=$< -m 4M

qemu-debug: $(DISK_IMAGE)
	$(QEMU) -drive format=raw,file=$< -m 4M -s -S

# Testing
test: $(TEST_RUNNER)
	./$(TEST_RUNNER)

# Integration testing
integration: $(INTEGRATION_TESTS)
	./$(INTEGRATION_TESTS)

integration-graphics: $(INTEGRATION_TESTS)
	./$(INTEGRATION_TESTS) graphics

integration-gameplay: $(INTEGRATION_TESTS)
	./$(INTEGRATION_TESTS) gameplay

integration-performance: $(INTEGRATION_TESTS)
	./$(INTEGRATION_TESTS) performance

integration-boundary: $(INTEGRATION_TESTS)
	./$(INTEGRATION_TESTS) boundary

# Run all tests (unit + integration)
test-all:
	@echo "Running unit tests..."
	@make test
	@echo ""
	@echo "Running integration tests..."
	@make integration

# Demo targets
demo: $(DEMO)
	@echo "🎮 Running WasteLegacy Engine Demo..."
	./$(DEMO)

demo-sprites: $(DEMO)
	@echo "🎨 Running Sprite System Demo..."
	./$(DEMO) sprites

demo-gameloop: $(DEMO)
	@echo "🔄 Running Game Loop Demo..."
	./$(DEMO) gameloop

demo-performance: $(DEMO)
	@echo "⚡ Running Performance Demo..."
	./$(DEMO) performance

# Debugging
debug: $(KERNEL)
	gdb $(KERNEL)

# Utility targets
disasm: $(KERNEL)
	objdump -d $< | less

hexdump: $(DISK_IMAGE)
	hexdump -C $< | head -n 32

# Clean
clean:
	rm -rf $(BUILD_DIR)

# Development helpers
check-tools:
	@which $(ASM) > /dev/null || (echo "NASM not found! Install with: sudo apt-get install nasm" && exit 1)
	@which $(LD) > /dev/null || (echo "GNU ld not found!" && exit 1)
	@which $(CC) > /dev/null || (echo "GCC not found!" && exit 1)
	@which $(QEMU) > /dev/null || (echo "QEMU not found! Install with: sudo apt-get install qemu-system-x86" && exit 1)
	@echo "All required tools are available!"

# Create initial source file stubs
stubs: | $(BUILD_DIR)
	@echo "Creating initial source file stubs..."
	@touch $(BOOT_DIR)/bootloader.asm
	@touch $(ENGINE_DIR)/memory/memory.asm
	@touch $(ENGINE_DIR)/graphics/vga.asm
	@touch $(ENGINE_DIR)/input/keyboard.asm
	@touch $(GAME_DIR)/world/main.asm
	@touch $(TEST_DIR)/test_runner.c
	@echo "Stubs created. Ready to start coding!"

# QEMU targets
qemu: $(DISK_IMAGE)
	$(QEMU) -drive file=$<,format=raw,index=0,if=floppy -device isa-debug-exit,iobase=0x501,iosize=0x01 -no-reboot -d int -D qemu.log ; echo $$? > qemu.exit

qemu-debug: $(DISK_IMAGE)
	$(QEMU) -drive file=$<,format=raw,index=0,if=floppy -device isa-debug-exit,iobase=0x501,iosize=0x01 -no-reboot -s -S &
	gdb -ex "target remote localhost:1234" -ex "symbol-file $(KERNEL)"

# Verbose trace run (I/O and CPU logs for debugging)
qemu-trace: $(DISK_IMAGE)
	$(QEMU) -drive file=$<,format=raw,index=0,if=floppy -device isa-debug-exit,iobase=0x501,iosize=0x01 -no-reboot -d cpu,guest_errors,int -D qemu.log ; echo $$? > qemu.exit

# QEMU with serial console on stdio (for logging)
qemu-serial: $(DISK_IMAGE)
	$(QEMU) -drive file=$<,format=raw,index=0,if=floppy -device isa-debug-exit,iobase=0x501,iosize=0x01 -serial file:serial.log -no-reboot -d int -D qemu.log ; echo $$? > qemu.exit

# QEMU with serial logging and NO debug-exit (keeps VM running for diagnostics)
qemu-serial-noxit: $(DISK_IMAGE)
	$(QEMU) -drive file=$<,format=raw,index=0,if=floppy -serial file:serial.log -no-reboot -no-shutdown -d int -D qemu.log

.PHONY: all clean test integration integration-graphics integration-gameplay integration-performance integration-boundary test-all demo demo-sprites demo-gameloop demo-performance debug qemu qemu-debug disasm hexdump check-tools stubs

# Carmack's reminder: "The best optimization is not doing the work at all"