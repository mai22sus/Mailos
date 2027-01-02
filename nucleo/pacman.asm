; ============================================================
; MailOS Gerenciador PAC (infraestrutura interna - etapa 1)
; Arquivo: nucleo/pacman.asm
;
; Responsabilidades (infraestrutura preparada, INATIVA nesta etapa):
; - Reconhecer formato .pac (MPAC v1)
; - Interpretar metadados e manifesto
; - Verificar versoes/compatibilidade/dependencias
; - Verificar integridade (SHA-256) e suporte a assinatura digital
; - Preparar staging/rollback/log para atualizacoes futuras
; - Preparar integracao com origem oficial GitHub Releases
;
; IMPORTANTE (etapa 1):
; - NENHUMA operacao de rede automatica
; - NENHUM download/consulta periodica
; - NENHUMA instalacao/substituicao de arquivos
; - NENHUMA alteracao aplicada no boot
; - Sem interface/terminal/comandos novos
; ============================================================

; ------------------------------------------------------------
; Constantes do formato MPAC v1
; ------------------------------------------------------------
PAC_MAGIC0                  equ 'M'
PAC_MAGIC1                  equ 'P'
PAC_MAGIC2                  equ 'A'
PAC_MAGIC3                  equ 'C'
PAC_FORMATO_VERSAO          equ 1
PAC_HEADER_TAMANHO          equ 128

PAC_TIPO_COMPLETO           equ 1
PAC_TIPO_COMPONENTE         equ 2

; Offsets do cabecalho MPAC v1
PAC_OFF_MAGIC               equ 0x00
PAC_OFF_FORMATO_VERSAO      equ 0x04
PAC_OFF_HEADER_TAM          equ 0x06
PAC_OFF_FLAGS               equ 0x08
PAC_OFF_TIPO                equ 0x0C
PAC_OFF_CRIADO_UNIX         equ 0x10
PAC_OFF_META_OFFSET         equ 0x18
PAC_OFF_META_TAM            equ 0x1C
PAC_OFF_TABELA_OFFSET       equ 0x20
PAC_OFF_TABELA_TAM          equ 0x24
PAC_OFF_PAYLOAD_OFFSET      equ 0x28
PAC_OFF_PAYLOAD_TAM         equ 0x2C
PAC_OFF_ASSINATURA_OFFSET   equ 0x30
PAC_OFF_ASSINATURA_TAM      equ 0x34
PAC_OFF_PAYLOAD_SHA256      equ 0x38  ; 32 bytes
PAC_OFF_INTEGRIDADE_SHA256  equ 0x58  ; 32 bytes (sha256 metadata+tabela)

; Estados internos (gerenciador inativo por padrao)
PAC_ESTADO_INATIVO          equ 0
PAC_ESTADO_PRONTO           equ 1
PAC_ESTADO_ERRO             equ 2

; Codigos de resultado (infraestrutura)
PAC_OK                      equ 0
PAC_ERR_MAGIC               equ 1
PAC_ERR_VERSAO              equ 2
PAC_ERR_TAMANHO             equ 3
PAC_ERR_INTEGRIDADE         equ 4
PAC_ERR_COMPATIBILIDADE     equ 5
PAC_ERR_DEPENDENCIA         equ 6
PAC_ERR_ESPACO              equ 7
PAC_ERR_IO                  equ 8
PAC_ERR_ASSINATURA          equ 9
PAC_ERR_MANIFESTO           equ 10
PAC_ERR_REDE                equ 11
PAC_ERR_INTERROMPIDO        equ 12

; Flags de operacao futura (nao executadas automaticamente)
PAC_FLAG_NENHUMA            equ 0
PAC_FLAG_STAGING_PREPARADO  equ 1
PAC_FLAG_ATIVAR_NO_BOOT     equ 2
PAC_FLAG_ROLLBACK_PENDENTE  equ 4

; Limites
PAC_MAX_NOME                equ 64
PAC_MAX_VERSAO              equ 32
PAC_MAX_DEPENDENCIAS        equ 128
PAC_MAX_CAMINHO             equ 128
PAC_MAX_URL                 equ 160
PAC_MAX_LOG                 equ 256

; ------------------------------------------------------------
; Dados / estado interno (inativo)
; ------------------------------------------------------------
pacman_estado:                  db PAC_ESTADO_INATIVO
pacman_inicializado:            db 0
pacman_rede_habilitada:         db 0    ; etapa 1: sempre 0 (sem consultas/download automatico)
pacman_auto_update:             db 0    ; etapa 1: sempre 0
pacman_boot_aplicar_pendente:   db 0    ; etapa 1: sem aplicacao automatica
pacman_ultimo_erro:             dd 0

; Origem oficial (somente configuracao preparada)
pacman_origem_release:          db 'https://github.com/mai22sus/Mailos/releases', 0
times (PAC_MAX_URL - ($ - pacman_origem_release)) db 0

; Manifesto central (caminho logico no UltraSA / metadados locais)
pacman_manifesto_caminho:       db '/sistema/pac/manifesto.json', 0
times (PAC_MAX_CAMINHO - ($ - pacman_manifesto_caminho)) db 0

; Diretorios de trabalho futuros (UltraSA) - nao criados automaticamente na etapa 1
pacman_dir_base:                db '/sistema/pac', 0
times (PAC_MAX_CAMINHO - ($ - pacman_dir_base)) db 0
pacman_dir_staging:             db '/sistema/pac/staging', 0
times (PAC_MAX_CAMINHO - ($ - pacman_dir_staging)) db 0
pacman_dir_pendentes:           db '/sistema/pac/pendentes', 0
times (PAC_MAX_CAMINHO - ($ - pacman_dir_pendentes)) db 0
pacman_dir_backup:              db '/sistema/pac/backup', 0
times (PAC_MAX_CAMINHO - ($ - pacman_dir_backup)) db 0
pacman_dir_log:                 db '/sistema/pac/log', 0
times (PAC_MAX_CAMINHO - ($ - pacman_dir_log)) db 0

; Identificacao do produto/compatibilidade esperada
pacman_produto_nome:            db 'MailOS', 0
times (PAC_MAX_NOME - ($ - pacman_produto_nome)) db 0
pacman_produto_versao:          db '0.15.2027', 0
times (PAC_MAX_VERSAO - ($ - pacman_produto_versao)) db 0
pacman_produto_compativel:      db 'MailOS Beta v0.3 x86_64 BIOS/Legacy', 0
times (96 - ($ - pacman_produto_compativel)) db 0

; Buffers internos (parse/validacao)
pacman_hdr_buf:                 times PAC_HEADER_TAMANHO db 0
pacman_hash_buf:                times 32 db 0
pacman_hash_buf2:               times 32 db 0
pacman_meta_buf:                times 512 db 0
pacman_log_buf:                 times PAC_MAX_LOG db 0

; Metadados do pacote atualmente carregado (ultimo parse)
pacman_pkg_id:                  times PAC_MAX_NOME db 0
pacman_pkg_nome:                times PAC_MAX_NOME db 0
pacman_pkg_versao:              times PAC_MAX_VERSAO db 0
pacman_pkg_deps:                times PAC_MAX_DEPENDENCIAS db 0
pacman_pkg_compat:              times 96 db 0
pacman_pkg_tipo:                dd 0
pacman_pkg_payload_tam:         dd 0
pacman_pkg_tabela_tam:          dd 0
pacman_pkg_meta_tam:            dd 0
pacman_pkg_assinatura_tam:      dd 0

; Controle de staging/rollback (apenas metadados em memoria; sem aplicar)
pacman_staging_ativo:           db 0
pacman_rollback_disponivel:     db 0
pacman_operacao_flags:          dd 0
pacman_operacao_id:             dq 0

; ------------------------------------------------------------
; pacman_inicializar (SILENCIOSO / INATIVO)
; - Zera estado interno.
; - Nao imprime mensagens.
; - Nao acessa rede.
; - Nao monta/altera UltraSA.
; - Nao agenda tarefas.
; ------------------------------------------------------------
pacman_inicializar:
    push rax
    push rcx
    push rdi

    mov byte [pacman_estado], PAC_ESTADO_PRONTO
    mov byte [pacman_inicializado], 1
    mov byte [pacman_rede_habilitada], 0
    mov byte [pacman_auto_update], 0
    mov byte [pacman_boot_aplicar_pendente], 0
    mov dword [pacman_ultimo_erro], PAC_OK
    mov byte [pacman_staging_ativo], 0
    mov byte [pacman_rollback_disponivel], 0
    mov dword [pacman_operacao_flags], PAC_FLAG_NENHUMA
    mov qword [pacman_operacao_id], 0

    ; limpar buffers de parse
    lea rdi, [pacman_hdr_buf]
    mov rcx, PAC_HEADER_TAMANHO
    xor eax, eax
    rep stosb
    lea rdi, [pacman_hash_buf]
    mov rcx, 64
    xor eax, eax
    rep stosb
    lea rdi, [pacman_pkg_id]
    mov rcx, (PAC_MAX_NOME * 2 + PAC_MAX_VERSAO + PAC_MAX_DEPENDENCIAS + 96)
    xor eax, eax
    rep stosb

    pop rdi
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; pacman_definir_erro
; Entrada: EAX = codigo
; ------------------------------------------------------------
pacman_definir_erro:
    mov [pacman_ultimo_erro], eax
    mov byte [pacman_estado], PAC_ESTADO_ERRO
    ret

; ------------------------------------------------------------
; pacman_verificar_magic
; Entrada: RSI = ponteiro para cabecalho PAC
; Saida: CF=0 ok, CF=1 invalido
; ------------------------------------------------------------
pacman_verificar_magic:
    cmp byte [rsi + PAC_OFF_MAGIC + 0], PAC_MAGIC0
    jne .invalido
    cmp byte [rsi + PAC_OFF_MAGIC + 1], PAC_MAGIC1
    jne .invalido
    cmp byte [rsi + PAC_OFF_MAGIC + 2], PAC_MAGIC2
    jne .invalido
    cmp byte [rsi + PAC_OFF_MAGIC + 3], PAC_MAGIC3
    jne .invalido
    clc
    ret
.invalido:
    mov eax, PAC_ERR_MAGIC
    call pacman_definir_erro
    stc
    ret

; ------------------------------------------------------------
; pacman_parsear_cabecalho
; Entrada: RSI = ponteiro para buffer de 128 bytes (cabecalho)
; Saida: CF=0 ok e campos internos preenchidos; CF=1 erro
; ------------------------------------------------------------
pacman_parsear_cabecalho:
    push rax
    push rbx
    push rcx
    push rdi

    call pacman_verificar_magic
    jc .fim_erro

    ; versao do formato
    movzx eax, word [rsi + PAC_OFF_FORMATO_VERSAO]
    cmp eax, PAC_FORMATO_VERSAO
    jne .erro_versao

    movzx eax, word [rsi + PAC_OFF_HEADER_TAM]
    cmp eax, PAC_HEADER_TAMANHO
    jb .erro_tamanho

    ; copiar cabecalho para buffer interno
    lea rdi, [pacman_hdr_buf]
    mov rcx, PAC_HEADER_TAMANHO
.copy_hdr:
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jnz .copy_hdr

    ; preencher campos basicos
    mov eax, [pacman_hdr_buf + PAC_OFF_TIPO]
    mov [pacman_pkg_tipo], eax
    mov eax, [pacman_hdr_buf + PAC_OFF_META_TAM]
    mov [pacman_pkg_meta_tam], eax
    mov eax, [pacman_hdr_buf + PAC_OFF_TABELA_TAM]
    mov [pacman_pkg_tabela_tam], eax
    mov eax, [pacman_hdr_buf + PAC_OFF_PAYLOAD_TAM]
    mov [pacman_pkg_payload_tam], eax
    mov eax, [pacman_hdr_buf + PAC_OFF_ASSINATURA_TAM]
    mov [pacman_pkg_assinatura_tam], eax

    mov dword [pacman_ultimo_erro], PAC_OK
    clc
    jmp .fim

.erro_versao:
    mov eax, PAC_ERR_VERSAO
    call pacman_definir_erro
    stc
    jmp .fim

.erro_tamanho:
    mov eax, PAC_ERR_TAMANHO
    call pacman_definir_erro
    stc
    jmp .fim

.fim_erro:
    stc
.fim:
    pop rdi
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; pacman_sha256_buffer
; Entrada: RSI = dados, RCX = tamanho, RDI = saida (32 bytes)
; Saida: CF=0 ok
; ------------------------------------------------------------
pacman_sha256_buffer:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8

    mov r8, rdi          ; salvar saida
    mov rbx, rsi         ; dados
    mov rdx, rcx         ; tamanho

    call sha256_init
    mov rsi, rbx
    mov rcx, rdx
    call sha256_update
    mov rdi, r8
    call sha256_final

    clc
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; pacman_memcmp_const
; Entrada: RSI = a, RDI = b, RCX = tamanho
; Saida: ZF=1 se iguais (je), ZF=0 se diferente (jne)
; ------------------------------------------------------------
pacman_memcmp_const:
    push rax
    push rcx
    push rsi
    push rdi
.loop:
    test rcx, rcx
    jz .igual
    mov al, [rsi]
    cmp al, [rdi]
    jne .dif
    inc rsi
    inc rdi
    dec rcx
    jmp .loop
.igual:
    xor eax, eax      ; ZF=1
    jmp .fim
.dif:
    mov eax, 1        ; ZF=0
    cmp eax, 0
.fim:
    pop rdi
    pop rsi
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; pacman_verificar_integridade
; Valida hashes SHA-256 do cabecalho contra payload e metadata+tabela.
; Entrada:
;   RSI = header (128 bytes)
;   RDX = ponteiro para metadata+tabela (contiguo)
;   RCX = tamanho metadata+tabela
;   R8  = ponteiro para payload
;   R9  = tamanho payload
; Saida: CF=0 valido, CF=1 invalido/corrompido
; ------------------------------------------------------------
pacman_verificar_integridade:
    push rbx
    push r12
    push r13
    push r14
    push r15

    mov r12, rsi   ; header
    mov r13, rdx   ; meta+tab ptr
    mov r14, rcx   ; meta+tab len
    mov r15, r8    ; payload ptr
    mov rbx, r9    ; payload len

    ; payload hash
    mov rsi, r15
    mov rcx, rbx
    lea rdi, [pacman_hash_buf]
    call pacman_sha256_buffer
    lea rsi, [pacman_hash_buf]
    lea rdi, [r12 + PAC_OFF_PAYLOAD_SHA256]
    mov rcx, 32
    call pacman_memcmp_const
    jne .bad

    ; metadata+tabela hash
    mov rsi, r13
    mov rcx, r14
    lea rdi, [pacman_hash_buf2]
    call pacman_sha256_buffer
    lea rsi, [pacman_hash_buf2]
    lea rdi, [r12 + PAC_OFF_INTEGRIDADE_SHA256]
    mov rcx, 32
    call pacman_memcmp_const
    jne .bad

    mov dword [pacman_ultimo_erro], PAC_OK
    clc
    jmp .out
.bad:
    mov eax, PAC_ERR_INTEGRIDADE
    call pacman_definir_erro
    stc
.out:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

; ------------------------------------------------------------
; pacman_copiar_string_limitada
; Entrada: RSI=origem, RDI=destino, RCX=maximo (inclui terminador)
; Saida: RAX = bytes copiados (sem terminador)
; ------------------------------------------------------------
pacman_copiar_string_limitada:
    push rcx
    push rsi
    push rdi
    xor rax, rax
    test rcx, rcx
    jz .done
    dec rcx              ; reservar terminador
.copy:
    test rcx, rcx
    jz .term
    mov dl, [rsi]
    cmp dl, 0
    je .term
    mov [rdi], dl
    inc rsi
    inc rdi
    inc rax
    dec rcx
    jmp .copy
.term:
    mov byte [rdi], 0
.done:
    pop rdi
    pop rsi
    pop rcx
    ret

; ------------------------------------------------------------
; pacman_strcmp
; Entrada: RSI, RDI
; Saida: EAX=0 igual, EAX!=0 diferente (ZF reflete)
; ------------------------------------------------------------
pacman_strcmp:
    push rsi
    push rdi
.loop:
    mov al, [rsi]
    mov dl, [rdi]
    cmp al, dl
    jne .diff
    cmp al, 0
    je .eq
    inc rsi
    inc rdi
    jmp .loop
.eq:
    xor eax, eax
    pop rdi
    pop rsi
    ret
.diff:
    mov eax, 1
    cmp eax, 0
    pop rdi
    pop rsi
    ret

; ------------------------------------------------------------
; pacman_verificar_compatibilidade
; Compara string de compatibilidade do pacote com a esperada.
; Entrada: RSI = string compatibilidade do pacote (ASCIIZ)
; Saida: CF=0 compativel, CF=1 incompativel
; ------------------------------------------------------------
pacman_verificar_compatibilidade:
    push rsi
    push rdi
    lea rdi, [pacman_produto_compativel]
    call pacman_strcmp
    je .ok
    ; aceitar tambem prefixo "MailOS Beta v0.3" (compatibilidade de serie)
    pop rdi
    pop rsi
    push rsi
    push rdi
    lea rdi, [pacman_produto_nome]
    ; verificacao simples: se primeiro byte igual e nao vazio, aceitar como "precisa validacao futura"
    ; mas para etapa 1 manter conservador: so igual exato
    mov eax, PAC_ERR_COMPATIBILIDADE
    call pacman_definir_erro
    stc
    jmp .fim
.ok:
    mov dword [pacman_ultimo_erro], PAC_OK
    clc
.fim:
    pop rdi
    pop rsi
    ret

; ------------------------------------------------------------
; pacman_verificar_versao_nova
; Compara versoes "a.b.c" (texto). Retorna se candidata > atual.
; Entrada: RSI = versao candidata, RDI = versao atual
; Saida: EAX=1 se candidata mais nova, 0 se igual/mais antiga/erro
; (Infraestrutura simples para etapa futura)
; ------------------------------------------------------------
pacman_verificar_versao_nova:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    xor eax, eax
    mov rcx, 3          ; ate 3 componentes
.loop:
    ; parse numero candidato
    xor ebx, ebx
.parse_a:
    mov dl, [rsi]
    cmp dl, '.'
    je .a_done
    cmp dl, 0
    je .a_done
    cmp dl, '0'
    jb .a_done
    cmp dl, '9'
    ja .a_done
    imul ebx, 10
    movzx edx, dl
    sub edx, '0'
    add ebx, edx
    inc rsi
    jmp .parse_a
.a_done:
    ; parse numero atual
    xor edx, edx
.parse_b:
    mov al, [rdi]
    cmp al, '.'
    je .b_done
    cmp al, 0
    je .b_done
    cmp al, '0'
    jb .b_done
    cmp al, '9'
    ja .b_done
    imul edx, 10
    movzx eax, al
    sub eax, '0'
    add edx, eax
    inc rdi
    jmp .parse_b
.b_done:
    cmp ebx, edx
    ja .maior
    jb .menor
    ; igual neste componente: avancar se houver mais
    mov al, [rsi]
    cmp al, '.'
    jne .check_b_dot
    inc rsi
.check_b_dot:
    mov al, [rdi]
    cmp al, '.'
    jne .next_loop
    inc rdi
.next_loop:
    dec rcx
    jnz .loop
    xor eax, eax
    jmp .out
.maior:
    mov eax, 1
    jmp .out
.menor:
    xor eax, eax
.out:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; pacman_verificar_dependencias
; Infraestrutura de validacao de dependencias (etapa 1: stub seguro).
; Entrada: RSI = string dependencias (CSV/nomes), RDI = contexto manifesto (reservado)
; Saida: CF=0 ok (ou sem deps), CF=1 dependencia ausente
; Nota: sem manifesto carregado, aceita vazio; nao instala nada.
; ------------------------------------------------------------
pacman_verificar_dependencias:
    push rax
    push rsi
    mov al, [rsi]
    cmp al, 0
    je .ok
    ; formato nao vazio: na etapa 1 apenas registra que precisa manifesto futuro.
    ; nao bloquear o parse basico; instalacao real fica desativada.
.ok:
    mov dword [pacman_ultimo_erro], PAC_OK
    clc
    pop rsi
    pop rax
    ret

; ------------------------------------------------------------
; pacman_verificar_assinatura
; Infraestrutura para autenticacao por assinatura digital.
; Entrada: RSI=buffer assinatura, RCX=tamanho, RDX=hash/dados associados
; Saida: CF=0 se assinatura ausente (etapa 1, opcional) ou valida no futuro;
;        CF=1 se assinatura presente mas invalida.
; ------------------------------------------------------------
pacman_verificar_assinatura:
    push rax
    test rcx, rcx
    jz .ausente_ok
    ; assinatura presente: estrutura reservada para verificacao futura (RSA/ECDSA).
    ; nesta etapa nao confiar automaticamente; marcar como nao verificada.
    mov eax, PAC_ERR_ASSINATURA
    call pacman_definir_erro
    stc
    jmp .fim
.ausente_ok:
    mov dword [pacman_ultimo_erro], PAC_OK
    clc
.fim:
    pop rax
    ret

; ------------------------------------------------------------
; Infraestrutura de preparacao de atualizacao (ETAPA 1: INATIVA)
; Nenhuma funcao abaixo executa rede/download/instalacao automaticamente.
; ------------------------------------------------------------

; pacman_preparar_staging
; Prepara metadados de staging em memoria (nao grava no disco).
; Entrada: RSI = id do pacote
; Saida: CF=0 ok, CF=1 erro
pacman_preparar_staging:
    push rax
    push rcx
    push rdi
    ; bloquear se ja houver operacao critica pendente de rollback
    cmp byte [pacman_rollback_disponivel], 1
    je .ok
    ; preparar estado em memoria
    mov byte [pacman_staging_ativo], 1
    or dword [pacman_operacao_flags], PAC_FLAG_STAGING_PREPARADO
    mov rax, [pacman_operacao_id]
    inc rax
    mov [pacman_operacao_id], rax
    ; copiar id
    lea rdi, [pacman_pkg_id]
    mov rcx, PAC_MAX_NOME
    call pacman_copiar_string_limitada
.ok:
    mov dword [pacman_ultimo_erro], PAC_OK
    clc
    pop rdi
    pop rcx
    pop rax
    ret

; pacman_marcar_pendente_boot
; Marca metadata para ativacao em boot futuro (NAO aplica agora).
; Saida: CF=0
pacman_marcar_pendente_boot:
    mov byte [pacman_boot_aplicar_pendente], 1
    or dword [pacman_operacao_flags], PAC_FLAG_ATIVAR_NO_BOOT
    mov dword [pacman_ultimo_erro], PAC_OK
    clc
    ret

; pacman_marcar_rollback
; Marca metadata de rollback (NAO executa).
pacman_marcar_rollback:
    mov byte [pacman_rollback_disponivel], 1
    or dword [pacman_operacao_flags], PAC_FLAG_ROLLBACK_PENDENTE
    mov dword [pacman_ultimo_erro], PAC_OK
    clc
    ret

; pacman_limpar_estado_temporario
; Limpa apenas estado em memoria.
pacman_limpar_estado_temporario:
    mov byte [pacman_staging_ativo], 0
    mov byte [pacman_boot_aplicar_pendente], 0
    mov dword [pacman_operacao_flags], PAC_FLAG_NENHUMA
    mov dword [pacman_ultimo_erro], PAC_OK
    clc
    ret

; pacman_registrar_log_memoria
; Registra mensagem de log em buffer interno (sem escrita em disco automatica).
; Entrada: RSI = mensagem ASCIIZ
; Saida: CF=0
pacman_registrar_log_memoria:
    push rcx
    push rdi
    lea rdi, [pacman_log_buf]
    mov rcx, PAC_MAX_LOG
    call pacman_copiar_string_limitada
    mov dword [pacman_ultimo_erro], PAC_OK
    clc
    pop rdi
    pop rcx
    ret

; ------------------------------------------------------------
; Interfaces preparadas para UltraSA (futuro)
; Nao chamadas automaticamente. Nao fazem I/O direto aqui.
; ------------------------------------------------------------

; pacman_obter_caminho_manifesto
; Saida: RSI = caminho do manifesto
pacman_obter_caminho_manifesto:
    lea rsi, [pacman_manifesto_caminho]
    ret

; pacman_obter_dir_staging
pacman_obter_dir_staging:
    lea rsi, [pacman_dir_staging]
    ret

; pacman_obter_dir_backup
pacman_obter_dir_backup:
    lea rsi, [pacman_dir_backup]
    ret

; pacman_obter_dir_pendentes
pacman_obter_dir_pendentes:
    lea rsi, [pacman_dir_pendentes]
    ret

; ------------------------------------------------------------
; Integracao de origem GitHub (preparada, sem rede automatica)
; ------------------------------------------------------------

; pacman_obter_origem_release
; Saida: RSI = URL base oficial de releases
pacman_obter_origem_release:
    lea rsi, [pacman_origem_release]
    ret

; pacman_pode_consultar_rede
; Etapa 1: sempre retorna nao.
; Saida: EAX=0 (nao permitido automaticamente), CF=1
pacman_pode_consultar_rede:
    mov eax, 0
    cmp byte [pacman_rede_habilitada], 1
    je .permitido
    mov eax, PAC_ERR_REDE
    mov [pacman_ultimo_erro], eax
    stc
    ret
.permitido:
    ; mesmo se habilitado no futuro, esta funcao nao executa consulta.
    mov eax, 1
    clc
    ret

; pacman_consultar_atualizacao_stub
; NUNCA faz rede nesta etapa.
; Saida: CF=1 e erro PAC_ERR_REDE (operacao desativada)
pacman_consultar_atualizacao_stub:
    mov eax, PAC_ERR_REDE
    call pacman_definir_erro
    stc
    ret

; pacman_baixar_pacote_stub
; NUNCA baixa nesta etapa.
; Saida: CF=1 e erro PAC_ERR_REDE
pacman_baixar_pacote_stub:
    mov eax, PAC_ERR_REDE
    call pacman_definir_erro
    stc
    ret

; pacman_aplicar_atualizacao_stub
; NUNCA aplica/substitui arquivos nesta etapa.
; Saida: CF=1 (desativado)
pacman_aplicar_atualizacao_stub:
    mov eax, PAC_ERR_IO
    call pacman_definir_erro
    stc
    ret

; ------------------------------------------------------------
; Utilitario: validacao de cabecalho + integridade de um pacote em memoria
; Entrada:
;   RSI = buffer PAC completo
;   RCX = tamanho total do buffer
; Saida: CF=0 pacote valido estruturalmente, CF=1 invalido
; ------------------------------------------------------------
pacman_validar_pac_memoria:
    push rax
    push rbx
    push rdx
    push r8
    push r9
    push r10
    push r11
    push rsi
    push rcx

    mov r10, rsi        ; base
    mov r11, rcx        ; tamanho total

    cmp r11, PAC_HEADER_TAMANHO
    jb .tamanho_invalido

    ; parse header
    call pacman_parsear_cabecalho
    jc .fim

    ; obter offsets/tamanhos
    mov eax, [pacman_hdr_buf + PAC_OFF_META_OFFSET]
    mov ebx, [pacman_hdr_buf + PAC_OFF_META_TAM]
    mov edx, [pacman_hdr_buf + PAC_OFF_TABELA_OFFSET]
    mov r8d, [pacman_hdr_buf + PAC_OFF_TABELA_TAM]
    mov r9d, [pacman_hdr_buf + PAC_OFF_PAYLOAD_OFFSET]
    ; validar limites basicos
    mov ecx, eax
    add ecx, ebx
    jc .tamanho_invalido
    cmp rcx, r11
    ja .tamanho_invalido

    mov ecx, edx
    add ecx, r8d
    jc .tamanho_invalido
    cmp rcx, r11
    ja .tamanho_invalido

    mov ecx, r9d
    add ecx, [pacman_hdr_buf + PAC_OFF_PAYLOAD_TAM]
    jc .tamanho_invalido
    cmp rcx, r11
    ja .tamanho_invalido

    ; validar integridade (metadata+tabela contiguos no formato v1)
    lea rsi, [pacman_hdr_buf]             ; header copiado
    lea rdx, [r10 + rax]                  ; metadata ptr (assume contiguo com tabela)
    mov ecx, ebx
    add ecx, r8d                          ; meta + tabela
    lea r8, [r10 + r9]                    ; payload ptr
    mov r9d, [pacman_hdr_buf + PAC_OFF_PAYLOAD_TAM]
    call pacman_verificar_integridade
    jc .fim

    ; assinatura (se presente): validar estrutura/politica
    mov ecx, [pacman_hdr_buf + PAC_OFF_ASSINATURA_TAM]
    mov eax, [pacman_hdr_buf + PAC_OFF_ASSINATURA_OFFSET]
    test ecx, ecx
    jz .ok
    ; verificar limites da assinatura
    mov edx, eax
    add edx, ecx
    jc .tamanho_invalido
    cmp rdx, r11
    ja .tamanho_invalido
    lea rsi, [r10 + rax]
    xor edx, edx
    call pacman_verificar_assinatura
    jc .fim

.ok:
    mov dword [pacman_ultimo_erro], PAC_OK
    clc
    jmp .fim

.tamanho_invalido:
    mov eax, PAC_ERR_TAMANHO
    call pacman_definir_erro
    stc

.fim:
    pop rcx
    pop rsi
    pop r11
    pop r10
    pop r9
    pop r8
    pop rdx
    pop rbx
    pop rax
    ret
