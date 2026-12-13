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

/// The "root builders sharing one loop function" draw: a production root, `Root`, holding builders of one or more copies
/// of one loop. In copy `n`, `T5xn` forwards `t3` and builds `T4xn` and `T6xn`; `T4xn` reads `t3` again through the rename
/// `t3Alias` and receives `t6Builder` only if available; `T6xn` forwards `t5`, reads `t3Alias` only if available and
/// receives `t4Builder`, which closes the loop. `Root` holds one to three builders of each copy's `T5xn`; where two or more
/// do, their bodies share one function, whose read of `t3Alias` from inside `T6xn` resolves otherwise at the loop sibling
/// `T4xn`. The root's first layout is refused there, and the root is laid out again, nested. The line before that retry
/// refused every such root; 2.4.5 generates it. `Root`'s builders are declared in a drawn order, and the copies are in
/// `Root.swift` or each in a file of its own.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is its own
/// (`GraphFuzzerSharedLoopFunctionOracle`): the root compiles, and every route through each copy's loop reads the `t3` it
/// should.
enum GraphFuzzerSharedLoopFunctionDraw {
	/// "ShareLop" in ASCII.
	static let randomSeedMask: UInt64 = 0x53686172654C6F70

	/// One builder `Root` holds: of copy `copy`'s `T5x<copy>`, labeled `t<kind>Builder<copy>`.
	struct Builder: Equatable {
		let kind: Int
		let copy: Int

		var label: String {
			"t\(kind)Builder\(copy)"
		}
	}

	struct Draw: Equatable {
		let seed: UInt64
		/// How many copies of the loop the graph declares.
		let copyCount: Int
		/// `Root`'s builders, in declaration order.
		let builders: [Builder]
		/// Whether each copy is in a file of its own, `Copy<n>.swift`, rather than in `Root.swift`.
		let declaresEachCopyInItsOwnFile: Bool

		/// The builders of copy `copy`, in declaration order.
		func builders(ofCopy copy: Int) -> [Builder] {
			builders.filter { $0.copy == copy }
		}

		/// Whether two or more of `Root`'s builders build one copy's `T5x<n>`, so that their bodies share one function.
		var sharesALoopFunction: Bool {
			(builderCounts.max() ?? 0) > 1
		}

		/// How many of `Root`'s builders build each copy's `T5x<n>`, copy 1 first.
		var builderCounts: [Int] {
			(1...copyCount).map { builders(ofCopy: $0).count }
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let copyCount = random.integer(in: 1...3)
		var builders = [Builder]()
		for copy in 1...copyCount {
			// One copy in six is built by one builder alone, which shares no function.
			let builderCount = random.integer(in: 0...5) == 0 ? 1 : random.integer(in: 2...3)
			builders += [1, 5, 7].prefix(builderCount).map { Builder(kind: $0, copy: copy) }
		}
		// Fisher–Yates, from the draw's own stream.
		for index in builders.indices.reversed() where index > 0 {
			builders.swapAt(index, random.integer(in: 0...index))
		}
		return Draw(seed: seed, copyCount: copyCount, builders: builders, declaresEachCopyInItsOwnFile: random.percentChance(40))
	}

	/// The graph's files, by file name.
	static func files(of draw: Draw) -> [String: String] {
		let parameters = draw.builders.map { "\($0.label): Instantiator<T5x\($0.copy)>" }.joined(separator: ", ")
		let assignments = draw.builders.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")
		let properties = draw.builders.map { "    @Instantiated public let \($0.label): Instantiator<T5x\($0.copy)>" }
		let root = (["@Instantiable(isRoot: true)", "public final class Root: Instantiable {", "    public init(\(parameters)) { \(assignments) }"] + properties + ["}", ""]).joined(separator: "\n")
		let copies = (1...draw.copyCount).map(copy(_:))
		if draw.declaresEachCopyInItsOwnFile {
			var files = ["Root.swift": root]
			for (index, copy) in copies.enumerated() {
				files["Copy\(index + 1).swift"] = copy
			}
			return files
		} else {
			return ["Root.swift": ([root] + copies).joined(separator: "\n")]
		}
	}

	/// For each copy `Root` builds, a probe of four routes through its loop from each of `Root`'s builders of it, in their
	/// declaration order: a `t` for each route whose `t3Alias` is the `t3` it should be, an `f` for each other, and a space
	/// between builders.
	static func probes(of draw: Draw) -> [DifferentialValueProbe] {
		(1...draw.copyCount).map { copy in
			let builders = draw.builders(ofCopy: copy)
			let routes = builders.map { builder in
				"{ () -> String in let t5 = root.\(builder.label).instantiate(forwarded); let t4 = t5.t4Builder.instantiate(other); let t6 = t4.t6Builder?.instantiate(nil); let mate = t6?.t4Builder.instantiate(other); return [t4.t3Alias === other, t6?.t3Alias === forwarded, t5.t6Builder.instantiate(nil).t3Alias === forwarded, mate?.t6Builder?.instantiate(t5).t3Alias === forwarded].map { $0 ? \"t\" : \"f\" }.joined() }()"
			}
			return DifferentialValueProbe(
				name: "copy \(copy)",
				expression: "{ () -> String in let root = Root(); let forwarded = T3x\(copy)(); let other = T3x\(copy)(); return [\(routes.joined(separator: ", "))].joined(separator: \" \") }()",
			)
		}
	}

	private static func copy(_ index: Int) -> String {
		"""
		@Instantiable
		public final class T3x\(index): Instantiable {
		    public init() {}
		}

		@Instantiable
		public final class T5x\(index): Instantiable {
		    public init(t3: T3x\(index), t4Builder: Instantiator<T4x\(index)>, t6Builder: Instantiator<T6x\(index)>, t5: T4x\(index)?) { self.t3 = t3; self.t4Builder = t4Builder; self.t6Builder = t6Builder; self.t5 = t5 }
		    @Received(onlyIfAvailable: true) public let t5: T4x\(index)?
		    @Forwarded public let t3: T3x\(index)
		    @Instantiated public let t4Builder: Instantiator<T4x\(index)>
		    @Instantiated public let t6Builder: Instantiator<T6x\(index)>
		}

		@Instantiable
		public final class T4x\(index): Instantiable {
		    public init(t3: T3x\(index), t3Alias: T3x\(index), t6Builder: Instantiator<T6x\(index)>?) { self.t3 = t3; self.t3Alias = t3Alias; self.t6Builder = t6Builder }
		    @Received(fulfilledByDependencyNamed: "t3", ofType: T3x\(index).self) public let t3Alias: T3x\(index)
		    @Forwarded public let t3: T3x\(index)
		    @Received(onlyIfAvailable: true) public let t6Builder: Instantiator<T6x\(index)>?
		}

		@Instantiable
		public final class T6x\(index): Instantiable {
		    public init(t5: T5x\(index)?, t3Builder: Instantiator<T3x\(index)>, t3Alias: T3x\(index)?, t4Builder: Instantiator<T4x\(index)>) { self.t5 = t5; self.t3Builder = t3Builder; self.t3Alias = t3Alias; self.t4Builder = t4Builder }
		    @Forwarded public let t5: T5x\(index)?
		    @Instantiated public let t3Builder: Instantiator<T3x\(index)>
		    @Received(fulfilledByDependencyNamed: "t3", ofType: T3x\(index).self, onlyIfAvailable: true) public let t3Alias: T3x\(index)?
		    @Received public let t4Builder: Instantiator<T4x\(index)>
		}

		"""
	}
}

/// The judge of a graph of `GraphFuzzerSharedLoopFunctionDraw`: the tool generates the graph, the graph compiles with its
/// generated code, and every route a probe takes reads the `t3` it should. The probes of every graph the tool accepts are
/// compared in one batch (`DifferentialValueOracle.compare(graphs:)`), each a pair of the probe and the `String` every
/// route reading the right `t3` gives, so that a batch costs one compile of the module and one link.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerSharedLoopFunctionOracle {
	/// How a graph fared: accepted and judged sound, accepted and not judged, or the first way it failed.
	enum Outcome: Equatable {
		case passed
		/// Accepted and generated, but nothing compiled, so no value was judged: compile verification is off.
		case acceptedNotCompiled
		case rejected(causeLine: String)
		case generatedCodeDoesNotCompile(causeLine: String)
		case probesDoNotRun(causeLine: String)
		case readsOtherValues(causeLine: String)

		var isAccepted: Bool {
			switch self {
			case .rejected:
				false
			case .passed, .acceptedNotCompiled, .generatedCodeDoesNotCompile, .probesDoNotRun, .readsOtherValues:
				true
			}
		}
	}

	/// Whether the tool accepts `draw`'s graph, without compiling anything.
	static func isAccepted(_ draw: GraphFuzzerSharedLoopFunctionDraw.Draw) async throws -> Bool {
		try await generation(of: draw, editingGeneratedCode: { $0 }).isAccepted
	}

	/// Judges each of `draws`' graphs, in the order of `draws`. Where compile verification is disabled, a graph the tool
	/// accepts is `.acceptedNotCompiled`, never `.passed`. `editingGeneratedCode` rewrites each generated file before it is
	/// compiled, so that a test can show the value check firing on code that reads another value.
	static func outcomes(of draws: [GraphFuzzerSharedLoopFunctionDraw.Draw], editingGeneratedCode: @escaping @Sendable (String) -> String = { $0 }) async throws -> [Outcome] {
		let generations = try await GraphFuzzerOracle.valuesInOrder(of: draws, concurrent: ProcessInfo.processInfo.activeProcessorCount) { draw in
			try await generation(of: draw, editingGeneratedCode: editingGeneratedCode)
		}
		var graphs = [DifferentialValueGraph]()
		for (draw, generation) in zip(draws, generations) {
			guard case let .accepted(path) = generation else { continue }
			graphs.append(DifferentialValueGraph(
				name: "shared loop function seed \(draw.seed)",
				path: path,
				probePairs: zip(1...draw.copyCount, GraphFuzzerSharedLoopFunctionDraw.probes(of: draw)).map { copy, probe in
					DifferentialValueProbePair(name: probe.name, featureExpression: probe.expression, knownRightExpression: "\"\(expectedRoutes(ofCopy: copy, of: draw))\"")
				},
			))
		}
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		let comparisons = try await DifferentialValueOracle.compare(graphs: graphs, filesToDelete: &filesToDelete)
		var judgedResults = (comparisons ?? []).makeIterator()
		return try generations.map { generation in
			switch generation {
			case let .rejected(causeLine):
				return .rejected(causeLine: causeLine)
			case .accepted:
				// The comparator returns no comparison where compile verification is off.
				guard let judged = judgedResults.next() else { return .acceptedNotCompiled }
				return try outcome(of: judged.result)
			}
		}
	}

	/// What a copy's probe gives where every route reads the `t3` it should: `tttt` for each of `Root`'s builders of it.
	static func expectedRoutes(ofCopy copy: Int, of draw: GraphFuzzerSharedLoopFunctionDraw.Draw) -> String {
		draw.builders(ofCopy: copy).map { _ in "tttt" }.joined(separator: " ")
	}

	/// What the tool made of one graph: the error it reported, or the path of the graph and the code it generated.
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

	private static func generation(of draw: GraphFuzzerSharedLoopFunctionDraw.Draw, editingGeneratedCode: (String) -> String) async throws -> Generation {
		let fixtureFiles = GraphFuzzerSharedLoopFunctionDraw.files(of: draw)
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		do {
			// The comparator compiles the graph with its generated code, so the tool's own compile check would only repeat it.
			let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			return .accepted(DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: (output.generatedFiles ?? [:]).mapValues(editingGeneratedCode)))
		} catch let error as SafeDIToolTestError {
			return .rejected(causeLine: causeLine(of: "\(error.underlyingError)"))
		}
	}

	/// The outcome of one graph's comparison, whose pairs are each copy's probe beside what every right route gives.
	private static func outcome(of result: Result<DifferentialValueComparison, DifferentialValueOracleError>) throws -> Outcome {
		switch result {
		case let .success(comparison):
			guard let difference = comparison.differences.first else { return .passed }
			return .readsOtherValues(causeLine: "\(difference.probe): reads \(difference.feature) where every route reads the right t3: \(difference.knownRight)")
		case let .failure(error):
			switch error.stage {
			case .compilingModule:
				return .generatedCodeDoesNotCompile(causeLine: causeLine(of: firstErrorLine(of: error.description)))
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
