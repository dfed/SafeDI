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

/// How often the code of a type that many places build appears in a root’s or a seam’s generated code: once where all
/// build it by plain builders, and at most twice, once in each form, where some build it by `Sendable` ones. So the code
/// grows with the types, never with the routes to them or with what each route hands down.
struct SafeDIToolSharedTypeCodeCountTests: ~Copyable {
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

	@Test(arguments: [1, 2, 20])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesEachTypeAtMostTwice_whenPlainAndSendableBuildersOfARootReachIt(placeCount: Int) async throws {
		try await expectShelfWrittenAtMostTwice(attribute: "isRoot: true", placeCount: placeCount, declaresTheme: false)
	}

	/// What differs between the places, the `theme` each hands to `Page`, is a value the code takes, not another copy of it.
	@Test(arguments: [1, 2, 20])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesEachTypeAtMostTwice_whenEachPlaceOfARootDeclaresTheValueItReceives(placeCount: Int) async throws {
		try await expectShelfWrittenAtMostTwice(attribute: "isRoot: true", placeCount: placeCount, declaresTheme: true)
	}

	@Test(arguments: [1, 2, 20])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesEachTypeAtMostTwice_whenPlainAndSendableBuildersOfASeamReachIt(placeCount: Int) async throws {
		try await expectShelfWrittenAtMostTwice(attribute: "generateDependencyTree: true", placeCount: placeCount, declaresTheme: false)
	}

	@Test(arguments: [1, 2, 20])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesEachTypeAtMostTwice_whenEachPlaceOfASeamDeclaresTheValueItReceives(placeCount: Int) async throws {
		try await expectShelfWrittenAtMostTwice(attribute: "generateDependencyTree: true", placeCount: placeCount, declaresTheme: true)
	}

	/// Each layer’s left type declares a token and its right type doesn’t, so `Reader` at the bottom is reached with every
	/// subset of the tokens it receives only if available.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_growsWithTheLayers_whenEachLayerDeclaresATokenOnOneSide() async throws {
		try await expectCodeGrowsWithCount { layerCount in
			let layers = 0..<layerCount
			return [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let left0Builder: Instantiator<Left0>", "@Instantiated public let right0Builder: Instantiator<Right0>"]),
				releasedValueType(named: "Reader", declarations: layers.map { "@Received(onlyIfAvailable: true) public let token\($0): Token\($0)?" }),
			] + layers.flatMap { layer in
				let next = Self.declarations(beneathLayer: layer, of: layerCount)
				return [
					releasedValueType(named: "Token\(layer)"),
					releasedValueType(named: "Left\(layer)", declarations: ["@Instantiated public let token\(layer): Token\(layer)"] + next),
					releasedValueType(named: "Right\(layer)", declarations: next),
				]
			}
		}
	}

	/// `Reader` receives the builder of every layer’s left type, on routes that run through that type and on routes that
	/// don’t.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_growsWithTheLayers_whenTheReaderReceivesEveryLayersBuilder() async throws {
		try await expectCodeGrowsWithCount { layerCount in
			let layers = 0..<layerCount
			return [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let left0Builder: Instantiator<Left0>", "@Instantiated public let right0Builder: Instantiator<Right0>"]),
				releasedValueType(named: "Reader", declarations: layers.map { "@Received public let left\($0)Builder: Instantiator<Left\($0)>" }),
			] + layers.flatMap { layer in
				let next = Self.declarations(beneathLayer: layer, of: layerCount)
				return [
					releasedValueType(named: "Left\(layer)", declarations: next),
					releasedValueType(named: "Right\(layer)", declarations: next),
				]
			}
		}
	}

	/// Each member declares a label and builds `Hub` again, so `Hub`’s `Leaf` is reached with every subset of the labels it
	/// receives only if available.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_growsWithTheMembers_whenHubIsBuiltAgainByEveryMember() async throws {
		try await expectCodeGrowsWithCount { memberCount in
			let members = 0..<memberCount
			return [
				releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let hubBuilder: Instantiator<Hub>"]),
				releasedValueType(named: "Hub", declarations: ["@Instantiated public let leaf: Leaf"] + members.map { "@Instantiated public let member\($0)Builder: Instantiator<Member\($0)>" }),
				releasedValueType(named: "Leaf", declarations: members.map { "@Received(onlyIfAvailable: true) public let label\($0): Label\($0)?" }),
			] + members.flatMap { member in
				[
					releasedValueType(named: "Label\(member)"),
					releasedValueType(named: "Member\(member)", declarations: ["@Instantiated public let label\(member): Label\(member)", "@Instantiated public let hubBuilder: Instantiator<Hub>"]),
				]
			}
		}
	}

	/// The `Logger` inside the root’s lazy `analytics` is handed `nil`, and the one beside it is handed the wrapper.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheTypeOnce_whenOnePlaceHandsItALazyValueAndAnotherHandsItNil() async throws {
		try await expectLoggerWrittenOnce(besideTypeReceivingTheInstance: false)
	}

	/// As above, with `Other`, beside `Screen`, receiving the instance of the lazy `analytics`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheTypeOnce_whenATypeOutsideItsTreeReceivesTheLazyValuesInstance() async throws {
		try await expectLoggerWrittenOnce(besideTypeReceivingTheInstance: true)
	}

	/// Each mock of a loop writes a function for every type of the loop, so the lines grow as a·n² + b·n + c, and three
	/// sizes ten apart give a. Published SafeDI 2.4.6 wrote four lines for a type in each mock.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesAtMostSixLinesOfATypeInEachMock_whenEveryTypeOfALoopIsMocked() async throws {
		var lineCounts = [Int]()
		for size in [10, 20, 30] {
			let output = try await executeSafeDIToolTest(
				swiftFileContent: (0..<size).map { index in
					let next = (index + 1) % size
					return releasedValueType(named: "Ring\(index)", attribute: "generateMock: true", declarations: ["@Instantiated let ring\(next)Builder: Instantiator<Ring\(next)>"])
				},
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				skipCompileVerification: true,
			)
			lineCounts.append(output.mockFiles.values.reduce(0) { $0 + $1.split(separator: "\n").count })
		}

		let linesPerTypeAndMock = Double(lineCounts[2] - 2 * lineCounts[1] + lineCounts[0]) / 200
		#expect(linesPerTypeAndMock <= 6, "\(lineCounts)")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// What a type of `layer` builds: both types of the next layer, or the `Reader` where it is the last.
	private static func declarations(beneathLayer layer: Int, of layerCount: Int) -> [String] {
		layer == layerCount - 1
			? ["@Instantiated public let reader: Reader"]
			: ["@Instantiated public let left\(layer + 1)Builder: Instantiator<Left\(layer + 1)>", "@Instantiated public let right\(layer + 1)Builder: Instantiator<Right\(layer + 1)>"]
	}

	/// Generates for `types` of 2, 4 and 8, and expects twice as many more of them to add at most twice as many more lines.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectCodeGrowsWithCount(of types: (Int) -> [String], sourceLocation: SourceLocation = #_sourceLocation) async throws {
		var lineCounts = [Int]()
		for count in [2, 4, 8] {
			let output = try await executeSafeDIToolTest(swiftFileContent: types(count), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			let code = try #require(output.generatedFiles?["Root+SafeDI.swift"], sourceLocation: sourceLocation)
			lineCounts.append(code.split(separator: "\n").count)
		}

		#expect(lineCounts[2] - lineCounts[1] <= 2 * (lineCounts[1] - lineCounts[0]), "\(lineCounts)", sourceLocation: sourceLocation)
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectLoggerWrittenOnce(besideTypeReceivingTheInstance: Bool, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let types = [
			releasedValueType(named: "Root", attribute: "isRoot: true", declarations: ["@Instantiated public let analytics: LazilyInstantiated<Analytics>", "@Instantiated public let screen: Screen"] + (besideTypeReceivingTheInstance ? ["@Instantiated public let other: Other"] : [])),
			releasedValueType(named: "Analytics", declarations: ["@Instantiated public let loggerBuilder: Instantiator<Logger>"]),
			releasedValueType(named: "Screen", declarations: ["@Instantiated public let loggerBuilder: Instantiator<Logger>"]),
			releasedValueType(named: "Logger", declarations: ["@Received(onlyIfAvailable: true) public let analytics: LazilyInstantiated<Analytics>?", "@Instantiated public let loggerBuilder: Instantiator<Logger>"]),
		] + (besideTypeReceivingTheInstance ? [releasedValueType(named: "Other", declarations: ["@Received(onlyIfAvailable: true) public let analytics: Analytics?"])] : [])

		let output = try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		let code = try #require(output.generatedFiles, sourceLocation: sourceLocation).values.joined(separator: "\n")
		#expect(code.components(separatedBy: " Logger(").count - 1 == 1, "\(code)", sourceLocation: sourceLocation)
	}

	/// Generates for a `Root` with `attribute`, which builds `placeCount` types by an `Instantiator` and as many by a
	/// `SendableInstantiator`, each of which holds a `Shelf`, which holds a `Book`, which holds a `Page`. Where
	/// `declaresTheme`, each of those types declares the `theme` that `Page` receives.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectShelfWrittenAtMostTwice(
		attribute: String,
		placeCount: Int,
		declaresTheme: Bool,
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let placeDeclarations = (declaresTheme ? ["@Instantiated public let theme: Theme"] : []) + ["@Instantiated public let shelf: Shelf"]
		let types = [
			releasedValueType(named: "Root", attribute: attribute, declarations: (0..<placeCount).flatMap { index in
				["@Instantiated public let plain\(index)Builder: Instantiator<Plain\(index)>", "@Instantiated public let shared\(index)Builder: SendableInstantiator<Shared\(index)>"]
			}),
			releasedValueType(named: "Shelf", conformances: ", Sendable", declarations: ["@Instantiated public let book: Book"]),
			releasedValueType(named: "Book", conformances: ", Sendable", declarations: ["@Instantiated public let page: Page"]),
			releasedValueType(named: "Page", conformances: ", Sendable", declarations: declaresTheme ? ["@Received public let theme: Theme"] : []),
			releasedValueType(named: "Theme", conformances: ", Sendable"),
		] + (0..<placeCount).flatMap { index in
			[
				releasedValueType(named: "Plain\(index)", declarations: placeDeclarations),
				releasedValueType(named: "Shared\(index)", conformances: ", Sendable", declarations: placeDeclarations),
			]
		}

		let output = try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		let code = try #require(output.generatedFiles, sourceLocation: sourceLocation).values.joined(separator: "\n")
		let constructionCounts = Dictionary(uniqueKeysWithValues: ["Shelf", "Book", "Page"].map { ($0, code.components(separatedBy: " \($0)(").count - 1) })
		#expect(constructionCounts.filter { !(1...2).contains($0.value) } == [:], sourceLocation: sourceLocation)
	}
}
