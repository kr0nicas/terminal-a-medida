---
name: restaurar
description: Deshace los cambios que hizo terminal-a-medida en la terminal, a partir de sus respaldos. Úsala cuando la persona quiera volver atrás, quitar la configuración o recuperar su .zshrc, .bashrc, .tmux.conf o .gitconfig anterior.
allowed-tools: Bash("${CLAUDE_SKILL_DIR}/../configurar/scripts/restore.sh" --list)
license: MIT
---

# Restaurar la terminal

1. Ejecuta `"${CLAUDE_SKILL_DIR}/../configurar/scripts/restore.sh" --list` y
   muestra los respaldos (uno por ejecución de la skill, con fecha).
2. Pregunta con AskUserQuestion: deshacer solo la última ejecución (`latest`) o
   volver al estado de antes de la primera (`--all`, recomendado si quiere
   quitarlo todo).
3. Ejecuta el simulacro, sin `--yes`, y muestra la lista: `<` vuelve a la versión
   anterior, `x` se borra porque lo creó la skill.
4. Tras un sí explícito, repite con `--yes`. Nunca restaures editando archivos a
   mano: el script escribe a través de symlinks y respeta el orden de los respaldos.
5. Dile que abra una pestaña nueva o ejecute `exec $SHELL`. Los respaldos se
   conservan; los paquetes instalados no se desinstalan (dile cuáles eran si los
   recuerdas de esta sesión).
