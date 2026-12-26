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

/// The "only if available on a cycle" draw: a receive only if available of a label on a type that a cycle builds again.
/// `Target` receives `target` only if available, in one of four forms: plain (`let target: Target?`), renamed
/// (`fulfilledByDependencyNamed: "target", ofType: Target.self`, `let aboveTarget: Target?`), erased under its own label
/// (`fulfilledByDependencyNamed: "target"`, `let target: (any Displayable)?`), or erased and renamed. `Target` builds
/// `Detail`, which builds `Panel` now and then, and the last of them builds `Target` again; each edge of that cycle is an
/// `Instantiator` or a value, at least one an `Instantiator`. One or two parents build `Target` beneath `Root`: `Flow`,
/// through an `Instantiator` or by value under another label, and `Editor`, by value under the label `target` itself,
/// which now and then also receives `Root`'s `flow` only if available under another label and builds `Flow` again.
/// `Root` holds each parent by value or through an `Instantiator`, and now and then builds `target` itself beside them
/// (its sibling), by value or as a `LazilyInstantiated`, in a drawn order. Every type's name starts with
/// `S<seed>_` (`typePrefix`), so that the comparator compiles many seeds' graphs into one module; one prefix on every
/// type keeps their order.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is its own
/// (`GraphFuzzerOnlyIfAvailableOnCycleOracle`): what each `Target`'s receive reads follows from the draw alone, as 2.4.5
/// reads it. A receive declares nothing new for `target` (the plain form passes on the value it reads), so a `Target`
/// reads the `target` of the nearest type above it that builds one: `nil` where the path runs through that very
/// property, still being built, else that instance; `nil` where no type above builds it.
///
/// Cost: the ordinary suite judges 200 seeds (`SafeDIToolGraphFuzzerOnlyIfAvailableOnCycleDrawTests`), with its other
/// tests about 90 s of processor time in a debug build.
enum GraphFuzzerOnlyIfAvailableOnCycleDraw {
	static let randomSeedMask: UInt64 = 0x6F6E6C7949664176

	/// How a property holds the type it builds.
	enum Form: CaseIterable, Equatable {
		case value
		case instantiator
		case lazy

		func spelling(of type: String) -> String {
			switch self {
			case .value:
				type
			case .instantiator:
				"Instantiator<\(type)>"
			case .lazy:
				"LazilyInstantiated<\(type)>"
			}
		}

		/// The step a probe takes from the holder to the built instance.
		func step(of label: String) -> String {
			switch self {
			case .value:
				".\(label)"
			case .instantiator:
				".\(label).instantiate()"
			case .lazy:
				".\(label).instance"
			}
		}
	}

	/// An `@Instantiated` property of a drawn type.
	struct Edge: Equatable {
		let label: String
		let type: String
		let form: Form
		/// Whether the edge builds `Target` again beneath a `Target`.
		let closesCycle: Bool
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// Whether `Target`'s receive is erased to `(any Displayable)?`.
		let receivesErased: Bool
		/// Whether `Target`'s receive takes another label (`aboveTarget`) than the one it reads.
		let receivesRenamed: Bool
		/// Whether `Target` declares its receive before its edge into the cycle.
		let receiveComesFirst: Bool
		/// The members of the cycle beneath `Target`, `Detail` first.
		let cycle: [String]
		/// The form of each edge of the cycle, from `Target` to `Detail` first and back to `Target` last.
		let cycleForms: [Form]
		/// How `Root` builds `target` beside the parents, or `nil` where it does not.
		let rootTarget: Form?
		/// How `Root` holds `Flow`, or `nil` where `Root` builds no `Flow`.
		let rootFlow: Form?
		/// Whether `Flow` builds `Target` through an `Instantiator` (`targetBuilder`) rather than by value (`shownTarget`).
		let flowBuildsTargetLazily: Bool
		/// How `Root` holds `Editor`, or `nil` where `Root` builds no `Editor`.
		let rootEditor: Form?
		/// Whether `Editor` receives `Root`'s `flow` only if available, as `currentFlow`.
		let editorReceivesFlow: Bool
		/// Whether `Editor` builds `Flow` again through an `Instantiator`.
		let editorBuildsFlow: Bool
		/// Whether `Root` declares its properties in the reverse of the order `edgesByType` lists them.
		let rootOrderReversed: Bool

		/// The label of `Target`'s receive.
		var receiveLabel: String {
			receivesRenamed ? "aboveTarget" : "target"
		}

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// The number of types that build `Target` beneath `Root`: `Flow` and `Editor`.
		var parentCount: Int {
			(rootFlow != nil || editorBuildsFlow ? 1 : 0) + (rootEditor != nil ? 1 : 0)
		}

		/// Each type's properties, in declaration order, receives left out.
		var edgesByType: [String: [Edge]] {
			var edges = [String: [Edge]]()
			var rootEdges = [Edge]()
			if let rootFlow {
				rootEdges.append(Edge(label: rootFlow == .value ? "flow" : "flowBuilder", type: "Flow", form: rootFlow, closesCycle: false))
			}
			if let rootEditor {
				rootEdges.append(Edge(label: rootEditor == .value ? "editor" : "editorBuilder", type: "Editor", form: rootEditor, closesCycle: false))
			}
			if let rootTarget {
				rootEdges.append(Edge(label: "target", type: "Target", form: rootTarget, closesCycle: false))
			}
			edges["Root"] = rootOrderReversed ? rootEdges.reversed() : rootEdges
			edges["Flow"] = [flowBuildsTargetLazily ? Edge(label: "targetBuilder", type: "Target", form: .instantiator, closesCycle: false) : Edge(label: "shownTarget", type: "Target", form: .value, closesCycle: false)]
			edges["Editor"] = [Edge(label: "target", type: "Target", form: .value, closesCycle: false)] + (editorBuildsFlow ? [Edge(label: "flowBuilder", type: "Flow", form: .instantiator, closesCycle: false)] : [])
			let members = ["Target"] + cycle + ["Target"]
			for index in 0..<(members.count - 1) {
				let builtType = members[index + 1]
				let form = cycleForms[index]
				let label = builtType == "Target" ? (form == .value ? "nextTarget" : "targetBuilder") : Self.label(of: builtType) + (form == .value ? "" : "Builder")
				edges[members[index]] = [Edge(label: label, type: builtType, form: form, closesCycle: builtType == "Target")]
			}
			return edges
		}

		/// Whether this is the shape of the fix that passes `nil` to a type built beneath its own label: `Root` builds a
		/// lazy `target` beside `Editor`, which builds `Target` as `target`, with the plain receive.
		var isOwnLabelBeneathLazySibling: Bool {
			!receivesErased && !receivesRenamed && rootTarget == .lazy && rootEditor != nil
		}

		/// Whether this is the shape of the fix that hands a cycle what a receive of its own label reads: the erased receive
		/// under its own label, with `Root` building `target` by value beside `Flow`.
		var isErasedOwnLabelBesideSibling: Bool {
			receivesErased && !receivesRenamed && rootTarget == .value && rootFlow != nil
		}

		private static func label(of type: String) -> String {
			type.prefix(1).lowercased() + type.dropFirst()
		}
	}

	/// A read of one `Target`'s receive: the probe's name, its expression, and what the receive reads by the draw.
	struct ProbePath: Equatable {
		let name: String
		let expression: String
		/// `nil`, or `n<index>.target`: the `target` of the instance the probe binds at that step.
		let expected: String
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let receivesErased = random.percentChance(50)
		let receivesRenamed = random.percentChance(40)
		let receiveComesFirst = random.percentChance(50)
		let cycle = random.percentChance(70) ? ["Detail"] : ["Detail", "Panel"]
		var cycleForms = (0...cycle.count).map { _ in random.percentChance(70) ? Form.instantiator : Form.value }
		if !cycleForms.contains(.instantiator) {
			cycleForms[random.integer(in: 0...cycle.count)] = .instantiator
		}
		let rootTarget = random.element(of: [nil, Form.value, Form.lazy])
		// One parent or two: `Flow`, `Editor`, or both.
		let parents = random.integer(in: 0...2)
		let rootFlow: Form? = parents == 1 ? nil : (random.percentChance(70) ? .value : .instantiator)
		let flowBuildsTargetLazily = random.percentChance(70)
		let rootEditor: Form? = parents == 0 ? nil : (random.percentChance(70) ? .instantiator : .value)
		let editorReceivesFlow = rootEditor != nil && rootFlow != nil && random.percentChance(70)
		let editorBuildsFlow = rootEditor != nil && random.percentChance(50)
		let rootOrderReversed = random.percentChance(50)
		return Draw(
			seed: seed,
			receivesErased: receivesErased,
			receivesRenamed: receivesRenamed,
			receiveComesFirst: receiveComesFirst,
			cycle: cycle,
			cycleForms: cycleForms,
			rootTarget: rootTarget,
			rootFlow: rootFlow,
			flowBuildsTargetLazily: flowBuildsTargetLazily,
			rootEditor: rootEditor,
			editorReceivesFlow: editorReceivesFlow,
			editorBuildsFlow: editorBuildsFlow,
			rootOrderReversed: rootOrderReversed,
		)
	}

	/// The module of `draw`.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let edgesByType = draw.edgesByType
		let prefix = draw.typePrefix
		let receiveType = draw.receivesErased ? "(any \(prefix)Displayable)?" : "\(prefix)Target?"
		let targetReceive = if draw.receivesErased || draw.receivesRenamed {
			Receive(attribute: "@Received(fulfilledByDependencyNamed: \"target\", ofType: \(prefix)Target.self, onlyIfAvailable: true)", label: draw.receiveLabel, type: receiveType)
		} else {
			Receive(attribute: "@Received(onlyIfAvailable: true)", label: "target", type: receiveType)
		}
		var source = """
		import SafeDI

		public protocol \(prefix)Displayable: AnyObject {}

		"""
		source += "\n" + declaration(of: "Root", prefix: prefix, macro: "@Instantiable(isRoot: true)", members: (edgesByType["Root"] ?? []).map(Member.edge))
		if draw.rootFlow != nil || draw.editorBuildsFlow {
			source += "\n" + declaration(of: "Flow", prefix: prefix, macro: "@Instantiable", members: (edgesByType["Flow"] ?? []).map(Member.edge))
		}
		if draw.rootEditor != nil {
			let flowReceive = draw.editorReceivesFlow ? [Member.receive(Receive(attribute: "@Received(fulfilledByDependencyNamed: \"flow\", ofType: \(prefix)Flow.self, onlyIfAvailable: true)", label: "currentFlow", type: "\(prefix)Flow?"))] : []
			source += "\n" + declaration(of: "Editor", prefix: prefix, macro: "@Instantiable", members: flowReceive + (edgesByType["Editor"] ?? []).map(Member.edge))
		}
		let targetEdges = (edgesByType["Target"] ?? []).map(Member.edge)
		source += "\n" + declaration(of: "Target", prefix: prefix, macro: "@Instantiable", members: draw.receiveComesFirst ? [.receive(targetReceive)] + targetEdges : targetEdges + [.receive(targetReceive)], conformances: ", \(prefix)Displayable")
		for member in draw.cycle {
			source += "\n" + declaration(of: member, prefix: prefix, macro: "@Instantiable", members: (edgesByType[member] ?? []).map(Member.edge))
		}
		return [ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": source])]
	}

	/// The reads of a `Target`'s receive along the paths from `Root` that close the cycle at most twice: the `limit`
	/// shortest, in depth-first order among paths of one length.
	static func probePaths(of draw: Draw, limit: Int = 12) -> [ProbePath] {
		let edgesByType = draw.edgesByType
		var paths = [ProbePath]()
		func visit(_ type: String, steps: [(holder: String, edge: Edge)], lapCount: Int) {
			if type == "Target" {
				paths.append(probePath(of: draw, steps: steps))
			}
			for edge in edgesByType[type] ?? [] where !edge.closesCycle || lapCount < 2 {
				visit(edge.type, steps: steps + [(type, edge)], lapCount: lapCount + (edge.closesCycle ? 1 : 0))
			}
		}
		visit("Root", steps: [], lapCount: 0)
		let lengths = paths.map { $0.name.count(where: { $0 == " " }) }
		return Array(paths.indices.sorted { (lengths[$0], $0) < (lengths[$1], $1) }.prefix(limit).sorted().map { paths[$0] })
	}

	/// The probe of the `Target` that `steps` build from `Root`: it binds each instance on the path as `n<index>`, and
	/// names which `target` above the receive reads by identity.
	private static func probePath(of draw: Draw, steps: [(holder: String, edge: Edge)]) -> ProbePath {
		let edgesByType = draw.edgesByType
		var statements = ["let n0 = \(draw.typePrefix)Root()"]
		for (index, step) in steps.enumerated() {
			statements.append("let n\(index + 1) = n\(index)\(step.edge.form.step(of: step.edge.label))")
		}
		statements.append("guard let read = n\(steps.count).\(draw.receiveLabel) else { return \"nil\" }")
		// Every `target` a type on the path builds is a candidate, compared by identity.
		for (index, step) in steps.enumerated() {
			for edge in edgesByType[step.holder] ?? [] where edge.label == "target" && edge.type == "Target" {
				statements.append("if (read as AnyObject) === (n\(index)\(edge.form.step(of: edge.label)) as AnyObject) { return \"n\(index).target\" }")
			}
		}
		statements.append("return \"other\"")
		// The nearest type above that builds `target`: `nil` where the path runs through it.
		let nearest = steps.indices.reversed().lazy.compactMap { index in
			(edgesByType[steps[index].holder] ?? []).first { $0.label == "target" && $0.type == "Target" }.map { (index: index, edge: $0) }
		}.first
		let expected = if let nearest, nearest.edge != steps[nearest.index].edge {
			"n\(nearest.index).target"
		} else {
			"nil"
		}
		return ProbePath(
			name: (["Root"] + steps.map(\.edge.label)).joined(separator: " "),
			expression: "{ () -> String in " + statements.joined(separator: "; ") + " }()",
			expected: expected,
		)
	}

	private struct Receive {
		let attribute: String
		let label: String
		let type: String
	}

	private enum Member {
		case edge(Edge)
		case receive(Receive)

		var label: String {
			switch self {
			case let .edge(edge):
				edge.label
			case let .receive(receive):
				receive.label
			}
		}

		/// The member's type, with `prefix` before each of the graph's types.
		func type(prefix: String) -> String {
			switch self {
			case let .edge(edge):
				edge.form.spelling(of: prefix + edge.type)
			case let .receive(receive):
				receive.type
			}
		}

		var attribute: String {
			switch self {
			case .edge:
				"@Instantiated"
			case let .receive(receive):
				receive.attribute
			}
		}
	}

	private static func declaration(of type: String, prefix: String, macro: String, members: [Member], conformances: String = "") -> String {
		let parameters = members.map { "\($0.label): \($0.type(prefix: prefix))" }.joined(separator: ", ")
		var lines = [macro, "public final class \(prefix)\(type): Instantiable\(conformances) {", "    public init(\(parameters)) {"]
		lines += members.map { "        self.\($0.label) = \($0.label)" }
		lines += ["    }", ""]
		lines += members.map { "    \($0.attribute) public let \($0.label): \($0.type(prefix: prefix))" }
		lines += ["}", ""]
		return lines.joined(separator: "\n")
	}
}

/// The judge of a graph of `GraphFuzzerOnlyIfAvailableOnCycleDraw`: the tool generates the module as Bazel does
/// (`.moduleInfo`), and every `Target`'s receive a probe reads holds what the draw says it reads. The probes of every
/// graph the tool accepts are compared in one batch (`DifferentialValueOracle.compare(graphs:)`), each a pair of the
/// probe and the `String` the draw says it reads, so that a batch costs one compile of the module and one link.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerOnlyIfAvailableOnCycleOracle {
	/// How a graph fared: accepted and judged sound, accepted and not judged, or the first way it failed.
	enum Outcome: Equatable {
		case passed
		/// The tool accepts the graph, and nothing compiled it or judged what it builds: compile verification is off.
		case valuesNotJudged
		case rejected(causeLine: String)
		case generatedCodeDoesNotCompile(causeLine: String)
		case probesDoNotRun(causeLine: String)
		case readsOtherValues(causeLine: String)

		var isAccepted: Bool {
			switch self {
			case .rejected:
				false
			case .passed, .valuesNotJudged, .generatedCodeDoesNotCompile, .probesDoNotRun, .readsOtherValues:
				true
			}
		}
	}

	/// Whether the tool accepts `draw`'s graph, without compiling anything.
	static func isAccepted(_ draw: GraphFuzzerOnlyIfAvailableOnCycleDraw.Draw) async throws -> Bool {
		try await generation(of: draw).isAccepted
	}

	/// Judges each of `draws`' graphs, in the order of `draws`. Where compile verification is disabled, a graph the tool
	/// accepts is `.valuesNotJudged`.
	static func outcomes(of draws: [GraphFuzzerOnlyIfAvailableOnCycleDraw.Draw]) async throws -> [Outcome] {
		let generations = try await GraphFuzzerOracle.valuesInOrder(of: draws, concurrent: ProcessInfo.processInfo.activeProcessorCount) { draw in
			try await generation(of: draw)
		}
		var graphs = [DifferentialValueGraph]()
		var probePathsOfGraphs = [[GraphFuzzerOnlyIfAvailableOnCycleDraw.ProbePath]]()
		for (draw, generation) in zip(draws, generations) {
			guard case let .accepted(path) = generation else { continue }
			let probePaths = GraphFuzzerOnlyIfAvailableOnCycleDraw.probePaths(of: draw)
			graphs.append(DifferentialValueGraph(
				name: "only if available on a cycle seed \(draw.seed)",
				path: path,
				probePairs: probePaths.map { DifferentialValueProbePair(name: $0.name, featureExpression: $0.expression, knownRightExpression: "\"\($0.expected)\"") },
			))
			probePathsOfGraphs.append(probePaths)
		}
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		let comparisons = try await DifferentialValueOracle.compare(graphs: graphs, filesToDelete: &filesToDelete)
		var judgedOutcomes = zip(comparisons ?? [], probePathsOfGraphs).makeIterator()
		return try generations.map { generation in
			switch generation {
			case let .rejected(causeLine):
				return .rejected(causeLine: causeLine)
			case .accepted:
				// The comparator returns no comparison where compile verification is off.
				guard let judged = judgedOutcomes.next() else { return .valuesNotJudged }
				return try outcome(of: judged.0.result, probePaths: judged.1)
			}
		}
	}

	/// What the tool made of one graph: the error it reported, or the path of the module and the code it generated.
	private enum Generation: Sendable {
		case rejected(causeLine: String)
		case accepted(DifferentialValuePath)

		var isAccepted: Bool {
			switch self {
			case .rejected:
				false
			case .accepted:
				true
			}
		}
	}

	private static func generation(of draw: GraphFuzzerOnlyIfAvailableOnCycleDraw.Draw) async throws -> Generation {
		let modules = GraphFuzzerOnlyIfAvailableOnCycleDraw.modules(of: draw)
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		do {
			// The comparator compiles the module with its generated code, so the tool's own compile check would only repeat it.
			let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			return try .accepted(DifferentialValuePath(output: output, modules: modules))
		} catch let error as SafeDIToolMultiModuleTestError {
			return .rejected(causeLine: causeLine(of: error.description))
		}
	}

	/// The outcome of one graph's comparison, whose pairs are `probePaths`' probes beside what the draw says each reads.
	private static func outcome(of result: Result<DifferentialValueComparison, DifferentialValueOracleError>, probePaths: [GraphFuzzerOnlyIfAvailableOnCycleDraw.ProbePath]) throws -> Outcome {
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
		String(details.prefix { $0 != "\n" }).replacingOccurrences(of: #"\S*/([^/\s]+\.swift)"#, with: "$1", options: .regularExpression)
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
