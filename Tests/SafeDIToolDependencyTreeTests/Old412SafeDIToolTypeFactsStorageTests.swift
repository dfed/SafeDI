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
struct Old412SafeDIToolTypeFactsStorageTests: ~Copyable {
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
	mutating func generate_numbersModuleDeclarationsInNoFreezeAfterSeamSignatures_whenModuleGeneratesSeam() async throws {
		// A module that generates a seam and calls no foreign seam with holes freezes its whole map once: the base of its
		// seams' signature passes. Its validated scopes are not frozen, since no tree reads them there. The seam world, whose
		// trees `Root` and `Home` are built from, is that base with the final seam calls overlaid, so `shared`, which both the
		// passes and the seam world reach, keeps the one module declaration ID the base gave it. A second freeze would number
		// every declaration of the seam world again.
		let types = [
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let home: Home", "@Instantiated let shared: Shared"]),
			seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated let shared: Shared"]),
			seamFixtureType(named: "Shared", declarations: []),
		]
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
		#expect(freezeCount == 1)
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
				return try await executeSafeDIToolTest(swiftFileContent: types + [unrelatedLibraryType], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			var visits = [Int]()
			for work in workLog.recorded where work.step == .findingOwedFacts {
				visits.append(work.elementCount)
			}
			visitsByLength.append(visits)
		}
		#expect(visitsByLength == [[9], [33]])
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
				return try await executeSafeDIToolTest(swiftFileContent: types + [unrelatedLibraryType], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: length != 8)
			}
			var hiddenColumns = 0
			for work in workTotals.recorded where work.step == .hidingOnlyIfAvailableReceives {
				hiddenColumns += work.elementCount
			}
			hiddenColumnsByLength.append(hiddenColumns)
		}
		#expect(hiddenColumnsByLength == [16, 64])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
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
			let workTotals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(workTotals.observer) { [types] in
				var filesToDelete = [URL]()
				defer {
					for file in filesToDelete {
						try? FileManager.default.removeItem(at: file)
					}
				}
				return try await executeSafeDIToolTest(swiftFileContent: types + [unrelatedLibraryType], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: length != 8)
			}
			var hiddenWords = 0
			for work in workTotals.recorded where work.step == .hidingOnlyIfAvailableReceives {
				hiddenWords += work.elementCount
			}
			hiddenWordsByLength.append(hiddenWords)
		}
		#expect(hiddenWordsByLength == [16, 64])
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
				return try await executeSafeDIToolTest(swiftFileContent: types + [unrelatedLibraryType], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			var elements = [Int]()
			for work in workLog.recorded where work.step == .holdingWorldFacts {
				elements.append(work.elementCount)
			}
			#expect(elements.count == 1)
			elementsPerDeclaration.append(Double(elements.reduce(0, +)) / Double(length + 1))
		}
		#expect(elementsPerDeclaration[1] <= elementsPerDeclaration[0] * 1.05, "\(elementsPerDeclaration)")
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
					return try await executeSafeDIToolTest(swiftFileContent: types + [unrelatedLibraryType], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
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
				return try await executeSafeDIToolTest(swiftFileContent: types + [unrelatedLibraryType], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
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
				return try await executeSafeDIToolTest(swiftFileContent: types + [unrelatedLibraryType], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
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
				return try await executeSafeDIToolTest(swiftFileContent: types + [unrelatedLibraryType], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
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
