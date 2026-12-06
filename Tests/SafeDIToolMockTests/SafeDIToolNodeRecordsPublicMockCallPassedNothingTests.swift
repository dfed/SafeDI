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

/// An internal mock root whose tree calls another module's public mock, where a call hands the public mock's receive only if
/// available nothing, since the caller builds the label after it, at every call or at only some: the tree passes `nil`
/// there, and the records build the same values.
struct SafeDIToolNodeRecordsPublicMockCallPassedNothingTests: ~Copyable {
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
		Self.labelBuiltAfterCall,
		Self.labelBuiltAfterOneCallAndReceivedAboveAnother,
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenCallOfPublicMockHandsItsReceiveOnlyIfAvailableNothing(shape: PublicMockCallPassedNothingShape) async throws {
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: Self.feed),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + shape.app], dependencies: ["Feed"]),
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete) }
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		let output = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
			}
		}
		filesToDelete += filesMade
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream where report.isMockRoot && report.root == "Root" {
			reports.append(report)
		}
		#expect(reports.map(\.refusal) == [nil], "\(shape.name)")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: walkOutput, modules: modules),
			probes: (["Root.mock()"] + shape.laterProbes).map { DifferentialValueProbe($0) },
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(shape.name): \(comparison.report)")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Screen`'s public mock takes `holder` as its `Holder? = nil` parameter, which a call passes what its caller declares.
	private static let feed: [String: String] = [
		"Screen.swift": """
		import SafeDI

		@Instantiable
		public final class Analytics: Instantiable {
		    public init() {}
		}

		@Instantiable(generateMock: .public)
		public final class Screen: Instantiable {
		    init(holder: Holder?, analytics: Analytics) {
		        self.holder = holder
		        self.analytics = analytics
		    }

		    @Received(onlyIfAvailable: true) let holder: Holder?
		    @Instantiated let analytics: Analytics
		}

		@Instantiable
		public final class Holder: Instantiable {
		    public init(screen: Screen?) {
		        self.screen = screen
		    }

		    @Received(onlyIfAvailable: true) public let screen: Screen?
		}
		""",
	]

	/// `Root` builds `holder` after `screen`, since `Holder` receives `screen` only if available: the call of `Screen`
	/// is passed `nil`.
	private static let labelBuiltAfterCall = PublicMockCallPassedNothingShape(
		name: "labelBuiltAfterCall",
		app: """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(holder: Holder, screen: Screen) {
		        self.holder = holder
		        self.screen = screen
		    }

		    @Instantiated let holder: Holder
		    @Instantiated let screen: Screen
		}
		""",
		laterProbes: ["{ let root = Root.mock(); return root.holder.screen === root.screen }()"],
	)

	/// `Root` builds `screen` before `holder`, which receives it only if available, and `Left`, built after `holder`,
	/// receives it above its `Panel`'s call of `Screen`: the root's call is passed `nil` and `Panel`'s the holder.
	private static let labelBuiltAfterOneCallAndReceivedAboveAnother = PublicMockCallPassedNothingShape(
		name: "labelBuiltAfterOneCallAndReceivedAboveAnother",
		app: """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(holder: Holder, screen: Screen, left: Left) {
		        self.holder = holder
		        self.screen = screen
		        self.left = left
		    }

		    @Instantiated let holder: Holder
		    @Instantiated let screen: Screen
		    @Instantiated let left: Left
		}

		@Instantiable
		public final class Left: Instantiable {
		    public init(holder: Holder, panel: Panel) {
		        self.holder = holder
		        self.panel = panel
		    }

		    @Received let holder: Holder
		    @Instantiated let panel: Panel
		}

		@Instantiable
		public final class Panel: Instantiable {
		    public init(screen: Screen) {
		        self.screen = screen
		    }

		    @Instantiated let screen: Screen
		}
		""",
	)
}

struct PublicMockCallPassedNothingShape: Sendable, CustomTestStringConvertible {
	let name: String
	let app: String
	/// Expressions whose values are compared besides the mock root’s.
	var laterProbes: [String] = []

	var testDescription: String {
		name
	}
}
