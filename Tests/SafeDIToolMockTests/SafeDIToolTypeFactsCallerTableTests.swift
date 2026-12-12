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

/// The per-caller table of a world (`TypeFactsGraph.callerTable(over:closingEdges:)`), read through the world's report:
/// for each generated function and each read it makes from outside, the kinds of answer its calls pass, and whether it
/// takes the read as a parameter. Nothing reads the table yet, so these tests read it alone.
struct SafeDIToolTypeFactsCallerTableTests: ~Copyable {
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
	mutating func callerTable_givesCycleMemberAndItsCallerAnOptionalParameter_whenTypeAboveDeclaresLabelBesideCycle() async throws {
		// P: `H` declares `v2` beside the cycle `T1 -> T5 -> T1`, and `Mid` builds `T1` with no `v2` above it, so `T5` is
		// passed `H`'s `v2` from one call and `nil` from another; `T1`, which `T5`'s lazy `v1` calls passing its own
		// parameter, takes it too.
		let table = try await callerTable(ofMockRoot: "C", in: [
			type("Root", root: true, ["@Instantiated let v2: Other", "@Instantiated let c: C"]),
			type("C", mock: true, ["@Received let v2: Other", "@Instantiated let mid: Mid", "@Instantiated let h: H"]),
			type("Mid", ["@Instantiated let v1: T1"]),
			type("T1", ["@Instantiated let v5Builder: Instantiator<T5>"]),
			type("T5", ["@Received(onlyIfAvailable: true) let v2: T2?", "@Instantiated let v1: LazilyInstantiated<T1>"]),
			type("H", ["@Instantiated let v2: T2", "@Instantiated let v5Builder: Instantiator<T5>"]),
			type("T2", []),
			type("Other", []),
		])
		#expect(table == [
			"C v2 Other: [mock root] no parameter",
			"Mid v2 T2: [nil] no parameter",
			"T1 v2 T2: [nil, H as h: H, caller’s parameter] optional parameter\n  from Mid: caller’s own v2 T2\n  from T5: caller’s parameter\n  closing from T1: caller’s parameter",
			"T5 v2 T2: [nil, H as h: H, caller’s parameter] optional parameter\n  from H: H as h: H\n  from T1: caller’s parameter\n  closing from T5: caller’s parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_givesNestedCycleMemberAParameter_whenMockRootsValueAndValueBeingBuiltReachIt() async throws {
		// PG: the root's `T5` is passed the mock root's `v2`, and the `T5` beneath `T3`'s `v2`, being built, is passed that
		// declaration; the `T1` beneath each `T5`'s lazy `v1` is passed what its `T5` holds.
		let table = try await callerTable(ofMockRoot: "Root", in: [
			type("Root", root: true, mock: true, ["@Instantiated let v5Builder: Instantiator<T5>", "@Instantiated let v3: T3"]),
			type("T3", ["@Instantiated let v2: T2"]),
			type("T1", ["@Instantiated let v5Builder: Instantiator<T5>"]),
			type("T2", ["@Instantiated let v1: T1"]),
			type("T5", ["@Received(onlyIfAvailable: true) let v3: T3?", "@Received(onlyIfAvailable: true) let v2: T2?", "@Instantiated let v1: LazilyInstantiated<T1>"]),
		])
		#expect(table == [
			"Root v2 T2: [mock root] no parameter",
			"T5 v3 T3: [mock root, Root, caller’s parameter] parameter\n  from Root: Root\n  from T1: caller’s parameter\n  closing from T5: caller’s parameter",
			"T5 v2 T2: [nil, mock root, caller’s parameter] optional parameter\n  from Root: caller’s own v2 T2\n  from T1: caller’s parameter\n  closing from T5: caller’s parameter",
			"T3 v3 T3: [mock root] no parameter",
			"T1 v3 T3: [mock root, Root, caller’s parameter] parameter\n  from T5: caller’s parameter\n  from T2: caller’s own v3 T3\n  closing from T1: caller’s parameter",
			"T1 v2 T2: [nil, mock root, caller’s parameter] optional parameter\n  from T5: caller’s parameter\n  from T2: caller’s own v2 T2\n  closing from T1: caller’s parameter",
			"T2 v3 T3: [mock root] no parameter",
			"T2 v2 T2: [nil] no parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_givesCycleMemberAParameter_whenOneHolderDeclaresLabelLazilyAndAnotherNot() async throws {
		// N27.
		let table = try await callerTable(ofMockRoot: "C", in: [
			type("C", root: true, mock: true, ["@Instantiated let h: H", "@Instantiated let mid: Mid"]),
			type("Mid", ["@Instantiated let v5Builder: Instantiator<T5>"]),
			type("H", ["@Instantiated let v5Builder: Instantiator<T5>", "@Instantiated let v2: LazilyInstantiated<T2>"]),
			type("T1", ["@Instantiated let v5Builder: Instantiator<T5>"]),
			type("T5", ["@Received(onlyIfAvailable: true) let v2: T2?", "@Instantiated let v1: LazilyInstantiated<T1>"]),
			type("T2", ["@Instantiated let v1: T1"]),
		])
		#expect(table == [
			"C v2 T2: [mock root] no parameter",
			"Mid v2 T2: [mock root] no parameter",
			"T5 v2 T2: [nil, mock root, H as h: H, caller’s parameter] optional parameter\n  from H: H as h: H\n  from Mid: caller’s own v2 T2\n  from T1: caller’s parameter\n  closing from T5: caller’s parameter",
			"T2 v2 T2: [nil] no parameter",
			"T1 v2 T2: [nil, mock root, H as h: H, caller’s parameter] optional parameter\n  from T5: caller’s parameter\n  from T2: caller’s own v2 T2\n  closing from T1: caller’s parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_givesCycleMemberAParameter_whenLazyDeclarationBuildsTheCycleBeneathItself() async throws {
		// N864.
		let table = try await callerTable(ofMockRoot: "C", in: [
			type("C", root: true, mock: true, ["@Instantiated let v1: T1", "@Instantiated let h: H"]),
			type("H", ["@Instantiated let v2: LazilyInstantiated<T2>"]),
			type("T1", ["@Instantiated let v5Builder: Instantiator<T5>"]),
			type("T5", ["@Instantiated let v1: LazilyInstantiated<T1>", "@Received(onlyIfAvailable: true) let v2: T2?"]),
			type("T2", ["@Instantiated let v5Builder: Instantiator<T5>"]),
		])
		#expect(table == [
			"C v2 T2: [mock root] no parameter",
			"T1 v2 T2: [nil, mock root, caller’s parameter] optional parameter\n  from C: caller’s own v2 T2\n  from T5: caller’s parameter\n  closing from T1: caller’s parameter",
			"T5 v2 T2: [nil, mock root, caller’s parameter] optional parameter\n  from T1: caller’s parameter\n  from T2: caller’s own v2 T2\n  closing from T5: caller’s parameter",
			"T2 v2 T2: [nil] no parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_givesCycleMemberAParameter_whenRootBuildsTheCycleLazilyBesideTheValueBeingBuilt() async throws {
		// N1841.
		let table = try await callerTable(ofMockRoot: "Root", in: [
			type("Root", root: true, mock: true, ["@Instantiated let v3: T3", "@Instantiated let v1: LazilyInstantiated<T1>"]),
			type("T1", ["@Instantiated let v5Builder: Instantiator<T5>"]),
			type("T5", ["@Received(onlyIfAvailable: true) let v2: T2?", "@Instantiated let v1: LazilyInstantiated<T1>"]),
			type("T2", ["@Instantiated let v1: T1"]),
			type("T3", ["@Instantiated let v2: T2"]),
		])
		#expect(table == [
			"Root v2 T2: [mock root] no parameter",
			"T1 v2 T2: [nil, mock root, caller’s parameter] optional parameter\n  from Root: caller’s own v2 T2\n  from T2: caller’s own v2 T2\n  from T5: caller’s parameter\n  closing from T1: caller’s parameter",
			"T2 v2 T2: [nil] no parameter",
			"T5 v2 T2: [nil, mock root, caller’s parameter] optional parameter\n  from T1: caller’s parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_givesReceiverAnOptionalParameter_whenHoldersLazyValueBuildsItBesideRootsBuilder() async throws {
		// Row 156: beneath `Holder`'s lazy `t3`, `T4` is passed `nil`; beneath the root's `t3Builder`, the mock root's `t3`.
		let table = try await callerTable(ofMockRoot: "T0", in: [
			type("T0", root: true, mock: true, ["@Instantiated let t3Builder: Instantiator<T3>", "@Instantiated let holderBuilder: Instantiator<Holder>"]),
			type("Holder", mock: true, ["@Instantiated let t3: LazilyInstantiated<T3>", "@Instantiated let t3Builder: Instantiator<T3>"]),
			type("T2", mock: true, ["@Instantiated let t4Builder: Instantiator<T4>", "@Instantiated let t3Builder: Instantiator<T3>"]),
			type("T3", mock: true, ["@Instantiated let t2Builder: Instantiator<T2>"]),
			type("T4", mock: true, ["@Received(onlyIfAvailable: true) let t3: T3?", "@Received let t2Builder: Instantiator<T2>"]),
		])
		#expect(table == [
			"T0 t3 T3: [mock root] no parameter",
			"T3 t3 T3: [nil, mock root, Holder as holderBuilder: Instantiator<Holder>, caller’s parameter] optional parameter\n  from T0: caller’s own t3 T3\n  from Holder: nil\n  from Holder: Holder as holderBuilder: Instantiator<Holder>\n  from T2: caller’s parameter\n  closing from T3: caller’s parameter",
			"T2 t3 T3: [nil, mock root, Holder as holderBuilder: Instantiator<Holder>, caller’s parameter] optional parameter\n  from T3: caller’s parameter\n  re-entering from T2: caller’s parameter\n  closing from T2: caller’s parameter",
			"T4 t3 T3: [nil, mock root, Holder as holderBuilder: Instantiator<Holder>, caller’s parameter] optional parameter\n  from T2: caller’s parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_answersEveryCallOfLoopMemberAlike_whenLoopFunctionReadsTheRootsValue() async throws {
		// Row 169: `T1`'s loop through `T3` and `T6` reads `t1`, which the mock root `T3` declares.
		let table = try await callerTable(ofMockRoot: "T3", in: [
			"""
			public final class Unbuildable: Sendable { public init() {} }
			""",
			"""
			@Instantiable
			public final class T1: Instantiable, Sendable {
			    public init(anyT3Builder: SendableErasedInstantiator<(), AnyT3>, t1Builder: SendableInstantiator<T1>, t1: Unbuildable) {
			        self.anyT3Builder = anyT3Builder
			        self.t1Builder = t1Builder
			        self.t1 = t1
			    }

			    @Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) public let anyT3Builder: SendableErasedInstantiator<(), AnyT3>
			    @Received public let t1Builder: SendableInstantiator<T1>
			    @Received public let t1: Unbuildable
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class T3: Instantiable, Sendable {
			    public init(t6Builder: SendableInstantiator<T6>, t1: Unbuildable) {
			        self.t6Builder = t6Builder
			        self.t1 = t1
			    }

			    @Instantiated public let t6Builder: SendableInstantiator<T6>
			    @Instantiated public let t1: Unbuildable
			}
			""",
			"""
			public final class AnyT3: Sendable {
			    public init(_ value: T3) {
			        self.value = value
			    }

			    public let value: T3
			}
			""",
			"""
			@Instantiable
			public final class T6: Instantiable, Sendable {
			    public init(t1Builder: SendableInstantiator<T1>) {
			        self.t1Builder = t1Builder
			    }

			    @Instantiated public let t1Builder: SendableInstantiator<T1>
			}
			""",
		])
		#expect(table == [
			"T6 @Sendable t1 Unbuildable: [declarations, caller’s parameter] parameter\n  from T3: T3\n  from T3: T3 as anyT3Builder: SendableErasedInstantiator<(), AnyT3>\n  closing from T6: caller’s parameter",
			"T1 @Sendable t1 Unbuildable: [declarations, caller’s parameter] parameter\n  from T6: caller’s parameter\n  re-entering from T1: caller’s parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_givesErasedBuildersReceiverAParameter_whenProductionBuilderCycleReadsLabelOnlyIfAvailable() async throws {
		// Row 190 (9601368, reduced; production): a cycle of builders `T5 -> T4 -> T3 -> T2 -> T0 -> T5` whose erased builders
		// build `T1` and `T6`, each receiving `t5` only if available; `T2` forwards its `t5`.
		let table = try await callerTable(ofProductionRoot: "S9601368_Root2", in: [
			type("S9601368_Leaf", []),
			type("S9601368_Root2", root: true, ["@Instantiated let t5Builder: Instantiator<S9601368_T5>"]),
			type("S9601368_T0", [#"@Instantiated(fulfilledByType: "S9601368_T6", erasedToConcreteExistential: true) let anyT6Builder: ErasedInstantiator<S9601368_T6?, S9601368_AnyT6>"#, "@Instantiated let t2Builder: Instantiator<S9601368_T5>"]),
			type("S9601368_T1", ["@Received(onlyIfAvailable: true) let t5: S9601368_T0?"]),
			"""
			public final class S9601368_AnyT1 {
			    public init(_ value: S9601368_T1) {
			        self.value = value
			    }

			    public let value: S9601368_T1
			}
			""",
			type("S9601368_T2", ["@Forwarded let t5: S9601368_T5", "@Instantiated let t3Builder: Instantiator<S9601368_T3>", "@Instantiated let t0Builder: Instantiator<S9601368_T0>"]),
			type("S9601368_T3", ["@Instantiated let t2Builder: Instantiator<S9601368_T2>", #"@Instantiated(fulfilledByType: "S9601368_T1", erasedToConcreteExistential: true) let anyT1Builder: ErasedInstantiator<(), S9601368_AnyT1>"#]),
			type("S9601368_T4", ["@Instantiated let t3Builder: Instantiator<S9601368_T3>", "@Instantiated let t2Builder: Instantiator<S9601368_T2>"]),
			type("S9601368_T5", ["@Instantiated let t4Builder: Instantiator<S9601368_T4>"]),
			type("S9601368_T6", ["@Received(onlyIfAvailable: true) let t5: S9601368_T5?"]),
			"""
			public final class S9601368_AnyT6 {
			    public init(_ value: S9601368_T6) {
			        self.value = value
			    }

			    public let value: S9601368_T6
			}
			""",
		])
		#expect(table == [
			"S9601368_Root2 t5 S9601368_T0: [nil] no parameter",
			"S9601368_T5 t5 S9601368_T0: [nil, S9601368_T2 as t2Builder: Instantiator<S9601368_T2>] optional parameter\n  from S9601368_Root2: caller’s own t5 S9601368_T0\n  from S9601368_T0: caller’s own t5 S9601368_T0 | S9601368_T5",
			"S9601368_T4 t5 S9601368_T0: [nil, S9601368_T2 as t2Builder: Instantiator<S9601368_T2>, caller’s parameter] optional parameter\n  from S9601368_T5: caller’s parameter\n  closing from S9601368_T4: caller’s parameter",
			"S9601368_T3 t5 S9601368_T0: [nil, S9601368_T2 as t2Builder: Instantiator<S9601368_T2>, caller’s parameter] optional parameter\n  from S9601368_T4: caller’s parameter\n  from S9601368_T2: nil\n  closing from S9601368_T3: caller’s parameter",
			"S9601368_T1 t5 S9601368_T0: [nil, S9601368_T2 as t2Builder: Instantiator<S9601368_T2>, caller’s parameter] optional parameter\n  from S9601368_T3: caller’s parameter",
			"S9601368_T0 t5 S9601368_T0 | S9601368_T5: [S9601368_T2 as t2Builder: Instantiator<S9601368_T2>] no parameter",
			"S9601368_T6 t5 S9601368_T5: [S9601368_T2 as t2Builder: Instantiator<S9601368_T2>] no parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_givesFillAnOptionalParameter_whenPublicMockIsCalledBesideAndBeneathADeclarationOfItsLabel() async throws {
		// A public mock of another module, `Screen`, whose hole `Service` `DefaultService` fills, reading `tag` only if
		// available: the mock root's `screen` passes the mock root's `tag`, `Holder`'s passes its own.
		let feed = try await executeSafeDIToolTest(
			swiftFileContent: [
				"public protocol Service {}",
				"""
				@Instantiable(generateMock: .public)
				public final class Screen: Instantiable {
				    init(service: Service) {
				        self.service = service
				    }

				    @Instantiated let service: Service
				}
				""",
			],
			filesToDelete: &filesToDelete,
			moduleMembershipArguments: ["--module-name", "Feed", "--package-name", "FeedPackage"],
		)
		let table = try await callerTable(
			ofMockRoot: "Root",
			in: [
				type("Root", root: true, mock: true, ["@Instantiated let screen: Screen", "@Instantiated let holder: Holder"]),
				type("Holder", ["@Instantiated let tag: Tag", "@Instantiated let screen: Screen"]),
				type("Tag", []),
				"""
				@Instantiable(fulfillingAdditionalTypes: [Service.self])
				public final class DefaultService: Service, Instantiable {
				    public init(tag: Tag?) {
				        self.tag = tag
				    }

				    @Received(onlyIfAvailable: true) let tag: Tag?
				}
				""",
			].map { "import Feed\n\n" + $0 },
			dependentModuleInfoPaths: [feed.writtenModuleInfoOutputPath],
			moduleMembershipArguments: ["--module-name", "App", "--package-name", "AppPackage"],
		)
		#expect(table == [
			"Root tag: [mock root] no parameter",
			"Root service: [mock root] no parameter",
			"Screen tag: [mock root, Holder as holder: Holder] parameter\n  from Root: caller’s own tag\n  from Holder: Holder as holder: Holder",
			"Screen service: [mock root] no parameter",
			"Holder service: [mock root] no parameter",
			"DefaultService tag Tag: [mock root, Holder as holder: Holder, caller’s parameter] parameter\n  from Screen: caller’s parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_givesSeamFillTheSecondCallersDeclaration_whenVariantIsSharedByTwoCallers() async throws {
		// Row 195: `Holder`, built by `Other` and by `Mid`, builds the seam `Service`, whose fill builds `Cache`'s
		// `TokenCache`, reading `filter` only if available; only `Mid` declares `filter`.
		let table = try await callerTable(ofProductionRootIn: "Screen", modules: [
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContent: [
				"public protocol FilterProtocol {}",
				type("TokenCache", ["@Received(onlyIfAvailable: true) let filter: (any FilterProtocol)?"]),
				seamFixtureType(named: "Cache", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let tokenCache: TokenCache"]),
				"public protocol UserService {}",
				"""
				public struct AnyUserService: UserService {
				    public init(_ value: any UserService) {
				        self.value = value
				    }

				    public let value: any UserService
				}
				""",
				seamFixtureType(named: "Service", isSeam: true, isFinalClass: true, declarations: [#"@Instantiated(fulfilledByType: "DefaultUserService", erasedToConcreteExistential: true) let userService: AnyUserService"#]),
			]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				type("Screen", root: true, ["@Instantiated let other: Other", "@Instantiated let mid: Mid"]),
				"""
				@Instantiable(fulfillingAdditionalTypes: [FilterProtocol.self])
				public final class AppFilter: Instantiable, FilterProtocol {
				    public init(wrapper: Wrapper) {
				        self.wrapper = wrapper
				    }

				    @Received let wrapper: Wrapper
				}
				""",
				"""
				@Instantiable
				public final class DefaultUserService: Instantiable, UserService {
				    public init(cache: Cache) {
				        self.cache = cache
				    }

				    @Instantiated let cache: Cache
				}
				""",
				type("Wrapper", ["@Instantiated let service: Service"]),
				type("Holder", ["@Instantiated let service: Service"]),
				type("Mid", ["@Instantiated let wrapper: Wrapper", "@Instantiated let holder: Holder", "@Instantiated let filter: any FilterProtocol"]),
				type("Other", ["@Instantiated let holder: Holder"]),
			].map { "import Core\n\n" + $0 }, dependencies: ["Core"]),
		])
		#expect(table == [
			"Screen userService: [nil] no parameter",
			"Screen filter: [nil] no parameter",
			"Other userService: [nil] no parameter",
			"Other filter: [nil] no parameter",
			"Mid userService: [nil] no parameter",
			"Holder userService: [nil] no parameter",
			"Holder filter: [nil, Mid as mid: Mid] optional parameter\n  from Other: caller’s own filter\n  from Mid: Mid as mid: Mid",
			"Wrapper userService: [nil] no parameter",
			"Wrapper filter: [nil] no parameter",
			"AppFilter wrapper Wrapper: [Mid as mid: Mid] no parameter",
			"Service userService: [nil] no parameter",
			"Service filter: [nil, Mid as mid: Mid, caller’s parameter] optional parameter\n  from Holder: caller’s parameter\n  from Wrapper: caller’s own filter",
			"DefaultUserService filter any FilterProtocol: [nil, Mid as mid: Mid, caller’s parameter] optional parameter\n  from Service: caller’s parameter",
			"Cache filter any FilterProtocol: [nil, Mid as mid: Mid, caller’s parameter] optional parameter\n  from DefaultUserService: caller’s parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_answersLoopMemberSharedApartByTheEnteredPlace_whenAnotherParentBuildsItOffTheLoop() async throws {
		// The root's `A` and `B` are a loop of builders; `Other` builds `A` without `B`, so `A` is a member its parents' loops
		// make again apart, and a re-entry of it is answered by the place the run entered.
		let table = try await callerTable(ofProductionRoot: "Root", in: [
			type("Root", root: true, ["@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>", "@Instantiated let other: Other"]),
			type("Other", ["@Instantiated let aBuilder: Instantiator<A>"]),
			type("A", ["@Received let bBuilder: Instantiator<B>"]),
			type("B", ["@Received let aBuilder: Instantiator<A>"]),
		])
		#expect(table == [
			"A bBuilder Instantiator<B>: [declarations, entered place] parameter\n  from Root: A as aBuilder: Instantiator<A>\n  re-entering from B: entered place\n  from Other: caller’s own bBuilder Instantiator<B>",
			"B aBuilder Instantiator<A>: [B as bBuilder: Instantiator<B>] no parameter",
			"Other bBuilder Instantiator<B>: [Root] no parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_answersPeerBeneathLeftOutLevel_whenRootAndMidEachDeclareTheLabelItReceives() async throws {
		// read162-v11: `Peer` receives `screenBuilder`, which the mock root and `Mid` each declare; beneath a level the mock
		// leaves out, 2.4.5 calls `Peer` with the declaration above it rather than the root's entry.
		let table = try await callerTable(ofMockRoot: "Root", in: [
			"""
			public final class Stamp {
				public init() {}
			}

			@Instantiable
			public final class Flow: Instantiable {
				public init(screenBuilder: Instantiator<Screen>, peerBuilder: Instantiator<Peer>, midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {
					self.screenBuilder = screenBuilder
					self.peerBuilder = peerBuilder
					self.midBuilder = midBuilder
					self.stamp = stamp
				}
				@Instantiated let screenBuilder: Instantiator<Screen>
				@Instantiated let peerBuilder: Instantiator<Peer>
				@Instantiated let midBuilder: Instantiator<Mid>
				let stamp: Stamp
			}

			@Instantiable
			public final class Mid: Instantiable {
				public init(screenBuilder: Instantiator<Screen>, stamp: Stamp = Stamp()) {
					self.screenBuilder = screenBuilder
					self.stamp = stamp
				}
				@Instantiated let screenBuilder: Instantiator<Screen>
				let stamp: Stamp
			}

			@Instantiable
			public final class Peer: Instantiable {
				public init(screenBuilder: Instantiator<Screen>, stamp: Stamp = Stamp()) {
					self.screenBuilder = screenBuilder
					self.stamp = stamp
				}
				@Received let screenBuilder: Instantiator<Screen>
				let stamp: Stamp
			}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
				public init(screenBuilder: Instantiator<Screen>, peerBuilder: Instantiator<Peer>, flowBuilder: Instantiator<Flow>, stamp: Stamp = Stamp()) {
					self.screenBuilder = screenBuilder
					self.peerBuilder = peerBuilder
					self.flowBuilder = flowBuilder
					self.stamp = stamp
				}
				@Instantiated let screenBuilder: Instantiator<Screen>
				@Instantiated let peerBuilder: Instantiator<Peer>
				@Instantiated let flowBuilder: Instantiator<Flow>
				let stamp: Stamp
			}

			@Instantiable
			public final class Screen: Instantiable {
				public init(peerBuilder: Instantiator<Peer>?, flowBuilder: Instantiator<Flow>, stamp: Stamp = Stamp()) {
					self.peerBuilder = peerBuilder
					self.flowBuilder = flowBuilder
					self.stamp = stamp
				}
				@Received(onlyIfAvailable: true) let peerBuilder: Instantiator<Peer>?
				@Instantiated let flowBuilder: Instantiator<Flow>
				let stamp: Stamp
			}
			""",
		])
		#expect(table == [
			"Screen peerBuilder Instantiator<Peer>: [declarations, caller’s parameter, entered place] parameter\n  from Root: Screen as screenBuilder: Instantiator<Screen>\n  re-entering from Peer: entered place\n  from Flow: Screen as screenBuilder: Instantiator<Screen>\n  from Mid: caller’s own peerBuilder Instantiator<Peer>\n  closing from Screen: caller’s parameter",
			"Peer screenBuilder Instantiator<Screen>: [Peer as peerBuilder: Instantiator<Peer>] no parameter",
			"Mid peerBuilder Instantiator<Peer>: [Flow as flowBuilder: Instantiator<Flow>] no parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_givesReceivedFunctionTheLabelEveryCallPasses_whenLoopCloserCallsPanelBeneathHub() async throws {
		// Row 214 cause A (plain): `Panel` receives `gadget`, which its home level `Hub` builds; a closer in `Badge`'s loop
		// calls `Panel`'s received function, whose signature takes `gadget`. The table gives the function and each call one answer.
		let table = try await callerTable(ofMockRoot: "App", in: [
			"""
			@Instantiable(generateMock: true)
			public final class Hub: Instantiable {
				public init(gadget: Gadget, panelBuilder: Instantiator<Panel>, badgeBuilder: Instantiator<Badge>) { self.gadget = gadget; self.panelBuilder = panelBuilder; self.badgeBuilder = badgeBuilder }
				@Instantiated let gadget: Gadget
				@Instantiated let panelBuilder: Instantiator<Panel>
				@Instantiated let badgeBuilder: Instantiator<Badge>
			}
			@Instantiable(generateMock: true)
			public final class Panel: Instantiable {
				public init(hubBuilder: Instantiator<Hub>, badgeBuilder: Instantiator<Badge>, gadget: Gadget) { self.hubBuilder = hubBuilder; self.badgeBuilder = badgeBuilder; self.gadget = gadget }
				@Instantiated let hubBuilder: Instantiator<Hub>
				@Received let badgeBuilder: Instantiator<Badge>
				@Received let gadget: Gadget
			}
			@Instantiable(generateMock: true)
			public final class Badge: Instantiable {
				public init(panelBuilder: Instantiator<Panel>?) { self.panelBuilder = panelBuilder }
				@Received(onlyIfAvailable: true) let panelBuilder: Instantiator<Panel>?
			}
			@Instantiable(generateMock: true)
			public final class Gadget: Instantiable {
				public init() {  }
			}
			@Instantiable(generateMock: true)
			public final class App: Instantiable {
				public init(hub: Hub) { self.hub = hub }
				@Instantiated let hub: Hub
			}
			""",
		])
		#expect(table == [
			"Panel gadget Gadget: [declarations, caller’s parameter] parameter\n  from Hub: Hub as hub: Hub\n  re-entering from Badge: Hub as hub: Hub\n  from Hub: Hub as hubBuilder: Instantiator<Hub>\n  closing from Panel: caller’s parameter",
			"Panel badgeBuilder Instantiator<Badge>: [Panel as panelBuilder: Instantiator<Panel>] no parameter",
			"Badge gadget: [declarations] parameter\n  from Hub: Hub as hub: Hub\n  re-entering from Panel: Hub as hub: Hub\n  from Hub: Hub as hubBuilder: Instantiator<Hub>",
			"Badge panelBuilder Instantiator<Panel>: [Badge as badgeBuilder: Instantiator<Badge>] no parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_givesReceivedFunctionTheLabelEveryCallPasses_whenSendableLoopCloserCallsPanelBeneathHub() async throws {
		// Row 214 cause A (`Sendable`): as the plain graph, through `SendableInstantiator`s.
		let table = try await callerTable(ofMockRoot: "App", in: [
			"""
			@Instantiable(generateMock: true)
			public final class Hub: Instantiable, Sendable {
				public init(gadget: Gadget, panelBuilder: SendableInstantiator<Panel>, badgeBuilder: SendableInstantiator<Badge>) { self.gadget = gadget; self.panelBuilder = panelBuilder; self.badgeBuilder = badgeBuilder }
				@Instantiated let gadget: Gadget
				@Instantiated let panelBuilder: SendableInstantiator<Panel>
				@Instantiated let badgeBuilder: SendableInstantiator<Badge>
			}
			@Instantiable
			public final class Panel: Instantiable, Sendable {
				public init(hubBuilder: SendableInstantiator<Hub>, badgeBuilder: SendableInstantiator<Badge>, gadget: Gadget) { self.hubBuilder = hubBuilder; self.badgeBuilder = badgeBuilder; self.gadget = gadget }
				@Instantiated let hubBuilder: SendableInstantiator<Hub>
				@Received let badgeBuilder: SendableInstantiator<Badge>
				@Received let gadget: Gadget
			}
			@Instantiable
			public final class Badge: Instantiable, Sendable {
				public init(panelBuilder: SendableInstantiator<Panel>?) { self.panelBuilder = panelBuilder }
				@Received(onlyIfAvailable: true) let panelBuilder: SendableInstantiator<Panel>?
			}
			@Instantiable
			public final class Gadget: Instantiable, Sendable {
				public init() {  }
			}
			@Instantiable(generateMock: true)
			public final class App: Instantiable, Sendable {
				public init(hub: Hub) { self.hub = hub }
				@Instantiated let hub: Hub
			}
			""",
		])
		#expect(table == [
			"Panel @Sendable gadget Gadget: [declarations, caller’s parameter] parameter\n  from Hub: Hub as hub: Hub\n  re-entering from Badge: Hub as hub: Hub\n  from Hub: Hub as hubBuilder: SendableInstantiator<Hub>\n  closing from Panel: caller’s parameter",
			"Panel @Sendable badgeBuilder SendableInstantiator<Badge>: [Panel as panelBuilder: SendableInstantiator<Panel>] no parameter",
			"Badge @Sendable gadget: [declarations] parameter\n  from Hub: Hub as hub: Hub\n  re-entering from Panel: Hub as hub: Hub\n  from Hub: Hub as hubBuilder: SendableInstantiator<Hub>",
			"Badge @Sendable panelBuilder SendableInstantiator<Panel>: [Badge as badgeBuilder: SendableInstantiator<Badge>] no parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_passesNilBeneathThePin_whenMockedTypeRequiresLabelInAnotherForm() async throws {
		// `Root`'s own required `token: Instantiator<Token>` pins the receive only if available beneath it: the call passes
		// `nil` whatever `Root` holds (`TypeFactsOutcomes.Input.SourcePin.pinned`).
		let table = try await callerTable(ofMockRoot: "Root", in: [
			type("Root", root: true, mock: true, ["@Received let token: Instantiator<Token>", "@Instantiated let leaf: Leaf"]),
			type("Leaf", ["@Received(onlyIfAvailable: true) let token: Token?"]),
			type("Token", []),
		])
		#expect(table == [
			"Root token Instantiator<Token>: [mock root] no parameter",
			"Leaf token Token: [nil] no parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_joinsEveryClosingCall_whenTwoTypesBeneathCycleMemberCloseOnIt() async throws {
		// `B` and `C`, each beneath `A`, build `A` again lazily; `C` declares `tag`, which `A` receives only if available, so the
		// closing calls pass `A` two answers.
		let table = try await callerTable(ofMockRoot: "Root", in: [
			type("Root", root: true, mock: true, ["@Instantiated let a: A"]),
			type("A", ["@Received(onlyIfAvailable: true) let tag: Tag?", "@Instantiated let b: B", "@Instantiated let c: C"]),
			type("B", ["@Instantiated let aBuilder: Instantiator<A>"]),
			type("C", ["@Instantiated let tag: Tag", "@Instantiated let aBuilder: Instantiator<A>"]),
			type("Tag", []),
		])
		#expect(table == [
			"Root tag Tag: [mock root] no parameter",
			"A tag Tag: [mock root, C as c: C, caller’s parameter] parameter\n  from Root: caller’s own tag Tag\n  from B: caller’s parameter\n  from C: C as c: C\n  closing from A: caller’s parameter",
			"B tag Tag: [mock root, C as c: C, caller’s parameter] parameter\n  from A: caller’s parameter\n  closing from B: caller’s parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_passesNilThroughThePin_whenTypeBetweenRequiresLabelInAnotherForm() async throws {
		// `Mid` requires `token: Instantiator<Token>` and passes the label on to `Leaf`, which reads `token: Token?`: the pin
		// makes the call pass `nil` whatever `Mid` holds. `Mid`’s two reads of `token` are in two forms, so two cells: the
		// required read the root’s promoted `token` answers, and the read only if available the mock root’s value answers.
		// Neither takes a parameter.
		let table = try await callerTable(ofMockRoot: "Root", in: [
			type("Root", root: true, mock: true, ["@Instantiated let mid: Mid"]),
			type("Mid", ["@Received let token: Instantiator<Token>", "@Instantiated let leaf: Leaf"]),
			type("Leaf", ["@Received(onlyIfAvailable: true) let token: Token?"]),
			type("Token", []),
		])
		#expect(table == [
			"Mid token Instantiator<Token>: [Root] no parameter",
			"Mid token Token: [mock root] no parameter",
			"Leaf token Token: [nil] no parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_takesParameterOnlyAtVariantsThatDiffer_whenSolvedOverOneFunctionPerVariant() async throws {
		// Today's split: over one function per variant, the `T5` beneath `H` and the `T5` beneath `Mid` are variants of their
		// own, each passed one answer, and only the closing calls join them.
		let table = try await callerTable(ofMockRoot: "C", over: .oneFunctionPerVariant, in: [
			type("Root", root: true, ["@Instantiated let v2: Other", "@Instantiated let c: C"]),
			type("C", mock: true, ["@Received let v2: Other", "@Instantiated let mid: Mid", "@Instantiated let h: H"]),
			type("Mid", ["@Instantiated let v1: T1"]),
			type("T1", ["@Instantiated let v5Builder: Instantiator<T5>"]),
			type("T5", ["@Received(onlyIfAvailable: true) let v2: T2?", "@Instantiated let v1: LazilyInstantiated<T1>"]),
			type("H", ["@Instantiated let v2: T2", "@Instantiated let v5Builder: Instantiator<T5>"]),
			type("T2", []),
			type("Other", []),
		])
		#expect(table == [
			"C v2 Other: [mock root] no parameter",
			"Mid v2 T2: [nil] no parameter",
			"T1 v2 T2: [nil, H as h: H, caller’s parameter] optional parameter\n  from Mid: caller’s own v2 T2\n  closing from T1: caller’s parameter",
			"T5 v2 T2: [nil, H as h: H, caller’s parameter] optional parameter\n  from H: H as h: H\n  from T1: caller’s parameter\n  closing from T5: caller’s parameter",
			"T1 v2 T2: [nil, H as h: H, caller’s parameter] optional parameter\n  from T5: caller’s parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_isTheSameTable_whateverOrderTheCallersAreDeclaredIn() async throws {
		// Twenty-four holders each build `Leaf`, which receives `token` only if available; every third declares `token` and
		// every other third declares it lazily. Six orders of the root's holders give one table.
		let holderCount = 24
		var holders = [String]()
		for index in 0..<holderCount {
			let declarations: [String] = switch index % 3 {
			case 0: ["@Instantiated let token: Token", "@Instantiated let leaf: Leaf"]
			case 1: ["@Instantiated let token: LazilyInstantiated<Token>", "@Instantiated let leaf: Leaf"]
			default: ["@Instantiated let leaf: Leaf"]
			}
			holders.append(type("Holder\(index)", declarations))
		}
		let leaf = type("Leaf", ["@Received(onlyIfAvailable: true) let token: Token?"])
		let token = type("Token", [])
		var tables = [[String]]()
		for rotation in [0, 5, 11, 13, 17, 23] {
			let order = (0..<holderCount).map { ($0 * 7 + rotation) % holderCount }
			let root = type("Root", root: true, mock: true, order.map { "@Instantiated let holder\($0): Holder\($0)" })
			await tables.append(try callerTable(ofMockRoot: "Root", in: [root, leaf, token] + holders))
		}
		// The lines and the calls under each follow the order of the functions and calls, which the order decides; what each
		// function's calls pass does not.
		let canonical = tables.map { table in
			table.map { line in
				let lines = line.split(separator: "\n").map(String.init)
				return ([lines[0]] + lines.dropFirst().sorted()).joined(separator: "\n")
			}.sorted()
		}
		#expect(canonical[0] == [
			"Holder11 token Token: [mock root] no parameter",
			"Holder14 token Token: [mock root] no parameter",
			"Holder17 token Token: [mock root] no parameter",
			"Holder2 token Token: [mock root] no parameter",
			"Holder20 token Token: [mock root] no parameter",
			"Holder23 token Token: [mock root] no parameter",
			"Holder5 token Token: [mock root] no parameter",
			"Holder8 token Token: [mock root] no parameter",
			"Leaf token Token: [mock root, declarations] parameter\n  from Holder0: Holder0 as holder0: Holder0\n  from Holder10: Holder10 as holder10: Holder10\n  from Holder11: caller’s own token Token\n  from Holder12: Holder12 as holder12: Holder12\n  from Holder13: Holder13 as holder13: Holder13\n  from Holder14: caller’s own token Token\n  from Holder15: Holder15 as holder15: Holder15\n  from Holder16: Holder16 as holder16: Holder16\n  from Holder17: caller’s own token Token\n  from Holder18: Holder18 as holder18: Holder18\n  from Holder19: Holder19 as holder19: Holder19\n  from Holder1: Holder1 as holder1: Holder1\n  from Holder20: caller’s own token Token\n  from Holder21: Holder21 as holder21: Holder21\n  from Holder22: Holder22 as holder22: Holder22\n  from Holder23: caller’s own token Token\n  from Holder2: caller’s own token Token\n  from Holder3: Holder3 as holder3: Holder3\n  from Holder4: Holder4 as holder4: Holder4\n  from Holder5: caller’s own token Token\n  from Holder6: Holder6 as holder6: Holder6\n  from Holder7: Holder7 as holder7: Holder7\n  from Holder8: caller’s own token Token\n  from Holder9: Holder9 as holder9: Holder9",
			"Root token Token: [mock root] no parameter",
		])
		#expect(Set(canonical).count == 1)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_solvesInWorkLinearInFunctionsTimesLabelsAndClosingCalls_whenLayersOfCyclesDouble() async throws {
		// Each layer `Ak` builds itself again through an `Instantiator`, which closes a cycle on it, and `A(k + 1)`, and
		// receives each of `labelCount` labels only if available; the root declares half of them. Doubling the layers doubles
		// the functions, their reads and the closing calls, and the work at most doubles with them.
		var work = [Int: Int]()
		for layerCount in [4, 8, 16] {
			work[layerCount] = try await callerTableWork(ofMockRoot: "Root", in: Self.layers(layerCount: layerCount, labelCount: 4))
		}
		#expect(work == [4: 639, 8: 1_227, 16: 2_403])
		let four = try #require(work[4])
		let eight = try #require(work[8])
		let sixteen = try #require(work[16])
		#expect(Double(eight) <= 2.2 * Double(four))
		#expect(Double(sixteen) <= 2.2 * Double(eight))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_solvesInWorkLinearInLabels_whenLabelsDouble() async throws {
		var work = [Int: Int]()
		for labelCount in [4, 8, 16] {
			work[labelCount] = try await callerTableWork(ofMockRoot: "Root", in: Self.layers(layerCount: 8, labelCount: labelCount))
		}
		#expect(work == [4: 1_227, 8: 2_393, 16: 4_725])
		let four = try #require(work[4])
		let eight = try #require(work[8])
		let sixteen = try #require(work[16])
		#expect(Double(eight) <= 2.2 * Double(four))
		#expect(Double(sixteen) <= 2.2 * Double(eight))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func probeC13One() async throws {
		let table = try await callerTable(ofMockRoot: "Top", in: [
			type("Logger", []),
			type("X", ["@Received(onlyIfAvailable: true) let logger: Logger?"]),
			type("H", ["@Instantiated let xBuilder: SendableInstantiator<X>"]),
			type("Top", mock: true, ["@Received let holder: H", "@Instantiated let xBuilder: SendableInstantiator<X>", "@Received let logger: String"]),
		])
		#expect(table == ["C13-1"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func probeC13Base() async throws {
		let table = try await callerTable(ofMockRoot: "Top", in: [
			type("Logger", []),
			type("X", ["@Received(onlyIfAvailable: true) let logger: Logger?"]),
			type("B", ["@Instantiated let logger: Logger", "@Instantiated let x: X"]),
			type("N", ["@Instantiated let x: X"]),
			type("Top", mock: true, ["@Received let logger: String", "@Instantiated let b: B", "@Instantiated let n: N", "@Instantiated let x: X"]),
		])
		#expect(table == ["C13"])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A public final class `name` with a memberwise initializer of `declarations`.
	private func type(_ name: String, root: Bool = false, mock: Bool = false, _ declarations: [String]) -> String {
		let attribute = switch (root, mock) {
		case (true, true): "@Instantiable(isRoot: true, generateMock: true)"
		case (true, false): "@Instantiable(isRoot: true)"
		case (false, true): "@Instantiable(generateMock: true)"
		case (false, false): "@Instantiable"
		}
		return seamFixtureType(named: name, isFinalClass: true, declarations: declarations)
			.replacingOccurrences(of: "@Instantiable\n", with: attribute + "\n")
	}

	/// The per-caller table of the world of `mockRoot`'s mock, solved over `functions`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func callerTable(ofMockRoot mockRoot: String, over functions: TypeFactsReport.CallerTableFunctions = .oneFunctionPerTypeAndFamily, in files: [String], dependentModuleInfoPaths: [String] = [], moduleMembershipArguments: [String] = []) async throws -> [String] {
		try await report(ofMockRoot: mockRoot, in: files, dependentModuleInfoPaths: dependentModuleInfoPaths, moduleMembershipArguments: moduleMembershipArguments).callerTable(over: functions).lines
	}

	/// The per-caller table of `root`'s production world.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func callerTable(ofProductionRoot root: String, in files: [String]) async throws -> [String] {
		let (stream, continuation) = AsyncStream.makeStream(of: TypeFactsReport.self)
		_ = try? await TypeFactsReportObservation.$observer.withValue(TaskLocalFunction { report in continuation.yield(report) }) {
			try await executeSafeDIToolTest(swiftFileContent: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		}
		continuation.finish()
		var reports = [TypeFactsReport]()
		for await report in stream where report.root == root && !report.forMockGeneration {
			reports.append(report)
		}
		return try #require(reports.last).callerTable().lines
	}

	/// The per-caller table of `root`'s production world in a run of `modules`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func callerTable(ofProductionRootIn root: String, modules: [ModuleFixture]) async throws -> [String] {
		let (stream, continuation) = AsyncStream.makeStream(of: TypeFactsReport.self)
		_ = try? await TypeFactsReportObservation.$observer.withValue(TaskLocalFunction { report in continuation.yield(report) }) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
		continuation.finish()
		var reports = [TypeFactsReport]()
		for await report in stream where report.root == root && !report.forMockGeneration {
			reports.append(report)
		}
		return try #require(reports.last).callerTable().lines
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func callerTableWork(ofMockRoot mockRoot: String, in files: [String]) async throws -> Int {
		try await report(ofMockRoot: mockRoot, in: files).callerTable().work
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func report(ofMockRoot mockRoot: String, in files: [String], dependentModuleInfoPaths: [String] = [], moduleMembershipArguments: [String] = []) async throws -> TypeFactsReport {
		let (stream, continuation) = AsyncStream.makeStream(of: TypeFactsReport.self)
		// Only the world is read: whether the run generates or refuses the graph is not.
		_ = try? await TypeFactsReportObservation.$observer.withValue(TaskLocalFunction { report in continuation.yield(report) }) {
			try await executeSafeDIToolTest(swiftFileContent: files, dependentModuleInfoPaths: dependentModuleInfoPaths, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true, moduleMembershipArguments: moduleMembershipArguments)
		}
		continuation.finish()
		var reports = [TypeFactsReport]()
		for await report in stream where report.root == mockRoot && report.forMockGeneration {
			reports.append(report)
		}
		return try #require(reports.last)
	}

	/// `Root` builds `A1`; each `Ak` builds itself again through an `Instantiator` and `A(k + 1)`, the last `Leaf`; every
	/// layer and `Leaf` receive each of `labelCount` labels `l0`… only if available, and `Root` declares the even ones.
	private static func layers(layerCount: Int, labelCount: Int) -> [String] {
		func make(_ name: String, root: Bool = false, _ declarations: [String]) -> String {
			seamFixtureType(named: name, isFinalClass: true, declarations: declarations)
				.replacingOccurrences(of: "@Instantiable\n", with: root ? "@Instantiable(isRoot: true, generateMock: true)\n" : "@Instantiable\n")
		}
		let receives = (0..<labelCount).map { "@Received(onlyIfAvailable: true) let l\($0): Label\($0)?" }
		var files = [make("Root", root: true, ["@Instantiated let a1: A1"] + stride(from: 0, to: labelCount, by: 2).map { "@Instantiated let l\($0): Label\($0)" })]
		for label in 0..<labelCount {
			files.append(make("Label\(label)", []))
		}
		for layer in 1...layerCount {
			let next = layer < layerCount ? "@Instantiated let a\(layer + 1): A\(layer + 1)" : "@Instantiated let leaf: Leaf"
			files.append(make("A\(layer)", ["@Instantiated let a\(layer)Builder: Instantiator<A\(layer)>", next] + receives))
		}
		files.append(make("Leaf", receives))
		return files
	}
}
