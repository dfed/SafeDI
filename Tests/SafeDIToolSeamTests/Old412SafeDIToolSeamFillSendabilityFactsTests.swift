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

/// The per-type facts' column of whether each fill of a seam call builds in a `@Sendable` function
/// (`TypeFactsFill.buildsInSendableFunction`), against what the tree decides (`ScopeGenerator.buildsInSendableFunction(ofFill:)`):
/// `Top`, a seam of `Feature`, passes up the places `first` of `SubA` and `second` of `SubB`, which `Host`, a seam of
/// `Middle`, fills; `DefaultFirst`, `first`'s fill, builds `SubB` again, which passes the enclosing fill of `second` on.
struct Old412SafeDIToolSeamFillSendabilityFactsTests: ~Copyable {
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
	mutating func typeFacts_foldsNodeSendabilityInWorkLinearInChain_whenEachMadeSendableBuilderClosesCycleOnTheOneAbove() async throws {
		// `Link0` to `Link<n-1>` build each other in a chain of plain `Instantiator`s, each closing a cycle on the one above,
		// and the last builds `Tail` in a `SendableInstantiator`, whose cycle on the last makes its function `@Sendable`,
		// which makes the one above `@Sendable`, and so on up the chain: each node is finished once, each edge visited once
		// and each closed cycle judged once, so the fold's work grows with n. A judgment per path, or a cycle judged again
		// at each `@Sendable` function above it, would grow with n².
		var work = [Int]()
		for length in [8, 32] {
			var types = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let link0Builder: Instantiator<Link0>"]), unrelatedLibraryType]
			for index in 0..<length {
				var declarations = index > 0 ? ["@Instantiated let link\(index - 1)Builder: Instantiator<Link\(index - 1)>"] : []
				declarations.append(index + 1 < length ? "@Instantiated let link\(index + 1)Builder: Instantiator<Link\(index + 1)>" : "@Instantiated let tailBuilder: SendableInstantiator<Tail>")
				types.append(seamFixtureType(named: "Link\(index)", isFinalClass: true, declarations: declarations))
			}
			types.append(seamFixtureType(named: "Tail", isFinalClass: true, declarations: ["@Instantiated let link\(length - 1)Builder: Instantiator<Link\(length - 1)>"]))
			// The run's own work, with no tree: a root laid out from its node records builds none.
			let workTotals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(workTotals.observer) {
				try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			let report = try await Self.report(ofRoot: "Root") {
				try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: length != 8)
			}
			var count = 0
			for step in workTotals.recorded where step.step == .foldingFillSendability {
				count += step.elementCount
			}
			work.append(count)
			let links = (0..<length).map { "Link\($0) as link\($0)Builder: Instantiator<Link\($0)>: column true" }
			#expect(Self.nodeSendability(of: report) == ["Root: column false"] + links + ["Tail as tailBuilder: SendableInstantiator<Tail>: column true"])
		}
		// One fold, of `Root`'s world, built once for the module, which holds a library type (a module without one builds no
		// world): 17 edges and 8 closed cycles at 8 links. The facts worlds a seam's place graph is assembled from are built
		// only where a test observes the place graph, and count as no run's work.
		#expect(work == [25, 97])
	}

	// MARK: Private

	/// `Alpha`, which receives `credential` and builds `Beta` in a `SendableInstantiator`; `Beta` declares `credential`
	/// and builds `Alpha` again through `alphaBuilder`, closing a cycle on the function that built it.
	private static let sendableCycleDeclarations = [
		"""
		@Instantiable
		public final class Alpha: Instantiable, Sendable {
		    public init(credential: Credential, betaBuilder: SendableInstantiator<Beta>) { self.credential = credential; self.betaBuilder = betaBuilder }
		    @Received public let credential: Credential
		    @Instantiated public let betaBuilder: SendableInstantiator<Beta>
		}
		""",
		"""
		@Instantiable
		public final class Beta: Instantiable {
		    public init(credential: Credential, alphaBuilder: Instantiator<Alpha>) { self.credential = credential; self.alphaBuilder = alphaBuilder }
		    @Instantiated public let credential: Credential
		    @Instantiated public let alphaBuilder: Instantiator<Alpha>
		}
		""",
		"""
		@Instantiable
		public final class Credential: Instantiable, Sendable {
		    public init() {}
		}
		""",
	]

	/// The report of the whole production tree of `root` the memo oracle observes while `generate` runs.
	private static func report(ofRoot root: String, generate: () async throws -> some Any) async throws -> TypeFactsReport {
		let (stream, continuation) = AsyncStream.makeStream(of: TypeFactsReport.self)
		_ = try await TypeFactsReportObservation.$observer.withValue(TaskLocalFunction { report in continuation.yield(report) }, operation: generate)
		continuation.finish()
		var reports = [TypeFactsReport]()
		for await report in stream where report.root == root && !report.forMockGeneration {
			reports.append(report)
		}
		// A root laid out again reports again; the whole world has the most nodes.
		return try #require(reports.max { $0.nodes.count < $1.nodes.count })
	}

	/// Each node that is no leaf, in node order, with its column.
	private static func nodeSendability(of report: TypeFactsReport) -> [String] {
		report.nodes.filter { !$0.isLeaf }.map { node in
			"\(node.description): column \(node.buildsInSendableFunction)"
		}
	}

	private var filesToDelete: [URL]

	/// Each fill edge of `Host`'s per-type facts, in node and edge order: its source and target, the column, and whether the
	/// seam takes the fill `@Sendable`.
	private mutating func fillEdges(defaultFirstDeclarations: [String], middleTypes: [String]) async throws -> [String] {
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol First {}",
				"public protocol Second {}",
				seamFixtureType(named: "SubA", isSeam: true, declarations: ["@Instantiated let first: any First"]),
				seamFixtureType(named: "SubB", isSeam: true, declarations: ["@Instantiated let second: any Second"]),
				seamFixtureType(named: "Top", isSeam: true, declarations: ["@Instantiated let subA: SubA", "@Instantiated let subB: SubB"]),
			]),
			ModuleFixture(name: "Middle", packageName: "Mid", swiftFileContent: (middleTypes + [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultFirst", fulfilling: "First", declarations: defaultFirstDeclarations),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultSecond", fulfilling: "Second", declarations: []),
				seamFixtureType(named: "Host", isSeam: true, declarations: ["@Instantiated let top: Top"]),
			]).map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let host: Host"])].map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
		]
		let (stream, continuation) = AsyncStream.makeStream(of: TypeFactsReport.self)
		_ = try await TypeFactsReportObservation.$observer.withValue(TaskLocalFunction { report in continuation.yield(report) }) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		continuation.finish()
		var reports = [TypeFactsReport]()
		for await report in stream where report.root == "Host" && !report.forMockGeneration {
			reports.append(report)
		}
		let report = try #require(reports.last)
		var lines = [String]()
		for node in report.nodes {
			for (target, edge) in zip(node.edges, node.edgeFacts) where edge.isFill {
				lines.append("\(node.description) -> \(report.nodes[target].description): column \(edge.fillBuildsInSendableFunction), hole \(edge.fillHoleIsSendable)")
			}
		}
		return lines
	}
}
