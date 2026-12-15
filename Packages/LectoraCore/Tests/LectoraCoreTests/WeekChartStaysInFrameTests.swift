import Foundation
import XCTest
@testable import LectoraCore

/// Regla: una barra de «Esta semana» nunca sale de su marco, aunque las etapas sumen más que el tiempo
/// leyendo (8 dic 2026: la gráfica se desbordaba hacia arriba en el iPhone vertical).
final class WeekChartStaysInFrameTests: XCTestCase {
    private func day(reading: TimeInterval, stages: [(ReadingStage, TimeInterval)]) -> ReadingDay {
        let start = Date(timeIntervalSince1970: 1_000_000)
        var cursor = start
        let segments = stages.map { stage, seconds -> StageSegment in
            defer { cursor = cursor.addingTimeInterval(seconds) }
            return StageSegment(start: cursor, end: cursor.addingTimeInterval(seconds), stage: stage)
        }
        let session = ReadingSession(id: UUID(), bookID: UUID(), device: "iphone", start: start, end: cursor,
                                     words: 100, readingSeconds: reading, fromFraction: 0, toFraction: 0.1,
                                     segments: segments, longestStreak: reading)
        return ReadingDay(date: start, period: ReadingPeriod([session]))
    }

    func testStagesNeverExceedTheFrame() {
        // Etapas que suman 1200 s con solo 600 s «leyendo»: antes la barra medía el doble del marco.
        let days = [day(reading: 600, stages: [(.light, 600), (.active, 600)]),
                    day(reading: 300, stages: [(.skimming, 100), (.immersed, 100)])]
        let most = days.chartMost
        for day in days {
            let total = day.stageShares(most: most).reduce(0) { $0 + $1.share }
            XCTAssertLessThanOrEqual(total, 1 + 1e-9, "La barra no pasa de su marco")
        }
    }

    func testLongestDayFillsTheFrameExactly() {
        let days = [day(reading: 600, stages: [(.light, 300), (.active, 300)])]
        XCTAssertEqual(days[0].stageShares(most: days.chartMost).reduce(0) { $0 + $1.share }, 1, accuracy: 1e-9)
    }

    func testViewClipsItsBars() {
        let text = DesignRulesTests.piece("WeekBars")
        XCTAssertTrue(text.contains("stageShares(most: most)"), "La altura sale de las partes ya topadas")
        XCTAssertTrue(text.contains(".clipped()"), "Y la gráfica recorta lo que se pase")
    }
}

/// Regla: una portada que no se pudo leer una vez no se queda tipográfica para siempre.
final class CoverRetriesUnreadableTests: XCTestCase {
    func testUnreadableCoverIsRetriedAndForgotten() {
        let text = DesignRulesTests.sources("App/Shared").first { $0.path.hasSuffix("/CoverView.swift") }?.text ?? ""
        XCTAssertTrue(text.contains(".onDisappear { loaded = nil; unreadable = nil; fromCloud = false }"), "Ilegible se suelta al salir de la pantalla")
        XCTAssertTrue(text.contains("Self.retryAfter"), "Y se reintenta una vez antes de darla por ilegible")
    }
}
