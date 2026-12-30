// OrcinusKit: how the pages reach the app they sit in. In FeaturePreview, the lowest module that needs it.
import Foundation

@MainActor public enum HostBridge {
    public static var print: (URL) -> Void = { _ in }
    public static var close: () -> Void = {}

    /// An empty file of its own folder, which the export writes over.
    static func newFile(_ name: String) -> URL? {
        let folder = FileManager.default.temporaryDirectory.appending(path: "orcinus-print/\(UUID().uuidString)", directoryHint: .isDirectory)
        let file = folder.appending(path: name.replacingOccurrences(of: "/", with: "-"))
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data().write(to: file)
        } catch { return nil }
        return file
    }
}
