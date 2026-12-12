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

/// The base corpus's draws of two mocks the node-records engine once refused and 2.4.5 generates.
/// `addingMockCycleAnsweringLabelApart` draws a mocked root whose cycle is built two ways, so the calls of one member's
/// function answer a label apart (`TwinApart`). `addingCallerDeclaringLabelInAnotherFormBesideCycle` draws a mock whose
/// call, beside a cycle, passes the mock root's value where the caller declares the label in another form
/// (`AnotherForm`). The corpora draw neither (`drawsMockCycleAnsweringLabelApart`,
/// `drawsCallerDeclaringLabelInAnotherFormBesideCycle`), so these tests switch each on.
struct SafeDIToolGraphFuzzerFixedDefectRollsTests {
	@Test
	func baseCorpus_drawsMockCycleAnsweringLabelApart_inPinnedNumberOfGraphsOfEachShape() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var throughLazyDeclaration = 0
		var throughBuiltMember = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsMockCycleAnsweringLabelApart.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			if source.contains("_TwinApartH") {
				throughLazyDeclaration += 1
			} else if source.contains("_TwinApartT3") {
				throughBuiltMember += 1
			}
		}
		#expect(throughLazyDeclaration == 2_489)
		#expect(throughBuiltMember == 2_511)
	}

	@Test
	func baseCorpus_drawsCallerDeclaringLabelInAnotherFormBesideCycle_inPinnedNumberOfGraphsOfEachShape() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var cycleThroughMember = 0
		var cycleThroughMockRoot = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsCallerDeclaringLabelInAnotherFormBesideCycle.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			if source.contains("_AnotherFormZ2") {
				cycleThroughMember += 1
			} else if source.contains("_AnotherFormC") {
				cycleThroughMockRoot += 1
			}
		}
		#expect(cycleThroughMember == 2_454)
		#expect(cycleThroughMockRoot == 2_546)
	}

	@Test(arguments: [UInt64(0), 1])
	func mock_passesNilOnlyWhereItsOwnCallAnswersNil_whenCallsOfOneCycleMembersFunctionAnswerLabelApart(seed: UInt64) async throws {
		// Seed 0 draws `TwinApartH`'s lazy declaration (N864's shape) and seed 1 `TwinApartT3`'s built member (N1841's):
		// `TwinApartT5` gets `nil` for `apartV2` only beneath the `TwinApartT2` still being built, and the mock root's value
		// elsewhere, as 2.4.5 passes them. The tool before each member took the labels its calls answer apart (73dd92021)
		// refuses both mocks, so the generation throws. The output is compared whether or not compile checks run.
		let output = try await Self.generate(Self.drawnFiles(ofSeed: seed, draw: .mockCycleAnsweringLabelApart))
		#expect(output.mockFiles == Self.twinApartMockFiles(ofSeed: seed))
	}

	@Test(arguments: [UInt64(0), 1])
	func mock_passesMockRootsValueNamedApart_whenCallBesideCycleReadsLabelItsCallerDeclaresInAnotherForm(seed: UInt64) async throws {
		// Seed 0 draws the cycle through `AnotherFormC` (head-A34c-2's shape) and seed 1 through `AnotherFormZ`
		// (head-A34c-1's): `AnotherFormG`'s call of `AnotherFormA`'s function passes the value the mock root names apart, as
		// 2.4.5 does. The tool from before calls beside a cycle skipped a caller declaring the label in another form
		// (73dd92021) refuses `AnotherFormM`'s mock, so the generation throws. The output is compared whether or not
		// compile checks run.
		let output = try await Self.generate(Self.drawnFiles(ofSeed: seed, draw: .callerDeclaringLabelInAnotherFormBesideCycle))
		#expect(output.mockFiles == Self.anotherFormMockFiles(ofSeed: seed))
	}

	@Test
	func baseCorpus_generatesEveryDrawnMock_inFirstTenGraphsOfEachShape() async throws {
		// The floor beside the pins: of each draw's shapes, the first ten graphs that draw it each generate their mock.
		var acceptedByShape = [String: Int]()
		for (draw, shapes) in [(Draw.mockCycleAnsweringLabelApart, ["TwinApartH", "TwinApartT3"]), (.callerDeclaringLabelInAnotherFormBesideCycle, ["AnotherFormC", "AnotherFormZ2"])] {
			let root = draw == .mockCycleAnsweringLabelApart ? "TwinApartRoot" : "AnotherFormM"
			for seed in UInt64(0)..<60 {
				let files = Self.drawnFiles(ofSeed: seed, draw: draw)
				let prefix = GraphFuzzerFixture.typeNamePrefix(forSeed: seed)
				for shape in shapes where acceptedByShape[shape, default: 0] < 10 && files.values.contains(where: { $0.contains("class \(prefix)\(shape):") }) {
					var filesToDelete = [URL]()
					defer { for file in filesToDelete {
						try? FileManager.default.removeItem(at: file)
					} }
					// Written to an output directory and not compiled: the rolls above compile two graphs of each draw.
					let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
					// The root's own file, the one file declaring it, holds its mock.
					let rootFileNames = files.filter { $0.value.contains("class \(prefix)\(root):") }.keys
					if rootFileNames.count == 1, let rootFileName = rootFileNames.first, output.mockFiles[rootFileName.replacingOccurrences(of: ".swift", with: "+SafeDIMock.swift")] != nil {
						acceptedByShape[shape, default: 0] += 1
					}
				}
			}
		}
		#expect(acceptedByShape == ["TwinApartH": 10, "TwinApartT3": 10, "AnotherFormC": 10, "AnotherFormZ2": 10])
	}

	private static func generate(_ files: [String: String]) async throws -> TestOutput {
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		return try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
	}

	enum Draw {
		case mockCycleAnsweringLabelApart
		case callerDeclaringLabelInAnotherFormBesideCycle
	}

	/// The files of seed `seed`'s base corpus graph that hold `draw`'s types, each under its name in the fixture: the draw
	/// appends a tree of its own types, which no other type of the graph names, so they generate alone.
	static func drawnFiles(ofSeed seed: UInt64, draw: Draw) -> [String: String] {
		let fixture: GraphFuzzerFixture
		let marker: String
		switch draw {
		case .mockCycleAnsweringLabelApart:
			fixture = GraphFuzzerGenerator.$drawsMockCycleAnsweringLabelApart.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed) }
			marker = "\(GraphFuzzerFixture.typeNamePrefix(forSeed: seed))TwinApart"
		case .callerDeclaringLabelInAnotherFormBesideCycle:
			fixture = GraphFuzzerGenerator.$drawsCallerDeclaringLabelInAnotherFormBesideCycle.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed) }
			marker = "\(GraphFuzzerFixture.typeNamePrefix(forSeed: seed))AnotherForm"
		}
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() where content.contains(marker) {
			files[String(format: "F%03d.swift", index)] = content
		}
		return files
	}

	private static func twinApartMockFiles(ofSeed seed: UInt64) -> [String: String] {
		if seed == 0 {
			[
				"F024+SafeDIMock.swift": """
				// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
				// Any modifications made to this file will be overwritten on subsequent builds.
				// Please refrain from editing this file directly.

				#if DEBUG
				extension S0_TwinApartRoot {
				    /// Overrides for the mock dependency tree.
				    struct SafeDIOverrides {
				        init(
				            apartV1: S0_TwinApartT1.SafeDIMockConfiguration = .init(),
				            apartH: S0_TwinApartH.SafeDIMockConfiguration = .init(),
				            apartV2: S0_TwinApartT2? = nil
				        ) {
				            __safeDI_storage = __safeDI_Storage(
				                apartV1: apartV1,
				                apartH: apartH
				            )
				            self.apartV2 = apartV2
				        }

				        var apartV1: S0_TwinApartT1.SafeDIMockConfiguration { __safeDI_storage.apartV1 }
				        var apartH: S0_TwinApartH.SafeDIMockConfiguration { __safeDI_storage.apartH }
				        let apartV2: S0_TwinApartT2?

				        private let __safeDI_storage: __safeDI_Storage

				        private final class __safeDI_Storage {
				            init(
				                apartV1: S0_TwinApartT1.SafeDIMockConfiguration,
				                apartH: S0_TwinApartH.SafeDIMockConfiguration
				            ) {
				                self.apartV1 = apartV1
				                self.apartH = apartH
				            }

				            let apartV1: S0_TwinApartT1.SafeDIMockConfiguration
				            let apartH: S0_TwinApartH.SafeDIMockConfiguration
				        }
				    }

				    static func mock(
				        safeDIOverrides: SafeDIOverrides = .init()
				    ) -> S0_TwinApartRoot {
				        let apartV2: S0_TwinApartT2? = safeDIOverrides.apartV2
				        let __safeDI_entered = __safeDI_Entered(configuration: ())
				        func __safeDI_apartV1(apartV2: S0_TwinApartT2?, __safeDI_entered: __safeDI_Entered<S0_TwinApartT1.SafeDIMockConfiguration>) -> S0_TwinApartT1 {
				            let apartV5Builder = Instantiator<S0_TwinApartT5> { __safeDI_apartV5Builder(apartV2: apartV2, __safeDI_entered: __safeDI_entered.entering(1, S0_TwinApartT5.SafeDIMockConfiguration())) }
				            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(apartV5Builder) } else { S0_TwinApartT1(apartV5Builder: apartV5Builder) }
				        }
				        func __safeDI_apartV5Builder(apartV2: S0_TwinApartT2?, __safeDI_entered: __safeDI_Entered<S0_TwinApartT5.SafeDIMockConfiguration>) -> S0_TwinApartT5 {
				            let apartV1 = LazilyInstantiated<S0_TwinApartT1> {
				                __safeDI_apartV1(apartV2: apartV2, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.apartV1))
				            }
				            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(apartV1, apartV2) } else { S0_TwinApartT5(apartV1: apartV1, apartV2: apartV2) }
				        }
				        let apartV1: S0_TwinApartT1 = __safeDI_apartV1(apartV2: apartV2, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.apartV1))
				        func __safeDI_apartV2(safeDIOverrides: S0_TwinApartT2.SafeDIMockConfiguration) -> S0_TwinApartT2 {
				            let apartV5Builder = Instantiator<S0_TwinApartT5> { __safeDI_apartV5Builder(apartV2: nil, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.apartV5Builder)) }
				            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(apartV5Builder) } else { S0_TwinApartT2(apartV5Builder: apartV5Builder) }
				        }
				        func __safeDI_apartH(safeDIOverrides: S0_TwinApartH.SafeDIMockConfiguration) -> S0_TwinApartH {
				            let apartV2 = LazilyInstantiated<S0_TwinApartT2> {
				                __safeDI_apartV2(safeDIOverrides: safeDIOverrides.apartV2)
				            }
				            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(apartV2) } else { S0_TwinApartH(apartV2: apartV2) }
				        }
				        let apartH: S0_TwinApartH = __safeDI_apartH(safeDIOverrides: safeDIOverrides.apartH)
				        return S0_TwinApartRoot(apartV1: apartV1, apartH: apartH)
				    }
				}
				#endif
				""",
			]
		} else {
			[
				"F023+SafeDIMock.swift": """
				// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
				// Any modifications made to this file will be overwritten on subsequent builds.
				// Please refrain from editing this file directly.

				#if DEBUG
				extension S1_TwinApartRoot {
				    /// Overrides for the mock dependency tree.
				    struct SafeDIOverrides {
				        init(
				            apartV3: S1_TwinApartT3.SafeDIMockConfiguration = .init(),
				            apartV1: S1_TwinApartT1.SafeDIMockConfiguration = .init(),
				            apartV2: S1_TwinApartT2? = nil
				        ) {
				            __safeDI_storage = __safeDI_Storage(
				                apartV3: apartV3,
				                apartV1: apartV1
				            )
				            self.apartV2 = apartV2
				        }

				        var apartV3: S1_TwinApartT3.SafeDIMockConfiguration { __safeDI_storage.apartV3 }
				        var apartV1: S1_TwinApartT1.SafeDIMockConfiguration { __safeDI_storage.apartV1 }
				        let apartV2: S1_TwinApartT2?

				        private let __safeDI_storage: __safeDI_Storage

				        private final class __safeDI_Storage {
				            init(
				                apartV3: S1_TwinApartT3.SafeDIMockConfiguration,
				                apartV1: S1_TwinApartT1.SafeDIMockConfiguration
				            ) {
				                self.apartV3 = apartV3
				                self.apartV1 = apartV1
				            }

				            let apartV3: S1_TwinApartT3.SafeDIMockConfiguration
				            let apartV1: S1_TwinApartT1.SafeDIMockConfiguration
				        }
				    }

				    static func mock(
				        safeDIOverrides: SafeDIOverrides = .init()
				    ) -> S1_TwinApartRoot {
				        let apartV2: S1_TwinApartT2? = safeDIOverrides.apartV2
				        let __safeDI_entered = __safeDI_Entered(configuration: ())
				        func __safeDI_apartV2(safeDIOverrides: S1_TwinApartT2.SafeDIMockConfiguration) -> S1_TwinApartT2 {
				            let apartV1: S1_TwinApartT1 = __safeDI_apartV1(apartV2: nil, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.apartV1))
				            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(apartV1) } else { S1_TwinApartT2(apartV1: apartV1) }
				        }
				        func __safeDI_apartV1(apartV2: S1_TwinApartT2?, __safeDI_entered: __safeDI_Entered<S1_TwinApartT1.SafeDIMockConfiguration>) -> S1_TwinApartT1 {
				            let apartV5Builder = Instantiator<S1_TwinApartT5> { __safeDI_apartV5Builder(apartV2: apartV2, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.apartV5Builder)) }
				            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(apartV5Builder) } else { S1_TwinApartT1(apartV5Builder: apartV5Builder) }
				        }
				        func __safeDI_apartV5Builder(apartV2: S1_TwinApartT2?, __safeDI_entered: __safeDI_Entered<S1_TwinApartT5.SafeDIMockConfiguration>) -> S1_TwinApartT5 {
				            let apartV1 = LazilyInstantiated<S1_TwinApartT1> {
				                __safeDI_apartV1(apartV2: apartV2, __safeDI_entered: __safeDI_entered.entering(0, S1_TwinApartT1.SafeDIMockConfiguration()))
				            }
				            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(apartV2, apartV1) } else { S1_TwinApartT5(apartV2: apartV2, apartV1: apartV1) }
				        }
				        func __safeDI_apartV3(safeDIOverrides: S1_TwinApartT3.SafeDIMockConfiguration) -> S1_TwinApartT3 {
				            let apartV2: S1_TwinApartT2 = __safeDI_apartV2(safeDIOverrides: safeDIOverrides.apartV2)
				            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(apartV2) } else { S1_TwinApartT3(apartV2: apartV2) }
				        }
				        let apartV3: S1_TwinApartT3 = __safeDI_apartV3(safeDIOverrides: safeDIOverrides.apartV3)
				        let apartV1 = LazilyInstantiated<S1_TwinApartT1> {
				            __safeDI_apartV1(apartV2: apartV2, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.apartV1))
				        }
				        return S1_TwinApartRoot(apartV3: apartV3, apartV1: apartV1)
				    }
				}
				#endif
				""",
			]
		}
	}

	private static func anotherFormMockFiles(ofSeed seed: UInt64) -> [String: String] {
		if seed == 0 {
			[
				"F023+SafeDIMock.swift": """
				// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
				// Any modifications made to this file will be overwritten on subsequent builds.
				// Please refrain from editing this file directly.

				#if DEBUG
				extension S0_AnotherFormM {
				    /// Overrides for the mock dependency tree.
				    struct SafeDIOverrides {
				        init(
				            anotherG: S0_AnotherFormG.SafeDIMockConfiguration = .init(),
				            anotherW: (any S0_AnotherFormP)? = nil,
				            anotherX_S0_AnotherFormP: (any S0_AnotherFormP)? = nil,
				            anotherX_S0_AnotherFormX: S0_AnotherFormX? = nil
				        ) {
				            __safeDI_storage = __safeDI_Storage(
				                anotherG: anotherG
				            )
				            self.anotherW = anotherW
				            self.anotherX_S0_AnotherFormP = anotherX_S0_AnotherFormP
				            self.anotherX_S0_AnotherFormX = anotherX_S0_AnotherFormX
				        }

				        var anotherG: S0_AnotherFormG.SafeDIMockConfiguration { __safeDI_storage.anotherG }
				        let anotherW: (any S0_AnotherFormP)?
				        let anotherX_S0_AnotherFormP: (any S0_AnotherFormP)?
				        let anotherX_S0_AnotherFormX: S0_AnotherFormX?

				        private let __safeDI_storage: __safeDI_Storage

				        private final class __safeDI_Storage {
				            init(
				                anotherG: S0_AnotherFormG.SafeDIMockConfiguration
				            ) {
				                self.anotherG = anotherG
				            }

				            let anotherG: S0_AnotherFormG.SafeDIMockConfiguration
				        }
				    }

				    static func mock(
				        safeDIOverrides: SafeDIOverrides = .init()
				    ) -> S0_AnotherFormM {
				        let anotherW: (any S0_AnotherFormP)? = safeDIOverrides.anotherW
				        let anotherX_S0_AnotherFormP: (any S0_AnotherFormP)? = safeDIOverrides.anotherX_S0_AnotherFormP
				        let anotherX_S0_AnotherFormX: S0_AnotherFormX? = safeDIOverrides.anotherX_S0_AnotherFormX
				        let __safeDI_entered = __safeDI_Entered(configuration: ())
				        func __safeDI_anotherG(__safeDI_entered: __safeDI_Entered<S0_AnotherFormG.SafeDIMockConfiguration>) -> S0_AnotherFormG {
				            let anotherX: S0_AnotherFormX? = anotherX_S0_AnotherFormX
				            let anotherC: S0_AnotherFormC = __safeDI_anotherC(__safeDI_entered: __safeDI_entered.entering(1, S0_AnotherFormC.SafeDIMockConfiguration()))
				            let anotherA: S0_AnotherFormA = __safeDI_anotherA(anotherX: anotherX_S0_AnotherFormP, safeDIOverrides: __safeDI_entered.configuration.anotherA)
				            let anotherH: S0_AnotherFormH = __safeDI_anotherH(safeDIOverrides: __safeDI_entered.configuration.anotherH)
				            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(anotherX, anotherC, anotherA, anotherH) } else { S0_AnotherFormG(anotherX: anotherX, anotherC: anotherC, anotherA: anotherA, anotherH: anotherH) }
				        }
				        func __safeDI_anotherC(__safeDI_entered: __safeDI_Entered<S0_AnotherFormC.SafeDIMockConfiguration>) -> S0_AnotherFormC {
				            let anotherMBuilder = Instantiator<S0_AnotherFormM> { __safeDI_anotherMBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.anotherMBuilder)) }
				            return S0_AnotherFormC(anotherMBuilder: anotherMBuilder)
				        }
				        func __safeDI_anotherMBuilder(__safeDI_entered: __safeDI_Entered<S0_AnotherFormM.SafeDIMockConfiguration>) -> S0_AnotherFormM {
				            let anotherG: S0_AnotherFormG = __safeDI_anotherG(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.anotherG))
				            return S0_AnotherFormM(anotherG: anotherG)
				        }
				        func __safeDI_anotherA(anotherX: (any S0_AnotherFormP)?, safeDIOverrides: S0_AnotherFormA.SafeDIMockConfiguration) -> S0_AnotherFormA {
				            let anotherD = if let safeDIBuilder = safeDIOverrides.anotherD { safeDIBuilder(anotherW) } else { S0_AnotherFormD(anotherW: anotherW) }
				            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(anotherX, anotherD) } else { S0_AnotherFormA(anotherX: anotherX, anotherD: anotherD) }
				        }
				        func __safeDI_anotherH(safeDIOverrides: S0_AnotherFormH.SafeDIMockConfiguration) -> S0_AnotherFormH {
				            let anotherX: any S0_AnotherFormP = if let safeDIBuilder = safeDIOverrides.anotherX { safeDIBuilder() } else { S0_AnotherFormX() }
				            let anotherA: S0_AnotherFormA = __safeDI_anotherA(anotherX: anotherX, safeDIOverrides: safeDIOverrides.anotherA)
				            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(anotherX, anotherA) } else { S0_AnotherFormH(anotherX: anotherX, anotherA: anotherA) }
				        }
				        let anotherG: S0_AnotherFormG = __safeDI_anotherG(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.anotherG))
				        return S0_AnotherFormM(anotherG: anotherG)
				    }
				}
				#endif

				#if DEBUG
				extension S0_AnotherFormM {
				    /// Configuration for how this type is constructed within a mock tree.
				    struct SafeDIMockConfiguration {
				        init(
				            anotherG: S0_AnotherFormG.SafeDIMockConfiguration = .init(),
				            _ safeDIBuilder: ((S0_AnotherFormG) -> S0_AnotherFormM)? = nil
				        ) {
				            __safeDI_storage = __safeDI_Storage(
				                anotherG: anotherG,
				                safeDIBuilder: safeDIBuilder
				            )
				        }

				        var anotherG: S0_AnotherFormG.SafeDIMockConfiguration { __safeDI_storage.anotherG }
				        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
				        var safeDIBuilder: ((S0_AnotherFormG) -> S0_AnotherFormM)? { __safeDI_storage.safeDIBuilder }

				        private let __safeDI_storage: __safeDI_Storage

				        private final class __safeDI_Storage {
				            init(
				                anotherG: S0_AnotherFormG.SafeDIMockConfiguration,
				                safeDIBuilder: ((S0_AnotherFormG) -> S0_AnotherFormM)?
				            ) {
				                self.anotherG = anotherG
				                self.safeDIBuilder = safeDIBuilder
				            }

				            let anotherG: S0_AnotherFormG.SafeDIMockConfiguration
				            let safeDIBuilder: ((S0_AnotherFormG) -> S0_AnotherFormM)?
				        }
				    }
				}
				#endif
				""",
				"F024+SafeDIMock.swift": """
				// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
				// Any modifications made to this file will be overwritten on subsequent builds.
				// Please refrain from editing this file directly.

				#if DEBUG
				extension S0_AnotherFormG {
				    /// Overrides for the mock dependency tree.
				    struct SafeDIOverrides {
				        init(
				            anotherC: S0_AnotherFormC.SafeDIMockConfiguration = .init(),
				            anotherA: S0_AnotherFormA.SafeDIMockConfiguration = .init(),
				            anotherH: S0_AnotherFormH.SafeDIMockConfiguration = .init(),
				            anotherW: (any S0_AnotherFormP)? = nil,
				            anotherX_S0_AnotherFormP: (any S0_AnotherFormP)? = nil,
				            anotherX_S0_AnotherFormX: S0_AnotherFormX? = nil
				        ) {
				            __safeDI_storage = __safeDI_Storage(
				                anotherC: anotherC,
				                anotherA: anotherA,
				                anotherH: anotherH
				            )
				            self.anotherW = anotherW
				            self.anotherX_S0_AnotherFormP = anotherX_S0_AnotherFormP
				            self.anotherX_S0_AnotherFormX = anotherX_S0_AnotherFormX
				        }

				        var anotherC: S0_AnotherFormC.SafeDIMockConfiguration { __safeDI_storage.anotherC }
				        var anotherA: S0_AnotherFormA.SafeDIMockConfiguration { __safeDI_storage.anotherA }
				        var anotherH: S0_AnotherFormH.SafeDIMockConfiguration { __safeDI_storage.anotherH }
				        let anotherW: (any S0_AnotherFormP)?
				        let anotherX_S0_AnotherFormP: (any S0_AnotherFormP)?
				        let anotherX_S0_AnotherFormX: S0_AnotherFormX?

				        private let __safeDI_storage: __safeDI_Storage

				        private final class __safeDI_Storage {
				            init(
				                anotherC: S0_AnotherFormC.SafeDIMockConfiguration,
				                anotherA: S0_AnotherFormA.SafeDIMockConfiguration,
				                anotherH: S0_AnotherFormH.SafeDIMockConfiguration
				            ) {
				                self.anotherC = anotherC
				                self.anotherA = anotherA
				                self.anotherH = anotherH
				            }

				            let anotherC: S0_AnotherFormC.SafeDIMockConfiguration
				            let anotherA: S0_AnotherFormA.SafeDIMockConfiguration
				            let anotherH: S0_AnotherFormH.SafeDIMockConfiguration
				        }
				    }

				    static func mock(
				        safeDIOverrides: SafeDIOverrides = .init()
				    ) -> S0_AnotherFormG {
				        let anotherW: (any S0_AnotherFormP)? = safeDIOverrides.anotherW
				        let anotherX_S0_AnotherFormP: (any S0_AnotherFormP)? = safeDIOverrides.anotherX_S0_AnotherFormP
				        let anotherX_S0_AnotherFormX: S0_AnotherFormX? = safeDIOverrides.anotherX_S0_AnotherFormX
				        let anotherX: S0_AnotherFormX? = anotherX_S0_AnotherFormX
				        let __safeDI_entered = __safeDI_Entered(configuration: ())
				        func __safeDI_anotherC(__safeDI_entered: __safeDI_Entered<S0_AnotherFormC.SafeDIMockConfiguration>) -> S0_AnotherFormC {
				            let anotherMBuilder = Instantiator<S0_AnotherFormM> { __safeDI_anotherMBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.anotherMBuilder)) }
				            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(anotherMBuilder) } else { S0_AnotherFormC(anotherMBuilder: anotherMBuilder) }
				        }
				        func __safeDI_anotherMBuilder(__safeDI_entered: __safeDI_Entered<S0_AnotherFormM.SafeDIMockConfiguration>) -> S0_AnotherFormM {
				            let anotherG: S0_AnotherFormG = __safeDI_anotherG(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.anotherG))
				            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(anotherG) } else { S0_AnotherFormM(anotherG: anotherG) }
				        }
				        func __safeDI_anotherG(__safeDI_entered: __safeDI_Entered<S0_AnotherFormG.SafeDIMockConfiguration>) -> S0_AnotherFormG {
				            let anotherX: S0_AnotherFormX? = anotherX_S0_AnotherFormX
				            let anotherC: S0_AnotherFormC = __safeDI_anotherC(__safeDI_entered: __safeDI_entered.entering(0, S0_AnotherFormC.SafeDIMockConfiguration()))
				            let anotherA: S0_AnotherFormA = __safeDI_anotherA(anotherX: anotherX_S0_AnotherFormP, safeDIOverrides: __safeDI_entered.configuration.anotherA)
				            let anotherH: S0_AnotherFormH = __safeDI_anotherH(safeDIOverrides: __safeDI_entered.configuration.anotherH)
				            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(anotherX, anotherC, anotherA, anotherH) } else { S0_AnotherFormG(anotherX: anotherX, anotherC: anotherC, anotherA: anotherA, anotherH: anotherH) }
				        }
				        func __safeDI_anotherA(anotherX: (any S0_AnotherFormP)?, safeDIOverrides: S0_AnotherFormA.SafeDIMockConfiguration) -> S0_AnotherFormA {
				            let anotherD = if let safeDIBuilder = safeDIOverrides.anotherD { safeDIBuilder(anotherW) } else { S0_AnotherFormD(anotherW: anotherW) }
				            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(anotherX, anotherD) } else { S0_AnotherFormA(anotherX: anotherX, anotherD: anotherD) }
				        }
				        func __safeDI_anotherH(safeDIOverrides: S0_AnotherFormH.SafeDIMockConfiguration) -> S0_AnotherFormH {
				            let anotherX: any S0_AnotherFormP = if let safeDIBuilder = safeDIOverrides.anotherX { safeDIBuilder() } else { S0_AnotherFormX() }
				            let anotherA: S0_AnotherFormA = __safeDI_anotherA(anotherX: anotherX, safeDIOverrides: safeDIOverrides.anotherA)
				            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(anotherX, anotherA) } else { S0_AnotherFormH(anotherX: anotherX, anotherA: anotherA) }
				        }
				        let anotherC: S0_AnotherFormC = __safeDI_anotherC(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.anotherC))
				        let anotherA: S0_AnotherFormA = __safeDI_anotherA(anotherX: anotherX_S0_AnotherFormP, safeDIOverrides: safeDIOverrides.anotherA)
				        let anotherH: S0_AnotherFormH = __safeDI_anotherH(safeDIOverrides: safeDIOverrides.anotherH)
				        return S0_AnotherFormG(anotherX: anotherX, anotherC: anotherC, anotherA: anotherA, anotherH: anotherH)
				    }
				}
				#endif

				#if DEBUG
				extension S0_AnotherFormG {
				    /// Configuration for how this type is constructed within a mock tree.
				    struct SafeDIMockConfiguration {
				        init(
				            anotherA: S0_AnotherFormA.SafeDIMockConfiguration = .init(),
				            anotherH: S0_AnotherFormH.SafeDIMockConfiguration = .init(),
				            _ safeDIBuilder: ((S0_AnotherFormX?, S0_AnotherFormC, S0_AnotherFormA, S0_AnotherFormH) -> S0_AnotherFormG)? = nil
				        ) {
				            __safeDI_storage = __safeDI_Storage(
				                anotherA: anotherA,
				                anotherH: anotherH,
				                safeDIBuilder: safeDIBuilder
				            )
				        }

				        var anotherA: S0_AnotherFormA.SafeDIMockConfiguration { __safeDI_storage.anotherA }
				        var anotherH: S0_AnotherFormH.SafeDIMockConfiguration { __safeDI_storage.anotherH }
				        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
				        var safeDIBuilder: ((S0_AnotherFormX?, S0_AnotherFormC, S0_AnotherFormA, S0_AnotherFormH) -> S0_AnotherFormG)? { __safeDI_storage.safeDIBuilder }

				        private let __safeDI_storage: __safeDI_Storage

				        private final class __safeDI_Storage {
				            init(
				                anotherA: S0_AnotherFormA.SafeDIMockConfiguration,
				                anotherH: S0_AnotherFormH.SafeDIMockConfiguration,
				                safeDIBuilder: ((S0_AnotherFormX?, S0_AnotherFormC, S0_AnotherFormA, S0_AnotherFormH) -> S0_AnotherFormG)?
				            ) {
				                self.anotherA = anotherA
				                self.anotherH = anotherH
				                self.safeDIBuilder = safeDIBuilder
				            }

				            let anotherA: S0_AnotherFormA.SafeDIMockConfiguration
				            let anotherH: S0_AnotherFormH.SafeDIMockConfiguration
				            let safeDIBuilder: ((S0_AnotherFormX?, S0_AnotherFormC, S0_AnotherFormA, S0_AnotherFormH) -> S0_AnotherFormG)?
				        }
				    }
				}
				#endif
				""",
				"F025+SafeDIMock.swift": """
				// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
				// Any modifications made to this file will be overwritten on subsequent builds.
				// Please refrain from editing this file directly.

				#if DEBUG
				extension S0_AnotherFormH {
				    /// Overrides for the mock dependency tree.
				    struct SafeDIOverrides {
				        init(
				            anotherX: (() -> any S0_AnotherFormP)? = nil,
				            anotherA: S0_AnotherFormA.SafeDIMockConfiguration = .init(),
				            anotherW: (any S0_AnotherFormP)? = nil
				        ) {
				            __safeDI_storage = __safeDI_Storage(
				                anotherX: anotherX,
				                anotherA: anotherA
				            )
				            self.anotherW = anotherW
				        }

				        var anotherX: (() -> any S0_AnotherFormP)? { __safeDI_storage.anotherX }
				        var anotherA: S0_AnotherFormA.SafeDIMockConfiguration { __safeDI_storage.anotherA }
				        let anotherW: (any S0_AnotherFormP)?

				        private let __safeDI_storage: __safeDI_Storage

				        private final class __safeDI_Storage {
				            init(
				                anotherX: (() -> any S0_AnotherFormP)?,
				                anotherA: S0_AnotherFormA.SafeDIMockConfiguration
				            ) {
				                self.anotherX = anotherX
				                self.anotherA = anotherA
				            }

				            let anotherX: (() -> any S0_AnotherFormP)?
				            let anotherA: S0_AnotherFormA.SafeDIMockConfiguration
				        }
				    }

				    static func mock(
				        safeDIOverrides: SafeDIOverrides = .init()
				    ) -> S0_AnotherFormH {
				        let anotherW: (any S0_AnotherFormP)? = safeDIOverrides.anotherW
				        let anotherX: any S0_AnotherFormP = if let safeDIBuilder = safeDIOverrides.anotherX { safeDIBuilder() } else { S0_AnotherFormX() }
				        func __safeDI_anotherA(safeDIOverrides: S0_AnotherFormA.SafeDIMockConfiguration) -> S0_AnotherFormA {
				            let anotherD = if let safeDIBuilder = safeDIOverrides.anotherD { safeDIBuilder(anotherW) } else { S0_AnotherFormD(anotherW: anotherW) }
				            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(anotherX, anotherD) } else { S0_AnotherFormA(anotherX: anotherX, anotherD: anotherD) }
				        }
				        let anotherA: S0_AnotherFormA = __safeDI_anotherA(safeDIOverrides: safeDIOverrides.anotherA)
				        return S0_AnotherFormH(anotherX: anotherX, anotherA: anotherA)
				    }
				}
				#endif

				#if DEBUG
				extension S0_AnotherFormH {
				    /// Configuration for how this type is constructed within a mock tree.
				    struct SafeDIMockConfiguration {
				        init(
				            anotherX: (() -> any S0_AnotherFormP)? = nil,
				            anotherA: S0_AnotherFormA.SafeDIMockConfiguration = .init(),
				            _ safeDIBuilder: ((any S0_AnotherFormP, S0_AnotherFormA) -> S0_AnotherFormH)? = nil
				        ) {
				            __safeDI_storage = __safeDI_Storage(
				                anotherX: anotherX,
				                anotherA: anotherA,
				                safeDIBuilder: safeDIBuilder
				            )
				        }

				        var anotherX: (() -> any S0_AnotherFormP)? { __safeDI_storage.anotherX }
				        var anotherA: S0_AnotherFormA.SafeDIMockConfiguration { __safeDI_storage.anotherA }
				        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
				        var safeDIBuilder: ((any S0_AnotherFormP, S0_AnotherFormA) -> S0_AnotherFormH)? { __safeDI_storage.safeDIBuilder }

				        private let __safeDI_storage: __safeDI_Storage

				        private final class __safeDI_Storage {
				            init(
				                anotherX: (() -> any S0_AnotherFormP)?,
				                anotherA: S0_AnotherFormA.SafeDIMockConfiguration,
				                safeDIBuilder: ((any S0_AnotherFormP, S0_AnotherFormA) -> S0_AnotherFormH)?
				            ) {
				                self.anotherX = anotherX
				                self.anotherA = anotherA
				                self.safeDIBuilder = safeDIBuilder
				            }

				            let anotherX: (() -> any S0_AnotherFormP)?
				            let anotherA: S0_AnotherFormA.SafeDIMockConfiguration
				            let safeDIBuilder: ((any S0_AnotherFormP, S0_AnotherFormA) -> S0_AnotherFormH)?
				        }
				    }
				}
				#endif
				""",
				"F026+SafeDIMock.swift": """
				// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
				// Any modifications made to this file will be overwritten on subsequent builds.
				// Please refrain from editing this file directly.

				#if DEBUG
				extension S0_AnotherFormA {
				    /// Overrides for the mock dependency tree.
				    struct SafeDIOverrides {
				        init(
				            anotherD: (((any S0_AnotherFormP)?) -> S0_AnotherFormD)? = nil,
				            anotherW: (any S0_AnotherFormP)? = nil,
				            anotherX: (any S0_AnotherFormP)? = nil
				        ) {
				            __safeDI_storage = __safeDI_Storage(
				                anotherD: anotherD
				            )
				            self.anotherW = anotherW
				            self.anotherX = anotherX
				        }

				        var anotherD: (((any S0_AnotherFormP)?) -> S0_AnotherFormD)? { __safeDI_storage.anotherD }
				        let anotherW: (any S0_AnotherFormP)?
				        let anotherX: (any S0_AnotherFormP)?

				        private let __safeDI_storage: __safeDI_Storage

				        private final class __safeDI_Storage {
				            init(
				                anotherD: (((any S0_AnotherFormP)?) -> S0_AnotherFormD)?
				            ) {
				                self.anotherD = anotherD
				            }

				            let anotherD: (((any S0_AnotherFormP)?) -> S0_AnotherFormD)?
				        }
				    }

				    static func mock(
				        safeDIOverrides: SafeDIOverrides = .init()
				    ) -> S0_AnotherFormA {
				        let anotherW: (any S0_AnotherFormP)? = safeDIOverrides.anotherW
				        let anotherX: (any S0_AnotherFormP)? = safeDIOverrides.anotherX
				        let anotherD = if let safeDIBuilder = safeDIOverrides.anotherD { safeDIBuilder(anotherW) } else { S0_AnotherFormD(anotherW: anotherW) }
				        return S0_AnotherFormA(anotherX: anotherX, anotherD: anotherD)
				    }
				}
				#endif

				#if DEBUG
				extension S0_AnotherFormA {
				    /// Configuration for how this type is constructed within a mock tree.
				    struct SafeDIMockConfiguration {
				        init(
				            anotherD: (((any S0_AnotherFormP)?) -> S0_AnotherFormD)? = nil,
				            _ safeDIBuilder: (((any S0_AnotherFormP)?, S0_AnotherFormD) -> S0_AnotherFormA)? = nil
				        ) {
				            __safeDI_storage = __safeDI_Storage(
				                anotherD: anotherD,
				                safeDIBuilder: safeDIBuilder
				            )
				        }

				        var anotherD: (((any S0_AnotherFormP)?) -> S0_AnotherFormD)? { __safeDI_storage.anotherD }
				        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
				        var safeDIBuilder: (((any S0_AnotherFormP)?, S0_AnotherFormD) -> S0_AnotherFormA)? { __safeDI_storage.safeDIBuilder }

				        private let __safeDI_storage: __safeDI_Storage

				        private final class __safeDI_Storage {
				            init(
				                anotherD: (((any S0_AnotherFormP)?) -> S0_AnotherFormD)?,
				                safeDIBuilder: (((any S0_AnotherFormP)?, S0_AnotherFormD) -> S0_AnotherFormA)?
				            ) {
				                self.anotherD = anotherD
				                self.safeDIBuilder = safeDIBuilder
				            }

				            let anotherD: (((any S0_AnotherFormP)?) -> S0_AnotherFormD)?
				            let safeDIBuilder: (((any S0_AnotherFormP)?, S0_AnotherFormD) -> S0_AnotherFormA)?
				        }
				    }
				}
				#endif
				""",
			]
		} else {
			[
				"F022+SafeDIMock.swift": """
				// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
				// Any modifications made to this file will be overwritten on subsequent builds.
				// Please refrain from editing this file directly.

				#if DEBUG
				extension S1_AnotherFormM {
				    /// Overrides for the mock dependency tree.
				    struct SafeDIOverrides {
				        init(
				            anotherG: S1_AnotherFormG.SafeDIMockConfiguration = .init(),
				            anotherZ: S1_AnotherFormZ.SafeDIMockConfiguration = .init(),
				            anotherW: (any S1_AnotherFormP)? = nil,
				            anotherX_S1_AnotherFormP: (any S1_AnotherFormP)? = nil,
				            anotherX_S1_AnotherFormX: S1_AnotherFormX? = nil
				        ) {
				            __safeDI_storage = __safeDI_Storage(
				                anotherG: anotherG,
				                anotherZ: anotherZ
				            )
				            self.anotherW = anotherW
				            self.anotherX_S1_AnotherFormP = anotherX_S1_AnotherFormP
				            self.anotherX_S1_AnotherFormX = anotherX_S1_AnotherFormX
				        }

				        var anotherG: S1_AnotherFormG.SafeDIMockConfiguration { __safeDI_storage.anotherG }
				        var anotherZ: S1_AnotherFormZ.SafeDIMockConfiguration { __safeDI_storage.anotherZ }
				        let anotherW: (any S1_AnotherFormP)?
				        let anotherX_S1_AnotherFormP: (any S1_AnotherFormP)?
				        let anotherX_S1_AnotherFormX: S1_AnotherFormX?

				        private let __safeDI_storage: __safeDI_Storage

				        private final class __safeDI_Storage {
				            init(
				                anotherG: S1_AnotherFormG.SafeDIMockConfiguration,
				                anotherZ: S1_AnotherFormZ.SafeDIMockConfiguration
				            ) {
				                self.anotherG = anotherG
				                self.anotherZ = anotherZ
				            }

				            let anotherG: S1_AnotherFormG.SafeDIMockConfiguration
				            let anotherZ: S1_AnotherFormZ.SafeDIMockConfiguration
				        }
				    }

				    static func mock(
				        safeDIOverrides: SafeDIOverrides = .init()
				    ) -> S1_AnotherFormM {
				        let anotherW: (any S1_AnotherFormP)? = safeDIOverrides.anotherW
				        let anotherX_S1_AnotherFormP: (any S1_AnotherFormP)? = safeDIOverrides.anotherX_S1_AnotherFormP
				        let anotherX_S1_AnotherFormX: S1_AnotherFormX? = safeDIOverrides.anotherX_S1_AnotherFormX
				        let __safeDI_entered = __safeDI_Entered(configuration: ())
				        func __safeDI_anotherA(anotherX: (any S1_AnotherFormP)?, safeDIOverrides: S1_AnotherFormA.SafeDIMockConfiguration) -> S1_AnotherFormA {
				            let anotherD = if let safeDIBuilder = safeDIOverrides.anotherD { safeDIBuilder(anotherW) } else { S1_AnotherFormD(anotherW: anotherW) }
				            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(anotherX, anotherD) } else { S1_AnotherFormA(anotherX: anotherX, anotherD: anotherD) }
				        }
				        func __safeDI_anotherH(safeDIOverrides: S1_AnotherFormH.SafeDIMockConfiguration) -> S1_AnotherFormH {
				            let anotherX: any S1_AnotherFormP = if let safeDIBuilder = safeDIOverrides.anotherX { safeDIBuilder() } else { S1_AnotherFormX() }
				            let anotherA: S1_AnotherFormA = __safeDI_anotherA(anotherX: anotherX, safeDIOverrides: safeDIOverrides.anotherA)
				            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(anotherX, anotherA) } else { S1_AnotherFormH(anotherX: anotherX, anotherA: anotherA) }
				        }
				        func __safeDI_anotherG(safeDIOverrides: S1_AnotherFormG.SafeDIMockConfiguration) -> S1_AnotherFormG {
				            let anotherX: S1_AnotherFormX? = anotherX_S1_AnotherFormX
				            let anotherA: S1_AnotherFormA = __safeDI_anotherA(anotherX: anotherX_S1_AnotherFormP, safeDIOverrides: safeDIOverrides.anotherA)
				            let anotherH: S1_AnotherFormH = __safeDI_anotherH(safeDIOverrides: safeDIOverrides.anotherH)
				            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(anotherX, anotherA, anotherH) } else { S1_AnotherFormG(anotherX: anotherX, anotherA: anotherA, anotherH: anotherH) }
				        }
				        let anotherG: S1_AnotherFormG = __safeDI_anotherG(safeDIOverrides: safeDIOverrides.anotherG)
				        func __safeDI_anotherZ(__safeDI_entered: __safeDI_Entered<S1_AnotherFormZ.SafeDIMockConfiguration>) -> S1_AnotherFormZ {
				            let anotherZ2: S1_AnotherFormZ2 = __safeDI_anotherZ2(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.anotherZ2))
				            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(anotherZ2) } else { S1_AnotherFormZ(anotherZ2: anotherZ2) }
				        }
				        func __safeDI_anotherZ2(__safeDI_entered: __safeDI_Entered<S1_AnotherFormZ2.SafeDIMockConfiguration>) -> S1_AnotherFormZ2 {
				            let anotherZBuilder = Instantiator<S1_AnotherFormZ> { __safeDI_anotherZ(__safeDI_entered: __safeDI_entered.entering(1, S1_AnotherFormZ.SafeDIMockConfiguration(), nearestOfType: true)) }
				            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(anotherZBuilder) } else { S1_AnotherFormZ2(anotherZBuilder: anotherZBuilder) }
				        }
				        let anotherZ: S1_AnotherFormZ = __safeDI_anotherZ(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.anotherZ))
				        return S1_AnotherFormM(anotherG: anotherG, anotherZ: anotherZ)
				    }
				}
				#endif
				""",
				"F023+SafeDIMock.swift": """
				// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
				// Any modifications made to this file will be overwritten on subsequent builds.
				// Please refrain from editing this file directly.

				#if DEBUG
				extension S1_AnotherFormG {
				    /// Overrides for the mock dependency tree.
				    struct SafeDIOverrides {
				        init(
				            anotherA: S1_AnotherFormA.SafeDIMockConfiguration = .init(),
				            anotherH: S1_AnotherFormH.SafeDIMockConfiguration = .init(),
				            anotherW: (any S1_AnotherFormP)? = nil,
				            anotherX_S1_AnotherFormP: (any S1_AnotherFormP)? = nil,
				            anotherX_S1_AnotherFormX: S1_AnotherFormX? = nil
				        ) {
				            __safeDI_storage = __safeDI_Storage(
				                anotherA: anotherA,
				                anotherH: anotherH
				            )
				            self.anotherW = anotherW
				            self.anotherX_S1_AnotherFormP = anotherX_S1_AnotherFormP
				            self.anotherX_S1_AnotherFormX = anotherX_S1_AnotherFormX
				        }

				        var anotherA: S1_AnotherFormA.SafeDIMockConfiguration { __safeDI_storage.anotherA }
				        var anotherH: S1_AnotherFormH.SafeDIMockConfiguration { __safeDI_storage.anotherH }
				        let anotherW: (any S1_AnotherFormP)?
				        let anotherX_S1_AnotherFormP: (any S1_AnotherFormP)?
				        let anotherX_S1_AnotherFormX: S1_AnotherFormX?

				        private let __safeDI_storage: __safeDI_Storage

				        private final class __safeDI_Storage {
				            init(
				                anotherA: S1_AnotherFormA.SafeDIMockConfiguration,
				                anotherH: S1_AnotherFormH.SafeDIMockConfiguration
				            ) {
				                self.anotherA = anotherA
				                self.anotherH = anotherH
				            }

				            let anotherA: S1_AnotherFormA.SafeDIMockConfiguration
				            let anotherH: S1_AnotherFormH.SafeDIMockConfiguration
				        }
				    }

				    static func mock(
				        safeDIOverrides: SafeDIOverrides = .init()
				    ) -> S1_AnotherFormG {
				        let anotherW: (any S1_AnotherFormP)? = safeDIOverrides.anotherW
				        let anotherX_S1_AnotherFormP: (any S1_AnotherFormP)? = safeDIOverrides.anotherX_S1_AnotherFormP
				        let anotherX_S1_AnotherFormX: S1_AnotherFormX? = safeDIOverrides.anotherX_S1_AnotherFormX
				        let anotherX: S1_AnotherFormX? = anotherX_S1_AnotherFormX
				        func __safeDI_anotherA(anotherX: (any S1_AnotherFormP)?, safeDIOverrides: S1_AnotherFormA.SafeDIMockConfiguration) -> S1_AnotherFormA {
				            let anotherD = if let safeDIBuilder = safeDIOverrides.anotherD { safeDIBuilder(anotherW) } else { S1_AnotherFormD(anotherW: anotherW) }
				            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(anotherX, anotherD) } else { S1_AnotherFormA(anotherX: anotherX, anotherD: anotherD) }
				        }
				        let anotherA: S1_AnotherFormA = __safeDI_anotherA(anotherX: anotherX_S1_AnotherFormP, safeDIOverrides: safeDIOverrides.anotherA)
				        func __safeDI_anotherH(safeDIOverrides: S1_AnotherFormH.SafeDIMockConfiguration) -> S1_AnotherFormH {
				            let anotherX: any S1_AnotherFormP = if let safeDIBuilder = safeDIOverrides.anotherX { safeDIBuilder() } else { S1_AnotherFormX() }
				            let anotherA: S1_AnotherFormA = __safeDI_anotherA(anotherX: anotherX, safeDIOverrides: safeDIOverrides.anotherA)
				            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(anotherX, anotherA) } else { S1_AnotherFormH(anotherX: anotherX, anotherA: anotherA) }
				        }
				        let anotherH: S1_AnotherFormH = __safeDI_anotherH(safeDIOverrides: safeDIOverrides.anotherH)
				        return S1_AnotherFormG(anotherX: anotherX, anotherA: anotherA, anotherH: anotherH)
				    }
				}
				#endif

				#if DEBUG
				extension S1_AnotherFormG {
				    /// Configuration for how this type is constructed within a mock tree.
				    struct SafeDIMockConfiguration {
				        init(
				            anotherA: S1_AnotherFormA.SafeDIMockConfiguration = .init(),
				            anotherH: S1_AnotherFormH.SafeDIMockConfiguration = .init(),
				            _ safeDIBuilder: ((S1_AnotherFormX?, S1_AnotherFormA, S1_AnotherFormH) -> S1_AnotherFormG)? = nil
				        ) {
				            __safeDI_storage = __safeDI_Storage(
				                anotherA: anotherA,
				                anotherH: anotherH,
				                safeDIBuilder: safeDIBuilder
				            )
				        }

				        var anotherA: S1_AnotherFormA.SafeDIMockConfiguration { __safeDI_storage.anotherA }
				        var anotherH: S1_AnotherFormH.SafeDIMockConfiguration { __safeDI_storage.anotherH }
				        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
				        var safeDIBuilder: ((S1_AnotherFormX?, S1_AnotherFormA, S1_AnotherFormH) -> S1_AnotherFormG)? { __safeDI_storage.safeDIBuilder }

				        private let __safeDI_storage: __safeDI_Storage

				        private final class __safeDI_Storage {
				            init(
				                anotherA: S1_AnotherFormA.SafeDIMockConfiguration,
				                anotherH: S1_AnotherFormH.SafeDIMockConfiguration,
				                safeDIBuilder: ((S1_AnotherFormX?, S1_AnotherFormA, S1_AnotherFormH) -> S1_AnotherFormG)?
				            ) {
				                self.anotherA = anotherA
				                self.anotherH = anotherH
				                self.safeDIBuilder = safeDIBuilder
				            }

				            let anotherA: S1_AnotherFormA.SafeDIMockConfiguration
				            let anotherH: S1_AnotherFormH.SafeDIMockConfiguration
				            let safeDIBuilder: ((S1_AnotherFormX?, S1_AnotherFormA, S1_AnotherFormH) -> S1_AnotherFormG)?
				        }
				    }
				}
				#endif
				""",
				"F024+SafeDIMock.swift": """
				// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
				// Any modifications made to this file will be overwritten on subsequent builds.
				// Please refrain from editing this file directly.

				#if DEBUG
				extension S1_AnotherFormH {
				    /// Overrides for the mock dependency tree.
				    struct SafeDIOverrides {
				        init(
				            anotherX: (() -> any S1_AnotherFormP)? = nil,
				            anotherA: S1_AnotherFormA.SafeDIMockConfiguration = .init(),
				            anotherW: (any S1_AnotherFormP)? = nil
				        ) {
				            __safeDI_storage = __safeDI_Storage(
				                anotherX: anotherX,
				                anotherA: anotherA
				            )
				            self.anotherW = anotherW
				        }

				        var anotherX: (() -> any S1_AnotherFormP)? { __safeDI_storage.anotherX }
				        var anotherA: S1_AnotherFormA.SafeDIMockConfiguration { __safeDI_storage.anotherA }
				        let anotherW: (any S1_AnotherFormP)?

				        private let __safeDI_storage: __safeDI_Storage

				        private final class __safeDI_Storage {
				            init(
				                anotherX: (() -> any S1_AnotherFormP)?,
				                anotherA: S1_AnotherFormA.SafeDIMockConfiguration
				            ) {
				                self.anotherX = anotherX
				                self.anotherA = anotherA
				            }

				            let anotherX: (() -> any S1_AnotherFormP)?
				            let anotherA: S1_AnotherFormA.SafeDIMockConfiguration
				        }
				    }

				    static func mock(
				        safeDIOverrides: SafeDIOverrides = .init()
				    ) -> S1_AnotherFormH {
				        let anotherW: (any S1_AnotherFormP)? = safeDIOverrides.anotherW
				        let anotherX: any S1_AnotherFormP = if let safeDIBuilder = safeDIOverrides.anotherX { safeDIBuilder() } else { S1_AnotherFormX() }
				        func __safeDI_anotherA(safeDIOverrides: S1_AnotherFormA.SafeDIMockConfiguration) -> S1_AnotherFormA {
				            let anotherD = if let safeDIBuilder = safeDIOverrides.anotherD { safeDIBuilder(anotherW) } else { S1_AnotherFormD(anotherW: anotherW) }
				            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(anotherX, anotherD) } else { S1_AnotherFormA(anotherX: anotherX, anotherD: anotherD) }
				        }
				        let anotherA: S1_AnotherFormA = __safeDI_anotherA(safeDIOverrides: safeDIOverrides.anotherA)
				        return S1_AnotherFormH(anotherX: anotherX, anotherA: anotherA)
				    }
				}
				#endif

				#if DEBUG
				extension S1_AnotherFormH {
				    /// Configuration for how this type is constructed within a mock tree.
				    struct SafeDIMockConfiguration {
				        init(
				            anotherX: (() -> any S1_AnotherFormP)? = nil,
				            anotherA: S1_AnotherFormA.SafeDIMockConfiguration = .init(),
				            _ safeDIBuilder: ((any S1_AnotherFormP, S1_AnotherFormA) -> S1_AnotherFormH)? = nil
				        ) {
				            __safeDI_storage = __safeDI_Storage(
				                anotherX: anotherX,
				                anotherA: anotherA,
				                safeDIBuilder: safeDIBuilder
				            )
				        }

				        var anotherX: (() -> any S1_AnotherFormP)? { __safeDI_storage.anotherX }
				        var anotherA: S1_AnotherFormA.SafeDIMockConfiguration { __safeDI_storage.anotherA }
				        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
				        var safeDIBuilder: ((any S1_AnotherFormP, S1_AnotherFormA) -> S1_AnotherFormH)? { __safeDI_storage.safeDIBuilder }

				        private let __safeDI_storage: __safeDI_Storage

				        private final class __safeDI_Storage {
				            init(
				                anotherX: (() -> any S1_AnotherFormP)?,
				                anotherA: S1_AnotherFormA.SafeDIMockConfiguration,
				                safeDIBuilder: ((any S1_AnotherFormP, S1_AnotherFormA) -> S1_AnotherFormH)?
				            ) {
				                self.anotherX = anotherX
				                self.anotherA = anotherA
				                self.safeDIBuilder = safeDIBuilder
				            }

				            let anotherX: (() -> any S1_AnotherFormP)?
				            let anotherA: S1_AnotherFormA.SafeDIMockConfiguration
				            let safeDIBuilder: ((any S1_AnotherFormP, S1_AnotherFormA) -> S1_AnotherFormH)?
				        }
				    }
				}
				#endif
				""",
				"F025+SafeDIMock.swift": """
				// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
				// Any modifications made to this file will be overwritten on subsequent builds.
				// Please refrain from editing this file directly.

				#if DEBUG
				extension S1_AnotherFormA {
				    /// Overrides for the mock dependency tree.
				    struct SafeDIOverrides {
				        init(
				            anotherD: (((any S1_AnotherFormP)?) -> S1_AnotherFormD)? = nil,
				            anotherW: (any S1_AnotherFormP)? = nil,
				            anotherX: (any S1_AnotherFormP)? = nil
				        ) {
				            __safeDI_storage = __safeDI_Storage(
				                anotherD: anotherD
				            )
				            self.anotherW = anotherW
				            self.anotherX = anotherX
				        }

				        var anotherD: (((any S1_AnotherFormP)?) -> S1_AnotherFormD)? { __safeDI_storage.anotherD }
				        let anotherW: (any S1_AnotherFormP)?
				        let anotherX: (any S1_AnotherFormP)?

				        private let __safeDI_storage: __safeDI_Storage

				        private final class __safeDI_Storage {
				            init(
				                anotherD: (((any S1_AnotherFormP)?) -> S1_AnotherFormD)?
				            ) {
				                self.anotherD = anotherD
				            }

				            let anotherD: (((any S1_AnotherFormP)?) -> S1_AnotherFormD)?
				        }
				    }

				    static func mock(
				        safeDIOverrides: SafeDIOverrides = .init()
				    ) -> S1_AnotherFormA {
				        let anotherW: (any S1_AnotherFormP)? = safeDIOverrides.anotherW
				        let anotherX: (any S1_AnotherFormP)? = safeDIOverrides.anotherX
				        let anotherD = if let safeDIBuilder = safeDIOverrides.anotherD { safeDIBuilder(anotherW) } else { S1_AnotherFormD(anotherW: anotherW) }
				        return S1_AnotherFormA(anotherX: anotherX, anotherD: anotherD)
				    }
				}
				#endif

				#if DEBUG
				extension S1_AnotherFormA {
				    /// Configuration for how this type is constructed within a mock tree.
				    struct SafeDIMockConfiguration {
				        init(
				            anotherD: (((any S1_AnotherFormP)?) -> S1_AnotherFormD)? = nil,
				            _ safeDIBuilder: (((any S1_AnotherFormP)?, S1_AnotherFormD) -> S1_AnotherFormA)? = nil
				        ) {
				            __safeDI_storage = __safeDI_Storage(
				                anotherD: anotherD,
				                safeDIBuilder: safeDIBuilder
				            )
				        }

				        var anotherD: (((any S1_AnotherFormP)?) -> S1_AnotherFormD)? { __safeDI_storage.anotherD }
				        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
				        var safeDIBuilder: (((any S1_AnotherFormP)?, S1_AnotherFormD) -> S1_AnotherFormA)? { __safeDI_storage.safeDIBuilder }

				        private let __safeDI_storage: __safeDI_Storage

				        private final class __safeDI_Storage {
				            init(
				                anotherD: (((any S1_AnotherFormP)?) -> S1_AnotherFormD)?,
				                safeDIBuilder: (((any S1_AnotherFormP)?, S1_AnotherFormD) -> S1_AnotherFormA)?
				            ) {
				                self.anotherD = anotherD
				                self.safeDIBuilder = safeDIBuilder
				            }

				            let anotherD: (((any S1_AnotherFormP)?) -> S1_AnotherFormD)?
				            let safeDIBuilder: (((any S1_AnotherFormP)?, S1_AnotherFormD) -> S1_AnotherFormA)?
				        }
				    }
				}
				#endif
				""",
			]
		}
	}
}
