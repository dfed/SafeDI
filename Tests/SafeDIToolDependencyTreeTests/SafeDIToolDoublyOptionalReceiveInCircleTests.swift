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
@testable import SafeDICore
@testable import SafeDIToolTestSupport

/// Siblings that receive each other only if available, some as `Db??`. Only one of two gets the other, so a receive of `Db??`
/// waits for a sibling only where that takes no value from a receive that had one before `Db??` was given what `Db` declares.
struct SafeDIToolDoublyOptionalReceiveInCircleTests: ~Copyable {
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

	/// `AIn`, which the lazy `a` builds, keeps the `b` it receives as `B?`. So `b` is built first, and its own `a: A??` stays `nil`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsValueOfOptionalReceiveInLazySibling_whenThatSiblingIsReceivedDoublyOptional() async throws {
		try await expectRoot(of: [
			seamFixtureType(named: "AIn", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let b: B?"]),
			seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Instantiated let aIn: AIn"]),
			seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: A??"]),
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let b: B", "@Instantiated let a: LazilyInstantiated<A>"]),
		], toEqual: """
		extension Root {
		    public convenience init() {
		        let b = B(a: nil)
		        func __safeDI_a() -> A {
		            let aIn = AIn(b: b)
		            return A(aIn: aIn)
		        }
		        let a = LazilyInstantiated<A>(__safeDI_a)
		        self.init(b: b, a: a)
		    }
		}
		""")
	}

	/// `B` gets `a` because it’s declared first, and keeps it: `A`, which receives `b: B??`, doesn’t make `a` wait for `b`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsValueThatDeclarationOrderGives_whenSiblingsReceiveEachOtherDoublyOptional() async throws {
		try await expectRoot(of: [
			seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let b: B??"]),
			seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: A??"]),
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated(onlyIfAvailable: true) let a: A?", "@Instantiated let b: B"]),
		], toEqual: """
		extension Root {
		    public convenience init() {
		        let a: A? = A(b: nil)
		        let b = B(a: a)
		        self.init(a: a, b: b)
		    }
		}
		""")
	}

	/// More of such circles, each with a value that an order which waits for every `??` alike takes away.
	@Test(arguments: circles)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsEveryValueOfOptionalReceives_whenCircleHoldsDoublyOptionalOnes(circle: Circle) async throws {
		try await expectRoot(of: circle.types, toEqual: circle.root)
	}

	/// `A` and `C` open each other through the builders that they receive, which are built together. `C` also receives `b`, so `b` is
	/// built before both, and its `a: Instantiator<A>??` stays `nil`: waiting for `a` would take the loop apart.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsLoopOfBuilders_whenSiblingOfLoopReceivesBuilderDoublyOptional() async throws {
		try await expectRoot(of: [
			seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let c: Instantiator<C>?"]),
			seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: Instantiator<A>??", "@Received(onlyIfAvailable: true) let c: Instantiator<C>?"]),
			seamFixtureType(named: "C", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: Instantiator<A>?", "@Received(onlyIfAvailable: true) let b: B?"]),
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let c: Instantiator<C>", "@Instantiated let a: Instantiator<A>", "@Instantiated let b: B"]),
		], toEqual: """
		extension Root {
		    public convenience init() {
		        let b = B(a: nil, c: nil)
		        func __safeDI_a(c: Instantiator<C>?) -> A {
		            A(c: c)
		        }
		        func __safeDI_c(a: Instantiator<A>?) -> C {
		            C(a: a, b: b)
		        }
		        func __safeDI_make_c() -> Instantiator<C> {
		            Instantiator<C> {
		                __safeDI_c(a: __safeDI_make_a())
		            }
		        }
		        func __safeDI_make_a() -> Instantiator<A> {
		            Instantiator<A> {
		                __safeDI_a(c: __safeDI_make_c())
		            }
		        }
		        let c = __safeDI_make_c()
		        let a = __safeDI_make_a()
		        self.init(c: c, a: a, b: b)
		    }
		}
		""")
	}

	/// Each panel is declared before the `db` that it receives as `Db??`, and ordering each takes the same work.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_ordersSiblingsInWorkThatGrowsWithThem_whenEachReceivesOneDoublyOptional() async throws {
		var steps = [Int: Int]()
		for count in [50, 100, 200] {
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: [
						seamFixtureType(named: "Db", isFinalClass: true, declarations: []),
						seamFixtureType(named: "Root", isRoot: true, declarations: (0..<count).map { "@Instantiated let panel\($0): Panel\($0)" } + ["@Instantiated let db: Db"]),
					] + (0..<count).map { seamFixtureType(named: "Panel\($0)", declarations: ["@Received(onlyIfAvailable: true) let db: Db??"]) },
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
				)
			}
			for work in workTotals.recorded where work.step == .orderingSiblings {
				steps[count, default: 0] += work.elementCount
			}
		}
		// Each child once, each panel’s one sibling, and each child again in the order that the panels are compared with.
		#expect(steps == [50: 3 * 50 + 2, 100: 3 * 100 + 2, 200: 3 * 200 + 2])
	}

	// MARK: Private

	struct Circle: CustomTestStringConvertible, Sendable {
		let testDescription: String
		let types: [String]
		let root: String
	}

	private static let circles = [
		Circle(
			testDescription: "circle 1 of c: C, b: B, a: LazilyInstantiated<A>",
			types: [
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let c: C?"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: A??"]),
				seamFixtureType(named: "C", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let b: B??"]),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let c: C", "@Instantiated let b: B", "@Instantiated let a: LazilyInstantiated<A>"]),
			],
			root: """
			extension Root {
			    public convenience init() {
			        let b = B(a: nil)
			        let c = C(b: b)
			        func __safeDI_a() -> A {
			            A(c: c)
			        }
			        let a = LazilyInstantiated<A>(__safeDI_a)
			        self.init(c: c, b: b, a: a)
			    }
			}
			""",
		),
		Circle(
			testDescription: "circle 2 of b: LazilyInstantiated<B>, c: LazilyInstantiated<C>, a: A",
			types: [
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let c: C?", "@Received(onlyIfAvailable: true) let b: B?"]),
				seamFixtureType(named: "BIn", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: A?"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Instantiated let bIn: BIn"]),
				seamFixtureType(named: "C", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: A??"]),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let b: LazilyInstantiated<B>", "@Instantiated let c: LazilyInstantiated<C>", "@Instantiated let a: A"]),
			],
			root: """
			extension Root {
			    public convenience init() {
			        func __safeDI_c() -> C {
			            C(a: nil)
			        }
			        let c = LazilyInstantiated<C>(__safeDI_c)
			        let a = A(c: c.instance, b: nil)
			        func __safeDI_b() -> B {
			            let bIn = BIn(a: a)
			            return B(bIn: bIn)
			        }
			        let b = LazilyInstantiated<B>(__safeDI_b)
			        self.init(b: b, c: c, a: a)
			    }
			}
			""",
		),
		Circle(
			testDescription: "circle 3 of c: C, a: A, d: D, b: B",
			types: [
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let b: B??", "@Received(onlyIfAvailable: true) let c: C??"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Received let d: D"]),
				seamFixtureType(named: "CIn", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: A?"]),
				seamFixtureType(named: "C", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let b: B??", "@Received(onlyIfAvailable: true) let d: D??", "@Instantiated let cIn: CIn"]),
				seamFixtureType(named: "DIn", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let c: C?"]),
				seamFixtureType(named: "D", isFinalClass: true, declarations: ["@Received let a: A", "@Received(onlyIfAvailable: true) let b: B??", "@Instantiated let dIn: DIn"]),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let c: C", "@Instantiated let a: A", "@Instantiated let d: D", "@Instantiated let b: B"]),
			],
			root: """
			extension Root {
			    public convenience init() {
			        let a = A(b: nil, c: nil)
			        func __safeDI_c() -> C {
			            let cIn = CIn(a: a)
			            return C(b: nil, d: nil, cIn: cIn)
			        }
			        let c: C = __safeDI_c()
			        func __safeDI_d() -> D {
			            let dIn = DIn(c: c)
			            return D(a: a, b: nil, dIn: dIn)
			        }
			        let d: D = __safeDI_d()
			        let b = B(d: d)
			        self.init(c: c, a: a, d: d, b: b)
			    }
			}
			""",
		),
		Circle(
			testDescription: "circle 4 of b: B, d: D, a: A, c: C",
			types: [
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let c: C??", "@Received(onlyIfAvailable: true) let b: B??"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Received let d: D"]),
				seamFixtureType(named: "CIn", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: A?"]),
				seamFixtureType(named: "C", isFinalClass: true, declarations: ["@Instantiated let cIn: CIn", "@Received(onlyIfAvailable: true) let d: D??", "@Received(onlyIfAvailable: true) let b: B??"]),
				seamFixtureType(named: "DIn", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let c: C?"]),
				seamFixtureType(named: "D", isFinalClass: true, declarations: ["@Instantiated let dIn: DIn", "@Received(onlyIfAvailable: true) let b: B??", "@Received let a: A"]),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let b: B", "@Instantiated let d: D", "@Instantiated let a: A", "@Instantiated let c: C"]),
			],
			root: """
			extension Root {
			    public convenience init() {
			        let a = A(c: nil, b: nil)
			        func __safeDI_c() -> C {
			            let cIn = CIn(a: a)
			            return C(cIn: cIn, d: nil, b: nil)
			        }
			        let c: C = __safeDI_c()
			        func __safeDI_d() -> D {
			            let dIn = DIn(c: c)
			            return D(dIn: dIn, b: nil, a: a)
			        }
			        let d: D = __safeDI_d()
			        let b = B(d: d)
			        self.init(b: b, d: d, a: a, c: c)
			    }
			}
			""",
		),
		Circle(
			testDescription: "circle 5 of c: C, a: LazilyInstantiated<A>, d: LazilyInstantiated<D>, b: LazilyInstantiated<B>",
			types: [
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received let c: C"]),
				seamFixtureType(named: "BIn", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let d: D?"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Instantiated let bIn: BIn"]),
				seamFixtureType(named: "C", isFinalClass: true, declarations: []),
				seamFixtureType(named: "DIn", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let b: B??"]),
				seamFixtureType(named: "D", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: A?", "@Instantiated let dIn: DIn"]),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let c: C", "@Instantiated let a: LazilyInstantiated<A>", "@Instantiated let d: LazilyInstantiated<D>", "@Instantiated let b: LazilyInstantiated<B>"]),
			],
			root: """
			extension Root {
			    public convenience init() {
			        let c = C()
			        func __safeDI_a() -> A {
			            A(c: c)
			        }
			        let a = LazilyInstantiated<A>(__safeDI_a)
			        func __safeDI_d() -> D {
			            let dIn = DIn(b: nil)
			            return D(a: a.instance, dIn: dIn)
			        }
			        let d = LazilyInstantiated<D>(__safeDI_d)
			        func __safeDI_b() -> B {
			            let bIn = BIn(d: d.instance)
			            return B(bIn: bIn)
			        }
			        let b = LazilyInstantiated<B>(__safeDI_b)
			        self.init(c: c, a: a, d: d, b: b)
			    }
			}
			""",
		),
		Circle(
			testDescription: "circle 6 of c: C, a: A, b: LazilyInstantiated<B>",
			types: [
				seamFixtureType(named: "AIn", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let c: C?"]),
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let b: B??", "@Instantiated let aIn: AIn"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: A?"]),
				seamFixtureType(named: "C", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: A?"]),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let c: C", "@Instantiated let a: A", "@Instantiated let b: LazilyInstantiated<B>"]),
			],
			root: """
			extension Root {
			    public convenience init() {
			        func __safeDI_a() -> A {
			            let aIn = AIn(c: nil)
			            return A(b: nil, aIn: aIn)
			        }
			        let a: A = __safeDI_a()
			        let c = C(a: a)
			        func __safeDI_b() -> B {
			            B(a: a)
			        }
			        let b = LazilyInstantiated<B>(__safeDI_b)
			        self.init(c: c, a: a, b: b)
			    }
			}
			""",
		),
		Circle(
			testDescription: "circle 7 of b: B, c: C, d: D, a: A",
			types: [
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let c: C??"]),
				seamFixtureType(named: "BIn", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: A??"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Instantiated let bIn: BIn"]),
				seamFixtureType(named: "CIn", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: A?"]),
				seamFixtureType(named: "C", isFinalClass: true, declarations: ["@Instantiated let cIn: CIn", "@Received(onlyIfAvailable: true) let d: D??"]),
				seamFixtureType(named: "D", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let c: C?"]),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let b: B", "@Instantiated let c: C", "@Instantiated let d: D", "@Instantiated let a: A"]),
			],
			root: """
			extension Root {
			    public convenience init() {
			        let a = A(c: nil)
			        func __safeDI_b() -> B {
			            let bIn = BIn(a: a)
			            return B(bIn: bIn)
			        }
			        let b: B = __safeDI_b()
			        func __safeDI_c() -> C {
			            let cIn = CIn(a: a)
			            return C(cIn: cIn, d: nil)
			        }
			        let c: C = __safeDI_c()
			        let d = D(c: c)
			        self.init(b: b, c: c, d: d, a: a)
			    }
			}
			""",
		),
		Circle(
			testDescription: "circle 8 of a: A, b: B",
			types: [
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let b: B??"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: A?"]),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let a: A", "@Instantiated let b: B"]),
			],
			root: """
			extension Root {
			    public convenience init() {
			        let a = A(b: nil)
			        let b = B(a: a)
			        self.init(a: a, b: b)
			    }
			}
			""",
		),
		Circle(
			testDescription: "circle 9 of a: A, d: D, b: B, c: LazilyInstantiated<C>",
			types: [
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let b: B?", "@Received(onlyIfAvailable: true) let d: D?"]),
				seamFixtureType(named: "BIn", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: A??"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let d: D?", "@Instantiated let bIn: BIn"]),
				seamFixtureType(named: "CIn", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let d: D?"]),
				seamFixtureType(named: "C", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let b: B?", "@Instantiated let cIn: CIn"]),
				seamFixtureType(named: "DIn", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let b: B??"]),
				seamFixtureType(named: "D", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: A?", "@Received(onlyIfAvailable: true) let c: C?", "@Instantiated let dIn: DIn"]),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let a: A", "@Instantiated let d: D", "@Instantiated let b: B", "@Instantiated let c: LazilyInstantiated<C>"]),
			],
			root: """
			extension Root {
			    public convenience init() {
			        func __safeDI_c() -> C {
			            let cIn = CIn(d: nil)
			            return C(b: nil, cIn: cIn)
			        }
			        let c = LazilyInstantiated<C>(__safeDI_c)
			        func __safeDI_d() -> D {
			            let dIn = DIn(b: nil)
			            return D(a: nil, c: c.instance, dIn: dIn)
			        }
			        let d: D = __safeDI_d()
			        func __safeDI_b() -> B {
			            let bIn = BIn(a: nil)
			            return B(d: d, bIn: bIn)
			        }
			        let b: B = __safeDI_b()
			        let a = A(b: b, d: d)
			        self.init(a: a, d: d, b: b, c: c)
			    }
			}
			""",
		),
		Circle(
			testDescription: "circle 10 of a: LazilyInstantiated<A>, d: D, c: C, b: B",
			types: [
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let d: D??", "@Received(onlyIfAvailable: true) let c: C??"]),
				seamFixtureType(named: "BIn", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let d: D?"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Instantiated let bIn: BIn", "@Received(onlyIfAvailable: true) let c: C??", "@Received(onlyIfAvailable: true) let a: A?"]),
				seamFixtureType(named: "C", isFinalClass: true, declarations: []),
				seamFixtureType(named: "DIn", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let c: C??"]),
				seamFixtureType(named: "D", isFinalClass: true, declarations: ["@Instantiated let dIn: DIn", "@Received(onlyIfAvailable: true) let b: B?", "@Received(onlyIfAvailable: true) let a: A?"]),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let a: LazilyInstantiated<A>", "@Instantiated let d: D", "@Instantiated let c: C", "@Instantiated let b: B"]),
			],
			root: """
			extension Root {
			    public convenience init() {
			        let c = C()
			        func __safeDI_a() -> A {
			            A(d: nil, c: c)
			        }
			        let a = LazilyInstantiated<A>(__safeDI_a)
			        func __safeDI_b() -> B {
			            let bIn = BIn(d: nil)
			            return B(bIn: bIn, c: c, a: a.instance)
			        }
			        let b: B = __safeDI_b()
			        func __safeDI_d() -> D {
			            let dIn = DIn(c: c)
			            return D(dIn: dIn, b: b, a: a.instance)
			        }
			        let d: D = __safeDI_d()
			        self.init(a: a, d: d, c: c, b: b)
			    }
			}
			""",
		),
		Circle(
			testDescription: "circle 11 of a: LazilyInstantiated<A>, c: C, b: B",
			types: [
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let b: B??"]),
				seamFixtureType(named: "BIn", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: A?"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Instantiated let bIn: BIn"]),
				seamFixtureType(named: "C", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: A?", "@Received(onlyIfAvailable: true) let b: B?"]),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let a: LazilyInstantiated<A>", "@Instantiated let c: C", "@Instantiated let b: B"]),
			],
			root: """
			extension Root {
			    public convenience init() {
			        func __safeDI_a() -> A {
			            A(b: nil)
			        }
			        let a = LazilyInstantiated<A>(__safeDI_a)
			        func __safeDI_b() -> B {
			            let bIn = BIn(a: a.instance)
			            return B(bIn: bIn)
			        }
			        let b: B = __safeDI_b()
			        let c = C(a: a.instance, b: b)
			        self.init(a: a, c: c, b: b)
			    }
			}
			""",
		),
		Circle(
			testDescription: "circle 12 of b: B, a: A, d: D, c: LazilyInstantiated<C>",
			types: [
				seamFixtureType(named: "AIn", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let c: C?"]),
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let d: D?", "@Instantiated let aIn: AIn"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: A??", "@Received(onlyIfAvailable: true) let c: C?", "@Received(onlyIfAvailable: true) let d: D?"]),
				seamFixtureType(named: "C", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: A??", "@Received(onlyIfAvailable: true) let b: B?", "@Received(onlyIfAvailable: true) let d: D??"]),
				seamFixtureType(named: "DIn", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: A?"]),
				seamFixtureType(named: "D", isFinalClass: true, declarations: ["@Received let b: B", "@Instantiated let dIn: DIn"]),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let b: B", "@Instantiated let a: A", "@Instantiated let d: D", "@Instantiated let c: LazilyInstantiated<C>"]),
			],
			root: """
			extension Root {
			    public convenience init() {
			        func __safeDI_c() -> C {
			            C(a: nil, b: nil, d: nil)
			        }
			        let c = LazilyInstantiated<C>(__safeDI_c)
			        let b = B(a: nil, c: c.instance, d: nil)
			        func __safeDI_d() -> D {
			            let dIn = DIn(a: nil)
			            return D(b: b, dIn: dIn)
			        }
			        let d: D = __safeDI_d()
			        func __safeDI_a() -> A {
			            let aIn = AIn(c: c.instance)
			            return A(d: d, aIn: aIn)
			        }
			        let a: A = __safeDI_a()
			        self.init(b: b, a: a, d: d, c: c)
			    }
			}
			""",
		),
		Circle(
			testDescription: "circle 13 of c: LazilyInstantiated<C>, d: D, a: A, b: B",
			types: [
				seamFixtureType(named: "AIn", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let c: C?"]),
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Instantiated let aIn: AIn", "@Received(onlyIfAvailable: true) let d: D?"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let d: D?", "@Received(onlyIfAvailable: true) let c: C?", "@Received(onlyIfAvailable: true) let a: A??"]),
				seamFixtureType(named: "C", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let d: D??", "@Received(onlyIfAvailable: true) let b: B?", "@Received(onlyIfAvailable: true) let a: A??"]),
				seamFixtureType(named: "DIn", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: A?"]),
				seamFixtureType(named: "D", isFinalClass: true, declarations: ["@Instantiated let dIn: DIn", "@Received let b: B"]),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let c: LazilyInstantiated<C>", "@Instantiated let d: D", "@Instantiated let a: A", "@Instantiated let b: B"]),
			],
			root: """
			extension Root {
			    public convenience init() {
			        let b = B(d: nil, c: nil, a: nil)
			        func __safeDI_c() -> C {
			            C(d: nil, b: b, a: nil)
			        }
			        let c = LazilyInstantiated<C>(__safeDI_c)
			        func __safeDI_a() -> A {
			            let aIn = AIn(c: c.instance)
			            return A(aIn: aIn, d: nil)
			        }
			        let a: A = __safeDI_a()
			        func __safeDI_d() -> D {
			            let dIn = DIn(a: a)
			            return D(dIn: dIn, b: b)
			        }
			        let d: D = __safeDI_d()
			        self.init(c: c, d: d, a: a, b: b)
			    }
			}
			""",
		),
		Circle(
			testDescription: "circle 14 of c: C, a: A, b: B",
			types: [
				seamFixtureType(named: "AIn", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let b: B??", "@Received let c: C"]),
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Instantiated let aIn: AIn"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let a: A?"]),
				seamFixtureType(named: "C", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let c: C", "@Instantiated let a: A", "@Instantiated let b: B"]),
			],
			root: """
			extension Root {
			    public convenience init() {
			        let c = C()
			        func __safeDI_a() -> A {
			            let aIn = AIn(b: nil, c: c)
			            return A(aIn: aIn)
			        }
			        let a: A = __safeDI_a()
			        let b = B(a: a)
			        self.init(c: c, a: a, b: b)
			    }
			}
			""",
		),
	]

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectRoot(of types: [String], toEqual root: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": generatedFileHeader + root], sourceLocation: sourceLocation)
	}
}
