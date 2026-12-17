import Charts
import LectoraCore
import SwiftUI

// Componentes del sistema de diseño (antes un solo Components.swift). Cada pantalla se arma
// solo con estos componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

// MARK: - Libros

/// Portada del libro: imagen real o portada tipográfica, con nube si no está descargado.
struct ShelfCover: View {
    let book: ShelfBook
    var showsRibbon = false
    /// La ficha del libro dice la descarga una vez, junto a «Empezar a leer»: en la portada
    /// también se repetía (3 dic 2026).
    var showsDownload = true

    var body: some View {
        CoverView(title: book.title, author: book.author, style: book.cover, showsRibbon: showsRibbon, image: book.coverImage, pendingImage: book.pendingCover)
            // VT-A (14 dic 2026): el libro terminado lleva una palomita en la esquina, sin tapar la portada.
            .overlay(alignment: .topTrailing) {
                if book.isFinished {
                    Image(systemName: "checkmark")
                        .font(.badge)
                        .foregroundStyle(Theme.accent)
                        .frame(width: Theme.Size.coverRing, height: Theme.Size.coverRing)
                        .padding(Theme.Space.xxs)
                        .coverBadge(in: Circle())
                        // Medio afuera de la esquina, como en la propuesta: no tapa el título de la portada.
                        .offset(x: Theme.Space.s, y: -Theme.Space.s)
                        .accessibilityLabel("Terminado")
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if showsDownload, book.inCloud, let file = book.file, let done = DownloadCenter.shared.downloading(file) {
                    // DS1: mientras baja, la portada lleva el anillo con lo que lleva.
                    DownloadRing(done: done, lineWidth: Theme.Size.quoteRule)
                    .frame(width: Theme.Size.coverRing, height: Theme.Size.coverRing)
                    .padding(Theme.Space.xs)
                    .coverBadge(in: Circle())
                    .accessibilityLabel(done > 0 ? "Bajando, \(done.percentNumber) por ciento" : "Esperando a iCloud")
                } else if showsDownload, book.inCloudOnly {
                    // AL1: la nube dice cuánto bajaría al abrirlo.
                    HStack(spacing: Theme.Space.xxs) {
                        Image(systemName: "icloud")
                        if let size = book.cloudSize { Text(CloudFiles.sizeText(size)).monospacedDigit() }
                    }
                    .font(.caption)
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, Theme.Space.xs)
                    .padding(.vertical, Theme.Space.xxs)
                    .coverBadge(in: Capsule())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(book.cloudSize.map { "En iCloud, pesa \(CloudFiles.sizeText($0)); se baja al abrirlo" } ?? "En iCloud; se baja al abrirlo")
                }
            }
    }
}

/// Una serie se ve como una pila de portadas.
struct SeriesStack: View {
    let book: ShelfBook

    var body: some View {
        ShelfCover(book: book)
            .background {
                ZStack {
                    CoverView(title: "", author: "", style: book.cover).brightness(Theme.CoverArt.stackFar)
                        .offset(x: Theme.Space.s, y: -Theme.Space.s)
                    CoverView(title: "", author: "", style: book.cover).brightness(Theme.CoverArt.stackNear)
                        .offset(x: Theme.Space.xs, y: -Theme.Space.xs)
                }
                .accessibilityHidden(true)
            }
            .padding(.top, Theme.Space.s)
            .padding(.trailing, Theme.Space.s)
    }
}

/// Celda de la cuadrícula de portadas (o pila, si representa una serie).
struct CoverCell: View {
    let book: ShelfBook
    /// Texto bajo la portada; por omisión, el título.
    var caption: String? = nil
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            Group {
                if let count = book.seriesCount, count > 1 {
                    SeriesStack(book: book)
                } else {
                    ShelfCover(book: book)
                }
            }
            // La portada nunca se encoge para darle lugar al texto: en una repisa, el libro con tres renglones
            // abajo quedaba más chico y su línea de abajo no se alineaba con la de los demás (Fer, 9 dic 2026).
            .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                if let caption {
                    // «Nuevo · Kahneman» en un renglón si cabe; si no, el estado arriba y el autor
                    // abajo, sin el «·» colgando ni «Nuevo ·…» (regla 9, auditoría 8).
                    ViewThatFits(in: .horizontal) {
                        Text(caption).lineLimit(1)
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(caption.components(separatedBy: " · ").enumerated()), id: \.offset) { _, part in
                                WholeWordsText(part).lineLimit(Theme.Size.labelLines)
                            }
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryInk)
                } else {
                    // El nombre de un libro va en New York de peso medio, como el título de la Mesa
                    // (TB-A, Fer, 9 dic 2026: los títulos de la Biblioteca desentonaban).
                    WholeWordsText(book.seriesCount != nil ? (book.series ?? book.title) : book.title)
                        .font(.coverTitle)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(typeSize.isAccessibilitySize ? Theme.Size.coverCaptionLinesLarge : Theme.Size.coverCaptionLines)
                        .multilineTextAlignment(.leading)
                }
                if let count = book.seriesCount, count > 1 {
                    Text("Serie · \(count.counted("libro", "libros"))")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryInk)
                }
                if book.possibleDuplicate {
                    DuplicateMark()
                }
            }
        }
        .contentShape(Rectangle())
    }
}

/// «Posible duplicado», bajo un libro que parece estar dos veces (UX-2d): el mismo nombre
/// y el mismo ícono que la sección de la Mac (regla 8).
struct DuplicateMark: View {
    var body: some View {
        // En un renglón: si no cabe, su nombre corto; partido se leía «Posible / duplicado» (A36).
        ViewThatFits(in: .horizontal) {
            Label(Duplicates.one, systemImage: Duplicates.symbol).lineLimit(1)
            Label(Duplicates.short, systemImage: Duplicates.symbol).lineLimit(1)
            // Ni el corto cabe (la portada angosta del Duo abierto de pie): solo su marca, entera, nunca
            // «¿Duplicad…» (ronda 10, B20). VoiceOver sigue diciendo «Posible duplicado».
            Image(systemName: Duplicates.symbol)
        }
        .font(.caption)
        .foregroundStyle(Theme.secondaryInk)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Duplicates.one)
    }
}

/// Cuadrícula de portadas con el espaciado del sistema.

/// Un mismo punto de lectura en Mesa y ficha. La frase es texto del libro, como el resumen.
struct ReadingPlace: View {
    let book: ShelfBook
    let remaining: TimeInterval?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            SectionHeader(title: "Donde lo dejaste") {
                Text(book.progress.percentNumber == 100 ? "Más del 99 %" : "\(book.progress.percentText) leído")
                    .font(.subheadlineMedium)
                    .foregroundStyle(Theme.highlight)
                    .monospacedDigit()
            }
            if let sentence = book.lastSentence?.trimmingCharacters(in: .whitespacesAndNewlines), !sentence.isEmpty {
                WordTailText(sentence, lines: Theme.Size.readingPlaceLines)
                    .font(.prose)
                    .lineSpacing(Theme.Space.xs)
                    .foregroundStyle(Theme.ink)
                    .padding(.bottom, Theme.Space.xs)
            }
            ThinProgress(value: book.progress, height: Theme.Space.xs)
                .accessibilityHidden(true)
            if let remaining {
                Text("≈ \(ReadingFormat.duration(remaining)) para terminar")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryInk)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
