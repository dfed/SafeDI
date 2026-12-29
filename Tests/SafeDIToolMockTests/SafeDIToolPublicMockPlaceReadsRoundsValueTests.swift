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

/// A loop through what fills another public mock’s place builds the owner of a place again. A place’s builder gets
/// nothing of what the way round declares, so a type that would read it there is refused, as it would else be handed an older
/// value in every later round.
struct SafeDIToolPublicMockPlaceReadsRoundsValueTests: ~Copyable {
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

	/// SafeDI 2.4.6 leaves a place built only if available `nil` in every later round, so it accepts that mock. Behind a `@Sendable`
	/// builder the place still is, and `GraphFuzzerPlaceReadsRoundsValueDraw` holds that.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenPlacesFillReadsValueThatEachRoundThroughAnotherMocksPlaceDeclaresAgain(isPlaceRequired: Bool, reversed: Bool) async {
		// The `Reader` that `Side`’s `harbor` leads to would receive `Side`’s `tone`, but its `detecting` got `Root`’s.
		await assertThrowsMultiModuleError(inModule: "Final", diagnostics: { fixtures in
			"""
			\(fixtures["Final"]!["Final.swift"]):7:5: error: `Live` receives `tone: Tone?`, which `Side` declares between where `Harbor` instantiates `readerBuilder: Instantiator<Reader>` and where `Harbor` instantiates it again. Inline, the `Reader` built again receives `Side`’s `tone`, but `Harbor`’s public mock hands the builder for `Reader`’s `detecting: \(isPlaceRequired ? "any Detecting" : "(any Detecting)?")` (`detecting` of `\(isPlaceRequired ? "detectingBuilder" : "detectingOptionalBuilder")`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Detecting` in module `App` or a module it lists among its SafeDI dependencies, or give `Side`’s `tone` another label.
			\(fixtures["Drawing"]!["Drawing.swift"]):\(reversed ? 12 : 13):5: note: `Side` declares `tone: Tone` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.modules(sidesLabel: "tone", isPlaceRequired: isPlaceRequired, reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsPlaceTheRootsValueInEachRound_whenRoundDeclaresItsOwnUnderAnotherLabel(isPlaceRequired: Bool, reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(sidesLabel: "sideTone", isPlaceRequired: isPlaceRequired, reversed: reversed),
			showing: """
			let root = Root.mock()
			let first = root.harbor.readerBuilder.instantiate()
			let second = (first.queueBuilder.instantiate().side.harbor as! Harbor).readerBuilder.instantiate()
			let third = (second.queueBuilder.instantiate().side.harbor as! Harbor).readerBuilder.instantiate()
			walk.show("root’s tone", [first, second, third].map { ($0.detecting as! Live).tone === root.tone })
			""",
			printed: "root’s tone = [true, true, true]",
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Side` stands on the way round from one `Reader` to the next and declares a `Tone` under `sidesLabel`.
	private static func modules(sidesLabel: String, isPlaceRequired: Bool, reversed: Bool) -> [ModuleFixture] {
		let declared = ["harbor: any Beacon", "\(sidesLabel): Tone"]
		let properties = reversed ? declared.reversed() : declared
		let detecting = isPlaceRequired ? "any Detecting" : "(any Detecting)?"
		return [
			ModuleFixture(name: "Drawing", packageName: "Shop", swiftFileContentByFilePath: ["Drawing.swift": """
			public protocol Beacon {}
			public protocol Detecting {}

			@Instantiable
			public final class Tone: Instantiable {
			    public init() {}
			}

			@Instantiable
			public final class Side: Instantiable {
			    public init(\(properties.joined(separator: ", "))) { self.harbor = harbor; self.\(sidesLabel) = \(sidesLabel) }
			\(properties.map { "    @Instantiated public let \($0)" }.joined(separator: "\n"))
			}

			@Instantiable(generateMock: .public)
			public final class Queue: Instantiable {
			    init(side: Side) { self.side = side }
			    @Instantiated public let side: Side
			}
			"""]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: ["App.swift": """
			import Drawing

			@Instantiable
			public final class Reader: Instantiable {
			    public init(queueBuilder: Instantiator<Queue>, detecting: \(detecting)) { self.queueBuilder = queueBuilder; self.detecting = detecting }
			    @Instantiated public let queueBuilder: Instantiator<Queue>
			    @Instantiated\(isPlaceRequired ? "" : "(onlyIfAvailable: true)") public let detecting: \(detecting)
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Beacon).self], generateMock: .public)
			public final class Harbor: Beacon, Instantiable {
			    init(readerBuilder: Instantiator<Reader>) { self.readerBuilder = readerBuilder }
			    @Instantiated public let readerBuilder: Instantiator<Reader>
			}
			"""], dependencies: ["Drawing"]),
			ModuleFixture(name: "Final", packageName: "Final", swiftFileContentByFilePath: ["Final.swift": """
			import App
			import Drawing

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
			"""], dependencies: ["Drawing", "App"]),
		]
	}
}
