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

/// The one order each production type’s children are built in (`TypeFactsModuleDeclarations`), whichever root, code, query
/// or graph asks for it.
struct SafeDIToolModuleBuildOrderTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(arguments: ["Reader", "Instantiator<Reader>", "LazilyInstantiated<Reader>"], [false, true])
	mutating func run_ordersReadValueBeforeItsReader_whicheverIsDeclaredFirst(readerForm: String, reversesProperties: Bool) async throws {
		#expect(try await orders(of: UnrolledProductionTree("App", """
		Root = + reader: \(readerForm); + alpha: Alpha
		Reader = + inner: Inner
		Inner = - alpha: Alpha
		Alpha
		""", reversesProperties: reversesProperties)) == [
			"AppReader": [["inner"]],
			"AppRoot": [["alpha", "reader"]],
		])
	}

	@Test(arguments: [false, true])
	mutating func run_ordersReadValueBeforeItsReader_whenReceivedOnlyIfAvailable(reversesProperties: Bool) async throws {
		#expect(try await orders(of: UnrolledProductionTree("App", """
		Root = + readerBuilder: Instantiator<Reader>; + alpha: Alpha
		Reader = -? alpha: Alpha
		Alpha
		""", reversesProperties: reversesProperties)) == [
			"AppRoot": [["alpha", "readerBuilder"]],
		])
	}

	@Test(arguments: [false, true])
	mutating func run_ordersInstanceDeclaredLaterFirst_whenTwoReadEachOtherOnlyIfAvailable(reversesProperties: Bool) async throws {
		#expect(try await orders(of: UnrolledProductionTree("App", """
		Root = + first: First; + second: Second
		First = -? second: Second
		Second = -? first: First
		""", reversesProperties: reversesProperties)) == [
			"AppRoot": [reversesProperties ? ["first", "second"] : ["second", "first"]],
		])
	}

	@Test(arguments: [false, true])
	mutating func run_ordersLoopOfBuildersAfterWhatItReadsAndBeforeWhatReadsIt_whenMembersReadEachOther(reversesProperties: Bool) async throws {
		#expect(try await orders(of: UnrolledProductionTree("App", """
		Root = + reader: Reader; + aBuilder: Instantiator<A>; + bBuilder: Instantiator<B>; + alpha: Alpha
		A = - bBuilder: Instantiator<B>; - alpha: Alpha
		B = - aBuilder: Instantiator<A>
		Reader = - bBuilder: Instantiator<B>
		Alpha
		""", reversesProperties: reversesProperties)) == [
			"AppRoot": [reversesProperties ? ["alpha", "[bBuilder]", "[aBuilder]", "reader"] : ["alpha", "[aBuilder]", "[bBuilder]", "reader"]],
		])
	}

	@Test(arguments: [false, true])
	mutating func run_holdsOneOrderOfType_whenItIsBuiltAsRootAndBeneathLoopUnderTwoLabels(reversesProperties: Bool) async throws {
		// `Screen` is reached as a child of a type and inside a loop of builders that makes its members again, each a world's
		// own reading of what is above it: its children are ordered alike in both.
		#expect(try await orders(of: UnrolledProductionTree("App", """
		Root = + firstScreen: Screen; + aBuilder: Instantiator<A>; + bBuilder: Instantiator<B>
		A = - bBuilder: Instantiator<B>; + secondScreen: Screen
		B = - aBuilder: Instantiator<A>
		Screen = + reader: Reader; + alpha: Alpha; - bBuilder: Instantiator<B>
		Reader = - alpha: Alpha
		Alpha
		""", reversesProperties: reversesProperties)) == [
			"AppA": [["secondScreen"]],
			"AppRoot": [reversesProperties ? ["[bBuilder]", "[aBuilder]", "firstScreen"] : ["[aBuilder]", "[bBuilder]", "firstScreen"]],
			"AppScreen": [["alpha", "reader"]],
		])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func graph_readsOrderTheCodeIsBuiltIn_forEachType(reversesProperties: Bool) async throws {
		let tree = UnrolledProductionTree("App", """
		Root = + first: First; + second: Second; + readerBuilder: Instantiator<Reader>; + aBuilder: Instantiator<A>; + bBuilder: Instantiator<B>; + alpha: Alpha
		First = -? second: Second
		Second = -? first: First
		A = - bBuilder: Instantiator<B>; - alpha: Alpha
		B = - aBuilder: Instantiator<A>
		Reader = + inner: Inner; + beta: Beta
		Inner = -? beta: Beta; - alpha: Alpha
		Alpha
		Beta
		""", reversesProperties: reversesProperties)
		let ordersOfCode = try await orders(of: tree)
		let ordersOfQuery = try await TypeFactsBuildOrderObservation.orders {
			_ = try await GraphFuzzerQuerySupplies.export(ofSwiftFiles: [Self.source(of: tree)])
		}
		#expect(ordersOfQuery == ordersOfCode)
		#expect(ordersOfCode["AppReader"] == [["beta", "inner"]])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_ordersEachSharedTypeOnce_whenRootsSharingTypesDouble() async throws {
		// Each root builds the first of 60 types in a chain, each of which builds a value, a reader of it and
		// the next type. The module orders each type once, so another root adds the order of its own children alone.
		// The check of every world’s report orders each world’s types again, so this run goes without it.
		let typeCount = 60
		var countByRootCount = [Int: Int]()
		for rootCount in [5, 10, 20] {
			var files = [URL]()
			defer { filesToDelete.append(contentsOf: files) }
			countByRootCount[rootCount] = try await TypeFactsBuildOrderObservation.observations {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: Self.chain(typeCount: typeCount, rootCount: rootCount),
					buildSwiftOutputDirectory: true,
					filesToDelete: &files,
					skipCompileVerification: true,
					checksEveryWorldReport: false,
				)
			}.count
		}
		#expect(countByRootCount == [5: typeCount + 5, 10: typeCount + 10, 20: typeCount + 20])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func source(of tree: UnrolledProductionTree) -> String {
		"public enum AppCounter {\n    nonisolated(unsafe) static var count = 0\n    static func next() -> Int { count += 1; return count }\n}\n\n" + tree.fixture
	}

	/// The distinct orders each type’s children were built in when the app is generated, by type.
	private mutating func orders(of tree: UnrolledProductionTree) async throws -> [String: Set<[String]>] {
		var files = [URL]()
		defer { filesToDelete.append(contentsOf: files) }
		return try await TypeFactsBuildOrderObservation.orders {
			_ = try await executeSafeDIToolTest(
				swiftFileContent: [Self.source(of: tree)],
				buildSwiftOutputDirectory: true,
				filesToDelete: &files,
			)
		}
	}

	private static func chain(typeCount: Int, rootCount: Int) -> [String] {
		(0..<rootCount).map { root in
			seamFixtureType(named: "Root\(root)", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let link0: Link0"])
		} + (0..<typeCount).flatMap { link in
			[
				seamFixtureType(named: "Link\(link)", isFinalClass: true, declarations: ["@Instantiated let reader\(link): Reader\(link)", "@Instantiated let value\(link): Value\(link)"] + (link + 1 < typeCount ? ["@Instantiated let link\(link + 1): Link\(link + 1)"] : [])),
				seamFixtureType(named: "Reader\(link)", isFinalClass: true, declarations: ["@Received let value\(link): Value\(link)"]),
				seamFixtureType(named: "Value\(link)", isFinalClass: true, declarations: []),
			]
		}
	}
}
