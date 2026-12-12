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

/// The hand-over table of a mock's loops of builders (`NodeRecords+LoopHandOver.swift`): for each member function that
/// makes a mate again, each mate it makes again and each call into the function, the source 2.4.5 reads the mate's
/// configuration from, the nearest declaration of the mate along the caller's own path. Where every call agrees on
/// `mock()`'s own field, the function reads it directly, and a level's value hands it, rather than a field another level's
/// value filled for another reader. Each mock's values equal the walk's.
struct SafeDIToolNodeRecordsMockLoopHandOverTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	/// A loop of `@Sendable` builders whose home is the mock root `T1`, which builds `t1Builder` and receives `t2Builder`
	/// and `t3Builder`, where `T2` builds `t1Builder` and `t2Builder` too. `T3`, which only the root builds, makes `T1`
	/// again, and `T1` makes `T2` again: 2.4.5 declares both functions in `mock()`'s body, so every call into them reads
	/// `mock()`'s own `t1Builder` and `t2Builder`, also beneath the `T1` and `T2` that `T2` builds. Both rebindings read
	/// those directly, not the struct `T2`'s function makes of its own fields, so the values equal the walk's.
	@Test
	mutating func mock_readsMockFieldInRebindings_whenLevelOfAnotherTypeBuildsSendableMembersUnderTheirLabels() async throws {
		let fixture = [
			"F0.swift": """
			@Instantiable(generateMock: true)
			public final class T1: Instantiable, Sendable {
			    public init(t1Builder: SendableInstantiator<T1>, t2Builder: SendableInstantiator<T2>, t3Builder: SendableInstantiator<T3>) {
			        self.t1Builder = t1Builder
			        self.t2Builder = t2Builder
			        self.t3Builder = t3Builder
			    }
			    @Instantiated let t1Builder: SendableInstantiator<T1>
			    @Received let t2Builder: SendableInstantiator<T2>
			    @Received let t3Builder: SendableInstantiator<T3>
			}
			""",
			"F1.swift": """
			@Instantiable
			public final class T2: Instantiable, Sendable {
			    public init(t1Builder: SendableInstantiator<T1>, t2Builder: SendableInstantiator<T2>) {
			        self.t1Builder = t1Builder
			        self.t2Builder = t2Builder
			    }
			    @Instantiated let t1Builder: SendableInstantiator<T1>
			    @Instantiated let t2Builder: SendableInstantiator<T2>
			}
			""",
			"F2.swift": """
			@Instantiable
			public final class T3: Instantiable, Sendable {
			    public init(t1Builder: SendableInstantiator<T1>) {
			        self.t1Builder = t1Builder
			    }
			    @Received let t1Builder: SendableInstantiator<T1>
			}
			""",
			"F3.swift": """
			public enum Hits {
			    nonisolated(unsafe) public static var value = 0
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		try? output.mockFiles["T1+SafeDIMock.swift"]?.write(toFile: "/root/routes/dc/gen/d2s1.out", atomically: true, encoding: .utf8) // TEMP
		#expect(output.mockFiles["T1+SafeDIMock.swift"] == """
		EXPECTED_D2S1
		""")
		let t1Override = ".init { t1Builder, t2Builder, t3Builder in Hits.value += 1; return T1(t1Builder: t1Builder, t2Builder: t2Builder, t3Builder: t3Builder) }"
		let t2Override = ".init { t1Builder, t2Builder in Hits.value += 1; return T2(t1Builder: t1Builder, t2Builder: t2Builder) }"
		let overrides = [
			"safeDIOverrides: .init(t1Builder: \(t1Override))",
			"safeDIOverrides: .init(t2Builder: \(t2Override))",
			"safeDIOverrides: .init(t2Builder: .init(t1Builder: \(t1Override)))",
		]
		let paths = [
			".t1Builder.instantiate().t2Builder.instantiate().t1Builder.instantiate().t2Builder.instantiate().t1Builder.instantiate().t3Builder.instantiate().t1Builder.instantiate()",
			".t2Builder.instantiate().t1Builder.instantiate().t3Builder.instantiate().t1Builder.instantiate()",
			".t2Builder.instantiate().t2Builder.instantiate().t1Builder.instantiate().t2Builder.instantiate()",
			".t3Builder.instantiate().t1Builder.instantiate().t2Builder.instantiate().t1Builder.instantiate()",
		]
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: paths.flatMap { path in
				overrides.map { override in
					DifferentialValueProbe(name: "\(override) reaches \(path)", expression: "{ let before = Hits.value; _ = T1.mock(\(override))\(path); return Hits.value - before }()")
				}
			},
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// The loop of `mock_readsMockFieldInRebindings_whenLevelOfAnotherTypeBuildsSendableMembersUnderTheirLabels` of plain
	/// builders, each type taking a default with a side effect: `T3`'s function, which 2.4.5 declares in `mock()`'s body,
	/// makes `T1` again of `mock()`'s own `t1Builder` beneath the `T1` that `T2` builds too, never of the struct `T2`'s
	/// function makes of its own `t1Builder`, so each stamp is made as many defaults after `mock()` begins as the walk's.
	@Test
	mutating func mock_readsMockFieldInRebinding_whenLevelOfAnotherTypeBuildsPlainMemberUnderItsLabel() async throws {
		let fixture = [
			"F0.swift": """
			public enum DefaultStampCount {
			    nonisolated(unsafe) public static var value = 0
			}

			public final class DefaultStamp: Sendable {
			    public let serial: Int
			    public init() {
			        DefaultStampCount.value += 1
			        serial = DefaultStampCount.value
			    }
			}
			""",
			"F1.swift": """
			@Instantiable(generateMock: true)
			public final class T1: Instantiable {
			    public let defaultStamp: DefaultStamp
			    public init(t1Builder: Instantiator<T1>, t2Builder: Instantiator<T2>, t3Builder: Instantiator<T3>, defaultStamp: DefaultStamp = DefaultStamp()) {
			        self.t1Builder = t1Builder
			        self.t2Builder = t2Builder
			        self.t3Builder = t3Builder
			        self.defaultStamp = defaultStamp
			    }
			    @Instantiated let t1Builder: Instantiator<T1>
			    @Received let t2Builder: Instantiator<T2>
			    @Received let t3Builder: Instantiator<T3>
			}
			""",
			"F2.swift": """
			@Instantiable
			public final class T2: Instantiable {
			    public let defaultStamp: DefaultStamp
			    public init(t1Builder: Instantiator<T1>, t2Builder: Instantiator<T2>, defaultStamp: DefaultStamp = DefaultStamp()) {
			        self.t1Builder = t1Builder
			        self.t2Builder = t2Builder
			        self.defaultStamp = defaultStamp
			    }
			    @Instantiated let t1Builder: Instantiator<T1>
			    @Instantiated let t2Builder: Instantiator<T2>
			}
			""",
			"F3.swift": """
			@Instantiable
			public final class T3: Instantiable {
			    public let defaultStamp: DefaultStamp
			    public init(t1Builder: Instantiator<T1>, defaultStamp: DefaultStamp = DefaultStamp()) {
			        self.t1Builder = t1Builder
			        self.defaultStamp = defaultStamp
			    }
			    @Received let t1Builder: Instantiator<T1>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		try? output.mockFiles["T1+SafeDIMock.swift"]?.write(toFile: "/root/routes/dc/gen/ad2.out", atomically: true, encoding: .utf8) // TEMP
		#expect(output.mockFiles["T1+SafeDIMock.swift"] == """
		EXPECTED_AD2
		""")
		let paths = [
			"",
			".t1Builder.instantiate().t2Builder.instantiate().t1Builder.instantiate().t3Builder.instantiate().t1Builder.instantiate()",
			".t2Builder.instantiate().t1Builder.instantiate().t3Builder.instantiate().t1Builder.instantiate()",
			".t3Builder.instantiate().t1Builder.instantiate().t2Builder.instantiate().t2Builder.instantiate()",
			".t2Builder.instantiate().t2Builder.instantiate().t1Builder.instantiate().t1Builder.instantiate()",
		]
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: paths.map { path in
				DifferentialValueProbe(name: "stamp of \(path)", expression: "{ let before = DefaultStampCount.value; return T1.mock()\(path).defaultStamp.serial - before }()")
			},
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// A ring of six builders, `M1` to `M6`, each receiving the next and `M6` the first, that the mock root and `H` both
	/// build: every member's function makes the next again of the value its caller handed it, `mock()`'s own fields where
	/// the root entered the ring and `H`'s where `H` did. Each call into a member reads its caller's, as 2.4.5's nested
	/// functions do, so no rebinding reads `mock()`'s own field directly, and the values equal the walk's.
	@Test
	mutating func mock_handsLoopValueThroughEveryMemberOfRing_whenRingOfSixMembersIsBuiltByTwoLevels() async throws {
		let fixture = [
			"F0.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(m1Builder: Instantiator<M1>, m2Builder: Instantiator<M2>, m3Builder: Instantiator<M3>, m4Builder: Instantiator<M4>, m5Builder: Instantiator<M5>, m6Builder: Instantiator<M6>, hBuilder: Instantiator<H>) {
			        self.m1Builder = m1Builder
			        self.m2Builder = m2Builder
			        self.m3Builder = m3Builder
			        self.m4Builder = m4Builder
			        self.m5Builder = m5Builder
			        self.m6Builder = m6Builder
			        self.hBuilder = hBuilder
			    }
			    @Instantiated let m1Builder: Instantiator<M1>
			    @Instantiated let m2Builder: Instantiator<M2>
			    @Instantiated let m3Builder: Instantiator<M3>
			    @Instantiated let m4Builder: Instantiator<M4>
			    @Instantiated let m5Builder: Instantiator<M5>
			    @Instantiated let m6Builder: Instantiator<M6>
			    @Instantiated let hBuilder: Instantiator<H>
			}
			""",
			"F1.swift": """
			@Instantiable
			public final class H: Instantiable {
			    public init(m1Builder: Instantiator<M1>, m2Builder: Instantiator<M2>, m3Builder: Instantiator<M3>, m4Builder: Instantiator<M4>, m5Builder: Instantiator<M5>, m6Builder: Instantiator<M6>) {
			        self.m1Builder = m1Builder
			        self.m2Builder = m2Builder
			        self.m3Builder = m3Builder
			        self.m4Builder = m4Builder
			        self.m5Builder = m5Builder
			        self.m6Builder = m6Builder
			    }
			    @Instantiated let m1Builder: Instantiator<M1>
			    @Instantiated let m2Builder: Instantiator<M2>
			    @Instantiated let m3Builder: Instantiator<M3>
			    @Instantiated let m4Builder: Instantiator<M4>
			    @Instantiated let m5Builder: Instantiator<M5>
			    @Instantiated let m6Builder: Instantiator<M6>
			}
			""",
			"F2.swift": """
			@Instantiable
			public final class M1: Instantiable {
			    public init(m2Builder: Instantiator<M2>) {
			        self.m2Builder = m2Builder
			    }
			    @Received let m2Builder: Instantiator<M2>
			}
			""",
			"F3.swift": """
			@Instantiable
			public final class M2: Instantiable {
			    public init(m3Builder: Instantiator<M3>) {
			        self.m3Builder = m3Builder
			    }
			    @Received let m3Builder: Instantiator<M3>
			}
			""",
			"F4.swift": """
			@Instantiable
			public final class M3: Instantiable {
			    public init(m4Builder: Instantiator<M4>) {
			        self.m4Builder = m4Builder
			    }
			    @Received let m4Builder: Instantiator<M4>
			}
			""",
			"F5.swift": """
			@Instantiable
			public final class M4: Instantiable {
			    public init(m5Builder: Instantiator<M5>) {
			        self.m5Builder = m5Builder
			    }
			    @Received let m5Builder: Instantiator<M5>
			}
			""",
			"F6.swift": """
			@Instantiable
			public final class M5: Instantiable {
			    public init(m6Builder: Instantiator<M6>) {
			        self.m6Builder = m6Builder
			    }
			    @Received let m6Builder: Instantiator<M6>
			}
			""",
			"F7.swift": """
			@Instantiable
			public final class M6: Instantiable {
			    public init(m1Builder: Instantiator<M1>) {
			        self.m1Builder = m1Builder
			    }
			    @Received let m1Builder: Instantiator<M1>
			}
			""",
			"F8.swift": """
			public enum Hits {
			    nonisolated(unsafe) public static var value = 0
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		try? output.mockFiles["Root+SafeDIMock.swift"]?.write(toFile: "/root/routes/dc/gen/ring.out", atomically: true, encoding: .utf8) // TEMP
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		EXPECTED_RING
		""")
		let rootOverride = "safeDIOverrides: .init(m1Builder: { m2Builder in Hits.value += 1; return M1(m2Builder: m2Builder) })"
		let levelOverride = "safeDIOverrides: .init(hBuilder: .init(m1Builder: { m2Builder in Hits.value += 1; return M1(m2Builder: m2Builder) }))"
		let paths = [
			".m1Builder.instantiate().m2Builder.instantiate().m3Builder.instantiate().m4Builder.instantiate().m5Builder.instantiate().m6Builder.instantiate().m1Builder.instantiate()",
			".m4Builder.instantiate().m5Builder.instantiate().m6Builder.instantiate().m1Builder.instantiate().m2Builder.instantiate()",
			".hBuilder.instantiate().m1Builder.instantiate().m2Builder.instantiate().m3Builder.instantiate().m4Builder.instantiate().m5Builder.instantiate().m6Builder.instantiate().m1Builder.instantiate()",
			".hBuilder.instantiate().m3Builder.instantiate().m4Builder.instantiate().m5Builder.instantiate().m6Builder.instantiate().m1Builder.instantiate()",
		]
		let probes = paths.flatMap { path in
			[rootOverride, levelOverride].map { override in
				DifferentialValueProbe(name: "\(override) reaches \(path)", expression: "{ let before = Hits.value; _ = Root.mock(\(override))\(path); return Hits.value - before }()")
			}
		}
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: probes,
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// The ring of `mock_handsLoopValueThroughEveryMemberOfRing_whenRingOfSixMembersIsBuiltByTwoLevels`, its six members,
	/// the root and `H` declared in another order (`M4`, `M1`, `M6`, `H`, `M3`, `Root`, `M5`, `M2`): the table reads no
	/// declaration order, so each rebinding reads what the same rebinding reads in declaration order, and the values equal
	/// the walk's.
	@Test
	mutating func mock_handsLoopValueThroughEveryMemberOfRing_whenRingOfSixMembersIsDeclaredInPermutedOrder() async throws {
		let fixture = [
			"F0.swift": """
			@Instantiable
			public final class M4: Instantiable {
			    public init(m5Builder: Instantiator<M5>) {
			        self.m5Builder = m5Builder
			    }
			    @Received let m5Builder: Instantiator<M5>
			}
			""",
			"F1.swift": """
			@Instantiable
			public final class M1: Instantiable {
			    public init(m2Builder: Instantiator<M2>) {
			        self.m2Builder = m2Builder
			    }
			    @Received let m2Builder: Instantiator<M2>
			}
			""",
			"F2.swift": """
			@Instantiable
			public final class M6: Instantiable {
			    public init(m1Builder: Instantiator<M1>) {
			        self.m1Builder = m1Builder
			    }
			    @Received let m1Builder: Instantiator<M1>
			}
			""",
			"F3.swift": """
			@Instantiable
			public final class H: Instantiable {
			    public init(m1Builder: Instantiator<M1>, m2Builder: Instantiator<M2>, m3Builder: Instantiator<M3>, m4Builder: Instantiator<M4>, m5Builder: Instantiator<M5>, m6Builder: Instantiator<M6>) {
			        self.m1Builder = m1Builder
			        self.m2Builder = m2Builder
			        self.m3Builder = m3Builder
			        self.m4Builder = m4Builder
			        self.m5Builder = m5Builder
			        self.m6Builder = m6Builder
			    }
			    @Instantiated let m1Builder: Instantiator<M1>
			    @Instantiated let m2Builder: Instantiator<M2>
			    @Instantiated let m3Builder: Instantiator<M3>
			    @Instantiated let m4Builder: Instantiator<M4>
			    @Instantiated let m5Builder: Instantiator<M5>
			    @Instantiated let m6Builder: Instantiator<M6>
			}
			""",
			"F4.swift": """
			@Instantiable
			public final class M3: Instantiable {
			    public init(m4Builder: Instantiator<M4>) {
			        self.m4Builder = m4Builder
			    }
			    @Received let m4Builder: Instantiator<M4>
			}
			""",
			"F5.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(m1Builder: Instantiator<M1>, m2Builder: Instantiator<M2>, m3Builder: Instantiator<M3>, m4Builder: Instantiator<M4>, m5Builder: Instantiator<M5>, m6Builder: Instantiator<M6>, hBuilder: Instantiator<H>) {
			        self.m1Builder = m1Builder
			        self.m2Builder = m2Builder
			        self.m3Builder = m3Builder
			        self.m4Builder = m4Builder
			        self.m5Builder = m5Builder
			        self.m6Builder = m6Builder
			        self.hBuilder = hBuilder
			    }
			    @Instantiated let m1Builder: Instantiator<M1>
			    @Instantiated let m2Builder: Instantiator<M2>
			    @Instantiated let m3Builder: Instantiator<M3>
			    @Instantiated let m4Builder: Instantiator<M4>
			    @Instantiated let m5Builder: Instantiator<M5>
			    @Instantiated let m6Builder: Instantiator<M6>
			    @Instantiated let hBuilder: Instantiator<H>
			}
			""",
			"F6.swift": """
			@Instantiable
			public final class M5: Instantiable {
			    public init(m6Builder: Instantiator<M6>) {
			        self.m6Builder = m6Builder
			    }
			    @Received let m6Builder: Instantiator<M6>
			}
			""",
			"F7.swift": """
			@Instantiable
			public final class M2: Instantiable {
			    public init(m3Builder: Instantiator<M3>) {
			        self.m3Builder = m3Builder
			    }
			    @Received let m3Builder: Instantiator<M3>
			}
			""",
			"F8.swift": """
			public enum Hits {
			    nonisolated(unsafe) public static var value = 0
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		try? output.mockFiles["Root+SafeDIMock.swift"]?.write(toFile: "/root/routes/dc/gen/ringp.out", atomically: true, encoding: .utf8) // TEMP
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		EXPECTED_RINGP
		""")
		let rootOverride = "safeDIOverrides: .init(m1Builder: { m2Builder in Hits.value += 1; return M1(m2Builder: m2Builder) })"
		let levelOverride = "safeDIOverrides: .init(hBuilder: .init(m1Builder: { m2Builder in Hits.value += 1; return M1(m2Builder: m2Builder) }))"
		let paths = [
			".m1Builder.instantiate().m2Builder.instantiate().m3Builder.instantiate().m4Builder.instantiate().m5Builder.instantiate().m6Builder.instantiate().m1Builder.instantiate()",
			".m4Builder.instantiate().m5Builder.instantiate().m6Builder.instantiate().m1Builder.instantiate().m2Builder.instantiate()",
			".hBuilder.instantiate().m1Builder.instantiate().m2Builder.instantiate().m3Builder.instantiate().m4Builder.instantiate().m5Builder.instantiate().m6Builder.instantiate().m1Builder.instantiate()",
			".hBuilder.instantiate().m3Builder.instantiate().m4Builder.instantiate().m5Builder.instantiate().m6Builder.instantiate().m1Builder.instantiate()",
		]
		let probes = paths.flatMap { path in
			[rootOverride, levelOverride].map { override in
				DifferentialValueProbe(name: "\(override) reaches \(path)", expression: "{ let before = Hits.value; _ = Root.mock(\(override))\(path); return Hits.value - before }()")
			}
		}
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: probes,
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// The work of laying out the hand-over table (`GenerationWork.Step.layingOutLoopHandOver`) of a ring of `memberCount`
	/// builders, each receiving the next and the last the first, that a chain of `levelCount` levels builds: the mock root
	/// and `L1` to `L<levelCount - 1>`, each building the ring's members and the next level. Each member's function reads
	/// one value, the next member's configuration, along `levelCount` place calls and the rebinding of its caller, whose
	/// binding is at each of the caller's `levelCount` levels: one element per edge and one per declaration a walk up
	/// visits, each level declaring the value itself. So the work is 4 per member and level, linear in both.
	@Test(arguments: [2, 4], [2, 4])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_laysOutHandOverTableLinearlyInMembersAndLevels_whenRingIsBuiltByChainOfLevels(memberCount: Int, levelCount: Int) async throws {
		let members = (1...memberCount).map { "M\($0)" }
		let levels = ["Root"] + (1..<levelCount).map { "L\($0)" }
		func builder(_ type: String) -> String {
			"\(type.prefix(1).lowercased())\(type.dropFirst())Builder"
		}
		var fixture = [String: String]()
		for (index, member) in members.enumerated() {
			let next = members[(index + 1) % memberCount]
			fixture["\(member).swift"] = """
			@Instantiable
			public final class \(member): Instantiable {
			    public init(\(builder(next)): Instantiator<\(next)>) {
			        self.\(builder(next)) = \(builder(next))
			    }
			    @Received let \(builder(next)): Instantiator<\(next)>
			}
			"""
		}
		for (index, level) in levels.enumerated() {
			let built = members + (index + 1 < levelCount ? [levels[index + 1]] : [])
			fixture["\(level).swift"] = """
			@Instantiable\(index == 0 ? "(generateMock: true)" : "")
			public final class \(level): Instantiable {
			    public init(\(built.map { "\(builder($0)): Instantiator<\($0)>" }.joined(separator: ", "))) {
			\(built.map { "        self.\(builder($0)) = \(builder($0))" }.joined(separator: "\n"))
			    }
			\(built.map { "    @Instantiated let \(builder($0)): Instantiator<\($0)>" }.joined(separator: "\n"))
			}
			"""
		}
		let workLog = GenerationWorkLog(of: [.layingOutLoopHandOver])
		let (_, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await GenerationWork.$observer.withValue(workLog.observer) {
				try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			}
		}
		var tables = [Int]()
		for counted in workLog.recorded where counted.step == .layingOutLoopHandOver {
			tables.append(counted.elementCount)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		try? "\(memberCount) \(levelCount) \(tables)".write(toFile: "/root/routes/dc/gen/growth-\(memberCount)-\(levelCount).out", atomically: true, encoding: .utf8) // TEMP
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func layingOutMockRoots<Output>(
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> Output,
	) async throws -> (Output, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await body(&filesMade)
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream {
			reports.append(report)
		}
		return (output, reports)
	}
}
