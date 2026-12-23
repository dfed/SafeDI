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

/// What may decide an order in the code generated for a module’s roots: the order a type declares its properties in, and the
/// order of its types in the source. Never how a label is spelled, and never which root is generated first.
struct SafeDIToolGeneratedCodeOrderTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	/// Every shape but the one that names its properties as generated code names its functions, whose names make way.
	@Test(arguments: ReadsFromAboveShape.inBothOrders.filter { $0.name != "GeneratedNames" })
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesSameCodeButForTheNames_whenLabelsSortTheOtherWayRound(shape: ReadsFromAboveShape) async throws {
		let label = #/([+\->]\??|\ from) +(`?\w+`?):/#
		let labels = Set(shape.lines.matches(of: label).map { String($0.output.2) }).sorted()
		let renamed = Dictionary(uniqueKeysWithValues: labels.enumerated().map { ($1, "label\(100 + labels.count - $0)") })
		let original = Dictionary(uniqueKeysWithValues: renamed.map { ($0.value, $0.key) })
		var renamedShape = ReadsFromAboveShape(shape.name, shape.lines.replacing(label) { "\($0.output.1) \(renamed[String($0.output.2)] ?? ""):" })
		renamedShape.reversesProperties = shape.reversesProperties
		renamedShape.swiftLanguageMode = shape.swiftLanguageMode
		let expected = try await generatedFiles(of: shape)
		let generated = try await generatedFiles(of: renamedShape)
		#expect(generated.mapValues { code in
			code.replacing(#/label\d{3}/#) { original[String($0.output)] ?? "" }
		} == expected)
	}

	@Test(arguments: [["0/Zeta.swift", "1/Alpha.swift"], ["1/Zeta.swift", "0/Alpha.swift"], ["Types/Zeta.swift", "Types/Alpha.swift"], ["z/Zeta.swift", "y/Alpha.swift"]])
	mutating func generate_writesSameCode_whereverTheRootsThatEnterALoopAreDeclared(rootPaths: [String]) async throws {
		// `Zeta` enters the loop of `Pane` and `Quilt` at `Pane`, and `Alpha` at `Quilt`, each with values that the other type
		// of the loop reads.
		func root(_ name: String, enteringAt member: String) -> String {
			seamFixtureType(named: name, isRoot: true, isFinalClass: true, declarations: ["@Instantiated let first: First", "@Instantiated let second: Second", "@Instantiated let third: Third", "@Instantiated let memberBuilder: Instantiator<\(member)>"])
		}
		func code(rootPaths: [String]) async throws -> [String: String]? {
			try await executeSafeDIToolMultiModuleTest(
				modules: [ModuleFixture(name: "App", packageName: "pkg", swiftFileContentByFilePath: [
					rootPaths[0]: root("Zeta", enteringAt: "Pane"),
					rootPaths[1]: root("Alpha", enteringAt: "Quilt"),
					"Members/Pane.swift": seamFixtureType(named: "Pane", isFinalClass: true, declarations: ["@Received let second: Second", "@Received let first: First", "@Instantiated let quiltBuilder: Instantiator<Quilt>"]),
					"Members/Quilt.swift": seamFixtureType(named: "Quilt", isFinalClass: true, declarations: ["@Received let third: Third", "@Instantiated let paneBuilder: Instantiator<Pane>"]),
					"Values/Values.swift": ["First", "Second", "Third"].map { seamFixtureType(named: $0, isFinalClass: true, declarations: []) }.joined(separator: "\n\n"),
				])],
				integration: .swiftPackagePlugin,
				filesToDelete: &filesToDelete,
			).modules["App"]?.generatedFiles
		}
		let expected = try #require(try await code(rootPaths: ["Members/Zeta.swift", "Values/Alpha.swift"]))
		#expect(expected.count == 2)
		#expect(try await code(rootPaths: rootPaths) == expected)
	}

	@Test(arguments: [[0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]])
	mutating func generate_writesSameCode_whereverTheTypesOfALoopAreDeclared(places: [Int]) async throws {
		// Each type of the loop reads a value of its own, and hands on the values of the two others, one and two calls away.
		func code(places: [Int]) async throws -> [String: String]? {
			let members = [
				seamFixtureType(named: "Pane", isFinalClass: true, declarations: ["@Received let first: First", "@Instantiated let quiltBuilder: Instantiator<Quilt>", "@Instantiated let rugBuilder: Instantiator<Rug>"]),
				seamFixtureType(named: "Quilt", isFinalClass: true, declarations: ["@Received let second: Second", "@Instantiated let rugBuilder: Instantiator<Rug>"]),
				seamFixtureType(named: "Rug", isFinalClass: true, declarations: ["@Received let third: Third", "@Instantiated let paneBuilder: Instantiator<Pane>"]),
			]
			var files = [
				"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["First", "Second", "Third"].map { "@Instantiated let \($0.lowercased()): \($0)" } + ["@Instantiated let quiltBuilder: Instantiator<Quilt>"]),
				"Values.swift": ["First", "Second", "Third"].map { seamFixtureType(named: $0, isFinalClass: true, declarations: []) }.joined(separator: "\n\n"),
			]
			for (member, place) in zip(members, places) {
				files["Members/\(place).swift"] = member
			}
			return try await executeSafeDIToolMultiModuleTest(
				modules: [ModuleFixture(name: "App", packageName: "pkg", swiftFileContentByFilePath: files)],
				integration: .swiftPackagePlugin,
				filesToDelete: &filesToDelete,
			).modules["App"]?.generatedFiles
		}
		let expected = try #require(try await code(places: [0, 1, 2]))
		#expect(expected.count == 1)
		#expect(try await code(places: places) == expected)
	}

	@Test
	mutating func generate_handsWhatTheEarlierDeclaredCallReadsFirst_whenLoopMemberIsBoundAfterOneDeclaredLater() async throws {
		// `Pane` declares `quiltBuilder` first and binds it last, since `Quilt` receives `rugBuilder`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let leftHost: LeftHost", "@Instantiated let rightHost: RightHost"]),
				seamFixtureType(named: "Pane", isFinalClass: true, declarations: ["@Instantiated let quiltBuilder: Instantiator<Quilt>", "@Instantiated let rugBuilder: Instantiator<Rug>"]),
				seamFixtureType(named: "Quilt", isFinalClass: true, declarations: ["@Received let first: First", "@Received let second: Second", "@Received let rugBuilder: Instantiator<Rug>", "@Instantiated let paneBuilder: Instantiator<Pane>"]),
				seamFixtureType(named: "Rug", isFinalClass: true, declarations: ["@Received let third: Third", "@Instantiated let paneBuilder: Instantiator<Pane>"]),
			] + ["LeftHost", "RightHost"].map {
				seamFixtureType(named: $0, isFinalClass: true, declarations: ["@Instantiated let first: First", "@Instantiated let second: Second", "@Instantiated let third: Third", "@Instantiated let paneBuilder: Instantiator<Pane>"])
			} + ["First", "Second", "Third"].map { seamFixtureType(named: $0, isFinalClass: true, declarations: []) },
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.generatedFiles?["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        func __safeDI_paneBuilder(first: First, second: Second, third: Third) -> Pane {
		            let rugBuilder = Instantiator<Rug> {
		                __safeDI_rugBuilder(third: third, first: first, second: second)
		            }
		            let quiltBuilder = Instantiator<Quilt> {
		                __safeDI_quiltBuilder(first: first, second: second, rugBuilder: rugBuilder, third: third)
		            }
		            return Pane(quiltBuilder: quiltBuilder, rugBuilder: rugBuilder)
		        }
		        func __safeDI_rugBuilder(third: Third, first: First, second: Second) -> Rug {
		            let paneBuilder = Instantiator<Pane> {
		                __safeDI_paneBuilder(first: first, second: second, third: third)
		            }
		            return Rug(third: third, paneBuilder: paneBuilder)
		        }
		        func __safeDI_quiltBuilder(first: First, second: Second, rugBuilder: Instantiator<Rug>, third: Third) -> Quilt {
		            let paneBuilder = Instantiator<Pane> {
		                __safeDI_paneBuilder(first: first, second: second, third: third)
		            }
		            return Quilt(first: first, second: second, rugBuilder: rugBuilder, paneBuilder: paneBuilder)
		        }
		        func __safeDI_leftHost() -> LeftHost {
		            let first = First()
		            let second = Second()
		            let third = Third()
		            let paneBuilder = Instantiator<Pane> {
		                __safeDI_paneBuilder(first: first, second: second, third: third)
		            }
		            return LeftHost(first: first, second: second, third: third, paneBuilder: paneBuilder)
		        }
		        let leftHost: LeftHost = __safeDI_leftHost()
		        func __safeDI_rightHost() -> RightHost {
		            let first = First()
		            let second = Second()
		            let third = Third()
		            let paneBuilder = Instantiator<Pane> {
		                __safeDI_paneBuilder(first: first, second: second, third: third)
		            }
		            return RightHost(first: first, second: second, third: third, paneBuilder: paneBuilder)
		        }
		        let rightHost: RightHost = __safeDI_rightHost()
		        self.init(leftHost: leftHost, rightHost: rightHost)
		    }
		}
		""")
	}

	@Test
	mutating func generate_handsWhatTheNearestReaderReadsFirst_whenLoopMemberIsReachedAfterOneItCalls() async throws {
		// `Stool` builds `Rug`, which reads `second` and builds `Pane`, which reads `first`; then `Lamp`, which reads `third`. So
		// `first` is one call further from `Stool` than `third`, though the root reaches `Pane` and `Rug` before `Stool`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let leftHost: LeftHost", "@Instantiated let rightHost: RightHost"]),
				seamFixtureType(named: "Pane", isFinalClass: true, declarations: ["@Received let first: First", "@Instantiated let rugBuilder: Instantiator<Rug>", "@Instantiated let stoolBuilder: Instantiator<Stool>"]),
				seamFixtureType(named: "Rug", isFinalClass: true, declarations: ["@Received let second: Second", "@Instantiated let paneBuilder: Instantiator<Pane>"]),
				seamFixtureType(named: "Stool", isFinalClass: true, declarations: ["@Instantiated let rugBuilder: Instantiator<Rug>", "@Instantiated let lampBuilder: Instantiator<Lamp>"]),
				seamFixtureType(named: "Lamp", isFinalClass: true, declarations: ["@Received let third: Third", "@Instantiated let paneBuilder: Instantiator<Pane>"]),
			] + ["LeftHost", "RightHost"].map {
				seamFixtureType(named: $0, isFinalClass: true, declarations: ["@Instantiated let first: First", "@Instantiated let second: Second", "@Instantiated let third: Third", "@Instantiated let paneBuilder: Instantiator<Pane>"])
			} + ["First", "Second", "Third"].map { seamFixtureType(named: $0, isFinalClass: true, declarations: []) },
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.generatedFiles?["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        func __safeDI_paneBuilder(first: First, second: Second, third: Third) -> Pane {
		            let rugBuilder = Instantiator<Rug> {
		                __safeDI_rugBuilder(second: second, first: first, third: third)
		            }
		            let stoolBuilder = Instantiator<Stool> {
		                __safeDI_stoolBuilder(second: second, third: third, first: first)
		            }
		            return Pane(first: first, rugBuilder: rugBuilder, stoolBuilder: stoolBuilder)
		        }
		        func __safeDI_rugBuilder(second: Second, first: First, third: Third) -> Rug {
		            let paneBuilder = Instantiator<Pane> {
		                __safeDI_paneBuilder(first: first, second: second, third: third)
		            }
		            return Rug(second: second, paneBuilder: paneBuilder)
		        }
		        func __safeDI_stoolBuilder(second: Second, third: Third, first: First) -> Stool {
		            let rugBuilder = Instantiator<Rug> {
		                __safeDI_rugBuilder(second: second, first: first, third: third)
		            }
		            let lampBuilder = Instantiator<Lamp> {
		                __safeDI_lampBuilder(third: third, first: first, second: second)
		            }
		            return Stool(rugBuilder: rugBuilder, lampBuilder: lampBuilder)
		        }
		        func __safeDI_lampBuilder(third: Third, first: First, second: Second) -> Lamp {
		            let paneBuilder = Instantiator<Pane> {
		                __safeDI_paneBuilder(first: first, second: second, third: third)
		            }
		            return Lamp(third: third, paneBuilder: paneBuilder)
		        }
		        func __safeDI_leftHost() -> LeftHost {
		            let first = First()
		            let second = Second()
		            let third = Third()
		            let paneBuilder = Instantiator<Pane> {
		                __safeDI_paneBuilder(first: first, second: second, third: third)
		            }
		            return LeftHost(first: first, second: second, third: third, paneBuilder: paneBuilder)
		        }
		        let leftHost: LeftHost = __safeDI_leftHost()
		        func __safeDI_rightHost() -> RightHost {
		            let first = First()
		            let second = Second()
		            let third = Third()
		            let paneBuilder = Instantiator<Pane> {
		                __safeDI_paneBuilder(first: first, second: second, third: third)
		            }
		            return RightHost(first: first, second: second, third: third, paneBuilder: paneBuilder)
		        }
		        let rightHost: RightHost = __safeDI_rightHost()
		        self.init(leftHost: leftHost, rightHost: rightHost)
		    }
		}
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func generatedFiles(of shape: ReadsFromAboveShape) async throws -> [String: String] {
		try #require(try await executeSafeDIToolTest(
			swiftFileContent: [shape.tree.fixture],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			// `SafeDIToolReadsFromAboveValueTests` compiles the code of each shape; the names alone differ here.
			skipCompileVerification: true,
		).generatedFiles)
	}
}
