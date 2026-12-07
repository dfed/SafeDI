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
import SafeDICore
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// A seam's own tree that calls another module's seam and fills its place with a type whose tree calls a third seam, whose
/// hole nothing on the way fills: the call inside the fill passes the hole's builder up to the calling seam's own builder,
/// through the struct of the fill's level. A fill built in a plain function is handed that struct
/// (`FillCallerReads.innerScopeParameters`); one built in a `@Sendable` function captures it where the calling seam's tree
/// binds it, at the top of the call's function. Its records find the call through the fill, lay it out, and build the
/// values the tree builds.
struct SafeDIToolNodeRecordsSeamCallInsideFillTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(arguments: [
		(isSendable: false, shellHoldsInnerBuilder: false),
		(isSendable: false, shellHoldsInnerBuilder: true),
		(isSendable: true, shellHoldsInnerBuilder: false),
		(isSendable: true, shellHoldsInnerBuilder: true),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutSeamCallInsideFillFromNodeRecords_whenCallPassesHoleUpToCallingSeam(isSendable: Bool, shellHoldsInnerBuilder: Bool) async throws {
		let instantiator = isSendable ? "SendableInstantiator" : "Instantiator"
		let sendable = isSendable ? ", Sendable" : ""
		try await FilledCallRecordsValueChecks.expectRecordsBuildInlineValues(
			modules: [
				ModuleFixture(name: "Session", packageName: "Shop", swiftFileContent: [
					"public protocol Tracker\(isSendable ? ": Sendable" : "") {}",
					seamFixtureType(named: "Badge", declarations: ["@Instantiated let tracker: any Tracker"], conformances: sendable),
					seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated let badgeBuilder: \(instantiator)<Badge>"], conformances: sendable),
				]),
				ModuleFixture(name: "Feature", packageName: "Other", swiftFileContent: [
					"public protocol UserService\(isSendable ? ": Sendable" : "") {}",
					seamFixtureType(named: "Profile", declarations: ["@Instantiated let userService: any UserService"], conformances: sendable),
					seamFixtureType(named: "Service", isSeam: true, declarations: ["@Instantiated let profileBuilder: \(instantiator)<Profile>"], conformances: sendable),
					// `TrackerImpl` fills `Inner`'s place and calls `Service`, whose place no type `Feature` sees fills.
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "TrackerImpl", fulfilling: "Tracker", declarations: ["@Instantiated let serviceBuilder: \(instantiator)<Service>"]),
					seamFixtureType(named: "Shell", isSeam: true, declarations: [shellHoldsInnerBuilder ? "@Instantiated let innerBuilder: \(instantiator)<Inner>" : "@Instantiated let inner: Inner"], conformances: sendable),
				].map { "import Session\n\n" + $0 }, dependencies: ["Session"]),
				ModuleFixture(name: "App", packageName: "Main", swiftFileContent: [
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "UserServiceImpl", fulfilling: "UserService", declarations: []),
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let shell: Shell"]),
				].map { "import Feature\nimport Session\n\n" + $0 }, dependencies: ["Feature", "Session"]),
			],
			root: "Shell",
			approvedEntries: [],
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
