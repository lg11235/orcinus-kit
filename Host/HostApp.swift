import OrcinusKit
import SwiftUI

/// Opens a model in the slicer the way an app would, and keeps what Print hands over in Documents.
@main struct HostApp: App {
    @State private var printed = ""

    var body: some Scene {
        WindowGroup {
            VStack(spacing: 20) {
                Button("Open cube") { open(["cube20.stl"]) }
                Button("Open table") { open(["table.stl"]) }
                Button("Open several") { open(["cube20.stl", "cube20.stl", "table.stl", "two.3mf"]) }
                Button("Open two colors") { open(["two.3mf"]) }
                Button("Open cube with generic spools") { open(["cube20.stl"], generic: true) }
                Button("Back to the plate") { open([]) }
                Text(printed).accessibilityIdentifier("printed")
            }
        }
    }

    private func open(_ models: [String], generic: Bool = false) {
        let host = OKHost.shared
        let window = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
        host.onClose = { host.viewController.dismiss(animated: true); printed = host.notes.joined(separator: "\n") }
        host.onPrint = { url in
            let copy = URL.documentsDirectory.appending(path: url.lastPathComponent)
            try? FileManager.default.removeItem(at: copy)
            do { try FileManager.default.copyItem(at: url, to: copy); printed = "Printed \(url.lastPathComponent)\n" + host.notes.joined(separator: "\n") } catch { printed = "\(error)" }
            host.viewController.dismiss(animated: true)
        }
        host.open(models.compactMap { Bundle.main.url(forResource: $0, withExtension: nil) }, printer: "Bambu Lab P1S 0.4 nozzle", model: "Bambu Lab P1S", bed: "Textured PEI Plate", filaments: generic ? [
            OKFilament(preset: "Generic PETG", colour: "#000000"), OKFilament(preset: "Generic PLA", colour: "#FFFFFF"), OKFilament(preset: "Generic PLA", colour: "#101010")] : [
            OKFilament(preset: "Bambu PLA Matte @BBL P1S 0.4 nozzle", colour: "#1A1A1A"),
            OKFilament(preset: "Bambu PLA Basic @BBL P1S 0.4 nozzle", colour: "#F2F2F2"),
            OKFilament(preset: "Bambu PETG HF @BBL P1S 0.4 nozzle", colour: "#2F6FB0")])
        window?.rootViewController?.present(host.viewController, animated: true)
    }
}
