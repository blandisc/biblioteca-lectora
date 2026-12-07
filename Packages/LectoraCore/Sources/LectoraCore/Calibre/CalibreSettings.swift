import Foundation

/// Dónde guarda Calibre su biblioteca en esta computadora: lo dice su archivo de ajustes
/// (`~/Library/Preferences/calibre/global.py.json`, campo `library_path`). Vive aquí y no en una
/// pantalla (P3, 7 dic 2026): leer archivos es cosa de los datos, y así se prueba.
public enum CalibreSettings {
    /// El archivo de ajustes de Calibre dentro de la carpeta personal.
    public static func settingsFile(home: URL) -> URL {
        home.appendingPathComponent("Library/Preferences/calibre/global.py.json")
    }

    /// La carpeta de la biblioteca de Calibre, o `nil` si no hay ajustes o no la dicen.
    public static func libraryFolder(settings: URL) -> URL? {
        guard let data = try? Data(contentsOf: settings),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let path = json["library_path"] as? String, !path.isEmpty else { return nil }
        return URL(fileURLWithPath: path, isDirectory: true)
    }
}
