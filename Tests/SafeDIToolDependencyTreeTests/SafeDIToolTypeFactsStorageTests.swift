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

/// A world's graph of per-type facts keeps its facts in flat columns of 32-bit IDs and bit sets (`TypeFactsGraph`), so
/// what it holds grows with its declarations and edges, never with the paths through them.
struct SafeDIToolTypeFactsStorageTests: ~Copyable {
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
	mutating func generate_keepsTypeFactsColumnsWithinFixedElementsPerNodeAndEdge_whenEveryLayerOfHubDoublesItsPaths() async throws {
		// Each layer builds the next twice and receives `session`, so the paths double at each layer while the graph
		// gains two nodes and four edges. The columns' elements per node and edge stay the same at four layers and at eight.
		var elementsPerNodeAndEdge = [Double]()
		for layerCount in [4, 8] {
			var types = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let layer: Layer1"])]
			for layer in 1...layerCount {
				let declarations = layer == layerCount
					? ["@Received let session: Session"]
					: ["@Received let session: Session", "@Instantiated let first: Layer\(layer + 1)", "@Instantiated let second: Layer\(layer + 1)"]
				types.append(seamFixtureType(named: "Layer\(layer)", isFinalClass: true, declarations: declarations))
			}
			types.append(seamFixtureType(named: "Session", isFinalClass: true, declarations: []))
			let (stream, continuation) = AsyncStream.makeStream(of: TypeFactsReport.self)
			_ = try await TypeFactsReportObservation.$observer.withValue(TaskLocalFunction { report in continuation.yield(report) }) { [types] in
				var filesToDelete = [URL]()
				defer {
					for file in filesToDelete {
						try? FileManager.default.removeItem(at: file)
					}
				}
				return try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			continuation.finish()
			var reports = [TypeFactsReport]()
			for await report in stream where report.root == "Root" {
				reports.append(report)
			}
			let report = try #require(reports.last)
			#expect(report.nodes.count == 2 * layerCount + 1)
			elementsPerNodeAndEdge.append(Double(report.columnElementCount) / Double(report.nodes.count + report.edgeCount))
		}

		// About 39 elements per node and edge at four layers and at eight, every column counted, the variants' and the
		// read and label runs included: each edge's facts are seven, each binding's eleven, and every node binds its
		// children.
		#expect(elementsPerNodeAndEdge.allSatisfy { $0 <= 44 }, "\(elementsPerNodeAndEdge)")
		#expect(elementsPerNodeAndEdge[1] <= elementsPerNodeAndEdge[0], "\(elementsPerNodeAndEdge)")
	}

	@Test(arguments: [1, 3], [1, 3])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_numbersModuleDeclarationsTwice_whenModuleGeneratesSeam(rootCount: Int, seamCount: Int) async throws {
		// A module that generates a seam and calls no foreign seam with holes freezes its map twice: the base of its seams'
		// signature passes, and the map with the final signatures, which the bodies of its types are read from. One freeze per
		// root or per seam would grow with them.
		let homes = (0..<seamCount).map { "@Instantiated let home\($0): Home\($0)" }
		let types = (0..<rootCount).map { root in
			seamFixtureType(named: "Root\(root)", isRoot: true, declarations: homes + ["@Instantiated let shared: Shared"])
		} + (0..<seamCount).map { seam in
			seamFixtureType(named: "Home\(seam)", isSeam: true, declarations: ["@Instantiated let shared: Shared"])
		} + [seamFixtureType(named: "Shared", declarations: [])]
		let (stream, continuation) = AsyncStream.makeStream(of: Int.self)
		_ = try await FrozenModuleDeclarationsObservation.$idOrder.withValue(TaskLocalFunction { count in
			continuation.yield(count)
			return Array(0..<count)
		}) {
			try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		}
		continuation.finish()
		var freezeCount = 0
		for await _ in stream {
			freezeCount += 1
		}
		#expect(freezeCount == 2)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesEachPublicMockAsWhenItIsTheOnlyOne_whenSeventyTypesAreSharedByThree() async throws {
		// Three public mocks build one chain of 70 types, more than a module's rows are kept by ID for
		// (`TypeFactsModuleDeclarationColumn`), so what the first leaves for the others is read from the pages.
		let mockNames = ["HostA", "HostB", "HostC"]
		func types(mocking names: [String]) -> [String] {
			names.map { name in
				seamFixtureType(named: name, isFinalClass: true, declarations: ["@Instantiated let service0: Service0"])
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")
			} + (0..<70).map { index in
				seamFixtureType(named: "Service\(index)", isFinalClass: true, declarations: index == 69 ? [] : ["@Instantiated let service\(index + 1): Service\(index + 1)"])
			}
		}
		let together = try await executeSafeDIToolTest(swiftFileContent: types(mocking: mockNames), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete).mockFiles
		for name in mockNames {
			let alone = try await executeSafeDIToolTest(swiftFileContent: types(mocking: [name]), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true).mockFiles
			let code = try #require(alone["\(name)+SafeDIMock.swift"])
			#expect(together["\(name)+SafeDIMock.swift"] == code)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesSameCodeDiagnosticsAndModuleInfo_whenFreezeNumbersModuleDeclarationsInAnotherOrder(isRejected: Bool) async throws {
		// Each freeze numbers its map's declarations in record order (`FrozenModuleDeclarations`): production's map, the
		// seam's, and the mocks'. A world reads a module declaration ID only to find the module's rows of a declaration, so
		// numbering every freeze's declarations in reverse, or rotated by one, changes no byte of the code, no diagnostic,
		// and no byte of the module info. The rejected module reports a received property no path provides.
		let types = Self.moduleDeclarationFixture(rejecting: isRejected)
		var outcomes = [ModuleDeclarationOutcome]()
		for order in ModuleDeclarationIDOrder.allCases {
			let outcome = try await FrozenModuleDeclarationsObservation.$idOrder.withValue(TaskLocalFunction { count in order.positions(count: count) }) {
				try await Self.outcome(of: types, swiftFileContentByFilePath: [:], namesModule: true)
			}
			outcomes.append(outcome)
		}
		#expect(outcomes[0].isRejected == isRejected)
		#expect(outcomes[1] == outcomes[0])
		#expect(outcomes[2] == outcomes[0])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesSameOutput_whenSixFilesAreReadInEveryRotationOrReversed() async throws {
		// Six files, whose worlds share declarations across parents, are read in each rotation of their order and in
		// reverse: the code and diagnostics are the same bytes.
		let contents = Self.moduleDeclarationFixture(rejecting: false).map { content in
			content
				.replacingOccurrences(of: "(generateDependencyTree: true, generateMock: true)", with: "(isRoot: true)")
				.replacingOccurrences(of: ", generateMock: true", with: "")
				.replacingOccurrences(of: "(generateMock: true)", with: "")
		}
		#expect(contents.count == 6)
		var orders = (0..<6).map { rotation in (0..<6).map { (rotation + $0) % 6 } }
		orders.append(Array((0..<6).reversed()))
		var outcomes = [ModuleDeclarationOutcome]()
		for order in orders {
			var contentByFilePath = [String: String]()
			for (position, content) in order.map({ contents[$0] }).enumerated() {
				contentByFilePath["File\(position).swift"] = content
			}
			try await outcomes.append(Self.outcome(of: [], swiftFileContentByFilePath: contentByFilePath, namesModule: false))
		}
		for index in orders.indices.dropFirst() {
			#expect(outcomes[index] == outcomes[0], "order \(orders[index])")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesEachRootsCodeAlike_whenRootsSharingCycleAreReadInEitherFileOrderOrJoinedByAnother() async throws {
		// Each root reaches the shared lazy cycle, whose function takes `beta` and `alpha` as parameters in the order its
		// body receives them, after declaring them in an order of its own, so the module numbers the labels in whichever
		// order the first root file read reaches them. A world orders what it reaches in its own first-reach order, never
		// by the module's IDs, so a root's code is the same bytes whichever root's file is read first, and a third root
		// read before both changes neither. The roots' files sort before the shared types', so that they are read first.
		func root(named name: String, declaring labels: [String]) -> String {
			seamFixtureType(named: name, isRoot: true, isFinalClass: true, declarations: labels.map { "@Instantiated let \($0): \($0.prefix(1).uppercased() + $0.dropFirst())" } + ["@Instantiated let cycle: Cycle"])
		}
		let shared = [
			seamFixtureType(named: "Alpha", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Beta", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Gamma", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Cycle", isFinalClass: true, declarations: ["@Instantiated let user: User", "@Instantiated let reopenerBuilder: Instantiator<Reopener>"]),
			seamFixtureType(named: "User", isFinalClass: true, declarations: ["@Received let beta: Beta", "@Received let alpha: Alpha"]),
			seamFixtureType(named: "Reopener", isFinalClass: true, declarations: ["@Instantiated let alpha: Alpha", "@Instantiated let beta: Beta", "@Instantiated let cycle: Cycle"]),
		]
		let betaFirst = root(named: "BetaFirst", declaring: ["beta", "alpha"])
		let alphaFirst = root(named: "AlphaFirst", declaring: ["alpha", "beta"])
		let joining = root(named: "Joining", declaring: ["gamma", "beta", "alpha"])
		var codeByFileOrder = [[String: String]]()
		for rootsByFilePath in [
			["0B.swift": betaFirst, "0C.swift": alphaFirst],
			["0B.swift": alphaFirst, "0C.swift": betaFirst],
			["0A.swift": joining, "0B.swift": alphaFirst, "0C.swift": betaFirst],
		] {
			var filesToDelete = [URL]()
			defer {
				for file in filesToDelete {
					try? FileManager.default.removeItem(at: file)
				}
			}
			let output = try await executeSafeDIToolTest(swiftFileContent: shared, swiftFileContentByFilePath: rootsByFilePath, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			// A root's code is written to the file named after the fixture file that declares it, which the order moves.
			var codeByRoot = [String: String]()
			for code in try #require(output.generatedFiles).values {
				for root in ["BetaFirst", "AlphaFirst"] where code.contains("extension \(root) {") {
					codeByRoot[root] = code
				}
			}
			codeByFileOrder.append(codeByRoot)
		}
		#expect(codeByFileOrder[0].count == 2)
		#expect(codeByFileOrder[1] == codeByFileOrder[0])
		#expect(codeByFileOrder[2] == codeByFileOrder[0])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_ordersCycleParametersAsTheBodyFirstReadsThem_whenRootsDeclareThemInPermutedOrdersAndAreRenamed() async throws {
		// The lazy cycle's function takes `p1` to `p6`, which `Cycle`, `User` and `Reopener` each receive or declare in a
		// scrambled order of their own, and each root declares them in another, so the module numbers the labels in
		// whichever order the first root file read reaches them, and their texts sort in neither order. The function's
		// parameters come in the order its body first reads them, whatever the module's IDs or the labels' texts: each
		// root's code is the same bytes in every file order, and the twin whose labels and types are renamed so that their
		// texts sort the other way writes the same code renamed. Ranking a declaration's labels by module ID, or by text,
		// where the walk meets a call that closes on it, moves the parameters.
		func fixture(_ name: @escaping (Int) -> String) -> (shared: [String], roots: (String, [Int]) -> String) {
			func type(_ index: Int) -> String {
				name(index).prefix(1).uppercased() + name(index).dropFirst()
			}
			func received(_ indices: [Int]) -> [String] {
				indices.map { "@Received let \(name($0)): \(type($0))" }
			}
			func instantiated(_ indices: [Int]) -> [String] {
				indices.map { "@Instantiated let \(name($0)): \(type($0))" }
			}
			var shared = (1...6).map { seamFixtureType(named: type($0), isFinalClass: true, declarations: []) }
			shared.append(seamFixtureType(named: "Cycle", isFinalClass: true, declarations: received([5, 2]) + ["@Instantiated let reopenerBuilder: Instantiator<Reopener>", "@Instantiated let user: User"]))
			shared.append(seamFixtureType(named: "User", isFinalClass: true, declarations: received([4, 1, 6, 2, 5, 3])))
			shared.append(seamFixtureType(named: "Reopener", isFinalClass: true, declarations: instantiated([3, 6, 1, 5, 2, 4]) + ["@Instantiated let cycle: Cycle"]))
			return (shared, { root, order in
				seamFixtureType(named: root, isRoot: true, isFinalClass: true, declarations: instantiated(order) + ["@Instantiated let cycle: Cycle"])
			})
		}
		func code(of fixture: (shared: [String], roots: (String, [Int]) -> String)) async throws -> [[String: String]] {
			let rootA = fixture.roots("RootA", [2, 6, 4, 1, 3, 5])
			let rootB = fixture.roots("RootB", [5, 3, 1, 6, 2, 4])
			let joining = fixture.roots("Joining", [6, 5, 4, 3, 2, 1])
			var codeByFileOrder = [[String: String]]()
			for rootsByFilePath in [
				["0B.swift": rootA, "0C.swift": rootB],
				["0B.swift": rootB, "0C.swift": rootA],
				["0A.swift": joining, "0B.swift": rootA, "0C.swift": rootB],
			] {
				var filesToDelete = [URL]()
				defer {
					for file in filesToDelete {
						try? FileManager.default.removeItem(at: file)
					}
				}
				let output = try await executeSafeDIToolTest(swiftFileContent: fixture.shared, swiftFileContentByFilePath: rootsByFilePath, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
				// A root's code is written to the file named after the fixture file that declares it, which the order moves.
				var codeByRoot = [String: String]()
				for code in try #require(output.generatedFiles).values {
					for root in ["RootA", "RootB"] where code.contains("extension \(root) {") {
						codeByRoot[root] = code
					}
				}
				codeByFileOrder.append(codeByRoot)
			}
			return codeByFileOrder
		}
		let codeByFileOrder = try await code(of: fixture { "p\($0)" })
		#expect(codeByFileOrder[0].count == 2)
		#expect(codeByFileOrder[1] == codeByFileOrder[0])
		#expect(codeByFileOrder[2] == codeByFileOrder[0])
		// The twin names `p1` `z6`, `p2` `y5`, and so on, so that the labels' texts and the order the roots first reach
		// them both sort the other way; its code, named back, is the same bytes.
		let twinLetters = ["z", "y", "x", "w", "v", "u"]
		let twinCodeByFileOrder = try await code(of: fixture { "\(twinLetters[$0 - 1])\(7 - $0)" })
		func namedBack(_ code: String) -> String {
			var code = code
			for index in 1...6 {
				code = code.replacingOccurrences(of: "\(twinLetters[index - 1])\(7 - index)", with: "p\(index)")
				code = code.replacingOccurrences(of: "\(twinLetters[index - 1].uppercased())\(7 - index)", with: "P\(index)")
			}
			return code
		}
		for twin in twinCodeByFileOrder {
			#expect(twin.mapValues(namedBack) == codeByFileOrder[0])
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_hidesEachAliasOncePerDeclarationOfItsLabel_whenOneLabelIsDeclaredByManyTypes() async throws {
		// Every `Feature` declares `m`, each of another type, and one tree beneath the first reads `m` through an alias
		// received only if available. A declaration hides the alias of its label, one column, however many properties
		// share the label: the hidden columns grow with the declarations, where hiding every property of the label grew
		// with their square.
		var hiddenColumnCounts = [Int]()
		for featureCount in [8, 32] {
			var types = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (1...featureCount).map { "@Instantiated let feature\($0): Feature\($0)" })]
			for feature in 1...featureCount {
				let declarations = feature == 1
					? ["@Instantiated let m: Model1", "@Instantiated let reader: Reader"]
					: ["@Instantiated let m: Model\(feature)"]
				types.append(seamFixtureType(named: "Feature\(feature)", isFinalClass: true, declarations: declarations))
				types.append(seamFixtureType(named: "Model\(feature)", isFinalClass: true, declarations: []))
			}
			types.append(seamFixtureType(named: "Reader", isFinalClass: true, declarations: [#"@Received(fulfilledByDependencyNamed: "m", ofType: Model1.self, onlyIfAvailable: true) let model: Model1?"#]))
			let report = try await report(ofRoot: "Root", in: types)
			hiddenColumnCounts.append(report.graph.aliasHiddenColumnCount)
		}
		#expect(hiddenColumnCounts == [8, 32])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_hidesEveryAliasOfALabelPerDeclaration_whenEachTypeDeclaringTheLabelAliasesItsOwnProperty() async throws {
		// The case the label hiding leaves quadratic: every `Feature` declares `m` of another type, and a tree beneath each
		// reads its own `m` through an alias received only if available, so the label has as many aliases as declarations
		// and each declaration hides all of them. The move of the facts graph onto the run's IDs owns hiding by label ID.
		var hiddenColumnCounts = [Int]()
		for featureCount in [8, 32] {
			var types = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (1...featureCount).map { "@Instantiated let feature\($0): Feature\($0)" })]
			for feature in 1...featureCount {
				types.append(seamFixtureType(named: "Feature\(feature)", isFinalClass: true, declarations: ["@Instantiated let m: Model\(feature)", "@Instantiated let reader: Reader\(feature)"]))
				types.append(seamFixtureType(named: "Model\(feature)", isFinalClass: true, declarations: []))
				types.append(seamFixtureType(named: "Reader\(feature)", isFinalClass: true, declarations: ["@Received(fulfilledByDependencyNamed: \"m\", ofType: Model\(feature).self, onlyIfAvailable: true) let model: Model\(feature)?"]))
			}
			let report = try await report(ofRoot: "Root", in: types)
			hiddenColumnCounts.append(report.graph.aliasHiddenColumnCount)
		}
		#expect(hiddenColumnCounts == [8 * 8, 32 * 32])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_buildsTypeFactsGraphOfFlatColumns_whenWorldIsLifelikeOrHubDoublesItsPaths() async throws {
		// Section 15: the graph holds only flat columns, no array inside a column's elements, so what its build allocates
		// grows with its elements, which the test above bounds. Allocations and retains are not counted: the runtime's
		// instrumentation hooks (`_swift_allocObject`, `_swift_retain`) take a hook in a register-preserving convention a
		// Swift closure does not keep, which crashed the suite on Swift 6.3 on Linux.
		var reports = await [try report(ofRoot: "Root", in: Self.lifelikeFixture)]
		for layerCount in [6, 12] {
			await reports.append(try report(ofRoot: "Root", in: Self.hubFixture(layerCount: layerCount)))
		}
		for report in reports {
			try Self.expectFlatColumns(of: report.graph)
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsLabelInWorkLinearInItsBindings_whenTypesSharingLabelGrow() async throws {
		// Each `Screen<i>` binds `model` and builds a `Panel` that receives it only if available, and a `Holder<i>` that binds
		// `model` to a type of its own. Reading every binding of the label at each of them would grow with n².
		try await TypeBodyWork.expectLinear(inSizes: (8, 16, 32), filesToDelete: &filesToDelete) { screenCount in
			[
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (0..<screenCount).map { "@Instantiated let screen\($0): Screen\($0)" }),
				seamFixtureType(named: "Model", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Panel", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let model: Model?"]),
			] + (0..<screenCount).flatMap { index in
				[
					seamFixtureType(named: "Screen\(index)", isFinalClass: true, declarations: ["@Instantiated let model: Model", "@Instantiated let panel: Panel", "@Instantiated let holder: Holder\(index)"]),
					seamFixtureType(named: "Holder\(index)", isFinalClass: true, declarations: ["@Instantiated let model: Decoy\(index)"]),
					seamFixtureType(named: "Decoy\(index)", isFinalClass: true, declarations: []),
				]
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_holdsSameEdgeRowsAndCode_whenRenameTwinAsksRootsInReverseOrder() async throws {
		// Six roots each declare their own value and reach `Middle`, whose children's build order follows what they receive,
		// not their declaration order. Naming the roots so that they sort the other way round makes another root the first
		// to reach `Middle` and hand the module its row: the rows are the same, and so is each root's code once its name is
		// mapped back.
		let names = ["Ka", "Kb", "Kc", "Kd", "Ke", "Kf"]
		let reversedNames = Dictionary(uniqueKeysWithValues: zip(names, ["Zf", "Ze", "Zd", "Zc", "Zb", "Za"]))
		let forward = try await Self.heldEdgeRows(of: Self.rootsSharingOrderedMiddle(rootNames: names))
		let reversed = try await Self.heldEdgeRows(of: Self.rootsSharingOrderedMiddle(rootNames: names.map { reversedNames[$0]! }))
		#expect(forward.rows["Middle as middle: Middle"] == [
			"constant initializer",
			"Consumer as consumer: Consumer at 1 opens none",
			"Provider as provider: Provider at 0 opens none",
			"Leaf as leaf: Leaf at 2 opens none",
		])
		let namesBack = Dictionary(uniqueKeysWithValues: reversedNames.map { ($0.value, $0.key) })
		func mappedBack(_ text: String) -> String {
			namesBack.reduce(text) { text, rename in text.replacingOccurrences(of: rename.key, with: rename.value) }
		}
		#expect(forward.rows == Dictionary(uniqueKeysWithValues: reversed.rows.map { (mappedBack($0.key), $0.value.map(mappedBack)) }))
		let reversedFiles = Dictionary(uniqueKeysWithValues: (reversed.files ?? [:]).map { (mappedBack($0.key), mappedBack($0.value)) })
		#expect(forward.files?.isEmpty == false)
		#expect(forward.files == reversedFiles)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_holdsSameEdgeRowsOfOtherRoots_whenRootThatSortsFirstIsAdded() async throws {
		// `Aa` sorts before the other roots, so its world is built first and hands the module the rows of what the others
		// reach: the rows are the same with it and without it, and so is the other roots' code.
		let without = try await Self.heldEdgeRows(of: Self.rootsSharingOrderedMiddle(rootNames: ["Kb", "Kc"]))
		let with = try await Self.heldEdgeRows(of: Self.rootsSharingOrderedMiddle(rootNames: ["Aa", "Kb", "Kc"]))
		#expect(without.rows["Middle as middle: Middle"]?.count == 4)
		#expect(with.rows.filter { without.rows[$0.key] != nil } == without.rows)
		#expect(with.files?.filter { without.files?[$0.key] != nil } == without.files)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesEdgeRowsOfCleanDeclarationsAlone_whenRootsShareThem() async throws {
		// Every root reaches `Middle` and the four declarations beneath it, and declares one of its own, all clean: the
		// module takes rows of those alone, never of a root, which binds what it declares at the root. Each store of record
		// facts holds tables of its own (a world built outside the module's set too), so the rows are counted by
		// declaration, and every row taken of one declaration is the same.
		let held = try await Self.heldEdgeRows(of: Self.rootsSharingOrderedMiddle(rootNames: ["Ka", "Kb", "Kc"]))
		#expect(held.builtCount >= 4 + 3)
		#expect(held.differingRows.isEmpty, "\(held.differingRows)")
		#expect(held.rows.keys.sorted() == [
			"Consumer as consumer: Consumer",
			"Leaf as leaf: Leaf",
			"Middle as middle: Middle",
			"OwnKa as own: OwnKa",
			"OwnKb as own: OwnKb",
			"OwnKc as own: OwnKc",
			"Provider as provider: Provider",
		])
	}

	/// Roots named `rootNames`, each of which declares a value of its own and reaches `Middle`, which declares `consumer`
	/// before the `provider` it receives, and `leaf`, which receives it too.
	private static func rootsSharingOrderedMiddle(rootNames: [String]) -> [String] {
		let roots = rootNames.flatMap { name in
			[
				seamFixtureType(named: name, isRoot: true, isFinalClass: true, declarations: ["@Instantiated let own: Own\(name)", "@Instantiated let middle: Middle"]),
				seamFixtureType(named: "Own\(name)", isFinalClass: true, declarations: []),
			]
		}
		return roots + [
			seamFixtureType(named: "Middle", isFinalClass: true, declarations: ["@Instantiated let consumer: Consumer", "@Instantiated let provider: Provider", "@Instantiated let leaf: Leaf"]),
			seamFixtureType(named: "Consumer", isFinalClass: true, declarations: ["@Received let provider: Provider"]),
			seamFixtureType(named: "Provider", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Leaf", isFinalClass: true, declarations: ["@Received let provider: Provider"]),
		]
	}

	/// The edge rows the module takes when `types` generate, by declaration, spelled by value; how many it took; and the
	/// generated files.
	private static func heldEdgeRows(of types: [String]) async throws -> (rows: [String: [String]], builtCount: Int, differingRows: [String], files: [String: String]?) {
		let (stream, continuation) = AsyncStream.makeStream(of: TypeFactsModuleEdgesObservation.self)
		let output = try await TypeFactsModuleEdgesObservation.$heldObserver.withValue(TaskLocalFunction { continuation.yield($0) }) {
			var filesToDelete = [URL]()
			defer {
				for file in filesToDelete {
					try? FileManager.default.removeItem(at: file)
				}
			}
			return try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		}
		continuation.finish()
		var rows = [String: [String]]()
		var builtCount = 0
		var differingRows = [String]()
		for await observation in stream {
			if let held = rows[observation.declaration], held != observation.held {
				differingRows.append(observation.declaration)
			}
			rows[observation.declaration] = observation.held
			builtCount += 1
		}
		return (rows, builtCount, differingRows, output.generatedFiles)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_addsSameWorkForUnrelatedRoot_whenOtherRootsGrow() async throws {
		// Every root instantiates the first link of one chain, and `AUnrelated`, built first, instantiates labels that no other
		// root reads. What it costs is its own: the same at 4 roots as at 16.
		var unrelatedRootsWork = [[Int]]()
		for rootCount in [4, 16] {
			// The size is the number of labels that only the unrelated root instantiates.
			let work = try await TypeBodyWork.counts(ofSizes: [0, 32], filesToDelete: &filesToDelete) { unrelatedLabelCount in
				let unrelatedTypes = if unrelatedLabelCount > 0 {
					[
						seamFixtureType(named: "AUnrelated", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let session: Session"] + (0..<unrelatedLabelCount).map { "@Instantiated let unrelated\($0): Leaf" }),
						seamFixtureType(named: "Leaf", isFinalClass: true, declarations: ["@Received let session: Session"]),
					]
				} else {
					[String]()
				}
				return unrelatedTypes + [
					seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
				] + (0..<rootCount).map { root in
					seamFixtureType(named: "Root\(root)", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let link0: Link0"])
				} + (0..<16).map { link in
					seamFixtureType(named: "Link\(link)", isFinalClass: true, declarations: ["@Received let session: Session"] + (link < 15 ? ["@Instantiated let link\(link + 1): Link\(link + 1)"] : []))
				}
			}
			unrelatedRootsWork.append(TypeBodyWork.steps.map { work[32][$0] - work[0][$0] })
		}
		#expect(unrelatedRootsWork[0].allSatisfy { $0 > 0 }, "\(unrelatedRootsWork)")
		#expect(unrelatedRootsWork[1] == unrelatedRootsWork[0])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheChain_whenEachDeclarationInstantiatesTheNext() async throws {
		// Each link receives a value the root shares, a rename of it and a value only if available. A walk up from each link, or
		// a list of what is built beneath each, would grow with the square of the chain.
		try await TypeBodyWork.expectLinear(inSizes: (64, 128, 256), filesToDelete: &filesToDelete) { linkCount in
			[
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let link0: Link0"]),
				seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Banner", isFinalClass: true, declarations: []),
			] + (0..<linkCount).map { link in
				seamFixtureType(named: "Link\(link)", isFinalClass: true, declarations: [
					"@Received let session: Session",
					"@Received(fulfilledByDependencyNamed: \"session\", ofType: Session.self) let renamedSession: Session",
					"@Received(onlyIfAvailable: true) let banner: Banner?",
				] + (link + 1 < linkCount ? ["@Instantiated let link\(link + 1): Link\(link + 1)"] : []))
			}
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheChain_whenLazyCycleBuildsTheChain() async throws {
		// `Cycle` instantiates the first of a chain of features and holds an instantiator of `Reopener`, which declares
		// `service` again and instantiates `Cycle` again. So each feature hands `service`, which the last one receives, to the
		// next inside the function that the lazy cycle closes on.
		try await TypeBodyWork.expectLinear(inSizes: (8, 16, 32), filesToDelete: &filesToDelete) { featureCount in
			[
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let service: Service", "@Instantiated let cycle: Cycle"]),
				seamFixtureType(named: "Service", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Cycle", isFinalClass: true, declarations: ["@Instantiated let feature0: Feature0", "@Instantiated let reopenerBuilder: Instantiator<Reopener>"]),
				seamFixtureType(named: "Reopener", isFinalClass: true, declarations: ["@Instantiated let service: Service", "@Instantiated let cycle: Cycle"]),
			] + (0..<featureCount).map { feature in
				seamFixtureType(named: "Feature\(feature)", isFinalClass: true, declarations: feature + 1 < featureCount ? ["@Instantiated let feature\(feature + 1): Feature\(feature + 1)"] : ["@Received let service: Service"])
			}
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_ordersNoCycleParametersAndHasNoCycleFacts_whenTreeHoldsNoCycle() async throws {
		// A hub whose paths double at each layer holds no cycle, so its world has no cycle facts, and nothing can ask it the
		// order of a function's parameters: the step counts no work, however many paths the tree has. The lifelike root,
		// whose screens open each other, has them, so the check is not of a world that never makes them.
		let workTotals = GenerationWorkTotals()
		_ = try await GenerationWork.$observer.withValue(workTotals.observer) {
			var filesToDelete = [URL]()
			defer {
				for file in filesToDelete {
					try? FileManager.default.removeItem(at: file)
				}
			}
			return try await executeSafeDIToolTest(swiftFileContent: Self.hubFixture(layerCount: 8), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		}
		var orderingSteps = 0
		for counted in workTotals.recorded where counted.step == .orderingCycleParameters {
			orderingSteps += counted.timesRecorded
		}
		#expect(orderingSteps == 0)
		#expect(try await report(ofRoot: "Root", in: Self.hubFixture(layerCount: 8)).graph.cycleFacts == nil)
		#expect(try await report(ofRoot: "Root", in: Self.lifelikeFixture).graph.cycleFacts != nil)
	}

	private var filesToDelete: [URL]

	/// A root whose tree holds what a real adopter's does: a value shared by its screens, a cycle of screens that open
	/// each other through instantiators, a `Sendable` builder, a lazy value, a rename, and a receive only if available.
	private static let lifelikeFixture = [
		seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let store: LazilyInstantiated<Store>", "@Instantiated let homeBuilder: Instantiator<Home>", "@Instantiated let worker: SendableInstantiator<Worker>"]),
		seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
		seamFixtureType(named: "Store", isFinalClass: true, declarations: ["@Received let session: Session"]),
		seamFixtureType(named: "Home", isFinalClass: true, declarations: ["@Received let session: Session", "@Received let store: Store", "@Instantiated let detailBuilder: Instantiator<Detail>", "@Received(onlyIfAvailable: true) let banner: Banner?"]),
		seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Received let session: Session", "@Instantiated let homeBuilder: Instantiator<Home>", "@Received(fulfilledByDependencyNamed: \"session\", ofType: Session.self) let account: Session"]),
		seamFixtureType(named: "Banner", isFinalClass: true, declarations: []),
		seamFixtureType(named: "Worker", isFinalClass: true, declarations: []),
	]

	/// A root whose layers each build the next twice and receive `session`, so the paths double at each layer.
	private static func hubFixture(layerCount: Int) -> [String] {
		var types = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let layer: Layer1"])]
		for layer in 1...layerCount {
			let declarations = layer == layerCount
				? ["@Received let session: Session"]
				: ["@Received let session: Session", "@Instantiated let first: Layer\(layer + 1)", "@Instantiated let second: Layer\(layer + 1)"]
			types.append(seamFixtureType(named: "Layer\(layer)", isFinalClass: true, declarations: declarations))
		}
		types.append(seamFixtureType(named: "Session", isFinalClass: true, declarations: []))
		return types
	}

	/// The report of the last production tree of `root` the memo oracle observes while `types` are generated.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private func report(ofRoot root: String, in types: [String]) async throws -> TypeFactsReport {
		let (stream, continuation) = AsyncStream.makeStream(of: TypeFactsReport.self)
		_ = try await TypeFactsReportObservation.$observer.withValue(TaskLocalFunction { report in continuation.yield(report) }) {
			var filesToDelete = [URL]()
			defer {
				for file in filesToDelete {
					try? FileManager.default.removeItem(at: file)
				}
			}
			return try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		}
		continuation.finish()
		var reports = [TypeFactsReport]()
		for await report in stream where report.root == root && !report.forMockGeneration {
			reports.append(report)
		}
		return try #require(reports.last)
	}

	/// Every column the graph holds is an array whose elements hold no array, set, dictionary or class: only the node
	/// records, their lookup, the spellings, which text alone reads, and the names a mock root's lowering hands the node
	/// records of its world, which no fact reads, and the module's store of filled public mock calls' parts, which the
	/// records of each world read and no fact does, the facts of the module's properties, which every world of its tables
	/// shares, and the dispatchers of the world's calls, which the record's store made and no fold reads, hold more.
	private static func expectFlatColumns(of graph: TypeFactsGraph) throws {
		let spellings: Set = [
			"graph.nodes", "graph.indexByNode", "readTable", "labelTexts", "labelIDsByText", "fillKeyTexts", "propertyTable", "typeTable", "moduleNames", "declarationLocations",
			// A per-root map that no fold reads.
			"mockRootNames",
			// The module's store of call parts, which no fold reads.
			"publicMockCallParts",
			// The module's columns of the world's mode, one reference every world of the mode shares once its set freezes.
			"moduleColumns",
			// The runs of rows of what each node is and how it builds its edges: the world's own, and the module's it reads,
			// each held by one reference every world that reads it shares (`TypeFactsWorldEdgeRows`).
			"edgeRows.runs",
			// The facts of the module's properties, in runs every world of the module's tables shares.
			"propertyFacts",
			// The dispatchers of each call that passes fills, each array the record's store's, which no fold reads.
			"callDispatchers",
		]
		var columnCount = 0
		// The graph holds its columns behind one reference, `storage`, so that a copy of it is one word: its columns are that
		// reference's stored properties.
		let storage = try #require(Mirror(reflecting: graph).children.first { $0.label == "storage" }?.value)
		#expect(Mirror(reflecting: graph).children.count == 1)
		// The storage holds its columns in one value, `fields`, which a change copies and sets whole: its columns are that
		// value's stored properties.
		let fields = try #require(Mirror(reflecting: storage).children.first { $0.label == "fields" }?.value)
		#expect(Mirror(reflecting: storage).children.count == 1)
		var stack: [(path: String, value: Any)] = Mirror(reflecting: fields).children.map { ($0.label ?? "", $0.value) }
		while let (path, value) = stack.popLast() {
			guard !spellings.contains(path) else { continue }
			let mirror = Mirror(reflecting: value)
			switch mirror.displayStyle {
			case .collection:
				columnCount += 1
				for element in mirror.children {
					#expect(!holdsReference(element.value), "\(path) holds an element that holds an array, a set, a dictionary or a class")
				}
			case .struct:
				stack.append(contentsOf: mirror.children.map { ("\(path).\($0.label ?? "")", $0.value) })
			case .class where path == "graph.storage" || path == "graph.components":
				// The graph holds its arrays behind two references, which every copy of it shares: the arrays its build makes, and
				// its components, which it replaces whole when it numbers them again (`OrderedGraph.Components`). Its columns are
				// the arrays those references hold, under the graph's own path.
				stack.append(contentsOf: mirror.children.map { ("graph.\($0.label ?? "")", $0.value) })
			case .class, .dictionary, .set:
				Issue.record("\(path) is a \(String(describing: mirror.displayStyle)), not a flat column")
			case .enum, .optional, .tuple, .foreignReference, nil:
				break
			@unknown default:
				Issue.record("\(path) is of a kind this test does not know")
			}
		}
		#expect(columnCount > 0)
	}

	private static func holdsReference(_ value: Any) -> Bool {
		let mirror = Mirror(reflecting: value)
		switch mirror.displayStyle {
		case .collection, .dictionary, .set, .class, .foreignReference:
			return true
		case .struct, .tuple, .enum, .optional:
			return mirror.children.contains { holdsReference($0.value) }
		case nil:
			return false
		@unknown default:
			return true
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsOwedFactsOncePerDeclaration_whenChainOfDeclarationsGrows() async throws {
		// Each declaration of a chain instantiates the next, so the last has every other one above it. The owed facts are
		// found once for the world: a visit per declaration, n + 1 for n links beneath the root (no fill is built here), where
		// a walk up each declaration's parents visited n² parents.
		var visitsByLength = [[Int]]()
		for length in [8, 32] {
			var types = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let link0: Link0"])]
			for link in 0..<length {
				let declarations = link + 1 < length ? ["@Instantiated let link\(link + 1): Link\(link + 1)"] : []
				types.append(seamFixtureType(named: "Link\(link)", isFinalClass: true, declarations: declarations))
			}
			let workLog = GenerationWorkLog(of: [.findingOwedFacts])
			_ = try await GenerationWork.$observer.withValue(workLog.observer) { [types] in
				var filesToDelete = [URL]()
				defer {
					for file in filesToDelete {
						try? FileManager.default.removeItem(at: file)
					}
				}
				return try await executeSafeDIToolTest(swiftFileContent: types.mockingRoots() + [unrelatedLibraryType], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			var visits = [Int]()
			for work in workLog.recorded where work.step == .findingOwedFacts {
				visits.append(work.elementCount)
			}
			visitsByLength.append(visits)
		}
		// The first two worlds, of one declaration each, are those of the module’s unrelated library type.
		#expect(visitsByLength == [[1, 1, 9], [1, 1, 33]])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_hashesNoValueForTypeRenameBuilds_whenRootRenamesItsValueAgain() async throws {
		// Each rename is a leaf of the world, and the type it builds is its property's instantiated type, which the root's
		// record holds by ID (`ScopeRecord.instantiatedTypeIDs`): the world hashes no value for it. The 13 values each rename
		// still costs are values other facts read by value; reading the type by value made it 14, and looking each of a
		// property's forms up again for every fact that names it made it 18.
		var valuesHashedByRenames = [Int: Int]()
		for renameCount in [4, 8] {
			var declarations = ["@Instantiated let session: Session"]
			for rename in 0..<renameCount {
				declarations.append("@Received(fulfilledByDependencyNamed: \"session\", ofType: Session.self) let session\(rename): Session")
			}
			let types = [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: declarations),
				seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
			]
			let workTotals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(workTotals.observer) { [types] in
				var filesToDelete = [URL]()
				defer {
					for file in filesToDelete {
						try? FileManager.default.removeItem(at: file)
					}
				}
				return try await executeSafeDIToolTest(swiftFileContent: types.mockingRoots() + [unrelatedLibraryType], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			var valuesHashed = 0
			for work in workTotals.recorded where work.step == .hashingWorldValues {
				valuesHashed += work.elementCount
			}
			valuesHashedByRenames[renameCount] = valuesHashed
		}
		#expect(valuesHashedByRenames[8, default: 0] - valuesHashedByRenames[4, default: 0] == 4 * 13, "\(valuesHashedByRenames)")
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_hashesWorldValuesInFixedWorkPerDeclaration_whenChainOfDeclarationsGrows() async throws {
		// A world gives each value its records hold their own ID, by value, where it reads it, since no record is given IDs
		// for the facts when its table is frozen: a table no world is built from interns nothing for them. Each declaration
		// of a chain instantiates the next, receives a value the root shares, a rename of it and a value only if available,
		// so the values a world hashes grow with its declarations, a fixed number per declaration at 64 links and at 1,024.
		var hashedPerDeclaration = [Double]()
		for length in [64, 1_024] {
			var types = [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let link0: Link0"]),
				seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Banner", isFinalClass: true, declarations: []),
			]
			for link in 0..<length {
				var declarations = [
					"@Received let session: Session",
					"@Received(fulfilledByDependencyNamed: \"session\", ofType: Session.self) let renamedSession: Session",
					"@Received(onlyIfAvailable: true) let banner: Banner?",
				]
				if link + 1 < length {
					declarations.append("@Instantiated let link\(link + 1): Link\(link + 1)")
				}
				types.append(seamFixtureType(named: "Link\(link)", isFinalClass: true, declarations: declarations))
			}
			let workTotals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(workTotals.observer) { [types] in
				var filesToDelete = [URL]()
				defer {
					for file in filesToDelete {
						try? FileManager.default.removeItem(at: file)
					}
				}
				return try await executeSafeDIToolTest(swiftFileContent: types.mockingRoots() + [unrelatedLibraryType], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			var worlds = 0
			var valuesHashed = 0
			for work in workTotals.recorded where work.step == .hashingWorldValues {
				worlds += work.timesRecorded
				valuesHashed += work.elementCount
			}
			#expect(worlds > 0)
			hashedPerDeclaration.append(Double(valuesHashed) / Double(length + 3))
		}
		#expect(hashedPerDeclaration[1] <= hashedPerDeclaration[0] * 1.05, "\(hashedPerDeclaration)")
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_holdsWorldFactsInFixedElementsPerDeclaration_whenChainOfDeclarationsGrows() async throws {
		// Each declaration of a chain instantiates the next, so the first has every other one beneath it. The world's
		// columns hold a fixed number of elements per declaration at 64 links and at 1,024, where a column of the types
		// each subtree builds held the declarations squared over 128 words, which only a test's report read.
		var elementsPerDeclaration = [Double]()
		for length in [64, 1_024] {
			var types = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let link0: Link0"])]
			for link in 0..<length {
				let declarations = link + 1 < length ? ["@Instantiated let link\(link + 1): Link\(link + 1)"] : []
				types.append(seamFixtureType(named: "Link\(link)", isFinalClass: true, declarations: declarations))
			}
			let workLog = GenerationWorkLog(of: [.holdingWorldFacts])
			_ = try await GenerationWork.$observer.withValue(workLog.observer) { [types] in
				var filesToDelete = [URL]()
				defer {
					for file in filesToDelete {
						try? FileManager.default.removeItem(at: file)
					}
				}
				return try await executeSafeDIToolTest(swiftFileContent: types.mockingRoots() + [unrelatedLibraryType], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			var elements = [Int]()
			for work in workLog.recorded where work.step == .holdingWorldFacts {
				elements.append(work.elementCount)
			}
			#expect(elements.count == 3)
			elementsPerDeclaration.append(Double(elements.reduce(0, +)) / Double(length + 1))
		}
		#expect(elementsPerDeclaration[1] <= elementsPerDeclaration[0] * 1.05, "\(elementsPerDeclaration)")
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_ordersCycleParametersInWorkThatGrowsWithChain_whenChainInsideLazyCycleGrows() async throws {
		// `Cycle` instantiates the first of a chain of features and holds an instantiator of `Reopener`, which declares
		// `service` again and instantiates `Cycle` again, so every feature is built inside the function the lazy cycle closes
		// on, which takes `service`, received by the last feature, as a parameter. Each walk that orders a function's
		// parameters counts the declarations it visits, down the chain to that receive, and takes the graph's map from
		// labels to IDs as shared; a map of every label built again for each function counts every label at each, which
		// grew with the square of the chain. The root is laid out from its node records, whose world orders the parameters.
		var workByLength = [Int]()
		for length in [8, 32] {
			var types = [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let service: Service", "@Instantiated let cycle: Cycle"]),
				seamFixtureType(named: "Service", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Cycle", isFinalClass: true, declarations: ["@Instantiated let feature0: Feature0", "@Instantiated let reopenerBuilder: Instantiator<Reopener>"]),
				seamFixtureType(named: "Reopener", isFinalClass: true, declarations: ["@Instantiated let service: Service", "@Instantiated let cycle: Cycle"]),
			]
			for feature in 0..<length {
				let declarations = feature + 1 < length ? ["@Instantiated let feature\(feature + 1): Feature\(feature + 1)"] : ["@Received let service: Service"]
				types.append(seamFixtureType(named: "Feature\(feature)", isFinalClass: true, declarations: declarations))
			}
			let workTotals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(workTotals.observer) { [types] in
				var filesToDelete = [URL]()
				defer {
					for file in filesToDelete {
						try? FileManager.default.removeItem(at: file)
					}
				}
				return try await executeSafeDIToolTest(swiftFileContent: types.mockingRoots() + [unrelatedLibraryType], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			var work = 0
			for counted in workTotals.recorded where counted.step == .orderingCycleParameters {
				work += counted.elementCount
			}
			workByLength.append(work)
		}
		// Linear: a walk orders only the labels its caller takes and crosses the chain of features, which receive nothing,
		// in one step to the one that receives, and a function no cycle closes on is asked nothing, nor is any world without
		// a cycle, which has no cycle facts to ask with, and the closers of a cycle both families open are asked
		// once, by the line's closer entries. With no tree, only the root's world orders its cycle parameters, and the
		// chain adds none: the work stays at the cycle's own two labels.
		#expect(workByLength == [2, 2])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_sizesEachWorldsFoldsByWhatItReads_whenUnrelatedRootDoublesModulesLabels() async throws {
		// Every root instantiates the first link of one chain of 64, and `AUnrelated`, built first, instantiates 128 labels no
		// other root reads, twice the labels and reads the chain's worlds share. A world numbers its reads and labels with the
		// module's IDs, so a fold whose columns spanned the module's IDs grew with that root in every world built after it: the
		// unrelated root adds its own world's columns alone, at 4 roots as at 16.
		let length = 64
		let unrelatedLabelCount = 128
		var unrelatedRootsColumns = [Int]()
		for rootCount in [4, 16] {
			var columnsByShape = [Int]()
			for hasUnrelatedRoot in [false, true] {
				var types = [String]()
				if hasUnrelatedRoot {
					types.append(seamFixtureType(named: "AUnrelated", isRoot: true, isFinalClass: true, declarations: (0..<unrelatedLabelCount).map { "@Instantiated let unrelated\($0): Leaf" }))
					types.append(seamFixtureType(named: "Leaf", isFinalClass: true, declarations: []))
				}
				for root in 0..<rootCount {
					types.append(seamFixtureType(named: "Root\(root)", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let link0: Link0"]))
				}
				for link in 0..<length {
					let declarations = link + 1 < length ? ["@Instantiated let link\(link + 1): Link\(link + 1)"] : []
					types.append(seamFixtureType(named: "Link\(link)", isFinalClass: true, declarations: declarations))
				}
				let workTotals = GenerationWorkTotals()
				_ = try await GenerationWork.$observer.withValue(workTotals.observer) { [types] in
					var filesToDelete = [URL]()
					defer {
						for file in filesToDelete {
							try? FileManager.default.removeItem(at: file)
						}
					}
					return try await executeSafeDIToolTest(swiftFileContent: types.mockingRoots() + [unrelatedLibraryType], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
				}
				var columns = 0
				for work in workTotals.recorded where work.step == .sizingWorldFoldColumns {
					columns += work.elementCount
				}
				columnsByShape.append(columns)
			}
			#expect(columnsByShape[0] > 0)
			unrelatedRootsColumns.append(columnsByShape[1] - columnsByShape[0])
		}
		#expect(unrelatedRootsColumns[0] > 0)
		#expect(unrelatedRootsColumns[1] == unrelatedRootsColumns[0], "\(unrelatedRootsColumns)")
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_hidesOneColumnPerBindingOfLabel_whenTypesSharingLabelGrow() async throws {
		// Each `Screen<i>` binds `model` and builds a `Panel` that receives it only if available, and a `Holder<i>` that binds
		// `model` to a type of its own. The fold of receives only if available has one column, `Panel`'s receive, and each
		// of the 2n bindings of `model` hides it once. Hiding every property declared under the label, each binding hid
		// n + 2 columns, which grew with n².
		var hiddenColumnsByLength = [Int]()
		for length in [8, 32] {
			var types = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (0..<length).map { "@Instantiated let screen\($0): Screen\($0)" })]
			for index in 0..<length {
				types.append(seamFixtureType(named: "Screen\(index)", isFinalClass: true, declarations: ["@Instantiated let model: Model", "@Instantiated let panel: Panel", "@Instantiated let holder: Holder\(index)"]))
				types.append(seamFixtureType(named: "Holder\(index)", isFinalClass: true, declarations: ["@Instantiated let model: Decoy\(index)"]))
				types.append(seamFixtureType(named: "Decoy\(index)", isFinalClass: true, declarations: []))
			}
			types.append(seamFixtureType(named: "Model", isFinalClass: true, declarations: []))
			types.append(seamFixtureType(named: "Panel", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let model: Model?"]))
			let workTotals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(workTotals.observer) { [types] in
				var filesToDelete = [URL]()
				defer {
					for file in filesToDelete {
						try? FileManager.default.removeItem(at: file)
					}
				}
				return try await executeSafeDIToolTest(swiftFileContent: types.mockingRoots() + [unrelatedLibraryType], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: length != 8)
			}
			var hiddenColumns = 0
			for work in workTotals.recorded where work.step == .hidingOnlyIfAvailableReceives {
				hiddenColumns += work.elementCount
			}
			hiddenColumnsByLength.append(hiddenColumns)
		}
		#expect(hiddenColumnsByLength == [16, 64])
	}

	// MARK: Private

	/// What one run of `generate` produced, compared whole: the generated files, the warnings and the error, each as
	/// text, and the module info written, as JSON with its fixture directory and the checksum that spells it set aside.
	private struct ModuleDeclarationOutcome: Equatable {
		let generatedFiles: [String: String]
		let warnings: [String]
		let error: String?
		let moduleInfo: String?

		var isRejected: Bool {
			error != nil
		}
	}

	/// The orders the module declaration ID renumbering test numbers in: as the freeze does, reversed, and rotated by one.
	private enum ModuleDeclarationIDOrder: CaseIterable {
		case identity
		case reversed
		case rotated

		func positions(count: Int) -> [Int] {
			switch self {
			case .identity:
				Array(0..<count)
			case .reversed:
				Array((0..<count).reversed())
			case .rotated:
				(0..<count).map { ($0 + 1) % count }
			}
		}
	}

	/// Six types whose worlds share declarations across parents: a root with a mock, a seam with a mock, two types each
	/// built by two parents, and a leaf, so that production's, the seam's and the mocks' freezes each number shared
	/// declarations. Where `rejecting`, the leaf receives a property no path provides.
	private static func moduleDeclarationFixture(rejecting: Bool) -> [String] {
		[
			"""
			@Instantiable(isRoot: true, generateMock: true)
			public final class AppRoot: Instantiable {
			    public init(feature: Feature, settings: Settings, seam: SeamScreen) {
			        self.feature = feature
			        self.settings = settings
			        self.seam = seam
			    }

			    @Instantiated let feature: Feature
			    @Instantiated let settings: Settings
			    @Instantiated let seam: SeamScreen
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Feature: Instantiable {
			    public init(store: Store, settings: Settings) {
			        self.store = store
			        self.settings = settings
			    }

			    @Instantiated let store: Store
			    @Received let settings: Settings
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Settings: Instantiable {
			    public init(store: Store) {
			        self.store = store
			    }

			    @Instantiated let store: Store
			}
			""",
			"""
			@Instantiable(generateDependencyTree: true, generateMock: true)
			public final class SeamScreen: Instantiable {
			    public init(store: Store, settings: Settings) {
			        self.store = store
			        self.settings = settings
			    }

			    @Instantiated let store: Store
			    @Instantiated let settings: Settings
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Store: Instantiable {
			    public init(leaf: Leaf) {
			        self.leaf = leaf
			    }

			    @Instantiated let leaf: Leaf
			}
			""",
			rejecting
				? """
				@Instantiable(generateMock: true)
				public final class Leaf: Instantiable {
				    public init(missing: Missing) {
				        self.missing = missing
				    }

				    @Received let missing: Missing
				}
				"""
				: """
				@Instantiable(generateMock: true)
				public final class Leaf: Instantiable {
				    public init() {}
				}
				""",
		]
	}

	/// What `generate` produces for `types`, and for the files of `swiftFileContentByFilePath`: in a module named `App`,
	/// which writes its module info, where `namesModule`. Generated files are keyed by the type each extends, since a
	/// file's name follows the fixture file that declares the type.
	private static func outcome(of types: [String], swiftFileContentByFilePath: [String: String], namesModule: Bool) async throws -> ModuleDeclarationOutcome {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		do {
			let output = try await executeSafeDIToolTest(
				swiftFileContent: types,
				swiftFileContentByFilePath: swiftFileContentByFilePath,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				skipCompileVerification: true,
				moduleMembershipArguments: namesModule ? ["--module-name", "App"] : [],
			)
			// Each run writes its fixtures in a directory of its own, which the module info and diagnostics spell.
			let fixtureDirectory = try #require(output.fixtures.writtenPaths.first.map { URL(fileURLWithPath: $0).deletingLastPathComponent().path })
			// The module info as JSON, without the checksum of its own entry, which the fixture directory's spelling moves.
			let moduleInfo = try output.moduleInfoFile.map { file in
				var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(file)) as? [String: Any])
				object["ownEntryChecksum"] = nil
				let json = try String(decoding: JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes]), as: UTF8.self)
				return json.replacingOccurrences(of: fixtureDirectory, with: "FIXTURES")
			}
			var generatedFiles = [String: String]()
			for (fileName, code) in output.generatedFiles ?? [:] {
				let kind = fileName.hasSuffix("+SafeDIMock.swift") ? "mock" : "code"
				let extendedType = code.firstMatch(of: #/extension (\w+) \{/#).map { String($0.output.1) } ?? fileName
				generatedFiles["\(extendedType) \(kind)"] = code
			}
			return ModuleDeclarationOutcome(generatedFiles: generatedFiles, warnings: output.warnings.map { withoutFixtureDirectories("\($0)") }, error: nil, moduleInfo: moduleInfo)
		} catch {
			return ModuleDeclarationOutcome(generatedFiles: [:], warnings: [], error: withoutFixtureDirectories("\(error)"), moduleInfo: nil)
		}
	}

	/// `text` with the directory of each Swift file it spells left out, which differs from run to run.
	private static func withoutFixtureDirectories(_ text: String) -> String {
		text.replacing(#/[^\s:"]*/(?=[^/\s:"]+\.swift)/#, with: "")
	}
}
