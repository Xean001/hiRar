import ArchiveKit
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @ObservedObject var model: AppModel
    @State private var isDropTargeted = false

    var body: some View {
        Group {
            if model.archiveURL == nil {
                emptyState
            } else {
                archiveView
            }
        }
        .frame(minWidth: 640, minHeight: 420)
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            handleDrop(providers)
        }
        .overlay {
            if isDropTargeted {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(Color.accentColor, lineWidth: 3)
                    .background(Color.accentColor.opacity(0.08))
                    .padding(6)
                    .allowsHitTesting(false)
            }
        }
        .sheet(isPresented: $model.askingPassword) { passwordSheet }
        .alert("Error", isPresented: .init(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("Aceptar", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
        .navigationTitle(model.archiveName)
    }

    // MARK: - Empty state

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "archivebox")
                .font(.system(size: 64))
                .foregroundStyle(.secondary)
            Text("Arrastra aquí un archivo RAR, ZIP, 7z o TAR")
                .font(.title3)
                .foregroundStyle(.secondary)
            Button("Abrir archivo…") { openPanel() }
                .keyboardShortcut("o")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Archive content

    private var archiveView: some View {
        VStack(spacing: 0) {
            Table(model.entries, selection: $model.selection) {
                TableColumn("Nombre") { entry in
                    HStack(spacing: 6) {
                        Image(systemName: entry.isDirectory ? "folder.fill" : iconName(for: entry.path))
                            .foregroundStyle(entry.isDirectory ? Color.accentColor : .secondary)
                        Text(entry.path)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                TableColumn("Tamaño") { entry in
                    Text(entry.isDirectory ? "—" : Format.size(entry.uncompressedSize))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .width(min: 70, ideal: 90, max: 120)
                TableColumn("Modificado") { entry in
                    Text(Format.date.string(from: entry.modified))
                        .foregroundStyle(.secondary)
                }
                .width(min: 120, ideal: 150, max: 200)
            }

            Divider()
            statusBar
        }
        .toolbar {
            ToolbarItemGroup {
                Button {
                    openPanel()
                } label: {
                    Label("Abrir", systemImage: "folder")
                }
                .help("Abrir otro archivo comprimido")

                Button {
                    model.extractSelection()
                } label: {
                    Label("Extraer selección", systemImage: "square.and.arrow.down")
                }
                .disabled(model.selection.isEmpty || model.isWorking)
                .help("Extraer solo los elementos seleccionados")

                Button {
                    model.extractAll()
                } label: {
                    Label("Extraer todo", systemImage: "square.and.arrow.down.on.square")
                }
                .disabled(model.isWorking)
                .help("Extraer todo el contenido")
            }
        }
    }

    private var statusBar: some View {
        HStack(spacing: 12) {
            if model.isWorking {
                ProgressView(value: model.progressFraction)
                    .frame(width: 160)
                Text(model.progressText)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .foregroundStyle(.secondary)
            } else if let dest = model.finishedDestination {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text("Extraído en \(dest.path)")
                    .lineLimit(1)
                    .truncationMode(.middle)
            } else {
                Text("\(model.entries.count) elementos · \(Format.size(model.totalUncompressedSize))")
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .font(.callout)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }

    // MARK: - Password sheet

    private var passwordSheet: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.fill")
                .font(.system(size: 32))
                .foregroundStyle(.orange)
            Text("Este archivo está protegido con contraseña")
                .font(.headline)
            SecureField("Contraseña", text: $model.password)
                .textFieldStyle(.roundedBorder)
                .frame(width: 240)
                .onSubmit { model.submitPassword() }
            HStack {
                Button("Cancelar", role: .cancel) { model.cancelPassword() }
                Button("Aceptar") { model.submitPassword() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(model.password.isEmpty)
            }
        }
        .padding(24)
    }

    // MARK: - Helpers

    private func openPanel() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.begin { response in
            if response == .OK, let url = panel.url {
                model.open(url: url)
            }
        }
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }
        _ = provider.loadObject(ofClass: URL.self) { url, _ in
            guard let url else { return }
            Task { @MainActor in
                model.open(url: url)
            }
        }
        return true
    }

    private func iconName(for path: String) -> String {
        switch (path as NSString).pathExtension.lowercased() {
        case "jpg", "jpeg", "png", "gif", "heic", "webp", "bmp": return "photo"
        case "mp4", "mov", "avi", "mkv": return "film"
        case "mp3", "wav", "flac", "aac", "m4a": return "music.note"
        case "pdf": return "doc.richtext"
        case "txt", "md", "rtf": return "doc.text"
        case "stl", "obj", "fbx", "3mf": return "cube"
        case "zip", "rar", "7z", "gz", "xz", "bz2", "tar": return "archivebox"
        case "exe", "app", "dmg", "pkg": return "gearshape"
        default: return "doc"
        }
    }
}
