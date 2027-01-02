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
@testable import SafeDIToolTestSupport

/// Which graphs of a draw compile together, and what the compile says of each (`GraphFuzzerGraphCompilation`).
struct GraphFuzzerGraphCompilationTests {
	// MARK: Tests – Batches

	@Test
	func batches_holdNoTwoGraphsThatDeclareOneModuleType_whenSomeOfALayoutsGraphsDo() {
		let batches = GraphFuzzerCompileBatches.batches(
			ofLayouts: ["one", "one", "other", "one", "one", "one"],
			moduleTypeNames: [["0 __safeDI_Place"], [], ["0 __safeDI_Place"], ["0 __safeDI_Place", "0 __safeDI_Entered"], ["0 __safeDI_Configured"], ["0 __safeDI_Entered"]],
		)

		#expect(batches == [[0, 1, 4, 5], [2], [3]])
	}

	@Test
	func moduleTypeNames_nameEachTypeOfTheModulesOwnWithItsModule_andNoTypeWithinAnother() {
		let names = GraphFuzzerCompileBatches.moduleTypeNames(in: [
			DifferentialValueModule(name: "Kit", fixtureFiles: ["Kit.swift": "struct __safeDI_InAFixture {}\n"], generatedFiles: ["Kit.swift": "nonisolated struct __safeDI_SendableConfigured<Configuration: Sendable>: Sendable {\n}\nextension Leaf {\n    struct __safeDI_Builder {}\n}\n"]),
			DifferentialValueModule(name: "App", fixtureFiles: [:], generatedFiles: ["A.swift": "public final class __safeDI_Place {\n}\n", "B.swift": "nonisolated public struct __safeDI_App_Panel_MockConfiguration: Sendable {\n}\n"]),
		])

		#expect(names == ["0 __safeDI_SendableConfigured", "1 __safeDI_Place", "1 __safeDI_App_Panel_MockConfiguration"])
	}

	// MARK: Tests – Findings

	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func findings_sayWhichGraphDoesNotCompileOrDrawsAWarning_whenEveryGraphDeclaresTheSameModuleType() async throws {
		// No two of the graphs can share a compile.
		let graphs = (0..<12).map { index in
			Self.graph(index, extraGeneratedCode: "nonisolated struct __safeDI_Configured {}\n" + Self.fault(ofGraph: index))
		}

		#expect(try await GraphFuzzerGraphCompilation.findings(in: graphs).map(Self.summary) == Self.expectedSummaries)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func findings_sayWhichGraphDoesNotCompileOrDrawsAWarning_whenEveryGraphSharesOneCompile() async throws {
		let graphs = (0..<12).map { Self.graph($0, extraGeneratedCode: Self.fault(ofGraph: $0)) }

		#expect(try await GraphFuzzerGraphCompilation.findings(in: graphs).map(Self.summary) == Self.expectedSummaries)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func findings_throwAnErrorThatNamesTheGraph_whenItsFixtureDoesNotCompileOnItsOwn() async throws {
		let broken = GraphFuzzerGraphCompilation.Graph(name: "seed 7", modules: [DifferentialValueModule(name: "Kit", fixtureFiles: ["Kit.swift": "let broken: Int = \"text\"\n"])])

		let error = try await #require(throws: GraphFuzzerInfrastructureError.self) {
			try await GraphFuzzerGraphCompilation.findings(in: [Self.graph(0, extraGeneratedCode: ""), broken])
		}
		#expect(error.description.hasPrefix("The fixture of seed 7 does not compile on its own: "))
	}

	// MARK: Private

	/// A graph of two modules, whose generated code in the second uses the first.
	private static func graph(_ index: Int, extraGeneratedCode: String) -> GraphFuzzerGraphCompilation.Graph {
		.init(name: "seed \(index)", modules: [
			DifferentialValueModule(name: "Kit", packageName: "kit", fixtureFiles: ["Kit.swift": "public protocol G\(index)Marking {}\n"]),
			DifferentialValueModule(
				name: "App",
				packageName: "app",
				dependencyModuleNames: ["Kit"],
				fixtureFiles: ["App.swift": "import Kit\nstruct G\(index)Page: G\(index)Marking {}\n"],
				generatedFiles: ["App.swift": "import Kit\n" + extraGeneratedCode],
			),
		])
	}

	/// The code planted in one graph: a type error in the graphs 1 and 8, a warning in 4 and 9.
	private static func fault(ofGraph index: Int) -> String {
		switch index {
		case 1, 8:
			"let g\(index)Broken: Int = \"not an integer\"\n"
		case 4, 9:
			"func g\(index)DrawsAWarning(_ marking: G\(index)Marking) {}\n"
		default:
			""
		}
	}

	/// What `summary(of:)` says of the twelve graphs with `fault(ofGraph:)` planted.
	private static let expectedSummaries = (0..<12).map { index in
		switch index {
		case 1, 8:
			"App: error: cannot convert value of type 'String' to specified type 'Int'"
		case 4, 9:
			"App: warning: use of protocol 'G\(index)Marking' as a type must be written 'any G\(index)Marking'"
		default:
			"compiles"
		}
	}

	/// A finding without the file and position its line starts with, and without what a compiler adds after a semicolon.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func summary(of finding: GraphFuzzerGraphCompilation.Finding) -> String {
		func message(of line: String, from kind: String) -> String {
			let message = line.range(of: kind).map { line[$0.lowerBound...] } ?? line[...]
			return String(message.prefix { $0 != ";" })
		}
		return switch finding {
		case .compiles:
			"compiles"
		case .notCompiled:
			"not compiled"
		case let .generatedCodeDoesNotCompile(moduleName, errorLine):
			"\(moduleName): " + message(of: errorLine, from: "error: ")
		case let .generatedCodeDrawsWarning(moduleName, warningLine):
			"\(moduleName): " + message(of: warningLine, from: "warning: ")
		}
	}
}
