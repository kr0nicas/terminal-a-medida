---
name: configurar
description: Configura la terminal del usuario a su medida. Pregunta shell, prompt, tema, herramientas (fzf, zoxide, ripgrep, fd, eza, bat, delta) y extras (tmux, Neovim), genera solo lo elegido, respalda lo existente y lo verifica. Úsala cuando alguien quiera personalizar, mejorar o armar su terminal, su prompt o su shell.
when_to_use: "Frases como: personaliza mi terminal, quiero un prompt bonito, configura zsh, instala fzf y zoxide, mi terminal es fea, set up my terminal, customize my shell."
argument-hint: "[opcional: lo que ya sabes que quieres, p. ej. 'zsh con starship y nord']"
allowed-tools: Bash("${CLAUDE_SKILL_DIR}/scripts/detect.sh"), Bash("${CLAUDE_SKILL_DIR}/scripts/packages.sh" *), Bash("${CLAUDE_SKILL_DIR}/scripts/render.sh" *), Bash("${CLAUDE_SKILL_DIR}/scripts/verify.sh")
license: MIT
---

# Terminal a medida

Armas la terminal de la persona con lo que ella elija y nada más. Los scripts
hacen el trabajo mecánico y verificable; tú haces la conversación y el criterio.

## Reglas

1. **Preguntar antes de instalar o escribir.** Nada entra en la máquina sin un
   "sí" explícito a una lista concreta.
2. **Solo lo elegido.** No añadas herramientas, alias ni opciones que la persona
   no eligió, aunque te parezcan buena idea. Si crees que falta algo, sugiérelo
   una vez y acepta el "no".
3. **Toda escritura pasa por los scripts.** Nunca edites `~/.zshrc`, `~/.bashrc`,
   `~/.tmux.conf`, `~/.gitconfig` ni nada de `$HOME` con Edit o Write: `apply.sh`
   respalda antes de escribir y tú no. La única excepción es el archivo de
   selección del paso 3, que va en una carpeta temporal.
4. **No ejecutes `curl … | sh`** ni instaladores remotos sin mostrar la URL,
   explicar qué hace y recibir un sí para esa herramienta en concreto.
5. **Nunca pidas ni escribas contraseñas.** Si hace falta `sudo` con contraseña,
   la persona ejecuta el comando ella misma.
6. Habla en el idioma de la persona. Sé breve: una pregunta es mejor que un párrafo.

## Paso 1: mirar antes de preguntar

Ejecuta `"${CLAUDE_SKILL_DIR}/scripts/detect.sh"` (solo lee). Resume en tres o
cuatro líneas lo relevante: sistema, gestor de paquetes, shell actual, qué
herramientas ya tiene y qué archivos de configuración existen. Señala tres
situaciones si aparecen:

- `config_.zshrc=symlink -> …`: sus dotfiles están en un repo. Los cambios se
  escribirán **a través del symlink**, dentro de ese repo. Díselo.
- `framework=oh-my-zsh` o `powerlevel10k`: si elige un prompt nuevo, chocará con
  el tema actual. Pregunta si quiere quitar el tema (lo hace él) o mantener su prompt.
- `seleccion_anterior=…`: ya usó la skill. Ofrece partir de esa selección y
  cambiar solo lo que quiera.

Si `$ARGUMENTS` ya dice lo que quiere, no repitas esas preguntas.

## Paso 2: preguntar

Usa la herramienta AskUserQuestion, en dos tandas de hasta cuatro preguntas.
Marca "(ya instalado)" en las opciones que detect.sh encontró y pon primero la
opción recomendada para su caso.

**Tanda 1**
- Shell: zsh · bash · fish. Recomienda la que ya usa.
- Prompt: starship (rápido, muestra git y lenguajes; es un binario más) · simple
  (sin dependencias: carpeta, rama y estado) · mantener el mío.
- Tema: catppuccin · tokyonight · gruvbox · nord. Se aplica a prompt, fzf, bat,
  delta y tmux.
- Iconos: ¿tu terminal usa una Nerd Font? Sí · No (si detect.sh dice
  `nerd_font_instalada=no`, recomienda No y menciona que se puede añadir luego).

**Tanda 2** (multiSelect en las dos primeras)
- Moverse y buscar: fzf (Ctrl-R historial, Ctrl-T archivos) · zoxide (`z
  proyecto`) · ripgrep (`rg`, buscar texto) · fd (buscar archivos).
- Leer archivos y git: eza (`ls` con git e íconos) · bat (`cat` con colores) ·
  delta (diffs de git legibles).
- Extras: tmux · Neovim con opciones básicas · ninguno.
- Atajos: ¿reemplazo `ls` y `cat` por eza y bat y añado `gs`, `gd`, `gl`? Sí · No.

## Paso 3: generar

Escribe la selección con Write en `${TMPDIR:-/tmp}/terminal-a-medida/seleccion.env`:

```
SHELL_CHOICE=zsh            # zsh | bash | fish
PROMPT=starship             # starship | simple | keep
THEME=nord                  # catppuccin | tokyonight | gruvbox | nord
NERD_FONT=no                # yes | no
TOOLS="fzf zoxide bat"      # fzf zoxide ripgrep fd eza bat delta
EXTRAS="tmux"               # tmux nvim
ALIASES=yes                 # yes | no
```

Luego ejecuta `"${CLAUDE_SKILL_DIR}/scripts/render.sh" <ruta_seleccion> <carpeta_salida>`
con una carpeta de salida nueva dentro de la misma carpeta temporal. render.sh
rechaza cualquier valor fuera de esas listas: si falla, corrige la selección,
no el script.

## Paso 4: paquetes

Ejecuta `"${CLAUDE_SKILL_DIR}/scripts/packages.sh" <package_manager> <herramientas…>`
con lo elegido (incluye la shell, `starship` si eligió ese prompt y los extras).
- `OK`: ya está, no se toca.
- `FALTA` + `COMANDO`: muestra el comando exacto y pregunta. Si detect.sh dijo
  `sudo=sin_contrasena`, `root` o el gestor es brew, ejecútalo tú tras el sí. Si
  dijo `pide_contrasena`, pídele que lo ejecute escribiendo `! <comando>` en el
  prompt de Claude Code, y espera a que confirme.
- `NO_DISPONIBLE`: su gestor no lo tiene (pasa con starship en Ubuntu 24.04).
  Lee [reference/alternativas.md](reference/alternativas.md) y ofrece las vías,
  con "omitirlo" siempre como opción. La configuración de una herramienta
  ausente queda inactiva y no da errores, así que omitir es seguro.

## Paso 5: simulacro y confirmación

Ejecuta `"${CLAUDE_SKILL_DIR}/scripts/apply.sh" <carpeta_salida>` (sin `--yes`
no escribe nada). Muestra la lista tal cual sale y explica en una línea qué es
cada símbolo: `+` archivo nuevo o reemplazado de la skill, `~` bloque de 3 líneas
en un archivo suyo, `-` se omite, `=` sin cambios. Pregunta si aplica.

## Paso 6: aplicar y verificar

Tras el sí, ejecuta `apply.sh <carpeta_salida> --yes` y después
`"${CLAUDE_SKILL_DIR}/scripts/verify.sh"`. Si verify.sh reporta `FALLA`, no lo
tapes: explica qué falló y ofrece restaurar.

## Paso 7: cerrar

En un mensaje corto:
- Qué quedó configurado y dónde (todo lo generado vive en `~/.config/terminal-a-medida/`).
- Cómo verlo ya: `exec zsh` (o la shell elegida) o abrir una pestaña nueva.
- Si eligió una shell distinta a la actual, el comando para hacerla la de
  inicio, `chsh -s "$(command -v zsh)"`, lo ejecuta la persona porque pide contraseña.
- Si eligió iconos sin tener Nerd Font, que la instale y la elija en los ajustes
  de su terminal (ver alternativas.md).
- Cómo deshacer: `/terminal-a-medida:restaurar`, o `restore.sh --all --yes` para
  volver al estado original.
- Tiempos de arranque que midió verify.sh, sin adornarlos.
