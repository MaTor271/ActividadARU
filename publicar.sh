#!/usr/bin/env bash
# Publica chat.html y tv.html en GitHub Pages sin cambiar de rama. Uso: ./publicar.sh "qué cambió"
set -euo pipefail
cd "$(dirname "$0")"
MSG="${1:-Actualizar sitio}"
[ "$(git branch --show-current)" = main ] || { echo "Primero ejecuta: git switch main"; exit 1; }

# 1) Guarda los cambios en main
git add .gitignore publicar.sh chat.html tv.html
git diff --cached --quiet || git commit -m "$MSG"
git push origin main

# 2) Copia las dos páginas a gh-pages (en una carpeta temporal)
TMP="$(mktemp -d)"
trap 'git worktree remove --force "$TMP/sitio" 2>/dev/null || true; rm -rf "$TMP"' EXIT
git fetch -q origin gh-pages
git worktree add -q --detach "$TMP/sitio" origin/gh-pages
cp chat.html tv.html "$TMP/sitio/"
git -C "$TMP/sitio" add chat.html tv.html
if git -C "$TMP/sitio" diff --cached --quiet; then
  echo "El sitio ya estaba al día: no hay nada nuevo que publicar."
else
  git -C "$TMP/sitio" commit -qm "$MSG"
  git -C "$TMP/sitio" push -q origin HEAD:gh-pages
  echo "Listo. En 1 o 2 minutos se verá en https://mator271.github.io/ActividadARU/tv.html"
fi
