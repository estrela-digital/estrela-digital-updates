#!/bin/bash
# Painel Estrela — instalar num servidor Ubuntu com UM SÓ comando:
#   sudo ./instalar.sh
# Corre-se dentro da pasta painel-estrela (já copiada para o servidor).
# Faz tudo sozinho: dependências, ffmpeg, cópia, serviço systemd,
# arranque e verificação. Pode correr-se mais do que uma vez: não
# apaga a base de dados nem os canais.
# DOIS MODOS (o instalador escolhe sozinho): se vier um binário
# «estrela-digital» junto ao instalador, instala o BINÁRIO (um só
# ficheiro + dados — como o O11, sem .py nem .html no disco); senão
# instala o código-fonte (venv + Flask, como antes).
#
# Variáveis (só para testes, não é preciso mexer):
#   DESTINO=/opt/painel-estrela  pasta onde fica instalado
#   PORTA=5000                   porta do painel
#   SERVICO=painel-estrela       nome do serviço systemd
#   HOST=0.0.0.0                 endereço onde o painel fica a ouvir
#   IDIOMA=en                    língua da interface (en/pt/fr/es; en por omissão)
# Licença: o painel identifica-se pelo NOME. O instalador pergunta o
# nome da licença (ou lê LICENCA_NOME, ou copia um ficheiro
# «licenca-nome» que venha junto ao instalador) e escreve-o em
# $DESTINO/licenca-nome (0600). O nome tem de estar na lista do
# servidor de licenças — sem nome, o painel binário não arranca.
# A impressão digital da máquina é impressa no fim (serve para
# criar uma licença amarrada a este servidor).
set -e
cd "$(dirname "$0")"
ORIGEM="$(pwd)"

if [ "$(id -u)" != "0" ]; then
    echo "ERRO: corre como root: sudo ./instalar.sh"
    exit 1
fi

DESTINO="${DESTINO:-/opt/painel-estrela}"
PORTA="${PORTA:-5000}"
SERVICO="${SERVICO:-painel-estrela}"
HOST="${HOST:-0.0.0.0}"
# Língua da interface (i18n): IDIOMA=xx no comando, ou pergunta
# (só se houver terminal); sem resposta, fica o inglês (en).
IDIOMA="${IDIOMA:-}"
if [ -z "$IDIOMA" ] && [ -t 0 ]; then
    printf "Língua do painel (en/pt/fr/es) [en]: "
    read -r IDIOMA
fi
IDIOMA="${IDIOMA:-en}"
case "$IDIOMA" in
    en|pt|fr|es) ;;
    *) echo "ERRO: língua inválida: $IDIOMA (usa en, pt, fr ou es)"; exit 1 ;;
esac
echo "Língua da interface: $IDIOMA"

echo "== Painel Estrela — instalar em $DESTINO (porta $PORTA) =="

echo "-- a instalar dependências (python3, venv, ffmpeg, curl, rsync) --"
export DEBIAN_FRONTEND=noninteractive
# Se outro apt estiver a correr (ex. atualização automática), esperar e tentar de novo.
APT_OK=0
for i in 1 2 3 4 5 6; do
    if apt-get update -qq && apt-get install -y -qq python3 python3-venv ffmpeg curl rsync; then
        APT_OK=1
        break
    fi
    echo "O apt está ocupado ou falhou, a tentar de novo ($i/6)..."
    sleep 10
done
if [ "$APT_OK" != "1" ]; then
    echo "ERRO: não consegui instalar as dependências com o apt."
    exit 1
fi

echo "-- a instalar o ffmpeg 8.1 (build estático BtbN, DRM multi-chave) --"
# O ffmpeg do Ubuntu 24.04 é o 6.1.1 e só tem -cenc_decryption_key
# (uma só chave). O painel precisa de -cenc_decryption_keys (várias
# chaves KID=KEY), que só existe a partir do ffmpeg 8.1 — o 7.1.1 NÃO
# a tem (verificado 2026-12-02: o PPA ubuntuhandbook1/ffmpeg7 instala
# o 7.1.1 mas a opção plural não existe nele; ver PLANO.md §23).
# Fontes tentadas 2026-12-02: o johnvansickle 7.0.2 estático dá
# segfault neste servidor (não usar); o PPA savoury1/ffmpeg7 não
# instala (falta o libplacebo360, que só existe no PPA privado
# dele); compilar o 8.1.4 do código-fonte funciona mas demora
# ~5 min e precisa de libxml2-dev para o demuxer DASH (sem ela o
# ffmpeg nem sequer tem o demuxer DASH). O build estático do BtbN
# funciona e não dá segfault — e é o que fica instalado aqui.
# O repo mudou de nome: BtbN/FFmpeg-Builds passou a
# FFmpeg-Builds/FFmpeg-Builds (o URL antigo dá 404). Fica em
# /usr/local/bin, à frente do /usr/bin no PATH; o 6.1.1 do apt
# fica como reserva em /usr/bin/ffmpeg. Verificação SHA256 com o
# checksums.sha256 da release + versão e opção plural depois de
# instalar. NOTA: a versão deste build é «n8.1.3-...» (o «n» é do
# git) e o painel só deteta o plural com «ffmpeg version X.Y»
# limpo — por isso, com este build, o painel usa por agora a
# chave singular (o canal funciona como antes); o plural só entra
# quando o painel juntar as chaves com «:» em vez de «,» (ver
# PLANO.md §23) — trabalho do painel, não do instalador.
FFMPEG_URL="https://github.com/FFmpeg-Builds/FFmpeg-Builds/releases/download/latest/ffmpeg-n8.1-latest-linux64-gpl-8.1.tar.xz"
FFMPEG_SUMS="https://github.com/FFmpeg-Builds/FFmpeg-Builds/releases/download/latest/checksums.sha256"
FFMPEG_OK=0
for i in 1 2 3; do
    rm -rf /tmp/ffmpeg-n8.1.tar.xz /tmp/ffmpeg-n8.1 /tmp/ffmpeg-checksums.sha256
    if curl -sL --max-time 180 -o /tmp/ffmpeg-n8.1.tar.xz "$FFMPEG_URL" \
        && curl -sL --max-time 60 -o /tmp/ffmpeg-checksums.sha256 "$FFMPEG_SUMS" \
        && (cd /tmp && sha256sum -c <(grep "ffmpeg-n8.1-latest-linux64-gpl-8.1.tar.xz" ffmpeg-checksums.sha256 | sed "s|ffmpeg-n8.1-latest-linux64-gpl-8.1.tar.xz|ffmpeg-n8.1.tar.xz|")) \
        && mkdir -p /tmp/ffmpeg-n8.1 && tar -xJf /tmp/ffmpeg-n8.1.tar.xz -C /tmp/ffmpeg-n8.1 \
        && cp /tmp/ffmpeg-n8.1/*/bin/ffmpeg /tmp/ffmpeg-n8.1/*/bin/ffprobe /usr/local/bin/ \
        && chmod +x /usr/local/bin/ffmpeg /usr/local/bin/ffprobe \
        && /usr/local/bin/ffmpeg -version 2>/dev/null | head -1 | grep -Eq "ffmpeg version (n)?[89]" \
        && /usr/local/bin/ffmpeg -hide_banner -h demuxer=dash 2>/dev/null | grep -q "cenc_decryption_keys"; then
        FFMPEG_OK=1
        break
    fi
    echo "O ffmpeg 8.1 falhou a instalar/verificar, a tentar de novo ($i/3)..."
    sleep 5
done
rm -rf /tmp/ffmpeg-n8.1.tar.xz /tmp/ffmpeg-n8.1 /tmp/ffmpeg-checksums.sha256
if [ "$FFMPEG_OK" != "1" ]; then
    echo "AVISO: não consegui instalar o ffmpeg 8.1 — fica o ffmpeg do apt (o painel usa a chave singular)."
else
    echo "ffmpeg 8.1 instalado em /usr/local/bin: $(/usr/local/bin/ffmpeg -version 2>/dev/null | head -1)"
fi

echo "-- a copiar o painel para $DESTINO --"
mkdir -p "$DESTINO"
# A base de dados e as pastas de trabalho ficam sempre no destino.
# As pastas de trabalho ficam DE FORA do binário, à vista e com
# acesso (ordem do dono, 2026-12-02): os logos dos providers
# (dados/uploads/), os scripts dos providers (dados/scripts/) e
# as chaves (dados/keys.txt) — quem instala mete lá os ficheiros.
mkdir -p "$DESTINO/dados/logs" "$DESTINO/dados/uploads" \
    "$DESTINO/dados/scripts" "$DESTINO/dados/backups" \
    "$DESTINO/dados/recordings" "$DESTINO/hls"
# MODO BINÁRIO (o normal daqui para a frente): só o binário + dados.
# Nada de .py nem .html no disco — o código e os templates vão
# cifrados dentro do binário. O nome da licença (licenca-nome) e
# o keys.txt ficam fora (ficheiros, como no O11).
if [ -f "$ORIGEM/estrela-digital" ]; then
    echo "Modo binário: a instalar $ORIGEM/estrela-digital"
    cp "$ORIGEM/estrela-digital" "$DESTINO/estrela-digital"
    chmod 755 "$DESTINO/estrela-digital"
    ARRANQUE="$DESTINO/estrela-digital"
else
    echo "Modo código-fonte (sem binário junto ao instalador)"
    # Copia tudo menos o ambiente virtual, a base de dados, os HLS e caches.
    # Ficheiros de teste e de build NUNCA vão para o servidor (ordem do
    # dono, 2026-12-02): a pasta testes/ foi apagada e os testes soltos
    # (teste_*.py, verificar_*.py, shot_*.py, fix_largura.py) também.
    # A pasta build/ também não vai: tem as ferramentas de compilação,
    # a chave privada das licenças e a credencial mestra — nunca saem daqui.
    # O atualizacao.json (endereço/token da fonte de atualização) e o
    # licencas.json (servidor de licenças) também NUNCA vão em claro
    # numa instalação: o primeiro só entra cifrado dentro do binário,
    # o segundo fica no servidor de licenças.
    rsync -a --delete --exclude 'venv/' --exclude 'dados/' --exclude 'hls/' \
        --exclude '__pycache__/' --exclude '*.pyc' \
        --exclude 'testes/' --exclude 'teste_*.py' --exclude 'verificar_*.py' \
        --exclude 'shot_*.py' --exclude 'fix_largura.py' --exclude 'build/' \
        --exclude 'estrela-digital' \
        --exclude 'atualizacao.json' --exclude 'licencas.json' \
        "$ORIGEM/" "$DESTINO/"
    echo "-- a criar o ambiente virtual e a instalar o Flask --"
    if [ ! -d "$DESTINO/venv" ]; then
        python3 -m venv "$DESTINO/venv"
    fi
    "$DESTINO/venv/bin/pip" install -q -r "$DESTINO/requirements.txt"
    ARRANQUE="$DESTINO/venv/bin/python $DESTINO/app.py"
fi

# HLS em memória (zero ficheiros): o painel já não escreve segmentos
# .ts nem playlist .m3u8 em disco — o ffmpeg escreve-os por HTTP PUT
# para um servidor local e o painel guarda-os em RAM (como o O11).
# Por isso já não é preciso o tmpfs na pasta hls/ (a pasta fica, vazia,
# só por compatibilidade). Se uma instalação antiga tiver a entrada no
# /etc/fstab, ela fica sem efeito prático (a pasta fica vazia).

echo "-- licença (nome) --"
# O nome da licença vem de 3 sítios, por ordem: LICENCA_NOME no
# comando, um ficheiro «licenca-nome» junto ao instalador, ou a
# pergunta (só com terminal). Um ficheiro «licenca» antigo (do
# modelo por ficheiro assinado, obsoleto) já não serve para nada:
# não se copia nem se usa.
NOME_LICENCA="${LICENCA_NOME:-}"
if [ -z "$NOME_LICENCA" ] && [ -f "$ORIGEM/licenca-nome" ]; then
    NOME_LICENCA="$(head -n 1 "$ORIGEM/licenca-nome" | tr -d '\r\n')"
fi
if [ -z "$NOME_LICENCA" ] && [ -t 0 ]; then
    printf "Nome da licença: "
    read -r NOME_LICENCA
fi
if [ -n "$NOME_LICENCA" ]; then
    printf '%s\n' "$NOME_LICENCA" > "$DESTINO/licenca-nome"
    chmod 600 "$DESTINO/licenca-nome"
    echo "Nome da licença guardado em $DESTINO/licenca-nome"
elif [ -f "$DESTINO/licenca-nome" ]; then
    echo "Nome da licença já existe em $DESTINO/licenca-nome (mantido)"
else
    echo "AVISO: sem nome de licença. Sem ele, o painel binário NÃO arranca."
    echo "Escreve o nome (o mesmo que está na lista do servidor de"
    echo "licenças) em $DESTINO/licenca-nome e reinicia o serviço:"
    echo "  systemctl restart $SERVICO"
fi
# A impressão digital da máquina (para licenças amarradas): a mesma
# fórmula do painel (licenca.impressao_digital_maquina) em stdlib —
# funciona sem venv, em modo binário e em modo código.
IMPRESSAO=$(python3 -c "import hashlib, platform, uuid; m = uuid.getnode(); t = ':'.join('%02x' % ((m >> (8 * i)) & 0xFF) for i in range(5, -1, -1)); print(hashlib.sha256(('%s:%s' % (platform.node() or 'sem-nome', t)).encode()).hexdigest())" 2>/dev/null || true)
if [ -n "$IMPRESSAO" ]; then
    echo "Impressão digital desta máquina (para licenças amarradas): $IMPRESSAO"
fi

echo "-- a criar o serviço systemd ($SERVICO) --"
# Chave de sessão (R4): uma chave forte aleatória, guardada num
# ficheiro de ambiente só legível pelo root. Sem ela, o painel
# usava o valor por omissão do código («estrela-segredo-mudar»),
# que qualquer pessoa que lesse o código conhecia. Numa
# reinstalação a chave NÃO muda (as sessões continuam válidas).
mkdir -p /etc/painel-estrela
if [ ! -s /etc/painel-estrela/ambiente ]; then
    python3 -c "import secrets; print('ESTRELA_SECRET=' + secrets.token_hex(32))" > /etc/painel-estrela/ambiente
    chmod 600 /etc/painel-estrela/ambiente
    echo "Chave de sessão nova gerada em /etc/painel-estrela/ambiente"
fi
# Língua da interface (i18n): fica no mesmo ficheiro de ambiente
# (só root lê). Corre sempre — uma reinstalação com outro IDIOMA
# muda a língua sem tocar na chave de sessão.
if grep -q "^ESTRELA_IDIOMA=" /etc/painel-estrela/ambiente 2>/dev/null; then
    sed -i "s/^ESTRELA_IDIOMA=.*/ESTRELA_IDIOMA=$IDIOMA/" /etc/painel-estrela/ambiente
else
    echo "ESTRELA_IDIOMA=$IDIOMA" >> /etc/painel-estrela/ambiente
fi
chmod 600 /etc/painel-estrela/ambiente
cat > "/etc/systemd/system/$SERVICO.service" <<EOF
[Unit]
Description=Painel Estrela — painel de fontes de canais
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=root
WorkingDirectory=$DESTINO
Environment=HOST=$HOST
Environment=PORTA=$PORTA
EnvironmentFile=/etc/painel-estrela/ambiente
ExecStart=$ARRANQUE
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable -q "$SERVICO"
systemctl restart "$SERVICO"

echo "-- a verificar se o painel responde --"
OK=0
for i in $(seq 1 12); do
    CODIGO=$(curl -s -o /dev/null -w "%{http_code}" --max-time 5 "http://127.0.0.1:$PORTA/login" || true)
    if [ "$CODIGO" = "200" ]; then
        OK=1
        break
    fi
    sleep 2
done

if [ "$OK" != "1" ]; then
    echo "ERRO: o painel não respondeu em http://127.0.0.1:$PORTA/login"
    echo "Vê o log com: journalctl -u $SERVICO -n 50"
    exit 1
fi

echo ""
echo "== Painel Estrela instalado e a correr =="
echo "Abrir no navegador: http://<IP-do-servidor>:$PORTA"
echo "Login por omissão: admin / estrela123  (mudar a senha no primeiro login)"
echo "Serviço: systemctl status $SERVICO | journalctl -u $SERVICO -f"
