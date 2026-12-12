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
			"T1 v2 T2: [nil, H as h: H] optional parameter\n  from Mid: caller’s own v2 T2\n  from T5: caller’s parameter\n  closing from T1: caller’s parameter",
			"T5 v2 T2: [nil, H as h: H] optional parameter\n  from H: H as h: H\n  from T1: caller’s parameter\n  closing from T5: caller’s parameter",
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
			"T5 v3 T3: [nil, T3 as v3: T3] optional parameter\n  from Root: T3 as v3: T3\n  from T1: caller’s parameter\n  closing from T5: caller’s parameter",
			"T5 v2 T2: [nil, mock root] optional parameter\n  from Root: caller’s own v2 T2\n  from T1: caller’s parameter\n  closing from T5: caller’s parameter",
			"T3 v3 T3: [nil] no parameter",
			"T1 v3 T3: [nil, T3 as v3: T3] optional parameter\n  from T5: caller’s parameter\n  from T2: caller’s own v3 T3\n  closing from T1: caller’s parameter",
			"T1 v2 T2: [nil, mock root] optional parameter\n  from T5: caller’s parameter\n  from T2: caller’s own v2 T2\n  closing from T1: caller’s parameter",
			"T2 v3 T3: [nil] no parameter",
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
			"T5 v2 T2: [nil, mock root, H as h: H] optional parameter\n  from H: H as h: H\n  from Mid: caller’s own v2 T2\n  from T1: caller’s parameter\n  closing from T5: caller’s parameter",
			"T2 v2 T2: [nil] no parameter",
			"T1 v2 T2: [nil, mock root, H as h: H] optional parameter\n  from T5: caller’s parameter\n  from T2: caller’s own v2 T2\n  closing from T1: caller’s parameter",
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
			"T1 v2 T2: [nil, mock root] optional parameter\n  from C: caller’s own v2 T2\n  from T5: caller’s parameter\n  closing from T1: caller’s parameter",
			"T5 v2 T2: [nil, mock root] optional parameter\n  from T1: caller’s parameter\n  from T2: caller’s own v2 T2\n  closing from T5: caller’s parameter",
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
			"T1 v2 T2: [nil, mock root] optional parameter\n  from Root: caller’s own v2 T2\n  from T2: caller’s own v2 T2\n  from T5: caller’s parameter\n  closing from T1: caller’s parameter",
			"T2 v2 T2: [nil] no parameter",
			"T5 v2 T2: [nil, mock root] optional parameter\n  from T1: caller’s parameter",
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
			"T3 t3 T3: [nil, mock root, Holder as holderBuilder: Instantiator<Holder>] optional parameter\n  from T0: caller’s own t3 T3\n  from Holder: nil\n  from Holder: Holder as holderBuilder: Instantiator<Holder>\n  from T2: caller’s parameter\n  closing from T3: caller’s parameter",
			"T2 t3 T3: [nil, mock root, Holder as holderBuilder: Instantiator<Holder>] optional parameter\n  from T3: caller’s parameter\n  re-entering from T2: caller’s parameter\n  closing from T2: caller’s parameter",
			"T4 t2Builder Instantiator<T2>: [T2 as t2Builder: Instantiator<T2>] no parameter",
			"T4 t3 T3: [nil, mock root, Holder as holderBuilder: Instantiator<Holder>] optional parameter\n  from T2: caller’s parameter",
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
			"T6 @Sendable t1 Unbuildable: [declarations] parameter\n  from T3: T3\n  from T3: T3 as anyT3Builder: SendableErasedInstantiator<(), AnyT3>\n  closing from T6: caller’s parameter",
			"T1 @Sendable t1 Unbuildable: [declarations] parameter\n  from T6: caller’s parameter\n  re-entering from T1: caller’s parameter",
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
			"S9601368_T4 t5 S9601368_T0: [nil, S9601368_T2 as t2Builder: Instantiator<S9601368_T2>] optional parameter\n  from S9601368_T5: caller’s parameter\n  closing from S9601368_T4: caller’s parameter",
			"S9601368_T3 t5 S9601368_T0: [nil, S9601368_T2 as t2Builder: Instantiator<S9601368_T2>] optional parameter\n  from S9601368_T4: caller’s parameter\n  from S9601368_T2: nil\n  closing from S9601368_T3: caller’s parameter",
			"S9601368_T1 t5 S9601368_T0: [nil, S9601368_T2 as t2Builder: Instantiator<S9601368_T2>] optional parameter\n  from S9601368_T3: caller’s parameter",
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
			"DefaultService tag Tag: [mock root, Holder as holder: Holder] parameter\n  from Screen: caller’s parameter",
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
			"Service filter: [nil, Mid as mid: Mid] optional parameter\n  from Holder: caller’s parameter\n  from Wrapper: caller’s own filter",
			"DefaultUserService filter any FilterProtocol: [nil, Mid as mid: Mid] optional parameter\n  from Service: caller’s parameter",
			"Cache filter any FilterProtocol: [nil, Mid as mid: Mid] optional parameter\n  from DefaultUserService: caller’s parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_answersLoopMemberSharedApartWithoutParameter_whenAnotherParentBuildsItOffTheLoop() async throws {
		// The root's `A` and `B` are a loop of builders; `Other` builds `A` without `B`, so `A` is a member its parents' loops
		// make again apart. The variant inside the loop makes `B` again in its own body, so only the variants outside it read
		// `bBuilder`, which the root's `bBuilder` answers: no parameter.
		let table = try await callerTable(ofProductionRoot: "Root", in: [
			type("Root", root: true, ["@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>", "@Instantiated let other: Other"]),
			type("Other", ["@Instantiated let aBuilder: Instantiator<A>"]),
			type("A", ["@Received let bBuilder: Instantiator<B>"]),
			type("B", ["@Received let aBuilder: Instantiator<A>"]),
		])
		#expect(table == [
			"A bBuilder Instantiator<B>: [B as bBuilder: Instantiator<B>] no parameter",
			"Other bBuilder Instantiator<B>: [B as bBuilder: Instantiator<B>] no parameter",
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
			"Screen peerBuilder Instantiator<Peer>: [Flow as flowBuilder: Instantiator<Flow>] no parameter",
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
			"Panel gadget Gadget: [declarations] parameter\n  from Hub: Hub as hub: Hub\n  re-entering from Badge: Hub as hub: Hub\n  from Hub: Hub as hubBuilder: Instantiator<Hub>\n  closing from Panel: caller’s parameter",
			"Badge gadget: [declarations] parameter\n  from Hub: Hub as hub: Hub\n  re-entering from Panel: Hub as hub: Hub\n  from Hub: Hub as hubBuilder: Instantiator<Hub>",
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
			"Panel @Sendable gadget Gadget: [declarations] parameter\n  from Hub: Hub as hub: Hub\n  re-entering from Badge: Hub as hub: Hub\n  from Hub: Hub as hubBuilder: SendableInstantiator<Hub>\n  closing from Panel: caller’s parameter",
			"Badge @Sendable gadget: [declarations] parameter\n  from Hub: Hub as hub: Hub\n  re-entering from Panel: Hub as hub: Hub\n  from Hub: Hub as hubBuilder: SendableInstantiator<Hub>",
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
			"A tag Tag: [mock root, C as c: C] parameter\n  from Root: caller’s own tag Tag\n  from B: caller’s parameter\n  from C: C as c: C\n  closing from A: caller’s parameter",
			"B tag Tag: [mock root, C as c: C] parameter\n  from A: caller’s parameter\n  closing from B: caller’s parameter",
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
			"Mid token Instantiator<Token>: [Token as token: Instantiator<Token>] no parameter",
			"Mid token Token: [nil] no parameter",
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
			"T1 v2 T2: [nil, H as h: H] optional parameter\n  from Mid: caller’s own v2 T2\n  closing from T1: caller’s parameter",
			"T5 v2 T2: [nil, H as h: H] optional parameter\n  from H: H as h: H\n  from T1: caller’s parameter\n  closing from T5: caller’s parameter",
			"T1 v2 T2: [nil, H as h: H] optional parameter\n  from T5: caller’s parameter",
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
		#expect(work == [4: 586, 8: 1_110, 16: 2_158])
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
		#expect(work == [4: 1_110, 8: 2_158, 16: 4_254])
		let four = try #require(work[4])
		let eight = try #require(work[8])
		let sixteen = try #require(work[16])
		#expect(Double(eight) <= 2.2 * Double(four))
		#expect(Double(sixteen) <= 2.2 * Double(eight))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_answersEachClosingCallOnce_whenOneCloserHasParentsThatDouble() async throws {
		// `T5`'s lazy `v1` builds `T1` again, closing a cycle on it, and `T1` builds `T5` through each of `parentCount`
		// parents: one closer reached from every parent. The closing call is joined once, so the work grows with the parents
		// and never with their square.
		var work = [Int: Int]()
		for parentCount in [8, 16, 32] {
			let parents = (0..<parentCount).map { type("P\($0)", ["@Instantiated let v5Builder: Instantiator<T5>"]) }
			work[parentCount] = try await callerTableWork(ofMockRoot: "Root", in: [
				type("Root", root: true, mock: true, ["@Instantiated let v1: T1"]),
				type("T1", (0..<parentCount).map { "@Instantiated let p\($0): P\($0)" }),
				type("T5", ["@Received(onlyIfAvailable: true) let v2: T2?", "@Instantiated let v1: LazilyInstantiated<T1>"]),
				type("T2", []),
			] + parents)
		}
		#expect(work == [8: 205, 16: 357, 32: 661])
		let eight = try #require(work[8])
		let sixteen = try #require(work[16])
		let thirtyTwo = try #require(work[32])
		#expect(Double(sixteen) <= 2.2 * Double(eight))
		#expect(Double(thirtyTwo) <= 2.2 * Double(sixteen))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_answersEachBuilderOfPublicMock_whenCycleMemberReceivesBuildersADeclarationBesideItDeclares() async throws {
		// Row 151: `X` declares `cBuilder` and `dBuilder` beside `B`, whose `C` receives both, and `D` receives `cBuilder`.
		let table = try await callerTable(ofMockRoot: "Root", in: [
			"""
			import SafeDI
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable {
			    public init(b: B, x: X) {
			        self.b = b
			        self.x = x
			    }
			    @Instantiated let b: B
			    @Instantiated let x: X
			}
			""",
			"""
			import SafeDI
			@Instantiable
			public final class B: Instantiable {
			    public init(c: C) {
			        self.c = c
			    }
			    @Instantiated let c: C
			}
			""",
			"""
			import SafeDI
			@Instantiable
			public final class C: Instantiable {
			    public init(cBuilder: Instantiator<C>, dBuilder: Instantiator<D>) {
			        self.cBuilder = cBuilder
			        self.dBuilder = dBuilder
			    }
			    @Received let cBuilder: Instantiator<C>
			    @Received let dBuilder: Instantiator<D>
			}
			""",
			"""
			import SafeDI
			@Instantiable
			public final class X: Instantiable {
			    public init(cBuilder: Instantiator<C>, dBuilder: Instantiator<D>) {
			        self.cBuilder = cBuilder
			        self.dBuilder = dBuilder
			    }
			    @Instantiated let cBuilder: Instantiator<C>
			    @Instantiated let dBuilder: Instantiator<D>
			}
			""",
			"""
			import SafeDI
			@Instantiable
			public final class D: Instantiable {
			    public init(cBuilder: Instantiator<C>) {
			        self.cBuilder = cBuilder
			    }
			    @Received let cBuilder: Instantiator<C>
			}
			""",
		])
		#expect(table == [
			"B cBuilder Instantiator<C>: [C as cBuilder: Instantiator<C>] no parameter",
			"B dBuilder Instantiator<D>: [D as dBuilder: Instantiator<D>] no parameter",
			"C cBuilder Instantiator<C>: [C as cBuilder: Instantiator<C>] no parameter",
			"C dBuilder Instantiator<D>: [D as dBuilder: Instantiator<D>] no parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_answersLabelNamedApartByType_whenMockRootDeclaresItInAnotherForm() async throws {
		// Row 226: the mock root declares `apartValue` as `S41_ApartLegacy`, and the logger it receives reads it only if
		// available as `SendableLazilyInstantiated<S41_ApartValue>?` and renamed as `S41_ApartValue`, which the tracker
		// beside it declares and the mock root promotes. The root's binding of each form is the child that provides it, the
		// promoted lazy value, as 2.4.5 passes `apartValue_S41_ApartValue`; the alias's read, of no form, keeps the root's.
		let table = try await callerTable(ofMockRoot: "S41_ApartScreen", in: apartValueFiles())
		#expect(table == [
			"S41_ApartScreen apartLogger S41_ApartLogger: [mock root] no parameter",
			"S41_ApartScreen apartTracker S41_ApartTracker: [mock root] no parameter",
			"S41_ApartLogger apartValue S41_ApartValue: [S41_ApartValue as apartValue: SendableLazilyInstantiated<S41_ApartValue>] no parameter",
			"S41_ApartLogger apartValue SendableLazilyInstantiated<S41_ApartValue>: [S41_ApartValue as apartValue: SendableLazilyInstantiated<S41_ApartValue>] no parameter",
			"S41_ApartLogger apartValue: [S41_ApartScreen] no parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_givesNoCellToReadOfMemberMadeAgain_whenPromotionMakesCycleOfInstantiators() async throws {
		// `Third`'s mock promotes `firstBuilder`, whose `First` promotes `secondBuilder`, whose `Second` promotes
		// `thirdBuilder`: a loop of builders. Each member's function makes its mate again in its own body, so its read of
		// the mate's label is answered there and no call passes it: no cell, and no parameter.
		let table = try await callerTable(ofMockRoot: "Third", in: cycleOfInstantiatorsFiles())
		#expect(table == [
			"Third firstBuilder Instantiator<First>: [mock root] no parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_givesNoCellToReadOfMemberMadeAgain_whenCycleOfInstantiatorsIsDeclaredInAnotherOrder() async throws {
		// The graph of `callerTable_givesNoCellToReadOfMemberMadeAgain_whenPromotionMakesCycleOfInstantiators` with its files and each type's declarations in reverse order: the same table.
		let table = try await callerTable(ofMockRoot: "Third", in: Self.reordered(cycleOfInstantiatorsFiles()))
		#expect(table == [
			"Third firstBuilder Instantiator<First>: [mock root] no parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_answersAliasBeneathSiblingsBuilderWithTheSiblingsLabel_whenReceiverForwardsLabelOfItsOwn() async throws {
		// Row 190 in production: `T4` forwards a `t3` of its own and receives `T5`'s `t6Builder` only if available. A `T6` built
		// through it is `T5`'s, whose alias reads `T5`'s `t3`, never `T4`'s, as 2.4.5's `__safeDI_t6Builder(t3:)` in `T5`'s
		// function does.
		let table = try await callerTable(ofProductionRoot: "Root", in: [
			type("Root", root: true, ["@Instantiated let t5Builder: Instantiator<T5>"]),
			type("T5", ["@Forwarded let t3: T3", "@Instantiated let t4Builder: Instantiator<T4>", "@Instantiated let t6Builder: Instantiator<T6>"]),
			type("T4", ["@Forwarded let t3: T3", "@Received(onlyIfAvailable: true) let t6Builder: Instantiator<T6>?"]),
			type("T6", [#"@Received(fulfilledByDependencyNamed: "t3", ofType: T3.self) let renamed: T3"#]),
			type("T3", []),
		])
		#expect(table == [
			"T4 t6Builder Instantiator<T6>: [T5 as t5Builder: Instantiator<T5>] no parameter",
			"T6 t3 T3: [T5 as t5Builder: Instantiator<T5>] no parameter",
			"T6 t3: [T5 as t5Builder: Instantiator<T5>] no parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_takesNoParameterForReadOfMockRootsType_whenBuilderOfItsTypeCallsItself() async throws {
		// `Child`'s mock root reads `service` from the mock, and its `selfBuilder` builds a `Child` whose `selfBuilder` calls
		// its own function again. The mock root's body is no function, so the builder's function shares none of its reads,
		// and the builder's call of itself hands its cell only its own answer: no parameter, as 2.4.5 captures `service`.
		let table = try await callerTable(ofMockRoot: "Child", in: selfBuilderFiles())
		#expect(table == [
			"Child service Service: [mock root] no parameter",
			"Child service Service: [Service as service: Service] no parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_takesNoParameterForReadOfMockRootsType_whenSelfBuilderIsDeclaredInAnotherOrder() async throws {
		// The graph of `callerTable_takesNoParameterForReadOfMockRootsType_whenBuilderOfItsTypeCallsItself` with its files and each type's declarations in reverse order: the same table.
		let table = try await callerTable(ofMockRoot: "Child", in: Self.reordered(selfBuilderFiles()))
		#expect(table == [
			"Child service Service: [mock root] no parameter",
			"Child service Service: [Service as service: Service] no parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_takesNoParameterForReadOfAliasMadeAgain_whenTypeBuildsItsOwnAliasFromInstantiator() async throws {
		// `Leaf` receives `leafBuilderAlias` only if available, which its function makes again from its own builder: the read
		// is answered in its body, so no call of `Leaf` passes it.
		let table = try await callerTable(ofMockRoot: "Root", in: ownAliasFiles())
		#expect(table == [
			"Child leafBuilder Instantiator<Leaf>: [Child as child: Child] no parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_takesNoParameterForReadOfAliasMadeAgain_whenOwnAliasIsDeclaredInAnotherOrder() async throws {
		// The graph of `callerTable_takesNoParameterForReadOfAliasMadeAgain_whenTypeBuildsItsOwnAliasFromInstantiator` with its files and each type's declarations in reverse order: the same table.
		let table = try await callerTable(ofMockRoot: "Root", in: Self.reordered(ownAliasFiles()))
		#expect(table == [
			"Child leafBuilder Instantiator<Leaf>: [Child as child: Child] no parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_takesNoParameterForLoopMateEveryCallPassesAlike_whenSecondLoopOfBuildersSitsInsideCycleOfWorldBuiltTwoWays() async throws {
		// `T3` is built in two loops and is one function; every call passes it the root's `t1Builder`, directly or through
		// the caller's own one answer, so its cell holds one declaration and takes no parameter.
		let table = try await callerTable(ofMockRoot: "Root", in: loopsBuiltTwoWaysFiles())
		#expect(table == [
			"T3 t1Builder Instantiator<T1>: [T1 as t1Builder: Instantiator<T1>] no parameter",
			"T0 t1Builder Instantiator<T1>: [T1 as t1Builder: Instantiator<T1>] no parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_takesNoParameterForLoopMateEveryCallPassesAlike_whenLoopsAreDeclaredInAnotherOrder() async throws {
		// The graph of `callerTable_takesNoParameterForLoopMateEveryCallPassesAlike_whenSecondLoopOfBuildersSitsInsideCycleOfWorldBuiltTwoWays` with its files and each type's declarations in reverse order: the same table.
		let table = try await callerTable(ofMockRoot: "Root", in: Self.reordered(loopsBuiltTwoWaysFiles()))
		#expect(table == [
			"T3 t1Builder Instantiator<T1>: [T1 as t1Builder: Instantiator<T1>] no parameter",
			"T0 t1Builder Instantiator<T1>: [T1 as t1Builder: Instantiator<T1>] no parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_passesNilFromMockRootsBody_whenMockTakesNoValueOfTheLabel() async throws {
		// Tier omissions' D-3 graph: the mock root `T0` reads no `t3` from above, so `mock()` takes none, and a call from its
		// body that no declaration answers passes `nil`; the lazy `t3` the root declares answers the calls beneath it.
		let table = try await callerTable(ofMockRoot: "T0", in: mockTakesNoLabelFiles())
		#expect(table == [
			"T3 t3 T3: [nil, T3 as t3: LazilyInstantiated<T3>] optional parameter\n  from T0: nil\n  from T2: caller’s parameter",
			"T2 t3 T3: [nil, T3 as t3: LazilyInstantiated<T3>] optional parameter\n  from T0: T3 as t3: LazilyInstantiated<T3>\n  from T3: caller’s parameter\n  re-entering from T2: T3 as t3: LazilyInstantiated<T3>\n  closing from T2: caller’s parameter",
			"T4 t2Builder Instantiator<T2>: [T2 as t2Builder: Instantiator<T2>] no parameter",
			"T4 t3 T3: [nil, T3 as t3: LazilyInstantiated<T3>] optional parameter\n  from T2: caller’s parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_passesNilFromMockRootsBody_whenGraphIsDeclaredInAnotherOrder() async throws {
		// The graph of `callerTable_passesNilFromMockRootsBody_whenMockTakesNoValueOfTheLabel` with its files and each type's
		// declarations in reverse order: the same cells, listed in the order of the functions' first variants.
		let table = try await callerTable(ofMockRoot: "T0", in: Self.reordered(mockTakesNoLabelFiles()))
		#expect(table == [
			"T2 t3 T3: [nil, T3 as t3: LazilyInstantiated<T3>] optional parameter\n  from T0: T3 as t3: LazilyInstantiated<T3>\n  re-entering from T2: T3 as t3: LazilyInstantiated<T3>\n  from T3: caller’s parameter\n  closing from T2: caller’s parameter",
			"T3 t3 T3: [nil, T3 as t3: LazilyInstantiated<T3>] optional parameter\n  from T0: nil\n  from T2: caller’s parameter",
			"T4 t2Builder Instantiator<T2>: [T2 as t2Builder: Instantiator<T2>] no parameter",
			"T4 t3 T3: [nil, T3 as t3: LazilyInstantiated<T3>] optional parameter\n  from T2: caller’s parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_answersReentryOfLoopMemberSharedApartByTheEnteredPlace_whenMembersReadLabelFromAbove() async throws {
		// The loop of `A` and `B` of `callerTable_answersLoopMemberSharedApartWithoutParameter_whenAnotherParentBuildsItOffTheLoop`,
		// whose members also read `tag` only if available, which the root declares: `B`'s re-entry of `A`, a member its
		// parents' loops make again apart, is answered by the place the run entered.
		let table = try await callerTable(ofProductionRoot: "Root", in: [
			type("Root", root: true, ["@Instantiated let tag: Tag", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>", "@Instantiated let other: Other"]),
			type("Other", ["@Instantiated let aBuilder: Instantiator<A>"]),
			type("A", ["@Received let bBuilder: Instantiator<B>", "@Received(onlyIfAvailable: true) let tag: Tag?"]),
			type("B", ["@Received let aBuilder: Instantiator<A>", "@Received(onlyIfAvailable: true) let tag: Tag?"]),
			type("Tag", []),
		])
		#expect(table == [
			"A tag Tag: [Tag as tag: Tag, entered place] parameter\n  from Root: Tag as tag: Tag\n  re-entering from B: entered place\n  from Other: caller’s own tag Tag",
			"A bBuilder Instantiator<B>: [B as bBuilder: Instantiator<B>] no parameter",
			"B tag Tag: [Tag as tag: Tag] no parameter",
			"Other bBuilder Instantiator<B>: [B as bBuilder: Instantiator<B>] no parameter",
			"Other tag Tag: [Tag as tag: Tag] no parameter",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_answersReadOfCallersOwnLabelWithTheCaller_whenReceiverBeneathItReadsItsBuilder() async throws {
		// `B` receives `aBuilder`, which `A` is built as: beneath the root's `aBuilder` the call from `A` passes `A`'s own
		// label on, whose value is that `A`'s declaration, and `Other` passes its own `aBuilder`: two declarations.
		let table = try await callerTable(ofProductionRoot: "Root", in: [
			type("Root", root: true, ["@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let other: Other"]),
			type("Other", ["@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let b: B"]),
			type("A", ["@Instantiated let b: B"]),
			type("B", ["@Received let aBuilder: Instantiator<A>"]),
		])
		#expect(table == [
			"B aBuilder Instantiator<A>: [declarations] parameter\n  from A: A as aBuilder: Instantiator<A>\n  from Other: Other as other: Other",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callerTable_answersLabelNamedApartByType_whenGraphIsDeclaredInAnotherOrder() async throws {
		// The graph of `callerTable_answersLabelNamedApartByType_whenMockRootDeclaresItInAnotherForm` with its files and each
		// type's declarations in reverse order: the same cells.
		let table = try await callerTable(ofMockRoot: "S41_ApartScreen", in: Self.reordered(apartValueFiles()))
		#expect(table == [
			"S41_ApartScreen apartTracker S41_ApartTracker: [mock root] no parameter",
			"S41_ApartScreen apartLogger S41_ApartLogger: [mock root] no parameter",
			"S41_ApartLogger apartValue S41_ApartValue: [S41_ApartValue as apartValue: SendableLazilyInstantiated<S41_ApartValue>] no parameter",
			"S41_ApartLogger apartValue SendableLazilyInstantiated<S41_ApartValue>: [S41_ApartValue as apartValue: SendableLazilyInstantiated<S41_ApartValue>] no parameter",
			"S41_ApartLogger apartValue: [S41_ApartScreen] no parameter",
		])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `files` in reverse order, each with its property declarations in reverse order: a permutation of a graph that
	/// changes no answer.
	private static func reordered(_ files: [String]) -> [String] {
		files.reversed().map { file in
			var lines = file.components(separatedBy: "\n")
			let declarationLines = lines.indices.filter { lines[$0].trimmingCharacters(in: .whitespaces).hasPrefix("@Instantiated") || lines[$0].trimmingCharacters(in: .whitespaces).hasPrefix("@Received") || lines[$0].trimmingCharacters(in: .whitespaces).hasPrefix("@Forwarded") }
			let reversedDeclarations = declarationLines.map { lines[$0] }.reversed()
			for (index, line) in zip(declarationLines, reversedDeclarations) {
				lines[index] = line
			}
			return lines.joined(separator: "\n")
		}
	}

	/// The files of `callerTable_givesNoCellToReadOfMemberMadeAgain_whenPromotionMakesCycleOfInstantiators`.
	private func cycleOfInstantiatorsFiles() -> [String] {
		[
			type("First", mock: true, ["@Received let secondBuilder: Instantiator<Second>"]),
			type("Second", mock: true, ["@Received let thirdBuilder: Instantiator<Third>"]),
			type("Third", mock: true, ["@Received let firstBuilder: Instantiator<First>"]),
		]
	}

	/// The files of `callerTable_takesNoParameterForReadOfMockRootsType_whenBuilderOfItsTypeCallsItself`.
	private func selfBuilderFiles() -> [String] {
		[
			type("Root", root: true, mock: true, ["@Instantiated let service: Service", "@Instantiated let childBuilder: Instantiator<Child>"]),
			type("Child", mock: true, ["@Instantiated let selfBuilder: Instantiator<Child>", "@Received let service: Service"]),
			type("Service", mock: true, []),
		]
	}

	/// The files of `callerTable_takesNoParameterForReadOfAliasMadeAgain_whenTypeBuildsItsOwnAliasFromInstantiator`.
	private func ownAliasFiles() -> [String] {
		[
			type("Root", root: true, mock: true, ["@Instantiated let child: Child"]),
			type("Child", ["@Instantiated let leafBuilder: Instantiator<Leaf>", #"@Received(fulfilledByDependencyNamed: "leafBuilder", ofType: Instantiator<Leaf>.self, onlyIfAvailable: true) let leafBuilderAlias: Instantiator<Leaf>?"#]),
			type("Leaf", ["@Received(onlyIfAvailable: true) let leafBuilderAlias: Instantiator<Leaf>?"]),
		]
	}

	/// The files of `callerTable_takesNoParameterForLoopMateEveryCallPassesAlike_whenSecondLoopOfBuildersSitsInsideCycleOfWorldBuiltTwoWays`.
	private func loopsBuiltTwoWaysFiles() -> [String] {
		[
			"""
			@Instantiable(isRoot: true, generateMock: true)
			public final class Root: Instantiable {
			    public init(t1Builder: Instantiator<T1>, t3Builder: Instantiator<T3>, otherT3Builder: Instantiator<T3>, t7Builder: Instantiator<T7>, t8Builder: Instantiator<T8>) {
			        self.t1Builder = t1Builder
			        self.t3Builder = t3Builder
			        self.otherT3Builder = otherT3Builder
			        self.t7Builder = t7Builder
			        self.t8Builder = t8Builder
			    }
			    @Instantiated let t1Builder: Instantiator<T1>
			    @Instantiated let t3Builder: Instantiator<T3>
			    @Instantiated let otherT3Builder: Instantiator<T3>
			    @Instantiated let t7Builder: Instantiator<T7>
			    @Instantiated let t8Builder: Instantiator<T8>
			}
			""",
			"""
			@Instantiable
			public final class T0: Instantiable {
			    public init(t3Builder: Instantiator<T3>) {
			        self.t3Builder = t3Builder
			    }
			    @Instantiated let t3Builder: Instantiator<T3>
			}
			""",
			"""
			@Instantiable
			public final class T1: Instantiable {
			    public init(t3Builder: Instantiator<T3>) {
			        self.t3Builder = t3Builder
			    }
			    @Received let t3Builder: Instantiator<T3>
			}
			""",
			"""
			@Instantiable
			public final class T3: Instantiable {
			    public init(t0Builder: Instantiator<T0>, t1Builder: Instantiator<T1>) {
			        self.t0Builder = t0Builder
			        self.t1Builder = t1Builder
			    }
			    @Instantiated let t0Builder: Instantiator<T0>
			    @Received let t1Builder: Instantiator<T1>
			}
			""",
			"""
			@Instantiable
			public final class T7: Instantiable {
			    public init(t8Builder: Instantiator<T8>, t9Builder: Instantiator<T9>) {
			        self.t8Builder = t8Builder
			        self.t9Builder = t9Builder
			    }
			    @Received let t8Builder: Instantiator<T8>
			    @Instantiated let t9Builder: Instantiator<T9>
			}
			""",
			"""
			@Instantiable
			public final class T8: Instantiable {
			    public init(t7Builder: Instantiator<T7>) {
			        self.t7Builder = t7Builder
			    }
			    @Received let t7Builder: Instantiator<T7>
			}
			""",
			"""
			@Instantiable
			public final class T9: Instantiable {
			    public init(t7Builder: Instantiator<T7>, t8Builder: Instantiator<T8>) {
			        self.t7Builder = t7Builder
			        self.t8Builder = t8Builder
			    }
			    @Instantiated let t7Builder: Instantiator<T7>
			    @Instantiated let t8Builder: Instantiator<T8>
			}
			""",
		]
	}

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

	/// The files of `callerTable_answersLabelNamedApartByType_whenMockRootDeclaresItInAnotherForm` (row 226).
	private func apartValueFiles() -> [String] {
		[
			"""
			@Instantiable
			public final class S41_ApartValue: Instantiable, Sendable {
				public init() {}
			}
			""",
			"""
			@Instantiable
			public final class S41_ApartTracker: Instantiable, Sendable {
				public init(apartValue: SendableLazilyInstantiated<S41_ApartValue>) {
					self.apartValue = apartValue
				}

				@Instantiated let apartValue: SendableLazilyInstantiated<S41_ApartValue>
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class S41_ApartScreen: Instantiable, Sendable {
				public init(apartValue: S41_ApartLegacy, apartLogger: S41_ApartLogger, apartTracker: S41_ApartTracker) {
					self.apartValue = apartValue
					self.apartLogger = apartLogger
					self.apartTracker = apartTracker
				}

				@Instantiated let apartValue: S41_ApartLegacy
				@Received let apartLogger: S41_ApartLogger
				@Received let apartTracker: S41_ApartTracker
			}
			""",
			"""
			@Instantiable
			public final class S41_ApartLogger: Instantiable, Sendable {
				public init(apartValue: SendableLazilyInstantiated<S41_ApartValue>?, apartRenamed: S41_ApartValue) {
					self.apartValue = apartValue
					self.apartRenamed = apartRenamed
				}

				@Received(onlyIfAvailable: true) let apartValue: SendableLazilyInstantiated<S41_ApartValue>?
				@Received(fulfilledByDependencyNamed: "apartValue", ofType: S41_ApartValue.self) let apartRenamed: S41_ApartValue
			}
			""",
			"""
			@Instantiable
			public final class S41_ApartLegacy: Instantiable, Sendable {
				public init() {}
			}
			""",
		]
	}

	/// The files of `callerTable_passesNilFromMockRootsBody_whenMockTakesNoValueOfTheLabel` (tier omissions' D-3 graph).
	private func mockTakesNoLabelFiles() -> [String] {
		[
			"""
			@Instantiable(isRoot: true, generateMock: true)
			public final class T0: Instantiable {
				public init(t3: LazilyInstantiated<T3>, t2Builder: Instantiator<T2>) { self.t3 = t3; self.t2Builder = t2Builder }
				@Instantiated let t3: LazilyInstantiated<T3>
				@Instantiated let t2Builder: Instantiator<T2>
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class T2: Instantiable {
				public init(t4Builder: Instantiator<T4>, t3Builder: Instantiator<T3>) { self.t4Builder = t4Builder; self.t3Builder = t3Builder }
				@Instantiated let t4Builder: Instantiator<T4>
				@Instantiated let t3Builder: Instantiator<T3>
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class T3: Instantiable {
				public init(t2Builder: Instantiator<T2>) { self.t2Builder = t2Builder }
				@Instantiated let t2Builder: Instantiator<T2>
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class T4: Instantiable {
				public init(t3: T3?, t2Builder: Instantiator<T2>) { self.t3 = t3; self.t2Builder = t2Builder }
				@Received(onlyIfAvailable: true) let t3: T3?
				@Received let t2Builder: Instantiator<T2>
			}
			""",
		]
	}
}
