// Distributed under the MIT License
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

import Foundation
import Testing
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// Node records of a production root's filled seam call that the guess of a fill finding fires on
/// (`FillFindingFacts.mayBeReported`): where the world finds nothing beneath the call, the root is laid out from its
/// records, as its tree writes it, rather than kept on its tree.
struct SafeDIToolNodeRecordsFillFindingTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromRecords_whenFillReadsPackageFieldOfSeamInAnotherModuleOfItsPackage() async throws {
		// `Service`, a `package` seam of `Feature`, carries `analytics` to the place `App`'s root fills. The guess refuses a
		// field below `public` read outside the seam's module, but `App` is in `Feature`'s package, so the world finds
		// nothing beneath the call, and the root is laid out from its records.
		let reports = try await Self.reportsOfRoots(Self.packageSeamModules, filesToDelete: &filesToDelete)
		let rootReports = reports.filter { $0.root == "Root" }
		#expect(rootReports.map(\.refusal) == [nil])
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		let outcomes = rootReports.map { NodeRecordsChecks.outcome(of: $0) }
		#expect(outcomes.map(\.differences) == [[]])
		#expect(outcomes.map(\.approvedEntries) == [[]])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Service`, a `package` seam of `Feature` whose place `userService` reads `analytics`, and `Root`, of `App` in the same
	/// package, which fills it.
	private static let packageSeamModules = [
		ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
			"public protocol UserService {}",
			seamFixtureType(named: "Analytics", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Profile", declarations: ["@Instantiated let userService: any UserService", "@Received let analytics: Analytics"]).replacingOccurrences(of: "public init(", with: "package init("),
			seamFixtureType(named: "Service", isSeam: true, declarations: ["@Instantiated let analytics: Analytics", "@Instantiated let profile: Profile"]).replacingOccurrences(of: "public ", with: "package "),
		]),
		ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultUserService", fulfilling: "UserService", declarations: ["@Received let analytics: Analytics"]),
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let service: Service"]).replacingOccurrences(of: "public init(", with: "package init("),
		].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
	]

	/// Every root's report of generating `modules`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func reportsOfRoots(_ modules: [ModuleFixture], filesToDelete: inout [URL]) async throws -> [NodeRecordsReport] {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		_ = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		// A seam's own root also reports how its place graph's drafts differ from its places, which compares no records.
		for await report in stream where report.placesDraftDifferences == nil {
			reports.append(report)
		}
		return reports
	}
}
