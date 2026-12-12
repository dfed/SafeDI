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
@testable import SafeDIToolTestSupport

/// The base corpus's draw of a production root whose two builders share one loop function
/// (`addingRootBuildersSharingOneLoopFunction`). `ShareT6` reads `shareT3Alias` only if available, which at the loop
/// sibling `ShareT4` resolves otherwise, so the root's first layout is refused and its body is laid out again, nested,
/// as 2.4.5 nests it. The corpora draw no `ShareRoot` (`drawsRootBuildersSharingOneLoopFunction`), so these tests switch
/// the draw on.
struct SafeDIToolGraphFuzzerSharedLoopFunctionDrawTests {
	@Test
	func baseCorpus_drawsRootBuildersSharingOneLoopFunction_inPinnedNumberOfGraphsOfEachOrder() {
		// The draw is deterministic, so a change in its share is a reviewed diff. Every base corpus graph draws the root
		// where the draw is on; the order of its two builders is drawn.
		var t1BuilderFirst = 0
		var t5BuilderFirst = 0
		for seed in UInt64(0)..<30 {
			let source = Self.drawnFiles(ofSeed: seed).values.joined()
			if source.contains("public init(shareT1Builder") {
				t1BuilderFirst += 1
			} else if source.contains("public init(shareT5Builder") {
				t5BuilderFirst += 1
			}
		}
		#expect(t1BuilderFirst == 16)
		#expect(t5BuilderFirst == 14)
	}

	@Test(arguments: [UInt64(0), 1])
	func generate_buildsBothRootBuildersWithOneNestedFunction_whenTwoRootBuildersShareOneLoopFunction(seed: UInt64) async throws {
		// Seed 0 declares `shareT1Builder` first and seed 1 `shareT5Builder`. The root's first layout finds `ShareT6`'s read
		// of `shareT3Alias` resolving otherwise at the loop sibling `ShareT4`; laid out again, nested, both builders call one
		// function, and `ShareT6` reads the `shareT3` its `ShareT5` forwards, as 2.4.5 does. The line before the retry
		// (45ff0b354) refuses both roots ("production root tree (kind notLaidOut)"), so the generation throws. The output
		// is compared whether or not compile checks run.
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.drawnFiles(ofSeed: seed), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles == Self.generatedFiles(ofSeed: seed))
	}

	@Test
	func baseCorpus_generatesEveryDrawnRoot_inFirstTenGraphsOfEachOrder() async throws {
		// The floor beside the pin: of each order of the root's builders, the first ten graphs that draw it each generate
		// the root's file.
		var generatedByOrder = [String: Int]()
		for seed in UInt64(0)..<30 {
			let files = Self.drawnFiles(ofSeed: seed)
			let order = files.values.contains { $0.contains("public init(shareT1Builder") } ? "shareT1Builder" : "shareT5Builder"
			guard generatedByOrder[order, default: 0] < 10 else { continue }
			var filesToDelete = [URL]()
			defer { for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			} }
			// Written to an output directory and not compiled: the rolls above compile one graph of each order.
			let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			// The root's own file, the one file declaring it, holds its code.
			let prefix = GraphFuzzerFixture.typeNamePrefix(forSeed: seed)
			let rootFileNames = files.filter { $0.value.contains("class \(prefix)ShareRoot:") }.keys
			if rootFileNames.count == 1, let rootFileName = rootFileNames.first, output.generatedFiles?[rootFileName.replacingOccurrences(of: ".swift", with: "+SafeDI.swift")] != nil {
				generatedByOrder[order, default: 0] += 1
			}
		}
		#expect(generatedByOrder == ["shareT1Builder": 10, "shareT5Builder": 10])
	}

	/// The files of seed `seed`'s base corpus graph that hold `ShareRoot`'s types, each under its name in the fixture: the
	/// draw appends a tree of its own types, which no other type of the graph names, so they generate alone.
	static func drawnFiles(ofSeed seed: UInt64) -> [String: String] {
		let fixture = GraphFuzzerGenerator.$drawsRootBuildersSharingOneLoopFunction.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed) }
		let marker = "\(GraphFuzzerFixture.typeNamePrefix(forSeed: seed))Share"
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() where content.contains(marker) {
			files[String(format: "F%03d.swift", index)] = content
		}
		return files
	}

	private static func generatedFiles(ofSeed seed: UInt64) -> [String: String] {
		if seed == 0 {
			[
				"F023+SafeDI.swift": """
				// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
				// Any modifications made to this file will be overwritten on subsequent builds.
				// Please refrain from editing this file directly.

				extension S0_ShareRoot {
				    public convenience init() {
				        func __safeDI_shareT1Builder(shareT3: S0_ShareT3) -> S0_ShareT5 {
				            func __safeDI_shareT4Builder(shareT3: S0_ShareT3) -> S0_ShareT4 {
				                let shareT6Builder = Instantiator<S0_ShareT6> {
				                    __safeDI_shareT6Builder(shareT5: $0)
				                }
				                let shareT3Alias: S0_ShareT3 = shareT3 // Declared as S0_ShareT4.shareT3Alias
				                return S0_ShareT4(shareT3Alias: shareT3Alias, shareT3: shareT3, shareT6Builder: shareT6Builder)
				            }
				            let shareT4Builder = Instantiator<S0_ShareT4> {
				                __safeDI_shareT4Builder(shareT3: $0)
				            }
				            func __safeDI_shareT6Builder(shareT5: S0_ShareT5?) -> S0_ShareT6 {
				                let shareT4Builder = Instantiator<S0_ShareT4> {
				                    __safeDI_shareT4Builder(shareT3: $0)
				                }
				                func __safeDI_shareT3Builder() -> S0_ShareT3 {
				                    S0_ShareT3()
				                }
				                let shareT3Builder = Instantiator<S0_ShareT3>(__safeDI_shareT3Builder)
				                let shareT3Alias: S0_ShareT3? = shareT3 // Declared as S0_ShareT6.shareT3Alias
				                return S0_ShareT6(shareT5: shareT5, shareT3Builder: shareT3Builder, shareT3Alias: shareT3Alias, shareT4Builder: shareT4Builder)
				            }
				            let shareT6Builder = Instantiator<S0_ShareT6> {
				                __safeDI_shareT6Builder(shareT5: $0)
				            }
				            return S0_ShareT5(shareT5: nil, shareT3: shareT3, shareT4Builder: shareT4Builder, shareT6Builder: shareT6Builder)
				        }
				        let shareT1Builder = Instantiator<S0_ShareT5> {
				            __safeDI_shareT1Builder(shareT3: $0)
				        }
				        let shareT5Builder = Instantiator<S0_ShareT5> {
				            __safeDI_shareT1Builder(shareT3: $0)
				        }
				        self.init(shareT1Builder: shareT1Builder, shareT5Builder: shareT5Builder)
				    }
				}
				""",
			]
		} else {
			[
				"F022+SafeDI.swift": """
				// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
				// Any modifications made to this file will be overwritten on subsequent builds.
				// Please refrain from editing this file directly.

				extension S1_ShareRoot {
				    public convenience init() {
				        func __safeDI_shareT5Builder(shareT3: S1_ShareT3) -> S1_ShareT5 {
				            func __safeDI_shareT4Builder(shareT3: S1_ShareT3) -> S1_ShareT4 {
				                let shareT6Builder = Instantiator<S1_ShareT6> {
				                    __safeDI_shareT6Builder(shareT5: $0)
				                }
				                let shareT3Alias: S1_ShareT3 = shareT3 // Declared as S1_ShareT4.shareT3Alias
				                return S1_ShareT4(shareT3Alias: shareT3Alias, shareT3: shareT3, shareT6Builder: shareT6Builder)
				            }
				            let shareT4Builder = Instantiator<S1_ShareT4> {
				                __safeDI_shareT4Builder(shareT3: $0)
				            }
				            func __safeDI_shareT6Builder(shareT5: S1_ShareT5?) -> S1_ShareT6 {
				                let shareT4Builder = Instantiator<S1_ShareT4> {
				                    __safeDI_shareT4Builder(shareT3: $0)
				                }
				                func __safeDI_shareT3Builder() -> S1_ShareT3 {
				                    S1_ShareT3()
				                }
				                let shareT3Builder = Instantiator<S1_ShareT3>(__safeDI_shareT3Builder)
				                let shareT3Alias: S1_ShareT3? = shareT3 // Declared as S1_ShareT6.shareT3Alias
				                return S1_ShareT6(shareT5: shareT5, shareT3Builder: shareT3Builder, shareT3Alias: shareT3Alias, shareT4Builder: shareT4Builder)
				            }
				            let shareT6Builder = Instantiator<S1_ShareT6> {
				                __safeDI_shareT6Builder(shareT5: $0)
				            }
				            return S1_ShareT5(shareT5: nil, shareT3: shareT3, shareT4Builder: shareT4Builder, shareT6Builder: shareT6Builder)
				        }
				        let shareT5Builder = Instantiator<S1_ShareT5> {
				            __safeDI_shareT5Builder(shareT3: $0)
				        }
				        let shareT1Builder = Instantiator<S1_ShareT5> {
				            __safeDI_shareT5Builder(shareT3: $0)
				        }
				        self.init(shareT5Builder: shareT5Builder, shareT1Builder: shareT1Builder)
				    }
				}
				""",
			]
		}
	}
}
