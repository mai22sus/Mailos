; ============================================================
; MailOS - Pilha TCP/IP (base melhorada)
; Ethernet / ARP / IPv4 / ICMP / UDP / TCP (cliente mínimo)
; 100% Assembly
; ============================================================

; Configuração padrão (QEMU user networking)
tcpip_mac_local:      times 6 db 0
tcpip_ip_local:       db 10,0,2,15
tcpip_ip_gateway:     db 10,0,2,2
tcpip_ip_dns:         db 10,0,2,3
tcpip_mask:           db 255,255,255,0

tcpip_arp_cache_ip:   times 4*8 db 0
tcpip_arp_cache_mac:  times 6*8 db 0
tcpip_arp_cache_n:    dd 0

tcpip_rx_buf:         times 1600 db 0
tcpip_tx_buf:         times 1600 db 0
tcpip_tmp_buf:        times 1600 db 0

; TCP (conexão única mínima)
tcpip_tcp_estado:     db 0    ; 0=fechado 1=syn_enviado 2=estabelecido 3=fin_enviado
tcpip_tcp_seq:        dd 0x12340001
tcpip_tcp_ack:        dd 0
tcpip_tcp_port_local: dw 40000
tcpip_tcp_port_rem:   dw 0
tcpip_tcp_ip_rem:     dd 0
tcpip_tcp_rx_len:     dd 0
tcpip_tcp_rx_buf:     times 2048 db 0

msg_tcpip_init:       db 'MailOS Nucleo: inicializando pilha TCP/IP...', 10, 0
msg_tcpip_ok:         db 'MailOS Nucleo: TCP/IP pronto (ARP/IPv4/ICMP/UDP/TCP).', 10, 0

tcpip_inicializar:
    push rsi
    push rdi
    push rcx
    mov rsi, msg_tcpip_init
    call video_escrever_texto
    mov rsi, rede_mac
    mov rdi, tcpip_mac_local
    mov rcx, 6
.copia_mac:
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jnz .copia_mac
    mov dword [tcpip_arp_cache_n], 0
    mov byte [tcpip_tcp_estado], 0
    mov dword [tcpip_tcp_rx_len], 0
    mov rsi, msg_tcpip_ok
    call video_escrever_texto
    pop rcx
    pop rdi
    pop rsi
    ret

; ------------------------------------------------------------
; tcpip_checksum16
; RSI=ptr, RCX=tamanho -> AX=checksum
; ------------------------------------------------------------
tcpip_checksum16:
    push rbx
    push rcx
    push rdx
    push rsi
    xor eax, eax
    xor ebx, ebx
.sum:
    cmp rcx, 1
    jb .fim_sum
    movzx ebx, byte [rsi]
    shl ebx, 8
    mov bl, [rsi+1]
    add eax, ebx
    add rsi, 2
    sub rcx, 2
    jmp .sum
.fim_sum:
    cmp rcx, 0
    je .fold
    movzx ebx, byte [rsi]
    shl ebx, 8
    add eax, ebx
.fold:
    mov edx, eax
    shr edx, 16
    and eax, 0xFFFF
    add eax, edx
    mov edx, eax
    shr edx, 16
    add eax, edx
    not ax
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; tcpip_memcpy (RDI=dst, RSI=src, RCX=len)
; ------------------------------------------------------------
tcpip_memcpy:
    push rcx
    push rsi
    push rdi
    rep movsb
    pop rdi
    pop rsi
    pop rcx
    ret

; ------------------------------------------------------------
; tcpip_arp_guardar_cache
; RSI=ip ptr, RDI=mac ptr
; ------------------------------------------------------------
tcpip_arp_guardar_cache:
    push rax
    push rcx
    push rsi
    push rdi
    push r8
    mov ecx, [tcpip_arp_cache_n]
    cmp ecx, 8
    jb .tem_espaco
    xor ecx, ecx
.tem_espaco:
    mov eax, ecx
    shl eax, 2
    lea r8, [tcpip_arp_cache_ip + rax]
    mov eax, [rsi]
    mov [r8], eax
    mov eax, ecx
    imul eax, 6
    lea r8, [tcpip_arp_cache_mac + rax]
    mov al, [rdi]
    mov [r8], al
    mov al, [rdi+1]
    mov [r8+1], al
    mov al, [rdi+2]
    mov [r8+2], al
    mov al, [rdi+3]
    mov [r8+3], al
    mov al, [rdi+4]
    mov [r8+4], al
    mov al, [rdi+5]
    mov [r8+5], al
    mov ecx, [tcpip_arp_cache_n]
    cmp ecx, 8
    jae .fim
    inc ecx
    mov [tcpip_arp_cache_n], ecx
.fim:
    pop r8
    pop rdi
    pop rsi
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; tcpip_arp_resolver
; RSI=ptr IPv4 (4), RDI=dest MAC (6) -> CF=0 ok
; ------------------------------------------------------------
tcpip_arp_resolver:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    mov r8, rsi            ; ip alvo
    mov r9, rdi            ; mac destino

    ; cache
    mov ecx, [tcpip_arp_cache_n]
    xor edx, edx
.cache_find:
    cmp edx, ecx
    jae .miss
    mov eax, edx
    shl eax, 2
    lea rdi, [tcpip_arp_cache_ip + rax]
    mov eax, [rdi]
    cmp eax, [r8]
    jne .cache_next
    mov eax, edx
    imul eax, 6
    lea rsi, [tcpip_arp_cache_mac + rax]
    mov rdi, r9
    mov rcx, 6
    rep movsb
    clc
    jmp .out
.cache_next:
    inc edx
    jmp .cache_find

.miss:
    ; montar ARP request
    lea rdi, [tcpip_tx_buf]
    mov byte [rdi+0], 0xFF
    mov byte [rdi+1], 0xFF
    mov byte [rdi+2], 0xFF
    mov byte [rdi+3], 0xFF
    mov byte [rdi+4], 0xFF
    mov byte [rdi+5], 0xFF
    lea rsi, [tcpip_mac_local]
    lea rdi, [tcpip_tx_buf+6]
    mov rcx, 6
    rep movsb
    lea rdi, [tcpip_tx_buf]
    mov word [rdi+12], 0x0608
    mov word [rdi+14], 0x0100
    mov word [rdi+16], 0x0008
    mov byte [rdi+18], 6
    mov byte [rdi+19], 4
    mov word [rdi+20], 0x0100
    lea rsi, [tcpip_mac_local]
    lea rdi, [tcpip_tx_buf+22]
    mov rcx, 6
    rep movsb
    mov eax, [tcpip_ip_local]
    mov [tcpip_tx_buf+28], eax
    mov dword [tcpip_tx_buf+32], 0
    mov word [tcpip_tx_buf+36], 0
    mov eax, [r8]
    mov [tcpip_tx_buf+38], eax

    lea rsi, [tcpip_tx_buf]
    mov ecx, 42
    call rede_enviar_frame

    mov ebx, 300000
.wait:
    push rbx
    lea rdi, [tcpip_rx_buf]
    mov ecx, 1600
    call rede_receber_frame
    pop rbx
    cmp eax, 42
    jb .next_wait
    lea rsi, [tcpip_rx_buf]
    cmp word [rsi+12], 0x0608
    jne .next_wait
    cmp word [rsi+20], 0x0200
    jne .next_wait
    mov eax, [rsi+28]        ; spa
    cmp eax, [r8]
    jne .next_wait
    ; guardar cache
    lea rdi, [tcpip_rx_buf+6]
    mov rsi, r8
    call tcpip_arp_guardar_cache
    ; copiar mac
    lea rsi, [tcpip_rx_buf+6]
    mov rdi, r9
    mov rcx, 6
    rep movsb
    clc
    jmp .out
.next_wait:
    dec ebx
    jnz .wait
    stc
.out:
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
; tcpip_ipv4_enviar
; RSI=ip destino ptr (4), RDI=payload, RCX=tamanho, BL=proto
; CF=0 ok
; ------------------------------------------------------------
tcpip_ipv4_enviar:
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
    mov r8, rsi
    mov r9, rdi
    mov r10, rcx
    mov r11b, bl

    ; ARP para gateway (QEMU usernet)
    lea rsi, [tcpip_ip_gateway]
    lea rdi, [tcpip_tx_buf+32]
    call tcpip_arp_resolver
    jc .fail

    lea rdi, [tcpip_tx_buf]
    ; dst mac
    lea rsi, [tcpip_tx_buf+32]
    mov rcx, 6
    rep movsb
    ; src mac
    lea rdi, [tcpip_tx_buf+6]
    lea rsi, [tcpip_mac_local]
    mov rcx, 6
    rep movsb
    mov word [tcpip_tx_buf+12], 0x0008

    lea rbx, [tcpip_tx_buf+14]
    mov byte [rbx+0], 0x45
    mov byte [rbx+1], 0x00
    mov eax, r10d
    add eax, 20
    xchg al, ah
    mov [rbx+2], ax
    mov word [rbx+4], 0
    mov word [rbx+6], 0
    mov byte [rbx+8], 64
    mov al, r11b
    mov [rbx+9], al
    mov word [rbx+10], 0
    mov eax, [tcpip_ip_local]
    mov [rbx+12], eax
    mov eax, [r8]
    mov [rbx+16], eax

    mov rsi, rbx
    mov rcx, 20
    call tcpip_checksum16
    mov [rbx+10], ax

    lea rdi, [tcpip_tx_buf+34]
    mov rsi, r9
    mov rcx, r10
    rep movsb

    lea rsi, [tcpip_tx_buf]
    mov rcx, r10
    add rcx, 34
    call rede_enviar_frame
    clc
    jmp .out
.fail:
    stc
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
    pop rax
    ret

; ------------------------------------------------------------
; tcpip_udp_enviar
; RSI=ip_dest ptr, EDX=porta_dest, EBX=porta_src, RDI=payload, RCX=tamanho
; ------------------------------------------------------------
tcpip_udp_enviar:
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
    mov r8, rsi
    mov r9, rdi
    mov r10, rcx
    mov r11d, edx
    mov r12d, ebx

    lea rdi, [tcpip_tmp_buf]
    mov eax, r12d
    xchg al, ah
    mov [rdi+0], ax
    mov eax, r11d
    xchg al, ah
    mov [rdi+2], ax
    mov eax, r10d
    add eax, 8
    xchg al, ah
    mov [rdi+4], ax
    mov word [rdi+6], 0

    lea rdi, [tcpip_tmp_buf+8]
    mov rsi, r9
    mov rcx, r10
    rep movsb

    mov rsi, r8
    lea rdi, [tcpip_tmp_buf]
    mov rcx, r10
    add rcx, 8
    mov bl, 17
    call tcpip_ipv4_enviar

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
; tcpip_icmp_enviar_echo
; RSI=ip_dest ptr, BX=ident, DX=seq, RDI=payload, RCX=tamanho
; ------------------------------------------------------------
tcpip_icmp_enviar_echo:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    mov r8, rsi
    mov r9, rdi
    mov r10, rcx
    lea rdi, [tcpip_tmp_buf]
    mov byte [rdi+0], 8      ; echo request
    mov byte [rdi+1], 0
    mov word [rdi+2], 0
    mov ax, bx
    xchg al, ah
    mov [rdi+4], ax
    mov ax, dx
    xchg al, ah
    mov [rdi+6], ax
    lea rdi, [tcpip_tmp_buf+8]
    mov rsi, r9
    mov rcx, r10
    rep movsb
    ; checksum
    lea rsi, [tcpip_tmp_buf]
    mov rcx, r10
    add rcx, 8
    call tcpip_checksum16
    mov [tcpip_tmp_buf+2], ax
    ; send
    mov rsi, r8
    lea rdi, [tcpip_tmp_buf]
    mov rcx, r10
    add rcx, 8
    mov bl, 1
    call tcpip_ipv4_enviar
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
; tcpip_tcp_checksum
; RSI=ptr TCP segment, RCX=tamanho TCP, RDX=ip_dest ptr
; Retorna AX checksum
; ------------------------------------------------------------
tcpip_tcp_checksum:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    mov r8, rsi
    mov r9, rcx
    xor eax, eax
    xor ebx, ebx

    ; pseudo-header: src ip
    mov ebx, [tcpip_ip_local]
    mov edx, ebx
    shr edx, 16
    and ebx, 0xFFFF
    add eax, ebx
    add eax, edx
    ; dst ip
    mov rdi, [rsp + 16] ; rdx original (ip_dest ptr) - but we pushed; easier use r10 not available
    ; recover original rdx (ip_dest ptr) from stack position: we pushed rbx,rcx,rdx,rsi,rdi,r8,r9
    ; stack top is r9 ... bottom rbx, so rdx is at [rsp + 32]
    mov rdx, [rsp + 32]
    mov ebx, [rdx]
    mov edx, ebx
    shr edx, 16
    and ebx, 0xFFFF
    add eax, ebx
    add eax, edx
    ; zero + proto
    mov ebx, 6
    add eax, ebx
    ; tcp length
    mov ebx, r9d
    xchg bl, bh
    add eax, ebx

    ; TCP segment
    mov rsi, r8
    mov rcx, r9
.sum:
    cmp rcx, 1
    jb .odd
    movzx ebx, byte [rsi]
    shl ebx, 8
    mov bl, [rsi+1]
    add eax, ebx
    add rsi, 2
    sub rcx, 2
    jmp .sum
.odd:
    cmp rcx, 0
    je .fold
    movzx ebx, byte [rsi]
    shl ebx, 8
    add eax, ebx
.fold:
    mov edx, eax
    shr edx, 16
    and eax, 0xFFFF
    add eax, edx
    mov edx, eax
    shr edx, 16
    add eax, edx
    not ax

    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; tcpip_tcp_enviar_segmento
; RSI=ip_dest ptr, EDX=porta_dest, EBX=porta_src, CL=flags, R8=payload ptr, R9=payload len
; ------------------------------------------------------------
tcpip_tcp_enviar_segmento:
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
    mov r10, rsi      ; ip dest
    mov r11d, edx     ; dst port
    mov r12d, ebx     ; src port
    mov r13b, cl      ; flags
    ; r8 payload, r9 len

    lea rdi, [tcpip_tmp_buf]
    ; src port
    mov eax, r12d
    xchg al, ah
    mov [rdi+0], ax
    ; dst port
    mov eax, r11d
    xchg al, ah
    mov [rdi+2], ax
    ; seq
    mov eax, [tcpip_tcp_seq]
    bswap eax
    mov [rdi+4], eax
    ; ack
    mov eax, [tcpip_tcp_ack]
    bswap eax
    mov [rdi+8], eax
    ; data offset/reserved/flags
    mov byte [rdi+12], 0x50
    mov al, r13b
    mov [rdi+13], al
    ; window
    mov word [rdi+14], 0xFF7F
    ; checksum/urg
    mov word [rdi+16], 0
    mov word [rdi+18], 0

    ; payload copy
    mov rcx, r9
    cmp rcx, 0
    je .no_payload
    lea rdi, [tcpip_tmp_buf+20]
    mov rsi, r8
    rep movsb
.no_payload:
    ; checksum
    lea rsi, [tcpip_tmp_buf]
    mov rcx, r9
    add rcx, 20
    mov rdx, r10
    call tcpip_tcp_checksum
    mov [tcpip_tmp_buf+16], ax

    ; send ip
    mov rsi, r10
    lea rdi, [tcpip_tmp_buf]
    mov rcx, r9
    add rcx, 20
    mov bl, 6
    call tcpip_ipv4_enviar

    ; atualizar seq se SYN ou FIN ou payload
    mov al, r13b
    test al, 0x01 ; FIN
    jz .chk_syn
    inc dword [tcpip_tcp_seq]
.chk_syn:
    test al, 0x02 ; SYN
    jz .chk_data
    inc dword [tcpip_tcp_seq]
.chk_data:
    mov eax, r9d
    add [tcpip_tcp_seq], eax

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
; tcpip_tcp_conectar
; RSI=ip_dest ptr, EDX=porta_dest
; CF=0 ok
; ------------------------------------------------------------
tcpip_tcp_conectar:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10

    mov r10, rsi
    mov eax, [r10]
    mov [tcpip_tcp_ip_rem], eax
    mov [tcpip_tcp_port_rem], dx
    mov byte [tcpip_tcp_estado], 1
    mov dword [tcpip_tcp_rx_len], 0

    ; SYN
    mov rsi, r10
    mov ebx, 40000
    movzx edx, word [tcpip_tcp_port_rem]
    mov cl, 0x02
    xor r8d, r8d
    xor r9d, r9d
    call tcpip_tcp_enviar_segmento

    ; aguardar SYN-ACK (polling)
    mov ecx, 500000
.wait_synack:
    push rcx
    call tcpip_poll
    pop rcx
    cmp byte [tcpip_tcp_estado], 2
    je .ok
    dec ecx
    jnz .wait_synack
    stc
    jmp .out
.ok:
    clc
.out:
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
; tcpip_tcp_enviar
; RSI=payload, RCX=len
; ------------------------------------------------------------
tcpip_tcp_enviar:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    mov r8, rsi
    mov r9, rcx
    lea r10, [tcpip_tcp_ip_rem]
    mov rsi, r10
    mov ebx, 40000
    movzx edx, word [tcpip_tcp_port_rem]
    mov cl, 0x18 ; PSH+ACK
    call tcpip_tcp_enviar_segmento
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
; tcpip_tcp_fechar
; ------------------------------------------------------------
tcpip_tcp_fechar:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push r8
    push r9
    push r10
    cmp byte [tcpip_tcp_estado], 0
    je .out
    lea r10, [tcpip_tcp_ip_rem]
    mov rsi, r10
    mov ebx, 40000
    movzx edx, word [tcpip_tcp_port_rem]
    mov cl, 0x11 ; FIN+ACK
    xor r8d, r8d
    xor r9d, r9d
    call tcpip_tcp_enviar_segmento
    mov byte [tcpip_tcp_estado], 0
.out:
    pop r10
    pop r9
    pop r8
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; tcpip_poll - recebe e processa 1 frame
; ------------------------------------------------------------
tcpip_poll:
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

    lea rdi, [tcpip_rx_buf]
    mov ecx, 1600
    call rede_receber_frame
    cmp eax, 42
    jb .out
    mov r10d, eax            ; tamanho frame
    lea rsi, [tcpip_rx_buf]
    mov ax, [rsi+12]
    cmp ax, 0x0608
    je .arp
    cmp ax, 0x0008
    je .ip
    jmp .out

.arp:
    cmp word [rsi+20], 0x0100
    jne .arp_reply_check
    mov eax, [rsi+38]
    cmp eax, [tcpip_ip_local]
    jne .out
    ; reply ARP
    lea rdi, [tcpip_tx_buf]
    ; dst
    mov eax, [rsi+6]
    mov [rdi+0], eax
    mov ax, [rsi+10]
    mov [rdi+4], ax
    ; src
    lea rbx, [tcpip_mac_local]
    mov al, [rbx+0]
    mov [rdi+6], al
    mov al, [rbx+1]
    mov [rdi+7], al
    mov al, [rbx+2]
    mov [rdi+8], al
    mov al, [rbx+3]
    mov [rdi+9], al
    mov al, [rbx+4]
    mov [rdi+10], al
    mov al, [rbx+5]
    mov [rdi+11], al
    mov word [rdi+12], 0x0608
    mov word [rdi+14], 0x0100
    mov word [rdi+16], 0x0008
    mov byte [rdi+18], 6
    mov byte [rdi+19], 4
    mov word [rdi+20], 0x0200
    ; sha
    mov al, [tcpip_mac_local+0]
    mov [rdi+22], al
    mov al, [tcpip_mac_local+1]
    mov [rdi+23], al
    mov al, [tcpip_mac_local+2]
    mov [rdi+24], al
    mov al, [tcpip_mac_local+3]
    mov [rdi+25], al
    mov al, [tcpip_mac_local+4]
    mov [rdi+26], al
    mov al, [tcpip_mac_local+5]
    mov [rdi+27], al
    mov eax, [tcpip_ip_local]
    mov [rdi+28], eax
    lea rsi, [tcpip_rx_buf]
    mov eax, [rsi+22]
    mov [rdi+32], eax
    mov ax, [rsi+26]
    mov [rdi+36], ax
    mov eax, [rsi+28]
    mov [rdi+38], eax
    lea rsi, [tcpip_tx_buf]
    mov ecx, 42
    call rede_enviar_frame
    jmp .out
.arp_reply_check:
    ; guardar em cache se reply
    cmp word [rsi+20], 0x0200
    jne .out
    lea rdi, [tcpip_rx_buf+6]
    lea rsi, [tcpip_rx_buf+28]
    call tcpip_arp_guardar_cache
    jmp .out

.ip:
    lea rbx, [tcpip_rx_buf+14] ; ip hdr
    mov al, [rbx+9]
    cmp al, 1
    je .icmp
    cmp al, 6
    je .tcp
    jmp .out

.icmp:
    movzx ecx, byte [rbx+0]
    and ecx, 0x0F
    shl ecx, 2
    lea rdi, [rbx+rcx]
    cmp byte [rdi+0], 8
    jne .out
    ; echo reply
    mov byte [rdi+0], 0
    mov word [rdi+2], 0
    ; swap ips
    mov eax, [rbx+12]
    mov edx, [rbx+16]
    mov [rbx+12], edx
    mov [rbx+16], eax
    ; icmp checksum
    movzx eax, word [rbx+2]
    xchg al, ah
    movzx edx, byte [rbx+0]
    and edx, 0x0F
    shl edx, 2
    sub eax, edx
    ; eax = icmp len
    mov ecx, eax
    mov rsi, rdi
    call tcpip_checksum16
    mov [rdi+2], ax
    ; swap macs
    lea rsi, [tcpip_rx_buf]
    mov eax, [rsi+0]
    mov edx, [rsi+6]
    mov [rsi+0], edx
    mov [rsi+6], eax
    mov ax, [rsi+4]
    mov dx, [rsi+10]
    mov [rsi+4], dx
    mov [rsi+10], ax
    ; ip checksum
    mov word [rbx+10], 0
    mov rsi, rbx
    mov rcx, 20
    call tcpip_checksum16
    mov [rbx+10], ax
    lea rsi, [tcpip_rx_buf]
    mov ecx, r10d
    call rede_enviar_frame
    jmp .out

.tcp:
    ; parse TCP básico para conexão única
    movzx ecx, byte [rbx+0]
    and ecx, 0x0F
    shl ecx, 2            ; ip header len
    movzx eax, word [rbx+2]
    xchg al, ah
    mov edx, eax          ; total ip len
    sub edx, ecx          ; tcp len
    lea rdi, [rbx+rcx]    ; tcp hdr

    ; só trata nossa conexão
    mov eax, [tcpip_tcp_ip_rem]
    cmp eax, [rbx+12]
    jne .out
    mov ax, [rdi+0]
    xchg al, ah
    cmp ax, [tcpip_tcp_port_rem]
    jne .out
    mov ax, [rdi+2]
    xchg al, ah
    cmp ax, 40000
    jne .out

    ; flags
    mov r8b, [rdi+13]
    ; seq remoto
    mov eax, [rdi+4]
    bswap eax
    mov r9d, eax          ; remote seq

    ; data offset
    movzx eax, byte [rdi+12]
    shr eax, 4
    and eax, 0x0F
    shl eax, 2            ; tcp header len
    mov r11d, edx
    sub r11d, eax         ; payload len

    ; SYN-ACK
    cmp byte [tcpip_tcp_estado], 1
    jne .tcp_established
    mov al, r8b
    and al, 0x12
    cmp al, 0x12
    jne .out
    ; ack = remote seq + 1
    mov eax, r9d
    inc eax
    mov [tcpip_tcp_ack], eax
    ; enviar ACK
    mov byte [tcpip_tcp_estado], 2
    lea rsi, [tcpip_tcp_ip_rem]
    mov ebx, 40000
    movzx edx, word [tcpip_tcp_port_rem]
    mov cl, 0x10 ; ACK
    xor r8d, r8d
    xor r9d, r9d
    call tcpip_tcp_enviar_segmento
    jmp .out

.tcp_established:
    cmp byte [tcpip_tcp_estado], 2
    jne .out
    ; payload?
    cmp r11d, 0
    jle .tcp_fin_check
    ; atualizar ack += payload len
    mov eax, r9d
    add eax, r11d
    mov [tcpip_tcp_ack], eax
    ; copiar dados
    mov ecx, [tcpip_tcp_rx_len]
    mov edx, r11d
    add edx, ecx
    cmp edx, 2048
    ja .skip_copy
    ; src = tcp payload
    push rdi
    push rsi
    push rcx
    movzx eax, byte [rdi+12]
    shr eax, 4
    and eax, 0x0F
    shl eax, 2
    lea rsi, [rdi+rax]
    pop rcx
    lea rdi, [tcpip_tcp_rx_buf]
    add rdi, rcx
    mov ecx, r11d
    rep movsb
    pop rsi
    pop rdi
    add dword [tcpip_tcp_rx_len], r11d
.skip_copy:
    ; enviar ACK
    lea rsi, [tcpip_tcp_ip_rem]
    mov ebx, 40000
    movzx edx, word [tcpip_tcp_port_rem]
    mov cl, 0x10
    xor r8d, r8d
    xor r9d, r9d
    call tcpip_tcp_enviar_segmento
    jmp .tcp_fin_check

.tcp_fin_check:
    test r8b, 0x01
    jz .out
    ; FIN recebido
    mov eax, r9d
    inc eax
    mov [tcpip_tcp_ack], eax
    lea rsi, [tcpip_tcp_ip_rem]
    mov ebx, 40000
    movzx edx, word [tcpip_tcp_port_rem]
    mov cl, 0x10 ; ACK
    xor r8d, r8d
    xor r9d, r9d
    call tcpip_tcp_enviar_segmento
    mov byte [tcpip_tcp_estado], 0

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
    pop rax
    ret
