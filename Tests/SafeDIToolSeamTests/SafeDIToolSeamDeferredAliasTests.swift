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

/// What a fill reads for a hole's field the seam defers, `x0`, where the fill's tree reads it through an alias only if
/// available that names the fulfilling type unwrapped (`ofType: X0.self`): the fill binds the field from what it is
/// handed, as it does for a plain receiver of the label, so the alias reads the memo it binds, whatever the caller declares
/// under the label.
struct SafeDIToolSeamDeferredAliasTests: ~Copyable {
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsDeferredFieldAliasReads_whenCallerDeclaresPlainValueOfLabel() async throws {
		// `P0` declares `x0` by value. The fill of `T0`'s `innerHole` is handed the seam's memo of `x0`, which
		// `InnerHoleImpl`'s alias reads: the fill binds it, rather than reading `P0`'s value as the seam's memo.
		try await expectApp(app: Self.app(holeDeclarations: [Self.aliasOfX0], callerX0: "X0"), expected: """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_p0() -> P0 {
		            let x0 = X0()
		            func __safeDI_s0() -> S0 {
		                _ = S0.__safeDI_S0_D072758C2FCC670A.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                func __safeDI_innerHoleBuilder_T0_innerHole(_ scope_x0: LazilyInstantiated<X0?>, _ scope_renamedT00: X0?) -> any InnerHole {
		                    let x0 = scope_x0
		                    func __safeDI_innerHole() -> InnerHoleImpl {
		                        let renamedX0: X0? = x0.instance // Declared as InnerHoleImpl.renamedX0
		                        return InnerHoleImpl(renamedX0: renamedX0)
		                    }
		                    let innerHole: any InnerHole = __safeDI_innerHole()
		                    return innerHole
		                }
		                func __safeDI_innerHoleBuilder_S0() -> S0.__safeDI_InnerHoleCarrier<any InnerHole> {
		                    .init(c0: { values_x0, values_renamedS0 in __safeDI_innerHoleBuilder_S0_C0_Scope() })
		                }
		                func __safeDI_innerHoleBuilder_S0_C0_Scope() -> S0.__safeDI_InnerHoleCarrier_C0<any InnerHole> {
		                    .init(t0: __safeDI_innerHoleBuilder_T0())
		                }
		                func __safeDI_innerHoleBuilder_T0() -> T0.__safeDI_InnerHoleCarrier<any InnerHole> {
		                    .init(innerHole: { scope_x0, scope_renamedT00 in __safeDI_innerHoleBuilder_T0_innerHole(scope_x0, scope_renamedT00) })
		                }
		                return S0(__safeDI_x0: x0, __safeDI_innerHoleBuilder: __safeDI_innerHoleBuilder_S0())
		            }
		            let s0 = LazilyInstantiated<S0>(__safeDI_s0)
		            return P0(x0: x0, s0: s0)
		        }
		        let p0 = Instantiator<P0>(__safeDI_p0)
		        self.init(p0: p0)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsDeferredFieldAliasReads_whenCallerDeclaresLazilyInstantiatedLabel() async throws {
		// As above, with `P0` holding `x0` lazily: the alias reads the memo the fill binds, as a plain receiver would.
		try await expectApp(app: Self.app(holeDeclarations: [Self.aliasOfX0], callerX0: "LazilyInstantiated<X0>"), expected: """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_x0() -> X0 {
		            X0()
		        }
		        func __safeDI_p0() -> P0 {
		            let x0 = LazilyInstantiated<X0>(__safeDI_x0)
		            func __safeDI_s0() -> S0 {
		                _ = S0.__safeDI_S0_D072758C2FCC670A.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                func __safeDI_innerHoleBuilder_T0_innerHole(_ scope_x0: LazilyInstantiated<X0?>, _ scope_renamedT00: X0?) -> any InnerHole {
		                    let x0 = scope_x0
		                    func __safeDI_innerHole() -> InnerHoleImpl {
		                        let renamedX0: X0? = x0.instance // Declared as InnerHoleImpl.renamedX0
		                        return InnerHoleImpl(renamedX0: renamedX0)
		                    }
		                    let innerHole: any InnerHole = __safeDI_innerHole()
		                    return innerHole
		                }
		                func __safeDI_innerHoleBuilder_S0() -> S0.__safeDI_InnerHoleCarrier<any InnerHole> {
		                    .init(c0: { values_x0, values_renamedS0 in __safeDI_innerHoleBuilder_S0_C0_Scope() })
		                }
		                func __safeDI_innerHoleBuilder_S0_C0_Scope() -> S0.__safeDI_InnerHoleCarrier_C0<any InnerHole> {
		                    .init(t0: __safeDI_innerHoleBuilder_T0())
		                }
		                func __safeDI_innerHoleBuilder_T0() -> T0.__safeDI_InnerHoleCarrier<any InnerHole> {
		                    .init(innerHole: { scope_x0, scope_renamedT00 in __safeDI_innerHoleBuilder_T0_innerHole(scope_x0, scope_renamedT00) })
		                }
		                return S0(__safeDI_x0: x0.instance, __safeDI_innerHoleBuilder: __safeDI_innerHoleBuilder_S0())
		            }
		            let s0 = LazilyInstantiated<S0>(__safeDI_s0)
		            return P0(x0: x0, s0: s0)
		        }
		        let p0 = Instantiator<P0>(__safeDI_p0)
		        self.init(p0: p0)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsDeferredFieldPlainReads_whenCallerDeclaresPlainValueOfLabel() async throws {
		// The sibling of the alias: a plain receiver of `x0` only if available reads the memo the fill binds.
		try await expectApp(app: Self.app(holeDeclarations: [Self.plainX0], callerX0: "X0"), expected: """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_innerHoleBuilder_S0() -> S0.__safeDI_InnerHoleCarrier<any InnerHole> {
		            .init(c0: { values_x0, values_renamedS0 in __safeDI_innerHoleBuilder_S0_C0_Scope() })
		        }
		        func __safeDI_innerHoleBuilder_S0_C0_Scope() -> S0.__safeDI_InnerHoleCarrier_C0<any InnerHole> {
		            .init(t0: __safeDI_innerHoleBuilder_T0())
		        }
		        func __safeDI_innerHoleBuilder_T0() -> T0.__safeDI_InnerHoleCarrier<any InnerHole> {
		            .init(innerHole: { scope_x0, scope_renamedT00 in
		                let x0 = scope_x0
		                let innerHole: any InnerHole = InnerHoleImpl(x0: x0.instance)
		                return innerHole
		            })
		        }
		        func __safeDI_p0() -> P0 {
		            let x0 = X0()
		            func __safeDI_s0() -> S0 {
		                _ = S0.__safeDI_S0_D072758C2FCC670A.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return S0(__safeDI_x0: x0, __safeDI_innerHoleBuilder: __safeDI_innerHoleBuilder_S0())
		            }
		            let s0 = LazilyInstantiated<S0>(__safeDI_s0)
		            return P0(x0: x0, s0: s0)
		        }
		        let p0 = Instantiator<P0>(__safeDI_p0)
		        self.init(p0: p0)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenFillReadsMemoOfOptionalValueOnlyIfAvailable() async throws {
		// The shape of `generate_bindsDeferredFieldPlainReads_whenCallerDeclaresPlainValueOfLabel`: the fill binds `x0` as a
		// memo of a value it may hold, `LazilyInstantiated<X0?>`, whose instance the plain receiver only if available reads.
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		_ = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(feature: Self.feature, app: Self.app(holeDeclarations: [Self.plainX0], callerX0: "X0")), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		continuation.finish()
		var rootReports = [NodeRecordsReport]()
		for await report in stream where report.root == "Root" {
			rootReports.append(report)
		}
		#expect(rootReports.map(\.everyRefusal) == [[]])
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(rootReports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsDeferredFieldOnceForAliasAndPlainReads_whenHoleReadsLabelBothWays() async throws {
		// `InnerHoleImpl` reads `x0` through the alias and by itself: the fill binds the field once, and both read it.
		try await expectApp(app: Self.app(holeDeclarations: [Self.plainX0, Self.aliasOfX0], callerX0: "X0"), expected: """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_p0() -> P0 {
		            let x0 = X0()
		            func __safeDI_s0() -> S0 {
		                _ = S0.__safeDI_S0_D072758C2FCC670A.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                func __safeDI_innerHoleBuilder_T0_innerHole(_ scope_x0: LazilyInstantiated<X0?>, _ scope_renamedT00: X0?) -> any InnerHole {
		                    let x0 = scope_x0
		                    func __safeDI_innerHole() -> InnerHoleImpl {
		                        let renamedX0: X0? = x0.instance // Declared as InnerHoleImpl.renamedX0
		                        return InnerHoleImpl(x0: x0.instance, renamedX0: renamedX0)
		                    }
		                    let innerHole: any InnerHole = __safeDI_innerHole()
		                    return innerHole
		                }
		                func __safeDI_innerHoleBuilder_S0() -> S0.__safeDI_InnerHoleCarrier<any InnerHole> {
		                    .init(c0: { values_x0, values_renamedS0 in __safeDI_innerHoleBuilder_S0_C0_Scope() })
		                }
		                func __safeDI_innerHoleBuilder_S0_C0_Scope() -> S0.__safeDI_InnerHoleCarrier_C0<any InnerHole> {
		                    .init(t0: __safeDI_innerHoleBuilder_T0())
		                }
		                func __safeDI_innerHoleBuilder_T0() -> T0.__safeDI_InnerHoleCarrier<any InnerHole> {
		                    .init(innerHole: { scope_x0, scope_renamedT00 in __safeDI_innerHoleBuilder_T0_innerHole(scope_x0, scope_renamedT00) })
		                }
		                return S0(__safeDI_x0: x0, __safeDI_innerHoleBuilder: __safeDI_innerHoleBuilder_S0())
		            }
		            let s0 = LazilyInstantiated<S0>(__safeDI_s0)
		            return P0(x0: x0, s0: s0)
		        }
		        let p0 = Instantiator<P0>(__safeDI_p0)
		        self.init(p0: p0)
		    }
		}
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `T0`, a seam whose hole `innerHole` is built beneath a level that reads `x0` only if available under another label,
	/// and `S0`, a seam that receives `x0` under another label and builds `T0` beneath an instantiator, so the hole's
	/// struct holds `x0` deferred.
	private static let feature = [
		"public protocol InnerHole {}",
		seamFixtureType(named: "X0", isFinalClass: true, declarations: []),
		seamFixtureType(named: "T0", isSeam: true, declarations: [#"@Received(fulfilledByDependencyNamed: "x0", ofType: X0.self, onlyIfAvailable: true) let renamedT00: X0?"#, "@Instantiated let innerHole: any InnerHole"]),
		seamFixtureType(named: "C0", declarations: ["@Instantiated let t0: T0"]),
		seamFixtureType(named: "S0", isSeam: true, declarations: [#"@Received(fulfilledByDependencyNamed: "x0", ofType: X0.self) let renamedS0: X0"#, "@Instantiated let c0: Instantiator<C0>"]),
	]

	/// An alias only if available of `x0` that names its type unwrapped.
	private static let aliasOfX0 = #"@Received(fulfilledByDependencyNamed: "x0", ofType: X0.self, onlyIfAvailable: true) let renamedX0: X0?"#

	/// A plain receiver of `x0` only if available.
	private static let plainX0 = "@Received(onlyIfAvailable: true) let x0: X0?"

	/// `App`'s fulfiller of `InnerHole`, declaring `holeDeclarations`, `P0`, which declares `x0` as `callerX0` beside `S0`
	/// held lazily, and `Root`, which builds `P0` with an instantiator, last.
	private static func app(holeDeclarations: [String], callerX0: String) -> [String] {
		[
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "InnerHoleImpl", fulfilling: "InnerHole", declarations: holeDeclarations),
			seamFixtureType(named: "P0", declarations: ["@Instantiated let x0: \(callerX0)", "@Instantiated let s0: LazilyInstantiated<S0>"]),
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let p0: Instantiator<P0>"]),
		]
	}

	/// Expects `App`'s generated file, for `feature`'s seams called from `app`, to be `expected`, and the values it builds for
	/// `Root()` to equal those of the same graph built inline.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectApp(
		app: [String],
		expected: String,
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let modules = SafeDIToolSeamBuilderParameterTests.modules(feature: Self.feature, app: app)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + expected, sourceLocation: sourceLocation)
		guard compileVerificationIsEnabled else { return }
		let inlineModules = SafeDIToolSeamBuilderParameterTests.modules(feature: inlineFixture(Self.feature), app: app)
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: modules),
			knownRight: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: inlineOutput, modules: inlineModules),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}
}
