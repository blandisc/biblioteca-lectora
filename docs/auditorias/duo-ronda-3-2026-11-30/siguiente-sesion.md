# Para la sesión que sigue: Gabinete en el iPhone Duo, pulido hasta 0 observaciones

Escrito el 30 nov 2026 al cerrar la sesión anterior. Rama: `claude/gabinete-duo`.

## La meta (modo goal)

Gabinete tiene que estar **rediseñada para el iPhone Duo**, no solo acomodada para que quepa. Eso incluye la barra, y aplica con el Duo cerrado, abierto y a medio abrir.

La meta se cumple solo cuando **3 agentes críticos distintos**, extremadamente duros, revisan la app en el simulador y los tres responden «0 observaciones». A eso se suma una auditoría limpia de todo lo que esté fuera de `docs/sistema-diseno.md`. No pares antes.

## Dónde quedó

- **Ronda 3:** las observaciones están en `observaciones.md`, en esta misma carpeta.
  - A1–A57: el Duo cerrado.
  - B1–B39: abierto y a medio abrir.
  - C1–C33: código y sistema de diseño.
- **Commits ya hechos:**
  - 490e7fe, 630cbf0, 8a19990, 2defb58: lector, Mesa, Diario, bienvenida, ficha.
  - 8b9d05b: Duo cerrado, de A9 a A56 y el DotLine de Por revisar. También FoldCourtesy, la mitad de pie y el pliegue de la pantalla.
  - 8ddeb11: el pliego con dos pilas, más FoldKeep / @Kept, los paneles, los avisos y Ajustes con SettingsPage. Cubre B1–B5, B7, B14, B21, C1–C3, C5–C13, C15, C17–C19, C22, C30, C32 y C33.
- **Sin comprobar:** 8b9d05b y 8ddeb11 no se compilaron ni probaron completos. El agente se detuvo justo cuando actualizaba unas pruebas que buscan texto. **Lo primero es compilar, correr las pruebas y arreglar lo que falle.**
- **Probablemente pendiente:** cruza la lista contra los mensajes de los dos commits.
  - A11, A12, A28, A29, A32, A42, A43, A57.
  - B6, B15, B22, B23, B26–B31, B34, B35.
  - C16, C20, C21, C23, C25–C29, C31.
  - A24.
  - Fijar la fecha de las capturas para que todas las posturas muestren los mismos datos (A40/B39).
- **Falso, no se corrige:** A25 (cámara del Duo) y A30 (idioma del teclado).

## Decisiones de Fernando (dictadas el 30 nov 2026)

Están en el Canvas https://claude.ai/artifact/HTcTXf6Ez8rWm7YMSvf7wX y la copia en `docs/propuestas/duo-rediseno-2026-11-29/canvas.html`.

| Código | Qué decide | Elegida |
|---|---|---|
| R2-D1 | Barra con el Duo cerrado | B: abajo |
| R2-D2 | Barra con el Duo abierto | B: columna izquierda, en la franja vacía de 84 pt |
| R2-D3 | Abierto de pie | C: lo que abres arriba, la lista abajo |
| R2-D4 | A medio abrir | B: arriba se ve, abajo se toca |
| R2-D5 | Mesa | B: lista \| detalle |
| R2-D6 | Buscar con el Duo cerrado | B: campo abajo |

- Fernando aceptó todas las recomendaciones: **R2-D1-B · R2-D2-B · R2-D3-C · R2-D4-B · R2-D5-B · R2-D6-B**. Se construyen como parte de este ciclo y son el corazón del rediseño, sobre todo la barra (abajo cerrado, columna izquierda abierto). Los críticos ya no las discuten: revisan que estén bien hechas.
- **Decisiones nuevas:** van en el mismo Canvas como R2-D7, R2-D8…, cada una con opciones lado a lado y una recomendación (regla 12).

## El ciclo

1. **Compilar.**
   - Antes, revisa `pgrep -fl "xcodebuild "`. Máximo 2 compilaciones en la Mac.
   - Usa `-derivedDataPath /tmp/dd-gabinete-duo`.
   - Esquemas `Lectora_iOS` y `Lectora_macOS`, sin advertencias.
2. **Probar.**
   - `swift test --package-path Packages/LectoraCore`, una vez normal y otra con `TZ=America/Mexico_City`.
   - `scripts/lint-design.sh` limpio.
3. **Construir R2-D1..D6** (en la primera ronda, antes de capturar).
4. **Capturar.**
   - Corre `scripts/duo-estudio.sh todos intermedios --ronda N`: 6 posturas por 60 pantallas, más o menos 1 hora. Córrelo en segundo plano.
   - Salida: `/tmp/gabinete-duo-estudio/ronda-N/<modo>/` con su hoja de contacto.
   - Simulador: «Gabinete Duo» (`DC313F4E-7347-43E4-A6FE-EEFFC77925C0`). La bisagra se mueve con `scripts/duo/duopose.m`.
   - Si se traba (dice «a display swap is already in flight» o `simctl launch` no responde): apaga solo ese simulador con `xcrun simctl shutdown DC313F4E-7347-43E4-A6FE-EEFFC77925C0` y reintenta.
   - Si la carga de la Mac pasa de ~30 (`uptime`), espera.
5. **Criticar.** Lanza 3 agentes en paralelo, solo de lectura, extremadamente duros:
   - **A:** el Duo cerrado, de pie y acostado.
   - **B:** abierto de pie y acostado, más las posturas intermedias (`entreabierto-libro`, `entreabierto-medio`).
   - **C:** el código contra el sistema de diseño: valores fuera de Theme, Space, Size, Font o Components; `ds-exception` injustificados; reglas Duo sin prueba.
   - Que miren cada captura. Si pesa mucho, que la conviertan a jpg con `sips`.
   - Que exijan rediseño, no solo que quepa, y que revisen que R2-D1..D6 estén bien construidas.
   - Guarda sus listas numeradas en `docs/auditorias/duo-ronda-N-<fecha>/observaciones.md`.
6. **Corregir** todo y volver al paso 1. La regla 16 aplica: lo que se repite se corrige en todo el repo, con su regla en `docs/sistema-diseno.md` y una prueba que falle si se rompe.
7. **Terminar** solo cuando A, B y C digan «0 observaciones» en la misma ronda.

## Reglas de la casa

- Habla en español claro.
- Un simulador a la vez, y apágalo al terminar: solo el tuyo, nunca `shutdown all`.
- Nada de `git stash`.
- Commits en español, terminando con `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Al final: commit y push, borra lo temporal tuyo y deja nada corriendo. Dile a Fernando en una línea que la sesión ya se puede cerrar.
