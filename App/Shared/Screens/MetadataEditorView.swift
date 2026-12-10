import ImageIO
import LectoraCore
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// Edición manual de los datos de un libro: para cuando no se encontró nada o
/// se confundió de libro. Guarda en el catálogo y en el `metadata.opf` de Calibre.
struct MetadataEditorView: View {
    let book: Book
    @EnvironmentObject private var model: AppModel
    /// Cierra la hoja o, en un pliego, su panel (`SidePanel`).
    private let dismiss = SheetDismiss()

    @State private var draft: Book
    @State private var authors: String
    @State private var tags: String
    @State private var seriesIndex: String
    @State private var isbn: String
    @State private var newCover: Data?
    @State private var photo: PhotosPickerItem?
    @State private var choosingCoverFile = false
    @State private var saveError: String?
    /// La portada de internet que elegiste aquí (para marcarla).
    @State private var pickedCover: URL?

    /// Lo que encontró internet para este libro, si ya se buscó: de ahí salen las sugerencias de cada campo.
    private var web: [MetadataCandidate] { model.library.reviews[book.id] ?? [] }
    /// Las portadas de internet distintas entre sí y de la tuya (la misma imagen dos veces no es elección).
    @State private var webCovers: [URL] = []

    private func loadWebCovers() async {
        var seen: [URL] = []
        for url in web.flatMap({ [$0.coverURL].compactMap { $0 } + ($0.coverAlternatives ?? []) }) where !seen.contains(url) { seen.append(url) }
        await model.library.rememberCovers(seen)
        var urls = CoverImaging.distinct(seen)
        if let current = model.library.coverURL(for: book), let data = try? Data(contentsOf: current) {
            CoverImaging.remember(data, for: current)
            let mine = CoverImaging.pixelHeight(current) ?? 0
            urls = urls.filter { !CoverImaging.same($0, as: current) || (CoverImaging.pixelHeight($0) ?? 0) * 4 > mine * 5 }
        }
        webCovers = Array(urls.prefix(Theme.Size.editorWebCovers))
    }

    /// Una «serie» que en realidad es la colección de la editorial («Can Classico», «Biblioteca …»).
    private var seriesLooksLikeCollection: Bool {
        guard let series = draft.series?.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) else { return false }
        if let publisher = draft.publisher?.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil),
           !publisher.isEmpty, series.contains(publisher) || publisher.contains(series) { return true }
        return ["classic", "clasico", "coleccion", "biblioteca", "collection"].contains { series.contains($0) }
    }

    private var coverChoice: Binding<CoverChoiceRow.Option?> {
        Binding(
            get: { pickedCover.map { .remote($0) } },
            set: { choice in
                switch choice {
                case .remote(let url)?: Task { await useCover(url) }
                default: newCover = nil; pickedCover = nil
                }
            }
        )
    }

    private func useCover(_ url: URL) async {
        guard let (data, _) = try? await URLSession.shared.data(from: url) else { return }
        newCover = data
        pickedCover = url
    }

    init(book: Book) {
        self.book = book
        _draft = State(initialValue: book)
        _authors = State(initialValue: BookFields.authorsText(book.authors))
        _tags = State(initialValue: BookFields.tagsText(book.tags))
        _seriesIndex = State(initialValue: book.seriesIndex.flatMap(ShelfBook.number) ?? "")
        _isbn = State(initialValue: book.identifiers["isbn"] ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    // Con la letra más grande, los botones bajan bajo la portada («Elegi|r» se cortaba) y
                    // su nombre usa dos renglones, con el ícono dentro del texto (la fila de un formulario lo dejaba
                    // en uno, con «…»).
                    AdaptiveStack(rowAlignment: .top, spacing: Theme.Space.l) {
                        // Del alto de una portada, no más: apilada, se quedaba el alto que les tocaba a los botones.
                        coverPreview
                            .frame(width: Theme.Size.coverEditor)
                            .aspectRatio(Theme.Size.coverAspect, contentMode: .fit)
                        // Dos renglones que llegan a la orilla de la tarjeta, con su raya: acostado, la tarjeta
                        // no queda con media fila vacía a la derecha (ronda 5 del Duo, A23).
                        VStack(alignment: .leading, spacing: Theme.Space.l) {
                            PhotosPicker(selection: $photo, matching: .images) {
                                Text("\(Image(systemName: "photo"))  Elegir de Fotos").multilineTextAlignment(.leading)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            Hairline()
                            Button {
                                choosingCoverFile = true
                            } label: {
                                Text("\(Image(systemName: "folder"))  Elegir archivo").multilineTextAlignment(.leading)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            // Las portadas que trajo internet, aquí mismo (ED, 10 dic 2026): antes solo se podían
                            // elegir en la vista previa de una opción.
                            if !webCovers.isEmpty {
                                Hairline()
                                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                                    Text("\(Image(systemName: "globe")) De internet")
                                        .font(.footnote)
                                        .foregroundStyle(Theme.secondaryInk)
                                    HStack(spacing: Theme.Space.s) {
                                        ForEach(webCovers, id: \.self) { url in
                                            CoverChoiceCell(option: .remote(url), selection: coverChoice,
                                                            width: Theme.Size.editorWebCover, showsLabel: false)
                                        }
                                    }
                                    // Ya elegida una de internet, el camino de vuelta, como «Antes» en los campos.
                                    if pickedCover != nil {
                                        FieldAction(prefix: "Antes", value: "tu portada", symbol: "arrow.uturn.backward") { coverChoice.wrappedValue = nil }
                                    }
                                }
                            }
                        }
                        .buttonStyle(.borderless)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, Theme.Space.xs)
                } header: {
                    CapsText(text: "Portada")
                        .formEdge()
                }

                // Cada dato con su nombre arriba, también ya escrito: el campo del sistema solo
                // enseñaba la pista y, lleno, no decía qué era (UX-3a).
                Section {
                    LabeledField(label: "Título", text: $draft.title)
                        .suggesting(current: draft.title, original: book.title, suggestions: web.map(\.title)) { draft.title = $0 }
                    LabeledField(label: "Autores", prompt: "Sepáralos con coma", text: $authors)
                        .suggesting(current: authors, original: BookFields.authorsText(book.authors),
                                     suggestions: web.map { BookFields.authorsText($0.authors.map(TextMatch.readableAuthor)) }) { authors = $0 }
                    VStack(alignment: .leading, spacing: 0) {
                    LabeledField(label: "Serie", text: Binding(
                        get: { draft.series ?? "" },
                        set: { draft.series = $0.isEmpty ? nil : $0 }
                    ))
                        .suggesting(current: draft.series ?? "", original: book.series ?? "",
                                     suggestions: web.compactMap(\.series)) { draft.series = $0.isEmpty ? nil : $0 }
                    if seriesLooksLikeCollection {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Parece la colección de la editorial, no una serie de libros.")
                                .font(.footnote)
                                .foregroundStyle(Theme.secondaryInk)
                                .fixedSize(horizontal: false, vertical: true)
                            FieldAction(value: "Quitar la serie", symbol: "xmark") { draft.series = nil }
                        }
                    }
                    }
                    .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
                    if draft.series != nil {
                        LabeledField(label: "Número en la serie", prompt: "Por ejemplo, 3", text: $seriesIndex)
                            #if os(iOS)
                            .keyboardType(.decimalPad)
                            #endif
                        if seriesInput.isInvalid {
                            Text(SeriesIndexInput.hint)
                                .font(.footnote)
                                .foregroundStyle(Theme.secondaryInk)
                        }
                    }
                } header: {
                    CapsText(text: BookSection.book.rawValue)
                        .formEdge()
                }

                Section {
                    LabeledField(label: "Editorial", text: optional(\.publisher))
                        .suggesting(current: draft.publisher ?? "", original: book.publisher ?? "",
                                     suggestions: web.compactMap(\.publisher)) { draft.publisher = $0.isEmpty ? nil : $0 }
                    LabeledField(label: "Publicado", prompt: BookFields.publishedPrompt, text: optional(\.published))
                        .suggesting(current: draft.published ?? "", original: book.published ?? "",
                                     suggestions: web.compactMap(\.published)) { draft.published = $0.isEmpty ? nil : $0 }
                    LabeledField(label: "ISBN", text: $isbn)
                        .suggesting(current: isbn, original: book.identifiers["isbn"] ?? "",
                                     suggestions: web.compactMap(\.isbn)) { isbn = $0 }
                    LanguagePicker(code: Binding(
                        get: { draft.language ?? "" },
                        set: { draft.language = $0.isEmpty ? nil : $0 }
                    ))
                } header: {
                    CapsText(text: BookSection.edition.rawValue)
                        .formEdge()
                }

                Section {
                    StatusPicker(status: Binding(get: { draft.readingStatus }, set: { draft.readingStatus = $0 ?? .toRead }))
                    HStack {
                        Text("Valoración")
                        Spacer()
                        RatingPicker(rating: $draft.rating)
                    }
                    LabeledField(label: "Etiquetas", prompt: "Sepáralas con comas", text: $tags)
                } header: {
                    CapsText(text: BookSection.reading.rawValue)
                        .formEdge()
                }

                Section {
                    TextEditor(text: optional(\.summary))
                        .frame(minHeight: Theme.Size.textEditor)
                        // En la orilla de los demás campos (ronda 6, A28).
                        .padding(.horizontal, -Theme.Size.editorInset)
                } header: {
                    CapsText(text: BookSection.summary.rawValue)
                        .formEdge()
                }
            }
            .formScreen()
            .sheetTitle("Editar datos")
            .sheetActions(leave: SheetAction(title: SheetWording.leave) { dismiss() },
                          confirm: SheetAction(title: "Guardar cambios",
                                               disabled: draft.title.trimmingCharacters(in: .whitespaces).isEmpty
                                                   || (draft.series != nil && seriesInput.isInvalid),
                                               action: save))
            .onChange(of: photo) { _, item in
                Task { newCover = try? await item?.loadTransferable(type: Data.self) }
            }
            .fileImporter(isPresented: $choosingCoverFile, allowedContentTypes: [.image]) { result in
                guard let url = try? result.get() else { return }
                let accessing = url.startAccessingSecurityScopedResource()
                defer { if accessing { url.stopAccessingSecurityScopedResource() } }
                newCover = try? Data(contentsOf: url)
            }
            .errorAlert("No pude guardar los datos", message: $saveError, back: "Volver a los datos")
            // Lo que llevas editado sobrevive a doblar o girar el Duo con la hoja abierta (`PanelDraft`).
            .task { await loadWebCovers() }
            .keepsDraft($draft, as: "datos")
            .keepsDraft($authors, as: "autores")
            .keepsDraft($tags, as: "etiquetas")
            .keepsDraft($seriesIndex, as: "tomo")
            .keepsDraft($isbn, as: "isbn")
            .keepsDraft($newCover, as: "portada")
        }
    }

    @ViewBuilder
    private var coverPreview: some View {
        if let newCover, let source = CGImageSourceCreateWithData(newCover as CFData, nil),
           let image = CGImageSourceCreateImageAtIndex(source, 0, nil) {
            FittedCover(image: Image(decorative: image, scale: 1))
                .aspectRatio(Theme.Size.coverAspect, contentMode: .fit)
                .coverShape()
        } else {
            CoverView(title: draft.title, author: authors, style: .generated(for: draft.title),
                      image: model.library.coverURL(for: book))
        }
    }

    /// Campo de texto para un dato opcional del libro.
    private func optional(_ keyPath: WritableKeyPath<Book, String?>) -> Binding<String> {
        Binding(
            get: { draft[keyPath: keyPath] ?? "" },
            set: { draft[keyPath: keyPath] = $0.isEmpty ? nil : $0 }
        )
    }

    private var seriesInput: SeriesIndexInput { SeriesIndexInput(seriesIndex) }

    private func save() {
        var edited = draft
        edited.authors = BookFields.authors(authors)
        edited.tags = BookFields.tags(tags)
        edited.seriesIndex = edited.series == nil ? nil : seriesInput.value(keeping: book.seriesIndex)
        edited.identifiers["isbn"] = BookFields.isbn(isbn)
        // El libro al abrir, pasado por los mismos campos: así un dato que no tocaste no cuenta
        // como cambio aunque el campo lo escriba distinto.
        var loaded = book
        loaded.authors = BookFields.authors(BookFields.authorsText(book.authors))
        loaded.tags = BookFields.tags(BookFields.tagsText(book.tags))
        loaded.seriesIndex = book.series == nil ? nil
            : SeriesIndexInput(book.seriesIndex.flatMap(ShelfBook.number) ?? "").value(keeping: book.seriesIndex)
        loaded.identifiers["isbn"] = BookFields.isbn(book.identifiers["isbn"] ?? "")
        // Solo lo que cambiaste aquí va encima del libro de ahora: lo que llegó mientras tanto
        // (de otro dispositivo o de internet) no se pisa (auditoría 1).
        let current = model.library.book(id: book.id) ?? book
        do {
            try model.library.update(Book.applyingEdits(from: edited, loaded: loaded, onto: current), cover: newCover)
            dismiss()
        } catch {
            saveError = error.localizedDescription
        }
    }
}
