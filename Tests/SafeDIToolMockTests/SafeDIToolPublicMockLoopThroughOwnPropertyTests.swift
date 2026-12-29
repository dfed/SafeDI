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

/// What a public mock hands a type of a loop that it enters through the property that closes the loop: `Porch` and `Shed` both
/// build `Hall` through `next: Instantiator<Hall>`, and `Nook` reads the `Lamp?` that a test passes to `Porch.mock()`. No app
/// that holds the lamp can contain the loop, as `Shed` receives the label as a builder.
struct SafeDIToolPublicMockLoopThroughOwnPropertyTests: ~Copyable {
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

	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsReaderPassedValueInEveryRound_whenItEntersLoopThroughPropertyThatClosesIt(swiftLanguageMode: String, reversed: Bool) async throws {
		let printed = try await output(
			ofTypes: [
				("Hall", ["@Instantiated nook: Nook", "@Instantiated next: Instantiator<Shed>"]),
				("Porch", ["@Instantiated next: Instantiator<Hall>"]),
			],
			reversed: reversed,
			swiftLanguageMode: swiftLanguageMode,
			running: """
			let mine = Lamp()
			for porch in [Porch.mock(), Porch.mock(lamp_Lamp: mine)] {
				let first = porch.next.instantiate()
				let second = first.next.instantiate().next.instantiate()
				let third = second.next.instantiate().next.instantiate()
				print([first, second, third].map { $0.nook.lamp != nil }, [first, second, third].allSatisfy { $0.nook.lamp === mine })
			}
			""",
		)
		guard let printed else { return }
		#expect(printed == """
		[false, false, false] false
		[true, true, true] true

		""")
	}

	/// `Attic`, between `Hall` and `Shed`, has a reader too, which the value reaches through `Hall`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsReaderFurtherOnPassedValueInEveryRound_whenItEntersLoopThroughPropertyThatClosesIt(reversed: Bool) async throws {
		let printed = try await output(
			ofTypes: [
				("Attic", ["@Instantiated nook: Nook", "@Instantiated next: Instantiator<Shed>"]),
				("Hall", ["@Instantiated nook: Nook", "@Instantiated next: Instantiator<Attic>"]),
				("Porch", ["@Instantiated next: Instantiator<Hall>"]),
			],
			reversed: reversed,
			running: """
			let mine = Lamp()
			var hall = Porch.mock(lamp_Lamp: mine).next.instantiate()
			for _ in 1...3 {
				let attic = hall.next.instantiate()
				print(hall.nook.lamp === mine, attic.nook.lamp === mine)
				hall = attic.next.instantiate().next.instantiate()
			}
			""",
		)
		guard let printed else { return }
		#expect(printed == """
		true true
		true true
		true true

		""")
	}

	/// More public mocks enter the loop, which holds more types that each read the value.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_answersReadersInWorkThatGrowsWithTheTypes_whenPublicMocksEnterLoopThroughPropertyThatClosesIt() async throws {
		var steps = [Int]()
		for count in [10, 20, 40] {
			let types = (0..<count).map { ("Hall\($0 == 0 ? "" : "\(100 + $0)")", ["@Instantiated nook: Nook", "@Instantiated next: Instantiator<\($0 + 1 < count ? "Hall\(101 + $0)" : "Shed")>"]) }
				+ (0..<count).map { ("Porch\(100 + $0)", ["@Instantiated next: Instantiator<Hall>"]) }
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: [],
					swiftFileContentByFilePath: Self.fixtureFiles(ofTypes: types, reversed: false),
					buildCombinedOutput: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
					activeCompilationConditions: ["DEBUG"],
					generatesAsRunNoTestObserves: true,
				)
			}
			steps.append(workTotals.recorded.first { $0.step == .answeringReadsFromAbove }?.elementCount ?? 0)
		}
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	// MARK: Private

	private typealias DeclaredType = (name: String, properties: [String])

	private var filesToDelete: [URL]

	/// What `running` prints, or `nil` where compile verification is off.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func output(ofTypes types: [DeclaredType], reversed: Bool, swiftLanguageMode: String = "6", running: String) async throws -> String? {
		let fixtureFiles = Self.fixtureFiles(ofTypes: types, reversed: reversed)
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: fixtureFiles,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			verificationCompilerSettings: VerificationCompilerSettings(swiftLanguageMode: swiftLanguageMode),
		)
		return try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles), swiftLanguageMode: swiftLanguageMode),
			running: running,
			filesToDelete: &filesToDelete,
		)
	}

	/// `types` beside `Lamp`, `Nook`, which reads it, and `Shed`, which closes the loop. A type whose name starts with `Porch` has
	/// a public mock.
	private static func fixtureFiles(ofTypes types: [DeclaredType], reversed: Bool) -> [String: String] {
		let types: [DeclaredType] = [
			("Lamp", []),
			("Nook", ["@Received(onlyIfAvailable: true) lamp: Lamp?"]),
			("Shed", ["@Received lamp: Instantiator<Lamp>", "@Instantiated next: Instantiator<Hall>"]),
		] + types
		return Dictionary(uniqueKeysWithValues: types.map { type in
			let members = (reversed ? type.properties.reversed() : type.properties).map { property in
				let parts = property.split(separator: "@", maxSplits: 1)[0].components(separatedBy: ": ")
				let typeName = parts[parts.count - 1]
				let labelAndAttribute = parts.dropLast().joined(separator: ": ")
				let space = labelAndAttribute.lastIndex(of: " ") ?? labelAndAttribute.startIndex
				return (attribute: "@" + labelAndAttribute[..<space], label: labelAndAttribute[space...].dropFirst(), type: typeName)
			}
			return ("\(type.name).swift", """
			import SafeDI

			@Instantiable\(type.name.hasPrefix("Porch") ? "(generateMock: .public)" : "")
			public final class \(type.name): Instantiable {
				public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "\t\tself.\($0.label) = \($0.label)\n" }.joined())\t}

			\(members.map { "\t\($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			""")
		})
	}
}
