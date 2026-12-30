// Orcinus's Telemetry.swift reports to Firebase. OrcinusKit collects nothing: this keeps its calls and does no work.
import CoreConcurrency

@MainActor
final class Telemetry {
    func follow(_ allowed: AsyncStream<Bool?>, _ scope: AppScope) {}
    func screen(_ name: String) {}
    static func start() -> Telemetry { Telemetry() }
}
