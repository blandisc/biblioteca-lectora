import SwiftUI
import LectoraCore
@main struct Sonda: App {
    var report = ""
    init() {
        let root = URL.documentsDirectory
        do {
            let folder = NoteFolder(url: root)
            guard let base = folder.all().first(where: { $0.fileName == "Viaje" }) else { throw CocoaError(.fileReadUnknown) }
            let chunks = Slit.chunks(base.text, unit: .phrase)
            let index = Slit.startIndex(atOffset: 13, in: chunks, selection: true)
            let log = ChangeLog(directory: root.appendingPathComponent("registro"), deviceID: "iphone")
            let incoming = try log.readAll().changes
            guard let first = incoming.first, first.value == .string("pdf:17") else { throw CocoaError(.fileReadCorruptFile) }
            let ch = Change(hlc: HLC(wallMillis: 2, counter: 0, node: "iphone"), entity: .progress, entityID: first.entityID, field: "cfi", value: .string("comic:36:2"))
            try log.append([ch])
            report = "iPhone · " + chunks[index].text
            try folder.save(text: base.text + "\n" + report, fileName: base.fileName)
        } catch { report = error.localizedDescription }
    }
    var body: some Scene { WindowGroup { Text(report) } }
}
