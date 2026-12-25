@testable import SafeDICore

/// Throwaway: observers of code that is gone, which nobody calls, so that the test targets' own errors show.
enum MockHomeClaimsObservation {
	@TaskLocal static var observer: TaskLocalFunction<@Sendable ([TypeDescription: MockHomeClaims]) -> Void>?
}

struct MockBuilderHomesReport: Equatable, Sendable { let rows: [String] }

enum MockBuilderHomesObservation {
	@TaskLocal static var observer: TaskLocalFunction<@Sendable (MockBuilderHomesReport) -> Void>?
	@TaskLocal static var writesHomes = true
}

enum RehearsalSwitches {
	@TaskLocal static var writesMocksFromTypeBodies = true
	@TaskLocal static var sharesMockWorlds = true
}
