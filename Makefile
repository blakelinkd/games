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
TEST_SOURCES = $(wildcard $(TEST_DIR)/*.c)

# Object files
BOOT_OBJECTS = $(BOOT_SOURCES:$(BOOT_DIR)/%.asm=$(BUILD_DIR)/boot/%.o)
ENGINE_OBJECTS = $(ENGINE_SOURCES:%.asm=$(BUILD_DIR)/%.o)
GAME_OBJECTS = $(GAME_SOURCES:%.asm=$(BUILD_DIR)/%.o)
TEST_OBJECTS = $(TEST_SOURCES:$(TEST_DIR)/%.c=$(BUILD_DIR)/tests/%.o)

# Targets
BOOTLOADER = $(BUILD_DIR)/bootloader.bin
KERNEL = $(BUILD_DIR)/wastelegacy.elf
DISK_IMAGE = $(BUILD_DIR)/wastelegacy.img
TEST_RUNNER = $(BUILD_DIR)/test_runner

# Default target
all: $(DISK_IMAGE)

# Create build directories
$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)/{boot,engine/{graphics,audio,input,memory,filesystem},game/{world,entities,dialogue,combat,ui},tests}

# Bootloader (16-bit real mode)
$(BOOTLOADER): $(BOOT_DIR)/bootloader.asm | $(BUILD_DIR)
	$(ASM) $(ASMFLAGS_BOOT) $< -o $@

# Engine objects (64-bit)
$(BUILD_DIR)/engine/%.o: engine/%.asm | $(BUILD_DIR)
	$(ASM) $(ASMFLAGS) $< -o $@

# Game objects (64-bit)
$(BUILD_DIR)/game/%.o: game/%.asm | $(BUILD_DIR)
	$(ASM) $(ASMFLAGS) $< -o $@

# Test objects (C)
$(BUILD_DIR)/tests/%.o: $(TEST_DIR)/%.c | $(BUILD_DIR)
	$(CC) $(CFLAGS) -c $< -o $@

# Link kernel (everything except bootloader)
$(KERNEL): $(ENGINE_OBJECTS) $(GAME_OBJECTS) | $(BUILD_DIR)
	$(LD) $(LDFLAGS) -o $@ $^

# Create bootable disk image
$(DISK_IMAGE): $(BOOTLOADER) $(KERNEL) | $(BUILD_DIR)
	dd if=/dev/zero of=$@ bs=1024 count=1440
	dd if=$(BOOTLOADER) of=$@ conv=notrunc
	# TODO: Add kernel to disk image at proper offset

# Test runner (include game modules for testing)
$(TEST_RUNNER): $(TEST_OBJECTS) $(BUILD_DIR)/engine/input/keyboard.o $(BUILD_DIR)/game/world/main.o | $(BUILD_DIR)
	$(CC) $(CFLAGS) -o $@ $^

# QEMU testing targets
qemu: $(DISK_IMAGE)
	$(QEMU) -drive format=raw,file=$< -m 4M

qemu-debug: $(DISK_IMAGE)
	$(QEMU) -drive format=raw,file=$< -m 4M -s -S

# Testing
test: $(TEST_RUNNER)
	./$(TEST_RUNNER)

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

.PHONY: all clean test debug qemu qemu-debug disasm hexdump check-tools stubs

# Carmack's reminder: "The best optimization is not doing the work at all"