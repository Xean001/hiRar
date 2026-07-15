import ArchiveKit
import Foundation
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    @Published var archiveURL: URL?
    @Published var entries: [ArchiveEntry] = []
    @Published var selection = Set<String>()
    @Published var isWorking = false
    @Published var progressText = ""
    @Published var progressFraction: Double = 0
    @Published var errorMessage: String?
    @Published var askingPassword = false
    @Published var password = ""
    @Published var finishedDestination: URL?

    private var pendingAction: PendingAction?

    private enum PendingAction {
        case list
        case extract(destination: URL, onlyPaths: Set<String>?)
    }

    var archiveName: String {
        archiveURL?.lastPathComponent ?? "hiRar"
    }

    var totalUncompressedSize: Int64 {
        entries.reduce(0) { $0 + $1.uncompressedSize }
    }

    // MARK: - Open / list

    func open(url: URL) {
        archiveURL = url
        entries = []
        selection = []
        errorMessage = nil
        finishedDestination = nil
        pendingAction = .list
        runPendingAction()
    }

    // MARK: - Extract

    func extractAll() {
        guard let archiveURL else { return }
        let defaultDest = archiveURL
            .deletingPathExtension()
        chooseDestination(suggested: defaultDest) { [weak self] dest in
            guard let self, let dest else { return }
            self.pendingAction = .extract(destination: dest, onlyPaths: nil)
            self.runPendingAction()
        }
    }

    func extractSelection() {
        guard archiveURL != nil, !selection.isEmpty else { return }
        chooseDestination(suggested: nil) { [weak self] dest in
            guard let self, let dest else { return }
            self.pendingAction = .extract(destination: dest, onlyPaths: self.selection)
            self.runPendingAction()
        }
    }

    func submitPassword() {
        askingPassword = false
        runPendingAction()
    }

    func cancelPassword() {
        askingPassword = false
        password = ""
        pendingAction = nil
        isWorking = false
    }

    // MARK: - Internals

    private func chooseDestination(suggested: URL?, completion: @escaping (URL?) -> Void) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = "Extraer aquí"
        panel.message = "Elige la carpeta donde se extraerá el contenido"
        if let suggested {
            panel.directoryURL = suggested.deletingLastPathComponent()
        }
        panel.begin { response in
            guard response == .OK, let base = panel.url else {
                completion(nil)
                return
            }
            if let suggested {
                completion(base.appendingPathComponent(suggested.lastPathComponent))
            } else {
                completion(base)
            }
        }
    }

    private func runPendingAction() {
        guard let action = pendingAction, let archiveURL else { return }
        let path = archiveURL.path
        let pass = password.isEmpty ? nil : password

        isWorking = true
        errorMessage = nil
        progressFraction = 0
        progressText = "Leyendo \(archiveURL.lastPathComponent)…"

        Task.detached { [weak self] in
            do {
                switch action {
                case .list:
                    let result = try ArchiveReader.listEntries(archivePath: path, password: pass)
                    await self?.finishListing(result)
                case .extract(let destination, let onlyPaths):
                    try ArchiveReader.extract(
                        archivePath: path,
                        to: destination,
                        password: pass,
                        onlyPaths: onlyPaths
                    ) { entryPath, done, total in
                        let fraction = total > 0 ? Double(done) / Double(total) : 0
                        Task { @MainActor in
                            self?.progressText = entryPath
                            self?.progressFraction = fraction
                        }
                    }
                    await self?.finishExtraction(destination: destination)
                }
            } catch {
                await self?.handleFailure(error)
            }
        }
    }

    private func finishListing(_ result: [ArchiveEntry]) {
        entries = result.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
        isWorking = false
        pendingAction = nil
    }

    private func finishExtraction(destination: URL) {
        isWorking = false
        pendingAction = nil
        finishedDestination = destination
        NSWorkspace.shared.activateFileViewerSelecting([destination])
    }

    private func handleFailure(_ error: Error) {
        isWorking = false
        if let archiveError = error as? ArchiveError {
            switch archiveError {
            case .passwordRequired, .wrongPassword:
                if case .wrongPassword = archiveError { password = "" }
                askingPassword = true
                return
            default:
                break
            }
        }
        errorMessage = error.localizedDescription
        pendingAction = nil
    }
}

// MARK: - Formatting helpers

enum Format {
    static func size(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    static let date: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()
}
