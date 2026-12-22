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

/// Builds production apps in which one type is reached both beneath and beside what it reads, and compares every
/// instance with the tree written out place by place (`UnrolledProductionTree`), in both orders of each type’s
/// properties.
///
/// The apps in `found` were cut down from ones a search drew: 2.4.6 builds each of them, and a layout that settled a type’s
/// reads from above once per place refused them or wrote code that did not compile.
struct SafeDIToolReadsFromAboveValueTests {
	@Test(arguments: ReadsFromAboveShape.inBothOrders)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func init_givesEachPlaceWhatIsNearestAboveIt_forEachShape(_ shape: ReadsFromAboveShape) async throws {
		guard compileVerificationIsEnabled else { return }
		let outcomes = try #require(try await readsFromAboveOutcomes.value)
		let outcome = try #require(outcomes[shape.tree.name])
		#expect(outcome == nil, "\(outcome ?? "")")
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func init_wrapsValueAboveTheLoopEachRound_whenLoopErasesItUnderItsLabel(reversesProperties: Bool) async throws {
		guard compileVerificationIsEnabled else { return }
		// `Page` holds `service: any Service`, and each `Home` wraps it in an `AnyService` of the same label. The wrapper is
		// no `any Service`, so the `Home` a `Home` builds wraps the value of `Page` too, never the wrapper around it.
		func declarations(_ properties: String...) -> String {
			(reversesProperties ? properties.reversed() : properties).map { "    \($0)" }.joined(separator: "\n")
		}
		let fixture = """
		public protocol Service: AnyObject {}

		public final class AnyService: Service {
		    public init(_ wrapped: any Service) { self.wrapped = wrapped }
		    public let wrapped: any Service
		}

		@Instantiable(fulfillingAdditionalTypes: [Service.self])
		public final class Live: Service, Instantiable {
		    public init() {}
		}

		@Instantiable(isRoot: true)
		public final class Page: Instantiable {
		    public init(service: any Service, homeBuilder: Instantiator<Home>) { self.service = service; self.homeBuilder = homeBuilder }
		\(declarations(#"@Instantiated(fulfilledByType: "Live") public let service: any Service"#, "@Instantiated public let homeBuilder: Instantiator<Home>"))
		}

		@Instantiable
		public final class Home: Instantiable {
		    public init(service: AnyService, homeBuilder: Instantiator<Home>) { self.service = service; self.homeBuilder = homeBuilder }
		\(declarations(#"@Received(fulfilledByDependencyNamed: "service", ofType: Service.self, erasedToConcreteExistential: true) public let service: AnyService"#, "@Instantiated public let homeBuilder: Instantiator<Home>"))
		}
		"""
		let rounds = """
		func roundsWrappingPagesService() -> [Bool] {
		    let page = Page()
		    var home = page.homeBuilder.instantiate()
		    return (0..<3).map { _ in
		        defer { home = home.homeBuilder.instantiate() }
		        return home.service.wrapped === page.service
		    }
		}
		"""
		var filesToDelete = [URL]()
		defer {
			for fileToDelete in filesToDelete {
				try? FileManager.default.removeItem(at: fileToDelete)
			}
		}
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [fixture],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			// The comparison below compiles the generated code with the fixture.
			skipCompileVerification: true,
		)
		let graph = DifferentialValueGraph(
			name: "WrapsEachRound",
			path: DifferentialValuePath(
				fixtureFiles: ["Fixture.swift": fixture, "Rounds.swift": rounds],
				generatedFiles: output.generatedFiles ?? [:],
			),
			probePairs: [DifferentialValueProbePair(name: "rounds", featureExpression: "roundsWrappingPagesService()", knownRightExpression: "[true, true, true]")],
		)
		let comparisons = try #require(try await DifferentialValueOracle.compare(graphs: [graph], filesToDelete: &filesToDelete))
		let result = try #require(comparisons.first).result.get()
		#expect(result.differences.isEmpty, "\(result.report)")
	}
}

/// What is wrong with each app by name, or `nil` where every place holds what it does in the tree written out.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private let readsFromAboveOutcomes = SharedTestWork { () async throws -> [String: String?]? in
	var filesToDelete = [URL]()
	defer {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}
	var outcomes = [String: String?]()
	var graphs = [DifferentialValueGraph]()
	for shape in ReadsFromAboveShape.inBothOrders {
		let tree = shape.tree
		do {
			let output = try await executeSafeDIToolTest(
				swiftFileContent: [tree.fixture],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				// The comparison below compiles the generated code with the fixture.
				skipCompileVerification: true,
			)
			graphs.append(DifferentialValueGraph(
				name: tree.name,
				path: DifferentialValuePath(
					fixtureFiles: ["\(tree.name)Fixture.swift": tree.fixture, "\(tree.name)HandBuilt.swift": tree.handBuiltTree],
					generatedFiles: output.generatedFiles ?? [:],
				),
				probePairs: [DifferentialValueProbePair(
					name: tree.name,
					featureExpression: tree.walk("\(tree.declarations[0].name)()"),
					knownRightExpression: tree.walk(tree.expectedRoot),
				)],
			))
		} catch {
			outcomes[tree.name] = .some("\(error)")
		}
	}
	guard let comparisons = try await DifferentialValueOracle.compare(graphs: graphs, filesToDelete: &filesToDelete) else { return nil }
	for (graph, comparison) in zip(graphs, comparisons) {
		outcomes[graph.name] = switch comparison.result {
		case let .success(result): .some(result.differences.isEmpty ? nil : result.report)
		case let .failure(error): .some("\(error)")
		}
	}
	return outcomes
}

struct ReadsFromAboveShape: Sendable, CustomTestStringConvertible {
	init(_ name: String, _ lines: String) {
		self.name = name
		self.lines = lines
		reversesProperties = false
	}

	let name: String
	let lines: String
	var reversesProperties: Bool

	var tree: UnrolledProductionTree {
		UnrolledProductionTree(reversesProperties ? "\(name)Reversed" : name, lines, reversesProperties: reversesProperties)
	}

	var testDescription: String {
		tree.name
	}

	static let inBothOrders = (found + neighbors + severalForms + kindsOfRead).flatMap { shape -> [ReadsFromAboveShape] in
		var reversed = shape
		reversed.reversesProperties = true
		return [shape, reversed]
	}

	/// Shapes next to the ones the search found.
	private static let neighbors = [
		// `x` is declared again by `Child`, beside the reader: the reader gets the nearer one.
		ReadsFromAboveShape("LowerAgain", """
		Root = + x: X; + child: Child
		Child = + a: A; + x: X
		A = -? x: X
		X
		"""),
		// `Middle` declares `x` again, and the reader is built inside that `x`: `nil`, never the `x` above.
		ReadsFromAboveShape("InsideItself", """
		Root = + sample: Deep; + outerBuilder: Instantiator<Outer>
		Outer = > x: Deep; + middle: Middle
		Middle = + x: Deep
		Deep = + reader: Reader
		Reader = -? x: Deep
		"""),
		// The same, with a builder between them.
		ReadsFromAboveShape("InsideItselfBuilder", """
		Root = + sample: Deep; + outerBuilder: Instantiator<Outer>
		Outer = > x: Deep; + middle: Middle
		Middle = + x: Deep
		Deep = + readerBuilder: Instantiator<Reader>
		Reader = -? x: Deep
		"""),
		// Two wrappers beside each other, one reading the other only if available, and a third type that reads one: one instance.
		ReadsFromAboveShape("LazyMates", """
		Root = + a: LazilyInstantiated<A>; + b: LazilyInstantiated<B>; + c: C
		A = - b: LazilyInstantiated<B>
		B = -? a: LazilyInstantiated<A>
		C = - b: LazilyInstantiated<B>
		"""),
		// Two builders that each build a type that reads the other.
		ReadsFromAboveShape("BuilderMates", """
		Root = + aBuilder: Instantiator<A>; + bBuilder: Instantiator<B>; + c: C
		A = - bBuilder: Instantiator<B>
		B = - aBuilder: Instantiator<A>
		C = - bBuilder: Instantiator<B>
		"""),
		// Properties named as names in generated code are.
		ReadsFromAboveShape("GeneratedNames", """
		Root = + values: Values; + forwarded: Forwarded; + instance: Instance; + make_report: Instantiator<Report>
		Report = - values: Values; - forwarded: Forwarded; - instance: Instance; - make_report: Instantiator<Report>; > title: String
		Values
		Forwarded = - values: Values
		Instance = - forwarded: Forwarded
		"""),
		// A plain wrapper read where only a `Sendable` one is declared above, and a plain one beside: `nil`.
		ReadsFromAboveShape("OtherWrapperBeside", """
		Root = + token: SendableLazilyInstantiated<Token>; + middle: Middle; + elsewhere: Elsewhere
		Middle = + reader: Reader
		Reader = -? token: LazilyInstantiated<Token>
		Elsewhere = + token: LazilyInstantiated<Token>
		Sendable Token
		"""),
		// The same type built a second time beneath the plain wrapper, which it gets there.
		ReadsFromAboveShape("OtherWrapperAbove", """
		Root = + token: SendableLazilyInstantiated<Token>; + middle: Middle; + elsewhere: Elsewhere
		Middle = + reader: Reader
		Reader = -? token: LazilyInstantiated<Token>
		Elsewhere = + token: LazilyInstantiated<Token>; + middle: Middle
		Sendable Token
		"""),
		// Two instances that read each other only if available: the one declared later is built first.
		ReadsFromAboveShape("MutualOnlyIfAvailable", """
		Root = + first: First; + second: Second
		First = -? second: Second
		Second = -? first: First
		"""),
		// Two values that types of a loop only hand on, read out of their wrappers where the loop's `@Sendable` function is
		// made: while the root is, so before anything else reads them, in the order `Reader` declares them, whichever label
		// sorts first.
		ReadsFromAboveShape("LoopHandsOnInDeclaredOrder", """
		Root = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + page: Page
		Page = + stepBuilder: SendableInstantiator<Step>
		Step = + readerBuilder: Instantiator<Reader>
		Reader = - zed: Zed; - amber: Amber; + hopBuilder: Instantiator<Hop>
		Hop = + zed: Zed; + amber: Amber; + pageBuilder: Instantiator<Page>
		Sendable Zed
		Sendable Amber
		"""),
		ReadsFromAboveShape("LoopHandsOnInDeclaredOrderByLaterLabel", """
		Root = + zed: LazilyInstantiated<Zed>; + zulu: LazilyInstantiated<Zulu>; + page: Page
		Page = + stepBuilder: SendableInstantiator<Step>
		Step = + readerBuilder: Instantiator<Reader>
		Reader = - zed: Zed; - zulu: Zulu; + hopBuilder: Instantiator<Hop>
		Hop = + zed: Zed; + zulu: Zulu; + pageBuilder: Instantiator<Page>
		Sendable Zed
		Sendable Zulu
		"""),
		// The same values handed on by a loop that branches: `Fork` builds `Left`, which reads `zed`, then `Right`, which reads
		// `amber`, and each builds `Hop`, which builds `Page` again. The `@Sendable` function of `Fork` reads `zed` first,
		// as a walk from `Fork` meets it, wherever the types stand in the source.
		ReadsFromAboveShape("BranchingLoopHandsOnInDeclaredOrder", """
		Root = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + page: Page
		Left = - zed: Zed; + hop: Hop
		Right = - amber: Amber; + hop: Hop
		Hop = + zed: Zed; + amber: Amber; + pageBuilder: Instantiator<Page>
		Fork = + left: Left; + right: Right
		Page = + forkBuilder: SendableInstantiator<Fork>
		Sendable Zed
		Sendable Amber
		"""),
		ReadsFromAboveShape("BranchingLoopHandsOnInDeclaredOrderForkFirst", """
		Root = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + page: Page
		Fork = + left: Left; + right: Right
		Left = - zed: Zed; + hop: Hop
		Right = - amber: Amber; + hop: Hop
		Hop = + zed: Zed; + amber: Amber; + pageBuilder: Instantiator<Page>
		Page = + forkBuilder: SendableInstantiator<Fork>
		Sendable Zed
		Sendable Amber
		"""),
		// `Fork` builds `Left`, in the loop, which reads `zed`, then `Side`, outside it, which reads `amber`: `zed` first, as
		// `Fork` declares them.
		ReadsFromAboveShape("LoopAndSideHandOnInDeclaredOrder", """
		Root = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + page: Page
		Left = - zed: Zed; + hop: Hop
		Side = - amber: Amber
		Hop = + zed: Zed; + amber: Amber; + pageBuilder: Instantiator<Page>
		Fork = + left: Left; + side: Side
		Page = + forkBuilder: SendableInstantiator<Fork>
		Sendable Zed
		Sendable Amber
		"""),
		// A loop whose `@Sendable` function reads a value that every caller of `Page` holds as a plain wrapper: the root's,
		// then `Hop`'s own on every later round. Each builds `Page` through a builder, which takes the instance when it runs,
		// so `Left` reads the root's `zed`, then `Hop`'s.
		ReadsFromAboveShape("LoopTakesInstanceOfEachRoundsWrapper", """
		Root = + zed: LazilyInstantiated<Zed>; + pageBuilder: Instantiator<Page>
		Page = + leftBuilder: SendableInstantiator<Left>
		Left = - zed: Zed; + hopBuilder: Instantiator<Hop>
		Hop = + zed: LazilyInstantiated<Zed>; + pageBuilder: Instantiator<Page>
		Sendable Zed
		"""),
		// The branching loop above, with `Hop` holding both values as plain wrappers of its own.
		ReadsFromAboveShape("BranchingLoopTakesInstancesOfOwnWrappers", """
		Root = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + pageBuilder: Instantiator<Page>
		Left = - zed: Zed; + hopBuilder: Instantiator<Hop>
		Right = - amber: Amber; + hopBuilder: Instantiator<Hop>
		Hop = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + pageBuilder: Instantiator<Page>
		Fork = + left: Left; + right: Right
		Page = + forkBuilder: SendableInstantiator<Fork>
		Sendable Zed
		Sendable Amber
		"""),
		// A loop in which a type beneath the walk's start declares again a value the start takes: what that type's own
		// receivers read is its value, not the start's, so the start reads `amber` first, which `Reader` receives from above,
		// and `zed` only where `Step`, beneath `Fork`'s own `step`, receives it.
		ReadsFromAboveShape("LoopReadsPastADeclarationAgain", """
		Root = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + page: Page
		Reader = - amber: Amber
		Step = - zed: Zed; + amber: Amber; + pageBuilder: Instantiator<Page>
		Hop = + zed: Zed; + step: Step
		Fork = + hop: Hop; + reader: Reader; + step: Step
		Page = + forkBuilder: SendableInstantiator<Fork>
		Sendable Zed
		Sendable Amber
		"""),
		// `Own` declares `zed` again above the `Left` it builds, so `Right`'s read of `amber` comes first, then `Left`'s read
		// of `zed` beneath `Fork`.
		ReadsFromAboveShape("BranchingLoopReadsPastADeclarationAgain", """
		Root = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + page: Page
		Right = - amber: Amber; + end: End
		Left = - zed: Zed; + end: End
		End = + zed: Zed; + amber: Amber; + pageBuilder: Instantiator<Page>
		Own = + zed: Zed; + left: Left
		Fork = + own: Own; + right: Right; + left: Left
		Page = + forkBuilder: SendableInstantiator<Fork>
		Sendable Zed
		Sendable Amber
		"""),
		// `Hop` declares both values again, so `Tail`'s read of `zed` beneath it is `Hop`'s: the start reads `amber` first,
		// through its own builder of `NeedsAmber`, then `zed`.
		ReadsFromAboveShape("LoopOfBuildersReadsPastADeclarationAgain", """
		Root = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + page: Page
		NeedsAmber = - amber: Amber
		NeedsZed = - zed: Zed
		Tail = - zed: Zed; + pageBuilder: Instantiator<Page>
		Hop = + zed: Zed; + amber: Amber; + tailBuilder: Instantiator<Tail>
		Fork = + hopBuilder: Instantiator<Hop>; + amberBuilder: Instantiator<NeedsAmber>; + zedBuilder: Instantiator<NeedsZed>
		Page = + forkBuilder: SendableInstantiator<Fork>
		Sendable Zed
		Sendable Amber
		"""),
		// Three values, each read by one branch of `Fork`, and `Hop` beneath each branch declares all three again: only the
		// branches' own reads count, in the order `Fork` declares the branches.
		ReadsFromAboveShape("BranchesReadPastADeclarationAgainInDeclaredOrder", """
		Root = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + coral: LazilyInstantiated<Coral>; + page: Page
		Gate = - coral: Coral; + pageBuilder: Instantiator<Page>
		Hop = + zed: Zed; + amber: Amber; + coral: Coral; + gateBuilder: Instantiator<Gate>
		Left = - zed: Zed; + hop: Hop
		Right = - amber: Amber; + hop: Hop
		Last = - coral: Coral; + hop: Hop
		Fork = + left: Left; + right: Right; + last: Last
		Page = + forkBuilder: SendableInstantiator<Fork>
		Sendable Zed
		Sendable Amber
		Sendable Coral
		"""),
		// One type built by a plain builder and by a `Sendable` one.
		ReadsFromAboveShape("TwoCopies", """
		Root = + copyBuilder: Instantiator<Copy>; + sendableCopyBuilder: SendableInstantiator<Copy>; + value: Value
		Copy = - value: Value; + inner: Inner
		Inner = - value: Value
		Sendable Value
		"""),
	]

	/// Loops whose types receive one label in two forms no one value carries, which a layout with one parameter per label
	/// refused: the types of the loop that are built again beneath a declaration of the label each read the form they spell.
	private static let severalForms = [
		// Two unrelated types: the second round's `C` gets `S`'s `Y`, and every `B` gets `nil`.
		loops("TwoTypes", b: "-? x: X", c: "-? x: Y", s: "+ x: Y"),
		// The root declares `x: Y` too, which the first round's `C` gets.
		loops("TwoTypesBeneathOne", root: "+ x: Y; ", b: "-? x: X", c: "-? x: Y", s: "+ x: Y"),
		// An instance and a builder of its type.
		loops("InstanceAndBuilder", b: "-? x: X", c: "-? x: Instantiator<X>", s: "+ x: X"),
		// A wrapper under a name of the receive's own, and its instance: nothing provides either in the first round.
		loops("RenamedWrapperAndInstance", b: "-? lazyX: LazilyInstantiated<X> from x: LazilyInstantiated<X>", c: "-? x: X", s: "+ x: LazilyInstantiated<X>"),
		// A required instance beside its wrapper only if available: both read the nearest wrapper.
		loops("InstanceBesideWrapper", root: "+ x: LazilyInstantiated<X>; ", b: "- x: X", c: "-? x: LazilyInstantiated<X>", s: "+ x: LazilyInstantiated<X>"),
		// A required instance beside a renamed wrapper, which the root's plain instance gives no value.
		loops("InstanceBesideRenamedWrapper", root: "+ x: X; ", b: "- x: X", c: "-? lazyX: LazilyInstantiated<X> from x: LazilyInstantiated<X>", s: "+ x: LazilyInstantiated<X>"),
	].flatMap(\.self) + [
		// Six types between the two rounds each declare the label.
		ReadsFromAboveShape("TwoTypesBeneathSix", """
		Root = + aBuilder: Instantiator<A>
		A = + b: B; + c: C; + s4Builder: Instantiator<S4>
		B = -? x: X
		C = -? x: Y
		S4 = + x: Y; + next: S2
		S2 = + x: Y; + next: S6
		S6 = + x: Y; + next: S1
		S1 = + x: Y; + next: S5
		S5 = + x: Y; + next: S3
		S3 = + x: Y; + aBuilder: Instantiator<A>
		X
		Y
		"""),
		// The type that reads both is built again through a second loop inside the first.
		ReadsFromAboveShape("LoopInLoop", """
		Root = + l: LazilyInstantiated<L>; + wBuilder: Instantiator<W>
		W = + uBuilder: Instantiator<U>; + vBuilder: Instantiator<V>; + xBuilder: Instantiator<X>
		U = + pBuilder: Instantiator<P>; + wBuilder: Instantiator<W>
		P = + l: LazilyInstantiated<L>; + uBuilder: Instantiator<U>
		V = - l: L
		X = -? l: LazilyInstantiated<L>
		L
		"""),
		// The type between the two loops declares the label too.
		ReadsFromAboveShape("LoopInLoopDeclaredTwice", """
		Root = + l: LazilyInstantiated<L>; + wBuilder: Instantiator<W>
		W = + uBuilder: Instantiator<U>; + vBuilder: Instantiator<V>; + xBuilder: Instantiator<X>
		U = + l: LazilyInstantiated<L>; + pBuilder: Instantiator<P>; + wBuilder: Instantiator<W>
		P = + l: LazilyInstantiated<L>; + uBuilder: Instantiator<U>
		V = - l: L
		X = -? l: LazilyInstantiated<L>
		L
		"""),
		// The wrapper is read outside the inner loop.
		ReadsFromAboveShape("LoopInLoopReadOutside", """
		Root = + l: LazilyInstantiated<L>; + wBuilder: Instantiator<W>
		W = + uBuilder: Instantiator<U>; + vBuilder: Instantiator<V>
		U = + pBuilder: Instantiator<P>; + wBuilder: Instantiator<W>; + yBuilder: Instantiator<Y>
		P = + l: LazilyInstantiated<L>; + uBuilder: Instantiator<U>
		V = - l: L
		Y = -? l: LazilyInstantiated<L>
		L
		"""),
		// The same beneath plain instances, which give the wrapper no value.
		ReadsFromAboveShape("LoopInLoopOfInstances", """
		Root = + l: L; + wBuilder: Instantiator<W>
		W = + uBuilder: Instantiator<U>; + vBuilder: Instantiator<V>; + xBuilder: Instantiator<X>
		U = + pBuilder: Instantiator<P>; + wBuilder: Instantiator<W>
		P = + l: L; + uBuilder: Instantiator<U>
		V = - l: L
		X = -? l: LazilyInstantiated<L>
		L
		"""),
	]

	/// `A` builds `B` and `C`, which read `x` as `b` and `c` spell it, and a builder of `S`, which declares `x` as `s`
	/// spells it and builds `A` again: with one way into the loop and with two, and with every type `Sendable` or none.
	private static func loops(_ name: String, root: String = "", b: String, c: String, s: String) -> [ReadsFromAboveShape] {
		[false, true].flatMap { hasTwoWaysIn in
			let lines = """
			Root = \(root)+ aBuilder: Instantiator<A>\(hasTwoWaysIn ? "; + other: Other\nOther = + aBuilder: Instantiator<A>" : "")
			A = + b: B; + c: C; + sBuilder: Instantiator<S>
			B = \(b)
			C = \(c)
			S = \(s); + aBuilder: Instantiator<A>
			X
			Y
			"""
			let name = hasTwoWaysIn ? "\(name)TwoWays" : name
			return [
				ReadsFromAboveShape(name, lines),
				ReadsFromAboveShape("\(name)Sendable", lines
					.split(separator: "\n").map { "Sendable \($0)" }.joined(separator: "\n")
					.replacingOccurrences(of: "Instantiator<", with: "SendableInstantiator<")
					.replacingOccurrences(of: "LazilyInstantiated<", with: "SendableLazilyInstantiated<")),
			]
		}
	}

	/// Every kind of read, with the reader and its builder declared before what they read and, reversed, after it: beside
	/// one another, in the loop of `Page` and `Home`, and, for a rename, in the loop of `Row` with itself.
	private static let kindsOfRead = [
		kindOfRead("AsDeclared", declared: "any Shape = Circle", read: "- service: any Shape = Circle", beneath: "- service: any Shape = Circle"),
		kindOfRead("OnlyIfAvailable", declared: "any Shape = Circle", read: "-? service: any Shape = Circle", beneath: "-? service: any Shape = Circle"),
		kindOfRead("NewLabel", declared: "any Shape = Circle", read: "- shape: any Shape from service: any Shape = Circle", beneath: "- shape: any Shape = Circle"),
		kindOfRead("NewLabelOnlyIfAvailable", declared: "any Shape = Circle", read: "-? shape: any Shape from service: any Shape = Circle", beneath: "-? shape: any Shape = Circle"),
		kindOfRead("NewLabelWrapped", declared: "any Shape = Circle", read: "-? shape: AnyShape from service: any Shape = Circle", beneath: "-? shape: AnyShape = Circle"),
		kindOfRead("SameLabel", declared: "Circle", read: "- service: any Shape from service: Circle = Circle", beneath: "- service: any Shape = Circle"),
		kindOfRead("SameLabelOnlyIfAvailable", declared: "Circle", read: "-? service: any Shape from service: Circle = Circle", beneath: "-? service: any Shape = Circle"),
		kindOfRead("SameLabelWrapped", declared: "any Shape = Circle", read: "-? service: AnyShape from service: any Shape = Circle", beneath: "-? service: AnyShape = Circle"),
		kindOfRead("SameLabelWrappedAgain", declared: "AnyShape = Circle", read: "-? service: AnyShape from service: AnyShape = Circle", beneath: "-? service: AnyShape = Circle"),
		kindOfRead("LazyInstance", declared: "LazilyInstantiated<Circle>", read: "-? service: Circle", beneath: "-? service: Circle"),
		kindOfRead("LazyWrapper", declared: "LazilyInstantiated<Circle>", read: "-? service: LazilyInstantiated<Circle>", beneath: "-? service: LazilyInstantiated<Circle>"),
		kindOfRead("LazyRenamed", declared: "LazilyInstantiated<Circle>", read: "-? service: any Shape from service: Circle = Circle", beneath: "-? service: any Shape = Circle"),
		// What is read through a builder that is read itself.
		ReadsFromAboveShape("ReadOfBuilder", """
		Root = + holder: Holder; + readerBuilder: Instantiator<Reader>; + service: any Shape = Circle
		Holder = -? readerBuilder: Instantiator<Reader>
		Reader = -? service: AnyShape from service: any Shape = Circle
		Circle
		"""),
		// Two types that each wrap the other under its own label: the one declared later is built first, and gets `nil`.
		ReadsFromAboveShape("MutualRenames", """
		Root = + first: any Shape = First; + second: any Form = Second
		First = -? second: AnyForm from second: any Form = Second
		Second = -? first: AnyShape from first: any Shape = First
		"""),
	]

	private static func kindOfRead(_ name: String, declared: String, read: String, beneath: String) -> ReadsFromAboveShape {
		ReadsFromAboveShape("Read\(name)", """
		Root = + readerBuilder: Instantiator<Reader>; + reader: Reader; + pageBuilder: Instantiator<Page>; + rowsBuilder: Instantiator<Rows>; + service: \(declared)
		Page = + homeBuilder: Instantiator<Home>; + service: \(declared)
		Home = + leafBuilder: Instantiator<Leaf>; + pageBuilder: Instantiator<Page>; \(read)
		Rows = + rowBuilder: Instantiator<Row>; + service: \(declared)
		Row = + rowBuilder: Instantiator<Row>; + leafBuilder: Instantiator<Leaf>; \(read)
		Reader = \(read)
		Leaf = \(beneath)
		Circle
		""")
	}

	/// Apps a search drew, cut down to what the failure needs.
	private static let found = [
		ReadsFromAboveShape("Found1", """
		QuillRoot = + firstBirchPresenter: BirchPresenter; + thistleSorterBuilder: Instantiator<ThistleSorter>
		GraniteCache = -? yarrowNote: [String]
		ZephyrIndex = + firstZincSession: ZincSession; - zephyrIndexBuilder: Instantiator<ZephyrIndex>
		VelvetPlanner = + graniteCache: GraniteCache; - velvetPlannerBuilder: Instantiator<VelvetPlanner>
		BasaltReader = -? velvetPlannerBuilder: Instantiator<VelvetPlanner>
		BirchPresenter = + zephyrIndexBuilder: Instantiator<ZephyrIndex>; + velvetPlannerBuilder: Instantiator<VelvetPlanner>
		ThistleSorter = + secondZincSession: ZincSession; > yarrowNote: [String]
		ZincSession = + secondBirchPresenter: BirchPresenter; + basaltReader: BasaltReader
		"""),
		ReadsFromAboveShape("Found2", """
		PrairieApp = + firstDuneEditorBuilder: Instantiator<DuneEditor>; + wharfWriter: WharfWriter
		MapleStore = - isOpen: String?
		DunePlanner = + firstNectarGateway: NectarGateway
		ThistleStore = - thistleStoreBuilder: Instantiator<ThistleStore>; + mapleStore: MapleStore
		AmberService = - thistleStoreBuilder: Instantiator<ThistleStore>; + secondDuneEditorBuilder: Instantiator<DuneEditor>; - amberServiceBuilder: Instantiator<AmberService>
		DuneEditor = + amberServiceBuilder: Instantiator<AmberService>; + thistleStoreBuilder: Instantiator<ThistleStore>; > isOpen: String?
		NectarGateway = + dunePlannerBuilder: Instantiator<DunePlanner>
		WharfWriter = + dunePlanner: DunePlanner; + secondNectarGateway: NectarGateway
		"""),
		ReadsFromAboveShape("Found3", """
		LinenMain = + firstSaffronScreen: SaffronScreen
		QuillLoader = +? secondSaffronScreen: SaffronScreen
		DriftGateway = + rippleRouter: any Quilling = RippleRouter
		PebbleGateway = + driftGatewayBuilder: Instantiator<DriftGateway>
		RippleRouter = -? secondSaffronScreen: SaffronScreen; - driftGatewayBuilder: Instantiator<DriftGateway>; + quillLoader: QuillLoader
		SaffronScreen = + pebbleGateway: any NectarApi = PebbleGateway
		"""),
		ReadsFromAboveShape("Found4", """
		KestrelMain = + firstUmberEngine: UmberEngine
		HarborSorter = - firstPrairieClientBuilder: Instantiator<PrairieClient>
		UmberEngine = + firstPrairieClientBuilder: Instantiator<PrairieClient>; + harborSorterBuilder: Instantiator<HarborSorter>
		PrairieTracker = + rippleMixer: RippleMixer
		RippleMixer = + secondPrairieClientBuilder: Instantiator<PrairieClient>
		PrairieClient = -? rippleMixer: RippleMixer; -? harborSorterBuilder: Instantiator<HarborSorter>; + secondUmberEngine: UmberEngine; + prairieTracker: PrairieTracker
		"""),
		ReadsFromAboveShape("Found5", """
		LanternMain = + firstSaffronWriterBuilder: Instantiator<SaffronWriter>; + linenCourier: LinenCourier
		LinenCourier = + secondSaffronWriterBuilder: Instantiator<SaffronWriter>; -? zincUser: PlainZincUser
		BasaltStore = + linenCourierBuilder: Instantiator<LinenCourier>; + velvetSessionBuilder: Instantiator<VelvetSession>
		VelvetSession = - linenCourierBuilder: Instantiator<LinenCourier>
		SaffronWriter = -? velvetSessionBuilder: Instantiator<VelvetSession>; > zincUser: PlainZincUser; + basaltStore: BasaltStore
		"""),
		ReadsFromAboveShape("Found6", """
		MapleMain = + nectarService: NectarService
		FlintEngine = + firstZephyrQueue: any WillowIndigoProviding = ZephyrQueue
		YarrowFeed = - flintEngineBuilder: Instantiator<FlintEngine>
		EchoQuillSession = + yarrowFeedBuilder: Instantiator<YarrowFeed>; + flintEngineBuilder: Instantiator<FlintEngine>
		SageSession = -? yarrowFeedBuilder: Instantiator<YarrowFeed>
		NectarService = + firstHarborVault: HarborVault; + secondZephyrQueue: ZephyrQueue
		NimbusQueue = + secondHarborVault: HarborVault; + sageSession: SageSession
		HarborVault = + echoQuillSession: EchoQuillSession; -? secondZephyrQueue: ZephyrQueue
		ZephyrQueue = + nimbusQueue: NimbusQueue
		"""),
		ReadsFromAboveShape("Found7", """
		EchoMain = + kestrelPlannerBuilder: Instantiator<KestrelPlanner>; + alderLoader: AlderLoader; + quillRouterBuilder: Instantiator<QuillRouter>
		KelpPanel = + kelpPanelBuilder: Instantiator<KelpPanel>
		AlderRouter = + firstKelpPanel: KelpPanel
		AlderLoader = - quillRouterBuilder: Instantiator<QuillRouter>; + alderLoaderBuilder: Instantiator<AlderLoader>
		QuillRouter = - kestrelPlannerBuilder: Instantiator<KestrelPlanner>
		KestrelPlanner = + secondKelpPanel: KelpPanel; - quillRouterBuilder: Instantiator<QuillRouter>; + alderRouterBuilder: SendableInstantiator<AlderRouter>
		"""),
		ReadsFromAboveShape("Found8", """
		VelvetRoot = + firstHazelPresenter: HazelPresenter
		Sendable WharfPlanner = + secondHazelPresenter: HazelPresenter; + juniperRouter: any Ambering = JuniperRouter
		Sendable HazelPresenter = + cobaltLoader: CobaltLoader; + opalLedgerBuilder: SendableInstantiator<OpalLedger>; + wharfPlannerBuilder: SendableInstantiator<WharfPlanner>
		Sendable CobaltLoader = -? juniperRouter: any Ambering
		Sendable JuniperRouter = - cobaltLoader: CobaltLoader; -? opalLedgerBuilder: SendableInstantiator<OpalLedger>
		Sendable OpalLedger = - wharfPlannerBuilder: SendableInstantiator<WharfPlanner>; + thirdHazelPresenter: HazelPresenter
		"""),
		ReadsFromAboveShape("Found9", """
		QuartzApp = + indigoCache: IndigoCache; + willowMonitor: WillowMonitor
		IndigoCache = + driftPlanner: DriftPlanner; -? glacierCoordinatorBuilder: SendableInstantiator<GlacierCoordinator>
		GlacierCoordinator = - indigoCacheBuilder: SendableInstantiator<IndigoCache>; -? cobaltPlannerBuilder: SendableInstantiator<CobaltPlanner>
		DriftPlanner = + willowMonitorBuilder: SendableInstantiator<WillowMonitor>; + cobaltPlannerBuilder: SendableInstantiator<CobaltPlanner>
		WillowMonitor = + glacierCoordinatorBuilder: SendableInstantiator<GlacierCoordinator>; + indigoCacheBuilder: SendableInstantiator<IndigoCache>
		CobaltPlanner = - willowMonitorBuilder: SendableInstantiator<WillowMonitor>
		"""),
		ReadsFromAboveShape("Found10", """
		ZephyrRoot = + firstUplandEditor: UplandEditor
		Sendable JuniperStore = -? harborGatewayBuilder: SendableInstantiator<HarborGateway>
		Sendable UplandEditor = + juniperStore: JuniperStore; + mapleApi: IndigoMixer
		Sendable HarborGateway = > indigoMixer: IndigoMixer; + driftMonitor: DriftMonitor
		Sendable IndigoMixer = + driftMonitorBuilder: SendableInstantiator<DriftMonitor>; -? indigoMixer: IndigoMixer; + harborGatewayBuilder: SendableInstantiator<HarborGateway>
		Sendable DriftMonitor = + secondUplandEditor: UplandEditor; - driftMonitorBuilder: SendableInstantiator<DriftMonitor>
		"""),
		ReadsFromAboveShape("Found11", """
		QuillMain = + meadowScreen: MeadowScreen
		DuneManager = + firstYarrowCoordinator: YarrowCoordinator
		MapleSession = -? firstYarrowCoordinator: YarrowCoordinator; + firstDuneManager: DuneManager; - acornReaderBuilder: Instantiator<AcornReader>
		AcornReader = -? nectarYarrowLedgerBuilder: Instantiator<DuneManager>; + secondDuneManager: DuneManager; + mapleSession: MapleSession; - mapleSessionBuilder: Instantiator<MapleSession>
		MeadowScreen = + linenTracker: LinenTracker; + secondYarrowCoordinator: YarrowCoordinator
		HarborSession = -? mapleSession: MapleSession
		LinenTracker
		YarrowCoordinator = + acornReaderBuilder: Instantiator<AcornReader>; + mapleSessionBuilder: Instantiator<MapleSession>; - linenTracker: LinenTracker; + harborSession: HarborSession
		"""),
		ReadsFromAboveShape("Found12", """
		OpalApp = + firstZincPlanner: ZincPlanner
		KestrelMixer = + alderIndex: AlderIndex; + irisSession: IrisSession
		DriftManager = + kestrelMixer: KestrelMixer; - firstDriftManagerBuilder: Instantiator<DriftManager>; - secondDriftManagerBuilder: Instantiator<DriftManager>
		ZincPlanner = + firstDriftManagerBuilder: Instantiator<DriftManager>; + secondDriftManagerBuilder: Instantiator<DriftManager>
		IrisSession = -? secondZincPlanner: ZincPlanner
		AlderIndex = + secondZincPlanner: ZincPlanner
		"""),
		ReadsFromAboveShape("Found13", """
		UmberApp = + juniperCourier: JuniperCourier; + sagePresenter: SagePresenter
		AcornGateway
		PebbleBadge = -? acornGateway: AcornGateway
		Sendable SagePresenter = + firstJuniperCourierBuilder: SendableInstantiator<JuniperCourier>
		SageGateway = + acornGateway: LazilyInstantiated<AcornGateway>; + secondJuniperCourierBuilder: Instantiator<JuniperCourier>
		JuniperCourier = + pebbleBadge: PebbleBadge; + sageGateway: SageGateway; -? firstJuniperCourierBuilder: SendableInstantiator<JuniperCourier>
		"""),
		ReadsFromAboveShape("Found14", """
		IndigoRoot = + firstNectarEngine: any VesperProviding = NectarEngine
		Sendable BasaltMonitor = -? title: [String]
		HarborPlanner = -? rippleVaultBuilder: SendableInstantiator<RippleVault>; -? secondHarborPlannerBuilder: SendableInstantiator<HarborPlanner>; + secondNectarEngine: NectarEngine; > title: [String]
		RippleVault = + firstHarborPlannerBuilder: Instantiator<HarborPlanner>; + basaltMonitor: BasaltMonitor
		NectarEngine = + rippleVaultBuilder: SendableInstantiator<RippleVault>; + secondHarborPlannerBuilder: SendableInstantiator<HarborPlanner>
		"""),
		ReadsFromAboveShape("Found15", """
		EmberMain = + quartzFeed: QuartzFeed
		LinenPresenter = + firstSaffronVault: SaffronVault
		Sendable MaplePresenter
		Sendable MaplePlanner = -? linenPresenterBuilder: SendableInstantiator<LinenPresenter>
		RavenClient = + hazelCoordinatorBuilder: SendableInstantiator<HazelCoordinator>; + maplePresenter: MaplePresenter; + linenPresenterBuilder: SendableInstantiator<LinenPresenter>
		HazelCoordinator = + maplePlanner: MaplePlanner; + zincCourier: ZincCourier
		QuartzFeed = + secondSaffronVault: SaffronVault; + linenPresenter: LinenPresenter
		SaffronVault = + hazelCoordinator: HazelCoordinator; + ravenClient: RavenClient; -? maplePresenter: MaplePresenter
		ZincCourier = -? hazelCoordinatorBuilder: SendableInstantiator<HazelCoordinator>
		"""),
		ReadsFromAboveShape("Found16", """
		RippleRoot = + firstGlacierLoader: GlacierLoader; + lanternManager: LanternManager
		Sendable MapleQueue = + secondGlacierLoader: GlacierLoader; + prairieCache: PrairieCache; + pebbleTracker: PebbleTracker
		Sendable PebbleTracker = + firstMapleQueueBuilder: SendableInstantiator<MapleQueue>
		Sendable SaffronIndex = + firstSaffronIndexBuilder: SendableInstantiator<SaffronIndex>; - secondMapleQueueBuilder: SendableInstantiator<MapleQueue>
		Sendable GlacierLoader = + glacierLoaderBuilder: SendableInstantiator<GlacierLoader>
		Sendable ThistleSorter = - thistleSorterBuilder: SendableInstantiator<ThistleSorter>; + saffronIndex: SaffronIndex
		Sendable PrairieCache = - thistleSorterBuilder: SendableInstantiator<ThistleSorter>; - secondSaffronIndexBuilder: SendableInstantiator<SaffronIndex>
		Sendable LanternManager = + thistleSorterBuilder: SendableInstantiator<ThistleSorter>; + secondMapleQueueBuilder: SendableInstantiator<MapleQueue>; + secondSaffronIndexBuilder: SendableInstantiator<SaffronIndex>
		"""),
		ReadsFromAboveShape("Found17", """
		UmberRoot = + firstYarrowCoordinator: YarrowCoordinator
		BirchCache = + emberPresenter: EmberPresenter; + vesperEngine: VesperEngine
		EmberPresenter = + firstZincPanelBuilder: Instantiator<ZincPanel>; + uplandCoordinatorBuilder: Instantiator<UplandCoordinator>
		UplandCoordinator = -? firstZincPanelBuilder: Instantiator<ZincPanel>; -? birchVesperEngine: VesperEngine
		YarrowCoordinator = + secondZincPanelBuilder: Instantiator<ZincPanel>; + birchCache: BirchCache
		ZincPanel = > birchVesperEngine: VesperEngine; + secondYarrowCoordinator: YarrowCoordinator
		VesperEngine = -? uplandCoordinatorBuilder: Instantiator<UplandCoordinator>
		"""),
		ReadsFromAboveShape("Found18", """
		VesperApp = + alderRouter: AlderRouter
		Sendable DuneParser = -? lanternOrder: PlainLanternOrder
		AlderRouter = + uplandSorterBuilder: Instantiator<UplandSorter>
		EmberSorter = + alderRouterBuilder: SendableInstantiator<AlderRouter>; > lanternOrder: PlainLanternOrder
		UplandSorter = - uplandSorterBuilder: Instantiator<UplandSorter>; + duneParser: DuneParser; + emberSorterBuilder: Instantiator<EmberSorter>
		"""),
		ReadsFromAboveShape("Found19", """
		HarborRoot = + firstGlacierFeed: GlacierFeed
		PebbleClient
		NimbusFeed = + vesperBadgeBuilder: Instantiator<VesperBadge>; + pebbleSessionBuilder: Instantiator<PebbleSession>
		PebbleSession = -? vesperBadgeBuilder: Instantiator<VesperBadge>
		VesperBadge = +? cedarReader: CedarReader; -? pebbleSessionBuilder: Instantiator<PebbleSession>
		CedarReader = - pebbleClient: PebbleClient; + secondGlacierFeed: GlacierFeed
		GlacierFeed = + pebbleClient: PebbleClient; + nimbusFeed: NimbusFeed; + cedarReaderBuilder: Instantiator<CedarReader>
		"""),
		ReadsFromAboveShape("Found20", """
		MeadowMain = + firstIrisBadge: IrisBadge
		LanternReader = -? isOpen: String; + quartzPresenter: QuartzPresenter
		RippleMixer = > isOpen: String; + secondIrisBadge: IrisBadge; -? lanternReaderBuilder: Instantiator<LanternReader>
		QuartzPresenter = - rippleMixerBuilder: Instantiator<RippleMixer>
		IrisBadge = + rippleMixerBuilder: Instantiator<RippleMixer>; + lanternReaderBuilder: Instantiator<LanternReader>
		"""),
		ReadsFromAboveShape("Found21", """
		NimbusMain = + firstHazelTracker: HazelTracker; + firstHazelFeedBuilder: SendableInstantiator<HazelFeed>
		HazelFeed = + wharfQueue: WharfQueue; + secondHazelTracker: HazelTracker
		HazelTracker = + willowStoreBuilder: SendableInstantiator<WillowStore>; + secondHazelFeedBuilder: SendableInstantiator<HazelFeed>
		WharfQueue = -? willowStoreBuilder: SendableInstantiator<WillowStore>
		WillowStore = - firstHazelFeedBuilder: SendableInstantiator<HazelFeed>; - secondHazelFeedBuilder: SendableInstantiator<HazelFeed>
		"""),
		ReadsFromAboveShape("Found22", """
		NectarMain = + vesperMixer: VesperMixer; + meadowFeed: MeadowFeed; + kestrelStore: KestrelStore
		VesperMixer = - kestrelStore: KestrelStore
		ZincMixer = -? zephyrParserBuilder: Instantiator<ZephyrParser>
		ZephyrParser = - zincMixerBuilder: Instantiator<ZincMixer>; + secondMeadowFeed: MeadowFeed; -? vesperMixer: VesperMixer
		KestrelStore = + zincMixerBuilder: Instantiator<ZincMixer>; + zephyrParserBuilder: Instantiator<ZephyrParser>
		MeadowFeed = + secondKestrelStore: KestrelStore
		"""),
	]
}
