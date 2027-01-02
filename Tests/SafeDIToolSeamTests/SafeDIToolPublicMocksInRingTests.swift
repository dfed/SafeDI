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
@testable import SafeDIToolTestSupport

/// `Screen1` opens the last screen by its name, and every other screen opens the one before it. Each is a library type with a
/// public mock in a module of its own that lists only the modules it imports, as Tuist lists them. So the last screen’s module
/// calls the mock of the screen before it alone, and never learns that `Screen1` has a mock too, whose place that mock hands on.
/// The app’s module lists every module beneath it, as one that declares a root has to.
struct SafeDIToolPublicMocksInRingTests: ~Copyable {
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

	@Test(arguments: [3, 4], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsEveryRoundAsOneModuleDoes_whenLastScreensMockLeadsToMockThatItsModuleDoesNotSee(screenCount: Int, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Ring(screenCount: screenCount), reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsEveryRoundAsOneModuleDoes_whenScreenInTheMiddleOpensTheNextByNameToo(reversed: Bool) async throws {
		// The module of `Screen3` sees neither screen’s mock whose place its own hands on.
		try await expectSameValuesAsOneModule(Ring(screenCount: 4, screenOpeningByName: 3), reversed: reversed)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsWaysInProportionToTheRing_whenLastScreensMockLeadsToMockThatItsModuleDoesNotSee() async throws {
		var counts = [Int]()
		for screenCount in [4, 8, 12] {
			let work = GenerationWorkCount(of: [.findingPlaceWays])
			var files = [URL]()
			defer { filesToDelete += files }
			try await GenerationWork.$observer.withValue(work.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: Ring(screenCount: screenCount).app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			counts.append(work.elementCount)
		}

		#expect(counts[0] > 0)
		#expect(counts[2] - counts[1] == counts[1] - counts[0], "\(counts)")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private mutating func expectSameValuesAsOneModule(_ ring: Ring, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: ring.app.name,
			modules: ring.app.modules(reversed: reversed),
			oneModule: ring.app.oneModule(reversed: reversed),
			probe: ring.app.probe,
			filesToDelete: &files,
		)
	}

	private struct Ring {
		let screenCount: Int
		/// A screen that opens the one before it by its name, as `Screen1` opens the last, so that its module doesn’t import it.
		var screenOpeningByName: Int?

		var app: LibraryOwnTreeApp {
			LibraryOwnTreeApp(name: "public-mocks-in-ring", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, openedValues: openedValues, dependsOnlyOnImports: true)
		}

		/// What two rounds and a half build, opened from the app’s root, the root’s mock and the last screen’s own mock, unless that
		/// one asks for a builder: its module sees no type for what `screenOpeningByName` opens.
		private var openedValues: String {
			let lastScreensMock = screenOpeningByName == nil ? ", rounds(from: Screen\(screenCount).mock())" : ""
			return """
			{
				func rounds(from first: any Screen) -> [any Screen] {
					(1..<\(screenCount * 5 / 2)).reduce(into: [first]) { stages, _ in stages.append(stages[stages.count - 1].opened()) }
				}
				return [rounds(from: Root().screen.instantiate()), rounds(from: Root.mock().screen.instantiate())\(lastScreensMock)]
			}()
			"""
		}

		private var text: String {
			"""
			// module: Base package: app
			import SafeDI
			public protocol Screen: AnyObject { func opened() -> any Screen }
			@Instantiable(generateMock: .public)
			public final class Session: Instantiable {
				public init() {}
			}
			\((1...screenCount).map(module(ofScreen:)).joined(separator: "\n"))
			// module: App package: app
			import SafeDI
			import Base
			\((1...screenCount).map { "import M\($0)" }.joined(separator: "\n"))
			@Instantiable(isRoot: true, generateMock: true)
			public final class Root: Instantiable {
				public init(session: Session, screen: Instantiator<Screen1>) {
					self.session = session
					self.screen = screen
				}
				@Instantiated public let session: Session
				@Instantiated public let screen: Instantiator<Screen1>
			}
			"""
		}

		/// The module of a screen whose initializer is internal, so that no other module’s mock can build it.
		private func module(ofScreen number: Int) -> String {
			let opened = number == 1 ? screenCount : number - 1
			let isOpenedByName = number == 1 || number == screenOpeningByName
			let builder = isOpenedByName ? "ErasedInstantiator<(), any Screen>" : "Instantiator<Screen\(opened)>"
			return """
			// module: M\(number) package: app
			import SafeDI
			import Base
			\(isOpenedByName ? "" : "import M\(opened)")
			@Instantiable(generateMock: true)
			final class Style\(number): Instantiable {
				init() {}
			}
			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Screen\(number): Instantiable, Screen {
				init(session: Session, style: Style\(number), next: \(builder)) {
					self.session = session
					self.style = style
					self.next = next
				}
				@Received public let session: Session
				@Instantiated let style: Style\(number)
				@Instantiated\(isOpenedByName ? "(fulfilledByType: \"Screen\(opened)\")" : "") public let next: \(builder)
				public func opened() -> any Screen { next.instantiate() }
			}
			"""
		}
	}
}
