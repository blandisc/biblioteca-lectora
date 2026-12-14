# Sistema de diseño de Gabinete: la libreta del futuro

Cómo se vería una libreta fina en el futuro: la misma elegancia, con minimalismo tecnológico.
Precisión en vez de materiales: líneas finísimas, mucho aire, versalitas, cifras exactas y un
solo verde. Nada de cuero, hendidos ni costuras.

Todo valor visual es un **token** (`Theme`, cada uno con su comentario en el código); toda pieza
repetida es un **componente**; toda pantalla sigue una **receta**. Lo nuevo se arma con lo que ya
hay: si falta algo, se agrega al sistema y a su catálogo aquí primero.

## Principios

Cada principio dice lo que nota quien usa la app; la medida exacta vive en el código con su nombre.
Uno nuevo solo si no cabe en uno de estos, y con su prueba. `testEveryPrincipleNamesItsTests`
comprueba que cada prueba nombrada existe, que cada principio tiene al menos una, que toda prueba de
reglas está en alguna fila y que su nombre dice lo que notas (no una ronda, una fecha ni «arreglos»).
Los principios de los datos, los archivos y la rapidez (12 a 14) viven en `docs/reglas-datos.md`, con
la misma forma y la misma prueba.

| # | Principio (lo que notas) | La cuidan (tests) |
|---|---|---|
| 1 | Todo se ve de la misma familia: cada pantalla nace de su receta y sus piezas, nada suelto. | `testSourcesAreFound`, `testEveryPrincipleNamesItsTests`, `testScreensUseOnlyTokens`, `testNoArithmeticBetweenTokens`, `testPushedScreensUseTheRecipe`, `testFormsUseThePaper`, `testScreensUseCatalogPieces`, `testDesignPiecesDontKnowTheApp`, `testScrollingScreensUseTheRecipe`, `testEveryPieceIsInTheCatalog`, `testEveryTokenIsUsed`, `testExceptionsAreDocumented`, `testRadiiKeepTheScale`, `testSpaceAliasesNameTheScale`, `testRomanCapsOnlyForMarkAndLabels`, `testCapsComeFromThePieces`, `testSectionsUseTheirHeader`, `testSpacingKeepsTheHouseScale`, `testEveryScreenFollowsARecipe`, `testAlertsFollowTheirItem`, `testGlassCardsBreathe`, `testCloseButtonsKeepTheirAir`, `testHangingQuoteClosesInTheSameColor`, `testCoverRowsBreathe`, `testFormButtonSeparatorStartsWithTheRows`, `testFormLabelsLineUpWithTheTitle`, `testCoverCardRowsReachTheEdge`, `testReadingArtCardSitsInside`, `testScreenTitlesShareTheirPlace`, `testTilesKeepTheirNamesOffTheEdge`, `testLookCardIsOneForEveryReader`, `testToolTabsAreLarge`, `testNoteAndArrowsKeepTheirMargins`, `testAppearancePanelEndsWithAir` |
| 2 | Un solo verde, solo para dónde estás, lo que avanzas y lo tuyo; las acciones van en tinta. | `testAccentActionGoesLast`, `testNoRedPencilLeft`, `testOnlyPiecesPaintTheAccent`, `testOneGreenForEverything`, `testNoSystemBlueOrLooseColors` |
| 3 | Una sola acción principal por pantalla; saltar nunca lo es. | `testOneMainActionPerScreen`, `testSkippingIsNeverTheMainAction`, `testMainActionIsDarkInBothModes` |
| 4 | Siempre se lee: buen contraste, nada menor de 12, negrita solo en títulos y cifras; el aviso que se va solo («Deshacer») se lee, dura lo que tardas en leerlo, sale justo arriba de lo de abajo (el dock, la barra del lector o de la Mac, el teclado; nunca encima), uno a la vez y se quita llevándolo a un lado. | `testFloatingNoticesUseOnePiece`, `testTextColorsAreReadable`, `testNoTextUnderTwelve`, `testBoldOnlyForTitlesAndFigures`, `testAsideTextIsReadable`, `testNothingReadIsPaintedLikeATrack`, `testRomanLabelsKeepTheirFiguresReadable`, `testDisabledRowsLookDisabled`, `testIconButtonsLookOff` |
| 5 | Cabe con la letra más grande, todo se toca con el dedo y con VoiceOver, ningún nombre se corta. | `testEveryTapHasAnAccessibleWay`, `testFitsLargeTextAndFingers`, `testBookTitlesWrapAtLargestText`, `testTileNamesNeverTruncate`, `testAppearanceOpensWhole`, `testInkReachesPDFAndComic`, `testAppearanceGrowsInsteadOfScrolling`, `testClippedTextEndsWithEllipsis`, `testRowValueKeepsItsChevron`, `testSessionSummaryButtonsFitOneRow`, `testShelfNameNeverSplitsAtLargestText`, `testLargestTextLeavesABookInSight`, `testDuplicateMarkNeverTruncates`, `testExcerptCutsBetweenWords`, `testSearchExcerptLeavesTheTitleOut`, `testPreviewsEndAfterAWholeWord`, `testDotsNeverHang`, `testStatTrioLeavesAirAndWrapsItsLegend`, `testWelcomeFooterAndStepFit`, `testShortDetailTitleHasACap`, `testChapterShortNameSaysWhichOne`, `testSlitWorksWithVoiceOver`, `testHiddenCopiesNeverSetTheBaseline`, `testMenusShrinkAndPairsCountTheRail`, `testSmallScreensKeepHeadersAndPaper`, `testShortScreensSpendNoRowOnTheTitle`, `testStatTrioShrinksInShortWindows`, `testEveryPanelWithAFieldSaysTyping`, `testWelcomeKeepsItsExitsAtTheFoot` |
| 6 | Cifras y fechas en buen español, y que concuerden con lo que cuentan. | `testDatesAndNumbersInSpanish`, `testFiguresAreExact`, `testCountsAgreeWithTheirNumber`, `testEmptyWeekHasNoEmptyBars`, `testEmptyLibraryHasNoSort` |
| 7 | Te hablo de tú, digo qué pasó (y, si algo baja, cuánto lleva) y qué hace cada botón; siempre hay salida. | `testNoPromisesOfFutureFeatures`, `testStayButtonsUseTheTable`, `testNoticesSayWhatHappened`, `testButtonsSayWhatTheyDo`, `testWaitingSaysWhat`, `testCloudDownloadShowsHowMuchArrived`, `testEveryWelcomeExitClosesIt`, `testAddingBooksWaitsForICloudEverywhere`, `testCloudNoticeHasItsOwnWords`, `testAddingSaysWhyItWaits`, `testEmptyCloudLibraryShowsOnlyItsState`, `testRefusalsAreSaid`, `testImportFailuresSayWhy`, `testRestoredReaderOfAMissingBookCloses`, `testReaderErrorsInSpanish`, `testEmptyScreensSpeakInWords`, `testEmptyFiltersSayWhatIsMissing`, `testHardcoverFooterSpeaksWords`, `testLetterJumpIsNotASort`, `testSavedSearchIsNotOfferedTwice`, `testNothingComesInWhileDownloading`, `testTidyWaitsForICloud`, `testCabinetStaysPutWhileDownloading`, `testOnlyClosingGoesRight`, `testNoteHasOneWayOutWhileWriting`, `testReaderToolsCloseLikeAppearance`, `testBarExitsCarryASymbol`, `testPageAlertsReadLikeTheApp`, `testSettingsExitsAndToolNamesStay`, `testBackHidingGoesBeforeTheRecipe`, `testCloudStatesCanBeSimulated`, `testSwipedRowsLiveInASwipeContainer`, `testAddingABookShowsWhatChanged`, `testShelfFillsFromAListAndManyAtOnce`, `testShelfQuestionsAreBottomCardsWithShortButtons`, `testAddingShowsAnArrivalCardAndShelvesAreFindable`, `testSettingsReadAtAGlance`, `testChosenOptionSitsInsideItsRail`, `testEveryBookMenuMarksFinished` |
| 8 | Lo mismo se llama y se ve igual en iPhone y Mac, y cada uno usa lo suyo. | `testMacReachesTheSameScreens`, `testTextsNeverRunTogether`, `testNamesKeepTheirDirection`, `testPeopleReadWordsNotSyntax`, `testMacSaysTheNameOnce`, `testSameWordsOnBothPlatforms`, `testIsolatedNamesKeepTheirDirection`, `testEachTabIsNamedOnce`, `testGuideAndGoToDoNotShareAnIcon`, `testReviewBulkActionsLookLikeActions`, `testChapterAndResultNeverShareAName`, `testBookSearchReadsLikeSearch`, `testMacTableRelaysOutOnceTheWidthSettles`, `testMacTableRelaysOutAndKeepsYourPlace`, `testColumnsKeepTheirOrderAndEachTableItsStep`, `testMacTableGivesTheRoomToTheTitle`, `testDeskCanBeArrangedByDragging`, `testListsUseAppleSplit`, `testTabsAreTheNativeBarEverywhere` |
| 9 | En el Duo o acostado, nada cae en el pliegue ni se esconde (la bisagra la dice iOS). | `testDeskIsOnlyDeskWhenOpen`, `testClockFadesIntoPaper`, `testOpenBookIsAlwaysTwoPages`, `testOpenPagesReachTheFold`, `testTabBarStepsAsideForPanels`, `testSettingsIsOneColumnInAppleSheet`, `testTwoColumnsOnlyLyingDown`, `testOpenedPagesChangeAndHideTheListButton`, `testFormsStayClearOfTheSystemStrips`, `testOpenStandingIsOneScroll`, `testHingeComesFromApple`, `testScreenActionStaysInBar`, `testFoldListsNeverPushThemselves`, `testTabletopIsHalfOpenWithTheFoldAcross`, `testListReachesTheFold`, `testHalvesSeeTheirOwnHeight`, `testSheetsAreTheirOwnWindow`, `testSearchKeepsTypingAcrossTheFold`, `testClosedNotesAreForgotten`, `testBarsAlwaysBelow`, `testSheetsMeasureLikeWindows`, `testScreenActionsStayClearOfTheClock`, `testLetterPanelBesideTheBookWhenShort`, `testDeskBookFitsAboveTheFold`, `testHalfOpenBridgeSitsBelowTheFold`, `testReaderToolsKeepOneTitleAndNoPeekingButtons`, `testKeyboardLeavesBookResultsInSight`, `testLetterSheetLeavesTheBookInSight`, `testTextColumnHasACap`, `testBookUsesTodaysSides`, `testHalfOpenBridgeHoldsAllButtons`, `testOpenDuoNothingFallsOnTheFold`, `testShortWindowShowsNameBesideBack`, `testClosedDuoNoteAndButtonsReadWhole`, `testOpenDuoCalendarAndBookFitTheirHalf`, `testClosedDuoTabsAndNoticesReadTheSame`, `testTabletopTouchesBelow`, `testSettingsHaveOneMarginAndOnePaper`, `testStackedPairIgnoresTheKeyboard`, `testFoldBuildersDoNotReadFoldEnvironmentFromOutside`, `testBridgeAndScreensPaintTheirPaper`, `testFoldFollowsTheHingeInMultitasking`, `testCardsOpenInAHalfWhenStanding`, `testFoldingKeepsWhatIsOpen`, `testSearchFieldRestsOnHomeBar`, `testOpenStandingAaIsTheNativeSheet`, `testComingBackKeepsWhereYouWere` |
| 10 | Con Reducir movimiento nada se desliza; nada se anima para siempre ni vibra solo. | `testTabsRespectReduceMotion`, `testReadingNeverVibratesByItself`, `testGuidesRespectReduceMotion`, `testFoldingTextNeverAnimatesLineLimit` |
| 11 | Leer es tranquilo: la página nunca enseña dos textos, ni brinca (tampoco cuando llega una imagen), ni pierde dónde vas; la lectura rápida empieza donde ibas, deja regresar, no mueve la palabra que lees, la pone al centro de la ranura (sin nada más que el texto), en pausa elige lo mismo que lee (frase o palabra) y lee al ritmo que dice; «Aa» se ajusta con palabras (nunca cifras), nunca justifica una columna angosta y el modo tinta va encima de lo tuyo sin borrarlo; en el cómic, el cuadro y su penumbra se mueven juntos y el zoom va hacia tus dedos sin salirse de la página. | `testReaderFractionsAreChecked`, `testComicZoomMovesAsOne`, `testBookmarksComparedAgainstTheWholePage`, `testPagesNeverShowTwoTextsAtOnce`, `testPageTurnNeverFreezesOrJumps`, `testLateImagesKeepThePageNumber`, `testTextNeverShowsBehindTheFolio`, `testLinesAreEvenlySpaced`, `testContinuousTextStopsAboveTheFooter`, `testReaderBarStaysUsable`, `testReaderJustifiesOnlyWideColumns`, `testPartsAreNotChapters`, `testPullHintKeepsItsPlace`, `testPDFComicStartsInPanels`, `testReaderStaysOpenWhenItsFolderMoves`, `testSlitBreaksAtLineBreaks`, `testGuideIsASheetAndStartsWhereYouTap`, `testReopensWhereYouLeft`, `testPositionIsSavedWhenLeaving`, `testOpeningAnotherBookSavesThePreviousPosition`, `testCourtesyIsRememberedNotCounted`, `testSlitStepsUpAndDown`, `testPausesShrinkWithPaceButNeverVanish`, `testSlitStartsAtAWholeSentenceOrTheChosenWord`, `testSlitJumpsBySentence`, `testSlitPausedShowsTheWholeParagraph`, `testSlitSaysMinutesLeft`, `testSlitSkipsNotesWithAMarker`, `testSlitReadsAtTheChosenPace`, `testSlitFadesOnlySlowPhrases`, `testSlitColumnPicksWords`, `testPhraseModeChoosesPhrases`, `testContinuousBookmarkDrags`, `testChosenReadingToolsStay`, `ReaderLookTests`, `testSlitPhraseIsCentered` |

Las reglas comunes de la casa (SB-1 a SB-5) las revisa `tools/sistema-base/revisar.py` en CI.
Excepción puntual a un token o una pieza: `// ds-exception: <motivo>` en la línea y su fila en
«Excepciones»; antes de agregar una, intenta un token o una pieza nueva.

## Tokens (`Design/Theme.swift`)

### Color (claro / oscuro)

| Token | Claro | Oscuro | Uso |
|---|---|---|---|
| `paper` | `#F8F7F4` | `#161514` | Fondo de todas las pantallas |
| `field` | `#EFEDE8` | `#242320` | Campos, filtro activo, botón secundario |
| `ink` | `#1C1B19` | `#ECE9E2` | Texto |
| `onInk` | `#FFFFFF` | `#141413` | Texto sobre tinta |
| `action` | = `Green.light` | = `Green.light` | La acción principal (`PrimaryButton`): el verde hondo en los dos modos (principio 3) |
| `onAction` | `#F3EFE6` | `#ECE9E2` | Letra sobre la acción principal |
| `secondaryInk` | `#6F6C65` | `#9C988F` | Texto secundario (contraste ≥ 4,5 sobre `paper`) |
| `tertiaryInk` | `#837F78` | `#7C7870` | Folios y etiquetas pequeñas (contraste ≥ 3 sobre `paper`) |
| `track` | `#E6E3DC` | `#34322E` | Pistas y separadores |
| `sunken` | `#F2F0EB` | `#121110` | El papel hondo de Ajustes, debajo de sus tarjetas (AJ-D, AJ-8) |
| `card` | `#FFFFFF` | `#1F1E1C` | Una tarjeta de Ajustes |
| `accent` | `#0F4A35` | `#4FB386` | Verde botella (AC-3, 26 nov 2026), el único acento: dónde estás, lo que avanzas y lo tuyo (principio 2). Solo lo pintan las piezas. Sale de `Theme.Green`, la única fuente del verde (26 nov 2026). También es el color del sistema (enlaces, «Listo», alertas), la tarjeta para compartir y la acción principal: **para cambiar el acento se cambian las dos líneas de `Theme.Green` y nada más** |
| `onAccent` | `#FFFFFF` | `#141413` | Letra sobre el verde: la tarjeta para compartir, la portada del dibujo de Ajustes |
| `highlight` | = `accent` | = `accent` | Lo tuyo: subrayados, marcadores, citas y enlaces de notas, en la app y dentro del libro (`reader.js` lo recibe de `Theme.Green.css`, nunca escribe un color). Todo apunta aquí |
| `onSelection` | del sistema | del sistema | Solo en la Mac: la letra de una fila elegida en la tabla, sobre el verde de la selección (`MacCell`, MX-B); blanca, 4,7 : 1 sobre el verde en oscuro |

**Etapas de lectura** (`Theme.stage(_:)`): del gris al verde del acento, el mismo verde
a distinta intensidad (`Emphasis.whisper` 0,22 · `half` 0,45 · `strong` 0,72 ·
inmersa, entero), así no queda ningún verde aparte (26 nov 2026):

| Etapa | Color |
|---|---|
| Interrumpida | `track` |
| Hojeo | `accent` al 22 % |
| Ligera | `accent` al 45 % |
| Activa | `accent` al 72 % |
| Inmersa | `accent` |

Los fondos del lector (Papel, Blanco, Noche cálida, Negro) viven en `ReaderPalette`.

### Espacio (`Theme.Space`)

`xs 4 · s 8 · l 16 · xl 24 · xxl 32 · xxxl 48`, más `xxs 2` solo dentro de `Design/`. Cada medida con
nombre (`gutter`, `rowY`, `fold`…) se escribe como su paso, nunca como un número nuevo, y nunca se
suman tokens: si hace falta otra medida, se nombra en `Theme`. Un renglón con acciones bajo su dato («Internet: …»,
«Quitar la serie») deja el mismo hueco arriba de su raya que uno sin ellas: el área de toque no se ve como aire
(`fieldActionBleed`; `EspacioBajoAccionesTests`).

### Radio (`Theme.Radius`)

`cover 4 · control 8 · inset 12 · tile 16 · panel 28`. Una portada tiene una sola esquina.

### Lo demás

`Theme.Size`, `Theme.Window`, `Theme.Mac`, `Theme.Reader`, `Theme.CoverArt`, `Theme.Emphasis`, `Theme.Scale`,
`Theme.Lists` y `Theme.Motion`: cada medida con su nombre y su comentario en el código. `Emphasis` es la escala de
opacidades (`gone` 0 · `veil` 0,06 · `tint` 0,1 · `ghost` 0,12 · `edge` 0,16 · `whisper` 0,22 · `faint` 0,25 · `half` 0,45 ·
`muted` 0,55 · `soft` 0,6 · `aside` 0,62 · `strong` 0,72 · `folio` 0,74 · `secondary` 0,75 · `glass` 0,8 · `pressed` 0,85 ·
`full` 1) y `Scale` la de tamaños relativos; en ellas y en `Radius` una medida tiene un solo nombre (`testEveryTokenIsUsed`). Vidrio y
material solo salen de `Theme`: `glassCircle()`, `glassPanel(cornerRadius:)`, `roundInGlass()` y
`coverBadge(in:)`. `Theme.shade` es la única sombra.

### Identidad

Neoclásico mínimo: del mundo grecorromano solo las mayúsculas romanas, el interpunto «·» y el aire.
El gabinete (el portaetiquetas de latón de un cajón) vive en el ícono; en la app solo queda su color.
Como mucho **un** ícono de acción en verde por pantalla (`AccentIconButton`). El modo oscuro se queda
neutro; solo cambia el verde. Ícono en `App/Resources/Assets.xcassets/AppIcon.appiconset`.

### Tipografía (`Font`)

| Token | Fuente | Uso |
|---|---|---|
| `.screenTitle` | New York `Letter.screenTitle` (30) medium, crece con el tamaño de texto (`.screenTitleFont()`, y `UIFont.screenTitle` en los títulos grandes del sistema) | Título de pantalla |
| `Letter.fixedShapeLargest` | Hasta `.xxxLarge` | Tope de la letra dentro de una forma de 44: `roundInGlass`, `glassCircle`, `IconButton`, `AccentIconButton` |
| `Letter.drawingLargest` | `.large` | Los dibujos de Ajustes (`SettingsArt`) no crecen: lo que dicen está en sus filas y en VoiceOver |
| `Letter.readerChromeLargest` | `.accessibility1` | Tope de lo que flota sobre el libro (tarjeta de abajo, barra de lo elegido, tarjeta del subrayado) y de lo fijo al pie de una lista (`BottomBar`): con AX5 tapaba casi media página |
| `Letter.fieldLargest` | `.accessibility2` | Tope de la letra de un campo de un renglón (`SearchField`): con AX5 lo escrito se leía «Cortá…» (ronda 3 del Duo, A31) |
| `Letter.headerLargest` | `.accessibility1` | Tope de los rótulos y controles de una lista (`CapsText`, `SectionLabel`, `FilterBar`, `SortMenu`, `LetterJumpMenu`) y del encabezado de la Mesa: con AX5 llenaban la pantalla y no se veía ningún libro, y la fecha salía más grande que «GABINETE». Con letra AX, la Mesa pone el título y su botón antes que la portada (ronda 5, A5) |
| `.bookTitle` | New York 28 medium | Libro protagonista (Mesa, ficha), el tiempo de una sesión («28 min de lectura»), títulos de estado vacío |
| `.bookTitleShort` | New York 22 medium | Lo mismo en una ventana baja (ficha, Mesa, «Sesión terminada» y las cifras de `StatTrio` del Duo cerrado acostado; ronda 10, A21): con 28, un título largo junto a la portada se cortaba en tres palabras (ronda 8, A13) |
| `.rowTitle` | New York 17 | Títulos en filas, citas |
| `.quote` | New York 17 itálica | «Donde lo dejaste» |
| `.prose` | New York 16 | Sinopsis |
| `.code` | SF Mono 16 | Bloques de código de una nota (`NoteBody`), con sus renglones |
| `.brandMark` | Cinzel 16, espaciado `Tracking.brandMark`, hasta `Letter.brandLargest` (AX2) | «GABINETE» en la Mesa y en la tarjeta para compartir |
| `Tracking.caps` | 1,6 de espaciado en versalitas de texto | La fecha de la Mesa, «DONDE LO DEJASTE» |
| `Tracking.none` | Sin espaciado: las cifras y el «Nº» dentro de un rótulo en versalitas (`SectionLabel`), que con el espaciado del rótulo se leían sueltas (ronda 6) | «Nº 3» en el rótulo de una serie |
| `.sectionLabel` | Cinzel 12 medium, mayúsculas, `Tracking.sectionLabel` | Rótulos de sección |
| `.statusLine`, `.fieldHint` | SF 15 y SF 13 | La franja de estado al pie de una ventana de la Mac y la pista bajo un campo: la Mac no escribe `.font(.subheadline)` a mano (P3) |
| `.sectionFigures` | SF 12 medium, cifras del mismo ancho | Las cifras dentro de un rótulo romano (`SectionLabel`): «Nº 12» |
| Sistema | SF (`.body`, `.subheadline`, `.footnote`, `.caption`) | Toda la interfaz |
| `.icon`, `.largeGlyph`, `.badge` | SF para íconos: de botón, grande e insignia chica (12 desde P3; antes `caption2`, 11) | Íconos |
| `.rowTitleMedium`, `.rowTitleStrong`, `.iconMedium` | New York 17 con peso; ícono con trazo medio | Un valor o la primera fila que manda; saltar 30 s en el reproductor |
| `strongWeight()`, `strongWeight(_:)`, `mediumWeight()` | El peso dentro de un texto armado de piezas o de un botón que hereda su letra; lo que confirma una hoja («Guardar cambios», «Usar esta portada») va en seminegrita y salir no (ronda 6, A42) | «1 248» en la muestra del pie, «Guardar la nota», «Guardar cambios». Nunca `.fontWeight(…)` ni `.rowTitle.weight(…)` a mano (ronda 3 del Duo, C23: el patrón no los veía) |

Regla de oro: **New York para lo que es del libro, SF para la interfaz, Cinzel
solo para la marca y los rótulos** (nunca para títulos de pantalla ni texto
largo). Cinzel (OFL) va en `App/Resources/Fonts`.

## Componentes (`Design/Components/`)

| Componente | Qué es | Dónde |
|---|---|---|
| `.screen()` | Receta de pantalla raíz: papel, sin barra de navegación, destinos de libro y serie | Mesa, Biblioteca, Cuaderno |
| `.formScreen()` | Receta de formulario: el papel de la app de fondo (`formPaper`: dentro de Ajustes, su papel hondo, también en el lomo y la franja a medio abrir; ronda 11, C6 y C14), no el gris del sistema; las tarjetas en el margen de toda la app (`gutter`), no en el de iOS, y fuera de las franjas del sistema a cada lado (`FormMargins`: en la página derecha del Duo abierto la tarjeta de Readwise quedaba bajo la ✕ y la columna de la hora, D-10C), así el título de la hoja, sus botones y sus tarjetas tienen una sola orilla y nada brinca al entrar de Ajustes a una conexión (ronda 8, A18, A19, A30); el rótulo y la nota de cada sección con `.formEdge()`, a la orilla de su tarjeta, alineados con el título (solo lo de dentro de la tarjeta lleva sangría: un formulario tiene dos márgenes, no tres; ronda 5 del Duo, A16; antes de iOS 26 `.formEdge()` no cambia nada y quedan con la sangría de iOS); botones en tinta (principio 2) y los interruptores prendidos en verde (`AccentSwitchStyle`) | Conexiones, Reglas, Editar datos, Buscar con otros datos |
| `.pushedScreen(título)` | Receta de pantalla empujada u hoja: papel, título en línea, controles del contenido en tinta (interruptores en verde, `AccentSwitchStyle`); los botones de la barra de vidrio, en tinta como en iOS 26. `bar: false`: una hoja sin barra que se cierra con la ✕ de su encabezado (Ajustes, UX-6b) | Ficha, serie, nota, Diario, Por revisar, Lector › herramientas, Sesión, Llevar a una nota, Traer de Calibre, Bienvenida |
| `.inlineTitle(título)` | Título de la barra, siempre a la izquierda y en la serif de los títulos (`inlineLarge`, que iOS pone en su renglón bajo la barra); sin título, la barra de un renglón, sin guardar el lugar del grande (ronda 7, A7 y A13): centrado, iOS lo ponía al centro acostado y a la izquierda de pie (ronda 5, A18; ronda 6, A21, B13), y dentro de un botón de la barra lo cortaba en «Do…» (ronda 6, A5). Lo usan `.pushedScreen`, los formularios empujados y las herramientas del libro | Lo empujado con `.pushedScreen(título)` (Diario, una sesión), herramientas del libro |
| `.sheetTitle(título)` | Título de una hoja con dos botones de texto en la barra: va debajo de ellos, en grande, porque en medio no cabe (UX-3a). En `.pushedScreen` es `sheet: true` | Editar datos, Buscar con otros datos, Portada |
| `.question(título)` | Toda pregunta antes de hacer algo: un aviso al centro con la acción y su botón para quedarse a la vista (principio 7). `confirmationDialog` no: en iOS 26 sale como globo y esconde ese botón (auditoría 8) | Borrar una nota o un estante, desconectar, ordenar, mover el Gabinete, lotes de Por revisar |
| `.screenContent()` | Margen `gutter`, aire `screenTop`/`screenBottom` (en una ventana baja, `Space.l` arriba), tinta; el texto en el renglón cómodo (`ReadingColumn`; `wide: true` en Mesa, Biblioteca y cada página de un `Spread`, donde mandan las portadas o la página ya mide lo suyo). `card: true` en una tarjeta que abre a su alto (`fitsSheet`): abajo el mismo margen que a los lados, sin hueco bajo su último renglón (8 dic 2026) | Todo contenido con scroll |
| `WindowLayout` · `.measuresWindow()` | La forma de la ventana (del paquete, con su prueba): el pliegue (la división que da iOS, `ReservedRegion` `.division`: Apple dice dónde está la bisagra), si es baja (`Window.shortHeight`) y si el sistema ocupa una franja a un costado. La miden la raíz de las pestañas, el libro y la bienvenida; ninguna pantalla pregunta qué aparato es y si la bisagra está a medio abrir (`halfOpen`, la división activa; con el pliegue de lado a lado es `tabletop`: arriba se ve, abajo se toca, R2-D4-B) | Duo cerrado y abierto, iPhone acostado |
| `Spread` | El pliego: lo principal y su acompañante, separados por `Space.spreadGap` (o `gap: Space.deskGap` en la Mesa), una bajo otra en un iPhone de pie (como siempre), lado a lado en una ventana baja (`Window.sideBySideShare`) y cada una en su página con el Duo abierto y acostado, nunca sobre el lomo; con el Duo abierto y de pie, una bajo otra en un solo desplazamiento, como en el iPhone: en dos mitades eran dos pantallas pegadas y lo de arriba se cortaba en el pliegue (la Mesa, M-2; la ficha junto a la lista tapaba su título y su autor, 1 dic 2026); solo a medio abrir lo principal va arriba del pliegue y su acompañante abajo, al pulgar, cada mitad con su desplazamiento (`WindowLayout.halves`, ronda 7, B6, B7, B9), y ahí la ficha pone la portada chica junto al título, como la Mesa, para que título, autor y «Seguir leyendo» quepan arriba del pliegue. Lo que se lee de un vistazo va así: en la bienvenida la pregunta y su respuesta (acostado, el botón se ve sin desplazar; abierto de pie, el primer paso lleva sus dos frases con el título y no deja un título solo arriba, ronda 6, B17), en el Diario la gráfica y sus libros. Con `footer:`, lo que se queda fijo al pie de la respuesta (`BottomBar`): al pie de la pantalla si van una bajo otra, al pie de la segunda parte si no. La Mesa lo usa de pie; abierta y acostada, Mesa en las dos páginas (M-1) | Mesa de pie, ficha, bienvenida, Diario |
| `ReadingColumn` · `.readingColumn(prose:)` | El renglón cómodo: unas 68 letras del texto normal (`Size.readingLine`), que crecen con el tamaño de texto de iOS, pegado al margen izquierdo; si cruzaría el pliegue, se queda en la página izquierda. La prosa (`prose: true`, también `.screenContent(prose:)`: una nota) se queda siempre en él, también acostada (ronda 7, A16). En una ventana baja sin pliegue, o una sin pliegue que no pasa de 680 de ancho (una hoja con el Duo abierto de pie dejaba 100 pt vacíos a la derecha, ronda 6, B8), llega hasta `Window.shortMeasure` (680): el Duo cerrado acostado va de orilla a orilla y el encabezado tiene una sola orilla derecha (ronda 4, A18), pero la prosa de un iPhone grande acostado no corre 800 pt (ronda 5, C2). Lo mismo con el pliegue de lado a lado (el Duo abierto de pie o a medio abrir): todas las pantallas llegan a la misma orilla derecha (ronda 5, B14). En la Mac no cambia nada | `.screenContent()`, `.formScreen()`, nota |
| `.sidePanel(isPresented:)` · `.sidePanel(item:)` · `SheetDismiss` · `CloseButton.Action` · `PanelIdealHeight` | Una hoja que, con el Duo abierto y acostado, se abre en una página (la otra a la vista, atenuada; tocarla cierra) y nunca sobre el pliegue; abierto de pie (y a medio abrir sobre la mesa), en una mitad con la otra atenuada: lo que se escribe («Editar datos», «Llevar a una nota», buscar en el libro, Readwise, los paneles de Por revisar: `typing:`) en la de arriba, con el teclado abajo como una laptop, y lo demás («Portada», «Aa», las herramientas, «Sesión terminada») en la de abajo, al pulgar; si su contenido no cabe en esa mitad, dice su alto (`PanelIdealHeight`) y sube sobre el pliegue lo necesario en vez de desplazarse («Aa», 1 dic 2026) (ronda 7, B8: cruzaban el pliegue como hoja; ronda 8, C1 y C3: en la de abajo el teclado tapaba lo que escribías); Ajustes ocupa la ventana como su propio pliego (B4). A medio abrir, lo que se escribe va arriba con sus botones («Guardar cambios», «Buscar con estos datos»): abajo va el teclado, como en una laptop, y la franja de R2-D7-B quedaría bajo él (ronda 9, C5). Quien lo abre no tiene que cruzar el pliegue: abierto desde la lista de abajo o desde «Sesión terminada», el panel sube a la raíz y va en su mitad (ronda 9, C1 y C2). Cada panel con un campo lo dice con `typing:` (`testEveryPanelWithAFieldSaysTyping`). Lo decide `PanelPlacement` (del paquete, con su prueba, `PanelPlacementTests`); en lo demás, la hoja de siempre. Abierto desde una pantalla empujada (la ficha en lista | detalle), sube a la raíz (`PanelHost`): encima de la ficha iOS regresaba a la lista. Lo de adentro se cierra con `SheetDismiss`, no con `dismiss`. Lo que sube lleva el ambiente de quien lo abrió y se actualiza mientras está abierto; para VoiceOver es modal, toma el foco y se cierra con el gesto de escape; el velo es `Theme.shade` a `Emphasis.ghost`; con `paper:` conserva el papel del libro («Aa»). Una hoja es otra ventana (`.sheetWindow()`, `WindowLayout.ownWindow`): no hereda el pliego ni la mitad de quien la abrió (Ajustes de pie como hoja se partía en dos, ronda 4) | «Aa», herramientas, Resumen, Editar datos, Portada, Ajustes |
| `bridgeBelow` · `panelCovers` · `BridgeGap` · `.pinnedFooter` · `SpreadFooter` | A medio abrir sobre la mesa (R2-D7-B), lo que abres arriba baja sus botones («atrás», la acción, el pie de un `Spread`) a la barra de abajo de su pila, que el pliego pone en una franja de `Size.bridgeBar` bajo el pliegue; `BridgeGap` (en las tres recetas) deja libre el lomo sobre esa franja, y también el alto de la franja si la pantalla no trae botones abajo (ronda 7, C4); Ahí van también «Empezar a leer» de la ficha y la ✕ de Ajustes (ronda 7, C3 y C5). `BridgeGap` usa relleno y no margen seguro: lo que se desplaza pasaba bajo el margen y se veía sobre el pliegue y bajo la franja (ronda 8, B1 a B3). La Mesa no tiene franja (su mitad de abajo es tu semana): a medio abrir, su «Empezar a leer» va primero en la mitad de abajo, sobre «Esta semana» (ronda 8, B9; ronda 9, C14). Una hoja o un panel, subido a la raíz o en su página, no lo heredan (ronda 6, C1, C19; ronda 7, C6). Mientras un panel tapa a quien lo abrió, la franja no ofrece sus botones (`panelCovers`, que cada botón de la franja lee): ofrecía «Editar» de una ficha que no se veía (ronda 9, B2 y B9; con `.toolbar(.hidden)` seguían asomando, ronda 10, B3 y B9). Un botón fijo al pie de una pantalla va con `.pinnedFooter`, que a medio abrir lo baja a la franja como el de un `Spread` (ronda 9, B5). Una pantalla de toda la ventana (el Diario) deja el «atrás» de iOS arriba: abajo van las pestañas y ahí no se veía (ronda 9, B3; ronda 10, B4). Lo que se empuja con `navigationDestination(isPresented:)` suma su lugar en `foldDepth`, o en un pliego se cree la primera y no trae «atrás» (ronda 9, B4) El «atrás» que baja a la franja va a su izquierda, nunca solo al centro (ronda 12, B7); Por revisar pone ahí todas las acciones de su lista, no solo «Mantener» (ronda 12, B6). | A medio abrir: ficha, nota, Ajustes, Diario, Por revisar |
| `PanelPaper` · `CarriedEnvironment` · `CarriesEnvironment` · `CardShade` | El papel de un panel que no es el de la app («Aa» en Noche); la ✕ de un panel (`CloseButton` con `.panel`), a la orilla de su página dentro del área segura (en Ajustes, también en Reglas o una conexión abiertas en la página derecha, que no tienen «atrás»: `settingsPages(closing:)`, ronda 6, B6); lo único que lleva del entorno de quien lo abrió lo que sube a la raíz: su letra y su idioma (`CarriesEnvironment` lo aplica; `CardShade` es el velo bajo un aviso o un globo en su página, en `Layout+Alerts.swift` desde P3) (con el entorno entero se llevaba su `dismiss` y su modo de color) | «Aa», Editar datos |
| `.pageAlert` · `.pagePopover` | El aviso o el globo de una página: en un iPhone, el del sistema; con el Duo abierto y acostado, al centro de la página de quien lo abre (`AlertCard`, `Size.pageCard`), nunca sobre el pliegue. Un `.sheet`, `.alert`, `.confirmationDialog` o `.popover` suelto lo prueba `testFitsLargeTextAndFingers` | Nota del pasaje, guardar y renombrar estante, elegir el pie |
| `.keepsDraft(_:as:)` · `PanelDraft` | Lo que escribes en una hoja vive fuera de ella: al doblar o desdoblar la hoja se vuelve a armar y lo recupera | Editar datos, Ligar nota, herramientas del libro |
| `.keepsScroll()` · `ScrollMemory` | La lista recuerda dónde ibas cuando el pliego la vuelve a armar (al doblar o desdoblar) | Biblioteca, Cuaderno, Buscar, Ajustes, cada página de un `Spread` |
| `NativeSplit` · `.openedPage()` · `InsideFold` · `FoldPlaceholder` · `FoldListPlace` · `FoldLink` · `FoldPicker` | La lista | detalle de Apple (`NavigationSplitView`) para la raíz de Biblioteca, Cuaderno, Buscar y Ajustes (D-9B y D-10C, 1 dic 2026: dejamos nuestra pieza, `FoldSplit`, y se quitó con su regla). iOS decide cuándo van dos columnas (`horizontalSizeClass` ancho: el Duo abierto, acostado, de pie o a medio abrir) y en una columna (un iPhone, el Duo cerrado) es la pila de siempre: con la pieza de Apple plegada, volver de un libro dejaba el aviso «Elige un libro». La lista mide su página (hasta el pliegue, o la mitad si no hay pliegue de arriba abajo: `listWidth`) y la derecha acepta medir `Window.minPage` (si no, iOS encogía la lista a 320 pt o la ponía encima de la ficha, atenuándola). La lista va en su propia pila que nunca crece: lo que se toca en ella reemplaza la derecha, y si ya estaba abierto ahí no se queda también en la lista (la nota salía en las dos páginas, D-10C). Todo lo que se abre a la derecha lleva `.id(...)` y `.openedPage()`: cambia de verdad al tocar otra nota o ajuste y no trae el botón de esconder la lista (`testOpenedPagesChangeAndHideTheListButton`). `opens:` (la ficha del libro que lees o tu nota más reciente al llegar), `listing:` (la derecha vuelve a su aviso si cambia el filtro), `FoldBack` y las barras de iOS. Lo que depende del pliego se lee adentro con `InsideFold`; el aviso de la derecha dice dónde está la lista (`FoldListPlace`). Abierto de pie, la lista y lo abierto van lado a lado, no arriba y abajo como antes (`testListsUseAppleSplit`, `testListReachesTheFold`). Las filas de la lista abren con `FoldLink` (que usa `FoldPicker`), no con `NavigationLink`: con el Duo abierto, la lista empujaba lo tocado un instante y se veía una pantalla gris a la izquierda (1 dic 2026, `testFoldListsNeverPushThemselves`) | Biblioteca, Cuaderno, Buscar, Ajustes |
| `FoldKeep` · `Kept` | Lo que una pantalla empujada tiene abierto (una hoja) y lo que escribe en ella (`.sidePanel(keep:)`) vive en el pliego, no en la pantalla: al doblar, la ficha se rehace y «Editar datos» sigue abierto y escrito. Sin nada empujado, se olvida | Ficha (Editar datos, Portada), Encontrados |
| `FoldTrail` · `FoldBack` | El «atrás» de lo empujado dice a dónde vuelve: cada pantalla anota su nombre en su lugar de la pila, también fuera del pliego, así al pasar de una pila a la otra no dice «la pantalla anterior» | Página derecha de un pliego |
| `LargeSheetTitle` | El título grande de una hoja: siempre bajo la barra, en el margen de la app (`gutter`) y en la letra de los títulos, en todas las ventanas. Con una franja del sistema al costado (Duo cerrado) iOS escondía el suyo; donde sí lo dibujaba, iba en su propio margen, antes que el contenido: dos orillas (ronda 6, A25, A27). En la página derecha del pliego abierto baja a la altura del título de la lista, y pinta el papel de quien la abre (ronda 12, B2, B3) | Editar datos, Elegir portada, Traer de Calibre |
| `DotLine` | Partes unidas con « · » en un renglón; si no caben, una bajo otra y sin el punto (nunca un «Fundación ·» colgando) | Serie de la ficha |
| `GuideBand` | El renglón de la lectura guiada con su página: con dos páginas, la penumbra cubre también la otra | Lector |
| `.bookBars()` · `.tabPage()` · `TabItem` · `PanelCoversKey` | Las barras del iPhone Duo (1 dic 2026, como Al Día; reemplaza T-1): las pestañas son la `TabView` de iOS sin modificar. Abierto y acostado, iOS 27.1 las pone en su columna a la derecha con la hora; de pie, abajo. Nada las apaga salvo el libro (`bookBars()`, L-3): ahí la columna vaciaba la página derecha, y abierto el libro va sin hora para no recorrerse al tocar. Ninguna página reserva el ancho de esa columna, y la lista partida llega al pliegue. `.tabPage()` esconde la barra mientras un panel tapa una página (`PanelCoversKey`). Cada salida de una barra es la ✕ o la flecha con su nombre (`CloseButton(style: .bar)`, un `Label`): un botón de solo texto no pasa a la columna | Las cuatro pestañas y el lector |
| `ScreenHeading` | Título serif + acciones a la derecha y una línea finísima debajo (SD-3); sus acciones son `IconButton` o `AccentIconButton` (en una hoja, su `CloseButton`), y con la letra más grande bajan bajo el título (SD-4). En su renglón y en el margen de la lista, también en una pantalla empujada: como título de la barra iOS no lo ponía junto al «atrás» sino en un renglón grande propio (ronda 7, A24); en una ventana baja (el Duo cerrado acostado, a medio abrir), una pantalla empujada lo lleva junto al «atrás», como texto sin cápsula, y sus acciones en su renglón: el «atrás» y el título en dos renglones dejaban una o dos filas (ronda 8, A4; no con la letra más grande), entero hasta la mitad de la ventana (`barTitleShare`) y de ahí con «…» (`IdealWidthUpTo`: iOS le ofrecía casi nada y quedaba «P…», ronda 8, C7; no mira lo que ofrece la barra porque a su lado solo va la flecha del «atrás», sin nombre, y sus acciones van en su renglón); Buscar con el campo al pie no lo lleva en una ventana baja ni con la letra más grande: el campo dice «Buscar» (A11); con la letra más grande, además, su enlace al estante va después de los libros, que si no quedaban fuera de la pantalla (ronda 9, A1; ronda 10, C13). Sin título (solo su ✕, la derecha de Ajustes) VoiceOver no lo anuncia (ronda 6, C11) | Biblioteca, Cuaderno, Buscar, Ajustes |
| `AdaptiveStack` | Lo que va lado a lado y, con la letra de accesibilidad de iOS (AX1–AX5), uno bajo otro; con el tamaño de siempre y en la Mac es el `HStack` de antes (SD-4) | Encabezados, conteo y orden, nombre y campo, opciones en fila, tarjeta y barras del lector |
| `SwipeRowAction` y `.swipeableRows()` | Lo que aparece al deslizar una fila de una lista con papel (iOS 27, `swipeActionsContainer()` de Apple): borrar en el rojo del sistema y pregunta antes; lo demás en el gris de los campos, con el dibujo en tinta. Repite lo que ya ofrece la fila o su pantalla (toque largo, «Editar»), nunca algo que solo exista ahí | Notas y subrayados del Cuaderno |
| `IconButton` | Ícono de acción en tinta que se toca en 44 aunque se dibuje chico (`.sizeTarget()`) | Engrane del Cuaderno, lista o portadas de la Biblioteca |
| `PrimaryButton` | Acción principal en `action`, oscura en los dos modos, con filo finísimo (una por pantalla) | «Seguir leyendo», «Leer», estado vacío |
| `FoldingText` | Texto largo que se abre con «Ver más» o «Leer más»: el texto queda fijo y crece la ventana; cerrado, el último renglón se desvanece en vez de «…» (los puntos viajaban al abrir, 14 dic 2026) | La sinopsis de la ficha, la de una oferta |
| `TextAction` | Acción de texto en tinta, que se toca en 44 (las acciones no van en verde); con `systemImage:` cuando va sola sobre una lista, donde sin dibujo se leía como un rótulo («Elegir varios», «Completar los muy probables»; ronda 10, A25) | «Darlos por buenos», «Ver los N subrayados», «Borrar recientes», «Crear nota» |
| `BottomBar` | Lo que se queda fijo abajo de una lista mientras eliges, sobre el papel con su línea finísima arriba (`safeAreaInset`): al final de una lista larga no se veía. Su letra tiene tope (`Letter.readerChromeLargest`): con AX5 llenaba media lista. Lleva más aire abajo (`l`) que arriba (`s`): el botón quedaba a 8 pt de las pestañas (ronda 6, A18). En una página junto a otra (`inPage`), su línea va de margen a margen de la columna, no de orilla a orilla de la página (ronda 5, A9; ronda 6, A19) | «Mantener los datos de N libros» en Por revisar › Elegir varios; el campo de Buscar con el Duo cerrado (R2-D6-B) |
| `BarButton` | Botón de texto de la barra («Dejar como está», «Guardar cambios»), en tinta: iOS los pintaba de verde | Toda barra con texto |
| `.fitsSheet(content:)` · `.measuresSheet(_:)` | Una hoja que no va a todo lo alto abre a la altura de su contenido (más su barra), sin espacio muerto abajo, y se puede subir a todo lo alto; con la letra más grande abre a todo lo alto. Ninguna hoja abre a media pantalla fija: «Sesión terminada» dejaba un tercio vacío bajo sus botones (ronda 7). En su página (un panel), la hoja no mide su contenido: sus botones van al pie, en `BottomBar` (ronda 8, A10). «Aa» tiene la suya, que además crece animada Sin sumar la raya de inicio: a media altura iOS 26 deja la hoja flotando sobre ella, y sumarla dejaba 100 pt vacíos bajo los botones del resumen (ronda 12, A2). | «Sesión terminada», «Llevar a una nota» |
| `SheetActions` · `.sheetActions(leave:confirm:)` · `SheetAction` | Las dos salidas de texto de una hoja: con la letra de siempre en la barra; con la de accesibilidad la de salir se queda arriba y la otra baja entera a `BottomBar` (`PrimaryButton`), porque iOS la guardaba en su «•••» (auditoría 3). Desde iOS 26, la que confirma va en la cápsula llena del color de la acción (`Theme.action` con la letra `Theme.onAction`, la de `PrimaryButton`; `.glassProminent`, como el «listo» de iOS 26) y la de salir en la clara; antes, en negrita: con la misma cápsula solo las distinguía la letra (ronda 8, A20). Ninguna hoja pone dos botones de texto en su barra a mano | Editar datos, Buscar con otros datos, Portada |
| `ButtonPair` | Botones de texto lado a lado del mismo ancho y en un renglón; si alguno no cabe entero en su parte, uno bajo otro (nunca uno partido en dos junto a otro de un renglón, auditoría 3) | Sesión terminada |
| `ScreenAction` | La acción de una pantalla en su barra («Editar», «Guardar la nota», compartir): a la derecha; en el Duo cerrado de pie, junto al «atrás», porque iOS pone ahí la hora en el mismo renglón (`clockInBar`, ronda 5, A7). Ninguna pantalla usa `.primaryAction` por su cuenta. A medio abrir baja a la franja bajo el pliegue, salvo mientras escribes (`typing:`, la nota: abajo va el teclado) y salvo que un panel tape la pantalla (`panelCovers`) (ronda 10, C3; ronda 11, C13) | Ficha, nota, estante, sesión |
| `BarMenu` | El menú de la barra de una pantalla («Editar»), en tinta: iOS lo pintaba de verde | Ficha, nota, estante |
| `AccentSwitchStyle` | El interruptor prendido en verde (lo tuyo) dentro de una pantalla en tinta; lo ponen las recetas | `.formScreen()`, `.pushedScreen()` |
| `UndoNotice` · `.undoNotice(_:)` | Lo que acabo de hacer en lote, en una línea, con «Deshacer» a la derecha (abajo con la letra más grande) y una línea finísima debajo (UX-5). **Todo aviso que se va solo es `.undoNotice`** (unos segundos, `Theme.Motion.undoWindow`): tinta llena con letra de papel, que se lee en claro, oscuro y letra grande; va en la página, así sale justo arriba del dock, del campo de abajo o del teclado, nunca encima; se quita llevándolo a un lado (o hacia abajo) y con VoiceOver (14 dic 2026). A la orilla de la pantalla (`gutter`, como el dock), con su dibujo (`symbol`) y el texto en primera persona («Quité el marcador.»); dura `Theme.Motion.noticeTime` (más si el texto es largo); en el lector sube con `lift` sobre su barra; en la Mac va en el contenido, arriba de la barra de «Añadiendo»; dos en el mismo lugar se reemplazan (`.oneNoticeAtATime`) | Por revisar, borrar un libro, quitar un subrayado o un marcador |
| `CapsText` | Versalitas de interfaz: mayúsculas chicas, espaciadas (`Tracking.caps`) y con cifras exactas. Toda versalita sale de aquí | Fecha de la Mesa, conteos, rótulos |
| `SectionHeader` | Rótulo de sección: `CapsText` y una línea finísima hasta la orilla; a la derecha, opcional, una acción de texto o un ✕ (`CloseButton`), que nunca se parte en renglones: si no cabe, baja a su propio renglón (`testFitsLargeTextAndFingers`). El único rótulo de sección de la app (principio 1) | «Donde lo dejaste», secciones de la ficha y de Por revisar, vacíos, Sesión |
| `CountLine` | El conteo de una lista en versalitas y, a la derecha, cómo se ordena; con la letra más grande deja su aire bajo los filtros. Todo conteo de una lista sale de aquí | Biblioteca, Cuaderno, serie, estante |
| `SortMenu` | Menú para elegir el orden, en versalitas de tinta con su flecha; compacto, solo el ícono (y lo elegido si filtra) | Biblioteca, Cuaderno › Subrayados |
| `CountLineButton` | Un ícono suelto en el renglón del conteo, del tamaño de un `SortMenu` compacto | Biblioteca («Estante nuevo») |
| `ToggleRow` | Interruptor en una fila de libreta (`Size.row`), en verde | Ajustes › Lectura |
| `ReaderSwitch` | Interruptor de las hojas del lector («Aa»), con su nota de una línea | Aa › Más ajustes (libro y cómic) |
| `IconField` | Campo de una pantalla de entrar: dibujo y nombre adentro («Correo», «Contraseña»), cápsula gris del alto de un botón (`Size.control`), el ojo para ver la contraseña | Entrar a Z-Library |
| `FieldRow` | Campo de texto en una fila: nombre a la izquierda, lo escrito a la derecha en tinta, sobre su fondo de campo (`Theme.field`): sin él la pista se leía como el valor de una fila (ronda 6, A49) | Formularios de Ajustes |
| `LabeledField` | Campo de un formulario con su nombre arriba aunque ya tenga valor, y la pista adentro (UX-3a); vacío no repite su nombre adentro: la pista, si la hay, dice algo nuevo («Por ejemplo, 3»; `CampoVacioNoRepiteTests`); en la Mac, con su borde (sin él se leía como texto fijo) | Editar datos (iPhone), Reglas |
| `FieldSuggestions` · `.suggesting(…)` · `FieldAction` | Bajo un campo, en su mismo renglón: «Internet: …» (globo) para usar lo que trajo internet con un toque y «Antes: …» para volver a lo tuyo; hasta dos, y un acento cuenta (ED, 10 dic 2026). Toda acción chica bajo un dato es un `FieldAction`: mismo ícono verde, letra y aire | Editar datos |
| `.oneLine()` | Un renglón que termina en «…» si no cabe (principio 5): todo campo de la ficha de la Mac | Ficha de la Mac, juntar en la Mac |
| `.spaced(_:_:)` | Letras espaciadas solo si la escritura lo aguanta (`String.isSpaceable`): el árabe y el hebreo van juntos (UX-1c). Todo espaciado sale de aquí | `CapsText`, `SectionLabel`, `BrandMark`, portada tipográfica |
| `HelpText` | Ayuda de una línea bajo una sección; lo largo detrás de «Más» (AJ-2) | Ajustes |
| `StatusDot` | Punto de estado, una sola pieza: con `on`, lleno en verde (conectado, pendiente) o hueco en gris; con `health`, el de una fuente: verde lleno (contestó), verde hueco (a medias), rojo (no contestó), gris hueco (sin comprobar), siempre con su nombre y su estado en palabras (`StatusDot.words`) | `LinkRow`, Buscar libros, Estado de una fuente |
| `PageSwatchPicker`, `PageTone` | Elegir entre hojitas de papel que se ven como el resultado; la elegida con filo verde (AJ-1) | Ajustes › Apariencia |
| `SettingsCard` · `formPaper` | Ajustes (AJ-D): rótulo en `CapsText`, tarjeta `card` con borde `track` sobre el papel hondo (`sunken`), su dibujo arriba y sus filas abajo; la ayuda (`HelpText`) debajo; el rótulo y la ayuda a la orilla de la tarjeta, como los de un formulario (ronda 10, A6). Sus páginas (Readwise, Reglas, Traer de Calibre) van sobre el mismo papel hondo (`formPaper`, ronda 10, A7); también bajo su título (las recetas de pantalla, el título grande de una hoja y `BottomBar` pintan `formPaper`; ronda 12, A6 y B2), el lomo del pliego (`NativeSplit` pinta `formPaper`) y los paneles que se abren en una página (`SidePanel` hereda `formPaper` cuando no trae su papel; ronda 11, B2 y B8) | Ajustes |
| `SettingsArt` | El lugar del dibujo de una tarjeta: `Size.settingsArt` (150) de alto, en papel, con una raya abajo | Ajustes |
| `ReadingArt` | Lectura: una hoja con renglones (`Size.artPage` 200 × 124, `artLines`), el contador de palabras y la tarjetita del resumen (`Size.artSummary` 118 de ancho, corrida `artSummaryShift` 48 a la derecha de la hoja, entera dentro del dibujo y sin pisar el contador, ronda 4); apagas uno y se va del dibujo (AJ-6) | Ajustes › Lectura |
| `BookDataArt` | Datos de los libros: libro sin datos → la fuente → el libro con portada y sinopsis | Ajustes › Datos de los libros |
| `CabinetArt` | Tu Gabinete (TG-1): la carpeta por dentro como en el Finder; arriba dónde vive (este iPhone, iCloud Drive con sus carpetas, otra carpeta) y adentro Biblioteca y Notas con sus cifras | Ajustes › Tu Gabinete |
| `CloudTripArt` | IC1: este aparato, iCloud y el otro; un libro viaja de uno a otro una sola vez al aparecer (quieto en la nube con Reducir movimiento) | Bienvenida › ¿Dónde vive tu Gabinete? |
| `EmptyShelfArt` | Un estante con el hueco de tu libro, que entra una vez (quieto con Reducir movimiento) | Biblioteca vacía |
| `CloudShelfWaiting` | CL1: tres libros que aparecen uno por uno, una barra que avanza debajo y la frase de lo que pasa, mientras baja tu biblioteca de iCloud (quieta con Reducir movimiento) | Mesa y Biblioteca mientras baja |
| `FirstDownloadArt` | La nube, una flecha que baja tres veces hacia tu aparato (quieta con Reducir movimiento) y lo que pesa | Lector y cómic, al bajar de iCloud |
| `ConnectionsArt` | Conexiones: tu Gabinete al centro y un hilo a cada servicio, verde al conectarlo | Ajustes › Conexiones |
| `CabinetMark` | El archivero de Gabinete: tres cajones, la jaladera de arriba en verde | Centro de `ConnectionsArt` |
| `Colophon` | La firma al final: «GABINETE», una línea corta y la versión (AJ-3) | Ajustes |
| `BookmarkRibbon` | La cinta verde del marcador colgando de la esquina de la hoja | Lector, en páginas |
| `BookmarkMenu` | MK-A (9 dic 2026): al tocar la cinta en continuo, junto a ella y en vidrio, «Mover» (`arrow.up.and.down`, el siguiente renglón que toques) y «Quitar» (`trash`, con «Deshacer»); mientras mueves dice «Toca el renglón» con ✕ | Lector |
| `BookmarkGlyph` | El ícono del marcador en 44: relleno y en verde si la página está marcada | Lector, arriba a la derecha |
| `RatingPicker` | Cinco estrellas en verde (lo tuyo); tocar la misma la quita; cada una se toca en 44 | Editar datos |
| `RoundIconButton` | Botón redondo secundario | Audiolibro |
| `FilterBar` | Opciones en texto; como pestañas de una hoja (`large`: Índice, Buscar y Marcas del libro) van en letra de cuerpo y miden `Size.toolTab` (48) de alto; la elegida en tinta con un trazo verde debajo, del ancho de su palabra y del grueso de `Size.tabMark`, que se desliza (corto quedaba bajo la primera letra con la letra grande, ronda 4); sin píldoras (SD-3). Van en un renglón; si no caben, el elegido con su menú: nunca se cortan en la orilla (UX-2b) ni se parten en dos renglones, donde el que bajaba solo («Posibles duplicados» con el Duo cerrado) parecía un subtítulo (ronda 4, A37); con la letra más grande y más de `Lists.filtersInline` opciones, también el menú, para que se vean los libros (D6-B) | Filtros de Biblioteca, partes del Cuaderno, Diario |
| `ShelfCover` / `CoverView` | Portada real o tipográfica, con lomo; una imagen que no es 2∶3 (más de `CoverArt.fitTolerance`) va en `FittedCover` | Toda portada |
| `CoverStyle` · `Ribbon` · `Windmill` | El dibujo de una portada tipográfica (su color y su figura) y sus formas | Portada tipográfica |
| `BookOpening` | El nombre compartido de la portada que se abre en el libro (la animación de abrir) | Abrir un libro desde su portada |
| `FittedCover` | Una imagen de portada entera en el marco 2∶3, sin estirarse ni recortarse, sobre sí misma desenfocada (`CoverArt.fitBlur`); toda portada que llega de fuera pasa por aquí (UX-2e) | Portadas cuadradas o apaisadas, candidatos de internet, elegir portada, Editar datos |
| `DuplicateMark` | «Posible duplicado» con su ícono (`Duplicates`, los mismos de la Mac) bajo un libro que parece estar dos veces (UX-2d); si no cabe, «¿Duplicado?», y si tampoco, solo su ícono: nunca cortado (ronda 10, B20) | Biblioteca (portadas y lista) |
| `SeriesStack` | Pila de portadas de una serie | Biblioteca |
| `CoverCell` + `CoverGrid` | Celda y cuadrícula de 3 columnas (2 con la letra más grande), y más si sobra: las que quepan sin que una portada pase de `Size.coverCellWidest` ni de `Window.coverHeightShare` del alto de la ventana (`CoverColumns`, redondea hacia arriba): en una ventana baja se ve un libro entero | Biblioteca, Mesa, Elegir portada |
| `BookRow` | Portada pequeña + título serif + detalle + extra | Lista, serie, Buscar, Cuaderno |
| `WholeWordsText` | Un título que nunca se parte a media palabra: si su palabra más ancha no cabe a lo ancho, la letra baja un paso (el tamaño de iOS, o `CoverArt.titleScales` en la portada dibujada) hasta que cabe entera, como mucho `maxSteps` pasos y nunca por debajo de `.large` desde una letra de accesibilidad; en ese piso, un renglón que termina en «…». Mide las palabras con sus marcas (la negrita de lo buscado) (auditorías 8 y 9) | Todo título de libro o de nota: portadas, filas, la ficha, la Mesa, las notas |
| `WordTailText` | Un texto con tope de renglones que, si no cabe, termina en «…» después de una palabra entera («Don Quijote de la…», nunca «…de la Manc…»): prueba el texto entero y luego con una palabra menos cada vez; `WholeWordsText` lo usa con el tope de quien lo pone y en su piso. Las copias que esconde para medir nunca deciden el renglón: la fila alineada por renglón toma el del texto que se ve (`explicitAlignment`; los resultados de buscar en el libro salían en blanco, ronda 4, A26, `testHiddenCopiesNeverSetTheBaseline`) | Filas de libro y de sesión, portada dibujada, ficha y Mesa en una ventana baja |
| `QuoteBlock` | Cita con raya de lápiz, etiqueta y nota; `hanging`: sin raya, rótulo en versalitas con línea fina y la comilla de apertura colgada en verde (ME-2) | «Donde lo dejaste» (hanging), subrayados |
| `TurnPreview` | Hoja chiquita (`Size.turnPreview`) que pasa con su estilo en bucle y la misma curva que la real (`TurnMotion`); las dos hojas se turnan, sin salto más despacio que la real (`Reader.previewPace`); la Hoja es una esquina que se dobla (`Reader.previewPause`, `previewLead`, `previewTurn`, `previewShadow`, `previewLines`) | Estilos de la hoja en «Aa» |
| `SegmentedChoice` | Opciones lado a lado; la elegida en papel sobre el carril (`Radius.control`), la marca se desliza | Páginas o Continuo en «Aa»; «Tu Gabinete» o «Internet» arriba de Buscar (como en Música) |
| `MenuValueLabel` | Un menú de un renglón de filtros: su valor y una flechita, sin cápsula; lo puesto en tinta, lo de fábrica en gris | Idioma, formato, años y orden de «Internet» en Buscar |
| `SessionLine` | La sesión en una línea verde que abre su tarjeta | Panel del lector |
| `ScrubberBar` | Barra de avance del lector: riel fino, lo leído en tinta, perilla chica que crece al arrastrar; se toca en 44 pt de alto | Panel del lector |
| `ShelfStrip` | DS-A (9 dic 2026): en la Biblioteca, en «Todos» y con portadas, repisas «Sigue leyendo» y «Sin abrir» que se deslizan de lado (portadas de `Size.shelfStripCover`, hasta `shelfStripMaximum`), y luego «Todos» con la cuadrícula; solo desde `shelfStripMinimumBooks` libros | Biblioteca |
| `MoreSettingsRow` · `MoreSettingsHeader` | «Más ajustes ›» al pie de una hoja «Aa» y su encabezado con la flecha para volver; los mismos en el libro y en el PDF o cómic (PM-A, 9 dic 2026) | Lector |
| `GuideShade` | Lectura guiada, el renglón (LG-A, 9 dic 2026): una raya `accent` de `Reader.guideLine` bajo el renglón (a `Reader.guideLineGap`) y el papel del libro al `Reader.guideSoften` (28 %) sobre lo demás (las orillas de `Reader.textMargin` también, para que no asome la sombra de la página); la raya viaja con `Motion.select` | Lector |
| `LookupCard` | «Consultar» (SG-4): al elegir texto, la palabra en serif, su traducción al español con el traductor de Apple (sola si los idiomas ya están descargados; si no, botón «Traducir»), el primer párrafo de Wikipedia en el idioma del libro (`Reader.lookupLines` 5) y el diccionario del sistema; vidrio como la tarjeta del subrayado | Lector, barra de selección |
| `SlitText` | La hendidura: el pedazo que se lee en `.bookTitle`, en un renglón; palabra por palabra (HE-A) con su letra de enfoque en `highlight`, fija un poco antes del centro (`Reader.slitFocusAnchor`) para que la palabra se vea centrada; por frase (HE-B), centrada en la ranura, como lo que se asoma antes y después (LR-C, 14 dic 2026: con la guía a la izquierda se veía cargada a un lado); sin hilo ni barra de ritmo bajo la ranura, solo el texto (LR-B); la seña ✦ en verde tenue. El título del capítulo pasa solo, con su respiro, antes de la primera frase (UX-8b) | Hendidura |
| `slitCard` | La ranura de la hendidura como tarjeta: velo de la tinta del libro (`Emphasis.veil`), esquina `Radius.inset`, sin rayas; en modo tinta, filo fino de tinta (HP2) | Hendidura |
| `SlitNotch` | Por palabra, dos muescas en `highlight` en las orillas de la ranura-tarjeta (HP2) marcan dónde cae la letra de enfoque (`Reader.slitNotch`) | Hendidura |
| `SlitColumnMark` | La banda del centro de la columna de palabras en pausa: la palabra elegida sobre un velo gris de la tinta (`Emphasis.veil`), sin verde (CM2), esquina `Radius.inset` y el mismo ancho que la ranura; en modo tinta, solo filo de tinta (MK1, TX1, VC1) | Hendidura |
| `SlitPausedPhrase` | En pausa, la ranura muestra la frase alrededor de la palabra elegida: la palabra al centro en `highlight` (en línea con la banda de la columna, LR-C), lo de antes y después en tinta `aside` con las palabras enteras que quepan en su mitad, un renglón (RP2) | Hendidura |
| `ChapterLine` | En continuo, bajo el pie: rayita corta (`Reader.chapterLine` 64) con la tinta del libro que se llena con lo leído del capítulo; quieta (SC-C) | Pie del lector |
| `FooterPreview` | Muestra del pie: recorte chico de la parte de abajo de la página (papel, dos renglones fantasma y el pie tal cual, con su letra), sin nombre debajo (lo lee VoiceOver); filo de tinta y palomita si está elegido | Tarjeta del lector |
| `IconTile` · `.tileSurface(selected:)` | Mosaico chico (su superficie, `tileSurface`, la usan también las tarjetas de «Aa» y los mosaicos de «Letra»): ícono arriba, nombre abajo (nunca pegado a la orilla: `Space.s` de cada lado); borde si está elegido; en tinta si es la acción principal. Su nombre nunca termina en «…»: va en dos renglones (`labelLines`), y los de una fila (`AdaptiveStack`) miden lo mismo con el ícono a la misma altura («Sin anim…», A-1) | Estilo de la hoja, tarjeta de un subrayado, barra de selección |
| `PaperFade` · `ClockFade` | El papel que se desvanece en una orilla: el mismo para el pie del libro (`Reader.folioFade`) y para la franja de la hora en las pantallas raíz (`Size.clockFade` 24, M-3, 1 dic 2026): lo que pasa bajo la hora se va en el papel en lugar de cortarse en seco | Lector, Mesa, Biblioteca, Cuaderno, Buscar |
| `FactRow` | Etiqueta / valor con línea fina y cifras exactas | Ficha del libro |
| `TodayPick` | EX-B (10 dic 2026): «Para hoy» en la Biblioteca (en «Todos», con portadas): un libro sin abrir, el mismo todo el día, con portada de `Size.todayCover`, título, autor, año · idioma · serie y «Otro» siempre al pie de la portada. Lo elige `Discovery` (LectoraCore), que también arma las repisas del día (de un autor, de una década, con más de cien años, en otro idioma) que van como `ShelfStrip`; el libro de hoy no se repite en ellas ni en «Sin abrir» | Biblioteca |
| `ExploreState`, `ExploreSkips` | Lo que «Para hoy» y las repisas del día muestran, y cuántas veces tocaste «Otro» hoy (en este aparato; al día siguiente vuelve a cero) | Biblioteca |
| `EmptyState` | Una sola pieza con su estilo: `.page` (iPhone y iPad) o `.mac` (la vista del sistema en la Mac, con las mismas palabras). En la página, `SectionHeader` con lo que falta, explicación y acción opcional con su ícono; los textos que se repiten salen de `EmptyCopy`. El vacío de un filtro dice que nada coincide (no que no hay libros) y ofrece «Ver todos los libros» (`testScreensUseCatalogPieces`) | Toda lista vacía |
| `EmptyState(library:)`, `LibraryEmptyKind` | El vacío de una biblioteca sin libros, con su dibujo (`art`), que sigue a iCloud (auditoría 4): «Bajando tu biblioteca» sin botón mientras bajo la tuya; «Tu biblioteca no ha bajado» con «Añadir libros» y «Volver a la bienvenida» si dejé de esperar; «Todavía no hay libros» con «Añadir libros» si de verdad está vacía. En la Mac, `EmptyState(library:style: .mac)` con la misma regla | Mesa, Biblioteca y la tabla de la Mac |
| `.macMainAction()`, `.macToolbarInk()` | En la Mac: el vacío es `EmptyState` con `.mac` y el botón principal va en `action`; el vacío de una sección lleva «Ver todos los libros»; los controles de la barra de la ventana van en tinta (`.macToolbarInk`), en verde solo con un filtro puesto | Tabla, ficha y duplicados de la Mac |
| `MacCell` | Una celda de la tabla de la Mac (MX-B): un renglón que se corta con «…», el título del libro en New York y lo demás en la letra de la interfaz, en tinta o secundario; en la letra de la selección (`Theme.onSelection`) cuando la fila está elegida | Tabla de la Mac |
| `.macPaper()`, `.macSidebarPaper()`, `.macWindowPaper()` | La Mac de papel (MX-B): la tabla y las listas sobre `paper` sin franjas, la barra lateral sobre `sunken` y la barra de la ventana en `paper`; los controles siguen siendo los de macOS | Ventana de la biblioteca, duplicados, Ajustes |
| `LoadingLine` | Mientras algo tarda: la ruedita chica y qué estoy haciendo, en tinta secundaria («Buscando en internet…») | Ficha, Por revisar, Ajustes, Bienvenida, Conexiones, Calibre, Lector |
| `CloseButton` | El ✕ que cierra, en 44 y con su nombre para VoiceOver («Cerrar la tarjeta»); `.plain`, `.glass`, `.inGlass` (dentro de una tarjeta de vidrio, como la ✕ del buscador del PDF) `.bar` (en una barra, que ya pone su vidrio: nunca vidrio sobre vidrio) o `.panel` (la de un panel o pliego que ocupa la ventana: el círculo de vidrio a la orilla de su página, en su propio renglón). `CloseButton.Action` es lo que cierra un `SidePanel`, en el entorno. Con `mark: .down` es la flecha que cierra un libro, un cómic o un PDF (6 dic 2026: estaba armada tres veces). Con `mark: .back` es el «atrás» de lo empujado en la página derecha de un pliego (`FoldBack`, D13-B), de una sola pieza | Consultar, tarjeta del subrayado, lectura guiada, Sesión, Hendidura, ficha, nota, serie con el Duo abierto y acostado |
| `TitleDetailRow` | Título en tinta y su detalle en gris debajo, en una fila de libreta | Calibre, Readwise, Por revisar, Apariencia |
| `ChoiceMark` | La palomita verde de lo elegido (o el círculo vacío) | Duplicados de la Mac, opciones |
| `FormatList` | Los formatos de un libro (EPUB, PDF, AZW3…) con su tamaño: la marca en el que se abre, tocar otro lo vuelve el de leer; el que Gabinete no abre se ve apagado y dice por qué (`BookFormat.cannotOpen`) | Ficha del libro en el iPhone y la Mac (7 dic 2026) |
| `LanguagePicker`, `StatusPicker` | Elegir idioma (con su nombre: «Español») y estado de lectura (`ReadingState`) iguales en el iPhone y la Mac | Editar datos, ficha de la Mac |
| `BottomCard` · `CardField` | Tarjeta del papel de Gabinete que sube desde abajo a la altura exacta de lo suyo: título serif, apoyo pegado (`xs`), campo en cápsula y dos botones de lado a lado; entre bloques `l`, orillas `gutter`. En el Duo va en una página (`.sidePanel`) | Estante nuevo, renombrar, borrar, guardar búsqueda |
| `FloatingCard` | Tarjeta del papel con su asa que sube encima de lo que debe seguir a la vista (el pie del libro), a su alto; se baja con el dedo o con su botón de salida (`closePanel`) | Lectura guiada en el iPhone |
| `BookSearchResults` | Lo encontrado al buscar en el libro: cuánto lleva, resultados por capítulo con «Aquí vas», el aviso si no aparece y las recientes; `onPick` dice qué pasa al tocar uno | Hoja de herramientas y tarjeta de buscar |
| `BookSearchCard` | Buscar en el libro a media altura en lugar del pie (BU-A): el libro arriba, el campo abajo; tocar un resultado lleva ahí y la tarjeta se queda marcándolo; sin teclado, «‹ 3 de 12 ›», con el campo en su lupa junto al campo | Lector en el iPhone |
| `StepArrow` | La flecha de anterior/siguiente entre resultados, la misma en `SearchStepper` y en `BookSearchCard` | Lector |
| `GuideSheet` · `PickStartHint` | Hoja de los lentes (HR1): qué es la lectura guiada, una muestra que cambia con el modo, tres filas (Renglón, Por frase, Por palabra) con una línea cada una y el último elegido; «Guiarme» cierra y la página espera que toques la palabra donde empieza, con un aviso abajo que deja arrepentirse | Lector |
| `ArrivalCard` | Tarjeta de llegada (AL1 + DA1): al añadir sube con la portada (o una pila si son varios), autor y portada encontrados o «Buscando…» en vivo, y la duda de edición si la hay. Con datos: «Ver ficha» / «Leer ahora» y «Cerrar aviso» callado; si falta algo: «Después» / «Revisar» | Al añadir libros (+, Archivos, AirDrop, Compartir) |
| `Arrival` | Los libros recién añadidos que muestra la tarjeta de llegada | AppModel al terminar de añadir |
| `LibraryRequest` | Lo que pide la tarjeta de llegada a la Biblioteca: abrir una ficha o Por revisar | Botones de la tarjeta de llegada |
| `ShelfNameAlert` (`.saveShelfAlert`, `.newShelfAlert`, `.renameShelfAlert`), `DeleteShelfConfirmation` | El nombre de un estante, una pieza con su modo (`save`, `new`, `rename`): guardar, crear (con los libros elegidos adentro, a mano), renombrar y borrar una estantería: las mismas palabras en el iPhone y la Mac. El campo del nombre empieza vacío con el nombre propuesto (o el de ahora) de pista; vacío, se queda ese (UX-7). Suben como `BottomCard` (TA1), con botones cortos que caben en un renglón | Biblioteca, estantería, barra lateral de la Mac |
| `ShelfPickerScreen` | Agregar libros a un estante (VL1): tu biblioteca con buscador y palomita por libro; tocar pone o quita al instante, «Listo» cierra | Estantes |
| `.errorAlert`, `.noticeAlert` | Aviso de un solo botón: el título dice qué pasó en primera persona («No pude abrir el libro»), el botón a dónde vuelves («Volver a la ficha»). Si se puede volver a intentar ahí mismo (bajar de iCloud), `errorAlert(_:isPresented:…)` pone «Intentar de nuevo» arriba; un fallo nunca es una `.question`. Lo destructivo va en rojo en los tres (aviso del sistema, aviso de una página y `BottomCard`) (14 dic 2026) | Todo aviso de error o de algo que terminó |
| `LinkRow` | Fila de libreta (`Size.row`): título, valor, flecha y línea finísima debajo; con `marked` o `status`, su punto; con `symbol`, su dibujo, que se quita con la letra más grande para que el nombre no se parta a media palabra (ronda 5, B7) | «Por revisar», Ajustes |
| `ReasonLine` | Por qué algo está apagado, en gris y entero: baja a los renglones que haga falta, también dentro de un formulario de la Mac (auditoría 7) | Ajustes, Reglas, la bienvenida, Traer de Calibre, la tabla y la ficha de la Mac |
| `ThinProgress`, `Hairline`, `LetterIndex` | Progreso, separador, índice A–Z (en tinta; la columna entera se toca y se recorre con el dedo en 44 de ancho, como en Contactos; su letra tiene tope y, si no caben las 27, enseña una de cada dos o tres, pero VoiceOver lo ajusta letra por letra por las 27; empieza debajo del conteo, la lista le deja `Space.letterIndex` y con la letra más grande no sale, `LetterIndex.shows`) | — |
| `LetterJumpMenu` | «Ir a la letra…» junto al orden: con la letra más grande el índice A–Z no cabe y este menú salta a cualquier letra con libros | Biblioteca › lista por título |
| `MiniPlayer` | Reproductor sobre el dock; escondido hasta que haya audio (`Features.audiobook`, UX-8a) | Raíz (apagado) |
| `BrandMark` | «GABINETE» en Cinzel, centrado (o a la izquierda) | Bienvenida, dentro de `DeskHeader` |
| `DeskHeader` | Encabezado de la Mesa: «GABINETE» a la izquierda, la fecha de hoy en versalitas a la derecha y una línea finísima que acaba en un trazo verde (`Size.deskMark`); MT-F, 25 nov 2026 | Arriba de la Mesa |
| `SectionLabel` | Mayúsculas romanas pequeñas (Cinzel, `Font.sectionLabel`), solo para el número y el capítulo; las secciones van con `SectionHeader` | «Nº 7» en la ficha, el capítulo sobre la tarjeta del lector |
| `AccentIconButton` | Ícono de acción en `accent` (verde botella, se distingue de la tinta), sin fondo: el único acento verde de una pantalla | «+» de la Biblioteca y del Cuaderno |
| `SecondaryButton`, `LinkRow` | Acción secundaria a lo ancho; fila que lleva a otra pantalla | «Por revisar» |
| `QuietButton` | Salida discreta, solo texto, bajo opciones que importan más | «Empezar sin libros» en la bienvenida |
| `FormButton` | La acción de un formulario: su dibujo y su nombre en tinta, como toda acción (principio 2; ronda 5, C1); apagada sigue viéndose botón (su dibujo en gris), nunca como la pista de un campo (ronda 4, A28), con `ReasonLine` debajo; la raya de su fila empieza donde las de las otras filas, no tras el dibujo (ronda 5, A19) | «Agregar regla», «Conectar Readwise» |
| `CandidateRow`, `CandidateCover` | Libro encontrado en internet: probabilidad y razones en palabras | Elegir los datos |
| `OfferRow`, `OfferCover`, `OfferState` | Libro encontrado afuera para agregar (Gutenberg, Internet Archive, Z-Library en la versión personal): portada, título, autor, año y una línea de fuente, formato y peso; a la derecha su única acción («Agregar»), cuánto lleva al bajar y «En tu Gabinete» / «Ya lo tenías» | Buscar libros |
| `OfferVerb` | Lo que hace la acción de una fila encontrada afuera: «Agregar» (libre), «Bajar» (fuente con cuenta) o «Bajar» con candado (sin cuenta: el candado avisa antes de tocar) | Buscar libros |
| `SourceStrip` | Las fuentes donde se busca, en una fila (punto y nombre); las que explican su estado se tocan y abren su hoja | Buscar libros |
| `DiagnosisNote` | Lo que pasó con una fuente que falló, en tres líneas: qué pasó, lo primero que puedes hacer y «Ver qué pasó» / «Volver a entrar» | Buscar libros, cuenta de una fuente |
| `CompareRow` | Dato nuevo frente al tuyo («Antes: …»), con «Deshacer» o una marca para elegir (`chosen`) | Vista previa, lo completado |
| `NoteRow` | Nota: título serif, dos líneas sin su marcado (también el pasaje encontrado al buscar), fecha y libros enlazados en `accent` | Cuaderno › Notas, ficha › Notas, «Llevar a una nota» |
| `NoteBody` | Nota leída: título, párrafos `.prose`, citas con raya `accent`; `[[Libro]]` y «ir al pasaje» como enlaces | Nota |
| `PressableStyle`, `TrailingIconLabelStyle` | Respuesta al toque; etiqueta con el ícono después («Recientes ⇅») | Todo botón del sistema; órdenes |
| `ReaderPillButton` | Botón en cápsula del panel del lector; el destacado en tinta | «Escuchar» (apagado hasta el audiolibro; la lectura guiada va junto a «Aa») |
| `PlayRingButton`, `EqualizerBars` | Reproducir con el avance en anillo; barras de audio sonando | Mini reproductor (apagado) |
| `StatTrio` | Tres cifras en serif, centradas, con su leyenda en versalitas, que baja a un segundo renglón si no cabe («LIBROS TERMINADOS», UX-4c); con la letra más grande, una cifra bajo otra, a la izquierda; en una ventana baja, en `.bookTitleShort` (ronda 10, A21) | Sesión actual, resumen, ficha › Lectura, Diario |
| `StageBar`, `StageLegend` | La sesión como barra de etapas; leyenda con minutos | Resumen al cerrar, ficha, Diario |
| `StageChart` | Etapas en el tiempo, una fila por etapa (Swift Charts) | Sesión actual, una sesión pasada |
| `WordCounter` | Contador de palabras de la sesión, en verde | Lector, abajo a la izquierda |
| `FlowRow` | Fila que baja a otra línea si no cabe | Leyendas · filtros de «Internet» en Buscar |
| `WeekBars` | Una barra por día (lunes a domingo), partida en etapas; hoy en tinta. Una semana sin lectura no la lleva: lo dice en un renglón («No leíste esta semana»; siete rayitas vacías dejaban un hueco, ronda 5, A10) | Mesa › Esta semana, Diario › Semana |
| `MonthCalendar` | El mes como calendario, con el renglón L M M J V S D arriba (del lunes al domingo, UX-4b): más oscuro cuanto más leíste; hoy con anillo. Huecos y días salen de `MonthGrid` (LectoraCore), cada celda con su identidad: el día 1 no desaparece aunque el mes empiece en domingo | Diario › Mes |
| `YearBars` | Una barra por mes; el actual en verde | Diario › Año |
| `SessionRow` | Una sesión en una lista: cuándo, palabras, avance y duración; si la lista mezcla libros, cuándo va chico en un renglón arriba y el libro abajo (lado a lado, la fecha se partía y el «·» quedaba pegado al título, ronda 3) | Diario, ficha › Lectura |
| `OptionRow` | Opción para elegir: ícono, título, explicación; la elegida con borde y marca verdes | Bienvenida |
| `ContentsRow` | Entrada del índice del libro, con sangría por nivel y punto verde donde vas | Lector › Índice |
| `SearchResultRow` | Resultado de buscar en el libro: texto alrededor, lo buscado en verde y negritas, su página a la derecha. Cada capítulo de la lista tiene su propio nombre, distinto del de sus resultados: con el mismo, el primer resultado de cada capítulo salía en blanco (ronda 4, A26) | Lector › Buscar |
| `SearchChapterHeading` | Capítulo en los resultados de buscar, con cuántas veces aparece | Lector › Buscar |
| `HereMark` | Raya verde «Aquí vas · pág. N» entre resultados | Lector › Buscar |
| `Found` | Lo encontrado al buscar: lo marca en un texto y recorta el pasaje donde aparece, sin distinguir mayúsculas ni acentos | Buscar, Lector › Buscar |
| `RecentSearchRow` | Búsqueda reciente: tocarla la repite; a la derecha cuántos resultados tuvo | Lector › Buscar |
| `SearchStepper` | Barrita de vidrio «‹ 4 de 23 · «palabra» ›» sobre la página, con ✕ | Lector |
| `SearchField` | Campo de búsqueda sobre `field`, con lupa y borrar; nunca `.searchable` (en Buscar quedaba escondido); con la letra más grande, su pista corta («Buscar») | Buscar, Lector › Buscar |
| `PaperFieldStyle` | Un campo suelto (el de un aviso que pide un nombre) sobre `field`, como el buscador; nunca `.roundedBorder`, que era otro campo | Aviso «Nuevo estante» en una página |
| `ReadingFormat` | Cómo se escriben los números de una sesión (tiempo y palabras) | Sesión, Diario |
| `ShareCard`, `ShareSessionButton` | Tarjeta verde fichero de una sesión, para compartir como imagen | Resumen al cerrar, una sesión pasada |
| `CoverChoiceRow`, `CoverChoiceCell` | Portadas para elegir (fila o cuadrícula); la elegida con borde `selection` | Vista previa, ficha › Elegir portada |

## Recetas

Toda pantalla nueva se arma con una de estas recetas y solo con piezas del catálogo. Si algo
no sale con ellas, se agrega una pieza o un token aquí primero; nunca se resuelve en la pantalla.

**Un texto que se abre no se mueve: crece la ventana que lo muestra** (`FoldingText`; nada de `lineLimit` que cambie al abrir; `DesignRulesTests.testFoldingTextNeverAnimatesLineLimit`, 14 dic 2026).

**Volver a la app o abrir el Duo te deja donde estabas.** Lo que cambia mientras la app está en el fondo (su tamaño, el pliego) no cierra ni abre páginas, y la pestaña se guarda (`RondaCincoDuoTests.testComingBackKeepsWhereYouWere`, 14 dic 2026).

**Pestaña (Biblioteca, Cuaderno, Buscar)**
```swift
NavigationStack {
    ScrollView {
        VStack(alignment: .leading, spacing: 0) {
            ScreenHeading(title: "…") { /* acciones; el AccentIconButton, al final */ }
            FilterBar(…).padding(.top, Theme.Space.s)            // si hay partes
            CountLine(text: "32 libros · …") { SortMenu(…) }     // si es una lista
            /* contenido */.padding(.top, Theme.Space.l)
        }
        .screenContent()
    }
    .screen()
}
```

**Lista de libros:** `LazyVStack(spacing: 0) { ForEach { NavigationLink(value: book) { BookRow(book: book) }.buttonStyle(.plain) } }`

**Cuadrícula:** `CoverGrid { ForEach { NavigationLink(value: book) { CoverCell(book: book) }.buttonStyle(PressableStyle()) } }`

**Ajustes en tarjetas ilustradas (AJ-D, 26 nov 2026):**
```swift
NavigationStack {
    ScrollView {
        VStack(alignment: .leading, spacing: 0) {
            ScreenHeading(title: "Ajustes")
            SettingsCard(title: "Lectura", help: "Una línea.", more: "Lo largo.") {
                ReadingArt(…)                                      // el dibujo de lo que controla
            } content: {
                ToggleRow(…) · LinkRow(…)            // filas de Size.row con su línea
            }
            Colophon(version: …)                                   // si es la última hoja
        }
        .screenContent()
    }
    .background(Theme.sunken.ignoresSafeArea())                    // el papel hondo
    .pushedScreen(bar: false)                                      // sin barra: la ✕ va en el encabezado
}
```
La ✕ para cerrar va en el encabezado, junto al título (`ScreenHeading { CloseButton(label: "Cerrar Ajustes", style: .glass) }`),
y se va con él al deslizar (en su pliego va en el renglón del título de la página derecha, a su orilla: las dos páginas empiezan a la misma altura y la ✕ no cae bajo la hora, ronda 5, B6; a medio abrir sobre la mesa baja a la franja bajo el pliegue, ronda 7, C5): en la barra, la cápsula «Cerrar Ajustes» flotaba sobre las tarjetas
y apretaba el título (UX-6b, 27 nov 2026).

**Pantalla empujada u hoja (ficha, serie, herramientas del lector):**
```swift
ScrollView { VStack(alignment: .leading, spacing: Theme.Space.xl) { … }.screenContent() }
    .pushedScreen("Título")          // papel y título en línea; «Listo» en tinta, como iOS
    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Listo") { dismiss() } } }
```
Una hoja lleva además `.presentationDetents([.medium, .large])` o `[.large]`.
A media altura, iOS 26 la deja flotar separada de las orillas y con las esquinas más redondas que la hoja entera; al subirla a lo alto vuelve a pegarse a las orillas. Es la hoja del sistema y así se queda (ronda 11, A1 y A2): no se imita ni se corrige a mano.

**Formulario del sistema (Conexiones, Editar datos):** `Form { Section("…") { … } }.formScreen()`,
y `.inlineTitle("…")` si es empujado. Nunca otro fondo ni otro color de botones. Para opciones
propias de Gabinete, mejor la hoja de libreta.

**Vacío:** siempre `EmptyState` con qué falta y cómo resolverlo; con acción si existe.


## Excepciones

| Motivo | Dónde | Por qué |
|---|---|---|
| control nativo de Form | Reglas | Dentro de un `Form` del sistema, el segmentado nativo es lo esperado; `FilterBar` es para el contenido de una pantalla |
| portada dibujada | `CoverView` | La letra de la portada tipográfica es una fracción de su ancho (`Theme.CoverArt`), no un tamaño de la interfaz |
| índice A–Z | `LetterIndex` | Las 27 letras van en columna a la orilla, como el índice de Contactos: van en `.badge` (12, seminegrita, desde P3) con el paso `hair` entre letras |
| título de pantalla | `Screen.swift` | El único tamaño de letra escalado a mano (`@ScaledMetric`): la función que lo arma es `fileprivate`, así ninguna pantalla pide un título de tamaño suelto (P3) |
| fuente del lector | Lector › «Aa» | La muestra de cada fuente es la fuente que vas a leer, al tamaño que elegiste |
| portadas generadas | `CoverStyle.generated` | Las doce cubiertas de los libros sin portada son colores de libro, no acentos: una de ellas es verde a propósito |
| paleta del lector | `ReaderPalette` | Los fondos del lector son sus propios tokens: el texto viaja como color CSS a la página |
| forma del lector | Lector (guía, cómic, tirón de capítulo, barra de avance, «Aa») | Dibujos propios del lector: su forma no es la de una pieza del catálogo y pasarla a una cambiaría lo que se ve. Lo demás de Screens, Reader y Mac usa la pieza (`tileSurface`, `IconTile`…) |
| nombre fijo para Siri | `GabineteIntents` | Siri y Atajos leen los nombres de un atajo al compilar: tienen que ir escritos tal cual, no pueden salir de `ReadingState` |
