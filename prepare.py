#!/usr/bin/env python3
"""Turns a checkout of Orcinus for iOS into OrcinusKit: python3 -I prepare.py <checkout>

Every change is an exact replacement that must match once, so a newer Orcinus that moved something stops here instead of building wrong."""
import pathlib, re, shutil, sys
here = pathlib.Path(__file__).resolve().parent
root = pathlib.Path(sys.argv[1]).resolve()
app = root / "app/Sources"

def edit(path, *changes):
    p = root / path
    s = p.read_text(encoding="utf-8")
    for old, new in changes:
        if s.count(old) != 1: sys.exit(f"{path}: found {s.count(old)} times, wanted once:\n{old}")
        s = s.replace(old, new)
    p.write_text(s, encoding="utf-8", newline="\n")

def cut(path, start, end):
    p = root / path
    s = p.read_text(encoding="utf-8")
    if s.count(start) != 1 or s.count(end) != 1: sys.exit(f"{path}: can't find the part to cut")
    a, b = s.index(start), s.index(end)
    if a > b: sys.exit(f"{path}: the part to cut is upside down")
    p.write_text(s[:a] + s[b:], encoding="utf-8", newline="\n")

# No telemetry, no printers' network, and the entry point.
shutil.copy(here / "Kit/Telemetry.swift", app / "Telemetry.swift")
shutil.copy(here / "Kit/AppNetwork.swift", app / "di/AppNetwork.swift")
shutil.copy(here / "Kit/OrcinusKit.swift", app / "OrcinusKit.swift")
shutil.copy(here / "Kit/HostBridge.swift", root / "feature/preview/Sources/HostBridge.swift")

# The app object, its delegate and its windows belong to the app around the framework.
cut("app/Sources/OrcinusApplication.swift", "/// The app, as the Android version's OrcinusApplication: it holds the", "/// The phase of a window's scene.\n")
edit("app/Sources/OrcinusApplication.swift", ("(UIApplication.shared as? OrcinusApplication)?.catalog = catalog", "_ = catalog"))
edit("app/Sources/ContinuedWork.swift", ("(UIApplication.shared as? OrcinusApplication)?.catalog ?? .empty", "OrcaCatalog.empty"))

# The entry point arranges the plate.
edit("app/Sources/AppContainer.swift", ("    private let placePlateObjects: PlacePlateObjectsUseCase\n", "    let placePlateObjects: PlacePlateObjectsUseCase\n"))

# The framework's own resources. ContinuedWork needs the app's identifier, so it keeps the main bundle.
for p in ["AppContainer.swift", "Generated/AppStrings.swift", "Generated/SliceNotificationStrings.swift"]:
    f = app / p
    s = f.read_text(encoding="utf-8")
    if "Bundle.main" not in s: sys.exit(f"{p}: no Bundle.main")
    f.write_text(s.replace("Bundle.main", "Bundle.orcinusKit"), encoding="utf-8", newline="\n")
container = "app/Sources/AppContainer.swift"
edit(container, ("OrcaAssets.directories()", "OrcaAssets.directories(bundle: .orcinusKit)"),
     *[(f"    private let {n}: ", f"    let {n}: ") for n in ["engine", "selectPreset", "applySetup", "plateFilaments"]],
     ("    private let plateRepository = ", "    let plateRepository = "))

# Home leads back to the app; its Device tab and pages of other printers' hosts are left out.
edit("app/Sources/ui/Workspace.swift",
     ("    case project\n}\n", "    case project\n\n    /// Without the Device tab: the app around OrcinusKit has the printer.\n    static let allCases: [WorkspaceTab] = [.home, .prepare, .preview, .project]\n}\n"),
     ("Self.launchTab ?? .home", "Self.launchTab ?? .prepare"),
     ('            OrcaTab("", icon: .tabHomeActive, description: catalog.translate("Home")),\n', '            OrcaTab("", icon: .tabHomeActive, description: "Back to the app"),\n'),
     ("            // MainFrame::show_device(): the Device tab, after the preview.\n            OrcaTab(catalog.translate(\"Device\"), icon: .tabMonitorActive),\n", ""),
     ("            SpeedDialTab(id: tabHome, title: \"\"),\n", ""),
     ("            SpeedDialTab(id: tabMonitor, title: deviceTitle, titleEn: SpeedDialAction.alias(\"Device\", deviceTitle)),\n", ""),
     ("        let deviceTitle = catalog.translate(\"Device\")\n        return [", "        return ["),
     ("        let destination = WorkspaceTab.allCases[index]\n", "        let destination = WorkspaceTab.allCases[index]\n        if destination == .home { HostBridge.close(); return }\n"))

# Print hands the sliced plate to the app instead of asking for a printer's address.
edit("feature/preview/Sources/PreviewScreen.swift",
     ("""    private func openSending() {
        rememberLocalNetworkAccess { denied in
            localNetworkDenied = denied
            sending = true
        }()
    }
""", """    private func openSending() {
        guard !handingOver, let url = HostBridge.newFile(slicedExport.name()) else { return }
        handingOver = true
        Task { @MainActor in
            defer { handingOver = false }
            if await slicedExport.export(documentReference(url)) { HostBridge.print(url) }
        }
    }
"""),
     ("    @State private var sending = false\n", "    @State private var sending = false\n    @State private var handingOver = false\n"),
     ("""                CoreUIStrings.printerHostSend,
                onClick: {
                    sendingAll = false
                    send()
                },
                enabled: printPlateEnabled
""", """                "Print",
                onClick: {
                    sendingAll = false
                    send()
                },
                enabled: slicedFileReady && !handingOver
"""))

# The plate's filaments become the printer's spools, in their order.
f = root / "domain/Sources/plate/PlateUseCases/PlateFilamentsUseCase.swift"
s = f.read_text(encoding="utf-8")
if s.count("    private func launchChanges(") != 1 or s.count("    private func runChanges(") != 1: sys.exit("PlateFilamentsUseCase has changed")
f.write_text(s + """
// OrcinusKit
extension PlateFilamentsUseCase {
    /// The plate gets these filaments and no others; false when the engine refused one.
    public func hostReplace(_ wanted: [(preset: ProfileId, colour: String)]) async -> Bool {
        guard !wanted.isEmpty, let state = Optional(repository.state.value), let now = state.profiles?.allFilaments else { return false }
        let colours = state.presets?.filamentColors ?? []
        var changes: [Change] = []
        for (i, w) in wanted.enumerated() {
            if i >= now.count { changes.append(addition(w.colour, w.preset.value)); continue }
            if now[i] != w.preset { changes.append(Change(flush: .filamentChanged, index: i) { await self.presetManager.selectFilament(index: i, name: w.preset) }) }
            if !colours.indices.contains(i) || colours[i].caseInsensitiveCompare(w.colour) != .orderedSame || now[i] != w.preset {
                changes.append(Change(flush: .colorChanged, index: i) { await self.presetManager.setFilamentColor(index: i, colors: [w.colour], gradient: false) })
            }
        }
        for i in stride(from: now.count - 1, through: wanted.count, by: -1) { changes.append(removal(i, -1)) }
        if changes.isEmpty { return true }
        repository.update { $0.changingPresets = true; $0.problem = nil }
        return await runChanges(changes)
    }
}
""", encoding="utf-8", newline="\n")
if "import Foundation" not in s: edit(str(f.relative_to(root)), ("import CoreConcurrency\nimport CoreModel\n", "import CoreConcurrency\nimport CoreModel\nimport Foundation\n"))

# The files an app hands over wait for the answer about a plate that was never saved.
edit("domain/Sources/plate/ProjectBackup.swift",
     ("    private let answer = PromptSlot<Bool>()\n", "    private let answer = PromptSlot<Bool>()\n    /// OrcinusKit: whether that is settled, or was never asked.\n    public let settled = Mutex<Bool>(false)\n"),
     ("            await offerRestore()\n", "            await offerRestore()\n            settled.withLock { $0 = true }\n"))

# Bambu Lab's printers, the filament library and the custom printer's templates; English.
edit("scripts/copy-orca-resources.py", ("                files.add(os.path.relpath(os.path.join(current, name), resources))\n", """                relative = os.path.relpath(os.path.join(current, name), resources)
                parts = relative.split(os.sep)
                if parts[0] == "profiles" and len(parts) > 1:
                    vendor = parts[1][:-5] if parts[1].endswith(".json") else parts[1]
                    known = os.path.isdir(os.path.join(resources, "profiles", vendor))
                    if known and vendor not in ("BBL", "OrcaFilamentLibrary", "Custom"): continue
                if parts[0] == "web": continue
                files.add(relative)
"""))

# Expressions Xcode 26.6 gives up on.
edit("feature/project/Sources/ProjectScreen.swift",
     ("        let groups = [\n            (catalog.translate(\"BOM\")", "        let groups: [(String, [AuxiliaryFile])] = [\n            (catalog.translate(\"BOM\")"),
     ("""        Text(catalog.translate("Accessories") + " (" + String(groups.reduce(0) { $0 + $1.1.count }) + ")")
""", """        let total: Int = groups.reduce(0) { (sum: Int, group: (String, [AuxiliaryFile])) -> Int in sum + group.1.count }
        let heading: String = "\\(catalog.translate("Accessories")) (\\(total))"
        Text(heading)
"""),
     ("            Text(title + \" (\" + String(files.count) + \")\")", "            Text(verbatim: \"\\(title) (\\(files.count))\")"))

# The project and the framework's interface.
shutil.copy(here / "project.yml", root / "project.yml")
(root / "Kit/Host").mkdir(parents=True, exist_ok=True)
shutil.copy(here / "Kit/OrcinusKit.h", root / "Kit/OrcinusKit.h")
shutil.copy(here / "Host/Framework-Info.plist", root / "Kit/Host/Framework-Info.plist")
print("OrcinusKit is ready to generate")
