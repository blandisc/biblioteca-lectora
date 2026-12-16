# Antes de decir «listo»

**Criterio de cierre de Fernando para todas las sesiones de Gabinete.** Los cambios deben estar integrados en `main` y la versión de esa rama debe estar lista para instalarse en el iPhone. Verifica la compilación Release para dispositivo. Si falta la integración o la verificación, informa el pendiente. La instalación en el teléfono es un paso aparte.

Adaptado de Orbital. Cada regla tiene su «Por qué».

1. **Se mide, no se mira a ojo.** Márgenes iguales a ambos lados, títulos a la misma
   altura entre pantallas, centros compartidos: se miden en las capturas (píxeles →
   puntos). *Por qué:* «Buscar» quedó 35 pt más abajo y con otro margen que las demás
   pantallas, y a ojo no se veía.
2. **Las pruebas pasan.** `swift test` en `Packages/LectoraCore`, `scripts/lint-design.sh`,
   `python3 tools/sistema-base/revisar.py` y `scripts/app-tests.sh`. *Por qué:* las reglas que no
   se comprueban solas se rompen.
3. **Se ve en claro y en oscuro.** Las capturas de CI salen en los dos modos; se revisan
   las pantallas que cambiaron. *Por qué:* el «+» verde fichero se leía negro en claro.
4. **Una pantalla nueva sale de una receta y solo de piezas del catálogo**, y cumple los
   [principios](sistema-diseno.md#principios). *Por qué:* lo que se arma a mano se ve de otra familia.
5. **Antes de enseñar una tarjeta u hoja**, corre `scripts/revisar-tarjetas/revisar.sh <udid>` y
   mira las capturas juntas, desde cada lugar donde aparece (libro, cómic, PDF; claro y oscuro):
   ¿se ve igual desde todos lados?, ¿cabe al abrir? (el script falla si se ve menos del 85 %),
   ¿nada queda pegado ni cortado en una orilla?, ¿cada opción se distingue quieta, sin animación?,
   ¿solo medidas y piezas del sistema? Si una falla, se arregla antes de enseñarla.
6. **El informe distingue tres cosas:**
   - **Comprobado:** se vio funcionando (captura, prueba o en el iPhone).
   - **Hecho sin comprobar:** está en el código, compila, pero nadie lo ha visto andar
     (p. ej. lo que necesita tocar: escribir una nota, «Llevar a una nota»).
   - **No hecho.**
   *Por qué:* «listo» sin decir qué se vio de verdad esconde lo que falta probar.
7. **Lo que se arregla y puede volver, se vuelve parte de un principio con su prueba.** *Por qué:*
   el lápiz rojo reapareció en el lector después de cambiar la identidad.
