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
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            SectionHeader(title: "Llegaste al final") {
                CloseButton(label: "Seguir en la página", action: stay)
            }
            .padding(.vertical, -Theme.Size.tapBleed)
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                Text(title)
                    .font(.bookTitle)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Quedó en tus leídos, con la fecha de hoy.")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryInk)
            }
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text("¿Qué te pareció?")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryInk)
                RatingPicker(rating: $rating)
                    .padding(.horizontal, -Theme.Size.tapBleed)
            }
            PrimaryButton(title: "Cerrar el libro", fillsWidth: true, action: closeBook)
        }
        .padding(Theme.Space.l)
        .glassPanel(cornerRadius: Theme.Radius.panel)
        .padding(.horizontal, Theme.Reader.chromeInset)
        .padding(.bottom, Theme.Reader.chromeInset)
    }
}
