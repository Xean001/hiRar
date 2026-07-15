import CArchive
import Foundation

public enum ArchiveReader {

    private static let blockSize = 1 << 16

    // libarchive converts entry names using the C locale charset, which is
    // ASCII by default — force UTF-8 once so accented names survive.
    private static let localeSetup: Void = {
        setlocale(LC_ALL, "en_US.UTF-8")
    }()

    // Raw file-type bits from archive_entry.h (avoids relying on macro import).
    private static let modeIFDir: mode_t = 0o040000
    private static let modeIFLnk: mode_t = 0o120000

    // MARK: - Listing

    public static func listEntries(archivePath: String, password: String? = nil) throws -> [ArchiveEntry] {
        _ = localeSetup
        guard let a = archive_read_new() else { throw ArchiveError.cannotCreateReader }
        defer { archive_read_free(a) }

        archive_read_support_filter_all(a)
        archive_read_support_format_all(a)

        if let password, !password.isEmpty {
            _ = password.withCString { archive_read_add_passphrase(a, $0) }
        }

        let openResult = archivePath.withCString { archive_read_open_filename(a, $0, blockSize) }
        guard openResult == ARCHIVE_OK else {
            throw classify(error: lastError(a), passwordProvided: password?.isEmpty == false)
        }

        var results: [ArchiveEntry] = []
        while true {
            var entryPtr: OpaquePointer?
            let headerResult = archive_read_next_header(a, &entryPtr)
            if headerResult == ARCHIVE_EOF { break }
            if headerResult == ARCHIVE_FATAL {
                throw classify(error: lastError(a), passwordProvided: password?.isEmpty == false)
            }
            guard let entry = entryPtr else { break }

            let path = entry.pathnameString ?? "?"
            let filetype = archive_entry_filetype(entry)
            let isDir = filetype == modeIFDir
            let isLink = filetype == modeIFLnk
            let size = archive_entry_size(entry)
            let mtime = archive_entry_mtime(entry)

            results.append(ArchiveEntry(
                path: path,
                uncompressedSize: Int64(size),
                isDirectory: isDir,
                isSymlink: isLink,
                modified: Date(timeIntervalSince1970: TimeInterval(mtime))
            ))

            archive_read_data_skip(a)
        }
        archive_read_close(a)
        return results
    }

    // MARK: - Extraction

    /// Extracts the archive into `destinationDirectory`.
    /// - Parameter onlyPaths: if provided, only entries whose path is in this set are extracted.
    public static func extract(
        archivePath: String,
        to destinationDirectory: URL,
        password: String? = nil,
        onlyPaths: Set<String>? = nil,
        onProgress: ((_ path: String, _ completed: Int, _ total: Int) -> Void)? = nil
    ) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: destinationDirectory, withIntermediateDirectories: true)

        // Pre-count for progress reporting.
        let total: Int
        if let onlyPaths {
            total = onlyPaths.count
        } else {
            total = (try? listEntries(archivePath: archivePath, password: password).count) ?? 0
        }

        _ = localeSetup
        guard let a = archive_read_new() else { throw ArchiveError.cannotCreateReader }
        defer { archive_read_free(a) }
        archive_read_support_filter_all(a)
        archive_read_support_format_all(a)
        if let password, !password.isEmpty {
            _ = password.withCString { archive_read_add_passphrase(a, $0) }
        }

        let openResult = archivePath.withCString { archive_read_open_filename(a, $0, blockSize) }
        guard openResult == ARCHIVE_OK else {
            throw classify(error: lastError(a), passwordProvided: password?.isEmpty == false)
        }

        guard let ext = archive_write_disk_new() else { throw ArchiveError.cannotCreateWriter }
        defer { archive_write_free(ext) }

        // Destination paths are rebuilt here as absolute paths after sanitize(),
        // so NOABSOLUTEPATHS must not be set — it would reject every entry.
        let flags: Int32 = ARCHIVE_EXTRACT_TIME | ARCHIVE_EXTRACT_PERM | ARCHIVE_EXTRACT_ACL
            | ARCHIVE_EXTRACT_FFLAGS | ARCHIVE_EXTRACT_SECURE_SYMLINKS
        archive_write_disk_set_options(ext, flags)
        archive_write_disk_set_standard_lookup(ext)

        var completed = 0
        // SECURE_SYMLINKS refuses to write through any symlink in the path, and
        // macOS temp dirs live under /var -> /private/var. Foundation's
        // resolvingSymlinksInPath strips /private, so use POSIX realpath.
        let destPath = destinationDirectory.path.withCString { cstr -> String in
            guard let resolved = realpath(cstr, nil) else { return destinationDirectory.path }
            defer { free(resolved) }
            return String(cString: resolved)
        }

        while true {
            var entryPtr: OpaquePointer?
            let headerResult = archive_read_next_header(a, &entryPtr)
            if headerResult == ARCHIVE_EOF { break }
            if headerResult == ARCHIVE_FATAL {
                throw classify(error: lastError(a), passwordProvided: password?.isEmpty == false)
            }
            guard let entry = entryPtr else { break }

            let originalPath = entry.pathnameString ?? ""
            let safeRelative = sanitize(relativePath: originalPath)

            if safeRelative.isEmpty {
                // Unrecoverable or empty entry name — skip it rather than
                // clobbering the destination directory itself.
                archive_read_data_skip(a)
                continue
            }
            if let onlyPaths, !onlyPaths.contains(originalPath) {
                archive_read_data_skip(a)
                continue
            }

            let fullDestination = (destPath as NSString).appendingPathComponent(safeRelative)
            fullDestination.withCString { archive_entry_set_pathname(entry, $0) }

            if let hardlink = archive_entry_hardlink(entry) {
                let safeHardlink = sanitize(relativePath: String(cString: hardlink))
                let fullHardlink = (destPath as NSString).appendingPathComponent(safeHardlink)
                fullHardlink.withCString { archive_entry_set_hardlink(entry, $0) }
            }

            completed += 1
            onProgress?(originalPath, completed, total)

            let writeHeaderResult = archive_write_header(ext, entry)
            if writeHeaderResult == ARCHIVE_FATAL {
                throw ArchiveError.writeFailed(lastError(ext))
            }
            if writeHeaderResult >= ARCHIVE_OK, archive_entry_size(entry) > 0 {
                try copyEntryData(from: a, to: ext)
            }

            let finishResult = archive_write_finish_entry(ext)
            if finishResult < ARCHIVE_OK {
                throw ArchiveError.writeFailed(lastError(ext))
            }
        }

        archive_read_close(a)
        archive_write_close(ext)
    }

    // MARK: - Helpers

    private static func copyEntryData(from reader: OpaquePointer, to writer: OpaquePointer) throws {
        while true {
            var buffer: UnsafeRawPointer?
            var size = 0
            var offset: Int64 = 0
            let readResult = archive_read_data_block(reader, &buffer, &size, &offset)
            if readResult == ARCHIVE_EOF { break }
            if readResult < ARCHIVE_OK {
                throw ArchiveError.readFailed(lastError(reader))
            }
            let written = archive_write_data_block(writer, buffer, size, offset)
            if written < 0 {
                throw ArchiveError.writeFailed(lastError(writer))
            }
        }
    }

    private static func sanitize(relativePath: String) -> String {
        let components = relativePath
            .split(separator: "/")
            .map(String.init)
            .filter { $0 != ".." && $0 != "." && !$0.isEmpty }
        return components.joined(separator: "/")
    }

    private static func lastError(_ a: OpaquePointer?) -> String {
        guard let a, let cstr = archive_error_string(a) else { return "Error desconocido" }
        return String(cString: cstr)
    }

    private static func classify(error: String, passwordProvided: Bool) -> ArchiveError {
        let lowered = error.lowercased()
        if lowered.contains("passphrase") || lowered.contains("password") {
            return passwordProvided ? .wrongPassword : .passwordRequired
        }
        return .cannotOpen(error)
    }
}

private extension OpaquePointer {
    /// Entry names in Windows-made archives may not convert to the C locale
    /// charset, making archive_entry_pathname() return NULL — try the UTF-8
    /// and wide-char variants before giving up.
    var pathnameString: String? {
        if let utf8 = archive_entry_pathname_utf8(self) {
            return String(cString: utf8)
        }
        if let cstr = archive_entry_pathname(self) {
            return String(cString: cstr)
        }
        if let wide = archive_entry_pathname_w(self) {
            var result = ""
            var cursor = wide
            while cursor.pointee != 0 {
                if let scalar = Unicode.Scalar(UInt32(cursor.pointee)) {
                    result.unicodeScalars.append(scalar)
                }
                cursor += 1
            }
            return result.isEmpty ? nil : result
        }
        return nil
    }
}
