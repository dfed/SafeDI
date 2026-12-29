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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// `Harbor`’s public mock builds a loop through another module’s library type `Queue`, whose `Side` makes a `Tone` in each round. A mock
/// in a third module fills the place `detecting` of that loop with `Live`, which reads the `Tone` only if available.
struct SafeDIToolPublicMockValueOfLaterRoundTests: ~Copyable {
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

	/// `App`’s stored file names the `tone` that a later round makes by its label alone, without its type. That isn’t the same as a round that
	/// makes nothing for `Live`: with the first round’s `Tone` in hand, each later `Live` would silently hold an older one. Under the SwiftPM plugin the run computes the plan itself and says the same.
	@Test(arguments: MultiModuleIntegration.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueBetweenRoundsOfCycle_whenStoredPublicMockNamesValueOfLaterRoundByItsLabel(integration: MultiModuleIntegration, reversed: Bool) async {
		let modules = Self.app.modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "Final", diagnostics: { fixtures in
			"""
			\(fixtures["Final"]!.compilerPath(of: "Final.swift")):\(Self.line(of: "public let tone: Tone?", in: "Final", of: modules)):2: error: `Live` receives `tone: Tone?`, which `Side` declares between where `Harbor` instantiates `readerBuilder: Instantiator<Reader>` and where `Harbor` instantiates it again. Inline, the `Reader` built again receives `Side`’s `tone`, but SafeDI hands the builder for `Reader`’s `detecting: any Detecting` (`detecting` of `detectingBuilder`) the same values at every level of that cycle. Declare `@Received(onlyIfAvailable: true) let tone: Tone?` on `Reader`, so each `Reader` receives the `tone` of its own level and hands it on, or declare an @Instantiable type that fulfills `Detecting` in module `App` or a module it lists among its SafeDI dependencies.
			\(fixtures["Drawing"]!.compilerPath(of: "Drawing.swift")):\(Self.line(of: "@Instantiated public let tone: Tone", in: "Drawing", of: modules)):2: note: `Side` declares `tone: Tone` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Private

	private static let app = LibraryOwnTreeApp(
		name: "value-of-later-round",
		text: """
		// module: Drawing package: Shop
		import SafeDI
		public protocol Beacon {}
		public protocol Detecting {}

		@Instantiable
		public final class Tone: Instantiable {
			public init() {}
		}

		@Instantiable
		public final class Side: Instantiable {
			public init(harbor: any Beacon, tone: Tone) { self.harbor = harbor; self.tone = tone }
			@Instantiated public let harbor: any Beacon
			@Instantiated public let tone: Tone
		}

		@Instantiable(generateDependencyTree: true)
		public final class Queue: Instantiable {
			public init(side: Side) { self.side = side }
			@Instantiated public let side: Side
		}

		// module: App package: App
		import Drawing
		import SafeDI

		@Instantiable
		public final class Reader: Instantiable {
			public init(queueBuilder: Instantiator<Queue>, detecting: any Detecting) { self.queueBuilder = queueBuilder; self.detecting = detecting }
			@Instantiated public let queueBuilder: Instantiator<Queue>
			@Instantiated public let detecting: any Detecting
		}

		@Instantiable(fulfillingAdditionalTypes: [(any Beacon).self], generateMock: .public)
		public final class Harbor: Beacon, Instantiable {
			init(readerBuilder: Instantiator<Reader>) { self.readerBuilder = readerBuilder }
			@Instantiated public let readerBuilder: Instantiator<Reader>
		}

		// module: Final package: Final
		import App
		import Drawing
		import SafeDI

		@Instantiable(fulfillingAdditionalTypes: [(any Detecting).self])
		public final class Live: Detecting, Instantiable {
			public init(tone: Tone?) { self.tone = tone }
			@Received(onlyIfAvailable: true) public let tone: Tone?
		}

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
			public init(tone: Tone, harbor: Harbor) { self.tone = tone; self.harbor = harbor }
			@Instantiated public let tone: Tone
			@Instantiated public let harbor: Harbor
		}
		""",
		openAsWrittenUntil: nil,
		openReversedUntil: nil,
		rejection: nil,
		reversedRejection: nil,
	)

	/// The number of the first line of `moduleName`’s file that holds `declaration`.
	private static func line(of declaration: String, in moduleName: String, of modules: [ModuleFixture]) -> Int {
		let content = modules.first { $0.name == moduleName }!.swiftFileContentByFilePath["\(moduleName).swift"]!
		return content.split(separator: "\n", omittingEmptySubsequences: false).firstIndex { $0.contains(declaration) }! + 1
	}

	private var filesToDelete: [URL]
}
