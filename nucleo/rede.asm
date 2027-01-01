; ============================================================
; MailOS - Rede (base inicial)
; Detecção + driver mínimo e1000 (init/MAC/RX-TX polling básico)
; 100% Assembly
; ============================================================

E1000_REG_CTRL      equ 0x0000
E1000_REG_STATUS    equ 0x0008
E1000_REG_EECD      equ 0x0010
E1000_REG_EERD      equ 0x0014
E1000_REG_ICR       equ 0x00C0
E1000_REG_IMS       equ 0x00D0
E1000_REG_RCTL      equ 0x0100
E1000_REG_TCTL      equ 0x0400
E1000_REG_RDBAL     equ 0x2800
E1000_REG_RDBAH     equ 0x2804
E1000_REG_RDLEN     equ 0x2808
E1000_REG_RDH       equ 0x2810
E1000_REG_RDT       equ 0x2818
E1000_REG_TDBAL     equ 0x3800
E1000_REG_TDBAH     equ 0x3804
E1000_REG_TDLEN     equ 0x3808
E1000_REG_TDH       equ 0x3810
E1000_REG_TDT       equ 0x3818
E1000_REG_RAL0      equ 0x5400
E1000_REG_RAH0      equ 0x5404

E1000_RCTL_EN       equ (1 << 1)
E1000_RCTL_BAM      equ (1 << 15)
E1000_RCTL_SECRC    equ (1 << 26)
E1000_TCTL_EN       equ (1 << 1)
E1000_TCTL_PSP      equ (1 << 3)
E1000_CTRL_SLU       equ (1 << 6)
E1000_STATUS_LU      equ (1 << 1)
E1000_REG_MTA        equ 0x5200

rede_presente:       db 0
rede_driver:         db 0      ; 1=e1000, 2=rtl8139
rede_mac:            times 6 db 0
rede_mmio:           dq 0
rede_rx_descs:       dq 0
rede_tx_descs:       dq 0
rede_rx_bufs:        dq 0
rede_tx_bufs:        dq 0
rede_rx_cur:         dd 0
rede_tx_cur:         dd 0
rede_rx_count:       dd 0
rede_tx_count:       dd 0
rede_status_link:    db 0

msg_rede_init:       db 'MailOS Nucleo: inicializando rede...', 10, 0
msg_rede_e1000:      db 'MailOS Nucleo: e1000 detectado.', 10, 0
msg_rede_none:       db 'MailOS Nucleo: nenhuma NIC suportada ativa (deteccao PCI mantida).', 10, 0
msg_rede_ok:         db 'MailOS Nucleo: rede inicializada (base).', 10, 0

rede_inicializar:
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

    mov rsi, msg_rede_init
    call video_escrever_texto

    cmp byte [hw_drv_net_e1000], 1
    je .e1000
    jmp .nenhuma

.e1000:
    call rede_e1000_inicializar
    jc .nenhuma
    mov byte [rede_presente], 1
    mov byte [rede_driver], 1
    mov rsi, msg_rede_e1000
    call video_escrever_texto
    mov rsi, msg_rede_ok
    call video_escrever_texto
    jmp .fim

.nenhuma:
    mov byte [rede_presente], 0
    mov byte [rede_driver], 0
    mov rsi, msg_rede_none
    call video_escrever_texto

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
; e1000 MMIO helpers
; ------------------------------------------------------------
e1000_mmio_read32:
    ; EDI = reg -> EAX
    push rsi
    mov rsi, [rede_mmio]
    mov eax, [rsi + rdi]
    pop rsi
    ret

e1000_mmio_write32:
    ; EDI = reg, EAX = valor
    push rsi
    mov rsi, [rede_mmio]
    mov [rsi + rdi], eax
    pop rsi
    ret

; ------------------------------------------------------------
; e1000_eerd_read
; ECX=addr -> EAX=data16 (CF=1 falha)
; ------------------------------------------------------------
e1000_eerd_read:
    push rbx
    push rcx
    push rdx
    push rdi
    mov ebx, ecx
    mov edi, E1000_REG_EERD
    mov eax, ebx
    shl eax, 8
    or eax, 1               ; start
    call e1000_mmio_write32
    mov edx, 100000
.erd_wait:
    mov edi, E1000_REG_EERD
    call e1000_mmio_read32
    test eax, (1 << 4)      ; done
    jnz .erd_ok
    dec edx
    jnz .erd_wait
    stc
    jmp .erd_out
.erd_ok:
    shr eax, 16
    and eax, 0xFFFF
    clc
.erd_out:
    pop rdi
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; rede_e1000_inicializar
; ------------------------------------------------------------
rede_e1000_inicializar:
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
    push r12
    push r13

    ; localizar dispositivo e1000 na tabela PCI
    xor r12d, r12d
    mov r13d, [hw_pci_dispositivos]
.find:
    cmp r12d, r13d
    jae .fail
    mov eax, r12d
    imul eax, HW_TAM_DISPOSITIVO
    lea rdi, [hw_tabela_dispositivos + rax]
    cmp byte [rdi + 3], 1
    jne .next
    mov ax, [rdi + 4]
    cmp ax, 0x8086
    jne .next
    mov ax, [rdi + 6]
    cmp ax, 0x100E
    je .found
    cmp ax, 0x10D3
    je .found
    cmp ax, 0x153A
    je .found
.next:
    inc r12d
    jmp .find

.found:
    movzx ebx, byte [rdi + 0]
    movzx ecx, byte [rdi + 1]
    movzx edx, byte [rdi + 2]
    ; BAR0
    mov esi, 0x10
    call pci_make_addr
    call pci_cfg_read32
    and eax, 0xFFFFFFF0
    mov [rede_mmio], rax
    cmp eax, 0
    je .fail

    ; mapear MMIO
    mov rax, [rede_mmio]
    call memoria_mapear_2mb_identidade
    mov rax, [rede_mmio]
    add rax, 0x00200000
    call memoria_mapear_2mb_identidade

    ; reset (CTRL.RST)
    mov edi, E1000_REG_CTRL
    call e1000_mmio_read32
    or eax, (1 << 26)
    mov edi, E1000_REG_CTRL
    call e1000_mmio_write32
    ; esperar reset limpar
    mov rcx, 200000
.delay_rst:
    pause
    mov edi, E1000_REG_CTRL
    call e1000_mmio_read32
    test eax, (1 << 26)
    jz .rst_ok
    loop .delay_rst
.rst_ok:

    ; desabilitar interrupções e limpar causas pendentes
    mov edi, E1000_REG_IMS
    xor eax, eax
    call e1000_mmio_write32
    mov edi, E1000_REG_ICR
    call e1000_mmio_read32

    ; Set Link Up
    mov edi, E1000_REG_CTRL
    call e1000_mmio_read32
    or eax, E1000_CTRL_SLU
    and eax, ~(1 << 3)      ; clear LRST
    mov edi, E1000_REG_CTRL
    call e1000_mmio_write32

    ; limpar MTA (128 dwords)
    xor ecx, ecx
.mta_clr:
    cmp ecx, 128
    jae .mta_done
    mov edi, E1000_REG_MTA
    mov eax, ecx
    shl eax, 2
    add edi, eax
    xor eax, eax
    call e1000_mmio_write32
    inc ecx
    jmp .mta_clr
.mta_done:

    ; ler MAC (RAL/RAH)
    mov edi, E1000_REG_RAL0
    call e1000_mmio_read32
    mov ebx, eax
    mov edi, E1000_REG_RAH0
    call e1000_mmio_read32
    mov [rede_mac + 0], bl
    shr ebx, 8
    mov [rede_mac + 1], bl
    shr ebx, 8
    mov [rede_mac + 2], bl
    shr ebx, 8
    mov [rede_mac + 3], bl
    mov [rede_mac + 4], al
    shr eax, 8
    mov [rede_mac + 5], al

    ; Se MAC zerado, tenta EEPROM
    mov al, [rede_mac]
    or al, [rede_mac+1]
    or al, [rede_mac+2]
    or al, [rede_mac+3]
    or al, [rede_mac+4]
    or al, [rede_mac+5]
    cmp al, 0
    jne .mac_ok

    xor ecx, ecx
    call e1000_eerd_read
    jc .mac_fail
    mov [rede_mac + 0], al
    shr eax, 8
    mov [rede_mac + 1], al
    mov ecx, 1
    call e1000_eerd_read
    jc .mac_fail
    mov [rede_mac + 2], al
    shr eax, 8
    mov [rede_mac + 3], al
    mov ecx, 2
    call e1000_eerd_read
    jc .mac_fail
    mov [rede_mac + 4], al
    shr eax, 8
    mov [rede_mac + 5], al

.mac_fail:
    ; Se MAC ainda zerado, falha suave (não ativar)
    mov al, [rede_mac]
    or al, [rede_mac+1]
    or al, [rede_mac+2]
    or al, [rede_mac+3]
    or al, [rede_mac+4]
    or al, [rede_mac+5]
    cmp al, 0
    je .fail
.mac_ok:
    ; Programar MAC no RAL/RAH
    movzx eax, byte [rede_mac + 0]
    movzx ebx, byte [rede_mac + 1]
    shl ebx, 8
    or eax, ebx
    movzx ebx, byte [rede_mac + 2]
    shl ebx, 16
    or eax, ebx
    movzx ebx, byte [rede_mac + 3]
    shl ebx, 24
    or eax, ebx
    mov edi, E1000_REG_RAL0
    call e1000_mmio_write32
    movzx eax, byte [rede_mac + 4]
    movzx ebx, byte [rede_mac + 5]
    shl ebx, 8
    or eax, ebx
    or eax, (1 << 31)       ; AV
    mov edi, E1000_REG_RAH0
    call e1000_mmio_write32

    ; alocar RX descs (16 * 16 bytes) e TX descs
    mov rcx, 4096
    call memoria_alocar
    cmp rax, 0
    je .fail
    add rax, 0xFF
    and rax, 0xFFFFFFFFFFFFFF00
    mov [rede_rx_descs], rax
    mov rdi, rax
    mov rcx, 4096/8
    xor rax, rax
    rep stosq

    mov rcx, 4096
    call memoria_alocar
    cmp rax, 0
    je .fail
    add rax, 0xFF
    and rax, 0xFFFFFFFFFFFFFF00
    mov [rede_tx_descs], rax
    mov rdi, rax
    mov rcx, 4096/8
    xor rax, rax
    rep stosq

    mov rcx, 4096*4
    call memoria_alocar
    cmp rax, 0
    je .fail
    add rax, 0xFF
    and rax, 0xFFFFFFFFFFFFFF00
    mov [rede_rx_bufs], rax

    mov rcx, 4096*4
    call memoria_alocar
    cmp rax, 0
    je .fail
    add rax, 0xFF
    and rax, 0xFFFFFFFFFFFFFF00
    mov [rede_tx_bufs], rax

    ; configurar RX descriptors (8 descritores)
    mov r8, [rede_rx_descs]
    mov r9, [rede_rx_bufs]
    xor ecx, ecx
.rx_setup:
    cmp ecx, 8
    jae .rx_setup_done
    mov rax, r9
    mov [r8], rax           ; addr
    mov qword [r8 + 8], 0   ; status/len
    add r8, 16
    add r9, 2048
    inc ecx
    jmp .rx_setup
.rx_setup_done:

    ; configurar TX descriptors (8 descritores)
    mov r8, [rede_tx_descs]
    mov r9, [rede_tx_bufs]
    xor ecx, ecx
.tx_setup:
    cmp ecx, 8
    jae .tx_setup_done
    mov rax, r9
    mov [r8], rax
    mov qword [r8 + 8], 0
    add r8, 16
    add r9, 2048
    inc ecx
    jmp .tx_setup
.tx_setup_done:

    mov dword [rede_rx_cur], 0
    mov dword [rede_tx_cur], 0

    ; RDBAL/RDBAH/RDLEN/RDH/RDT
    mov rax, [rede_rx_descs]
    mov edi, E1000_REG_RDBAL
    mov eax, eax
    call e1000_mmio_write32
    mov rax, [rede_rx_descs]
    shr rax, 32
    mov edi, E1000_REG_RDBAH
    call e1000_mmio_write32
    mov edi, E1000_REG_RDLEN
    mov eax, 8 * 16
    call e1000_mmio_write32
    mov edi, E1000_REG_RDH
    xor eax, eax
    call e1000_mmio_write32
    mov edi, E1000_REG_RDT
    mov eax, 7
    call e1000_mmio_write32

    ; RCTL enable
    mov edi, E1000_REG_RCTL
    mov eax, E1000_RCTL_EN | E1000_RCTL_BAM | E1000_RCTL_SECRC
    call e1000_mmio_write32

    ; TDBAL/TDBAH/TDLEN/TDH/TDT
    mov rax, [rede_tx_descs]
    mov edi, E1000_REG_TDBAL
    mov eax, eax
    call e1000_mmio_write32
    mov rax, [rede_tx_descs]
    shr rax, 32
    mov edi, E1000_REG_TDBAH
    call e1000_mmio_write32
    mov edi, E1000_REG_TDLEN
    mov eax, 8 * 16
    call e1000_mmio_write32
    mov edi, E1000_REG_TDH
    xor eax, eax
    call e1000_mmio_write32
    mov edi, E1000_REG_TDT
    xor eax, eax
    call e1000_mmio_write32

    ; TCTL enable
    mov edi, E1000_REG_TCTL
    mov eax, E1000_TCTL_EN | E1000_TCTL_PSP | (0x10 << 4) | (0x40 << 12)
    call e1000_mmio_write32

    ; atualizar status do link
    mov edi, E1000_REG_STATUS
    call e1000_mmio_read32
    test eax, E1000_STATUS_LU
    setne al
    mov [rede_status_link], al

    mov dword [rede_rx_count], 0
    mov dword [rede_tx_count], 0

    clc
    jmp .out
.fail:
    stc
.out:
    pop r13
    pop r12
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
; rede_obter_info
; RBX=ptr buffer (texto simples), RCX=tam
; Retorna RAX=bytes
; ------------------------------------------------------------
rede_obter_info:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    mov rdi, rbx
    xor r8, r8
    mov r9, rcx
    mov rsi, msg_rede_info
    call .app
    cmp byte [rede_presente], 1
    jne .nao
    mov rsi, msg_rede_sim
    call .app
    cmp byte [rede_driver], 1
    jne .drv_done
    mov rsi, msg_rede_drv_e1000
    call .app
.drv_done:
    ; link
    mov rsi, msg_rede_link
    call .app
    cmp byte [rede_presente], 1
    jne .link_down
    cmp qword [rede_mmio], 0
    je .link_down
    push rdi
    mov edi, E1000_REG_STATUS
    call e1000_mmio_read32
    pop rdi
    test eax, E1000_STATUS_LU
    jz .link_down
    mov byte [rede_status_link], 1
    mov rsi, msg_rede_up
    call .app
    jmp .link_done
.link_down:
    mov byte [rede_status_link], 0
    mov rsi, msg_rede_down
    call .app
.link_done:
    mov rsi, msg_rede_mac_lbl
    call .app
    ; MAC hex simples
    xor ecx, ecx
.mac:
    cmp ecx, 6
    jae .mac_done
    mov al, [rede_mac + rcx]
    call .hex
    cmp ecx, 5
    je .no_sep
    mov al, ':'
    call .ch
.no_sep:
    inc ecx
    jmp .mac
.mac_done:
    mov al, 10
    call .ch

    ; contadores RX/TX
    mov rsi, msg_rede_rx
    call .app
    mov eax, [rede_rx_count]
    call .dec32
    mov rsi, msg_rede_tx
    call .app
    mov eax, [rede_tx_count]
    call .dec32
    mov al, 10
    call .ch
    jmp .done
.nao:
    mov rsi, msg_rede_nao
    call .app
.done:
    mov rax, r8
    pop r10
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret
.app:
    push rax
.a:
    cmp r8, r9
    jae .ad
    lodsb
    cmp al, 0
    je .ad
    mov [rdi], al
    inc rdi
    inc r8
    jmp .a
.ad:
    pop rax
    ret
.ch:
    cmp r8, r9
    jae .cr
    mov [rdi], al
    inc rdi
    inc r8
.cr:
    ret
.hex:
    push rax
    push rbx
    mov bl, al
    shr al, 4
    and al, 0xF
    cmp al, 9
    jbe .h1
    add al, 7
.h1:
    add al, '0'
    call .ch
    mov al, bl
    and al, 0xF
    cmp al, 9
    jbe .h2
    add al, 7
.h2:
    add al, '0'
    call .ch
    pop rbx
    pop rax
    ret
.dec32:
    ; EAX = valor
    push rax
    push rbx
    push rcx
    push rdx
    push r10
    mov ebx, 10
    xor ecx, ecx
    cmp eax, 0
    jne .dloop
    mov al, '0'
    call .ch
    jmp .dout
.dloop:
    xor edx, edx
    div ebx
    push rdx
    inc ecx
    cmp eax, 0
    jne .dloop
.dprint:
    pop rdx
    mov al, dl
    add al, '0'
    call .ch
    loop .dprint
.dout:
    pop r10
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

msg_rede_info:    db 'Rede (MailOS): ', 0
msg_rede_sim:     db 'ativa', 10, 0
msg_rede_nao:     db 'nenhum driver ativo', 10, 0
msg_rede_drv_e1000: db ' Driver: e1000', 10, 0
msg_rede_mac_lbl: db ' MAC: ', 0
msg_rede_link:    db ' Link: ', 0
msg_rede_up:      db 'UP', 0
msg_rede_down:    db 'DOWN', 0
msg_rede_rx:      db ' RX: ', 0
msg_rede_tx:      db ' TX: ', 0

; ------------------------------------------------------------
; rede_enviar_frame
; RSI=buffer, RCX=tamanho
; RAX=0 ok
; ------------------------------------------------------------
rede_enviar_frame:
    cmp byte [rede_presente], 1
    jne .nao
    cmp byte [rede_driver], 1
    jne .nao
    jmp rede_e1000_enviar_frame
.nao:
    mov rax, 0xFFFFFFFFFFFFFFFF
    ret

; ------------------------------------------------------------
; rede_receber_frame
; RDI=buffer, RCX=max
; RAX=tamanho recebido (0 se nenhum)
; ------------------------------------------------------------
rede_receber_frame:
    cmp byte [rede_presente], 1
    jne .nao
    cmp byte [rede_driver], 1
    jne .nao
    jmp rede_e1000_receber_frame
.nao:
    xor rax, rax
    ret

; ------------------------------------------------------------
; e1000 TX
; RSI=buffer, RCX=tamanho
; ------------------------------------------------------------
rede_e1000_enviar_frame:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11

    cmp rcx, 0
    je .fail
    cmp rcx, 1518
    jbe .len_ok
    mov rcx, 1518
.len_ok:
    mov r8, rcx             ; len

    mov eax, [rede_tx_cur]
    mov ebx, eax
    imul ebx, 16
    mov r9, [rede_tx_descs]
    add r9, rbx             ; desc

    ; copiar para tx buffer
    mov eax, [rede_tx_cur]
    mov edx, 2048
    imul eax, edx
    mov r10, [rede_tx_bufs]
    add r10, rax
    mov rdi, r10
    ; rsi já é origem
    mov rcx, r8
    rep movsb

    ; configurar descritor
    mov rax, r10
    mov [r9 + 0], rax       ; addr
    mov [r9 + 8], r8w  ; length
    mov byte [r9 + 10], 0   ; cso
    mov byte [r9 + 11], 0x0B ; cmd EOP|IFCS|RS
    mov byte [r9 + 12], 0   ; status
    mov byte [r9 + 13], 0   ; css
    mov word [r9 + 14], 0   ; special

    ; avançar TDT
    mov eax, [rede_tx_cur]
    inc eax
    and eax, 7
    mov [rede_tx_cur], eax
    mov edi, E1000_REG_TDT
    call e1000_mmio_write32

    ; esperar DD
    mov rcx, 100000
.wait:
    mov al, [r9 + 12]
    test al, 1
    jnz .ok
    pause
    loop .wait
    jmp .fail
.ok:
    inc dword [rede_tx_count]
    xor rax, rax
    jmp .out
.fail:
    mov rax, 0xFFFFFFFFFFFFFFFF
.out:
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

; ------------------------------------------------------------
; e1000 RX
; RDI=buffer, RCX=max
; RAX=len ou 0
; ------------------------------------------------------------
rede_e1000_receber_frame:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11

    mov r10, rdi            ; destino
    mov r11, rcx            ; max

    mov eax, [rede_rx_cur]
    mov ebx, eax
    imul ebx, 16
    mov r9, [rede_rx_descs]
    add r9, rbx

    mov al, [r9 + 12]       ; status
    test al, 1              ; DD
    jz .none

    movzx r8d, word [r9 + 8] ; length
    cmp r8, r11
    jbe .copy_len
    mov r8, r11
.copy_len:
    ; copiar
    mov eax, [rede_rx_cur]
    mov edx, 2048
    imul eax, edx
    mov rsi, [rede_rx_bufs]
    add rsi, rax
    mov rdi, r10
    mov rcx, r8
    rep movsb

    ; limpar desc status e devolver para hardware (RDT = cur)
    mov byte [r9 + 12], 0
    mov word [r9 + 8], 0

    mov eax, [rede_rx_cur]
    mov edi, E1000_REG_RDT
    call e1000_mmio_write32

    ; avançar cur
    mov eax, [rede_rx_cur]
    inc eax
    and eax, 7
    mov [rede_rx_cur], eax

    inc dword [rede_rx_count]
    mov rax, r8
    jmp .out
.none:
    xor rax, rax
.out:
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


; ------------------------------------------------------------
; Origem de pacotes (futuro)
; ------------------------------------------------------------
pacotes_origem_url:
    db 'https://github.com/mai22sus/Mailos/releases', 0
pacotes_origem_url_fim:

; rede_obter_origem_pacotes
; RBX=buffer, RCX=tam -> RAX=bytes copiados
rede_obter_origem_pacotes:
    push rbx
    push rcx
    push rsi
    push rdi
    push r8
    mov rdi, rbx
    xor r8, r8
    mov rsi, pacotes_origem_url
.copia:
    cmp r8, rcx
    jae .fim
    lodsb
    cmp al, 0
    je .fim
    mov [rdi], al
    inc rdi
    inc r8
    jmp .copia
.fim:
    mov rax, r8
    pop r8
    pop rdi
    pop rsi
    pop rcx
    pop rbx
    ret
