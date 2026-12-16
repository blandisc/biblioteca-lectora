# Prueba física · Mac → iPhone → Mac

15 de diciembre de 2026. Solo datos de prueba. Se compiló LectoraCore en una app auxiliar con identificador y almacenamiento separados, se instaló en el iPhone y se retiró al terminar. La copia entre equipos se hizo con devicectl. Esta prueba no mide iCloud, la interfaz completa ni la apertura de un PDF real.

1. La Mac generó el cambio pdf:17 y una nota que contenía «Sol          azul mar. Fin.» con diez espacios. El generador eligió el título como nombre. En el primer intento el iPhone buscaba Viaje.md y no encontró la nota. Se copió el mismo texto con el nombre esperado y se repitió la ejecución.
2. El iPhone leyó el registro, buscó la frase que contiene la posición 13 y agregó su resultado al archivo Viaje.md. Escribió comic:36:2 en su propio registro para el mismo libro de prueba.
3. La Mac recibió ambos registros y combinó los cambios. Verificó que ganara comic:36:2, que hubiera dos cambios y que el texto terminara en «iPhone · Sol azul mar.». Resultado del proceso 0.

## Repetir la verificación local de la evidencia

Desde esta carpeta, con el núcleo de desarrollo compilado, ejecutar lo siguiente. El verificador Mac.swift busca expresamente Viaje.md para ignorar este README. Ambos archivos Swift documentan los dos extremos. La carpeta actual contiene únicamente la nota verificada y los dos registros.

```sh
lib="$HOME/code/biblioteca-lectora/Packages/LectoraCore/.build/debug"
tmp=$(mktemp -d)
mkdir "$tmp/Retorno"
cp -R Viaje.md registro "$tmp/Retorno/"
swiftc -I "$lib" -L "$lib" -lLectoraCore Mac.swift -o "$tmp/comprobar"
(cd "$tmp" && ./comprobar verificar)
unlink "$tmp/comprobar"
unlink "$tmp/Retorno/Viaje.md"
unlink "$tmp/Retorno/registro/mac.jsonl"
unlink "$tmp/Retorno/registro/iphone.jsonl"
rmdir "$tmp/Retorno/registro" "$tmp/Retorno"
rmdir "$tmp"
```
