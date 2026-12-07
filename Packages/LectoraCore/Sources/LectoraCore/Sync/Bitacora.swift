import Foundation
import os

/// La bitácora de Gabinete (Consola.app, subsistema «Gabinete»). Lo que falla y no te digo en
/// pantalla (un archivo dañado que aparté, un movimiento que no se hizo) queda aquí: nada se
/// pierde en silencio.
public enum Bitacora {
    public static let archivos = Logger(subsystem: "Gabinete", category: "archivos")
    public static let lector = Logger(subsystem: "Gabinete", category: "lector")
}
