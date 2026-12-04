# terminal-a-medida

Una skill de [Claude Code](https://code.claude.com) que te pregunta cómo quieres
tu terminal y configura solo eso. Respalda lo que ya tienes antes de tocarlo, te
muestra un simulacro de cada cambio y comprueba al final que todo arranca.

*[English below](#english)*

## Instalación

Dentro de Claude Code:

```
/plugin marketplace add kr0nicas/terminal-a-medida
/plugin install terminal-a-medida@terminal-a-medida
```

O desde tu shell:

```bash
claude plugin marketplace add kr0nicas/terminal-a-medida
claude plugin install terminal-a-medida@terminal-a-medida
```

Después, en cualquier sesión: `/terminal-a-medida:configurar`. También se activa
sola si le pides a Claude algo como "personaliza mi terminal".

¿Prefieres no instalar un plugin? Copia la carpeta de la skill:

```bash
git clone https://github.com/kr0nicas/terminal-a-medida
cp -r terminal-a-medida/plugins/terminal-a-medida/skills/configurar ~/.claude/skills/terminal-a-medida
```

y úsala como `/terminal-a-medida`.

## Qué pregunta

| Pregunta | Opciones |
|---|---|
| Shell | zsh · bash · fish |
| Prompt | starship · simple, sin dependencias · el tuyo |
| Tema | catppuccin · tokyonight · gruvbox · nord |
| Iconos | con Nerd Font · sin iconos |
| Moverse y buscar | fzf · zoxide · ripgrep · fd |
| Leer archivos y git | eza · bat · delta |
| Extras | tmux · Neovim con opciones básicas |
| Atajos | `ls`→eza, `cat`→bat, `gs`, `gd`, `gl` · ninguno |

Antes de preguntar, mira tu máquina: qué sistema y gestor de paquetes usas, qué
herramientas ya tienes y qué archivos de configuración existen. Así las
preguntas llegan con contexto ("ya tienes fzf") y no a ciegas.

## Qué toca y qué no

- **Todo lo generado vive en `~/.config/terminal-a-medida/`.** En tus archivos
  (`.zshrc`, `.bashrc`, `.tmux.conf`) solo añade un bloque marcado de tres
  líneas que carga esa carpeta. En fish usa `conf.d/` y no toca `config.fish`.
- **Tu `starship.toml` no se toca**: el suyo se activa con `STARSHIP_CONFIG`.
- **Tu Neovim no se toca**: si ya tienes `init.lua` o `init.vim`, lo omite.
- **delta** se añade a `.gitconfig` con un `include.path`, nada más.
- **Symlinks respetados**: si tu `.zshrc` apunta a tu repo de dotfiles, escribe
  a través del enlace y el enlace sigue ahí.
- **Nada se instala sin tu sí.** Te enseña el comando exacto. Si `sudo` pide
  contraseña, lo ejecutas tú con `! comando` dentro de Claude Code.
- **Ningún `curl | sh` por defecto.** Si tu distro no trae una herramienta,
  te ofrece alternativas y "omitirla" siempre es una opción segura: la
  configuración de una herramienta ausente queda inactiva sin dar errores.

## Deshacer

Cada ejecución guarda un respaldo en
`~/.local/state/terminal-a-medida/backups/<fecha>/` con un `manifest.tsv` de lo
que modificó o creó.

```
/terminal-a-medida:restaurar
```

o directamente:

```bash
scripts/restore.sh --list          # respaldos disponibles
scripts/restore.sh latest --yes    # deshace la última ejecución
scripts/restore.sh --all --yes     # vuelve al estado de antes de la primera
```

## Cómo está hecha

El agente conversa; los scripts hacen el trabajo que tiene que ser repetible.

| Script | Hace | Escribe en tu `$HOME` |
|---|---|---|
| `detect.sh` | inventario del sistema | no |
| `packages.sh` | qué falta y con qué comando | no |
| `render.sh` | genera la configuración desde la selección, validando cada valor contra una lista cerrada | no |
| `apply.sh` | simulacro por defecto; con `--yes`, respalda y escribe | sí |
| `verify.sh` | parsea lo generado, revisa herramientas y mide el arranque de la shell | no |
| `restore.sh` | simulacro por defecto; con `--yes`, deshace | sí |

Solo los scripts de lectura están preaprobados en la skill. `apply.sh` y
`restore.sh` pasan además por el permiso normal de Claude Code.

Probado en Ubuntu 24.04 y macOS (con el bash 3.2 del sistema). Las pruebas
corren sobre un `$HOME` temporal:

```bash
tests/run.sh
```

Más contexto en el blog: [ochoajorge.me](https://ochoajorge.me/es/blog).

## Licencia

MIT

---

## English

A Claude Code skill that asks how you want your terminal and configures only
that: shell (zsh, bash, fish), prompt (starship or a dependency-free one), theme
(catppuccin, tokyonight, gruvbox, nord), tools (fzf, zoxide, ripgrep, fd, eza,
bat, delta) and extras (tmux, a basic Neovim). It inspects the machine first,
backs up every file before writing, shows a dry run, and verifies the result.
Your own files only get a three-line marked block; everything generated lives in
`~/.config/terminal-a-medida/`. Nothing is installed without your explicit yes.

```
/plugin marketplace add kr0nicas/terminal-a-medida
/plugin install terminal-a-medida@terminal-a-medida
/terminal-a-medida:configurar
```

Undo with `/terminal-a-medida:restaurar`. The skill speaks your language; the
docs are in Spanish.
