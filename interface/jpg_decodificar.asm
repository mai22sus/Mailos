; ============================================================
; MailOS - Decodificador JPEG (baseline) - orquestrador/API
; 100% Assembly NASM x86_64
; API:
;   jpg_carregar_e_mostrar_logo - carrega imagens/logo.jpg da ISO e exibe
;   jpg_decodificar_para_framebuffer - decodifica JPEG em buffer para o framebuffer
; Entrada JPG: RSI=ponteiro para dados JPEG, RCX=tamanho
; ============================================================

JPG_MAX_LARGURA equ 2048
JPG_MAX_ALTURA  equ 2048
JPG_MAX_COMPONENTES equ 3

; Buffers fixos (dentro da região 4MB-6MB, mapeada para usuário)
JPG_ARQUIVO_BUF      equ 0x00500000
JPG_ARQUIVO_MAX      equ 262144
JPG_WORK_BUF         equ 0x00540000

; Estado do decodificador
jpg_ptr:        dq 0
jpg_fim:        dq 0
jpg_tamanho:    dq 0
jpg_erro:       dd 0

jpg_largura:    dd 0
jpg_altura:     dd 0
jpg_componentes: dd 0
jpg_restart_interval: dd 0
jpg_mcus_x:     dd 0
jpg_mcus_y:     dd 0
jpg_mcu_largura: dd 0
jpg_mcu_altura:  dd 0
jpg_precisao:   dd 0

; Bit reader
jpg_bit_buffer: dd 0
jpg_bits_restantes: dd 0

; Componentes (até 3): id, h_samp, v_samp, tq, td_dc, ta_ac
; layout por componente: 16 bytes
; +0 id (db) +1 h +2 v +3 tq +4 td +5 ta +6 pad +7 pad +8 h_blocks +12 v_blocks
jpg_comp: times (JPG_MAX_COMPONENTES*16) db 0

; Tabelas de quantização (4 tabelas * 64 bytes)
jpg_qt: times (4*64) db 0
jpg_qt_presente: times 4 db 0

; Tabelas Huffman (4 DC + 4 AC)
; Para cada tabela: counts[16], symbols[256], mincode[16], maxcode[16], valptr[16]
; Simplificamos com uma estrutura por tabela: 16+256+16*2+16*2+16*2 = 368 bytes
; Estrutura: counts(16) + symbols(256) + mincode(16 dw) + maxcode(16 dw) + valptr(16 dw) = 368
JPG_HT_TAM equ 512
jpg_ht_dc: times (4*JPG_HT_TAM) db 0
jpg_ht_ac: times (4*JPG_HT_TAM) db 0
jpg_ht_dc_presente: times 4 db 0
jpg_ht_ac_presente: times 4 db 0

; Bloco de coeficientes e workspace
jpg_bloco_coef: times 64 dd 0
jpg_bloco_tmp:  times 64 dd 0
jpg_idct_tmp:   times 64 dd 0
jpg_mcu_rgb:    times (256*256*3) db 0 ; não usado para imagens grandes; render direto

; Preditores DC por componente
jpg_pred_dc: times 4 dd 0

; Info do arquivo carregado
jpg_arquivo_tamanho: dq 0
jpg_debug_stage: dd 0

; Struct para syscall SYS_CARREGAR_ARQUIVO
align 8
jpg_sysc_struct:
    dq 0 ; dir_ptr
    dd 0 ; dir_len
    dd 0
    dq 0 ; file_ptr
    dd 0 ; file_len
    dd 0
    dq 0 ; dest
    dd 0 ; max
    dd 0

jpg_dir_imagens: db 'IMAGENS'
jpg_dir_imagens_len: equ $ - jpg_dir_imagens
jpg_nome_logo: db 'LOGO.JPG;1'
jpg_nome_logo_len: equ $ - jpg_nome_logo

jpg_msg_carregando: db 'Carregando logo...',0
jpg_msg_erro: db 'Erro ao decodificar JPG.',0
jpg_msg_nao_suportado: db 'JPG nao suportado.',0

; ------------------------------------------------------------
; jpg_delay_3s
; Delay aproximado de 3 segundos (busy loop + hlt)
; ------------------------------------------------------------
jpg_delay_3s:
    push rax
    push rcx
    push rdx

    ; Delay aproximado (~3s em QEMU/CPU moderna). Busy loop simples.
    mov rcx, 120000000
.delay:
    pause
    dec rcx
    jnz .delay

    pop rdx
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; jpg_carregar_e_mostrar_logo
; Carrega /imagens/logo.jpg da ISO e desenha no framebuffer.
; Retorna: RAX=0 ok, 1 erro
; ------------------------------------------------------------
jpg_carregar_e_mostrar_logo:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8

    ; Montar struct syscall
    lea rax, [jpg_dir_imagens]
    mov [jpg_sysc_struct + 0], rax
    mov dword [jpg_sysc_struct + 8], jpg_dir_imagens_len
    lea rax, [jpg_nome_logo]
    mov [jpg_sysc_struct + 16], rax
    mov dword [jpg_sysc_struct + 24], jpg_nome_logo_len
    mov qword [jpg_sysc_struct + 32], JPG_ARQUIVO_BUF
    mov dword [jpg_sysc_struct + 40], JPG_ARQUIVO_MAX

    mov rbx, jpg_sysc_struct
    mov rax, SYS_CARREGAR_ARQUIVO
    int 0x80
    cmp rax, 0
    je .erro_load

    mov [jpg_arquivo_tamanho], rax

    ; Decodificar e desenhar
    mov rsi, JPG_ARQUIVO_BUF
    mov rcx, [jpg_arquivo_tamanho]
    call jpg_decodificar_para_framebuffer
    cmp rax, 0
    jne .erro_decode

    xor rax, rax
    jmp .fim
.erro_load:
    mov rax, 1
    jmp .fim
.erro_decode:
    mov rax, 2
.fim:
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; jpg_erro_definir
; ------------------------------------------------------------
jpg_erro_definir:
    mov [jpg_erro], eax
    ret

; ------------------------------------------------------------
; jpg_decodificar_para_framebuffer
; Entrada: RSI = dados JPEG, RCX = tamanho
; Saída: RAX=0 ok, !=0 erro
; ------------------------------------------------------------
jpg_decodificar_para_framebuffer:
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
    push r14
    push r15

    call jpg_resetar_estado
    mov dword [0x005FF000], 1

    mov [jpg_ptr], rsi
    mov [jpg_tamanho], rcx
    mov rax, rsi
    add rax, rcx
    mov [jpg_fim], rax
    mov [0x005FF050], rsi
    mov [0x005FF058], rcx
    movzx eax, byte [rsi]
    mov [0x005FF060], eax
    movzx eax, byte [rsi+1]
    mov [0x005FF064], eax

    ; SOI
    mov dword [0x005FF000], 2
    call jpg_ler_byte
    jc .erro
    cmp al, 0xFF
    jne .erro_formato
    call jpg_ler_byte
    jc .erro
    cmp al, 0xD8
    jne .erro_formato
    mov dword [0x005FF000], 3

.loop_marcadores:
    ; pular 0xFF de preenchimento
.skip_ff:
    call jpg_ler_byte
    jc .fim_ok_maybe
    cmp al, 0xFF
    je .skip_ff

    movzx r12d, al          ; marcador
    mov [0x005FF040], r12d
    add dword [0x005FF044], 1

    cmp r12d, 0xD9
    je .fim_ok
    cmp r12d, 0xD8
    je .loop_marcadores

    ; marcadores sem payload
    cmp r12d, 0xD0
    jb .tem_tamanho
    cmp r12d, 0xD7
    jbe .loop_marcadores
    cmp r12d, 0x01
    je .loop_marcadores

.tem_tamanho:
    call jpg_ler_word
    jc .erro
    movzx r13d, ax          ; tamanho do segmento (inclui os 2 bytes)
    cmp r13d, 2
    jb .erro_formato
    sub r13d, 2             ; payload

    cmp r12d, 0xDB
    je .marcador_dqt
    cmp r12d, 0xC4
    je .marcador_dht
    cmp r12d, 0xC0
    je .marcador_sof0
    cmp r12d, 0xDD
    je .marcador_dri
    cmp r12d, 0xDA
    je .marcador_sos

    ; APPn / COM / outros: ignorar
    mov ecx, r13d
    call jpg_avancar
    jmp .loop_marcadores

.marcador_dqt:
    ; pode conter múltiplas tabelas
    mov r14d, r13d
.dqt_loop:
    cmp r14d, 0
    jle .loop_marcadores
    call jpg_ler_byte
    jc .erro
    dec r14d
    movzx ebx, al
    mov ecx, ebx
    and ecx, 0x0F           ; id
    shr ebx, 4              ; precisao (0=8bit)
    cmp ebx, 0
    jne .erro_nao_suportado
    cmp ecx, 3
    ja .erro_formato
    ; copiar 64 bytes
    mov [jpg_qt_presente + rcx], byte 1
    mov eax, ecx
    shl eax, 6
    lea rdi, [jpg_qt + rax]
    mov edx, 64
.dqt_copy:
    cmp edx, 0
    je .dqt_next
    call jpg_ler_byte
    jc .erro
    mov [rdi], al
    inc rdi
    dec edx
    dec r14d
    jmp .dqt_copy
.dqt_next:
    jmp .dqt_loop

.marcador_dri:
    cmp r13d, 2
    jne .pular_segmento
    call jpg_ler_word
    jc .erro
    movzx eax, ax
    mov [jpg_restart_interval], eax
    jmp .loop_marcadores

.marcador_dht:
    mov r14d, r13d
.dht_loop:
    cmp r14d, 0
    jle .loop_marcadores
    call jpg_ler_byte
    jc .erro
    dec r14d
    movzx ebx, al
    mov ecx, ebx
    and ecx, 0x0F           ; id
    shr ebx, 4              ; tipo: 0=DC,1=AC
    cmp ecx, 3
    ja .erro_formato

    ; selecionar base da tabela
    cmp ebx, 0
    je .dht_dc
    cmp ebx, 1
    je .dht_ac
    jmp .erro_formato
.dht_dc:
    mov eax, ecx
    shl eax, 9
    lea rdi, [jpg_ht_dc + rax]
    mov [jpg_ht_dc_presente + rcx], byte 1
    jmp .dht_base_ok
.dht_ac:
    mov eax, ecx
    shl eax, 9
    lea rdi, [jpg_ht_ac + rax]
    mov [jpg_ht_ac_presente + rcx], byte 1
.dht_base_ok:
    push rdi
    ; ler counts[16]
    xor edx, edx
    xor r8d, r8d            ; total symbols
.dht_counts:
    cmp edx, 16
    jae .dht_counts_done
    call jpg_ler_byte
    jc .erro_pop
    mov [rdi + rdx], al
    movzx eax, al
    add r8d, eax
    inc edx
    dec r14d
    jmp .dht_counts
.dht_counts_done:
    ; validar total
    cmp r8d, 256
    ja .erro_pop
    ; ler symbols
    xor edx, edx
.dht_syms:
    cmp edx, r8d
    jae .dht_build
    call jpg_ler_byte
    jc .erro_pop
    mov [rdi + 16 + rdx], al
    inc edx
    dec r14d
    jmp .dht_syms
.dht_build:
    mov rbx, rdi
    call jpg_huffman_construir
    pop rdi
    jmp .dht_loop

.erro_pop:
    pop rdi
    jmp .erro

.marcador_sof0:
    ; precisão
    call jpg_ler_byte
    jc .erro
    movzx eax, al
    mov [jpg_precisao], eax
    cmp eax, 8
    jne .erro_nao_suportado

    call jpg_ler_word
    jc .erro
    movzx eax, ax
    mov [jpg_altura], eax
    mov [0x005FF030], eax
    call jpg_ler_word
    jc .erro
    movzx eax, ax
    mov [jpg_largura], eax
    mov [0x005FF034], eax

    call jpg_ler_byte
    jc .erro
    movzx eax, al
    mov [jpg_componentes], eax
    cmp eax, 1
    jb .erro_formato
    cmp eax, JPG_MAX_COMPONENTES
    ja .erro_nao_suportado

    ; validar dimensões
    mov eax, [jpg_largura]
    cmp eax, 0
    je .erro_formato
    cmp eax, JPG_MAX_LARGURA
    ja .erro_nao_suportado
    mov eax, [jpg_altura]
    cmp eax, 0
    je .erro_formato
    cmp eax, JPG_MAX_ALTURA
    ja .erro_nao_suportado

    ; ler componentes
    xor ecx, ecx
.sof_comp:
    cmp ecx, [jpg_componentes]
    jae .sof_calc
    push rcx
    call jpg_ler_byte
    jc .erro_pop2
    movzx edx, al           ; id
    call jpg_ler_byte
    jc .erro_pop2
    movzx ebx, al           ; sampling
    call jpg_ler_byte
    jc .erro_pop2
    movzx r8d, al           ; tq
    pop rcx

    ; guardar
    mov rdi, rcx
    shl rdi, 4
    lea rdi, [jpg_comp + rdi]
    mov [rdi + 0], dl
    mov eax, ebx
    shr eax, 4
    and eax, 0x0F
    mov [rdi + 1], al       ; h_samp
    mov eax, ebx
    and eax, 0x0F
    mov [rdi + 2], al       ; v_samp
    mov [rdi + 3], r8b      ; tq
    mov byte [rdi + 4], 0
    mov byte [rdi + 5], 0
    cmp byte [rdi + 1], 0
    je .erro_formato
    cmp byte [rdi + 2], 0
    je .erro_formato
    cmp byte [rdi + 1], 2
    ja .erro_nao_suportado
    cmp byte [rdi + 2], 2
    ja .erro_nao_suportado
    inc ecx
    jmp .sof_comp

.erro_pop2:
    pop rcx
    jmp .erro

.sof_calc:
    ; calcular MCU
    movzx eax, byte [jpg_comp + 1]   ; h_samp comp0
    movzx ebx, byte [jpg_comp + 2]   ; v_samp comp0
    ; se só 1 componente, tratar como 1x1
    cmp dword [jpg_componentes], 1
    je .sof_single
    ; usar max h/v entre componentes
    xor ecx, ecx
    mov eax, 1
    mov ebx, 1
.sof_max:
    cmp ecx, [jpg_componentes]
    jae .sof_have
    mov rdi, rcx
    shl rdi, 4
    movzx edx, byte [jpg_comp + rdi + 1]
    cmp edx, eax
    jbe .sof_max2
    mov eax, edx
.sof_max2:
    movzx edx, byte [jpg_comp + rdi + 2]
    cmp edx, ebx
    jbe .sof_max3
    mov ebx, edx
.sof_max3:
    inc ecx
    jmp .sof_max
.sof_have:
    jmp .sof_mcu
.sof_single:
    mov eax, 1
    mov ebx, 1
.sof_mcu:
    shl eax, 3
    shl ebx, 3
    mov [jpg_mcu_largura], eax
    mov [jpg_mcu_altura], ebx

    ; mcus_x/y
    mov eax, [jpg_largura]
    add eax, [jpg_mcu_largura]
    dec eax
    xor edx, edx
    div dword [jpg_mcu_largura]
    mov [jpg_mcus_x], eax

    mov eax, [jpg_altura]
    add eax, [jpg_mcu_altura]
    dec eax
    xor edx, edx
    div dword [jpg_mcu_altura]
    mov [jpg_mcus_y], eax
    mov eax, [jpg_mcus_x]
    mov [0x005FF038], eax
    mov eax, [jpg_mcus_y]
    mov [0x005FF03C], eax
    jmp .loop_marcadores

.pular_segmento:
    mov ecx, r13d
    call jpg_avancar
    jmp .loop_marcadores

.marcador_sos:
    ; SOS: número de componentes no scan
    call jpg_ler_byte
    jc .erro
    movzx r8d, al           ; Ns
    cmp r8d, 1
    jb .erro_formato
    cmp r8d, [jpg_componentes]
    ja .erro_formato

    ; ler seletores de tabela por componente
    xor ecx, ecx
.sos_comp:
    cmp ecx, r8d
    jae .sos_header2
    push rcx
    push r8
    call jpg_ler_byte
    jc .erro_pop3
    movzx edx, al           ; Cs (id componente)
    call jpg_ler_byte
    jc .erro_pop3
    movzx ebx, al           ; TdTa
    pop r8
    pop rcx

    ; achar componente pelo id
    push rcx
    push r8
    xor r9d, r9d
.sos_find:
    cmp r9d, [jpg_componentes]
    jae .sos_find_done
    mov rdi, r9
    shl rdi, 4
    movzx eax, byte [jpg_comp + rdi + 0]
    cmp eax, edx
    je .sos_found
    inc r9d
    jmp .sos_find
.sos_found:
    mov eax, ebx
    shr eax, 4
    and eax, 0x0F
    mov [jpg_comp + rdi + 4], al    ; td
    mov eax, ebx
    and eax, 0x0F
    mov [jpg_comp + rdi + 5], al    ; ta
.sos_find_done:
    pop r8
    pop rcx
    inc ecx
    jmp .sos_comp

.erro_pop3:
    pop r8
    pop rcx
    jmp .erro

.sos_header2:
    ; Ss, Se, AhAl
    call jpg_ler_byte
    jc .erro
    movzx r9d, al           ; Ss
    call jpg_ler_byte
    jc .erro
    movzx r10d, al          ; Se
    call jpg_ler_byte
    jc .erro
    movzx r11d, al          ; AhAl
    cmp r9d, 0
    jne .erro_nao_suportado
    cmp r10d, 63
    jne .erro_nao_suportado
    cmp r11d, 0
    jne .erro_nao_suportado

    ; decodificar scan
    mov dword [0x005FF000], 4
    call jpg_bitreader_reset
    mov dword [jpg_pred_dc], 0
    mov dword [jpg_pred_dc+4], 0
    mov dword [jpg_pred_dc+8], 0
    mov dword [jpg_pred_dc+12], 0

    ; calcular escala para caber inteira na tela
    mov dword [jpg_scale], 1
.calc_scale:
    mov eax, [jpg_largura]
    xor edx, edx
    div dword [jpg_scale]
    mov [jpg_draw_w], eax
    mov eax, [jpg_altura]
    xor edx, edx
    div dword [jpg_scale]
    mov [jpg_draw_h], eax
    mov eax, [jpg_draw_w]
    cmp eax, [fb_info + 12]
    ja .inc_scale
    mov eax, [jpg_draw_h]
    cmp eax, [fb_info + 16]
    jbe .scale_ok
.inc_scale:
    inc dword [jpg_scale]
    cmp dword [jpg_scale], 16
    jbe .calc_scale
    mov dword [jpg_scale], 16
    mov eax, [jpg_largura]
    shr eax, 4
    mov [jpg_draw_w], eax
    mov eax, [jpg_altura]
    shr eax, 4
    mov [jpg_draw_h], eax
.scale_ok:
    ; calcular offset de centralização (usando tamanho escalado)
    mov eax, [fb_info + 12]
    cmp eax, [jpg_draw_w]
    jbe .ox_zero
    sub eax, [jpg_draw_w]
    shr eax, 1
    jmp .ox_ok
.ox_zero:
    xor eax, eax
.ox_ok:
    mov [jpg_img_offset_x], eax
    mov eax, [fb_info + 16]
    cmp eax, [jpg_draw_h]
    jbe .oy_zero
    sub eax, [jpg_draw_h]
    shr eax, 1
    jmp .oy_ok
.oy_zero:
    xor eax, eax
.oy_ok:
    mov [jpg_img_offset_y], eax

    ; loop MCUs
    xor r12d, r12d          ; mcu_y
.mcu_y:
    cmp r12d, [jpg_mcus_y]
    jae .fim_ok
    xor r13d, r13d          ; mcu_x
.mcu_x:
    cmp r13d, [jpg_mcus_x]
    jae .next_mcu_y

    ; posição MCU em pixels
    mov eax, r13d
    imul eax, [jpg_mcu_largura]
    mov [jpg_mcu_x_atual], eax
    mov eax, r12d
    imul eax, [jpg_mcu_altura]
    mov [jpg_mcu_y_atual], eax

    ; limpar buffers MCU
    push r12
    push r13
    call jpg_limpar_mcu_buffers

    ; decodificar componentes
    xor r14d, r14d          ; comp index
.comp_loop:
    cmp r14d, [jpg_componentes]
    jae .render_mcu

    mov rdi, r14
    shl rdi, 4
    lea r15, [jpg_comp + rdi]   ; r15 = comp ptr

    movzx r8d, byte [r15 + 2]   ; v_samp
    movzx r9d, byte [r15 + 1]   ; h_samp
    xor r10d, r10d              ; by
.block_y:
    cmp r10d, r8d
    jae .next_comp
    xor r11d, r11d              ; bx
.block_x:
    cmp r11d, r9d
    jae .next_block_y

    ; decodificar bloco em jpg_bloco_coef
    push r8
    push r9
    push r10
    push r11
    push r14
    push r15
    mov rdi, r15                ; comp ptr
    mov rbx, r14                ; comp index (para pred DC)
    call jpg_decodificar_bloco
    pop r15
    pop r14
    pop r11
    pop r10
    pop r9
    pop r8
    cmp dword [jpg_erro], 0
    jne .decode_erro

    ; dequant + idct
    push r8
    push r9
    push r10
    push r11
    push r14
    push r15

    movzx eax, byte [r15 + 3]   ; tq
    and eax, 3
    shl eax, 6
    lea rbx, [jpg_qt + rax]
    lea rdi, [jpg_bloco_coef]
    call jpg_dequantizar

    lea rsi, [jpg_bloco_coef]
    lea rdi, [jpg_idct_tmp]
    call jpg_idct

    ; armazenar bloco no buffer do componente (expandindo para tamanho MCU)
    pop r15
    pop r14
    pop r11
    pop r10
    pop r9
    pop r8

    push r8
    push r9
    push r10
    push r11
    mov rdi, r15
    mov eax, r14d
    mov ebx, r11d
    mov ecx, r10d
    call jpg_armazenar_bloco_mcu
    pop r11
    pop r10
    pop r9
    pop r8

    inc r11d
    jmp .block_x
.next_block_y:
    inc r10d
    jmp .block_y
.next_comp:
    inc r14d
    jmp .comp_loop

.render_mcu:
    mov dword [0x005FF000], 5
    call jpg_renderizar_mcu
    pop r13
    pop r12

    inc r13d
    jmp .mcu_x
.next_mcu_y:
    inc r12d
    jmp .mcu_y

.decode_erro:
    pop r13
    pop r12
    cmp dword [jpg_erro], 0xFF
    je .fim_ok
    jmp .erro

.fim_ok_maybe:
.fim_ok:
    mov dword [0x005FF000], 6
    xor rax, rax
    jmp .sair
 .erro_formato:
    mov dword [0x005FF000], 0xE2
    mov eax, 2
    jmp .sair_erro
.erro_nao_suportado:
    mov dword [0x005FF000], 0xE3
    mov eax, 3
    jmp .sair_erro
.erro:
    mov eax, [jpg_erro]
    cmp eax, 0
    jne .sair_erro
    mov eax, 1
.sair_erro:
    mov [jpg_erro], eax
.sair:
    mov eax, [jpg_erro]
    pop r15
    pop r14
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
    ret

; ------------------------------------------------------------
; jpg_limpar_mcu_buffers
; ------------------------------------------------------------
jpg_limpar_mcu_buffers:
    push rax
    push rcx
    push rdi
    xor eax, eax
    lea rdi, [jpg_mcu_y]
    mov rcx, 256/8
.l1: mov [rdi], rax
    add rdi, 8
    dec rcx
    jnz .l1
    lea rdi, [jpg_mcu_cb]
    mov rcx, 256/8
.l2: mov [rdi], rax
    add rdi, 8
    dec rcx
    jnz .l2
    lea rdi, [jpg_mcu_cr]
    mov rcx, 256/8
.l3: mov [rdi], rax
    add rdi, 8
    dec rcx
    jnz .l3
    ; inicializa Cb/Cr com 128
    lea rdi, [jpg_mcu_cb]
    mov rcx, 256
    mov al, 128
.m1: mov [rdi], al
    inc rdi
    dec rcx
    jnz .m1
    lea rdi, [jpg_mcu_cr]
    mov rcx, 256
.m2: mov [rdi], al
    inc rdi
    dec rcx
    jnz .m2
    pop rdi
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; jpg_decodificar_bloco
; Entrada: RDI = ptr componente, RBX = índice componente
; Saída: preenche jpg_bloco_coef (64 dd)
; ------------------------------------------------------------
jpg_decodificar_bloco:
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

    mov r10, rdi            ; comp ptr
    mov r11, rbx            ; comp index

    ; limpar bloco
    lea rdi, [jpg_bloco_coef]
    xor eax, eax
    mov ecx, 64
.clr:
    mov [rdi], eax
    add rdi, 4
    dec ecx
    jnz .clr

    ; DC
    movzx eax, byte [r10 + 4]   ; td
    and eax, 3
    imul eax, JPG_HT_TAM
    lea rbx, [jpg_ht_dc + rax]
    call jpg_huffman_decodificar
    jc .erro
    movzx ecx, al               ; tamanho categoria
    cmp ecx, 0
    je .dc_zero
    cmp ecx, 11
    ja .erro
    push rcx
    mov ecx, ecx
    call jpg_ler_bits
    pop rcx
    jc .erro
    ; estender sinal
    call jpg_receber_extender
    jmp .dc_ok
.dc_zero:
    xor eax, eax
.dc_ok:
    ; pred DC
    mov ecx, r11d
    add eax, [jpg_pred_dc + rcx*4]
    mov [jpg_pred_dc + rcx*4], eax
    mov [jpg_bloco_coef], eax

    ; AC
    movzx eax, byte [r10 + 5]   ; ta
    and eax, 3
    imul eax, JPG_HT_TAM
    lea r8, [jpg_ht_ac + rax]

    mov r9d, 1              ; k
.ac_loop:
    cmp r9d, 64
    jae .fim

    mov rbx, r8
    call jpg_huffman_decodificar
    jc .erro
    movzx ecx, al
    mov edx, ecx
    and edx, 0x0F           ; r (tamanho)
    shr ecx, 4              ; ssss (run)

    cmp edx, 0
    jne .ac_normal
    cmp ecx, 0x0F
    je .ac_zrl
    ; EOB (00)
    jmp .fim
.ac_zrl:
    add r9d, 16
    jmp .ac_loop

.ac_normal:
    add r9d, ecx            ; k += run
    cmp r9d, 64
    jae .erro

    push rdx
    mov ecx, edx
    call jpg_ler_bits
    pop rcx                 ; tamanho
    jc .erro
    call jpg_receber_extender
    ; colocar no coeficiente em ordem zigzag
    movzx edx, byte [jpg_zigzag + r9]
    mov [jpg_bloco_coef + rdx*4], eax
    inc r9d
    jmp .ac_loop

.erro:
    mov dword [jpg_erro], 4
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
; jpg_armazenar_bloco_mcu
; Entrada: RDI=comp ptr, EAX=comp index (0-based em frame), EBX=block_x, ECX=block_y
; Usa jpg_idct_tmp (8x8) e grava em jpg_mcu_y/cb/cr expandido ao tamanho do MCU
; ------------------------------------------------------------
jpg_armazenar_bloco_mcu:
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
    push r14
    push r15

    mov r12d, eax           ; comp index
    mov r13d, ebx           ; block_x
    mov r14d, ecx           ; block_y
    mov r15, rdi            ; comp ptr

    movzx r8d, byte [r15 + 1] ; h_samp
    movzx r9d, byte [r15 + 2] ; v_samp

    ; destino base
    cmp r12d, 0
    je .dest_y
    cmp r12d, 1
    je .dest_cb
    lea rdi, [jpg_mcu_cr]
    jmp .dest_ok
.dest_y:
    lea rdi, [jpg_mcu_y]
    jmp .dest_ok
.dest_cb:
    lea rdi, [jpg_mcu_cb]
.dest_ok:

    ; comp_width/height em amostras
    mov r10d, r8d
    shl r10d, 3             ; comp_width
    mov r11d, r9d
    shl r11d, 3             ; comp_height

    ; fatores de expansão
    mov eax, [jpg_mcu_largura]
    xor edx, edx
    div r10d
    mov [jpg_tmp_expand_x], eax
    mov eax, [jpg_mcu_altura]
    xor edx, edx
    div r11d
    mov [jpg_tmp_expand_y], eax

    xor esi, esi            ; sy 0..7
.sy:
    cmp esi, 8
    jae .fim
    xor ebx, ebx            ; sx 0..7
.sx:
    cmp ebx, 8
    jae .next_sy

    ; valor
    mov eax, esi
    shl eax, 3
    add eax, ebx
    movzx r8d, byte [jpg_idct_tmp + rax] ; valor

    ; base dst
    mov eax, r13d
    shl eax, 3
    add eax, ebx
    imul eax, [jpg_tmp_expand_x]
    mov r9d, eax            ; dst_x0

    mov eax, r14d
    shl eax, 3
    add eax, esi
    imul eax, [jpg_tmp_expand_y]
    mov r10d, eax           ; dst_y0

    ; preencher
    xor ecx, ecx            ; yy
.ey:
    cmp ecx, [jpg_tmp_expand_y]
    jae .sx_done
    xor edx, edx            ; xx
.ex:
    cmp edx, [jpg_tmp_expand_x]
    jae .ey_next
    mov eax, r10d
    add eax, ecx
    cmp eax, [jpg_mcu_altura]
    jae .next_ex
    mov r11d, r9d
    add r11d, edx
    cmp r11d, [jpg_mcu_largura]
    jae .next_ex
    imul eax, [jpg_mcu_largura]
    add eax, r11d
    mov [rdi + rax], r8b
.next_ex:
    inc edx
    jmp .ex
.ey_next:
    inc ecx
    jmp .ey
.sx_done:
    inc ebx
    jmp .sx
.next_sy:
    inc esi
    jmp .sy

.fim:
    pop r15
    pop r14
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
