# dialog-clamp

> **Language / Idioma:** [English](README.en.md) | **[🟢 Português]**

Um utilitário leve de *clamp* (limitação dinâmica de dimensões) para janelas do `dialog(1)` que uso nos meus scripts TUI em Shell.

A ideia é simples: você continua informando o tamanho ideal de cada janela no seu script, e o `dialog_clamp` mede o terminal em tempo real antes de abrir a caixa. Se o tamanho pedido couber com folga, ele é mantido intacto; se o terminal for menor (janela reduzida, painel dividido do `tmux`, sessão SSH compacta ou console serial/UART), o tamanho é reduzido automaticamente para caber na tela com margens limpas — sem quebrar o `dialog`.

**O projeto em si é apenas o arquivo `dialog-clamp.sh`.** Você pode simplesmente copiar e colar o código direto no seu script (ele é bem curto e sem dependências externas) ou importá-lo com `source`. Os outros dois arquivos do repositório existem apenas como demonstração interativa e suíte de testes automatizados.

---

## Arquivos do repositório

| Arquivo | Finalidade |
| --- | --- |
| [`dialog-clamp.sh`](dialog-clamp.sh) | **A biblioteca em si** — copie e cole no seu script ou carregue com `source`. |
| [`demo.sh`](demo.sh) | Demonstração interativa bilíngue (PT-BR / EN) com exemplos reais de vários widgets do `dialog`. |
| [`test-dialog-clamp.sh`](test-dialog-clamp.sh) | Suíte de testes automatizados (unitários em shell puro + testes com PTY real). |

---

## Compatibilidade e características

- **Shells suportados:** **Bash 3.2+** (incluindo o `/bin/bash` padrão do macOS) e **Zsh**.
- **Scripts somente Bash:** se você for copiar o código para um projeto que roda apenas em Bash, pode apagar sem medo as duas linhas comentadas com `# Zsh only; remove if Bash-only` (`[ -n "${ZSH_VERSION:-}" ] && emulate -L ksh`).
- **Seguro para modo estrito:** compatível com `set -euo pipefail` e com scripts que alteram `IFS` (como `IFS=$'\n'`).
- **Namespace limpo:** todas as variáveis públicas usam o prefixo `DIALOG_CLAMP_*` (e as internas usam `_`), evitando sobrescrever variáveis ou funções comuns do seu script (como `TERMINAL_ROWS`, `get_terminal_size` ou `BASH_REMATCH`).
- **Sem dependências extras:** usa apenas `stty` (já presente no sistema) além do próprio `dialog` do seu script.

---

## Como usar

Você pode **copiar e colar** o conteúdo de `dialog-clamp.sh` diretamente no seu script ou carregá-lo com `source` (**não precisa de `chmod +x`**, apenas permissão de leitura):

```bash
source ./dialog-clamp.sh
```

Chame `dialog_clamp` logo antes do `dialog` e passe `"${DIALOG_CLAMP[@]}"` no lugar de `<altura> <largura> [altura_lista]`.

### 1. Caixas de 2 dimensões (`--msgbox`, `--yesno`, `--infobox`, `--inputbox`, `--textbox`)

```bash
dialog_clamp 12 60
dialog --title "Aviso" --msgbox "\nOperação concluída com sucesso!\n" "${DIALOG_CLAMP[@]}"
```

### 2. Caixas com lista (`--menu`, `--checklist`, `--radiolist`)

```bash
dialog_clamp 20 70 12
ESCOLHA=$(dialog \
    --title "Menu" \
    --menu "\nEscolha uma opção:\n" \
    "${DIALOG_CLAMP[@]}" \
    "1" "Primeira opção" \
    "2" "Segunda opção" \
    3>&1 1>&2 2>&3)
```

### 3. Barra de progresso (`--gauge`)

O 3º argumento `0` é repassado intacto, funcionando diretamente como a porcentagem inicial do `--gauge`. **Para `--gauge`, passe sempre `0` no 3º argumento** e envie o progresso via `stdin` — qualquer outro número seria tratado/escalado como altura de lista, e `"auto"` viraria `altura - 8`.

```bash
dialog_clamp 10 62 0
(
    echo 25; sleep 0.5
    echo 75; sleep 0.5
    echo 100
) | dialog --title "Aguarde" --gauge "\nProcessando..." "${DIALOG_CLAMP[@]}"
```

### 4. Automático do `dialog-clamp` (`"auto"`)

Passar `"auto"` delega o cálculo para o **`dialog-clamp`**: a dimensão é expandida para ocupar toda a área útil disponível no terminal atual (já descontando as margens `DIALOG_CLAMP_MARGIN_*`). Em menus/listas, o 3º `"auto"` define a altura da lista como `altura_da_caixa - 8`.

```bash
dialog_clamp "auto" "auto" "auto"
ARQUIVO=$(dialog \
    --title "Selecionar arquivo" \
    --menu "\nEscolha um item da lista:\n" \
    "${DIALOG_CLAMP[@]}" \
    "1" "imagem-a.img" \
    "2" "imagem-b.img" \
    3>&1 1>&2 2>&3)
```

### 5. Automático nativo do `dialog` (`0 0`)

Passar `0` faz o `dialog-clamp` repassar `0` intacto para o próprio **`dialog`** decidir aquela dimensão sozinho (ajustando a caixa ao tamanho do texto/conteúdo, **sem** aplicar margens do `dialog-clamp`).

```bash
dialog_clamp 0 0
dialog --title "Aviso rápido" --msgbox "\nSalvo!\n" "${DIALOG_CLAMP[@]}"
```

> **Diferença entre `"auto"` e `0`:**
> - **`"auto"`** = automático do **`dialog-clamp`** → maximiza a dimensão até o limite do terminal respeitando as margens (`terminal - margem`).
> - **`0`** = automático nativo do **`dialog`** → o próprio `dialog` dimensiona conforme o conteúdo, sem intervenção das margens.
> - Você pode inclusive combinar os dois na mesma chamada (por exemplo, `dialog_clamp 0 60` deixa o `dialog` calcular a altura pelo texto, mas limita a largura a no máximo `60` colunas ou o que couber no terminal).

> **Importante:** chame `dialog_clamp` sempre **antes** de `VAR=$(dialog ...)`, nunca dentro de uma substituição de comando `$(...)`, para que o array `DIALOG_CLAMP` seja preenchido no shell atual e não perdido em um subshell.

---

## Como o cálculo funciona

A cada chamada, o espaço máximo útil é calculado como `terminal - margem`, respeitando um piso mínimo (`DIALOG_CLAMP_MIN_*`) para manter a caixa utilizável mesmo em terminais muito pequenos.

### Regras por argumento

| Valor passado | Comportamento |
| --- | --- |
| **Número positivo** (`1` a `999999`) | Mantido como está se couber no espaço útil; se ultrapassar, é reduzido (*clamped*) para o máximo que cabe. |
| **`"auto"`**, vazio (`""`) ou inválido | Ocupa todo o espaço útil disponível naquela dimensão. |
| **`0`** | Repassado como `0` direto para o `dialog` (auto-size nativo do `dialog`, sem margem, ou `0%` inicial em `--gauge`). |

### Regra do 3º argumento (altura da lista)

- Quando um número positivo é passado e a altura da caixa cabe no terminal, a altura da lista pedida é mantida como está.
- Quando a altura da caixa precisa ser reduzida, a altura da lista é reduzida **na mesma proporção** (`lista * altura_final / altura_pedida`), nunca ficando abaixo de `1` linha.
- Com `"auto"` (ou quando a altura da caixa é `"auto"` e a lista pedida excede o limite), a lista recebe `altura_da_caixa - 8` (reservando espaço para bordas, texto e botões), também com mínimo de `1` linha (ou `0` se a altura da caixa for `0`).

> **Nota sobre redimensionamento e texto:** o clamp é aplicado **na abertura de cada caixa** (quando `dialog_clamp` é chamado), não enquanto uma caixa já está aberta na tela. Além disso, o `dialog_clamp` limita a caixa e a lista, mas não calcula quantas linhas o texto do prompt ocupa — mantenha textos de menu concisos para terminais pequenos (como `80x24`).

### Medição do terminal em cascata

`_dialog_clamp_get_terminal_size` tenta obter o tamanho do terminal nesta ordem, aceitando apenas valores inteiros maiores que zero:

1. `stty size` no `stdin`
2. `stty size < /dev/tty` (cobre casos em que o `stdin` foi redirecionado, como dentro de pipelines ou `while read ... < arquivo`)
3. Variáveis de ambiente `$LINES` e `$COLUMNS` (útil em consoles seriais onde `stty size` costuma retornar `0 0`)
4. **Fallback** (`24x80` por padrão) caso nenhum método consiga medir o terminal

---

## Personalização

Todas as constantes padrão usam atribuição condicional (`: "${VAR:=valor}"`). Você pode sobrescrevê-las **antes** ou **depois** do `source ./dialog-clamp.sh` (ou editar direto no topo, se tiver copiado o código):

| Variável | Padrão | Descrição |
| --- | --- | --- |
| `DIALOG_CLAMP_MARGIN_ROWS` | `6` | Linhas de margem descontadas da altura do terminal (backtitle, sombra e respiro). |
| `DIALOG_CLAMP_MARGIN_COLS` | `8` | Colunas de margem descontadas da largura do terminal. |
| `DIALOG_CLAMP_MIN_ROWS` | `10` | Altura mínima do espaço útil em terminais muito pequenos. |
| `DIALOG_CLAMP_MIN_COLS` | `40` | Largura mínima do espaço útil em terminais muito pequenos. |
| `DIALOG_CLAMP_FALLBACK_ROWS` | `24` | Altura de fallback quando não é possível medir o terminal. |
| `DIALOG_CLAMP_FALLBACK_COLS` | `80` | Largura de fallback quando não é possível medir o terminal. |

Exemplo sobrescrevendo antes de importar:

```bash
DIALOG_CLAMP_MARGIN_ROWS=8
DIALOG_CLAMP_MARGIN_COLS=4
source ./dialog-clamp.sh
```

---

## Demonstração interativa e testes

> **Permissões:** se você baixou os arquivos manualmente (ou copiou de um sistema de arquivos que não preserva permissões), dê permissão de execução antes de rodar a demo ou os testes diretamente:
>
> ```bash
> chmod +x demo.sh test-dialog-clamp.sh
> ```

### Demonstração (`demo.sh`)

Abre um menu interativo no `dialog` com exemplos de `msgbox`, `menu`, `checklist`, `radiolist`, `yesno`, `inputbox`, `gauge`, `auto`, `0 0` e ajuste de margens ao vivo. Redimensione a janela do terminal entre uma caixa e outra para ver o novo tamanho sendo aplicado a cada abertura:

```bash
./demo.sh              # detecta o idioma do sistema automaticamente (PT-BR ou EN)
./demo.sh --lang pt    # força Português
./demo.sh --lang en    # força Inglês
zsh ./demo.sh          # executa explicitamente sob Zsh
```

### Testes automatizados (`test-dialog-clamp.sh`)

Executa a suíte de testes unitários nos shells instalados na máquina (`bash` e/ou `zsh`), verifica sintaxe (`bash -n`, `zsh -n`, `shellcheck`) e, caso `python3` esteja disponível, roda testes adicionais usando PTYs reais do kernel (redimensionamento ao vivo, `/dev/tty` com `stdin` redirecionado e modo headless):

```bash
./test-dialog-clamp.sh
```

---

## Documentação oficial do `dialog`

O `dialog` é mantido por Thomas E. Dickey. As referências oficiais são:

- **Site do projeto:** <https://invisible-island.net/dialog/>
- **Manpage `dialog(1)` (PDF):** <https://www.invisible-island.net/dialog/manpage/dialog.pdf>
- **Manpage da biblioteca `dialog(3)`:** <https://invisible-island.net/dialog/manpage/dialog_lib.html>
- **Na sua máquina:** `man dialog` mostra a versão instalada e `dialog --version` informa o número da versão.

As opções disponíveis variam entre versões (o cabeçalho de cada manpage informa a data), então confira a manpage da versão que você pretende suportar.

---

## Licença

Este projeto é distribuído sob a licença **[MIT-0 (MIT No Attribution)](LICENSE)** — você pode copiar, colar, modificar e usar em qualquer projeto sem precisar manter o aviso de copyright ou o texto da licença.
