; ============================================================
; Módulo: carregamento do terminal a partir da ISO9660
; Usa o driver ATAPI do núcleo para ler a ISO e localizar TERMINAL.BIN
; ============================================================

ENDERECO_BUFFER_DISCO equ 0x00020000   ; buffer temporário (64KB) para leitura de diretório/arquivo
TAMANHO_SETOR_ISO     equ 2048

nome_terminal: db 'TERMINAL.;1'
nome_terminal_fim:
tamanho_nome_terminal: dq nome_terminal_fim - nome_terminal

nome_pasta_programas: db 'PROGRAMAS'
nome_pasta_programas_fim:
tamanho_nome_pasta_programas: dq nome_pasta_programas_fim - nome_pasta_programas

nome_interface: db 'INTERFACE.;1'
nome_interface_fim:
tamanho_nome_interface: dq nome_interface_fim - nome_interface

nome_pasta_interface: db 'INTERFACE'
nome_pasta_interface_fim:
tamanho_nome_pasta_interface: dq nome_pasta_interface_fim - nome_pasta_interface

nome_instalador: db 'INSTALADOR.;1'
nome_instalador_fim:
tamanho_nome_instalador: dq nome_instalador_fim - nome_instalador

nome_pasta_instalador: db 'INSTALADOR'
nome_pasta_instalador_fim:
tamanho_nome_pasta_instalador: dq nome_pasta_instalador_fim - nome_pasta_instalador

lba_interface: dd 0
tamanho_interface: dd 0
lba_pasta_interface: dd 0
tamanho_pasta_interface_dir: dd 0
lba_instalador: dd 0
tamanho_instalador: dd 0
lba_pasta_instalador: dd 0
tamanho_pasta_instalador_dir: dd 0

lba_raiz_kernel:     dd 0
tamanho_raiz_kernel: dd 0
lba_terminal:        dd 0
tamanho_terminal:    dd 0
lba_pasta_programas: dd 0
tamanho_pasta_programas: dd 0

nome_alvo_ptr: dq 0
nome_alvo_tamanho: dq 0

carregar_terminal_da_iso:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi

    ; Inicializar disco
    call disco_inicializar
    jc .erro_disco

    ; Ler informações de boot passadas pelo carregador
    mov rax, [endereco_info_boot]
    mov ebx, [rax + 0]
    mov [lba_raiz_kernel], ebx
    mov ebx, [rax + 4]
    mov [tamanho_raiz_kernel], ebx

    ; Ler diretório raiz em buffer
    mov eax, [lba_raiz_kernel]
    mov ecx, [tamanho_raiz_kernel]
    add ecx, 2047
    shr ecx, 11                 ; número de setores
    cmp ecx, 0
    jne .setores_ok
    mov ecx, 1
.setores_ok:
    ; limitar para não estourar buffer
    cmp ecx, 16
    jbe .setores_limite_ok
    mov ecx, 16
.setores_limite_ok:
    mov rdi, ENDERECO_BUFFER_DISCO
.ler_dir:
    cmp ecx, 0
    je .dir_lido
    call atapi_ler_setor_2048
    jc .erro_disco
    add eax, 1
    add rdi, TAMANHO_SETOR_ISO
    dec ecx
    jmp .ler_dir

.dir_lido:
    ; Procurar pasta PROGRAMAS no diretório raiz
    mov rsi, ENDERECO_BUFFER_DISCO
    mov ecx, [tamanho_raiz_kernel]
    mov rax, nome_pasta_programas
    mov [nome_alvo_ptr], rax
    mov rax, [tamanho_nome_pasta_programas]
    mov [nome_alvo_tamanho], rax
    call iso_procurar_entrada
    jc .nao_encontrado

    mov [lba_pasta_programas], eax
    mov [tamanho_pasta_programas], ebx

    ; Ler diretório PROGRAMAS
    mov eax, [lba_pasta_programas]
    mov ecx, [tamanho_pasta_programas]
    add ecx, 2047
    shr ecx, 11
    cmp ecx, 0
    jne .setores_prog_ok
    mov ecx, 1
.setores_prog_ok:
    cmp ecx, 16
    jbe .setores_prog_limite_ok
    mov ecx, 16
.setores_prog_limite_ok:
    mov rdi, ENDERECO_BUFFER_DISCO
.ler_dir_prog:
    cmp ecx, 0
    je .dir_prog_lido
    call atapi_ler_setor_2048
    jc .erro_disco
    add eax, 1
    add rdi, TAMANHO_SETOR_ISO
    dec ecx
    jmp .ler_dir_prog

.dir_prog_lido:
    ; Procurar TERMINAL.BIN;1 na pasta PROGRAMAS
    mov rsi, ENDERECO_BUFFER_DISCO
    mov ecx, [tamanho_pasta_programas]
    mov rax, nome_terminal
    mov [nome_alvo_ptr], rax
    mov rax, [tamanho_nome_terminal]
    mov [nome_alvo_tamanho], rax
    call iso_procurar_entrada
    jc .nao_encontrado

    mov [lba_terminal], eax
    mov [tamanho_terminal], ebx

    ; Carregar terminal em 0x00200000
    mov eax, [lba_terminal]
    mov ebx, [tamanho_terminal]
    mov rdi, ENDERECO_CARREGAMENTO_TERMINAL
    call iso_carregar_arquivo

    ; Iniciar terminal em ring 3
    call iniciar_terminal_usuario
    jmp .fim

.nao_encontrado:
    mov rsi, mensagem_erro_terminal
    call video_escrever_texto
    jmp .fim

.erro_disco:
    mov rsi, mensagem_erro_disco_nucleo
    call video_escrever_texto

.fim:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; iso_procurar_entrada
; Entrada: RSI = buffer do diretório, ECX = tamanho do diretório
;          [nome_alvo_ptr], [nome_alvo_tamanho]
; Saída: CF=0 => EAX=LBA, EBX=tamanho; CF=1 não encontrado
; ------------------------------------------------------------
iso_procurar_entrada:
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11

    xor r8, r8              ; offset atual
    mov r9d, ecx            ; limite

.proximo:
    cmp r8d, r9d
    jae .nao

    movzx edx, byte [rsi + r8]   ; tamanho do registro
    cmp dl, 0
    jne .registro_ok

    ; avançar para próximo bloco de 2048
    mov eax, r8d
    and eax, 0x7FF
    jz .nao
    mov edx, 2048
    sub edx, eax
    add r8d, edx
    jmp .proximo

.registro_ok:
    movzx ecx, byte [rsi + r8 + 32] ; tamanho do nome
    cmp rcx, [nome_alvo_tamanho]
    jne .avancar

    ; comparar nome
    lea rdi, [rsi + r8 + 33]
    mov rdx, [nome_alvo_ptr]
    xor r10, r10
.compara:
    cmp r10, rcx
    jae .achou
    mov al, [rdi + r10]
    mov r11b, [rdx + r10]
    ; normalizar para maiúscula (comparação sem diferenciar maiúsculas/minúsculas)
    cmp al, 'a'
    jb .c1
    cmp al, 'z'
    ja .c1
    sub al, 32
.c1:
    cmp r11b, 'a'
    jb .c2
    cmp r11b, 'z'
    ja .c2
    sub r11b, 32
.c2:
    cmp al, r11b
    jne .avancar
    inc r10
    jmp .compara

.achou:
    mov eax, [rsi + r8 + 2]     ; LBA
    mov ebx, [rsi + r8 + 10]    ; tamanho
    clc
    jmp .fim

.avancar:
    movzx eax, byte [rsi + r8]
    add r8d, eax
    jmp .proximo

.nao:
    stc
.fim:
    pop r11
    pop r10
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    ret

; ------------------------------------------------------------
; iso_carregar_arquivo
; Entrada: EAX = LBA, EBX = tamanho bytes, RDI = destino
; ------------------------------------------------------------
iso_carregar_arquivo:
    push rax
    push rbx
    push rcx
    push rdi

    mov ecx, ebx
    add ecx, 2047
    shr ecx, 11
    cmp ecx, 0
    jne .ok
    mov ecx, 1
.ok:
.ler:
    cmp ecx, 0
    je .fim
    push rcx
    call atapi_ler_setor_2048
    pop rcx
    jc .fim
    add eax, 1
    add rdi, TAMANHO_SETOR_ISO
    dec ecx
    jmp .ler
.fim:
    pop rdi
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; iniciar_terminal_usuario
; Configura páginas para modo usuário e salta para o terminal em ring 3
; O terminal é carregado em 0x00200000 (2MB)
; ------------------------------------------------------------
PILHA_USUARIO_TOPO equ 0x002FF000

iniciar_terminal_usuario:
    ; Garantir que níveis superiores permitam acesso de usuário (controle fino no PDE)
    or qword [0x00001000], 0x00000004
    or qword [0x00002000], 0x00000004

    ; Tornar a região 2MB-4MB acessível ao usuário (bit U/S = 1)
    ; PD está em 0x3000, entrada 1 cobre 0x00200000-0x003FFFFF
    mov rax, 0x00200087          ; presente + escrita + user + 2MB
    mov [0x00003008], rax
    ; Tornar a região 4MB-6MB acessível ao usuário (para programas como interface)
    mov rax, 0x00400087
    mov [0x00003010], rax

    ; Recarregar CR3 para aplicar alteração
    mov rax, cr3
    mov cr3, rax

    ; DEBUG: parar aqui para inspecionar estado
    ; mov rsi, mensagem_erro_terminal
    ; call video_escrever_texto
    ; cli
    ; .dbg: hlt
    ; jmp .dbg

    ; Preparar stack do usuário
    mov rax, PILHA_USUARIO_TOPO

    ; Preparar iretq para ring 3
    ; iretq espera: RIP, CS, RFLAGS, RSP, SS
    push qword SELETOR_DADOS_USUARIO    ; SS
    push qword PILHA_USUARIO_TOPO        ; RSP
    pushfq
    pop rbx
    or rbx, 0x200                        ; IF=1
    push rbx                             ; RFLAGS
    push qword SELETOR_CODIGO_USUARIO   ; CS
    push qword ENDERECO_CARREGAMENTO_TERMINAL ; RIP
    iretq

; ------------------------------------------------------------
; carregar_interface_da_iso
; Carrega /interface/INTERFACE para 0x00400000
; Saída: CF=0 ok
; ------------------------------------------------------------
ENDERECO_CARREGAMENTO_INTERFACE equ 0x00400000

carregar_interface_da_iso:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi

    ; Ler diretório raiz em buffer
    mov eax, [lba_raiz_kernel]
    mov ecx, [tamanho_raiz_kernel]
    add ecx, 2047
    shr ecx, 11
    cmp ecx, 0
    jne .setores_ok_if
    mov ecx, 1
.setores_ok_if:
    cmp ecx, 16
    jbe .setores_limite_ok_if
    mov ecx, 16
.setores_limite_ok_if:
    mov rdi, ENDERECO_BUFFER_DISCO
.ler_dir_if:
    cmp ecx, 0
    je .dir_lido_if
    call atapi_ler_setor_2048
    jc .erro
    add eax, 1
    add rdi, TAMANHO_SETOR_ISO
    dec ecx
    jmp .ler_dir_if

.dir_lido_if:
    ; Procurar pasta INTERFACE no diretório raiz
    mov rsi, ENDERECO_BUFFER_DISCO
    mov ecx, [tamanho_raiz_kernel]
    mov rax, nome_pasta_interface
    mov [nome_alvo_ptr], rax
    mov rax, [tamanho_nome_pasta_interface]
    mov [nome_alvo_tamanho], rax
    call iso_procurar_entrada
    jc .nao

    mov [lba_pasta_interface], eax
    mov [tamanho_pasta_interface_dir], ebx

    ; Ler diretório INTERFACE
    mov eax, [lba_pasta_interface]
    mov ecx, [tamanho_pasta_interface_dir]
    add ecx, 2047
    shr ecx, 11
    cmp ecx, 0
    jne .setores_prog_ok_if
    mov ecx, 1
.setores_prog_ok_if:
    cmp ecx, 16
    jbe .setores_prog_limite_ok_if
    mov ecx, 16
.setores_prog_limite_ok_if:
    mov rdi, ENDERECO_BUFFER_DISCO
.ler_dir_prog_if:
    cmp ecx, 0
    je .dir_prog_lido_if
    call atapi_ler_setor_2048
    jc .erro
    add eax, 1
    add rdi, TAMANHO_SETOR_ISO
    dec ecx
    jmp .ler_dir_prog_if

.dir_prog_lido_if:
    ; Procurar INTERFACE.;1
    mov rsi, ENDERECO_BUFFER_DISCO
    mov ecx, [tamanho_pasta_interface_dir]
    mov rax, nome_interface
    mov [nome_alvo_ptr], rax
    mov rax, [tamanho_nome_interface]
    mov [nome_alvo_tamanho], rax
    call iso_procurar_entrada
    jc .nao

    mov [lba_interface], eax
    mov [tamanho_interface], ebx

    mov eax, [lba_interface]
    mov ebx, [tamanho_interface]
    mov rdi, ENDERECO_CARREGAMENTO_INTERFACE
    call iso_carregar_arquivo
    clc
    jmp .fim

.nao:
.erro:
    stc
.fim:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; executar_interface
; Carrega e salta para a interface em ring 3 (0x00400000)
; Em caso de erro, retorna com CF=1
; ------------------------------------------------------------
executar_interface:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi

    ; garantir que 0x00400000 está mapeado antes de carregar
    mov rax, 0x00400087
    mov [0x00003010], rax
    mov rax, cr3
    mov cr3, rax

    call carregar_interface_da_iso
    jc .erro

    ; garantir mapeamento user
    or qword [0x00001000], 0x00000004
    or qword [0x00002000], 0x00000004
    mov rax, 0x00200087
    mov [0x00003008], rax
    mov rax, 0x00400087
    mov [0x00003010], rax
    mov rax, cr3
    mov cr3, rax

    ; pular para interface em ring 3
    push qword SELETOR_DADOS_USUARIO
    push qword PILHA_USUARIO_TOPO
    pushfq
    pop rbx
    or rbx, 0x200
    push rbx
    push qword SELETOR_CODIGO_USUARIO
    push qword ENDERECO_CARREGAMENTO_INTERFACE
    iretq

.erro:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    stc
    ret

; ------------------------------------------------------------
; retornar_para_terminal
; Retorna ao terminal (reinicia entrada do terminal em ring 3)
; ------------------------------------------------------------
retornar_para_terminal:
    ; garantir mapeamento user
    or qword [0x00001000], 0x00000004
    or qword [0x00002000], 0x00000004
    mov rax, 0x00200087
    mov [0x00003008], rax
    mov rax, 0x00400087
    mov [0x00003010], rax
    mov rax, cr3
    mov cr3, rax

    push qword SELETOR_DADOS_USUARIO
    push qword PILHA_USUARIO_TOPO
    pushfq
    pop rbx
    or rbx, 0x200
    push rbx
    push qword SELETOR_CODIGO_USUARIO
    push qword ENDERECO_CARREGAMENTO_TERMINAL
    iretq

; ------------------------------------------------------------
; carregar_instalador_da_iso
; Carrega /instalador/INSTALADOR para 0x00400000
; Saída: CF=0 ok
; ------------------------------------------------------------
carregar_instalador_da_iso:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi

    ; Ler diretório raiz em buffer
    mov eax, [lba_raiz_kernel]
    mov ecx, [tamanho_raiz_kernel]
    add ecx, 2047
    shr ecx, 11
    cmp ecx, 0
    jne .setores_ok_inst
    mov ecx, 1
.setores_ok_inst:
    cmp ecx, 16
    jbe .setores_limite_ok_inst
    mov ecx, 16
.setores_limite_ok_inst:
    mov rdi, ENDERECO_BUFFER_DISCO
.ler_dir_inst:
    cmp ecx, 0
    je .dir_lido_inst
    call atapi_ler_setor_2048
    jc .erro
    add eax, 1
    add rdi, TAMANHO_SETOR_ISO
    dec ecx
    jmp .ler_dir_inst

.dir_lido_inst:
    ; Procurar pasta PROGRAMAS no diretório raiz
    mov rsi, ENDERECO_BUFFER_DISCO
    mov ecx, [tamanho_raiz_kernel]
    mov rax, nome_pasta_programas
    mov [nome_alvo_ptr], rax
    mov rax, [tamanho_nome_pasta_programas]
    mov [nome_alvo_tamanho], rax
    call iso_procurar_entrada
    jc .nao

    mov [lba_pasta_instalador], eax
    mov [tamanho_pasta_instalador_dir], ebx

    ; Ler diretório PROGRAMAS
    mov eax, [lba_pasta_instalador]
    mov ecx, [tamanho_pasta_instalador_dir]
    add ecx, 2047
    shr ecx, 11
    cmp ecx, 0
    jne .setores_prog_ok_inst
    mov ecx, 1
.setores_prog_ok_inst:
    cmp ecx, 16
    jbe .setores_prog_limite_ok_inst
    mov ecx, 16
.setores_prog_limite_ok_inst:
    mov rdi, ENDERECO_BUFFER_DISCO
.ler_dir_prog_inst:
    cmp ecx, 0
    je .dir_prog_lido_inst
    call atapi_ler_setor_2048
    jc .erro
    add eax, 1
    add rdi, TAMANHO_SETOR_ISO
    dec ecx
    jmp .ler_dir_prog_inst

.dir_prog_lido_inst:
    ; Procurar INSTALADOR.;1
    mov rsi, ENDERECO_BUFFER_DISCO
    mov ecx, [tamanho_pasta_instalador_dir]
    mov rax, nome_instalador
    mov [nome_alvo_ptr], rax
    mov rax, [tamanho_nome_instalador]
    mov [nome_alvo_tamanho], rax
    call iso_procurar_entrada
    jc .nao

    mov [lba_instalador], eax
    mov [tamanho_instalador], ebx

    mov eax, [lba_instalador]
    mov ebx, [tamanho_instalador]
    mov rdi, ENDERECO_CARREGAMENTO_INTERFACE
    call iso_carregar_arquivo
    clc
    jmp .fim

.nao:
.erro:
    stc
.fim:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; iso_carregar_arquivo_por_struct
; Entrada: RDI = ponteiro para struct
;   +0  dq dir_ptr
;   +8  dd dir_len
;   +12 dd (pad)
;   +16 dq file_ptr
;   +24 dd file_len
;   +28 dd (pad)
;   +32 dq dest
;   +40 dd max_size
;   +44 dd (pad)
; Saída: RAX = bytes carregados (0 = erro)
; ------------------------------------------------------------
iso_tmp_dir_ptr:    dq 0
iso_tmp_dir_len:    dq 0
iso_tmp_file_ptr:   dq 0
iso_tmp_file_len:   dq 0
iso_tmp_dest:       dq 0
iso_tmp_max:        dq 0
iso_tmp_lba:        dd 0
iso_tmp_tam:        dd 0

iso_carregar_arquivo_por_struct:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11

    mov rax, [rdi + 0]
    mov [iso_tmp_dir_ptr], rax
    mov eax, [rdi + 8]
    mov [iso_tmp_dir_len], rax
    mov rax, [rdi + 16]
    mov [iso_tmp_file_ptr], rax
    mov eax, [rdi + 24]
    mov [iso_tmp_file_len], rax
    mov rax, [rdi + 32]
    mov [iso_tmp_dest], rax
    mov eax, [rdi + 40]
    mov [iso_tmp_max], rax

    ; Ler diretório raiz
    mov eax, [lba_raiz_kernel]
    mov ecx, [tamanho_raiz_kernel]
    add ecx, 2047
    shr ecx, 11
    cmp ecx, 0
    jne .sok
    mov ecx, 1
.sok:
    cmp ecx, 16
    jbe .slim
    mov ecx, 16
.slim:
    mov rdi, ENDERECO_BUFFER_DISCO
.ler_raiz:
    cmp ecx, 0
    je .raiz_ok
    call atapi_ler_setor_2048
    jc .erro
    add eax, 1
    add rdi, TAMANHO_SETOR_ISO
    dec ecx
    jmp .ler_raiz
.raiz_ok:
    ; procurar diretorio
    mov rsi, ENDERECO_BUFFER_DISCO
    mov ecx, [tamanho_raiz_kernel]
    mov rax, [iso_tmp_dir_ptr]
    mov [nome_alvo_ptr], rax
    mov rax, [iso_tmp_dir_len]
    mov [nome_alvo_tamanho], rax
    call iso_procurar_entrada
    jc .erro
    mov [iso_tmp_lba], eax
    mov [iso_tmp_tam], ebx

    ; ler diretorio alvo
    mov eax, [iso_tmp_lba]
    mov ecx, [iso_tmp_tam]
    add ecx, 2047
    shr ecx, 11
    cmp ecx, 0
    jne .sok2
    mov ecx, 1
.sok2:
    cmp ecx, 16
    jbe .slim2
    mov ecx, 16
.slim2:
    mov rdi, ENDERECO_BUFFER_DISCO
.ler_dir:
    cmp ecx, 0
    je .dir_ok
    call atapi_ler_setor_2048
    jc .erro
    add eax, 1
    add rdi, TAMANHO_SETOR_ISO
    dec ecx
    jmp .ler_dir
.dir_ok:
    ; procurar arquivo
    mov rsi, ENDERECO_BUFFER_DISCO
    mov ecx, [iso_tmp_tam]
    mov rax, [iso_tmp_file_ptr]
    mov [nome_alvo_ptr], rax
    mov rax, [iso_tmp_file_len]
    mov [nome_alvo_tamanho], rax
    call iso_procurar_entrada
    jc .erro
    mov [iso_tmp_lba], eax
    mov [iso_tmp_tam], ebx

    ; validar tamanho
    mov eax, [iso_tmp_tam]
    cmp rax, [iso_tmp_max]
    jbe .tam_ok
    mov rax, [iso_tmp_max]
    mov [iso_tmp_tam], eax
.tam_ok:
    ; carregar
    mov eax, [iso_tmp_lba]
    mov ebx, [iso_tmp_tam]
    mov rdi, [iso_tmp_dest]
    call iso_carregar_arquivo

    mov eax, [iso_tmp_tam]
    ; eax já zera a parte alta de rax
    jmp .fim

.erro:
    xor rax, rax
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
    ret

; ------------------------------------------------------------
; carregar_interface_do_disco
; Fallback: carrega INTERFACE de setores fixos no disco para 0x00400000
; Saída: CF=0 ok
; ------------------------------------------------------------
carregar_interface_do_disco:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi

    call ata_inicializar
    cmp byte [ata_presente], 1
    jne .erro

    mov eax, 480                ; LBA inicial da interface no disco
    mov ecx, 768                ; setores (384KB)
    mov rdi, ENDERECO_CARREGAMENTO_INTERFACE
.ler_setor:
    cmp ecx, 0
    je .ok
    push rax
    push rcx
    push rdi
    call ata_ler_setor
    jc .erro_pop
    pop rdi
    pop rcx
    pop rax
    add rdi, 512
    inc eax
    dec ecx
    jmp .ler_setor
.erro_pop:
    pop rdi
    pop rcx
    pop rax
    jmp .erro
.ok:
    clc
    jmp .fim
.erro:
    stc
.fim:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; carregar_instalador_do_disco
; Fallback: carrega INSTALADOR de setores fixos no disco para 0x00400000
; Saída: CF=0 ok
; ------------------------------------------------------------
carregar_instalador_do_disco:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi

    call ata_inicializar
    cmp byte [ata_presente], 1
    jne .erro

    mov eax, 352                ; LBA inicial do instalador no disco
    mov ecx, 256                ; setores (128KB)
    mov rdi, ENDERECO_CARREGAMENTO_INTERFACE
.ler_setor:
    cmp ecx, 0
    je .ok
    push rax
    push rcx
    push rdi
    call ata_ler_setor
    jc .erro_pop
    pop rdi
    pop rcx
    pop rax
    add rdi, 512
    inc eax
    dec ecx
    jmp .ler_setor
.erro_pop:
    pop rdi
    pop rcx
    pop rax
    jmp .erro
.ok:
    clc
    jmp .fim
.erro:
    stc
.fim:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret
