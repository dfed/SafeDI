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

/// What laying out roots from the module’s bodies of types costs (`TypeBodies`, `RootReads`, `RootCode`, `RootCaptures`): the
/// module binds each type and answers its reads once, and a root pays for the functions it writes and what they take.
struct SafeDIToolTypeBodyWorkTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_addsTheSameWorkForEachRoot_whenRootsSharingTypesDouble() async throws {
		let work = try await work(ofSizes: [5, 10, 20]) { Self.chain(typeCount: 40, rootCount: $0) }
		for step in TypeBodyWork.steps {
			#expect(work[5][step] > 0, "\(step)")
			#expect(work[20][step] - work[10][step] == 2 * (work[10][step] - work[5][step]))
		}
		// Another root adds its own body and the one property it binds, and three steps of the walk that finds where each
		// declaration is first reached: itself, its one edge, and the look at the type at its end. It never adds the bodies of
		// the types beneath, and the type it builds reads nothing from it.
		#expect(work[10][.bindingTypeBodies] - work[5][.bindingTypeBodies] == 5 * (2 + 3))
		#expect(work[10][.answeringReadsFromAbove] - work[5][.answeringReadsFromAbove] == 0)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_addsTheSameWorkForEachRoot_whenTypesBeneathTheRootsDouble() async throws {
		var bindingStepsOfFiveRoots = [Int]()
		for typeCount in [40, 80] {
			let work = try await work(ofSizes: [5, 10]) { Self.chain(typeCount: typeCount, rootCount: $0) }
			bindingStepsOfFiveRoots.append(work[10][.bindingTypeBodies] - work[5][.bindingTypeBodies])
		}
		#expect(bindingStepsOfFiveRoots == [5 * 5, 5 * 5])
	}

	/// `Root` builds many columns of types, each as deep as there are columns, and the last type of each reads a value of the root’s.
	/// The types then grow with the square of that number, and so does each step. A step that grew with the depth times the types
	/// would add more to each difference between two sizes than the one before.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_growsWithTheTypes_whenDepthAndWidthBeneathTheRootGrowTogether(isLibrary: Bool) async throws {
		let work = try await TypeBodyWork.counts(ofSizes: [5, 10, 15, 20], moduleName: "Columns", filesToDelete: &filesToDelete) { Self.columns(count: $0, depth: $0, isLibrary: isLibrary) }
		for step in TypeBodyWork.steps + [.writingFunctionLines] {
			let counts = [5, 10, 15, 20].map { work[$0][step] }
			let differences = zip(counts.dropFirst(), counts).map { $0 - $1 }
			#expect(differences[0] > 0, "\(step): \(counts)")
			#expect(differences[2] - differences[1] <= differences[1] - differences[0], "\(step): \(counts)")
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_buildsNoWorldOfFactsForAppRoots_whetherOrNotModuleGeneratesLibraryType() async throws {
		// A world hashes the values of its declarations as it is built: a module builds none for the roots of an app, also
		// where it generates a library type, whose world holds that type alone, which has no value to hash.
		var hashedValueCounts = [Bool: Int]()
		for generatesLibraryType in [false, true] {
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: Self.chain(typeCount: 5, rootCount: 3) + (generatesLibraryType ? [unrelatedLibraryType] : []),
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
				)
			}
			for work in workTotals.recorded where work.step == .hashingWorldValues {
				hashedValueCounts[generatesLibraryType, default: 0] += work.elementCount
			}
		}
		#expect(hashedValueCounts == [true: 0])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_settlesWhatEachRootWrites_whenRootsOrTheTypesTheyShareDouble() async throws {
		// Each root writes the functions of the types it builds, so what settles them grows with both, and with nothing else:
		// each root adds the same, and each type the same for each root.
		var settled = [Int]()
		for (rootCount, typeCount) in [(4, 20), (8, 20), (4, 40), (8, 40)] {
			try await settled.append(work(ofSizes: [rootCount]) { Self.chain(typeCount: typeCount, rootCount: $0) }[rootCount][.settlingReadsOfRoot])
		}
		#expect(settled == [388, 776, 788, 1_576])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_growsWithTheLoopAndItsLabels_whenEachBuilderOfALoopReadsAValueOfItsOwn() async throws {
		// Each member takes every value of the loop, so the parameters grow with the square of the size, and each is met once
		// for each call that hands it on.
		let work = try await work(ofSizes: [10, 20, 40]) { size in
			[
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (0..<size).map { "@Instantiated let value\($0): Value" } + ["@Instantiated let member0Builder: Instantiator<Member0>"]),
				seamFixtureType(named: "Value", isFinalClass: true, declarations: []),
			] + (0..<size).map { member in
				seamFixtureType(named: "Member\(member)", isFinalClass: true, declarations: ["@Instantiated let member\((member + 1) % size)Builder: Instantiator<Member\((member + 1) % size)>", "@Received let value\(member): Value"])
			}
		}
		#expect([10, 20, 40].map { work[$0][.orderingRowsOfTypeBodies] } == [141, 481, 1_761])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_growsWithTheLoop_whenLoopThatOnlyOneMemberReadsFromDoubles() async throws {
		// One member of a loop of builders reads two values, every other only hands them on.
		try await expectLinearWork(inSizes: (10, 20, 40)) { size in
			Self.loopReadByItsLastMember(size: size, valueCount: 2) { _ in [] }
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_growsWithTheLoop_whenMembersThatBuildAnActorDouble() async throws {
		// Each member builds an actor that receives the next member's builder, which the actor's function makes itself.
		try await expectLinearWork(inSizes: (10, 20, 40)) { size in
			[seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (0..<size).map { "@Instantiated let member\($0)Builder: Instantiator<Member\($0)>" })]
				+ (0..<size).flatMap { member in
					[
						seamFixtureType(named: "Member\(member)", isFinalClass: true, declarations: ["@Instantiated let cache\(member): Cache\(member)"]),
						Self.actor(named: "Cache\(member)", declarations: ["@Received let member\((member + 1) % size)Builder: Instantiator<Member\((member + 1) % size)>"]),
					]
				}
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_growsWithTheTypes_whenTypesBetweenLoopsOfTwoTypesAndTheirActorDouble() async throws {
		// Every link hands the actor at the end the builder that `Root` and `Home` each make in a loop of their own.
		try await expectLinearWork(inSizes: (10, 20, 40)) { size in
			let loop = ["@Instantiated let serviceBuilder: Instantiator<Service>", "@Instantiated let link0Builder: Instantiator<Link0>"]
			let links = (0..<size).map { link in
				seamFixtureType(named: "Link\(link)", isFinalClass: true, declarations: [link + 1 < size ? "@Instantiated let link\(link + 1): Link\(link + 1)" : "@Instantiated let cache: Cache"])
			}
			return [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let home: Home"] + loop),
				seamFixtureType(named: "Home", isFinalClass: true, declarations: loop),
				seamFixtureType(named: "Service", isFinalClass: true, declarations: ["@Received let link0Builder: Instantiator<Link0>"]),
				Self.actor(named: "Cache", declarations: ["@Received let serviceBuilder: Instantiator<Service>"]),
			] + links
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_growsWithTheLoops_whenLoopsInsideOneAnotherThatEachHoldAnActorDouble() async throws {
		// Each page binds a loop of its own and builds the next page, whose functions stand inside its own function. A line
		// is written once, however many functions stand around it.
		try await expectLinearWork(inSizes: (10, 20, 40)) { Self.nestedLoopsWithActors(pageCount: $0) }
		let work = try await work(ofSizes: [10, 20, 40]) { Self.nestedLoopsWithActors(pageCount: $0) }
		#expect([10, 20, 40].map { work[$0][.writingFunctionLines] } == [127, 257, 517])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_growsWithTheTypes_whenTypesBetweenLoopsOfTwoTypesAndAnActorDouble() async throws {
		// `Root` and `Home` each declare the loop, and every step down to the actor hands on what makes the builder.
		try await expectLinearWork(inSizes: (10, 20, 40)) { stepCount in
			let loop = ["@Instantiated let serviceBuilder: Instantiator<Service>", "@Instantiated let step0Builder: Instantiator<Step0>"]
			return [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let home: Home"] + loop),
				seamFixtureType(named: "Home", isFinalClass: true, declarations: loop),
				seamFixtureType(named: "Service", isFinalClass: true, declarations: ["@Received let step0Builder: Instantiator<Step0>"]),
			] + (0..<stepCount).map { step in
				seamFixtureType(named: "Step\(step)", isFinalClass: true, declarations: ["@Instantiated let step\(step + 1): Step\(step + 1)"])
			} + [
				Self.actor(named: "Step\(stepCount)", declarations: ["@Received let serviceBuilder: Instantiator<Service>"]),
			]
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_growsWithTheChildren_whenChildrenOfAnActorThatTakeABuilderAndBuildActorsDouble() async throws {
		// Each child takes the loop’s builder and builds an actor that doesn’t: whether that one takes it is asked once per child.
		try await expectLinearWork(inSizes: (10, 20, 40)) { childCount in
			let loop = ["@Instantiated let serviceBuilder: Instantiator<Service>", "@Instantiated let screenBuilder: Instantiator<Screen>"]
			return [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let home: Home"] + loop),
				seamFixtureType(named: "Home", isFinalClass: true, declarations: loop),
				seamFixtureType(named: "Service", isFinalClass: true, declarations: ["@Received let screenBuilder: Instantiator<Screen>"]),
				Self.actor(named: "Screen", declarations: (0..<childCount).map { "@Instantiated let child\($0): Child\($0)" }),
			] + (0..<childCount).flatMap { child in
				[
					seamFixtureType(named: "Child\(child)", isFinalClass: true, declarations: ["@Received let serviceBuilder: Instantiator<Service>", "@Instantiated let clock\(child): Clock\(child)"]),
					Self.actor(named: "Clock\(child)", declarations: []),
				]
			}
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_growsWithTheChildren_whenErasedChildrenOfAnActorThatTakeABuilderDouble() async throws {
		// The generated code names each child and the type that erases it in one line of its own. The builder is given away in as
		// many places as there are types that declare the loop, four here, and each names all the children by one constant.
		let work = try await work(ofSizes: [10, 20, 40]) { Self.loopsWithErasedChildrenOfActor(childCount: $0, ownerCount: 4) }
		#expect([10, 20, 40].map { work[$0][.writingFunctionLines] } == [71, 91, 131])
		try await expectLinearWork(inSizes: (10, 20, 40)) { Self.loopsWithErasedChildrenOfActor(childCount: $0, ownerCount: 4) }
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_addsTheSameLinesForEachOwner_whenLoopsAboveErasedChildrenOfAnActorDouble() async throws {
		// Each owner of the loop writes the functions of its loop and its own, never a line for one of the actor’s 40 children.
		let work = try await work(ofSizes: [4, 8, 16]) { Self.loopsWithErasedChildrenOfActor(childCount: 40, ownerCount: $0) }
		#expect([4, 8, 16].map { work[$0][.writingFunctionLines] } == [131, 175, 263])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_growsWithTheChildren_whenChildrenThatTakeTheActorsBuilderTogetherWithAnotherDouble() async throws {
		// Each child ties the two builders of the loop together again. Which builders stand beside the actor's is found by
		// looking at each child's call once.
		try await expectLinearWork(inSizes: (10, 20, 40)) { Self.loopWithChildrenThatTakeTwoBuilders(childCount: $0) }
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_writesNoLongerText_whenLoopsInsideOneAnotherEachHoldAnActor() async throws {
		// The indentation of functions inside one another grows with the square of the depth, as it did in 2.4.6, which took
		// about 4,000, 9,700, 27,500 and 87,000 bytes. These are the bytes of today’s text: more is a loss at small depths too.
		var byteCounts = [Int]()
		for pageCount in [5, 10, 20, 40] {
			let output = try await executeSafeDIToolTest(
				swiftFileContent: Self.nestedLoopsWithActors(pageCount: pageCount),
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				skipCompileVerification: true,
			)
			byteCounts.append(output.dependencyTreeFiles["Root+SafeDI.swift"]?.utf8.count ?? 0)
		}
		#expect(byteCounts == [4_844, 11_054, 28_300, 80_800])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_settlesAsMuchForEachRoot_whenRootsThatBuildTheirActorsDouble() async throws {
		// Every root builds the same loops, whose actors each take a builder, so each root adds the same to settle.
		let work = try await work(ofSizes: [2, 4, 8]) { rootCount in
			(0..<rootCount).map { root in
				seamFixtureType(named: "Root\(root)", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let page0Builder: Instantiator<Page0>"])
			} + Self.nestedLoopsWithActors(pageCount: 5).dropFirst()
		}
		#expect(work[8][.settlingReadsOfRoot] - work[4][.settlingReadsOfRoot] == 2 * (work[4][.settlingReadsOfRoot] - work[2][.settlingReadsOfRoot]))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_growsWithTheLoop_whenMembersDeclaringAValueAgainAreAdded() async throws {
		// The loop above, where every second member declares one of them again: each reaches the reader from many members, and
		// a member still meets it once for each call that hands it on. Which value is declared again repeats every four
		// members, so each size is a multiple of four. The sizes stay small because the test support checks each graph's
		// receives over every route too, and those double with every few members of this loop.
		try await expectLinearWork(inSizes: (8, 12, 20)) { size in
			Self.loopReadByItsLastMember(size: size, valueCount: 2) { member in member % 2 == 1 && member < size - 1 ? [member / 2 % 2] : [] }
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_growsWithTheTypes_whenChainOfTypesReadingOneValueDoubles() async throws {
		try await expectLinearWork(inSizes: (50, 100, 200)) { Self.chain(typeCount: $0, rootCount: 1) }
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_handsADeclarationsSpellingToEachFunctionOnce_whenChainReadsOneProtocolWithoutAny() async throws {
		// `Left` and `Right` each declare the value the last type of the chain reads. Where that type names the protocol
		// without `any`, the declarations’ spelling goes down the chain once, whichever declares it: a step for each type
		// that hands the value to the next.
		func chain(typeCount: Int, reading declaration: String) -> [String] {
			[
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let left: Left", "@Instantiated let right: Right"]),
				"public protocol Readable {}",
				seamFixtureType(named: "Book", isFinalClass: true, declarations: [], conformances: ", Readable").replacingOccurrences(of: "@Instantiable", with: "@Instantiable(fulfillingAdditionalTypes: [Readable.self])"),
			] + ["Left", "Right"].map { seamFixtureType(named: $0, isFinalClass: true, declarations: ["@Instantiated let item: any Readable", "@Instantiated let link0: Link0"]) }
				+ (0..<typeCount).map { link in
					seamFixtureType(named: "Link\(link)", isFinalClass: true, declarations: [link + 1 < typeCount ? "@Instantiated let link\(link + 1): Link\(link + 1)" : declaration])
				}
		}
		let bare = try await work(ofSizes: [50, 100, 200]) { chain(typeCount: $0, reading: "@Received let item: Readable") }
		let spelled = try await work(ofSizes: [50, 100, 200]) { chain(typeCount: $0, reading: "@Received let item: any Readable") }
		#expect([50, 100, 200].map { bare[$0][.answeringReadsFromAbove] - spelled[$0][.answeringReadsFromAbove] } == [49, 99, 199])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_growsWithTheLoop_whenLoopOfBuildersReadingOneValueDoubles() async throws {
		try await expectLinearWork(inSizes: (10, 20, 40)) { size in
			[
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let value: Value", "@Instantiated let member0Builder: Instantiator<Member0>"]),
				seamFixtureType(named: "Value", isFinalClass: true, declarations: []),
			] + (0..<size).map { member in
				seamFixtureType(named: "Member\(member)", isFinalClass: true, declarations: ["@Instantiated let member\((member + 1) % size)Builder: Instantiator<Member\((member + 1) % size)>", "@Received let value: Value"])
			}
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generateMock_growsWithTheLoop_whenEachMemberRequiresLabelInAnotherFormThanItsReaders() async throws {
		let work = try await work(ofSizes: [10, 20, 40]) { size in
			[
				"@Instantiable(generateMock: true)\n" + seamFixtureType(named: "Root", isFinalClass: true, declarations: ["@Instantiated let member0Builder: Instantiator<Member0>"]).drop { $0 != "\n" }.dropFirst(),
				seamFixtureType(named: "Token", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Reader", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let token: Token?"]),
			] + (0..<size).map { member in
				seamFixtureType(named: "Member\(member)", isFinalClass: true, declarations: ["@Received let token: Instantiator<Token>", "@Instantiated let reader: Reader", "@Instantiated let member\((member + 1) % size)Builder: Instantiator<Member\((member + 1) % size)>"])
			}
		}
		let steps = [10, 20, 40].map { work[$0][.answeringReadsFromAbove] }
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_growsWithTheLabels_whenLoopOfTwoBuildersReadsTwiceAsManyLabels() async throws {
		try await expectLinearWork(inSizes: (60, 120, 240)) { labelCount in
			[
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (0..<labelCount).map { "@Instantiated let value\($0): Value" } + ["@Instantiated let firstBuilder: Instantiator<First>"]),
				seamFixtureType(named: "Value", isFinalClass: true, declarations: []),
				seamFixtureType(named: "First", isFinalClass: true, declarations: ["@Instantiated let secondBuilder: Instantiator<Second>"]),
				seamFixtureType(named: "Second", isFinalClass: true, declarations: (0..<labelCount).map { "@Received let value\($0): Value" } + ["@Instantiated let firstBuilder: Instantiator<First>"]),
			]
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_growsWithTheCallers_whenTwiceAsManyBuildersHandOneTypeAValueOfTheirOwn() async throws {
		try await expectLinearWork(inSizes: (20, 40, 80)) { callerCount in
			[
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (0..<callerCount).map { "@Instantiated let caller\($0)Builder: Instantiator<Caller\($0)>" }),
				seamFixtureType(named: "Value", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Shared", isFinalClass: true, declarations: ["@Instantiated let reader: Reader"]),
				seamFixtureType(named: "Reader", isFinalClass: true, declarations: ["@Received let value: Value"]),
			] + (0..<callerCount).map { caller in
				seamFixtureType(named: "Caller\(caller)", isFinalClass: true, declarations: [caller % 2 == 0 ? "@Instantiated let value: Value" : "@Forwarded let value: Value", "@Instantiated let shared: Shared"])
			}
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_visitsEachLoopMemberOnce_whenTypeDeclaresTwiceAsManyLoops() async throws {
		let work = try await work(ofSizes: [10, 20, 40]) { loopCount in
			let labels = (0..<loopCount).flatMap { ["first\($0)", "second\($0)"] }
			return [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: labels.map { "@Instantiated let \($0)Builder: Instantiator<\($0.capitalized)>" }),
			] + (0..<loopCount).flatMap { loop in
				[
					seamFixtureType(named: "First\(loop)", isFinalClass: true, declarations: ["@Received let second\(loop)Builder: Instantiator<Second\(loop)>"]),
					seamFixtureType(named: "Second\(loop)", isFinalClass: true, declarations: ["@Received let first\(loop)Builder: Instantiator<First\(loop)>"]),
				]
			}
		}
		#expect([10, 20, 40].map { work[$0][.writingLoopsOfRoot] } == [20, 40, 80])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_findsCapturesInLinearWork_whenChainAndTypesDeclaringTheWrapperAboveItDouble() async throws {
		try await expectLinearSearchForCaptures(inSizes: (20, 40, 80)) { size in
			Self.pages(count: size, building: "Link0") + (0..<size).map { link in
				seamFixtureType(named: "Link\(link)", isFinalClass: true, declarations: [link + 1 < size ? "@Instantiated let link\(link + 1): Link\(link + 1)" : "@Received let value: Value"])
			}
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_findsCapturesInLinearWork_whenLadderOfDiamondsBeneathTheWrapperDoubles() async throws {
		try await expectLinearSearchForCaptures(inSizes: (10, 20, 40)) { size in
			Self.pages(count: 2, building: "Level0") + (0..<size).flatMap { level in
				let next = level + 1 < size ? "@Instantiated let level\(level + 1): Level\(level + 1)" : "@Received let value: Value"
				return [
					seamFixtureType(named: "Level\(level)", isFinalClass: true, declarations: ["@Instantiated let left\(level): Left\(level)", "@Instantiated let right\(level): Right\(level)"]),
					seamFixtureType(named: "Left\(level)", isFinalClass: true, declarations: [next]),
					seamFixtureType(named: "Right\(level)", isFinalClass: true, declarations: [next]),
				]
			}
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_settlesReadsInLinearWork_whenLoopWhoseTypesCaptureALazyValueDoubles() async throws {
		let sizes = [10, 20, 40]
		let work = try await TypeBodyWork.counts(ofSizes: sizes, filesToDelete: &filesToDelete) { size in
			[
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let value: LazilyInstantiated<Value>", "@Instantiated let level0Builder: Instantiator<Level0>"])
					.replacingOccurrences(of: "isRoot: true", with: "generateMock: true"),
				seamFixtureType(named: "Value", isFinalClass: true, declarations: []),
			] + (0..<size).map { level in
				seamFixtureType(named: "Level\(level)", isFinalClass: true, declarations: ["@Received let value: Value", "@Instantiated let nextBuilder: SendableInstantiator<Level\((level + 1) % size)>"])
			}
		}
		let steps = sizes.map { work[$0][.settlingReadsOfRoot] }
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_findsCapturesInLinearWork_whenNestedLoopsBeneathTheWrapperDouble() async throws {
		try await expectLinearSearchForCaptures(inSizes: (10, 20, 40)) { size in
			Self.pages(count: 2, building: "Level0") + (0..<size).map { level in
				seamFixtureType(named: "Level\(level)", isFinalClass: true, declarations: [
					level + 1 < size ? "@Instantiated let level\(level + 1)Builder: SendableInstantiator<Level\(level + 1)>" : "@Received let value: Value",
					"@Instantiated let level\(max(level - 1, 0))Again: SendableInstantiator<Level\(max(level - 1, 0))>",
				])
			}
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_findsCapturesInLinearWork_whenEachTypeOfAChainIsReachedFromAnotherTypeDeclaringTheWrapper() async throws {
		try await expectLinearSearchForCaptures(inSizes: (20, 40, 80)) { size in
			[
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (0..<size).map { "@Instantiated let page\($0): Page\($0)" }),
				seamFixtureType(named: "Value", isFinalClass: true, declarations: []),
			] + (0..<size).flatMap { link in
				[
					seamFixtureType(named: "Page\(link)", isFinalClass: true, declarations: ["@Instantiated let value: LazilyInstantiated<Value>", "@Instantiated let linkBuilder: SendableInstantiator<Link\(link)>"]),
					seamFixtureType(named: "Link\(link)", isFinalClass: true, declarations: [link + 1 < size ? "@Instantiated let link\(link + 1): Link\(link + 1)" : "@Received let value: Value"]),
				]
			}
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_findsCapturesInLinearWork_whenTwoTypesDeclareTheWrapperAboveEachTypeOfAChainThatReadsIt() async throws {
		try await expectLinearSearchForCaptures(inSizes: (20, 40, 80)) { size in
			[
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let first: First", "@Instantiated let second: Second"]),
				seamFixtureType(named: "Value", isFinalClass: true, declarations: []),
			] + ["First", "Second"].map { page in
				seamFixtureType(named: page, isFinalClass: true, declarations: ["@Instantiated let value: LazilyInstantiated<Value>"] + (0..<size).map { "@Instantiated let link\($0)Builder: SendableInstantiator<Link\($0)>" })
			} + (0..<size).map { link in
				seamFixtureType(named: "Link\(link)", isFinalClass: true, declarations: ["@Received let value: Value"] + (link + 1 < size ? ["@Instantiated let link\(link + 1): Link\(link + 1)"] : []))
			}
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_findsCapturesInLinearWork_whenLayersOfTypesThatHandTheWrapperOnDouble() async throws {
		try await expectLinearSearchForCaptures(inSizes: (10, 20, 40)) { size in
			func nodes(ofLayer layer: Int) -> [String] {
				layer < size ? (0..<3).map { "@Instantiated let node\(layer)of\($0): Node\(layer)of\($0)" } : []
			}
			var types = Self.pages(count: 2, building: "Top")
			types.append(seamFixtureType(named: "Top", isFinalClass: true, declarations: nodes(ofLayer: 0)))
			for layer in 0..<size {
				types += (0..<3).map { seamFixtureType(named: "Node\(layer)of\($0)", isFinalClass: true, declarations: layer + 1 < size ? nodes(ofLayer: layer + 1) : ["@Received let value: Value"]) }
			}
			return types
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_findsCapturesInLinearWork_whenAThousandTypesDeclareTheWrapperThatOneReaderCaptures() async throws {
		try await expectLinearSearchForCaptures(inSizes: (250, 500, 1_000)) { size in
			Self.pages(count: size, building: "Reader") + [
				seamFixtureType(named: "Reader", isFinalClass: true, declarations: ["@Received let value: Value"]),
			]
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_findsCapturesInLinearWork_whenTwiceAsManySendableBuildersOfOneReaderAreBeneathTheWrapper() async throws {
		try await expectLinearSearchForCaptures(inSizes: (10, 20, 40)) { size in
			[
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let value: LazilyInstantiated<Value>"] + (0..<size).map { "@Instantiated let maker\($0)Builder: Instantiator<Maker\($0)>" }),
				seamFixtureType(named: "Value", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Reader", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let value: Value?"]),
			] + (0..<size).map { maker in
				seamFixtureType(named: "Maker\(maker)", isFinalClass: true, declarations: ["@Instantiated let readerBuilder: SendableInstantiator<Reader>"])
			}
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func actor(named name: String, declarations: [String]) -> String {
		seamFixtureType(named: name, isFinalClass: true, declarations: declarations)
			.replacingOccurrences(of: "final class \(name)", with: "actor \(name)")
	}

	/// A loop of `size` builders, each of which builds the next and the one after it, whose last member reads the root's
	/// `valueCount` lazy values, and in which each member declares again the values `declaringAgain` names.
	private static func loopReadByItsLastMember(size: Int, valueCount: Int, declaringAgain: (Int) -> [Int]) -> [String] {
		[
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (0..<valueCount).map { "@Instantiated let value\($0): LazilyInstantiated<Value>" } + ["@Instantiated let member0Builder: Instantiator<Member0>"]),
			seamFixtureType(named: "Value", isFinalClass: true, declarations: []),
		] + (0..<size).map { member in
			seamFixtureType(
				named: "Member\(member)",
				isFinalClass: true,
				declarations: ["@Instantiated let member\((member + 1) % size)Builder: Instantiator<Member\((member + 1) % size)>", "@Instantiated let member\((member + 2) % size)Builder: Instantiator<Member\((member + 2) % size)>"]
					+ declaringAgain(member).map { "@Instantiated let value\($0): Value" }
					+ (member == size - 1 ? (0..<valueCount).map { "@Received let value\($0): Value" } : []),
			)
		}
	}

	/// A root that builds `count` pages, each of which declares `value` as a plain lazy wrapper and builds `type` in a
	/// `@Sendable` function, which cannot capture the wrapper.
	private static func pages(count: Int, building type: String) -> [String] {
		[
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (0..<count).map { "@Instantiated let page\($0): Page\($0)" }),
			seamFixtureType(named: "Value", isFinalClass: true, declarations: []),
		] + (0..<count).map { page in
			seamFixtureType(named: "Page\(page)", isFinalClass: true, declarations: ["@Instantiated let value: LazilyInstantiated<Value>", "@Instantiated let typeBuilder: SendableInstantiator<\(type)>"])
		}
	}

	/// A chain of types whose last reads a value that `Top`, the type every root builds, binds, so that every type between
	/// hands it on, and no type reads anything from a root.
	private static func chain(typeCount: Int, rootCount: Int) -> [String] {
		(0..<rootCount).map { root in
			seamFixtureType(named: "Root\(root)", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let top: Top"])
		} + [
			seamFixtureType(named: "Top", isFinalClass: true, declarations: ["@Instantiated let value: Value", "@Instantiated let link0: Link0"]),
			seamFixtureType(named: "Value", isFinalClass: true, declarations: []),
		] + (0..<typeCount).map { link in
			seamFixtureType(named: "Link\(link)", isFinalClass: true, declarations: [link + 1 < typeCount ? "@Instantiated let link\(link + 1): Link\(link + 1)" : "@Received let value: Value"])
		}
	}

	/// `Root` declares `value` and `count` columns of `depth` types. Each type builds the next of its column, and the last reads `value`.
	private static func columns(count: Int, depth: Int, isLibrary: Bool) -> [String] {
		[
			seamFixtureType(named: "Root", isSeam: isLibrary, isRoot: !isLibrary, isFinalClass: true, declarations: ["@Instantiated let value: Value"] + (0..<count).map { "@Instantiated let step\($0)_0: Step\($0)_0" }),
			seamFixtureType(named: "Value", isFinalClass: true, declarations: []),
		] + (0..<count).flatMap { column in
			(0..<depth).map { step in
				seamFixtureType(named: "Step\(column)_\(step)", isFinalClass: true, declarations: [step + 1 < depth ? "@Instantiated let step\(column)_\(step + 1): Step\(column)_\(step + 1)" : "@Received let value: Value"])
			}
		}
	}

	/// `Root` and each owner declare the loop of `Service` and `Screen`, an actor of which every child takes the loop’s builder
	/// inside a type that erases the child.
	private static func loopsWithErasedChildrenOfActor(childCount: Int, ownerCount: Int) -> [String] {
		let loop = ["@Instantiated let serviceBuilder: Instantiator<Service>", "@Instantiated let screenBuilder: Instantiator<Screen>"]
		return [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (0..<ownerCount).map { "@Instantiated let owner\($0): Owner\($0)" } + loop),
			seamFixtureType(named: "Service", isFinalClass: true, declarations: ["@Received let screenBuilder: Instantiator<Screen>"]),
			actor(named: "Screen", declarations: (0..<childCount).map { "@Instantiated(fulfilledByType: \"Child\($0)\", erasedToConcreteExistential: true) let child\($0): AnyChild\($0)" }),
		] + (0..<ownerCount).map { owner in
			seamFixtureType(named: "Owner\(owner)", isFinalClass: true, declarations: loop)
		} + (0..<childCount).flatMap { child in
			[
				seamFixtureType(named: "Child\(child)", isFinalClass: true, declarations: ["@Received let serviceBuilder: Instantiator<Service>"]),
				"public final class AnyChild\(child) { public init(_ child: Child\(child)) {} }",
			]
		}
	}

	/// `Root` and `Home` declare the loop of `Service` and `Screen`, which is no actor. Each child of `Screen` takes both builders
	/// of the loop, and the actor `Clock` takes one of them.
	private static func loopWithChildrenThatTakeTwoBuilders(childCount: Int) -> [String] {
		let loop = ["@Instantiated let serviceBuilder: Instantiator<Service>", "@Instantiated let screenBuilder: Instantiator<Screen>"]
		return [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let home: Home"] + loop),
			seamFixtureType(named: "Home", isFinalClass: true, declarations: loop),
			seamFixtureType(named: "Service", isFinalClass: true, declarations: ["@Received let screenBuilder: Instantiator<Screen>"]),
			seamFixtureType(named: "Screen", isFinalClass: true, declarations: (0..<childCount).map { "@Instantiated let child\($0): Child\($0)" } + ["@Instantiated let clock: Clock"]),
			actor(named: "Clock", declarations: ["@Received let serviceBuilder: Instantiator<Service>"]),
		] + (0..<childCount).map { child in
			seamFixtureType(named: "Child\(child)", isFinalClass: true, declarations: ["@Received let serviceBuilder: Instantiator<Service>", "@Received let screenBuilder: Instantiator<Screen>"], conformances: ", @unchecked Sendable")
		}
	}

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func work(ofSizes sizes: [Int], in fixture: (Int) -> [String]) async throws -> TypeBodyWork.BySize {
		try await TypeBodyWork.counts(ofSizes: sizes, filesToDelete: &filesToDelete, in: fixture)
	}

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func expectLinearWork(inSizes sizes: (Int, Int, Int), sourceLocation: SourceLocation = #_sourceLocation, of fixture: (Int) -> [String]) async throws {
		try await TypeBodyWork.expectLinear(inSizes: sizes, filesToDelete: &filesToDelete, sourceLocation: sourceLocation, of: fixture)
	}

	/// A root above `pageCount` pages, each with a loop of its own, whose screen builds the next page, and all but the first
	/// with an actor that receives the builder of the loop before it.
	private static func nestedLoopsWithActors(pageCount: Int) -> [String] {
		let pages = (0..<pageCount).map { page in
			let cache = page > 0 ? ["@Instantiated let cache\(page): Cache\(page)"] : []
			return seamFixtureType(named: "Page\(page)", isFinalClass: true, declarations: ["@Instantiated let screen\(page)Builder: Instantiator<Screen\(page)>"] + cache)
		}
		let screens = (0..<pageCount).map { page in
			let nextPage = page + 1 < pageCount ? ["@Instantiated let page\(page + 1)Builder: Instantiator<Page\(page + 1)>"] : []
			return seamFixtureType(named: "Screen\(page)", isFinalClass: true, declarations: nextPage + ["@Received let screen\(page)Builder: Instantiator<Screen\(page)>"])
		}
		let caches = (1..<pageCount).map { page in
			actor(named: "Cache\(page)", declarations: ["@Received let screen\(page - 1)Builder: Instantiator<Screen\(page - 1)>"])
		}
		return [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let page0Builder: Instantiator<Page0>"])] + pages + screens + caches
	}

	/// Expects a build that is refused for what a `@Sendable` function captures to find it in work that adds twice as much
	/// where the size grows by twice as much: a join keeps a fixed number of declarations, however many reach it.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func expectLinearSearchForCaptures(inSizes sizes: (Int, Int, Int), of fixture: (Int) -> [String]) async throws {
		let work = try await TypeBodyWork.counts(ofSizes: [sizes.0, sizes.1, sizes.2], isRefused: true, filesToDelete: &filesToDelete, in: fixture)
		let steps = [sizes.0, sizes.1, sizes.2].map { work[$0][.findingCapturesOfRoot] }
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}
}
