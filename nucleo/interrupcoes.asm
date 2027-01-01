; ============================================================
; Módulo de interrupções (IDT + PIC)
; ============================================================

; Portas PIC
PIC1_COMANDO equ 0x20
PIC1_DADOS   equ 0x21
PIC2_COMANDO equ 0xA0
PIC2_DADOS   equ 0xA1

align 16
idt_tabela:
    times 256 dq 0, 0   ; 256 entradas * 16 bytes

idt_descritor:
    dw (256 * 16) - 1
    dq idt_tabela

interrupcoes_inicializar:
    push rax
    push rcx
    push rdi
    push rsi

    ; Remapear PIC
    call pic_remapear

    ; Limpar IDT (já zerada, mas por segurança)
    ; Configurar handlers padrão
    mov rdi, 0
    mov rsi, isr_excecao_padrao
.configurar_excecoes:
    cmp rdi, 32
    jae .configurar_irqs
    mov rax, rsi
    mov rbx, rdi
    mov cl, 0x8E        ; presente, DPL=0, interrupt gate
    call idt_configurar_entrada
    inc rdi
    jmp .configurar_excecoes

.configurar_irqs:
    ; IRQ0..IRQ15 -> vetores 32..47
    mov rdi, 32
    mov rsi, isr_irq_padrao
.configurar_irqs_loop:
    cmp rdi, 48
    jae .configurar_teclado
    mov rax, rsi
    mov rbx, rdi
    mov cl, 0x8E
    call idt_configurar_entrada
    inc rdi
    jmp .configurar_irqs_loop

.configurar_teclado:
    ; IRQ0 (timer) = vetor 32
    mov rax, isr_irq0_timer
    mov rbx, 32
    mov cl, 0x8E
    call idt_configurar_entrada

    ; IRQ1 (teclado) = vetor 33
    mov rax, isr_irq1_teclado
    mov rbx, 33
    mov cl, 0x8E
    call idt_configurar_entrada

    ; IRQ12 (mouse PS/2) = vetor 44
    mov rax, isr_irq12_mouse
    mov rbx, 44
    mov cl, 0x8E
    call idt_configurar_entrada

    ; Syscall int 0x80 (vetor 0x80) - DPL=3 para permitir chamada do usuário
    mov rax, isr_syscall_80
    mov rbx, 0x80
    mov cl, 0xEE        ; presente, DPL=3, interrupt gate
    call idt_configurar_entrada

    ; Carregar IDT
    lidt [idt_descritor]

    ; Habilitar interrupções
    sti

    pop rsi
    pop rdi
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; idt_configurar_entrada
; Entrada: RBX = vetor, RAX = endereço do handler, CL = flags
; ------------------------------------------------------------
idt_configurar_entrada:
    push rax
    push rbx
    push rcx
    push rdx
    push rdi

    mov rdi, idt_tabela
    shl rbx, 4
    add rdi, rbx

    mov rdx, rax
    mov word [rdi], dx          ; offset 0-15
    mov word [rdi + 2], SELETOR_CODIGO_NUCLEO
    mov byte [rdi + 4], 0       ; IST
    mov byte [rdi + 5], cl      ; flags
    shr rdx, 16
    mov word [rdi + 6], dx      ; offset 16-31
    shr rdx, 16
    mov dword [rdi + 8], edx    ; offset 32-63
    mov dword [rdi + 12], 0

    pop rdi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; Remapeamento do PIC
; ------------------------------------------------------------
pic_remapear:
    push rax

    ; ICW1
    mov al, 0x11
    out PIC1_COMANDO, al
    out PIC2_COMANDO, al

    ; ICW2 offsets
    mov al, 0x20
    out PIC1_DADOS, al
    mov al, 0x28
    out PIC2_DADOS, al

    ; ICW3
    mov al, 0x04
    out PIC1_DADOS, al
    mov al, 0x02
    out PIC2_DADOS, al

    ; ICW4
    mov al, 0x01
    out PIC1_DADOS, al
    out PIC2_DADOS, al

    ; mascarar todos exceto timer (IRQ0), teclado (IRQ1) e cascade (IRQ2) no PIC1
    ; e liberar IRQ12 no PIC2 (mouse)
    mov al, 0xF8        ; 11111000 (IRQ0, IRQ1 e IRQ2 liberados)
    out PIC1_DADOS, al
    mov al, 0xEF        ; 11101111 (IRQ12 liberado)
    out PIC2_DADOS, al

    pop rax
    ret

; ------------------------------------------------------------
; Handlers
; ------------------------------------------------------------
isr_excecao_padrao:
    push rax
    push rsi
    mov rsi, mensagem_excecao
    call video_escrever_texto
    pop rsi
    pop rax
    cli
.halt:
    hlt
    jmp .halt

isr_irq_padrao:
    push rax
    ; EOI para slave se necessário (IRQ8-15 = vetores 40-47). Enviamos sempre ao slave
    ; e ao master de forma segura aqui? Não: só devemos enviar ao slave quando veio do slave.
    ; Handler padrão é usado para ambos; para simplificar enviamos EOI ao master apenas.
    ; IRQs de slave têm handlers específicos quando necessários.
    mov al, 0x20
    out PIC1_COMANDO, al
    pop rax
    iretq

isr_irq0_timer:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    call timer_tick
    mov al, 0x20
    out PIC1_COMANDO, al
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    iretq

isr_irq12_mouse:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi

    ; Ler status para confirmar dado do mouse
    in al, 0x64
    test al, 0x01
    jz .eoi
    test al, 0x20
    jz .eoi
    in al, 0x60
    mov bl, al
    call mouse_kernel_buffer_colocar

.eoi:
    mov al, 0x20
    out PIC2_COMANDO, al
    out PIC1_COMANDO, al

    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    iretq

isr_irq1_teclado:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi

    xor eax, eax
    in al, 0x60
    mov bl, al
    call teclado_tratar_scancode

    ; EOI
    mov al, 0x20
    out PIC1_COMANDO, al

    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    iretq

mensagem_excecao: db ' [EXCECAO CPU] ', 0
