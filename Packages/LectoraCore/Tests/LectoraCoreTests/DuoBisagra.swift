import CoreGraphics
@testable import LectoraCore

/// La bisagra que iOS da para una ventana del iPhone Duo abierto que ocupa toda la pantalla: una franja
/// a la mitad del lado largo (como `ReservedRegion` de tipo `.division`). Un iPhone de una pantalla y el
/// Duo cerrado no tienen (ningún lado llega a 600).
func duoDivision(_ width: CGFloat, _ height: CGFloat, active: Bool = false) -> WindowLayout.Division? {
    guard min(width, height) >= 600 else { return nil }
    let band: CGFloat = 20
    let frame = width >= height
        ? CGRect(x: (width / 2).rounded() - band / 2, y: 0, width: band, height: height)
        : CGRect(x: 0, y: (height / 2).rounded() - band / 2, width: width, height: band)
    return WindowLayout.Division(frame: frame, isActive: active)
}
