# =============================================================
# BASM Text Editor - Makefile
#
# Requirements:
#   nasm    - Netwide Assembler  (https://nasm.us)
#   dd      - disk utility (available on Linux/macOS/WSL/MSYS2)
#   qemu-system-i386 - for testing (https://www.qemu.org)
#
# Usage:
#   make          - build disk image
#   make run      - build and run in QEMU
#   make clean    - remove generated files
# =============================================================

NASM    = nasm
DD      = dd
QEMU    = qemu-system-i386

# Output files
BOOT_BIN  = boot.bin
EDITOR_BIN = editor.bin
DISK_IMG   = basm.img

# QEMU flags: 4 MB RAM, boot from floppy image
QEMU_FLAGS = -fda $(DISK_IMG) -boot a -m 4 \
             -display cocoa \
             -no-reboot

.PHONY: all run clean

all: $(DISK_IMG)

# ---- Assemble bootloader (512 bytes) ----
$(BOOT_BIN): boot.asm
	$(NASM) -f bin $< -o $@
	@echo "Boot sector: $$(wc -c < $@) bytes"

# ---- Assemble editor (63 sectors = 32256 bytes) ----
$(EDITOR_BIN): editor.asm
	$(NASM) -f bin $< -o $@
	@echo "Editor binary: $$(wc -c < $@) bytes"

# ---- Create 1.44 MB FAT12 floppy image ----
# Custom layout — FAT starts after editor binary to avoid overlap:
#   Sector 0     : boot sector
#   Sectors  1-63: editor binary
#   Sectors 64-72: FAT1   (9 sectors)
#   Sectors 73-81: FAT2   (9 sectors)
#   Sectors 82-95: root dir (14 sectors)
#   Sectors 96+  : data area (cluster 2 = LBA 96)
$(DISK_IMG): $(BOOT_BIN) $(EDITOR_BIN)
	# Create blank 1.44 MB image (2880 sectors × 512 bytes)
	$(DD) if=/dev/zero of=$(DISK_IMG) bs=512 count=2880 status=none

	# Write boot sector (sector 0)
	$(DD) if=$(BOOT_BIN) of=$(DISK_IMG) bs=512 count=1 conv=notrunc status=none

	# Write editor binary (sectors 1-63)
	$(DD) if=$(EDITOR_BIN) of=$(DISK_IMG) bs=512 seek=1 count=63 conv=notrunc status=none

	@echo "Disk image ready: $(DISK_IMG) ($$(wc -c < $(DISK_IMG)) bytes)"

# ---- Run in QEMU ----
run: $(DISK_IMG)
	$(QEMU) $(QEMU_FLAGS)

# ---- Run with QEMU in text mode (no SDL needed) ----
run-nographic: $(DISK_IMG)
	$(QEMU) -fda $(DISK_IMG) -boot a -m 4 -nographic -no-reboot

clean:
	rm -f $(BOOT_BIN) $(EDITOR_BIN) $(DISK_IMG)
