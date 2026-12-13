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

/// A closer of a loop of builders hands the function it calls only the labels that function reads a value of. The order of
/// the closer and the forwarding child's builder, and the other forms of the loop's edges, are the fuzzer's axes: the draw
/// `GraphFuzzerNilCloserDraw` draws each, and its oracle compares each judged graph's probe with the reads the draw
/// expects, the reads 2.4.5's code makes (`SafeDIToolGraphFuzzerNilCloserDrawTests`; without that comparison
/// `outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance` fails).
struct SafeDIToolLoopCloserNilReadTests: ~Copyable {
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
	mutating func generate_buildsTheReceiveOfAnotherTypeWithNil_whenALoopCloserCallsABodyThatReadsTheLabelOnlyAsNil() async throws {
		// `T0` receives `t6` only if available as a `T0`, which no declaration gives, so every `T0` is built with `nil`; `T4`
		// forwards a `t6` of another type, `T6`, and builds `T0`, whose `t6Builder` closes the loop `T6` -> `T0` -> `T6`. The
		// function that closer calls reads `t6` only as that `nil`, so the closer hands it no `t6`, and no function takes
		// `T4`'s `t6` for it: `T0`'s function, called from `T6` as well as from `T4`, stays one function of the root.
		let fixture = [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(lazyT6: LazilyInstantiated<T6>) {
			        self.lazyT6 = lazyT6
			    }

			    @Instantiated let lazyT6: LazilyInstantiated<T6>
			}
			""",
			"""
			@Instantiable
			public final class T0: Instantiable, T0Protocol {
			    public init(t4Builder: Instantiator<T4>, t6Builder: Instantiator<T6>, t6: T0?) {
			        self.t4Builder = t4Builder
			        self.t6Builder = t6Builder
			        self.t6 = t6
			    }

			    @Instantiated let t4Builder: Instantiator<T4>
			    @Instantiated let t6Builder: Instantiator<T6>
			    @Received(onlyIfAvailable: true) let t6: T0?
			}

			public protocol T0Protocol: AnyObject {}

			public final class AnyT0 {
			    public init(_ value: T0) {
			        self.value = value
			    }

			    public let value: T0
			}
			""",
			"""
			@Instantiable
			public final class T1: Instantiable, T1Protocol {
			    public init(t6Builder: Instantiator<T6>) {
			        self.t6Builder = t6Builder
			    }

			    @Instantiated let t6Builder: Instantiator<T6>
			}

			public protocol T1Protocol: AnyObject {}

			public final class AnyT1 {
			    public init(_ value: T1) {
			        self.value = value
			    }

			    public let value: T1
			}
			""",
			"""
			@Instantiable
			public final class T4: Instantiable, T4Protocol {
			    public init(t6: T6, t0Builder: Instantiator<T0>) {
			        self.t6 = t6
			        self.t0Builder = t0Builder
			    }

			    @Forwarded let t6: T6
			    @Instantiated let t0Builder: Instantiator<T0>
			}

			public protocol T4Protocol: AnyObject {}
			""",
			"""
			@Instantiable
			public final class T6: Instantiable, T6Protocol {
			    public init(anyT0Builder: ErasedInstantiator<(), AnyT0>, anyT1Builder: ErasedInstantiator<(), AnyT1>) {
			        self.anyT0Builder = anyT0Builder
			        self.anyT1Builder = anyT1Builder
			    }

			    @Instantiated(fulfilledByType: "T0", erasedToConcreteExistential: true) let anyT0Builder: ErasedInstantiator<(), AnyT0>
			    @Instantiated(fulfilledByType: "T1", erasedToConcreteExistential: true) let anyT1Builder: ErasedInstantiator<(), AnyT1>
			}

			public protocol T6Protocol: AnyObject {}
			""",
		]
		let output = try await executeSafeDIToolTest(
			swiftFileContent: fixture,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        func __safeDI_lazyT6() -> T6 {
		            let anyT0Builder = ErasedInstantiator<(), AnyT0> {
		                AnyT0(__safeDI_anyT0Builder())
		            }
		            let anyT1Builder = ErasedInstantiator<(), AnyT1> {
		                AnyT1(__safeDI_anyT1Builder())
		            }
		            return T6(anyT0Builder: anyT0Builder, anyT1Builder: anyT1Builder)
		        }
		        func __safeDI_anyT0Builder() -> T0 {
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(t6: $0)
		            }
		            let t6Builder = Instantiator<T6>(__safeDI_lazyT6)
		            return T0(t4Builder: t4Builder, t6Builder: t6Builder, t6: nil)
		        }
		        func __safeDI_t4Builder(t6: T6) -> T4 {
		            let t0Builder = Instantiator<T0>(__safeDI_anyT0Builder)
		            return T4(t6: t6, t0Builder: t0Builder)
		        }
		        func __safeDI_anyT1Builder() -> T1 {
		            let t6Builder = Instantiator<T6>(__safeDI_lazyT6)
		            return T1(t6Builder: t6Builder)
		        }
		        let lazyT6 = LazilyInstantiated<T6>(__safeDI_lazyT6)
		        self.init(lazyT6: lazyT6)
		    }
		}
		""")
		// Every `T0` the root can reach, through `T6`, through `T4`'s forwarded `T6`, and through each closer, reads `t6` as `nil`, as
		// 2.4.5's code builds it.
		let fixtureFiles = Dictionary(uniqueKeysWithValues: zip(["Root.swift", "T0.swift", "T1.swift", "T4.swift", "T6.swift"], fixture))
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: output.generatedFiles ?? [:]),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: ["Root+SafeDI.swift": Self.release245RootCode]),
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe(name: "the t6 of T6's T0", expression: "Root().lazyT6.instance.anyT0Builder.instantiate().value.t6"),
				DifferentialValueProbe(name: "the t6 of T4's T0", expression: "{ () -> T0? in let t6 = Root().lazyT6.instance; return t6.anyT0Builder.instantiate().value.t4Builder.instantiate(t6).t0Builder.instantiate().t6 }()"),
				DifferentialValueProbe(name: "the t6 of the T0 of T4's T0's T6", expression: "{ () -> T0? in let t6 = Root().lazyT6.instance; return t6.anyT0Builder.instantiate().value.t4Builder.instantiate(t6).t0Builder.instantiate().t6Builder.instantiate().anyT0Builder.instantiate().value.t6 }()"),
				DifferentialValueProbe(name: "the t6 of the T0 of T0's T6", expression: "Root().lazyT6.instance.anyT0Builder.instantiate().value.t6Builder.instantiate().anyT0Builder.instantiate().value.t6"),
				DifferentialValueProbe(name: "the t6 of the T0 of T1's T6", expression: "Root().lazyT6.instance.anyT1Builder.instantiate().value.t6Builder.instantiate().anyT0Builder.instantiate().value.t6"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesTheForwardedDeclarationToAnInstantiatorOfItself_whenItsBodyReadsTheLabelOnlyAsNilAndT1ForwardsNothing() async throws {
		// `S8533113_T2` forwards `t1: S8533113_T1`, and `S8533113_T1` receives `t1: S8533113_T6?` only if available, which nothing
		// declares, so every `S8533113_T1` is built with `nil`; `S8533113_T5` builds itself again, and S8533113_T4`'s erased builder of `S8533113_T1` forwards nothing.
		// `S8533113_T5`'s function, which reads `t1` only as that `nil`, is a place of its own beneath `S8533113_T2`'s forwarded
		// `t1`, so its instantiator of itself is passed that same declaration, as every other call of the function sees it.
		let fixture = [
			"""
			@Instantiable
			public final class S8533113_Leaf: Instantiable {
			    public init() {}
			}
			""",
			"""
			@Instantiable(isRoot: true)
			public final class S8533113_Root1: Instantiable {
			    public init(t2Builder: Instantiator<S8533113_T2>) {
			        self.t2Builder = t2Builder
			    }

			    @Instantiated let t2Builder: Instantiator<S8533113_T2>
			}
			""",
			"""
			@Instantiable
			public final class S8533113_T0: Instantiable, S8533113_T0Protocol {
			    public init() {
			    }

			}

			public protocol S8533113_T0Protocol: AnyObject {}

			public final class S8533113_AnyT0 {
			    public init(_ value: S8533113_T0) {
			        self.value = value
			    }

			    public let value: S8533113_T0
			}
			""",
			"""
			@Instantiable
			public final class S8533113_T1: Instantiable, S8533113_T1Protocol {
			    public init(anyT5Builder: ErasedInstantiator<(), S8533113_AnyT5>, t1: S8533113_T6?) {
			        self.anyT5Builder = anyT5Builder
			        self.t1 = t1
			    }

			    @Instantiated(fulfilledByType: "S8533113_T5", erasedToConcreteExistential: true) let anyT5Builder: ErasedInstantiator<(), S8533113_AnyT5>
			    @Received(onlyIfAvailable: true) let t1: S8533113_T6?
			}

			public protocol S8533113_T1Protocol: AnyObject {}

			public final class S8533113_AnyT1 {
			    public init(_ value: S8533113_T1) {
			        self.value = value
			    }

			    public let value: S8533113_T1
			}
			""",
			"""
			@Instantiable
			public final class S8533113_T2: Instantiable, S8533113_T2Protocol {
			    public init(t1: S8533113_T1, t5Builder: Instantiator<S8533113_T5>) {
			        self.t1 = t1
			        self.t5Builder = t5Builder
			    }

			    @Forwarded let t1: S8533113_T1
			    @Instantiated let t5Builder: Instantiator<S8533113_T5>
			}

			public protocol S8533113_T2Protocol: AnyObject {}
			""",
			"""
			@Instantiable
			public final class S8533113_T3: Instantiable, S8533113_T3Protocol {
			    public init() {
			    }

			}

			public protocol S8533113_T3Protocol: AnyObject {}
			""",
			"""
			@Instantiable
			public final class S8533113_T4: Instantiable, S8533113_T4Protocol {
			    public init(anyT1Builder: ErasedInstantiator<(), S8533113_AnyT1>) {
			        self.anyT1Builder = anyT1Builder
			    }

			    @Instantiated(fulfilledByType: "S8533113_T1", erasedToConcreteExistential: true) let anyT1Builder: ErasedInstantiator<(), S8533113_AnyT1>
			}

			public protocol S8533113_T4Protocol: AnyObject {}
			""",
			"""
			@Instantiable
			public final class S8533113_T5: Instantiable, S8533113_T5Protocol {
			    public init(t4Builder: Instantiator<S8533113_T4>, t5Builder: Instantiator<S8533113_T5>) {
			        self.t4Builder = t4Builder
			        self.t5Builder = t5Builder
			    }

			    @Instantiated let t4Builder: Instantiator<S8533113_T4>
			    @Instantiated let t5Builder: Instantiator<S8533113_T5>
			}

			public protocol S8533113_T5Protocol: AnyObject {}

			public final class S8533113_AnyT5 {
			    public init(_ value: S8533113_T5) {
			        self.value = value
			    }

			    public let value: S8533113_T5
			}
			""",
			"""
			@Instantiable
			public final class S8533113_T6: Instantiable, S8533113_T6Protocol {
			    public init() {
			    }

			}

			public protocol S8533113_T6Protocol: AnyObject {}

			public final class S8533113_AnyT6 {
			    public init(_ value: S8533113_T6) {
			        self.value = value
			    }

			    public let value: S8533113_T6
			}
			""",
		]
		let output = try await executeSafeDIToolTest(
			swiftFileContent: fixture,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles == ["S8533113_Root1+SafeDI.swift": Self.t1ForwardsNothingCode])
		let fixtureFiles = Dictionary(uniqueKeysWithValues: zip(["S8533113_Leaf.swift", "S8533113_Root1.swift", "S8533113_T0.swift", "S8533113_T1.swift", "S8533113_T2.swift", "S8533113_T3.swift", "S8533113_T4.swift", "S8533113_T5.swift", "S8533113_T6.swift"], fixture))
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: output.generatedFiles ?? [:]),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: ["S8533113_Root1+SafeDI.swift": Self.release245T1ForwardsNothingCode]),
			probes: [
				DifferentialValueProbe("S8533113_Root1()"),
				DifferentialValueProbe(name: "the T1 the root's T4 builds", expression: "{ () -> S8533113_T1 in var t2: S8533113_T2?; let seed = S8533113_T1(anyT5Builder: ErasedInstantiator<(), S8533113_AnyT5> { S8533113_AnyT5(t2!.t5Builder.instantiate()) }, t1: nil); t2 = S8533113_Root1().t2Builder.instantiate(seed); return t2!.t5Builder.instantiate().t4Builder.instantiate().anyT1Builder.instantiate().value }()"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesTheForwardedDeclarationToAnInstantiatorOfItself_whenItsBodyReadsTheLabelOnlyAsNilAndT1ForwardsAT5() async throws {
		// `S8533113_T2` forwards `t1: S8533113_T1`, and `S8533113_T1` receives `t1: S8533113_T6?` only if available, which nothing
		// declares, so every `S8533113_T1` is built with `nil`; `S8533113_T5` builds itself again, and S8533113_T1` forwards a `S8533113_T5`, which `S8533113_T4`'s erased builder of it takes.
		// `S8533113_T5`'s function, which reads `t1` only as that `nil`, is a place of its own beneath `S8533113_T2`'s forwarded
		// `t1`, so its instantiator of itself is passed that same declaration, as every other call of the function sees it.
		let fixture = [
			"""
			@Instantiable
			public final class S8533113_Leaf: Instantiable {
			    public init() {}
			}
			""",
			"""
			@Instantiable(isRoot: true)
			public final class S8533113_Root1: Instantiable {
			    public init(t2Builder: Instantiator<S8533113_T2>) {
			        self.t2Builder = t2Builder
			    }

			    @Instantiated let t2Builder: Instantiator<S8533113_T2>
			}
			""",
			"""
			@Instantiable
			public final class S8533113_T0: Instantiable, S8533113_T0Protocol {
			    public init() {
			    }

			}

			public protocol S8533113_T0Protocol: AnyObject {}

			public final class S8533113_AnyT0 {
			    public init(_ value: S8533113_T0) {
			        self.value = value
			    }

			    public let value: S8533113_T0
			}
			""",
			"""
			@Instantiable
			public final class S8533113_T1: Instantiable, S8533113_T1Protocol {
			    public init(t5: S8533113_T5, anyT5Builder: ErasedInstantiator<(), S8533113_AnyT5>, t1: S8533113_T6?) {
			        self.t5 = t5
			        self.anyT5Builder = anyT5Builder
			        self.t1 = t1
			    }

			    @Forwarded let t5: S8533113_T5
			    @Instantiated(fulfilledByType: "S8533113_T5", erasedToConcreteExistential: true) let anyT5Builder: ErasedInstantiator<(), S8533113_AnyT5>
			    @Received(onlyIfAvailable: true) let t1: S8533113_T6?
			}

			public protocol S8533113_T1Protocol: AnyObject {}

			public final class S8533113_AnyT1 {
			    public init(_ value: S8533113_T1) {
			        self.value = value
			    }

			    public let value: S8533113_T1
			}
			""",
			"""
			@Instantiable
			public final class S8533113_T2: Instantiable, S8533113_T2Protocol {
			    public init(t1: S8533113_T1, t5Builder: Instantiator<S8533113_T5>) {
			        self.t1 = t1
			        self.t5Builder = t5Builder
			    }

			    @Forwarded let t1: S8533113_T1
			    @Instantiated let t5Builder: Instantiator<S8533113_T5>
			}

			public protocol S8533113_T2Protocol: AnyObject {}
			""",
			"""
			@Instantiable
			public final class S8533113_T3: Instantiable, S8533113_T3Protocol {
			    public init() {
			    }

			}

			public protocol S8533113_T3Protocol: AnyObject {}
			""",
			"""
			@Instantiable
			public final class S8533113_T4: Instantiable, S8533113_T4Protocol {
			    public init(anyT1Builder: ErasedInstantiator<S8533113_T5, S8533113_AnyT1>) {
			        self.anyT1Builder = anyT1Builder
			    }

			    @Instantiated(fulfilledByType: "S8533113_T1", erasedToConcreteExistential: true) let anyT1Builder: ErasedInstantiator<S8533113_T5, S8533113_AnyT1>
			}

			public protocol S8533113_T4Protocol: AnyObject {}
			""",
			"""
			@Instantiable
			public final class S8533113_T5: Instantiable, S8533113_T5Protocol {
			    public init(t4Builder: Instantiator<S8533113_T4>, t5Builder: Instantiator<S8533113_T5>) {
			        self.t4Builder = t4Builder
			        self.t5Builder = t5Builder
			    }

			    @Instantiated let t4Builder: Instantiator<S8533113_T4>
			    @Instantiated let t5Builder: Instantiator<S8533113_T5>
			}

			public protocol S8533113_T5Protocol: AnyObject {}

			public final class S8533113_AnyT5 {
			    public init(_ value: S8533113_T5) {
			        self.value = value
			    }

			    public let value: S8533113_T5
			}
			""",
			"""
			@Instantiable
			public final class S8533113_T6: Instantiable, S8533113_T6Protocol {
			    public init() {
			    }

			}

			public protocol S8533113_T6Protocol: AnyObject {}

			public final class S8533113_AnyT6 {
			    public init(_ value: S8533113_T6) {
			        self.value = value
			    }

			    public let value: S8533113_T6
			}
			""",
		]
		let output = try await executeSafeDIToolTest(
			swiftFileContent: fixture,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles == ["S8533113_Root1+SafeDI.swift": Self.t1ForwardsAT5Code])
		let fixtureFiles = Dictionary(uniqueKeysWithValues: zip(["S8533113_Leaf.swift", "S8533113_Root1.swift", "S8533113_T0.swift", "S8533113_T1.swift", "S8533113_T2.swift", "S8533113_T3.swift", "S8533113_T4.swift", "S8533113_T5.swift", "S8533113_T6.swift"], fixture))
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: output.generatedFiles ?? [:]),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: ["S8533113_Root1+SafeDI.swift": Self.release245T1ForwardsAT5Code]),
			probes: [
				DifferentialValueProbe("S8533113_Root1()"),
				DifferentialValueProbe(name: "the T1 the root's T4 builds", expression: "{ () -> S8533113_T1 in var t2: S8533113_T2?; let seedT5 = S8533113_T5(t4Builder: Instantiator<S8533113_T4> { t2!.t5Builder.instantiate().t4Builder.instantiate() }, t5Builder: Instantiator<S8533113_T5> { t2!.t5Builder.instantiate() }); let seed = S8533113_T1(t5: seedT5, anyT5Builder: ErasedInstantiator<(), S8533113_AnyT5> { S8533113_AnyT5(t2!.t5Builder.instantiate()) }, t1: nil); t2 = S8533113_Root1().t2Builder.instantiate(seed); return t2!.t5Builder.instantiate().t4Builder.instantiate().anyT1Builder.instantiate(t2!.t5Builder.instantiate()).value }()"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNothingToAnInstantiatorOfAnotherPlace_whenItsCloserSeesAnotherDeclarationOfTheLabelThanItsPlace() async throws {
		// `T5` receives `t1: T6?` only if available, which nothing declares, so every `T5` is built with `nil`. `T5`'s place is
		// beneath `T2`'s forwarded `t1: T1`; `TX`, built beneath `T3`'s forwarded `t1: T7`, closes the loop `T5` -> `T3` -> `TX` ->
		// `T5`. The closer's look-up finds `T3`'s `t1`, and `T5`'s own place finds `T2`'s, another declaration, and `T5` reads `t1`
		// only as `nil`, so the closer passes nothing and `TX`'s function takes no `t1`.
		let fixture = [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(t2Builder: Instantiator<T2>) {
			        self.t2Builder = t2Builder
			    }

			    @Instantiated let t2Builder: Instantiator<T2>
			}
			""",
			"""
			@Instantiable
			public final class T1: Instantiable {
			    public init() {}


			}
			""",
			"""
			@Instantiable
			public final class T2: Instantiable {
			    public init(t1: T1, t5Builder: Instantiator<T5>) {
			        self.t1 = t1
			        self.t5Builder = t5Builder
			    }

			    @Forwarded let t1: T1
			    @Instantiated let t5Builder: Instantiator<T5>
			}
			""",
			"""
			@Instantiable
			public final class T3: Instantiable {
			    public init(t1: T7, closer: TX) {
			        self.t1 = t1
			        self.closer = closer
			    }

			    @Forwarded let t1: T7
			    @Instantiated let closer: TX
			}
			""",
			"""
			@Instantiable
			public final class T5: Instantiable {
			    public init(t3Builder: Instantiator<T3>, t1: T6?) {
			        self.t3Builder = t3Builder
			        self.t1 = t1
			    }

			    @Instantiated let t3Builder: Instantiator<T3>
			    @Received(onlyIfAvailable: true) let t1: T6?
			}
			""",
			"""
			@Instantiable
			public final class T6: Instantiable {
			    public init() {}


			}
			""",
			"""
			@Instantiable
			public final class T7: Instantiable {
			    public init() {}


			}
			""",
			"""
			@Instantiable
			public final class TX: Instantiable {
			    public init(t5Builder: Instantiator<T5>, t1: T6?) {
			        self.t5Builder = t5Builder
			        self.t1 = t1
			    }

			    @Instantiated let t5Builder: Instantiator<T5>
			    @Received(onlyIfAvailable: true) let t1: T6?
			}
			""",
		]
		let output = try await executeSafeDIToolTest(
			swiftFileContent: fixture,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": Self.closerSeesAnotherDeclarationCode])
		let fixtureFiles = Dictionary(uniqueKeysWithValues: zip(["Root.swift", "T1.swift", "T2.swift", "T3.swift", "T5.swift", "T6.swift", "T7.swift", "TX.swift"], fixture))
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: output.generatedFiles ?? [:]),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: ["Root+SafeDI.swift": Self.release245CloserSeesAnotherDeclarationCode]),
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe(name: "the T5 TX builds beneath T3", expression: "{ () -> T5 in let t5 = Root().t2Builder.instantiate(T1()).t5Builder.instantiate(); return t5.t3Builder.instantiate(T7()).closer.t5Builder.instantiate() }()"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesTheForwardedDeclarationToALoop_whenAMemberReadsItAsAValueBesideANilReceiveOfIt() async throws {
		// As in `…AndT1ForwardsNothing`, but `S8533113_T4` also receives `t1: S8533113_T1`, `S8533113_T2`'s forwarded value:
		// `S8533113_T5`'s function reads `t1` as a value through its built child `S8533113_T4` and as `nil` through
		// `S8533113_T1`'s receive, so the value read propagates to the loop and every call passes the forwarded `t1`.
		let fixture = [
			"""
			@Instantiable
			public final class S8533113_Leaf: Instantiable {
			    public init() {}
			}
			""",
			"""
			@Instantiable(isRoot: true)
			public final class S8533113_Root1: Instantiable {
			    public init(t2Builder: Instantiator<S8533113_T2>) {
			        self.t2Builder = t2Builder
			    }

			    @Instantiated let t2Builder: Instantiator<S8533113_T2>
			}
			""",
			"""
			@Instantiable
			public final class S8533113_T0: Instantiable, S8533113_T0Protocol {
			    public init() {
			    }

			}

			public protocol S8533113_T0Protocol: AnyObject {}

			public final class S8533113_AnyT0 {
			    public init(_ value: S8533113_T0) {
			        self.value = value
			    }

			    public let value: S8533113_T0
			}
			""",
			"""
			@Instantiable
			public final class S8533113_T1: Instantiable, S8533113_T1Protocol {
			    public init(anyT5Builder: ErasedInstantiator<(), S8533113_AnyT5>, t1: S8533113_T6?) {
			        self.anyT5Builder = anyT5Builder
			        self.t1 = t1
			    }

			    @Instantiated(fulfilledByType: "S8533113_T5", erasedToConcreteExistential: true) let anyT5Builder: ErasedInstantiator<(), S8533113_AnyT5>
			    @Received(onlyIfAvailable: true) let t1: S8533113_T6?
			}

			public protocol S8533113_T1Protocol: AnyObject {}

			public final class S8533113_AnyT1 {
			    public init(_ value: S8533113_T1) {
			        self.value = value
			    }

			    public let value: S8533113_T1
			}
			""",
			"""
			@Instantiable
			public final class S8533113_T2: Instantiable, S8533113_T2Protocol {
			    public init(t1: S8533113_T1, t5Builder: Instantiator<S8533113_T5>) {
			        self.t1 = t1
			        self.t5Builder = t5Builder
			    }

			    @Forwarded let t1: S8533113_T1
			    @Instantiated let t5Builder: Instantiator<S8533113_T5>
			}

			public protocol S8533113_T2Protocol: AnyObject {}
			""",
			"""
			@Instantiable
			public final class S8533113_T3: Instantiable, S8533113_T3Protocol {
			    public init() {
			    }

			}

			public protocol S8533113_T3Protocol: AnyObject {}
			""",
			"""
			@Instantiable
			public final class S8533113_T4: Instantiable, S8533113_T4Protocol {
			    public init(anyT1Builder: ErasedInstantiator<(), S8533113_AnyT1>, t1: S8533113_T1) {
			        self.anyT1Builder = anyT1Builder
			        self.t1 = t1
			    }

			    @Instantiated(fulfilledByType: "S8533113_T1", erasedToConcreteExistential: true) let anyT1Builder: ErasedInstantiator<(), S8533113_AnyT1>
			    @Received let t1: S8533113_T1
			}

			public protocol S8533113_T4Protocol: AnyObject {}
			""",
			"""
			@Instantiable
			public final class S8533113_T5: Instantiable, S8533113_T5Protocol {
			    public init(t4Builder: Instantiator<S8533113_T4>, t5Builder: Instantiator<S8533113_T5>) {
			        self.t4Builder = t4Builder
			        self.t5Builder = t5Builder
			    }

			    @Instantiated let t4Builder: Instantiator<S8533113_T4>
			    @Instantiated let t5Builder: Instantiator<S8533113_T5>
			}

			public protocol S8533113_T5Protocol: AnyObject {}

			public final class S8533113_AnyT5 {
			    public init(_ value: S8533113_T5) {
			        self.value = value
			    }

			    public let value: S8533113_T5
			}
			""",
			"""
			@Instantiable
			public final class S8533113_T6: Instantiable, S8533113_T6Protocol {
			    public init() {
			    }

			}

			public protocol S8533113_T6Protocol: AnyObject {}

			public final class S8533113_AnyT6 {
			    public init(_ value: S8533113_T6) {
			        self.value = value
			    }

			    public let value: S8533113_T6
			}
			""",
		]
		let output = try await executeSafeDIToolTest(
			swiftFileContent: fixture,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles == ["S8533113_Root1+SafeDI.swift": Self.memberReadsAValueBesideANilReceiveCode])
		let fixtureFiles = Dictionary(uniqueKeysWithValues: zip(["S8533113_Leaf.swift", "S8533113_Root1.swift", "S8533113_T0.swift", "S8533113_T1.swift", "S8533113_T2.swift", "S8533113_T3.swift", "S8533113_T4.swift", "S8533113_T5.swift", "S8533113_T6.swift"], fixture))
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: output.generatedFiles ?? [:]),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: ["S8533113_Root1+SafeDI.swift": Self.release245MemberReadsAValueBesideANilReceiveCode]),
			probes: [
				DifferentialValueProbe("S8533113_Root1()"),
				DifferentialValueProbe(name: "the T4 the root's T5 builds", expression: "{ () -> S8533113_T4 in var t2: S8533113_T2?; let seed = S8533113_T1(anyT5Builder: ErasedInstantiator<(), S8533113_AnyT5> { S8533113_AnyT5(t2!.t5Builder.instantiate()) }, t1: nil); t2 = S8533113_Root1().t2Builder.instantiate(seed); return t2!.t5Builder.instantiate().t4Builder.instantiate() }()"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	/// What 2.4.5 generates for the fixture of
	/// `generate_buildsTheReceiveOfAnotherTypeWithNil_whenALoopCloserCallsABodyThatReadsTheLabelOnlyAsNil`.
	private static let release245RootCode = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(SafeDI)
	import SafeDI
	#endif

	extension Root {
	    public convenience init() {
	        func __safeDI_lazyT6() -> T6 {
	            func __safeDI_anyT0Builder(t6: T0?) -> T0 {
	                func __safeDI_t4Builder(t6: T6) -> T4 {
	                    func __safeDI_t0Builder() -> T0 {
	                        let t4Builder = Instantiator<T4> {
	                            __safeDI_t4Builder(t6: $0)
	                        }
	                        func __safeDI_t6Builder() -> T6 {
	                            let anyT0Builder = ErasedInstantiator<(), AnyT0> {
	                                AnyT0(__safeDI_anyT0Builder(t6: nil))
	                            }
	                            func __safeDI_anyT1Builder() -> T1 {
	                                let t6Builder = Instantiator<T6>(__safeDI_t6Builder)
	                                return T1(t6Builder: t6Builder)
	                            }
	                            let anyT1Builder = ErasedInstantiator<(), AnyT1> {
	                                AnyT1(__safeDI_anyT1Builder())
	                            }
	                            return T6(anyT0Builder: anyT0Builder, anyT1Builder: anyT1Builder)
	                        }
	                        let t6Builder = Instantiator<T6>(__safeDI_t6Builder)
	                        return T0(t4Builder: t4Builder, t6Builder: t6Builder, t6: nil)
	                    }
	                    let t0Builder = Instantiator<T0>(__safeDI_t0Builder)
	                    return T4(t6: t6, t0Builder: t0Builder)
	                }
	                let t4Builder = Instantiator<T4> {
	                    __safeDI_t4Builder(t6: $0)
	                }
	                func __safeDI_t6Builder() -> T6 {
	                    let anyT0Builder = ErasedInstantiator<(), AnyT0> {
	                        AnyT0(__safeDI_anyT0Builder(t6: t6))
	                    }
	                    func __safeDI_anyT1Builder() -> T1 {
	                        let t6Builder = Instantiator<T6>(__safeDI_t6Builder)
	                        return T1(t6Builder: t6Builder)
	                    }
	                    let anyT1Builder = ErasedInstantiator<(), AnyT1> {
	                        AnyT1(__safeDI_anyT1Builder())
	                    }
	                    return T6(anyT0Builder: anyT0Builder, anyT1Builder: anyT1Builder)
	                }
	                let t6Builder = Instantiator<T6>(__safeDI_t6Builder)
	                return T0(t4Builder: t4Builder, t6Builder: t6Builder, t6: t6)
	            }
	            let anyT0Builder = ErasedInstantiator<(), AnyT0> {
	                AnyT0(__safeDI_anyT0Builder(t6: nil))
	            }
	            func __safeDI_anyT1Builder(t6: T0?) -> T1 {
	                func __safeDI_t6Builder(t6: T0?) -> T6 {
	                    func __safeDI_anyT0Builder() -> T0 {
	                        func __safeDI_t4Builder(t6: T6) -> T4 {
	                            func __safeDI_t0Builder() -> T0 {
	                                let t4Builder = Instantiator<T4> {
	                                    __safeDI_t4Builder(t6: $0)
	                                }
	                                let t6Builder = Instantiator<T6> {
	                                    __safeDI_t6Builder(t6: nil)
	                                }
	                                return T0(t4Builder: t4Builder, t6Builder: t6Builder, t6: nil)
	                            }
	                            let t0Builder = Instantiator<T0>(__safeDI_t0Builder)
	                            return T4(t6: t6, t0Builder: t0Builder)
	                        }
	                        let t4Builder = Instantiator<T4> {
	                            __safeDI_t4Builder(t6: $0)
	                        }
	                        let t6Builder = Instantiator<T6> {
	                            __safeDI_t6Builder(t6: t6)
	                        }
	                        return T0(t4Builder: t4Builder, t6Builder: t6Builder, t6: t6)
	                    }
	                    let anyT0Builder = ErasedInstantiator<(), AnyT0> {
	                        AnyT0(__safeDI_anyT0Builder())
	                    }
	                    let anyT1Builder = ErasedInstantiator<(), AnyT1> {
	                        AnyT1(__safeDI_anyT1Builder(t6: t6))
	                    }
	                    return T6(anyT0Builder: anyT0Builder, anyT1Builder: anyT1Builder)
	                }
	                let t6Builder = Instantiator<T6> {
	                    __safeDI_t6Builder(t6: t6)
	                }
	                return T1(t6Builder: t6Builder)
	            }
	            let anyT1Builder = ErasedInstantiator<(), AnyT1> {
	                AnyT1(__safeDI_anyT1Builder(t6: nil))
	            }
	            return T6(anyT0Builder: anyT0Builder, anyT1Builder: anyT1Builder)
	        }
	        let lazyT6 = LazilyInstantiated<T6>(__safeDI_lazyT6)
	        self.init(lazyT6: lazyT6)
	    }
	}
	"""

	/// What the tool generates for the fixture of
	/// `generate_passesTheForwardedDeclarationToAnInstantiatorOfItself_whenItsBodyReadsTheLabelOnlyAsNilAndT1ForwardsNothing`.
	private static let t1ForwardsNothingCode = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	extension S8533113_Root1 {
	    public convenience init() {
	        func __safeDI_t2Builder(t1: S8533113_T1) -> S8533113_T2 {
	            func __safeDI_t5Builder() -> S8533113_T5 {
	                func __safeDI_t4Builder() -> S8533113_T4 {
	                    func __safeDI_anyT1Builder() -> S8533113_T1 {
	                        let anyT5Builder = ErasedInstantiator<(), S8533113_AnyT5> {
	                            S8533113_AnyT5(__safeDI_t5Builder())
	                        }
	                        return S8533113_T1(anyT5Builder: anyT5Builder, t1: nil)
	                    }
	                    let anyT1Builder = ErasedInstantiator<(), S8533113_AnyT1> {
	                        S8533113_AnyT1(__safeDI_anyT1Builder())
	                    }
	                    return S8533113_T4(anyT1Builder: anyT1Builder)
	                }
	                let t4Builder = Instantiator<S8533113_T4>(__safeDI_t4Builder)
	                let t5Builder = Instantiator<S8533113_T5>(__safeDI_t5Builder)
	                return S8533113_T5(t4Builder: t4Builder, t5Builder: t5Builder)
	            }
	            let t5Builder = Instantiator<S8533113_T5>(__safeDI_t5Builder)
	            return S8533113_T2(t1: t1, t5Builder: t5Builder)
	        }
	        let t2Builder = Instantiator<S8533113_T2> {
	            __safeDI_t2Builder(t1: $0)
	        }
	        self.init(t2Builder: t2Builder)
	    }
	}
	"""

	/// What 2.4.5 generates for the fixture of
	/// `generate_passesTheForwardedDeclarationToAnInstantiatorOfItself_whenItsBodyReadsTheLabelOnlyAsNilAndT1ForwardsNothing`.
	private static let release245T1ForwardsNothingCode = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	extension S8533113_Root1 {
	    public convenience init() {
	        func __safeDI_t2Builder(t1: S8533113_T1) -> S8533113_T2 {
	            func __safeDI_t5Builder() -> S8533113_T5 {
	                func __safeDI_t4Builder() -> S8533113_T4 {
	                    func __safeDI_anyT1Builder() -> S8533113_T1 {
	                        func __safeDI_anyT5Builder() -> S8533113_T5 {
	                            let t4Builder = Instantiator<S8533113_T4>(__safeDI_t4Builder)
	                            let t5Builder = Instantiator<S8533113_T5>(__safeDI_t5Builder)
	                            return S8533113_T5(t4Builder: t4Builder, t5Builder: t5Builder)
	                        }
	                        let anyT5Builder = ErasedInstantiator<(), S8533113_AnyT5> {
	                            S8533113_AnyT5(__safeDI_anyT5Builder())
	                        }
	                        return S8533113_T1(anyT5Builder: anyT5Builder, t1: nil)
	                    }
	                    let anyT1Builder = ErasedInstantiator<(), S8533113_AnyT1> {
	                        S8533113_AnyT1(__safeDI_anyT1Builder())
	                    }
	                    return S8533113_T4(anyT1Builder: anyT1Builder)
	                }
	                let t4Builder = Instantiator<S8533113_T4>(__safeDI_t4Builder)
	                let t5Builder = Instantiator<S8533113_T5>(__safeDI_t5Builder)
	                return S8533113_T5(t4Builder: t4Builder, t5Builder: t5Builder)
	            }
	            let t5Builder = Instantiator<S8533113_T5>(__safeDI_t5Builder)
	            return S8533113_T2(t1: t1, t5Builder: t5Builder)
	        }
	        let t2Builder = Instantiator<S8533113_T2> {
	            __safeDI_t2Builder(t1: $0)
	        }
	        self.init(t2Builder: t2Builder)
	    }
	}
	"""

	/// What the tool generates for the fixture of
	/// `generate_passesTheForwardedDeclarationToAnInstantiatorOfItself_whenItsBodyReadsTheLabelOnlyAsNilAndT1ForwardsAT5`.
	private static let t1ForwardsAT5Code = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	extension S8533113_Root1 {
	    public convenience init() {
	        func __safeDI_t2Builder(t1: S8533113_T1) -> S8533113_T2 {
	            func __safeDI_t5Builder() -> S8533113_T5 {
	                func __safeDI_t4Builder() -> S8533113_T4 {
	                    func __safeDI_anyT1Builder(t5: S8533113_T5) -> S8533113_T1 {
	                        let anyT5Builder = ErasedInstantiator<(), S8533113_AnyT5> {
	                            S8533113_AnyT5(__safeDI_t5Builder())
	                        }
	                        return S8533113_T1(t5: t5, anyT5Builder: anyT5Builder, t1: nil)
	                    }
	                    let anyT1Builder = ErasedInstantiator<S8533113_T5, S8533113_AnyT1> {
	                        S8533113_AnyT1(__safeDI_anyT1Builder(t5: $0))
	                    }
	                    return S8533113_T4(anyT1Builder: anyT1Builder)
	                }
	                let t4Builder = Instantiator<S8533113_T4>(__safeDI_t4Builder)
	                let t5Builder = Instantiator<S8533113_T5>(__safeDI_t5Builder)
	                return S8533113_T5(t4Builder: t4Builder, t5Builder: t5Builder)
	            }
	            let t5Builder = Instantiator<S8533113_T5>(__safeDI_t5Builder)
	            return S8533113_T2(t1: t1, t5Builder: t5Builder)
	        }
	        let t2Builder = Instantiator<S8533113_T2> {
	            __safeDI_t2Builder(t1: $0)
	        }
	        self.init(t2Builder: t2Builder)
	    }
	}
	"""

	/// What 2.4.5 generates for the fixture of
	/// `generate_passesTheForwardedDeclarationToAnInstantiatorOfItself_whenItsBodyReadsTheLabelOnlyAsNilAndT1ForwardsAT5`.
	private static let release245T1ForwardsAT5Code = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	extension S8533113_Root1 {
	    public convenience init() {
	        func __safeDI_t2Builder(t1: S8533113_T1) -> S8533113_T2 {
	            func __safeDI_t5Builder() -> S8533113_T5 {
	                func __safeDI_t4Builder() -> S8533113_T4 {
	                    func __safeDI_anyT1Builder(t5: S8533113_T5) -> S8533113_T1 {
	                        func __safeDI_anyT5Builder() -> S8533113_T5 {
	                            let t4Builder = Instantiator<S8533113_T4>(__safeDI_t4Builder)
	                            let t5Builder = Instantiator<S8533113_T5>(__safeDI_t5Builder)
	                            return S8533113_T5(t4Builder: t4Builder, t5Builder: t5Builder)
	                        }
	                        let anyT5Builder = ErasedInstantiator<(), S8533113_AnyT5> {
	                            S8533113_AnyT5(__safeDI_anyT5Builder())
	                        }
	                        return S8533113_T1(t5: t5, anyT5Builder: anyT5Builder, t1: nil)
	                    }
	                    let anyT1Builder = ErasedInstantiator<S8533113_T5, S8533113_AnyT1> {
	                        S8533113_AnyT1(__safeDI_anyT1Builder(t5: $0))
	                    }
	                    return S8533113_T4(anyT1Builder: anyT1Builder)
	                }
	                let t4Builder = Instantiator<S8533113_T4>(__safeDI_t4Builder)
	                let t5Builder = Instantiator<S8533113_T5>(__safeDI_t5Builder)
	                return S8533113_T5(t4Builder: t4Builder, t5Builder: t5Builder)
	            }
	            let t5Builder = Instantiator<S8533113_T5>(__safeDI_t5Builder)
	            return S8533113_T2(t1: t1, t5Builder: t5Builder)
	        }
	        let t2Builder = Instantiator<S8533113_T2> {
	            __safeDI_t2Builder(t1: $0)
	        }
	        self.init(t2Builder: t2Builder)
	    }
	}
	"""

	/// What the tool generates for the fixture of `generate_passesNothingToAnInstantiatorOfAnotherPlace_whenItsCloserSeesAnotherDeclarationOfTheLabelThanItsPlace`.
	private static let closerSeesAnotherDeclarationCode = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	extension Root {
	    public convenience init() {
	        func __safeDI_t5Builder() -> T5 {
	            let t3Builder = Instantiator<T3> {
	                __safeDI_t3Builder(t1: $0)
	            }
	            return T5(t3Builder: t3Builder, t1: nil)
	        }
	        func __safeDI_t3Builder(t1: T7) -> T3 {
	            let closer: TX = __safeDI_closer()
	            return T3(t1: t1, closer: closer)
	        }
	        func __safeDI_closer() -> TX {
	            let t5Builder = Instantiator<T5>(__safeDI_t5Builder)
	            return TX(t5Builder: t5Builder, t1: nil)
	        }
	        func __safeDI_t2Builder(t1: T1) -> T2 {
	            let t5Builder = Instantiator<T5>(__safeDI_t5Builder)
	            return T2(t1: t1, t5Builder: t5Builder)
	        }
	        let t2Builder = Instantiator<T2> {
	            __safeDI_t2Builder(t1: $0)
	        }
	        self.init(t2Builder: t2Builder)
	    }
	}
	"""

	/// What 2.4.5 generates for the fixture of `generate_passesNothingToAnInstantiatorOfAnotherPlace_whenItsCloserSeesAnotherDeclarationOfTheLabelThanItsPlace`.
	private static let release245CloserSeesAnotherDeclarationCode = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	extension Root {
	    public convenience init() {
	        func __safeDI_t5Builder() -> T5 {
	            let t3Builder = Instantiator<T3> {
	                __safeDI_t3Builder(t1: $0)
	            }
	            return T5(t3Builder: t3Builder, t1: nil)
	        }
	        func __safeDI_t3Builder(t1: T7) -> T3 {
	            let closer: TX = __safeDI_closer()
	            return T3(t1: t1, closer: closer)
	        }
	        func __safeDI_closer() -> TX {
	            let t5Builder = Instantiator<T5>(__safeDI_t5Builder)
	            return TX(t5Builder: t5Builder, t1: nil)
	        }
	        func __safeDI_t2Builder(t1: T1) -> T2 {
	            let t5Builder = Instantiator<T5>(__safeDI_t5Builder)
	            return T2(t1: t1, t5Builder: t5Builder)
	        }
	        let t2Builder = Instantiator<T2> {
	            __safeDI_t2Builder(t1: $0)
	        }
	        self.init(t2Builder: t2Builder)
	    }
	}
	"""

	/// What the tool generates for the fixture of `generate_passesTheForwardedDeclarationToALoop_whenAMemberReadsItAsAValueBesideANilReceiveOfIt`.
	private static let memberReadsAValueBesideANilReceiveCode = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	extension S8533113_Root1 {
	    public convenience init() {
	        func __safeDI_t2Builder(t1: S8533113_T1) -> S8533113_T2 {
	            func __safeDI_t5Builder() -> S8533113_T5 {
	                func __safeDI_t4Builder() -> S8533113_T4 {
	                    func __safeDI_anyT1Builder() -> S8533113_T1 {
	                        let anyT5Builder = ErasedInstantiator<(), S8533113_AnyT5> {
	                            S8533113_AnyT5(__safeDI_t5Builder())
	                        }
	                        return S8533113_T1(anyT5Builder: anyT5Builder, t1: nil)
	                    }
	                    let anyT1Builder = ErasedInstantiator<(), S8533113_AnyT1> {
	                        S8533113_AnyT1(__safeDI_anyT1Builder())
	                    }
	                    return S8533113_T4(anyT1Builder: anyT1Builder, t1: t1)
	                }
	                let t4Builder = Instantiator<S8533113_T4>(__safeDI_t4Builder)
	                let t5Builder = Instantiator<S8533113_T5>(__safeDI_t5Builder)
	                return S8533113_T5(t4Builder: t4Builder, t5Builder: t5Builder)
	            }
	            let t5Builder = Instantiator<S8533113_T5>(__safeDI_t5Builder)
	            return S8533113_T2(t1: t1, t5Builder: t5Builder)
	        }
	        let t2Builder = Instantiator<S8533113_T2> {
	            __safeDI_t2Builder(t1: $0)
	        }
	        self.init(t2Builder: t2Builder)
	    }
	}
	"""

	/// What 2.4.5 generates for the fixture of `generate_passesTheForwardedDeclarationToALoop_whenAMemberReadsItAsAValueBesideANilReceiveOfIt`.
	private static let release245MemberReadsAValueBesideANilReceiveCode = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	extension S8533113_Root1 {
	    public convenience init() {
	        func __safeDI_t2Builder(t1: S8533113_T1) -> S8533113_T2 {
	            func __safeDI_t5Builder() -> S8533113_T5 {
	                func __safeDI_t4Builder() -> S8533113_T4 {
	                    func __safeDI_anyT1Builder() -> S8533113_T1 {
	                        func __safeDI_anyT5Builder() -> S8533113_T5 {
	                            let t4Builder = Instantiator<S8533113_T4>(__safeDI_t4Builder)
	                            let t5Builder = Instantiator<S8533113_T5>(__safeDI_t5Builder)
	                            return S8533113_T5(t4Builder: t4Builder, t5Builder: t5Builder)
	                        }
	                        let anyT5Builder = ErasedInstantiator<(), S8533113_AnyT5> {
	                            S8533113_AnyT5(__safeDI_anyT5Builder())
	                        }
	                        return S8533113_T1(anyT5Builder: anyT5Builder, t1: nil)
	                    }
	                    let anyT1Builder = ErasedInstantiator<(), S8533113_AnyT1> {
	                        S8533113_AnyT1(__safeDI_anyT1Builder())
	                    }
	                    return S8533113_T4(anyT1Builder: anyT1Builder, t1: t1)
	                }
	                let t4Builder = Instantiator<S8533113_T4>(__safeDI_t4Builder)
	                let t5Builder = Instantiator<S8533113_T5>(__safeDI_t5Builder)
	                return S8533113_T5(t4Builder: t4Builder, t5Builder: t5Builder)
	            }
	            let t5Builder = Instantiator<S8533113_T5>(__safeDI_t5Builder)
	            return S8533113_T2(t1: t1, t5Builder: t5Builder)
	        }
	        let t2Builder = Instantiator<S8533113_T2> {
	            __safeDI_t2Builder(t1: $0)
	        }
	        self.init(t2Builder: t2Builder)
	    }
	}
	"""

	private var filesToDelete: [URL]
}
