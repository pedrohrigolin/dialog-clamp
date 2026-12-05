#!/bin/sh
# shellcheck shell=bash

# ==============================================================================
# demo.sh
# Interactive bilingual (EN / PT-BR) showcase for dialog-clamp.sh
# @uthor: Pedro Rigolin
# ==============================================================================
#
# Re-exec under bash or zsh when invoked via /bin/sh (e.g. ./demo.sh),
# gracefully handling environments where only one of them is installed.
# ==============================================================================
if [ -z "${BASH_VERSION:-}" ] && [ -z "${ZSH_VERSION:-}" ]; then
    if command -v bash >/dev/null 2>&1; then
        exec bash "$0" "$@"
    elif command -v zsh >/dev/null 2>&1; then
        exec zsh "$0" "$@"
    else
        case "${LC_ALL:-${LC_MESSAGES:-${LANG:-${LANGUAGE:-}}}}" in
            [Pp][Tt]*)
                echo "Erro: 'bash' ou 'zsh' é necessário para executar esta demo." >&2
                ;;
            *)
                echo "Error: 'bash' or 'zsh' is required to run this demo." >&2
                ;;
        esac
        exit 1
    fi
fi

[ -n "${ZSH_VERSION:-}" ] && emulate ksh

set -euo pipefail

# ==============================================================================
# LANGUAGE DETECTION & CLI ARGUMENTS
# ==============================================================================
normalize_lang() {
    case "${1:-}" in
        [Pp][Tt]|[Pp][Tt][_-]*) echo "pt" ;;
        [Ee][Nn]|[Ee][Nn][_-]*) echo "en" ;;
        *) return 1 ;;
    esac
}

detect_lang() {
    local locale="${LC_ALL:-${LC_MESSAGES:-${LANG:-${LANGUAGE:-}}}}"
    locale="${locale%%:*}"
    locale="${locale%%.*}"
    locale="${locale%%@*}"
    case "$locale" in
        [Pp][Tt]|[Pp][Tt][_-]*) echo "pt" ;;
        *)                      echo "en" ;;
    esac
}

UI_LANG=""
SHOW_HELP=0

while [ $# -gt 0 ]; do
    case "$1" in
        -l|--lang)
            if [ -z "${2:-}" ]; then
                echo "Error: missing value for $1 (expected: en or pt)" >&2
                exit 1
            fi
            if ! UI_LANG=$(normalize_lang "$2"); then
                echo "Error: unsupported language '$2' (supported: en, pt)" >&2
                exit 1
            fi
            shift 2
            ;;
        --lang=*)
            if ! UI_LANG=$(normalize_lang "${1#*=}"); then
                echo "Error: unsupported language '${1#*=}' (supported: en, pt)" >&2
                exit 1
            fi
            shift
            ;;
        -h|--help)
            SHOW_HELP=1
            shift
            ;;
        *)
            echo "Error: unknown option '$1' (use --help for usage)" >&2
            exit 1
            ;;
    esac
done

[ -z "$UI_LANG" ] && UI_LANG=$(detect_lang)

# ==============================================================================
# LOCALIZED STRINGS (en / pt-BR) — compatible with Bash 3.2+ and Zsh
# ==============================================================================
load_strings() {
    case "$UI_LANG" in
        pt)
            T_HELP_USAGE="Uso: $0 [--lang en|pt]"
            T_HELP_DESC="Demonstração interativa dos widgets do dialog(1) usando dialog-clamp.sh."
            T_HELP_OPTS="Opções:
  -l, --lang <en|pt>   Define o idioma da interface (padrão: automático)
  -h, --help           Exibe esta ajuda"

            T_ERR_DIALOG="Erro: a ferramenta 'dialog' não está instalada neste sistema."
            T_ERR_INSTALL="Instale o pacote 'dialog' antes de executar esta demonstração."
            T_ERR_LIB="Erro: arquivo dialog-clamp.sh não encontrado em:"

            T_BTN_OK=" OK "
            T_BTN_SELECT=" Abrir "
            T_BTN_EXIT=" Sair "
            T_BTN_YES=" Sim "
            T_BTN_NO=" Não "
            T_BTN_CANCEL=" Voltar "

            T_MAIN_TITLE=" Demonstração do dialog-clamp "
            T_MAIN_HEAD="Redimensione o terminal entre as caixas e abra um exemplo:"
            T_LBL_SHELL="Shell ativo"
            T_LBL_TERM="Terminal"
            T_LBL_MARGINS="Margens"
            T_LBL_ASKED="Pedido"
            T_LBL_RESULT="Resultado"

            T_MENU_1="Msgbox pequeno (10x50 — cabe com folga)"
            T_MENU_2="Msgbox gigante (50x150 — sofre clamp pro terminal)"
            T_MENU_3="Msgbox maximizado ('auto' 'auto')"
            T_MENU_4="Menu longo de 20 itens (35x80x20 — lista proporcional)"
            T_MENU_5="Menu maximizado ('auto' 'auto' 'auto' -> altura - 8)"
            T_MENU_6="Checklist (22x72x10 — múltipla escolha com Espaço)"
            T_MENU_7="Radiolist (20x68x8 — escolha única)"
            T_MENU_8="Yes/No e Inputbox em sequência"
            T_MENU_9="Gauge / Barra de progresso (10x62x0 — 3º arg = 0)"
            T_MENU_10="Auto-size nativo do dialog (0x0 — sem margem)"
            T_MENU_11="Ajustar margens em tempo real (testar customização)"
            T_MENU_12="Alternar idioma (Português -> English)"

            T_SMALL_TITLE=" Msgbox Pequeno (Sem Clamp) "
            T_SMALL_BODY="Quando o tamanho pedido já cabe dentro da área útil (terminal - margens), o dialog_clamp mantém os valores exatos."

            T_HUGE_TITLE=" Msgbox Gigante (Com Clamp) "
            T_HUGE_BODY="Este diálogo pediu 50 linhas por 150 colunas!

Em um terminal menor (como 80x24 ou console serial), o dialog tradicional falharia ou cortaria a caixa fora da tela.

Com o dialog_clamp, a caixa foi limitada automaticamente respeitando o backtitle no topo, a sombra e o respiro lateral."

            T_AUTO_TITLE=" Msgbox Maximizado (auto) "
            T_AUTO_BODY="Passando 'auto' na altura e largura, o diálogo ocupa toda a área útil disponível no terminal atual, descontando as margens configuradas."

            T_TALL_MENU_TITLE=" Menu Proporcional (20 itens) "
            T_TALL_MENU_MSG="Quando a altura da caixa precisa ser reduzida, a altura interna da lista acompanha na mesma proporção:"
            T_AUTO_MENU_TITLE=" Menu Maximizado (auto auto auto) "
            T_AUTO_MENU_MSG="Com 'auto' nos 3 argumentos, a lista recebe (altura_da_caixa - 8), reservando espaço para bordas, texto e botões:"
            T_ITEM_WORD="Opção de demonstração número"

            T_CHECK_TITLE=" Checklist (Múltipla Escolha) "
            T_CHECK_MSG="Use ESPAÇO para marcar/desmarcar itens (3º argumento controla a lista):"
            T_CHK_1="Limitar altura ao terminal"
            T_CHK_2="Limitar largura ao terminal"
            T_CHK_3="Escalar lista proporcionalmente"
            T_CHK_4="Proteger contra 0x0 em porta serial"
            T_CHK_5="Suportar stdin redirecionado (/dev/tty)"
            T_CHK_6="Compatível com set -euo pipefail"
            T_CHK_RESULT_TITLE=" Itens Selecionados "
            T_CHK_NONE="(nenhum item selecionado)"

            T_RADIO_TITLE=" Radiolist (Escolha Única) "
            T_RADIO_MSG="Escolha um perfil de terminal típico para ver como cada caso funciona:"
            T_RAD_1="Console Serial / UART (80x24 fallback)"
            T_RAD_2="SSH padrão em janela média (100x30)"
            T_RAD_3="Monitor Full HD maximizado (180x50)"
            T_RAD_4="Painel dividido no tmux (60x18)"
            T_RAD_RESULT_TITLE=" Perfil Escolhido "

            T_YESNO_TITLE=" Confirmação (Yes/No) "
            T_YESNO_MSG="Deseja abrir um Inputbox em seguida para testar entrada de texto com largura limitada pelo dialog_clamp?"
            T_INPUT_TITLE=" Entrada de Texto (Inputbox) "
            T_INPUT_MSG="Digite um texto qualquer (pedido: 10x64):"
            T_INPUT_DEFAULT="Olá do dialog-clamp!"
            T_INPUT_RESULT_TITLE=" Texto Digitado "

            T_GAUGE_TITLE=" Barra de Progresso (Gauge) "
            T_GAUGE_STEP_1="Medindo terminal via stty stdin / /dev/tty..."
            T_GAUGE_STEP_2="Calculando margens e limites mínimos..."
            T_GAUGE_STEP_3="Ajustando dimensões da caixa..."
            T_GAUGE_STEP_4="Concluído!"

            T_ZERO_TITLE=" Auto-size Nativo (0 0) "
            T_ZERO_BODY="Passando 0, o dialog_clamp repassa 0 direto para o dialog calcular sozinho pelo tamanho do texto (sem aplicar margem)."

            T_MARGIN_TITLE=" Customizar Margens (Ao Vivo) "
            T_MARGIN_MSG="Escolha uma predefinição de DIALOG_CLAMP_MARGIN_ROWS x COLS:"
            T_MARGIN_OPT_1="Padrão (6 linhas x 8 colunas)"
            T_MARGIN_OPT_2="Compacto para telas pequenas (4 linhas x 4 colunas)"
            T_MARGIN_OPT_3="Folgado / mais respiro (8 linhas x 12 colunas)"
            T_MARGIN_OPT_4="Vertical maior / lateral justa (8 linhas x 4 colunas)"
            T_MARGIN_APPLIED="Margens atualizadas para"
            ;;

        *)
            T_HELP_USAGE="Usage: $0 [--lang en|pt]"
            T_HELP_DESC="Interactive showcase of dialog(1) widgets powered by dialog-clamp.sh."
            T_HELP_OPTS="Options:
  -l, --lang <en|pt>   Set interface language (default: auto-detect)
  -h, --help           Show this help message"

            T_ERR_DIALOG="Error: 'dialog' is not installed on this system."
            T_ERR_INSTALL="Please install 'dialog' before running this demo."
            T_ERR_LIB="Error: dialog-clamp.sh not found at:"

            T_BTN_OK=" OK "
            T_BTN_SELECT=" Open "
            T_BTN_EXIT=" Exit "
            T_BTN_YES=" Yes "
            T_BTN_NO=" No "
            T_BTN_CANCEL=" Back "

            T_MAIN_TITLE=" dialog-clamp Interactive Demo "
            T_MAIN_HEAD="Resize the terminal between boxes and open an example:"
            T_LBL_SHELL="Active shell"
            T_LBL_TERM="Terminal"
            T_LBL_MARGINS="Margins"
            T_LBL_ASKED="Asked"
            T_LBL_RESULT="Result"

            T_MENU_1="Small msgbox (10x50 — fits comfortably)"
            T_MENU_2="Huge msgbox (50x150 — clamped to terminal)"
            T_MENU_3="Maximized msgbox ('auto' 'auto')"
            T_MENU_4="Tall 20-item menu (35x80x20 — proportional list)"
            T_MENU_5="Maximized menu ('auto' 'auto' 'auto' -> height - 8)"
            T_MENU_6="Checklist (22x72x10 — multi-select with Space)"
            T_MENU_7="Radiolist (20x68x8 — single choice)"
            T_MENU_8="Yes/No followed by Inputbox"
            T_MENU_9="Gauge / Progress bar (10x62x0 — 3rd arg = 0)"
            T_MENU_10="Native dialog auto-size (0x0 — no margin)"
            T_MENU_11="Tweak margins live (test customization)"
            T_MENU_12="Switch language (English -> Português)"

            T_SMALL_TITLE=" Small Msgbox (Unclamped) "
            T_SMALL_BODY="When the requested size already fits inside the usable area (terminal - margins), dialog_clamp keeps the exact numbers."

            T_HUGE_TITLE=" Huge Msgbox (Clamped) "
            T_HUGE_BODY="This dialog asked for 50 rows by 150 columns!

On a smaller terminal (such as 80x24 or a serial console), plain dialog would either fail with an error or clip off-screen.

With dialog_clamp, the box is automatically capped while preserving room for the top backtitle, drop shadow, and side padding."

            T_AUTO_TITLE=" Maximized Msgbox (auto) "
            T_AUTO_BODY="Passing 'auto' for height and width expands the dialog to fill the entire usable terminal area minus the configured margins."

            T_TALL_MENU_TITLE=" Proportional Menu (20 items) "
            T_TALL_MENU_MSG="When the box height has to be reduced, the inner list height scales down in the exact same proportion:"
            T_AUTO_MENU_TITLE=" Maximized Menu (auto auto auto) "
            T_AUTO_MENU_MSG="With 'auto' for all 3 arguments, the list height becomes (box_height - 8), leaving room for borders, prompt, and buttons:"
            T_ITEM_WORD="Demo menu option number"

            T_CHECK_TITLE=" Checklist (Multi-Select) "
            T_CHECK_MSG="Press SPACE to toggle items (3rd argument controls list height):"
            T_CHK_1="Clamp box height to terminal"
            T_CHK_2="Clamp box width to terminal"
            T_CHK_3="Scale list height proportionally"
            T_CHK_4="Guard against 0x0 serial consoles"
            T_CHK_5="Fallback to /dev/tty on redirected stdin"
            T_CHK_6="Safe under set -euo pipefail"
            T_CHK_RESULT_TITLE=" Selected Items "
            T_CHK_NONE="(no items selected)"

            T_RADIO_TITLE=" Radiolist (Single Choice) "
            T_RADIO_MSG="Pick a typical terminal profile:"
            T_RAD_1="Serial / UART Console (80x24 fallback)"
            T_RAD_2="Standard medium SSH window (100x30)"
            T_RAD_3="Maximized Full HD monitor (180x50)"
            T_RAD_4="Split tmux pane (60x18)"
            T_RAD_RESULT_TITLE=" Chosen Profile "

            T_YESNO_TITLE=" Confirmation (Yes/No) "
            T_YESNO_MSG="Would you like to open an Inputbox next to test clamped text entry?"
            T_INPUT_TITLE=" Text Entry (Inputbox) "
            T_INPUT_MSG="Type anything below (requested: 10x64):"
            T_INPUT_DEFAULT="Hello from dialog-clamp!"
            T_INPUT_RESULT_TITLE=" Entered Text "

            T_GAUGE_TITLE=" Progress Bar (Gauge) "
            T_GAUGE_STEP_1="Measuring terminal via stty stdin / /dev/tty..."
            T_GAUGE_STEP_2="Applying margins and minimum bounds..."
            T_GAUGE_STEP_3="Computing clamped box dimensions..."
            T_GAUGE_STEP_4="Done!"

            T_ZERO_TITLE=" Native Auto-Size (0 0) "
            T_ZERO_BODY="Passing 0 forwards 0 straight to dialog so it sizes that dimension by content alone (with no margin clamping)."

            T_MARGIN_TITLE=" Customize Margins (Live) "
            T_MARGIN_MSG="Choose a DIALOG_CLAMP_MARGIN_ROWS x COLS preset:"
            T_MARGIN_OPT_1="Default (6 rows x 8 cols)"
            T_MARGIN_OPT_2="Compact for tiny screens (4 rows x 4 cols)"
            T_MARGIN_OPT_3="Spacious / extra breathing room (8 rows x 12 cols)"
            T_MARGIN_OPT_4="Tall vertical / tight horizontal (8 rows x 4 cols)"
            T_MARGIN_APPLIED="Margins updated to"
            ;;
    esac
}

load_strings

if [ "$SHOW_HELP" -eq 1 ]; then
    echo "$T_HELP_USAGE"
    echo "$T_HELP_DESC"
    echo ""
    echo "$T_HELP_OPTS"
    exit 0
fi

# ==============================================================================
# DEPENDENCY & LIBRARY CHECK
# ==============================================================================
SCRIPT_PATH="${BASH_SOURCE[0]:-$0}"
SCRIPT_DIR="$(cd "$(dirname "$SCRIPT_PATH")" && pwd)"
LIB_PATH="$SCRIPT_DIR/dialog-clamp.sh"

if [ ! -f "$LIB_PATH" ]; then
    echo "$T_ERR_LIB $LIB_PATH" >&2
    exit 1
fi

if ! command -v dialog >/dev/null 2>&1; then
    echo "$T_ERR_DIALOG" >&2
    echo "$T_ERR_INSTALL" >&2
    exit 1
fi

# shellcheck disable=SC1090
source "$LIB_PATH"

if [ -n "${ZSH_VERSION:-}" ]; then
    ACTIVE_SHELL="zsh $ZSH_VERSION"
else
    ACTIVE_SHELL="bash ${BASH_VERSION%%(*}"
fi

# Formats a status summary block showing asked vs clamped dimensions
format_stats() {
    local asked="$1"
    printf "%s: %s\n%s: %sx%s  |  %s: %sx%s\n%s: %s  ->  %s: %s" \
        "$T_LBL_SHELL" "$ACTIVE_SHELL" \
        "$T_LBL_TERM" "$_DIALOG_CLAMP_TERM_ROWS" "$_DIALOG_CLAMP_TERM_COLS" \
        "$T_LBL_MARGINS" "$DIALOG_CLAMP_MARGIN_ROWS" "$DIALOG_CLAMP_MARGIN_COLS" \
        "$T_LBL_ASKED" "$asked" \
        "$T_LBL_RESULT" "${DIALOG_CLAMP[*]}"
}

# ==============================================================================
# MAIN DEMO LOOP
# ==============================================================================
LAST_ITEM="1"

while true; do
    load_strings
    BACKTITLE="dialog-clamp.sh | $ACTIVE_SHELL | ${UI_LANG}"

    dialog_clamp 22 76 12
    MAIN_MSG="$T_MAIN_HEAD\n$T_LBL_TERM: ${_DIALOG_CLAMP_TERM_ROWS}x${_DIALOG_CLAMP_TERM_COLS} | $T_LBL_MARGINS: ${DIALOG_CLAMP_MARGIN_ROWS}x${DIALOG_CLAMP_MARGIN_COLS} | DIALOG_CLAMP=(${DIALOG_CLAMP[*]})"

    CHOICE=$(dialog \
        --backtitle "$BACKTITLE" \
        --default-item "$LAST_ITEM" \
        --ok-label "$T_BTN_SELECT" \
        --cancel-label "$T_BTN_EXIT" \
        --title "$T_MAIN_TITLE" \
        --menu "$MAIN_MSG" \
        "${DIALOG_CLAMP[@]}" \
        "1"  "$T_MENU_1" \
        "2"  "$T_MENU_2" \
        "3"  "$T_MENU_3" \
        "4"  "$T_MENU_4" \
        "5"  "$T_MENU_5" \
        "6"  "$T_MENU_6" \
        "7"  "$T_MENU_7" \
        "8"  "$T_MENU_8" \
        "9"  "$T_MENU_9" \
        "10" "$T_MENU_10" \
        "11" "$T_MENU_11" \
        "12" "$T_MENU_12" \
        3>&1 1>&2 2>&3) || break

    LAST_ITEM="$CHOICE"

    case "$CHOICE" in
        1)
            dialog_clamp 11 56
            dialog \
                --backtitle "$BACKTITLE" \
                --ok-label "$T_BTN_OK" \
                --title "$T_SMALL_TITLE" \
                --msgbox "\n$T_SMALL_BODY\n\n$(format_stats "11 56")\n" \
                "${DIALOG_CLAMP[@]}" || true
            ;;

        2)
            dialog_clamp 50 150
            dialog \
                --backtitle "$BACKTITLE" \
                --ok-label "$T_BTN_OK" \
                --title "$T_HUGE_TITLE" \
                --msgbox "\n$T_HUGE_BODY\n\n$(format_stats "50 150")\n" \
                "${DIALOG_CLAMP[@]}" || true
            ;;

        3)
            dialog_clamp "auto" "auto"
            dialog \
                --backtitle "$BACKTITLE" \
                --ok-label "$T_BTN_OK" \
                --title "$T_AUTO_TITLE" \
                --msgbox "\n$T_AUTO_BODY\n\n$(format_stats "auto auto")\n" \
                "${DIALOG_CLAMP[@]}" || true
            ;;

        4)
            MENU_ITEMS=()
            for idx in 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16 17 18 19 20; do
                MENU_ITEMS+=("$idx" "$T_ITEM_WORD $idx")
            done
            dialog_clamp 35 80 20
            _=$(dialog \
                --backtitle "$BACKTITLE" \
                --ok-label "$T_BTN_OK" \
                --cancel-label "$T_BTN_CANCEL" \
                --title "$T_TALL_MENU_TITLE" \
                --menu "\n$T_TALL_MENU_MSG\n(35 80 20 -> ${DIALOG_CLAMP[*]})\n" \
                "${DIALOG_CLAMP[@]}" \
                "${MENU_ITEMS[@]}" \
                3>&1 1>&2 2>&3) || true
            ;;

        5)
            MENU_ITEMS=()
            for idx in 01 02 03 04 05 06 07 08 09 10 11 12; do
                MENU_ITEMS+=("$idx" "$T_ITEM_WORD $idx")
            done
            dialog_clamp "auto" "auto" "auto"
            _=$(dialog \
                --backtitle "$BACKTITLE" \
                --ok-label "$T_BTN_OK" \
                --cancel-label "$T_BTN_CANCEL" \
                --title "$T_AUTO_MENU_TITLE" \
                --menu "\n$T_AUTO_MENU_MSG\n(auto auto auto -> ${DIALOG_CLAMP[*]})\n" \
                "${DIALOG_CLAMP[@]}" \
                "${MENU_ITEMS[@]}" \
                3>&1 1>&2 2>&3) || true
            ;;

        6)
            dialog_clamp 22 72 10
            if SELECTED_CHK=$(dialog \
                --backtitle "$BACKTITLE" \
                --ok-label "$T_BTN_OK" \
                --cancel-label "$T_BTN_CANCEL" \
                --title "$T_CHECK_TITLE" \
                --checklist "\n$T_CHECK_MSG\n(22 72 10 -> ${DIALOG_CLAMP[*]})\n" \
                "${DIALOG_CLAMP[@]}" \
                "height"  "$T_CHK_1" "on" \
                "width"   "$T_CHK_2" "on" \
                "list"    "$T_CHK_3" "on" \
                "serial"  "$T_CHK_4" "on" \
                "tty"     "$T_CHK_5" "off" \
                "strict"  "$T_CHK_6" "off" \
                3>&1 1>&2 2>&3); then
                [ -z "$SELECTED_CHK" ] && SELECTED_CHK="$T_CHK_NONE"
                dialog_clamp 10 58
                dialog \
                    --backtitle "$BACKTITLE" \
                    --ok-label "$T_BTN_OK" \
                    --title "$T_CHK_RESULT_TITLE" \
                    --msgbox "\n$SELECTED_CHK\n" \
                    "${DIALOG_CLAMP[@]}" || true
            fi
            ;;

        7)
            dialog_clamp 20 68 8
            if SELECTED_RAD=$(dialog \
                --backtitle "$BACKTITLE" \
                --ok-label "$T_BTN_OK" \
                --cancel-label "$T_BTN_CANCEL" \
                --title "$T_RADIO_TITLE" \
                --radiolist "\n$T_RADIO_MSG\n(20 68 8 -> ${DIALOG_CLAMP[*]})\n" \
                "${DIALOG_CLAMP[@]}" \
                "80x24"  "$T_RAD_1" "on" \
                "100x30" "$T_RAD_2" "off" \
                "180x50" "$T_RAD_3" "off" \
                "60x18"  "$T_RAD_4" "off" \
                3>&1 1>&2 2>&3); then
                dialog_clamp 10 54
                dialog \
                    --backtitle "$BACKTITLE" \
                    --ok-label "$T_BTN_OK" \
                    --title "$T_RAD_RESULT_TITLE" \
                    --msgbox "\n$SELECTED_RAD\n" \
                    "${DIALOG_CLAMP[@]}" || true
            fi
            ;;

        8)
            dialog_clamp 11 58
            if dialog \
                --backtitle "$BACKTITLE" \
                --yes-label "$T_BTN_YES" \
                --no-label "$T_BTN_NO" \
                --title "$T_YESNO_TITLE" \
                --yesno "\n$T_YESNO_MSG\n\n(11 58 -> ${DIALOG_CLAMP[*]})\n" \
                "${DIALOG_CLAMP[@]}"; then
                dialog_clamp 10 64
                if USER_TEXT=$(dialog \
                    --backtitle "$BACKTITLE" \
                    --ok-label "$T_BTN_OK" \
                    --cancel-label "$T_BTN_CANCEL" \
                    --title "$T_INPUT_TITLE" \
                    --inputbox "\n$T_INPUT_MSG (10 64 -> ${DIALOG_CLAMP[*]})" \
                    "${DIALOG_CLAMP[@]}" \
                    "$T_INPUT_DEFAULT" \
                    3>&1 1>&2 2>&3); then
                    dialog_clamp 10 58
                    dialog \
                        --backtitle "$BACKTITLE" \
                        --ok-label "$T_BTN_OK" \
                        --title "$T_INPUT_RESULT_TITLE" \
                        --msgbox "\n$USER_TEXT\n" \
                        "${DIALOG_CLAMP[@]}" || true
                fi
            fi
            ;;

        9)
            dialog_clamp 10 62 0
            (
                printf "XXX\n15\n\n%s\nXXX\n" "$T_GAUGE_STEP_1"
                sleep 0.35
                printf "XXX\n50\n\n%s\nXXX\n" "$T_GAUGE_STEP_2"
                sleep 0.35
                printf "XXX\n85\n\n%s\nXXX\n" "$T_GAUGE_STEP_3"
                sleep 0.35
                printf "XXX\n100\n\n%s\nXXX\n" "$T_GAUGE_STEP_4"
                sleep 0.3
            ) | dialog \
                --backtitle "$BACKTITLE" \
                --title "$T_GAUGE_TITLE (10 62 0 -> ${DIALOG_CLAMP[*]}) " \
                --gauge "\n$T_GAUGE_STEP_1" \
                "${DIALOG_CLAMP[@]}" || true
            ;;

        10)
            dialog_clamp 0 0
            dialog \
                --backtitle "$BACKTITLE" \
                --ok-label "$T_BTN_OK" \
                --title "$T_ZERO_TITLE" \
                --msgbox "\n$T_ZERO_BODY\n\n$(format_stats "0 0")\n" \
                "${DIALOG_CLAMP[@]}" || true
            ;;

        11)
            dialog_clamp 16 68 4
            if MARGIN_PRESET=$(dialog \
                --backtitle "$BACKTITLE" \
                --ok-label "$T_BTN_OK" \
                --cancel-label "$T_BTN_CANCEL" \
                --title "$T_MARGIN_TITLE" \
                --menu "\n$T_MARGIN_MSG\n" \
                "${DIALOG_CLAMP[@]}" \
                "1" "$T_MARGIN_OPT_1" \
                "2" "$T_MARGIN_OPT_2" \
                "3" "$T_MARGIN_OPT_3" \
                "4" "$T_MARGIN_OPT_4" \
                3>&1 1>&2 2>&3); then
                case "$MARGIN_PRESET" in
                    1) DIALOG_CLAMP_MARGIN_ROWS=6; DIALOG_CLAMP_MARGIN_COLS=8 ;;
                    2) DIALOG_CLAMP_MARGIN_ROWS=4; DIALOG_CLAMP_MARGIN_COLS=4 ;;
                    3) DIALOG_CLAMP_MARGIN_ROWS=8; DIALOG_CLAMP_MARGIN_COLS=12 ;;
                    4) DIALOG_CLAMP_MARGIN_ROWS=8; DIALOG_CLAMP_MARGIN_COLS=4 ;;
                esac
                dialog_clamp 9 52
                dialog \
                    --backtitle "$BACKTITLE" \
                    --ok-label "$T_BTN_OK" \
                    --title "$T_MARGIN_TITLE" \
                    --msgbox "\n$T_MARGIN_APPLIED: ${DIALOG_CLAMP_MARGIN_ROWS}x${DIALOG_CLAMP_MARGIN_COLS}\n" \
                    "${DIALOG_CLAMP[@]}" || true
            fi
            ;;

        12)
            if [ "$UI_LANG" = "pt" ]; then
                UI_LANG="en"
            else
                UI_LANG="pt"
            fi
            ;;
    esac
done

clear
