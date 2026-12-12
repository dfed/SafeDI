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

/// The "hole on two cycles" draw: a public mock's hole built on two cycles through one type. `Feed` declares `Host`, whose
/// `hole: any HoleProtocol` no declaration fulfills, and a tangle of cycles: `Entry` builds `CycleA1`, which builds the
/// rest of cycle A, whose last member closes on `Entry`; cycle B leaves the shared type (`Entry` or a member of cycle A),
/// runs through its members and closes on the shared type again. Each closing edge is an `Instantiator` or a
/// `SendableInstantiator`, every other edge an `Instantiator`. `Host` is held by value by a member of either cycle, by both,
/// and now and then by `Root` too; one graph in six draws cycle A alone. `App`'s `Root`, `generateMock: .public`, builds
/// `Entry`, so its mock takes a builder of the hole for each family its places are built in. Three graphs in ten add
/// `Shell`, a module in another package that fills the hole (`HoleFill`) and whose `Consumer` mock calls `Root`'s public
/// mock with the fill.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is its own
/// (`GraphFuzzerHoleOnTwoCyclesOracle`): the corpus oracles that draw a public mock graph's known-right path again from its
/// seed would draw the public mock corpus's graph instead.
enum GraphFuzzerHoleOnTwoCyclesDraw {
	static let randomSeedMask: UInt64 = 0x686F6C6554776F43

	/// How a property holds the type it builds.
	enum Form: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator

		func spelling(of type: String) -> String {
			switch self {
			case .value:
				type
			case .instantiator:
				"Instantiator<\(type)>"
			case .sendableInstantiator:
				"SendableInstantiator<\(type)>"
			}
		}
	}

	/// The family of a builder a public mock takes for its places of a hole type: plain code, or a `@Sendable` function.
	enum Family: CaseIterable, Equatable {
		case plain
		case sendable

		/// The label `Root`'s mock takes this family's builder under.
		var builderLabel: String {
			switch self {
			case .plain:
				"holeProtocolBuilder"
			case .sendable:
				"holeProtocolSendableBuilder"
			}
		}

		/// The name the marker this family's builder returns carries.
		var markerName: String {
			switch self {
			case .plain:
				"plain"
			case .sendable:
				"sendable"
			}
		}
	}

	/// An `@Instantiated` property of a drawn type.
	struct Edge: Equatable {
		let label: String
		let type: String
		let form: Form
		/// Whether the edge closes a cycle on a type the path to it already built.
		let closesCycle: Bool
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// The members of cycle A, `CycleA1` first.
		let cycleA: [String]
		/// The members of cycle B, empty where the graph draws cycle A alone.
		let cycleB: [String]
		/// The type cycle B leaves and closes on: `Entry` or a member of cycle A.
		let sharedType: String
		let closesCycleASendably: Bool
		let closesCycleBSendably: Bool
		/// The types that hold `host: Host`, `Root` among them where it does.
		let hostHolders: [String]
		let fillsHoleInConsumer: Bool

		/// Each type's properties, in declaration order, `Root` and `Host` included.
		var edgesByType: [String: [Edge]] {
			var edges = [String: [Edge]]()
			edges["Root"] = [Edge(label: "entry", type: "Entry", form: .value, closesCycle: false)]
			edges["Entry"] = [Edge(label: "cycleA1Builder", type: "CycleA1", form: .instantiator, closesCycle: false)]
			for (index, member) in cycleA.enumerated() {
				edges[member] = if index + 1 < cycleA.count {
					[Edge(label: "\(Self.label(of: cycleA[index + 1]))Builder", type: cycleA[index + 1], form: .instantiator, closesCycle: false)]
				} else {
					[Edge(label: "entryBuilder", type: "Entry", form: closesCycleASendably ? .sendableInstantiator : .instantiator, closesCycle: true)]
				}
			}
			if let firstOfCycleB = cycleB.first {
				edges[sharedType, default: []].append(Edge(label: "\(Self.label(of: firstOfCycleB))Builder", type: firstOfCycleB, form: .instantiator, closesCycle: false))
			}
			for (index, member) in cycleB.enumerated() {
				edges[member] = if index + 1 < cycleB.count {
					[Edge(label: "\(Self.label(of: cycleB[index + 1]))Builder", type: cycleB[index + 1], form: .instantiator, closesCycle: false)]
				} else {
					[Edge(label: "\(Self.label(of: sharedType))Builder", type: sharedType, form: closesCycleBSendably ? .sendableInstantiator : .instantiator, closesCycle: true)]
				}
			}
			for holder in hostHolders {
				edges[holder, default: []].append(Edge(label: "host", type: "Host", form: .value, closesCycle: false))
			}
			return edges
		}

		/// Whether a closing edge is a `SendableInstantiator`, which makes the function of every type it encloses `@Sendable`.
		var closesSomeCycleSendably: Bool {
			closesCycleASendably || (!cycleB.isEmpty && closesCycleBSendably)
		}

		/// The family of a place of the hole along a path from `Root`: `Root`'s own `Host` is built in plain code, and every
		/// other is built inside `Entry`'s function, which is `@Sendable` once any closing edge is a `SendableInstantiator`,
		/// since each closing edge calls a function `Entry`'s encloses.
		func family(ofHostHeldBy holderPath: [String]) -> Family {
			holderPath == ["Root"] || !closesSomeCycleSendably ? .plain : .sendable
		}

		/// The families of the builders `Root`'s mock takes: one for each family a place of the hole is built in.
		var builderFamilies: [Family] {
			let families = Set(hostHolders.map { family(ofHostHeldBy: $0 == "Root" ? ["Root"] : ["Root", "Entry", $0]) })
			return Family.allCases.filter(families.contains)
		}

		/// Whether this is the shape of the C-75 fixture `holeBuiltOnTwoCyclesThroughOneType`: two one-member cycles through
		/// `Entry`, the first closed by a `SendableInstantiator`, the second by an `Instantiator`, whose member holds `Host`.
		var isHoleBuiltOnTwoCyclesThroughOneType: Bool {
			cycleA.count == 1 && cycleB.count == 1 && sharedType == "Entry" && closesCycleASendably && !closesCycleBSendably && hostHolders == cycleB && !fillsHoleInConsumer
		}

		private static func label(of type: String) -> String {
			type.prefix(1).lowercased() + type.dropFirst()
		}
	}

	/// A read of one `Host`'s hole: the probe's name, the expression after the mock's call, and the family its place is in.
	struct ProbePath: Equatable {
		let name: String
		let expressionAfterMock: String
		let family: Family
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let cycleA = (1...random.integer(in: 1...2)).map { "CycleA\($0)" }
		let cycleBLength = random.integer(in: 0...5) == 0 ? 0 : random.integer(in: 1...2)
		let cycleB = cycleBLength == 0 ? [] : (1...cycleBLength).map { "CycleB\($0)" }
		let sharedType = random.element(of: ["Entry", "Entry"] + cycleA)
		let closesCycleASendably = random.percentChance(60)
		let closesCycleBSendably = random.percentChance(40)
		// Each cycle's members hold `Host` now and then; at least one does.
		var cycleHolders = [String]()
		for member in cycleA + cycleB where random.percentChance(35) {
			cycleHolders.append(member)
		}
		if cycleHolders.isEmpty {
			cycleHolders.append(random.element(of: cycleA + cycleB))
		}
		let rootHoldsHost = random.percentChance(35)
		let fillsHoleInConsumer = random.percentChance(30)
		return Draw(
			seed: seed,
			cycleA: cycleA,
			cycleB: cycleB,
			sharedType: cycleB.isEmpty ? "Entry" : sharedType,
			closesCycleASendably: closesCycleASendably,
			closesCycleBSendably: !cycleB.isEmpty && closesCycleBSendably,
			hostHolders: (rootHoldsHost ? ["Root"] : []) + cycleHolders.sorted(),
			fillsHoleInConsumer: fillsHoleInConsumer,
		)
	}

	/// The modules of `draw`, in dependency order.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let edgesByType = draw.edgesByType
		let feedTypes = ["Entry"] + draw.cycleA + draw.cycleB + ["Host"]
		var feed = """
		import SafeDI

		public protocol HoleProtocol: Sendable {}

		public struct HoleMarker: HoleProtocol {
		    public init(_ name: String) {
		        self.name = name
		    }

		    public let name: String
		}

		"""
		for type in feedTypes {
			let edges = type == "Host" ? [Edge(label: "hole", type: "any HoleProtocol", form: .value, closesCycle: false)] : edgesByType[type] ?? []
			feed += "\n" + declaration(of: type, edges: edges, macro: "@Instantiable")
		}
		var modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": feed]),
			ModuleFixture(
				name: "App",
				packageName: "apppkg",
				swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + declaration(of: "Root", edges: edgesByType["Root"] ?? [], macro: "@Instantiable(generateMock: .public)")],
				dependencies: ["Feed"],
			),
		]
		if draw.fillsHoleInConsumer {
			let fill = """
			import Feed
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [HoleProtocol.self])
			public struct HoleFill: HoleProtocol, Instantiable {
			    public init() {}

			    public let name = "fill"
			}

			"""
			let consumer = "import App\nimport Feed\nimport SafeDI\n\n" + declaration(of: "Consumer", edges: [Edge(label: "root", type: "Root", form: .value, closesCycle: false)], macro: "@Instantiable(generateMock: true)")
			modules.append(ModuleFixture(
				name: "Shell",
				packageName: "shellpkg",
				swiftFileContentByFilePath: ["Consumer.swift": consumer, "HoleFill.swift": fill],
				dependencies: ["App", "Feed"],
			))
		}
		return modules
	}

	/// The reads of a `Host`'s hole along the paths from `Root` that go round the cycles at most twice in all: the `limit`
	/// shortest, in depth-first order among paths of one length.
	static func probePaths(of draw: Draw, limit: Int = 12) -> [ProbePath] {
		let edgesByType = draw.edgesByType
		var paths = [ProbePath]()
		func visit(_ type: String, expression: String, typePath: [String], lapCount: Int) {
			for edge in edgesByType[type] ?? [] {
				let step = switch edge.form {
				case .value:
					".\(edge.label)"
				case .instantiator, .sendableInstantiator:
					".\(edge.label).instantiate()"
				}
				if edge.type == "Host" {
					paths.append(ProbePath(
						name: (typePath + ["Host"]).joined(separator: " "),
						expressionAfterMock: expression + step + ".hole",
						family: draw.family(ofHostHeldBy: typePath),
					))
				} else if !edge.closesCycle || lapCount < 2 {
					visit(edge.type, expression: expression + step, typePath: typePath + [edge.type], lapCount: lapCount + (edge.closesCycle ? 1 : 0))
				}
			}
		}
		visit("Root", expression: "", typePath: ["Root"], lapCount: 0)
		let lengths = paths.map { $0.name.count(where: { $0 == " " }) }
		return Array(paths.indices.sorted { (lengths[$0], $0) < (lengths[$1], $1) }.prefix(limit).sorted().map { paths[$0] })
	}

	private static func declaration(of type: String, edges: [Edge], macro: String) -> String {
		let parameters = edges.map { "\($0.label): \($0.form.spelling(of: $0.type))" }.joined(separator: ", ")
		var lines = [macro, "public final class \(type): Instantiable {", "    public init(\(parameters)) {"]
		lines += edges.map { "        self.\($0.label) = \($0.label)" }
		lines += ["    }", ""]
		lines += edges.map { "    @Instantiated public let \($0.label): \($0.form.spelling(of: $0.type))" }
		lines += ["}", ""]
		return lines.joined(separator: "\n")
	}
}

/// The judge of a graph of `GraphFuzzerHoleOnTwoCyclesDraw`: the tool generates every module as Bazel does
/// (`.moduleInfo`), each module compiles with its generated code, `Root`'s mock takes a builder for exactly the families
/// its places are built in, and every hole a probe reads is the one the builder of its place's family returns – or, where
/// `Shell` fills the hole, `HoleFill`.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerHoleOnTwoCyclesOracle {
	/// How a graph fared: accepted and judged sound, or the first way it failed.
	enum Outcome: Equatable {
		case passed
		case rejected(causeLine: String)
		case generatedCodeDoesNotCompile(causeLine: String)
		case mockTakesOtherBuilders(causeLine: String)
		case probesDoNotRun(causeLine: String)
		case mockBuildsOtherValues(causeLine: String)

		var isAccepted: Bool {
			switch self {
			case .rejected:
				false
			case .passed, .generatedCodeDoesNotCompile, .mockTakesOtherBuilders, .probesDoNotRun, .mockBuildsOtherValues:
				true
			}
		}
	}

	/// Whether the tool accepts `draw`'s graph, without compiling anything.
	static func isAccepted(_ draw: GraphFuzzerHoleOnTwoCyclesDraw.Draw) async throws -> Bool {
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		do {
			_ = try await executeSafeDIToolMultiModuleTest(modules: GraphFuzzerHoleOnTwoCyclesDraw.modules(of: draw), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			return true
		} catch is SafeDIToolMultiModuleTestError {
			return false
		}
	}

	/// Judges `draw`'s graph. Where compile verification is disabled, only acceptance is judged.
	static func outcome(of draw: GraphFuzzerHoleOnTwoCyclesDraw.Draw) async throws -> Outcome {
		let modules = GraphFuzzerHoleOnTwoCyclesDraw.modules(of: draw)
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		let output: MultiModuleTestOutput
		do {
			output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: compileVerificationIsEnabled ? .returningOutcomeOnly : .skipped, filesToDelete: &filesToDelete)
		} catch let error as SafeDIToolMultiModuleTestError {
			return .rejected(causeLine: causeLine(of: error.description))
		}
		if let failure = output.compilation?.failure {
			return .generatedCodeDoesNotCompile(causeLine: "\(failure.moduleName): " + causeLine(of: firstErrorLine(of: failure.result.stdout + "\n" + failure.result.stderr)))
		}
		let rootMock = output.modules["App"]?.generatedFiles.values.joined(separator: "\n") ?? ""
		let takenFamilies = GraphFuzzerHoleOnTwoCyclesDraw.Family.allCases.filter { rootMock.contains("\($0.builderLabel): @escaping") }
		guard takenFamilies == draw.builderFamilies else {
			return .mockTakesOtherBuilders(causeLine: "Root.mock takes the builders of \(takenFamilies), where its places are built in \(draw.builderFamilies)")
		}
		let probePaths = GraphFuzzerHoleOnTwoCyclesDraw.probePaths(of: draw)
		let mockCall = if draw.fillsHoleInConsumer {
			"Consumer.mock().root"
		} else {
			"Root.mock(" + takenFamilies.map { "\($0.builderLabel): { HoleMarker(\"\($0.markerName)\") }" }.joined(separator: ", ") + ")"
		}
		let description: String?
		do {
			description = try await DifferentialValueOracle.describe(
				DifferentialValuePath(output: output, modules: modules),
				probes: probePaths.map { DifferentialValueProbe(name: $0.name, expression: mockCall + $0.expressionAfterMock) },
				filesToDelete: &filesToDelete,
			)
		} catch let error as DifferentialValueOracleError {
			return .probesDoNotRun(causeLine: causeLine(of: firstErrorLine(of: error.description)))
		}
		// Nothing is described where compile verification is off.
		guard let description else { return .passed }
		let expectedDescription = probePaths.map { path in
			let value = draw.fillsHoleInConsumer ? "HoleFill\n  name: String \"fill\"" : "HoleMarker\n  name: String \"\(path.family.markerName)\""
			return "probe \(path.name)\n\(value)\n"
		}.joined()
		guard description == expectedDescription else {
			return .mockBuildsOtherValues(causeLine: "Expected:\n\(expectedDescription)Described:\n\(description)")
		}
		return .passed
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
