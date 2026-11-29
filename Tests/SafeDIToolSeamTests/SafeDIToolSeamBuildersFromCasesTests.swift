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

/// A seam's builders from the cases of its places (`ShapedBuilders.builderByCase`): the first builder in builder order whose
/// enums reach each case, whatever order the types are declared or the files are read in.
struct SafeDIToolSeamBuildersFromCasesTests: ~Copyable {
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func shapedBuilders_takesFirstBuilderInBuilderOrderForEveryCase_whenPlainAndSendableBuildersOfTwentyFourHoleTypesReachTheirCases() async throws {
		// `Card` declares twenty-four places of twenty-four hole types, in the reverse of their builders' order, and `Host`
		// builds it in plain code and in a `SendableInstantiator`'s `@Sendable` function: forty-eight builders, and forty-eight
		// cases, two of each place, one per family. Both cases of a place are in `Card`'s plain enum, which the plain builder
		// reaches first and the `@Sendable` builder reaches too, so each case takes the plain builder.
		let observed = try #require(try await lastPlaceLevels(of: Self.files(splitInto: 1)[0]))
		let comparison = try #require(observed.buildersFromCasesComparison)
		// The cases `builderByCase` follows, which are the observed walk's only while the walk's graph is the one the builders
		// read: each case is found by its owner, never by its index.
		let places = comparison.placesOfCases

		#expect(comparison.builderLabels == Self.partNumbers.flatMap { ["part\($0)Builder", "part\($0)SendableBuilder"] })
		#expect(places.cases.count == 48)
		#expect(comparison.builderByCase.count == places.cases.count)
		#expect(Set(places.cases.map(\.isBuiltInSendableFunction)) == [false, true])
		let builderLabelByCase = zip(places.cases, comparison.builderByCase).map { placesCase, builderIndex in
			let label = places.levels[placesCase.ownerLevel].key.nextProperty?.label ?? "-"
			return "\(label) \(placesCase.isBuiltInSendableFunction ? "sendable" : "plain"): \(builderIndex >= 0 ? comparison.builderLabels[builderIndex] : "none")"
		}
		#expect(builderLabelByCase.sorted() == Self.partNumbers.flatMap { ["part\($0) plain: part\($0)Builder", "part\($0) sendable: part\($0)Builder"] }.sorted())
		#expect(comparison.places.count == 48)
		#expect(comparison.places.allSatisfy { $0.builderLabelByCase == $0.builderLabelBySite })
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func shapedBuilders_takesSameBuilderForEveryCaseAndGeneratesSameCode_whenThreeFilesAreReadInEachOfTheirSixOrders() async throws {
		// The same declarations in three files, named so that each of the six orders of the files is the order they are read
		// in: the cases, each case's builder and the generated code are the same in every order. Sixty cases: `Card`'s
		// forty-eight and `Panel`'s twelve.
		let files = Self.files(splitInto: 3)
		let names = ["A.swift", "B.swift", "C.swift"]
		var outcomes = [String]()
		for order in [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]] {
			var fileByName = [String: String]()
			for (name, fileIndex) in zip(names, order) {
				fileByName[name] = files[fileIndex]
			}
			var generatedCode = ""
			let observed = try #require(try await lastPlaceLevels(ofFilesNamed: fileByName) { generatedCode = $0 })
			let comparison = try #require(observed.buildersFromCasesComparison)
			#expect(comparison.builderByCase.count == 60)
			outcomes.append("\(comparison.builderLabels) \(comparison.builderByCase)\n\(generatedCode)")
		}
		#expect(Set(outcomes).count == 1)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let partNumbers = (1...24).map { $0 < 10 ? "0\($0)" : "\($0)" }

	/// The protocols `Part01` to `Part24`, the seam `Host`, which builds `Card` in plain code and in a `@Sendable` function,
	/// and `Card`, which declares a place of each protocol in reverse order, in `count` files: with one, all of it; with
	/// three, the first half of the protocols and `Host`, the second half and `Card`, and `Panel`, which `Host` builds too and
	/// which declares the odd places in their order.
	private static func files(splitInto count: Int) -> [String] {
		let protocols = partNumbers.map { "public protocol Part\($0) {}" }
		let card = seamFixtureType(named: "Card", isFinalClass: true, declarations: partNumbers.reversed().map { "@Instantiated let part\($0): any Part\($0)" })
		if count == 1 {
			let host = seamFixtureType(named: "Host", isSeam: true, declarations: ["@Instantiated let card: Card", "@Instantiated let cardBuilder: SendableInstantiator<Card>"])
			return [(protocols + [host, card]).joined(separator: "\n\n")]
		} else {
			let host = seamFixtureType(named: "Host", isSeam: true, declarations: ["@Instantiated let card: Card", "@Instantiated let panel: Panel", "@Instantiated let cardBuilder: SendableInstantiator<Card>"])
			let panel = seamFixtureType(named: "Panel", isFinalClass: true, declarations: partNumbers.enumerated().filter { $0.offset.isMultiple(of: 2) }.map { "@Instantiated let part\($0.element): any Part\($0.element)" })
			return [
				(Array(protocols.prefix(12)) + [host]).joined(separator: "\n\n"),
				(Array(protocols.dropFirst(12)) + [card]).joined(separator: "\n\n"),
				panel,
			]
		}
	}

	/// The places the seam's last computation of its places handed the tests, of `file`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func lastPlaceLevels(of file: String) async throws -> SeamPlaceLevels? {
		try await lastPlaceLevels(ofFilesNamed: ["Types.swift": file]) { _ in }
	}

	/// The places the seam's last computation of its places handed the tests, of the files `fileByName`, handing
	/// `readGeneratedCode` the code of every file the run generated, without the file names, which follow the name of the
	/// file that declares each type.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func lastPlaceLevels(ofFilesNamed fileByName: [String: String], readGeneratedCode: (String) -> Void) async throws -> SeamPlaceLevels? {
		let (stream, continuation) = AsyncStream.makeStream(of: SeamPlaceLevels.self)
		let output = try await SeamPlaceLevels.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: fileByName,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				moduleMembershipArguments: ["--module-name", "Feature"],
			)
		}
		continuation.finish()
		readGeneratedCode((output.generatedFiles ?? [:]).values.sorted().joined(separator: "\n"))
		var lastPlaceLevels: SeamPlaceLevels?
		for await placeLevels in stream where !placeLevels.isPublicMock {
			lastPlaceLevels = placeLevels
		}
		return lastPlaceLevels
	}
}
