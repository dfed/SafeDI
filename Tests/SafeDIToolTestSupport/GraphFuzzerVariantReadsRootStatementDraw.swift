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

/// The draw of a cycle's per-type plan that reads an only-if-available label it takes no parameter of, in either of two
/// shapes (`Shape`), each built in one module (`Feature`) beneath a root in another (`App`):
///
/// - `lazyDetail`: `Home` (the root) declares `detail` (`DetailWrapper`: a `SendableLazilyInstantiated`, a
///   `LazilyInstantiated` or the `Detail` itself) and `panel: Panel`; `Panel` builds `card: Card`; `Card` builds
///   `badge: Badge` and `detailBuilder`, a `SendableInstantiator<Detail>` or an `Instantiator<Detail>`; `Detail` builds
///   `panelBuilder: Instantiator<Panel>`, closing the cycle; `Badge` receives `detail` only if available, renamed
///   (`detailIfBuilt`, `fulfilledByDependencyNamed: "detail"`) or under its own label. What 2.4.5 reads at a `Badge`: the
///   object of `Home`'s `detail` wherever the path from `Home` does not pass through that `detail` (beneath `panel`, and
///   beneath every `Detail` a `detailBuilder` builds there), and `nil` wherever it does (inside the root `detail`'s own
///   tree, at any depth).
/// - `flowCycle`: `App` (the root) builds `flowBuilder: Instantiator<Flow>`; `Flow` builds `panelBuilder` and
///   `cardBuilder`; `Panel` builds `nextFlowBuilder` and `stepBuilder` and now and then receives `flow` only if available
///   (`PanelReceive`, under its own label or renamed `panelFlow`); `Step` builds `card: Card` and `flow: Flow`; `Card`
///   builds `nextStepBuilder` and receives `flow` only if available, under its own label or renamed `currentFlow`. Every
///   builder is an `Instantiator`, or in some graphs every one a `SendableInstantiator`. What 2.4.5 reads at a `Card` or a
///   `Panel`: the `flow` of the `Step` that holds it, where its parent on the path is a `Step` (only a `Card` can be), and
///   `nil` everywhere else (a `Card` or `Panel` a `Flow` builds is built inside that `Flow`'s own function, where nothing
///   above declares `flow`).
///
/// The root has `generateMock: true` in some graphs, whose probes start from `mock()`, and from the root's initializer in
/// the rest; a mock with no overrides reads what production reads, in both shapes, as 2.4.5's does. The types of `Feature`
/// are declared in one order or its reverse, and the members whose order the fixed code accepts in either are drawn in
/// both orders. In a fifth of the `flowCycle` graphs, `Flow` declares `cardBuilder` before `panelBuilder`, `Panel` declares
/// `stepBuilder` before `nextFlowBuilder`, or both: the tool refuses that order today ("SafeDI cannot yet generate code
/// for `App`: production root tree (kind notLaidOut)"), in production and in the mock, where 2.4.5 generates it, and so
/// does the tool before this fix. In that order the `Flow` that `Step` builds is the first of its type's variants, and its
/// `Panel`, built inside it, receives `flow` beneath the statement still building `flow`: a production look-up climbs past
/// that statement to a cycle parameter above it, where 2.4.5 passes `nil`. That is a defect of its own, in the look-up
/// rather than in the reads this draw covers, so those graphs are the draw's known issues, for the fix that stops a
/// production look-up at the statement still building the label to clear. Every class is `@unchecked Sendable`, which 2.4.5 needs of the `Sendable` wrappers. The tool runs on the
/// modules as Bazel runs it (`.moduleInfo`) in half the graphs, and as the SwiftPM plugin does (`.swiftPackagePlugin`) in
/// the rest.
///
/// Each axis, drawn or argued below: declaration order (the members whose order matters, and `Feature`'s types, both
/// orders); two parents (in `flowCycle`, `Card` is built by `Flow` and by `Step`, and `Flow` by the root, by `Step` and
/// by `Panel`); spelling (renamed receives drawn; `any P`, nested, generic and typealias argued);
/// optional (the receive is optional in every graph; a required receive and an optional owner argued); wrapper (`detail`'s
/// three forms and both builder wrappers drawn; erased instantiators argued); module (two modules drawn; a third argued);
/// integration (both drawn).
///
/// Cells not drawn, each with its reason:
/// - `lazyDetail` with a `LazilyInstantiated` `detail` and a `SendableInstantiator` `detailBuilder`: the tool rejects it
///   (`detail: LazilyInstantiated<Detail>?` cannot be received inside a `@Sendable` function), as 2.4.5 does.
/// - A required receive (`@Received` without `onlyIfAvailable`) of `detail` or `flow`: the label is not available at
///   every read (inside the root `detail`'s tree, and in a `Card` or `Panel` a `Flow` builds), so the tool rejects the
///   graph as missing a dependency, as 2.4.5 does; the fix decides only what an optional read passes.
/// - An owner that holds `detail` or `flow` as an optional, or receives it only if available itself: the fix reads the
///   root's own statement or passes `nil`, and an owner nearer than the root would be the nearest declaration, which the
///   reads before this fix already answer.
/// - `detail` or `flow` of a closure type: an `@Instantiable` type is a nominal type, so neither label can hold a closure.
/// - `detail` or `flow` of a tuple type: the same, a tuple is not `@Instantiable`.
/// - `detail` or `flow` received as `any P` (`fulfilledByDependencyNamed` with an erased type): the fix decides by label
///   and by whether a cycle function takes it, never by the property's type, and the erased forms are the corpora's.
/// - A nested type (`Outer.Detail`) for `Detail` or `Flow`: the fix compares labels only, and nested qualification is the
///   corpora's (`reserved-names-and-spelling.md`).
/// - A generic type for `Detail` or `Flow`: the same; the fix reads no type argument.
/// - A typealias of `Detail` or `Flow` at the receive: the same; the type a receive spells is the corpora's.
/// - `Detail` or `Flow` of a third module, neither the root's nor `Feature`: the read already crosses a module boundary at
///   the root, and a third module changes only the imports, which the seam corpus draws.
/// - `Badge`, `Card` or `Panel` in the module of the root: each is part of, or built by, a cycle whose types refer to one
///   another, so they share a module; the read crosses the boundary at the root in every graph.
/// - A mock passed an override of `flow` (the mock of `flowCycle` takes `flow: Flow?` in its overrides): it reads the
///   override rather than the fix's `nil`, which is the overrides' rule and not this fix's.
/// - A cycle function inside a seam's fill: a fill's handed values are the root parameters of the seam's world, which the
///   walk records as declared at its root (`NodeRecords`' `walkFromTheRoot()`), so every call in that world sees a
///   declaration of the label, and the `nil` the fix passes is taken only where the walk sees none.
/// - The other builder wrappers (erased instantiators) and forwarded properties: neither shape's read passes through one,
///   and the fixed reads are of a label no cycle function takes, which the wrapper of the edge does not change beyond the
///   `Sendable` choice drawn.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is its own
/// (`GraphFuzzerVariantReadsRootStatementOracle`): what each probe reads follows from the draw alone, as 2.4.5 reads it.
enum GraphFuzzerVariantReadsRootStatementDraw {
	/// "VarReads" in ASCII.
	static let randomSeedMask: UInt64 = 0x5661725265616473

	/// The shape of a graph, with the choices of that shape.
	enum Shape: Equatable {
		/// A lazy (or plain) `detail` on the root, read only if available beneath a cycle through `detailBuilder` (the
		/// read of a variant's unanswered label from the root's statement).
		case lazyDetail(LazyDetail)
		/// A cycle through `Flow` whose `Card` and `Panel` read `flow` only if available (the `nil` a cycle function that
		/// takes no parameter of the label passes).
		case flowCycle(FlowCycle)
	}

	/// How `Home` holds `detail`.
	enum DetailWrapper: CaseIterable, Equatable {
		case sendableLazy
		case lazy
		case value

		var spelling: String {
			switch self {
			case .sendableLazy:
				"SendableLazilyInstantiated<Detail>"
			case .lazy:
				"LazilyInstantiated<Detail>"
			case .value:
				"Detail"
			}
		}

		/// The step a probe takes from `Home` to its `detail`.
		var step: String {
			switch self {
			case .sendableLazy, .lazy:
				".detail.instance"
			case .value:
				".detail"
			}
		}
	}

	/// The choices of the `lazyDetail` shape.
	struct LazyDetail: Equatable {
		let detailWrapper: DetailWrapper
		/// Whether `Badge` receives `detail` as `detailIfBuilt`, rather than under its own label.
		let receiveRenamed: Bool
		/// Whether `Card`'s `detailBuilder` is a `SendableInstantiator`, rather than an `Instantiator`.
		let detailBuilderSendable: Bool
		/// Whether `Home` declares `detail` before `panel`.
		let homeDeclaresDetailFirst: Bool
		/// Whether `Card` declares `badge` before `detailBuilder`.
		let cardDeclaresBadgeFirst: Bool

		var receiveLabel: String {
			receiveRenamed ? "detailIfBuilt" : "detail"
		}
	}

	/// How `Panel` receives `flow`.
	enum PanelReceive: CaseIterable, Equatable {
		case none
		case ownLabel
		case renamed

		var label: String? {
			switch self {
			case .none:
				nil
			case .ownLabel:
				"flow"
			case .renamed:
				"panelFlow"
			}
		}
	}

	/// The choices of the `flowCycle` shape.
	struct FlowCycle: Equatable {
		/// Whether `Card` receives `flow` as `currentFlow`, rather than under its own label.
		let cardReceiveRenamed: Bool
		let panelReceive: PanelReceive
		/// Whether every builder is a `SendableInstantiator`, rather than an `Instantiator`.
		let buildersSendable: Bool
		/// Whether `Step` declares `card` before `flow`.
		let stepDeclaresCardFirst: Bool
		/// Whether `Card` declares `nextStepBuilder` before its receive of `flow`.
		let cardDeclaresBuilderFirst: Bool
		/// Whether `Flow` declares `cardBuilder` before `panelBuilder`: the other order of `Flow`'s members, which the tool
		/// refuses today (`knownIssues` of the draw's tests).
		var flowDeclaresCardBuilderFirst = false
		/// Whether `Panel` declares `stepBuilder` before `nextFlowBuilder`: the other order of `Panel`'s builders, which the
		/// tool refuses today (`knownIssues` of the draw's tests).
		var panelDeclaresStepBuilderFirst = false

		/// Whether `Flow` or `Panel` declares its members in the other order, which the tool refuses today.
		var declaresMembersInOtherOrder: Bool {
			flowDeclaresCardBuilderFirst || panelDeclaresStepBuilderFirst
		}

		var cardReceiveLabel: String {
			cardReceiveRenamed ? "currentFlow" : "flow"
		}
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let shape: Shape
		/// Whether the root has `generateMock: true`, and the probes start from its `mock()`.
		let mock: Bool
		/// Whether the types of `Feature` are declared in reverse order.
		let featureTypesReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// Whether this is the shape of the fix: the shape whose graphs fail with the fix reverted. A mock of a
		/// `SendableLazilyInstantiated` `detail` with a `SendableInstantiator` `detailBuilder` is refused without the read
		/// from the root's statement (`notLaidOut`), and every `flowCycle` graph whose `Flow` and `Panel` declare their
		/// members in the order the fix accepts without the `nil` from a cycle function (`production root tree (kind
		/// notLaidOut)`).
		var isTheFixShape: Bool {
			switch shape {
			case let .lazyDetail(lazyDetail):
				mock && lazyDetail.detailWrapper == .sendableLazy && lazyDetail.detailBuilderSendable
			case let .flowCycle(flowCycle):
				!flowCycle.declaresMembersInOtherOrder
			}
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
		var shape: Shape
		if random.percentChance(50) {
			// A `LazilyInstantiated` cannot be received inside the `@Sendable` function a `SendableInstantiator` builds in.
			let detailWrapper = random.percentChance(50) ? DetailWrapper.sendableLazy : random.element(of: [DetailWrapper.lazy, .value])
			shape = .lazyDetail(LazyDetail(
				detailWrapper: detailWrapper,
				receiveRenamed: random.percentChance(50),
				detailBuilderSendable: detailWrapper != .lazy && random.percentChance(60),
				homeDeclaresDetailFirst: random.percentChance(50),
				cardDeclaresBadgeFirst: random.percentChance(50),
			))
		} else {
			shape = .flowCycle(FlowCycle(
				cardReceiveRenamed: random.percentChance(50),
				panelReceive: random.element(of: PanelReceive.allCases),
				buildersSendable: random.percentChance(50),
				stepDeclaresCardFirst: random.percentChance(50),
				cardDeclaresBuilderFirst: random.percentChance(50),
			))
		}
		let mock = random.percentChance(60)
		let featureTypesReversed = random.percentChance(50)
		let integration: MultiModuleIntegration = random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin
		// The other order of `Flow`'s or `Panel`'s members is drawn last, so that every choice above is what it was before
		// that order was drawn.
		if case var .flowCycle(flowCycle) = shape, random.percentChance(20) {
			let otherOrder = random.element(of: [(flow: true, panel: false), (flow: false, panel: true), (flow: true, panel: true)])
			flowCycle.flowDeclaresCardBuilderFirst = otherOrder.flow
			flowCycle.panelDeclaresStepBuilderFirst = otherOrder.panel
			shape = .flowCycle(flowCycle)
		}
		return Draw(seed: seed, shape: shape, mock: mock, featureTypesReversed: featureTypesReversed, integration: integration)
	}

	/// The modules of `draw`: `Feature`, which holds the cycle, and `App`, which holds the root and depends on it, each in a
	/// package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let rootMacro = draw.mock ? "@Instantiable(isRoot: true, generateMock: true)" : "@Instantiable(isRoot: true)"
		let root: String
		var featureTypes: [String]
		switch draw.shape {
		case let .lazyDetail(lazyDetail):
			let detailMember = Member(attribute: "@Instantiated", label: "detail", type: lazyDetail.detailWrapper.spelling)
			let panelMember = Member(attribute: "@Instantiated", label: "panel", type: "Panel")
			root = declaration(of: "Home", members: lazyDetail.homeDeclaresDetailFirst ? [detailMember, panelMember] : [panelMember, detailMember], macro: rootMacro)
			let receive = lazyDetail.receiveRenamed
				? Member(attribute: "@Received(fulfilledByDependencyNamed: \"detail\", ofType: Detail.self, onlyIfAvailable: true)", label: "detailIfBuilt", type: "Detail?")
				: Member(attribute: "@Received(onlyIfAvailable: true)", label: "detail", type: "Detail?")
			let badgeMember = Member(attribute: "@Instantiated", label: "badge", type: "Badge")
			let detailBuilderMember = Member(attribute: "@Instantiated", label: "detailBuilder", type: lazyDetail.detailBuilderSendable ? "SendableInstantiator<Detail>" : "Instantiator<Detail>")
			featureTypes = [
				declaration(of: "Badge", members: [receive]),
				declaration(of: "Panel", members: [Member(attribute: "@Instantiated", label: "card", type: "Card")]),
				declaration(of: "Card", members: lazyDetail.cardDeclaresBadgeFirst ? [badgeMember, detailBuilderMember] : [detailBuilderMember, badgeMember]),
				declaration(of: "Detail", members: [Member(attribute: "@Instantiated", label: "panelBuilder", type: "Instantiator<Panel>")]),
			]
		case let .flowCycle(flowCycle):
			let builder = flowCycle.buildersSendable ? "SendableInstantiator" : "Instantiator"
			root = declaration(of: "App", members: [Member(attribute: "@Instantiated", label: "flowBuilder", type: "\(builder)<Flow>")], macro: rootMacro)
			func receive(label: String) -> Member {
				label == "flow"
					? Member(attribute: "@Received(onlyIfAvailable: true)", label: "flow", type: "Flow?")
					: Member(attribute: "@Received(fulfilledByDependencyNamed: \"flow\", ofType: Flow.self, onlyIfAvailable: true)", label: label, type: "Flow?")
			}
			let stepMembers = [Member(attribute: "@Instantiated", label: "card", type: "Card"), Member(attribute: "@Instantiated", label: "flow", type: "Flow")]
			let panelBuilders = [Member(attribute: "@Instantiated", label: "nextFlowBuilder", type: "\(builder)<Flow>"), Member(attribute: "@Instantiated", label: "stepBuilder", type: "\(builder)<Step>")]
			var panelMembers = flowCycle.panelDeclaresStepBuilderFirst ? panelBuilders.reversed() : panelBuilders
			if let panelLabel = flowCycle.panelReceive.label {
				panelMembers.append(receive(label: panelLabel))
			}
			let cardMembers = [Member(attribute: "@Instantiated", label: "nextStepBuilder", type: "\(builder)<Step>"), receive(label: flowCycle.cardReceiveLabel)]
			let flowMembers = [Member(attribute: "@Instantiated", label: "panelBuilder", type: "\(builder)<Panel>"), Member(attribute: "@Instantiated", label: "cardBuilder", type: "\(builder)<Card>")]
			featureTypes = [
				declaration(of: "Step", members: flowCycle.stepDeclaresCardFirst ? stepMembers : stepMembers.reversed()),
				declaration(of: "Panel", members: panelMembers),
				declaration(of: "Flow", members: flowCycle.flowDeclaresCardBuilderFirst ? flowMembers.reversed() : flowMembers),
				declaration(of: "Card", members: flowCycle.cardDeclaresBuilderFirst ? cardMembers : cardMembers.reversed()),
			]
		}
		if draw.featureTypesReversed {
			featureTypes.reverse()
		}
		let feature = "import SafeDI\n\n" + featureTypes.joined(separator: "\n")
		let app = "import Feature\nimport SafeDI\n\n" + root
		return [
			ModuleFixture(name: "Feature", packageName: "featurepkg", swiftFileContentByFilePath: ["Feature.swift": prefixed(feature, prefix: prefix)]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": prefixed(app, prefix: prefix)], dependencies: ["Feature"]),
		]
	}

	/// The probes of `draw`'s graph: each binds the instances on its path from the root as `n<index>`, and names the
	/// instance on the path that the read is, by identity, or `nil`.
	static func probePaths(of draw: Draw) -> [ProbePath] {
		let prefix = draw.typePrefix
		switch draw.shape {
		case let .lazyDetail(lazyDetail):
			let root = draw.mock ? "\(prefix)Home.mock()" : "\(prefix)Home()"
			let detail = lazyDetail.detailWrapper.step
			let rootDetail = (name: "n0.detail", expression: "n0" + detail)
			let throughDetailBuilder = [".card", ".detailBuilder.instantiate()", ".panelBuilder.instantiate()"]
			// Each path ends at a `Badge`; it reads the root's `detail` unless the path passes through that `detail`.
			let paths: [(name: String, steps: [String])] = [
				("panel", [".panel", ".card", ".badge"]),
				("panel through detailBuilder", [".panel"] + throughDetailBuilder + [".card", ".badge"]),
				("panel through detailBuilder twice", [".panel"] + throughDetailBuilder + throughDetailBuilder + [".card", ".badge"]),
				("detail", [detail, ".panelBuilder.instantiate()", ".card", ".badge"]),
				("detail through detailBuilder", [detail, ".panelBuilder.instantiate()"] + throughDetailBuilder + [".card", ".badge"]),
			]
			return paths.map { path in
				let builtDetails = path.steps.indices.filter { path.steps[$0] == ".detailBuilder.instantiate()" }.map { (name: "n\($0 + 1)", expression: "n\($0 + 1)") }
				return probe(
					name: "\(prefix)Home \(path.name) \(lazyDetail.receiveLabel)",
					root: root,
					steps: path.steps,
					read: lazyDetail.receiveLabel,
					candidates: [rootDetail] + builtDetails,
					expected: path.steps[0] == detail ? "nil" : rootDetail.name,
				)
			}
		case let .flowCycle(flowCycle):
			let root = draw.mock ? "\(prefix)App.mock()" : "\(prefix)App()"
			let flow = ".flowBuilder.instantiate()"
			let card = ".cardBuilder.instantiate()"
			let panel = ".panelBuilder.instantiate()"
			let cardStep = ".nextStepBuilder.instantiate()"
			let panelStep = ".stepBuilder.instantiate()"
			var reads: [(name: String, steps: [String], label: String)] = [
				("card", [flow, card], flowCycle.cardReceiveLabel),
				("card step card", [flow, card, cardStep, ".card"], flowCycle.cardReceiveLabel),
				("panel step card", [flow, panel, panelStep, ".card"], flowCycle.cardReceiveLabel),
				("card step flow card", [flow, card, cardStep, ".flow", card], flowCycle.cardReceiveLabel),
				("panel nextFlow card", [flow, panel, ".nextFlowBuilder.instantiate()", card], flowCycle.cardReceiveLabel),
				("card step card step card", [flow, card, cardStep, ".card", cardStep, ".card"], flowCycle.cardReceiveLabel),
			]
			if let panelLabel = flowCycle.panelReceive.label {
				reads += [
					("panel", [flow, panel], panelLabel),
					("card step flow panel", [flow, card, cardStep, ".flow", panel], panelLabel),
					("panel step flow panel", [flow, panel, panelStep, ".flow", panel], panelLabel),
				]
			}
			return reads.map { read in
				// Every `Flow` on the path, and every `Step`'s `flow`, nearest first.
				var candidates = [(name: String, expression: String)]()
				for (index, step) in read.steps.enumerated() {
					if step == flow || step == ".nextFlowBuilder.instantiate()" || step == ".flow" {
						candidates.append(("n\(index + 1)", "n\(index + 1)"))
					} else if step == cardStep || step == panelStep {
						candidates.append(("n\(index + 1).flow", "n\(index + 1).flow"))
					}
				}
				// A `Card` held by a `Step` reads that `Step`'s `flow`; a `Card` or `Panel` a `Flow` builds reads `nil`.
				let expected = read.steps[read.steps.count - 1] == ".card" ? "n\(read.steps.count - 1).flow" : "nil"
				return probe(name: "\(prefix)App \(read.name) \(read.label)", root: root, steps: read.steps, read: read.label, candidates: candidates.reversed(), expected: expected)
			}
		}
	}

	/// A probe that binds each instance on `steps` from `root`, reads `read` of the last, and names the first of
	/// `candidates` that is the same instance, `nil`, or `other`.
	private static func probe(name: String, root: String, steps: [String], read: String, candidates: [(name: String, expression: String)], expected: String) -> ProbePath {
		var statements = ["let n0 = \(root)"]
		for (index, step) in steps.enumerated() {
			statements.append("let n\(index + 1) = n\(index)\(step)")
		}
		statements.append("guard let read = n\(steps.count).\(read) else { return \"nil\" }")
		for candidate in candidates {
			statements.append("if read === \(candidate.expression) { return \"\(candidate.name)\" }")
		}
		statements.append("return \"other\"")
		return ProbePath(name: name, expression: "{ () -> String in " + statements.joined(separator: "; ") + " }()", expected: expected)
	}

	/// `source` with each of the graph's type names prefixed, so that many seeds' graphs compile into one batch.
	private static func prefixed(_ source: String, prefix: String) -> String {
		source.replacingOccurrences(of: #"\b(Home|Badge|Panel|Card|Detail|App|Step|Flow)\b"#, with: "\(prefix)$1", options: .regularExpression)
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, members: [Member], macro: String = "@Instantiable") -> String {
		let parameters = members.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
		var lines = [macro, "public final class \(type): Instantiable, @unchecked Sendable {", "    public init(\(parameters)) {"]
		lines += members.map { "        self.\($0.label) = \($0.label)" }
		lines += ["    }", ""]
		lines += members.map { "    \($0.attribute) public let \($0.label): \($0.type)" }
		lines += ["}", ""]
		return lines.joined(separator: "\n")
	}
}

/// The judge of a graph of `GraphFuzzerVariantReadsRootStatementDraw`, built from the shared oracles alone. The tool generates each module
/// under the draw's integration (`.moduleInfo`, as Bazel and Tuist run it, or `.swiftPackagePlugin`); the shared compile
/// check (`verifyModulesCompile`) compiles each module with its generated code, with `-package-name`, `ExistentialAny`
/// enabled and the verifier's warning filter, so that generated code that does not compile fails the graph
/// (`outcomes_sayGeneratedCodeDoesNotCompile_whenTheGeneratedCodeIsBroken` fails without that check), as does generated code
/// that draws a warning its fixture does not (`outcomes_sayGeneratedCodeDrawsWarning_whenTheGeneratedCodeDropsAnAny`); and the shared value comparator
/// (`DifferentialValueOracle.compare(graphs:)`) runs every probe of every graph that compiled in one batch, each a pair of
/// the probe and the `String` the draw says it reads, so that a batch costs one compile of each module and one link.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerVariantReadsRootStatementOracle {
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
	static func isAccepted(_ draw: GraphFuzzerVariantReadsRootStatementDraw.Draw) async throws -> Bool {
		try await generation(of: Graph(name: "variant reads seed \(draw.seed)", modules: GraphFuzzerVariantReadsRootStatementDraw.modules(of: draw), integration: draw.integration, probePaths: [])).isAccepted
	}

	/// One graph to judge: its name, its modules, and its probes with what each reads.
	struct Graph {
		let name: String
		let modules: [ModuleFixture]
		var integration: MultiModuleIntegration = .moduleInfo
		let probePaths: [GraphFuzzerVariantReadsRootStatementDraw.ProbePath]
	}

	/// Judges each of `draws`' graphs, in the order of `draws`, by the probes `probePaths` gives. Where compile
	/// verification is disabled, a graph the tool accepts is `.valuesNotJudged`.
	/// - Parameters:
	///   - probePaths: The probes of a draw, by default the draw's own; the check that the value comparison can fail
	///     passes probes that expect what no graph reads.
	///   - editingGeneratedCode: An edit of each generated file before anything compiles it, by default none; the checks
	///     that the compile can fail pass one that breaks the code or adds a warning.
	static func outcomes(
		of draws: [GraphFuzzerVariantReadsRootStatementDraw.Draw],
		probePaths: (GraphFuzzerVariantReadsRootStatementDraw.Draw) -> [GraphFuzzerVariantReadsRootStatementDraw.ProbePath] = GraphFuzzerVariantReadsRootStatementDraw.probePaths(of:),
		editingGeneratedCode: @escaping @Sendable (String) -> String = { $0 },
	) async throws -> [Outcome] {
		try await outcomes(of: draws.map { Graph(name: "variant reads seed \($0.seed)", modules: GraphFuzzerVariantReadsRootStatementDraw.modules(of: $0), integration: $0.integration, probePaths: probePaths($0)) }, editingGeneratedCode: editingGeneratedCode)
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
		// One compile of each module for every graph of one layout; a graph's files carry its index (`g<index>_`). A type
		// a module's generated code declares once for the module at file scope, such as the plain form of the places a
		// mock's cycles enter (`__safeDI_Place`), carries no graph's prefix, so a graph that declares one compiles apart, as
		// the graph fuzzer's own compile check does (`GraphFuzzerOracle.declaresTypeOfItsModuleAtFileScope`), and the
		// batches compile side by side.
		let apartIndices = Set(accepted.filter { graph in GraphFuzzerOracle.declaresTypeOfItsModuleAtFileScope(graph.modules.flatMap(\.generatedFiles.values)) }.map(\.index))
		let batches = Dictionary(grouping: accepted, by: { BatchKey(layout: $0.modules.map(\.layout), apartIndex: apartIndices.contains($0.index) ? $0.index : nil) }).values.sorted(by: { $0[0].index < $1[0].index })
		let batchOutcomes = try await GraphFuzzerOracle.valuesInOrder(of: batches, concurrent: ProcessInfo.processInfo.activeProcessorCount) { batch in
			try await compileOutcomes(of: batch)
		}
		var compiled = [(index: Int, modules: [GeneratedModule])]()
		for (batch, outcomesOfBatch) in zip(batches, batchOutcomes) {
			for (index, outcome) in outcomesOfBatch {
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
		let valueGraphs = compiled.map { graph in
			DifferentialValueGraph(
				name: graphs[graph.index].name,
				// The value comparator batches the graphs whose modules have one layout, so a graph compiled apart above is
				// given a compilation condition of its own, which no code reads, to keep it apart there too.
				path: DifferentialValuePath(modules: graph.modules.map { $0.valueModule(prefix: "", activeCompilationConditions: apartIndices.contains(graph.index) ? ["SAFEDI_APART_\(graph.index)"] : []) }),
				probePairs: graphs[graph.index].probePaths.map { DifferentialValueProbePair(name: $0.name, featureExpression: $0.expression, knownRightExpression: "\"\($0.expected)\"") },
			)
		}
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		let comparisons = try await DifferentialValueOracle.compare(graphs: valueGraphs, filesToDelete: &filesToDelete) ?? []
		for (graph, comparison) in zip(compiled, comparisons) {
			outcomes[graph.index] = try outcome(of: comparison.result, probePaths: graphs[graph.index].probePaths)
		}
		return outcomes.map { $0 ?? .valuesNotJudged }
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
		func valueModule(prefix: String, activeCompilationConditions: [String] = []) -> DifferentialValueModule {
			DifferentialValueModule(
				name: name,
				packageName: packageName,
				dependencyModuleNames: dependencies,
				fixtureFiles: Dictionary(uniqueKeysWithValues: fixtureFiles.map { (prefix + $0.key, $0.value) }),
				generatedFiles: Dictionary(uniqueKeysWithValues: generatedFiles.map { (prefix + $0.key, $0.value) }),
				activeCompilationConditions: activeCompilationConditions,
			)
		}
	}

	/// What a batch of graphs compiled together shares: each module's layout, and the index of the one graph a batch
	/// compiled apart holds.
	private struct BatchKey: Hashable {
		let layout: [String]
		let apartIndex: Int?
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
		let directory = TestTemporaryDirectory.root.appendingPathComponent("variant-reads-draw-\(UUID().uuidString)")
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
		if let failure = compilation.failure {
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
		return batch.map { graph in
			let prefix = "g\(graph.index)_"
			guard let found = compilation.modules.lazy.compactMap({ module in module.generatedCodeWarnings.first(where: { $0.contains("/" + prefix) || $0.hasPrefix(prefix) }).map { (moduleName: module.moduleName, warning: $0) } }).first else {
				return (graph.index, nil)
			}
			return (graph.index, .generatedCodeDrawsWarning(causeLine: "\(found.moduleName): " + causeLine(of: found.warning)))
		}
	}

	/// The outcome of one graph's comparison, whose pairs are `probePaths`' probes beside what the draw says each reads.
	private static func outcome(of result: Result<DifferentialValueComparison, DifferentialValueOracleError>, probePaths: [GraphFuzzerVariantReadsRootStatementDraw.ProbePath]) throws -> Outcome {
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
