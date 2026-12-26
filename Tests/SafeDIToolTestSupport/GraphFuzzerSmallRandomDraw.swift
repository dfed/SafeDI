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

/// The "small random" draw: a small graph of public classes beneath `Two`, a `generateMock: .public` root, that build one
/// another through instantiators, so cycles through `Two` and through each other are common, with one or two hole types.
/// `Two` and two to four more types, `A` to `D`, each draw one to three properties: a place of a hole type (`Engine`, or
/// one graph in five `Engine` and `Fuel`, plain classes that are not `@Instantiable`), one roll in five on a type other
/// than `Two`; an `Instantiator` of any type of the graph, `Two` and the type itself included; or, one roll in ten, a type
/// declared after it, by value. A property whose label (the type's name, lowercased) the type already holds is dropped, and
/// the last type holds a place of a hole where no type before it does. `Two`'s mock takes a builder of each hole type.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it, and draws no shape for any
/// one cause. Its judge is its own (`GraphFuzzerSmallRandomOracle`).
///
/// Cost: the ordinary suite draws 200 seeds and judges 16 of them (`SafeDIToolGraphFuzzerSmallRandomDrawTests`), with its
/// other tests about 55 s of processor time in a debug build.
enum GraphFuzzerSmallRandomDraw {
	static let randomSeedMask: UInt64 = 0x736D616C6C526E64

	/// How a property holds what it builds.
	enum Form: Equatable {
		/// A place of a hole type, which nothing in the module builds.
		case hole
		case instantiator
		case value

		/// The letter the spec spells the form with.
		var specLetter: String {
			switch self {
			case .hole:
				"H"
			case .instantiator:
				"I"
			case .value:
				"V"
			}
		}
	}

	/// An `@Instantiated` property of a drawn type.
	struct Edge: Equatable {
		let label: String
		let type: String
		let form: Form

		var spelledType: String {
			switch form {
			case .hole, .value:
				type
			case .instantiator:
				"Instantiator<\(type)>"
			}
		}
	}

	/// A drawn type and its properties, in declaration order.
	struct DrawnType: Equatable {
		let name: String
		let edges: [Edge]
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// `A` to `D` in order, then `Two`.
		let types: [DrawnType]

		/// The hole types the graph holds a place of, in the order of their first place.
		var holeTypes: [String] {
			var holeTypes = [String]()
			for type in types {
				for edge in type.edges where edge.form == .hole && !holeTypes.contains(edge.type) {
					holeTypes.append(edge.type)
				}
			}
			return holeTypes
		}

		/// The hole types of the places `Two`'s tree builds, in the order of `holeTypes`: a type that only types `Two` never
		/// builds hold places of takes no builder.
		var holeTypesTwoBuilds: [String] {
			var reached = [GraphFuzzerSmallRandomDraw.rootName]
			var index = 0
			while index < reached.count {
				for edge in edges(of: reached[index]) where edge.form != .hole && !reached.contains(edge.type) {
					reached.append(edge.type)
				}
				index += 1
			}
			let builtHoleTypes = Set(reached.flatMap { edges(of: $0).filter { $0.form == .hole }.map(\.type) })
			return holeTypes.filter(builtHoleTypes.contains)
		}

		/// The graph in one line per type, `Two` last: `A: two=I:Two, engine=H:Engine`.
		var spec: String {
			types.map { type in
				(type.name == GraphFuzzerSmallRandomDraw.rootName ? "root " : "") + type.name + ": " + type.edges.map { "\($0.label)=\($0.form.specLetter):\($0.type)" }.joined(separator: ", ")
			}.joined(separator: "\n")
		}

		func edges(of typeName: String) -> [Edge] {
			types.first { $0.name == typeName }?.edges ?? []
		}
	}

	/// A read of one place of a hole: the probe's name, the expression after the mock's call, and the hole type.
	struct ProbePath: Equatable {
		let name: String
		let expressionAfterMock: String
		let holeType: String
	}

	static let rootName = "Two"

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let otherCount = random.integer(in: 2...4)
		let names = [rootName] + ["A", "B", "C", "D"].prefix(otherCount)
		let holes = random.percentChance(80) ? ["Engine"] : ["Engine", "Fuel"]
		var holePlaceCount = 0
		var types = [DrawnType]()
		for (index, name) in names.enumerated() {
			var edges = [Edge]()
			for _ in 0..<random.integer(in: 1...3) {
				let roll = random.integer(in: 0...99)
				let isLastWithoutHole = index == names.count - 1 && holePlaceCount == 0 && edges.isEmpty
				let edge: Edge?
				if (roll < 22 && name != rootName) || isLastWithoutHole {
					let hole = random.element(of: holes)
					edge = Edge(label: hole.lowercased(), type: hole, form: .hole)
				} else if roll < 90 {
					let type = random.element(of: names)
					edge = Edge(label: type.lowercased(), type: type, form: .instantiator)
				} else {
					let later = Array(names[(index + 1)...])
					edge = later.isEmpty ? nil : {
						let type = random.element(of: later)
						return Edge(label: type.lowercased(), type: type, form: .value)
					}()
				}
				guard let edge, !edges.contains(where: { $0.label == edge.label }) else { continue }
				edges.append(edge)
				if edge.form == .hole {
					holePlaceCount += 1
				}
			}
			types.append(DrawnType(name: name, edges: edges))
		}
		return Draw(seed: seed, types: Array(types.dropFirst()) + [types[0]])
	}

	/// The module of `draw`: every type in one file, the hole types first.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		var declarations = ["import SafeDI\n"]
		for hole in draw.holeTypes {
			declarations.append("public final class \(hole) {\n    public init() {}\n}\n")
		}
		for type in draw.types {
			let macro = type.name == rootName ? "@Instantiable(generateMock: .public)" : "@Instantiable"
			let parameters = type.edges.map { "\($0.label): \($0.spelledType)" }.joined(separator: ", ")
			var lines = [macro, "public final class \(type.name): Instantiable {", "    public init(\(parameters)) {"]
			lines += type.edges.map { "        self.\($0.label) = \($0.label)" }
			lines += ["    }", ""]
			lines += type.edges.map { "    @Instantiated let \($0.label): \($0.spelledType)" }
			lines += ["}", ""]
			declarations.append(lines.joined(separator: "\n"))
		}
		return [ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Graph.swift": declarations.joined(separator: "\n")])]
	}

	/// The reads of a place of a hole along the paths from `Two` that build each type at most twice: the `limit` shortest,
	/// in depth-first order among paths of one length.
	static func probePaths(of draw: Draw, limit: Int = 12) -> [ProbePath] {
		var paths = [ProbePath]()
		func visit(_ type: String, expression: String, typePath: [String]) {
			for edge in draw.edges(of: type) {
				switch edge.form {
				case .hole:
					paths.append(ProbePath(name: (typePath + [edge.label]).joined(separator: " "), expressionAfterMock: expression + ".\(edge.label)", holeType: edge.type))
				case .instantiator, .value:
					guard typePath.count(where: { $0 == edge.type }) < 2 else { continue }
					let step = edge.form == .value ? ".\(edge.label)" : ".\(edge.label).instantiate()"
					visit(edge.type, expression: expression + step, typePath: typePath + [edge.type])
				}
			}
		}
		visit(rootName, expression: "", typePath: [rootName])
		let lengths = paths.map { $0.name.count(where: { $0 == " " }) }
		return Array(paths.indices.sorted { (lengths[$0], $0) < (lengths[$1], $1) }.prefix(limit).sorted().map { paths[$0] })
	}
}

/// The judge of a graph of `GraphFuzzerSmallRandomDraw`: the tool generates the module as Bazel does (`.moduleInfo`), the
/// module compiles with its generated code, `Two`'s mock takes a builder of each hole type its tree holds a place of, and
/// every place of a hole a probe reads holds an instance of its hole type, described as one built directly is.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerSmallRandomOracle {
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
	static func isAccepted(_ draw: GraphFuzzerSmallRandomDraw.Draw) async throws -> Bool {
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		do {
			_ = try await executeSafeDIToolMultiModuleTest(modules: GraphFuzzerSmallRandomDraw.modules(of: draw), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			return true
		} catch is SafeDIToolMultiModuleTestError {
			return false
		}
	}

	/// Judges `draw`'s graph. Where compile verification is disabled, only acceptance is judged.
	static func outcome(of draw: GraphFuzzerSmallRandomDraw.Draw) async throws -> Outcome {
		let modules = GraphFuzzerSmallRandomDraw.modules(of: draw)
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		let output: MultiModuleTestOutput
		do {
			output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: compileVerificationIsEnabled ? .returningOutcomeOnly : .skipped, filesToDelete: &filesToDelete)
		} catch let error as SafeDIToolMultiModuleTestError {
			return .rejected(causeLine: GraphFuzzerHoleOnTwoCyclesOracle.causeLine(of: error.description))
		}
		if let failure = output.compilation?.failure {
			return .generatedCodeDoesNotCompile(causeLine: "\(failure.moduleName): " + GraphFuzzerHoleOnTwoCyclesOracle.causeLine(of: firstErrorLine(of: failure.result.stdout + "\n" + failure.result.stderr)))
		}
		let rootMock = output.modules["App"]?.generatedFiles.values.joined(separator: "\n") ?? ""
		let holeTypes = draw.holeTypesTwoBuilds
		let takenHoleTypes = draw.holeTypes.filter { rootMock.contains("\($0.lowercased())Builder: @escaping () -> \($0)") }
		guard takenHoleTypes == holeTypes else {
			return .mockTakesOtherBuilders(causeLine: "Two.mock takes builders of \(takenHoleTypes), where its graph holds places of \(holeTypes)")
		}
		let probePaths = GraphFuzzerSmallRandomDraw.probePaths(of: draw)
		// The mock takes its builders in the order of their labels.
		let mockCall = "Two.mock(" + holeTypes.sorted().map { "\($0.lowercased())Builder: { \($0)() }" }.joined(separator: ", ") + ")"
		// Each hole type built directly, which every read of a place of it must describe alike.
		let referenceProbes = holeTypes.map { DifferentialValueProbe(name: "built \($0)", expression: "\($0)()") }
		let description: String?
		do {
			description = try await DifferentialValueOracle.describe(
				DifferentialValuePath(output: output, modules: modules),
				probes: referenceProbes + probePaths.map { DifferentialValueProbe(name: $0.name, expression: mockCall + $0.expressionAfterMock) },
				filesToDelete: &filesToDelete,
			)
		} catch let error as DifferentialValueOracleError {
			return .probesDoNotRun(causeLine: GraphFuzzerHoleOnTwoCyclesOracle.causeLine(of: firstErrorLine(of: error.description)))
		}
		// Nothing is described where compile verification is off.
		guard let description else { return .passed }
		let bodies = sectionBodies(of: description)
		let referenceBodyByHoleType = Dictionary(uniqueKeysWithValues: zip(holeTypes, bodies))
		let expectedBodies = holeTypes.compactMap { referenceBodyByHoleType[$0] } + probePaths.compactMap { referenceBodyByHoleType[$0.holeType] }
		guard bodies == expectedBodies else {
			return .mockBuildsOtherValues(causeLine: "Expected:\n\(expectedBodies.joined(separator: "\n"))\nDescribed:\n\(description)")
		}
		return .passed
	}

	/// The lines beneath each `probe <name>` heading of `description`, in order.
	private static func sectionBodies(of description: String) -> [String] {
		var bodies = [String]()
		for line in description.split(separator: "\n") {
			if line.hasPrefix("probe ") {
				bodies.append("")
			} else if !bodies.isEmpty, !line.hasPrefix("creation order: "), !line.hasPrefix("retained holding ") {
				bodies[bodies.count - 1] += line + "\n"
			}
		}
		return bodies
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
