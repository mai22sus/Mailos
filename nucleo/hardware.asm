; ============================================================
; MailOS - Hardware (detecção e registro de drivers)
; PCI/PCIe (config space via mecanismo #1), E820, inventário.
; 100% Assembly, modular.
; ============================================================

; Limites
HW_MAX_DISPOSITIVOS      equ 32
HW_TAM_DISPOSITIVO       equ 32  ; bytes por entrada

; Classes PCI (class code)
PCI_CLASS_STORAGE        equ 0x01
PCI_CLASS_NETWORK        equ 0x02
PCI_CLASS_DISPLAY        equ 0x03
PCI_CLASS_MULTIMEDIA     equ 0x04
PCI_CLASS_BRIDGE         equ 0x06
PCI_CLASS_SERIAL         equ 0x0C

; Subclasses storage
PCI_SUBCLASS_IDE         equ 0x01
PCI_SUBCLASS_SATA        equ 0x06
PCI_SUBCLASS_NVME        equ 0x08

; Boot info (compatível com carregador/stage2)
BOOTINFO_MAGIC_DISCO     equ 0xB007D15C

; Estado
hw_e820_contagem:        dd 0
hw_e820_ptr:             dq 0
hw_memoria_total_kb:     dq 0
hw_memoria_usable_kb:    dq 0
hw_pci_dispositivos:     dd 0
hw_origem_boot_disco:    db 0
hw_fb_disponivel:        db 0

; Tabela de dispositivos detectados (PCI)
; Entrada (32 bytes):
;  +0  u8  bus
;  +1  u8  device
;  +2  u8  function
;  +3  u8  presente
;  +4  u16 vendor
;  +6  u16 device
;  +8  u8  class
;  +9  u8  subclass
;  +10 u8  progif
;  +11 u8  irq
;  +12 u32 bar0
;  +16 u32 bar1
;  +20 u32 flags
;  +24 u32 reservado
;  +28 u32 reservado
hw_tabela_dispositivos:  times (HW_MAX_DISPOSITIVOS * HW_TAM_DISPOSITIVO) db 0

; Flags de drivers/recursos detectados
hw_drv_ata_pio:          db 0
hw_drv_ahci:             db 0
hw_drv_nvme:             db 0
hw_drv_virtio_blk:       db 0
hw_drv_usb:              db 0
hw_drv_usb_uhci:         db 0
hw_drv_usb_ohci:         db 0
hw_drv_usb_ehci:         db 0
hw_drv_usb_xhci:         db 0
hw_drv_ps2:              db 1  ; presente por padrão em BIOS legado
hw_drv_net:              db 0
hw_drv_net_e1000:        db 0
hw_drv_net_rtl8139:      db 0

; Mensagens
msg_hw_inicio:           db 'MailOS HW: detectando hardware...', 10, 0
msg_hw_pci:              db 'MailOS HW: varredura PCI concluida.', 10, 0
msg_hw_mem:              db 'MailOS HW: memoria detectada.', 10, 0
msg_hw_ok:               db 'MailOS HW: base de drivers inicializada.', 10, 0
msg_hw_nl:               db 10, 0

; ------------------------------------------------------------
; hardware_inicializar
; ------------------------------------------------------------
hardware_inicializar:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi

    mov rsi, msg_hw_inicio
    call video_escrever_texto

    call hardware_ler_bootinfo
    call hardware_ler_e820
    call hardware_scan_pci

    mov rsi, msg_hw_pci
    call video_escrever_texto
    mov rsi, msg_hw_mem
    call video_escrever_texto
    mov rsi, msg_hw_ok
    call video_escrever_texto

    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; hardware_ler_bootinfo
; ------------------------------------------------------------
hardware_ler_bootinfo:
    push rax
    push rbx
    push rdi

    mov rdi, ENDERECO_INFO_INICIALIZACAO
    mov eax, [rdi + 44]
    cmp eax, BOOTINFO_MAGIC_DISCO
    sete al
    mov [hw_origem_boot_disco], al

    ; framebuffer disponivel? (flag simples: fb_endereco != 0)
    mov rax, [rdi + 12]
    cmp rax, 0
    jne .fb_ok
    ; também aceitar formato antigo (sem endereço mas com fb_flags)
    cmp word [rdi + 10], 0
    je .fb_nao
.fb_ok:
    mov byte [hw_fb_disponivel], 1
    jmp .fim
.fb_nao:
    mov byte [hw_fb_disponivel], 0
.fim:
    pop rdi
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; hardware_ler_e820
; Lê contagem/entradas colocadas pelo bootloader em 0x8000
; Formato esperado:
;   [0x8000] dd contagem
;   [0x8004] dd reservado
;   [0x8008] entradas de 24 bytes (base64, len64, type32, acpi32)
; ------------------------------------------------------------
hardware_ler_e820:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi

    mov rsi, 0x00000500
    mov eax, [rsi]
    cmp eax, 0
    je .sem_e820
    cmp eax, 64
    jbe .conta_ok
    mov eax, 64
.conta_ok:
    mov [hw_e820_contagem], eax
    lea rbx, [rsi + 8]
    mov [hw_e820_ptr], rbx

    xor r8, r8      ; total usable bytes (top)
    xor r9, r9      ; total bytes
    xor rcx, rcx
    mov ecx, eax
.loop:
    cmp rcx, 0
    je .done
    mov rax, [rbx]      ; base
    mov rdx, [rbx + 8]  ; length
    mov edi, [rbx + 16] ; type
    add r9, rdx
    cmp edi, 1          ; usable
    jne .next
    mov r10, rax
    add r10, rdx
    cmp r10, r8
    jbe .next
    mov r8, r10
.next:
    add rbx, 24
    dec rcx
    jmp .loop
.done:
    ; converter para KB
    mov rax, r8
    shr rax, 10
    mov [hw_memoria_usable_kb], rax
    mov rax, r9
    shr rax, 10
    mov [hw_memoria_total_kb], rax
    jmp .fim

.sem_e820:
    mov dword [hw_e820_contagem], 0
    mov qword [hw_e820_ptr], 0
    ; fallback conservador: 64MB
    mov qword [hw_memoria_usable_kb], 65536
    mov qword [hw_memoria_total_kb], 65536
.fim:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; pci_cfg_read32
; Entrada: EAX = (bus<<16 | dev<<11 | fn<<8 | reg&0xFC | 0x80000000)
; Saída: EAX = valor
; ------------------------------------------------------------
pci_cfg_read32:
    push rdx
    mov dx, 0xCF8
    out dx, eax
    mov dx, 0xCFC
    in eax, dx
    pop rdx
    ret

; ------------------------------------------------------------
; pci_cfg_read16
; Entrada: EBX=bus, ECX=dev, EDX=func, ESI=reg
; Saída: AX
; ------------------------------------------------------------
pci_cfg_read16:
    push rdx
    push rcx
    push rbx
    push rsi
    push r11
    mov eax, ebx
    shl eax, 16
    mov r11d, ecx
    shl r11d, 11
    or eax, r11d
    mov r11d, edx
    shl r11d, 8
    or eax, r11d
    mov r11d, esi
    and r11d, 0xFC
    or eax, r11d
    or eax, 0x80000000
    call pci_cfg_read32
    pop r11
    pop rsi
    test esi, 2
    jz .low
    shr eax, 16
.low:
    and eax, 0xFFFF
    pop rbx
    pop rcx
    pop rdx
    ret

; ------------------------------------------------------------
; pci_make_addr
; EBX=bus, ECX=dev, EDX=func, ESI=reg -> EAX
; ------------------------------------------------------------
pci_make_addr:
    push rbx
    push rcx
    push rdx
    push rsi
    mov eax, ebx
    shl eax, 16
    shl ecx, 11
    or eax, ecx
    shl edx, 8
    or eax, edx
    and esi, 0xFC
    or eax, esi
    or eax, 0x80000000
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; hardware_scan_pci
; ------------------------------------------------------------
hardware_scan_pci:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11

    mov dword [hw_pci_dispositivos], 0
    xor r8d, r8d        ; bus
.bus_loop:
    cmp r8d, 8          ; scan primeiros 8 barramentos (suficiente e seguro)
    jae .fim
    xor r9d, r9d        ; device
.dev_loop:
    cmp r9d, 32
    jae .next_bus
    xor r10d, r10d      ; function
.fn_loop:
    cmp r10d, 8
    jae .next_dev

    ; ler vendor/device
    mov ebx, r8d
    mov ecx, r9d
    mov edx, r10d
    mov esi, 0
    call pci_make_addr
    call pci_cfg_read32
    cmp ax, 0xFFFF
    je .next_fn

    ; temos dispositivo
    mov r11d, eax           ; vendor/device
    mov eax, [hw_pci_dispositivos]
    cmp eax, HW_MAX_DISPOSITIVOS
    jae .fim

    ; calcular ponteiro entrada
    mov edi, eax
    imul edi, HW_TAM_DISPOSITIVO
    lea rdi, [hw_tabela_dispositivos + rdi]

    mov byte [rdi + 0], r8b
    mov byte [rdi + 1], r9b
    mov byte [rdi + 2], r10b
    mov byte [rdi + 3], 1
    mov eax, r11d
    mov [rdi + 4], ax       ; vendor
    shr eax, 16
    mov [rdi + 6], ax       ; device

    ; class/subclass/progif/revision
    mov ebx, r8d
    mov ecx, r9d
    mov edx, r10d
    mov esi, 8
    call pci_make_addr
    call pci_cfg_read32
    ; eax = [class][subclass][progif][rev]
    mov [rdi + 10], al      ; progif
    shr eax, 8
    mov [rdi + 9], al       ; subclass
    shr eax, 8
    mov [rdi + 8], al       ; class

    ; IRQ / interrupt line
    mov ebx, r8d
    mov ecx, r9d
    mov edx, r10d
    mov esi, 0x3C
    call pci_make_addr
    call pci_cfg_read32
    mov [rdi + 11], al

    ; BAR0/BAR1
    mov ebx, r8d
    mov ecx, r9d
    mov edx, r10d
    mov esi, 0x10
    call pci_make_addr
    call pci_cfg_read32
    mov [rdi + 12], eax
    mov ebx, r8d
    mov ecx, r9d
    mov edx, r10d
    mov esi, 0x14
    call pci_make_addr
    call pci_cfg_read32
    mov [rdi + 16], eax

    ; marcar flags de driver conhecidas (detecção, não ativação cega)
    mov al, [rdi + 8]
    mov ah, [rdi + 9]
    cmp al, PCI_CLASS_STORAGE
    jne .not_storage
    cmp ah, PCI_SUBCLASS_IDE
    jne .check_sata
    mov byte [hw_drv_ata_pio], 1
    jmp .after_flags
.check_sata:
    cmp ah, PCI_SUBCLASS_SATA
    jne .check_nvme
    mov byte [hw_drv_ahci], 1
    jmp .after_flags
.check_nvme:
    cmp ah, PCI_SUBCLASS_NVME
    jne .check_virtio_storage
    mov byte [hw_drv_nvme], 1
    jmp .after_flags
.check_virtio_storage:
    ; VirtIO block pode aparecer como storage vendor-specific em alguns ambientes
    jmp .after_flags
.not_storage:
    cmp al, PCI_CLASS_NETWORK
    jne .not_network
    mov byte [hw_drv_net], 1
    ; Intel e1000 8086:100E / 8086:10D3 / 8086:8086? common qemu 100E
    mov ax, [rdi + 4]
    cmp ax, 0x8086
    jne .net_rtl
    mov ax, [rdi + 6]
    cmp ax, 0x100E
    je .net_e1000
    cmp ax, 0x10D3
    je .net_e1000
    cmp ax, 0x153A
    je .net_e1000
    jmp .after_flags
.net_e1000:
    mov byte [hw_drv_net_e1000], 1
    jmp .after_flags
.net_rtl:
    cmp ax, 0x10EC
    jne .after_flags
    mov ax, [rdi + 6]
    cmp ax, 0x8139
    jne .after_flags
    mov byte [hw_drv_net_rtl8139], 1
    jmp .after_flags
.not_network:
    cmp al, PCI_CLASS_SERIAL
    jne .check_virtio
    ; USB (subclass 0x03) -> UHCI(00)/OHCI(10)/EHCI(20)/xHCI(30)
    cmp ah, 0x03
    jne .after_flags
    mov byte [hw_drv_usb], 1
    mov al, [rdi + 10]          ; progif
    cmp al, 0x00
    jne .usb_ohci
    mov byte [hw_drv_usb_uhci], 1
    jmp .after_flags
.usb_ohci:
    cmp al, 0x10
    jne .usb_ehci
    mov byte [hw_drv_usb_ohci], 1
    jmp .after_flags
.usb_ehci:
    cmp al, 0x20
    jne .usb_xhci
    mov byte [hw_drv_usb_ehci], 1
    jmp .after_flags
.usb_xhci:
    cmp al, 0x30
    jne .after_flags
    mov byte [hw_drv_usb_xhci], 1
    jmp .after_flags
.check_virtio:
    ; VirtIO (vendor 1AF4) - bloco/rede/etc.
    mov ax, [rdi + 4]
    cmp ax, 0x1AF4
    jne .after_flags
    mov ax, [rdi + 6]
    cmp ax, 0x1001
    je .virtio_blk
    cmp ax, 0x1042
    je .virtio_blk
    jmp .after_flags
.virtio_blk:
    mov byte [hw_drv_virtio_blk], 1
    jmp .after_flags
.after_flags:

    inc dword [hw_pci_dispositivos]

.next_fn:
    inc r10d
    jmp .fn_loop
.next_dev:
    inc r9d
    jmp .dev_loop
.next_bus:
    inc r8d
    jmp .bus_loop

.fim:
    pop r11
    pop r10
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; hardware_obter_resumo
; RBX = buffer, RCX = tamanho max
; Saída: RAX = bytes escritos
; Escreve resumo textual simples (ASCII).
; ------------------------------------------------------------
hardware_obter_resumo:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11

    mov rdi, rbx
    xor r8, r8              ; escritos
    mov r9, rcx             ; limite

    mov rsi, hw_txt_titulo
    call .append_str
    mov rsi, hw_txt_mem
    call .append_str
    mov rax, [hw_memoria_usable_kb]
    call .append_dec_kb
    mov rsi, hw_txt_kb_nl
    call .append_str

    mov rsi, hw_txt_pci
    call .append_str
    mov eax, [hw_pci_dispositivos]
    call .append_dec_u32
    mov rsi, hw_txt_nl
    call .append_str

    mov rsi, hw_txt_storage
    call .append_str
    ; ATA PIO
    mov rsi, hw_txt_ata
    call .append_str
    movzx eax, byte [hw_drv_ata_pio]
    call .append_yesno
    ; AHCI
    mov rsi, hw_txt_ahci
    call .append_str
    movzx eax, byte [hw_drv_ahci]
    call .append_yesno
    ; NVMe
    mov rsi, hw_txt_nvme
    call .append_str
    movzx eax, byte [hw_drv_nvme]
    call .append_yesno
    ; VirtIO-blk
    mov rsi, hw_txt_virtio
    call .append_str
    movzx eax, byte [hw_drv_virtio_blk]
    call .append_yesno
    ; USB
    mov rsi, hw_txt_usb
    call .append_str
    movzx eax, byte [hw_drv_usb]
    call .append_yesno
    cmp byte [hw_drv_usb_xhci], 1
    jne .usb_no_x
    mov rsi, hw_txt_usb_x
    call .append_str
.usb_no_x:
    cmp byte [hw_drv_usb_ehci], 1
    jne .usb_no_e
    mov rsi, hw_txt_usb_e
    call .append_str
.usb_no_e:
    cmp byte [hw_drv_usb_uhci], 1
    jne .usb_no_u
    mov rsi, hw_txt_usb_u
    call .append_str
.usb_no_u:
    cmp byte [hw_drv_usb_ohci], 1
    jne .usb_no_o
    mov rsi, hw_txt_usb_o
    call .append_str
.usb_no_o:
    mov rsi, hw_txt_nl
    call .append_str

    mov rsi, hw_txt_net
    call .append_str
    movzx eax, byte [hw_drv_net]
    call .append_yesno
    cmp byte [hw_drv_net_e1000], 1
    jne .net_no_e1000
    mov rsi, hw_txt_net_e1000
    call .append_str
.net_no_e1000:
    cmp byte [hw_drv_net_rtl8139], 1
    jne .net_no_rtl
    mov rsi, hw_txt_net_rtl
    call .append_str
.net_no_rtl:
    mov rsi, hw_txt_nl
    call .append_str

    mov rsi, hw_txt_backend
    call .append_str
    movzx eax, byte [storage_backend_disco]
    cmp al, 1
    je .be_ata
    cmp al, 2
    je .be_ahci
    mov rsi, hw_txt_nao
    jmp .be_print
.be_ata:
    mov rsi, hw_txt_be_ata
    jmp .be_print
.be_ahci:
    mov rsi, hw_txt_be_ahci
.be_print:
    call .append_str
    mov rsi, hw_txt_nl
    call .append_str

    mov rax, r8
    pop r11
    pop r10
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

.append_str:
    push rax
.a:
    cmp r8, r9
    jae .done
    lodsb
    cmp al, 0
    je .done
    mov [rdi], al
    inc rdi
    inc r8
    jmp .a
.done:
    pop rax
    ret

.append_dec_u32:
    push rax
    push rbx
    push rcx
    push rdx
    ; converte EAX para decimal
    mov ebx, 10
    xor rcx, rcx
    cmp eax, 0
    jne .conv
    mov dl, '0'
    movzx rdx, dl
    push rdx
    inc rcx
    jmp .out
.conv:
    xor edx, edx
    div ebx
    add dl, '0'
    push rdx
    inc rcx
    cmp eax, 0
    jne .conv
.out:
    cmp rcx, 0
    je .end
    pop rax
    cmp r8, r9
    jae .skip
    mov [rdi], al
    inc rdi
    inc r8
.skip:
    dec rcx
    jmp .out
.end:
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

.append_dec_kb:
    ; mostra MB aproximado (KB/1024) e KB
    push rax
    push rbx
    push rcx
    push rdx
    mov rbx, rax
    shr rax, 10
    call .append_dec_u32
    mov rsi, hw_txt_mb_paren
    call .append_str
    mov rax, rbx
    call .append_dec_u32
    mov rsi, hw_txt_kb_close
    call .append_str
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

.append_yesno:
    push rsi
    cmp eax, 0
    je .no
    mov rsi, hw_txt_sim
    jmp .go
.no:
    mov rsi, hw_txt_nao
.go:
    call .append_str
    pop rsi
    ret

hw_txt_titulo:   db 'Hardware (MailOS):', 10, 0
hw_txt_mem:      db ' Memoria utilizavel: ', 0
hw_txt_kb_nl:    db '', 10, 0
hw_txt_mb_paren: db ' MB (', 0
hw_txt_kb_close: db ' KB)', 0
hw_txt_pci:      db ' Dispositivos PCI: ', 0
hw_txt_storage:  db ' Storage/Bus: ATA=', 0
hw_txt_ata:      db '', 0
hw_txt_ahci:     db ' AHCI=', 0
hw_txt_nvme:     db ' NVMe=', 0
hw_txt_virtio:   db ' VirtIO-blk=', 0
hw_txt_usb:      db ' USB=', 0
hw_txt_usb_x:    db ' [xHCI]', 0
hw_txt_usb_e:    db ' [EHCI]', 0
hw_txt_usb_u:    db ' [UHCI]', 0
hw_txt_usb_o:    db ' [OHCI]', 0
hw_txt_net:      db ' Rede: ', 0
hw_txt_net_e1000: db ' [e1000]', 0
hw_txt_net_rtl:   db ' [RTL8139]', 0
hw_txt_sim:      db 'sim', 0
hw_txt_nao:      db 'nao', 0
hw_txt_backend:  db ' Backend disco: ', 0
hw_txt_be_ata:   db 'ATA PIO', 0
hw_txt_be_ahci:  db 'AHCI', 0
hw_txt_nl:       db 10, 0
