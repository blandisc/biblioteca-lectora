import Foundation

/// Las sesiones de lectura en la carpeta de la biblioteca
/// (`.lectora/sesiones/<dispositivo>.jsonl`): cada dispositivo agrega las suyas
/// y lee las de todos, como el registro de cambios. Una sesión no se edita.
public struct SessionLog: Sendable {
    public let directory: URL
    public let device: String

    public init(directory: URL, device: String) {
        self.directory = directory
        self.device = device
    }

    public var ownFile: URL { directory.appendingPathComponent("\(device).jsonl") }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .secondsSince1970
        return encoder
    }()

    /// El marcador que deja iCloud cuando desaloja el registro propio: `.<id>.jsonl.icloud`.
    public var ownPlaceholder: URL { CloudFile.placeholder(for: ownFile) }

    /// Agrega una sesión al registro propio. Si iCloud lo desalojó, pide bajarlo y lanza
    /// `ChangeLogError.ownLogNotDownloaded`, como el registro de cambios: crear uno nuevo con
    /// solo la sesión de hoy reemplazaría tu diario en todos los dispositivos (auditoría 1).
    public func append(_ session: ReadingSession) throws {
        try append([session])
    }

    public func append(_ sessions: [ReadingSession]) throws {
        guard !sessions.isEmpty else { return }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        if CloudFile.isPlaceholder(ownFile) {
            CloudFile.requestDownload(ownFile)
            throw ChangeLogError.ownLogNotDownloaded
        }
        var data = Data()
        for session in sessions {
            data.append(try Self.encoder.encode(session))
            data.append(0x0A)
        }
        try LineFile.append(data, to: ownFile)
    }

    /// Todas las sesiones de todos los dispositivos, de la más antigua a la más reciente.
    /// Las líneas a medio sincronizar se ignoran (llegan completas en la siguiente lectura).
    public func readAll() -> [ReadingSession] {
        let files = ((try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "jsonl" }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        var seen = Set<UUID>()
        var sessions: [ReadingSession] = []
        for file in files {
            guard let data = try? Data(contentsOf: file) else { continue }
            for line in data.split(separator: 0x0A, omittingEmptySubsequences: true) {
                if let session = try? decoder.decode(ReadingSession.self, from: Data(line)), seen.insert(session.id).inserted {
                    sessions.append(session)
                }
            }
        }
        return sessions.sorted { $0.start < $1.start }
    }
}

/// Resúmenes del diario de lectura.
public struct ReadingPeriod: Sendable {
    public var sessions: [ReadingSession]

    public init(_ sessions: [ReadingSession]) { self.sessions = sessions }

    public var readingSeconds: TimeInterval { sessions.reduce(0) { $0 + $1.readingSeconds } }
    public var words: Int { sessions.reduce(0) { $0 + $1.words } }

    public func seconds(in stage: ReadingStage) -> TimeInterval {
        sessions.reduce(0) { $0 + $1.seconds(in: stage) }
    }

    /// Días distintos con al menos una sesión.
    public func days(calendar: Calendar = .current) -> Int {
        Set(sessions.map { calendar.startOfDay(for: $0.start) }).count
    }

    /// Libros de este periodo, con su tiempo, del que más al que menos.
    public func books() -> [(bookID: UUID, seconds: TimeInterval, sessions: Int, from: Double, to: Double)] {
        Dictionary(grouping: sessions, by: \.bookID)
            .map { id, items in
                let sorted = items.sorted { $0.start < $1.start }
                return (id, items.reduce(0) { $0 + $1.readingSeconds }, items.count,
                        sorted.first?.fromFraction ?? 0, sorted.last?.toFraction ?? 0)
            }
            .sorted { $0.1 > $1.1 }
    }

    /// Las sesiones entre dos fechas (`start` incluida, `end` no).
    public func between(_ start: Date, _ end: Date) -> ReadingPeriod {
        ReadingPeriod(sessions.filter { $0.start >= start && $0.start < end })
    }

    /// Tiempo por día (y por etapa) entre `start` y `end`, un elemento por día aunque no se haya leído.
    public func days(from start: Date, to end: Date, calendar: Calendar = .current) -> [ReadingDay] {
        var result: [ReadingDay] = []
        var day = calendar.startOfDay(for: start)
        while day < end {
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            result.append(ReadingDay(date: day, period: between(day, next)))
            day = next
        }
        return result
    }

    /// Tiempo leyendo por mes del año de `date` (12 elementos).
    public func months(ofYearContaining date: Date, calendar: Calendar = .current) -> [TimeInterval] {
        guard let year = calendar.dateInterval(of: .year, for: date) else { return [] }
        return (0..<12).map { offset in
            guard let start = calendar.date(byAdding: .month, value: offset, to: year.start),
                  let end = calendar.date(byAdding: .month, value: 1, to: start) else { return 0 }
            return between(start, end).readingSeconds
        }
    }

    /// La sesión más larga (leyendo de verdad).
    public var longest: ReadingSession? { sessions.max { $0.readingSeconds < $1.readingSeconds } }

    /// Parte del tiempo leyendo que fue inmersa (0 a 1).
    public var immersedShare: Double {
        let reading = readingSeconds
        return reading > 0 ? seconds(in: .immersed) / reading : 0
    }

    /// Palabras por minuto en este periodo.
    public var wordsPerMinute: Int? {
        let seconds = readingSeconds
        guard seconds >= 60, words > 0 else { return nil }
        return Int((Double(words) / (seconds / 60)).rounded())
    }

    /// Cuánto falta para terminar un libro, con tu ritmo en él: palabras por
    /// avance (de sus sesiones) entre palabras por minuto. `nil` si aún no hay
    /// datos suficientes (al menos 2 % del libro leído en sesiones).
    public func remainingSeconds(progress: Double) -> TimeInterval? {
        let linear = ReadingPeriod(sessions.filter { $0.hasJump != true && $0.toFraction > $0.fromFraction })
        let advanced = linear.sessions.reduce(0) { $0 + max(0, $1.toFraction - $1.fromFraction) }
        guard advanced >= 0.02, let wpm = linear.wordsPerMinute, wpm > 0 else { return nil }
        let wordsPerBook = Double(linear.words) / advanced
        return max(0, 1 - progress) * wordsPerBook / Double(wpm) * 60
    }

    /// Agrupa por la hora local de inicio. Cada sesión pertenece a una sola franja.
    public func moments(calendar: Calendar = .current) -> [ReadingPeriod] {
        var groups = Array(repeating: ReadingPeriod([]), count: 3)
        for session in sessions {
            let hour = calendar.component(.hour, from: session.start)
            let index = (6..<12).contains(hour) ? 0 : (12..<19).contains(hour) ? 1 : 2
            groups[index].sessions.append(session)
        }
        return groups
    }

    /// Solo destaca una tendencia si se repite en días diferentes y hay con qué comparar.
    public func longestMoment(calendar: Calendar = .current) -> Int? {
        let groups = moments(calendar: calendar)
        let averages = groups.map { $0.readingSeconds / Double(max(1, $0.sessions.count)) }
        guard let best = averages.indices.max(by: { averages[$0] < averages[$1] }),
              groups[best].days(calendar: calendar) >= 3,
              groups.indices.contains(where: { $0 != best && groups[$0].days(calendar: calendar) >= 3 }),
              averages.indices.allSatisfy({ $0 == best || averages[best] - averages[$0] >= 60 }) else { return nil }
        return best
    }

    public func isWeeklyBest(_ session: ReadingSession, calendar: Calendar = .current) -> Bool {
        let others = week(of: session.start, calendar: calendar).sessions.filter { $0.id != session.id }
        guard let previous = ReadingPeriod(others).longest else { return false }
        return session.readingSeconds > previous.readingSeconds
    }

    /// La semana (lunes a domingo) que contiene `date`.
    public func week(of date: Date, calendar: Calendar = .current) -> ReadingPeriod {
        var calendar = calendar
        calendar.firstWeekday = 2
        guard let interval = calendar.dateInterval(of: .weekOfYear, for: date) else { return self }
        return between(interval.start, interval.end)
    }
}

/// Un día del diario: su fecha y lo que leíste.
public struct ReadingDay: Identifiable, Sendable {
    public var date: Date
    public var period: ReadingPeriod
    public var id: Date { date }

    public var seconds: TimeInterval { period.readingSeconds }

    public func seconds(in stage: ReadingStage) -> TimeInterval { period.seconds(in: stage) }

    /// Las etapas que dibuja la gráfica, de abajo hacia arriba (sin las interrupciones).
    public static let chartStages: [ReadingStage] = [.skimming, .light, .active, .immersed]

    /// Lo que suman las etapas: puede pasar de `seconds` (las etapas y el tiempo leyendo se guardan por separado).
    public var stagesTotal: TimeInterval { Self.chartStages.reduce(0) { $0 + seconds(in: $1) } }

    /// La parte del alto de la gráfica (0 a 1) que ocupa cada etapa, respecto al día más largo. Las partes
    /// juntas nunca pasan de 1: una barra no sale de su marco aunque las etapas sumen más que `seconds`.
    public func stageShares(most: TimeInterval) -> [(stage: ReadingStage, share: Double)] {
        let denominator = max(most, stagesTotal, 1)
        return Self.chartStages.map { ($0, seconds(in: $0) / denominator) }
    }
}

public extension Array where Element == ReadingDay {
    /// El día que más ocupa en la gráfica: el mayor entre el tiempo leyendo y lo que suman sus etapas.
    var chartMost: TimeInterval { Swift.max(map { Swift.max($0.seconds, $0.stagesTotal) }.max() ?? 0, 1) }
}
