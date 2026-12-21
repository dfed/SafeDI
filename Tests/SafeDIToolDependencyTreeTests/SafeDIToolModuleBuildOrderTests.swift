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

/// The one order the module holds of each production type’s children (`TypeFactsModuleOrders`), whichever root, code,
/// query or graph asks for it.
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
		let ordersOfQuery = try await TypeFactsModuleOrdersObservation.orders {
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
		let typeCount = 60
		var elements = [Int: Int]()
		for rootCount in [5, 10, 20] {
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: Self.chain(typeCount: typeCount, rootCount: rootCount),
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
				)
			}
			for work in workTotals.recorded where work.step == .holdingModuleOrders {
				elements[rootCount, default: 0] += work.elementCount
			}
		}
		// A declaration’s range, and one place for each of its children: three in each of the chain’s types but the last, which
		// builds no next one, and one in each root.
		let ofTypes = (typeCount - 1) * (2 + 3) + (2 + 2)
		#expect(elements == [5: ofTypes + 5 * 3, 10: ofTypes + 10 * 3, 20: ofTypes + 20 * 3])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_holdsElementsInStepWithLoop_whenLoopDoubles() async throws {
		// A loop of builders of the size given beside one reader of its first member: every member’s order is held once.
		var elements = [Int: Int]()
		for size in [10, 20, 40, 80] {
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: Self.loop(size: size),
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
				)
			}
			for work in workTotals.recorded where work.step == .holdingModuleOrders {
				elements[size, default: 0] += work.elementCount
			}
		}
		#expect(elements[10, default: 0] > 0)
		#expect(elements[40, default: 0] - elements[20, default: 0] == 2 * (elements[20, default: 0] - elements[10, default: 0]))
		#expect(elements[80, default: 0] - elements[40, default: 0] == 2 * (elements[40, default: 0] - elements[20, default: 0]))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_holdsNoOrderForRoot_whenRootCallsLibraryTypeItFills() async throws {
		// Each root of `App` builds `Home`, whose `api` the root's `Impl` fills, so its world sorts its own children and
		// those of `Box`. The module holds what `Plain`, a root that fills nothing, orders: its own child and that of `Box`.
		var elements = [Int: Int]()
		for rootCount in [1, 4] {
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(
					modules: [
						ModuleFixture(name: "Library", packageName: "pkg", swiftFileContentByFilePath: ["Types.swift": """
						import SafeDI

						nonisolated public protocol Api {}

						@Instantiable(generateDependencyTree: true)
						public final class Home: Instantiable {
						    public init(api: any Api) { self.api = api }
						    @Instantiated let api: any Api
						}
						"""]),
						ModuleFixture(name: "App", packageName: "pkg", swiftFileContentByFilePath: ["Types.swift": (["""
							import Library
							import SafeDI

							@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
							public final class Impl: Api, Instantiable {
							    public init() {}
							}
							""",
							seamFixtureType(named: "Value", isFinalClass: true, declarations: []),
							seamFixtureType(named: "Box", isFinalClass: true, declarations: ["@Instantiated let value: Value"]),
							seamFixtureType(named: "Plain", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let box: Box"])] + (0..<rootCount).map { root in
								seamFixtureType(named: "Root\(root)", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let box: Box", "@Instantiated let home: Home"])
							}).joined(separator: "\n\n")], dependencies: ["Library"]),
					],
					integration: .moduleInfo,
					compileVerification: .skipped,
					filesToDelete: &filesToDelete,
				)
			}
			for work in workTotals.recorded where work.step == .holdingModuleOrders {
				elements[rootCount, default: 0] += work.elementCount
			}
		}
		#expect(elements == [1: 2 * (2 + 1), 4: 2 * (2 + 1)])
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
		return try await TypeFactsModuleOrdersObservation.orders {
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

	private static func loop(size: Int) -> [String] {
		var types = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (0..<size).map { "@Instantiated let member\($0)Builder: Instantiator<Member\($0)>" })]
		for member in 0..<size {
			let next = (member + 1) % size
			types.append(seamFixtureType(named: "Member\(member)", isFinalClass: true, declarations: ["@Received let member\(next)Builder: Instantiator<Member\(next)>", "@Instantiated let own\(member): Own\(member)"]))
			types.append(seamFixtureType(named: "Own\(member)", isFinalClass: true, declarations: []))
		}
		return types
	}
}
