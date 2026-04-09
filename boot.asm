; =============================================================
; BASM Text Editor - boot.asm
; Stage 1 MBR Bootloader (512 bytes)
;
; Loaded by BIOS at 0x7C00. Uses standard INT 13h CHS reads to
; load the editor binary (sectors 1-63) into 0x8000.
;
; 1.44 MB floppy geometry: 80 cylinders, 2 heads, 18 sectors/track
;
; Assemble: nasm -f bin boot.asm -o boot.bin
; =============================================================

[BITS 16]
[ORG 0x7C00]

EDITOR_SEG  equ 0x0800      ; Load target: linear 0x8000
LOAD_COUNT  equ 63          ; Sectors to load (63 * 512 = 31.5 KB)
LOAD_START  equ 1           ; Start at LBA 1 (right after MBR)
SPT         equ 18          ; Sectors per track (1.44 MB floppy)
HEADS       equ 2           ; Number of heads

_start:
    cli
    xor     ax, ax
    mov     ds, ax
    mov     es, ax
    mov     ss, ax
    mov     sp, 0x7C00      ; Stack grows down from 0x7C00
    sti

    mov     [boot_drv], dl  ; BIOS passes boot drive in DL

    ; Set video mode 3: 80x25 16-color text, clear screen
    mov     ax, 0x0003
    int     0x10

    ; Print loading message
    mov     si, msg_loading
    call    print_str

    ; Set ES:BX = load address (EDITOR_SEG:0x0000 = linear 0x8000)
    mov     ax, EDITOR_SEG
    mov     es, ax
    xor     bx, bx

    ; SI = current LBA, CX = sectors remaining
    mov     si, LOAD_START
    mov     cx, LOAD_COUNT

.read_loop:
    jcxz    .loaded

    ; --- Convert LBA (SI) to CHS ---
    ; sector (1-based) = (LBA mod SPT) + 1
    ; head             = (LBA / SPT) mod HEADS
    ; cylinder         = (LBA / SPT) / HEADS
    mov     ax, si
    xor     dx, dx
    mov     di, SPT
    div     di              ; AX = LBA/SPT, DX = LBA mod SPT
    inc     dx              ; sector = 1-based
    push    dx              ; save sector

    xor     dx, dx
    mov     di, HEADS
    div     di              ; AX = cylinder, DX = head

    ; AX=cylinder, DX=head, [sp]=sector
    mov     dh, dl          ; DH = head
    mov     ch, al          ; CH = cylinder (bits 7-0)
    ; CL = sector | (cylinder bits 9-8 << 6) — cylinder < 80 so high bits = 0
    pop     ax
    mov     cl, al          ; CL = sector number

    ; --- Issue INT 13h read ---
    mov     ah, 0x02
    mov     al, 1           ; read 1 sector
    mov     dl, [boot_drv]
    int     0x13
    jnc     .read_ok

    ; Retry once after resetting disk
    xor     ax, ax
    mov     dl, [boot_drv]
    int     0x13
    mov     ah, 0x02
    mov     al, 1
    int     0x13
    jc      .disk_err

.read_ok:
    add     bx, 512         ; advance buffer by one sector
    inc     si              ; next LBA
    dec     cx              ; one fewer sector remaining
    jmp     .read_loop

.loaded:
    mov     dl, [boot_drv]
    jmp     EDITOR_SEG:0x0000

.disk_err:
    mov     si, msg_disk_err
    call    print_str
    jmp     .halt

.halt:
    jmp     $

; ------ print null-terminated string (SI -> string) ------
print_str:
    push    ax
    push    bx
.loop:
    lodsb
    or      al, al
    jz      .done
    mov     ah, 0x0E
    xor     bh, bh
    int     0x10
    jmp     .loop
.done:
    pop     bx
    pop     ax
    ret

; ------ data ------
boot_drv:       db  0x00    ; overwritten by BIOS DL on entry

msg_loading:    db  'BASM: Loading editor...', 0x0D, 0x0A, 0
msg_disk_err:   db  'Error: Disk read failed.', 0x0D, 0x0A, 0

times 510-($-$$) db 0
dw 0xAA55
