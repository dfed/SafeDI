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

/// The lazy receive on a cycle draw: a lazy wrapper a type on a cycle declares, whose value a type on that cycle receives.
/// `Hub` builds `Reader`, which builds `Opener`, which declares `leaf` as a `LazilyInstantiated` or a
/// `SendableLazilyInstantiated` and builds `Hub` again. `Reader` receives `leaf` (`ReceiveKind`): only if available or
/// required, under its own label or renamed (`fulfilledByDependencyNamed: "leaf"`, `currentLeaf`), and, renamed and only if
/// available, now and then erased to `(any Leafing)?`. `Root` holds `Hub` once or twice, and may build a `leaf` of its own,
/// by value or only if available (`Leaf?`; a required receive always has one); now and then `Hub` also builds `Provider`,
/// which builds a `leaf` of its own, by value or only if available, and `Reader` beneath it, so the function that builds
/// `Reader` is called with the wrapper, with a value, and with `nil`; and now and then `Reader` also builds `OtherOpener`,
/// which declares `leaf` as the other lazy wrapper, so that calls hold both wrapper kinds. Every edge between the types is
/// one of the seven wrappers (`Wrapper`, the template's): by value, the two instantiators, the two erased ones and the two
/// lazy wrappers, `Sendable` ones in a graph whose types are all `Sendable` (`isSendable`) and, now and then, `Sendable`
/// instantiators between types that are not `Sendable`, whose `@Sendable` closures a loop's lazy wrapper must not be
/// captured in. Every cycle is closed by an instantiator: the tool rejects a cycle of values and lazy wrappers ("A lazily
/// instantiated dependency is created once, so it cannot break a dependency cycle"). Each type declares its properties in
/// the drawn order or in reverse; `Leaf` lives in the feature module, or the cycle with it, or both in the app module
/// (`Placement`); a `Hub` of the feature module is
/// now and then a seam (`hubIsSeam`), whose `Reader` now and then holds `Opener`, declared in the app module, as a hole
/// each call of the seam fills (`openerFillsAHole`); `Root` now and then generates a mock; and every type's name starts
/// with `S<seed>_` (`typePrefix`), so that the comparator compiles many seeds' graphs into one batch.
///
/// The tool runs on the modules as Bazel runs it (`.moduleInfo`) in half the graphs, and as the SwiftPM plugin does
/// (`.swiftPackagePlugin`) in the rest.
///
/// What each probe reads follows from the Manual's `LazilyInstantiated` and "Eager instances at a lazy cycle's calls" in
/// `cycle-generation.md`: each instance is created at its first read, in the tree and in the mock alike, so reaching an
/// opener creates its `Leaf` only where building it reads the instance: where it builds `Hub` by value and `Hub` builds
/// `Reader` by value (`leavesBuilt(building:in:)`). The `Reader`
/// beneath an opener holds that opener's instance, and the `Reader` reached from `Root` holds the nearest `leaf` above it:
/// `Provider`'s, `Root`'s, or `nil`. Release 2.4.5 creates the instance where an `Opener` on the path of the root's body
/// builds `Hub` by value (its only-if-available cycle parameter takes the value); the draw expects the first read, as the
/// rule does.
///
/// The axes of the shape matrix, each drawn or argued:
/// - Declaration order: drawn (`reversedTypes`: each type declares its properties in the drawn order or in reverse, so
///   `leaf` comes before or after the edge that leads to its readers in `Root`, `Provider`, `Opener` and `OtherOpener`).
/// - The wrapper the holder holds: every edge is drawn in each of the seven wrappers its graph allows, but a hole's
///   (below); `leaf` in both lazy wrappers.
/// - What the caller holds: the wrapper (`Opener`), the value (`Root`'s or `Provider`'s `leaf`), `nil` (no `leaf` above
///   the first `Reader`), and both wrapper kinds (`OtherOpener` beside `Opener`) are drawn.
/// - Required, optional and only if available, on the receive: required and only if available are drawn. A required
///   receive of `Leaf?` beneath the wrapper is an unsupported shape ("Unsupported shapes get no test or draw",
///   `test-design.md`): the wrapper is never optional.
/// - Required, optional and only if available, on the owner: `Root`'s and `Provider`'s `leaf` are drawn by value and only
///   if available. The wrapper only if available is a macro error ("`onlyIfAvailable: true` is not supported on an
///   @Instantiated `LazilyInstantiated`", `InjectableError.onlyIfAvailableInstantiatedWrapper`), which no tool run sees.
///   An owner's `@Instantiated` optional `leaf` without only if available is a macro error too (`test-design.md`).
/// - A type reached under two parents: drawn (`Reader` beneath `Hub` and beneath `Provider`; `Hub` beneath `Root`, twice,
///   and beneath each opener).
/// - The type's own property versus the tree's: `Reader` only receives `leaf`. A `Reader` that declares its own `leaf`
///   reads that one by the nearest-declaration rule and receives nothing, a different read from the one under test.
/// - Module positions, each under both integrations: within one module (`.allInApp`); the boundary type (`Leaf` built
///   by the app's types, `.leafInFeature`; `Hub` built by the app's `Root`, `.cycleInFeature`, inline or a seam);
///   beneath it (the cycle in the feature module, `.cycleInFeature`, inline or in the seam's tree); and inside a fill
///   (`openerFillsAHole`: `Opener`, its `leaf` and its call of the seam inside the fill of the seam's hole).
/// - A hole's wrapper: by value or in an erased instantiator, both drawn. The other wrappers name an `Instantiable` type,
///   which the protocol `any Opening` is not (a Swift error, not a SafeDI input).
/// - The spelling of the property's type: `Leaf`, `Leaf?` and `(any Leafing)?` are drawn. A required receive spelled as a
///   typealias, a module-qualified or a nested name, a generic type, a `@Sendable` closure or a tuple is rejected as the
///   template's `outcomes_reject_whenALeafSpellsARequiredReceiveOtherThanItsDeclaration` shows, and an optional closure
///   received only if available is another dependency, which reads `nil`
///   (`outcomes_readNil_whenALeafReceivesAnOptionalClosureOfTheTypeOnlyIfAvailable`): the tool looks a receive up by its
///   label and type before any wrapper above is passed, so a lazy wrapper changes neither. A plain closure cannot be a
///   stored property of a `Sendable` type. `Optional<Leaf>` received only if available is a macro error ("must be
///   optional, spelled with `?`", `FixableInjectableError`).
/// - The fixed shape's neighbouring cases: the required receive, a cycle function called without a value, an `Opener`
///   whose `Hub` is not by value or builds `Reader` by value, calls holding both wrapper kinds, and a seam's `Hub` are
///   drawn beside the fixed one (`isTheFixShape`).
///
/// Cells not drawn, each with its reason:
/// - A plain or lazy wrapper, or a type that is not `Sendable`, in a graph whose types are `Sendable`: a `Sendable` type
///   cannot store a value that is not `Sendable` (a Swift error, not a SafeDI input), and every type on a cycle stores
///   the next. So `OtherOpener`, which holds the lazy wrapper beside `Opener`'s `Sendable` one, is drawn only in graphs
///   that are not `Sendable`.
/// - `Root`'s hold of `Hub` as a `Sendable` wrapper in a graph whose types are not `Sendable`: its closure holds no lazy
///   wrapper of `leaf`, only `Root`'s own value or `nil`, and it makes `Hub`'s function `@Sendable`, as the `Sendable`
///   instantiator of `Hub` on `Opener` does, which is drawn.
/// - `OtherOpener`'s two edges (`Reader` to `OtherOpener`, `OtherOpener` to `Hub`) as `Sendable` instantiators in such a
///   graph: `Opener`'s two edges are drawn so with each of the two lazy wrappers, and `OtherOpener` differs from `Opener`
///   only in which of them it declares.
///
/// `drawBeneathSeam(seed:)` puts the seed's cycle beneath a seam that always receives `leaf` (`SeamAbove`): `Root`, which
/// builds its `leaf` by value, holds the seam `Station`, which holds the `Hub`s, and `Reader`, which receives `leaf` only
/// if available, also builds `Inner`, which requires it. So the seam's root always has a `leaf` to pass, `Opener` passes
/// its wrapper, and the functions of the cycle take the wrapper, never an optional one. `Station` generates a mock of its
/// own in half the graphs, and the probes also read the `leaf` that each `Inner` holds. It takes a second stream
/// (`seamRandomSeedMask`), so `draw(seed:)`'s graphs stay as they are. Its cells not drawn: `Hub` as the seam, which
/// `draw(seed:)` draws, since an opener then calls the seam's initializer and no function of one world closes the loop;
/// and a `Reader` that requires `leaf`, since every function then takes the value. A graph that also builds `OtherOpener`
/// is drawn, and of the floor's only seed 74 passes: the calls of the others hold both wrapper kinds, a known issue.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is its own
/// (`GraphFuzzerLazyReceiveOnCycleOracle`).
///
/// Cost: the ordinary suite judges 100 seeds (`SafeDIToolGraphFuzzerLazyReceiveOnCycleDrawTests`), with its other
/// tests about 230 s of processor time in a debug build.
enum GraphFuzzerLazyReceiveOnCycleDraw {
	static let randomSeedMask: UInt64 = 0x4C617A7952656376
	static let seamRandomSeedMask: UInt64 = 0x4C617A795365616D

	/// How a type holds another type of the graph: the template's seven wrappers.
	typealias Wrapper = GraphFuzzerTemplateDraw.Wrapper

	/// How `Reader` receives `leaf`.
	enum ReceiveKind: CaseIterable, Equatable {
		/// `@Received`, of `Leaf`, beneath a `Root` that builds its own `leaf` by value.
		case required
		/// `@Received(onlyIfAvailable: true)`, of `Leaf?`.
		case onlyIfAvailable
	}

	/// How `Root` or `Provider` builds a `leaf` of its own.
	enum OwnLeaf: CaseIterable, Equatable {
		case none
		/// `@Instantiated`, of `Leaf`.
		case value
		/// `@Instantiated(onlyIfAvailable: true)`, of `Leaf?`.
		case onlyIfAvailable
	}

	/// Where the graph's types are declared.
	enum Placement: CaseIterable, Equatable {
		/// `Leaf` in the feature module, every other type in the app module.
		case leafInFeature
		/// `Leaf` and the cycle's types in the feature module, `Root` in the app module.
		case cycleInFeature
		/// Every type in the app module.
		case allInApp
	}

	/// A property of one of the graph's types that holds another of them: its holder, the stem of its label, the type it
	/// holds, and how.
	struct Edge: Equatable {
		let holder: String
		let stem: String
		let target: String
		let wrapper: Wrapper

		var label: String {
			wrapper.label(of: stem)
		}
	}

	/// The seam between `Root` and the cycle, and the type beneath the cycle's `Reader` that requires `leaf` of it.
	struct SeamAbove: Equatable {
		/// How `Root` holds the seam, `Station`.
		let rootStationWrapper: Wrapper
		/// Whether `Station` generates a mock of its own, whose paths the probes take too.
		let generatesMock: Bool
		/// How `Reader` holds `Inner`.
		let readerInnerWrapper: Wrapper
		/// Whether `Inner` receives `leaf` under another label (`heldLeaf`).
		let innerReceiveRenamed: Bool

		/// The label of `Inner`'s receive.
		var innerReceiveLabel: String {
			innerReceiveRenamed ? "heldLeaf" : "leaf"
		}
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// Whether `Hub`, `Reader`, `Opener` and `Provider` are `Sendable`, so that each edge between them is by value or
		/// `Sendable`. In a graph where they are not, some instantiators may still be `Sendable` ones.
		let isSendable: Bool
		/// How `Opener` declares `leaf`: `.lazy` or `.sendableLazy`. `OtherOpener` declares the other.
		let leafWrapper: Wrapper
		/// How `Reader` receives `leaf`.
		var receiveKind: ReceiveKind
		/// Whether `Reader` receives `leaf` under another label (`currentLeaf`).
		let receiveRenamed: Bool
		/// Whether `Reader`'s renamed receive only if available is erased to `(any Leafing)?`.
		let receiveErased: Bool
		/// How `Root` builds a `leaf` of its own.
		var rootLeaf: OwnLeaf
		/// How `Root` holds `Hub`: once, or twice under labels of different wrappers.
		let rootHubWrappers: [Wrapper]
		let hubReaderWrapper: Wrapper
		let readerOpenerWrapper: Wrapper
		let openerHubWrapper: Wrapper
		/// How `Hub` holds `Provider`, where it builds one.
		let hubProviderWrapper: Wrapper?
		/// How `Provider` holds `Reader`, where `Hub` builds a `Provider`.
		let providerReaderWrapper: Wrapper?
		/// How `Provider` builds its `leaf`: `.value` or `.onlyIfAvailable`, `.none` where `Hub` builds no `Provider`.
		var providerLeaf: OwnLeaf
		/// How `Reader` holds `OtherOpener`, where it builds one.
		let readerOtherOpenerWrapper: Wrapper?
		/// How `OtherOpener` holds `Hub`, where `Reader` builds one.
		let otherOpenerHubWrapper: Wrapper?
		/// The types that declare their properties in reverse order.
		var reversedTypes: [String]
		let placement: Placement
		/// Whether `Hub`, in the feature module, is a seam (`generateDependencyTree: true`), which `Root` calls.
		var hubIsSeam: Bool
		/// Whether `Opener` is declared in the app module, beside `Root`, so that the seam's `Reader` holds it as a hole
		/// (`any Opening`, `fulfilledByType: "Opener"`) that each call of the seam fills.
		var openerFillsAHole: Bool
		/// Whether `Root` generates a mock, whose paths the probes take too.
		let generatesMock: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
		/// The seam that holds the `Hub`s in place of `Root`, in a graph of `drawBeneathSeam(seed:)`.
		var seamAbove: SeamAbove?

		/// The type that holds the first `Hub` of each path from `Root`.
		var hubHolder: String {
			seamAbove == nil ? "Root" : "Station"
		}

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// The label of `Reader`'s receive.
		var receiveLabel: String {
			receiveRenamed ? "currentLeaf" : "leaf"
		}

		/// Whether calls of the cycle's functions hold both lazy wrapper kinds of `leaf`.
		var holdsBothWrapperKinds: Bool {
			readerOtherOpenerWrapper != nil
		}

		/// Whether an opener that builds `Hub` by value reads its instance in that step: `Hub` builds `Reader` by value, which
		/// receives the instance, or `Hub` takes the instance because a `@Sendable` closure would capture what it takes
		/// (`hubTakesInstanceForSendableCapture`). Nothing else reads it there, by the Manual's first read, also where calls
		/// hold both wrapper kinds (`cycle-generation.md` takes the instance at such a call, which the draw's known issues
		/// list).
		var openerReadsInstanceBuildingHub: Bool {
			hubReaderWrapper == .value || hubTakesInstanceForSendableCapture
		}

		/// Whether `Hub` builds `Reader` through a `Sendable` instantiator while `Opener` holds `leaf` in a plain
		/// `LazilyInstantiated`: the `@Sendable` closure would capture the wrapper `Hub`'s function takes, so `Hub` takes the
		/// instance and the opener's call creates it where it builds `Hub`, as release 2.4.5 does (Swift 6.2: "capture of
		/// non-Sendable type 'LazilyInstantiated<…>' in a '@Sendable' closure"). Production code of a module without
		/// library types captures the wrapper instead, which the compiler reports.
		var hubTakesInstanceForSendableCapture: Bool {
			leafWrapper == .lazy && !holdsBothWrapperKinds && [.sendableInstantiator, .sendableErasedInstantiator].contains(hubReaderWrapper)
		}

		/// Whether the last roll drew a `Sendable` instantiator between types that are not `Sendable`.
		var drawsSendableInstantiatorBetweenTypesThatAreNotSendable: Bool {
			!isSendable && edges.contains { [.sendableInstantiator, .sendableErasedInstantiator].contains($0.wrapper) }
		}

		/// Whether this is the shape of the fix: an only-if-available receive whose cycle function is called with the
		/// wrapper and with a value, where building `Opener` builds an inline `Hub` by value and reads nothing.
		var isTheFixShape: Bool {
			receiveKind == .onlyIfAvailable && (rootLeaf != .none || hubProviderWrapper != nil) && !hubIsSeam && openerHubWrapper == .value && !openerReadsInstanceBuildingHub
		}

		/// Every edge of the graph, in the order its holders declare them before `reversedTypes`.
		var edges: [Edge] {
			var edges = [Edge]()
			if let seamAbove {
				edges.append(Edge(holder: "Root", stem: "station", target: "Station", wrapper: seamAbove.rootStationWrapper))
			}
			edges += rootHubWrappers.map { Edge(holder: hubHolder, stem: "hub", target: "Hub", wrapper: $0) }
			edges.append(Edge(holder: "Hub", stem: "reader", target: "Reader", wrapper: hubReaderWrapper))
			if let hubProviderWrapper, let providerReaderWrapper {
				edges.append(Edge(holder: "Hub", stem: "provider", target: "Provider", wrapper: hubProviderWrapper))
				edges.append(Edge(holder: "Provider", stem: "reader", target: "Reader", wrapper: providerReaderWrapper))
			}
			edges.append(Edge(holder: "Reader", stem: "opener", target: "Opener", wrapper: readerOpenerWrapper))
			edges.append(Edge(holder: "Opener", stem: "hub", target: "Hub", wrapper: openerHubWrapper))
			if let readerOtherOpenerWrapper, let otherOpenerHubWrapper {
				edges.append(Edge(holder: "Reader", stem: "otherOpener", target: "OtherOpener", wrapper: readerOtherOpenerWrapper))
				edges.append(Edge(holder: "OtherOpener", stem: "hub", target: "Hub", wrapper: otherOpenerHubWrapper))
			}
			if let seamAbove {
				edges.append(Edge(holder: "Reader", stem: "inner", target: "Inner", wrapper: seamAbove.readerInnerWrapper))
			}
			return edges
		}

		/// The edge from `holder` to `target`.
		func edge(from holder: String, to target: String) -> Edge? {
			edges.first { $0.holder == holder && $0.target == target }
		}
	}

	/// A read of one probe: its name, its expression, and what it reads by the draw.
	struct ProbePath: Equatable {
		let name: String
		let expression: String
		let expected: String
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let isSendable = random.percentChance(40)
		let placement = random.element(of: Placement.allCases)
		let hubIsSeam = placement == .cycleInFeature && random.percentChance(60)
		let openerFillsAHole = hubIsSeam && random.percentChance(50)
		let nonValueWrappers = Wrapper.allCases.filter { $0 != .value && $0.isSendable == isSendable }
		func edge(valuePercent: Int) -> Wrapper {
			random.percentChance(valuePercent) ? .value : random.element(of: nonValueWrappers)
		}
		let receiveKind: ReceiveKind = random.percentChance(65) ? .onlyIfAvailable : .required
		let receiveRenamed = random.percentChance(40)
		let receiveErased = receiveRenamed && receiveKind == .onlyIfAvailable && random.percentChance(50)
		let rootLeaf = receiveKind == .required ? .value : random.element(of: OwnLeaf.allCases)
		let leafWrapper: Wrapper = isSendable ? .sendableLazy : random.element(of: [.lazy, .sendableLazy])
		let buildsProvider = random.percentChance(60)
		let providerLeaf: OwnLeaf = if buildsProvider {
			receiveKind == .onlyIfAvailable && random.percentChance(40) ? .onlyIfAvailable : .value
		} else {
			.none
		}
		let buildsOtherOpener = !isSendable && random.percentChance(25)
		let firstRootHub = edge(valuePercent: 40)
		let secondRootHubs = Wrapper.allCases.filter { ($0 == .value || $0.isSendable == isSendable) && $0.label(of: "hub") != firstRootHub.label(of: "hub") }
		let rootHubWrappers = random.percentChance(40) ? [firstRootHub, random.element(of: secondRootHubs)] : [firstRootHub]
		// Every cycle is closed by an instantiator, which the tool requires: each list holds the indices in `cycleWrappers` of
		// one cycle's edges.
		var cycles = [[0, 1, 2]]
		if buildsProvider {
			cycles.append([3, 4, 1, 2])
		}
		if buildsOtherOpener {
			cycles.append([0, 5, 6])
		}
		if buildsProvider, buildsOtherOpener {
			cycles.append([3, 4, 5, 6])
		}
		var cycleWrappers: [Wrapper]
		repeat {
			cycleWrappers = [edge(valuePercent: 40), edge(valuePercent: 50), edge(valuePercent: 60), edge(valuePercent: 50), edge(valuePercent: 50), edge(valuePercent: 50), edge(valuePercent: 50)]
			if openerFillsAHole, ![.value, .erasedInstantiator, .sendableErasedInstantiator].contains(cycleWrappers[1]) {
				// A hole of the protocol `any Opening` is held by value or in an erased instantiator: the other wrappers
				// need an `Instantiable` type.
				cycleWrappers[1] = isSendable ? .sendableErasedInstantiator : .erasedInstantiator
			}
		} while cycles.contains {
			cycle in cycle.allSatisfy { [.value, .lazy, .sendableLazy].contains(cycleWrappers[$0]) }
		}
		let reversedTypes = ["Root", "Hub", "Provider", "Reader", "Opener", "OtherOpener"].filter { _ in random.percentChance(50) }
		let generatesMock = random.percentChance(50)
		let integration: MultiModuleIntegration = random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin
		// Drawn after every roll above, so a graph it leaves alone is drawn as before: in a graph whose types are not
		// `Sendable`, some of the instantiators between the types are `Sendable` ones, whose `@Sendable` closures may
		// capture neither `Opener`'s plain `LazilyInstantiated` nor a parameter that holds it.
		if !isSendable, random.percentChance(35) {
			// `OtherOpener`'s edges (5 and 6) keep their wrappers, so its plain instantiators are still drawn.
			for index in 0..<5 where random.percentChance(60) {
				switch cycleWrappers[index] {
				case .instantiator:
					cycleWrappers[index] = .sendableInstantiator
				case .erasedInstantiator:
					cycleWrappers[index] = .sendableErasedInstantiator
				case .value, .lazy, .sendableLazy, .sendableInstantiator, .sendableErasedInstantiator:
					break
				}
			}
		}
		return Draw(
			seed: seed,
			isSendable: isSendable,
			leafWrapper: leafWrapper,
			receiveKind: receiveKind,
			receiveRenamed: receiveRenamed,
			receiveErased: receiveErased,
			rootLeaf: rootLeaf,
			rootHubWrappers: rootHubWrappers,
			hubReaderWrapper: cycleWrappers[0],
			readerOpenerWrapper: cycleWrappers[1],
			openerHubWrapper: cycleWrappers[2],
			hubProviderWrapper: buildsProvider ? cycleWrappers[3] : nil,
			providerReaderWrapper: buildsProvider ? cycleWrappers[4] : nil,
			providerLeaf: providerLeaf,
			readerOtherOpenerWrapper: buildsOtherOpener ? cycleWrappers[5] : nil,
			otherOpenerHubWrapper: buildsOtherOpener ? cycleWrappers[6] : nil,
			reversedTypes: reversedTypes,
			placement: placement,
			hubIsSeam: hubIsSeam,
			openerFillsAHole: openerFillsAHole,
			generatesMock: generatesMock,
			integration: integration,
		)
	}

	/// The seed's graph of `draw(seed:)` beneath a seam that always receives `leaf` (`SeamAbove`).
	static func drawBeneathSeam(seed: UInt64) -> Draw {
		var draw = draw(seed: seed)
		draw.receiveKind = .onlyIfAvailable
		draw.rootLeaf = .value
		if draw.providerLeaf == .onlyIfAvailable {
			// `Inner` requires `leaf` beneath `Provider` too, where a `Leaf?` would hide the one above: the tool rejects that.
			draw.providerLeaf = .value
		}
		draw.hubIsSeam = false
		draw.openerFillsAHole = false
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ seamRandomSeedMask)
		let nonValueWrappers = Wrapper.allCases.filter { $0 != .value && $0.isSendable == draw.isSendable }
		draw.seamAbove = SeamAbove(
			rootStationWrapper: random.percentChance(50) ? .value : random.element(of: nonValueWrappers),
			generatesMock: random.percentChance(50),
			readerInnerWrapper: random.percentChance(30) ? .value : random.element(of: nonValueWrappers),
			innerReceiveRenamed: random.percentChance(40),
		)
		if random.percentChance(50) {
			draw.reversedTypes.append("Station")
		}
		return draw
	}

	/// The modules of `draw`: `Feature`, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let leafType = "\(prefix)Leaf"
		let leaf = """
		public protocol \(prefix)Leafing: AnyObject, Sendable {}

		public enum \(prefix)Count {
		    nonisolated(unsafe) public static var leavesBuilt = 0
		}

		@Instantiable
		public final class \(leafType): Instantiable, Sendable, \(prefix)Leafing {
		    public init() {
		        \(prefix)Count.leavesBuilt += 1
		    }
		}

		"""
		func ownLeaf(_ ownLeaf: OwnLeaf) -> [Member] {
			switch ownLeaf {
			case .none:
				[]
			case .value:
				[Member(attribute: "@Instantiated", label: "leaf", type: leafType)]
			case .onlyIfAvailable:
				[Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "leaf", type: leafType + "?")]
			}
		}
		func edges(of holder: String) -> [Member] {
			draw.edges.filter { $0.holder == holder }.map { edge in
				if edge.target == "Opener", draw.openerFillsAHole {
					Member(attribute: edge.wrapper == .value ? "@Instantiated(fulfilledByType: \"\(prefix)Opener\")" : edge.wrapper.attribute(building: prefix + "Opener"), label: edge.label, type: edge.wrapper.spelling(of: "any \(prefix)Opening"))
				} else {
					Member(attribute: edge.wrapper.attribute(building: prefix + edge.target), label: edge.label, type: edge.wrapper.spelling(of: prefix + edge.target))
				}
			}
		}
		let receive = switch (draw.receiveKind, draw.receiveRenamed) {
		case (.required, false):
			Member(attribute: "@Received", label: "leaf", type: leafType)
		case (.required, true):
			Member(attribute: "@Received(fulfilledByDependencyNamed: \"leaf\", ofType: \(leafType).self)", label: "currentLeaf", type: leafType)
		case (.onlyIfAvailable, false):
			Member(attribute: "@Received(onlyIfAvailable: true)", label: "leaf", type: leafType + "?")
		case (.onlyIfAvailable, true):
			Member(attribute: "@Received(fulfilledByDependencyNamed: \"leaf\", ofType: \(leafType).self, onlyIfAvailable: true)", label: "currentLeaf", type: draw.receiveErased ? "(any \(prefix)Leafing)?" : leafType + "?")
		}
		let otherLeafWrapper: Wrapper = draw.leafWrapper == .lazy ? .sendableLazy : .lazy
		let conformances = draw.isSendable ? ", Sendable" : ""
		let opener = declaration(
			of: "Opener",
			in: draw,
			members: edges(of: "Opener") + [Member(attribute: "@Instantiated", label: "leaf", type: draw.leafWrapper.spelling(of: leafType))],
			macro: draw.openerFillsAHole ? "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Opening).self])" : "@Instantiable",
			conformances: conformances + (draw.openerFillsAHole ? ", \(prefix)Opening" : ""),
		)
		var cycle = [
			declaration(of: "Hub", in: draw, members: edges(of: "Hub"), macro: draw.hubIsSeam ? "@Instantiable(generateDependencyTree: true)" : "@Instantiable", conformances: conformances),
			declaration(of: "Reader", in: draw, members: edges(of: "Reader").prefix(1) + [receive] + edges(of: "Reader").dropFirst(), conformances: conformances),
		]
		if draw.openerFillsAHole {
			cycle.insert("public protocol \(prefix)Opening: AnyObject\(conformances) {}\n", at: 0)
		} else {
			cycle.append(opener)
		}
		if draw.hubProviderWrapper != nil {
			cycle.append(declaration(of: "Provider", in: draw, members: edges(of: "Provider") + ownLeaf(draw.providerLeaf), conformances: conformances))
		}
		if draw.holdsBothWrapperKinds {
			cycle.append(declaration(of: "OtherOpener", in: draw, members: edges(of: "OtherOpener") + [Member(attribute: "@Instantiated", label: "leaf", type: otherLeafWrapper.spelling(of: leafType))], conformances: conformances))
		}
		if let seamAbove = draw.seamAbove {
			cycle.insert(declaration(of: "Station", in: draw, members: edges(of: "Station"), macro: seamAbove.generatesMock ? "@Instantiable(generateDependencyTree: true, generateMock: true)" : "@Instantiable(generateDependencyTree: true)", conformances: conformances), at: 0)
			cycle.append(declaration(of: "Inner", in: draw, members: [Member(attribute: seamAbove.innerReceiveRenamed ? "@Received(fulfilledByDependencyNamed: \"leaf\", ofType: \(leafType).self)" : "@Received", label: seamAbove.innerReceiveLabel, type: leafType)], conformances: conformances))
		}
		var root = declaration(of: "Root", in: draw, members: ownLeaf(draw.rootLeaf) + edges(of: "Root"), macro: draw.generatesMock ? "@Instantiable(isRoot: true, generateMock: true)" : "@Instantiable(isRoot: true)")
		if draw.openerFillsAHole {
			root += "\n" + opener
		}
		var feature = "import SafeDI\n\n"
		var app = "import Feature\nimport SafeDI\n\n"
		switch draw.placement {
		case .leafInFeature:
			feature += leaf
			app += ([root] + cycle).joined(separator: "\n")
		case .cycleInFeature:
			feature += leaf + "\n" + cycle.joined(separator: "\n")
			app += root
		case .allInApp:
			app += leaf + "\n" + ([root] + cycle).joined(separator: "\n")
		}
		return [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": feature]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app], dependencies: ["Feature"]),
		]
	}

	/// The leaves that building `type` creates, with every type it holds by value: `Root`'s and `Provider`'s own, and an
	/// opener's where it builds `Hub` by value and reads its instance there (`openerReadsInstanceBuildingHub`).
	static func leavesBuilt(building type: String, in draw: Draw) -> Int {
		var count = switch type {
		case "Root":
			draw.rootLeaf == .none ? 0 : 1
		case "Provider":
			draw.providerLeaf == .none ? 0 : 1
		default:
			0
		}
		for edge in draw.edges where edge.holder == type && edge.wrapper == .value {
			if edge.target == "Hub", type != draw.hubHolder, draw.openerReadsInstanceBuildingHub {
				count += 1
			}
			count += leavesBuilt(building: edge.target, in: draw)
		}
		return count
	}

	/// The probes of `draw`'s graph, on each path from a root (`Root()`, and `Root.mock()` where the root generates a mock)
	/// through each of its `Hub`s to a `Reader`, beneath `Hub` and beneath `Provider`: which `leaf` that `Reader` holds;
	/// and, for each opener it builds, the leaves built from the root to that opener, and which instance the `Reader`
	/// that opener builds again holds. Each binds the instances on its path as `node<index>`. The count runs from the
	/// root, since an opener held by value is built in the step that builds its `Reader`.
	static func probePaths(of draw: Draw) -> [ProbePath] {
		let prefix = draw.typePrefix
		// Each root's type, the statements that build it as `node0`, and the expression of the `leaf` it holds or is given.
		var roots = [(name: "tree", type: "Root", statements: ["let node0 = \(prefix)Root()"], leaf: "node0.leaf")]
		if draw.generatesMock {
			roots.append((name: "mock", type: "Root", statements: ["let node0 = \(prefix)Root.mock()"], leaf: "node0.leaf"))
		}
		if let seamAbove = draw.seamAbove, seamAbove.generatesMock {
			roots.append((name: "seam mock", type: "Station", statements: ["let given = \(prefix)Leaf()", "let node0 = \(prefix)Station.mock(safeDIOverrides: .init(leaf: { given }))"], leaf: "given"))
		}
		var routesFromHubHolder = [[Edge]]()
		for firstHub in draw.edges where firstHub.holder == draw.hubHolder {
			routesFromHubHolder.append([firstHub] + [draw.edge(from: "Hub", to: "Reader")].compactMap(\.self))
			if let hubProvider = draw.edge(from: "Hub", to: "Provider"), let providerReader = draw.edge(from: "Provider", to: "Reader") {
				routesFromHubHolder.append([firstHub, hubProvider, providerReader])
			}
		}
		let openers = draw.edges.filter { $0.holder == "Reader" && $0.target != "Inner" }
		let readerInner = draw.edge(from: "Reader", to: "Inner")
		let readStatement = { (node: Int) in
			draw.receiveKind == .onlyIfAvailable ? "guard let read = node\(node).\(draw.receiveLabel) else { return \"nil\" }" : "let read = node\(node).\(draw.receiveLabel)"
		}
		func statements(root: [String], steps: [Edge]) -> [String] {
			["\(prefix)Count.leavesBuilt = 0"] + root + steps.enumerated().map { index, step in
				// A hole's instance is the protocol `any Opening`, which the probe reads as the `Opener` that fills it.
				let cast = step.target == "Opener" && draw.openerFillsAHole ? " as! \(prefix)Opener" : ""
				return "let node\(index + 1) = node\(index)\(step.wrapper.step(to: step.stem))\(cast)"
			}
		}
		func name(_ root: String, _ steps: [Edge]) -> String {
			([root] + steps.map(\.label)).joined(separator: " ")
		}
		var probes = [ProbePath]()
		// Which of `candidates`' instances the `Reader` at the end of `steps` holds, and the `Inner` that `Reader` builds.
		func appendReads(root: (name: String, type: String, statements: [String], leaf: String), steps: [Edge], candidates: [String], expected: String) {
			let readerRead = statements(root: root.statements, steps: steps) + [readStatement(steps.count)]
			probes.append(ProbePath(name: name(root.name, steps) + ": \(draw.receiveLabel)", expression: "{ () -> String in " + (readerRead + candidates + ["return \"other\""]).joined(separator: "; ") + " }()", expected: expected))
			if let seamAbove = draw.seamAbove, let readerInner {
				let innerSteps = steps + [readerInner]
				let innerRead = statements(root: root.statements, steps: innerSteps) + ["let read = node\(innerSteps.count).\(seamAbove.innerReceiveLabel)"]
				probes.append(ProbePath(name: name(root.name, innerSteps) + ": \(seamAbove.innerReceiveLabel)", expression: "{ () -> String in " + (innerRead + candidates + ["return \"other\""]).joined(separator: "; ") + " }()", expected: expected))
			}
		}
		for root in roots {
			let routes = routesFromHubHolder.map { (root.type == draw.hubHolder ? [] : [draw.edge(from: "Root", to: draw.hubHolder)].compactMap(\.self)) + $0 }
			for route in routes {
				// The `Reader` reached from the root holds the nearest `leaf` above it.
				let providerNode = route.firstIndex { $0.target == "Provider" }.map { $0 + 1 }
				var candidates = [String]()
				var nearest = "nil"
				if draw.rootLeaf != .none {
					candidates.append("if (read as AnyObject) === \(root.leaf) { return \"the root's leaf\" }")
					nearest = "the root's leaf"
				}
				if let providerNode {
					candidates.append("if (read as AnyObject) === node\(providerNode).leaf { return \"the provider's leaf\" }")
					nearest = "the provider's leaf"
				}
				appendReads(root: root, steps: route, candidates: candidates, expected: nearest)
				for opener in openers {
					let steps = route + [opener]
					// A seam's mock is given the `leaf` a `Root` above it would build.
					var leavesExpected = leavesBuilt(building: root.type, in: draw) + (root.type == "Root" ? 0 : 1)
					for step in steps where step.wrapper != .value {
						leavesExpected += leavesBuilt(building: step.target, in: draw)
					}
					probes.append(ProbePath(
						name: name(root.name, steps) + ": leaves built",
						expression: "{ () -> String in " + (statements(root: root.statements, steps: steps) + ["return String(\(prefix)Count.leavesBuilt)"]).joined(separator: "; ") + " }()",
						expected: String(leavesExpected),
					))
					guard let openerHub = draw.edge(from: opener.target, to: "Hub"), let hubReader = draw.edge(from: "Hub", to: "Reader") else { continue }
					let readerSteps = steps + [openerHub, hubReader]
					appendReads(root: root, steps: readerSteps, candidates: ["if (read as AnyObject) === node\(steps.count).leaf.instance { return \"the opener's leaf\" }"], expected: "the opener's leaf")
				}
			}
		}
		return probes
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, in draw: Draw, members: [Member], macro: String = "@Instantiable", conformances: String = "") -> String {
		let members = draw.reversedTypes.contains(type) ? members.reversed() : members
		let parameters = members.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
		var lines = [macro, "public final class \(draw.typePrefix)\(type): Instantiable\(conformances) {", "    public init(\(parameters)) {"]
		lines += members.map { "        self.\($0.label) = \($0.label)" }
		lines += ["    }", ""]
		lines += members.map { "    \($0.attribute) public let \($0.label): \($0.type)" }
		lines += ["}", ""]
		return lines.joined(separator: "\n")
	}
}

/// The judge of a graph of `GraphFuzzerLazyReceiveOnCycleDraw`, built from the shared oracles alone. The tool generates each module
/// as Bazel does (`.moduleInfo`); the shared compile check (`verifyModulesCompile`) compiles each module with its
/// generated code, with `-package-name`, `ExistentialAny` enabled and the verifier's warning filter, so that generated
/// code that does not compile, or draws a warning its fixture does not, fails the graph; and the shared value comparator
/// (`DifferentialValueOracle.compare(graphs:)`) runs every probe of every graph that compiled in one batch, each a pair of
/// the probe and the `String` the draw says it reads, so that a batch costs one compile of each module and one link. A graph
/// whose generated code declares a type once for its module (`declaresTypeOfItsModule`) compiles and compares alone.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerLazyReceiveOnCycleOracle {
	/// How a graph fared: accepted and judged sound, accepted and not judged, or the first way it failed.
	enum Outcome: Equatable {
		case passed
		/// The tool accepts the graph, and nothing compiled it or judged what it builds: compile verification is off.
		case valuesNotJudged
		case rejected(causeLine: String)
		case generatedCodeDoesNotCompile(causeLine: String)
		case generatedCodeDrawsWarning(causeLine: String)
		case probesDoNotRun(causeLine: String)
		case readsOtherValues(causeLine: String)
		/// The graph compiled and has no probe, so nothing judged what it builds: it neither passes nor counts toward a
		/// judged floor, and one such graph does not stop the rest of a draw.
		case noProbes

		/// Whether the oracle compared what the graph builds with the draw.
		var isJudged: Bool {
			switch self {
			case .passed, .readsOtherValues:
				true
			case .valuesNotJudged, .rejected, .generatedCodeDoesNotCompile, .generatedCodeDrawsWarning, .probesDoNotRun, .noProbes:
				false
			}
		}
	}

	/// Whether the tool accepts `draw`'s graph, without compiling anything.
	static func isAccepted(_ draw: GraphFuzzerLazyReceiveOnCycleDraw.Draw) async throws -> Bool {
		try await generation(of: Graph(name: "lazy receive seed \(draw.seed)", modules: GraphFuzzerLazyReceiveOnCycleDraw.modules(of: draw), integration: draw.integration, probePaths: [])).isAccepted
	}

	/// One graph to judge: its name, its modules, and its probes with what each reads.
	struct Graph {
		let name: String
		let modules: [ModuleFixture]
		var integration: MultiModuleIntegration = .moduleInfo
		let probePaths: [GraphFuzzerLazyReceiveOnCycleDraw.ProbePath]
	}

	/// Judges each of `draws`' graphs, in the order of `draws`, by the probes `probePaths` gives. Where compile
	/// verification is disabled, a graph the tool accepts is `.valuesNotJudged`.
	/// - Parameters:
	///   - probePaths: The probes of a draw, by default the draw's own; the check that the value comparison can fail
	///     passes probes that expect what no graph reads.
	///   - editingGeneratedCode: An edit of each generated file before anything compiles it, by default none; the checks
	///     that the compile can fail pass one that breaks the code or adds a warning.
	static func outcomes(
		of draws: [GraphFuzzerLazyReceiveOnCycleDraw.Draw],
		probePaths: (GraphFuzzerLazyReceiveOnCycleDraw.Draw) -> [GraphFuzzerLazyReceiveOnCycleDraw.ProbePath] = GraphFuzzerLazyReceiveOnCycleDraw.probePaths(of:),
		editingGeneratedCode: @escaping @Sendable (String) -> String = { $0 },
	) async throws -> [Outcome] {
		try await outcomes(of: draws.map { Graph(name: "lazy receive seed \($0.seed)", modules: GraphFuzzerLazyReceiveOnCycleDraw.modules(of: $0), integration: $0.integration, probePaths: probePaths($0)) }, editingGeneratedCode: editingGeneratedCode)
	}

	/// Judges each of `graphs`, in their order, as `outcomes(of:probePaths:editingGeneratedCode:)` judges a draw's.
	static func outcomes(of graphs: [Graph], editingGeneratedCode: @escaping @Sendable (String) -> String = { $0 }) async throws -> [Outcome] {
		let generations = try await GraphFuzzerOracle.valuesInOrder(of: graphs, concurrent: ProcessInfo.processInfo.activeProcessorCount) { graph in
			try await generation(of: graph, editingGeneratedCode: editingGeneratedCode)
		}
		var outcomes = [Outcome?](repeating: nil, count: graphs.count)
		var accepted = [(index: Int, modules: [GeneratedModule])]()
		for (index, generation) in generations.enumerated() {
			switch generation {
			case let .rejected(causeLine):
				outcomes[index] = .rejected(causeLine: causeLine)
			case let .accepted(modules):
				accepted.append((index, modules))
			}
		}
		guard compileVerificationIsEnabled else {
			return outcomes.map { $0 ?? .valuesNotJudged }
		}
		// One compile of each module for every graph of one layout; a graph's files carry its index (`g<index>_`). A graph
		// whose generated code declares a type once for the module, such as `__safeDI_Place`, compiles on its own, since two of
		// them would declare it twice.
		var compiled = [(index: Int, modules: [GeneratedModule])]()
		for batch in Dictionary(grouping: accepted, by: { graph in
			graph.modules.map(\.layout) + (declaresTypeOfItsModule(graph.modules) ? ["\(graph.index)"] : [])
		}).values.sorted(by: { $0[0].index < $1[0].index }) {
			for (index, outcome) in try await compileOutcomes(of: batch) {
				if let outcome {
					outcomes[index] = outcome
				} else if let graph = batch.first(where: { $0.index == index }) {
					compiled.append(graph)
				}
			}
		}
		compiled.sort { $0.index < $1.index }
		// A graph with no probe compiled, and nothing compares what it builds.
		for graph in compiled where graphs[graph.index].probePaths.isEmpty {
			outcomes[graph.index] = .noProbes
		}
		compiled.removeAll { graphs[$0.index].probePaths.isEmpty }
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		// One comparison for the graphs that compile together, and one for each other graph.
		for batch in [compiled.filter { !declaresTypeOfItsModule($0.modules) }] + compiled.filter({ declaresTypeOfItsModule($0.modules) }).map({ [$0] }) where !batch.isEmpty {
			let valueGraphs = batch.map { graph in
				DifferentialValueGraph(
					name: graphs[graph.index].name,
					path: DifferentialValuePath(modules: graph.modules.map { $0.valueModule(prefix: "") }),
					probePairs: graphs[graph.index].probePaths.map { DifferentialValueProbePair(name: $0.name, featureExpression: $0.expression, knownRightExpression: "\"\($0.expected)\"") },
				)
			}
			let comparisons = try await DifferentialValueOracle.compare(graphs: valueGraphs, filesToDelete: &filesToDelete) ?? []
			for (graph, comparison) in zip(batch, comparisons) {
				outcomes[graph.index] = try outcome(of: comparison.result, probePaths: graphs[graph.index].probePaths)
			}
		}
		return outcomes.map { $0 ?? .valuesNotJudged }
	}

	/// Whether the code generated for `modules` declares a type once for its module, which a graph compiled beside this one may
	/// declare too.
	private static func declaresTypeOfItsModule(_ modules: [GeneratedModule]) -> Bool {
		GraphFuzzerOracle.declaresTypeOfItsModuleAtFileScope(modules.flatMap(\.generatedFiles.values))
	}

	/// One module of an accepted graph: its fixture's files and the code generated for it, both by file name.
	private struct GeneratedModule: Sendable {
		let name: String
		let packageName: String
		let dependencies: [String]
		let fixtureFiles: [String: String]
		let generatedFiles: [String: String]

		/// What a batch of graphs must share to compile together: each module's name, package and dependencies.
		var layout: String {
			"\(name) \(packageName) \(dependencies.joined(separator: ","))"
		}

		/// The module for the value comparator, its files' names starting with `prefix`.
		func valueModule(prefix: String) -> DifferentialValueModule {
			DifferentialValueModule(
				name: name,
				packageName: packageName,
				dependencyModuleNames: dependencies,
				fixtureFiles: Dictionary(fixtureFiles.map { (prefix + $0.key, $0.value) }, uniquingKeysWith: { first, _ in first }),
				generatedFiles: Dictionary(generatedFiles.map { (prefix + $0.key, $0.value) }, uniquingKeysWith: { first, _ in first }),
			)
		}
	}

	/// What the tool made of one graph: the error it reported, or each module's files and generated code.
	private enum Generation: Sendable {
		case rejected(causeLine: String)
		case accepted([GeneratedModule])

		var isAccepted: Bool {
			switch self {
			case .rejected:
				false
			case .accepted:
				true
			}
		}
	}

	private static func generation(of graph: Graph, editingGeneratedCode: (String) -> String = { $0 }) async throws -> Generation {
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		let output: MultiModuleTestOutput
		do {
			// The batched compile check below compiles the generated code as the tool's own would, and the edit of the checks
			// that it can fail applies before it.
			output = try await executeSafeDIToolMultiModuleTest(modules: graph.modules, integration: graph.integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		} catch let error as SafeDIToolMultiModuleTestError {
			return .rejected(causeLine: causeLine(of: error.description))
		}
		return try .accepted(graph.modules.map { module in
			let sourceDirectory = output.fixtureRoot.appendingPathComponent(module.packageName).appendingPathComponent("Sources").appendingPathComponent(module.name)
			var fixtureFiles = [String: String]()
			for fileName in try FileManager.default.contentsOfDirectory(atPath: sourceDirectory.path) where fileName.hasSuffix(".swift") {
				fixtureFiles[fileName] = try String(contentsOf: sourceDirectory.appendingPathComponent(fileName), encoding: .utf8)
			}
			return GeneratedModule(
				name: module.name,
				packageName: module.packageName,
				dependencies: module.dependencies,
				fixtureFiles: fixtureFiles,
				generatedFiles: (output.modules[module.name]?.generatedFiles ?? [:]).mapValues(editingGeneratedCode),
			)
		})
	}

	/// Compiles `batch`, graphs of one layout, with the shared compile check (`verifyModulesCompile`): each module of every
	/// graph in one compile, with `-package-name`, `ExistentialAny` and the verifier's warning filter. A warning is its
	/// graph's by the prefix of its file's name. When the batch does not compile, each graph is compiled alone, so that a
	/// failure is its own graph's.
	/// - Returns: Each graph's outcome by its index: `nil` for one that compiled without a warning in its generated code.
	private static func compileOutcomes(of batch: [(index: Int, modules: [GeneratedModule])]) async throws -> [(Int, Outcome?)] {
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		let directory = TestTemporaryDirectory.root.appendingPathComponent("lazy-receive-draw-\(UUID().uuidString)")
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		filesToDelete.append(directory)
		var sources = [ModuleCompileSources]()
		for (moduleIndex, module) in batch[0].modules.enumerated() {
			var inputFiles = [URL]()
			var generatedFiles = [String: String]()
			for graph in batch {
				let prefixed = graph.modules[moduleIndex].valueModule(prefix: "g\(graph.index)_")
				for (fileName, content) in prefixed.fixtureFiles.sorted(by: { $0.key < $1.key }) {
					let file = directory.appendingPathComponent(module.name).appendingPathComponent(fileName)
					try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
					try content.write(to: file, atomically: true, encoding: .utf8)
					inputFiles.append(file)
				}
				generatedFiles.merge(prefixed.generatedFiles) { first, _ in first }
			}
			sources.append(ModuleCompileSources(
				moduleName: module.name,
				packageName: module.packageName,
				dependencyModuleNames: module.dependencies,
				inputSwiftFiles: inputFiles,
				generatedFiles: generatedFiles,
				activeCompilationConditions: [],
				mockConditionalCompilation: nil,
			))
		}
		guard let compilation = try await verifyModulesCompile(sources, recordsIssues: false, passedCheckCache: nil, filesToDelete: &filesToDelete) else {
			return batch.map { ($0.index, .valuesNotJudged) }
		}
		guard let failure = compilation.failure else {
			return batch.map { graph in
				let prefix = "g\(graph.index)_"
				let warnings = compilation.modules.lazy.compactMap { module in
					module.generatedCodeWarnings.first(where: { $0.contains("/" + prefix) || $0.hasPrefix(prefix) }).map { "\(module.moduleName): " + causeLine(of: $0) }
				}
				if let warning = warnings.first {
					return (graph.index, .generatedCodeDrawsWarning(causeLine: warning))
				} else {
					return (graph.index, nil)
				}
			}
		}
		guard batch.count > 1 else {
			// Fixture source that does not compile on its own is the draw's error, not the generator's.
			guard case let .inputsFailedOnTheirOwn(result) = failure.failure else {
				return [(batch[0].index, .generatedCodeDoesNotCompile(causeLine: "\(failure.moduleName): " + causeLine(of: firstErrorLine(of: failure.result.stderr + failure.result.stdout))))]
			}
			throw GraphFuzzerInfrastructureError(description: "The fixture of graph \(batch[0].index) does not compile on its own: " + firstErrorLine(of: result.stderr + result.stdout))
		}
		var outcomes = [(Int, Outcome?)]()
		for graph in batch {
			try await outcomes += compileOutcomes(of: [graph])
		}
		return outcomes
	}

	/// The outcome of one graph's comparison, whose pairs are `probePaths`' probes beside what the draw says each reads.
	private static func outcome(of result: Result<DifferentialValueComparison, DifferentialValueOracleError>, probePaths: [GraphFuzzerLazyReceiveOnCycleDraw.ProbePath]) throws -> Outcome {
		switch result {
		case let .success(comparison):
			guard let difference = comparison.differences.first else { return .passed }
			let expected = probePaths.first { $0.name == difference.probe }?.expected ?? "(no probe)"
			return .readsOtherValues(causeLine: "\(difference.probe): reads \(difference.feature) where the draw reads \(expected)")
		case let .failure(error):
			switch error.stage {
			case let .compilingModule(moduleName):
				return .generatedCodeDoesNotCompile(causeLine: "\(moduleName): " + causeLine(of: firstErrorLine(of: error.description)))
			case .compilingProbes, .runningProbes:
				return .probesDoNotRun(causeLine: causeLine(of: firstErrorLine(of: error.description)))
			case .locatingBuildArtifacts, .compilingRuntime:
				throw error
			}
		}
	}

	/// The first line of `details`, with every path cut to its file name, so that it names no directory of one run.
	static func causeLine(of details: String) -> String {
		String(details.prefix { $0 != "\n" })
			.replacingOccurrences(of: #"\S*/([^/\s]+\.swift)"#, with: "$1", options: .regularExpression)
			// The batched compile's names of one graph's files (`g<index>_`).
			.replacingOccurrences(of: #"(^|[\s_/])g[0-9]+_"#, with: "$1", options: .regularExpression)
	}

	/// The first line of `output` that reports an error, or its first line where none does.
	private static func firstErrorLine(of output: String) -> String {
		let lines = output.components(separatedBy: "\n")
		return lines.first { $0.contains("error:") } ?? lines.first { !$0.isEmpty } ?? ""
	}

	private static func deleting(_ files: [URL]) {
		for file in files {
			try? FileManager.default.removeItem(at: file)
		}
	}
}
