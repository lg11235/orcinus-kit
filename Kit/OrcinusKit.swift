// OrcinusKit: the workspace of Orcinus as a view controller another app can show.
// The interface is Objective-C, so the app that uses it needs neither these modules nor this version of Swift.
import CoreModel
import CoreUI
import Domain
import FeaturePreview
import SwiftUI
import Synchronization
import UIKit

extension Bundle {
    /// Where the app's own resources are: this framework, not the app around it.
    static let orcinusKit = Bundle(for: OKHost.self)
}

/// A spool the printer has loaded.
@objc(OKFilament) public final class OKFilament: NSObject, Sendable {
    /// OrcaSlicer's preset, such as "Bambu PLA Matte @BBL P1S 0.4 nozzle", and the colour as "#RRGGBB".
    @objc public let preset: String, colour: String
    @objc public init(preset: String, colour: String) { self.preset = preset; self.colour = colour }
}

@MainActor @Observable final class HostState {
    enum Stage: Equatable { case starting, ready, failed(String) }
    var stage = Stage.starting
    @ObservationIgnored var container: AppContainer?
    @ObservationIgnored let documents = OpenedDocuments()
    @ObservationIgnored let phase = ScenePhaseValue()
    @ObservationIgnored let shortcuts = KeyboardShortcuts(resolve: ResolveShortcutUseCase().callAsFunction)
    @ObservationIgnored var close: () -> Void = {}
}

/// The slicer. There is one for the life of the process, as there is one engine; its plate stays while its view is away.
@MainActor @objc(OKHost) public final class OKHost: NSObject {
    @objc public static let shared = OKHost()

    /// Print was tapped: the sliced plate, as a .gcode.3mf file that is the receiver's to keep or delete.
    @objc public var onPrint: ((URL) -> Void)?
    /// The way back to the app was tapped.
    @objc public var onClose: (() -> Void)?
    /// What went wrong or was left out while preparing, for a log.
    @objc public private(set) var notes: [String] = []

    @objc public let viewController: UIViewController
    private let state = HostState()
    private var preparing: Task<Void, Never>?

    private override init() {
        viewController = UIHostingController(rootView: HostRoot(state: state))
        super.init()
        viewController.modalPresentationStyle = .fullScreen
        state.close = { [weak self] in self?.onClose?() }
        HostBridge.close = { [weak self] in self?.onClose?() }
        HostBridge.print = { [weak self] in self?.onPrint?($0) }
        let phases: [(Notification.Name, ScenePhase)] = [
            (UIApplication.didBecomeActiveNotification, .active), (UIApplication.willResignActiveNotification, .inactive),
            (UIApplication.willEnterForegroundNotification, .inactive), (UIApplication.didEnterBackgroundNotification, .background)]
        for (name, phase) in phases {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [state] _ in MainActor.assumeIsolated { state.phase.value = phase } }
        }
        state.phase.value = switch UIApplication.shared.applicationState { case .active: .active; case .background: .background; default: .inactive }
    }

    /// Sets the printer, its plate and its spools, then loads the files. Call it each time the view is shown.
    /// - printer: a printer preset ("Bambu Lab P1S 0.4 nozzle"); model: its model ("Bambu Lab P1S"); bed: OrcaSlicer's name of the plate ("Textured PEI Plate").
    /// With objects on the plate and no files, everything stays as the person left it.
    @objc public func open(_ files: [URL], printer: String, model: String, bed: String, filaments: [OKFilament]) {
        let before = preparing
        preparing = Task {
            await before?.value
            do {
                let container = try start()
                try await container.hostReady()
                let kept = !container.plateRepository.state.value.objects.isEmpty
                if kept, files.isEmpty { state.stage = .ready; return }
                if kept {
                    // The workspace asks what happens to unsaved work; staying keeps the plate and leaves the files alone.
                    state.stage = .ready
                    guard await container.projectLifecycle.startNewProject() else { return }
                }
                notes = try await container.hostSet(printer: printer, model: model, bed: bed, filaments: filaments)
                state.stage = .ready
                while !container.projectBackup.settled.withLock({ $0 }) { try await Task.sleep(for: .milliseconds(100)) }
                try await container.hostReady()
                // The person took back the plate they had: it stays, as it would with no files.
                if !container.plateRepository.state.value.objects.isEmpty { return }
                if !files.isEmpty { state.documents.value = files.map { container.documentReference(to: $0) } }
                if files.count > 1 { try await container.hostArrange() }
            } catch {
                state.stage = .failed((error as? HostProblem)?.text ?? error.localizedDescription)
            }
        }
    }

    private func start() throws -> AppContainer {
        if let c = state.container { return c }
        guard let orca = Bundle.orcinusKit.resourceURL?.appending(path: "orca/resources/profiles/BBL.json"), FileManager.default.fileExists(atPath: orca.path(percentEncoded: false))
        else { throw HostProblem(text: "The slicer's files are missing from this build.") }
        let c = AppContainer()
        state.container = c
        c.startEngineEarly()
        c.setEngineLanguage(EngineLanguage(catalog: orcaLanguageOf(appLocale()).catalog, calibrationCubeName: CoreUIStrings.calibrationCubeName))
        return c
    }
}

struct HostProblem: Error { let text: String }

/// The workspace once the printer is set, so that OrcaSlicer's setup wizard has nothing to ask.
private struct HostRoot: View {
    let state: HostState

    var body: some View {
        switch state.stage {
        case .ready:
            if let c = state.container { OrcinusRoot(container: c, shortcuts: state.shortcuts, phase: state.phase, documents: state.documents) }
        case .starting: wait { ProgressView().controlSize(.large); Text("Starting OrcaSlicer").foregroundStyle(.secondary) }
        case .failed(let text): wait { Image(systemName: "exclamationmark.triangle").font(.largeTitle); Text(text).multilineTextAlignment(.center) }
        }
    }

    private func wait(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(spacing: 16, content: content).padding(32).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(.systemBackground))
            .overlay(alignment: .topLeading) { Button("Close", action: state.close).padding() }
    }
}

extension AppContainer {
    /// Waits for the engine and for a plate at rest.
    fileprivate func hostReady() async throws {
        let end = ContinuousClock.now + .seconds(120)
        while true {
            let s = plateRepository.state.value
            if s.engine.availability == .unavailable { throw HostProblem(text: s.problem?.detail ?? "The slicer did not start.") }
            if s.presets != nil, !s.busy, !s.objects.contains(where: { $0.placing }) { return }
            // Before a printer is set up there are no profiles to describe a plate with.
            if s.presets?.setupRequired == true, !s.changingPresets { return }
            if ContinuousClock.now > end { throw HostProblem(text: "The slicer did not start in time. Close it and try again.") }
            try await Task.sleep(for: .milliseconds(100))
        }
    }

    /// Gives each of several models opened together its own place, once all are in. A project among them brings its own places, which can lie on another model.
    fileprivate func hostArrange() async throws {
        let end = ContinuousClock.now + .seconds(300)
        var before = 0, calm = 0
        while calm < 15 {   // a question about one of the files may be open for a while
            guard ContinuousClock.now < end else { return }
            try await Task.sleep(for: .milliseconds(200))
            let s = plateRepository.state.value, n = s.objects.count
            calm = n > 1 && n == before && !s.busy && !s.objects.contains(where: { $0.placing }) ? calm + 1 : 0
            before = n
        }
        placePlateObjects(.arrange(PlateManipulation.Arrange(settings: plateRepository.state.value.currentArrangeSettings)))
    }

    fileprivate func hostSet(printer: String, model: String, bed: String, filaments: [OKFilament]) async throws -> [String] {
        var notes: [String] = []
        var presets: Presets { get throws {
            guard let p = plateRepository.state.value.presets else { throw HostProblem(text: "The slicer has no profiles.") }
            return p
        } }
        func names(_ p: Presets) -> Set<String> { Set((p.filaments + p.tabFilaments).map(\.name)) }

        let known = names(try presets)
        if try presets.setupRequired || filaments.contains(where: { !known.contains($0.preset) }) {
            guard case .success(let printers) = await engine.setupPrinters(), printers.models.contains(where: { $0.id == model })
            else { throw HostProblem(text: "The slicer doesn't know the \(model).") }
            let models = [model] + printers.models.filter { !$0.installedNozzles.isEmpty && $0.id != model }.map(\.id)
            guard case .success(let offered) = await engine.setupFilaments(models: models) else { throw HostProblem(text: "The slicer couldn't list its filaments.") }
            let wanted = Set(filaments.map(\.preset))
            let chosen = offered.filaments.filter { $0.selected || wanted.contains($0.name) }.map(\.name)
            var outcome = await applySetup(models, chosen)
            for _ in 0..<50 where outcome == nil {   // nil while the plate is busy
                try await Task.sleep(for: .milliseconds(200))
                outcome = await applySetup(models, chosen)
            }
            if case .failure(let f) = outcome { throw HostProblem(text: f.message) }
            try await hostReady()
        }
        if try presets.setupRequired { throw HostProblem(text: "The slicer couldn't set up the \(model).") }
        if try presets.selection.printer.value != printer {
            selectPreset(.printer(.init(preset: ProfileId(printer))))
            try await hostReady()
            if try presets.selection.printer.value != printer { throw HostProblem(text: "The slicer couldn't select the \(printer).") }
        }
        let offered = names(try presets)
        let spools = filaments.map { f -> (preset: ProfileId, colour: String) in
            if offered.contains(f.preset) { return (ProfileId(f.preset), f.colour) }
            notes.append("No preset \(f.preset)")
            return ((try? presets.selection.filament) ?? ProfileId(f.preset), f.colour)
        }
        if !spools.isEmpty {
            if await !plateFilaments.hostReplace(spools) { notes.append("The spools were not set") }
            try await hostReady()
        }
        selectPreset.selectBedType(bed)   // last: the printer brings its own plate
        try await hostReady()
        let end = try presets
        if end.bedType != bed { notes.append("Plate is \(end.bedType); offered \(end.bedTypes.map(\.value).joined(separator: ", "))") }
        return notes + ["\(end.selection.printer.value) | \(end.selection.process.value) | \(end.bedType) | " + zip(end.selection.allFilaments.map(\.value), end.filamentColors).map { "\($0) \($1)" }.joined(separator: ", ")]
    }
}
