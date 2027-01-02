#!/usr/bin/env bash
set -u

# ============================================================
# MailOS Beta v0.4 compilação 0.16.2027
# Script de compilação automatizada
# ============================================================

RAIZ_PROJETO="$(cd "$(dirname "$0")" && pwd)"
DIRETORIO_SAIDA="$RAIZ_PROJETO/iso"

NOME_ISO="MailOS.iso"
CAMINHO_ISO="$RAIZ_PROJETO/$NOME_ISO"

mensagem() {
    echo "[MailOS] $1"
}

erro() {
    echo "[ERRO] $1" >&2
}

verificar_ferramenta() {
    local ferramenta="$1"
    if ! command -v "$ferramenta" >/dev/null 2>&1; then
        erro "Ferramenta obrigatória não encontrada: $ferramenta"
        erro "Instale a ferramenta e tente novamente."
        exit 1
    fi
}

limpar_pasta_iso() {
    rm -rf "$DIRETORIO_SAIDA"
    mkdir -p "$DIRETORIO_SAIDA"
    mkdir -p "$DIRETORIO_SAIDA/inicializacao"
    mkdir -p "$DIRETORIO_SAIDA/programas"
    mkdir -p "$DIRETORIO_SAIDA/interface"
    mkdir -p "$DIRETORIO_SAIDA/imagens"
}

compilar_componente() {
    local nome="$1"
    local origem="$2"
    local destino="$3"

    mensagem "Compilando ${nome}..."
    nasm -f bin "$origem" -o "$destino"
    local codigo=$?
    if [ $codigo -ne 0 ]; then
        erro "Falha ao compilar ${nome}."
        exit 1
    fi

    if [ ! -f "$destino" ]; then
        erro "Arquivo binário não foi gerado: $destino"
        exit 1
    fi

    mensagem "${nome} compilado com sucesso: $(basename "$destino")"
}

gerar_iso() {
    mensagem "Organizando arquivos da ISO..."

    if [ ! -f "$DIRETORIO_SAIDA/inicializacao/CARREGADOR" ] || [ ! -f "$DIRETORIO_SAIDA/NUCLEO" ] || [ ! -f "$DIRETORIO_SAIDA/programas/TERMINAL" ] || [ ! -f "$DIRETORIO_SAIDA/programas/INSTALADOR" ] || [ ! -f "$DIRETORIO_SAIDA/programas/PAC" ]; then
        erro "Falha ao organizar arquivos para a ISO."
        exit 1
    fi

    mensagem "Gerando imagem ISO inicializável (ISO9660 + El Torito)..."

    if command -v xorriso >/dev/null 2>&1; then
        xorriso -as mkisofs \
            -R -J \
            -iso-level 2 \
            -V "MAILOS" \
            -b inicializacao/CARREGADOR \
            -no-emul-boot \
            -boot-load-size 8 \
            -boot-info-table \
            -o "$CAMINHO_ISO" \
            "$DIRETORIO_SAIDA"
        local codigo=$?
        if [ $codigo -ne 0 ]; then
            erro "Falha ao gerar ISO com xorriso."
            exit 1
        fi
    elif command -v genisoimage >/dev/null 2>&1; then
        genisoimage \
            -R -J \
            -iso-level 2 \
            -V "MAILOS" \
            -b inicializacao/CARREGADOR \
            -no-emul-boot \
            -boot-load-size 8 \
            -boot-info-table \
            -o "$CAMINHO_ISO" \
            "$DIRETORIO_SAIDA"
        local codigo=$?
        if [ $codigo -ne 0 ]; then
            erro "Falha ao gerar ISO com genisoimage."
            exit 1
        fi
    elif command -v mkisofs >/dev/null 2>&1; then
        mkisofs \
            -R -J \
            -iso-level 2 \
            -V "MAILOS" \
            -b inicializacao/CARREGADOR \
            -no-emul-boot \
            -boot-load-size 8 \
            -boot-info-table \
            -o "$CAMINHO_ISO" \
            "$DIRETORIO_SAIDA"
        local codigo=$?
        if [ $codigo -ne 0 ]; then
            erro "Falha ao gerar ISO com mkisofs."
            exit 1
        fi
    else
        erro "Nenhuma ferramenta de geração de ISO encontrada (xorriso, genisoimage ou mkisofs)."
        exit 1
    fi

    if [ ! -f "$CAMINHO_ISO" ]; then
        erro "A ISO não foi gerada."
        exit 1
    fi
}

gerar_pacote_local() {
    local ferramenta_pac="$RAIZ_PROJETO/ferramentas/pac/pac_tool.py"
    local spec_pac="$RAIZ_PROJETO/ferramentas/pac/pacotes.json"
    local saida_pac="$RAIZ_PROJETO/pacotes/gerados"
    local manifesto_pac="$RAIZ_PROJETO/pacotes/manifesto.json"

    if [ ! -f "$ferramenta_pac" ] || [ ! -f "$spec_pac" ]; then
        mensagem "Gerenciador PAC: ferramenta/spec não encontrada; pulando geração do .pac."
        return 0
    fi

    if ! command -v python3 >/dev/null 2>&1; then
        erro "python3 não encontrado; não foi possível gerar o pacote .pac."
        exit 1
    fi

    mensagem "Gerando/substituindo pacote .pac local (sem publicar)..."
    mkdir -p "$saida_pac"

    local commit_local
    commit_local="$(git -C "$RAIZ_PROJETO" rev-parse --short HEAD 2>/dev/null || echo local-dev)"

    python3 "$ferramenta_pac" build \
        --root "$RAIZ_PROJETO" \
        --spec "$spec_pac" \
        --out "$saida_pac" \
        --manifest "$manifesto_pac" \
        --source-commit "$commit_local" \
        --force
    local codigo=$?
    if [ $codigo -ne 0 ]; then
        erro "Falha ao gerar o pacote .pac."
        exit 1
    fi

    mensagem "Pacote .pac gerado/substituído em: $saida_pac (sem publicação)."
}

principal() {
    mensagem "Iniciando compilação do MailOS Beta v0.4 compilação 0.16.2027..."
    mensagem "Diretório do projeto: $RAIZ_PROJETO"

    verificar_ferramenta nasm

    limpar_pasta_iso

    compilar_componente "carregador de inicialização (ISO)" "$RAIZ_PROJETO/carregador/carregador.asm" "$DIRETORIO_SAIDA/inicializacao/CARREGADOR"
    compilar_componente "MBR de disco" "$RAIZ_PROJETO/carregador/mbr_disco.asm" "$DIRETORIO_SAIDA/inicializacao/MBRDISCO"
    compilar_componente "stage2 de disco" "$RAIZ_PROJETO/carregador/stage2_disco.asm" "$DIRETORIO_SAIDA/inicializacao/STAGE2"
    compilar_componente "núcleo híbrido" "$RAIZ_PROJETO/nucleo/nucleo.asm" "$DIRETORIO_SAIDA/NUCLEO"
    compilar_componente "terminal" "$RAIZ_PROJETO/terminal/terminal.asm" "$DIRETORIO_SAIDA/programas/TERMINAL"
    compilar_componente "interface gráfica" "$RAIZ_PROJETO/interface/interface.asm" "$DIRETORIO_SAIDA/interface/INTERFACE"
    compilar_componente "instalador" "$RAIZ_PROJETO/instalador/instalador.asm" "$DIRETORIO_SAIDA/programas/INSTALADOR"
    compilar_componente "gerenciador PAC" "$RAIZ_PROJETO/pac/pac.asm" "$DIRETORIO_SAIDA/programas/PAC"

    if [ -f "$RAIZ_PROJETO/logo.jpg" ]; then
        cp "$RAIZ_PROJETO/logo.jpg" "$DIRETORIO_SAIDA/imagens/logo.jpg"
        mensagem "Imagem copiada: imagens/logo.jpg"
    else
        erro "Arquivo logo.jpg não encontrado na raiz do projeto."
        exit 1
    fi

    gerar_iso

    gerar_pacote_local

    mensagem "Compilação concluída com sucesso."
    mensagem "ISO gerada em: $CAMINHO_ISO"
}

principal "$@"
