import ArchiveKit
import Foundation

func selfTest() throws {
    let fm = FileManager.default
    let workDir = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let contentDir = workDir.appendingPathComponent("content")
    try fm.createDirectory(at: contentDir.appendingPathComponent("sub"), withIntermediateDirectories: true)
    try "hola mundo".write(to: contentDir.appendingPathComponent("hola.txt"), atomically: true, encoding: .utf8)
    try "anidado".write(to: contentDir.appendingPathComponent("sub/anidado.txt"), atomically: true, encoding: .utf8)

    func run(_ launchPath: String, _ args: [String], cwd: URL) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: launchPath)
        p.arguments = args
        p.currentDirectoryURL = cwd
        try p.run()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else {
            throw NSError(domain: "selftest", code: 1, userInfo: [NSLocalizedDescriptionKey: "\(launchPath) \(args) fallo"])
        }
    }

    func check(_ condition: Bool, _ message: String) throws {
        guard condition else {
            throw NSError(domain: "selftest", code: 2, userInfo: [NSLocalizedDescriptionKey: "FALLO: \(message)"])
        }
        print("OK: \(message)")
    }

    // --- ZIP ---
    let zipPath = workDir.appendingPathComponent("prueba.zip")
    try run("/usr/bin/zip", ["-r", zipPath.path, "hola.txt", "sub"], cwd: contentDir)
    let zipEntries = try ArchiveReader.listEntries(archivePath: zipPath.path)
    let zipFiles = Set(zipEntries.filter { !$0.isDirectory }.map(\.path))
    try check(zipFiles == ["hola.txt", "sub/anidado.txt"], "listar entradas de zip")

    let zipDest = workDir.appendingPathComponent("extracted_zip")
    try ArchiveReader.extract(archivePath: zipPath.path, to: zipDest)
    let zipText = try String(contentsOf: zipDest.appendingPathComponent("hola.txt"), encoding: .utf8)
    try check(zipText == "hola mundo", "extraer contenido de zip")
    let zipNested = try String(contentsOf: zipDest.appendingPathComponent("sub/anidado.txt"), encoding: .utf8)
    try check(zipNested == "anidado", "extraer subcarpetas de zip")

    // --- TAR.GZ ---
    let tarPath = workDir.appendingPathComponent("prueba.tar.gz")
    try run("/usr/bin/tar", ["czf", tarPath.path, "hola.txt"], cwd: contentDir)
    let tarEntries = try ArchiveReader.listEntries(archivePath: tarPath.path)
    try check(tarEntries.contains { $0.path == "hola.txt" }, "listar entradas de tar.gz")

    let tarDest = workDir.appendingPathComponent("extracted_tar")
    try ArchiveReader.extract(archivePath: tarPath.path, to: tarDest)
    let tarText = try String(contentsOf: tarDest.appendingPathComponent("hola.txt"), encoding: .utf8)
    try check(tarText == "hola mundo", "extraer contenido de tar.gz")

    // --- confinamiento del destino ---
    try check(fm.fileExists(atPath: zipDest.appendingPathComponent("hola.txt").path), "archivo extraido dentro del destino")

    try? fm.removeItem(at: workDir)
    print("TODO OK")
}

let args = CommandLine.arguments

if args.contains("--self-test") {
    do {
        try selfTest()
        exit(0)
    } catch {
        print("ERROR: \(error.localizedDescription)")
        exit(1)
    }
} else if let idx = args.firstIndex(of: "--extract"), args.count > idx + 2 {
    let archivePath = args[idx + 1]
    let destination = URL(fileURLWithPath: args[idx + 2])
    do {
        let entries = try ArchiveReader.listEntries(archivePath: archivePath)
        print("Contenido (\(entries.count) entradas):")
        for entry in entries {
            let kind = entry.isDirectory ? "[DIR] " : ""
            print("  \(kind)\(entry.path)  (\(entry.uncompressedSize) bytes)")
        }
        try ArchiveReader.extract(archivePath: archivePath, to: destination) { path, done, total in
            print("[\(done)/\(total)] \(path)")
        }
        print("Extraído en: \(destination.path)")
        exit(0)
    } catch {
        print("ERROR: \(error.localizedDescription)")
        exit(1)
    }
} else {
    DescomprimirApp.main()
}
