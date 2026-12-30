import AppKit
import UniformTypeIdentifiers

/// Centralizes versioned native file-panel filtering without changing accepted extensions.
enum HUDFileTypes {
    static func configure(_ panel: NSSavePanel, extensions: [String]?) {
        if #available(macOS 11.0, *) {
            panel.allowedContentTypes = extensions?.compactMap { UTType(filenameExtension: $0) } ?? []
        } else {
            configureLegacy(panel, extensions: extensions)
        }
    }

    @available(macOS, introduced: 10.15, deprecated: 11.0)
    private static func configureLegacy(_ panel: NSSavePanel, extensions: [String]?) {
        panel.allowedFileTypes = extensions
    }
}
