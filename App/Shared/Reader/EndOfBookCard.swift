import LectoraCore
import SwiftUI

/// «Llegaste al final»: al pasar a la última página, el libro ya quedó como leído (no hay
/// botón de «terminar»: llegar es terminarlo, como en Libros de Apple). La tarjeta lo dice,
/// deja calificarlo y ofrece cerrar el libro o quedarse en la página.
struct EndOfBookCard: View {
    let title: String
    @Binding var rating: Double?
    let closeBook: () -> Void
    let stay: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            SectionHeader(title: "Llegaste al final") {
                CloseButton(label: "Seguir en la página", action: stay)
            }
            .frame(minHeight: Theme.Size.tapTarget)
            ViewThatFits(in: .vertical) {
                details(compact: false).fixedSize(horizontal: false, vertical: true)
                details(compact: true)
            }
            PrimaryButton(title: "Cerrar el libro", fillsWidth: true, action: closeBook)
        }
        .padding(.horizontal, Theme.Space.l)
        .padding(.top, Theme.Space.s)
        .padding(.bottom, Theme.Space.l)
        .readingCardSurface()
        .frame(maxWidth: Theme.Size.readingPanel)
        .dynamicTypeSize(...Theme.Letter.readerChromeLargest)
        .padding(.horizontal, Theme.Reader.chromeInset)
        .padding(.bottom, Theme.Reader.chromeInset)
    }

    // En una ventana baja solo se desplaza la ficha. Las estrellas nunca quedan
    // a medias ni comparten su área de toque con «Cerrar el libro».
    private func details(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: compact ? Theme.Space.s : Theme.Space.l) {
            if compact {
                ViewThatFits(in: .vertical) {
                    summary(.bodyMedium).fixedSize(horizontal: false, vertical: true)
                    ScrollView { summary(.bodyMedium) }.scrollBounceBehavior(.basedOnSize)
                }
            } else {
                summary(.bookTitle)
            }
            ViewThatFits(in: .horizontal) {
                if compact {
                    HStack(spacing: Theme.Space.xl) {
                        question
                        stars
                    }
                }
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    question
                    stars
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func summary(_ font: Font) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            Text(title)
                .font(font)
                .fixedSize(horizontal: false, vertical: true)
            Text("Quedó en tus leídos, con la fecha de hoy.")
                .font(.footnote)
                .foregroundStyle(Theme.secondaryInk)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var question: some View {
        Text("¿Qué te pareció?")
            .font(.footnote)
            .foregroundStyle(Theme.secondaryInk)
    }

    private var stars: some View {
        RatingPicker(rating: $rating)
            .font(.icon)
            .padding(.horizontal, -Theme.Size.tapBleed)
    }
}
