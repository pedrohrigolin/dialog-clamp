#!/usr/bin/env bash

# ==============================================================================
# dialog-clamp.sh
# Terminal-aware dimension clamping for dialog(1) TUI boxes in Bash (3.2+) & Zsh
# Copyright (c) 2026 Pedro Rigolin
# SPDX-License-Identifier: MIT-0 (no attribution required; feel free to remove when copying)
# ==============================================================================
#
# Usage (source or copy-paste into your script):
#
#   source ./dialog-clamp.sh
#
#   # 2 arguments (height, width) — msgbox, yesno, infobox, inputbox, textbox...
#   dialog_clamp 12 60
#   dialog --title "Info" --msgbox "Hello!" "${DIALOG_CLAMP[@]}"
#
#   # 3 arguments (height, width, list-height / percent) — menu, checklist, radiolist, gauge...
#   dialog_clamp 18 65 10
#   CHOICE=$(dialog --title "Menu" --menu "Pick one:" "${DIALOG_CLAMP[@]}" \
#       "1" "First option" \
#       "2" "Second option" \
#       3>&1 1>&2 2>&3)
#
#   # Maximize within terminal margins using "auto"
#   dialog_clamp "auto" "auto" "auto"
#
# Note: Always call dialog_clamp BEFORE $(dialog ...), never inside a command
# substitution subshell, so DIALOG_CLAMP is populated in the current shell.
# ==============================================================================

# Public configuration (override before or after sourcing; existing values are kept).
# Measured with dialog: a 6x8 margin leaves room for the backtitle, the box shadow
# and padding (at least one free row above/below and three free columns on the left).
: "${DIALOG_CLAMP_MARGIN_ROWS:=6}"
: "${DIALOG_CLAMP_MARGIN_COLS:=8}"
: "${DIALOG_CLAMP_MIN_ROWS:=10}"
: "${DIALOG_CLAMP_MIN_COLS:=40}"
: "${DIALOG_CLAMP_FALLBACK_ROWS:=24}"
: "${DIALOG_CLAMP_FALLBACK_COLS:=80}"

# Public output array populated by dialog_clamp: (height width [list_height])
DIALOG_CLAMP=()

# Private state populated by _dialog_clamp_get_terminal_size
_DIALOG_CLAMP_TERM_ROWS=0
_DIALOG_CLAMP_TERM_COLS=0

# Measures the terminal and sets _DIALOG_CLAMP_TERM_ROWS and _DIALOG_CLAMP_TERM_COLS.
# stty reads the terminal of stdin, and /dev/tty covers a stdin that was redirected.
# A size is accepted only when both numbers are positive (a serial console often
# reports 0 0). When nothing works, the fallback size is set and 1 is returned.
_dialog_clamp_get_terminal_size() {

    [ -n "${ZSH_VERSION:-}" ] && emulate -L ksh # Zsh only; remove if Bash-only

    local method
    local size
    local rows
    local cols

    for method in stty_stdin stty_tty environment; do

        size=""
        case "$method" in
            stty_stdin)     size=$(stty size 2>/dev/null) || size="" ;;
            stty_tty)       size=$( { stty size < /dev/tty; } 2>/dev/null) || size="" ;;
            environment)    size="${LINES:-} ${COLUMNS:-}" ;;
        esac

        rows=""
        cols=""
        IFS=' ' read -r rows cols <<< "$size" || true

        if [[ -n "$rows" && "${#rows}" -le 6 && "$rows" != *[!0123456789]* ]] \
            && [[ -n "$cols" && "${#cols}" -le 6 && "$cols" != *[!0123456789]* ]] \
            && [ "$(( 10#$rows ))" -gt 0 ] && [ "$(( 10#$cols ))" -gt 0 ]; then

            _DIALOG_CLAMP_TERM_ROWS=$(( 10#$rows ))
            _DIALOG_CLAMP_TERM_COLS=$(( 10#$cols ))

            return 0

        fi

    done

    _DIALOG_CLAMP_TERM_ROWS=$DIALOG_CLAMP_FALLBACK_ROWS
    _DIALOG_CLAMP_TERM_COLS=$DIALOG_CLAMP_FALLBACK_COLS

    return 1

}

# Chooses the size of a dialog from the maximum the caller wants and from the size of the terminal.
# The terminal minus a margin (DIALOG_CLAMP_MARGIN_ROWS and DIALOG_CLAMP_MARGIN_COLS) is the largest
# size a dialog gets. Each dimension is decided on its own:
#   - a number that fits is kept; a number that does not fit becomes the size that fits
#   - "auto", a missing or an invalid value becomes the size that fits
#   - 0 is passed as it is: dialog sizes that dimension by itself, with no margin
# The optional third value is the height of the list of a menu, checklist or radiolist (or initial
# percentage of a gauge when 0). When the height had to be reduced, the list is reduced in the same
# proportion (never below 1 line). With "auto", the list is the height of the dialog minus 8 (leaving
# room for borders, prompt and buttons); a number is also kept within it when the height is "auto".
# Arguments: $1 - height; $2 - width; $3 - list height / gauge percent (optional).
# Sets DIALOG_CLAMP (array): height, width and, when a third value was given, the third parameter.
# Use it as "${DIALOG_CLAMP[@]}" right after the call.
dialog_clamp() {

    [ -n "${ZSH_VERSION:-}" ] && emulate -L ksh # Zsh only; remove if Bash-only

    local -a requested=("${1:-}" "${2:-}" "${3:-}")
    local -a kind=()
    local -a value=()
    local avail_h
    local avail_w
    local h
    local w
    local l
    local i

    for i in 0 1 2; do

        if [ -z "${requested[i]}" ] || [ "${requested[i]}" = "auto" ]; then

            kind[i]="auto"

        elif [[ "${#requested[i]}" -le 6 && "${requested[i]}" != *[!0123456789]* ]]; then

            value[i]=$(( 10#${requested[i]} ))
            kind[i]="num"
            [ "${value[i]}" -eq 0 ] && kind[i]="zero"

        else

            kind[i]="auto"

        fi

    done

    _dialog_clamp_get_terminal_size || true

    avail_h=$(( _DIALOG_CLAMP_TERM_ROWS - DIALOG_CLAMP_MARGIN_ROWS ))
    avail_w=$(( _DIALOG_CLAMP_TERM_COLS - DIALOG_CLAMP_MARGIN_COLS ))

    [ "$avail_h" -lt "$DIALOG_CLAMP_MIN_ROWS" ] && avail_h=$DIALOG_CLAMP_MIN_ROWS
    [ "$avail_w" -lt "$DIALOG_CLAMP_MIN_COLS" ] && avail_w=$DIALOG_CLAMP_MIN_COLS

    case "${kind[0]}" in
        zero)   h=0 ;;
        num)    h=${value[0]}; [ "$h" -gt "$avail_h" ] && h=$avail_h ;;
        *)      h=$avail_h ;;
    esac

    case "${kind[1]}" in
        zero)   w=0 ;;
        num)    w=${value[1]}; [ "$w" -gt "$avail_w" ] && w=$avail_w ;;
        *)      w=$avail_w ;;
    esac

    DIALOG_CLAMP=("$h" "$w")

    if [ "$#" -ge 3 ]; then

        case "${kind[2]}" in

            zero)

                l=0
                ;;

            num)

                l=${value[2]}

                if [ "${kind[0]}" = "num" ] && [ "$h" -lt "${value[0]}" ]; then

                    # The height was reduced: the list follows in the same proportion
                    l=$(( l * h / value[0] ))

                elif [ "${kind[0]}" = "auto" ] && [ "$l" -gt $(( h - 8 )) ]; then

                    l=$(( h - 8 ))

                fi

                [ "$l" -lt 1 ] && l=1
                ;;

            *)

                l=0

                if [ "$h" -ne 0 ]; then

                    l=$(( h - 8 ))
                    [ "$l" -lt 1 ] && l=1

                fi
                ;;

        esac

        DIALOG_CLAMP+=("$l")

    fi

    return 0

}
