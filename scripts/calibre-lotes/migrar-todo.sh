#!/bin/zsh
# Trae la biblioteca de Calibre a Gabinete lote por lote, sin pantalla (Gabinete Debug de la Mac).
# Uso: scripts/calibre-lotes/migrar-todo.sh <desde> <hasta>   (ej. 5 103)
# Por lote: arma 10 libros (del más viejo al más nuevo), los trae, espera a que suban a iCloud,
# los suelta de la Mac y borra el lote. Bitácora: /tmp/calibre-lotes.log
set -u
CALIBRE="${CALIBRE:-$HOME/Library/CloudStorage/GoogleDrive-fernando.irachetag@gmail.com/My Drive/Libros y Artículos de Importancia/Biblioteca Calibre}"
APP=/tmp/dd-gabinete-mac/Build/Products/Debug/Gabinete.app
TMP=$HOME/Library/Containers/mx.iracheta.gabinete/Data/tmp
LIB="$HOME/Library/Mobile Documents/iCloud~mx~iracheta~gabinete/Documents/Biblioteca"
LOG=/tmp/calibre-lotes.log
HERE=${0:A:h}

for n in $(seq $1 $2); do
  dir=$TMP/calibre-lote-$n
  rm -rf "$dir"
  python3 "$HERE/armar-lote.py" "$CALIBRE" $n "$dir" >/dev/null 2>&1 || { echo "lote $n: no hay más libros" >> $LOG; break; }
  ids=($(sqlite3 "$dir/metadata.db" "select id from books"))
  open -g -W "$APP" --args -calibre.autoimport "$dir"
  echo "lote $n: $(tr '\n' ' ' < "$dir/informe.txt" 2>/dev/null || echo SIN INFORME)" >> $LOG
  # Esperar subida y soltar (Spotlight a veces lo tiene abierto unos minutos).
  for round in $(seq 1 40); do
    left=0
    for id in $ids; do
      for f in "$LIB"/*/*"($id)"/*(.N); do
        case "$f" in *.opf|*.jpg) continue;; esac
        ls -lO "$f" | grep -q dataless && continue
        brctl evict "$f" >/dev/null 2>&1
        ls -lO "$f" | grep -q dataless || left=$((left+1))
      done
    done
    [ $left = 0 ] && break
    sleep 30
  done
  echo "lote $n: sin soltar $left" >> $LOG
  rm -rf "$dir"
done
echo "fin $(date)" >> $LOG
