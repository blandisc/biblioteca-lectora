# calibre-lotes

Arma grupos pequeños de una biblioteca de Calibre para traerlos a Gabinete poco a poco, como lo haría una persona, y probar la migración con libros reales.

```
python3 scripts/calibre-lotes/armar-lote.py "<carpeta de Calibre>" 1 /tmp/calibre-lote-1
```

Luego, en Gabinete: Ajustes › Traer de Calibre › elegir `/tmp/calibre-lote-1`. Al terminar, borra la carpeta del grupo.

- No toca la biblioteca original: copia su `metadata.db` y deja en la copia solo los libros del grupo (10 por omisión, `--tamano`).
- Van del más viejo al más nuevo por fecha de añadido en Calibre, para que Gabinete guarde el mismo orden. Los que ya estaban, Gabinete los salta.
- Necesita Python 3; nada más.

## Todo de corrido

```
scripts/calibre-lotes/migrar-todo.sh 4 103
```

Usa Gabinete Debug de la Mac (`-calibre.autoimport`, el mismo motor que «Traer de Calibre»). Por lote: trae, espera a que suba a iCloud, lo suelta de la Mac y borra el lote. Lo que pasó queda en `/tmp/calibre-lotes.log`. Un lote ya traído se puede repetir: los repetidos se saltan.
