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

/// A library that fills a library’s place with a library whose own place it fills too, and so on: the innermost library’s
/// place is left open for the app’s module, which has to reach it through every fill.
struct SafeDIToolSeamFillFilledItselfTests: ~Copyable {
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

	@Test(arguments: apps, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsThePlaceOfTheInnermostLibrary_whenFillsPlaceIsFilledToo(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesFillALevelOfItsOwn_whenFillsPlaceIsFilledToo() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.app("").modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["Upper"]?.generatedFiles["Upper.swift"] == generatedFileHeader + """
		#if canImport(Base)
		import Base
		#endif
		#if canImport(FirstModule)
		import FirstModule
		#endif
		#if canImport(SecondModule)
		import SecondModule
		#endif

		extension Caller {
		    public typealias __safeDI_PlaceOptionalBuilt = (any Place)?

		    nonisolated public enum SafeDIScope_PlaceOptional {
		        nonisolated public struct outer_firstBuilder_Values {}

		        nonisolated public enum FirstFill_Scope {
		            nonisolated public struct first_secondBuilder_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let first_secondBuilder: (first_secondBuilder_Values) -> __safeDI_FirstModule_FirstFill.__safeDI_SecondCarrier<__safeDI_SecondModule_SecondFill.__safeDI_PlaceOptionalCarrier<__safeDI_Built>>

		                public init(first_secondBuilder: @escaping (first_secondBuilder_Values) -> __safeDI_FirstModule_FirstFill.__safeDI_SecondCarrier<__safeDI_SecondModule_SecondFill.__safeDI_PlaceOptionalCarrier<__safeDI_Built>>) {
		                    self.first_secondBuilder = first_secondBuilder
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let outer_firstBuilder: (outer_firstBuilder_Values) -> __safeDI_Base_Outer.__safeDI_FirstCarrier<SafeDIScope_PlaceOptional.FirstFill_Scope.__safeDI_Builder<__safeDI_Built>>

		            public init(outer_firstBuilder: @escaping (outer_firstBuilder_Values) -> __safeDI_Base_Outer.__safeDI_FirstCarrier<SafeDIScope_PlaceOptional.FirstFill_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                self.outer_firstBuilder = outer_firstBuilder
		            }
		        }
		    }

		    // SafeDI counts `Place` as `public`: no module it reads declares it narrower. If `Place` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_placeOptionalBuilder: SafeDIScope_PlaceOptional.__safeDI_Builder<__safeDI_PlaceOptionalBuilt>) {
		        @inline(never) func __safeDI_firstBuilder(up: __safeDI_Base_Outer.__safeDI_FirstCarrier<SafeDIScope_PlaceOptional.FirstFill_Scope.__safeDI_Builder<(any Place)?>>) -> __safeDI_Base_Outer.__safeDI_FirstCarrier<__safeDI_Base_Outer.__safeDI_FirstBuilt> {
		            .init(first: { __safeDI_first(up: up.first().first_secondBuilder(SafeDIScope_PlaceOptional.FirstFill_Scope.first_secondBuilder_Values())) })
		        }
		        @inline(never) func __safeDI_first(up: __safeDI_FirstModule_FirstFill.__safeDI_SecondCarrier<__safeDI_SecondModule_SecondFill.__safeDI_PlaceOptionalCarrier<(any Place)?>>) -> FirstFill {
		            _ = FirstFill.__safeDI_FirstFill_B4376CE352423B02.self // If this line does not compile, compile the code SafeDI generates for module FirstModule into FirstModule: under Bazel, add FirstModule’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return FirstFill(__safeDI_secondBuilder: __safeDI_secondBuilder(up: up))
		        }
		        @inline(never) func __safeDI_secondBuilder(up: __safeDI_FirstModule_FirstFill.__safeDI_SecondCarrier<__safeDI_SecondModule_SecondFill.__safeDI_PlaceOptionalCarrier<(any Place)?>>) -> __safeDI_FirstModule_FirstFill.__safeDI_SecondCarrier<any Second> {
		            .init(second: { __safeDI_second(up: up.second()) })
		        }
		        @inline(never) func __safeDI_second(up: __safeDI_SecondModule_SecondFill.__safeDI_PlaceOptionalCarrier<(any Place)?>) -> SecondFill {
		            _ = SecondFill.__safeDI_SecondFill_C89FF17F4E65AC1A.self // If this line does not compile, compile the code SafeDI generates for module SecondModule into SecondModule: under Bazel, add SecondModule’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return SecondFill(__safeDI_placeOptionalBuilder: up)
		        }
		        @inline(never) func __safeDI_outer(up: __safeDI_Base_Outer.__safeDI_FirstCarrier<SafeDIScope_PlaceOptional.FirstFill_Scope.__safeDI_Builder<(any Place)?>>) -> Outer {
		            _ = Outer.__safeDI_Outer_44738787B5F1EF5A.self // If this line does not compile, compile the code SafeDI generates for module Base into Base: under Bazel, add Base’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Outer(__safeDI_firstBuilder: __safeDI_firstBuilder(up: up))
		        }
		        let outer: Outer = __safeDI_outer(up: __safeDI_placeOptionalBuilder.outer_firstBuilder(SafeDIScope_PlaceOptional.outer_firstBuilder_Values()))
		        self.init(outer: outer)
		    }

		    /// For code you write that gives no `placeOptionalBuilder`: every place that it builds is `nil`.
		    /// To give it, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`, and call the initializer that takes it.
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_noScope_Caller_SafeDIScope_PlaceOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Upper_Caller.SafeDIScope_PlaceOptional.__safeDI_Builder<__safeDI_Built> {
		            .init(outer_firstBuilder: { _ in __safeDI_noScope_Outer_SafeDICarrierScope_First({ __safeDI_noScope_Caller_SafeDIScope_PlaceOptional_FirstFill_Scope(__safeDI_builder) }) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Outer_SafeDICarrierScope_First<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Base_Outer.__safeDI_FirstCarrier<__safeDI_Built> {
		            .init(first: { __safeDI_builder() })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Caller_SafeDIScope_PlaceOptional_FirstFill_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Upper_Caller.SafeDIScope_PlaceOptional.FirstFill_Scope.__safeDI_Builder<__safeDI_Built> {
		            .init(first_secondBuilder: { _ in __safeDI_noScope_FirstFill_SafeDICarrierScope_Second({ __safeDI_noScope_SecondFill_SafeDICarrierScope_PlaceOptional(__safeDI_builder) }) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_FirstFill_SafeDICarrierScope_Second<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_FirstModule_FirstFill.__safeDI_SecondCarrier<__safeDI_Built> {
		            .init(second: { __safeDI_builder() })
		        }
		        @Sendable nonisolated func __safeDI_noScope_SecondFill_SafeDICarrierScope_PlaceOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_SecondModule_SecondFill.__safeDI_PlaceOptionalCarrier<__safeDI_Built> {
		            .init(place: { __safeDI_builder() })
		        }
		        self.init(__safeDI_placeOptionalBuilder: __safeDI_noScope_Caller_SafeDIScope_PlaceOptional({ nil }))
		    }
		}

		public typealias __safeDI_Upper_Caller = Caller

		extension Caller {
		    public enum __safeDI_Caller_C2D9C201A999DD9B {}
		}
		""")
	}

	/// SafeDI 2.4.6 never asked the app for a place inside a fill’s own fill, and gave it `nil`. Where the app’s type for the
	/// place reads what nothing hands it, a place built only if available is still `nil`, and a required one an error, as below.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceNil_whenValueOfTheOuterFillIsReadBehindSendableInnerBuilder(reversed: Bool) async throws {
		try await assertPlaceIsLeftNil(in: Self.valueBehindSendableInnerBuilder(isRequired: false), reversed: reversed)
	}

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceNil_whenInnerFillDoesNotReceiveWhatTheOuterFillHolds(isReceivedFromCaller: Bool, isReadOnlyIfAvailable: Bool) async throws {
		try await assertPlaceIsLeftNil(in: Self.stampTheInnerFillDoesNotReceive(isReceivedFromCaller: isReceivedFromCaller, isReadOnlyIfAvailable: isReadOnlyIfAvailable, isRequired: false), reversed: false)
	}

	/// The caller’s code would have to capture the value in the `@Sendable` function that builds the inner fill, in every app,
	/// also where nothing reads it. So the app is told how to have the value handed on, as where one library builds both types.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsDeclarationBoundOnPath_whenValueOfTheOuterFillIsReadBehindSendableInnerBuilder() async {
		let app = Self.valueBehindSendableInnerBuilder(isRequired: true)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):10:5: error: `Live` receives `value: Value`, which `FirstFill` builds above `Caller`’s call of `SecondFill`, but `Caller` passes the builder for `SecondFill`’s `place: any Place` (`place` of `placeBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let value: Value` on `SecondFill`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Place` in module `Upper` or a module it lists among its SafeDI dependencies, so `Caller` fills the builder itself.
			\(fixtures["FirstModule"]!["FirstModule.swift"]):9:5: note: `FirstFill` declares `value: Value` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The outer fill builds the stamp, or receives it from the caller, and the inner fill doesn’t receive it, so nothing hands
	/// it to the innermost value, whether that needs it or takes it only if available.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsDeclarationBoundOnPath_whenInnerFillDoesNotReceiveWhatTheOuterFillHolds(isReceivedFromCaller: Bool, isReadOnlyIfAvailable: Bool) async {
		let app = Self.stampTheInnerFillDoesNotReceive(isReceivedFromCaller: isReceivedFromCaller, isReadOnlyIfAvailable: isReadOnlyIfAvailable, isRequired: true)
		let receive = isReadOnlyIfAvailable ? "@Received(onlyIfAvailable: true) let stamp: Stamp?" : "@Received let stamp: Stamp"
		let holder = isReceivedFromCaller ? "`Caller` builds where it calls `SecondFill`" : "`FirstFill` builds above `Caller`’s call of `SecondFill`"
		let notHandedOn = isReceivedFromCaller ? "`Caller`’s values" : "that value"
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			let declaration = isReceivedFromCaller ? "\(fixtures["Upper"]!["Upper.swift"]):12:5: note: `Caller`" : "\(fixtures["FirstModule"]!["FirstModule.swift"]):9:5: note: `FirstFill`"
			return """
			\(fixtures["App"]!["App.swift"]):10:5: error: `Live` receives `stamp: Stamp\(isReadOnlyIfAvailable ? "?" : "")`, which \(holder), but `Caller` passes the builder for `SecondFill`’s `place: any Place` (`place` of `placeBuilder`) on from its own caller, which cannot hand it \(notHandedOn). Declare `\(receive)` on `SecondFill`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Place` in module `Upper` or a module it lists among its SafeDI dependencies, so `Caller` fills the builder itself.
			\(declaration) declares `stamp: Stamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The caller’s code and `.safedi`, and the work of generating it, are what a chain takes beyond the libraries beneath the
	/// caller, which are counted without it.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsWithTheChain_whenEachFillsPlaceIsFilledToo() async throws {
		var functions = [Int]()
		var codeBytes = [Int]()
		var moduleInfoBytes = [Int]()
		var work = [[GenerationWork.Step: Int]]()
		for length in [4, 8, 16] {
			let modules = Self.chain(of: length)
			let whole = try await countedOutput(of: modules)
			let beneath = try await countedOutput(of: modules.dropLast())
			let caller = try #require(whole.output.modules["Caller"])
			let code = caller.generatedFiles.values.joined()
			functions.append(code.matches(of: /\b(?:func|init)\b/).count)
			codeBytes.append(code.utf8.count)
			let moduleInfoPath = try #require(caller.moduleInfoOutputPath)
			try moduleInfoBytes.append(#require(FileManager.default.contents(atPath: moduleInfoPath)).count)
			work.append(whole.work.merging(beneath.work, uniquingKeysWith: -))
		}
		// Each fill adds a level with one member, the function that builds it with the one that makes its builders, and the two
		// that give its level `nil` in the initializer kept for code people wrote.
		#expect(functions == [37, 69, 133])
		#expect(Self.growsNoFasterThanTheChain(codeBytes))
		#expect(Self.growsNoFasterThanTheChain(moduleInfoBytes))
		#expect(work.allSatisfy { $0[.bindingTypeBodies, default: 0] > 0 })
		// A fill’s tree holds the fills inside it, so `readingFillTrees` grows as the fills times their depth, as it does for the
		// calls of `SafeDIToolSeamCallGrowthTests`, and is held to its count.
		#expect(work.map { $0[.readingFillTrees] } == [64, 152, 424])
		// The path to a fill’s call holds each call around it. `Caller`’s builders are named twice, and each time follows each
		// path once.
		#expect(work.map { $0[.findingCallPathLevels] } == [20, 72, 272])
		let stepsHeldToTheirCounts: Set<GenerationWork.Step> = [.readingFillTrees, .findingCallPathLevels]
		#expect(GenerationWork.Step.allCases.filter { step in !stepsHeldToTheirCounts.contains(step) && !Self.growsNoFasterThanTheChain(work.map { $0[step, default: 0] }) } == [])
	}

	// MARK: Apps

	private static let apps = [
		app("two-fills"),
		app("two-fills-required", isRequired: true),
		app("three-fills-behind-builders", outer: [builder("first", of: "FirstFill", as: "First")], firstFill: [builder("second", of: "SecondFill", as: "Second")], secondFill: [builder("third", of: "ThirdFill", as: "Third")], thirdFill: [optionalPlace], opened: """
		let caller = Root().caller
		let second = (caller.outer.first.instantiate() as! FirstFill).second.instantiate() as! SecondFill
		return [(second.third.instantiate() as! ThirdFill).place, (second.third.instantiate() as! ThirdFill).place]
		"""),
		app("three-fills-behind-sendable-builders", outer: [builder("first", of: "FirstFill", as: "First", isSendable: true)], firstFill: [builder("second", of: "SecondFill", as: "Second", isSendable: true)], secondFill: ["@Instantiated public let third: any Third"], thirdFill: [optionalPlace], opened: """
		let caller = Root().caller
		let second = (caller.outer.first.instantiate() as! FirstFill).second.instantiate() as! SecondFill
		return [(second.third as! ThirdFill).place]
		"""),
		// The innermost value reads what the inner fill is forwarded.
		app("forwarding-inner-builder", firstFill: [builder("second", of: "SecondFill", forwarding: "Value", as: "Second")], secondFill: [forwardedValue, optionalPlace], live: [receivedValue], opened: """
		let second = (Root().caller.outer.first as! FirstFill).second
		return [(second.instantiate(Value()) as! SecondFill).place, (second.instantiate(Value()) as! SecondFill).place]
		"""),
		app("forwarding-sendable-inner-builder", outer: [builder("first", of: "FirstFill", as: "First", isSendable: true)], firstFill: [builder("second", of: "SecondFill", forwarding: "Value", as: "Second", isSendable: true)], secondFill: [forwardedValue, optionalPlace], live: [receivedValue], opened: """
		let second = (Root().caller.outer.first.instantiate() as! FirstFill).second
		return [(second.instantiate(Value()) as! SecondFill).place, (second.instantiate(Value()) as! SecondFill).place]
		"""),
		// The innermost value reads what the outer fill is forwarded, which only the caller has in hand where it builds that fill.
		app("forwarding-outer-builder", outer: [builder("first", of: "FirstFill", forwarding: "Value", as: "First")], firstFill: [forwardedValue, "@Instantiated public let second: any Second"], live: [receivedValue], opened: """
		let first = Root().caller.outer.first
		return [1, 2].map { ((first.instantiate(Value($0)) as! FirstFill).second as! SecondFill).place }
		"""),
		app("forwarding-sendable-outer-builder", outer: [builder("first", of: "FirstFill", forwarding: "Value", as: "First", isSendable: true)], firstFill: [forwardedValue, "@Instantiated public let second: any Second"], live: [receivedValue], opened: """
		let first = Root().caller.outer.first
		return [1, 2].map { ((first.instantiate(Value($0)) as! FirstFill).second as! SecondFill).place }
		"""),
		app("forwarding-outer-builder-around-inner-builder", outer: [builder("first", of: "FirstFill", forwarding: "Value", as: "First")], firstFill: [forwardedValue, builder("second", of: "SecondFill", as: "Second")], live: [receivedValue], opened: """
		let first = Root().caller.outer.first
		return [1, 2].map { ((first.instantiate(Value($0)) as! FirstFill).second.instantiate() as! SecondFill).place }
		"""),
		// The innermost value reads what the outer fill builds, or receives from the caller, and the inner fill receives too:
		// without that receive SafeDI refuses the app and asks for it.
		app("building-a-stamp", outer: [builder("first", of: "FirstFill", as: "First")], firstFill: ["@Instantiated public let stamp: Stamp", builder("second", of: "SecondFill", as: "Second")], secondFill: ["@Received public let stamp: Stamp", optionalPlace], live: ["@Received public let stamp: Stamp"], opened: stampedPlaces),
		app("building-a-stamp-read-only-if-available", outer: [builder("first", of: "FirstFill", as: "First")], firstFill: ["@Instantiated public let stamp: Stamp", builder("second", of: "SecondFill", as: "Second")], secondFill: ["@Received public let stamp: Stamp", optionalPlace], live: ["@Received(onlyIfAvailable: true) public let stamp: Stamp?"], opened: stampedPlaces),
		app("receiving-a-stamp", caller: ["@Instantiated public let stamp: Stamp", "@Instantiated public let outer: Outer"], outer: [builder("first", of: "FirstFill", as: "First")], firstFill: ["@Received public let stamp: Stamp", builder("second", of: "SecondFill", as: "Second")], secondFill: ["@Received public let stamp: Stamp", optionalPlace], live: ["@Received public let stamp: Stamp"], opened: stampedPlaces),
		app("receiving-a-stamp-read-only-if-available", caller: ["@Instantiated public let stamp: Stamp", "@Instantiated public let outer: Outer"], outer: [builder("first", of: "FirstFill", as: "First")], firstFill: ["@Received public let stamp: Stamp", builder("second", of: "SecondFill", as: "Second")], secondFill: ["@Received public let stamp: Stamp", optionalPlace], live: ["@Received(onlyIfAvailable: true) public let stamp: Stamp?"], opened: stampedPlaces),
		// Two of three fills are forwarded a value of one label: the nearest is the one to read.
		app("forwarding-one-label-twice", outer: [builder("first", of: "FirstFill", forwarding: "Value", as: "First")], firstFill: [forwardedValue, builder("second", of: "SecondFill", forwarding: "Value", as: "Second")], secondFill: [forwardedValue, "@Instantiated public let third: any Third"], thirdFill: [optionalPlace], live: [receivedValue], opened: """
		let first = Root().caller.outer.first
		return [1, 2].map { (((first.instantiate(Value($0)) as! FirstFill).second.instantiate(Value($0 + 10)) as! SecondFill).third as! ThirdFill).place }
		"""),
		// The outer fill has an open place of its own and two that are filled.
		app("places-beside-the-filled-ones", firstFill: [optionalPlace, builder("second", of: "SecondFill", as: "Second"), builder("third", of: "ThirdFill", as: "Third", isSendable: true)], thirdFill: [optionalPlace], opened: """
		let first = Root().caller.outer.first as! FirstFill
		return [first.place, (first.second.instantiate() as! SecondFill).place, (first.third.instantiate() as! ThirdFill).place]
		"""),
		// The outer fill opens its own place, and the one of the fill inside it, in `@Sendable` functions.
		app("sendable-place-builder-beside-the-filled-place", firstFill: [sendablePlaceBuilder, "@Instantiated public let second: any Second"], secondFill: [sendablePlaceBuilder], opened: """
		let first = Root().caller.outer.first as! FirstFill
		return [first.placeBuilder.instantiate(), first.placeBuilder.instantiate(), (first.second as! SecondFill).placeBuilder.instantiate()]
		"""),
		app("sendable-place-builder-reads-what-the-outer-fill-is-forwarded", outer: [builder("first", of: "FirstFill", forwarding: "Value", as: "First", isSendable: true)], firstFill: [forwardedValue, sendablePlaceBuilder, "@Instantiated public let second: any Second"], secondFill: [sendablePlaceBuilder], live: [receivedValue], opened: """
		let first = Root().caller.outer.first
		return [1, 2].flatMap { number in
			let fill = first.instantiate(Value(number)) as! FirstFill
			return [fill.placeBuilder.instantiate(), (fill.second as! SecondFill).placeBuilder.instantiate()]
		}
		"""),
		app("sendable-place-builder-reads-only-if-available-what-the-outer-fill-is-forwarded", outer: [builder("first", of: "FirstFill", forwarding: "Value", as: "First")], firstFill: [forwardedValue, builder("second", of: "SecondFill", as: "Second")], secondFill: [sendablePlaceBuilder], live: ["@Received(onlyIfAvailable: true) public let value: Value?"], opened: """
		let first = Root().caller.outer.first
		return [1, 2].map { ((first.instantiate(Value($0)) as! FirstFill).second.instantiate() as! SecondFill).placeBuilder.instantiate() }
		"""),
		app("sendable-place-builder-beneath-three-fills-reads-what-the-outermost-is-forwarded", outer: [builder("first", of: "FirstFill", forwarding: "Value", as: "First")], firstFill: [forwardedValue, sendablePlaceBuilder, "@Instantiated public let second: any Second"], secondFill: ["@Instantiated public let third: any Third"], thirdFill: [sendablePlaceBuilder], live: [receivedValue], opened: """
		let first = Root().caller.outer.first
		return [1, 2].flatMap { number in
			let fill = first.instantiate(Value(number)) as! FirstFill
			return [fill.placeBuilder.instantiate(), ((fill.second as! SecondFill).third as! ThirdFill).placeBuilder.instantiate()]
		}
		"""),
		app("sendable-place-builder-where-both-fills-are-forwarded-one-label", outer: [builder("first", of: "FirstFill", forwarding: "Value", as: "First")], firstFill: [forwardedValue, sendablePlaceBuilder, builder("second", of: "SecondFill", forwarding: "Value", as: "Second")], secondFill: [forwardedValue, sendablePlaceBuilder], live: [receivedValue], opened: """
		let first = Root().caller.outer.first
		return [1, 2].flatMap { number in
			let fill = first.instantiate(Value(number)) as! FirstFill
			return [fill.placeBuilder.instantiate(), (fill.second.instantiate(Value(number + 10)) as! SecondFill).placeBuilder.instantiate()]
		}
		"""),
		// Each fill is forwarded a value under a label of its own: the caller hands both to the place, or the outer one’s, which
		// doesn’t have to be `Sendable`, beside the one that is read.
		app("sendable-place-builder-reads-what-both-fills-are-forwarded", outer: [builder("first", of: "FirstFill", forwarding: "Value", as: "First", isSendable: true)], firstFill: [forwardedValue, builder("second", of: "SecondFill", forwarding: "Tag", as: "Second")], secondFill: [forwardedTag, sendablePlaceBuilder], live: [receivedValue, receivedTag], opened: """
		let first = Root().caller.outer.first
		return [1, 2].map { ((first.instantiate(Value($0)) as! FirstFill).second.instantiate(Tag($0 + 10)) as! SecondFill).placeBuilder.instantiate() }
		"""),
		app("sendable-place-builder-reads-what-the-inner-fill-is-forwarded-beside-a-session", outer: [builder("first", of: "FirstFill", forwarding: "Session", as: "First")], firstFill: ["@Forwarded public let session: Session", builder("second", of: "SecondFill", forwarding: "Tag", as: "Second")], secondFill: [forwardedTag, sendablePlaceBuilder], live: [receivedTag], opened: """
		let first = Root().caller.outer.first
		return [1, 2].map { ((first.instantiate(Session()) as! FirstFill).second.instantiate(Tag($0)) as! SecondFill).placeBuilder.instantiate() }
		"""),
		app("sendable-place-builder-beneath-three-fills-reads-what-each-is-forwarded", outer: [builder("first", of: "FirstFill", forwarding: "Value", as: "First")], firstFill: [forwardedValue, builder("second", of: "SecondFill", forwarding: "Tag", as: "Second")], secondFill: [forwardedTag, builder("third", of: "ThirdFill", forwarding: "Badge", as: "Third")], thirdFill: ["@Forwarded public let badge: Badge", sendablePlaceBuilder], live: [receivedValue, receivedTag, "@Received public let badge: Badge"], opened: """
		let first = Root().caller.outer.first
		return [1, 2].map { (((first.instantiate(Value($0)) as! FirstFill).second.instantiate(Tag($0 + 10)) as! SecondFill).third.instantiate(Badge($0 + 20)) as! ThirdFill).placeBuilder.instantiate() }
		"""),
		// More values than a case takes one by one: the inner fill’s stand in a struct, or only both fills’ together are too many.
		manyForwardedValues(ofFirstFill: 1, ofSecondFill: 9),
		manyForwardedValues(ofFirstFill: 5, ofSecondFill: 5),
		manyForwardedValues(ofFirstFill: 9, ofSecondFill: 1),
		// Two calls present the innermost place, each beneath a fill that is forwarded the value it reads.
		app("two-outer-libraries-forwarding", caller: ["@Instantiated public let outer: Outer", "@Instantiated public let other: Outer"], outer: [builder("first", of: "FirstFill", forwarding: "Value", as: "First")], firstFill: [forwardedValue, "@Instantiated public let second: any Second"], live: [receivedValue], opened: """
		let caller = Root().caller
		return [caller.outer, caller.other].enumerated().map { index, outer in ((outer.first.instantiate(Value(index)) as! FirstFill).second as! SecondFill).place }
		"""),
		// The outer fill is also built where it fills no place.
		app("fill-built-directly-too", caller: ["@Instantiated public let outer: Outer", "@Instantiated public let fill: FirstFill"], opened: """
		let caller = Root().caller
		return [((caller.outer.first as! FirstFill).second as! SecondFill).place, (caller.fill.second as! SecondFill).place]
		"""),
		// The inner fill builds the outer one again, or the library whose place that fills.
		app("inner-fill-builds-outer-fill", outer: [builder("first", of: "FirstFill", as: "First")], firstFill: [builder("second", of: "SecondFill", as: "Second")], secondFill: [builder("again", of: "FirstFill", as: "First"), optionalPlace], opened: """
		let second = (Root().caller.outer.first.instantiate() as! FirstFill).second.instantiate() as! SecondFill
		let third = (second.again.instantiate() as! FirstFill).second.instantiate() as! SecondFill
		let fourth = (third.again.instantiate() as! FirstFill).second.instantiate() as! SecondFill
		return [second.place, third.place, fourth.place]
		"""),
		app("inner-fill-builds-the-library", firstFill: [builder("second", of: "SecondFill", as: "Second", isSendable: true)], secondFill: [optionalPlace, "@Instantiated public let again: SendableInstantiator<Outer>"], opened: """
		let second = (Root().caller.outer.first as! FirstFill).second.instantiate() as! SecondFill
		let third = (second.again.instantiate().first as! FirstFill).second.instantiate() as! SecondFill
		let fourth = (third.again.instantiate().first as! FirstFill).second.instantiate() as! SecondFill
		return [second.place, third.place, fourth.place]
		"""),
	]

	/// The places of the inner fill of two outer ones.
	private static let stampedPlaces = """
	let first = Root().caller.outer.first
	return [1, 2].map { _ in ((first.instantiate() as! FirstFill).second.instantiate() as! SecondFill).place }
	"""
	private static let forwardedValue = "@Forwarded public let value: Value"
	private static let forwardedTag = "@Forwarded public let tag: Tag"
	private static let receivedTag = "@Received public let tag: Tag"
	private static let receivedValue = "@Received public let value: Value"
	private static let sendablePlaceBuilder = builder("placeBuilder", of: "Live", as: "Place", isSendable: true)
	private static let optionalPlace = "@Instantiated(onlyIfAvailable: true) public let place: (any Place)?"

	private static func builder(_ label: String, of fulfiller: String, forwarding forwarded: String = "()", as fulfilled: String, isSendable: Bool = false) -> String {
		"@Instantiated(fulfilledByType: \"\(fulfiller)\") public let \(label): \(isSendable ? "Sendable" : "")ErasedInstantiator<\(forwarded), any \(fulfilled)>"
	}

	/// `Caller` builds `Outer`, whose `first` it fills with `FirstFill`, whose `second` it fills with `SecondFill`, which has
	/// the place `place` that only the app’s module fills, with `Live`. `ThirdFill` is there where it has declarations.
	private static func app(
		_ name: String,
		caller: [String] = ["@Instantiated public let outer: Outer"],
		outer: [String] = ["@Instantiated public let first: any First"],
		firstFill: [String] = ["@Instantiated public let second: any Second"],
		secondFill: [String]? = nil,
		thirdFill: [String] = [],
		live: [String] = [],
		isRequired: Bool = false,
		opened: String = "return [((Root().caller.outer.first as! FirstFill).second as! SecondFill).place]",
	) -> LibraryOwnTreeApp {
		let fills = [("First", firstFill), ("Second", secondFill ?? [isRequired ? "@Instantiated public let place: any Place" : optionalPlace]), ("Third", thirdFill)].filter { !$0.1.isEmpty }
		let modules = [
			"// module: Base package: Shop\npublic protocol Place: Sendable {}\npublic struct Value: Sendable { public let number: Int; public init(_ number: Int = 0) { self.number = number } }",
			"public struct Tag: Sendable { public let number: Int; public init(_ number: Int) { self.number = number } }\npublic struct Badge: Sendable { public let number: Int; public init(_ number: Int) { self.number = number } }\npublic final class Session { public init() {} }",
			fills.map { "public protocol \($0.0): Sendable {}" }.joined(separator: "\n"),
			type("Stamp", []),
			type("Outer", isLibraryType: true, outer),
		] + fills.map { name, declarations in
			"// module: \(name)Module package: Shop\nimport Base\n" + type("\(name)Fill", isLibraryType: true, fulfilling: name, declarations)
		} + [
			"// module: Upper package: Shop\nimport Base\n" + fills.map { "import \($0.0)Module" }.joined(separator: "\n"),
			type("Caller", isLibraryType: true, caller),
			"// module: App package: Shop\nimport Base\nimport Upper",
			type("Live", fulfilling: "Place", live),
			type("Root", ["@Instantiated public let caller: Caller"]).replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(isRoot: true)\n"),
		]
		return LibraryOwnTreeApp(name: name, text: modules.joined(separator: "\n\n"), openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, openedValues: "{ () -> [(any Place)?] in\n\(opened)\n}()")
	}

	/// The innermost value reads what the outer fill is forwarded, which the `Sendable` builder of the inner fill can’t capture.
	private static func valueBehindSendableInnerBuilder(isRequired: Bool) -> LibraryOwnTreeApp {
		app(
			"value-behind-sendable-inner-builder",
			outer: [builder("first", of: "FirstFill", forwarding: "Value", as: "First")],
			firstFill: [forwardedValue, builder("second", of: "SecondFill", as: "Second", isSendable: true)],
			live: [receivedValue],
			isRequired: isRequired,
			opened: "return [((Root().caller.outer.first.instantiate(Value(1)) as! FirstFill).second.instantiate() as! SecondFill).place]",
		)
	}

	/// The outer fill builds the stamp, or receives it from the caller, and the innermost value reads it, but the inner fill
	/// doesn’t receive it.
	private static func stampTheInnerFillDoesNotReceive(isReceivedFromCaller: Bool, isReadOnlyIfAvailable: Bool, isRequired: Bool) -> LibraryOwnTreeApp {
		app(
			"stamp-the-inner-fill-does-not-receive",
			caller: (isReceivedFromCaller ? ["@Instantiated public let stamp: Stamp"] : []) + ["@Instantiated public let outer: Outer"],
			outer: [builder("first", of: "FirstFill", as: "First")],
			firstFill: [isReceivedFromCaller ? "@Received public let stamp: Stamp" : "@Instantiated public let stamp: Stamp", builder("second", of: "SecondFill", as: "Second")],
			live: [isReadOnlyIfAvailable ? "@Received(onlyIfAvailable: true) public let stamp: Stamp?" : "@Received public let stamp: Stamp"],
			isRequired: isRequired,
			opened: "return [((Root().caller.outer.first.instantiate() as! FirstFill).second.instantiate() as! SecondFill).place]",
		)
	}

	/// Compares the app with the same types in one module, which build the place.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func assertPlaceIsLeftNil(in app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "[true]", splitProbe: "(\(app.probe)).map { $0 == nil }", filesToDelete: &files)
	}

	/// Two fills that are each forwarded so many values, of which the place inside both reads the first and the last of each.
	private static func manyForwardedValues(ofFirstFill firstCount: Int, ofSecondFill secondCount: Int) -> LibraryOwnTreeApp {
		func forwarded(_ count: Int, _ label: String, _ type: String) -> (type: String, declarations: [String], received: [String]) {
			(
				type: count == 1 ? type : "(\((0..<count).map { "\(label)\($0): \(type)" }.joined(separator: ", ")))",
				declarations: (0..<count).map { "@Forwarded public let \(label)\($0): \(type)" },
				received: Set([0, count - 1]).sorted().map { "@Received public let \(label)\($0): \(type)" },
			)
		}
		func values(_ count: Int, _ label: String, _ type: String, from first: Int) -> String {
			count == 1 ? "\(type)($0 + \(first))" : "(\((0..<count).map { "\(label)\($0): \(type)($0 + \(first + 10 * $0))" }.joined(separator: ", ")))"
		}
		let first = forwarded(firstCount, "badge", "Badge")
		let second = forwarded(secondCount, "tag", "Tag")
		return app(
			"sendable-place-builder-reads-\(firstCount)-and-\(secondCount)-forwarded-values",
			outer: [builder("first", of: "FirstFill", forwarding: first.type, as: "First")],
			firstFill: first.declarations + [builder("second", of: "SecondFill", forwarding: second.type, as: "Second")],
			secondFill: second.declarations + [sendablePlaceBuilder],
			live: first.received + second.received,
			opened: """
			let first = Root().caller.outer.first
			return [1, 2].map { ((first.instantiate(\(values(firstCount, "badge", "Badge", from: 100))) as! FirstFill).second.instantiate(\(values(secondCount, "tag", "Tag", from: 200))) as! SecondFill).placeBuilder.instantiate() }
			""",
		)
	}

	/// `length` libraries, each filling the place of the one before it, the last with a place that stays open, and the module
	/// `Caller` that builds the first and fills every place.
	private static func chain(of length: Int) -> [ModuleFixture] {
		let base = ModuleFixture(name: "Base", packageName: "Shop", swiftFileContent: ["public protocol Place: Sendable {}"] + (0..<length).map { "public protocol Service\($0): Sendable {}" })
		let libraries = (0...length).map { index in
			ModuleFixture(
				name: "Library\(index)Module",
				packageName: "Shop",
				swiftFileContent: ["import Base\n\n" + type("Library\(index)", isLibraryType: true, fulfilling: index == 0 ? nil : "Service\(index - 1)", [index == length ? optionalPlace : "@Instantiated public let service: any Service\(index)"])],
				dependencies: ["Base"],
			)
		}
		let caller = ModuleFixture(
			name: "Caller",
			packageName: "Shop",
			swiftFileContent: [(["Base"] + libraries.map(\.name)).map { "import \($0)" }.joined(separator: "\n") + "\n\n" + type("Caller", isLibraryType: true, ["@Instantiated public let library: Library0"])],
			dependencies: ["Base"] + libraries.map(\.name),
		)
		return [base] + libraries + [caller]
	}

	private static func type(_ name: String, isLibraryType: Bool = false, fulfilling fulfilled: String? = nil, _ declarations: [String]) -> String {
		let arguments = (isLibraryType ? ["generateDependencyTree: true"] : []) + (fulfilled.map { ["fulfillingAdditionalTypes: [(any \($0)).self]"] } ?? [])
		return seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: (fulfilled.map { ", \($0)" } ?? "") + ", @unchecked Sendable")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable\(arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))")\n")
	}

	// MARK: Growth

	/// Whether a count at 4, 8 and 16 fills grows by at most twice as much over the second doubling as over the first, with a
	/// tenth more allowed. Increases are compared, not ratios, since a linear count can start with an offset.
	private static func growsNoFasterThanTheChain(_ counts: [Int]) -> Bool {
		(counts[2] - counts[1]) * 10 <= (counts[1] - counts[0]) * 2 * 11
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func countedOutput(of modules: some Collection<ModuleFixture>) async throws -> (output: MultiModuleTestOutput, work: [GenerationWork.Step: Int]) {
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		let output = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: Array(modules), integration: .moduleInfo, compileVerification: .skipped, viewsReferToModules: true, filesToDelete: &files)
		}
		return (output, work.recorded.reduce(into: [:]) { $0[$1.step] = $1.elementCount })
	}
}
