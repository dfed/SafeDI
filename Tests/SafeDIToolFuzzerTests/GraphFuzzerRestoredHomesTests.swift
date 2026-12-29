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

/// The restore of a mock's homes (`GraphFuzzerRestoredHomes`), which makes a mock that calls homes comparable with one
/// that declares them. Each text is the shape of a base corpus seed: a call still handing overrides to a function that
/// no longer took them (seed 3136), and overrides of a function type whose parameters are a tuple's (seed 4401).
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
	func restoring_writesHomeOutAsLocalFunction_whenMockThatCallsItRecordsNoClaims() {
		let mock = """
		#if DEBUG
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        let token = Token()
		        let child: Child = Child.__safeDI_mockBuilder(token: token, safeDIOverrides: safeDIOverrides.child)
		        return Root(token: token, child: child)
		    }
		}
		#endif
		"""
		let home = """
		#if DEBUG
		extension Child {
		    static func __safeDI_mockBuilder(token: Token, safeDIOverrides: Child.SafeDIMockConfiguration) -> Child {
		        func __safeDI_leafBuilder(safeDIBuilder: (() -> Leaf)?) -> Leaf {
		            if let safeDIBuilder { safeDIBuilder() } else { Leaf() }
		        }
		        let leafBuilder = Instantiator<Leaf> {
		            __safeDI_leafBuilder(safeDIBuilder: safeDIOverrides.leafBuilder)
		        }
		        return Child(token: token, leafBuilder: leafBuilder)
		    }
		}
		#endif
		"""

		#expect(GraphFuzzerRestoredHomes.restoring(["Root.swift": mock + "\n\n" + home]) == ["Root.swift": """
		#if DEBUG
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        func __safeDI_leafBuilder(safeDIBuilder: (() -> Leaf)?) -> Leaf {
		            if let safeDIBuilder { safeDIBuilder() } else { Leaf() }
		        }
		        func __safeDI_child(token: Token) -> Child {
		            let leafBuilder = Instantiator<Leaf> {
		                __safeDI_leafBuilder(safeDIBuilder: safeDIOverrides.child.leafBuilder)
		            }
		            return Child(token: token, leafBuilder: leafBuilder)
		        }
		        let token = Token()
		        let child: Child = __safeDI_child(token: token)
		        return Root(token: token, child: child)
		    }
		}
		#endif
		"""])
	}

	@Test
	func restoring_writesHomesBehindTheMockThatCallsThem_whenTheirLocalFunctionsDifferUnderOneNameAndAnotherFileHoldsOne() {
		let mock = """
		#if DEBUG
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        let left: Left = Left.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.left)
		        let right: Right = Right.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.right)
		        return Root(left: left, right: right)
		    }
		}
		#endif
		"""
		let left = """
		#if DEBUG
		extension Left {
		    static func __safeDI_mockBuilder(safeDIOverrides: Left.SafeDIMockConfiguration) -> Left {
		        func __safeDI_leaf() -> Leaf {
		            Leaf(1)
		        }
		        let leaf: Leaf = __safeDI_leaf()
		        return Left(leaf: leaf)
		    }
		}
		#endif
		"""
		let right = """
		#if DEBUG
		extension Right {
		    static func __safeDI_mockBuilder(safeDIOverrides: Right.SafeDIMockConfiguration) -> Right {
		        func __safeDI_leaf() -> Leaf {
		            Leaf(2)
		        }
		        let leaf: Leaf = __safeDI_leaf()
		        return Right(leaf: leaf)
		    }
		}
		#endif
		"""

		let restored = """
		#if DEBUG
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        let left: Left = Left.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.left)
		        let right: Right = Right.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.right)
		        return Root(left: left, right: right)
		    }
		}
		#endif

		#if DEBUG
		extension Left {
		    static func __safeDI_mockBuilder(safeDIOverrides: Left.SafeDIMockConfiguration) -> Left {
		        func __safeDI_leaf() -> Leaf {
		            Leaf(1)
		        }
		        let leaf: Leaf = __safeDI_leaf()
		        return Left(leaf: leaf)
		    }
		}
		#endif

		#if DEBUG
		extension Right {
		    static func __safeDI_mockBuilder(safeDIOverrides: Right.SafeDIMockConfiguration) -> Right {
		        func __safeDI_leaf() -> Leaf {
		            Leaf(2)
		        }
		        let leaf: Leaf = __safeDI_leaf()
		        return Right(leaf: leaf)
		    }
		}
		#endif
		"""
		#expect(GraphFuzzerRestoredHomes.restoring(["Root.swift": [mock, left, right].joined(separator: "\n\n")]) == ["Root.swift": restored])
		#expect(GraphFuzzerRestoredHomes.restoring(["Root.swift": [mock, right].joined(separator: "\n\n"), "Other.swift": left])["Root.swift"] == restored)
	}

	@Test
	func declaringFunctionsAsFirstCalled_dropsParameterEveryCallHandsUnderItsName_unlessCallerDeclaresTheNameItself() {
		// Every call of `__safeDI_b` hands the token the mock holds. One call of `__safeDI_a` is made by a function that
		// builds a token of its own, so what `__safeDI_a` reads depends on its caller.
		let text = """
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        func __safeDI_a(token: Token) -> A {
		            A(token: token)
		        }
		        let token = Token()
		        func __safeDI_b(token: Token, count: Int) -> B {
		            B(token: token, count: count)
		        }
		        func __safeDI_c() -> C {
		            let token = Token()
		            return C(a: __safeDI_a(token: token))
		        }
		        let b = __safeDI_b(token: token, count: 1)
		        return Root(b: b, a: __safeDI_a(token: token), c: __safeDI_c())
		    }
		}
		"""

		#expect(GraphFuzzerRestoredHomes.declaringFunctionsAsFirstCalled(text) == """
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        func __safeDI_0(count: Int) -> B {
		            B(token: token, count: count)
		        }
		        func __safeDI_1(token: Token) -> A {
		            A(token: token)
		        }
		        func __safeDI_2() -> C {
		            let token = Token()
		            return C(a: __safeDI_1(token: token))
		        }
		        let token = Token()
		        let b = __safeDI_0(count: 1)
		        return Root(b: b, a: __safeDI_1(token: token), c: __safeDI_2())
		    }
		}
		""")
	}

	@Test
	func numberingPlacesAsFirstEntered_numbersEachMocksPlacesInTheOrderItNamesThem_whenModuleNumbersThemForAllMocks() {
		let text = """
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        func __safeDI_a(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            A(b: __safeDI_b(__safeDI_entered: __safeDI_entered.entering(7, B.SafeDIMockConfiguration(), nearestOfType: true)))
		        }
		        func __safeDI_b(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>) -> B {
		            B(count: 3, a: __safeDI_a(__safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(2, A.SafeDIMockConfiguration(), ownFieldLeftOut: true, sharedWalkKey: 9, builtAlike: 4)))
		        }
		        return Root(a: __safeDI_a(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.a)))
		    }
		}
		extension Other {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Other {
		        Other(a: __safeDI_a(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.a)))
		    }
		}
		"""

		#expect(GraphFuzzerRestoredHomes.numberingPlacesAsFirstEntered(text) == """
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        func __safeDI_a(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            A(b: __safeDI_b(__safeDI_entered: __safeDI_entered.entering(0, B.SafeDIMockConfiguration(), nearestOfType: true)))
		        }
		        func __safeDI_b(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>) -> B {
		            B(count: 3, a: __safeDI_a(__safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(1, A.SafeDIMockConfiguration(), ownFieldLeftOut: true, sharedWalkKey: 0, builtAlike: 0)))
		        }
		        return Root(a: __safeDI_a(__safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.a)))
		    }
		}
		extension Other {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Other {
		        Other(a: __safeDI_a(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a)))
		    }
		}
		""")
	}

	@Test
	func readingPlacesAsOneMocks_leavesOutTheNearestPlaceOfTheType_whenAnotherMockOfTheModuleDecidesIt() {
		let text = """
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        Root(a: __safeDI_a(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.a, nearestOfType: true)))
		    }
		}
		"""

		#expect(GraphFuzzerRestoredHomes.readingPlacesAsOneMocks(text) == """
		extension Root {
		    static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> Root {
		        Root(a: __safeDI_a(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.a)))
		    }
		}
		""")
	}

	@Test
	func declaresTypeOfItsModuleAtFileScope_findsTheType_whenItIsNonisolated() {
		#expect(GraphFuzzerOracle.declaresTypeOfItsModuleAtFileScope(["nonisolated struct __safeDI_SendableConfigured {}"]))
		#expect(!GraphFuzzerOracle.declaresTypeOfItsModuleAtFileScope(["extension Root {\n    nonisolated struct __safeDI_Storage {}\n}"]))
	}
}
