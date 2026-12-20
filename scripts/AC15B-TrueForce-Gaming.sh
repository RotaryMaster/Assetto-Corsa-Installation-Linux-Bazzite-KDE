#!/usr/bin/env bash
set -u
umask 077
P="$HOME/Projetos/AssettoCorsa-Linux"
R="$P/Relatorios"
T="$P/Scripts/ac15b-gaming-launch.sh"
fail() { printf 'RESULTADO=ABORTADO\nCAUSA=%s\n' "$*" >&2; exit 1; }
usage() { printf 'Uso: bash %s [--relatorio]\n' "$0" >&2; exit 2; }

if [[ ${1:-} == --relatorio ]]; then
    [[ $# == 1 ]] || usage
    MODO=RELATORIO
elif (( $# == 0 )); then
    MODO=INSTALACAO
else
    usage
fi
if [[ ! -d "$P" ]] || ! mkdir -p -- "$R"; then
    R="${TMPDIR:-/tmp}"
fi
LOG=$(mktemp "$R/AC15B-$MODO-XXXXXX.log") || fail "não foi possível criar o relatório"
(
    printf '=== AC15B | %s ===\n' "$MODO"
    date -Is
    if [[ $MODO == RELATORIO ]]; then
        shopt -s nullglob
        newest=""
        for f in "$P"/Relatorios/AC15B-Gaming-*.log; do
            [[ -f "$f" && ! -L "$f" ]] || continue
            if [[ -z "$newest" || "$f" -nt "$newest" ]]; then newest=$f; fi
        done
        [[ -n "$newest" ]] || fail "nenhum relatório AC15B do Gaming Mode; confira o atalho da Steam"
        printf 'SESSAO=%s\n' "$newest"
        grep -vE 'ld\.so:.*wrong ELF class' "$newest" || true
        exit 0
    fi

    [[ -d "$P" && -d "$P/Relatorios" && "$R" == "$P/Relatorios" ]] ||
        fail "pasta do projeto ou Relatorios indisponível"
    [[ -r "$P/Scripts/ac-session-supervisor.py" && -x "$HOME/.local/bin/logi-launch" ]] ||
        fail "cadeia original (supervisor/logi-launch) não encontrada"
    mkdir -p -- "$P/Scripts" || fail "não foi possível preparar Scripts"
    [[ ! -L "$T" ]] || fail "o destino é um link simbólico; nenhum arquivo substituído"
    current=$(mktemp "$P/Scripts/.ac15b-XXXXXX") || fail "não foi possível preparar candidato"
    trap 'rm -f -- "$current"' EXIT
    cat > "$current" <<'WRAPPER'
#!/usr/bin/env bash
# AC15B: executado somente como opção de lançamento do Assetto Corsa.
set -u
original_umask=$(umask)
umask 077
P="$HOME/Projetos/AssettoCorsa-Linux"
L="$HOME/.local/bin/logi-launch"
S="$P/Scripts/ac-session-supervisor.py"
B="$HOME/.local/bin"
legacy() {
    export LOGI_LAUNCH_LOG=/tmp/logi-launch.log
    umask "$original_umask"
    exec python3 "$S" "$L" "$@"
}

(( $# )) || { echo 'AC15B: %command% ausente' >&2; exit 2; }
desktop="${XDG_CURRENT_DESKTOP:-}:${XDG_SESSION_DESKTOP:-}"
case ":${desktop,,}:" in
    *:gamescope:*) ;;
    *) legacy "$@" ;;
esac
R="$P/Relatorios"
test -d "$R" || legacy "$@"
J=$(env -u LD_PRELOAD mktemp "$R/AC15B-Gaming-$(printf '%(%Y%m%d-%H%M%S)T' -1)-XXXXXX.log") || legacy "$@"
say() { printf '[AC15B] %s\n' "$*" >> "$J"; }
skip() {
    say "RESULTADO=CADEIA_ORIGINAL | CAUSA=$1"
    shift
    export LOGI_LAUNCH_LOG="$J"
    umask "$original_umask"
    exec python3 "$S" "$L" "$@"
}

say "INICIO=$(printf '%(%FT%T%z)T' -1) | DESKTOP=$desktop"
steam_marker=0
assetto_exe=0
for a in "$@"; do
    case "$a" in
        AppId=244210) steam_marker=1 ;;
        */assettocorsa/AssettoCorsa.exe|*/assettocorsa/acs.exe)
            [[ -f "$a" ]] && assetto_exe=1 ;;
    esac
done
(( steam_marker && assetto_exe )) || skip "Steam AppId e executável não confirmados" "$@"
for v in "${SteamAppId:-}" "${SteamGameId:-}"; do
    case "$v" in ''|0|244210) ;; *) skip "AppID do ambiente diverge de 244210" "$@" ;; esac
done

# Nunca redirecionar Proton para um prefixo adivinhado ou em outro disco.
prefix="${STEAM_COMPAT_DATA_PATH:-}"
expected="$HOME/.local/share/Steam/steamapps/compatdata/244210"
if [[ -z "$prefix" || ! "$prefix" -ef "$expected" ||
      ! -r "$prefix/config_info" || ! -r "$prefix/pfx/drive_c/logi-tf-relay.exe" ]]; then
    skip "prefixo Linux conhecido ou relay existente não confirmados" "$@"
fi
wine_root=$(env -u LD_PRELOAD awk 'match($0,/^\/.*\/files\//){print substr($0,1,RLENGTH-7); exit}' "$prefix/config_info")
[[ -n "$wine_root" && -x "$wine_root/files/bin/wine" ]] ||
    skip "Wine do Proton não confirmado pelo config_info" "$@"
[[ -z "${LOGI_LAUNCH_EXE:-}${LOGI_LAUNCH_ARGS:-}" &&
   ${LOGI_LAUNCH_TF_SIM:-1} == 1 &&
   ${LOGI_LAUNCH_HELPERS:-} != *logi-tf-relay* &&
   ( -z "${PROTON_ENABLE_HIDRAW:-}" || ${PROTON_ENABLE_HIDRAW:-} == 0 ) ]] ||
    skip "existe configuração explícita de helper, simulador ou HID" "$@"

for anchor in --launch-plan LOGI_LAUNCH_EXE LOGI_LAUNCH_ARGS STEAM_COMPAT_DATA_PATH; do
    env -u LD_PRELOAD grep -Fq -- "$anchor" "$L" || skip "logi-launch local não reconhecido: $anchor" "$@"
done
newpath="$B:$PATH"
planner=$(PATH="$newpath" command -v logi-wheel) ||
    skip "logi-wheel não encontrado nem em $B" "$@"
conf="${XDG_CONFIG_HOME:-$HOME/.config}/logi-wheel/games.conf"
if [[ -r "$conf" ]]; then
    cfg=$(env -u LD_PRELOAD awk '$1=="244210"{for(i=2;i<=NF;i++) if ($i ~ /^(hidraw|ffb|relay|texture|tfsim)=/) print $i; exit}' "$conf")
    while IFS= read -r setting; do
        case "$setting" in ''|hidraw=0|ffb=native|relay=assetto|texture=none|tfsim=1) ;;
            *) skip "games.conf tem ajuste diferente: $setting" "$@" ;;
        esac
    done <<< "$cfg"
fi
plan=$(env -u LD_PRELOAD PATH="$newpath" SteamAppId=244210 SteamGameId=244210 "$planner" --launch-plan 244210 2>>"$J") ||
    skip "logi-wheel não conseguiu montar o plano" "$@"
case $'\n'"$plan"$'\n' in
    *$'\nrelay=assetto\n'*) ;;
    *) skip "plano local não confirma relay=assetto" "$@" ;;
esac
while IFS= read -r setting; do
    case "$setting" in
        ffb=native|hidraw=|hidraw=0|texture=|texture=none|tfsim=1) ;;
        ffb=*|hidraw=*|texture=*|tfsim=*) skip "plano mudaria FFB, HID, textura ou simulador: $setting" "$@" ;;
    esac
done <<< "$plan"

# Passa o relay já existente à rotina do launcher, sem reinstalá-lo.
say "PLANO_LOCAL_VALIDADO=SIM | APPID=244210 | RELAY=assetto | FFB=native"
say "PREFIXO=$prefix"
say 'RESULTADO=CADEIA_CORRIGIDA_INICIADA | aguardando confirmação do relay e vibração em pista'
export PATH="$newpath" SteamAppId=244210 SteamGameId=244210 LOGI_LAUNCH_LOG="$J"
export LOGI_LAUNCH_EXE='c:\logi-tf-relay.exe' LOGI_LAUNCH_ARGS='--game assetto'
umask "$original_umask"
exec python3 "$S" "$L" "$@"
WRAPPER
    bash -n "$current" || fail "sintaxe do candidato inválida"
    if [[ -e "$T" ]] && ! cmp -s -- "$current" "$T"; then
        fail "já existe um AC15B diferente; preservado sem sobrescrever"
    fi
    if [[ ! -e "$T" ]]; then
        chmod 700 -- "$current" || fail "não foi possível ajustar permissões"
        # Instala só se o destino não existir; preserva qualquer edição concorrente.
        ln -T -- "$current" "$T" || fail "não foi possível instalar sem sobrescrever"
    fi
    [[ -x "$T" ]] || fail "wrapper já existente sem permissão de execução"
    printf 'RESULTADO=AC15B_PREPARADO_TESTE_REAL_PENDENTE\n'
    printf 'OPCOES_STEAM="%s" %%command%%\n' "$T"
    printf 'ROLLBACK_OPCOES_STEAM="%s" env LOGI_LAUNCH_LOG=/tmp/logi-launch.log python3 "%s" "%s" %%command%%\n' \
        "$P/Scripts/ac15a-gaming-diag.sh" "$P/Scripts/ac-session-supervisor.py" "$HOME/.local/bin/logi-launch"
    printf 'DRIVER_FFB_PREFIXO_E_OPCOES_STEAM_ALTERADOS_PELO_INSTALADOR=NAO\n'
) 2>&1 | tee "$LOG"
rc=("${PIPESTATUS[@]}")
printf 'RELATORIO=%s\n' "$LOG" | tee -a "$LOG"
if command -v wl-copy >/dev/null 2>&1; then
    if wl-copy < "$LOG"; then
        echo 'RELATÓRIO COPIADO'
    else
        echo "wl-copy falhou; relatório mantido em $LOG" >&2
    fi
else
    echo "wl-copy indisponível; relatório mantido em $LOG" >&2
fi
(( rc[1] == 0 )) || exit "${rc[1]}"
exit "${rc[0]}"
