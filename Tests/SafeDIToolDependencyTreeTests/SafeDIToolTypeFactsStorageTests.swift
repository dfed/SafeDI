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
			_ = try await ConstructionMemoOracle.$observer.withValue(TaskLocalFunction { _, _, report in continuation.yield(report) }) { [types] in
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
			#expect(report.places.count == (1 << layerCount) + 1)
			elementsPerNodeAndEdge.append(Double(report.columnElementCount) / Double(report.nodes.count + report.edgeCount))
		}

		// About 39 elements per node and edge at four layers and at eight, every column counted, the variants' and the
		// read and label runs included: each edge's facts are seven, each binding's eleven, and every node binds its
		// children.
		#expect(elementsPerNodeAndEdge.allSatisfy { $0 <= 44 }, "\(elementsPerNodeAndEdge)")
		#expect(elementsPerNodeAndEdge[1] <= elementsPerNodeAndEdge[0], "\(elementsPerNodeAndEdge)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesSharedDeclarationAndLabelOneModuleID_whenTwoRootsGiveThemDifferentWorldIDs() async throws {
		// `First` reaches `first` before `shared`, `Second` reaches `shared` first, so the two worlds number `shared`, and
		// the declaration of `leaf` beneath it, apart. The module's IDs of both are one.
		let types = [
			seamFixtureType(named: "First", isRoot: true, declarations: ["@Instantiated let first: Leaf", "@Instantiated let shared: Shared"]),
			seamFixtureType(named: "Second", isRoot: true, declarations: ["@Instantiated let shared: Shared"]),
			seamFixtureType(named: "Shared", declarations: ["@Instantiated let leaf: Leaf"]),
			seamFixtureType(named: "Leaf", declarations: []),
		]
		let (stream, continuation) = AsyncStream.makeStream(of: TypeFactsModuleIDsObservation.self)
		_ = try await TypeFactsModuleIDsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		}
		continuation.finish()
		var observationsByRoot = [String: TypeFactsModuleIDsObservation]()
		for await observation in stream {
			observationsByRoot[observation.root] = observation
		}
		let first = try #require(observationsByRoot["First"])
		let second = try #require(observationsByRoot["Second"])
		let firstShared = try #require(first.labels["shared"])
		let secondShared = try #require(second.labels["shared"])
		#expect(firstShared.world != secondShared.world)
		#expect(firstShared.module == secondShared.module)
		let firstLeaf = try #require(first.declarations.first { $0.label == "leaf" }?.ids)
		let secondLeaf = try #require(second.declarations.first { $0.label == "leaf" }?.ids)
		#expect(firstLeaf.world != secondLeaf.world)
		#expect(firstLeaf.module == secondLeaf.module)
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
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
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
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [types] in
				var filesToDelete = [URL]()
				defer {
					for file in filesToDelete {
						try? FileManager.default.removeItem(at: file)
					}
				}
				return try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			continuation.finish()
			var visits = [Int]()
			for await work in stream where work.step == .findingOwedFacts {
				visits.append(work.elementCount)
			}
			visitsByLength.append(visits)
		}
		#expect(visitsByLength == [[9], [33]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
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
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [types] in
				var filesToDelete = [URL]()
				defer {
					for file in filesToDelete {
						try? FileManager.default.removeItem(at: file)
					}
				}
				return try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: length != 8)
			}
			continuation.finish()
			var hiddenColumns = 0
			for await work in stream where work.step == .hidingOnlyIfAvailableReceives {
				hiddenColumns += work.elementCount
			}
			hiddenColumnsByLength.append(hiddenColumns)
		}
		#expect(hiddenColumnsByLength == [16, 64])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_hidesOneRangePerBindingOfLabel_whenReceivesSharingLabelGrow() async throws {
		// As above, and `Panel` also builds n `Slot<j>`, each receiving `model` only if available as a type of its own, so
		// the label's folded receives grow with n beside its 2n bindings. The fold's columns hold each label's receives in
		// one range, which each binding hides in one word here; hiding each of the label's columns, each binding hid n + 1.
		var hiddenWordsByLength = [Int]()
		for length in [8, 32] {
			var types = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (0..<length).map { "@Instantiated let screen\($0): Screen\($0)" })]
			for index in 0..<length {
				types.append(seamFixtureType(named: "Screen\(index)", isFinalClass: true, declarations: ["@Instantiated let model: Model", "@Instantiated let panel: Panel", "@Instantiated let holder: Holder\(index)"]))
				types.append(seamFixtureType(named: "Holder\(index)", isFinalClass: true, declarations: ["@Instantiated let model: Decoy\(index)"]))
				types.append(seamFixtureType(named: "Decoy\(index)", isFinalClass: true, declarations: []))
				types.append(seamFixtureType(named: "Slot\(index)", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let model: SlotModel\(index)?"]))
				types.append(seamFixtureType(named: "SlotModel\(index)", isFinalClass: true, declarations: []))
			}
			types.append(seamFixtureType(named: "Model", isFinalClass: true, declarations: []))
			types.append(seamFixtureType(named: "Panel", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let model: Model?"] + (0..<length).map { "@Instantiated let slot\($0): Slot\($0)" }))
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [types] in
				var filesToDelete = [URL]()
				defer {
					for file in filesToDelete {
						try? FileManager.default.removeItem(at: file)
					}
				}
				return try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: length != 8)
			}
			continuation.finish()
			var hiddenWords = 0
			for await work in stream where work.step == .hidingOnlyIfAvailableReceives {
				hiddenWords += work.elementCount
			}
			hiddenWordsByLength.append(hiddenWords)
		}
		#expect(hiddenWordsByLength == [16, 64])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsOneWorldOfTypeFactsForEverySeam_whenModuleDeclaresManyIndependentSeams() async throws {
		// Each seam instantiates a leaf of its own and an `any Api` the module cannot build, a hole, as the lifelike
		// benchmark's one-seam-per-feature shape does. The seams share no declaration, so a world per seam ran each of a
		// world's passes once per seam, paying each pass's setup for three declarations; one world over every seam runs
		// each pass once, so the worlds built stay the same at 4 seams and at 16.
		var worldsBySeamCount = [Int]()
		for seamCount in [4, 16] {
			var types = ["public protocol Api {}"]
			for seam in 0..<seamCount {
				types.append(seamFixtureType(named: "Leaf\(seam)", isFinalClass: true, declarations: []))
				types.append(seamFixtureType(named: "Seam\(seam)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let leaf: Leaf\(seam)", "@Instantiated let api: any Api"]))
			}
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [types] in
				var filesToDelete = [URL]()
				defer {
					for file in filesToDelete {
						try? FileManager.default.removeItem(at: file)
					}
				}
				return try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true, moduleMembershipArguments: ["--module-name", "Feature"])
			}
			continuation.finish()
			var worlds = 0
			for await work in stream where work.step == .holdingWorldFacts {
				worlds += 1
			}
			worldsBySeamCount.append(worlds)
		}
		#expect(worldsBySeamCount[0] > 0)
		#expect(worldsBySeamCount[1] == worldsBySeamCount[0], "\(worldsBySeamCount)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_foldsNoDeclarationOfReadsFromAbove_whenNoDeclarationReadsFromAbove() async throws {
		// A chain whose declarations only instantiate receives nothing from above, so every fold of what its subtrees
		// receive returns its empty rows without visiting a declaration. The same chain whose last link receives the root's
		// session receives one label from above, and its folds visit the declarations, so the step is counted where it runs.
		var visitedByReceive = [Int]()
		for receivesSession in [false, true] {
			var types = [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let link0: Link0"]),
				seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
			]
			for link in 0..<8 {
				var declarations = link + 1 < 8 ? ["@Instantiated let link\(link + 1): Link\(link + 1)"] : []
				if receivesSession, link == 7 {
					declarations.append("@Received let session: Session")
				}
				types.append(seamFixtureType(named: "Link\(link)", isFinalClass: true, declarations: declarations))
			}
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [types] in
				var filesToDelete = [URL]()
				defer {
					for file in filesToDelete {
						try? FileManager.default.removeItem(at: file)
					}
				}
				return try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			continuation.finish()
			var folds = 0
			var visited = 0
			for await work in stream where work.step == .foldingReadsFromAbove {
				folds += 1
				visited += work.elementCount
			}
			#expect(folds > 0)
			visitedByReceive.append(visited)
		}
		#expect(visitedByReceive[0] == 0)
		#expect(visitedByReceive[1] > 0)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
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
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [types] in
				var filesToDelete = [URL]()
				defer {
					for file in filesToDelete {
						try? FileManager.default.removeItem(at: file)
					}
				}
				return try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			continuation.finish()
			var elements = [Int]()
			for await work in stream where work.step == .holdingWorldFacts {
				elements.append(work.elementCount)
			}
			#expect(elements.count == 1)
			elementsPerDeclaration.append(Double(elements.reduce(0, +)) / Double(length + 1))
		}
		#expect(elementsPerDeclaration[1] <= elementsPerDeclaration[0] * 1.05, "\(elementsPerDeclaration)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_foldsSharedDeclarationsRowsAlikeInEveryWorld_whenTwoRootsReachThemThroughDifferentParents() async throws {
		// Both roots reach `Shared` and its child, which receives what each root declares, through a parent of their own:
		// the second world folds each clean declaration's six rows again, and finds the rows the first world handed the module.
		let types = [
			seamFixtureType(named: "First", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let firstParent: FirstParent"]),
			seamFixtureType(named: "Second", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let secondParent: SecondParent"]),
			seamFixtureType(named: "FirstParent", isFinalClass: true, declarations: ["@Instantiated let shared: Shared"]),
			seamFixtureType(named: "SecondParent", isFinalClass: true, declarations: ["@Instantiated let shared: Shared"]),
			seamFixtureType(named: "Shared", isFinalClass: true, declarations: ["@Instantiated let leaf: Leaf"]),
			seamFixtureType(named: "Leaf", isFinalClass: true, declarations: ["@Received let session: Session"]),
			seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
		]
		let (stream, continuation) = AsyncStream.makeStream(of: TypeFactsModuleReadsObservation.self)
		_ = try await TypeFactsModuleReadsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		}
		continuation.finish()
		var comparedRows = [String: [String]]()
		for await observation in stream {
			#expect(observation.held == observation.folded, "\(observation.declaration) \(observation.row)")
			comparedRows[observation.row, default: []].append(observation.declaration)
		}
		#expect(comparedRows.keys.sorted() == ["onlyIfAvailableUnwrapped", "reads", "received", "required", "requiredAliasFulfilling", "requiredIncludingFills"])
		#expect(comparedRows["received"]?.count == 3)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_holdsDeclaredEdgesOncePerDeclaration_whenRootsSharingChainOfDeclarationsGrow() async throws {
		// Every root instantiates the first link of one chain of 256, so each root's world reaches every link: the module
		// holds each link's declared edges once, so four times the roots add only their own declarations.
		let length = 256
		var elementsPerDeclaration = [Double]()
		for rootCount in [4, 16] {
			var types = [String]()
			for root in 0..<rootCount {
				types.append(seamFixtureType(named: "Root\(root)", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let link0: Link0"]))
			}
			for link in 0..<length {
				let declarations = link + 1 < length ? ["@Instantiated let link\(link + 1): Link\(link + 1)"] : []
				types.append(seamFixtureType(named: "Link\(link)", isFinalClass: true, declarations: declarations))
			}
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [types] in
				var filesToDelete = [URL]()
				defer {
					for file in filesToDelete {
						try? FileManager.default.removeItem(at: file)
					}
				}
				return try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			continuation.finish()
			var elements = 0
			for await work in stream where work.step == .holdingModuleGraphColumns {
				elements += work.elementCount
			}
			elementsPerDeclaration.append(Double(elements) / Double(length + rootCount))
		}
		#expect(elementsPerDeclaration[0] > 0)
		#expect(elementsPerDeclaration[1] <= elementsPerDeclaration[0] * 1.05, "\(elementsPerDeclaration)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysModuleColumnsOutAlike_whenRootsSharingDeclarationsAreDeclaredInAnyOrder() async throws {
		// Six roots each reach a different run of the shared links, which receive what their root instantiates, so the
		// module first meets each link and each read through whichever root it builds first.
		var types = (0..<6).map { root in
			seamFixtureType(
				named: "Root\(root)",
				isRoot: true,
				isFinalClass: true,
				declarations: ["@Instantiated let session\(root): Session\(root)", "@Instantiated let link\(root): Link\(root)"],
			)
		}
		for link in 0..<6 {
			let next = link + 1 < 6 ? ["@Instantiated let link\(link + 1): Link\(link + 1)"] : []
			let received = (0...link).map { "@Received(onlyIfAvailable: true) let session\($0): Session\($0)?" }
			types.append(seamFixtureType(named: "Link\(link)", isFinalClass: true, declarations: received + next))
			types.append(seamFixtureType(named: "Session\(link)", isFinalClass: true, declarations: []))
		}
		var layouts = [[String]]()
		for order in [Array(0..<6), [3, 5, 0, 4, 1, 2], Array((0..<6).reversed())] {
			let ordered = order.map { types[$0] } + types[6...]
			let (stream, continuation) = AsyncStream.makeStream(of: TypeFactsModuleColumnsObservation.self)
			_ = try await TypeFactsModuleColumnsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolTest(swiftFileContent: ordered, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			continuation.finish()
			var layout = [String]()
			for await observation in stream where !observation.forMockGeneration {
				layout += observation.layout
			}
			layouts.append(layout)
		}
		#expect(layouts[0].contains { $0.hasPrefix("read ") })
		#expect(layouts[1] == layouts[0])
		#expect(layouts[2] == layouts[0])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesRecordTheSameDeclaredEdgesInEveryWorld_whenOneRootInstantiatesAnother() async throws {
		// `Outer` instantiates the root `Inner`, so `Inner`'s record is a world's root and another world's child, and the
		// shared `Shared` a declaration both worlds reach.
		let types = [
			seamFixtureType(named: "Outer", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let inner: Inner"]),
			seamFixtureType(named: "Inner", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let shared: Shared", "@Instantiated let leaf: Leaf"]),
			seamFixtureType(named: "Shared", isFinalClass: true, declarations: ["@Instantiated let leaf: Leaf"]),
			seamFixtureType(named: "Leaf", isFinalClass: true, declarations: []),
		]
		let (stream, continuation) = AsyncStream.makeStream(of: TypeFactsModuleGraphObservation.self)
		_ = try await TypeFactsModuleGraphObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		}
		continuation.finish()
		var comparisons = [(declaration: String, comparison: TypeFactsModuleGraphObservation.Comparison, held: [String])]()
		for await observation in stream {
			#expect(observation.held == observation.taken, "\(observation.declaration) \(observation.comparison)")
			comparisons.append((observation.declaration, observation.comparison, observation.held))
		}
		#expect(comparisons.contains { $0.comparison == .rootAgainstChild && $0.held.count == 2 })
		#expect(comparisons.contains { $0.comparison == .laterWorld && $0.held.count == 1 })
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_holdsReadColumnsOncePerDeclaration_whenRootsSharingChainOfDeclarationsGrow() async throws {
		// Every root instantiates the first link of one chain of 256, so each root's world reaches every link. What the
		// links read and receive from above is the same in every world, so the module holds it once per link: four times
		// the roots add only their own declarations, where each world held every link's columns again.
		let length = 256
		var elementsPerDeclaration = [Double]()
		for rootCount in [4, 16] {
			var types = [String]()
			for root in 0..<rootCount {
				types.append(seamFixtureType(named: "Root\(root)", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let link0: Link0"]))
			}
			for link in 0..<length {
				let declarations = link + 1 < length ? ["@Instantiated let link\(link + 1): Link\(link + 1)"] : []
				types.append(seamFixtureType(named: "Link\(link)", isFinalClass: true, declarations: declarations))
			}
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [types] in
				var filesToDelete = [URL]()
				defer {
					for file in filesToDelete {
						try? FileManager.default.removeItem(at: file)
					}
				}
				return try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			continuation.finish()
			var elements = 0
			for await work in stream where work.step == .holdingReadColumns {
				elements += work.elementCount
			}
			#expect(elements > 0)
			elementsPerDeclaration.append(Double(elements) / Double(length + rootCount))
		}
		#expect(elementsPerDeclaration[1] <= elementsPerDeclaration[0] * 1.25, "\(elementsPerDeclaration)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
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
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [types] in
				var filesToDelete = [URL]()
				defer {
					for file in filesToDelete {
						try? FileManager.default.removeItem(at: file)
					}
				}
				return try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			continuation.finish()
			var worlds = 0
			var valuesHashed = 0
			for await work in stream where work.step == .hashingWorldValues {
				worlds += 1
				valuesHashed += work.elementCount
			}
			#expect(worlds > 0)
			hashedPerDeclaration.append(Double(valuesHashed) / Double(length + 3))
		}
		#expect(hashedPerDeclaration[1] <= hashedPerDeclaration[0] * 1.05, "\(hashedPerDeclaration)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_hashesNoValueForTypeRenameBuilds_whenRootRenamesItsValueAgain() async throws {
		// Each rename is a leaf of the world, and the type it builds is its property's instantiated type, which the root's
		// record holds by ID (`ScopeRecord.instantiatedTypeIDs`): the world hashes no value for it. The 18 values each rename
		// still costs are values other facts read by value; reading the type by value made it 19.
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
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [types] in
				var filesToDelete = [URL]()
				defer {
					for file in filesToDelete {
						try? FileManager.default.removeItem(at: file)
					}
				}
				return try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			continuation.finish()
			var valuesHashed = 0
			for await work in stream where work.step == .hashingWorldValues {
				valuesHashed += work.elementCount
			}
			valuesHashedByRenames[renameCount] = valuesHashed
		}
		#expect(valuesHashedByRenames[8, default: 0] - valuesHashedByRenames[4, default: 0] == 4 * 18, "\(valuesHashedByRenames)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_ordersCycleParametersInWorkThatGrowsWithChain_whenChainInsideLazyCycleGrows() async throws {
		// `Cycle` instantiates the first of a chain of features and holds an instantiator of `Reopener`, which declares
		// `service` again and instantiates `Cycle` again, so every feature is built inside the function the lazy cycle closes
		// on, which takes `service`, received by the last feature, as a parameter. Each walk that orders a function's
		// parameters counts the declarations it visits, down the chain to that receive, and takes the graph's map from
		// labels to IDs as shared; a map of every label built again for each function counts every label at each, which
		// grew with the square of the chain. `Folder`, built by value and holding an instantiator of its own type, keeps the
		// root from node records (`cycleReentersTypeAsAnotherProperty`), so the plan orders the parameters.
		var workByLength = [Int]()
		for length in [8, 32] {
			var types = [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let service: Service", "@Instantiated let cycle: Cycle", "@Instantiated let folder: Folder"]),
				seamFixtureType(named: "Service", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Folder", isFinalClass: true, declarations: ["@Instantiated let subfolderBuilder: Instantiator<Folder>"]),
				seamFixtureType(named: "Cycle", isFinalClass: true, declarations: ["@Instantiated let feature0: Feature0", "@Instantiated let reopenerBuilder: Instantiator<Reopener>"]),
				seamFixtureType(named: "Reopener", isFinalClass: true, declarations: ["@Instantiated let service: Service", "@Instantiated let cycle: Cycle"]),
			]
			for feature in 0..<length {
				let declarations = feature + 1 < length ? ["@Instantiated let feature\(feature + 1): Feature\(feature + 1)"] : ["@Received let service: Service"]
				types.append(seamFixtureType(named: "Feature\(feature)", isFinalClass: true, declarations: declarations))
			}
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [types] in
				var filesToDelete = [URL]()
				defer {
					for file in filesToDelete {
						try? FileManager.default.removeItem(at: file)
					}
				}
				return try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			continuation.finish()
			var work = 0
			for await counted in stream where counted.step == .orderingCycleParameters {
				work += counted.elementCount
			}
			workByLength.append(work)
		}
		// Linear: a walk orders only the labels its caller takes and crosses the chain of features, which receive nothing,
		// in one step to the one that receives, and a function no cycle closes on is asked nothing, nor is any world without
		// a cycle, which has no cycle facts to ask with, and the closers of a cycle both families open are asked
		// once, by the line's closer entries.
		#expect(workByLength == [18, 42])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_ordersNoCycleParametersAndHasNoCycleFacts_whenTreeHoldsNoCycle() async throws {
		// A hub whose paths double at each layer holds no cycle, so its world has no cycle facts, and nothing can ask it the
		// order of a function's parameters: the step counts no work, however many paths the tree has. The lifelike root,
		// whose screens open each other, has them, so the check is not of a world that never makes them.
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			var filesToDelete = [URL]()
			defer {
				for file in filesToDelete {
					try? FileManager.default.removeItem(at: file)
				}
			}
			return try await executeSafeDIToolTest(swiftFileContent: Self.hubFixture(layerCount: 8), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		}
		continuation.finish()
		var orderingSteps = 0
		for await counted in stream where counted.step == .orderingCycleParameters {
			orderingSteps += 1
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
		_ = try await ConstructionMemoOracle.$observer.withValue(TaskLocalFunction { _, _, report in continuation.yield(report) }) {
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

	/// Every column the graph holds, in its box, is an array whose elements hold no array, set, dictionary or class: only the node
	/// records, their lookup, the spellings, which text alone reads, and the names a mock root's lowering hands the node
	/// records of its world, which no fact reads, hold more.
	private static func expectFlatColumns(of graph: TypeFactsGraph) throws {
		let spellings: Set = [
			"graph.nodes", "graph.indexByNode", "readTable", "labelTexts", "labelIDsByText", "fillKeyTexts", "propertyTable", "typeTable", "moduleNames", "declarationLocations",
			// A per-root map that no fold reads.
			"mockRootNames",
		]
		var columnCount = 0
		// The graph holds its facts in one box (`storage`), the one class it holds, whose columns are read as the graph's.
		var stack = [(path: String, value: Any)]()
		for child in Mirror(reflecting: graph).children {
			if child.label == "storage" {
				stack += Mirror(reflecting: child.value).children.map { ($0.label ?? "", $0.value) }
			} else {
				stack.append((child.label ?? "", child.value))
			}
		}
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
}
