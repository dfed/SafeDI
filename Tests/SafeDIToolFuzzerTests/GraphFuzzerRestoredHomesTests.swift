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

/// The node records oracle's restore of a mock's homes, which makes a mock laid out from its node records comparable with
/// the mock its tree's walk writes (`NodeRecordsChecks.outcomeJudgingMockText`). Each text is the shape of a base corpus
/// seed whose restored text the approved-differences reader could not read: a call still handing overrides to a function
/// that no longer took them (seed 3136), a parameter whose type holds a comma inside generic arguments (seed 3609), and
/// an erased instantiator or a `LazilyInstantiated` around a closure that only calls a function (seeds 3136 and 3360),
/// overrides of a function type whose parameters are a tuple's (seed 4401), and a function moved out of the function
/// whose overrides it reads (seed 3136).
struct GraphFuzzerRestoredHomesTests {
	@Test
	func passingOverridesInPlace_leavesFunctionTakingOverrides_whenAnotherFunctionTakingOverridesCallsItWithAnotherRead() {
		let text = """
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        func __safeDI_t2(safeDIOverrides: T2.SafeDIMockConfiguration) -> T2 {
		            T2(x: safeDIOverrides.x)
		        }
		        func __safeDI_t5(safeDIOverrides: T5.SafeDIMockConfiguration) -> T5 {
		            let t2 = __safeDI_t2(safeDIOverrides: safeDIOverrides.t2)
		            return T5(t2: t2)
		        }
		        let t2 = __safeDI_t2(safeDIOverrides: safeDIOverrides.t2)
		        let t5 = __safeDI_t5(safeDIOverrides: safeDIOverrides.t5)
		        return Root(t2: t2, t5: t5)
		    }
		}
		"""

		#expect(GraphFuzzerRestoredHomes.passingOverridesInPlace(text) == """
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        func __safeDI_t2(safeDIOverrides: T2.SafeDIMockConfiguration) -> T2 {
		            T2(x: safeDIOverrides.x)
		        }
		        func __safeDI_t5() -> T5 {
		            let t2 = __safeDI_t2(safeDIOverrides: safeDIOverrides.t5.t2)
		            return T5(t2: t2)
		        }
		        let t2 = __safeDI_t2(safeDIOverrides: safeDIOverrides.t2)
		        let t5 = __safeDI_t5()
		        return Root(t2: t2, t5: t5)
		    }
		}
		""")
	}

	@Test
	func comparableWithHomesRestored_keepsGenericArgumentsWhole_whenParameterTypeHoldsComma() {
		let text = """
		extension Root {
		    static func mock() -> Root {
		        func __safeDI_t2(anyT3Builder: ErasedInstantiator<LazilyInstantiated<Value>, AnyT3>?, onTap: (Int, Int) -> Void) -> T2 {
		            T2(anyT3Builder: anyT3Builder, onTap: onTap)
		        }
		        let t2 = __safeDI_t2(anyT3Builder: anyT3Builder, onTap: handler)
		        return Root(t2: t2)
		    }
		}
		"""

		#expect(NodeRecordsChecks.comparableWithHomesRestored(text) == """
		extension Root {
		    static func mock() -> Root {
		        func __safeDI_t2() -> T2 {
		            T2(anyT3Builder: anyT3Builder, onTap: handler)
		        }
		        let t2 = __safeDI_t2()
		        return Root(t2: t2)
		    }
		}
		""")
	}

	@Test
	func comparableWithHomesRestored_handsFunctionToWrapper_whenErasedOrLazyWrapperClosureOnlyCallsIt() {
		let text = """
		extension Root {
		    static func mock() -> Root {
		        func __safeDI_lazyT0() -> AnyT9 {
		            AnyT9(T9())
		        }
		        func __safeDI_t5() -> AnyT5 {
		            AnyT5(T5())
		        }
		        let lazyT0 = LazilyInstantiated<AnyT9> {
		            __safeDI_lazyT0()
		        }
		        let t5Builder = ErasedInstantiator<(), AnyT5> {
		            __safeDI_t5()
		        }
		        return Root(lazyT0: lazyT0, t5Builder: t5Builder)
		    }
		}
		"""

		#expect(NodeRecordsChecks.comparableWithHomesRestored(text) == """
		extension Root {
		    static func mock() -> Root {
		        func __safeDI_lazyT0() -> AnyT9 {
		            AnyT9(T9())
		        }
		        func __safeDI_t5() -> AnyT5 {
		            AnyT5(T5())
		        }
		        let lazyT0 = LazilyInstantiated<AnyT9>(__safeDI_lazyT0)
		        let t5Builder = ErasedInstantiator<(), AnyT5>(__safeDI_t5)
		        return Root(lazyT0: lazyT0, t5Builder: t5Builder)
		    }
		}
		""")
	}

	@Test
	func passingOverridesInPlace_removesWholeOverridesParameter_whenItsTypeIsFunctionTakingSeveralValues() {
		let text = """
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        func __safeDI_child(first: Int, safeDIOverrides: ((Int, (x: Int?, y: String)) -> Child)?) -> Child {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(first, (x: nil, y: "")) } else { Child(first: first) }
		        }
		        let child = __safeDI_child(first: 1, safeDIOverrides: safeDIOverrides.child)
		        return Root(child: child)
		    }
		}
		"""

		#expect(GraphFuzzerRestoredHomes.passingOverridesInPlace(text) == """
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        func __safeDI_child(first: Int) -> Child {
		            if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(first, (x: nil, y: "")) } else { Child(first: first) }
		        }
		        let child = __safeDI_child(first: 1)
		        return Root(child: child)
		    }
		}
		""")
	}

	@Test
	func comparableWithHomesRestored_keepsFunctionInsideFunctionWhoseOverridesItReads_whenOuterFunctionIsHandedOverrides() {
		let text = """
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        func __safeDI_t2(safeDIOverrides: T2.SafeDIMockConfiguration) -> T2 {
		            func __safeDI_t0() -> T0 {
		                if let safeDIBuilder = safeDIOverrides.t0 { safeDIBuilder() } else { T0() }
		            }
		            func __safeDI_leaf() -> Leaf {
		                Leaf()
		            }
		            return T2(t0: __safeDI_t0(), leaf: __safeDI_leaf())
		        }
		        let first = __safeDI_t2(safeDIOverrides: safeDIOverrides.first)
		        let second = __safeDI_t2(safeDIOverrides: safeDIOverrides.second)
		        return Root(first: first, second: second)
		    }
		}
		"""

		#expect(NodeRecordsChecks.comparableWithHomesRestored(text) == """
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        func __safeDI_leaf() -> Leaf {
		            Leaf()
		        }
		        func __safeDI_t2(safeDIOverrides: T2.SafeDIMockConfiguration) -> T2 {
		            func __safeDI_t0() -> T0 {
		                if let safeDIBuilder = safeDIOverrides.t0 { safeDIBuilder() } else { T0() }
		            }
		            return T2(t0: __safeDI_t0(), leaf: __safeDI_leaf())
		        }
		        let first = __safeDI_t2(safeDIOverrides: safeDIOverrides.first)
		        let second = __safeDI_t2(safeDIOverrides: safeDIOverrides.second)
		        return Root(first: first, second: second)
		    }
		}
		""")
	}

	@Test
	func comparableWithHomesRestored_keepsFunctionNested_whenEnclosingLevelDeclaresFunctionOfItsName() {
		let text = """
		extension Root {
		    static func mock() -> Root {
		        func __safeDI_t0() -> T0 {
		            T0()
		        }
		        func __safeDI_t2() -> T2 {
		            func __safeDI_t0() -> T0 {
		                T0(x: 1)
		            }
		            func __safeDI_leaf() -> Leaf {
		                Leaf()
		            }
		            return T2(t0: __safeDI_t0(), leaf: __safeDI_leaf())
		        }
		        let t0 = __safeDI_t0()
		        let t2 = __safeDI_t2()
		        return Root(t0: t0, t2: t2)
		    }
		}
		"""

		#expect(NodeRecordsChecks.comparableWithHomesRestored(text) == """
		extension Root {
		    static func mock() -> Root {
		        func __safeDI_leaf() -> Leaf {
		            Leaf()
		        }
		        func __safeDI_t0() -> T0 {
		            T0()
		        }
		        func __safeDI_t2() -> T2 {
		            func __safeDI_t0() -> T0 {
		                T0(x: 1)
		            }
		            return T2(t0: __safeDI_t0(), leaf: __safeDI_leaf())
		        }
		        let t0 = __safeDI_t0()
		        let t2 = __safeDI_t2()
		        return Root(t0: t0, t2: t2)
		    }
		}
		""")
	}

	@Test
	func comparableWithHomesRestored_readsNestedFunctionsOwnParameter_whenItRedeclaresParameterReadInPlace() {
		let text = """
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        func __safeDI_t0() -> T0 {
		            T0()
		        }
		        func __safeDI_t2(safeDIOverrides: T2.SafeDIMockConfiguration) -> T2 {
		            func __safeDI_t0(safeDIOverrides: (() -> T0)?) -> T0 {
		                if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { T0() }
		            }
		            let t0Builder = Instantiator<T0> {
		                __safeDI_t0(safeDIOverrides: safeDIOverrides.t0Builder)
		            }
		            return T2(t0Builder: t0Builder)
		        }
		        let t0 = __safeDI_t0()
		        let t2 = __safeDI_t2(safeDIOverrides: safeDIOverrides.t2)
		        return Root(t0: t0, t2: t2)
		    }
		}
		"""

		#expect(NodeRecordsChecks.comparableWithHomesRestored(text) == """
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        func __safeDI_t0() -> T0 {
		            T0()
		        }
		        func __safeDI_t2() -> T2 {
		            func __safeDI_t0() -> T0 {
		                if let safeDIBuilder = safeDIOverrides.t2.t0Builder { safeDIBuilder() } else { T0() }
		            }
		            let t0Builder = Instantiator<T0>(__safeDI_t0)
		            return T2(t0Builder: t0Builder)
		        }
		        let t0 = __safeDI_t0()
		        let t2 = __safeDI_t2()
		        return Root(t0: t0, t2: t2)
		    }
		}
		""")
	}

	@Test
	func comparableWithHomesRestored_keepsFunctionNested_whenItCallsSiblingThatStaysNested() {
		let text = """
		extension Root {
		    static func mock() -> Root {
		        func __safeDI_t0() -> T2 {
		            T2()
		        }
		        func __safeDI_lazyT1() -> T1 {
		            func __safeDI_t0() -> T0 {
		                T0()
		            }
		            func __safeDI_t3() -> T3 {
		                T3(t0: __safeDI_t0())
		            }
		            func __safeDI_leaf() -> Leaf {
		                Leaf()
		            }
		            return T1(t3: __safeDI_t3(), leaf: __safeDI_leaf())
		        }
		        let t0 = __safeDI_t0()
		        let lazyT1 = __safeDI_lazyT1()
		        return Root(t0: t0, lazyT1: lazyT1)
		    }
		}
		"""

		#expect(NodeRecordsChecks.comparableWithHomesRestored(text) == """
		extension Root {
		    static func mock() -> Root {
		        func __safeDI_lazyT1() -> T1 {
		            func __safeDI_t0() -> T0 {
		                T0()
		            }
		            func __safeDI_t3() -> T3 {
		                T3(t0: __safeDI_t0())
		            }
		            return T1(t3: __safeDI_t3(), leaf: __safeDI_leaf())
		        }
		        func __safeDI_leaf() -> Leaf {
		            Leaf()
		        }
		        func __safeDI_t0() -> T2 {
		            T2()
		        }
		        let t0 = __safeDI_t0()
		        let lazyT1 = __safeDI_lazyT1()
		        return Root(t0: t0, lazyT1: lazyT1)
		    }
		}
		""")
	}

	@Test
	func comparableWithHomesRestored_keepsParameter_whenEveryCallHandsReadOfCallingFunctionsOwnParameter() {
		let text = """
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        func __safeDI_t0(safeDIOverrides: T0.SafeDIMockConfiguration) -> T0 {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder() } else { T0() }
		        }
		        func __safeDI_t2(safeDIOverrides: T2.SafeDIMockConfiguration) -> T2 {
		            T2(t0: __safeDI_t0(safeDIOverrides: safeDIOverrides.t0))
		        }
		        let first = __safeDI_t2(safeDIOverrides: safeDIOverrides.first)
		        let second = __safeDI_t2(safeDIOverrides: safeDIOverrides.second)
		        return Root(first: first, second: second)
		    }
		}
		"""

		#expect(NodeRecordsChecks.comparableWithHomesRestored(text) == text)
	}

	@Test
	func comparableWithHomesRestored_dropsArgumentFromCallInsideFunction_whenParameterIsReadInPlaceOfOneValue() {
		let text = """
		extension Root {
		    static func mock() -> Root {
		        func __safeDI_t2(alias: Alias) -> T2 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2(alias: alias)
		            }
		            return T2(t2Builder: t2Builder, alias: alias)
		        }
		        let t2 = __safeDI_t2(alias: alias)
		        return Root(t2: t2)
		    }
		}
		"""

		#expect(NodeRecordsChecks.comparableWithHomesRestored(text) == """
		extension Root {
		    static func mock() -> Root {
		        func __safeDI_t2() -> T2 {
		            let t2Builder = Instantiator<T2>(__safeDI_t2)
		            return T2(t2Builder: t2Builder, alias: alias)
		        }
		        let t2 = __safeDI_t2()
		        return Root(t2: t2)
		    }
		}
		""")
	}

	@Test
	func comparableWithHomesRestored_readsAsWalk_whenOneFunctionIsHandedEachCallersConfigurationWhereWalkNestsCopyOfItsName() {
		// A home's function, put back once beside its callers, is handed each caller's configuration; the walk declares
		// the first copy in the body and nests the second, of the same name, in the function that calls it.
		let nodeRecords = """
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        func __safeDI_feature(safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
		            let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(mark) } else { Feature(mark: mark) }
		        }
		        func __safeDI_holder() -> Holder {
		            let feature: Feature = __safeDI_feature(safeDIOverrides: safeDIOverrides.screen.holder.feature)
		            return if let safeDIBuilder = safeDIOverrides.screen.holder.safeDIBuilder { safeDIBuilder(feature) } else { Holder(feature: feature) }
		        }
		        func __safeDI_screen() -> Screen {
		            let feature: Feature = __safeDI_feature(safeDIOverrides: safeDIOverrides.screen.feature)
		            let holder: Holder = __safeDI_holder()
		            return if let safeDIBuilder = safeDIOverrides.screen.safeDIBuilder { safeDIBuilder(feature, holder) } else { Screen(feature: feature, holder: holder) }
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(screen: screen)
		    }
		}
		"""
		let walk = """
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        func __safeDI_feature() -> Feature {
		            let mark = if let safeDIBuilder = safeDIOverrides.screen.feature.mark { safeDIBuilder() } else { Mark() }
		            return if let safeDIBuilder = safeDIOverrides.screen.feature.safeDIBuilder { safeDIBuilder(mark) } else { Feature(mark: mark) }
		        }
		        func __safeDI_holder() -> Holder {
		            func __safeDI_feature() -> Feature {
		                let mark = if let safeDIBuilder = safeDIOverrides.screen.holder.feature.mark { safeDIBuilder() } else { Mark() }
		                return if let safeDIBuilder = safeDIOverrides.screen.holder.feature.safeDIBuilder { safeDIBuilder(mark) } else { Feature(mark: mark) }
		            }
		            let feature: Feature = __safeDI_feature()
		            return if let safeDIBuilder = safeDIOverrides.screen.holder.safeDIBuilder { safeDIBuilder(feature) } else { Holder(feature: feature) }
		        }
		        func __safeDI_screen() -> Screen {
		            let feature: Feature = __safeDI_feature()
		            let holder: Holder = __safeDI_holder()
		            return if let safeDIBuilder = safeDIOverrides.screen.safeDIBuilder { safeDIBuilder(feature, holder) } else { Screen(feature: feature, holder: holder) }
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(screen: screen)
		    }
		}
		"""

		#expect(NodeRecordsChecks.comparableWithHomesRestored(nodeRecords) == NodeRecordsChecks.comparableWithHomesRestored(walk))
	}

	@Test
	func comparableWithHomesRestored_differsFromWalk_whenCallerHandsSharedFunctionAnotherCallersConfiguration() {
		let nodeRecords = """
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        func __safeDI_feature(safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
		            let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(mark) } else { Feature(mark: mark) }
		        }
		        func __safeDI_holder() -> Holder {
		            let feature: Feature = __safeDI_feature(safeDIOverrides: safeDIOverrides.screen.feature)
		            return if let safeDIBuilder = safeDIOverrides.screen.holder.safeDIBuilder { safeDIBuilder(feature) } else { Holder(feature: feature) }
		        }
		        func __safeDI_screen() -> Screen {
		            let feature: Feature = __safeDI_feature(safeDIOverrides: safeDIOverrides.screen.feature)
		            let holder: Holder = __safeDI_holder()
		            return if let safeDIBuilder = safeDIOverrides.screen.safeDIBuilder { safeDIBuilder(feature, holder) } else { Screen(feature: feature, holder: holder) }
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(screen: screen)
		    }
		}
		"""
		let walk = """
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        func __safeDI_feature() -> Feature {
		            let mark = if let safeDIBuilder = safeDIOverrides.screen.feature.mark { safeDIBuilder() } else { Mark() }
		            return if let safeDIBuilder = safeDIOverrides.screen.feature.safeDIBuilder { safeDIBuilder(mark) } else { Feature(mark: mark) }
		        }
		        func __safeDI_holder() -> Holder {
		            func __safeDI_feature() -> Feature {
		                let mark = if let safeDIBuilder = safeDIOverrides.screen.holder.feature.mark { safeDIBuilder() } else { Mark() }
		                return if let safeDIBuilder = safeDIOverrides.screen.holder.feature.safeDIBuilder { safeDIBuilder(mark) } else { Feature(mark: mark) }
		            }
		            let feature: Feature = __safeDI_feature()
		            return if let safeDIBuilder = safeDIOverrides.screen.holder.safeDIBuilder { safeDIBuilder(feature) } else { Holder(feature: feature) }
		        }
		        func __safeDI_screen() -> Screen {
		            let feature: Feature = __safeDI_feature()
		            let holder: Holder = __safeDI_holder()
		            return if let safeDIBuilder = safeDIOverrides.screen.safeDIBuilder { safeDIBuilder(feature, holder) } else { Screen(feature: feature, holder: holder) }
		        }
		        let screen: Screen = __safeDI_screen()
		        return Root(screen: screen)
		    }
		}
		"""

		#expect(NodeRecordsChecks.comparableWithHomesRestored(nodeRecords) != NodeRecordsChecks.comparableWithHomesRestored(walk))
	}

	@Test
	func comparableWithHomesRestored_readsAsWalk_whenFunctionTakingConfigurationIsCalledTwiceByOneFunctionThatTakesConfiguration() {
		// One function serves two properties of one type, each handed its configuration by a function itself handed one;
		// the walk nests a copy named after each property, and each copy's own function beneath it (seed 260).
		let nodeRecords = """
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        func __safeDI_lazyT3(safeDIOverrides: T3.SafeDIMockConfiguration) -> T3 {
		            let t1Builder = Instantiator<T5> {
		                __safeDI_t1Builder(t3: $0, safeDIOverrides: safeDIOverrides.t1Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(t1Builder) } else { T3(t1Builder: t1Builder) }
		        }
		        func __safeDI_t1Builder(t3: T3, safeDIOverrides: T5.SafeDIMockConfiguration) -> T5 {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(t3) } else { T5(t3: t3) }
		        }
		        func __safeDI_t2Builder(safeDIOverrides: T2.SafeDIMockConfiguration) -> T2 {
		            let lazyT3 = LazilyInstantiated<T3> {
		                __safeDI_lazyT3(safeDIOverrides: safeDIOverrides.lazyT3)
		            }
		            let t3Builder = Instantiator<T3> {
		                __safeDI_lazyT3(safeDIOverrides: safeDIOverrides.t3Builder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(lazyT3, t3Builder) } else { T2(lazyT3: lazyT3, t3Builder: t3Builder) }
		        }
		        let t2Builder = Instantiator<T2> {
		            __safeDI_t2Builder(safeDIOverrides: safeDIOverrides.t2Builder)
		        }
		        return Root(t2Builder: t2Builder)
		    }
		}
		"""
		let walk = """
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        func __safeDI_t2Builder() -> T2 {
		            func __safeDI_lazyT3() -> T3 {
		                func __safeDI_t1Builder(t3: T3) -> T5 {
		                    if let safeDIBuilder = safeDIOverrides.t2Builder.lazyT3.t1Builder.safeDIBuilder { safeDIBuilder(t3) } else { T5(t3: t3) }
		                }
		                let t1Builder = Instantiator<T5> {
		                    __safeDI_t1Builder(t3: $0)
		                }
		                return if let safeDIBuilder = safeDIOverrides.t2Builder.lazyT3.safeDIBuilder { safeDIBuilder(t1Builder) } else { T3(t1Builder: t1Builder) }
		            }
		            let lazyT3 = LazilyInstantiated<T3>(__safeDI_lazyT3)
		            func __safeDI_t3Builder() -> T3 {
		                func __safeDI_t1Builder(t3: T3) -> T5 {
		                    if let safeDIBuilder = safeDIOverrides.t2Builder.t3Builder.t1Builder.safeDIBuilder { safeDIBuilder(t3) } else { T5(t3: t3) }
		                }
		                let t1Builder = Instantiator<T5> {
		                    __safeDI_t1Builder(t3: $0)
		                }
		                return if let safeDIBuilder = safeDIOverrides.t2Builder.t3Builder.safeDIBuilder { safeDIBuilder(t1Builder) } else { T3(t1Builder: t1Builder) }
		            }
		            let t3Builder = Instantiator<T3>(__safeDI_t3Builder)
		            return if let safeDIBuilder = safeDIOverrides.t2Builder.safeDIBuilder { safeDIBuilder(lazyT3, t3Builder) } else { T2(lazyT3: lazyT3, t3Builder: t3Builder) }
		        }
		        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
		        return Root(t2Builder: t2Builder)
		    }
		}
		"""

		#expect(NodeRecordsChecks.comparableWithHomesRestored(nodeRecords) == NodeRecordsChecks.comparableWithHomesRestored(walk))
	}
}
