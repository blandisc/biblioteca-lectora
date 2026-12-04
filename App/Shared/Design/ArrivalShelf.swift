import LectoraCore
import SwiftUI

/// PB1 · Un libro en el estante: su color y su título, para la frase «Llegó…».
struct ShelfSpine: Identifiable, Equatable {
    let id: String
    let color: Color
    let title: String
}

/// Números que salen siempre iguales para el mismo libro: su lomo y su manera de caer no cambian
/// de una vista a otra, y ningún libro cae igual que otro.
struct SpineDice {
    private var state: UInt64

    init(_ id: String) {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in id.utf8 { hash = (hash ^ UInt64(byte)) &* 0x100_0000_01b3 }
        state = hash | 1
    }

    mutating func next() -> Double {
        state = state &* 0x5851_f42d_4c95_7f2d &+ 0x1405_7b7e_f767_814f
        return Double(state >> 11) / Double(UInt64(1) << 53)
    }

    mutating func pick(_ range: ClosedRange<Double>) -> Double { range.lowerBound + next() * (range.upperBound - range.lowerBound) }
    mutating func pick(_ range: ClosedRange<CGFloat>) -> CGFloat { CGFloat(pick(Double(range.lowerBound)...Double(range.upperBound))) }
    mutating func coin() -> Bool { next() < 0.5 }
}

/// Cómo es un lomo: grueso, alto y adornos. Sale del libro, siempre igual.
struct SpineLook {
    enum Trim { case label, title, plain }
    let width: CGFloat
    let heightShare: CGFloat
    let trim: Trim

    init(_ id: String) {
        var dice = SpineDice(id + "·lomo")
        width = dice.pick(Theme.Shelf.spineWidth)
        heightShare = dice.pick(Theme.Shelf.spineHeight)
        let kind = dice.next()
        trim = kind < Theme.Shelf.labelShare ? .label : kind < Theme.Shelf.titleShare ? .title : .plain
    }
}

/// La caída de un libro, con física: desde qué alto, ladeado cuánto, corrido hacia dónde, cuántas
/// veces rebota y cuánto se mece. Unos caen derecho, otros ladeados y se mecen al tocar la madera,
/// otros se deslizan por la tabla y se paran. Cada uno a su manera.
struct FallPlan {
    enum Kind { case straight, tumble, slide }
    let kind: Kind
    let height: Double
    let tilt: Double
    let driftX: Double
    let slide: Double
    let bounces: [(height: Double, up: Double)]
    let fallTime: Double
    let duration: Double

    init(_ id: String) {
        var dice = SpineDice(id + "·caída")
        let roll = dice.next()
        kind = roll < 0.45 ? .straight : roll < 0.8 ? .tumble : .slide
        let side: Double = dice.coin() ? 1 : -1
        height = kind == .slide ? dice.pick(Theme.Shelf.slideDrop) : dice.pick(Theme.Shelf.drop)
        tilt = side * dice.pick(Theme.Shelf.tilt) * (kind == .tumble ? 1 : kind == .slide ? 0.3 : 0.25)
        driftX = kind == .slide ? 0 : dice.pick(Theme.Shelf.drift)
        slide = kind == .slide ? dice.pick(Theme.Shelf.slide) : 0
        let g = Theme.Shelf.gravity
        fallTime = (2 * height / g).squareRoot()
        // Cada rebote se queda con una parte de la velocidad: más alto el primero, casi nada el último.
        let keep = dice.pick(Theme.Shelf.bounce)
        var hops: [(Double, Double)] = []
        var hop = height * keep * keep
        while hop > Theme.Shelf.restHeight, hops.count < Theme.Shelf.maxBounces {
            hops.append((hop, (2 * hop / g).squareRoot()))
            hop *= keep * keep
        }
        bounces = hops
        let air = fallTime + hops.reduce(0) { $0 + 2 * $1.1 }
        duration = max(air, kind == .slide ? Theme.Shelf.slideTime : 0) + (kind == .tumble ? Theme.Shelf.rockTail : 0)
    }

    /// Dónde va el libro en el segundo `s`: cuánto arriba (y), corrido (x) y ladeado (grados).
    func at(_ s: Double) -> (x: Double, y: Double, tilt: Double) {
        let g = Theme.Shelf.gravity
        var y = 0.0
        if s < fallTime {
            y = -(height - g * s * s / 2)
        } else {
            var t = s - fallTime
            for hop in bounces {
                if t < 2 * hop.up {
                    let v = g * hop.up
                    y = -(v * t - g * t * t / 2)
                    break
                }
                t -= 2 * hop.up
            }
        }
        let fallShare = min(1, s / max(fallTime, .ulpOfOne))
        var x = driftX * (1 - fallShare)
        if kind == .slide {
            let share = min(1, s / Theme.Shelf.slideTime)
            x = slide * pow(1 - share, 3)
        }
        var angle = tilt * (1 - fallShare)
        if kind == .tumble, s >= fallTime {
            // Tocó la madera con una esquina: se mece de un lado al otro y se apaga.
            let t = s - fallTime
            angle = -tilt * exp(-Theme.Shelf.rockDamping * t) * cos(Theme.Shelf.rockSpeed * t)
        }
        return (x, y, angle)
    }
}

/// Mueve un lomo por su caída: el tiempo corre de 0 a 1 y la física dice dónde va. Debajo, su sombra
/// en la madera crece y se oscurece conforme se acerca.
private struct Falling: ViewModifier, Animatable {
    var progress: Double
    let plan: FallPlan
    let width: CGFloat

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let spot = plan.at(progress * plan.duration)
        let near = max(0, 1 - abs(spot.y) / max(plan.height, .ulpOfOne))
        ZStack(alignment: .bottom) {
            Ellipse()
                .fill(Theme.Shelf.contact)
                .frame(width: width * near + width, height: Theme.Shelf.contactHeight)
                .opacity(near * near)
                .offset(y: Theme.Shelf.contactHalf)
            content
                .rotationEffect(.degrees(spot.tilt), anchor: .bottom)
                .offset(x: spot.x, y: spot.y)
        }
    }
}

/// Un lomo: color de su libro con volumen, filetes dorados y, según el libro, etiqueta de papel o título.
private struct SpineView: View {
    let spine: ShelfSpine
    let look: SpineLook
    let height: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: Theme.Shelf.corner)
            .fill(spine.color)
            .overlay {
                LinearGradient(stops: [.init(color: Theme.Shelf.shade, location: 0), .init(color: Theme.Shelf.shine, location: 0.25),
                                       .init(color: .clear, location: 0.5), .init(color: Theme.Shelf.shade, location: 1)],
                               startPoint: .leading, endPoint: .trailing)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Shelf.corner))
            }
            .overlay(alignment: .top) {
                VStack(spacing: Theme.Shelf.band) {
                    gilt
                    gilt
                }
                .padding(.top, height * Theme.Shelf.bandTop)
            }
            .overlay(alignment: .bottom) {
                gilt.padding(.bottom, height * Theme.Shelf.bandBottom)
            }
            .overlay(alignment: .top) {
                switch look.trim {
                case .label:
                    RoundedRectangle(cornerRadius: Theme.Shelf.corner)
                        .fill(Theme.Shelf.label)
                        .frame(height: height * Theme.Shelf.labelHeight)
                        .padding(.horizontal, Theme.Shelf.band)
                        .padding(.top, height * Theme.Shelf.labelTop)
                case .title:
                    Capsule()
                        .fill(Theme.Shelf.label)
                        .frame(width: Theme.Shelf.titleWidth, height: height * Theme.Shelf.titleHeight)
                        .padding(.top, height * Theme.Shelf.titleTop)
                case .plain:
                    EmptyView()
                }
            }
            .frame(width: look.width, height: height)
    }

    private var gilt: some View {
        Capsule().fill(Theme.Shelf.gilt).frame(height: Theme.Shelf.band).padding(.horizontal, Theme.Shelf.band)
    }
}

/// PB1 · El estante donde se acomoda tu biblioteca. Cada libro que llega cae a su manera (`FallPlan`),
/// uno cada tanto aunque lleguen muchos de golpe; el último se recarga en su vecino mientras queda
/// lugar. Con Reducir movimiento, aparecen ya parados.
struct ArrivalShelf: View {
    let spines: [ShelfSpine]
    var compact = false
    /// Avisa cuando cae uno, para la frase «Llegó…».
    var onLand: (ShelfSpine) -> Void = { _ in }

    var body: some View {
        GeometryReader { geo in
            ShelfRow(spines: spines, capacity: capacity(for: geo.size.width), compact: compact, onLand: onLand)
                .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
        }
        .frame(height: compact ? Theme.Shelf.compactHeight : Theme.Shelf.height)
    }

    /// Cuántos lomos caben a lo ancho, con aire al final para que el último se recargue.
    private func capacity(for width: CGFloat) -> Int {
        let scale = compact ? Theme.Shelf.compactScale : 1
        let room = width - Theme.Shelf.bothInsets - shelfHeight * CGFloat(tan(Theme.Shelf.lean))
        var used: CGFloat = 0
        var count = 0
        for spine in spines {
            used += SpineLook(spine.id).width * scale + Theme.Shelf.gap
            if used > room { break }
            count += 1
        }
        return count
    }

    private var shelfHeight: CGFloat { (compact ? Theme.Shelf.compactHeight : Theme.Shelf.height) - board }
    private var board: CGFloat { compact ? Theme.Shelf.compactBoard : Theme.Shelf.board }
}

private struct ShelfRow: View {
    let spines: [ShelfSpine]
    let capacity: Int
    let compact: Bool
    let onLand: (ShelfSpine) -> Void
    @State private var shown = 0
    @State private var landed: Set<String> = []
    /// Ya quietos en la madera: solo estos se recargan.
    @State private var settled: Set<String> = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var board: CGFloat { compact ? Theme.Shelf.compactBoard : Theme.Shelf.board }
    private var room: CGFloat { (compact ? Theme.Shelf.compactHeight : Theme.Shelf.height) - board }
    private var target: Int { min(spines.count, capacity) }

    var body: some View {
        let visible = Array(spines.prefix(min(shown, target)))
        ZStack(alignment: .bottom) {
            if !compact {
                RadialGradient(colors: [Theme.Shelf.glow, .clear], center: .bottom, startRadius: 0, endRadius: room * Theme.Shelf.glowScale)
                    .phaseAnimator(reduceMotion ? [Theme.Shelf.glowFull] : [Theme.Shelf.glowFull, Theme.Shelf.glowDim]) { glow, value in
                        glow.opacity(value)
                    } animation: { _ in Theme.Motion.shelfGlow }
                    .allowsHitTesting(false)
            }
            HStack(alignment: .bottom, spacing: Theme.Shelf.gap) {
                ForEach(Array(visible.enumerated()), id: \.element.id) { index, spine in
                    let look = SpineLook(spine.id)
                    let height = room * look.heightShare
                    let leaning = index == visible.count - 1 && visible.count < capacity && settled.contains(spine.id)
                    let previous = index > 0 ? room * SpineLook(visible[index - 1].id).heightShare : 0
                    SpineView(spine: spine, look: scaled(look), height: height)
                        .modifier(Leaning(leaning: leaning, height: height, previous: previous))
                        .modifier(Falling(progress: reduceMotion || landed.contains(spine.id) ? 1 : 0, plan: FallPlan(spine.id), width: scaled(look).width))
                        .transition(.identity)
                        .onAppear { land(spine) }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Theme.Shelf.inset)
            .padding(.bottom, board)
            boardView
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spines.isEmpty ? "Estante vacío" : "Estante con \(visible.count.counted("libro", "libros"))")
        .task(id: target) {
            while shown < target {
                if reduceMotion { shown = target; break }
                try? await Task.sleep(for: Theme.Shelf.cadence)
                guard !Task.isCancelled else { return }
                shown += 1
            }
        }
    }

    /// El lomo empieza arriba y cae: al aparecer, su tiempo corre de 0 a 1 con la duración de su caída.
    private func land(_ spine: ShelfSpine) {
        let plan = FallPlan(spine.id)
        withAnimation(Theme.Motion.unlessReduced(Theme.Motion.fall(plan.duration), reduceMotion)) {
            _ = landed.insert(spine.id)
        }
        onLand(spine)
        Task {
            if !reduceMotion { try? await Task.sleep(for: .seconds(plan.duration)) }
            settled.insert(spine.id)
        }
    }

    private func scaled(_ look: SpineLook) -> SpineLook {
        guard compact else { return look }
        return SpineLook(scaling: look, by: Theme.Shelf.compactScale)
    }

    private var boardView: some View {
        RoundedRectangle(cornerRadius: Theme.Shelf.corner)
            .fill(LinearGradient(stops: [.init(color: Theme.Shelf.woodTop, location: 0), .init(color: Theme.Shelf.wood, location: 0.15),
                                         .init(color: Theme.Shelf.woodDeep, location: 1)], startPoint: .top, endPoint: .bottom))
            .frame(height: board)
            .shadow(color: Theme.Shelf.shade, radius: board, y: board)
    }
}

/// El último libro se recarga en su vecino: gira desde su esquina de abajo y su pie se corre lo justo
/// para que su esquina de arriba toque al otro, sin atravesarlo. Al llegar otro, se endereza.
private struct Leaning: ViewModifier {
    let leaning: Bool
    let height: CGFloat
    let previous: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let angle = leaning && previous > 0 ? Theme.Shelf.lean : 0
        let touch = min(previous, height * CGFloat(cos(angle)))
        content
            .rotationEffect(.radians(-angle), anchor: .bottomLeading)
            .offset(x: touch * CGFloat(tan(angle)))
            .animation(Theme.Motion.unlessReduced(Theme.Motion.shelfLean, reduceMotion), value: leaning)
    }
}

extension SpineLook {
    init(scaling look: SpineLook, by scale: CGFloat) {
        self.width = look.width * scale
        self.heightShare = look.heightShare
        self.trim = look.trim
    }
}

/// En qué va tu biblioteca cuando llega de iCloud (PB1): pidiendo la lista, acomodando los libros
/// conforme bajan sus portadas, o lista.
enum LibraryArrival: Equatable {
    case asking
    case arranging(arrived: [ShelfSpine], total: Int)
    case done(total: Int)

    var title: String {
        switch self {
        case .asking: "Pidiéndole a iCloud tu lista"
        case .arranging: "Acomodando tu biblioteca"
        case .done: "Tu biblioteca está aquí"
        }
    }

    var detail: String {
        switch self {
        case .asking: "Tus libros vienen en camino"
        case .arranging(let arrived, let total): "\(arrived.count.counted("libro", "libros")) de \(total) · \(Self.stage(arrived.count, of: total))"
        case .done(let total): "\(total.counted("libro", "libros")) · la misma en todos tus aparatos"
        }
    }

    var share: Double {
        switch self {
        case .asking: 0
        case .arranging(let arrived, let total): total > 0 ? Double(arrived.count) / Double(total) : 0
        case .done: 1
        }
    }

    var spines: [ShelfSpine] {
        if case .arranging(let arrived, _) = self { return arrived }
        return []
    }

    /// Cómo va, en palabras: así no hace falta leer números.
    static func stage(_ count: Int, of total: Int) -> String {
        let share = total > 0 ? Double(count) / Double(total) : 0
        return switch share {
        case ..<0.15: "empezando"
        case ..<0.42: "poco a poco"
        case ..<0.58: "a la mitad"
        case ..<0.85: "más de la mitad"
        case ..<0.97: "ya casi"
        default: "los últimos"
        }
    }
}

/// PB1 · El estante con sus palabras: qué pasa, cuánto va, un hilo verde y, en cursiva, el último que llegó.
struct ArrivalCard: View {
    let arrival: LibraryArrival
    var compact = false
    @State private var whisper: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: compact ? Theme.Space.xs : Theme.Space.s) {
            ArrivalShelf(spines: arrival.spines, compact: compact) { spine in
                withAnimation(Theme.Motion.unlessReduced(Theme.Motion.whisper, reduceMotion)) { whisper = spine.title }
            }
            VStack(spacing: Theme.Space.xs) {
                Text(arrival.title)
                    .font(compact ? .rowTitle : .bookTitleShort)
                    .foregroundStyle(arrival == .done(total: arrival.doneTotal) ? Theme.accent : Theme.ink)
                Text(arrival.detail)
                    .font(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(Theme.secondaryInk)
                    .contentTransition(.numericText())
                if !compact {
                    Capsule().fill(Theme.track)
                        .frame(width: Theme.Shelf.thread, height: Theme.Shelf.threadHeight)
                        .overlay(alignment: .leading) {
                            Capsule().fill(Theme.accent)
                                .frame(width: Theme.Shelf.thread * arrival.share, height: Theme.Shelf.threadHeight)
                                .animation(Theme.Motion.unlessReduced(Theme.Motion.ringFill, reduceMotion), value: arrival.share)
                        }
                        .padding(.top, Theme.Space.s)
                    ZStack {
                        if let whisper {
                            Text("Llegó \(whisper)")
                                .font(.quote)
                                .foregroundStyle(Theme.secondaryInk)
                                .lineLimit(1)
                                .id(whisper)
                                .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity),
                                                        removal: .move(edge: .top).combined(with: .opacity)))
                        }
                    }
                    .frame(minHeight: Theme.Size.row)
                    .clipped()
                }
            }
            .multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .combine)
    }
}

private extension LibraryArrival {
    var doneTotal: Int { if case .done(let total) = self { return total }; return -1 }
}
