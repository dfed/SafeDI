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

struct Old412SafeDIToolNodeRecordsCycleTests: ~Copyable {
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
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_joinsCapturesOncePerClass_whenChainOfClassesReachesLoopMembersReceivedFunction() async throws {
		// A chain of screens, each opening the next through an `Instantiator`, above the `Flow` of the cell before, whose
		// `_received` function each screen's function reaches. What the functions a class reaches capture is joined once per
		// class and call, so the work grows with the chain: 49 at 20 screens and 89 at 40 (a callee's set leaves out the
		// statements each call of it binds). Walked from each class of the chain, it read the chain's calls once per class,
		// growing with the square of its length.
		var totals = [Int]()
		for chainLength in [20, 40] {
			let workTotals = GenerationWorkTotals()
			let (_, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				try await GenerationWork.$observer.withValue(workTotals.observer) {
					try await executeSafeDIToolTest(
						swiftFileContent: Self.chainAboveLoopMembersReceivedFunction(chainLength: chainLength) + [unrelatedLibraryType],
						buildSwiftOutputDirectory: true,
						filesToDelete: &filesToDelete,
						// The code is what the cells before compare; this one counts how it is laid out.
						skipCompileVerification: true,
					)
				}
			}
			var total = 0
			for work in workTotals.recorded where work.step == .joiningCapturesOfCalledFunctions {
				total += work.elementCount
			}
			totals.append(total)
			#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		}
		#expect(totals == [49, 89])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_solvesTheCycleFunctionsOfARootOnce_whenTwinsPartitionTheCycleApartBeneathLayersOfScreens() async throws {
		// Each screen of a layer instantiates both screens of the next and holds an `Instantiator` of the first screen of the
		// layer above, and each last-layer screen instantiates `TwinFirst`, whose `LazilyInstantiated<Model>` and
		// `TwinSecond`'s `Model` partition the cycle's variants apart; `Model` receives `tag`, which the root and `TwinSecond`
		// declare. The root's labels
		// and its records read the parameters of the cycle's functions, which are solved once for both: solved again for
		// the records, every count doubled. Each function's body is walked once, not once per pass of the solve.
		let work = try await cycleFunctionBodyWork(layerCounts: [2, 3, 4], modelReceivesTag: true, cycleDeclaresTag: true)
		#expect(work == [2: 52, 3: 388, 4: 2_732])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_walksNoCycleFunctionBody_whenTwinsPartitionTheCycleApartBeneathLayersOfScreensAndNothingIsReceived() async throws {
		// The growth check's `LST` row: the shape above where no type receives anything, so every cycle function's
		// parameters are empty and none is solved. Solving them walked every place of every function, which grew with the
		// paths through the layers' links up.
		let work = try await cycleFunctionBodyWork(layerCounts: [2, 3, 4], modelReceivesTag: false)
		#expect(work == [:])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_solvesTheCycleFunctionsOfARootOnce_whenRootAlsoBuildsReceiverOfLabelInFormNoParameterPassesBesideIt() async throws {
		// The shape above where the root also builds `Bystander`, outside the cycle, which receives `tag` only if available
		// as a `LazilyInstantiated<Tag>?`: beside `Model`'s `Tag`, a form one parameter may not pass, so the root solves the
		// cycle's functions for its labels and the records read what it solved. Solved again for the records, every count
		// doubled. Each function's body is walked once, not once per pass of the solve.
		let work = try await cycleFunctionBodyWork(layerCounts: [2, 3, 4], modelReceivesTag: true, cycleDeclaresTag: true, rootBuildsBystander: true)
		#expect(work == [2: 53, 3: 389, 4: 2_733])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_walksNoCycleFunctionBody_whenTwinsReceiveLabelOnlyRootDeclares() async throws {
		// `Model` receives `tag`, which nothing between a function of the cycle and a call that closes on it declares, so no
		// function takes it as a parameter: each body captures the root's. Walked, the bodies counted 45, 345 and 2,489.
		let work = try await cycleFunctionBodyWork(layerCounts: [2, 3, 4], modelReceivesTag: true)
		#expect(work == [:])
	}

	/// The work of `walkingCycleFunctionBodies` in a run over `screensOverTwinCycle(layerCount:modelReceivesTag:)` for each
	/// of `layerCounts`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func cycleFunctionBodyWork(layerCounts: [Int], modelReceivesTag: Bool, cycleDeclaresTag: Bool = false, rootBuildsBystander: Bool = false) async throws -> [Int: Int] {
		var work = [Int: Int]()
		for layerCount in layerCounts {
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: [Self.screensOverTwinCycle(layerCount: layerCount, modelReceivesTag: modelReceivesTag, cycleDeclaresTag: cycleDeclaresTag, rootBuildsBystander: rootBuildsBystander), unrelatedLibraryType],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					// Only the counted work is checked.
					skipCompileVerification: true,
				)
			}
			for counted in workTotals.recorded where counted.step == .walkingCycleFunctionBodies {
				work[layerCount, default: 0] += counted.elementCount
			}
		}
		return work
	}

	// MARK: Private

	/// `layerCount` layers of two screens over a cycle whose member `Model` is declared twice, lazily by `TwinFirst` and by
	/// value by `TwinSecond`, as the growth check's `LST` row lays them out; where `modelReceivesTag`, the root declares a
	/// `tag` that `Model` receives; where `cycleDeclaresTag`, `TwinSecond`, whose `Model` closes the cycle, declares it
	/// again; where `rootBuildsBystander`, the root also builds `Bystander`, outside the cycle, which
	/// receives `tag` only if available as a `LazilyInstantiated<Tag>?`.
	private static func screensOverTwinCycle(layerCount: Int, modelReceivesTag: Bool, cycleDeclaresTag: Bool = false, rootBuildsBystander: Bool = false) -> String {
		var source = """
		@Instantiable public final class Tag: Instantiable {
		    public init() {}
		}

		@Instantiable public final class TwinFirst: Instantiable {
		    @Instantiated let model: LazilyInstantiated<Model>
		    public init(model: LazilyInstantiated<Model>) { self.model = model }
		}

		"""
		source += screen(attribute: "@Instantiable", named: "TwinSecond", properties: [("model", "Model")] + (cycleDeclaresTag ? [("tag", "Tag")] : []))
		source += screen(attribute: "@Instantiable", named: "Model", properties: [("secondBuilder", "Instantiator<TwinSecond>")], received: modelReceivesTag ? [("tag", "Tag")] : [])
		for layer in 0..<layerCount {
			for position in 0..<2 {
				var properties = layer < layerCount - 1 ? (0..<2).map { ("next\($0)", "Layer\(layer + 1)Screen\($0)") } : [("first", "TwinFirst")]
				if layer > 0 {
					properties.append(("parentFlowBuilder", "Instantiator<Layer\(layer - 1)Screen0>"))
				}
				source += screen(attribute: "@Instantiable", named: "Layer\(layer)Screen\(position)", properties: properties)
			}
		}
		if rootBuildsBystander {
			source += """
			@Instantiable public final class Bystander: Instantiable {
			    @Received(onlyIfAvailable: true) let tag: LazilyInstantiated<Tag>?
			    public init(tag: LazilyInstantiated<Tag>?) { self.tag = tag }
			}

			"""
		}
		let rootProperties = (0..<2).map { ("next\($0)", "Layer0Screen\($0)") } + (modelReceivesTag ? [("tag", "Tag")] : []) + (rootBuildsBystander ? [("bystander", "Bystander")] : [])
		return source + screen(attribute: "@Instantiable(isRoot: true)", named: "Root", properties: rootProperties)
	}

	private static func screen(attribute: String, named name: String, properties: [(label: String, type: String)], received: [(label: String, type: String)] = []) -> String {
		let all = properties + received
		return """
		\(attribute) public final class \(name): Instantiable {
		\(properties.map { "    @Instantiated let \($0.label): \($0.type)\n" }.joined())\(received.map { "    @Received let \($0.label): \($0.type)\n" }.joined())    public init(\(all.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(all.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }
		}

		"""
	}

	private var filesToDelete: [URL]

	/// A root opening `L0`, each `Li` opening `Li+1` through an `Instantiator`, and the last opening a `Flow` that holds
	/// `Screen`'s loop of one, whose function takes `session`.
	private static func chainAboveLoopMembersReceivedFunction(chainLength: Int) -> [String] {
		var files = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let l0Builder: Instantiator<L0>"])]
		for index in 0..<chainLength {
			let next = index + 1 < chainLength ? "@Instantiated let l\(index + 1)Builder: Instantiator<L\(index + 1)>" : "@Instantiated let flowBuilder: Instantiator<Flow>"
			files.append(seamFixtureType(named: "L\(index)", isFinalClass: true, declarations: [next]))
		}
		files.append(seamFixtureType(named: "Flow", isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"]))
		files.append(seamFixtureType(named: "Screen", isFinalClass: true, declarations: ["@Received let session: Session", "@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail"]))
		files.append(seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Received let screenBuilder: Instantiator<Screen>"]))
		files.append(seamFixtureType(named: "Session", isFinalClass: true, declarations: []))
		files.append(seamFixtureType(named: "Step", isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"]))
		return files
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_foldsEachVariantsParametersOnce_whenRootHoldsGrowingNumberOfCyclesWhoseMemberIsBuiltTwoWays() async throws {
		// Each family is the shape of `generate_passesValueBuiltAboveCall_whenCycleMemberBuiltTwoWaysReceivesItOnlyIfAvailable`:
		// the root builds a member of a cycle both outside it and through it, and a member reads it only if available.
		var workByFamilyCount = [Int]()
		var laidOutByFamilyCount = [[Bool]]()
		for familyCount in [50, 100, 200, 400] {
			let (work, reports) = try await Self.countingWork(of: .foldingTwoWaysParameters, filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolTest(
					swiftFileContent: [Self.twoWaysFamilies(count: familyCount), unrelatedLibraryType],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
				)
			}
			workByFamilyCount.append(work)
			laidOutByFamilyCount.append(reports.map(\.isLaidOutFromNodeRecords))
		}
		#expect(laidOutByFamilyCount == [[true], [true], [true], [true]])
		// Linear in the families: each variant's parameters are folded once, and the callers of each variant whose tree reads
		// a label from above are asked once, however many calls and places ask for them. Each body with a call that may
		// pass `nil` has its calls indexed by callee once, the root's two calls a family among them, and each member whose type receives a
		// label only if available asks its function's parameters once at its place.
		#expect(workByFamilyCount == [1_851, 3_701, 7_401, 14_801])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsEachMembersParametersReceivedOnlyIfAvailableOnce_whenRootHoldsGrowingNumberOfCyclesWhoseMemberIsBuiltTwoWays() async throws {
		// The families of `generate_foldsEachVariantsParametersOnce_whenRootHoldsGrowingNumberOfCyclesWhoseMemberIsBuiltTwoWays`:
		// each `T1`, a member of a cycle built two ways, receives `t2` only if available, so its place reads its type's
		// dependencies and its function's parameters once and looks its one such label up once among those its type's calls
		// answer with a value, which one fold over the reads of the world's variants finds.
		var workByFamilyCount = [Int]()
		for familyCount in [50, 100, 200, 400] {
			let (work, _) = try await Self.countingWork(of: .readingParametersReceivedOnlyIfAvailable, filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolTest(
					swiftFileContent: [Self.twoWaysFamilies(count: familyCount), unrelatedLibraryType],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
				)
			}
			workByFamilyCount.append(work)
		}
		// Linear in the families, 21 a family: `T1`'s two dependencies, its function's parameters and the one label its type's
		// calls answer with a value, at its place, and the family's 15 reads, each folded once.
		#expect(workByFamilyCount == [1_050, 2_100, 4_200, 8_400])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsOneMembersParametersReceivedOnlyIfAvailableOnce_whenRootHoldsGrowingNumberOfOtherCycles() async throws {
		// One family of `twoWaysFamilies`, whose `T1` is the one member that receives a label only if available, beside a
		// growing number of other cycles, each with a member declared as that same label.
		var workByCycleCount = [Int]()
		for cycleCount in [50, 100, 200, 400] {
			let (work, _) = try await Self.countingWork(of: .readingParametersReceivedOnlyIfAvailable, filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolTest(
					swiftFileContent: [Self.twoWaysFamilies(count: 1, otherCycleCount: cycleCount), unrelatedLibraryType],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
				)
			}
			workByCycleCount.append(work)
		}
		// The family's own 21, whatever else the root holds, and 5 a cycle: the one dependency of each of its two members, read
		// at the member's own place, and the cycle's 3 reads, each folded once.
		#expect(workByCycleCount == [271, 521, 1_021, 2_021])
	}

	@Test(arguments: Old412LazyReceiveLoops.growing)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_asksWhichLabelsEachCallAnswersNilOnce_whenRootsLoopsLabelsLapsOrCallersDouble(growth: Old412LazyReceiveLoops.Growth) async throws {
		// Each loop's `M` receives its labels as lazy wrappers only if available, and one of its loop's types declares the
		// first, so every call of `M` from outside the loop, beneath a root that declares the values, is answered `nil`.
		var workByCount = [Int]()
		var laidOutByCount = [[Bool]]()
		for loops in growth.loops {
			let (work, reports) = try await Self.countingWork(of: .askingWhichLabelsACallAnswersNil, filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolTest(
					swiftFileContent: [loops.swiftFileContent, unrelatedLibraryType],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
				)
			}
			workByCount.append(work)
			laidOutByCount.append(reports.map(\.isLaidOutFromNodeRecords))
		}
		#expect(laidOutByCount == growth.loops.map { Array(repeating: true, count: $0.rootCount) })
		// Linear in each: a root asks about each call it makes once, in one pass over the labels the called type reads.
		#expect(workByCount == growth.expectedWork)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksUpEachReceivedFormOncePerPlace_whenLoopsLabelsDouble() async throws {
		// `M` receives each label only if available and `Root` declares them all: what `M` receives is merged into each place
		// that builds it, less what that place declares, at one look-up per label and place, never one walk of the declared
		// labels per label.
		var workByLabelCount = [Int]()
		for labelCount in [30, 60, 120] {
			let (work, _) = try await Self.countingWork(of: .leavingOutFormsPlaceDeclares, filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolTest(
					swiftFileContent: [Old412LazyReceiveLoops(labelCount: labelCount).swiftFileContent, unrelatedLibraryType],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
				)
			}
			workByLabelCount.append(work)
		}
		// Four look-ups a label, less the one of `tag0` that the loop's own declaration answers: twice the labels, twice the work.
		#expect(workByLabelCount == [119, 239, 479])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_joinsEachVariantsUnansweredLabelsOnce_whenRootHoldsGrowingNumberOfCyclesWhoseBetweenDeclarationIsOfAnotherForm() async throws {
		// Each family is the shape of `generate_passesNilToOptionalParameter_whenNearestDeclarationOfLabelIsOfAnotherForm`:
		// `Detail` closes the cycle on `Screen`'s place, and `Screen`'s function takes `mark`, which `Flow` declares between
		// in another form, so every call passes `nil`. The facts hide `mark` from `Screen` behind `Flow`'s declaration, so
		// the label is ordered among the function's parameters by where the walk of its body first meets a receive of it.
		var workByFamilyCount = [Int]()
		var laidOutByFamilyCount = [[Bool]]()
		for familyCount in [50, 100, 200, 400] {
			let (work, reports) = try await Self.countingWork(of: .joiningCycleLabelsNoCallAnswers, filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolTest(
					swiftFileContent: [Self.otherFormBetweenFamilies(count: familyCount), unrelatedLibraryType],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
				)
			}
			workByFamilyCount.append(work)
			laidOutByFamilyCount.append(reports.map(\.isLaidOutFromNodeRecords))
		}
		#expect(laidOutByFamilyCount == [[true], [true], [true], [true]])
		// Linear in the families: each variant's labels are joined once, however many calls and places ask for them.
		#expect(workByFamilyCount == [100, 200, 400, 800])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsEachTypesReceivesOfOwnLabelOnce_whenRootHoldsGrowingNumberOfCyclesThroughTypeReceivingItsOwnLabel() async throws {
		// Each family is the shape of `generate_passesWhatReceiveOfOwnLabelReads_whenCycleBuildsTypeAgainBeneathItsErasedReceiveOfThatLabel`:
		// `Screen` receives `screen` only if available under its own label, and its `Detail` builds it again, so every body
		// of the cycle's functions asks whether that receive is a nearest declaration of the label.
		var workByFamilyCount = [Int]()
		var laidOutByFamilyCount = [[Bool]]()
		for familyCount in [50, 100, 200, 400] {
			let (work, reports) = try await Self.countingWork(of: .findingReceivesOfOwnLabel, filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolTest(
					swiftFileContent: [Self.ownLabelReceiveFamilies(count: familyCount)],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
				)
			}
			workByFamilyCount.append(work)
			laidOutByFamilyCount.append(reports.map(\.isLaidOutFromNodeRecords))
		}
		#expect(laidOutByFamilyCount == [[true], [true], [true], [true]])
		// Linear in the families: each record's properties are read once, when the record is made, however many bodies ask about its receive.
		#expect(workByFamilyCount == [451, 901, 1_801, 3_601])
	}

	/// A root that builds `count` families of a cycle `Screen -> Detail -> Screen` beneath a `Flow` and beside the root's
	/// own `Screen`, whose `Screen` receives its own label only if available, erased.
	private static func ownLabelReceiveFamilies(count: Int) -> String {
		var rootProperties = [(label: String, type: String)]()
		var families = "public protocol Displayable {}\n"
		for family in 0..<count {
			rootProperties.append((label: "flowx\(family)", type: "Flowx\(family)"))
			rootProperties.append((label: "screenx\(family)", type: "Screenx\(family)"))
			families += """
			@Instantiable public final class Flowx\(family): Instantiable {
			    @Instantiated let screenBuilder: Instantiator<Screenx\(family)>
			    public init(screenBuilder: Instantiator<Screenx\(family)>) { self.screenBuilder = screenBuilder }
			}
			@Instantiable public final class Screenx\(family): Instantiable, Displayable {
			    @Instantiated let detailBuilder: Instantiator<Detailx\(family)>
			    @Received(fulfilledByDependencyNamed: "screenx\(family)", ofType: Screenx\(family).self, onlyIfAvailable: true) let screenx\(family): (any Displayable)?
			    public init(detailBuilder: Instantiator<Detailx\(family)>, screenx\(family): (any Displayable)?) { self.detailBuilder = detailBuilder; self.screenx\(family) = screenx\(family) }
			}
			@Instantiable public final class Detailx\(family): Instantiable {
			    @Instantiated let screenBuilder: Instantiator<Screenx\(family)>
			    public init(screenBuilder: Instantiator<Screenx\(family)>) { self.screenBuilder = screenBuilder }
			}

			"""
		}
		return Self.root(holding: rootProperties) + families
	}

	/// A root that instantiates each of `rootProperties`.
	private static func root(holding rootProperties: [(label: String, type: String)]) -> String {
		let declarations = rootProperties.map { "    @Instantiated let \($0.label): \($0.type)\n" }.joined()
		let parameters = rootProperties.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
		let assignments = rootProperties.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")
		return """
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		\(declarations)    public init(\(parameters)) { \(assignments) }
		}

		"""
	}

	/// A root that builds `count` families of a cycle `Screen -> Flow -> Detail -> Screen`, whose `Flow` forwards
	/// `mark: Mark?` and whose `Detail` receives `mark: Stamp?` only if available. Each `Detail` builds its `Screen` as the
	/// root's property of it, so its call closes the cycle on the root's place.
	private static func otherFormBetweenFamilies(count: Int) -> String {
		var rootProperties = [(label: String, type: String)]()
		var families = ""
		for family in 0..<count {
			rootProperties.append((label: "screenBuilderx\(family)", type: "Instantiator<Screenx\(family)>"))
			families += """
			@Instantiable public final class Screenx\(family): Instantiable {
			    @Instantiated let flowBuilder: Instantiator<Flowx\(family)>
			    public init(flowBuilder: Instantiator<Flowx\(family)>) { self.flowBuilder = flowBuilder }
			}
			@Instantiable public final class Flowx\(family): Instantiable {
			    @Forwarded let mark: Markx\(family)?
			    @Instantiated let detailBuilder: Instantiator<Detailx\(family)>
			    public init(mark: Markx\(family)?, detailBuilder: Instantiator<Detailx\(family)>) { self.mark = mark; self.detailBuilder = detailBuilder }
			}
			@Instantiable public final class Detailx\(family): Instantiable {
			    @Received(onlyIfAvailable: true) let mark: Stampx\(family)?
			    @Instantiated let screenBuilderx\(family): Instantiator<Screenx\(family)>
			    public init(mark: Stampx\(family)?, screenBuilderx\(family): Instantiator<Screenx\(family)>) { self.mark = mark; self.screenBuilderx\(family) = screenBuilderx\(family) }
			}
			public final class Markx\(family) {}
			public final class Stampx\(family) {}

			"""
		}
		let declarations = rootProperties.map { "    @Instantiated let \($0.label): \($0.type)\n" }.joined()
		let parameters = rootProperties.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
		let assignments = rootProperties.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")
		return """
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		\(declarations)    public init(\(parameters)) { \(assignments) }
		}

		""" + families
	}

	/// A root that builds `count` families of a cycle `T0 -> T2 -> T1 -> T0`, each holding its `T2` outside the cycle and
	/// its `T0` through it, whose `T1` receives that `T2` only if available.
	@Test(arguments: [
		TwinsLabelsGrowth(familyCount: 50, depth: 1, labelCount: 1, closesOnEveryLink: false, expectedWork: 600),
		TwinsLabelsGrowth(familyCount: 100, depth: 1, labelCount: 1, closesOnEveryLink: false, expectedWork: 1_200),
		TwinsLabelsGrowth(familyCount: 50, depth: 2, labelCount: 1, closesOnEveryLink: false, expectedWork: 800),
		TwinsLabelsGrowth(familyCount: 50, depth: 4, labelCount: 1, closesOnEveryLink: false, expectedWork: 1_200),
		TwinsLabelsGrowth(familyCount: 50, depth: 1, labelCount: 2, closesOnEveryLink: false, expectedWork: 600),
		TwinsLabelsGrowth(familyCount: 50, depth: 1, labelCount: 4, closesOnEveryLink: false, expectedWork: 600),
		TwinsLabelsGrowth(familyCount: 10, depth: 4, labelCount: 1, closesOnEveryLink: true, expectedWork: 240),
		TwinsLabelsGrowth(familyCount: 10, depth: 8, labelCount: 1, closesOnEveryLink: true, expectedWork: 400),
		TwinsLabelsGrowth(familyCount: 10, depth: 16, labelCount: 1, closesOnEveryLink: true, expectedWork: 720),
		TwinsLabelsGrowth(familyCount: 10, depth: 16, labelCount: 16, closesOnEveryLink: true, expectedWork: 720),
	])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_foldsTwinsLabelsTakenBetweenLinearlyInWhatEachFamilyDeclares_whenFamiliesDepthOrLabelsGrow(growth: TwinsLabelsGrowth) async throws {
		// Each family is the shape of `generate_passesRootsValueToTypeBuiltAgainThroughLazyCycle_whenTypeClosedOnIsFirstBuiltBeneathTheValueBeingBuilt`,
		// with `depth` types between `T5` and the lazy `T1` that closes on the `T1` its `T2` builds, `labelCount` labels the
		// root builds that `T5` receives only if available, and, where it closes on every link, a lazy hop back to each type of
		// the chain, so that `depth` variants are closed on with up to `depth` variants between each.
		let (work, reports) = try await Self.countingWork(of: .foldingTwinsLabelsTakenBetween, filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [Self.twinClosedBeneathValueBeingBuiltFamilies(growth), unrelatedLibraryType],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				skipCompileVerification: true,
			)
		}
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		// Linear in what the families declare: each variant's facts are folded once, and each variant closed on from beneath
		// a twin meets the variants between it and the call once, with the labels of each it unions or intersects.
		#expect(work == growth.expectedWork)
	}

	struct TwinsLabelsGrowth: CustomTestStringConvertible, Sendable {
		let familyCount: Int
		let depth: Int
		let labelCount: Int
		/// Whether the chain's last type also builds each type of the chain again lazily, so that a call closes on each.
		let closesOnEveryLink: Bool
		/// The work counted for this growth, measured: linear in the families and in the depth, and flat in the labels.
		let expectedWork: Int

		var testDescription: String {
			"\(familyCount) families, depth \(depth), \(labelCount) labels\(closesOnEveryLink ? ", closing on every link" : "")"
		}
	}

	/// A root that builds `growth.familyCount` families of `T2 -> T1 -> T5 -> C0 -> … -> T1`: the root holds each family's
	/// `T2` by value, a builder of its `T5` and its `labelCount` values `Lj`; `T5` receives the `T2` and each `Lj` only if
	/// available and builds a chain of `depth` types, the last of which builds the family's `T1` again lazily, and each other
	/// type of the chain too where `closesOnEveryLink`, whose links are then builders.
	private static func twinClosedBeneathValueBeingBuiltFamilies(_ growth: TwinsLabelsGrowth) -> String {
		var rootProperties = [(label: String, type: String)]()
		var families = ""
		func type(_ name: String, _ properties: [(attribute: String, label: String, type: String)]) -> String {
			"""
			@Instantiable public final class \(name): Instantiable {
			\(properties.map { "    \($0.attribute) let \($0.label): \($0.type)\n" }.joined())    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) { \(properties.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")) }
			}

			"""
		}
		for family in 0..<growth.familyCount {
			let suffix = "x\(family)"
			rootProperties += [(label: "v5Builder\(suffix)", type: "Instantiator<T5\(suffix)>"), (label: "v2\(suffix)", type: "T2\(suffix)")]
			rootProperties += (0..<growth.labelCount).map { (label: "l\($0)\(suffix)", type: "L\($0)\(suffix)") }
			families += type("T1\(suffix)", [(attribute: "@Instantiated", label: "v5Builder\(suffix)", type: "Instantiator<T5\(suffix)>")])
			families += type("T2\(suffix)", [(attribute: "@Instantiated", label: "v1\(suffix)", type: "T1\(suffix)")])
			families += type("T5\(suffix)", [(attribute: "@Received(onlyIfAvailable: true)", label: "v2\(suffix)", type: "T2\(suffix)?")]
				+ (0..<growth.labelCount).map { (attribute: "@Received(onlyIfAvailable: true)", label: "l\($0)\(suffix)", type: "L\($0)\(suffix)?") }
				+ [(attribute: "@Instantiated", label: "c0\(suffix)", type: "C0\(suffix)")])
			for link in 0..<growth.depth {
				// A chain the last type closes on at every link is linked by builders, which break each of its cycles.
				let next = if link + 1 < growth.depth {
					growth.closesOnEveryLink
						? [(attribute: "@Instantiated", label: "c\(link + 1)Builder\(suffix)", type: "Instantiator<C\(link + 1)\(suffix)>")]
						: [(attribute: "@Instantiated", label: "c\(link + 1)\(suffix)", type: "C\(link + 1)\(suffix)")]
				} else {
					[(attribute: "@Instantiated", label: "v1\(suffix)", type: "LazilyInstantiated<T1\(suffix)>")]
						+ (growth.closesOnEveryLink ? (0..<link).map { (attribute: "@Instantiated", label: "lc\($0)\(suffix)", type: "LazilyInstantiated<C\($0)\(suffix)>") } : [])
				}
				families += type("C\(link)\(suffix)", next)
			}
			for label in 0..<growth.labelCount {
				families += "@Instantiable public final class L\(label)\(suffix): Instantiable {\n    public init() {}\n}\n\n"
			}
		}
		return type("Root", rootProperties.map { (attribute: "@Instantiated", label: $0.label, type: $0.type) }).replacingOccurrences(of: "@Instantiable public final class Root", with: "@Instantiable(isRoot: true) public final class Root") + families
	}

	private static func twoWaysFamilies(count: Int, otherCycleCount: Int = 0, rootCount: Int = 1) -> String {
		var rootProperties = [(label: String, type: String)]()
		var families = ""
		for cycle in 0..<otherCycleCount {
			rootProperties.append((label: "other\(cycle)", type: "Other\(cycle)"))
			families += """
			@Instantiable public final class Other\(cycle): Instantiable {
			    @Instantiated let mateBuilder: Instantiator<Mate\(cycle)>
			    public init(mateBuilder: Instantiator<Mate\(cycle)>) { self.mateBuilder = mateBuilder }
			}
			@Instantiable public final class Mate\(cycle): Instantiable {
			    @Instantiated let t2x0: Other\(cycle)
			    public init(t2x0: Other\(cycle)) { self.t2x0 = t2x0 }
			}

			"""
		}
		for family in 0..<count {
			rootProperties += [(label: "t2x\(family)", type: "T2x\(family)"), (label: "t1Builderx\(family)", type: "Instantiator<T0x\(family)>")]
			families += """
			@Instantiable public final class T0x\(family): Instantiable {
			    @Instantiated let t2Builder: Instantiator<T2x\(family)>
			    public init(t2Builder: Instantiator<T2x\(family)>) { self.t2Builder = t2Builder }
			}
			@Instantiable public final class T2x\(family): Instantiable {
			    @Instantiated(fulfilledByType: "T1x\(family)", erasedToConcreteExistential: true) let anyT1Builder: ErasedInstantiator<(), AnyT1x\(family)>
			    public init(anyT1Builder: ErasedInstantiator<(), AnyT1x\(family)>) { self.anyT1Builder = anyT1Builder }
			}
			@Instantiable public final class T1x\(family): Instantiable {
			    @Received(onlyIfAvailable: true) let t2x\(family): T2x\(family)?
			    @Instantiated let t0Builder: Instantiator<T0x\(family)>
			    public init(t2x\(family): T2x\(family)?, t0Builder: Instantiator<T0x\(family)>) { self.t2x\(family) = t2x\(family); self.t0Builder = t0Builder }
			}
			public final class AnyT1x\(family) {
			    public init(_ value: T1x\(family)) { self.value = value }
			    public let value: T1x\(family)
			}

			"""
		}
		let declarations = rootProperties.map { "    @Instantiated let \($0.label): \($0.type)\n" }.joined()
		let parameters = rootProperties.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
		let assignments = rootProperties.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")
		let roots = (0..<rootCount).map { root in
			"""
			@Instantiable(isRoot: true) public final class Root\(root == 0 ? "" : "\(root)"): Instantiable {
			\(declarations)    public init(\(parameters)) { \(assignments) }
			}

			"""
		}.joined()
		return roots + families
	}

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private static func countingWork(
		of step: GenerationWork.Step,
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> some Any,
	) async throws -> (Int, [NodeRecordsReport]) {
		let workTotals = GenerationWorkTotals()
		let (_, reports) = try await GenerationWork.$observer.withValue(workTotals.observer) {
			try await layingOutRoots(filesToDelete: &filesToDelete, body)
		}
		var work = 0
		for counted in workTotals.recorded where counted.step == step {
			work += counted.elementCount
		}
		return (work, reports)
	}

	private static func layingOutRoots<Output>(
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> Output,
	) async throws -> (Output, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await body(&filesMade)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream {
			reports.append(report)
		}
		return (output, reports)
	}

	// MARK: One protocol spelled with and without any around a loop

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_walksLoopFunctionsBeneathEachSpelling_whenTypesOutsideLoopSpellItsProtocolWithAny() async throws {
		// The two declarations that spell the protocol with `any` are twins, a cycle group apart from the loop, whose own
		// declaration has the same cycle identity. Told apart by identity alone, not by group, the loop's own function was
		// taken for one no call closes on, and the count was 20.
		let workTotals = GenerationWorkTotals()
		try await GenerationWork.$observer.withValue(workTotals.observer) {
			_ = try await executeSafeDIToolTest(
				swiftFileContent: [Self.loopOfProtocolSpelledTwoWays, unrelatedLibraryType],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				// Only the counted work is checked.
				skipCompileVerification: true,
			)
		}
		#expect(workTotals.recorded.filter { $0.step == .walkingCycleFunctionBodies }.map(\.elementCount).reduce(0, +) == 26)
	}

	/// A loop of `LiveDocument` and `Page` through `document: Document`, which `Editor` also holds, beside `Reader` and
	/// `Shelf`, which hold `document` as `any Document`, as a value and lazily.
	private static let loopOfProtocolSpelledTwoWays = """
	public protocol Document {}

	@Instantiable
	public struct Tag: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Reader: Instantiable {
	    public init(theme: LazilyInstantiated<Theme>, document: any Document) {
	        self.theme = theme
	        self.document = document
	    }

	    @Instantiated let theme: LazilyInstantiated<Theme>
	    @Instantiated let document: any Document
	}

	@Instantiable
	public final class Shelf: Instantiable {
	    public init(theme: LazilyInstantiated<Theme>, document: LazilyInstantiated<any Document>) {
	        self.theme = theme
	        self.document = document
	    }

	    @Instantiated let theme: LazilyInstantiated<Theme>
	    @Instantiated let document: LazilyInstantiated<any Document>
	}

	@Instantiable
	public final class Editor: Instantiable {
	    public init(theme: Theme, document: Document) {
	        self.theme = theme
	        self.document = document
	    }

	    @Instantiated let theme: Theme
	    @Instantiated let document: Document
	}

	@Instantiable
	public struct Theme: Instantiable {
	    public init() {}
	}

	@Instantiable(fulfillingAdditionalTypes: [Document.self])
	public final class LiveDocument: Instantiable, Document {
	    public init(tag: Tag, theme: Theme, pageBuilder: Instantiator<Page>) {
	        self.tag = tag
	        self.theme = theme
	        self.pageBuilder = pageBuilder
	    }

	    @Received let tag: Tag
	    @Received let theme: Theme
	    @Instantiated let pageBuilder: Instantiator<Page>
	}

	@Instantiable
	public final class Page: Instantiable {
	    public init(tag: Tag, document: Document) {
	        self.tag = tag
	        self.document = document
	    }

	    @Instantiated let tag: Tag
	    @Instantiated let document: Document
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(tag: Tag, reader: Reader, shelf: Shelf, editor: Editor) {
	        self.tag = tag
	        self.reader = reader
	        self.shelf = shelf
	        self.editor = editor
	    }

	    @Instantiated let tag: Tag
	    @Instantiated let reader: Reader
	    @Instantiated let shelf: Shelf
	    @Instantiated let editor: Editor
	}
	"""
}

/// A module whose loops each hold a type that receives `labelCount` labels as lazy wrappers only if available, which its
/// `callerCount` callers outside the loop build beneath `rootCount` roots that declare the labels' values.
struct Old412LazyReceiveLoops {
	/// One count of `Old412LazyReceiveLoops` doubled, and the work at each size.
	struct Growth: CustomTestStringConvertible, Sendable {
		let testDescription: String
		let loops: [Old412LazyReceiveLoops]
		let expectedWork: [Int]
	}

	static let growing = [
		Growth(testDescription: "roots", loops: [1, 2, 4, 8].map { Old412LazyReceiveLoops(rootCount: $0) }, expectedWork: [12, 24, 48, 96]),
		Growth(testDescription: "loops", loops: [5, 10, 20, 40].map { Old412LazyReceiveLoops(loopCount: $0) }, expectedWork: [56, 111, 221, 441]),
		Growth(testDescription: "labels", loops: [1, 2, 4, 8].map { Old412LazyReceiveLoops(labelCount: $0) }, expectedWork: [12, 21, 39, 75]),
		Growth(testDescription: "types in a loop", loops: [2, 4, 8, 16].map { Old412LazyReceiveLoops(typesInLoop: $0) }, expectedWork: [12, 18, 30, 54]),
		Growth(testDescription: "callers", loops: [1, 2, 4, 8].map { Old412LazyReceiveLoops(callerCount: $0) }, expectedWork: [12, 18, 30, 54]),
	]

	var rootCount = 1
	var loopCount = 1
	var labelCount = 1
	var typesInLoop = 2
	var callerCount = 1

	var swiftFileContent: String {
		let labels = (0..<labelCount).map { "tag\($0)" }
		var declarations = ["@Instantiable public struct Tag: Instantiable, Sendable { public init() {} }"]
		var rootDependencies = labels.map { Self.instantiated($0, "Tag") }
		for loop in 0..<loopCount {
			declarations.append(Self.type("M\(loop)", dependencies: labels.map {
				(macro: "@Received(onlyIfAvailable: true)", label: $0, type: "LazilyInstantiated<Tag>?")
			} + [Self.instantiated("y", "Instantiator<Y\(loop)x0>")]))
			for member in 0..<(typesInLoop - 1) {
				let next = member < typesInLoop - 2 ? "Y\(loop)x\(member + 1)" : "M\(loop)"
				let declared = member == 0 ? [Self.instantiated("tag0", "LazilyInstantiated<Tag>")] : []
				declarations.append(Self.type("Y\(loop)x\(member)", dependencies: declared + [Self.instantiated("next", next)]))
			}
			for caller in 0..<callerCount {
				declarations.append(Self.type("H\(loop)x\(caller)", dependencies: [Self.instantiated("m", "M\(loop)")]))
				rootDependencies.append(Self.instantiated("h\(loop)x\(caller)", "H\(loop)x\(caller)"))
			}
		}
		for root in 0..<rootCount {
			declarations.append(Self.type("Root\(root)", macro: "@Instantiable(isRoot: true)", dependencies: rootDependencies))
		}
		return declarations.joined(separator: "\n")
	}

	private static func instantiated(_ label: String, _ type: String) -> (macro: String, label: String, type: String) {
		(macro: "@Instantiated", label: label, type: type)
	}

	private static func type(_ name: String, macro: String = "@Instantiable", dependencies: [(macro: String, label: String, type: String)]) -> String {
		"""
		\(macro) public final class \(name): Instantiable {
		\(dependencies.map { "    \($0.macro) let \($0.label): \($0.type)" }.joined(separator: "\n"))
		    public init(\(dependencies.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) { \(dependencies.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")) }
		}
		"""
	}
}
