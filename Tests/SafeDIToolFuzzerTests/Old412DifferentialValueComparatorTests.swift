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

#if canImport(Darwin)
	import Darwin
#elseif canImport(Glibc)
	import Glibc
#elseif canImport(Musl)
	import Musl
#endif
import Foundation
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// The differential value comparator judges two paths that build one graph by the values they build, not only by
/// whether both compile. Each rejection test hands it a path whose code compiles but builds a wrong value, which an
/// acceptance-only differential passes; the acceptance tests hand it paths whose code differs while their values
/// agree.
struct Old412DifferentialValueComparatorTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Rejections

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_rejectsMissingTraversal_whenFeaturePathStoresAWrapperTheComparatorDoesNotTraverseWhereKnownRightPathStoresOneItDoes() async throws {
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(
				fixtureFiles: ["Graph.swift": Self.graphFixture.replacingOccurrences(of: "Instantiator<B>", with: "ErasedInstantiator<(), B>")],
				generatedFiles: ["Root+SafeDI.swift": Self.graphGeneratedCode(replacing: ["bBuilder: Instantiator { B(a: a, c: C()) }": "bBuilder: ErasedInstantiator { B(a: a, c: C()) }"])],
			),
			knownRight: Self.graphPath(generated: Self.graphGeneratedCode()),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)

		// The feature path numbers five fewer instances after `bBuilder`, which is no difference.
		#expect(try #require(comparison).differences == [
			DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "bBuilder"], feature: "bBuilder: ErasedInstantiator<(), B> (not traversed)", knownRight: "bBuilder: Instantiator<B>"),
		])
	}

	// MARK: Acceptances

	// MARK: Exemptions

	// MARK: Description

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_callsErasedInstantiators_whenTheGraphRegistersASampleOfVoid() async throws {
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": """
			public protocol Api {}
			public final class Leaf: Instantiable, Api {
			    public init(name: String) {
			        self.name = name
			    }
			    public typealias ForwardedProperties = String
			    public let name: String
			}
			public final class Plain: Instantiable, Api {
			    public init() {}
			}
			public final class Root {
			    public init(
			        plainBuilder: ErasedInstantiator<(), any Api>,
			        leafBuilder: ErasedInstantiator<String, any Api>,
			        countBuilder: ErasedInstantiator<Int, any Api>,
			        sendableBuilder: SendableErasedInstantiator<(), any Api>
			    ) {
			        self.plainBuilder = plainBuilder
			        self.leafBuilder = leafBuilder
			        self.countBuilder = countBuilder
			        self.sendableBuilder = sendableBuilder
			    }
			    public let plainBuilder: ErasedInstantiator<(), any Api>
			    public let leafBuilder: ErasedInstantiator<String, any Api>
			    public let countBuilder: ErasedInstantiator<Int, any Api>
			    public let sendableBuilder: SendableErasedInstantiator<(), any Api>
			}
			"""]),
			probes: [DifferentialValueProbe(name: "Root", expression: """
			Root(
			    plainBuilder: ErasedInstantiator { Plain() },
			    leafBuilder: ErasedInstantiator { Leaf(name: $0) },
			    countBuilder: ErasedInstantiator { Leaf(name: String($0)) },
			    sendableBuilder: SendableErasedInstantiator { Plain() }
			)
			""")],
			samples: [DifferentialValueSample(type: "String", expression: "\"forwarded\"")],
			filesToDelete: &filesToDelete,
		)

		#expect(description == """
		probe Root
		<1> Root
		  plainBuilder: ErasedInstantiator<(), Api>
		    instantiate(): <2> Plain
		    instantiate() again: <3> Plain
		  leafBuilder: ErasedInstantiator<String, Api>
		    instantiate(sample): <4> Leaf
		      name: String "forwarded"
		    instantiate(sample) again: <5> Leaf
		      name: String "forwarded"
		  countBuilder: ErasedInstantiator<Int, Api> (not traversed: forwarded arguments)
		  sendableBuilder: SendableErasedInstantiator<(), Api>
		    instantiate(): <6> Plain
		    instantiate() again: <7> Plain

		""")
	}

	// MARK: Errors

	// MARK: Spent traversals

	// MARK: Batches

	// MARK: Assertion

	// MARK: Graph fuzzer

	// MARK: Private

	private static let compilesGeneratedCode: Comment = "The comparator compiles and runs generated code, which SAFEDI_SKIP_COMPILE_CHECK skips"

	/// Two types whose instantiators build one another, each call a new instance.
	private static let cycleFixture = """
	public final class T1: Instantiable {
	    public init(t2Builder: Instantiator<T2>) {
	        self.t2Builder = t2Builder
	    }
	    public let t2Builder: Instantiator<T2>
	}
	public final class T2: Instantiable {
	    public init(t1Builder: Instantiator<T1>) {
	        self.t1Builder = t1Builder
	    }
	    public let t1Builder: Instantiator<T1>
	}
	extension T1 {
	    static func make() -> T1 {
	        func makeT1() -> T1 {
	            T1(t2Builder: Instantiator { T2(t1Builder: Instantiator { makeT1() }) })
	        }
	        return makeT1()
	    }
	}
	"""

	/// The graph every rejection test builds: a root that stores a shared instance three ways, a default, an
	/// instantiator, and a lazily instantiated wrapper.
	private static let graphFixture = """
	public final class Root {
	    public init(a: A, b: B, e: A?, title: String, bBuilder: Instantiator<B>, lazyB: LazilyInstantiated<B>?) {
	        self.a = a
	        self.b = b
	        self.e = e
	        self.title = title
	        self.bBuilder = bBuilder
	        self.lazyB = lazyB
	    }
	    public let a: A
	    public let b: B
	    public let e: A?
	    public let title: String
	    public let bBuilder: Instantiator<B>
	    public let lazyB: LazilyInstantiated<B>?
	}
	public final class A {
	    public init() {}
	}
	public final class B: Instantiable {
	    public init(a: A, c: C) {
	        self.a = a
	        self.c = c
	    }
	    public let a: A
	    public let c: C
	}
	public final class C {
	    public init() {}
	}
	"""

	/// What the known-right path generates for `graphFixture`, with each of `replacements` made for a feature path.
	private static func graphGeneratedCode(replacing replacements: KeyValuePairs<String, String> = [:]) -> String {
		var code = """
		extension Root {
		    convenience init() {
		        let a = A()
		        self.init(a: a, b: B(a: a, c: C()), e: a, title: "default", bBuilder: Instantiator { B(a: a, c: C()) }, lazyB: LazilyInstantiated { B(a: a, c: C()) })
		    }
		}
		"""
		for (original, replacement) in replacements {
			code = code.replacingOccurrences(of: original, with: replacement)
		}
		return code
	}

	/// The counter a fixture with creation stamps declares, and the stamp each of its classes stores.
	/// A root holding an instantiator and a `Sendable` instantiator of `F`, which forwards a `Session` and builds a child
	/// with `childSession`: `$0`, the forwarded session, or another expression.
	private static func forwardingFixture(childSession: String) -> String {
		"""
		public final class Root {
		    public init(fBuilder: Instantiator<F>, sendableFBuilder: SendableInstantiator<F>) {
		        self.fBuilder = fBuilder
		        self.sendableFBuilder = sendableFBuilder
		    }
		    public let fBuilder: Instantiator<F>
		    public let sendableFBuilder: SendableInstantiator<F>
		}
		public final class Session: Sendable {
		    public init(name: String) {
		        self.name = name
		    }
		    public let name: String
		}
		public final class F: Instantiable {
		    public typealias ForwardedProperties = Session
		    public init(session: Session, child: Child) {
		        self.session = session
		        self.child = child
		    }
		    public let session: Session
		    public let child: Child
		}
		public final class Child {
		    public init(session: Session) {
		        self.session = session
		    }
		    public let session: Session
		}
		extension Root {
		    static func make() -> Root {
		        Root(
		            fBuilder: Instantiator { F(session: $0, child: Child(session: \(childSession))) },
		            sendableFBuilder: SendableInstantiator { F(session: $0, child: Child(session: \(childSession))) }
		        )
		    }
		}
		"""
	}

	/// The sample `forwardingFixture`'s `F` is called with: a `Session` whose name only the harness reads.
	private static let sessionSamples = [DifferentialValueSample(type: "F.ForwardedProperties", expression: "differentialValueSample(Session(name: \"sample\"))")]

	private static let stampCounter = DifferentialValueCreationStamp.counterDeclaration(named: "Stamp")
	private static let stampProperty = DifferentialValueCreationStamp.property(counterNamed: "Stamp")

	/// Classes with creation stamps: an `X` lazily instantiated, a `C` built by an instantiator that receives `x: X` by
	/// value, and two roots holding both, one declaring the builder first and one the wrapper.
	private static let lazyInstanceReadByBuilderFixture = """
	\(stampCounter)
	public final class X {
	    public init() {}
	    \(stampProperty)
	}
	public final class C: Instantiable {
	    public init(x: X) {
	        self.x = x
	    }
	    public let x: X
	    \(stampProperty)
	}
	public final class RootBuilderFirst {
	    public init(cBuilder: Instantiator<C>, lazyX: LazilyInstantiated<X>) {
	        self.cBuilder = cBuilder
	        self.lazyX = lazyX
	    }
	    public let cBuilder: Instantiator<C>
	    public let lazyX: LazilyInstantiated<X>
	    \(stampProperty)
	}
	public final class RootLazyFirst {
	    public init(lazyX: LazilyInstantiated<X>, cBuilder: Instantiator<C>) {
	        self.lazyX = lazyX
	        self.cBuilder = cBuilder
	    }
	    public let lazyX: LazilyInstantiated<X>
	    public let cBuilder: Instantiator<C>
	    \(stampProperty)
	}
	"""

	/// A path whose classes carry creation stamps, building a root that holds `a` and a lazily instantiated `B`. The
	/// generated initializer binds `a` before `initializerBody`.
	private static func stampedPath(initializerBody: String) -> DifferentialValuePath {
		let fixture = """
		\(stampCounter)
		public final class A {
		    public init() {}
		    \(stampProperty)
		}
		public final class B {
		    public init(a: A) {
		        self.a = a
		    }
		    public let a: A
		    \(stampProperty)
		}
		public final class Root {
		    public init(a: A, lazyB: LazilyInstantiated<B>) {
		        self.a = a
		        self.lazyB = lazyB
		    }
		    public let a: A
		    public let lazyB: LazilyInstantiated<B>
		    \(stampProperty)
		}
		"""
		return DifferentialValuePath(
			fixtureFiles: ["Root.swift": fixture],
			generatedFiles: ["Root+Make.swift": "extension Root {\n    convenience init() {\n        let a = A()\n        \(initializerBody)\n    }\n}\n"],
		)
	}

	/// A root holding `a`, two `LazilyInstantiated` wrappers of `B` and two `SendableLazilyInstantiated` ones, each of
	/// which `initializerBody` builds and passes to the root's initializer, in that order.
	private static func twoLazyWrappersPath(initializerBody: String) -> DifferentialValuePath {
		let fixture = """
		public final class A: Sendable {
		    public init() {}
		}
		public final class B: Sendable {
		    public init(a: A) {
		        self.a = a
		    }
		    public let a: A
		}
		public final class Root {
		    public init(a: A, lazyB: LazilyInstantiated<B>, lazyBAgain: LazilyInstantiated<B>, sendableB: SendableLazilyInstantiated<B>, sendableBAgain: SendableLazilyInstantiated<B>) {
		        self.a = a
		        self.lazyB = lazyB
		        self.lazyBAgain = lazyBAgain
		        self.sendableB = sendableB
		        self.sendableBAgain = sendableBAgain
		    }
		    public let a: A
		    public let lazyB: LazilyInstantiated<B>
		    public let lazyBAgain: LazilyInstantiated<B>
		    public let sendableB: SendableLazilyInstantiated<B>
		    public let sendableBAgain: SendableLazilyInstantiated<B>
		}
		"""
		return DifferentialValuePath(
			fixtureFiles: ["Root.swift": fixture],
			generatedFiles: ["Root+Make.swift": "extension Root {\n    convenience init() {\n        let a = A()\n        \(initializerBody)\n    }\n}\n"],
		)
	}

	/// A root holding two instantiators and a lazily instantiated wrapper of `B`, each optional.
	private static let buildersFixture = """
	public final class B: Instantiable {
	    public init(n: Int) {
	        self.n = n
	    }
	    public let n: Int
	}
	public final class Root {
	    public init(b1: Instantiator<B>?, b2: Instantiator<B>?, lazyB: LazilyInstantiated<B>?) {
	        self.b1 = b1
	        self.b2 = b2
	        self.lazyB = lazyB
	    }
	    public let b1: Instantiator<B>?
	    public let b2: Instantiator<B>?
	    public let lazyB: LazilyInstantiated<B>?
	}
	"""

	/// A path building `buildersFixture`'s root with `b1`, `b2`, and `lazyB`.
	private static func buildersPath(b1: String = "Instantiator { B(n: 1) }", b2: String = "Instantiator { B(n: 2) }", lazyB: String = "nil") -> DifferentialValuePath {
		DifferentialValuePath(
			fixtureFiles: ["Root.swift": buildersFixture],
			generatedFiles: ["Root+Make.swift": "extension Root {\n    convenience init() {\n        self.init(b1: \(b1), b2: \(b2), lazyB: \(lazyB))\n    }\n}\n"],
		)
	}

	private static func graphPath(generated: String) -> DifferentialValuePath {
		DifferentialValuePath(
			modules: [DifferentialValueModule(name: "DifferentialValueGraph", fixtureFiles: ["Graph.swift": graphFixture], generatedFiles: ["Root+SafeDI.swift": generated])],
		)
	}

	/// The edits of `graphGeneratedCode()` that make `bBuilder`'s closure hold the root's own `b`.
	private static let builderCapturingB: KeyValuePairs<String, String> = [
		"let a = A()": "let a = A()\n        let b = B(a: a, c: C())",
		"b: B(a: a, c: C()), e: a": "b: b, e: a",
		"bBuilder: Instantiator { B(a: a, c: C()) }": "bBuilder: Instantiator { withExtendedLifetime(b) { B(a: a, c: C()) } }",
	]

	/// What a probe of a loop of two builders, `T1` and `T2`, whose generated initializer's body is `initializerBody`,
	/// describes differently from the same loop with a builder made anew in each round, under the limits of a graph whose
	/// loops of builders are compared on their own.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func loopDifferences(ofFeatureInitializerBody initializerBody: String, filesToDelete: inout [URL]) async throws -> [DifferentialValueDifference] {
		func path(_ initializerBody: String) -> DifferentialValuePath {
			DifferentialValuePath(
				fixtureFiles: ["Graph.swift": """
				\(stampCounter)
				public final class Root {
				    public init(a: A, t1: T1) {
				        self.a = a
				        self.t1 = t1
				    }
				    \(stampProperty)
				    public let a: A
				    public let t1: T1
				}
				public final class A {
				    public init() {}
				    \(stampProperty)
				}
				public final class T1: Instantiable {
				    public init(a: A, t2Builder: Instantiator<T2>) {
				        self.a = a
				        self.t2Builder = t2Builder
				    }
				    \(stampProperty)
				    public let a: A
				    public let t2Builder: Instantiator<T2>
				}
				public final class T2: Instantiable {
				    public init(a: A, t1Builder: Instantiator<T1>) {
				        self.a = a
				        self.t1Builder = t1Builder
				    }
				    \(stampProperty)
				    public let a: A
				    public let t1Builder: Instantiator<T1>
				}
				"""],
				generatedFiles: ["Root+SafeDI.swift": """
				extension Root {
				    convenience init() {
				        \(initializerBody)
				    }
				}
				"""],
			)
		}
		return try #require(try await DifferentialValueOracle.compare(
			feature: path(initializerBody),
			knownRight: path(loopInitializerBody(inRound2: "")),
			probes: [DifferentialValueProbe("Root()")],
			limits: .loopsOfBuildersFuzzerGraph,
			filesToDelete: &filesToDelete,
		)).differences
	}

	/// The body of the generated initializer of a loop of two builders, each made anew in each round, whose builder of
	/// `T2` runs `statement` in the loop's second round.
	private static func loopInitializerBody(inRound2 statement: String) -> String {
		"""
		let a = A()
		        func t1(round: Int) -> T1 {
		            T1(a: a, t2Builder: Instantiator { t2(round: round) })
		        }
		        func t2(round: Int) -> T2 {
		            let t1Builder = Instantiator<T1> { t1(round: round + 1) }
		            if round == 2 {
		                \(statement)
		            }
		            return T2(a: a, t1Builder: t1Builder)
		        }
		        self.init(a: a, t1: t1(round: 1))
		"""
	}

	/// A path building a root that holds two `Holder`s, each holding an instantiator of `Leaf`, which holds two `Part`s, with
	/// `initializerBody`.
	private static func holdersPath(initializerBody: String) -> DifferentialValuePath {
		DifferentialValuePath(
			fixtureFiles: ["Holders.swift": """
			public final class Holders {
			    public init(first: Holder, second: Holder) {
			        self.first = first
			        self.second = second
			    }
			    public let first: Holder
			    public let second: Holder
			}
			public final class Holder {
			    public init(leafBuilder: Instantiator<Leaf>) {
			        self.leafBuilder = leafBuilder
			    }
			    public let leafBuilder: Instantiator<Leaf>
			}
			public final class Leaf: Instantiable {
			    public init(first: Part, second: Part) {
			        self.first = first
			        self.second = second
			    }
			    public let first: Part
			    public let second: Part
			}
			public final class Part {
			    public init() {}
			}
			"""],
			generatedFiles: ["Holders+Make.swift": "extension Holders {\n    convenience init() {\n        \(initializerBody)\n    }\n}\n"],
		)
	}

	/// The comparison of the graph's two paths, each with its own generated code, judging retention too.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func retentionComparison(featureGenerated: String, knownRightGenerated: String, filesToDelete: inout [URL]) async throws -> DifferentialValueComparison? {
		let graph = DifferentialValueGraph(
			name: "retention",
			feature: graphPath(generated: featureGenerated),
			knownRight: graphPath(generated: knownRightGenerated),
			probes: [DifferentialValueProbe("Root()")],
			judgesRetention: true,
		)
		return try await DifferentialValueOracle.compare(graphs: [graph], filesToDelete: &filesToDelete)?.first?.result.get()
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func differences(betweenKnownRightGraphAnd featureGenerated: String, filesToDelete: inout [URL]) async throws -> [DifferentialValueDifference] {
		let comparison = try await DifferentialValueOracle.compare(
			feature: graphPath(generated: featureGenerated),
			knownRight: graphPath(generated: graphGeneratedCode()),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
		return try #require(comparison).differences
	}

	/// A graph of a batch whose types begin with `name`, and whose feature path shares the root's instance or passes
	/// `nil` in its place. Every graph's generated file has the same name, as a fuzzer graph's mock configuration does.
	private static func batchGraph(named name: String, featureSharesInstance: Bool, activeCompilationConditions: [String] = []) -> DifferentialValueGraph {
		// Code compiled only under the graph's conditions, if it has any.
		let guarded = { (code: String) in
			activeCompilationConditions.isEmpty ? code : "#if \(activeCompilationConditions.joined(separator: " && "))\n\(code)\n#endif\n"
		}
		let fixture = """
		public final class \(name)Root {
		    public init(a: \(name)A, e: \(name)A?) {
		        self.a = a
		        self.e = e
		    }
		    public let a: \(name)A
		    public let e: \(name)A?
		}
		public final class \(name)A {
		    public init() {}
		}
		"""
		func path(sharingInstance: Bool) -> DifferentialValuePath {
			DifferentialValuePath(
				fixtureFiles: ["Graph.swift": guarded(fixture)],
				generatedFiles: ["Generated.swift": guarded("extension \(name)Root {\n    convenience init() {\n        let a = \(name)A()\n        self.init(a: a, e: \(sharingInstance ? "a" : "nil"))\n    }\n}\n")],
				activeCompilationConditions: activeCompilationConditions,
			)
		}
		return DifferentialValueGraph(name: name, feature: path(sharingInstance: featureSharesInstance), knownRight: path(sharingInstance: true), probes: [DifferentialValueProbe("\(name)Root()")])
	}

	/// A graph of one path that builds its root two ways, `feature()` and `knownRight()`, the second sharing one
	/// instance between two properties and the first sharing it or passing `nil`, compared as one probe pair.
	private static func pairedGraph(named name: String, featureSharesInstance: Bool) -> DifferentialValueGraph {
		let fixture = """
		public final class \(name)Root {
		    public init(a: \(name)A, e: \(name)A?) {
		        self.a = a
		        self.e = e
		    }
		    public let a: \(name)A
		    public let e: \(name)A?
		}
		public final class \(name)A {
		    public init() {}
		}
		"""
		let generated = """
		extension \(name)Root {
		    static func feature() -> \(name)Root {
		        let a = \(name)A()
		        return \(name)Root(a: a, e: \(featureSharesInstance ? "a" : "nil"))
		    }

		    static func knownRight() -> \(name)Root {
		        let a = \(name)A()
		        return \(name)Root(a: a, e: a)
		    }
		}
		"""
		return DifferentialValueGraph(
			name: name,
			path: DifferentialValuePath(fixtureFiles: ["Graph.swift": fixture], generatedFiles: ["Generated.swift": generated]),
			probePairs: [DifferentialValueProbePair(name: "\(name)Root.feature()", featureExpression: "\(name)Root.feature()", knownRightExpression: "\(name)Root.knownRight()")],
		)
	}

	/// A screen that receives `a` and builds `b` and `c`, made two ways in one path, the feature's and the known right's,
	/// each initializing the three in the order its body says, compared with a scope that leaves `a` out.
	private static func creationOrderScopeGraph(name: String, featureBody: String, knownRightBody: String, creationOrderScope: DifferentialValueCreationOrderScope? = nil) -> DifferentialValueGraph {
		let fixture = """
		\(DifferentialValueCreationStamp.counterDeclaration(named: "\(name)Stamp"))
		public final class \(name)Screen {
		    public init(a: \(name)A, b: \(name)B, c: \(name)C) {
		        self.a = a
		        self.b = b
		        self.c = c
		    }
		    public let a: \(name)A
		    public let b: \(name)B
		    public let c: \(name)C
		    \(DifferentialValueCreationStamp.property(counterNamed: "\(name)Stamp"))
		}
		public final class \(name)A {
		    public init() {}
		    \(DifferentialValueCreationStamp.property(counterNamed: "\(name)Stamp"))
		}
		public final class \(name)B {
		    public init() {}
		    \(DifferentialValueCreationStamp.property(counterNamed: "\(name)Stamp"))
		}
		public final class \(name)C {
		    public init() {}
		    \(DifferentialValueCreationStamp.property(counterNamed: "\(name)Stamp"))
		}
		"""
		let generated = """
		extension \(name)Screen {
		    static func feature() -> \(name)Screen {
		        \(featureBody)
		        return \(name)Screen(a: a, b: b, c: c)
		    }

		    static func knownRight() -> \(name)Screen {
		        \(knownRightBody)
		        return \(name)Screen(a: a, b: b, c: c)
		    }
		}
		"""
		return DifferentialValueGraph(
			name: name,
			path: DifferentialValuePath(fixtureFiles: ["Graph.swift": fixture], generatedFiles: ["Generated.swift": generated]),
			probePairs: [DifferentialValueProbePair(name: "\(name)Screen.feature()", featureExpression: "\(name)Screen.feature()", knownRightExpression: "\(name)Screen.knownRight()")],
			creationOrderScope: creationOrderScope ?? DifferentialValueCreationOrderScope(labelsNotBuiltByTypeName: ["\(name)Screen": ["a"]]),
		)
	}

	/// A screen, declared in module `Feature`, that builds `a`, `b` and `c`, where `a` holds `d`, declared in module `App`,
	/// which `Feature` does not see unless `fillModuleIsSeen`, made two ways in one path and compared with a scope of hole
	/// fills with `holderTypeNames`.
	private static func holeFillScopeGraph(name: String, featureBody: String, knownRightBody: String, holderTypeNames: Set<String>?, fillModuleIsSeen: Bool = false) -> DifferentialValueGraph {
		let stamp = DifferentialValueCreationStamp.property(counterNamed: "\(name)Stamp")
		let fixture = """
		\(DifferentialValueCreationStamp.counterDeclaration(named: "\(name)Stamp"))
		public final class \(name)Screen {
		    public init(a: \(name)A, b: \(name)B, c: \(name)C) {
		        self.a = a
		        self.b = b
		        self.c = c
		    }
		    public let a: \(name)A
		    public let b: \(name)B
		    public let c: \(name)C
		    \(stamp)
		}
		public final class \(name)A {
		    public init(d: \(name)D) {
		        self.d = d
		    }
		    public let d: \(name)D
		    \(stamp)
		}
		public final class \(name)B {
		    public init() {}
		    \(stamp)
		}
		public final class \(name)C {
		    public init() {}
		    \(stamp)
		}
		public final class \(name)D {
		    public init() {}
		    \(stamp)
		}
		"""
		let generated = """
		extension \(name)Screen {
		    static func feature() -> \(name)Screen {
		        \(featureBody)
		        return \(name)Screen(a: a, b: b, c: c)
		    }

		    static func knownRight() -> \(name)Screen {
		        \(knownRightBody)
		        return \(name)Screen(a: a, b: b, c: c)
		    }
		}
		"""
		let featureModuleTypes = ["Screen", "A", "B", "C"].map { "\(name)\($0)" }
		return DifferentialValueGraph(
			name: name,
			path: DifferentialValuePath(fixtureFiles: ["Graph.swift": fixture], generatedFiles: ["Generated.swift": generated]),
			probePairs: [DifferentialValueProbePair(name: "\(name)Screen.feature()", featureExpression: "\(name)Screen.feature()", knownRightExpression: "\(name)Screen.knownRight()")],
			creationOrderScope: DifferentialValueCreationOrderScope(labelsNotBuiltByTypeName: nil, holeFills: DifferentialValueHoleFills(
				moduleByTypeName: Dictionary(uniqueKeysWithValues: featureModuleTypes.map { ($0, "Feature") } + [("\(name)D", "App")]),
				modulesSeenByModule: ["Feature": fillModuleIsSeen ? ["Feature", "App"] : ["Feature"], "App": ["App", "Feature"]],
				holderTypeNames: holderTypeNames,
			)),
		)
	}

	/// The lines of a fuzzer file that SafeDI reads: attributes, type and extension declarations, `instantiate`
	/// signatures, and decorated properties, with initializer bodies, stored defaults, and helper types left out.
	private static func declarationsSafeDIReads(in content: String) -> [GraphFuzzerSourceLine] {
		GraphFuzzerSourceLine.lines(of: content).filter { line in
			switch line {
			case .instantiableAttribute, .typeDeclaration, .instantiateMethod, .property:
				true
			case .other:
				false
			}
		}
	}

	/// The corpus seeds whose fixture, before the extended type of a mixed graph that stores its parameters was
	/// `@unchecked Sendable`, did not compile when it stored every parameter: each stores a received `Instantiator`,
	/// `ErasedInstantiator`, or `LazilyInstantiated`. The tool accepts 296, 515, 1231, 1553, 2403, 2559, 2794, 2964,
	/// 3302, 3360, 3797, and 4244.
	private static let mixedGraphSeedsWhoseExtensionReceivesAWrapperThatIsNotSendable: [UInt64] = [
		127, 184, 200, 225, 296, 509, 515, 543, 544, 844, 1_231, 1_553, 1_988, 2_091, 2_403, 2_446, 2_559, 2_608, 2_685,
		2_715, 2_766, 2_794, 2_871, 2_964, 3_281, 3_302, 3_360, 3_797, 3_968, 4_047, 4_235, 4_244, 4_293, 4_355, 4_410,
		4_580, 4_614, 4_701,
	]

	/// The compilations of the storing fixtures run in this many parts, which the test runs concurrently.
	private static let storingFixtureCompilationPartCount = 4

	private var filesToDelete: [URL]
}
