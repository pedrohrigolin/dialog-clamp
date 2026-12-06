# dialog-clamp

> **Language / Idioma:** **[🟢 English]** | [Português](README.md)

A lightweight terminal-aware dimension clamping utility for `dialog(1)` boxes that I use in my Shell TUI scripts.

The idea is simple: you keep specifying the ideal dimensions for each dialog box in your script, and `dialog_clamp` measures the terminal dynamically right before opening the box. If your requested size fits, it is kept as-is; if the terminal is smaller (shrunk window, split `tmux` pane, narrow SSH session, or serial/UART console), the box is automatically scaled down to fit cleanly within margins — without breaking `dialog`.

**The utility itself is just `dialog-clamp.sh`.** You can copy and paste it straight into your script (it is short and has zero external dependencies) or load it via `source`. The other two files in this repository are simply an interactive demo and an automated test suite.

---

## Repository files

| File | Purpose |
| --- | --- |
| [`dialog-clamp.sh`](dialog-clamp.sh) | **The library itself** — copy-paste into your script or import with `source`. |
| [`demo.sh`](demo.sh) | Bilingual (EN / PT-BR) interactive showcase demonstrating common `dialog` widgets. |
| [`test-dialog-clamp.sh`](test-dialog-clamp.sh) | Automated test suite (pure-shell unit tests + real kernel PTY tests). |

---

## Compatibility & highlights

- **Supported shells:** **Bash 3.2+** (including macOS's built-in `/bin/bash`) and **Zsh**.
- **Bash-only scripts:** if you copy-paste the code into a Bash-only project, you can safely delete the two lines marked `# Zsh only; remove if Bash-only` (`[ -n "${ZSH_VERSION:-}" ] && emulate -L ksh`).
- **Strict-mode safe:** works cleanly under `set -euo pipefail` and with custom `IFS` values (such as `IFS=$'\n'`).
- **Clean namespace:** all public variables use the `DIALOG_CLAMP_*` prefix (and internal state/helpers start with `_`), avoiding collisions with common user variables or functions (like `TERMINAL_ROWS`, `get_terminal_size`, or `BASH_REMATCH`).
- **No extra dependencies:** uses only standard `stty` alongside your script's `dialog`.

---

## Usage

Either **copy and paste** `dialog-clamp.sh` directly into your script or load it with `source` (**`chmod +x` is not required**, only read permission):

```bash
source ./dialog-clamp.sh
```

Call `dialog_clamp` right before `dialog` and expand `"${DIALOG_CLAMP[@]}"` in place of `<height> <width> [list-height]`.

### 1. 2-argument boxes (`--msgbox`, `--yesno`, `--infobox`, `--inputbox`, `--textbox`)

```bash
dialog_clamp 12 60
dialog --title "Info" --msgbox "\nOperation completed successfully!\n" "${DIALOG_CLAMP[@]}"
```

### 2. List boxes (`--menu`, `--checklist`, `--radiolist`)

```bash
dialog_clamp 20 70 12
CHOICE=$(dialog \
    --title "Menu" \
    --menu "\nPick an option:\n" \
    "${DIALOG_CLAMP[@]}" \
    "1" "First option" \
    "2" "Second option" \
    3>&1 1>&2 2>&3)
```

### 3. Progress bar (`--gauge`)

A 3rd argument of `0` is passed straight through, working directly as the initial percentage for `--gauge`. **For `--gauge`, always pass `0` as the 3rd argument** and feed percentages through `stdin` — any other number would be treated/scaled as list height, and `"auto"` would become `height - 8`.

```bash
dialog_clamp 10 62 0
(
    echo 25; sleep 0.5
    echo 75; sleep 0.5
    echo 100
) | dialog --title "Please Wait" --gauge "\nWorking..." "${DIALOG_CLAMP[@]}"
```

### 4. `dialog-clamp` automatic sizing (`"auto"`)

Passing `"auto"` lets **`dialog-clamp`** calculate that dimension: it expands to fill the entire usable terminal area (already subtracting `DIALOG_CLAMP_MARGIN_*`). On menus/lists, a 3rd `"auto"` sets the list height to `box_height - 8`.

```bash
dialog_clamp "auto" "auto" "auto"
FILE=$(dialog \
    --title "Select file" \
    --menu "\nPick an item from the list:\n" \
    "${DIALOG_CLAMP[@]}" \
    "1" "image-a.img" \
    "2" "image-b.img" \
    3>&1 1>&2 2>&3)
```

### 5. Native `dialog` automatic sizing (`0 0`)

Passing `0` tells `dialog-clamp` to forward `0` straight to **`dialog`** itself so `dialog` sizes that dimension automatically based on its text/content, **without** applying `dialog-clamp` margins.

```bash
dialog_clamp 0 0
dialog --title "Quick notice" --msgbox "\nSaved!\n" "${DIALOG_CLAMP[@]}"
```

> **Difference between `"auto"` and `0`:**
> - **`"auto"`** = **`dialog-clamp`** auto-sizing → expands the dimension to fit the terminal minus margins (`terminal - margin`).
> - **`0`** = native **`dialog`** auto-sizing → lets `dialog` size itself to its content with no margin clamping.
> - You can even mix both in the same call (for example, `dialog_clamp 0 60` lets `dialog` auto-size the height to fit the text while capping the width to at most `60` columns or whatever fits the terminal).

> **Important:** always call `dialog_clamp` **before** `VAR=$(dialog ...)`, never inside a command substitution `$(...)`, so `DIALOG_CLAMP` is set in the current shell rather than lost in a subshell.

---

## How sizing works

On every call, the usable area is computed as `terminal - margin`, floored by `DIALOG_CLAMP_MIN_*` so boxes stay usable even on very small terminals.

### Per-argument rules

| Argument value | Behavior |
| --- | --- |
| **Positive integer** (`1` to `999999`) | Kept as-is if it fits within the usable area; otherwise clamped down to the maximum that fits. |
| **`"auto"`**, empty (`""`), or invalid | Expands to fill the usable area for that dimension. |
| **`0`** | Passed straight through to `dialog` (native `dialog` auto-sizing with no margin, or initial `0%` in `--gauge`). |

### Optional 3rd argument (list height)

- When a positive integer is given and the box height fits in the terminal, the requested list height is kept as-is.
- When the box height had to be clamped, the list height scales down **in the same proportion** (`list * final_height / requested_height`), never below `1` line.
- With `"auto"` (or when the box height is `"auto"` and the requested list exceeds the limit), the list height becomes `box_height - 8` (leaving room for borders, prompt, and buttons), floored at `1` line (or `0` when the box height is `0`).

> **Note on resizing and prompt text:** clamping runs **when each dialog is opened** (when `dialog_clamp` is called), not while a box is already displayed on screen. Also, `dialog_clamp` bounds the box and list height, not the number of lines your prompt text wraps to — keep menu prompts concise on small terminals (such as `80x24`).

### Terminal measurement cascade

`_dialog_clamp_get_terminal_size` measures the terminal in the following order, accepting only positive integers (`> 0`):

1. `stty size` on `stdin`
2. `stty size < /dev/tty` (handles redirected `stdin`, such as inside pipelines or `while read ... < file`)
3. `$LINES` and `$COLUMNS` environment variables (useful on serial consoles where `stty size` commonly reports `0 0`)
4. **Fallback** (`24x80` by default) if none of the above can determine the terminal size

---

## Customization

All defaults use conditional assignment (`: "${VAR:=default}"`). You can override them **before** or **after** sourcing `dialog-clamp.sh` (or edit them directly if you copy-pasted the snippet):

| Variable | Default | Description |
| --- | --- | --- |
| `DIALOG_CLAMP_MARGIN_ROWS` | `6` | Rows subtracted from terminal height (room for backtitle, shadow, and padding). |
| `DIALOG_CLAMP_MARGIN_COLS` | `8` | Columns subtracted from terminal width. |
| `DIALOG_CLAMP_MIN_ROWS` | `10` | Minimum usable height on very small terminals. |
| `DIALOG_CLAMP_MIN_COLS` | `40` | Minimum usable width on very small terminals. |
| `DIALOG_CLAMP_FALLBACK_ROWS` | `24` | Fallback height when the terminal cannot be measured. |
| `DIALOG_CLAMP_FALLBACK_COLS` | `80` | Fallback width when the terminal cannot be measured. |

Example overriding before sourcing:

```bash
DIALOG_CLAMP_MARGIN_ROWS=8
DIALOG_CLAMP_MARGIN_COLS=4
source ./dialog-clamp.sh
```

---

## Interactive demo & automated tests

> **Permissions:** if you downloaded the files manually (or copied them from a filesystem that does not preserve execute bits), make the scripts executable before running the demo or tests directly:
>
> ```bash
> chmod +x demo.sh test-dialog-clamp.sh
> ```

### Interactive demo (`demo.sh`)

Opens a live `dialog` menu showcasing `msgbox`, `menu`, `checklist`, `radiolist`, `yesno`, `inputbox`, `gauge`, `auto`, `0 0`, and live margin presets. Resize your terminal window between opening boxes to see the new clamped size applied on each call:

```bash
./demo.sh              # auto-detects system language (EN or PT-BR)
./demo.sh --lang en    # force English
./demo.sh --lang pt    # force Portuguese
zsh ./demo.sh          # run explicitly under Zsh
```

### Automated tests (`test-dialog-clamp.sh`)

Runs pure-shell unit tests across whichever shells are installed (`bash` and/or `zsh`), checks syntax (`bash -n`, `zsh -n`, `shellcheck`), and automatically runs real kernel PTY tests when `python3` is available (mid-session resize, `/dev/tty` with redirected `stdin`, and headless fallback):

```bash
./test-dialog-clamp.sh
```

---

## Official `dialog` documentation

`dialog` is maintained by Thomas E. Dickey. The official references are:

- **Project homepage:** <https://invisible-island.net/dialog/>
- **`dialog(1)` manpage (PDF):** <https://www.invisible-island.net/dialog/manpage/dialog.pdf>
- **`dialog(3)` library manpage:** <https://invisible-island.net/dialog/manpage/dialog_lib.html>
- **On your machine:** `man dialog` shows the installed version's manual and `dialog --version` prints the version number.

Available options vary between releases (each manpage header lists its release date), so check the manpage for the version you intend to support.

---

## License

This project is released under the **[MIT-0 (MIT No Attribution)](LICENSE)** license — you are free to copy, paste, modify, and use it in any project without keeping the copyright notice or license text.
