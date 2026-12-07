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

}
