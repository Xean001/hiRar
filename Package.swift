// swift-tools-version:5.9
import PackageDescription

let archivePrefix = "/opt/homebrew/opt/libarchive"

let package = Package(
    name: "Descomprimir",
    platforms: [.macOS(.v13)],
    targets: [
        .systemLibrary(
            name: "CArchive"
        ),
        .target(
            name: "ArchiveKit",
            dependencies: ["CArchive"],
            linkerSettings: [
                .unsafeFlags([
                    "-L\(archivePrefix)/lib",
                    "-Xlinker", "-rpath", "-Xlinker", "\(archivePrefix)/lib"
                ])
            ]
        ),
        .executableTarget(
            name: "Descomprimir",
            dependencies: ["ArchiveKit"]
        )
    ]
)
