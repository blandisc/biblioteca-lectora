import Charts
import LectoraCore
import SwiftUI

// Componentes del sistema de diseño (antes un solo Components.swift). Cada pantalla se arma
// solo con estos componentes y los tokens de `Theme`; ver «Recetas» en docs/sistema-diseno.md.

// MARK: - Avisos (B3, 26 nov 2026: la misma alerta estaba copiada 13 veces)

extension View {
    /// Algo salió mal: el título dice qué («No pude guardar la nota»), el mensaje por qué y
    /// cómo seguir, y un solo botón que dice a dónde vuelves («Volver a la ficha»).
    func errorAlert(_ title: String, message: Binding<String?>, back: String, onBack: @escaping () -> Void = {}) -> some View {
        oneButtonAlert(title, message: message, back: back, onBack: onBack)
    }

    /// Con un segundo botón para volver a intentarlo («Intentar de nuevo», P1) sin salir; `retry`
    /// nil es el aviso de siempre.
    func errorAlert(_ title: String, message: Binding<String?>, back: String, retry: String?,
                    onRetry: @escaping () -> Void, onBack: @escaping () -> Void) -> some View {
        pageAlert(title, item: message) { _ in
            if let retry { Button(retry, action: onRetry) }
            Button(back, role: .cancel, action: onBack)
        } message: { text in
            Text(text)
        }
    }

    /// Algo que no salió y se puede volver a intentar ahí mismo (bajar de iCloud): el mismo aviso de error, con
    /// «Intentar de nuevo» (`ReaderOpening.retry`) arriba y el botón para volver abajo. Un fallo nunca es una
    /// `.question`: la pregunta es para antes de hacer algo.
    func errorAlert(_ title: String, isPresented: Binding<Bool>, message: String, back: String,
                    onRetry: @escaping () -> Void, onBack: @escaping () -> Void) -> some View {
        pageAlert(title, isPresented: isPresented) {
            Button(ReaderOpening.retry, action: onRetry)
            Button(back, role: .cancel, action: onBack)
        } message: {
            Text(message)
        }
    }

    /// Una pregunta antes de hacer algo («¿Borrar la nota?»): un aviso al centro de la página de quien
    /// pregunta (`pageAlert`: con el Duo abierto, en su página, nunca sobre el pliegue) con su botón
    /// para quedarse siempre a la vista (regla 7). Como `confirmationDialog`, en iOS 26 salía como
    /// globo colgado de lo que la abrió, escondía el botón para quedarse y en «Por revisar» apuntaba
    /// a un párrafo (auditoría 8).
    func question<A: View, M: View>(_ title: String, isPresented: Binding<Bool>,
                                    @ViewBuilder actions: @escaping () -> A, @ViewBuilder message: @escaping () -> M) -> some View {
        pageAlert(title, isPresented: isPresented, actions: actions, message: message)
    }

    /// La pregunta sobre algo en particular (el lote de «Por revisar», la carpeta que elegiste): sale con él y al
    /// cerrarse lo deja vacío (`pageAlert(_:item:)`).
    func question<T, A: View, M: View>(_ title: String, item: Binding<T?>,
                                       @ViewBuilder actions: @escaping (T) -> A, @ViewBuilder message: @escaping (T) -> M) -> some View {
        pageAlert(title, item: item, actions: actions, message: message)
    }

    /// Algo que conviene saber (salió bien, o salió a medias): título que dice qué pasó
    /// («Tu nota quedó guardada»), nunca «Aviso» ni «Nota».
    func noticeAlert(_ title: String, message: Binding<String?>, back: String, onBack: @escaping () -> Void = {}) -> some View {
        oneButtonAlert(title, message: message, back: back, onBack: onBack)
    }

    private func oneButtonAlert(_ title: String, message: Binding<String?>, back: String, onBack: @escaping () -> Void) -> some View {
        pageAlert(title, item: message) { _ in
            Button(back, role: .cancel, action: onBack)
        } message: { text in
            Text(text)
        }
    }
}
