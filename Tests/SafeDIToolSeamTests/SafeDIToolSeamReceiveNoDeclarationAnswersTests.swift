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

/// A seam whose receive only if available no declaration of its label answers, built inside a loop of builders that a
/// root of another module builds several ways (`TypeFactsGraph.AnswerTable.noDeclarationAnswersAnyReceive(of:beneath:)`).
struct SafeDIToolSeamReceiveNoDeclarationAnswersTests: ~Copyable {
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
	mutating func generate_passesSeamNil_whenItsOnlyIfAvailableReceiveInCycleBuiltSeveralWaysReadsLabelDeclaredAboveOnlyInAnotherType() async throws {
		// `A` and `C` form a loop of builders, built from `Root`'s `a`, `Root`'s `c` and `B`'s `inner`. `C` and the seam `S` it
		// builds receive `a` only if available as a `D?`, which no declaration of `a` provides: the root's `a` is an `A`,
		// which `B` receives only if available. So every call of `C`, and of `S`, passes `nil`, as 2.4.5 does.
		let modules = [
			ModuleFixture(name: "Low", packageName: "low", swiftFileContentByFilePath: [
				"A.swift": """
				@Instantiable
				public final class A: Instantiable {
				    public init(cBuilder: Instantiator<C>) {
				        self.cBuilder = cBuilder
				    }
				    @Instantiated let cBuilder: Instantiator<C>
				}
				""",
				"B.swift": """
				@Instantiable
				public final class B: Instantiable {
				    public init(inner: A, a: A?) {
				        self.inner = inner
				        self.a = a
				    }
				    @Instantiated let inner: A
				    @Received(onlyIfAvailable: true) let a: A?
				}
				""",
				"C.swift": """
				@Instantiable
				public final class C: Instantiable {
				    public init(aBuilder: Instantiator<A>, a: D?, s: S) {
				        self.aBuilder = aBuilder
				        self.a = a
				        self.s = s
				    }
				    @Instantiated let aBuilder: Instantiator<A>
				    @Received(onlyIfAvailable: true) let a: D?
				    @Instantiated let s: S
				}

				public final class D {}
				""",
				"S.swift": """
				@Instantiable(generateDependencyTree: true)
				public final class S: Instantiable {
				    public init(a: D?) {
				        self.a = a
				    }
				    @Received(onlyIfAvailable: true) let a: D?
				}
				""",
			]),
			ModuleFixture(name: "Top", packageName: "top", swiftFileContent: [
				"""
				import Low

				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(a: A, b: B, c: C) {
				        self.a = a
				        self.b = b
				        self.c = c
				    }
				    @Instantiated let a: A
				    @Instantiated let b: B
				    @Instantiated let c: C
				}
				""",
			], dependencies: ["Low"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(try #require(output.modules["Top"]).generatedFiles == ["Top.swift": generatedFileHeader + """
		#if canImport(Low)
		import Low
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_a() -> A {
		            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
		            return A(cBuilder: cBuilder)
		        }
		        func __safeDI_cBuilder() -> C {
		            let aBuilder = Instantiator<A>(__safeDI_a)
		            let s = S(a: nil)
		            return C(aBuilder: aBuilder, a: nil, s: s)
		        }
		        let a: A = __safeDI_a()
		        func __safeDI_inner() -> A {
		            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
		            return A(cBuilder: cBuilder)
		        }
		        func __safeDI_b() -> B {
		            let inner: A = __safeDI_inner()
		            return B(inner: inner, a: a)
		        }
		        let b: B = __safeDI_b()
		        func __safeDI_c() -> C {
		            let aBuilder = Instantiator<A>(__safeDI_a)
		            let s = S(a: nil)
		            return C(aBuilder: aBuilder, a: nil, s: s)
		        }
		        let c: C = __safeDI_c()
		        self.init(a: a, b: b, c: c)
		    }
		}
		"""])
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
