# calibre-lotes

Arma grupos pequeños de una biblioteca de Calibre para traerlos a Gabinete poco a poco, como lo haría una persona, y probar la migración con libros reales.

```
python3 scripts/calibre-lotes/armar-lote.py "<carpeta de Calibre>" 1 /tmp/calibre-lote-1
```

Luego, en Gabinete: Ajustes › Traer de Calibre › elegir `/tmp/calibre-lote-1`. Al terminar, borra la carpeta del grupo.

- No toca la biblioteca original: copia su `metadata.db` y deja en la copia solo los libros del grupo (10 por omisión, `--tamano`).
- Necesita Python 3; nada más.
