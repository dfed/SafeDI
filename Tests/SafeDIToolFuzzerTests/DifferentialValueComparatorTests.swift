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
struct DifferentialValueComparatorTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Builders left unopened

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_namesBuilderItCannotCall_whenNoSampleOfItsForwardedValueExists() async throws {
		// The two paths build other names behind `namedBuilder`, which the comparator can't see: it has no `Character` to
		// call it with. Its type is named, while `plainBuilder` is called and compared.
		func path(forwarding name: String) -> DifferentialValuePath {
			DifferentialValuePath(fixtureFiles: ["Graph.swift": """
			import SafeDI
			public final class Named: Instantiable {
			    public typealias ForwardedProperties = Character
			    public init(name: Character) { self.name = name }
			    public let name: Character
			}
			public final class Plain: Instantiable {
			    public init() {}
			}
			public final class Pair: Instantiable {
			    public init(namedBuilder: Instantiator<Named>, plainBuilder: Instantiator<Plain>) {
			        self.namedBuilder = namedBuilder
			        self.plainBuilder = plainBuilder
			    }
			    public let namedBuilder: Instantiator<Named>
			    public let plainBuilder: Instantiator<Plain>
			}
			extension Pair {
			    static func make() -> Pair {
			        Pair(namedBuilder: Instantiator { Named(name: \(name)) }, plainBuilder: Instantiator { Plain() })
			    }
			}
			"""])
		}

		let comparison = try #require(try await DifferentialValueOracle.compare(
			feature: path(forwarding: "$0"),
			knownRight: path(forwarding: "{ _ in \"x\" }($0)"),
			probes: [DifferentialValueProbe("Pair.make()")],
			filesToDelete: &filesToDelete,
		))

		#expect(comparison.unopenedBuilderTypes == ["Instantiator<Named>"])
	}

	// MARK: Rejections

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_rejectsNilAgainstValue_whenFeaturePathPassesNilWhereKnownRightPathPassesTheSharedInstance() async throws {
		#expect(try await Self.differences(betweenKnownRightGraphAnd: Self.graphGeneratedCode(replacing: ["e: a": "e: nil"]), filesToDelete: &filesToDelete) == [
			DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "e"], feature: "e: nil", knownRight: "e: <2> A (seen, first at <1> Root > a)"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_rejectsSecondInstanceAgainstSharedOne_whenFeaturePathCreatesAnInstanceTheKnownRightPathShares() async throws {
		// The feature path's extra instance numbers everything after it one higher, which is no difference.
		#expect(try await Self.differences(betweenKnownRightGraphAnd: Self.graphGeneratedCode(replacing: ["b: B(a: a, c: C())": "b: B(a: A(), c: C())"]), filesToDelete: &filesToDelete) == [
			DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "b", "a"], feature: "a: <4> A", knownRight: "a: <2> A (seen, first at <1> Root > a)"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_rejectsSharedInstanceButNotSharedInstantiator_whenFeaturePathSharesOneOfEachWhereKnownRightPathBuildsTwo() async throws {
		// The feature path hands both holders one instantiator, which builds one `Part` for both of a `Leaf`'s properties;
		// the known-right path hands each holder an instantiator of its own, which builds two. Whether two receivers hold
		// one instantiator is not compared, so the shared `Part` alone differs, beneath each call of each holder's
		// instantiator.
		let comparison = try #require(try await DifferentialValueOracle.compare(
			feature: Self.holdersPath(initializerBody: "let leafBuilder = Instantiator { let part = Part(); return Leaf(first: part, second: part) }\n        self.init(first: Holder(leafBuilder: leafBuilder), second: Holder(leafBuilder: leafBuilder))"),
			knownRight: Self.holdersPath(initializerBody: "self.init(first: Holder(leafBuilder: Instantiator { Leaf(first: Part(), second: Part()) }), second: Holder(leafBuilder: Instantiator { Leaf(first: Part(), second: Part()) }))"),
			probes: [DifferentialValueProbe("Holders()")],
			filesToDelete: &filesToDelete,
		))
		#expect(comparison.differences == [
			DifferentialValueDifference(probe: "Holders()", path: ["<1> Holders", "first", "leafBuilder", "instantiate()", "second"], feature: "second: <4> Part (seen, first at <1> Holders > first > leafBuilder > instantiate() > first)", knownRight: "second: <5> Part"),
			DifferentialValueDifference(probe: "Holders()", path: ["<1> Holders", "first", "leafBuilder", "instantiate() again", "second"], feature: "second: <6> Part (seen, first at <1> Holders > first > leafBuilder > instantiate() again > first)", knownRight: "second: <8> Part"),
			DifferentialValueDifference(probe: "Holders()", path: ["<1> Holders", "second", "leafBuilder", "instantiate()", "second"], feature: "second: <9> Part (seen, first at <1> Holders > second > leafBuilder > instantiate() > first)", knownRight: "second: <12> Part"),
			DifferentialValueDifference(probe: "Holders()", path: ["<1> Holders", "second", "leafBuilder", "instantiate() again", "second"], feature: "second: <11> Part (seen, first at <1> Holders > second > leafBuilder > instantiate() again > first)", knownRight: "second: <15> Part"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_acceptsOneBuilderObjectForEveryRoundOfALoop_whenKnownRightPathMakesOneAnewEachRound() async throws {
		#expect(try await Self.loopDifferences(ofFeatureInitializerBody: """
		let a = A()
		        var t2Builder: Instantiator<T2>!
		        let t1Builder = Instantiator<T1> { T1(a: a, t2Builder: t2Builder) }
		        t2Builder = Instantiator<T2> { T2(a: a, t1Builder: t1Builder) }
		        self.init(a: a, t1: t1Builder.instantiate())
		""", filesToDelete: &filesToDelete) == [])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_rejectsAnotherValueFromALaterRoundOfALoop_whenBuildersAreCalledOnceBeneathTheSameCalls() async throws {
		let differences = try await Self.loopDifferences(ofFeatureInitializerBody: Self.loopInitializerBody(inRound2: "return T2(a: A(), t1Builder: t1Builder)"), filesToDelete: &filesToDelete)
		#expect(differences == [
			DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "t1", "t2Builder", "instantiate()", "t1Builder", "instantiate()", "t2Builder", "instantiate()", "a"], feature: "a: <7> A", knownRight: "a: <2> A (seen, first at <1> Root > a)"),
			DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "t1", "t2Builder", "instantiate()", "t1Builder", "instantiate()", "t2Builder", "instantiate() again", "a"], feature: "a: <11> A", knownRight: "a: <2> A (seen, first at <1> Root > a)"),
			DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "t1", "t2Builder", "instantiate()", "t1Builder", "instantiate() again", "t2Builder", "instantiate()", "a"], feature: "a: <15> A", knownRight: "a: <2> A (seen, first at <1> Root > a)"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_rejectsAnInstanceBuiltAndThrownAwayInALaterRoundOfALoop_whenInstancesNotMetAreCounted() async throws {
		let differences = try await Self.loopDifferences(ofFeatureInitializerBody: Self.loopInitializerBody(inRound2: "_ = T2(a: a, t1Builder: t1Builder)"), filesToDelete: &filesToDelete)
		#expect(differences == [
			DifferentialValueDifference(probe: "Root()", path: ["instances not met"], feature: "instances not met: 3", knownRight: "instances not met: 0"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_acceptsTheRootAValueIsTakenFrom_whenOnlyOnePathBuildsThatRoot() async throws {
		let differences = try await Self.loopDifferences(
			ofFeatureInitializerBody: Self.loopInitializerBody(inRound2: ""),
			probe: Self.probeOfALoopTakenFromItsRoot(),
			filesToDelete: &filesToDelete,
		)
		#expect(differences == [])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_rejectsAnInstanceBuiltTwice_whenOnlyTheOtherPathTakesTheValueFromARoot() async throws {
		let differences = try await Self.loopDifferences(
			ofFeatureInitializerBody: Self.loopInitializerBody(inRound2: ""),
			probe: Self.probeOfALoopTakenFromItsRoot(inFeatureT2Builder: "_ = A(); "),
			filesToDelete: &filesToDelete,
		)
		// The walk opens five `T2`s, two in the loop's first round and three in its second, and each builds one `A` too many.
		#expect(differences == [
			DifferentialValueDifference(probe: "T1", path: ["instances not met"], feature: "instances not met: 5", knownRight: "instances not met: 0"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_rejectsAnInstanceBuiltBesideTheRoot_whenOnePathTakesTheValueFromThatRoot() async throws {
		let differences = try await Self.loopDifferences(
			ofFeatureInitializerBody: Self.loopInitializerBody(inRound2: ""),
			probe: Self.probeOfALoopTakenFromItsRoot(besideTheRoot: "_ = A(); "),
			filesToDelete: &filesToDelete,
		)
		#expect(differences == [
			DifferentialValueDifference(probe: "T1", path: ["instances not met"], feature: "instances not met: 0", knownRight: "instances not met: 1"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_rejectsASecondRoot_whenOnePathTakesTheValueFromTheFirst() async throws {
		let differences = try await Self.loopDifferences(
			ofFeatureInitializerBody: Self.loopInitializerBody(inRound2: ""),
			probe: Self.probeOfALoopTakenFromItsRoot(besideTheRoot: "_ = Root(); "),
			filesToDelete: &filesToDelete,
		)
		// The second `Root`, and the `A` and the `T1` it holds.
		#expect(differences == [
			DifferentialValueDifference(probe: "T1", path: ["instances not met"], feature: "instances not met: 0", knownRight: "instances not met: 3"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_rejectsDifferentDefaultValue_whenFeaturePathPassesAnotherValueForTheStoredDefault() async throws {
		#expect(try await Self.differences(betweenKnownRightGraphAnd: Self.graphGeneratedCode(replacing: ["title: \"default\"": "title: \"other\""]), filesToDelete: &filesToDelete) == [
			DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "title"], feature: "title: String \"other\"", knownRight: "title: String \"default\""),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_rejectsDifferenceBeneathEachCallOfAnInstantiator_whenTheInstancesAnInstantiatorBuildsReceiveAnotherValue() async throws {
		#expect(try await Self.differences(betweenKnownRightGraphAnd: Self.graphGeneratedCode(replacing: ["bBuilder: Instantiator { B(a: a, c: C()) }": "bBuilder: Instantiator { B(a: A(), c: C()) }"]), filesToDelete: &filesToDelete) == [
			DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "bBuilder", "instantiate()", "a"], feature: "a: <6> A", knownRight: "a: <2> A (seen, first at <1> Root > a)"),
			DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "bBuilder", "instantiate() again", "a"], feature: "a: <9> A", knownRight: "a: <2> A (seen, first at <1> Root > a)"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_rejectsOneInstanceFromEveryCall_whenFeaturePathsInstantiatorReturnsAnInstanceItBuiltOnce() async throws {
		#expect(try await Self.differences(betweenKnownRightGraphAnd: Self.graphGeneratedCode(replacing: [
			"let a = A()": "let a = A()\n        let builtOnce = B(a: a, c: C())",
			"bBuilder: Instantiator { B(a: a, c: C()) }": "bBuilder: Instantiator { builtOnce }",
		]), filesToDelete: &filesToDelete) == [
			DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "bBuilder", "instantiate() again"], feature: "instantiate() again: <5> B (seen, first at <1> Root > bBuilder > instantiate())", knownRight: "instantiate() again: <7> B"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_rejectsADependencyHoistedOutOfAnInstantiator_whenFeaturePathsInstantiatorCapturesAnInstanceItShouldBuildOnEachCall() async throws {
		#expect(try await Self.differences(betweenKnownRightGraphAnd: Self.graphGeneratedCode(replacing: [
			"let a = A()": "let a = A()\n        let hoistedC = C()",
			"bBuilder: Instantiator { B(a: a, c: C()) }": "bBuilder: Instantiator { B(a: a, c: hoistedC) }",
		]), filesToDelete: &filesToDelete) == [
			DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "bBuilder", "instantiate() again", "c"], feature: "c: <6> C (seen, first at <1> Root > bBuilder > instantiate() > c)", knownRight: "c: <8> C"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_rejectsDifferenceBeneathLazilyInstantiated_whenTheInstanceReadLastReceivesAnotherValue() async throws {
		#expect(try await Self.differences(betweenKnownRightGraphAnd: Self.graphGeneratedCode(replacing: ["lazyB: LazilyInstantiated { B(a: a, c: C()) }": "lazyB: LazilyInstantiated { B(a: A(), c: C()) }"]), filesToDelete: &filesToDelete) == [
			DifferentialValueDifference(probe: "Root()", path: ["<9>.instance", "a"], feature: "a: <11> A", knownRight: "a: <2> A (seen, first at <1> Root > a)"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_rejectsAnInstanceReadBeforeTheProbeIsDescribed_whenFeaturePathReadsItsLazilyInstantiatedWrapperDuringConstruction() async throws {
		// The instance read during construction is the one read last, and the two paths' instances agree: only the
		// wrapper's state tells an eager read from a lazy one.
		#expect(try await Self.differences(betweenKnownRightGraphAnd: Self.graphGeneratedCode(replacing: [
			"let a = A()": "let a = A()\n        let lazyB = LazilyInstantiated { B(a: a, c: C()) }\n        _ = lazyB.instance",
			"lazyB: LazilyInstantiated { B(a: a, c: C()) }": "lazyB: lazyB",
		]), filesToDelete: &filesToDelete) == [
			DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "lazyB"], feature: "lazyB: <9> LazilyInstantiated<B> (already instantiated, instance read last)", knownRight: "lazyB: <9> LazilyInstantiated<B> (instance read last)"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsOneDifferenceAnExemptionAccepts_whenFeaturePathsLazilyInstantiatedClosureCapturesAnInstanceBuiltBeforeIt() async throws {
		let comparison = try await DifferentialValueOracle.compare(
			feature: Self.stampedPath(initializerBody: "let made = B(a: a)\n        self.init(a: a, lazyB: LazilyInstantiated { made })"),
			knownRight: Self.stampedPath(initializerBody: "self.init(a: a, lazyB: LazilyInstantiated { B(a: a) })"),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)

		// The wrapper was never read before the probe, and the instances agree: only the instance's stamp tells that
		// the feature path built it up front.
		let difference = DifferentialValueDifference(probe: "Root()", path: ["<3>.instance"], feature: "<3>.instance: <4> B (built before the probe's value)", knownRight: "<3>.instance: <4> B")
		let comparisonMade = try #require(comparison)
		#expect(comparisonMade.differences == [difference])
		#expect(comparisonMade.differences(exempting: [difference]).isEmpty)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_comparesWhatAnInstanceHolds_whenItsOnlyDifferenceIsBeingBuiltBeforeTheProbesValue() async throws {
		let comparison = try await DifferentialValueOracle.compare(
			feature: Self.stampedPath(initializerBody: "let made = B(a: A())\n        self.init(a: a, lazyB: LazilyInstantiated { made })"),
			knownRight: Self.stampedPath(initializerBody: "self.init(a: a, lazyB: LazilyInstantiated { B(a: a) })"),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)

		#expect(try #require(comparison).differences == [
			DifferentialValueDifference(probe: "Root()", path: ["<3>.instance"], feature: "<3>.instance: <4> B (built before the probe's value)", knownRight: "<3>.instance: <4> B"),
			DifferentialValueDifference(probe: "Root()", path: ["<3>.instance", "a"], feature: "a: <5> A", knownRight: "a: <2> A (seen, first at <1> Root > a)"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_comparesTheInstanceAndEveryLaterReference_whenALazilyInstantiatedWrapperDiffersOnlyByItsState() async throws {
		let fixture = """
		public final class A {
		    public init() {}
		}
		public final class B {
		    public init(a: A) {
		        self.a = a
		    }
		    public let a: A
		}
		public final class Root {
		    public init(a: A, lazyB: LazilyInstantiated<B>, lazyBAgain: LazilyInstantiated<B>) {
		        self.a = a
		        self.lazyB = lazyB
		        self.lazyBAgain = lazyBAgain
		    }
		    public let a: A
		    public let lazyB: LazilyInstantiated<B>
		    public let lazyBAgain: LazilyInstantiated<B>
		}
		"""
		func path(initializerBody: String) -> DifferentialValuePath {
			DifferentialValuePath(fixtureFiles: ["Root.swift": fixture], generatedFiles: ["Root+Make.swift": "extension Root {\n    convenience init() {\n        let a = A()\n        \(initializerBody)\n        self.init(a: a, lazyB: lazyB, lazyBAgain: lazyB)\n    }\n}\n"])
		}

		let comparison = try await DifferentialValueOracle.compare(
			feature: path(initializerBody: "let lazyB = LazilyInstantiated { B(a: A()) }\n        _ = lazyB.instance"),
			knownRight: path(initializerBody: "let lazyB = LazilyInstantiated { B(a: a) }"),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)

		// Each meeting of the feature path's wrapper says it was read early, and the instance read last is compared: an
		// exemption of the wrappers' lines accepts the early read alone.
		#expect(try #require(comparison).differences == [
			DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "lazyB"], feature: "lazyB: <3> LazilyInstantiated<B> (already instantiated, instance read last)", knownRight: "lazyB: <3> LazilyInstantiated<B> (instance read last)"),
			DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "lazyBAgain"], feature: "lazyBAgain: <4> LazilyInstantiated<B> (already instantiated, instance read last)", knownRight: "lazyBAgain: <4> LazilyInstantiated<B> (instance read last)"),
			DifferentialValueDifference(probe: "Root()", path: ["<3>.instance", "a"], feature: "a: <6> A", knownRight: "a: <2> A (seen, first at <1> Root > a)"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_acceptsTwoLazyWrappersAroundOneInstance_whenTheKnownRightPathSharesOneWrapperOfEachKind() async throws {
		// A lazily instantiated wrapper is SafeDI's storage, whose value is its instance: each meeting of a wrapper
		// describes the instance, so another wrapper around the same instance agrees with a shared one.
		let comparison = try await DifferentialValueOracle.compare(
			feature: Self.twoLazyWrappersPath(initializerBody: "let lazyB = LazilyInstantiated { B(a: a) }\n        let sendableB = SendableLazilyInstantiated { B(a: a) }\n        self.init(a: a, lazyB: lazyB, lazyBAgain: LazilyInstantiated { lazyB.instance }, sendableB: sendableB, sendableBAgain: SendableLazilyInstantiated { sendableB.instance })"),
			knownRight: Self.twoLazyWrappersPath(initializerBody: "let lazyB = LazilyInstantiated { B(a: a) }\n        let sendableB = SendableLazilyInstantiated { B(a: a) }\n        self.init(a: a, lazyB: lazyB, lazyBAgain: lazyB, sendableB: sendableB, sendableBAgain: sendableB)"),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)

		#expect(try #require(comparison).differences == [])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_rejectsTheSecondInstance_whenTwoLazyWrappersHoldTwoInstancesWhereTheKnownRightPathSharesOneWrapper() async throws {
		let comparison = try await DifferentialValueOracle.compare(
			feature: Self.twoLazyWrappersPath(initializerBody: "let lazyB = LazilyInstantiated { B(a: a) }\n        let sendableB = SendableLazilyInstantiated { B(a: a) }\n        self.init(a: a, lazyB: lazyB, lazyBAgain: LazilyInstantiated { B(a: a) }, sendableB: sendableB, sendableBAgain: SendableLazilyInstantiated { B(a: a) })"),
			knownRight: Self.twoLazyWrappersPath(initializerBody: "let lazyB = LazilyInstantiated { B(a: a) }\n        let sendableB = SendableLazilyInstantiated { B(a: a) }\n        self.init(a: a, lazyB: lazyB, lazyBAgain: lazyB, sendableB: sendableB, sendableBAgain: sendableB)"),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)

		// The wrappers' lines agree; the second meeting of each kind describes another instance, where the known-right path's
		// is the one the first meeting described.
		#expect(try #require(comparison).differences == [
			DifferentialValueDifference(probe: "Root()", path: ["<4>.instance"], feature: "<4>.instance: <8> B", knownRight: "<4>.instance: <7> B (seen, first at <3>.instance)"),
			DifferentialValueDifference(probe: "Root()", path: ["<6>.instance"], feature: "<6>.instance: <10> B", knownRight: "<6>.instance: <8> B (seen, first at <5>.instance)"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_marksEachMeetingOfAnEarlyReadWrapper_whenTheFeaturePathReadsItsLazyWrapperBeforeTheProbe() async throws {
		let comparison = try await DifferentialValueOracle.compare(
			feature: Self.twoLazyWrappersPath(initializerBody: "let lazyB = LazilyInstantiated { B(a: a) }\n        _ = lazyB.instance\n        let sendableB = SendableLazilyInstantiated { B(a: a) }\n        self.init(a: a, lazyB: lazyB, lazyBAgain: LazilyInstantiated { lazyB.instance }, sendableB: sendableB, sendableBAgain: sendableB)"),
			knownRight: Self.twoLazyWrappersPath(initializerBody: "let lazyB = LazilyInstantiated { B(a: a) }\n        let sendableB = SendableLazilyInstantiated { B(a: a) }\n        self.init(a: a, lazyB: lazyB, lazyBAgain: lazyB, sendableB: sendableB, sendableBAgain: sendableB)"),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)

		// The early read marks the wrapper that was read at its meeting. The feature path's second wrapper around the
		// instance was never read; the known-right path's second meeting is of the wrapper its first meeting found unread.
		#expect(try #require(comparison).differences == [
			DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "lazyB"], feature: "lazyB: <3> LazilyInstantiated<B> (already instantiated, instance read last)", knownRight: "lazyB: <3> LazilyInstantiated<B> (instance read last)"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_acceptsAnEarlyRead_whenThePairIgnoresWhetherInstancesWereRead() async throws {
		let comparison = try await DifferentialValueOracle.compare(graphs: [Self.earlyReadGraph(stampsInstances: false, featureBody: "let lamp = LazilyInstantiated { Lamp() }\n        _ = lamp.instance\n        return Screen(shade: Shade(), lamp: lamp)")], filesToDelete: &filesToDelete)?.first?.result.get()

		#expect(try #require(comparison).differences == [])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_rejectsAnotherInstance_whenThePairIgnoresWhetherInstancesWereRead() async throws {
		let comparison = try await DifferentialValueOracle.compare(graphs: [Self.earlyReadGraph(stampsInstances: false, featureBody: "let lamp = LazilyInstantiated { Lamp() }\n        _ = lamp.instance\n        return Screen(shade: Shade(), lamp: LazilyInstantiated { Lamp(name: \"other\") })")], filesToDelete: &filesToDelete)?.first?.result.get()

		#expect(try #require(comparison).differences == [
			DifferentialValueDifference(probe: "Screen.feature()", path: ["<3>.instance", "name"], feature: "name: String \"other\"", knownRight: "name: String \"lamp\""),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_rejectsAnEarlyBuild_whenThePairIgnoresWhetherInstancesWereRead() async throws {
		let comparison = try await DifferentialValueOracle.compare(graphs: [Self.earlyReadGraph(stampsInstances: true, featureBody: "let lamp = LazilyInstantiated { Lamp() }\n        _ = lamp.instance\n        return Screen(shade: Shade(), lamp: lamp)")], filesToDelete: &filesToDelete)?.first?.result.get()

		#expect(try #require(comparison).differences == [
			DifferentialValueDifference(probe: "Screen.feature()", path: ["<3>.instance"], feature: "<3>.instance: <4> Lamp (built before the probe's value)", knownRight: "<3>.instance: <4> Lamp"),
		])
	}

	/// The form of the fuzzer's own probes: the value beside what its builders recorded. Nothing there is built before the
	/// probe's value, so the order alone tells.
	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_rejectsAnEarlyBuildBesideRecords_whenThePairIgnoresWhetherInstancesWereRead() async throws {
		let comparison = try await DifferentialValueOracle.compare(graphs: [Self.earlyReadGraph(stampsInstances: true, standsBesideRecords: true, featureBody: "let lamp = LazilyInstantiated { Lamp() }\n        _ = lamp.instance\n        return Screen(shade: Shade(), lamp: lamp)")], filesToDelete: &filesToDelete)?.first?.result.get()

		#expect(try #require(comparison).differences == [
			DifferentialValueDifference(probe: "Screen.feature()", path: ["creation order"], feature: "creation order: <4> <2> <1>", knownRight: "creation order: <2> <1> <4>"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsOnlyTheCreationOrder_whenTwoSiblingsAreInitializedInTheOtherOrder() async throws {
		func path(initializerBody: String) -> DifferentialValuePath {
			DifferentialValuePath(
				fixtureFiles: ["Root.swift": """
				\(Self.stampCounter)
				public final class A {
				    public init() {}
				    \(Self.stampProperty)
				}
				public final class B {
				    public init() {}
				    \(Self.stampProperty)
				}
				public final class Root {
				    public init(a: A, b: B) {
				        self.a = a
				        self.b = b
				    }
				    public let a: A
				    public let b: B
				    \(Self.stampProperty)
				}
				"""],
				generatedFiles: ["Root+Make.swift": "extension Root {\n    convenience init() {\n        \(initializerBody)\n        self.init(a: a, b: b)\n    }\n}\n"],
			)
		}

		let comparison = try await DifferentialValueOracle.compare(
			feature: path(initializerBody: "let b = B()\n        let a = A()"),
			knownRight: path(initializerBody: "let a = A()\n        let b = B()"),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)

		// Both paths hold equal values; only the order the siblings were initialized in tells them apart.
		#expect(try #require(comparison).differences == [
			DifferentialValueDifference(probe: "Root()", path: ["creation order"], feature: "creation order: <3> <2> <1>", knownRight: "creation order: <2> <3> <1>"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_differsOnlyInLaterLazyInstances_whenALazyValueIsReadAfterASiblingIsBuilt() async throws {
		let comparison = try #require(try await DifferentialValueOracle.compare(
			feature: Self.readLazyValuePath(initializerBody: "let d = D()\n        let lazyB = LazilyInstantiated { B(d: d) }\n        let a = A()\n        _ = lazyB.instance\n        let c = C()"),
			knownRight: Self.readLazyValuePath(initializerBody: "let d = D()\n        let lazyB = LazilyInstantiated { B(d: d) }\n        _ = lazyB.instance\n        let a = A()\n        let c = C()"),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		))

		#expect(comparison.differences == [
			DifferentialValueDifference(probe: "Root()", path: ["creation order"], feature: "creation order: <6> <2> <5> <4> <1>", knownRight: "creation order: <6> <5> <2> <4> <1>"),
		])
		#expect(comparison.differsOnlyInLaterLazyInstances == true)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_differsInMoreThanLaterLazyInstances_whenALazyValueIsReadBeforeASiblingItFollows() async throws {
		let comparison = try #require(try await DifferentialValueOracle.compare(
			feature: Self.readLazyValuePath(initializerBody: "let d = D()\n        let lazyB = LazilyInstantiated { B(d: d) }\n        _ = lazyB.instance\n        let a = A()\n        let c = C()"),
			knownRight: Self.readLazyValuePath(initializerBody: "let d = D()\n        let lazyB = LazilyInstantiated { B(d: d) }\n        let a = A()\n        _ = lazyB.instance\n        let c = C()"),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		))

		#expect(comparison.differences == [
			DifferentialValueDifference(probe: "Root()", path: ["creation order"], feature: "creation order: <6> <5> <2> <4> <1>", knownRight: "creation order: <6> <2> <5> <4> <1>"),
		])
		#expect(comparison.differsOnlyInLaterLazyInstances == false)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_differsInMoreThanLaterLazyInstances_whenAnOrdinaryInstanceMovesBesideALazyOne() async throws {
		// The lazy value is read later, and `a` and `c` are built in the other order too.
		let comparison = try #require(try await DifferentialValueOracle.compare(
			feature: Self.readLazyValuePath(initializerBody: "let d = D()\n        let lazyB = LazilyInstantiated { B(d: d) }\n        let c = C()\n        let a = A()\n        _ = lazyB.instance"),
			knownRight: Self.readLazyValuePath(initializerBody: "let d = D()\n        let lazyB = LazilyInstantiated { B(d: d) }\n        _ = lazyB.instance\n        let a = A()\n        let c = C()"),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		))

		#expect(comparison.differences == [
			DifferentialValueDifference(probe: "Root()", path: ["creation order"], feature: "creation order: <6> <4> <2> <5> <1>", knownRight: "creation order: <6> <5> <2> <4> <1>"),
		])
		#expect(comparison.differsOnlyInLaterLazyInstances == false)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_differsInMoreThanLaterLazyInstances_whenALazyValueBringsAnObjectAlong() async throws {
		// The lazy `B` builds its own `D`, an ordinary object, which moves with it.
		let comparison = try #require(try await DifferentialValueOracle.compare(
			feature: Self.readLazyValuePath(initializerBody: "let lazyB = LazilyInstantiated { B(d: D()) }\n        let a = A()\n        _ = lazyB.instance\n        let c = C()"),
			knownRight: Self.readLazyValuePath(initializerBody: "let lazyB = LazilyInstantiated { B(d: D()) }\n        _ = lazyB.instance\n        let a = A()\n        let c = C()"),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		))

		#expect(comparison.differences == [
			DifferentialValueDifference(probe: "Root()", path: ["creation order"], feature: "creation order: <2> <6> <5> <4> <1>", knownRight: "creation order: <6> <5> <2> <4> <1>"),
		])
		#expect(comparison.differsOnlyInLaterLazyInstances == false)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_differsInMoreThanLaterLazyInstances_whenAnInstanceIsBuiltOnceMoreAndThrownAway() async throws {
		// The lazy value is read later, and a second `C` is built that nothing holds.
		let comparison = try #require(try await DifferentialValueOracle.compare(
			feature: Self.readLazyValuePath(initializerBody: "let d = D()\n        let lazyB = LazilyInstantiated { B(d: d) }\n        let a = A()\n        _ = C()\n        _ = lazyB.instance\n        let c = C()"),
			knownRight: Self.readLazyValuePath(initializerBody: "let d = D()\n        let lazyB = LazilyInstantiated { B(d: d) }\n        _ = lazyB.instance\n        let a = A()\n        let c = C()"),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		))

		#expect(comparison.differences == [
			DifferentialValueDifference(probe: "Root()", path: ["creation order"], feature: "creation order: <6> <2> <5> <4> <1>", knownRight: "creation order: <6> <5> <2> <4> <1>"),
		])
		#expect(comparison.differsOnlyInLaterLazyInstances == false)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_leavesAReceivedInstanceOutOfTheCreationOrder_whenTheScopeNamesItsLabel() async throws {
		// The feature builds the received `a` after the screen's own `b`; the known right, as a host does, before it.
		let comparisons = try await DifferentialValueOracle.compare(
			graphs: [Self.creationOrderScopeGraph(name: "ScopeReceived", featureBody: "let b = ScopeReceivedB()\n        let a = ScopeReceivedA()\n        let c = ScopeReceivedC()", knownRightBody: "let a = ScopeReceivedA()\n        let b = ScopeReceivedB()\n        let c = ScopeReceivedC()")],
			filesToDelete: &filesToDelete,
		)

		#expect(try #require(comparisons).map { try $0.result.get().differences } == [[]])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsTheCreationOrderOfBuiltInstances_whenTheScopeLeavesAReceivedOneOut() async throws {
		// The screen's own `b` and `c` are built in the other order, which the scope still judges; the received `a` it
		// leaves out, though it moves too.
		let comparisons = try await DifferentialValueOracle.compare(
			graphs: [Self.creationOrderScopeGraph(name: "ScopeBuilt", featureBody: "let c = ScopeBuiltC()\n        let b = ScopeBuiltB()\n        let a = ScopeBuiltA()", knownRightBody: "let a = ScopeBuiltA()\n        let b = ScopeBuiltB()\n        let c = ScopeBuiltC()")],
			filesToDelete: &filesToDelete,
		)

		#expect(try #require(comparisons).map { try $0.result.get().differences } == [[
			DifferentialValueDifference(probe: "ScopeBuiltScreen.feature()", path: ["creation order"], feature: "creation order: <4> <3> <1>", knownRight: "creation order: <3> <4> <1>"),
		]])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_leavesATypesInstancesOutOfTheCreationOrder_whenTheScopeNamesTheType() async throws {
		// The feature builds `a` after `b`; the scope judges every instance but those of `TypeLeftOutA`.
		let comparisons = try await DifferentialValueOracle.compare(
			graphs: [Self.creationOrderScopeGraph(
				name: "TypeLeftOut",
				featureBody: "let b = TypeLeftOutB()\n        let a = TypeLeftOutA()\n        let c = TypeLeftOutC()",
				knownRightBody: "let a = TypeLeftOutA()\n        let b = TypeLeftOutB()\n        let c = TypeLeftOutC()",
				creationOrderScope: DifferentialValueCreationOrderScope(labelsNotBuiltByTypeName: nil, typeNamesLeftOut: ["TypeLeftOutA"]),
			)],
			filesToDelete: &filesToDelete,
		)

		#expect(try #require(comparisons).map { try $0.result.get().differences } == [[]])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsTheCreationOrderOfOtherTypes_whenTheScopeLeavesOneTypeOut() async throws {
		// `b` and `c` are built in the other order, which the scope still judges; `a`, whose type it leaves out, moves too.
		let comparisons = try await DifferentialValueOracle.compare(
			graphs: [Self.creationOrderScopeGraph(
				name: "TypeKept",
				featureBody: "let c = TypeKeptC()\n        let b = TypeKeptB()\n        let a = TypeKeptA()",
				knownRightBody: "let a = TypeKeptA()\n        let b = TypeKeptB()\n        let c = TypeKeptC()",
				creationOrderScope: DifferentialValueCreationOrderScope(labelsNotBuiltByTypeName: nil, typeNamesLeftOut: ["TypeKeptA"]),
			)],
			filesToDelete: &filesToDelete,
		)

		#expect(try #require(comparisons).map { try $0.result.get().differences } == [[
			DifferentialValueDifference(probe: "TypeKeptScreen.feature()", path: ["creation order"], feature: "creation order: <4> <3> <1>", knownRight: "creation order: <3> <4> <1>"),
		]])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_leavesAHoleFillOutOfTheCreationOrder_whenTheModuleAboveItDoesNotSeeItsModule() async throws {
		// The feature builds the fill `d`, with its holder `a`, after `b`; the scope leaves out only the fill, so `a` keeps
		// its place, as in a seam's body (A4).
		let comparisons = try await DifferentialValueOracle.compare(
			graphs: [Self.holeFillScopeGraph(
				name: "FillAlone",
				featureBody: "let b = FillAloneB()\n        let d = FillAloneD()\n        let a = FillAloneA(d: d)\n        let c = FillAloneC()",
				knownRightBody: "let d = FillAloneD()\n        let b = FillAloneB()\n        let a = FillAloneA(d: d)\n        let c = FillAloneC()",
				holderTypeNames: nil,
			)],
			filesToDelete: &filesToDelete,
		)

		#expect(try #require(comparisons).map { try $0.result.get().differences } == [[]])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsTheCreationOrderOfTheFillsParentsSiblings_whenTheScopeNamesNoHolder() async throws {
		// A seam body builds the fill `d` after its parent's later siblings, so `a` moves with it and the scope leaves out
		// both, with the screen above them; the order of `b` and `c` is still judged.
		let comparisons = try await DifferentialValueOracle.compare(
			graphs: [Self.holeFillScopeGraph(
				name: "FillParent",
				featureBody: "let c = FillParentC()\n        let b = FillParentB()\n        let d = FillParentD()\n        let a = FillParentA(d: d)",
				knownRightBody: "let d = FillParentD()\n        let a = FillParentA(d: d)\n        let b = FillParentB()\n        let c = FillParentC()",
				holderTypeNames: nil,
			)],
			filesToDelete: &filesToDelete,
		)

		#expect(try #require(comparisons).map { try $0.result.get().differences } == [[
			DifferentialValueDifference(probe: "FillParentScreen.feature()", path: ["creation order"], feature: "creation order: <5> <4>", knownRight: "creation order: <4> <5>"),
		]])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_leavesTheHoldersChildOnThePathToAFillOutOfTheCreationOrder_whenTheScopeNamesTheHolder() async throws {
		// A public mock, the holder, builds its child `a`, whose subtree reaches the fill `d`, after its other child `b`
		// (A3); the scope leaves out `a` with `d`.
		let comparisons = try await DifferentialValueOracle.compare(
			graphs: [Self.holeFillScopeGraph(
				name: "FillHolder",
				featureBody: "let b = FillHolderB()\n        let d = FillHolderD()\n        let a = FillHolderA(d: d)\n        let c = FillHolderC()",
				knownRightBody: "let d = FillHolderD()\n        let a = FillHolderA(d: d)\n        let b = FillHolderB()\n        let c = FillHolderC()",
				holderTypeNames: ["FillHolderScreen"],
			)],
			filesToDelete: &filesToDelete,
		)

		#expect(try #require(comparisons).map { try $0.result.get().differences } == [[]])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsTheCreationOrderOfAnInstanceItsHolderSees_whenItsModuleIsImported() async throws {
		// `d` is declared in a module the screen's module imports, so it fills no hole and its order is judged.
		let comparisons = try await DifferentialValueOracle.compare(
			graphs: [Self.holeFillScopeGraph(
				name: "FillSeen",
				featureBody: "let b = FillSeenB()\n        let d = FillSeenD()\n        let a = FillSeenA(d: d)\n        let c = FillSeenC()",
				knownRightBody: "let d = FillSeenD()\n        let b = FillSeenB()\n        let a = FillSeenA(d: d)\n        let c = FillSeenC()",
				holderTypeNames: nil,
				fillModuleIsSeen: true,
			)],
			filesToDelete: &filesToDelete,
		)

		#expect(try #require(comparisons).map { try $0.result.get().differences } == [[
			DifferentialValueDifference(probe: "FillSeenScreen.feature()", path: ["creation order"], feature: "creation order: <4> <3> <2> <5> <1>", knownRight: "creation order: <3> <4> <2> <5> <1>"),
		]])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsOneDifference_whenAnInstantiatorTheProbeCallsReadsTheInstanceAClosureCapturedBeforeItsWrapper() async throws {
		// The probe's own call of `cBuilder` reads the instance, as the builder SafeDI generates for a type that
		// receives it by value does, before the wrapper is met and before its instance is read last.
		func path(initializerBody: String) -> DifferentialValuePath {
			DifferentialValuePath(
				fixtureFiles: ["Root.swift": Self.lazyInstanceReadByBuilderFixture],
				generatedFiles: ["Root+Make.swift": "extension RootBuilderFirst {\n    convenience init() {\n        \(initializerBody)\n        self.init(cBuilder: Instantiator { C(x: lazyX.instance) }, lazyX: lazyX)\n    }\n}\n"],
			)
		}

		let comparison = try await DifferentialValueOracle.compare(
			feature: path(initializerBody: "let made = X()\n        let lazyX = LazilyInstantiated { made }"),
			knownRight: path(initializerBody: "let lazyX = LazilyInstantiated { X() }"),
			probes: [DifferentialValueProbe("RootBuilderFirst()")],
			filesToDelete: &filesToDelete,
		)

		#expect(try #require(comparison).differences == [
			DifferentialValueDifference(
				probe: "RootBuilderFirst()",
				path: ["<5>.instance"],
				feature: "<5>.instance: <3> X (built before the probe's value) (seen, first at <1> RootBuilderFirst > cBuilder > instantiate() > x)",
				knownRight: "<5>.instance: <3> X (seen, first at <1> RootBuilderFirst > cBuilder > instantiate() > x)",
			),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_rejectsAnotherKindOfBuilder_whenFeaturePathStoresAnErasedOneWhereKnownRightPathStoresAPlainOne() async throws {
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(
				fixtureFiles: ["Graph.swift": Self.graphFixture.replacingOccurrences(of: "Instantiator<B>", with: "ErasedInstantiator<(), B>")],
				generatedFiles: ["Root+SafeDI.swift": Self.graphGeneratedCode(replacing: ["bBuilder: Instantiator { B(a: a, c: C()) }": "bBuilder: ErasedInstantiator { B(a: a, c: C()) }"])],
			),
			knownRight: Self.graphPath(generated: Self.graphGeneratedCode()),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)

		// What lies beneath the builders is part of the one difference.
		#expect(try #require(comparison).differences == [
			DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "bBuilder"], feature: "bBuilder: ErasedInstantiator<(), B>", knownRight: "bBuilder: Instantiator<B>"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_rejectsWhatACycleClosingBuilderBuilds_whenFeaturePathsCycleClosingBuilderBuildsAnotherValue() async throws {
		let fixture = """
		public final class Root {
		    public init(a: A, t1: T1) {
		        self.a = a
		        self.t1 = t1
		    }
		    public let a: A
		    public let t1: T1
		}
		public final class A {
		    public init() {}
		}
		public final class T1: Instantiable {
		    public init(a: A, t2Builder: Instantiator<T2>) {
		        self.a = a
		        self.t2Builder = t2Builder
		    }
		    public let a: A
		    public let t2Builder: Instantiator<T2>
		}
		public final class T2: Instantiable {
		    public init(a: A, t1Builder: Instantiator<T1>) {
		        self.a = a
		        self.t1Builder = t1Builder
		    }
		    public let a: A
		    public let t1Builder: Instantiator<T1>
		}
		"""
		// The shape SafeDI generates: the builder that closes the cycle refers to the enclosing builder function.
		let knownRightGenerated = """
		extension Root {
		    convenience init() {
		        let a = A()
		        func __safeDI_t1() -> T1 {
		            func __safeDI_t2Builder() -> T2 {
		                func __safeDI_t1Builder() -> T1 {
		                    let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
		                    return T1(a: a, t2Builder: t2Builder)
		                }
		                let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
		                return T2(a: a, t1Builder: t1Builder)
		            }
		            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
		            return T1(a: a, t2Builder: t2Builder)
		        }
		        self.init(a: a, t1: __safeDI_t1())
		    }
		}
		"""
		let featureGenerated = knownRightGenerated.replacingOccurrences(
			of: "let t2Builder = Instantiator<T2>(__safeDI_t2Builder)\n                    return",
			with: "let t2Builder = Instantiator<T2> { T2(a: A(), t1Builder: Instantiator<T1>(__safeDI_t1Builder)) }\n                    return",
		)

		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: ["Graph.swift": fixture], generatedFiles: ["Root+SafeDI.swift": featureGenerated]),
			knownRight: DifferentialValuePath(fixtureFiles: ["Graph.swift": fixture], generatedFiles: ["Root+SafeDI.swift": knownRightGenerated]),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)

		// The cycle is unrolled once, so the builder each `T1` that `t1Builder` builds holds, the one that closes the
		// cycle, is called: where it is called, the `T2` it builds holds another `A`.
		let knownRightA = "a: <2> A (seen, first at <1> Root > a)"
		#expect(try #require(comparison).differences == [
			DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "t1", "t2Builder", "instantiate()", "t1Builder", "instantiate()", "t2Builder", "instantiate()", "a"], feature: "a: <7> A", knownRight: knownRightA),
			DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "t1", "t2Builder", "instantiate()", "t1Builder", "instantiate()", "t2Builder", "instantiate() again", "a"], feature: "a: <11> A", knownRight: knownRightA),
			DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "t1", "t2Builder", "instantiate()", "t1Builder", "instantiate() again", "t2Builder", "instantiate()", "a"], feature: "a: <15> A", knownRight: knownRightA),
			DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "t1", "t2Builder", "instantiate() again", "t1Builder", "instantiate()", "t2Builder", "instantiate()", "a"], feature: "a: <20> A", knownRight: knownRightA),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_rejectsAnotherDynamicType_whenAnExistentialHoldsAValueOfAnotherTypeThatReflectsAlike() async throws {
		let fixture = """
		public final class Holder {
		    public init(number: Any, text: any StringProtocol) {
		        self.number = number
		        self.text = text
		    }
		    public let number: Any
		    public let text: any StringProtocol
		}
		"""

		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: ["Holder.swift": fixture], generatedFiles: ["Holder+Make.swift": "extension Holder {\n    static func make() -> Holder {\n        Holder(number: Int32(1), text: Substring(\"x\"))\n    }\n}\n"]),
			knownRight: DifferentialValuePath(fixtureFiles: ["Holder.swift": fixture], generatedFiles: ["Holder+Make.swift": "extension Holder {\n    static func make() -> Holder {\n        Holder(number: 1, text: \"x\")\n    }\n}\n"]),
			probes: [DifferentialValueProbe("Holder.make()")],
			filesToDelete: &filesToDelete,
		)

		#expect(try #require(comparison).differences == [
			DifferentialValueDifference(probe: "Holder.make()", path: ["<1> Holder", "number"], feature: "number: Int32 1", knownRight: "number: Int 1"),
			DifferentialValueDifference(probe: "Holder.make()", path: ["<1> Holder", "text"], feature: "text: Substring \"x\"", knownRight: "text: String \"x\""),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsEachElementOnlyOnePathHolds_whenCollectionsDifferInLength() async throws {
		let fixture = """
		public final class Holder {
		    public init(more: [Int], fewer: [Int]) {
		        self.more = more
		        self.fewer = fewer
		    }
		    public let more: [Int]
		    public let fewer: [Int]
		}
		"""

		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: ["Holder.swift": fixture], generatedFiles: ["Holder+Make.swift": "extension Holder {\n    static func make() -> Holder {\n        Holder(more: [1, 2], fewer: [1])\n    }\n}\n"]),
			knownRight: DifferentialValuePath(fixtureFiles: ["Holder.swift": fixture], generatedFiles: ["Holder+Make.swift": "extension Holder {\n    static func make() -> Holder {\n        Holder(more: [1], fewer: [1, 2])\n    }\n}\n"]),
			probes: [DifferentialValueProbe("Holder.make()")],
			filesToDelete: &filesToDelete,
		)

		let differences = try #require(comparison).differences
		#expect(differences == [
			DifferentialValueDifference(probe: "Holder.make()", path: ["<1> Holder", "more", "1"], feature: "1: Int 2", knownRight: "(absent)"),
			DifferentialValueDifference(probe: "Holder.make()", path: ["<1> Holder", "fewer", "1"], feature: "(absent)", knownRight: "1: Int 2"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_comparesSetsAndDictionariesOfClassInstancesByKindAndCountOnly_whenTheyHoldInstances() async throws {
		let fixture = """
		public final class Node: Hashable {
		    public init(value: Int) {
		        self.value = value
		    }
		    public let value: Int
		    public static func == (lhs: Node, rhs: Node) -> Bool {
		        lhs === rhs
		    }
		    public func hash(into hasher: inout Hasher) {
		        hasher.combine(ObjectIdentifier(self))
		    }
		}
		public final class Holder {
		    public init(nodes: Set<Node>, nodesByName: [String: Node], values: Set<Int>) {
		        self.nodes = nodes
		        self.nodesByName = nodesByName
		        self.values = values
		    }
		    public let nodes: Set<Node>
		    public let nodesByName: [String: Node]
		    public let values: Set<Int>
		}
		"""
		func path(_ arguments: String) -> DifferentialValuePath {
			DifferentialValuePath(fixtureFiles: ["Holder.swift": fixture], generatedFiles: ["Holder+Make.swift": "extension Holder {\n    static func make() -> Holder {\n        Holder(\(arguments))\n    }\n}\n"])
		}

		let comparison = try await DifferentialValueOracle.compare(
			feature: path("nodes: [Node(value: 1), Node(value: 2)], nodesByName: [\"a\": Node(value: 1)], values: [1, 2]"),
			knownRight: path("nodes: [Node(value: 1), Node(value: 3)], nodesByName: [\"a\": Node(value: 1), \"b\": Node(value: 2)], values: [1, 3]"),
			probes: [DifferentialValueProbe("Holder.make()")],
			filesToDelete: &filesToDelete,
		)

		// Sets of two instances agree whatever the instances hold, a stated limit; a dictionary of another count differs,
		// and so does a set of values.
		let differences = try #require(comparison).differences
		#expect(differences == [
			DifferentialValueDifference(probe: "Holder.make()", path: ["<1> Holder", "nodesByName"], feature: "nodesByName: Dictionary<String, Node> (not compared: dictionary of 1 class instances)", knownRight: "nodesByName: Dictionary<String, Node> (not compared: dictionary of 2 class instances)"),
			DifferentialValueDifference(probe: "Holder.make()", path: ["<1> Holder", "values", "1"], feature: "1: Int 2", knownRight: "1: Int 3"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_rejectsDifferentDefaultValue_whenASuperclassStoresTheDefault() async throws {
		let fixture = """
		open class Base {
		    public init(title: String) {
		        self.title = title
		    }
		    public let title: String
		}
		public final class Child: Base {
		    public init(a: A, title: String = "default") {
		        self.a = a
		        super.init(title: title)
		    }
		    public let a: A
		}
		public final class A {
		    public init() {}
		}
		"""

		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: ["Child.swift": fixture], generatedFiles: ["Child+Make.swift": "extension Child {\n    static func make() -> Child {\n        Child(a: A(), title: \"other\")\n    }\n}\n"]),
			knownRight: DifferentialValuePath(fixtureFiles: ["Child.swift": fixture], generatedFiles: ["Child+Make.swift": "extension Child {\n    static func make() -> Child {\n        Child(a: A())\n    }\n}\n"]),
			probes: [DifferentialValueProbe("Child.make()")],
			filesToDelete: &filesToDelete,
		)

		let comparisonMade = try #require(comparison)
		#expect(comparisonMade.differences == [
			DifferentialValueDifference(probe: "Child.make()", path: ["<1> Child", "title"], feature: "title: String \"other\"", knownRight: "title: String \"default\""),
		])
		// A superclass's stored properties come first.
		#expect(comparisonMade.knownRightDescription == """
		probe Child.make()
		<1> Child
		  title: String "default"
		  a: <2> A

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsEveryDifferenceOfEachProbe_whenSeveralProbesDifferInSeveralPlaces() async throws {
		let comparison = try await DifferentialValueOracle.compare(
			feature: Self.graphPath(generated: Self.graphGeneratedCode(replacing: [
				"e: a": "e: nil",
				"title: \"default\"": "title: \"other\"",
				"bBuilder: Instantiator { B(a: a, c: C()) }": "bBuilder: Instantiator { B(a: A(), c: C()) }",
				"lazyB: LazilyInstantiated { B(a: a, c: C()) }": "lazyB: nil",
			])),
			knownRight: Self.graphPath(generated: Self.graphGeneratedCode()),
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe(name: "second root", expression: "Root()"), DifferentialValueProbe("A()")],
			filesToDelete: &filesToDelete,
		)

		// Each probe is numbered afresh, so the second root's differences read as the first's. The known-right path's
		// `lazyB` instance has no counterpart, so it is part of the difference at `lazyB`.
		let differencesOfARoot = { (probe: String) in
			[
				DifferentialValueDifference(probe: probe, path: ["<1> Root", "e"], feature: "e: nil", knownRight: "e: <2> A (seen, first at <1> Root > a)"),
				DifferentialValueDifference(probe: probe, path: ["<1> Root", "title"], feature: "title: String \"other\"", knownRight: "title: String \"default\""),
				DifferentialValueDifference(probe: probe, path: ["<1> Root", "bBuilder", "instantiate()", "a"], feature: "a: <6> A", knownRight: "a: <2> A (seen, first at <1> Root > a)"),
				DifferentialValueDifference(probe: probe, path: ["<1> Root", "bBuilder", "instantiate() again", "a"], feature: "a: <9> A", knownRight: "a: <2> A (seen, first at <1> Root > a)"),
				DifferentialValueDifference(probe: probe, path: ["<1> Root", "lazyB"], feature: "lazyB: nil", knownRight: "lazyB: <9> LazilyInstantiated<B> (instance read last)"),
			]
		}
		let differences = try #require(comparison).differences
		#expect(differences == differencesOfARoot("Root()") + differencesOfARoot("second root"))
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsOnlyTheProbeThatDiffers_whenAnEarlierProbeBuildsAnExtraInstance() async throws {
		let comparison = try await DifferentialValueOracle.compare(
			feature: Self.graphPath(generated: Self.graphGeneratedCode(replacing: ["b: B(a: a, c: C())": "b: B(a: A(), c: C())"])),
			knownRight: Self.graphPath(generated: Self.graphGeneratedCode()),
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("B(a: A(), c: C())")],
			filesToDelete: &filesToDelete,
		)

		let difference = DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "b", "a"], feature: "a: <4> A", knownRight: "a: <2> A (seen, first at <1> Root > a)")
		let comparisonMade = try #require(comparison)
		#expect(comparisonMade.differences == [difference])
		#expect(comparisonMade.differences(exempting: [difference]).isEmpty)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsWhatTheFeaturePathKeepsAlive_whenItsInstantiatorCapturesAnInstanceTheKnownRightPathDoesNot() async throws {
		// The feature path's builder holds the root's `b`, which the known-right path's does not, as a seam's builder function
		// holds its levels' values: once the root is released, holding the builder and what one call of it builds keeps `b`
		// and its `C` alive on the feature path only. The values the two paths build agree.
		let comparison = try await Self.retentionComparison(featureGenerated: Self.graphGeneratedCode(replacing: Self.builderCapturingB), knownRightGenerated: Self.graphGeneratedCode(), filesToDelete: &filesToDelete)
		#expect(comparison?.differences == [])
		#expect(comparison?.retentionDifferences.map(\.description) == [
			"probe `Root()` keeps B alive holding bBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
			"probe `Root()` keeps C alive holding bBuilder once the probe's value is released: 1 on the feature path, 0 on the known-right path",
		])
		#expect(comparison?.retentionJudgedProbes == ["Root()"])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_pairsAnExperimentForEachWayToAWrapper_whenOnlyTheFeaturePathSharesTheInstanceHoldingIt() async throws {
		// The feature path's root holds one `Holder` at `first` and `second`, the known-right path's two: each path names the
		// holder's instantiator by both ways to it, so every experiment pairs, and the probe is judged.
		let leaf = "Leaf(first: Part(), second: Part())"
		let shared = "let holder = Holder(leafBuilder: Instantiator { \(leaf) })\n        self.init(first: holder, second: holder)"
		let separate = "self.init(first: Holder(leafBuilder: Instantiator { \(leaf) }), second: Holder(leafBuilder: Instantiator { \(leaf) }))"
		let graph = DifferentialValueGraph(
			name: "retention pairing",
			feature: Self.holdersPath(initializerBody: shared),
			knownRight: Self.holdersPath(initializerBody: separate),
			probes: [DifferentialValueProbe("Holders()")],
			judgesRetention: true,
		)
		let comparison = try #require(try await DifferentialValueOracle.compare(graphs: [graph], filesToDelete: &filesToDelete)?.first?.result.get())
		#expect(comparison.retentionJudgments.map(\.judgment) == [DifferentialValueRetention.Judgment(differences: [], pairedWrapperExperimentCount: 2, pairedWrapperExperimentNames: ["first.leafBuilder", "second.leafBuilder"], unpairedExperimentCount: 0)])
		#expect(comparison.retentionJudgedProbes == ["Holders()"])
	}

	// MARK: Acceptances

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsNoRetentionDifference_whenWhatTheHeldWrapperBuildsHoldsMoreInstancesOnTheFeaturePath() async throws {
		// The feature path's `Pair` holds two `Part`s where the known-right path's shares one: a difference of values, which
		// the value comparison reports. What the held wrapper builds is held, so its instances are not counted as kept alive,
		// and the paths keep alive the same.
		let graph = DifferentialValueGraph(
			name: "retention of what is held",
			feature: Self.holdersPath(initializerBody: "self.init(first: Holder(leafBuilder: Instantiator { Leaf(first: Part(), second: Part()) }), second: Holder(leafBuilder: Instantiator { Leaf(first: Part(), second: Part()) }))"),
			knownRight: Self.holdersPath(initializerBody: "self.init(first: Holder(leafBuilder: Instantiator { let part = Part(); return Leaf(first: part, second: part) }), second: Holder(leafBuilder: Instantiator { let part = Part(); return Leaf(first: part, second: part) }))"),
			probes: [DifferentialValueProbe("Holders()")],
			judgesRetention: true,
		)
		let comparison = try #require(try await DifferentialValueOracle.compare(graphs: [graph], filesToDelete: &filesToDelete)?.first?.result.get())
		#expect(comparison.differences.map(\.description) == [
			"probe `Holders()` at <1> Holders > first > leafBuilder > instantiate() > second:\n  feature:     second: <5> Part\n  known right: second: <4> Part (seen, first at <1> Holders > first > leafBuilder > instantiate() > first)",
			"probe `Holders()` at <1> Holders > first > leafBuilder > instantiate() again > second:\n  feature:     second: <8> Part\n  known right: second: <6> Part (seen, first at <1> Holders > first > leafBuilder > instantiate() again > first)",
			"probe `Holders()` at <1> Holders > second > leafBuilder > instantiate() > second:\n  feature:     second: <12> Part\n  known right: second: <9> Part (seen, first at <1> Holders > second > leafBuilder > instantiate() > first)",
			"probe `Holders()` at <1> Holders > second > leafBuilder > instantiate() again > second:\n  feature:     second: <15> Part\n  known right: second: <11> Part (seen, first at <1> Holders > second > leafBuilder > instantiate() again > first)",
		])
		#expect(comparison.retentionDifferences == [])
		#expect(comparison.retentionJudgedProbes == ["Holders()"])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsNoRetentionDifference_whenOnlyTheKnownRightPathKeepsMoreAlive() async throws {
		// Only what the feature path keeps alive beyond the known-right path's is a difference.
		let comparison = try await Self.retentionComparison(featureGenerated: Self.graphGeneratedCode(), knownRightGenerated: Self.graphGeneratedCode(replacing: Self.builderCapturingB), filesToDelete: &filesToDelete)
		#expect(comparison?.differences == [])
		#expect(comparison?.retentionDifferences == [])
		#expect(comparison?.retentionJudgedProbes == ["Root()"])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_acceptsAPathWrittenDifferently_whenItBuildsTheSameValues() async throws {
		// Builder functions declared in another order, the shared instance bound through other names, an instance
		// built in a closure called at once, a default spelled another way, and the lazily built instance's wrapper
		// declared first. Reading the instance early is a difference: the wrapper's line shows it.
		let featureGenerated = """
		extension Root {
		    convenience init() {
		        let shared = A()
		        let a = shared
		        func __safeDI_bBuilder() -> B {
		            let c = C()
		            return B(a: a, c: c)
		        }
		        let lazyB = LazilyInstantiated<B> { B(a: shared, c: C()) }
		        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
		        let b: B = { B(a: a, c: C()) }()
		        self.init(a: a, b: b, e: shared, title: "def" + "ault", bBuilder: bBuilder, lazyB: lazyB)
		    }
		}
		"""

		let comparison = try await DifferentialValueOracle.compare(
			feature: Self.graphPath(generated: featureGenerated),
			knownRight: Self.graphPath(generated: Self.graphGeneratedCode()),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)

		let comparisonMade = try #require(comparison)
		#expect(comparisonMade.differences.isEmpty, "\(comparisonMade.report)")
		#expect(comparisonMade.featureDescription == """
		probe Root()
		<1> Root
		  a: <2> A
		  b: <3> B
		    a: <2> A (seen)
		    c: <4> C
		  e: <2> A (seen)
		  title: String "default"
		  bBuilder: Instantiator<B>
		    instantiate(): <5> B
		      a: <2> A (seen)
		      c: <6> C
		    instantiate() again: <7> B
		      a: <2> A (seen)
		      c: <8> C
		  lazyB: <9> LazilyInstantiated<B> (instance read last)
		<9>.instance: <10> B
		  a: <2> A (seen)
		  c: <11> C

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_acceptsEqualGraphs_whenTheirDeclarationsAreInDifferentOrdersAndTheirCodeIsGenerated() async throws {
		let root = """
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(a: A, b: B, lazyC: LazilyInstantiated<C>, dBuilder: Instantiator<D>, title: String = "default") {
		        self.a = a
		        self.b = b
		        self.lazyC = lazyC
		        self.dBuilder = dBuilder
		        self.title = title
		    }

		    @Instantiated let a: A
		    @Instantiated let b: B
		    @Instantiated let lazyC: LazilyInstantiated<C>
		    @Instantiated let dBuilder: Instantiator<D>
		    let title: String
		}
		"""
		let a = """
		@Instantiable
		public final class A: Instantiable {
		    public init() {}
		}
		"""
		let b = """
		@Instantiable(generateMock: true)
		public final class B: Instantiable {
		    public init(a: A, renamedA: A?) {
		        self.a = a
		        self.renamedA = renamedA
		    }

		    @Received let a: A
		    @Received(fulfilledByDependencyNamed: "a", ofType: A.self, onlyIfAvailable: true) let renamedA: A?
		}
		"""
		let c = """
		@Instantiable
		public final class C: Instantiable {
		    public init(a: A) {
		        self.a = a
		    }

		    @Received let a: A
		}
		"""
		let d = """
		@Instantiable
		public final class D: Instantiable {
		    public init(a: A, c: C) {
		        self.a = a
		        self.c = c
		    }

		    @Received let a: A
		    @Instantiated let c: C
		}
		"""
		let knownRightFixtureFiles = ["1_Root.swift": root, "2_A.swift": a, "3_B.swift": b, "4_C.swift": c, "5_D.swift": d]
		// The same types in reverse file order, with two of them declared in one file in reverse order.
		let featureFixtureFiles = ["1_DC.swift": d + "\n" + c, "2_B.swift": b, "3_A.swift": a, "4_Root.swift": root]
		let knownRightOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: knownRightFixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		let featureOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: featureFixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		let probes = [DifferentialValueProbe("Root()"), DifferentialValueProbe("B.mock()")]

		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: featureFixtureFiles, generatedFiles: try #require(featureOutput.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: knownRightFixtureFiles, generatedFiles: try #require(knownRightOutput.generatedFiles)),
			probes: probes,
			filesToDelete: &filesToDelete,
		)

		let comparisonMade = try #require(comparison)
		#expect(comparisonMade.differences.isEmpty, "\(comparisonMade.report)")
		#expect(comparisonMade.knownRightDescription == """
		probe Root()
		<1> Root
		  a: <2> A
		  b: <3> B
		    a: <2> A (seen)
		    renamedA: <2> A (seen)
		  lazyC: <4> LazilyInstantiated<C> (instance read last)
		  dBuilder: Instantiator<D>
		    instantiate(): <5> D
		      a: <2> A (seen)
		      c: <6> C
		        a: <2> A (seen)
		    instantiate() again: <7> D
		      a: <2> A (seen)
		      c: <8> C
		        a: <2> A (seen)
		  title: String "default"
		<4>.instance: <9> C
		  a: <2> A (seen)
		probe B.mock()
		<1> B
		  a: <2> A
		  renamedA: <2> A (seen)

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_acceptsAGraphSplitAcrossModules_whenAModuleIsNamedLikeATypeItDeclaresANestedTypeIn() async throws {
		let feature = """
		public final class Feature {
		    public init() {}
		    public struct Settings {
		        public init() {}
		        public let isEnabled = true
		    }
		}
		"""
		let root = """
		public final class Root {
		    public init() {}
		    public let feature = Feature()
		    public let settings = Feature.Settings()
		}
		"""
		let splitPath = DifferentialValuePath(modules: [
			DifferentialValueModule(name: "Feature", fixtureFiles: ["Feature.swift": feature]),
			DifferentialValueModule(name: "App", dependencyModuleNames: ["Feature"], fixtureFiles: ["Root.swift": "import Feature\n" + root]),
		])
		let singlePath = DifferentialValuePath(modules: [
			DifferentialValueModule(name: "App", fixtureFiles: ["Feature.swift": feature, "Root.swift": root]),
		])

		let comparison = try await DifferentialValueOracle.compare(feature: splitPath, knownRight: singlePath, probes: [DifferentialValueProbe("Root()")], filesToDelete: &filesToDelete)

		// Only the leading `Feature.` names the module: `Feature.Feature.Settings` is `Feature.Settings`, as
		// `App.Feature.Settings` is.
		let comparisonMade = try #require(comparison)
		#expect(comparisonMade.differences.isEmpty, "\(comparisonMade.report)")
		#expect(comparisonMade.featureDescription == """
		probe Root()
		<1> Root
		  feature: <2> Feature
		  settings: Feature.Settings
		    isEnabled: Bool true

		""")
	}

	// MARK: Exemptions

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func differences_removeExactlyTheDifferencesEqualToAnExemption_whenAProbeDiffersInSeveralPlaces() async throws {
		let comparison = try await DifferentialValueOracle.compare(
			feature: Self.graphPath(generated: Self.graphGeneratedCode(replacing: ["e: a": "e: nil", "title: \"default\"": "title: \"other\""])),
			knownRight: Self.graphPath(generated: Self.graphGeneratedCode()),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
		let nilDifference = DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "e"], feature: "e: nil", knownRight: "e: <2> A (seen, first at <1> Root > a)")
		let defaultDifference = DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "title"], feature: "title: String \"other\"", knownRight: "title: String \"default\"")

		let comparisonMade = try #require(comparison)
		// The difference after an exempted one is still compared and reported.
		#expect(comparisonMade.differences(exempting: [nilDifference]) == [defaultDifference])
		#expect(comparisonMade.differences(exempting: [defaultDifference]) == [nilDifference])
		#expect(comparisonMade.differences(exempting: [nilDifference, defaultDifference]).isEmpty)
		// An exemption is matched by its content, never by text that appears in the difference's message: one that names
		// an enclosing path, another probe, or only part of a line exempts nothing.
		#expect(comparisonMade.differences(exempting: [DifferentialValueDifference(probe: "Root()", path: ["<1> Root"], feature: "e: nil", knownRight: nilDifference.knownRight)]) == [nilDifference, defaultDifference])
		#expect(comparisonMade.differences(exempting: [DifferentialValueDifference(probe: "Root", path: ["<1> Root", "e"], feature: "e: nil", knownRight: nilDifference.knownRight)]) == [nilDifference, defaultDifference])
		#expect(comparisonMade.differences(exempting: [DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "e"], feature: "nil", knownRight: "<2> A (seen)")]) == [nilDifference, defaultDifference])
	}

	// MARK: Description

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_showsEachStoredPropertyByItsSpelling_whenAFixtureStoresEveryKindOfValue() async throws {
		let fixture = """
		public protocol Shape {}
		public final class Plain: Shape {
		    public init() {}
		}
		public enum Outer {
		    public final class Inner {
		        public init() {}
		    }
		    public struct Value {
		        public let x = 1
		    }
		}
		public struct Box<T> {
		    public let value: T
		}
		public typealias PlainAlias = Plain
		public enum Mode { case fast }
		public enum Payload { case count(Int), pair(Int, String) }
		public struct Point {
		    let x: Int
		    let y: Int
		}
		fileprivate final class Helper {
		    init() {}
		}
		public final class Root {
		    public init(shared: Plain) {
		        plain = shared
		        optionalSome = shared
		        existential = shared
		        aliased = shared
		    }
		    public let plain: Plain
		    public let optionalSome: Plain?
		    public let optionalNone: Plain? = nil
		    public let closure: () -> Void = {}
		    public let sendableClosure: @Sendable () -> Void = {}
		    public let optionalClosure: (() -> Void)? = nil
		    public let tuple: (Int, label: String) = (1, "x")
		    public let existential: any Shape
		    public let nested = Outer.Inner()
		    public let nestedValue = Outer.Value()
		    public let generic = Box(value: 3)
		    public let aliased: PlainAlias
		    public let integer = 3
		    public let flag = false
		    public let text = "default"
		    public let double = 1.5
		    public let enumeration: Mode = .fast
		    public let payload: Payload = .count(2)
		    public let pair: Payload = .pair(1, "a")
		    public let array = [1, 2]
		    public let set: Set<String> = ["b", "a"]
		    public let dictionary = ["k": 1, "j": 2]
		    public let structure = Point(x: 1, y: 2)
		    public let metatype: Any.Type = Outer.Inner.self
		    private let helper = Helper()
		}
		"""

		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": fixture]),
			probes: [DifferentialValueProbe("Root(shared: Plain())")],
			filesToDelete: &filesToDelete,
		)

		// A value's dynamic type is spelled without its module, so a typealias and an existential show what they hold,
		// and a nested type keeps the type that encloses it. A leaf shows its dynamic type and its value; a closure's
		// value is `(Function)`, whatever the closure does. A private type is named apart from its runtime address.
		#expect(description == """
		probe Root(shared: Plain())
		<1> Root
		  plain: <2> Plain
		  optionalSome: <2> Plain (seen)
		  optionalNone: nil
		  closure: () -> () (Function)
		  sendableClosure: @Sendable () -> () (Function)
		  optionalClosure: nil
		  tuple: (Int, label: String)
		    .0: Int 1
		    label: String "x"
		  existential: <2> Plain (seen)
		  nested: <3> Outer.Inner
		  nestedValue: Outer.Value
		    x: Int 1
		  generic: Box<Int>
		    value: Int 3
		  aliased: <2> Plain (seen)
		  integer: Int 3
		  flag: Bool false
		  text: String "default"
		  double: Double 1.5
		  enumeration: Mode.fast
		  payload: Payload.count
		    count: Int 2
		  pair: Payload.pair
		    pair: (Int, String)
		      .0: Int 1
		      .1: String "a"
		  array: Array<Int>
		    0: Int 1
		    1: Int 2
		  set: Set<String>
		    0: String "a"
		    1: String "b"
		  dictionary: Dictionary<String, Int>
		    0: (key: String, value: Int)
		      key: String "j"
		      value: Int 2
		    1: (key: String, value: Int)
		      key: String "k"
		      value: Int 1
		  structure: Point
		    x: Int 1
		    y: Int 2
		  metatype: Outer.Inner
		  helper: <4> (private).Helper

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_traversesEachWrapperByItsKind_whenAFixtureStoresEveryWrapper() async throws {
		let fixture = """
		public final class Root {
		    public init(
		        bBuilder: Instantiator<B>,
		        sendableBBuilder: SendableInstantiator<B>,
		        fBuilder: Instantiator<F>,
		        sendableFBuilder: SendableInstantiator<F>,
		        anyBBuilder: ErasedInstantiator<(), B>,
		        sendableAnyBBuilder: SendableErasedInstantiator<(), B>,
		        lazyB: LazilyInstantiated<B>,
		        sendableLazyB: SendableLazilyInstantiated<B>,
		        lazyBAgain: LazilyInstantiated<B>,
		        bBuilderAgain: Instantiator<B>
		    ) {
		        self.bBuilder = bBuilder
		        self.sendableBBuilder = sendableBBuilder
		        self.fBuilder = fBuilder
		        self.sendableFBuilder = sendableFBuilder
		        self.anyBBuilder = anyBBuilder
		        self.sendableAnyBBuilder = sendableAnyBBuilder
		        self.lazyB = lazyB
		        self.sendableLazyB = sendableLazyB
		        self.lazyBAgain = lazyBAgain
		        self.bBuilderAgain = bBuilderAgain
		    }
		    public let bBuilder: Instantiator<B>
		    public let sendableBBuilder: SendableInstantiator<B>
		    public let fBuilder: Instantiator<F>
		    public let sendableFBuilder: SendableInstantiator<F>
		    public let anyBBuilder: ErasedInstantiator<(), B>
		    public let sendableAnyBBuilder: SendableErasedInstantiator<(), B>
		    public let lazyB: LazilyInstantiated<B>
		    public let sendableLazyB: SendableLazilyInstantiated<B>
		    public let lazyBAgain: LazilyInstantiated<B>
		    public let bBuilderAgain: Instantiator<B>
		}
		public final class A: Sendable {
		    public init() {}
		}
		public final class B: Instantiable, Sendable {
		    public init(a: A) {
		        self.a = a
		    }
		    public let a: A
		}
		public final class F: Instantiable {
		    public typealias ForwardedProperties = Character
		    public init(name: Character) {
		        self.name = name
		    }
		    public let name: Character
		}
		extension Root {
		    static func make() -> Root {
		        let a = A()
		        let bBuilder = Instantiator { B(a: a) }
		        let lazyB = LazilyInstantiated { B(a: a) }
		        return Root(
		            bBuilder: bBuilder,
		            sendableBBuilder: SendableInstantiator { B(a: a) },
		            fBuilder: Instantiator { F(name: $0) },
		            sendableFBuilder: SendableInstantiator { F(name: $0) },
		            anyBBuilder: ErasedInstantiator { B(a: a) },
		            sendableAnyBBuilder: SendableErasedInstantiator { B(a: a) },
		            lazyB: lazyB,
		            sendableLazyB: SendableLazilyInstantiated { B(a: a) },
		            lazyBAgain: lazyB,
		            bBuilderAgain: bBuilder
		        )
		    }
		}
		"""

		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": fixture]),
			probes: [DifferentialValueProbe("Root.make()")],
			filesToDelete: &filesToDelete,
		)

		// `F` spells its `ForwardedProperties` itself and marks no property `@Forwarded`, and no sample is written for a
		// `Character`. An instantiator is a class, so an instantiator two properties share is numbered once, and called once per visit,
		// twice. A lazily instantiated wrapper is compared by its instance: each meeting of it, the second meeting
		// of a shared one included, takes a number of its own and reads its instance after the rest, which the instance's
		// identity numbers.
		#expect(description == """
		probe Root.make()
		<1> Root
		  bBuilder: Instantiator<B>
		    instantiate(): <2> B
		      a: <3> A
		    instantiate() again: <4> B
		      a: <3> A (seen)
		  sendableBBuilder: SendableInstantiator<B>
		    instantiate(): <5> B
		      a: <3> A (seen)
		    instantiate() again: <6> B
		      a: <3> A (seen)
		  fBuilder: Instantiator<F> (not traversed: forwarded arguments)
		  sendableFBuilder: SendableInstantiator<F> (not traversed: forwarded arguments)
		  anyBBuilder: ErasedInstantiator<(), B>
		    instantiate(): <7> B
		      a: <3> A (seen)
		    instantiate() again: <8> B
		      a: <3> A (seen)
		  sendableAnyBBuilder: SendableErasedInstantiator<(), B>
		    instantiate(): <9> B
		      a: <3> A (seen)
		    instantiate() again: <10> B
		      a: <3> A (seen)
		  lazyB: <11> LazilyInstantiated<B> (instance read last)
		  sendableLazyB: <12> SendableLazilyInstantiated<B> (instance read last)
		  lazyBAgain: <13> LazilyInstantiated<B> (instance read last)
		  bBuilderAgain: Instantiator<B>
		    instantiate(): <14> B
		      a: <3> A (seen)
		    instantiate() again: <15> B
		      a: <3> A (seen)
		<11>.instance: <16> B
		  a: <3> A (seen)
		<12>.instance: <17> B
		  a: <3> A (seen)
		<13>.instance: <16> B (seen)

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsTwoSamplesOfOneTypeThatChangePlaces_whenTheSamplesHaveNames() async throws {
		let path = DifferentialValuePath(fixtureFiles: ["Fixture.swift": """
		public final class Leaf {
		    public init() {}
		}
		public final class Pair {
		    public init(first: Leaf, second: Leaf) {
		        self.first = first
		        self.second = second
		    }
		    public let first: Leaf
		    public let second: Leaf
		}
		"""])
		func pair(_ first: String, _ second: String) -> String {
			"Pair(first: differentialValueSample(Leaf(), named: \"\(first)\"), second: differentialValueSample(Leaf(), named: \"\(second)\"))"
		}
		let comparison = try await DifferentialValueOracle.compare(
			feature: path,
			knownRight: path,
			probes: [DifferentialValueProbe(name: "pair", expression: pair("b", "a"), knownRightExpression: pair("a", "b"))],
			filesToDelete: &filesToDelete,
		)
		let differences = try #require(comparison).differences
		#expect(differences == [
			DifferentialValueDifference(probe: "pair", path: ["<1> Pair", "first"], feature: "first: <2> Leaf (sample b)", knownRight: "first: <2> Leaf (sample a)"),
			DifferentialValueDifference(probe: "pair", path: ["<1> Pair", "second"], feature: "second: <3> Leaf (sample a)", knownRight: "second: <3> Leaf (sample b)"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsWhatABuilderWasHanded_whereTwoPathsCallBuildersOfDifferentPlaces() async throws {
		let comparison = try await DifferentialValueOracle.compare(
			feature: Self.screenThatCallsABuilder,
			knownRight: Self.screenThatCallsABuilder,
			probes: [DifferentialValueProbe(name: "screen", expression: Self.screen(callingBuilderAt: "first", lamp: "nil"), knownRightExpression: Self.screen(callingBuilderAt: "second", lamp: "Lamp()"))],
			filesToDelete: &filesToDelete,
		)
		#expect(try #require(comparison).differences == [
			DifferentialValueDifference(probe: "screen", path: ["<1> Screen", "leaf"], feature: "leaf: <2> Leaf (sample first)", knownRight: "leaf: <2> Leaf (sample second)"),
			DifferentialValueDifference(probe: "screen", path: ["<1> Screen", "leaf", "handed0", "lamp"], feature: "lamp: nil", knownRight: "lamp: <3> Lamp"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsThePlaceAlone_whereBuildersOfDifferentPlacesAreHandedEqualValues() async throws {
		let comparison = try await DifferentialValueOracle.compare(
			feature: Self.screenThatCallsABuilder,
			knownRight: Self.screenThatCallsABuilder,
			probes: [DifferentialValueProbe(name: "screen", expression: Self.screen(callingBuilderAt: "first", lamp: "Lamp()"), knownRightExpression: Self.screen(callingBuilderAt: "second", lamp: "Lamp()"))],
			filesToDelete: &filesToDelete,
		)
		#expect(try #require(comparison).differences == [
			DifferentialValueDifference(probe: "screen", path: ["<1> Screen", "leaf"], feature: "leaf: <2> Leaf (sample first)", knownRight: "leaf: <2> Leaf (sample second)"),
		])
	}

	/// A screen that calls a builder with a value that holds `lamp`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let screenThatCallsABuilder = DifferentialValuePath(fixtureFiles: ["Fixture.swift": """
	public final class Lamp {
	    public init() {}
	}
	public final class Leaf {
	    public init() {}
	}
	public struct Values {
	    public let lamp: Lamp?
	}
	public final class Screen {
	    public init(lamp: Lamp?, leafBuilder: (Values) -> Leaf) {
	        leaf = leafBuilder(Values(lamp: lamp))
	    }
	    public let leaf: Leaf
	}
	"""])

	private static func screen(callingBuilderAt place: String, lamp: String) -> String {
		"Screen(lamp: \(lamp), leafBuilder: { differentialValue(differentialValueSample(Leaf(), named: \"\(place)\"), handed: [$0]) })"
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_showsASampleStructuresIdentityAlone_whenTheSampleIsNotToShowWhatItHolds() async throws {
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": """
			public final class Identity: Instantiable {
			    public init() {}
			}
			public struct Screen {
			    public init(builder: Instantiator<Identity>) {
			        self.builder = builder
			    }
			    let differentialValueIdentity = Identity()
			    public let builder: Instantiator<Identity>
			}
			"""]),
			probes: [
				DifferentialValueProbe(name: "closed", expression: "differentialValueSample(Screen(builder: Instantiator { differentialValueUnreachableSample() }), named: \"screen\")"),
				DifferentialValueProbe(name: "open", expression: "differentialValueSample(Screen(builder: Instantiator { Identity() }), named: \"screen\", showingWhatItHolds: true)"),
			],
			filesToDelete: &filesToDelete,
		)
		#expect(description == """
		probe closed
		Screen
		  differentialValueIdentity: <1> Identity (sample screen)
		probe open
		Screen
		  differentialValueIdentity: <1> Identity (sample screen)
		  builder: Instantiator<Identity>
		    instantiate(): <2> Identity
		    instantiate() again: <3> Identity

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_tellsClosuresApart_whenTheyAreOrCallSamples() async throws {
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": """
			public struct Row {
			    public let tap: () -> Void
			    public let sendableTap: @Sendable () -> Void
			    public let sameTap: (() -> Void)?
			    public let ownTap: () -> Void
			    public let title: () -> String

			    public static func make(tap: @escaping () -> Void, sendableTap: @escaping @Sendable () -> Void) -> Row {
			        Row(tap: tap, sendableTap: sendableTap, sameTap: { tap() }, ownTap: {}, title: { "title" })
			    }
			}
			"""]),
			probes: [DifferentialValueProbe("Row.make(tap: differentialValueAction(named: \"tap\"), sendableTap: differentialValueAction())")],
			filesToDelete: &filesToDelete,
		)

		#expect(description == """
		probe Row.make(tap: differentialValueAction(named: "tap"), sendableTap: differentialValueAction())
		Row
		  tap: () -> () <1> (sample tap)
		  sendableTap: @Sendable () -> () <2> (sample)
		  sameTap: () -> () <1> (seen)
		  ownTap: () -> () (Function)
		  title: () -> String (Function)

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_callsInstantiatorWithForwardedPropertiesWithAFreshSampleShownWithoutWhatItHolds_whenTheGraphRegistersASample() async throws {
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": Self.forwardingFixture(childSession: "$0")]),
			probes: [DifferentialValueProbe("Root.make()")],
			samples: Self.sessionSamples,
			filesToDelete: &filesToDelete,
		)

		// Each call takes a sample of its own, which the instance it builds and the child beneath it hold.
		#expect(description == """
		probe Root.make()
		<1> Root
		  fBuilder: Instantiator<F>
		    instantiate(sample): <2> F
		      session: <3> Session (sample)
		      child: <4> Child
		        session: <3> Session (seen)
		    instantiate(sample) again: <5> F
		      session: <6> Session (sample)
		      child: <7> Child
		        session: <6> Session (seen)
		  sendableFBuilder: SendableInstantiator<F>
		    instantiate(sample): <8> F
		      session: <9> Session (sample)
		      child: <10> Child
		        session: <9> Session (seen)
		    instantiate(sample) again: <11> F
		      session: <12> Session (sample)
		      child: <13> Child
		        session: <12> Session (seen)

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsAnotherInstanceBeneathInstantiatorWithForwardedProperties_whenFeatureHandsChildAnotherValueThanTheForwardedOne() async throws {
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: ["Fixture.swift": Self.forwardingFixture(childSession: "Session(name: \"other\")")]),
			knownRight: DifferentialValuePath(fixtureFiles: ["Fixture.swift": Self.forwardingFixture(childSession: "$0")]),
			probes: [DifferentialValueProbe("Root.make()")],
			samples: Self.sessionSamples,
			filesToDelete: &filesToDelete,
		)

		#expect(try #require(comparison).differences == [
			DifferentialValueDifference(probe: "Root.make()", path: ["<1> Root", "fBuilder", "instantiate(sample)", "child", "session"], feature: "session: <5> Session", knownRight: "session: <3> Session (seen, first at <1> Root > fBuilder > instantiate(sample) > session)"),
			DifferentialValueDifference(probe: "Root.make()", path: ["<1> Root", "fBuilder", "instantiate(sample) again", "child", "session"], feature: "session: <9> Session", knownRight: "session: <6> Session (seen, first at <1> Root > fBuilder > instantiate(sample) again > session)"),
			DifferentialValueDifference(probe: "Root.make()", path: ["<1> Root", "sendableFBuilder", "instantiate(sample)", "child", "session"], feature: "session: <13> Session", knownRight: "session: <9> Session (seen, first at <1> Root > sendableFBuilder > instantiate(sample) > session)"),
			DifferentialValueDifference(probe: "Root.make()", path: ["<1> Root", "sendableFBuilder", "instantiate(sample) again", "child", "session"], feature: "session: <17> Session", knownRight: "session: <12> Session (seen, first at <1> Root > sendableFBuilder > instantiate(sample) again > session)"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsTheSecondOpening_whenFeatureHandsItTheFirstOpeningsNumber() async throws {
		func path(count: String) -> DifferentialValuePath {
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": """
			public final class Screen: Instantiable {
			    public typealias ForwardedProperties = Int
			    public init(count: Int) {
			        self.count = count
			    }
			    public let count: Int
			}
			public final class Root {
			    public init(screenBuilder: Instantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }
			    public let screenBuilder: Instantiator<Screen>
			}
			extension Root {
			    static func make() -> Root {
			        var firstCount: Int?
			        return Root(screenBuilder: Instantiator { count in
			            firstCount = firstCount ?? count
			            return Screen(count: \(count))
			        })
			    }
			}
			"""])
		}
		let comparison = try await DifferentialValueOracle.compare(
			feature: path(count: "firstCount ?? count"),
			knownRight: path(count: "count"),
			probes: [DifferentialValueProbe("Root.make()")],
			samples: [DifferentialValueSample(type: "Screen.ForwardedProperties", expression: "differentialValueOpeningNumber()")],
			filesToDelete: &filesToDelete,
		)

		let differences = try #require(comparison).differences
		#expect(differences == [
			DifferentialValueDifference(probe: "Root.make()", path: ["<1> Root", "screenBuilder", "instantiate(sample) again", "count"], feature: "count: <3> Int (seen, first at <1> Root > screenBuilder > instantiate(sample) > count)", knownRight: "count: <5> Int (sample)"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_marksTheInstanceAndNotItsWrapper_whenAStampedFixturesLazilyInstantiatedInstanceWasReadBeforeTheProbesValueWasBuilt() async throws {
		let fixture = """
		\(Self.stampCounter)
		public final class B {
		    public init() {}
		    \(Self.stampProperty)
		}
		public final class Root {
		    public init(untouched: LazilyInstantiated<B>, readEarly: LazilyInstantiated<B>) {
		        self.untouched = untouched
		        self.readEarly = readEarly
		    }
		    public let untouched: LazilyInstantiated<B>
		    public let readEarly: LazilyInstantiated<B>
		    \(Self.stampProperty)
		}
		extension Root {
		    static func make() -> Root {
		        let readEarly = LazilyInstantiated { B() }
		        _ = readEarly.instance
		        return Root(untouched: LazilyInstantiated { B() }, readEarly: readEarly)
		    }
		}
		"""

		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": fixture]),
			probes: [DifferentialValueProbe("Root.make()")],
			filesToDelete: &filesToDelete,
		)

		// The early read's instance is built before `Root`, and its stamp says so. The wrapper's state is not written in a
		// stamped probe, where a read by the probe's own instantiator calls would set it too, so one early read is one mark.
		#expect(description == """
		probe Root.make()
		<1> Root
		  untouched: <2> LazilyInstantiated<B> (instance read last)
		  readEarly: <3> LazilyInstantiated<B> (instance read last)
		<2>.instance: <4> B
		<3>.instance: <5> B (built before the probe's value)
		creation order: <5> <1> <4>

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_marksAnInstanceBuiltBeforeTheProbesValue_whenAnInstantiatorTheProbeCallsReadsItFirst_inEitherDeclarationOrder() async throws {
		let makers = """
		extension RootBuilderFirst {
		    static func lazy() -> RootBuilderFirst {
		        let lazyX = LazilyInstantiated { X() }
		        return RootBuilderFirst(cBuilder: Instantiator { C(x: lazyX.instance) }, lazyX: lazyX)
		    }
		    static func readDuringConstruction() -> RootBuilderFirst {
		        let lazyX = LazilyInstantiated { X() }
		        _ = lazyX.instance
		        return RootBuilderFirst(cBuilder: Instantiator { C(x: lazyX.instance) }, lazyX: lazyX)
		    }
		    static func capturedPreBuilt() -> RootBuilderFirst {
		        let made = X()
		        let lazyX = LazilyInstantiated { made }
		        return RootBuilderFirst(cBuilder: Instantiator { C(x: lazyX.instance) }, lazyX: lazyX)
		    }
		}
		extension RootLazyFirst {
		    static func lazy() -> RootLazyFirst {
		        let lazyX = LazilyInstantiated { X() }
		        return RootLazyFirst(lazyX: lazyX, cBuilder: Instantiator { C(x: lazyX.instance) })
		    }
		    static func readDuringConstruction() -> RootLazyFirst {
		        let lazyX = LazilyInstantiated { X() }
		        _ = lazyX.instance
		        return RootLazyFirst(lazyX: lazyX, cBuilder: Instantiator { C(x: lazyX.instance) })
		    }
		    static func capturedPreBuilt() -> RootLazyFirst {
		        let made = X()
		        let lazyX = LazilyInstantiated { made }
		        return RootLazyFirst(lazyX: lazyX, cBuilder: Instantiator { C(x: lazyX.instance) })
		    }
		}
		"""

		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": Self.lazyInstanceReadByBuilderFixture, "Makers.swift": makers]),
			probes: ["RootBuilderFirst", "RootLazyFirst"].flatMap { root in
				["lazy", "readDuringConstruction", "capturedPreBuilt"].map { DifferentialValueProbe("\(root).\($0)()") }
			},
			filesToDelete: &filesToDelete,
		)

		// The probe's call of `cBuilder` builds `C`, which reads the instance: lazily, after the probe's value was built;
		// otherwise, before. The instance is marked where it is read last, whichever line saw it first.
		#expect(description == """
		probe RootBuilderFirst.lazy()
		<1> RootBuilderFirst
		  cBuilder: Instantiator<C>
		    instantiate(): <2> C
		      x: <3> X
		    instantiate() again: <4> C
		      x: <3> X (seen)
		  lazyX: <5> LazilyInstantiated<X> (instance read last)
		<5>.instance: <3> X (seen)
		creation order: <1> <3> <2> <4>
		probe RootBuilderFirst.readDuringConstruction()
		<1> RootBuilderFirst
		  cBuilder: Instantiator<C>
		    instantiate(): <2> C
		      x: <3> X
		    instantiate() again: <4> C
		      x: <3> X (seen)
		  lazyX: <5> LazilyInstantiated<X> (instance read last)
		<5>.instance: <3> X (built before the probe's value) (seen)
		creation order: <3> <1> <2> <4>
		probe RootBuilderFirst.capturedPreBuilt()
		<1> RootBuilderFirst
		  cBuilder: Instantiator<C>
		    instantiate(): <2> C
		      x: <3> X
		    instantiate() again: <4> C
		      x: <3> X (seen)
		  lazyX: <5> LazilyInstantiated<X> (instance read last)
		<5>.instance: <3> X (built before the probe's value) (seen)
		creation order: <3> <1> <2> <4>
		probe RootLazyFirst.lazy()
		<1> RootLazyFirst
		  lazyX: <2> LazilyInstantiated<X> (instance read last)
		  cBuilder: Instantiator<C>
		    instantiate(): <3> C
		      x: <4> X
		    instantiate() again: <5> C
		      x: <4> X (seen)
		<2>.instance: <4> X (seen)
		creation order: <1> <4> <3> <5>
		probe RootLazyFirst.readDuringConstruction()
		<1> RootLazyFirst
		  lazyX: <2> LazilyInstantiated<X> (instance read last)
		  cBuilder: Instantiator<C>
		    instantiate(): <3> C
		      x: <4> X
		    instantiate() again: <5> C
		      x: <4> X (seen)
		<2>.instance: <4> X (built before the probe's value) (seen)
		creation order: <4> <1> <3> <5>
		probe RootLazyFirst.capturedPreBuilt()
		<1> RootLazyFirst
		  lazyX: <2> LazilyInstantiated<X> (instance read last)
		  cBuilder: Instantiator<C>
		    instantiate(): <3> C
		      x: <4> X
		    instantiate() again: <5> C
		      x: <4> X (seen)
		<2>.instance: <4> X (built before the probe's value) (seen)
		creation order: <4> <1> <3> <5>

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_leavesALazilyBuiltInstanceUnmarked_whenTheProbesValueAlsoHoldsIt() async throws {
		// A mock builds the instance of a lazily instantiated wrapper up front when the mocked type itself takes it by
		// value: a path that holds the instance differs from one that does not by its identity, not by a mark.
		let fixture = """
		\(Self.stampCounter)
		public final class X {
		    public init() {}
		    \(Self.stampProperty)
		}
		public final class Root {
		    public init(x: X, lazyX: LazilyInstantiated<X>) {
		        self.x = x
		        self.lazyX = lazyX
		    }
		    public let x: X
		    public let lazyX: LazilyInstantiated<X>
		    \(Self.stampProperty)
		}
		extension Root {
		    static func make() -> Root {
		        let lazyX = LazilyInstantiated { X() }
		        return Root(x: lazyX.instance, lazyX: lazyX)
		    }
		}
		"""

		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": fixture]),
			probes: [DifferentialValueProbe("Root.make()")],
			filesToDelete: &filesToDelete,
		)

		#expect(description == """
		probe Root.make()
		<1> Root
		  x: <2> X
		  lazyX: <3> LazilyInstantiated<X> (instance read last)
		<3>.instance: <2> X (seen)
		creation order: <2> <1>

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_leavesAConstantOfTheProbesValueUnmarked_whenAnInstantiatorDeclaredBeforeItShowsItFirst() async throws {
		// Generated code builds a root's constants before the root, so `a`'s stamp is below the root's, and the probe's
		// call of `bBuilder` shows it before the root's own property does.
		let fixture = """
		\(Self.stampCounter)
		public final class A {
		    public init() {}
		    \(Self.stampProperty)
		}
		public final class B: Instantiable {
		    public init(a: A) {
		        self.a = a
		    }
		    public let a: A
		    \(Self.stampProperty)
		}
		public final class Root {
		    public init(bBuilder: Instantiator<B>, a: A) {
		        self.bBuilder = bBuilder
		        self.a = a
		    }
		    public let bBuilder: Instantiator<B>
		    public let a: A
		    \(Self.stampProperty)
		}
		extension Root {
		    static func make() -> Root {
		        let a = A()
		        return Root(bBuilder: Instantiator { B(a: a) }, a: a)
		    }
		}
		"""

		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": fixture]),
			probes: [DifferentialValueProbe("Root.make()")],
			filesToDelete: &filesToDelete,
		)

		#expect(description == """
		probe Root.make()
		<1> Root
		  bBuilder: Instantiator<B>
		    instantiate(): <2> B
		      a: <3> A
		    instantiate() again: <4> B
		      a: <3> A (seen)
		  a: <3> A (seen)
		creation order: <3> <1> <2> <4>

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_marksALazilyBuiltInstanceBuiltBeforeTheProbesValue_whateverTheWrapperAndWhetherItIsOptional() async throws {
		let fixture = """
		\(Self.stampCounter)
		public final class B: Sendable {
		    public init() {}
		    \(Self.stampProperty)
		}
		public final class Root {
		    public init(
		        lazyB: LazilyInstantiated<B>,
		        optionalLazyB: LazilyInstantiated<B>?,
		        sendableLazyB: SendableLazilyInstantiated<B>,
		        optionalSendableLazyB: SendableLazilyInstantiated<B>?,
		        sendableReadEarly: SendableLazilyInstantiated<B>
		    ) {
		        self.lazyB = lazyB
		        self.optionalLazyB = optionalLazyB
		        self.sendableLazyB = sendableLazyB
		        self.optionalSendableLazyB = optionalSendableLazyB
		        self.sendableReadEarly = sendableReadEarly
		    }
		    public let lazyB: LazilyInstantiated<B>
		    public let optionalLazyB: LazilyInstantiated<B>?
		    public let sendableLazyB: SendableLazilyInstantiated<B>
		    public let optionalSendableLazyB: SendableLazilyInstantiated<B>?
		    public let sendableReadEarly: SendableLazilyInstantiated<B>
		    \(Self.stampProperty)
		}
		extension Root {
		    static func make() -> Root {
		        let made = B()
		        let madeForOptional = B()
		        let madeForSendable = B()
		        let madeForOptionalSendable = B()
		        let sendableReadEarly = SendableLazilyInstantiated { B() }
		        _ = sendableReadEarly.instance
		        return Root(
		            lazyB: LazilyInstantiated { made },
		            optionalLazyB: LazilyInstantiated { madeForOptional },
		            sendableLazyB: SendableLazilyInstantiated { madeForSendable },
		            optionalSendableLazyB: SendableLazilyInstantiated { madeForOptionalSendable },
		            sendableReadEarly: sendableReadEarly
		        )
		    }
		}
		"""

		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": fixture]),
			probes: [DifferentialValueProbe("Root.make()")],
			filesToDelete: &filesToDelete,
		)

		// Each instance is built before `Root`, the probe's value, which holds none of them. A `SendableLazilyInstantiated`
		// hides whether it was read, and its instance read early is marked as a captured one is.
		#expect(description == """
		probe Root.make()
		<1> Root
		  lazyB: <2> LazilyInstantiated<B> (instance read last)
		  optionalLazyB: <3> LazilyInstantiated<B> (instance read last)
		  sendableLazyB: <4> SendableLazilyInstantiated<B> (instance read last)
		  optionalSendableLazyB: <5> SendableLazilyInstantiated<B> (instance read last)
		  sendableReadEarly: <6> SendableLazilyInstantiated<B> (instance read last)
		<2>.instance: <7> B (built before the probe's value)
		<3>.instance: <8> B (built before the probe's value)
		<4>.instance: <9> B (built before the probe's value)
		<5>.instance: <10> B (built before the probe's value)
		<6>.instance: <11> B (built before the probe's value)
		creation order: <7> <8> <9> <10> <11> <1>

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_leavesALazilyBuiltInstanceUnmarked_whenItsOwnDependenciesAreBuiltInsideItsWrappersClosure() async throws {
		let fixture = """
		\(Self.stampCounter)
		public final class A {
		    public init() {}
		    \(Self.stampProperty)
		}
		public final class B {
		    public init(a: A) {
		        self.a = a
		    }
		    public let a: A
		    \(Self.stampProperty)
		}
		public final class Root {
		    public init(lazyB: LazilyInstantiated<B>) {
		        self.lazyB = lazyB
		    }
		    public let lazyB: LazilyInstantiated<B>
		    \(Self.stampProperty)
		}
		extension Root {
		    static func make() -> Root {
		        Root(lazyB: LazilyInstantiated { B(a: A()) })
		    }
		}
		"""

		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": fixture]),
			probes: [DifferentialValueProbe("Root.make()")],
			filesToDelete: &filesToDelete,
		)

		// The read builds `A` and then `B`, each stamped after `Root`, the probe's value.
		#expect(description == """
		probe Root.make()
		<1> Root
		  lazyB: <2> LazilyInstantiated<B> (instance read last)
		<2>.instance: <3> B
		  a: <4> A
		creation order: <1> <4> <3>

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_leavesALazilyBuiltInstanceUnmarked_whenItsWrapperIsBuiltByAnInstantiatorTheProbeCalls() async throws {
		let fixture = """
		\(Self.stampCounter)
		public final class B {
		    public init() {}
		    \(Self.stampProperty)
		}
		public final class C: Instantiable {
		    public init(lazyB: LazilyInstantiated<B>) {
		        self.lazyB = lazyB
		    }
		    public let lazyB: LazilyInstantiated<B>
		    \(Self.stampProperty)
		}
		public final class Root {
		    public init(cBuilder: Instantiator<C>) {
		        self.cBuilder = cBuilder
		    }
		    public let cBuilder: Instantiator<C>
		    \(Self.stampProperty)
		}
		extension Root {
		    static func make() -> Root {
		        Root(cBuilder: Instantiator { C(lazyB: LazilyInstantiated { B() }) })
		    }
		}
		"""

		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": fixture]),
			probes: [DifferentialValueProbe("Root.make()")],
			filesToDelete: &filesToDelete,
		)

		// Each `C`, and its wrapper, is built while the probe is described, and each `B` after it, when it is read.
		#expect(description == """
		probe Root.make()
		<1> Root
		  cBuilder: Instantiator<C>
		    instantiate(): <2> C
		      lazyB: <3> LazilyInstantiated<B> (instance read last)
		    instantiate() again: <4> C
		      lazyB: <5> LazilyInstantiated<B> (instance read last)
		<3>.instance: <6> B
		<5>.instance: <7> B
		creation order: <1> <2> <4> <6> <7>

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_callsAnInstantiatorUntilItsTypeAndPropertyAreBeingCalledTwiceOnThePath_whenInstantiatorsFormACycle() async throws {
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": Self.cycleFixture]),
			probes: [DifferentialValueProbe("T1.make()")],
			filesToDelete: &filesToDelete,
		)

		// Each call creates a new `T1` with a new `t2Builder`, so identity never repeats: the path does. The cycle is
		// unrolled once, and beneath a second call each instantiator is called once.
		#expect(description == """
		probe T1.make()
		<1> T1
		  t2Builder: Instantiator<T2>
		    instantiate(): <2> T2
		      t1Builder: Instantiator<T1>
		        instantiate(): <3> T1
		          t2Builder: Instantiator<T2>
		            instantiate(): <4> T2
		              t1Builder: Instantiator<T1>
		                instantiate(): <5> T1
		                  t2Builder: Instantiator<T2> (not called: T1.t2Builder is being called twice on this path)
		                instantiate() again: <6> T1
		                  t2Builder: Instantiator<T2> (not called: T1.t2Builder is being called twice on this path)
		            instantiate() again: <7> T2
		              t1Builder: Instantiator<T1>
		                instantiate(): <8> T1
		                  t2Builder: Instantiator<T2> (not called: T1.t2Builder is being called twice on this path)
		        instantiate() again: <9> T1
		          t2Builder: Instantiator<T2>
		            instantiate(): <10> T2
		              t1Builder: Instantiator<T1>
		                instantiate(): <11> T1
		                  t2Builder: Instantiator<T2> (not called: T1.t2Builder is being called twice on this path)
		    instantiate() again: <12> T2
		      t1Builder: Instantiator<T1>
		        instantiate(): <13> T1
		          t2Builder: Instantiator<T2>
		            instantiate(): <14> T2
		              t1Builder: Instantiator<T1>
		                instantiate(): <15> T1
		                  t2Builder: Instantiator<T2> (not called: T1.t2Builder is being called twice on this path)

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_namesAnotherModulesTypeWithoutItsModule_whenAPathSpansModules() async throws {
		let path = DifferentialValuePath(modules: [
			DifferentialValueModule(
				name: "Core",
				fixtureFiles: ["Thing.swift": "public final class Thing {\n    public init() {}\n}\n"],
			),
			DifferentialValueModule(
				name: "Extensions",
				dependencyModuleNames: ["Core"],
				fixtureFiles: ["Inner.swift": "import Core\nextension Thing {\n    public struct Inner {\n        public init() {}\n        public struct Deeper {\n            public init() {}\n        }\n    }\n}\n"],
			),
			DifferentialValueModule(
				name: "App",
				dependencyModuleNames: ["Core", "Extensions"],
				fixtureFiles: ["Root.swift": """
				import Core
				import Extensions
				extension Thing.Inner {
				    public struct Further {
				        public init() {}
				    }
				}
				public final class Root {
				    public init() {}
				    public let thing = Thing()
				    public let things: [Thing] = []
				    public let inner = Thing.Inner()
				    public let deeper = Thing.Inner.Deeper()
				    public let further = Thing.Inner.Further()
				    public let inners: [Thing.Inner] = []
				}
				"""],
			),
		])

		let description = try await DifferentialValueOracle.describe(path, probes: [DifferentialValueProbe("Root()")], filesToDelete: &filesToDelete)

		// A type is named without its module, and without the extensions of the path's modules it is declared in
		// (`(extension in App):(extension in Extensions):Core.Thing.Inner.Further`), so that a graph split across
		// modules compares against the same graph in one module. Two types of one name in two modules of a path
		// therefore print alike.
		#expect(description == """
		probe Root()
		<1> Root
		  thing: <2> Thing
		  things: Array<Thing>
		  inner: Thing.Inner
		  deeper: Thing.Inner.Deeper
		  further: Thing.Inner.Further
		  inners: Array<Thing.Inner>

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_acceptsAGraphSplitAcrossModules_whenATypeNamesACompositionOfTheModulesProtocols() async throws {
		// The runtime lists a composition's protocols by the modules that declare them, so each of six orders of modules names
		// the types below otherwise than one module does.
		let names = ["Amber", "Birch", "Cedar"]
		func protocolDeclaration(_ name: String) -> String {
			"public protocol \(name) {}\n"
		}
		let root = """
		public struct Everything: Amber, Birch, Cedar {}
		public final class Root {
		    public init() {}
		    public let builder = ErasedInstantiator<(), any Amber & Birch & Cedar> { Everything() }
		    public let pairs: [String: [any Cedar & Amber]] = [:]
		}

		"""
		let knownRight = DifferentialValuePath(modules: [DifferentialValueModule(
			name: "Everywhere",
			fixtureFiles: ["Everything.swift": "import SafeDI\n" + names.map(protocolDeclaration).joined() + root],
		)])
		for order in [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]] {
			let modules = zip(order, ["First", "Second", "Third"]).map { position, module in
				DifferentialValueModule(name: module, fixtureFiles: ["Protocol.swift": protocolDeclaration(names[position])])
			}
			let split = DifferentialValuePath(modules: modules + [DifferentialValueModule(
				name: "App",
				dependencyModuleNames: modules.map(\.name),
				fixtureFiles: ["Root.swift": "import First\nimport SafeDI\nimport Second\nimport Third\n" + root],
			)])
			let comparison = try #require(try await DifferentialValueOracle.compare(feature: split, knownRight: knownRight, probes: [DifferentialValueProbe("Root()")], filesToDelete: &filesToDelete))
			#expect(comparison.differences == [], "\(order)")
		}
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_keepsTheExtensionATypeIsDeclaredIn_whenItsModuleIsNotOneOfThePaths() async throws {
		let fixture = """
		import Foundation
		public final class Holder {
		    public init() {}
		    public let encodingType: Any.Type = String.Encoding.self
		}
		"""

		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": fixture]),
			probes: [DifferentialValueProbe("Holder()")],
			filesToDelete: &filesToDelete,
		)

		// Foundation declares `String.Encoding` in an extension of `String`, which swift-foundation, the Foundation of
		// Linux, declares in `FoundationEssentials`. The runtime spells it `(extension in Foundation):Swift.String.Encoding`.
		#if canImport(Darwin)
			let extensionModuleName = "Foundation"
		#else
			let extensionModuleName = "FoundationEssentials"
		#endif
		#expect(description == """
		probe Holder()
		<1> Holder
		  encodingType: (extension in \(extensionModuleName)):String.Encoding

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_listsTheValuesOfASetInTheOrderOfTheirDescriptions_andLeavesInstancesOfASetOrDictionaryUncompared() async throws {
		let fixture = """
		public final class Node: Hashable {
		    public init(value: Int) {
		        self.value = value
		    }
		    public let value: Int
		    public static func == (lhs: Node, rhs: Node) -> Bool {
		        lhs === rhs
		    }
		    public func hash(into hasher: inout Hasher) {
		        hasher.combine(ObjectIdentifier(self))
		    }
		}
		public final class Holder {
		    public init() {}
		    public let nodes = Set([6, 3, 1, 5, 2, 4].map { Node(value: $0) })
		    public let valuesByNode = [Node(value: 1): 1, Node(value: 2): 2]
		    public let nested: Set<Set<Int>> = [[5], [2, 3], [4, 1]]
		}
		"""

		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": fixture]),
			probes: [DifferentialValueProbe("Holder()")],
			filesToDelete: &filesToDelete,
		)

		// Hash order changes from process to process: values, a set of sets among them, are listed in the order of their
		// descriptions, and a set or dictionary that holds instances is described by its kind and count alone.
		#expect(description == """
		probe Holder()
		<1> Holder
		  nodes: Set<Node> (not compared: set of 6 class instances)
		  valuesByNode: Dictionary<Node, Int> (not compared: dictionary of 2 class instances)
		  nested: Set<Set<Int>>
		    0: Set<Int>
		      0: Int 1
		      1: Int 4
		    1: Set<Int>
		      0: Int 2
		      1: Int 3
		    2: Set<Int>
		      0: Int 5

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_describesAValueAlikeInEveryRun_whenItHoldsAnAddressDataOrAnAnyHashable() async throws {
		let fixture = """
		import Foundation
		public final class Holder {
		    public init() {}
		    public let data = Data([1, 2, 255])
		    public let tags = AnyHashable(Set(["u", "v", "w", "x", "y", "z"]))
		    public let number = AnyHashable(1)
		    public let identifier = ObjectIdentifier(Holder.self)
		    public let pointer = UnsafeRawPointer(bitPattern: 0x1000)!
		    public let optionalPointer = UnsafeMutablePointer<Int>(bitPattern: 0x2000)
		    public let opaquePointer = OpaquePointer(bitPattern: 0x3000)!
		}
		"""
		let path = DifferentialValuePath(fixtureFiles: ["Fixture.swift": fixture])

		// Each path runs in a process of its own, with addresses and hash order of its own.
		let comparison = try await DifferentialValueOracle.compare(feature: path, knownRight: path, probes: [DifferentialValueProbe("Holder()")], filesToDelete: &filesToDelete)

		let comparisonMade = try #require(comparison)
		#expect(comparisonMade.differences.isEmpty, "\(comparisonMade.report)")
		#expect(comparisonMade.knownRightDescription == """
		probe Holder()
		<1> Holder
		  data: Data 3 bytes 0102ff
		  tags: Set<String>
		    0: String "u"
		    1: String "v"
		    2: String "w"
		    3: String "x"
		    4: String "y"
		    5: String "z"
		  number: Int 1
		  identifier: ObjectIdentifier (address)
		  pointer: UnsafeRawPointer (address)
		  optionalPointer: UnsafeMutablePointer<Int> (address)
		  opaquePointer: OpaquePointer (address)

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_readsEachLazilyBuiltInstanceUnderTheCallsWhereItsWrapperWasMet_whenTheInstanceHoldsABuilderOfItsOwner() async throws {
		// Corpus seed 2996's shape, which SafeDI accepts: each instance read last builds instances whose wrappers are read
		// last in turn, so reading them under no calls never ends.
		let fixture = """
		public final class A: Instantiable {
		    public init(lazyB: LazilyInstantiated<B>) {
		        self.lazyB = lazyB
		    }
		    public let lazyB: LazilyInstantiated<B>
		}
		public final class B: Instantiable {
		    public init(aBuilder: Instantiator<A>) {
		        self.aBuilder = aBuilder
		    }
		    public let aBuilder: Instantiator<A>
		}
		extension A {
		    static func make() -> A {
		        func makeA() -> A {
		            A(lazyB: LazilyInstantiated { B(aBuilder: Instantiator { makeA() }) })
		        }
		        return makeA()
		    }
		}
		"""

		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": fixture]),
			probes: [DifferentialValueProbe("A.make()")],
			filesToDelete: &filesToDelete,
		)

		#expect(description == """
		probe A.make()
		<1> A
		  lazyB: <2> LazilyInstantiated<B> (instance read last)
		<2>.instance: <3> B
		  aBuilder: Instantiator<A>
		    instantiate(): <4> A
		      lazyB: <5> LazilyInstantiated<B> (instance read last)
		    instantiate() again: <6> A
		      lazyB: <7> LazilyInstantiated<B> (instance read last)
		<5>.instance: <8> B
		  aBuilder: Instantiator<A>
		    instantiate(): <9> A
		      lazyB: <10> LazilyInstantiated<B> (instance not read: A.lazyB is being read twice on this path)
		    instantiate() again: <11> A
		      lazyB: <12> LazilyInstantiated<B> (instance not read: A.lazyB is being read twice on this path)
		<7>.instance: <13> B
		  aBuilder: Instantiator<A>
		    instantiate(): <14> A
		      lazyB: <15> LazilyInstantiated<B> (instance not read: A.lazyB is being read twice on this path)

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_traversesTheBuildersOfBothInstancesOneValueHolds_whenLimitsTellContextsApartByCalls() async throws {
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": """
			import SafeDI

			@Instantiable
			public final class Leaf: Instantiable {
			    public init() {}
			}

			public final class Row {
			    init(leafBuilder: Instantiator<Leaf>) {
			        self.leafBuilder = leafBuilder
			    }

			    let leafBuilder: Instantiator<Leaf>
			}

			public final class Root {
			    static func make() -> Root {
			        Root(first: Row(leafBuilder: Instantiator { Leaf() }), second: Row(leafBuilder: Instantiator { Leaf() }))
			    }

			    init(first: Row, second: Row) {
			        self.first = first
			        self.second = second
			    }

			    let first: Row
			    let second: Row
			}
			"""]),
			probes: [DifferentialValueProbe("Root.make()")],
			limits: DifferentialValueLimits(traversalContextLength: 1),
			filesToDelete: &filesToDelete,
		)

		#expect(description == """
		probe Root.make()
		<1> Root
		  first: <2> Row
		    leafBuilder: Instantiator<Leaf>
		      instantiate(): <3> Leaf
		      instantiate() again: <4> Leaf
		  second: <5> Row
		    leafBuilder: Instantiator<Leaf>
		      instantiate(): <6> Leaf
		      instantiate() again: <7> Leaf

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_traversesAWrapperOnceBeneathTheSameCalls_whenLimitsTellContextsApartByCalls() async throws {
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": Self.cycleFixture]),
			probes: [DifferentialValueProbe("T1.make()"), DifferentialValueProbe(name: "another T1.make()", expression: "T1.make()")],
			limits: DifferentialValueLimits(traversalContextLength: 1),
			filesToDelete: &filesToDelete,
		)

		#expect(description == """
		probe T1.make()
		<1> T1
		  t2Builder: Instantiator<T2>
		    instantiate(): <2> T2
		      t1Builder: Instantiator<T1>
		        instantiate(): <3> T1
		          t2Builder: Instantiator<T2>
		            instantiate(): <4> T2
		              t1Builder: Instantiator<T1> (not called: T2.t1Builder was called beneath the same 1 calls)
		            instantiate() again: <5> T2
		              t1Builder: Instantiator<T1>
		                instantiate(): <6> T1
		                  t2Builder: Instantiator<T2> (not called: T1.t2Builder is being called twice on this path)
		        instantiate() again: <7> T1
		          t2Builder: Instantiator<T2>
		            instantiate(): <8> T2
		              t1Builder: Instantiator<T1> (not called: T2.t1Builder was called beneath the same 1 calls)
		    instantiate() again: <9> T2
		      t1Builder: Instantiator<T1> (not called: T2.t1Builder was called beneath the same 1 calls)
		probe another T1.make()
		<1> T1
		  t2Builder: Instantiator<T2>
		    instantiate(): <2> T2
		      t1Builder: Instantiator<T1>
		        instantiate(): <3> T1
		          t2Builder: Instantiator<T2>
		            instantiate(): <4> T2
		              t1Builder: Instantiator<T1> (not called: T2.t1Builder was called beneath the same 1 calls)
		            instantiate() again: <5> T2
		              t1Builder: Instantiator<T1>
		                instantiate(): <6> T1
		                  t2Builder: Instantiator<T2> (not called: T1.t2Builder is being called twice on this path)
		        instantiate() again: <7> T1
		          t2Builder: Instantiator<T2>
		            instantiate(): <8> T2
		              t1Builder: Instantiator<T1> (not called: T2.t1Builder was called beneath the same 1 calls)
		    instantiate() again: <9> T2
		      t1Builder: Instantiator<T1> (not called: T2.t1Builder was called beneath the same 1 calls)

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_traversesTheBuildersAProbeFollows_whenTheyWereCalledBeneathTheSameCalls() async throws {
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": """
			public final class Leaf: Instantiable {
			    public init(round: Int) { self.round = round }
			    public let round: Int
			}
			public final class Loop: Instantiable {
			    public init(loopBuilder: Instantiator<Loop>, leafBuilder: Instantiator<Leaf>) {
			        self.loopBuilder = loopBuilder
			        self.leafBuilder = leafBuilder
			    }
			    public let loopBuilder: Instantiator<Loop>
			    public let leafBuilder: Instantiator<Leaf>
			}
			extension Loop {
			    static func make(round: Int = 0) -> Loop {
			        Loop(loopBuilder: Instantiator { make(round: round + 1) }, leafBuilder: Instantiator { Leaf(round: round) })
			    }
			}
			"""]),
			probes: [DifferentialValueProbe(name: "Loop.make()", expression: "Loop.make()", followedLabels: ["loopBuilder", "leafBuilder"])],
			limits: DifferentialValueLimits(traversalContextLength: 1),
			filesToDelete: &filesToDelete,
		)

		#expect(description == """
		probe Loop.make()
		<1> Loop
		  loopBuilder: Instantiator<Loop>
		    instantiate(): <2> Loop
		      loopBuilder: Instantiator<Loop>
		        instantiate(): <3> Loop
		          loopBuilder: Instantiator<Loop> (not called: Loop.loopBuilder is being called twice on this path)
		          leafBuilder: Instantiator<Leaf>
		            instantiate(): <4> Leaf
		              round: Int 2
		            instantiate() again: <5> Leaf
		              round: Int 2
		        instantiate() again: <6> Loop
		          loopBuilder: Instantiator<Loop> (not called: Loop.loopBuilder is being called twice on this path)
		          leafBuilder: Instantiator<Leaf>
		            instantiate(): <7> Leaf
		              round: Int 2
		      leafBuilder: Instantiator<Leaf>
		        instantiate(): <8> Leaf
		          round: Int 1
		        instantiate() again: <9> Leaf
		          round: Int 1
		    instantiate() again: <10> Loop
		      loopBuilder: Instantiator<Loop>
		        instantiate(): <11> Loop
		          loopBuilder: Instantiator<Loop> (not called: Loop.loopBuilder is being called twice on this path)
		          leafBuilder: Instantiator<Leaf> (not called: Loop.leafBuilder was called beneath the same 1 calls)
		      leafBuilder: Instantiator<Leaf>
		        instantiate(): <12> Leaf
		          round: Int 1
		  leafBuilder: Instantiator<Leaf>
		    instantiate(): <13> Leaf
		      round: Int 0
		    instantiate() again: <14> Leaf
		      round: Int 0

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_callsErasedInstantiators_whenTheyForwardNothingOrAValue() async throws {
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
		      name: <5> String (sample)
		    instantiate(sample) again: <6> Leaf
		      name: <7> String (sample)
		  countBuilder: ErasedInstantiator<Int, Api>
		    instantiate(sample): <8> Leaf
		      name: String "1000003"
		    instantiate(sample) again: <9> Leaf
		      name: String "1000004"
		  sendableBuilder: SendableErasedInstantiator<(), Api>
		    instantiate(): <10> Plain
		    instantiate() again: <11> Plain

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_stopsTraversingWrappers_whenAProbeHasSpentItsTraversals() async throws {
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": Self.cycleFixture]),
			probes: [DifferentialValueProbe("T1.make()")],
			limits: DifferentialValueLimits(traversalsPerProbe: 3),
			filesToDelete: &filesToDelete,
		)

		#expect(description == """
		probe T1.make()
		<1> T1
		  t2Builder: Instantiator<T2>
		    instantiate(): <2> T2
		      t1Builder: Instantiator<T1>
		        instantiate(): <3> T1
		          t2Builder: Instantiator<T2>
		            instantiate(): <4> T2
		              t1Builder: Instantiator<T1> (not called: the probe's 3 traversals are spent)
		            instantiate() again: <5> T2
		              t1Builder: Instantiator<T1> (not called: the probe's 3 traversals are spent)
		        instantiate() again: <6> T1
		          t2Builder: Instantiator<T2> (not called: the probe's 3 traversals are spent)
		    instantiate() again: <7> T2
		      t1Builder: Instantiator<T1> (not called: the probe's 3 traversals are spent)

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_numbersEachProbeAfresh_andMarksAnInstanceAnEarlierProbeHeld() async throws {
		let fixture = """
		public final class A: Sendable {
		    public init() {}
		}
		public enum Shared {
		    public static let a = A()
		}
		public final class Holder {
		    public init() {}
		    public let shared = Shared.a
		    public let own = A()
		}
		"""

		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": fixture]),
			probes: [DifferentialValueProbe("Holder()"), DifferentialValueProbe(name: "second holder", expression: "Holder()")],
			filesToDelete: &filesToDelete,
		)

		#expect(description == """
		probe Holder()
		<1> Holder
		  shared: <2> A
		  own: <3> A
		probe second holder
		<1> Holder
		  shared: <2> A (seen in probe Holder())
		  own: <3> A

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func describe_runsProbesWithTheAlarmSignalUnblocked_whenTheThreadThatSpawnsThemBlocksIt() async throws {
		let fixture = """
		#if canImport(Glibc)
		import Glibc
		#elseif canImport(Darwin)
		import Darwin
		#endif

		public struct AlarmSignal {
		    public init() {
		        var blockedSignals = sigset_t()
		        pthread_sigmask(SIG_BLOCK, nil, &blockedSignals)
		        isBlocked = sigismember(&blockedSignals, SIGALRM) == 1
		    }

		    public let isBlocked: Bool
		}
		"""
		// On Linux, libdispatch blocks every signal but a few faults on the threads Swift concurrency runs on, and
		// swift-corelibs-foundation's `Process` hands the spawning thread's mask to the process it spawns. Blocking
		// `SIGALRM` here spawns the probes from such a thread wherever the test runs; Apple's Foundation resets the mask
		// when it spawns a process, so only on Linux does this test fail without the describer's own reset.
		var alarmSignal = sigset_t()
		sigemptyset(&alarmSignal)
		sigaddset(&alarmSignal, SIGALRM)
		var previouslyBlockedSignals = sigset_t()
		pthread_sigmask(SIG_BLOCK, &alarmSignal, &previouslyBlockedSignals)
		defer {
			pthread_sigmask(SIG_SETMASK, &previouslyBlockedSignals, nil)
		}

		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": fixture]),
			probes: [DifferentialValueProbe("AlarmSignal()")],
			filesToDelete: &filesToDelete,
		)

		// The alarm that ends a probe past its time limit stops the probe executable only when `SIGALRM` is unblocked.
		#expect(description == """
		probe AlarmSignal()
		AlarmSignal
		  isBlocked: Bool false

		""")
	}

	// MARK: Errors

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_throwsNamingThePath_whenAPathsModuleDoesNotCompile() async throws {
		let error = try await #require(throws: DifferentialValueOracleError.self) {
			try await DifferentialValueOracle.compare(
				feature: Self.graphPath(generated: Self.graphGeneratedCode()),
				knownRight: Self.graphPath(generated: Self.graphGeneratedCode(replacing: ["e: a": "e: 1"])),
				probes: [DifferentialValueProbe("Root()")],
				filesToDelete: &filesToDelete,
			)
		}

		#expect(error.path == .knownRight)
		#expect(error.stage == .compilingModule("DifferentialValueGraph"))
		#expect(error.description.hasPrefix("The known-right path's module `DifferentialValueGraph` does not compile:\n"))
		#expect(error.description.contains("error: cannot convert value of type 'Int' to expected argument type 'A'"))
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_throwsNamingTheProbes_whenAProbeDoesNotCompile() async throws {
		let error = try await #require(throws: DifferentialValueOracleError.self) {
			try await DifferentialValueOracle.compare(
				feature: Self.graphPath(generated: Self.graphGeneratedCode()),
				knownRight: Self.graphPath(generated: Self.graphGeneratedCode()),
				probes: [DifferentialValueProbe("Root(missing: 1)")],
				filesToDelete: &filesToDelete,
			)
		}

		#expect(error.path == .feature)
		#expect(error.stage == .compilingProbes)
		#expect(error.description.hasPrefix("The feature path's probes do not compile:\n"))
		#expect(error.description.contains("error: "))
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_throwsWithTheDescriptionSoFar_whenAProbeTraps() async throws {
		let error = try await #require(throws: DifferentialValueOracleError.self) {
			try await DifferentialValueOracle.compare(
				feature: Self.graphPath(generated: Self.graphGeneratedCode() + "\nextension Root {\n    static func trap() -> Root {\n        fatalError(\"boom\")\n    }\n}\n"),
				knownRight: Self.graphPath(generated: Self.graphGeneratedCode()),
				probes: [DifferentialValueProbe("A()"), DifferentialValueProbe("Root.trap()")],
				filesToDelete: &filesToDelete,
			)
		}

		#expect(error.path == .feature)
		#expect(error.stage == .runningProbes)
		#expect(error.description.hasPrefix("The feature path's probes did not run to completion (exit status "))
		#expect(error.description.contains("Fatal error: boom"))
		#expect(error.description.hasSuffix("\nDescribed before it stopped:\nprobe A()\n<1> A\nprobe Root.trap()\n"))
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_throwsNamingThePath_whenAFixturePrintsAProbeHeading() async throws {
		let error = try await #require(throws: DifferentialValueOracleError.self) {
			try await DifferentialValueOracle.compare(
				feature: Self.graphPath(generated: Self.graphGeneratedCode(replacing: ["let a = A()": "let a = A()\n        print(\"probe printed by the fixture\")"])),
				knownRight: Self.graphPath(generated: Self.graphGeneratedCode()),
				probes: [DifferentialValueProbe("Root()")],
				filesToDelete: &filesToDelete,
			)
		}

		#expect(error.path == .feature)
		#expect(error.stage == .runningProbes)
		#expect(error.description.hasPrefix("The feature path's probes printed 2 probe headings for 1 probes, as when a fixture prints one:\n"))
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_namesAProbeByItsExpression_whenTheExpressionSpansLines() async throws {
		let expression = "{\n\tlet root = Root()\n\treturn root\n}()"

		let comparison = try await DifferentialValueOracle.compare(
			feature: Self.graphPath(generated: Self.graphGeneratedCode(replacing: ["e: a": "e: nil"])),
			knownRight: Self.graphPath(generated: Self.graphGeneratedCode()),
			probes: [DifferentialValueProbe(expression)],
			filesToDelete: &filesToDelete,
		)

		// The heading prints the name on one line; a difference names the probe as it was made.
		let comparisonMade = try #require(comparison)
		#expect(comparisonMade.differences == [
			DifferentialValueDifference(probe: expression, path: ["<1> Root", "e"], feature: "e: nil", knownRight: "e: <2> A (seen, first at <1> Root > a)"),
		])
		#expect(comparisonMade.featureDescription == """
		probe {\\n\\tlet root = Root()\\n\\treturn root\\n}()
		<1> Root
		  a: <2> A
		  b: <3> B
		    a: <2> A (seen)
		    c: <4> C
		  e: nil
		  title: String "default"
		  bBuilder: Instantiator<B>
		    instantiate(): <5> B
		      a: <2> A (seen)
		      c: <6> C
		    instantiate() again: <7> B
		      a: <2> A (seen)
		      c: <8> C
		  lazyB: <9> LazilyInstantiated<B> (instance read last)
		<9>.instance: <10> B
		  a: <2> A (seen)
		  c: <11> C

		""")
	}

	// MARK: Spent traversals

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_throwsNamingTheProbeAndTheBudget_whenBothPathsSpendTheirTraversalsAtANodeBeyondWhichTheyDiffer() async throws {
		let error = try await #require(throws: DifferentialValueOracleError.self) {
			try await DifferentialValueOracle.compare(
				feature: Self.buildersPath(b2: "Instantiator { B(n: 99) }", lazyB: "LazilyInstantiated { B(n: 3) }"),
				knownRight: Self.buildersPath(lazyB: "LazilyInstantiated { B(n: 3) }"),
				probes: [DifferentialValueProbe("Root()")],
				limits: DifferentialValueLimits(traversalsPerProbe: 1),
				filesToDelete: &filesToDelete,
			)
		}

		// Beyond `b2`, the feature path builds `B(n: 99)` and the known-right path `B(n: 2)`, which neither describes.
		// The probe spends its traversals at `lazyB` too.
		#expect(error.path == nil)
		#expect(error.stage == .runningProbes)
		#expect(error.description == """
		Both paths' probe `Root()` spent its 1 traversals at <1> Root > b2, so nothing beneath it is compared. Raise `DifferentialValueLimits.traversalsPerProbe`, or accept it with an exemption equal to this difference:
		probe `Root()` at <1> Root > b2:
		  feature:     b2: Instantiator<B> (not called: the probe's 1 traversals are spent)
		  known right: b2: Instantiator<B> (not called: the probe's 1 traversals are spent)
		Other nodes where the graph's probes spent their traversals, each accepted only by an exemption of its own: 1
		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_throwsNamingThePathThatSpentItsTraversals_whenOnlyOnePathSpendsThem() async throws {
		let error = try await #require(throws: DifferentialValueOracleError.self) {
			try await DifferentialValueOracle.compare(
				feature: Self.buildersPath(b1: "nil"),
				knownRight: Self.buildersPath(),
				probes: [DifferentialValueProbe("Root()")],
				limits: DifferentialValueLimits(traversalsPerProbe: 1),
				filesToDelete: &filesToDelete,
			)
		}

		// The known-right path spends its traversal on `b1`, which the feature path does not hold, and none is left for
		// `b2`, which the feature path calls.
		#expect(error.path == .knownRight)
		#expect(error.stage == .runningProbes)
		#expect(error.description == """
		The known-right path's probe `Root()` spent its 1 traversals at <1> Root > b2, so nothing beneath it is compared. Raise `DifferentialValueLimits.traversalsPerProbe`, or accept it with an exemption equal to this difference:
		probe `Root()` at <1> Root > b2:
		  feature:     b2: Instantiator<B>
		  known right: b2: Instantiator<B> (not called: the probe's 1 traversals are spent)
		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_throwsNamingTheProbe_whenAProbeSpendsItsTraversalsAtALazilyInstantiatedWrapper() async throws {
		let error = try await #require(throws: DifferentialValueOracleError.self) {
			try await DifferentialValueOracle.compare(
				feature: Self.buildersPath(b2: "nil", lazyB: "LazilyInstantiated { B(n: 99) }"),
				knownRight: Self.buildersPath(b2: "nil", lazyB: "LazilyInstantiated { B(n: 3) }"),
				probes: [DifferentialValueProbe("Root()")],
				limits: DifferentialValueLimits(traversalsPerProbe: 1),
				filesToDelete: &filesToDelete,
			)
		}

		#expect(error.path == nil)
		#expect(error.stage == .runningProbes)
		#expect(error.description == """
		Both paths' probe `Root()` spent its 1 traversals at <1> Root > lazyB, so nothing beneath it is compared. Raise `DifferentialValueLimits.traversalsPerProbe`, or accept it with an exemption equal to this difference:
		probe `Root()` at <1> Root > lazyB:
		  feature:     lazyB: <4> LazilyInstantiated<B> (instance not read: the probe's 1 traversals are spent)
		  known right: lazyB: <4> LazilyInstantiated<B> (instance not read: the probe's 1 traversals are spent)
		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsTheDifferencesAndNoError_whenAProbeSpendsItsLastTraversalOnItsLastWrapper() async throws {
		let comparison = try await DifferentialValueOracle.compare(
			feature: Self.buildersPath(b2: "Instantiator { B(n: 99) }"),
			knownRight: Self.buildersPath(),
			probes: [DifferentialValueProbe("Root()")],
			limits: DifferentialValueLimits(traversalsPerProbe: 2),
			filesToDelete: &filesToDelete,
		)

		// The probe traverses exactly its two wrappers, so no wrapper goes untraversed.
		#expect(try #require(comparison).differences == [
			DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "b2", "instantiate()", "n"], feature: "n: Int 99", knownRight: "n: Int 2"),
			DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "b2", "instantiate() again", "n"], feature: "n: Int 99", knownRight: "n: Int 2"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsOnlyTheDifference_whenAProbeSpendsItsTraversalsBeneathANodeThatDiffers() async throws {
		let fixture = """
		public final class C: Instantiable {
		    public init() {}
		}
		public final class Left {
		    public init() {}
		    public let first = Instantiator { C() }
		    public let second = Instantiator { C() }
		}
		public final class Right {
		    public init() {}
		    public let first = Instantiator { C() }
		    public let second = Instantiator { C() }
		}
		public final class Root {
		    public init(child: AnyObject) {
		        self.child = child
		    }
		    public let child: AnyObject
		}
		"""
		func path(child: String) -> DifferentialValuePath {
			DifferentialValuePath(fixtureFiles: ["Root.swift": fixture], generatedFiles: ["Root+Make.swift": "extension Root {\n    convenience init() {\n        self.init(child: \(child)())\n    }\n}\n"])
		}

		let comparison = try await DifferentialValueOracle.compare(
			feature: path(child: "Left"),
			knownRight: path(child: "Right"),
			probes: [DifferentialValueProbe("Root()")],
			limits: DifferentialValueLimits(traversalsPerProbe: 1),
			filesToDelete: &filesToDelete,
		)

		// Each path spends its traversal on `child.first`, beneath `child`, whose difference fails the probe and whose
		// exemption would accept everything beneath it.
		#expect(try #require(comparison).differences == [
			DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "child"], feature: "child: <2> Left", knownRight: "child: <2> Right"),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func expectDifferentialValuesAgree_acceptsASpentBudget_whenAnExemptionEqualsTheDifferenceWhereTheProbeSpentIt() async throws {
		// A feature whose graph outgrows any budget compares what lies before the node, deliberately.
		try await expectDifferentialValuesAgree(
			feature: Self.buildersPath(b2: "Instantiator { B(n: 99) }"),
			knownRight: Self.buildersPath(),
			probes: [DifferentialValueProbe("Root()")],
			exempting: [
				DifferentialValueDifference(
					probe: "Root()",
					path: ["<1> Root", "b2"],
					feature: "b2: Instantiator<B> (not called: the probe's 1 traversals are spent)",
					knownRight: "b2: Instantiator<B> (not called: the probe's 1 traversals are spent)",
				),
			],
			limits: DifferentialValueLimits(traversalsPerProbe: 1),
			filesToDelete: &filesToDelete,
		)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_throwsNamingANodeBeneathAnInstanceReadLast_whenAProbeSpendsItsTraversalsInsideALazilyBuiltInstance() async throws {
		let fixture = """
		public final class C: Instantiable {
		    public init(n: Int) {
		        self.n = n
		    }
		    public let n: Int
		}
		public final class B {
		    public init(cBuilder: Instantiator<C>, dBuilder: Instantiator<C>) {
		        self.cBuilder = cBuilder
		        self.dBuilder = dBuilder
		    }
		    public let cBuilder: Instantiator<C>
		    public let dBuilder: Instantiator<C>
		}
		public final class Root {
		    public init(lazyB: LazilyInstantiated<B>) {
		        self.lazyB = lazyB
		    }
		    public let lazyB: LazilyInstantiated<B>
		}
		"""
		func path(n: Int) -> DifferentialValuePath {
			DifferentialValuePath(fixtureFiles: ["Root.swift": fixture], generatedFiles: ["Root+Make.swift": "extension Root {\n    convenience init() {\n        self.init(lazyB: LazilyInstantiated { B(cBuilder: Instantiator { C(n: 1) }, dBuilder: Instantiator { C(n: \(n)) }) })\n    }\n}\n"])
		}

		let error = try await #require(throws: DifferentialValueOracleError.self) {
			try await DifferentialValueOracle.compare(
				feature: path(n: 99),
				knownRight: path(n: 2),
				probes: [DifferentialValueProbe("Root()")],
				limits: DifferentialValueLimits(traversalsPerProbe: 2),
				filesToDelete: &filesToDelete,
			)
		}

		// The read of `lazyB`'s instance and the calls of `cBuilder` spend both traversals.
		#expect(error.path == nil)
		#expect(error.stage == .runningProbes)
		#expect(error.description == """
		Both paths' probe `Root()` spent its 2 traversals at <2>.instance > dBuilder, so nothing beneath it is compared. Raise `DifferentialValueLimits.traversalsPerProbe`, or accept it with an exemption equal to this difference:
		probe `Root()` at <2>.instance > dBuilder:
		  feature:     dBuilder: Instantiator<C> (not called: the probe's 2 traversals are spent)
		  known right: dBuilder: Instantiator<C> (not called: the probe's 2 traversals are spent)
		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_failsOnlyTheGraphThatSpentItsTraversals_whenGraphsAreComparedInBatches() async throws {
		let graphs = [
			Self.batchGraph(named: "First", featureSharesInstance: false),
			DifferentialValueGraph(name: "Spending", feature: Self.buildersPath(b2: "Instantiator { B(n: 99) }"), knownRight: Self.buildersPath(), probes: [DifferentialValueProbe("Root()")]),
		]

		let comparisons = try #require(try await DifferentialValueOracle.compare(graphs: graphs, limits: DifferentialValueLimits(traversalsPerProbe: 1), memo: nil, filesToDelete: &filesToDelete))

		// One batch of two paths, compared once: the graph that spent its traversals fails without the batch being
		// compared again graph by graph.
		#expect(filesToDelete.count == 2)
		#expect(try comparisons[0].result.get().differences == [
			DifferentialValueDifference(probe: "FirstRoot()", path: ["<1> FirstRoot", "e"], feature: "e: nil", knownRight: "e: <2> FirstA (seen, first at <1> FirstRoot > a)"),
		])
		let error = try await #require(throws: DifferentialValueOracleError.self) { try comparisons[1].result.get() }
		#expect(error.path == nil)
		#expect(error.stage == .runningProbes)
		#expect(error.description.hasPrefix("Both paths' probe `Root()` spent its 1 traversals at <1> Root > b2, "))
	}

	// MARK: Batches

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_attributesEachDifferenceToItsGraph_whenGraphsAreComparedInBatches() async throws {
		// The first two graphs share a layout and compile together; the third, compiled with another condition, alone.
		let graphs = [
			Self.batchGraph(named: "First", featureSharesInstance: true),
			Self.batchGraph(named: "Second", featureSharesInstance: false),
			Self.batchGraph(named: "Third", featureSharesInstance: true, activeCompilationConditions: ["THIRD"]),
		]

		let comparisons = try #require(try await DifferentialValueOracle.compare(graphs: graphs, memo: nil, filesToDelete: &filesToDelete))

		// Each path of each batch is one probe executable in a directory of its own: two batches of two paths. Compared
		// one graph at a time, the graphs would make six; and the third graph's types exist only under its condition.
		#expect(filesToDelete.count == 4)
		#expect(comparisons.map(\.name) == ["First", "Second", "Third"])
		#expect(try comparisons.map { try $0.result.get().differences } == [
			[],
			[DifferentialValueDifference(probe: "SecondRoot()", path: ["<1> SecondRoot", "e"], feature: "e: nil", knownRight: "e: <2> SecondA (seen, first at <1> SecondRoot > a)")],
			[],
		])
		#expect(try comparisons[1].result.get().featureDescription == """
		probe SecondRoot()
		<1> SecondRoot
		  a: <2> SecondA
		  e: nil

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_compilesNoTwoGraphsTogether_whenTheirGeneratedCodeDeclaresOneTypeOfTheModules() async throws {
		let graphs = ["First", "Second"].map { name in
			let graph = Self.batchGraph(named: name, featureSharesInstance: name == "First")
			func declaringModuleType(_ path: DifferentialValuePath) -> DifferentialValuePath {
				DifferentialValuePath(modules: path.modules.map { module in
					var module = module
					module.generatedFiles["Module.swift"] = "nonisolated struct __safeDI_Configured {}\n"
					return module
				})
			}
			return DifferentialValueGraph(name: graph.name, feature: declaringModuleType(graph.feature), knownRight: declaringModuleType(graph.knownRight), probes: graph.probes)
		}

		let comparisons = try #require(try await DifferentialValueOracle.compare(graphs: graphs, memo: nil, filesToDelete: &filesToDelete))

		// One probe executable for each path of each graph. Had the graphs been compiled together first, the two paths of
		// that batch would have added two.
		#expect(filesToDelete.count == 4)
		#expect(try comparisons.map { try $0.result.get().differences } == [
			[],
			[DifferentialValueDifference(probe: "SecondRoot()", path: ["<1> SecondRoot", "e"], feature: "e: nil", knownRight: "e: <2> SecondA (seen, first at <1> SecondRoot > a)")],
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsWhatDiffersWithoutEitherDescription_whenTheGraphKeepsNoDescriptions() async throws {
		let graph = DifferentialValueGraph(
			name: "no descriptions",
			feature: Self.graphPath(generated: Self.graphGeneratedCode(replacing: Self.builderCapturingB)),
			knownRight: Self.graphPath(generated: Self.graphGeneratedCode()),
			probes: [DifferentialValueProbe("Root()")],
			judgesRetention: true,
			keepsDescriptions: false,
		)
		let comparison = try #require(try await DifferentialValueOracle.compare(graphs: [graph], filesToDelete: &filesToDelete)?.first?.result.get())
		let comparisonWithDescriptions = try #require(try await Self.retentionComparison(featureGenerated: Self.graphGeneratedCode(replacing: Self.builderCapturingB), knownRightGenerated: Self.graphGeneratedCode(), filesToDelete: &filesToDelete))

		#expect(comparison.featureDescription == "")
		#expect(comparison.knownRightDescription == "")
		#expect(comparison.differences == comparisonWithDescriptions.differences)
		#expect(comparison.retentionDifferences.count == 2)
		#expect(comparison.retentionDifferences == comparisonWithDescriptions.retentionDifferences)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_comparesEachPairInOnePath_whenGraphsHoldProbePairs() async throws {
		let graphs = [
			Self.pairedGraph(named: "PairedFirst", featureSharesInstance: true),
			Self.pairedGraph(named: "PairedSecond", featureSharesInstance: false),
		]

		let comparisons = try #require(try await DifferentialValueOracle.compare(graphs: graphs, memo: nil, filesToDelete: &filesToDelete))

		// The two graphs share a layout and hold both ways in one path, so the batch is one compile of that path and one
		// probe executable, in one directory.
		#expect(filesToDelete.count == 1)
		#expect(try comparisons.map { try $0.result.get().differences } == [
			[],
			[DifferentialValueDifference(probe: "PairedSecondRoot.feature()", path: ["<1> PairedSecondRoot", "e"], feature: "e: nil", knownRight: "e: <2> PairedSecondA (seen, first at <1> PairedSecondRoot > a)")],
		])
		#expect(try comparisons[1].result.get().featureDescription == """
		probe PairedSecondRoot.feature()
		<1> PairedSecondRoot
		  a: <2> PairedSecondA
		  e: nil

		""")
		#expect(try comparisons[1].result.get().knownRightDescription == """
		probe PairedSecondRoot.feature()
		<1> PairedSecondRoot
		  a: <2> PairedSecondA
		  e: <2> PairedSecondA (seen)

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_comparesEachGraphOfABatchOnItsOwn_whenOneGraphOfTheBatchDoesNotCompile() async throws {
		let broken = Self.batchGraph(named: "Broken", featureSharesInstance: true)
		let graphs = [
			Self.batchGraph(named: "Compiling", featureSharesInstance: false),
			DifferentialValueGraph(
				name: broken.name,
				feature: DifferentialValuePath(modules: broken.feature.modules.map { module in
					var module = module
					module.generatedFiles = module.generatedFiles.mapValues { $0.replacingOccurrences(of: "e: a", with: "e: 1") }
					return module
				}),
				knownRight: broken.knownRight,
				probes: broken.probes,
			),
		]

		let comparisons = try #require(try await DifferentialValueOracle.compare(graphs: graphs, memo: nil, filesToDelete: &filesToDelete))

		// The batch's two paths, described side by side, of which the feature path does not compile, then each graph on
		// its own, two paths each.
		#expect(filesToDelete.count == 6)
		#expect(comparisons.map(\.name) == ["Compiling", "Broken"])
		#expect(try comparisons[0].result.get().differences == [
			DifferentialValueDifference(probe: "CompilingRoot()", path: ["<1> CompilingRoot", "e"], feature: "e: nil", knownRight: "e: <2> CompilingA (seen, first at <1> CompilingRoot > a)"),
		])
		let error = try await #require(throws: DifferentialValueOracleError.self) { try comparisons[1].result.get() }
		#expect(error.path == .feature)
		#expect(error.stage == .compilingModule(standaloneVerificationModuleName))
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsADifferenceOnlyInItsGraph_whenGraphsOfABatchHoldOneInstanceFromAModuleEveryGraphHoldsAlike() async throws {
		// Graphs in a batch declare no type in common but in a module every graph of the batch holds alike, which the
		// batch compiles once, so only an instance from such a module, or from a module outside the path, can be held
		// by two of them. The type is the test's own, so its instances describe alike on every toolchain. The first
		// graph holds the shared instance on one path only, and another instance of the type on the other.
		let shared = """
		public final class SharedState: Sendable {
		    public static let instance = SharedState()
		    public init() {}
		    public let label = "shared"
		}
		"""
		func graph(named name: String, featureState: String, knownRightState: String, featureTitle: String) -> DifferentialValueGraph {
			let fixture = """
			import Shared
			public final class \(name)Root {
			    public init(state: SharedState, title: String) {
			        self.state = state
			        self.title = title
			    }
			    public let state: SharedState
			    public let title: String
			}
			"""
			func path(state: String, title: String) -> DifferentialValuePath {
				DifferentialValuePath(modules: [
					DifferentialValueModule(name: "Shared", fixtureFiles: ["Shared.swift": shared]),
					DifferentialValueModule(
						name: "App",
						dependencyModuleNames: ["Shared"],
						fixtureFiles: ["Graph.swift": fixture],
						generatedFiles: ["Generated.swift": "import Shared\nextension \(name)Root {\n    convenience init() {\n        self.init(state: \(state), title: \"\(title)\")\n    }\n}\n"],
					),
				])
			}
			return DifferentialValueGraph(name: name, feature: path(state: featureState, title: featureTitle), knownRight: path(state: knownRightState, title: "default"), probes: [DifferentialValueProbe("\(name)Root()")])
		}
		let graphs = [
			graph(named: "First", featureState: "SharedState.instance", knownRightState: "SharedState()", featureTitle: "default"),
			graph(named: "Second", featureState: "SharedState.instance", knownRightState: "SharedState.instance", featureTitle: "other"),
		]

		let comparisons = try #require(try await DifferentialValueOracle.compare(graphs: graphs, memo: nil, filesToDelete: &filesToDelete))

		// One executable per path: the batch compiled the shared module once. A first visit in either path holds a
		// `SharedState`; only the second graph's title differs. Without a reset at the second graph, its feature path
		// would mark the shared instance as seen in the first graph's probe.
		#expect(filesToDelete.count == 2)
		#expect(try comparisons.map { try $0.result.get().differences } == [
			[],
			[DifferentialValueDifference(probe: "SecondRoot()", path: ["<1> SecondRoot", "title"], feature: "title: String \"other\"", knownRight: "title: String \"default\"")],
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_reportsTheGraphWhoseProbeDoesNotFinish_whenAProbeOfABatchRunsPastItsTimeLimit() async throws {
		let spinningFixture = """
		public final class SpinningRoot {
		    public init() {}
		    public static func spin() -> SpinningRoot {
		        while true {}
		    }
		}
		"""
		let spinningPath = DifferentialValuePath(fixtureFiles: ["Graph.swift": spinningFixture])
		let graphs = [
			Self.batchGraph(named: "Finishing", featureSharesInstance: true),
			// The first probe prints more lines than the error keeps.
			DifferentialValueGraph(name: "Spinning", feature: spinningPath, knownRight: spinningPath, probes: [DifferentialValueProbe("Array(0..<150)"), DifferentialValueProbe("SpinningRoot.spin()")]),
		]

		let comparisons = try #require(try await DifferentialValueOracle.compare(graphs: graphs, limits: DifferentialValueLimits(probeTimeLimitInSeconds: 1), filesToDelete: &filesToDelete))

		#expect(try comparisons[0].result.get().differences.isEmpty)
		let error = try await #require(throws: DifferentialValueOracleError.self) { try comparisons[1].result.get() }
		#expect(error.path == .feature)
		#expect(error.stage == .runningProbes)
		#expect(error.description.hasPrefix("The feature path's probe `SpinningRoot.spin()` did not finish within its time limit, 1 s:\n"))
		#expect(error.description.hasSuffix("\nDescribed before it stopped:\n(53 earlier lines left out)\n" + (51..<150).map { "  \($0): Int \($0)\n" }.joined() + "probe SpinningRoot.spin()\n"))
	}

	// MARK: Assertion

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func expectDifferentialValuesAgree_recordsEachUnexemptedDifference_whenPathsDiffer() async throws {
		var filesToDelete = [URL]()
		defer { self.filesToDelete += filesToDelete }

		// The feature path differs in two places, one of them exempted: only the other is recorded.
		try await withKnownIssue {
			try await expectDifferentialValuesAgree(
				feature: Self.graphPath(generated: Self.graphGeneratedCode(replacing: ["e: a": "e: nil", "title: \"default\"": "title: \"other\""])),
				knownRight: Self.graphPath(generated: Self.graphGeneratedCode()),
				probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("A()")],
				exempting: [DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "e"], feature: "e: nil", knownRight: "e: <2> A (seen, first at <1> Root > a)")],
				filesToDelete: &filesToDelete,
			)
		} matching: { issue in
			issue.comments.first?.rawValue.hasPrefix("The feature path builds other values than the known-right path for probe `Root()` at <1> Root > title:\n  feature:     title: String \"other\"\n  known right: title: String \"default\"\nFeature path:\nprobe Root()\n") == true
		}

		try await expectDifferentialValuesAgree(
			feature: Self.graphPath(generated: Self.graphGeneratedCode(replacing: ["e: a": "e: nil"])),
			knownRight: Self.graphPath(generated: Self.graphGeneratedCode()),
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("A()")],
			exempting: [DifferentialValueDifference(probe: "Root()", path: ["<1> Root", "e"], feature: "e: nil", knownRight: "e: <2> A (seen, first at <1> Root > a)")],
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Graph fuzzer

	@Test
	func fixture_storesEveryParameter_whenAskedTo_forSeed35() {
		let fixture = GraphFuzzerGenerator.fixture(forSeed: 35, storingEveryParameter: true)

		// The extension's `instantiate(…)` stores each parameter, the received one, the default-valued ones, and the
		// unlabeled one, so the comparator sees the values the generated call passes and the defaults it leaves in place.
		// The type stores a creation stamp too, as every class of the graph does.
		#expect(fixture.swiftFileContent.last == """
		@Instantiable(generateMock: true)
		extension S35_Ext: Instantiable {
			public static func instantiate(t4: S35_T6, title: String = "default", retryCount: Int = 3, pollInterval: @autoclosure @escaping @Sendable () -> Int = 3, _ note: String = "") -> S35_Ext {
				S35_Ext(t4: t4, title: title, retryCount: retryCount, note: note)
			}
		}

		public final class S35_Ext {
			let differentialValueCreationStamp = S35_CreationStamp.next()

			public init(t4: S35_T6, title: String, retryCount: Int, note: String) {
				self.t4 = t4
				self.title = title
				self.retryCount = retryCount
				self.note = note
			}

			public let t4: S35_T6
			public let title: String
			public let retryCount: Int
			public let note: String
		}

		""")
		#expect(GraphFuzzerGenerator.fixture(forSeed: 35).swiftFileContent.last == """
		@Instantiable(generateMock: true)
		extension S35_Ext: Instantiable {
			public static func instantiate(t4: S35_T6, title: String = "default", retryCount: Int = 3, pollInterval: @autoclosure @escaping @Sendable () -> Int = 3, _ note: String = "") -> S35_Ext {
				S35_Ext()
			}
		}

		public final class S35_Ext {
			public init() {}
		}

		""")
	}

	@Test
	func fixture_declaresTheCreationStampCounterInTheFirstFile_whenItStoresEveryParameter_forSeed35() {
		let fixture = GraphFuzzerGenerator.fixture(forSeed: 35, storingEveryParameter: true)

		// Every class stores a stamp from the graph's one counter, a class without a body among them, so that the
		// comparator sees an instance a lazily instantiated wrapper's closure captures, built before the wrapper.
		#expect(fixture.swiftFileContent.first == """
		@Instantiable(isRoot: true)
		public final class S35_Root0: Instantiable {
			let differentialValueCreationStamp = S35_CreationStamp.next()

			public init(anyT0Builder: ErasedInstantiator<S35_T3, S35_AnyT0>, t4_S35_T6: S35_Leaf, t6Builder: Instantiator<S35_T6>, service: S35_Service) {
				self.anyT0Builder = anyT0Builder
				self.t4_S35_T6 = t4_S35_T6
				self.t6Builder = t6Builder
				self.service = service
			}

			@Instantiated(fulfilledByType: "S35_T0", erasedToConcreteExistential: true) let anyT0Builder: ErasedInstantiator<S35_T3, S35_AnyT0>
			@Instantiated let t4_S35_T6: S35_Leaf
			@Instantiated let t6Builder: Instantiator<S35_T6>
			@Instantiated let service: S35_Service
		}

		public final class S35_Value: Instantiable {
			let differentialValueCreationStamp = S35_CreationStamp.next()
		}

		public enum S35_CreationStamp {
			nonisolated(unsafe) private static var lastStamp = 0

			public static func next() -> Int {
				lastStamp += 1
				return lastStamp
			}
		}

		""")
	}

	@Test
	func fixture_storesEveryParameterInAnUncheckedSendableType_whenAMixedGraphsExtensionReceivesAWrapperThatIsNotSendable_forSeed296() {
		let fixture = GraphFuzzerGenerator.fixture(forSeed: 296, storingEveryParameter: true)

		// The graph mixes `Sendable` and non-`Sendable` wrappers, and `instantiate(…)` receives an `Instantiator`, which
		// is not `Sendable`: a `Sendable` type cannot store it.
		#expect(fixture.swiftFileContent.last == """
		@Instantiable
		extension S296_Ext: Instantiable {
			public static func instantiate(t3Builder: Instantiator<S296_T3>, retryCount: Int = 3, pollInterval: @autoclosure @escaping @Sendable () -> Int = 3, _ note: String = "") -> S296_Ext {
				S296_Ext(t3Builder: t3Builder, retryCount: retryCount, note: note)
			}
		}

		public final class S296_Ext: @unchecked Sendable {
			let differentialValueCreationStamp = S296_CreationStamp.next()

			public init(t3Builder: Instantiator<S296_T3>, retryCount: Int, note: String) {
				self.t3Builder = t3Builder
				self.retryCount = retryCount
				self.note = note
			}

			public let t3Builder: Instantiator<S296_T3>
			public let retryCount: Int
			public let note: String
		}

		""")
		#expect(GraphFuzzerGenerator.fixture(forSeed: 296).swiftFileContent.last == """
		@Instantiable
		extension S296_Ext: Instantiable {
			public static func instantiate(t3Builder: Instantiator<S296_T3>, retryCount: Int = 3, pollInterval: @autoclosure @escaping @Sendable () -> Int = 3, _ note: String = "") -> S296_Ext {
				S296_Ext()
			}
		}

		public final class S296_Ext: Sendable {
			public init() {}
		}

		""")
	}

	@Test
	func fixture_storesDefaultValuedInitializerParameter_whenAskedTo_forSeed17() {
		// Seed 17's graph is the first with the `Sendable` builder motif, whose owner takes a default-valued `formatter` and
		// a closure default that is `@Sendable` only inside it, `handler`, which no stamp stores.
		let ownerSource = { (storingEveryParameter: Bool) in
			GraphFuzzerGenerator.fixture(forSeed: 17, storingEveryParameter: storingEveryParameter).swiftFileContent.first { $0.contains("class S17_T8:") }
		}

		// Each class the file declares also stores a creation stamp.
		#expect(ownerSource(true) == """
		@Instantiable
		public final class S17_T8: Instantiable, S17_T8Protocol {
			let differentialValueCreationStamp = S17_CreationStamp.next()

			public init(t9: S17_T9, formatter: S17_Formatter = S17_Formatter(), handler: @escaping (@Sendable () -> Void) -> Void = { _ in }) {
				self.t9 = t9
				self.formatter = formatter
			}

			@Instantiated let t9: S17_T9
			let formatter: S17_Formatter
		}

		public protocol S17_T8Protocol: AnyObject {}

		public final class S17_AnyT8 {
			let differentialValueCreationStamp = S17_CreationStamp.next()

			public init(_ value: S17_T8) {
				self.value = value
			}

			public let value: S17_T8
		}

		public final class S17_Formatter {
			let differentialValueCreationStamp = S17_CreationStamp.next()

			public init() {}
		}

		""")
		#expect(ownerSource(false) == """
		@Instantiable
		public final class S17_T8: Instantiable, S17_T8Protocol {
			public init(t9: S17_T9, formatter: S17_Formatter = S17_Formatter(), handler: @escaping (@Sendable () -> Void) -> Void = { _ in }) {
				self.t9 = t9
			}

			@Instantiated let t9: S17_T9
		}

		public protocol S17_T8Protocol: AnyObject {}

		public final class S17_AnyT8 {
			public init(_ value: S17_T8) {
				self.value = value
			}

			public let value: S17_T8
		}

		public final class S17_Formatter {
			public init() {}
		}

		""")
	}

	@Test
	func fixture_drawsTheSameGraph_whetherOrNotItStoresEveryParameter_forEverySmokeAndKnownIssueSeed() {
		// Storing every parameter changes only how a type is written, never what the seed draws: the declarations SafeDI
		// reads are the same, so the tool's verdict and generated code are too, and the base corpus pins do not move.
		for seed in SafeDIToolGraphFuzzerTests.smokeSeeds + SafeDIToolGraphFuzzerTests.knownIssues.flatMap(\.seeds) {
			let fixture = GraphFuzzerGenerator.fixture(forSeed: seed)
			let storingFixture = GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true)
			#expect(fixture.fileNames == storingFixture.fileNames)
			#expect(fixture.swiftFileContent.map(Self.declarationsSafeDIReads(in:)) == storingFixture.swiftFileContent.map(Self.declarationsSafeDIReads(in:)), "Seed \(seed)")
		}
	}

	/// The fixture of each of these seeds compiles when it stores no parameter: the long run compiles every corpus
	/// fixture, on its own when the tool rejects the graph, and none fails as a fixture that does not compile.
	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode), arguments: 0..<Self.storingFixtureCompilationPartCount)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func fixture_compilesWhenItStoresEveryParameter_forEachSmokeKnownIssueAndMixedGraphSeed(part: Int) async throws {
		let seeds = Array(Set(SafeDIToolGraphFuzzerTests.smokeSeeds + SafeDIToolGraphFuzzerTests.knownIssues.flatMap(\.seeds) + Self.mixedGraphSeedsWhoseExtensionReceivesAWrapperThatIsNotSendable)).sorted()
		let seedsOfPart = seeds.enumerated().filter { $0.offset % Self.storingFixtureCompilationPartCount == part }.map(\.element)

		// Each fixture is compiled on its own: the tool reads the same declarations from it, so the code it generates is
		// the same as for the fixture that stores no parameter.
		let failures = try await GraphFuzzerOracle.compilationFailures(of: seedsOfPart.map { seed in
			GraphFuzzerToolRuns(fixture: GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true), firstOutcome: .rejected(diagnostics: ""), secondOutcome: .rejected(diagnostics: ""))
		})

		#expect(failures.isEmpty, "\(failures.values.map(\.details))")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare_seesADefaultTheGeneratedCallLeavesInPlace_onlyWhenTheFuzzersFixtureStoresEveryParameter() async throws {
		// Seed 0's extension-based type takes `title: String = "default"`, a root's tree builds it, and the tool accepts
		// the graph. The feature path's fixture declares another default, which a generated call leaves in place.
		let fixture = GraphFuzzerGenerator.fixture(forSeed: 0)
		let storingFixture = GraphFuzzerGenerator.fixture(forSeed: 0, storingEveryParameter: true)
		func path(of fixture: GraphFuzzerFixture, replacingDefault: Bool) async throws -> (path: DifferentialValuePath, probes: [DifferentialValueProbe]) {
			let generatedFiles = try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: []).generatedFiles
			#expect(!generatedFiles.isEmpty, "Seed 0 is expected to be accepted")
			let path = DifferentialValuePath(fixture: fixture, generatedFiles: generatedFiles)
			let probes = fixture.differentialValueProbes(generatedFiles: generatedFiles)
			guard replacingDefault else { return (path, probes) }
			return (DifferentialValuePath(modules: path.modules.map { module in
				var module = module
				module.fixtureFiles = module.fixtureFiles.mapValues { $0.replacingOccurrences(of: "title: String = \"default\"", with: "title: String = \"other\"") }
				return module
			}), probes)
		}
		let knownRight = try await path(of: fixture, replacingDefault: false)
		#expect(knownRight.probes == [DifferentialValueProbe("S0_Root0()"), DifferentialValueProbe("S0_Root1()"), DifferentialValueProbe("S0_Root2()"), DifferentialValueProbe("S0_Ext.mock()"), DifferentialValueProbe("S0_HomeHub.mock()"), DifferentialValueProbe("S0_HomeScreen.mock()"), DifferentialValueProbe("S0_Service.mock()"), DifferentialValueProbe("S0_TupleHost.mock()"), DifferentialValueProbe("S0_WrapKindsHost.mock()")])

		let blindComparison = try await DifferentialValueOracle.compare(
			feature: try path(of: fixture, replacingDefault: true).path,
			knownRight: knownRight.path,
			probes: knownRight.probes,
			filesToDelete: &filesToDelete,
		)
		let comparison = try await DifferentialValueOracle.compare(
			feature: try path(of: storingFixture, replacingDefault: true).path,
			knownRight: try path(of: storingFixture, replacingDefault: false).path,
			probes: knownRight.probes,
			filesToDelete: &filesToDelete,
		)

		#expect(try #require(blindComparison).differences.isEmpty)
		// The generated mock's `title` parameter carries the default the tool read, so the mock builds the same value in
		// both paths: only the roots, whose trees build the type with `instantiate(…)`'s own default, differ.
		let differences = try #require(comparison).differences
		#expect(differences == ["S0_Root0", "S0_Root1", "S0_Root2"].map { root in
			DifferentialValueDifference(probe: "\(root)()", path: ["<1> \(root)", "anyT2", "value", "ext", "title"], feature: "title: String \"other\"", knownRight: "title: String \"default\"")
		})
	}

	@Test
	func differentialValueProbes_listEachRootAndEachMockWithoutRequiredParameters_forAFixtureTheToolGeneratesCodeFor() async throws {
		let fixture = GraphFuzzerFixture(seed: 7, swiftFileContent: [
			"@Instantiable(isRoot: true)\npublic final class S7_Root0: Instantiable {\n\tpublic init() {}\n}\n",
			"@Instantiable(isRoot: true)\npublic final class S7_Root1: Instantiable {\n\tpublic init() {}\n}\n",
			// A mock that takes no parameters, one whose only parameter is required, and one whose parameter has a default.
			"@Instantiable(generateMock: true)\npublic final class S7_T0: Instantiable {\n\tpublic init() {}\n}\n",
			"@Instantiable(generateMock: true)\npublic final class S7_T1: Instantiable {\n\tpublic init(name: String) {\n\t\tself.name = name\n\t}\n\n\t@Forwarded let name: String\n}\n",
			"@Instantiable(generateMock: true)\npublic final class S7_T2: Instantiable {\n\tpublic init(title: String = \"default\") {}\n}\n",
		])

		let generatedFiles = try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: []).generatedFiles

		#expect(fixture.differentialValueProbes(generatedFiles: generatedFiles) == [
			DifferentialValueProbe("S7_Root0()"),
			DifferentialValueProbe("S7_Root1()"),
			DifferentialValueProbe("S7_T0.mock()"),
			DifferentialValueProbe("S7_T2.mock()"),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func differentialValueProbes_buildRetainHomeThroughBuilderTakingForwardedValue_whenRetainLeafsPlaceForwardsATicket() async throws {
		// Seed 25 holds `RetainLeaf`'s place in a `SendableErasedInstantiator<Int, any S25_RetainApi>`, which `RetainLive` fills
		// forwarding `retainTicket`: the readable initializer takes the wrapper's `Builder`, which the probe's builder takes
		// the ticket through.
		let fixture = GraphFuzzerGenerator.fixture(forSeed: 25, features: [.generateDependencyTree])
		#expect(GraphFuzzerFeature.seamDrawFeatures(of: fixture).contains(.retentionSeamValueBeforeBuilderForwardingPlace))

		let generatedFiles = try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: []).generatedFiles

		#expect(fixture.differentialValueProbes(generatedFiles: generatedFiles).filter { $0.name.hasSuffix(GraphFuzzerFixture.handWrittenBuilderProbeNameSuffix) } == [
			DifferentialValueProbe(
				name: "S25_RetainHome built through a hand-written builder",
				expression: "S25_RetainHome(s25_RetainLive_S25_RetainApiSendableBuilder: { ticket in S25_RetainLive(retainTicket: ticket) })",
				knownRightExpression: "differentialValue(heldBy: S25_RetainRoot()) { $0.retainHome }",
			),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func differentialValueProbes_buildRetainHomeThroughBuilderTakingForwardedValue_whenRetainHomeHoldsInnerSeamPassingUpPlaceThatForwards() async throws {
		// Seed 24's `RetainHome` holds `RetainInnerDetail`, a seam that passes up its place, which forwards `retainTicket`:
		// `RetainHome`'s readable initializer takes the wrapper's `Builder` for the place, in the builder struct every place of
		// a seam is handed through, so the probe's builder takes the ticket.
		let fixture = GraphFuzzerGenerator.fixture(forSeed: 24, features: [.generateDependencyTree])
		#expect(GraphFuzzerFeature.seamDrawFeatures(of: fixture).isSuperset(of: [.retentionSeamValueBeforeBuilderForwardingPlace, .retentionSeamValueBeforeBuilderInnerSeam]))

		let generatedFiles = try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: []).generatedFiles

		#expect(!generatedFiles.isEmpty, "Seed 24 is expected to be accepted")
		#expect(fixture.differentialValueProbes(generatedFiles: generatedFiles).filter { $0.name.hasSuffix(GraphFuzzerFixture.handWrittenBuilderProbeNameSuffix) } == [
			DifferentialValueProbe(
				name: "S24_RetainHome built through a hand-written builder",
				expression: "S24_RetainHome(s24_RetainLive_S24_RetainApiSendableBuilder: { ticket in S24_RetainLive(retainTicket: ticket) })",
				knownRightExpression: "differentialValue(heldBy: S24_RetainRoot()) { $0.retainHome }",
			),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func optionalOverrideProbes_handEachMockItsRequiredAndItsOptionalValues_whenItTakesAnOptionalValue() async throws {
		let generatedFiles = try await GraphFuzzerOracle.toolRuns(of: Self.requiredValueBesideOptionalOverrideFixture, renamings: []).generatedFiles

		// The row’s mock takes no optional value, and the lamp’s requires one the harness has no sample of.
		#expect(Self.requiredValueBesideOptionalOverrideFixture.optionalOverrideProbes(generatedFiles: generatedFiles) == [
			DifferentialValueProbe(
				name: "S7_Screen.mock(token_S7_Token: safeDIOverrides: token:)",
				expression: "S7_Screen.mock(token_S7_Token: differentialValueSample(S7_Token(), named: \"token_S7_Token\"), safeDIOverrides: .init(token: differentialValueSample(S7_Token(), named: \"token\")))",
			),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, Self.compilesGeneratedCode))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func optionalOverrideProbes_reportOverrideThatReachesNoReceiver_whenMockHandsTheRequiredValueInItsPlace() async throws {
		let fixture = Self.requiredValueBesideOptionalOverrideFixture
		let mockFileName = "S7_Screen+SafeDIMock.swift"
		let knownRight = try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: []).generatedFiles
		let mockFile = try #require(knownRight[mockFileName])
		let readsOverride = "S7_Screen(token: token,"
		try #require(mockFile.contains(readsOverride), "\(mockFile)")
		var feature = knownRight
		feature[mockFileName] = mockFile.replacingOccurrences(of: readsOverride, with: "S7_Screen(token: token_S7_Token,")
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}

		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixture: fixture, generatedFiles: feature),
			knownRight: DifferentialValuePath(fixture: fixture, generatedFiles: knownRight),
			probes: fixture.optionalOverrideProbes(generatedFiles: knownRight),
			filesToDelete: &filesToDelete,
		)

		#expect(try #require(comparison).differences.map(\.description) == [
			"""
			probe `S7_Screen.mock(token_S7_Token: safeDIOverrides: token:)` at <1> S7_Screen > token:
			  feature:     token: <2> S7_Token (sample token_S7_Token)
			  known right: token: <2> S7_Token (sample token)
			""",
			"""
			probe `S7_Screen.mock(token_S7_Token: safeDIOverrides: token:)` at <1> S7_Screen > store > token:
			  feature:     token: <2> S7_Token (seen, first at <1> S7_Screen > token)
			  known right: token: <4> S7_Token (sample token_S7_Token)
			""",
		])
	}

	// MARK: Private

	private static let compilesGeneratedCode: Comment = "The comparator compiles and runs generated code, which SAFEDI_SKIP_COMPILE_CHECK skips"

	/// A mock that takes `token`, which the screen receives only if available, and requires `token_S7_Token`, which it can’t
	/// build for the store, beside one without optional values and one that requires a value the harness has no sample of, a protocol’s that asks
	/// for a property.
	private static let requiredValueBesideOptionalOverrideFixture = GraphFuzzerFixture(seed: 7, swiftFileContent: [
		"@Instantiable(generateMock: true)\npublic final class S7_Screen: Instantiable {\n\tpublic init(token: S7_Token?, store: S7_Store, row: S7_Row) {\n\t\tself.token = token\n\t\tself.store = store\n\t\tself.row = row\n\t}\n\n\t@Received(onlyIfAvailable: true) let token: S7_Token?\n\t@Instantiated let store: S7_Store\n\t@Instantiated let row: S7_Row\n}\n",
		"@Instantiable\npublic final class S7_Store: Instantiable {\n\tpublic init(token: S7_Token) {\n\t\tself.token = token\n\t}\n\n\t@Instantiated let token: S7_Token\n}\n\npublic final class S7_Token {\n\tpublic init() {}\n}\n\npublic protocol S7_Bulb {\n\tvar watts: Int { get }\n}\n",
		"@Instantiable(generateMock: true)\npublic final class S7_Row: Instantiable {\n\tpublic init() {}\n}\n",
		"@Instantiable(generateMock: true)\npublic final class S7_Lamp: Instantiable {\n\tpublic init(bulb: any S7_Bulb, token: S7_Token?) {\n\t\tself.bulb = bulb\n\t\tself.token = token\n\t}\n\n\t@Received let bulb: any S7_Bulb\n\t@Received(onlyIfAvailable: true) let token: S7_Token?\n}\n",
	])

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

	/// A root that builds two siblings and makes and reads its lazy value itself, in the order `initializerBody` spells.
	private static func readLazyValuePath(initializerBody: String) -> DifferentialValuePath {
		DifferentialValuePath(
			fixtureFiles: ["Root.swift": """
			import SafeDI
			\(stampCounter)
			public final class A {
			    public init() {}
			    \(stampProperty)
			}
			public final class B {
			    public init(d: D) {
			        self.d = d
			    }
			    public let d: D
			    \(stampProperty)
			}
			public final class C {
			    public init() {}
			    \(stampProperty)
			}
			public final class D {
			    public init() {}
			    \(stampProperty)
			}
			public final class Root {
			    public init(a: A, lazyB: LazilyInstantiated<B>, c: C) {
			        self.a = a
			        self.lazyB = lazyB
			        self.c = c
			    }
			    public let a: A
			    public let lazyB: LazilyInstantiated<B>
			    public let c: C
			    \(stampProperty)
			}
			"""],
			generatedFiles: ["Root+Make.swift": "import SafeDI\nextension Root {\n    convenience init() {\n        \(initializerBody)\n        self.init(a: a, lazyB: lazyB, c: c)\n    }\n}\n"],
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

	/// A screen with a lazily instantiated lamp, made two ways in one path: as `featureBody` says, and without a read of the
	/// lamp. The pair ignores whether an instance was read already.
	private static func earlyReadGraph(stampsInstances: Bool, standsBesideRecords: Bool = false, featureBody: String) -> DifferentialValueGraph {
		let stamp = stampsInstances ? stampProperty : ""
		return DifferentialValueGraph(
			name: "Screen",
			path: DifferentialValuePath(
				fixtureFiles: ["Screen.swift": """
				\(stampCounter)
				public final class Lamp {
				    public init(name: String = "lamp") {
				        self.name = name
				    }
				    public let name: String
				    \(stamp)
				}
				public final class Shade {
				    public init() {}
				    \(stamp)
				}
				public final class Screen {
				    public init(shade: Shade, lamp: LazilyInstantiated<Lamp>) {
				        self.shade = shade
				        self.lamp = lamp
				    }
				    public let shade: Shade
				    public let lamp: LazilyInstantiated<Lamp>
				    \(stamp)
				}
				"""],
				generatedFiles: ["Screen+Make.swift": """
				extension Screen {
				    static func feature() -> Screen {
				        \(featureBody)
				    }

				    static func knownRight() -> Screen {
				        Screen(shade: Shade(), lamp: LazilyInstantiated { Lamp() })
				    }
				}
				"""],
			),
			probePairs: [DifferentialValueProbePair(name: "Screen.feature()", featureExpression: standsBesideRecords ? "(Screen.feature(), [\"lamp\"])" : "Screen.feature()", knownRightExpression: standsBesideRecords ? "(Screen.knownRight(), [\"lamp\"])" : "Screen.knownRight()", ignoresWhetherInstancesWereRead: true)],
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
	private static func loopDifferences(ofFeatureInitializerBody initializerBody: String, probe: DifferentialValueProbe = DifferentialValueProbe("Root()"), filesToDelete: inout [URL]) async throws -> [DifferentialValueDifference] {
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
			probes: [probe],
			limits: .loopsOfBuildersFuzzerGraph,
			filesToDelete: &filesToDelete,
		)).differences
	}

	/// A probe of a loop's `T1` that one path builds by hand and the other takes from the `Root` it builds, as the probe of
	/// the retention draw's `RetainHome` does. `featureStatement` runs whenever the hand-written path builds a `T2`, and
	/// `knownRightStatement` after the other path built its `Root`.
	private static func probeOfALoopTakenFromItsRoot(inFeatureT2Builder featureStatement: String = "", besideTheRoot knownRightStatement: String = "") -> DifferentialValueProbe {
		DifferentialValueProbe(
			name: "T1",
			expression: """
			{
			    let a = A()
			    var t2Builder: Instantiator<T2>!
			    let t1Builder = Instantiator<T1> { T1(a: a, t2Builder: t2Builder) }
			    t2Builder = Instantiator<T2> { \(featureStatement)return T2(a: a, t1Builder: t1Builder) }
			    return t1Builder.instantiate()
			}()
			""",
			knownRightExpression: "differentialValue(heldBy: Root()) { root in \(knownRightStatement)return root.t1 }",
		)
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
