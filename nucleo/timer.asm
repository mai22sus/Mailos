; ============================================================
; MailOS - Timer (PIT)
; ============================================================

PIT_CANAL0       equ 0x40
PIT_CMD          equ 0x43
PIT_FREQ_HZ      equ 1193182
PIT_ALVO_HZ      equ 100

timer_ticks:     dq 0
timer_hz:        dd PIT_ALVO_HZ

timer_inicializar:
    push rax
    push rbx
    push rdx

    mov qword [timer_ticks], 0

    ; divisor = 1193182 / 100
    mov eax, PIT_FREQ_HZ
    xor edx, edx
    mov ebx, PIT_ALVO_HZ
    div ebx

    push rax
    mov al, 0x36        ; canal 0, lobyte/hibyte, mode 3
    out PIT_CMD, al
    pop rax
    out PIT_CANAL0, al
    mov al, ah
    out PIT_CANAL0, al

    pop rdx
    pop rbx
    pop rax
    ret

timer_tick:
    inc qword [timer_ticks]
    ret

timer_obter_ticks:
    mov rax, [timer_ticks]
    ret
