import Foundation

public enum ArchiveError: LocalizedError {
    case cannotCreateReader
    case cannotCreateWriter
    case cannotOpen(String)
    case readFailed(String)
    case writeFailed(String)
    case passwordRequired
    case wrongPassword
    case unsupportedFormat(String)

    public var errorDescription: String? {
        switch self {
        case .cannotCreateReader:
            return "No se pudo inicializar el lector de archivos comprimidos."
        case .cannotCreateWriter:
            return "No se pudo inicializar el extractor de disco."
        case .cannotOpen(let message):
            return "No se pudo abrir el archivo: \(message)"
        case .readFailed(let message):
            return "Error al leer el contenido: \(message)"
        case .writeFailed(let message):
            return "Error al escribir en disco: \(message)"
        case .passwordRequired:
            return "Este archivo está protegido con contraseña."
        case .wrongPassword:
            return "La contraseña introducida es incorrecta."
        case .unsupportedFormat(let message):
            return "Formato no compatible: \(message)"
        }
    }
}
