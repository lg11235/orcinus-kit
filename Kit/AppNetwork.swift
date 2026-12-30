// Orcinus's di/AppNetwork.swift talks to printers, print clouds and OrcaSlicer's profile server.
// OrcinusKit goes online for none of them: the app it sits in prints. These answer that nothing is there.
import CoreModel
import Domain
import Foundation

private let off = "Not available here"

struct AppGcodeSender: GcodeSender {
    init(files: URL, networkWork: NetworkWork) {}
    func send(printer: PhysicalPrinter, gcode: OutputPath, startPrint: Bool, options: PrintOptions, onProgress: @escaping @Sendable (Float) -> Void) async -> PrintHostUploadOutcome { .failure(.init(message: off)) }
    func slots(printer: PhysicalPrinter) async -> PrinterSlotsOutcome { .failure(.init(message: off)) }
    func flashforgeSlots(printer: PhysicalPrinter) async -> FlashforgeSlotsOutcome { .failure(.init(message: off)) }
    func printer3dOsLists(printer: PhysicalPrinter) async -> Printer3dOsListsOutcome { .failure(.init(message: off)) }
    func groups(printer: PhysicalPrinter) async -> [String] { [] }
    func storage(printer: PhysicalPrinter) async -> HostStorageOutcome { .success(.init(paths: [], names: [])) }
    func test(printer: PhysicalPrinter) async -> PrintHostTestOutcome { .failure(.init(message: off)) }
    func printers(printer: PhysicalPrinter) async -> HostPrintersOutcome { .failure(.init(message: off)) }
    func serialNumber(printer: PhysicalPrinter, lookUp: Bool) async -> String { "" }
    func cloudLogin(printer: PhysicalPrinter, openPage: @escaping @Sendable (String) -> Void) async -> CloudLoginOutcome { .failure(.init(message: off)) }
    func isLoggedIn(printer: PhysicalPrinter) async -> Bool { false }
    func logOut(printer: PhysicalPrinter) async {}
}

struct AppPrintHostDiscovery: PrintHostDiscovery {
    func lookup(service: String, txtKeys: Set<String>, retries: Int, timeoutSeconds: Int) -> AsyncStream<BonjourReply> { AsyncStream { $0.finish() } }
    func scanCreality() async -> [CrealityHost] { [] }
    func discoverFlashforge() async -> FlashforgeDiscoveryOutcome { .success(.init(printers: [])) }
}

struct AppProfileUpdateSource: ProfileUpdateSource {
    func check(url: String) async -> ProfileCheckAnswer { ProfileCheckAnswer(status: 0, body: "", error: off) }
    func download(url: String, target: String) async -> Bool { false }
}

func appNetworkProbe() -> NetworkProbe { { _ in ProbeAnswer(status: 0, error: off) } }
