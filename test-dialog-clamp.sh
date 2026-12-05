#!/bin/sh
# shellcheck shell=bash

# ==============================================================================
# test-dialog-clamp.sh
# Automated test suite for dialog-clamp.sh
# @uthor: Pedro Rigolin
#
# Adapts automatically to the host environment:
#   - Works when only bash is installed, only zsh is installed, or both
#   - Runs pure-shell tests everywhere + kernel PTY ioctl tests if python3 exists
#   - Forwards --interactive / --demo to ./demo.sh
# ==============================================================================
if [ -z "${BASH_VERSION:-}" ] && [ -z "${ZSH_VERSION:-}" ]; then
    if command -v bash >/dev/null 2>&1; then
        exec bash "$0" "$@"
    elif command -v zsh >/dev/null 2>&1; then
        exec zsh "$0" "$@"
    else
        echo "Error: 'bash' or 'zsh' is required to run this test suite." >&2
        exit 1
    fi
fi

[ -n "${ZSH_VERSION:-}" ] && emulate ksh

set -euo pipefail

SCRIPT_PATH="${BASH_SOURCE[0]:-$0}"
SCRIPT_DIR="$(cd "$(dirname "$SCRIPT_PATH")" && pwd)"
LIB_PATH="$SCRIPT_DIR/dialog-clamp.sh"
DEMO_PATH="$SCRIPT_DIR/demo.sh"

if [ ! -f "$LIB_PATH" ]; then
    echo "Error: $LIB_PATH not found." >&2
    exit 1
fi

case "${1:-}" in
    -i|--interactive|--demo)
        shift
        exec "$DEMO_PATH" "$@"
        ;;
esac

echo "======================================================================"
echo " dialog-clamp.sh Automated Test Suite"
echo "======================================================================"

TOTAL_PASS=0
TOTAL_FAIL=0

pass() {
    TOTAL_PASS=$(( TOTAL_PASS + 1 ))
    echo "  PASS $1"
}

fail() {
    TOTAL_FAIL=$(( TOTAL_FAIL + 1 ))
    echo "  FAIL $1" >&2
}

# ------------------------------------------------------------------------------
# 1. STATIC & SYNTAX CHECKS (run whichever tools exist on the machine)
# ------------------------------------------------------------------------------
if command -v shellcheck >/dev/null 2>&1; then
    if shellcheck "$LIB_PATH" "$DEMO_PATH" "$SCRIPT_PATH"; then
        pass "[shellcheck] dialog-clamp.sh, demo.sh, test-dialog-clamp.sh"
    else
        fail "[shellcheck] warnings reported"
    fi
else
    echo "  SKIP [shellcheck] not installed"
fi

AVAILABLE_SHELLS=()

if command -v bash >/dev/null 2>&1; then
    AVAILABLE_SHELLS+=("bash")
    if bash -n "$LIB_PATH" && bash -n "$DEMO_PATH" && bash -n "$SCRIPT_PATH"; then
        pass "[bash -n] syntax check (dialog-clamp.sh, demo.sh, test-dialog-clamp.sh)"
    else
        fail "[bash -n] syntax error"
    fi
else
    echo "  SKIP [bash] not installed in this environment"
fi

if command -v zsh >/dev/null 2>&1; then
    AVAILABLE_SHELLS+=("zsh")
    if zsh -n "$LIB_PATH" && zsh -n "$DEMO_PATH" && zsh -n "$SCRIPT_PATH"; then
        pass "[zsh -n] syntax check (dialog-clamp.sh, demo.sh, test-dialog-clamp.sh)"
    else
        fail "[zsh -n] syntax error"
    fi
else
    echo "  SKIP [zsh] not installed in this environment"
fi

# ------------------------------------------------------------------------------
# 2. PURE-SHELL UNIT TESTS (no python3 required; runs detached via setsid or env)
#    Overrides stty inside subshell so tests are deterministic without python3.
# ------------------------------------------------------------------------------
run_pure_case() {
    local sh_bin="$1"
    local label="$2"
    local expected="$3"
    local snippet="$4"
    local actual=""

    if actual=$("$sh_bin" -c "$snippet" < /dev/null 2>&1); then
        if [ "$actual" = "$expected" ]; then
            pass "[$sh_bin] $label"
        else
            fail "[$sh_bin] $label (got '$actual', expected '$expected')"
        fi
    else
        fail "[$sh_bin] $label (non-zero exit; output: '$actual')"
    fi
}

for sh_bin in "${AVAILABLE_SHELLS[@]}"; do
    echo ""
    echo "--- Pure-shell unit tests ($sh_bin) ---"

    # Mock stty to simulate a 24x80 terminal deterministically in pure shell
    MOCK_24x80="set -euo pipefail; stty() { echo '24 80'; }; source \"$LIB_PATH\""
    MOCK_42x132="set -euo pipefail; stty() { echo '42 132'; }; source \"$LIB_PATH\""
    MOCK_TINY="set -euo pipefail; stty() { echo '10 30'; }; source \"$LIB_PATH\""
    MOCK_SERIAL_ZERO="set -euo pipefail; stty() { echo '0 0'; }; unset LINES COLUMNS; source \"$LIB_PATH\""

    run_pure_case "$sh_bin" "2-arg fits inside 24x80 (12 60 -> 12 60)" \
        "12 60" "$MOCK_24x80; dialog_clamp 12 60; echo \"\${DIALOG_CLAMP[*]}\""

    run_pure_case "$sh_bin" "exact upper boundary 18x72 kept, 19x73 clamped to 18x72" \
        "18 72|18 72" "$MOCK_24x80; dialog_clamp 18 72; a=\"\${DIALOG_CLAMP[*]}\"; dialog_clamp 19 73; echo \"\$a|\${DIALOG_CLAMP[*]}\""

    run_pure_case "$sh_bin" "3-arg proportional list scaling (50 150 30 on 42x132 -> 36 124 21)" \
        "36 124 21" "$MOCK_42x132; dialog_clamp 50 150 30; echo \"\${DIALOG_CLAMP[*]}\""

    run_pure_case "$sh_bin" "3-arg proportional list floors at 1 line (200 100 1 -> 18 72 1)" \
        "18 72 1" "$MOCK_24x80; dialog_clamp 200 100 1; echo \"\${DIALOG_CLAMP[*]}\""

    run_pure_case "$sh_bin" "auto auto and auto auto auto (18 72 and 18 72 10)" \
        "18 72|18 72 10" "$MOCK_24x80; dialog_clamp auto auto; a=\"\${DIALOG_CLAMP[*]}\"; dialog_clamp auto auto auto; echo \"\$a|\${DIALOG_CLAMP[*]}\""

    run_pure_case "$sh_bin" "auto height list boundary: l=10 kept, l=11 clamped to 10 (h-8)" \
        "18 60 10|18 60 10" "$MOCK_24x80; dialog_clamp auto 60 10; a=\"\${DIALOG_CLAMP[*]}\"; dialog_clamp auto 60 11; echo \"\$a|\${DIALOG_CLAMP[*]}\""

    run_pure_case "$sh_bin" "small numeric height with auto list floors at 1 (5 60 auto -> 5 60 1)" \
        "5 60 1" "$MOCK_24x80; dialog_clamp 5 60 auto; echo \"\${DIALOG_CLAMP[*]}\""

    run_pure_case "$sh_bin" "zero pass-through: (0 0), (15 70 0 gauge), (0 60 auto), (0 60 10)" \
        "0 0|15 70 0|0 60 0|0 60 10" \
        "$MOCK_24x80; dialog_clamp 0 0; a=\"\${DIALOG_CLAMP[*]}\"; dialog_clamp 15 70 0; b=\"\${DIALOG_CLAMP[*]}\"; dialog_clamp 0 60 auto; c=\"\${DIALOG_CLAMP[*]}\"; dialog_clamp 0 60 10; echo \"\$a|\$b|\$c|\${DIALOG_CLAMP[*]}\""

    run_pure_case "$sh_bin" "missing, empty, negative, text, whitespace, 7-digit inputs -> auto" \
        "18 72|18 72 10|18 72 10|18 72|18 72" \
        "$MOCK_24x80; dialog_clamp; a=\"\${DIALOG_CLAMP[*]}\"; dialog_clamp '' '' ''; b=\"\${DIALOG_CLAMP[*]}\"; dialog_clamp -5 abc xyz; c=\"\${DIALOG_CLAMP[*]}\"; dialog_clamp ' 12 ' ' 60 '; d=\"\${DIALOG_CLAMP[*]}\"; dialog_clamp 1000000 9999999; echo \"\$a|\$b|\$c|\$d|\${DIALOG_CLAMP[*]}\""

    run_pure_case "$sh_bin" "height fits with large list kept (12 60 15) & empty middle arg (12 '' 5 -> 12 72 5)" \
        "12 60 15|12 72 5" \
        "$MOCK_24x80; dialog_clamp 12 60 15; a=\"\${DIALOG_CLAMP[*]}\"; dialog_clamp 12 '' 5; echo \"\$a|\${DIALOG_CLAMP[*]}\""

    run_pure_case "$sh_bin" "6-digit max (999999) clamped cleanly & leading zeros (08 09 04) base-10" \
        "18 72|8 9 4" \
        "$MOCK_24x80; dialog_clamp 999999 999999; a=\"\${DIALOG_CLAMP[*]}\"; dialog_clamp 08 09 04; echo \"\$a|\${DIALOG_CLAMP[*]}\""

    run_pure_case "$sh_bin" "tiny terminal (10x30) respects DIALOG_CLAMP_MIN (10x40 -> 10 40 5)" \
        "10 40 5" "$MOCK_TINY; dialog_clamp 20 60 10; echo \"\${DIALOG_CLAMP[*]}\""

    run_pure_case "$sh_bin" "custom DIALOG_CLAMP_MIN larger than 24x80 enforced (22x76)" \
        "22 76" "$MOCK_24x80; DIALOG_CLAMP_MIN_ROWS=22; DIALOG_CLAMP_MIN_COLS=76; dialog_clamp auto auto; echo \"\${DIALOG_CLAMP[*]}\""

    run_pure_case "$sh_bin" "0x0 serial console falls back to 24x80 and returns 1" \
        "1:18 72" "$MOCK_SERIAL_ZERO; rc=0; _dialog_clamp_get_terminal_size || rc=\$?; dialog_clamp 50 150; echo \"\$rc:\${DIALOG_CLAMP[*]}\""

    run_pure_case "$sh_bin" "0x0 serial console rescued by LINES=30 COLUMNS=100 -> 24 92 14" \
        "0:24 92 14" "$MOCK_SERIAL_ZERO; LINES=30; COLUMNS=100; rc=0; _dialog_clamp_get_terminal_size || rc=\$?; dialog_clamp 50 150 30; echo \"\$rc:\${DIALOG_CLAMP[*]}\""

    run_pure_case "$sh_bin" "pre-set margins preserved across multiple source calls" \
        "8 4:16 76" "set -euo pipefail; stty() { echo '24 80'; }; DIALOG_CLAMP_MARGIN_ROWS=8; DIALOG_CLAMP_MARGIN_COLS=4; source \"$LIB_PATH\"; source \"$LIB_PATH\"; dialog_clamp auto auto; echo \"\$DIALOG_CLAMP_MARGIN_ROWS \$DIALOG_CLAMP_MARGIN_COLS:\${DIALOG_CLAMP[*]}\""

    run_pure_case "$sh_bin" "hostile IFS=\$'\\n' & user globals (TERMINAL_ROWS, get_terminal_size) untouched" \
        "mine|999|888|36:124:21" \
        "set -euo pipefail; [ -n \"\${ZSH_VERSION:-}\" ] && setopt WARN_CREATE_GLOBAL EXTENDED_GLOB; stty() { echo '42 132'; }; TERMINAL_ROWS=999; TERMINAL_COLS=888; get_terminal_size() { echo mine; }; IFS=\$'\\n'; source \"$LIB_PATH\"; dialog_clamp 50 150 30; IFS=:; echo \"\$(get_terminal_size)|\$TERMINAL_ROWS|\$TERMINAL_COLS|\${DIALOG_CLAMP[*]}\""

    run_pure_case "$sh_bin" "demo.sh --help works in EN and PT-BR under $sh_bin" \
        "0:0" \
        "set -euo pipefail; \"$sh_bin\" \"$DEMO_PATH\" --lang en --help >/dev/null; r1=\$?; \"$sh_bin\" \"$DEMO_PATH\" --lang pt --help >/dev/null; r2=\$?; echo \"\$r1:\$r2\""

    if [ "$sh_bin" = "bash" ]; then
        run_pure_case "bash" "Bash-only stripped mode (removing '# Zsh only' lines) works identically" \
            "18 72 10" \
            "set -euo pipefail; stty() { echo '24 80'; }; eval \"\$(grep -v '# Zsh only' \"$LIB_PATH\")\"; dialog_clamp auto auto auto; echo \"\${DIALOG_CLAMP[*]}\""

        run_pure_case "bash" "BASH_REMATCH untouched by dialog_clamp" \
            "hello:42" \
            "$MOCK_24x80; [[ 'hello42' =~ ([a-z]+)([0-9]+) ]]; dialog_clamp 12 60 4; echo \"\${BASH_REMATCH[1]}:\${BASH_REMATCH[2]}\""
    fi
done

# ------------------------------------------------------------------------------
# 3. KERNEL PTY & CONTROLLING TERMINAL TESTS (runs when python3 is installed)
# ------------------------------------------------------------------------------
if command -v python3 >/dev/null 2>&1; then
    echo ""
    echo "--- Real Kernel PTY, Controlling /dev/tty & dialog Smoke Tests (python3) ---"
    if PTY_RESULTS=$(python3 - "$LIB_PATH" "${AVAILABLE_SHELLS[@]}" << 'PYEOF'
import fcntl
import os
import pty
import select
import shutil
import struct
import subprocess
import sys
import termios
import time

lib_path = sys.argv[1]
shells = sys.argv[2:]
p = 0
f = 0


def set_winsize(fd, rows, cols):
    fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", rows, cols, 0, 0))


def readline_timeout(stream, timeout=5.0):
    ready, _, _ = select.select([stream], [], [], timeout)
    if not ready:
        return None
    return stream.readline().strip()


for sh in shells:
    # A. stdin=/dev/null, controlling /dev/tty is a real 42x132 PTY
    master, slave = pty.openpty()
    devnull = open(os.devnull, "rb")
    try:
        set_winsize(slave, 42, 132)
        env = {k: v for k, v in os.environ.items() if k not in ("LINES", "COLUMNS")}

        def make_ctty():
            os.setsid()
            fcntl.ioctl(slave, termios.TIOCSCTTY, 0)

        proc = subprocess.run(
            [sh, "-c", f'set -euo pipefail; source "{lib_path}"; dialog_clamp 50 150 30; printf "%s" "${{DIALOG_CLAMP[*]}}"'],
            stdin=devnull, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
            env=env, preexec_fn=make_ctty, text=True, timeout=5,
        )
        if proc.returncode == 0 and proc.stdout == "36 124 21" and proc.stderr == "":
            p += 1
            print(f"  PASS [{sh}] real /dev/tty fallback when stdin=/dev/null (42x132 -> 36 124 21)")
        else:
            f += 1
            print(f"  FAIL [{sh}] real /dev/tty fallback: rc={proc.returncode} out={proc.stdout!r} err={proc.stderr!r}")
    finally:
        devnull.close()
        os.close(slave)
        os.close(master)

    # B. Completely headless (setsid, no controlling tty, stdin=/dev/null) -> zero stderr, 24x80 fallback
    devnull = open(os.devnull, "rb")
    try:
        env = {k: v for k, v in os.environ.items() if k not in ("LINES", "COLUMNS")}
        proc = subprocess.run(
            [sh, "-c", f'set -euo pipefail; source "{lib_path}"; dialog_clamp 50 150; printf "%s" "${{DIALOG_CLAMP[*]}}"'],
            stdin=devnull, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
            env=env, preexec_fn=os.setsid, text=True, timeout=5,
        )
        if proc.returncode == 0 and proc.stdout == "18 72" and proc.stderr == "":
            p += 1
            print(f"  PASS [{sh}] headless setsid (no /dev/tty) clean fallback -> 18 72")
        else:
            f += 1
            print(f"  FAIL [{sh}] headless setsid: rc={proc.returncode} out={proc.stdout!r} err={proc.stderr!r}")
    finally:
        devnull.close()

    # C. Live mid-session PTY resize (42x132 -> 20x60) with timeout protection
    master, slave = pty.openpty()
    try:
        set_winsize(slave, 42, 132)
        env = {k: v for k, v in os.environ.items() if k not in ("LINES", "COLUMNS")}
        proc = subprocess.Popen(
            [sh, "-c", f'set -euo pipefail; source "{lib_path}"; dialog_clamp 50 150; printf "%s\\n" "${{DIALOG_CLAMP[*]}}"; read -r _; dialog_clamp 50 150; printf "%s\\n" "${{DIALOG_CLAMP[*]}}"'],
            stdin=slave, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
            env=env, text=True,
        )
        first = readline_timeout(proc.stdout, 5.0)
        set_winsize(slave, 20, 60)
        os.write(master, b"go\n")
        second = readline_timeout(proc.stdout, 5.0)
        try:
            proc.wait(timeout=5)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait()
        err = proc.stderr.read()
        if proc.returncode == 0 and first == "36 124" and second == "14 52" and err == "":
            p += 1
            print(f"  PASS [{sh}] live PTY resize mid-session (42x132 -> 20x60)")
        else:
            f += 1
            print(f"  FAIL [{sh}] live PTY resize: rc={proc.returncode} first={first!r} second={second!r} err={err!r}")
    finally:
        os.close(slave)
        os.close(master)

    # D. Optional real dialog(1) smoke test in a 24x80 PTY (dismissed with ESC -> rc 255)
    if shutil.which("dialog"):
        for label, cmd in [
            ("dialog --msgbox smoke test (50 150 clamped on 24x80 PTY)",
             f'source "{lib_path}"; dialog_clamp 50 150; dialog --msgbox "hello" "${{DIALOG_CLAMP[@]}}"'),
            ("dialog --menu smoke test (35 80 20 clamped on 24x80 PTY)",
             f'source "{lib_path}"; dialog_clamp 35 80 20; dialog --menu "pick" "${{DIALOG_CLAMP[@]}}" 1 "A" 2 "B"'),
        ]:
            master, slave = pty.openpty()
            try:
                set_winsize(slave, 24, 80)
                env = dict(os.environ, TERM="xterm")
                proc = subprocess.Popen(
                    [sh, "-c", cmd],
                    stdin=slave, stdout=slave, stderr=subprocess.PIPE,
                    env=env, close_fds=True,
                )
                os.close(slave)
                slave = None
                time.sleep(0.15)
                if proc.poll() is None:
                    os.write(master, b"\x1b")
                try:
                    proc.wait(timeout=3)
                except subprocess.TimeoutExpired:
                    proc.kill()
                    proc.wait()
                err = proc.stderr.read().decode(errors="replace").strip()
                if proc.returncode in (0, 255) and err == "":
                    p += 1
                    print(f"  PASS [{sh}] {label}")
                else:
                    f += 1
                    print(f"  FAIL [{sh}] {label}: rc={proc.returncode} err={err!r}")
            finally:
                if slave is not None:
                    os.close(slave)
                os.close(master)

print(f"COUNTS:{p}:{f}")
PYEOF
    ); then
        printf "%s\n" "$PTY_RESULTS" | grep -v '^COUNTS:'
        COUNTS_LINE=$(printf "%s\n" "$PTY_RESULTS" | grep '^COUNTS:' || true)
        if [ -n "$COUNTS_LINE" ]; then
            PTY_P="${COUNTS_LINE#COUNTS:}"
            PTY_P="${PTY_P%:*}"
            PTY_F="${COUNTS_LINE##*:}"
            TOTAL_PASS=$(( TOTAL_PASS + PTY_P ))
            TOTAL_FAIL=$(( TOTAL_FAIL + PTY_F ))
        else
            fail "[python3] PTY suite produced no summary"
        fi
    else
        fail "[python3] PTY suite exited with an error (PTYs may be unavailable in this environment)"
    fi
else
    echo ""
    echo "  SKIP [python3] not installed — skipping kernel PTY ioctl tests"
fi

echo ""
echo "======================================================================"
echo " Summary: $TOTAL_PASS passed, $TOTAL_FAIL failed (tested shells: ${AVAILABLE_SHELLS[*]})"
echo "======================================================================"

[ "$TOTAL_FAIL" -eq 0 ]
