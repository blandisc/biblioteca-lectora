import Charts
import LectoraCore
import SwiftUI

// Componentes del sistema de diseño (antes un solo Components.swift). Cada pantalla se arma
// solo con estos componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

// MARK: - Arrastrar para ordenar (iOS 27)

// `reorderable()` y `reorderContainer(for:)` son de Apple (SDK 27): mantén apretado y arrastra para
// cambiar el orden, en cualquier cuadrícula. La máquina de GitHub aún trae Xcode 26 y ahí solo compila;
// la Mac con macOS 26 todavía no lo tiene y se queda en el orden de siempre.

extension ForEach where Data.Element: Identifiable, Content: View {
    /// Cada elemento se puede arrastrar a otro lugar del contenedor (`reorderingItems`).
    @ViewBuilder
    func reorderableItems() -> some View {
        #if compiler(>=6.4)
        if #available(iOS 27.0, macOS 27.0, *) {
            reorderable()
        } else {
            self
        }
        #else
        self
        #endif
    }
}

extension View {
    /// El contenedor que acomoda lo que arrastras: te dice qué soltaste y antes de cuál (`nil`, al final).
    @ViewBuilder
    func reorderingItems<Item: Identifiable>(of type: Item.Type, move: @escaping ([Item.ID], Item.ID?) -> Void) -> some View {
        #if compiler(>=6.4)
        if #available(iOS 27.0, macOS 27.0, *) {
            reorderContainer(for: type) { difference in
                switch difference.destination.position {
                case .before(let id): move(difference.sources, id)
                case .end: move(difference.sources, nil)
                }
            }
        } else {
            self
        }
        #else
        self
        #endif
    }
}

struct CoverGrid<Content: View>: View {
    @ViewBuilder var content: Content
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.windowLayout) private var window
    /// El ancho que tiene la cuadrícula: en una pantalla ancha caben más columnas.
    @State private var width: CGFloat = 0

    /// Con la letra más grande, dos columnas: en tres, los títulos se partían («Fic-cion…»).
    /// En una pantalla ancha (el iPhone Duo abierto) o baja (acostado), las que hagan falta para que
    /// ninguna portada pase de `Size.coverCellWidest` de ancho ni de `Window.coverHeightShare` del alto
    /// de la ventana (`Size.gridColumns(fitting:height:large:)`).
    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: Theme.Space.l, alignment: .top),
              count: Theme.Size.gridColumns(fitting: width, height: window.usableHeight, large: typeSize.isAccessibilitySize))
    }

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: Theme.Space.xl) { content }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}

/// Fila de libro: portada pequeña, título en serif, detalle y estado. Se usa en
/// la lista de la Biblioteca, en una serie, en Buscar y en el Cuaderno.
struct BookRow<Trailing: View>: View {
    let book: ShelfBook
    var detail: String? = nil
    var libraryList = false
    @ViewBuilder var trailing: Trailing
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Con la letra más grande, título y detalle en dos renglones («Don Quijo…» se cortaba).
        let lines = typeSize.isAccessibilitySize ? Theme.Size.labelLines : 1
        HStack(spacing: Theme.Space.rowGap) {
            CoverView(title: book.title, author: book.author, style: book.cover, image: book.coverImage)
                .frame(width: Theme.Size.coverRow)
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                WholeWordsText(book.title)
                    .font(.rowTitle)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(lines)
                if libraryList {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
                            Text(book.author)
                            Spacer(minLength: 0)
                            readingLabel
                        }
                        VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                            Text(book.author).fixedSize(horizontal: false, vertical: true)
                            readingLabel
                        }
                    }
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryInk)
                    if book.isReading {
                        ThinProgress(value: book.progress)
                            .padding(.top, Theme.Space.xs)
                            .accessibilityHidden(true)
                    }
                } else {
                    Text(detail ?? book.caption)
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryInk)
                        .lineLimit(lines)
                }
                if book.possibleDuplicate { DuplicateMark() }
            }
            Spacer(minLength: 0)
            trailing
                .font(.footnote)
                .foregroundStyle(Theme.secondaryInk)
        }
        .padding(.vertical, Theme.Space.coverRowY)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { Hairline() }
    }

    @ViewBuilder
    private var readingLabel: some View {
        if book.isReading {
            Text(book.progress.percentText)
                .monospacedDigit()
                .foregroundStyle(Theme.accent)
                .layoutPriority(1)
        } else if book.isFinished {
            Text("Leído").layoutPriority(1)
        } else if book.isNew {
            Text("Nuevo").layoutPriority(1)
        }
    }
}

extension BookRow where Trailing == EmptyView {
    init(book: ShelfBook, detail: String? = nil) {
        self.init(book: book, detail: detail) { EmptyView() }
    }
}

/// Barra de progreso fina.
struct ThinProgress: View {
    let value: Double
    var height: CGFloat = Theme.Size.progress

    var body: some View {
        Capsule()
            .fill(Theme.track)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(Theme.accent)
                        .frame(width: proxy.size.width * min(max(value, 0), 1))
                }
            }
            .frame(height: height)
            .accessibilityElement()
            .accessibilityLabel("Progreso")
            .accessibilityValue(Text((value).percentText))
    }
}
