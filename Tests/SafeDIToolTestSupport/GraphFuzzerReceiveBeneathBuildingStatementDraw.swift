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

/// The "receive beneath a building statement" draw: a receive only if available of a label beneath the statement that
/// is still building that label, inside a cycle that closes above the statement. `Hub` builds `tray` by value, and one
/// or two builders of `Shelf`, declared before `tray`, after it, or both; where the one before is drawn, `Hub` now and
/// then also builds a `Widget` that receives it, which `Tray` receives, so that builder is made before `tray` and reads
/// none (hole-1 seed 329 of the holes draw); `Tray` builds a `Shelf` too, through an
/// `Instantiator` or by value; each `Shelf` builds `Hub` again through an `Instantiator` and a `Gadget`, through an
/// `Instantiator` or by value; `Gadget` receives `tray` only if available, plainly or renamed (`aboveTray`). `Root` holds
/// `Hub` by value or through an `Instantiator`. The base draw never draws this shape: `labelsBuiltAround` filters out a
/// receive of a label whose type reaches the receiver. Every type's name starts with `S<seed>_` (`typePrefix`).
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is its own
/// (`GraphFuzzerReceiveBeneathBuildingStatementOracle`): what each `Gadget`'s receive reads follows from the draw alone,
/// as 2.4.5 reads it. A `Gadget` reads the `tray` of the nearest `Hub` above it: `nil` where the path leaves that `Hub`
/// through `tray` itself, still being built, or through the builder `Widget` receives, made before `tray`; else that
/// `Hub`'s `tray`.
enum GraphFuzzerReceiveBeneathBuildingStatementDraw {
	static let randomSeedMask: UInt64 = 0x62656E6561746831

	/// How a property holds the type it builds.
	enum Form: CaseIterable, Equatable {
		case value
		case instantiator

		func spelling(of type: String) -> String {
			switch self {
			case .value:
				type
			case .instantiator:
				"Instantiator<\(type)>"
			}
		}

		/// The step a probe takes from the holder to the built instance.
		func step(of label: String) -> String {
			switch self {
			case .value:
				".\(label)"
			case .instantiator:
				".\(label).instantiate()"
			}
		}
	}

	/// An `@Instantiated` property of a drawn type.
	struct Edge: Equatable {
		let label: String
		let type: String
		let form: Form
		/// Whether the edge builds `Hub` again beneath a `Shelf`.
		let closesCycle: Bool
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// Whether `Hub` declares a builder of `Shelf` before `tray`.
		let shelfBeforeTray: Bool
		/// Whether `Hub` declares a builder of `Shelf` after `tray`.
		let shelfAfterTray: Bool
		/// Whether `Hub` builds a `Widget` that receives the builder before `tray`, which `Tray` receives.
		let buildsWidget: Bool
		/// How `Tray` holds its `Shelf`.
		let trayShelf: Form
		/// How `Shelf` holds its `Gadget`.
		let shelfGadget: Form
		/// Whether `Gadget`'s receive takes another label (`aboveTray`) than the one it reads.
		let receivesRenamed: Bool
		/// How `Root` holds `Hub`.
		let rootHub: Form

		/// The label of `Gadget`'s receive.
		var receiveLabel: String {
			receivesRenamed ? "aboveTray" : "tray"
		}

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// Each type's properties, in declaration order, receives left out.
		var edgesByType: [String: [Edge]] {
			var hubEdges = [Edge]()
			if shelfBeforeTray {
				hubEdges.append(Edge(label: "earlyShelfBuilder", type: "Shelf", form: .instantiator, closesCycle: false))
			}
			if buildsWidget {
				hubEdges.append(Edge(label: "widget", type: "Widget", form: .value, closesCycle: false))
			}
			hubEdges.append(Edge(label: "tray", type: "Tray", form: .value, closesCycle: false))
			if shelfAfterTray {
				hubEdges.append(Edge(label: "lateShelfBuilder", type: "Shelf", form: .instantiator, closesCycle: false))
			}
			return [
				"Root": [Edge(label: rootHub == .value ? "hub" : "hubBuilder", type: "Hub", form: rootHub, closesCycle: false)],
				"Hub": hubEdges,
				"Tray": [Edge(label: trayShelf == .value ? "shelf" : "shelfBuilder", type: "Shelf", form: trayShelf, closesCycle: false)],
				"Shelf": [
					Edge(label: "hubBuilder", type: "Hub", form: .instantiator, closesCycle: true),
					Edge(label: shelfGadget == .value ? "gadget" : "gadgetBuilder", type: "Gadget", form: shelfGadget, closesCycle: false),
				],
			]
		}

		/// Whether this is the shape of the fix that stops a production look-up at the statement still building the body:
		/// builders of `Shelf` on both sides of `tray`, the one before it received by `Widget`, the plain receive.
		var isReceiveBeneathBuildingStatementBesideBothBuilders: Bool {
			shelfBeforeTray && shelfAfterTray && buildsWidget && !receivesRenamed
		}
	}

	/// A read of one `Gadget`'s receive: the probe's name, its expression, and what the receive reads by the draw.
	struct ProbePath: Equatable {
		let name: String
		let expression: String
		/// `nil`, or `n<index>.tray`: the `tray` of the `Hub` the probe binds at that step.
		let expected: String
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		// One builder of `Shelf` beside `tray`, or two: before it, after it, or on both sides.
		let sides = random.integer(in: 0...2)
		let buildsWidget = random.percentChance(60) && sides != 1
		return Draw(
			seed: seed,
			shelfBeforeTray: sides != 1,
			shelfAfterTray: sides != 0,
			buildsWidget: buildsWidget,
			trayShelf: random.percentChance(70) ? .instantiator : .value,
			shelfGadget: random.percentChance(70) ? .instantiator : .value,
			receivesRenamed: random.percentChance(30),
			rootHub: random.percentChance(70) ? .instantiator : .value,
		)
	}

	/// The module of `draw`.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let edgesByType = draw.edgesByType
		let prefix = draw.typePrefix
		let receive = if draw.receivesRenamed {
			Member.receive(attribute: "@Received(fulfilledByDependencyNamed: \"tray\", ofType: \(prefix)Tray.self, onlyIfAvailable: true)", label: "aboveTray", type: "\(prefix)Tray?")
		} else {
			Member.receive(attribute: "@Received(onlyIfAvailable: true)", label: "tray", type: "\(prefix)Tray?")
		}
		var source = "import SafeDI\n"
		source += "\n" + declaration(of: "Root", prefix: prefix, macro: "@Instantiable(isRoot: true)", members: (edgesByType["Root"] ?? []).map(Member.edge))
		source += "\n" + declaration(of: "Hub", prefix: prefix, macro: "@Instantiable", members: (edgesByType["Hub"] ?? []).map(Member.edge))
		let widgetReceive = draw.buildsWidget ? [Member.receive(attribute: "@Received", label: "widget", type: "\(prefix)Widget")] : []
		source += "\n" + declaration(of: "Tray", prefix: prefix, macro: "@Instantiable", members: (edgesByType["Tray"] ?? []).map(Member.edge) + widgetReceive)
		source += "\n" + declaration(of: "Shelf", prefix: prefix, macro: "@Instantiable", members: (edgesByType["Shelf"] ?? []).map(Member.edge))
		if draw.buildsWidget {
			source += "\n" + declaration(of: "Widget", prefix: prefix, macro: "@Instantiable", members: [.receive(attribute: "@Received", label: "earlyShelfBuilder", type: "Instantiator<\(prefix)Shelf>")])
		}
		source += "\n" + declaration(of: "Gadget", prefix: prefix, macro: "@Instantiable", members: [receive])
		return [ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": source])]
	}

	/// The reads of a `Gadget`'s receive along the paths from `Root` that close the cycle at most once: the `limit`
	/// shortest, in depth-first order among paths of one length.
	static func probePaths(of draw: Draw, limit: Int = 12) -> [ProbePath] {
		let edgesByType = draw.edgesByType
		var paths = [ProbePath]()
		func visit(_ type: String, steps: [(holder: String, edge: Edge)], lapCount: Int) {
			if type == "Gadget" {
				paths.append(probePath(of: draw, steps: steps))
			}
			for edge in edgesByType[type] ?? [] where !edge.closesCycle || lapCount < 1 {
				visit(edge.type, steps: steps + [(type, edge)], lapCount: lapCount + (edge.closesCycle ? 1 : 0))
			}
		}
		visit("Root", steps: [], lapCount: 0)
		let lengths = paths.map { $0.name.count(where: { $0 == " " }) }
		return Array(paths.indices.sorted { (lengths[$0], $0) < (lengths[$1], $1) }.prefix(limit).sorted().map { paths[$0] })
	}

	/// The probe of the `Gadget` that `steps` build from `Root`: it binds each instance on the path as `n<index>`, and
	/// names which `tray` above the receive reads by identity.
	private static func probePath(of draw: Draw, steps: [(holder: String, edge: Edge)]) -> ProbePath {
		var statements = ["let n0 = \(draw.typePrefix)Root()"]
		for (index, step) in steps.enumerated() {
			statements.append("let n\(index + 1) = n\(index)\(step.edge.form.step(of: step.edge.label))")
		}
		statements.append("guard let read = n\(steps.count).\(draw.receiveLabel) else { return \"nil\" }")
		// Every `Hub`'s `tray` on the path is a candidate, compared by identity.
		for (index, step) in steps.enumerated() where step.holder == "Hub" {
			statements.append("if read === n\(index).tray { return \"n\(index).tray\" }")
		}
		statements.append("return \"other\"")
		// The nearest `Hub` above: `nil` where the path leaves it through `tray`, or through the builder `Widget` receives.
		let expected = if let nearest = steps.indices.last(where: { steps[$0].holder == "Hub" }), steps[nearest].edge.label == "lateShelfBuilder" || steps[nearest].edge.label == "earlyShelfBuilder" && !draw.buildsWidget {
			"n\(nearest).tray"
		} else {
			"nil"
		}
		return ProbePath(
			name: (["Root"] + steps.map(\.edge.label)).joined(separator: " "),
			expression: "{ () -> String in " + statements.joined(separator: "; ") + " }()",
			expected: expected,
		)
	}

	private enum Member {
		case edge(Edge)
		case receive(attribute: String, label: String, type: String)

		var label: String {
			switch self {
			case let .edge(edge):
				edge.label
			case let .receive(_, label, _):
				label
			}
		}

		/// The member's type, with `prefix` before each of the graph's types.
		func type(prefix: String) -> String {
			switch self {
			case let .edge(edge):
				edge.form.spelling(of: prefix + edge.type)
			case let .receive(_, _, type):
				type
			}
		}

		var attribute: String {
			switch self {
			case .edge:
				"@Instantiated"
			case let .receive(attribute, _, _):
				attribute
			}
		}
	}

	private static func declaration(of type: String, prefix: String, macro: String, members: [Member]) -> String {
		let parameters = members.map { "\($0.label): \($0.type(prefix: prefix))" }.joined(separator: ", ")
		var lines = [macro, "public final class \(prefix)\(type): Instantiable {", "    public init(\(parameters)) {"]
		lines += members.map { "        self.\($0.label) = \($0.label)" }
		lines += ["    }", ""]
		lines += members.map { "    \($0.attribute) public let \($0.label): \($0.type(prefix: prefix))" }
		lines += ["}", ""]
		return lines.joined(separator: "\n")
	}
}

/// The judge of a graph of `GraphFuzzerReceiveBeneathBuildingStatementDraw`: the tool generates the module as Bazel does
/// (`.moduleInfo`), and every `Gadget`'s receive a probe reads holds what the draw says it reads. The probes of every
/// graph the tool accepts are compared in one batch (`DifferentialValueOracle.compare(graphs:)`), each a pair of the
/// probe and the `String` the draw says it reads, so that a batch costs one compile of the module and one link.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerReceiveBeneathBuildingStatementOracle {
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
	static func isAccepted(_ draw: GraphFuzzerReceiveBeneathBuildingStatementDraw.Draw) async throws -> Bool {
		try await generation(of: draw).isAccepted
	}

	/// Judges each of `draws`' graphs, in the order of `draws`. Where compile verification is disabled, a graph the tool
	/// accepts is `.valuesNotJudged`.
	static func outcomes(of draws: [GraphFuzzerReceiveBeneathBuildingStatementDraw.Draw]) async throws -> [Outcome] {
		let generations = try await GraphFuzzerOracle.valuesInOrder(of: draws, concurrent: ProcessInfo.processInfo.activeProcessorCount) { draw in
			try await generation(of: draw)
		}
		var graphs = [DifferentialValueGraph]()
		var probePathsOfGraphs = [[GraphFuzzerReceiveBeneathBuildingStatementDraw.ProbePath]]()
		for (draw, generation) in zip(draws, generations) {
			guard case let .accepted(path) = generation else { continue }
			let probePaths = GraphFuzzerReceiveBeneathBuildingStatementDraw.probePaths(of: draw)
			graphs.append(DifferentialValueGraph(
				name: "receive beneath a building statement seed \(draw.seed)",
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

	private static func generation(of draw: GraphFuzzerReceiveBeneathBuildingStatementDraw.Draw) async throws -> Generation {
		let modules = GraphFuzzerReceiveBeneathBuildingStatementDraw.modules(of: draw)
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
	private static func outcome(of result: Result<DifferentialValueComparison, DifferentialValueOracleError>, probePaths: [GraphFuzzerReceiveBeneathBuildingStatementDraw.ProbePath]) throws -> Outcome {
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
