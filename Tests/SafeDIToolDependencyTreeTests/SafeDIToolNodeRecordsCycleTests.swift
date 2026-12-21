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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

struct SafeDIToolNodeRecordsCycleTests: ~Copyable {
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
	mutating func generate_laysOutRootAsTheTreeDoes_whenTwoTypesInstantiateEachOther() async throws {
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
					}

					@Instantiable public final class A: Instantiable {
					    @Instantiated let bBuilder: Instantiator<B>
					    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }
					}

					@Instantiable public final class B: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder() -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            return A(bBuilder: bBuilder)
			        }
			        func __safeDI_bBuilder() -> B {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return B(aBuilder: aBuilder)
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        self.init(aBuilder: aBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresClosedOnFunctionSendable_whenSendableLazyWrapperClosesCycleOnIt() async throws {
		// `Panel`'s `SendableLazilyInstantiated<Model>` closes the cycle on the root's function that builds `Model`, so that
		// function is `@Sendable`, and so is every function it calls, as 2.4.5 declares them; a plain one does not compile.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable, @unchecked Sendable {
					    @Instantiated let model: Model
					    @Instantiated let screenBuilder: Instantiator<Screen>
					    public init(model: Model, screenBuilder: Instantiator<Screen>) { self.model = model; self.screenBuilder = screenBuilder }
					}

					@Instantiable public final class Screen: Instantiable, @unchecked Sendable {
					    @Received(onlyIfAvailable: true) let model: Model?
					    @Instantiated let panelBuilder: Instantiator<Panel>
					    public init(model: Model?, panelBuilder: Instantiator<Panel>) { self.model = model; self.panelBuilder = panelBuilder }
					}

					@Instantiable public final class Panel: Instantiable, @unchecked Sendable {
					    @Instantiated let model: SendableLazilyInstantiated<Model>
					    @Instantiated let modelBuilder: Instantiator<Model>
					    public init(model: SendableLazilyInstantiated<Model>, modelBuilder: Instantiator<Model>) { self.model = model; self.modelBuilder = modelBuilder }
					}

					@Instantiable public final class Model: Instantiable, @unchecked Sendable {
					    @Instantiated let screenBuilder: Instantiator<Screen>
					    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_model(model: SendableLazilyInstantiated<Model?>) -> Model {
			            let screenBuilder = Instantiator<Screen> {
			                __safeDI_screenBuilder(model: LazilyInstantiated<Model?> { model.instance })
			            }
			            return Model(screenBuilder: screenBuilder)
			        }
			        func __safeDI_screenBuilder(model: LazilyInstantiated<Model?>) -> Screen {
			            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
			            return Screen(model: model.instance, panelBuilder: panelBuilder)
			        }
			        func __safeDI_panelBuilder() -> Panel {
			            let model = SendableLazilyInstantiated<Model> {
			                __safeDI_model_(model: SendableLazilyInstantiated<Model?> { nil })
			            }
			            let modelBuilder = Instantiator<Model> {
			                __safeDI_model(model: SendableLazilyInstantiated<Model?> { model.instance })
			            }
			            return Panel(model: model, modelBuilder: modelBuilder)
			        }
			        @Sendable nonisolated func __safeDI_model_(model: SendableLazilyInstantiated<Model?>) -> Model {
			            let screenBuilder = Instantiator<Screen> {
			                __safeDI_screenBuilder_(model: model)
			            }
			            return Model(screenBuilder: screenBuilder)
			        }
			        @Sendable nonisolated func __safeDI_screenBuilder_(model: SendableLazilyInstantiated<Model?>) -> Screen {
			            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_)
			            return Screen(model: model.instance, panelBuilder: panelBuilder)
			        }
			        @Sendable nonisolated func __safeDI_panelBuilder_() -> Panel {
			            let model = SendableLazilyInstantiated<Model> {
			                __safeDI_model_(model: SendableLazilyInstantiated<Model?> { nil })
			            }
			            let modelBuilder = Instantiator<Model> {
			                __safeDI_model_(model: SendableLazilyInstantiated<Model?> { model.instance })
			            }
			            return Panel(model: model, modelBuilder: modelBuilder)
			        }
			        let model: Model = __safeDI_model(model: SendableLazilyInstantiated<Model?> { nil })
			        let screenBuilder = Instantiator<Screen> {
			            __safeDI_screenBuilder(model: LazilyInstantiated<Model?> { model })
			        }
			        self.init(model: model, screenBuilder: screenBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenCycleForwardsValueAndReceivesOneRootDeclares() async throws {
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let leaf: Leaf
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(leaf: Leaf, aBuilder: Instantiator<A>) { self.leaf = leaf; self.aBuilder = aBuilder }
					}

					@Instantiable public final class A: Instantiable {
					    @Forwarded let id: Int
					    @Received let leaf: Leaf
					    @Instantiated let bBuilder: Instantiator<B>
					    public init(id: Int, leaf: Leaf, bBuilder: Instantiator<B>) { self.id = id; self.leaf = leaf; self.bBuilder = bBuilder }
					}

					@Instantiable public final class B: Instantiable {
					    @Received let id: Int
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(id: Int, aBuilder: Instantiator<A>) { self.id = id; self.aBuilder = aBuilder }
					}

					@Instantiable public final class Leaf: Instantiable { public init() {} }
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let leaf = Leaf()
			        func __safeDI_aBuilder(id: Int) -> A {
			            let bBuilder = Instantiator<B> {
			                __safeDI_bBuilder(id: id)
			            }
			            return A(id: id, leaf: leaf, bBuilder: bBuilder)
			        }
			        func __safeDI_bBuilder(id: Int) -> B {
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(id: $0)
			            }
			            return B(id: id, aBuilder: aBuilder)
			        }
			        let aBuilder = Instantiator<A> {
			            __safeDI_aBuilder(id: $0)
			        }
			        self.init(leaf: leaf, aBuilder: aBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenCycleMemberReceivesValueItsCycleDeclaresAfterTheBuilder() async throws {
		// `A` declares `bBuilder` before `model`, which `B`'s tree receives: `A` builds `model` first.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
					}

					@Instantiable public final class A: Instantiable {
					    @Instantiated let bBuilder: Instantiator<B>
					    @Instantiated let model: Model
					    public init(bBuilder: Instantiator<B>, model: Model) { self.bBuilder = bBuilder; self.model = model }
					}

					@Instantiable public final class B: Instantiable {
					    @Received let model: Model
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(model: Model, aBuilder: Instantiator<A>) { self.model = model; self.aBuilder = aBuilder }
					}

					@Instantiable public final class Model: Instantiable { public init() {} }
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder() -> A {
			            let model = Model()
			            let bBuilder = Instantiator<B> {
			                __safeDI_bBuilder(model: model)
			            }
			            return A(bBuilder: bBuilder, model: model)
			        }
			        func __safeDI_bBuilder(model: Model) -> B {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return B(model: model, aBuilder: aBuilder)
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        self.init(aBuilder: aBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenCycleClosesThroughConstant() async throws {
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
					}

					@Instantiable public final class A: Instantiable {
					    @Instantiated let b: B
					    public init(b: B) { self.b = b }
					}

					@Instantiable public final class B: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder() -> A {
			            let b: B = __safeDI_b()
			            return A(b: b)
			        }
			        func __safeDI_b() -> B {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return B(aBuilder: aBuilder)
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        self.init(aBuilder: aBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenCycleMemberIsBuiltOnTwoBranchesThatCloseOnOnePlace() async throws {
		// `C` is built beneath `A` and beneath `B`, and each place of it closes on `A`'s.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
					}

					@Instantiable public final class A: Instantiable {
					    @Instantiated let bBuilder: Instantiator<B>
					    @Instantiated let cBuilder: Instantiator<C>
					    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>) { self.bBuilder = bBuilder; self.cBuilder = cBuilder }
					}

					@Instantiable public final class B: Instantiable {
					    @Instantiated let cBuilder: Instantiator<C>
					    public init(cBuilder: Instantiator<C>) { self.cBuilder = cBuilder }
					}

					@Instantiable public final class C: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder() -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
			            return A(bBuilder: bBuilder, cBuilder: cBuilder)
			        }
			        func __safeDI_bBuilder() -> B {
			            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
			            return B(cBuilder: cBuilder)
			        }
			        func __safeDI_cBuilder() -> C {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return C(aBuilder: aBuilder)
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        self.init(aBuilder: aBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysRootOutAsTheTreeDoes_whenCycleMemberIsBuiltWhereItClosesOnAnotherPlace() async throws {
		// `C` is built beneath `B`, where it closes on `B`'s place, and beneath `A`, where it builds `B` again: two places of
		// `C`, each closing on what is above it.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
					}

					@Instantiable public final class A: Instantiable {
					    @Instantiated let bBuilder: Instantiator<B>
					    @Instantiated let cBuilder: Instantiator<C>
					    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>) { self.bBuilder = bBuilder; self.cBuilder = cBuilder }
					}

					@Instantiable public final class B: Instantiable {
					    @Instantiated let cBuilder: Instantiator<C>
					    public init(cBuilder: Instantiator<C>) { self.cBuilder = cBuilder }
					}

					@Instantiable public final class C: Instantiable {
					    @Instantiated let bBuilder: Instantiator<B>
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) { self.bBuilder = bBuilder; self.aBuilder = aBuilder }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder() -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
			            return A(bBuilder: bBuilder, cBuilder: cBuilder)
			        }
			        func __safeDI_bBuilder() -> B {
			            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
			            return B(cBuilder: cBuilder)
			        }
			        func __safeDI_cBuilder() -> C {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return C(bBuilder: bBuilder, aBuilder: aBuilder)
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        self.init(aBuilder: aBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesValueBuiltAboveCall_whenCycleMemberBuiltTwoWaysReceivesItOnlyIfAvailable() async throws {
		// `T1` receives `t2` only if available, beneath `Root`’s `t2`, where it is still being built, and beneath `t1Builder`,
		// where it is built: the per-type plan's functions take `t2` as an optional parameter, which the first call passes
		// `nil` and the second `t2`, as the tree does.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let t2: T2
					    @Instantiated let t1Builder: Instantiator<T0>
					    public init(t2: T2, t1Builder: Instantiator<T0>) { self.t2 = t2; self.t1Builder = t1Builder }
					}
					@Instantiable public final class T0: Instantiable {
					    @Instantiated let t2Builder: Instantiator<T2>
					    public init(t2Builder: Instantiator<T2>) { self.t2Builder = t2Builder }
					}
					@Instantiable public final class T2: Instantiable {
					    @Instantiated(fulfilledByType: "T1", erasedToConcreteExistential: true) let anyT1Builder: ErasedInstantiator<(), AnyT1>
					    public init(anyT1Builder: ErasedInstantiator<(), AnyT1>) { self.anyT1Builder = anyT1Builder }
					}
					@Instantiable public final class T1: Instantiable {
					    @Received(onlyIfAvailable: true) let t2: T2?
					    @Instantiated let t0Builder: Instantiator<T0>
					    public init(t2: T2?, t0Builder: Instantiator<T0>) { self.t2 = t2; self.t0Builder = t0Builder }
					}
					public final class AnyT1 {
					    public init(_ value: T1) { self.value = value }
					    public let value: T1
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t2(t2: T2?) -> T2 {
			            let anyT1Builder = ErasedInstantiator<(), AnyT1> {
			                AnyT1(__safeDI_anyT1Builder(t2: t2))
			            }
			            return T2(anyT1Builder: anyT1Builder)
			        }
			        func __safeDI_anyT1Builder(t2: T2?) -> T1 {
			            let t0Builder = Instantiator<T0> {
			                __safeDI_t0Builder(t2: t2)
			            }
			            return T1(t2: t2, t0Builder: t0Builder)
			        }
			        func __safeDI_t0Builder(t2: T2?) -> T0 {
			            let t2Builder = Instantiator<T2> {
			                __safeDI_t2(t2: t2)
			            }
			            return T0(t2Builder: t2Builder)
			        }
			        let t2: T2 = __safeDI_t2(t2: nil)
			        let t1Builder = Instantiator<T0> {
			            __safeDI_t0Builder(t2: t2)
			        }
			        self.init(t2: t2, t1Builder: t1Builder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromThePerTypePlan_whenALoopOfBuildersMakesItsMembersAgainInAWorldBuiltTwoWays() async throws {
		// `T2` is built as `anyT2Builder` and as `t2Builder`, so its cycle members are built two ways, and `Root`'s builders of
		// `T2` and `T0` form loops whose members each make again inside their functions. The per-type plan lays the loops out
		// as a mock's layout does, one function per variant, and no function takes a label a loop makes again.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(anyT2Builder: SendableErasedInstantiator<(), AnyT2>, t2Builder: SendableInstantiator<T2>, t0Builder: Instantiator<T0>) {
					        self.anyT2Builder = anyT2Builder
					        self.t2Builder = t2Builder
					        self.t0Builder = t0Builder
					    }
					    @Instantiated(fulfilledByType: "T2", erasedToConcreteExistential: true) let anyT2Builder: SendableErasedInstantiator<(), AnyT2>
					    @Instantiated let t2Builder: SendableInstantiator<T2>
					    @Instantiated let t0Builder: Instantiator<T0>
					}
					@Instantiable
					public final class T0: Instantiable, @unchecked Sendable {
					    public init(t2Builder: Instantiator<T2>, t0BuilderAlias: Instantiator<T0>, anyT2Builder: SendableErasedInstantiator<(), AnyT2>) {
					        self.t2Builder = t2Builder
					        self.t0BuilderAlias = t0BuilderAlias
					        self.anyT2Builder = anyT2Builder
					    }
					    @Instantiated let t2Builder: Instantiator<T2>
					    @Received(fulfilledByDependencyNamed: "t0Builder", ofType: Instantiator<T0>.self) let t0BuilderAlias: Instantiator<T0>
					    @Received let anyT2Builder: SendableErasedInstantiator<(), AnyT2>
					}
					@Instantiable
					public final class T2: Instantiable, @unchecked Sendable {
					    public init(anyT2Builder: SendableErasedInstantiator<(), AnyT2>, t2Builder: SendableInstantiator<T2>) {
					        self.anyT2Builder = anyT2Builder
					        self.t2Builder = t2Builder
					    }
					    @Instantiated(fulfilledByType: "T2", erasedToConcreteExistential: true) let anyT2Builder: SendableErasedInstantiator<(), AnyT2>
					    @Instantiated let t2Builder: SendableInstantiator<T2>
					}
					public final class AnyT2: Sendable {
					    public init(_ value: T2) { self.value = value }
					    public let value: T2
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        @Sendable nonisolated func __safeDI_anyT2Builder() -> T2 {
			            let anyT2Builder = SendableErasedInstantiator<(), AnyT2> {
			                AnyT2(__safeDI_anyT2Builder())
			            }
			            let t2Builder = SendableInstantiator<T2>(__safeDI_anyT2Builder)
			            return T2(anyT2Builder: anyT2Builder, t2Builder: t2Builder)
			        }
			        let anyT2Builder = SendableErasedInstantiator<(), AnyT2> {
			            AnyT2(__safeDI_anyT2Builder())
			        }
			        let t2Builder = SendableInstantiator<T2>(__safeDI_anyT2Builder)
			        func __safeDI_t2Builder() -> T2 {
			            let anyT2Builder = SendableErasedInstantiator<(), AnyT2> {
			                AnyT2(__safeDI_anyT2Builder())
			            }
			            let t2Builder = SendableInstantiator<T2>(__safeDI_anyT2Builder)
			            return T2(anyT2Builder: anyT2Builder, t2Builder: t2Builder)
			        }
			        func __safeDI_t0Builder(t0Builder: Instantiator<T0>) -> T0 {
			            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			            let t0BuilderAlias: Instantiator<T0> = t0Builder // Declared as T0.t0BuilderAlias
			            return T0(t2Builder: t2Builder, t0BuilderAlias: t0BuilderAlias, anyT2Builder: anyT2Builder)
			        }
			        func __safeDI_make_t0Builder() -> Instantiator<T0> {
			            Instantiator<T0> {
			                __safeDI_t0Builder(t0Builder: __safeDI_make_t0Builder())
			            }
			        }
			        let t0Builder = __safeDI_make_t0Builder()
			        self.init(anyT2Builder: anyT2Builder, t2Builder: t2Builder, t0Builder: t0Builder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenTheFactsAnswerTheParametersOfTheFunctionACycleClosesOn() async throws {
		// `Step`, between `Screen`'s place and the call that closes the cycle on it, declares `session`, which `Screen` receives,
		// so `Screen`'s function takes it, as the facts answer.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let session: Session
					    @Instantiated let screenBuilder: Instantiator<Screen>
					    public init(session: Session, screenBuilder: Instantiator<Screen>) { self.session = session; self.screenBuilder = screenBuilder }
					}

					@Instantiable public final class Session: Instantiable {
					    public init() {}
					}

					@Instantiable public final class Screen: Instantiable {
					    @Received let session: Session
					    @Instantiated let stepBuilder: Instantiator<Step>
					    public init(session: Session, stepBuilder: Instantiator<Step>) { self.session = session; self.stepBuilder = stepBuilder }
					}

					@Instantiable public final class Step: Instantiable {
					    @Instantiated let session: Session
					    @Instantiated let screenBuilder: Instantiator<Screen>
					    public init(session: Session, screenBuilder: Instantiator<Screen>) { self.session = session; self.screenBuilder = screenBuilder }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let session = Session()
			        func __safeDI_screenBuilder(session: Session) -> Screen {
			            let stepBuilder = Instantiator<Step>(__safeDI_stepBuilder)
			            return Screen(session: session, stepBuilder: stepBuilder)
			        }
			        func __safeDI_stepBuilder() -> Step {
			            let session = Session()
			            let screenBuilder = Instantiator<Screen> {
			                __safeDI_screenBuilder(session: session)
			            }
			            return Step(session: session, screenBuilder: screenBuilder)
			        }
			        let screenBuilder = Instantiator<Screen> {
			            __safeDI_screenBuilder(session: session)
			        }
			        self.init(session: session, screenBuilder: screenBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenFunctionBetweenCycleClosingCallAndClosedOnFunctionMakesLoopMemberAgain() async throws {
		// `T1` makes its own `t1Builder` again and closes the cycle on `T3`'s function, which `T0` builds `T1` in: each
		// function rebinds the member it makes again at its top, before the call that closes the cycle reads it.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let hostBuilder: Instantiator<Host>"]),
					seamFixtureType(named: "Host", isFinalClass: true, declarations: ["@Forwarded let t1Builder: Instantiator<T1>", "@Instantiated let t3Builder: Instantiator<T3>"]),
					seamFixtureType(named: "T3", isFinalClass: true, declarations: ["@Instantiated let t0Builder: Instantiator<T0>", "@Received let t1Builder: Instantiator<T1>"]),
					seamFixtureType(named: "T0", isFinalClass: true, declarations: ["@Instantiated let t1Builder: Instantiator<T1>"]),
					seamFixtureType(named: "T1", isFinalClass: true, declarations: ["@Instantiated let t3Builder: Instantiator<T3>"]),
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t3Builder(t1Builder: Instantiator<T1>) -> T3 {
			            let t0Builder = Instantiator<T0>(__safeDI_t0Builder)
			            return T3(t0Builder: t0Builder, t1Builder: t1Builder)
			        }
			        func __safeDI_t0Builder() -> T0 {
			            func __safeDI_make_t1Builder() -> Instantiator<T1> {
			                Instantiator<T1> {
			                    __safeDI_t1Builder(t1Builder: __safeDI_make_t1Builder())
			                }
			            }
			            let t1Builder = __safeDI_make_t1Builder()
			            return T0(t1Builder: t1Builder)
			        }
			        func __safeDI_t1Builder(t1Builder: Instantiator<T1>) -> T1 {
			            let t3Builder = Instantiator<T3> {
			                __safeDI_t3Builder(t1Builder: t1Builder)
			            }
			            return T1(t3Builder: t3Builder)
			        }
			        func __safeDI_hostBuilder(t1Builder: Instantiator<T1>) -> Host {
			            let t3Builder = Instantiator<T3> {
			                __safeDI_t3Builder(t1Builder: t1Builder)
			            }
			            return Host(t1Builder: t1Builder, t3Builder: t3Builder)
			        }
			        let hostBuilder = Instantiator<Host> {
			            __safeDI_hostBuilder(t1Builder: $0)
			        }
			        self.init(hostBuilder: hostBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutLoopMembersReceivedFunctionNamedApart_whenSiblingsBuilderFunctionHasItsName() async throws {
		// `Root`'s body declares `__safeDI_screenBuilder_received` for its own `screenBuilder_received`, so the function every
		// wrapper of `screenBuilder` hands is named apart in that body, as the tree names it.
		let (_, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
					seamFixtureType(named: "Other", isFinalClass: true, declarations: []),
					seamFixtureType(named: "Screen", isFinalClass: true, declarations: ["@Received let session: Session", "@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail"]),
					seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Received let screenBuilder: Instantiator<Screen>"]),
					seamFixtureType(named: "Step", isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"]),
					seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let screenBuilder_received: Instantiator<Other>"]),
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutLoopMembersReceivedFunctionNamedApart_whenCallBeneathClosesCycleOnEnclosingFunctionOfItsName() async throws {
		// `Tail`, beneath `Flow`'s body, closes a cycle on `__safeDI_screenBuilder_received`, the function that encloses the
		// body, so the function every wrapper of `screenBuilder` hands is named apart in that body, as the tree names it.
		let (_, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
					seamFixtureType(named: "Screen", isFinalClass: true, declarations: ["@Received let session: Session", "@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail"]),
					seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Received let screenBuilder: Instantiator<Screen>"]),
					seamFixtureType(named: "Step", isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"]),
					seamFixtureType(named: "Tail", isFinalClass: true, declarations: ["@Instantiated let screenBuilder_received: Instantiator<Flow>"]),
					seamFixtureType(named: "Flow", isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let tail: Tail"]),
					seamFixtureType(named: "Shell", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let screenBuilder_received: Instantiator<Flow>"]),
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutLoopMembersReceivedFunctionUnderItsName_whenAliasInLoopMemberHasLabelOfIt() async throws {
		// `Screen`'s alias `screenBuilder_received` declares no builder function, so the function every wrapper of
		// `screenBuilder` hands keeps its name in `Root`'s body, as the tree names it.
		let (_, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
					seamFixtureType(named: "Screen", isFinalClass: true, declarations: ["@Received let session: Session", "@Received(fulfilledByDependencyNamed: \"session\", ofType: Session.self) let screenBuilder_received: Session", "@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail"]),
					seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Received let screenBuilder: Instantiator<Screen>"]),
					seamFixtureType(named: "Step", isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"]),
					seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"]),
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutLoopMembersReceivedFunctionNamedApart_whenBodyClosesCycleOnItsEnclosingFunctionOfItsName() async throws {
		// `Flow`'s body itself closes a cycle on `__safeDI_screenBuilder_received`, the function that encloses it, so the
		// function every wrapper of `screenBuilder` hands is named apart in that body, as the tree names it.
		let (_, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
					seamFixtureType(named: "Screen", isFinalClass: true, declarations: ["@Received let session: Session", "@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail"]),
					seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Received let screenBuilder: Instantiator<Screen>"]),
					seamFixtureType(named: "Step", isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"]),
					seamFixtureType(named: "Flow", isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let screenBuilder_received: Instantiator<Flow>"]),
					seamFixtureType(named: "Shell", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let screenBuilder_received: Instantiator<Flow>"]),
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenTypeReceivesBuilderInWorldWithCycle() async throws {
		// `Detail` receives `screenBuilder`, which the cycle of `Screen` and `Step` builds: `Screen` is a loop of one, which
		// rebinds `screenBuilder` at its top, and the cycle closes on its function, which takes no parameter.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let screenBuilder: Instantiator<Screen>
					    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
					}

					@Instantiable public final class Screen: Instantiable {
					    @Instantiated let stepBuilder: Instantiator<Step>
					    @Instantiated let detail: Detail
					    public init(stepBuilder: Instantiator<Step>, detail: Detail) { self.stepBuilder = stepBuilder; self.detail = detail }
					}

					@Instantiable public final class Detail: Instantiable {
					    @Received let screenBuilder: Instantiator<Screen>
					    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
					}

					@Instantiable public final class Step: Instantiable {
					    @Instantiated let screenBuilder: Instantiator<Screen>
					    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_screenBuilder(screenBuilder: Instantiator<Screen>) -> Screen {
			            let stepBuilder = Instantiator<Step>(__safeDI_stepBuilder)
			            let detail = Detail(screenBuilder: screenBuilder)
			            return Screen(stepBuilder: stepBuilder, detail: detail)
			        }
			        func __safeDI_stepBuilder() -> Step {
			            func __safeDI_make_screenBuilder_() -> Instantiator<Screen> {
			                Instantiator<Screen> {
			                    __safeDI_screenBuilder(screenBuilder: __safeDI_make_screenBuilder_())
			                }
			            }
			            let screenBuilder = __safeDI_make_screenBuilder_()
			            return Step(screenBuilder: screenBuilder)
			        }
			        func __safeDI_make_screenBuilder() -> Instantiator<Screen> {
			            Instantiator<Screen> {
			                __safeDI_screenBuilder(screenBuilder: __safeDI_make_screenBuilder())
			            }
			        }
			        let screenBuilder = __safeDI_make_screenBuilder()
			        self.init(screenBuilder: screenBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromThePerTypePlan_whenALoopOfOneIsBuiltTwoWays() async throws {
		// `T2` is built as `Root`'s `t2` and as `t2Builder`, so its cycle's members are built two ways. `T4` makes only itself
		// again, a loop of one, and a cycle closes on its function: the function takes no parameter and rebinds `t4Builder`
		// at its top, as each function that makes it again does.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let t2: T2
					    @Instantiated let t4Builder: Instantiator<T4>
					    public init(t2: T2, t4Builder: Instantiator<T4>) { self.t2 = t2; self.t4Builder = t4Builder }
					}

					@Instantiable public final class T2: Instantiable {
					    @Instantiated let t3Builder: Instantiator<T3>
					    @Received let t4Builder: Instantiator<T4>
					    public init(t3Builder: Instantiator<T3>, t4Builder: Instantiator<T4>) { self.t3Builder = t3Builder; self.t4Builder = t4Builder }
					}

					@Instantiable public final class T3: Instantiable {
					    @Instantiated let t4Builder: Instantiator<T4>
					    @Instantiated let t2Builder: Instantiator<T2>
					    public init(t4Builder: Instantiator<T4>, t2Builder: Instantiator<T2>) { self.t4Builder = t4Builder; self.t2Builder = t2Builder }
					}

					@Instantiable public final class T4: Instantiable {
					    @Instantiated let t2Builder: Instantiator<T2>
					    public init(t2Builder: Instantiator<T2>) { self.t2Builder = t2Builder }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_t4Builder(t4Builder: Instantiator<T4>) -> T4 {
			            let t2Builder = Instantiator<T2> {
			                __safeDI_t2Builder(t4Builder: t4Builder)
			            }
			            return T4(t2Builder: t2Builder)
			        }
			        func __safeDI_t2Builder(t4Builder: Instantiator<T4>) -> T2 {
			            let t3Builder = Instantiator<T3>(__safeDI_t3Builder)
			            return T2(t3Builder: t3Builder, t4Builder: t4Builder)
			        }
			        func __safeDI_t3Builder() -> T3 {
			            func __safeDI_make_t4Builder_() -> Instantiator<T4> {
			                Instantiator<T4> {
			                    __safeDI_t4Builder(t4Builder: __safeDI_make_t4Builder_())
			                }
			            }
			            let t4Builder = __safeDI_make_t4Builder_()
			            let t2Builder = Instantiator<T2> {
			                __safeDI_t2Builder(t4Builder: t4Builder)
			            }
			            return T3(t4Builder: t4Builder, t2Builder: t2Builder)
			        }
			        func __safeDI_make_t4Builder() -> Instantiator<T4> {
			            Instantiator<T4> {
			                __safeDI_t4Builder(t4Builder: __safeDI_make_t4Builder())
			            }
			        }
			        let t4Builder = __safeDI_make_t4Builder()
			        let t2: T2 = __safeDI_t2Builder(t4Builder: t4Builder)
			        self.init(t2: t2, t4Builder: t4Builder)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenLoopMembersWithMatesTakeCycleParameters() async throws {
		// `R` builds `A0` and `A1`, a loop of two whose details receive the mate's builder, and each `Step` makes both again.
		// Each member's function takes its mate as a parameter, and each body wraps its members through `_received`
		// functions that make the mate again first: one function per member, where the tree nests the rest of the loop in
		// each member's step.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class R: Instantiable {
					    public init(a0Builder: Instantiator<A0>, a1Builder: Instantiator<A1>) { self.a0Builder = a0Builder; self.a1Builder = a1Builder; }
					    @Instantiated let a0Builder: Instantiator<A0>
					    @Instantiated let a1Builder: Instantiator<A1>
					}
					@Instantiable
					public final class A0: Instantiable {
					    public init(detail: Detail0, stepBuilder: Instantiator<Step0>) { self.detail = detail; self.stepBuilder = stepBuilder; }
					    @Instantiated let detail: Detail0
					    @Instantiated let stepBuilder: Instantiator<Step0>
					}
					@Instantiable
					public final class Step0: Instantiable {
					    public init(a1Builder: Instantiator<A1>, a0Builder: Instantiator<A0>) { self.a1Builder = a1Builder; self.a0Builder = a0Builder; }
					    @Instantiated let a1Builder: Instantiator<A1>
					    @Instantiated let a0Builder: Instantiator<A0>
					}
					@Instantiable
					public final class Detail0: Instantiable {
					    public init(a1Builder: Instantiator<A1>) { self.a1Builder = a1Builder; }
					    @Received let a1Builder: Instantiator<A1>
					}
					@Instantiable
					public final class A1: Instantiable {
					    public init(detail: Detail1, stepBuilder: Instantiator<Step1>) { self.detail = detail; self.stepBuilder = stepBuilder; }
					    @Instantiated let detail: Detail1
					    @Instantiated let stepBuilder: Instantiator<Step1>
					}
					@Instantiable
					public final class Step1: Instantiable {
					    public init(a0Builder: Instantiator<A0>, a1Builder: Instantiator<A1>) { self.a0Builder = a0Builder; self.a1Builder = a1Builder; }
					    @Instantiated let a0Builder: Instantiator<A0>
					    @Instantiated let a1Builder: Instantiator<A1>
					}
					@Instantiable
					public final class Detail1: Instantiable {
					    public init(a0Builder: Instantiator<A0>) { self.a0Builder = a0Builder; }
					    @Received let a0Builder: Instantiator<A0>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"R+SafeDI.swift": generatedFileHeader + """
			extension R {
			    public convenience init() {
			        func __safeDI_a0Builder(a1Builder: Instantiator<A1>) -> A0 {
			            let detail = Detail0(a1Builder: a1Builder)
			            let stepBuilder = Instantiator<Step0>(__safeDI_stepBuilder)
			            return A0(detail: detail, stepBuilder: stepBuilder)
			        }
			        func __safeDI_stepBuilder() -> Step0 {
			            func __safeDI_make_a1Builder_() -> Instantiator<A1> {
			                Instantiator<A1> {
			                    __safeDI_a1Builder(a0Builder: __safeDI_make_a0Builder_())
			                }
			            }
			            func __safeDI_make_a0Builder_() -> Instantiator<A0> {
			                Instantiator<A0> {
			                    __safeDI_a0Builder(a1Builder: __safeDI_make_a1Builder_())
			                }
			            }
			            let a1Builder = __safeDI_make_a1Builder_()
			            let a0Builder = __safeDI_make_a0Builder_()
			            return Step0(a1Builder: a1Builder, a0Builder: a0Builder)
			        }
			        func __safeDI_a1Builder(a0Builder: Instantiator<A0>) -> A1 {
			            let detail = Detail1(a0Builder: a0Builder)
			            let stepBuilder = Instantiator<Step1>(__safeDI_stepBuilder_)
			            return A1(detail: detail, stepBuilder: stepBuilder)
			        }
			        func __safeDI_stepBuilder_() -> Step1 {
			            func __safeDI_make_a0Builder__() -> Instantiator<A0> {
			                Instantiator<A0> {
			                    __safeDI_a0Builder(a1Builder: __safeDI_make_a1Builder__())
			                }
			            }
			            func __safeDI_make_a1Builder__() -> Instantiator<A1> {
			                Instantiator<A1> {
			                    __safeDI_a1Builder(a0Builder: __safeDI_make_a0Builder__())
			                }
			            }
			            let a0Builder = __safeDI_make_a0Builder__()
			            let a1Builder = __safeDI_make_a1Builder__()
			            return Step1(a0Builder: a0Builder, a1Builder: a1Builder)
			        }
			        func __safeDI_make_a0Builder() -> Instantiator<A0> {
			            Instantiator<A0> {
			                __safeDI_a0Builder(a1Builder: __safeDI_make_a1Builder())
			            }
			        }
			        func __safeDI_make_a1Builder() -> Instantiator<A1> {
			            Instantiator<A1> {
			                __safeDI_a1Builder(a0Builder: __safeDI_make_a0Builder())
			            }
			        }
			        let a0Builder = __safeDI_make_a0Builder()
			        let a1Builder = __safeDI_make_a1Builder()
			        self.init(a0Builder: a0Builder, a1Builder: a1Builder)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesMateMadeAgainToReturnedCall_whenLoopMemberReceivesItsMateOnlyIfAvailable() async throws {
		// `First` receives `secondBuilder` only if available, and `Third`, inside `First`, makes both again. `First`'s
		// `_received` function makes `Second` again before its returned call, so that call passes the builder it binds,
		// as the tree does, not the `nil` the root's body holds before `Second` is placed after it.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(firstBuilder: Instantiator<First>, secondBuilder: Instantiator<Second>) {
					        self.firstBuilder = firstBuilder
					        self.secondBuilder = secondBuilder
					    }

					    @Instantiated let firstBuilder: Instantiator<First>
					    @Instantiated let secondBuilder: Instantiator<Second>
					}

					@Instantiable
					public final class First: Instantiable {
					    public init(secondBuilder: Instantiator<Second>?, thirdBuilder: Instantiator<Third>) {
					        self.secondBuilder = secondBuilder
					        self.thirdBuilder = thirdBuilder
					    }

					    @Received(onlyIfAvailable: true) let secondBuilder: Instantiator<Second>?
					    @Instantiated let thirdBuilder: Instantiator<Third>
					}

					@Instantiable
					public final class Second: Instantiable {
					    public init(firstBuilder: Instantiator<First>) {
					        self.firstBuilder = firstBuilder
					    }

					    @Received let firstBuilder: Instantiator<First>
					}

					@Instantiable
					public final class Third: Instantiable {
					    public init(firstBuilder: Instantiator<First>, secondBuilder: Instantiator<Second>) {
					        self.firstBuilder = firstBuilder
					        self.secondBuilder = secondBuilder
					    }

					    @Instantiated let firstBuilder: Instantiator<First>
					    @Instantiated let secondBuilder: Instantiator<Second>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_firstBuilder(secondBuilder: Instantiator<Second>?) -> First {
			            let thirdBuilder = Instantiator<Third>(__safeDI_thirdBuilder)
			            return First(secondBuilder: secondBuilder, thirdBuilder: thirdBuilder)
			        }
			        func __safeDI_thirdBuilder() -> Third {
			            func __safeDI_make_firstBuilder_() -> Instantiator<First> {
			                Instantiator<First> {
			                    __safeDI_firstBuilder(secondBuilder: __safeDI_make_secondBuilder_())
			                }
			            }
			            func __safeDI_make_secondBuilder_() -> Instantiator<Second> {
			                Instantiator<Second> {
			                    __safeDI_secondBuilder(firstBuilder: __safeDI_make_firstBuilder_())
			                }
			            }
			            let firstBuilder = __safeDI_make_firstBuilder_()
			            let secondBuilder = __safeDI_make_secondBuilder_()
			            return Third(firstBuilder: firstBuilder, secondBuilder: secondBuilder)
			        }
			        func __safeDI_secondBuilder(firstBuilder: Instantiator<First>) -> Second {
			            Second(firstBuilder: firstBuilder)
			        }
			        func __safeDI_make_firstBuilder() -> Instantiator<First> {
			            Instantiator<First> {
			                __safeDI_firstBuilder(secondBuilder: __safeDI_make_secondBuilder())
			            }
			        }
			        func __safeDI_make_secondBuilder() -> Instantiator<Second> {
			            Instantiator<Second> {
			                __safeDI_secondBuilder(firstBuilder: __safeDI_make_firstBuilder())
			            }
			        }
			        let firstBuilder = __safeDI_make_firstBuilder()
			        let secondBuilder = __safeDI_make_secondBuilder()
			        self.init(firstBuilder: firstBuilder, secondBuilder: secondBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenLoopMemberWhoseFunctionTakesCycleParameterIsBuiltInsideAnotherFunction() async throws {
		// `Flow`, which the root builds behind an instantiator, holds `Screen`'s loop of one, whose function takes `session`:
		// `Flow`'s function declares `__safeDI_screenBuilder_received` after `Screen`'s function, as the tree does.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let flowBuilder: Instantiator<Flow>
					    public init(flowBuilder: Instantiator<Flow>) { self.flowBuilder = flowBuilder }
					}

					@Instantiable public final class Flow: Instantiable {
					    @Instantiated let session: Session
					    @Instantiated let screenBuilder: Instantiator<Screen>
					    public init(session: Session, screenBuilder: Instantiator<Screen>) { self.session = session; self.screenBuilder = screenBuilder }
					}

					@Instantiable public final class Screen: Instantiable {
					    @Received let session: Session
					    @Instantiated let stepBuilder: Instantiator<Step>
					    @Instantiated let detail: Detail
					    public init(session: Session, stepBuilder: Instantiator<Step>, detail: Detail) { self.session = session; self.stepBuilder = stepBuilder; self.detail = detail }
					}

					@Instantiable public final class Detail: Instantiable {
					    @Received let screenBuilder: Instantiator<Screen>
					    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
					}

					@Instantiable public final class Session: Instantiable {
					    public init() {}
					}

					@Instantiable public final class Step: Instantiable {
					    @Instantiated let session: Session
					    @Instantiated let screenBuilder: Instantiator<Screen>
					    public init(session: Session, screenBuilder: Instantiator<Screen>) { self.session = session; self.screenBuilder = screenBuilder }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_screenBuilder(session: Session, screenBuilder: Instantiator<Screen>) -> Screen {
			            let stepBuilder = Instantiator<Step>(__safeDI_stepBuilder)
			            let detail = Detail(screenBuilder: screenBuilder)
			            return Screen(session: session, stepBuilder: stepBuilder, detail: detail)
			        }
			        func __safeDI_stepBuilder() -> Step {
			            let session = Session()
			            func __safeDI_make_screenBuilder_() -> Instantiator<Screen> {
			                Instantiator<Screen> {
			                    __safeDI_screenBuilder(session: session, screenBuilder: __safeDI_make_screenBuilder_())
			                }
			            }
			            let screenBuilder = __safeDI_make_screenBuilder_()
			            return Step(session: session, screenBuilder: screenBuilder)
			        }
			        func __safeDI_flowBuilder() -> Flow {
			            let session = Session()
			            func __safeDI_make_screenBuilder() -> Instantiator<Screen> {
			                Instantiator<Screen> {
			                    __safeDI_screenBuilder(session: session, screenBuilder: __safeDI_make_screenBuilder())
			                }
			            }
			            let screenBuilder = __safeDI_make_screenBuilder()
			            return Flow(session: session, screenBuilder: screenBuilder)
			        }
			        let flowBuilder = Instantiator<Flow>(__safeDI_flowBuilder)
			        self.init(flowBuilder: flowBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenLoopMemberWhoseFunctionTakesCycleParameterIsBuiltInsideSendableFunction() async throws {
		// `Flow`, which the root builds behind a `SendableInstantiator`, holds `Screen`'s loop of one, whose function takes
		// `session`: `Flow`'s `@Sendable` function declares `__safeDI_screenBuilder_received` after `Screen`'s function.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let flowBuilder: SendableInstantiator<Flow>
					    public init(flowBuilder: SendableInstantiator<Flow>) { self.flowBuilder = flowBuilder }
					}

					@Instantiable public final class Flow: Instantiable {
					    @Instantiated let session: Session
					    @Instantiated let screenBuilder: Instantiator<Screen>
					    public init(session: Session, screenBuilder: Instantiator<Screen>) { self.session = session; self.screenBuilder = screenBuilder }
					}

					@Instantiable public final class Screen: Instantiable {
					    @Received let session: Session
					    @Instantiated let stepBuilder: Instantiator<Step>
					    @Instantiated let detail: Detail
					    public init(session: Session, stepBuilder: Instantiator<Step>, detail: Detail) { self.session = session; self.stepBuilder = stepBuilder; self.detail = detail }
					}

					@Instantiable public final class Detail: Instantiable {
					    @Received let screenBuilder: Instantiator<Screen>
					    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
					}

					@Instantiable public final class Session: Instantiable {
					    public init() {}
					}

					@Instantiable public final class Step: Instantiable {
					    @Instantiated let session: Session
					    @Instantiated let screenBuilder: Instantiator<Screen>
					    public init(session: Session, screenBuilder: Instantiator<Screen>) { self.session = session; self.screenBuilder = screenBuilder }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        @Sendable nonisolated func __safeDI_screenBuilder(session: Session, screenBuilder: Instantiator<Screen>) -> Screen {
			            let stepBuilder = Instantiator<Step>(__safeDI_stepBuilder)
			            let detail = Detail(screenBuilder: screenBuilder)
			            return Screen(session: session, stepBuilder: stepBuilder, detail: detail)
			        }
			        @Sendable nonisolated func __safeDI_stepBuilder() -> Step {
			            let session = Session()
			            func __safeDI_make_screenBuilder_() -> Instantiator<Screen> {
			                Instantiator<Screen> {
			                    __safeDI_screenBuilder(session: session, screenBuilder: __safeDI_make_screenBuilder_())
			                }
			            }
			            let screenBuilder = __safeDI_make_screenBuilder_()
			            return Step(session: session, screenBuilder: screenBuilder)
			        }
			        @Sendable nonisolated func __safeDI_flowBuilder() -> Flow {
			            let session = Session()
			            func __safeDI_make_screenBuilder() -> Instantiator<Screen> {
			                Instantiator<Screen> {
			                    __safeDI_screenBuilder(session: session, screenBuilder: __safeDI_make_screenBuilder())
			                }
			            }
			            let screenBuilder = __safeDI_make_screenBuilder()
			            return Flow(session: session, screenBuilder: screenBuilder)
			        }
			        let flowBuilder = SendableInstantiator<Flow>(__safeDI_flowBuilder)
			        self.init(flowBuilder: flowBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_joinsCapturesOncePerClass_whenChainOfClassesReachesLoopMembersReceivedFunction() async throws {
		// A chain of screens, each opening the next through an `Instantiator`, above the `Flow` of the cell before, whose
		// `_received` function each screen's function reaches. What the functions a class reaches capture is joined once per
		// class and call, so the work grows with the chain: 49 at 20 screens and 89 at 40 (a callee's set leaves out the
		// statements each call of it binds). Walked from each class of the chain, it read the chain's calls once per class,
		// growing with the square of its length.
		var totals = [Int]()
		for chainLength in [20, 40] {
			let workTotals = GenerationWorkTotals()
			let (_, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				try await GenerationWork.$observer.withValue(workTotals.observer) {
					try await executeSafeDIToolTest(
						swiftFileContent: Self.chainAboveLoopMembersReceivedFunction(chainLength: chainLength) + [unrelatedLibraryType],
						buildSwiftOutputDirectory: true,
						filesToDelete: &filesToDelete,
						// The code is what the cells before compare; this one counts how it is laid out.
						skipCompileVerification: true,
					)
				}
			}
			var total = 0
			for work in workTotals.recorded where work.step == .joiningCapturesOfCalledFunctions {
				total += work.elementCount
			}
			totals.append(total)
			#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		}
		#expect(totals == [49, 89])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenLoopMemberFunctionTakesCycleParameter() async throws {
		// `Detail` receives `screenBuilder`, so `Screen` is a loop of one, and `Step` declares `session` and closes the cycle on
		// `Screen`'s function, which takes `session`: the root wraps `screenBuilder` through `__safeDI_screenBuilder_received`,
		// which the records declare after the function, as the tree does.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let session: Session
					    @Instantiated let screenBuilder: Instantiator<Screen>
					    public init(session: Session, screenBuilder: Instantiator<Screen>) { self.session = session; self.screenBuilder = screenBuilder }
					}

					@Instantiable public final class Session: Instantiable {
					    public init() {}
					}

					@Instantiable public final class Screen: Instantiable {
					    @Received let session: Session
					    @Instantiated let stepBuilder: Instantiator<Step>
					    @Instantiated let detail: Detail
					    public init(session: Session, stepBuilder: Instantiator<Step>, detail: Detail) { self.session = session; self.stepBuilder = stepBuilder; self.detail = detail }
					}

					@Instantiable public final class Detail: Instantiable {
					    @Received let screenBuilder: Instantiator<Screen>
					    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
					}

					@Instantiable public final class Step: Instantiable {
					    @Instantiated let session: Session
					    @Instantiated let screenBuilder: Instantiator<Screen>
					    public init(session: Session, screenBuilder: Instantiator<Screen>) { self.session = session; self.screenBuilder = screenBuilder }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let session = Session()
			        func __safeDI_screenBuilder(session: Session, screenBuilder: Instantiator<Screen>) -> Screen {
			            let stepBuilder = Instantiator<Step>(__safeDI_stepBuilder)
			            let detail = Detail(screenBuilder: screenBuilder)
			            return Screen(session: session, stepBuilder: stepBuilder, detail: detail)
			        }
			        func __safeDI_stepBuilder() -> Step {
			            let session = Session()
			            func __safeDI_make_screenBuilder_() -> Instantiator<Screen> {
			                Instantiator<Screen> {
			                    __safeDI_screenBuilder(session: session, screenBuilder: __safeDI_make_screenBuilder_())
			                }
			            }
			            let screenBuilder = __safeDI_make_screenBuilder_()
			            return Step(session: session, screenBuilder: screenBuilder)
			        }
			        func __safeDI_make_screenBuilder() -> Instantiator<Screen> {
			            Instantiator<Screen> {
			                __safeDI_screenBuilder(session: session, screenBuilder: __safeDI_make_screenBuilder())
			            }
			        }
			        let screenBuilder = __safeDI_make_screenBuilder()
			        self.init(session: session, screenBuilder: screenBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenCycleReentersNodeWhoseReceiveAnotherDeclarationAnswers() async throws {
		// `Reader` receives `tag`, which the root declares above `A` and `B` declares on the cycle of `A` and `B`: the call
		// from `B` closes the cycle on `A`'s function, which takes `tag` as a parameter, the facts' parameter of `A`, and
		// is passed the root's `tag` and `B`'s.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let tag: Instantiator<Tag>
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(tag: Instantiator<Tag>, aBuilder: Instantiator<A>) { self.tag = tag; self.aBuilder = aBuilder }
					}

					@Instantiable public final class A: Instantiable {
					    @Instantiated let reader: Reader
					    @Instantiated let b: B
					    public init(reader: Reader, b: B) { self.reader = reader; self.b = b }
					}

					@Instantiable public final class B: Instantiable {
					    @Instantiated let tag: Instantiator<Tag>
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(tag: Instantiator<Tag>, aBuilder: Instantiator<A>) { self.tag = tag; self.aBuilder = aBuilder }
					}

					@Instantiable public final class Reader: Instantiable {
					    @Received let tag: Instantiator<Tag>
					    public init(tag: Instantiator<Tag>) { self.tag = tag }
					}

					@Instantiable public final class Tag: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_tag() -> Tag {
			            Tag()
			        }
			        let tag = Instantiator<Tag>(__safeDI_tag)
			        func __safeDI_aBuilder(tag: Instantiator<Tag>) -> A {
			            let reader = Reader(tag: tag)
			            let b: B = __safeDI_b()
			            return A(reader: reader, b: b)
			        }
			        func __safeDI_b() -> B {
			            let tag = Instantiator<Tag>(__safeDI_tag)
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(tag: tag)
			            }
			            return B(tag: tag, aBuilder: aBuilder)
			        }
			        let aBuilder = Instantiator<A> {
			            __safeDI_aBuilder(tag: tag)
			        }
			        self.init(tag: tag, aBuilder: aBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenBuilderOfAnotherTypeSharesCycleMembersLabel() async throws {
		// `Other`'s `aBuilder` builds `Leaf`, and the root's `aBuilder` builds `A`, on the cycle of `A` and `B`. No call
		// that closes the cycle is beneath `Other`, so its body keeps the name, and the root's functions are named apart
		// where they are laid out.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    @Instantiated let other: Other
					    public init(aBuilder: Instantiator<A>, other: Other) { self.aBuilder = aBuilder; self.other = other }
					}

					@Instantiable public final class A: Instantiable {
					    @Instantiated let bBuilder: Instantiator<B>
					    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }
					}

					@Instantiable public final class B: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
					}

					@Instantiable public final class Other: Instantiable {
					    @Instantiated let aBuilder: Instantiator<Leaf>
					    public init(aBuilder: Instantiator<Leaf>) { self.aBuilder = aBuilder }
					}

					@Instantiable public final class Leaf: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder() -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            return A(bBuilder: bBuilder)
			        }
			        func __safeDI_bBuilder() -> B {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return B(aBuilder: aBuilder)
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        func __safeDI_aBuilder_() -> Leaf {
			            Leaf()
			        }
			        func __safeDI_other() -> Other {
			            let aBuilder = Instantiator<Leaf>(__safeDI_aBuilder_)
			            return Other(aBuilder: aBuilder)
			        }
			        let other: Other = __safeDI_other()
			        self.init(aBuilder: aBuilder, other: other)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenBodyBetweenCycleMemberAndCloserDeclaresBuilderOfItsName() async throws {
		// `A`'s body declares `aBuilder` for `Leaf` beside `bBuilder`, whose tree closes the cycle on the root's `aBuilder`,
		// so `A`'s body names `Leaf`'s function apart.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
					}

					@Instantiable public final class A: Instantiable {
					    @Instantiated let bBuilder: Instantiator<B>
					    @Instantiated let aBuilder: Instantiator<Leaf>
					    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<Leaf>) {
					        self.bBuilder = bBuilder
					        self.aBuilder = aBuilder
					    }
					}

					@Instantiable public final class B: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
					}

					@Instantiable public final class Leaf: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder() -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            let aBuilder = Instantiator<Leaf>(__safeDI_aBuilder_)
			            return A(bBuilder: bBuilder, aBuilder: aBuilder)
			        }
			        func __safeDI_bBuilder() -> B {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return B(aBuilder: aBuilder)
			        }
			        func __safeDI_aBuilder_() -> Leaf {
			            Leaf()
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        self.init(aBuilder: aBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenCallClosesCycleOnFunctionItsBodyRenamed() async throws {
		// `A`'s body names `C`'s `aBuilder` apart from the root's, which `bBuilder`'s tree closes on, and `D` closes the
		// cycle of `C` and `D` on `C`'s function by its new name.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
					}

					@Instantiable public final class A: Instantiable {
					    @Instantiated let bBuilder: Instantiator<B>
					    @Instantiated let aBuilder: Instantiator<C>
					    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<C>) {
					        self.bBuilder = bBuilder
					        self.aBuilder = aBuilder
					    }
					}

					@Instantiable public final class B: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
					}

					@Instantiable public final class C: Instantiable {
					    @Instantiated let dBuilder: Instantiator<D>
					    public init(dBuilder: Instantiator<D>) { self.dBuilder = dBuilder }
					}

					@Instantiable public final class D: Instantiable {
					    @Instantiated let aBuilder: Instantiator<C>
					    public init(aBuilder: Instantiator<C>) { self.aBuilder = aBuilder }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder() -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            let aBuilder = Instantiator<C>(__safeDI_aBuilder_)
			            return A(bBuilder: bBuilder, aBuilder: aBuilder)
			        }
			        func __safeDI_bBuilder() -> B {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return B(aBuilder: aBuilder)
			        }
			        func __safeDI_aBuilder_() -> C {
			            let dBuilder = Instantiator<D>(__safeDI_dBuilder)
			            return C(dBuilder: dBuilder)
			        }
			        func __safeDI_dBuilder() -> D {
			            let aBuilder = Instantiator<C>(__safeDI_aBuilder_)
			            return D(aBuilder: aBuilder)
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        self.init(aBuilder: aBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_closesOnPlaceAbove_whenCallReachesAnotherVariantOfDeclarationOnThePath() async throws {
		// `Root` declares `x` lazily and `Mid` declares it by value, so `Mid`'s call of `A` reaches another variant of `A`'s
		// declaration than `Root`'s, where node records close the cycle on `Root`'s place of it, as today's tree does, and
		// `A`'s function takes `x`, which `Mid` declares between.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let x: LazilyInstantiated<X>
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(x: LazilyInstantiated<X>, aBuilder: Instantiator<A>) {
					        self.x = x
					        self.aBuilder = aBuilder
					    }
					}

					@Instantiable public final class A: Instantiable {
					    @Instantiated let midBuilder: Instantiator<Mid>
					    @Instantiated let dBuilder: Instantiator<D>
					    public init(midBuilder: Instantiator<Mid>, dBuilder: Instantiator<D>) {
					        self.midBuilder = midBuilder
					        self.dBuilder = dBuilder
					    }
					}

					@Instantiable public final class Mid: Instantiable {
					    @Instantiated let x: X
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(x: X, aBuilder: Instantiator<A>) {
					        self.x = x
					        self.aBuilder = aBuilder
					    }
					}

					@Instantiable public final class D: Instantiable {
					    @Received let x: X
					    public init(x: X) { self.x = x }
					}

					@Instantiable public final class X: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_x() -> X {
			            X()
			        }
			        let x = LazilyInstantiated<X>(__safeDI_x)
			        func __safeDI_aBuilder(x: LazilyInstantiated<X>) -> A {
			            let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
			            let dBuilder = Instantiator<D> {
			                __safeDI_dBuilder(x: x)
			            }
			            return A(midBuilder: midBuilder, dBuilder: dBuilder)
			        }
			        func __safeDI_midBuilder() -> Mid {
			            let x = X()
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(x: LazilyInstantiated<X> { x })
			            }
			            return Mid(x: x, aBuilder: aBuilder)
			        }
			        func __safeDI_dBuilder(x: LazilyInstantiated<X>) -> D {
			            D(x: x.instance)
			        }
			        let aBuilder = Instantiator<A> {
			            __safeDI_aBuilder(x: x)
			        }
			        self.init(x: x, aBuilder: aBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenSharedPlaceBuildsAnotherVariantOfDeclarationOnThePath() async throws {
		// `Root` builds `Mid` first, whose tree builds the variant of `A` that reads `Mid`'s `x`. `Root`'s `aBuilder` then
		// reaches `Mid`'s shared place beneath its own variant of `A`, where today's tree closes the cycle on that place.
		// The records write the shared place once, building `Mid`'s own variant: other text, the same values, which the
		// test does not judge against the tree's text.
		let (output, reports) = try await try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let x: LazilyInstantiated<X>
					    @Instantiated let midBuilder: Instantiator<Mid>
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(x: LazilyInstantiated<X>, midBuilder: Instantiator<Mid>, aBuilder: Instantiator<A>) {
					        self.x = x
					        self.midBuilder = midBuilder
					        self.aBuilder = aBuilder
					    }
					}

					@Instantiable public final class A: Instantiable {
					    @Instantiated let midBuilder: Instantiator<Mid>
					    @Instantiated let dBuilder: Instantiator<D>
					    public init(midBuilder: Instantiator<Mid>, dBuilder: Instantiator<D>) {
					        self.midBuilder = midBuilder
					        self.dBuilder = dBuilder
					    }
					}

					@Instantiable public final class Mid: Instantiable {
					    @Instantiated let x: X
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(x: X, aBuilder: Instantiator<A>) {
					        self.x = x
					        self.aBuilder = aBuilder
					    }
					}

					@Instantiable public final class D: Instantiable {
					    @Received let x: X
					    public init(x: X) { self.x = x }
					}

					@Instantiable public final class X: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_x() -> X {
			            X()
			        }
			        let x = LazilyInstantiated<X>(__safeDI_x)
			        func __safeDI_midBuilder() -> Mid {
			            let x = X()
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(x: LazilyInstantiated<X> { x })
			            }
			            return Mid(x: x, aBuilder: aBuilder)
			        }
			        func __safeDI_aBuilder(x: LazilyInstantiated<X>) -> A {
			            let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
			            let dBuilder = Instantiator<D> {
			                __safeDI_dBuilder(x: x)
			            }
			            return A(midBuilder: midBuilder, dBuilder: dBuilder)
			        }
			        func __safeDI_dBuilder(x: LazilyInstantiated<X>) -> D {
			            D(x: x.instance)
			        }
			        let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
			        let aBuilder = Instantiator<A> {
			            __safeDI_aBuilder(x: x)
			        }
			        self.init(x: x, midBuilder: midBuilder, aBuilder: aBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenSharedPlaceBuildsTwinOfPlaceOnThePath() async throws {
		// `Root` builds `Second` first, whose `model` is on the cycle through `secondBuilder`. `First`'s lazy `model`, its
		// twin, then reaches `secondBuilder`'s shared place, where today's tree closes the cycle on the lazy `model`. The
		// records build the shared place's own variant there, whose places differ from the tree's, which the test does not
		// judge: the text is the same.
		let (output, reports) = try await try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let secondBuilder: Instantiator<Second>
					    @Instantiated let firstBuilder: Instantiator<First>
					    public init(secondBuilder: Instantiator<Second>, firstBuilder: Instantiator<First>) {
					        self.secondBuilder = secondBuilder
					        self.firstBuilder = firstBuilder
					    }
					}

					@Instantiable public final class First: Instantiable {
					    @Instantiated let theme: Theme
					    @Instantiated let model: LazilyInstantiated<Model>
					    public init(theme: Theme, model: LazilyInstantiated<Model>) {
					        self.theme = theme
					        self.model = model
					    }
					}

					@Instantiable public final class Second: Instantiable {
					    @Instantiated let theme: Theme
					    @Instantiated let model: Model
					    public init(theme: Theme, model: Model) {
					        self.theme = theme
					        self.model = model
					    }
					}

					@Instantiable public final class Model: Instantiable {
					    @Received let theme: Theme
					    @Instantiated let secondBuilder: Instantiator<Second>
					    public init(theme: Theme, secondBuilder: Instantiator<Second>) {
					        self.theme = theme
					        self.secondBuilder = secondBuilder
					    }
					}

					@Instantiable public final class Theme: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_secondBuilder() -> Second {
			            let theme = Theme()
			            let model: Model = __safeDI_model(theme: theme)
			            return Second(theme: theme, model: model)
			        }
			        func __safeDI_model(theme: Theme) -> Model {
			            let secondBuilder = Instantiator<Second>(__safeDI_secondBuilder)
			            return Model(theme: theme, secondBuilder: secondBuilder)
			        }
			        let secondBuilder = Instantiator<Second>(__safeDI_secondBuilder)
			        func __safeDI_firstBuilder() -> First {
			            let theme = Theme()
			            let model = LazilyInstantiated<Model> {
			                __safeDI_model(theme: theme)
			            }
			            return First(theme: theme, model: model)
			        }
			        let firstBuilder = Instantiator<First>(__safeDI_firstBuilder)
			        self.init(secondBuilder: secondBuilder, firstBuilder: firstBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenTwinsHoldLabelTheirSharedPlaceReadsInTwoForms() async throws {
		// The shape above, with `Second` holding `theme` lazily where `First` holds it by value (base corpus seeds 4148 and
		// 4923): the tree lays out `model` again for the lazy `theme`, where the records' one shared place calls the
		// function the root's `secondBuilder` calls. Each `Second` still builds its own `theme` and `model`: other text,
		// the same values, which the test does not judge against the tree's text.
		let (output, reports) = try await try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let secondBuilder: Instantiator<Second>
					    @Instantiated let firstBuilder: Instantiator<First>
					    public init(secondBuilder: Instantiator<Second>, firstBuilder: Instantiator<First>) {
					        self.secondBuilder = secondBuilder
					        self.firstBuilder = firstBuilder
					    }
					}

					@Instantiable public final class First: Instantiable {
					    @Instantiated let theme: Theme
					    @Instantiated let model: Model
					    public init(theme: Theme, model: Model) {
					        self.theme = theme
					        self.model = model
					    }
					}

					@Instantiable public final class Second: Instantiable {
					    @Instantiated let theme: LazilyInstantiated<Theme>
					    @Instantiated let model: LazilyInstantiated<Model>
					    public init(theme: LazilyInstantiated<Theme>, model: LazilyInstantiated<Model>) {
					        self.theme = theme
					        self.model = model
					    }
					}

					@Instantiable public final class Model: Instantiable {
					    @Received let theme: Theme
					    @Instantiated let secondBuilder: Instantiator<Second>
					    public init(theme: Theme, secondBuilder: Instantiator<Second>) {
					        self.theme = theme
					        self.secondBuilder = secondBuilder
					    }
					}

					@Instantiable public final class Theme: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_secondBuilder() -> Second {
			            let theme = LazilyInstantiated<Theme>(__safeDI_theme)
			            let model = LazilyInstantiated<Model> {
			                __safeDI_model(theme: theme)
			            }
			            return Second(theme: theme, model: model)
			        }
			        func __safeDI_model(theme: LazilyInstantiated<Theme>) -> Model {
			            let secondBuilder = Instantiator<Second>(__safeDI_secondBuilder)
			            return Model(theme: theme.instance, secondBuilder: secondBuilder)
			        }
			        func __safeDI_theme() -> Theme {
			            Theme()
			        }
			        let secondBuilder = Instantiator<Second>(__safeDI_secondBuilder)
			        func __safeDI_firstBuilder() -> First {
			            let theme = Theme()
			            let model: Model = __safeDI_model(theme: LazilyInstantiated<Theme> { theme })
			            return First(theme: theme, model: model)
			        }
			        let firstBuilder = Instantiator<First>(__safeDI_firstBuilder)
			        self.init(secondBuilder: secondBuilder, firstBuilder: firstBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutSeamsOwnRootFromNodeRecords_whenSharedPlaceInSeamsOwnTreeBuildsTwinOfPlaceOnThePath() async throws {
		// The shape above inside a seam's own tree (seam corpus seeds 35 and 84): the tree's function `secondBuilder`'s
		// closer calls takes `theme`, and its place beneath the twin is a closer, where the records' `model` takes nothing
		// and builds the shared place, passing `Second`'s own `theme`, as the tree's closer passes it: the same values,
		// which the test does not judge against the tree's places.
		let (_, reports) = try await try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let seam: Seam
					    public init(seam: Seam) {
					        self.seam = seam
					    }
					}

					@Instantiable(generateDependencyTree: true) public final class Seam: Instantiable {
					    @Instantiated let secondBuilder: Instantiator<Second>
					    @Instantiated let firstBuilder: Instantiator<First>
					    public init(secondBuilder: Instantiator<Second>, firstBuilder: Instantiator<First>) {
					        self.secondBuilder = secondBuilder
					        self.firstBuilder = firstBuilder
					    }
					}

					@Instantiable public final class First: Instantiable {
					    @Instantiated let theme: Theme
					    @Instantiated let model: LazilyInstantiated<Model>
					    public init(theme: Theme, model: LazilyInstantiated<Model>) {
					        self.theme = theme
					        self.model = model
					    }
					}

					@Instantiable public final class Second: Instantiable {
					    @Instantiated let theme: Theme
					    @Instantiated let model: Model
					    public init(theme: Theme, model: Model) {
					        self.theme = theme
					        self.model = model
					    }
					}

					@Instantiable public final class Model: Instantiable {
					    @Received let theme: Theme
					    @Instantiated let secondBuilder: Instantiator<Second>
					    public init(theme: Theme, secondBuilder: Instantiator<Second>) {
					        self.theme = theme
					        self.secondBuilder = secondBuilder
					    }
					}

					@Instantiable public final class Theme: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(reports.filter { $0.root == "Seam" }.map(\.refusal) == [nil, nil])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenTwoBodiesNameOneVariantsFunctionApart() async throws {
		// `A`'s body names `Leaf`'s `aBuilder` apart from the root's, which `bBuilder`'s tree closes on, and `Other`'s body
		// keeps the name of the same variant's function: the variant's one place takes the name apart, and `Other`'s body
		// calls it by that name, as the tree's shared generator does.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    @Instantiated let other: Other
					    public init(aBuilder: Instantiator<A>, other: Other) {
					        self.aBuilder = aBuilder
					        self.other = other
					    }
					}

					@Instantiable public final class A: Instantiable {
					    @Instantiated let bBuilder: Instantiator<B>
					    @Instantiated let aBuilder: Instantiator<Leaf>
					    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<Leaf>) {
					        self.bBuilder = bBuilder
					        self.aBuilder = aBuilder
					    }
					}

					@Instantiable public final class B: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
					}

					@Instantiable public final class Other: Instantiable {
					    @Instantiated let aBuilder: Instantiator<Leaf>
					    public init(aBuilder: Instantiator<Leaf>) { self.aBuilder = aBuilder }
					}

					@Instantiable public final class Leaf: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder() -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            let aBuilder = Instantiator<Leaf>(__safeDI_aBuilder_)
			            return A(bBuilder: bBuilder, aBuilder: aBuilder)
			        }
			        func __safeDI_bBuilder() -> B {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return B(aBuilder: aBuilder)
			        }
			        func __safeDI_aBuilder_() -> Leaf {
			            Leaf()
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        func __safeDI_other() -> Other {
			            let aBuilder = Instantiator<Leaf>(__safeDI_aBuilder_)
			            return Other(aBuilder: aBuilder)
			        }
			        let other: Other = __safeDI_other()
			        self.init(aBuilder: aBuilder, other: other)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenCycleClosesInsideSendableFunction() async throws {
		// `B` is built in a `@Sendable` function, from which the call that closes the cycle refers to `A`'s function, which
		// is `@Sendable` too.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
					}

					@Instantiable public final class A: Instantiable {
					    @Instantiated let bBuilder: SendableInstantiator<B>
					    public init(bBuilder: SendableInstantiator<B>) { self.bBuilder = bBuilder }
					}

					@Instantiable public final class B: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        @Sendable nonisolated func __safeDI_bBuilder() -> B {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder_)
			            return B(aBuilder: aBuilder)
			        }
			        @Sendable nonisolated func __safeDI_aBuilder_() -> A {
			            let bBuilder = SendableInstantiator<B>(__safeDI_bBuilder)
			            return A(bBuilder: bBuilder)
			        }
			        func __safeDI_aBuilder() -> A {
			            let bBuilder = SendableInstantiator<B>(__safeDI_bBuilder)
			            return A(bBuilder: bBuilder)
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        self.init(aBuilder: aBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenEveryCallAnswersValueCycleMemberReceivesOnlyIfAvailable() async throws {
		// `B`, on the cycle of `A` and `B`, receives `session` only if available, so its variant keys it as an optional
		// parameter. `Root` declares `session` before the cycle, so every call of `B` answers it: one body, as the tree's.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let session: Session
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(session: Session, aBuilder: Instantiator<A>) { self.session = session; self.aBuilder = aBuilder }
					}

					@Instantiable public final class Session: Instantiable {
					    public init() {}
					}

					@Instantiable public final class A: Instantiable {
					    @Instantiated let bBuilder: Instantiator<B>
					    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }
					}

					@Instantiable public final class B: Instantiable {
					    @Received(onlyIfAvailable: true) let session: Session?
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(session: Session?, aBuilder: Instantiator<A>) { self.session = session; self.aBuilder = aBuilder }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let session = Session()
			        func __safeDI_aBuilder() -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            return A(bBuilder: bBuilder)
			        }
			        func __safeDI_bBuilder() -> B {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return B(session: session, aBuilder: aBuilder)
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        self.init(session: session, aBuilder: aBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsTheTreesLayout_whenNoCallAnswersValueCycleMemberReceivesOnlyIfAvailable() async throws {
		// `B`, on the cycle of `A` and `B`, receives `session` only if available, so its variant keys it as an optional
		// parameter, and no type declares `session`: every call of `B` passes `nil`, which the records lay out as the tree
		// does, with no parameter.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
					}

					@Instantiable public final class Session: Instantiable {
					    public init() {}
					}

					@Instantiable public final class A: Instantiable {
					    @Instantiated let bBuilder: Instantiator<B>
					    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }
					}

					@Instantiable public final class B: Instantiable {
					    @Received(onlyIfAvailable: true) let session: Session?
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(session: Session?, aBuilder: Instantiator<A>) { self.session = session; self.aBuilder = aBuilder }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder() -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            return A(bBuilder: bBuilder)
			        }
			        func __safeDI_bBuilder() -> B {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return B(session: nil, aBuilder: aBuilder)
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        self.init(aBuilder: aBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilAtFirstCallAndValueAtCloser_whenCycleMemberReceivesOnlyIfAvailableWhatOnlyCloserAnswers() async throws {
		// `A`, on the cycle of `A` and `Mid`, receives `theme` only if available. `Root` declares none, so its call of
		// `aBuilder` passes `nil`; `Mid` builds `theme` before `aBuilder`, so its call that closes the cycle passes it.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
					}

					@Instantiable public final class Theme: Instantiable {
					    public init() {}
					}

					@Instantiable public final class A: Instantiable {
					    @Received(onlyIfAvailable: true) let theme: Theme?
					    @Instantiated let midBuilder: Instantiator<Mid>
					    public init(theme: Theme?, midBuilder: Instantiator<Mid>) { self.theme = theme; self.midBuilder = midBuilder }
					}

					@Instantiable public final class Mid: Instantiable {
					    @Instantiated let theme: Theme
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(theme: Theme, aBuilder: Instantiator<A>) { self.theme = theme; self.aBuilder = aBuilder }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder(theme: Theme?) -> A {
			            let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
			            return A(theme: theme, midBuilder: midBuilder)
			        }
			        func __safeDI_midBuilder() -> Mid {
			            let theme = Theme()
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(theme: theme)
			            }
			            return Mid(theme: theme, aBuilder: aBuilder)
			        }
			        let aBuilder = Instantiator<A> {
			            __safeDI_aBuilder(theme: nil)
			        }
			        self.init(aBuilder: aBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRoot_whenCloserPassesNilToCycleMemberReceivingOnlyIfAvailableWhatCloserIsBuilding() async throws {
		// `A`, on the cycle `Theme` closes on `aBuilder`, receives `theme` only if available. `Root` declares none, so its
		// call passes `nil`; `Theme`’s call that closes the cycle is inside the `theme` `Mid` is still building, so it
		// passes `nil` too. The tree's place takes `theme` as a cycle parameter that every call passes `nil`, which the
		// facts answer as no parameter: the records take it as today's tree does, and lay the root out.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
					}

					@Instantiable public final class A: Instantiable {
					    @Received(onlyIfAvailable: true) let theme: Theme?
					    @Instantiated let midBuilder: Instantiator<Mid>
					    public init(theme: Theme?, midBuilder: Instantiator<Mid>) { self.theme = theme; self.midBuilder = midBuilder }
					}

					@Instantiable public final class Mid: Instantiable {
					    @Instantiated let theme: Theme
					    public init(theme: Theme) { self.theme = theme }
					}

					@Instantiable public final class Theme: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder() -> A {
			            let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
			            return A(theme: nil, midBuilder: midBuilder)
			        }
			        func __safeDI_midBuilder() -> Mid {
			            let theme: Theme = __safeDI_theme()
			            return Mid(theme: theme)
			        }
			        func __safeDI_theme() -> Theme {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return Theme(aBuilder: aBuilder)
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        self.init(aBuilder: aBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutWorld_whenLoopMemberRebindsLabelReadOnlyIfAvailableInWorldWithCycle() async throws {
		// `A` makes `aBuilder` again for `B`, which receives it, and `Logger` beneath `B` receives it only if available: the
		// walk that follows such labels for calls into the cycle `T` and `M` make finds the rebinding as `aBuilder`'s
		// nearest declaration inside `A`'s function, and the world is laid out as the tree writes it.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    @Instantiated let tBuilder: Instantiator<T>
					    public init(aBuilder: Instantiator<A>, tBuilder: Instantiator<T>) { self.aBuilder = aBuilder; self.tBuilder = tBuilder }
					}

					@Instantiable public final class T: Instantiable {
					    @Instantiated let m: M
					    public init(m: M) { self.m = m }
					}

					@Instantiable public final class M: Instantiable {
					    @Instantiated let tBuilder: Instantiator<T>
					    public init(tBuilder: Instantiator<T>) { self.tBuilder = tBuilder }
					}

					@Instantiable public final class A: Instantiable {
					    @Instantiated let b: B
					    public init(b: B) { self.b = b }
					}

					@Instantiable public final class B: Instantiable {
					    @Received let aBuilder: Instantiator<A>
					    @Instantiated let logger: Logger
					    public init(aBuilder: Instantiator<A>, logger: Logger) { self.aBuilder = aBuilder; self.logger = logger }
					}

					@Instantiable public final class Logger: Instantiable {
					    @Received(onlyIfAvailable: true) let aBuilder: Instantiator<A>?
					    public init(aBuilder: Instantiator<A>?) { self.aBuilder = aBuilder }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_b(aBuilder: Instantiator<A>, aBuilder_above: Instantiator<A>?) -> B {
			            let logger = Logger(aBuilder: aBuilder_above)
			            return B(aBuilder: aBuilder, logger: logger)
			        }
			        func __safeDI_aBuilder(aBuilder: Instantiator<A>, aBuilder_above: Instantiator<A>?) -> A {
			            let b: B = __safeDI_b(aBuilder: aBuilder, aBuilder_above: aBuilder_above)
			            return A(b: b)
			        }
			        func __safeDI_make_aBuilder() -> Instantiator<A> {
			            Instantiator<A> {
			                __safeDI_aBuilder(aBuilder: __safeDI_make_aBuilder(), aBuilder_above: __safeDI_make_aBuilder())
			            }
			        }
			        let aBuilder = __safeDI_make_aBuilder()
			        func __safeDI_tBuilder() -> T {
			            let m: M = __safeDI_m()
			            return T(m: m)
			        }
			        func __safeDI_m() -> M {
			            let tBuilder = Instantiator<T>(__safeDI_tBuilder)
			            return M(tBuilder: tBuilder)
			        }
			        let tBuilder = Instantiator<T>(__safeDI_tBuilder)
			        self.init(aBuilder: aBuilder, tBuilder: tBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.differences) == [[]])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_solvesTheCycleFunctionsOfARootOnce_whenTwinsPartitionTheCycleApartBeneathLayersOfScreens() async throws {
		// Each screen of a layer instantiates both screens of the next and holds an `Instantiator` of the first screen of the
		// layer above, and each last-layer screen instantiates `TwinFirst`, whose `LazilyInstantiated<Model>` and
		// `TwinSecond`'s `Model` partition the cycle's variants apart; `Model` receives `tag`, which the root and `TwinSecond`
		// declare. The root's labels
		// and its records read the parameters of the cycle's functions, which are solved once for both: solved again for
		// the records, every count doubled. Each function's body is walked once, not once per pass of the solve.
		let work = try await cycleFunctionBodyWork(layerCounts: [2, 3, 4], modelReceivesTag: true, cycleDeclaresTag: true)
		#expect(work == [2: 52, 3: 388, 4: 2_732])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_walksNoCycleFunctionBody_whenTwinsPartitionTheCycleApartBeneathLayersOfScreensAndNothingIsReceived() async throws {
		// The growth check's `LST` row: the shape above where no type receives anything, so every cycle function's
		// parameters are empty and none is solved. Solving them walked every place of every function, which grew with the
		// paths through the layers' links up.
		let work = try await cycleFunctionBodyWork(layerCounts: [2, 3, 4], modelReceivesTag: false)
		#expect(work == [:])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_solvesTheCycleFunctionsOfARootOnce_whenRootAlsoBuildsReceiverOfLabelInFormNoParameterPassesBesideIt() async throws {
		// The shape above where the root also builds `Bystander`, outside the cycle, which receives `tag` only if available
		// as a `LazilyInstantiated<Tag>?`: beside `Model`'s `Tag`, a form one parameter may not pass, so the root solves the
		// cycle's functions for its labels and the records read what it solved. Solved again for the records, every count
		// doubled. Each function's body is walked once, not once per pass of the solve.
		let work = try await cycleFunctionBodyWork(layerCounts: [2, 3, 4], modelReceivesTag: true, cycleDeclaresTag: true, rootBuildsBystander: true)
		#expect(work == [2: 53, 3: 389, 4: 2_733])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_walksNoCycleFunctionBody_whenTwinsReceiveLabelOnlyRootDeclares() async throws {
		// `Model` receives `tag`, which nothing between a function of the cycle and a call that closes on it declares, so no
		// function takes it as a parameter: each body captures the root's. Walked, the bodies counted 45, 345 and 2,489.
		let work = try await cycleFunctionBodyWork(layerCounts: [2, 3, 4], modelReceivesTag: true)
		#expect(work == [:])
	}

	/// The work of `walkingCycleFunctionBodies` in a run over `screensOverTwinCycle(layerCount:modelReceivesTag:)` for each
	/// of `layerCounts`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func cycleFunctionBodyWork(layerCounts: [Int], modelReceivesTag: Bool, cycleDeclaresTag: Bool = false, rootBuildsBystander: Bool = false) async throws -> [Int: Int] {
		var work = [Int: Int]()
		for layerCount in layerCounts {
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: [Self.screensOverTwinCycle(layerCount: layerCount, modelReceivesTag: modelReceivesTag, cycleDeclaresTag: cycleDeclaresTag, rootBuildsBystander: rootBuildsBystander), unrelatedLibraryType],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					// Only the counted work is checked.
					skipCompileVerification: true,
				)
			}
			for counted in workTotals.recorded where counted.step == .walkingCycleFunctionBodies {
				work[layerCount, default: 0] += counted.elementCount
			}
		}
		return work
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesEachPlacesNearestDeclaration_whenCycleClosesOnPlaceOutsideItBeneathDeclarationOfLabelItsTreeReads() async throws {
		// `Root` builds `b` by value and `X` builds it lazily, so `B` is built two ways. `C`, which `B` builds, declares its
		// own `zMark` and closes the cycle on the root's place of `B`, whose `ZMarkReader` reads `zMark`. That place is
		// outside the cycle and its function takes `zMark`, so the root's place passes the root's and `C`'s call passes
		// `C`'s own. `X`'s lazy `b`, on which no call closes, reads the root's `zMark` in a function of its own.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(zMarkRootReader: ZMarkReader, zMark: SendableLazilyInstantiated<ZMark>, b: B, x: X) {
					        self.zMarkRootReader = zMarkRootReader
					        self.zMark = zMark
					        self.b = b
					        self.x = x
					    }

					    @Instantiated let zMarkRootReader: ZMarkReader
					    @Instantiated let zMark: SendableLazilyInstantiated<ZMark>
					    @Instantiated let b: B
					    @Instantiated let x: X
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable, Sendable {
					    public init(zMarkReader: ZMarkReader, cBuilder: SendableInstantiator<C>) {
					        self.zMarkReader = zMarkReader
					        self.cBuilder = cBuilder
					    }

					    @Instantiated let zMarkReader: ZMarkReader
					    @Instantiated let cBuilder: SendableInstantiator<C>
					}
					""",
					"""
					@Instantiable
					public final class C: Instantiable, Sendable {
					    public init(zMark: ZMark, b: SendableLazilyInstantiated<B>) {
					        self.zMark = zMark
					        self.b = b
					    }

					    @Instantiated let zMark: ZMark
					    @Instantiated let b: SendableLazilyInstantiated<B>
					}
					""",
					"""
					@Instantiable
					public final class X: Instantiable {
					    public init(b: SendableLazilyInstantiated<B>) {
					        self.b = b
					    }

					    @Instantiated let b: SendableLazilyInstantiated<B>
					}
					""",
					"""
					@Instantiable
					public final class ZMark: Instantiable, Sendable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public final class ZMarkReader: Instantiable, Sendable {
					    public init(zMark: ZMark) {
					        self.zMark = zMark
					    }

					    @Received let zMark: ZMark
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles?["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_zMark() -> ZMark {
		            ZMark()
		        }
		        let zMark = SendableLazilyInstantiated<ZMark>(__safeDI_zMark)
		        let zMarkRootReader = ZMarkReader(zMark: zMark.instance)
		        @Sendable nonisolated func __safeDI_cBuilder() -> C {
		            let zMark = ZMark()
		            let b = SendableLazilyInstantiated<B> {
		                __safeDI_b_(zMark: LazilyInstantiated<ZMark> { zMark })
		            }
		            return C(zMark: zMark, b: b)
		        }
		        @Sendable nonisolated func __safeDI_b_(zMark: LazilyInstantiated<ZMark>) -> B {
		            let zMarkReader = ZMarkReader(zMark: zMark.instance)
		            let cBuilder = SendableInstantiator<C>(__safeDI_cBuilder)
		            return B(zMarkReader: zMarkReader, cBuilder: cBuilder)
		        }
		        func __safeDI_b() -> B {
		            let zMarkReader = ZMarkReader(zMark: zMark.instance)
		            let cBuilder = SendableInstantiator<C>(__safeDI_cBuilder)
		            return B(zMarkReader: zMarkReader, cBuilder: cBuilder)
		        }
		        let b: B = __safeDI_b()
		        func __safeDI_x() -> X {
		            let b = SendableLazilyInstantiated<B> {
		                __safeDI_b_(zMark: LazilyInstantiated<ZMark> { zMark.instance })
		            }
		            return X(b: b)
		        }
		        let x: X = __safeDI_x()
		        self.init(zMarkRootReader: zMarkRootReader, zMark: zMark, b: b, x: x)
		    }
		}
		""")
		#expect(reports.map(\.refusal) == [nil])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesEachPlacesNearestDeclaration_whenCycleClosesOnPlaceOutsideItBeneathDeclarationByValueOfLabelItsTreeReads() async throws {
		// The shape above where `Root` declares `zMark` by value: the function of `B` takes it as the value, not as a
		// wrapper, and each place and each call pass their own nearest declaration.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(zMarkRootReader: ZMarkReader, zMark: ZMark, b: B, x: X) {
					        self.zMarkRootReader = zMarkRootReader
					        self.zMark = zMark
					        self.b = b
					        self.x = x
					    }

					    @Instantiated let zMarkRootReader: ZMarkReader
					    @Instantiated let zMark: ZMark
					    @Instantiated let b: B
					    @Instantiated let x: X
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable, Sendable {
					    public init(zMarkReader: ZMarkReader, cBuilder: SendableInstantiator<C>) {
					        self.zMarkReader = zMarkReader
					        self.cBuilder = cBuilder
					    }

					    @Instantiated let zMarkReader: ZMarkReader
					    @Instantiated let cBuilder: SendableInstantiator<C>
					}
					""",
					"""
					@Instantiable
					public final class C: Instantiable, Sendable {
					    public init(zMark: ZMark, b: SendableLazilyInstantiated<B>) {
					        self.zMark = zMark
					        self.b = b
					    }

					    @Instantiated let zMark: ZMark
					    @Instantiated let b: SendableLazilyInstantiated<B>
					}
					""",
					"""
					@Instantiable
					public final class X: Instantiable {
					    public init(b: SendableLazilyInstantiated<B>) {
					        self.b = b
					    }

					    @Instantiated let b: SendableLazilyInstantiated<B>
					}
					""",
					"""
					@Instantiable
					public final class ZMark: Instantiable, Sendable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public final class ZMarkReader: Instantiable, Sendable {
					    public init(zMark: ZMark) {
					        self.zMark = zMark
					    }

					    @Received let zMark: ZMark
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles?["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        let zMark = ZMark()
		        let zMarkRootReader = ZMarkReader(zMark: zMark)
		        @Sendable nonisolated func __safeDI_cBuilder() -> C {
		            let zMark = ZMark()
		            let b = SendableLazilyInstantiated<B> {
		                __safeDI_b_(zMark: zMark)
		            }
		            return C(zMark: zMark, b: b)
		        }
		        @Sendable nonisolated func __safeDI_b_(zMark: ZMark) -> B {
		            let zMarkReader = ZMarkReader(zMark: zMark)
		            let cBuilder = SendableInstantiator<C>(__safeDI_cBuilder)
		            return B(zMarkReader: zMarkReader, cBuilder: cBuilder)
		        }
		        func __safeDI_b() -> B {
		            let zMarkReader = ZMarkReader(zMark: zMark)
		            let cBuilder = SendableInstantiator<C>(__safeDI_cBuilder)
		            return B(zMarkReader: zMarkReader, cBuilder: cBuilder)
		        }
		        let b: B = __safeDI_b()
		        func __safeDI_x() -> X {
		            let b = SendableLazilyInstantiated<B> {
		                __safeDI_b_(zMark: zMark)
		            }
		            return X(b: b)
		        }
		        let x: X = __safeDI_x()
		        self.init(zMarkRootReader: zMarkRootReader, zMark: zMark, b: b, x: x)
		    }
		}
		""")
		#expect(reports.map(\.refusal) == [nil])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFromNodeRecords_whenCycleClosesOnPlaceOutsideItWhoseTypeNoMemberShares() async throws {
		// `Second` is on the cycle, which `Model`'s `secondBuilder` closes on the root's `secondBuilder`; `First` builds `Model`
		// lazily, outside the cycle, and the `Second` that `Model` builds there builds `Model` again by value, closing a cycle
		// on `First`'s place of `Model` from beneath `Second`'s own `theme`, which `Model` reads. No member of the cycle is a
		// `Model`, so that place is a function of its own: it takes `theme`, and `First`'s place and each call that closes on it
		// pass their own nearest, as the tree's function does.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(firstBuilder: Instantiator<First>, secondBuilder: Instantiator<Second>) {
					        self.firstBuilder = firstBuilder
					        self.secondBuilder = secondBuilder
					    }

					    @Instantiated let firstBuilder: Instantiator<First>
					    @Instantiated let secondBuilder: Instantiator<Second>
					}
					""",
					"""
					@Instantiable
					public final class First: Instantiable {
					    public init(theme: Theme, screen: Screen, model: LazilyInstantiated<Model>) {
					        self.theme = theme
					        self.screen = screen
					        self.model = model
					    }

					    @Instantiated let theme: Theme
					    @Instantiated let screen: Screen
					    @Instantiated let model: LazilyInstantiated<Model>
					}
					""",
					"""
					@Instantiable
					public final class Second: Instantiable {
					    public init(theme: Theme, model: Model, screen: Screen) {
					        self.theme = theme
					        self.model = model
					        self.screen = screen
					    }

					    @Instantiated let theme: Theme
					    @Instantiated let model: Model
					    @Instantiated let screen: Screen
					}
					""",
					"""
					@Instantiable
					public final class Model: Instantiable {
					    public init(theme: Theme, secondBuilder: Instantiator<Second>) {
					        self.theme = theme
					        self.secondBuilder = secondBuilder
					    }

					    @Received let theme: Theme
					    @Instantiated let secondBuilder: Instantiator<Second>
					}
					""",
					"""
					@Instantiable
					public final class Screen: Instantiable {
					    public init(panel: Panel, model: Model?) {
					        self.panel = panel
					        self.model = model
					    }

					    @Instantiated let panel: Panel
					    @Received(onlyIfAvailable: true) let model: Model?
					}
					""",
					"""
					@Instantiable
					public final class Panel: Instantiable {
					    public init(model: Model) {
					        self.model = model
					    }

					    @Received let model: Model
					}
					""",
					"""
					@Instantiable
					public final class Theme: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles?["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_model(theme: Theme) -> Model {
		            let secondBuilder = Instantiator<Second>(__safeDI_secondBuilder)
		            return Model(theme: theme, secondBuilder: secondBuilder)
		        }
		        func __safeDI_secondBuilder() -> Second {
		            let theme = Theme()
		            let model: Model = __safeDI_model(theme: theme)
		            let screen: Screen = __safeDI_screen(model: LazilyInstantiated<Model> { model }, model_above: LazilyInstantiated<Model> { model })
		            return Second(theme: theme, model: model, screen: screen)
		        }
		        func __safeDI_screen(model: LazilyInstantiated<Model>, model_above: LazilyInstantiated<Model>) -> Screen {
		            let panel = Panel(model: model_above.instance)
		            return Screen(panel: panel, model: model.instance)
		        }
		        func __safeDI_firstBuilder() -> First {
		            let theme = Theme()
		            let model = LazilyInstantiated<Model> {
		                __safeDI_model(theme: theme)
		            }
		            let screen: Screen = __safeDI_screen(model: model, model_above: model)
		            return First(theme: theme, screen: screen, model: model)
		        }
		        let firstBuilder = Instantiator<First>(__safeDI_firstBuilder)
		        let secondBuilder = Instantiator<Second>(__safeDI_secondBuilder)
		        self.init(firstBuilder: firstBuilder, secondBuilder: secondBuilder)
		    }
		}
		""")
		#expect(reports.map(\.refusal) == [nil])
	}

	/// `Page` receives `cardBuilder` and builds `Hub`, which makes `Card` and, behind an erased builder, `Panel`, which
	/// makes `Page` again; `Card` receives `pageBuilder` only if available as an alias. `Page`'s function takes
	/// `cardBuilder`, and the call that makes `Card` again at the root goes through `Card`'s `_received` function, which
	/// passes no `cardBuilder`: that call reads nothing of the place's parameter, so the root lays out.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenCallMakingLoopMemberAgainPassesNoLabelItsPlaceTakes() async throws {
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(pageBuilder: Instantiator<Page>, cardBuilder: Instantiator<Card>, shelfBuilder: Instantiator<Shelf>) {
					        self.pageBuilder = pageBuilder
					        self.cardBuilder = cardBuilder
					        self.shelfBuilder = shelfBuilder
					    }

					    @Instantiated let pageBuilder: Instantiator<Page>
					    @Instantiated let cardBuilder: Instantiator<Card>
					    @Instantiated let shelfBuilder: Instantiator<Shelf>
					}

					@Instantiable
					public final class Card: Instantiable, CardProtocol {
					    public init(pageBuilderAlias: Instantiator<Page>?) {
					        self.pageBuilderAlias = pageBuilderAlias
					    }

					    @Received(fulfilledByDependencyNamed: "pageBuilder", ofType: Instantiator<Page>.self, onlyIfAvailable: true) let pageBuilderAlias: Instantiator<Page>?
					}

					public protocol CardProtocol: AnyObject {}

					@Instantiable
					public final class Panel: Instantiable, PanelProtocol {
					    public init(pageBuilder: Instantiator<Page>) {
					        self.pageBuilder = pageBuilder
					    }

					    @Instantiated let pageBuilder: Instantiator<Page>
					}

					public protocol PanelProtocol: AnyObject {}

					@Instantiable
					public final class Page: Instantiable, PageProtocol {
					    public init(hubBuilder: Instantiator<Hub>, cardBuilder: Instantiator<Card>) {
					        self.hubBuilder = hubBuilder
					        self.cardBuilder = cardBuilder
					    }

					    @Instantiated let hubBuilder: Instantiator<Hub>
					    @Received let cardBuilder: Instantiator<Card>
					}

					public protocol PageProtocol: AnyObject {}

					@Instantiable
					public final class Shelf: Instantiable, ShelfProtocol {
					    public init(panelBuilder: Instantiator<Panel>) {
					        self.panelBuilder = panelBuilder
					    }

					    @Instantiated let panelBuilder: Instantiator<Panel>
					}

					public protocol ShelfProtocol: AnyObject {}

					@Instantiable
					public final class Hub: Instantiable, HubProtocol {
					    public init(cardMaker: Instantiator<Card>, anyPanelBuilder: ErasedInstantiator<(), AnyPanel>) {
					        self.cardMaker = cardMaker
					        self.anyPanelBuilder = anyPanelBuilder
					    }

					    @Instantiated let cardMaker: Instantiator<Card>
					    @Instantiated(fulfilledByType: "Panel", erasedToConcreteExistential: true) let anyPanelBuilder: ErasedInstantiator<(), AnyPanel>
					}

					public protocol HubProtocol: AnyObject {}


					public final class AnyPanel {
					    public init(_ value: Panel) {
					        self.value = value
					    }

					    public let value: Panel
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_pageBuilder(cardBuilder: Instantiator<Card>, pageBuilder: Instantiator<Page>?) -> Page {
			            let hubBuilder = Instantiator<Hub> {
			                __safeDI_hubBuilder(pageBuilder: pageBuilder, cardBuilder: cardBuilder)
			            }
			            return Page(hubBuilder: hubBuilder, cardBuilder: cardBuilder)
			        }
			        func __safeDI_hubBuilder(pageBuilder: Instantiator<Page>?, cardBuilder: Instantiator<Card>) -> Hub {
			            let cardMaker = Instantiator<Card> {
			                __safeDI_cardMaker(pageBuilder: pageBuilder)
			            }
			            let anyPanelBuilder = ErasedInstantiator<(), AnyPanel> {
			                AnyPanel(__safeDI_anyPanelBuilder(cardBuilder: cardBuilder))
			            }
			            return Hub(cardMaker: cardMaker, anyPanelBuilder: anyPanelBuilder)
			        }
			        func __safeDI_anyPanelBuilder(cardBuilder: Instantiator<Card>) -> Panel {
			            func __safeDI_make_pageBuilder_() -> Instantiator<Page> {
			                Instantiator<Page> {
			                    __safeDI_pageBuilder(cardBuilder: cardBuilder, pageBuilder: __safeDI_make_pageBuilder_())
			                }
			            }
			            let pageBuilder = __safeDI_make_pageBuilder_()
			            return Panel(pageBuilder: pageBuilder)
			        }
			        func __safeDI_cardMaker(pageBuilder: Instantiator<Page>?) -> Card {
			            let pageBuilderAlias: Instantiator<Page>? = pageBuilder // Declared as Card.pageBuilderAlias
			            return Card(pageBuilderAlias: pageBuilderAlias)
			        }
			        func __safeDI_make_pageBuilder() -> Instantiator<Page> {
			            Instantiator<Page> {
			                __safeDI_pageBuilder(cardBuilder: __safeDI_make_cardBuilder(), pageBuilder: __safeDI_make_pageBuilder())
			            }
			        }
			        func __safeDI_make_cardBuilder() -> Instantiator<Card> {
			            Instantiator<Card> {
			                __safeDI_cardMaker(pageBuilder: __safeDI_make_pageBuilder())
			            }
			        }
			        let pageBuilder = __safeDI_make_pageBuilder()
			        let cardBuilder = __safeDI_make_cardBuilder()
			        func __safeDI_shelfBuilder() -> Shelf {
			            let panelBuilder = Instantiator<Panel> {
			                __safeDI_anyPanelBuilder(cardBuilder: cardBuilder)
			            }
			            return Shelf(panelBuilder: panelBuilder)
			        }
			        let shelfBuilder = Instantiator<Shelf>(__safeDI_shelfBuilder)
			        self.init(pageBuilder: pageBuilder, cardBuilder: cardBuilder, shelfBuilder: shelfBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	// MARK: Private

	/// `layerCount` layers of two screens over a cycle whose member `Model` is declared twice, lazily by `TwinFirst` and by
	/// value by `TwinSecond`, as the growth check's `LST` row lays them out; where `modelReceivesTag`, the root declares a
	/// `tag` that `Model` receives; where `cycleDeclaresTag`, `TwinSecond`, whose `Model` closes the cycle, declares it
	/// again; where `rootBuildsBystander`, the root also builds `Bystander`, outside the cycle, which
	/// receives `tag` only if available as a `LazilyInstantiated<Tag>?`.
	private static func screensOverTwinCycle(layerCount: Int, modelReceivesTag: Bool, cycleDeclaresTag: Bool = false, rootBuildsBystander: Bool = false) -> String {
		var source = """
		@Instantiable public final class Tag: Instantiable {
		    public init() {}
		}

		@Instantiable public final class TwinFirst: Instantiable {
		    @Instantiated let model: LazilyInstantiated<Model>
		    public init(model: LazilyInstantiated<Model>) { self.model = model }
		}

		"""
		source += screen(attribute: "@Instantiable", named: "TwinSecond", properties: [("model", "Model")] + (cycleDeclaresTag ? [("tag", "Tag")] : []))
		source += screen(attribute: "@Instantiable", named: "Model", properties: [("secondBuilder", "Instantiator<TwinSecond>")], received: modelReceivesTag ? [("tag", "Tag")] : [])
		for layer in 0..<layerCount {
			for position in 0..<2 {
				var properties = layer < layerCount - 1 ? (0..<2).map { ("next\($0)", "Layer\(layer + 1)Screen\($0)") } : [("first", "TwinFirst")]
				if layer > 0 {
					properties.append(("parentFlowBuilder", "Instantiator<Layer\(layer - 1)Screen0>"))
				}
				source += screen(attribute: "@Instantiable", named: "Layer\(layer)Screen\(position)", properties: properties)
			}
		}
		if rootBuildsBystander {
			source += """
			@Instantiable public final class Bystander: Instantiable {
			    @Received(onlyIfAvailable: true) let tag: LazilyInstantiated<Tag>?
			    public init(tag: LazilyInstantiated<Tag>?) { self.tag = tag }
			}

			"""
		}
		let rootProperties = (0..<2).map { ("next\($0)", "Layer0Screen\($0)") } + (modelReceivesTag ? [("tag", "Tag")] : []) + (rootBuildsBystander ? [("bystander", "Bystander")] : [])
		return source + screen(attribute: "@Instantiable(isRoot: true)", named: "Root", properties: rootProperties)
	}

	private static func screen(attribute: String, named name: String, properties: [(label: String, type: String)], received: [(label: String, type: String)] = []) -> String {
		let all = properties + received
		return """
		\(attribute) public final class \(name): Instantiable {
		\(properties.map { "    @Instantiated let \($0.label): \($0.type)\n" }.joined())\(received.map { "    @Received let \($0.label): \($0.type)\n" }.joined())    public init(\(all.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(all.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }
		}

		"""
	}

	private var filesToDelete: [URL]

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenCycleClosesThroughErasedInstantiator() async throws {
		// `A` is built at the root and again inside `C`, which `B` builds through an erased instantiator. Both calls of `A`
		// read its label from a scope that declares it as a plain constant: that `C` is built erased changes nothing `A`
		// reads, so one variant serves both.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let a: A
					    public init(a: A) { self.a = a }
					}

					@Instantiable public final class A: Instantiable {
					    @Instantiated let b: B
					    public init(b: B) { self.b = b }
					}

					@Instantiable public final class B: Instantiable {
					    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) let cBuilder: ErasedInstantiator<(), AnyC>
					    public init(cBuilder: ErasedInstantiator<(), AnyC>) { self.cBuilder = cBuilder }
					}

					@Instantiable(fulfillingAdditionalTypes: [CProtocol.self]) public final class C: Instantiable, CProtocol {
					    @Instantiated let a: A
					    public init(a: A) { self.a = a }
					}

					public protocol CProtocol {}

					public struct AnyC: CProtocol {
					    public init(_ c: any CProtocol) {
					        self.c = c
					    }

					    public let c: any CProtocol
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_a() -> A {
			            let b: B = __safeDI_b()
			            return A(b: b)
			        }
			        func __safeDI_b() -> B {
			            let cBuilder = ErasedInstantiator<(), AnyC> {
			                AnyC(__safeDI_cBuilder())
			            }
			            return B(cBuilder: cBuilder)
			        }
			        func __safeDI_cBuilder() -> C {
			            let a: A = __safeDI_a()
			            return C(a: a)
			        }
			        let a: A = __safeDI_a()
			        self.init(a: a)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	/// A root opening `L0`, each `Li` opening `Li+1` through an `Instantiator`, and the last opening a `Flow` that holds
	/// `Screen`'s loop of one, whose function takes `session`.
	private static func chainAboveLoopMembersReceivedFunction(chainLength: Int) -> [String] {
		var files = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let l0Builder: Instantiator<L0>"])]
		for index in 0..<chainLength {
			let next = index + 1 < chainLength ? "@Instantiated let l\(index + 1)Builder: Instantiator<L\(index + 1)>" : "@Instantiated let flowBuilder: Instantiator<Flow>"
			files.append(seamFixtureType(named: "L\(index)", isFinalClass: true, declarations: [next]))
		}
		files.append(seamFixtureType(named: "Flow", isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"]))
		files.append(seamFixtureType(named: "Screen", isFinalClass: true, declarations: ["@Received let session: Session", "@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail"]))
		files.append(seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Received let screenBuilder: Instantiator<Screen>"]))
		files.append(seamFixtureType(named: "Session", isFinalClass: true, declarations: []))
		files.append(seamFixtureType(named: "Step", isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"]))
		return files
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_foldsEachVariantsParametersOnce_whenRootHoldsGrowingNumberOfCyclesWhoseMemberIsBuiltTwoWays() async throws {
		// Each family is the shape of `generate_passesValueBuiltAboveCall_whenCycleMemberBuiltTwoWaysReceivesItOnlyIfAvailable`:
		// the root builds a member of a cycle both outside it and through it, and a member reads it only if available.
		var workByFamilyCount = [Int]()
		var laidOutByFamilyCount = [[Bool]]()
		for familyCount in [50, 100, 200, 400] {
			let (work, reports) = try await Self.countingWork(of: .foldingTwoWaysParameters, filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolTest(
					swiftFileContent: [Self.twoWaysFamilies(count: familyCount), unrelatedLibraryType],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
				)
			}
			workByFamilyCount.append(work)
			laidOutByFamilyCount.append(reports.map(\.isLaidOutFromNodeRecords))
		}
		#expect(laidOutByFamilyCount == [[true], [true], [true], [true]])
		// Linear in the families: each variant's parameters are folded once, and the callers of each variant whose tree reads
		// a label from above are asked once, however many calls and places ask for them. Each body with a call that may
		// pass `nil` has its calls indexed by callee once, the root's two calls a family among them, and each member whose type receives a
		// label only if available asks its function's parameters once at its place.
		#expect(workByFamilyCount == [1_851, 3_701, 7_401, 14_801])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsEachMembersParametersReceivedOnlyIfAvailableOnce_whenRootHoldsGrowingNumberOfCyclesWhoseMemberIsBuiltTwoWays() async throws {
		// The families of `generate_foldsEachVariantsParametersOnce_whenRootHoldsGrowingNumberOfCyclesWhoseMemberIsBuiltTwoWays`:
		// each `T1`, a member of a cycle built two ways, receives `t2` only if available, so its place reads its type's
		// dependencies and its function's parameters once and looks its one such label up once among those its type's calls
		// answer with a value, which one fold over the reads of the world's variants finds.
		var workByFamilyCount = [Int]()
		for familyCount in [50, 100, 200, 400] {
			let (work, _) = try await Self.countingWork(of: .readingParametersReceivedOnlyIfAvailable, filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolTest(
					swiftFileContent: [Self.twoWaysFamilies(count: familyCount), unrelatedLibraryType],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
				)
			}
			workByFamilyCount.append(work)
		}
		// Linear in the families, 21 a family: `T1`'s two dependencies, its function's parameters and the one label its type's
		// calls answer with a value, at its place, and the family's 15 reads, each folded once.
		#expect(workByFamilyCount == [1_050, 2_100, 4_200, 8_400])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsOneMembersParametersReceivedOnlyIfAvailableOnce_whenRootHoldsGrowingNumberOfOtherCycles() async throws {
		// One family of `twoWaysFamilies`, whose `T1` is the one member that receives a label only if available, beside a
		// growing number of other cycles, each with a member declared as that same label.
		var workByCycleCount = [Int]()
		for cycleCount in [50, 100, 200, 400] {
			let (work, _) = try await Self.countingWork(of: .readingParametersReceivedOnlyIfAvailable, filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolTest(
					swiftFileContent: [Self.twoWaysFamilies(count: 1, otherCycleCount: cycleCount), unrelatedLibraryType],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
				)
			}
			workByCycleCount.append(work)
		}
		// The family's own 21, whatever else the root holds, and 5 a cycle: the one dependency of each of its two members, read
		// at the member's own place, and the cycle's 3 reads, each folded once.
		#expect(workByCycleCount == [271, 521, 1_021, 2_021])
	}

	@Test(arguments: LazyReceiveLoops.growing)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_asksWhichLabelsEachCallAnswersNilOnce_whenRootsLoopsLabelsLapsOrCallersDouble(growth: LazyReceiveLoops.Growth) async throws {
		// Each loop's `M` receives its labels as lazy wrappers only if available, and one of its loop's types declares the
		// first, so every call of `M` from outside the loop, beneath a root that declares the values, is answered `nil`.
		var workByCount = [Int]()
		var laidOutByCount = [[Bool]]()
		for loops in growth.loops {
			let (work, reports) = try await Self.countingWork(of: .askingWhichLabelsACallAnswersNil, filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolTest(
					swiftFileContent: [loops.swiftFileContent, unrelatedLibraryType],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
				)
			}
			workByCount.append(work)
			laidOutByCount.append(reports.map(\.isLaidOutFromNodeRecords))
		}
		#expect(laidOutByCount == growth.loops.map { Array(repeating: true, count: $0.rootCount) })
		// Linear in each: a root asks about each call it makes once, in one pass over the labels the called type reads.
		#expect(workByCount == growth.expectedWork)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksUpEachReceivedFormOncePerPlace_whenLoopsLabelsDouble() async throws {
		// `M` receives each label only if available and `Root` declares them all: what `M` receives is merged into each place
		// that builds it, less what that place declares, at one look-up per label and place, never one walk of the declared
		// labels per label.
		var workByLabelCount = [Int]()
		for labelCount in [30, 60, 120] {
			let (work, _) = try await Self.countingWork(of: .leavingOutFormsPlaceDeclares, filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolTest(
					swiftFileContent: [LazyReceiveLoops(labelCount: labelCount).swiftFileContent, unrelatedLibraryType],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
				)
			}
			workByLabelCount.append(work)
		}
		// Four look-ups a label, less the one of `tag0` that the loop's own declaration answers: twice the labels, twice the work.
		#expect(workByLabelCount == [119, 239, 479])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_joinsEachVariantsUnansweredLabelsOnce_whenRootHoldsGrowingNumberOfCyclesWhoseBetweenDeclarationIsOfAnotherForm() async throws {
		// Each family is the shape of `generate_passesNilToOptionalParameter_whenNearestDeclarationOfLabelIsOfAnotherForm`:
		// `Detail` closes the cycle on `Screen`'s place, and `Screen`'s function takes `mark`, which `Flow` declares between
		// in another form, so every call passes `nil`. The facts hide `mark` from `Screen` behind `Flow`'s declaration, so
		// the label is ordered among the function's parameters by where the walk of its body first meets a receive of it.
		var workByFamilyCount = [Int]()
		var laidOutByFamilyCount = [[Bool]]()
		for familyCount in [50, 100, 200, 400] {
			let (work, reports) = try await Self.countingWork(of: .joiningCycleLabelsNoCallAnswers, filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolTest(
					swiftFileContent: [Self.otherFormBetweenFamilies(count: familyCount), unrelatedLibraryType],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
				)
			}
			workByFamilyCount.append(work)
			laidOutByFamilyCount.append(reports.map(\.isLaidOutFromNodeRecords))
		}
		#expect(laidOutByFamilyCount == [[true], [true], [true], [true]])
		// Linear in the families: each variant's labels are joined once, however many calls and places ask for them.
		#expect(workByFamilyCount == [100, 200, 400, 800])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsEachTypesReceivesOfOwnLabelOnce_whenRootHoldsGrowingNumberOfCyclesThroughTypeReceivingItsOwnLabel() async throws {
		// Each family is the shape of `generate_passesWhatReceiveOfOwnLabelReads_whenCycleBuildsTypeAgainBeneathItsErasedReceiveOfThatLabel`:
		// `Screen` receives `screen` only if available under its own label, and its `Detail` builds it again, so every body
		// of the cycle's functions asks whether that receive is a nearest declaration of the label.
		var workByFamilyCount = [Int]()
		var laidOutByFamilyCount = [[Bool]]()
		for familyCount in [50, 100, 200, 400] {
			let (work, reports) = try await Self.countingWork(of: .findingReceivesOfOwnLabel, filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolTest(
					swiftFileContent: [Self.ownLabelReceiveFamilies(count: familyCount)],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
				)
			}
			workByFamilyCount.append(work)
			laidOutByFamilyCount.append(reports.map(\.isLaidOutFromNodeRecords))
		}
		#expect(laidOutByFamilyCount == [[true], [true], [true], [true]])
		// Linear in the families: each record's properties are read once, when the record is made, however many bodies ask about its receive.
		#expect(workByFamilyCount == [552, 1_102, 2_202, 4_402])
	}

	/// A root that builds `count` families of a cycle `Screen -> Detail -> Screen` beneath a `Flow` and beside the root's
	/// own `Screen`, whose `Screen` receives its own label only if available, erased.
	private static func ownLabelReceiveFamilies(count: Int) -> String {
		var rootProperties = [(label: String, type: String)]()
		var families = "public protocol Displayable {}\n"
		for family in 0..<count {
			rootProperties.append((label: "flowx\(family)", type: "Flowx\(family)"))
			rootProperties.append((label: "screenx\(family)", type: "Screenx\(family)"))
			families += """
			@Instantiable public final class Flowx\(family): Instantiable {
			    @Instantiated let screenBuilder: Instantiator<Screenx\(family)>
			    public init(screenBuilder: Instantiator<Screenx\(family)>) { self.screenBuilder = screenBuilder }
			}
			@Instantiable public final class Screenx\(family): Instantiable, Displayable {
			    @Instantiated let detailBuilder: Instantiator<Detailx\(family)>
			    @Received(fulfilledByDependencyNamed: "screenx\(family)", ofType: Screenx\(family).self, onlyIfAvailable: true) let screenx\(family): (any Displayable)?
			    public init(detailBuilder: Instantiator<Detailx\(family)>, screenx\(family): (any Displayable)?) { self.detailBuilder = detailBuilder; self.screenx\(family) = screenx\(family) }
			}
			@Instantiable public final class Detailx\(family): Instantiable {
			    @Instantiated let screenBuilder: Instantiator<Screenx\(family)>
			    public init(screenBuilder: Instantiator<Screenx\(family)>) { self.screenBuilder = screenBuilder }
			}

			"""
		}
		return Self.root(holding: rootProperties) + families
	}

	/// A root that instantiates each of `rootProperties`.
	private static func root(holding rootProperties: [(label: String, type: String)]) -> String {
		let declarations = rootProperties.map { "    @Instantiated let \($0.label): \($0.type)\n" }.joined()
		let parameters = rootProperties.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
		let assignments = rootProperties.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")
		return """
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		\(declarations)    public init(\(parameters)) { \(assignments) }
		}

		"""
	}

	/// A root that builds `count` families of a cycle `Screen -> Flow -> Detail -> Screen`, whose `Flow` forwards
	/// `mark: Mark?` and whose `Detail` receives `mark: Stamp?` only if available. Each `Detail` builds its `Screen` as the
	/// root's property of it, so its call closes the cycle on the root's place.
	private static func otherFormBetweenFamilies(count: Int) -> String {
		var rootProperties = [(label: String, type: String)]()
		var families = ""
		for family in 0..<count {
			rootProperties.append((label: "screenBuilderx\(family)", type: "Instantiator<Screenx\(family)>"))
			families += """
			@Instantiable public final class Screenx\(family): Instantiable {
			    @Instantiated let flowBuilder: Instantiator<Flowx\(family)>
			    public init(flowBuilder: Instantiator<Flowx\(family)>) { self.flowBuilder = flowBuilder }
			}
			@Instantiable public final class Flowx\(family): Instantiable {
			    @Forwarded let mark: Markx\(family)?
			    @Instantiated let detailBuilder: Instantiator<Detailx\(family)>
			    public init(mark: Markx\(family)?, detailBuilder: Instantiator<Detailx\(family)>) { self.mark = mark; self.detailBuilder = detailBuilder }
			}
			@Instantiable public final class Detailx\(family): Instantiable {
			    @Received(onlyIfAvailable: true) let mark: Stampx\(family)?
			    @Instantiated let screenBuilderx\(family): Instantiator<Screenx\(family)>
			    public init(mark: Stampx\(family)?, screenBuilderx\(family): Instantiator<Screenx\(family)>) { self.mark = mark; self.screenBuilderx\(family) = screenBuilderx\(family) }
			}
			public final class Markx\(family) {}
			public final class Stampx\(family) {}

			"""
		}
		let declarations = rootProperties.map { "    @Instantiated let \($0.label): \($0.type)\n" }.joined()
		let parameters = rootProperties.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
		let assignments = rootProperties.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")
		return """
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		\(declarations)    public init(\(parameters)) { \(assignments) }
		}

		""" + families
	}

	/// A root that builds `count` families of a cycle `T0 -> T2 -> T1 -> T0`, each holding its `T2` outside the cycle and
	/// its `T0` through it, whose `T1` receives that `T2` only if available.
	@Test(arguments: [
		TwinsLabelsGrowth(familyCount: 50, depth: 1, labelCount: 1, closesOnEveryLink: false, expectedWork: 600),
		TwinsLabelsGrowth(familyCount: 100, depth: 1, labelCount: 1, closesOnEveryLink: false, expectedWork: 1_200),
		TwinsLabelsGrowth(familyCount: 50, depth: 2, labelCount: 1, closesOnEveryLink: false, expectedWork: 800),
		TwinsLabelsGrowth(familyCount: 50, depth: 4, labelCount: 1, closesOnEveryLink: false, expectedWork: 1_200),
		TwinsLabelsGrowth(familyCount: 50, depth: 1, labelCount: 2, closesOnEveryLink: false, expectedWork: 600),
		TwinsLabelsGrowth(familyCount: 50, depth: 1, labelCount: 4, closesOnEveryLink: false, expectedWork: 600),
		TwinsLabelsGrowth(familyCount: 10, depth: 4, labelCount: 1, closesOnEveryLink: true, expectedWork: 240),
		TwinsLabelsGrowth(familyCount: 10, depth: 8, labelCount: 1, closesOnEveryLink: true, expectedWork: 400),
		TwinsLabelsGrowth(familyCount: 10, depth: 16, labelCount: 1, closesOnEveryLink: true, expectedWork: 720),
		TwinsLabelsGrowth(familyCount: 10, depth: 16, labelCount: 16, closesOnEveryLink: true, expectedWork: 720),
	])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_foldsTwinsLabelsTakenBetweenLinearlyInWhatEachFamilyDeclares_whenFamiliesDepthOrLabelsGrow(growth: TwinsLabelsGrowth) async throws {
		// Each family is the shape of `generate_passesRootsValueToTypeBuiltAgainThroughLazyCycle_whenTypeClosedOnIsFirstBuiltBeneathTheValueBeingBuilt`,
		// with `depth` types between `T5` and the lazy `T1` that closes on the `T1` its `T2` builds, `labelCount` labels the
		// root builds that `T5` receives only if available, and, where it closes on every link, a lazy hop back to each type of
		// the chain, so that `depth` variants are closed on with up to `depth` variants between each.
		let (work, reports) = try await Self.countingWork(of: .foldingTwinsLabelsTakenBetween, filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [Self.twinClosedBeneathValueBeingBuiltFamilies(growth), unrelatedLibraryType],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				skipCompileVerification: true,
			)
		}
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		// Linear in what the families declare: each variant's facts are folded once, and each variant closed on from beneath
		// a twin meets the variants between it and the call once, with the labels of each it unions or intersects.
		#expect(work == growth.expectedWork)
	}

	struct TwinsLabelsGrowth: CustomTestStringConvertible, Sendable {
		let familyCount: Int
		let depth: Int
		let labelCount: Int
		/// Whether the chain's last type also builds each type of the chain again lazily, so that a call closes on each.
		let closesOnEveryLink: Bool
		/// The work counted for this growth, measured: linear in the families and in the depth, and flat in the labels.
		let expectedWork: Int

		var testDescription: String {
			"\(familyCount) families, depth \(depth), \(labelCount) labels\(closesOnEveryLink ? ", closing on every link" : "")"
		}
	}

	/// A root that builds `growth.familyCount` families of `T2 -> T1 -> T5 -> C0 -> … -> T1`: the root holds each family's
	/// `T2` by value, a builder of its `T5` and its `labelCount` values `Lj`; `T5` receives the `T2` and each `Lj` only if
	/// available and builds a chain of `depth` types, the last of which builds the family's `T1` again lazily, and each other
	/// type of the chain too where `closesOnEveryLink`, whose links are then builders.
	private static func twinClosedBeneathValueBeingBuiltFamilies(_ growth: TwinsLabelsGrowth) -> String {
		var rootProperties = [(label: String, type: String)]()
		var families = ""
		func type(_ name: String, _ properties: [(attribute: String, label: String, type: String)]) -> String {
			"""
			@Instantiable public final class \(name): Instantiable {
			\(properties.map { "    \($0.attribute) let \($0.label): \($0.type)\n" }.joined())    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) { \(properties.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")) }
			}

			"""
		}
		for family in 0..<growth.familyCount {
			let suffix = "x\(family)"
			rootProperties += [(label: "v5Builder\(suffix)", type: "Instantiator<T5\(suffix)>"), (label: "v2\(suffix)", type: "T2\(suffix)")]
			rootProperties += (0..<growth.labelCount).map { (label: "l\($0)\(suffix)", type: "L\($0)\(suffix)") }
			families += type("T1\(suffix)", [(attribute: "@Instantiated", label: "v5Builder\(suffix)", type: "Instantiator<T5\(suffix)>")])
			families += type("T2\(suffix)", [(attribute: "@Instantiated", label: "v1\(suffix)", type: "T1\(suffix)")])
			families += type("T5\(suffix)", [(attribute: "@Received(onlyIfAvailable: true)", label: "v2\(suffix)", type: "T2\(suffix)?")]
				+ (0..<growth.labelCount).map { (attribute: "@Received(onlyIfAvailable: true)", label: "l\($0)\(suffix)", type: "L\($0)\(suffix)?") }
				+ [(attribute: "@Instantiated", label: "c0\(suffix)", type: "C0\(suffix)")])
			for link in 0..<growth.depth {
				// A chain the last type closes on at every link is linked by builders, which break each of its cycles.
				let next = if link + 1 < growth.depth {
					growth.closesOnEveryLink
						? [(attribute: "@Instantiated", label: "c\(link + 1)Builder\(suffix)", type: "Instantiator<C\(link + 1)\(suffix)>")]
						: [(attribute: "@Instantiated", label: "c\(link + 1)\(suffix)", type: "C\(link + 1)\(suffix)")]
				} else {
					[(attribute: "@Instantiated", label: "v1\(suffix)", type: "LazilyInstantiated<T1\(suffix)>")]
						+ (growth.closesOnEveryLink ? (0..<link).map { (attribute: "@Instantiated", label: "lc\($0)\(suffix)", type: "LazilyInstantiated<C\($0)\(suffix)>") } : [])
				}
				families += type("C\(link)\(suffix)", next)
			}
			for label in 0..<growth.labelCount {
				families += "@Instantiable public final class L\(label)\(suffix): Instantiable {\n    public init() {}\n}\n\n"
			}
		}
		return type("Root", rootProperties.map { (attribute: "@Instantiated", label: $0.label, type: $0.type) }).replacingOccurrences(of: "@Instantiable public final class Root", with: "@Instantiable(isRoot: true) public final class Root") + families
	}

	private static func twoWaysFamilies(count: Int, otherCycleCount: Int = 0, rootCount: Int = 1) -> String {
		var rootProperties = [(label: String, type: String)]()
		var families = ""
		for cycle in 0..<otherCycleCount {
			rootProperties.append((label: "other\(cycle)", type: "Other\(cycle)"))
			families += """
			@Instantiable public final class Other\(cycle): Instantiable {
			    @Instantiated let mateBuilder: Instantiator<Mate\(cycle)>
			    public init(mateBuilder: Instantiator<Mate\(cycle)>) { self.mateBuilder = mateBuilder }
			}
			@Instantiable public final class Mate\(cycle): Instantiable {
			    @Instantiated let t2x0: Other\(cycle)
			    public init(t2x0: Other\(cycle)) { self.t2x0 = t2x0 }
			}

			"""
		}
		for family in 0..<count {
			rootProperties += [(label: "t2x\(family)", type: "T2x\(family)"), (label: "t1Builderx\(family)", type: "Instantiator<T0x\(family)>")]
			families += """
			@Instantiable public final class T0x\(family): Instantiable {
			    @Instantiated let t2Builder: Instantiator<T2x\(family)>
			    public init(t2Builder: Instantiator<T2x\(family)>) { self.t2Builder = t2Builder }
			}
			@Instantiable public final class T2x\(family): Instantiable {
			    @Instantiated(fulfilledByType: "T1x\(family)", erasedToConcreteExistential: true) let anyT1Builder: ErasedInstantiator<(), AnyT1x\(family)>
			    public init(anyT1Builder: ErasedInstantiator<(), AnyT1x\(family)>) { self.anyT1Builder = anyT1Builder }
			}
			@Instantiable public final class T1x\(family): Instantiable {
			    @Received(onlyIfAvailable: true) let t2x\(family): T2x\(family)?
			    @Instantiated let t0Builder: Instantiator<T0x\(family)>
			    public init(t2x\(family): T2x\(family)?, t0Builder: Instantiator<T0x\(family)>) { self.t2x\(family) = t2x\(family); self.t0Builder = t0Builder }
			}
			public final class AnyT1x\(family) {
			    public init(_ value: T1x\(family)) { self.value = value }
			    public let value: T1x\(family)
			}

			"""
		}
		let declarations = rootProperties.map { "    @Instantiated let \($0.label): \($0.type)\n" }.joined()
		let parameters = rootProperties.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
		let assignments = rootProperties.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")
		let roots = (0..<rootCount).map { root in
			"""
			@Instantiable(isRoot: true) public final class Root\(root == 0 ? "" : "\(root)"): Instantiable {
			\(declarations)    public init(\(parameters)) { \(assignments) }
			}

			"""
		}.joined()
		return roots + families
	}

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private static func countingWork(
		of step: GenerationWork.Step,
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> some Any,
	) async throws -> (Int, [NodeRecordsReport]) {
		let workTotals = GenerationWorkTotals()
		let (_, reports) = try await GenerationWork.$observer.withValue(workTotals.observer) {
			try await layingOutRoots(filesToDelete: &filesToDelete, body)
		}
		var work = 0
		for counted in workTotals.recorded where counted.step == step {
			work += counted.elementCount
		}
		return (work, reports)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenPlaceReachedOnSecondPathClosesCycleBehindLazyHopThatDeclaresLabel() async throws {
		// The place of `T0`'s `Instantiator<T2>` closes a cycle on `T0`. `T3`, behind `T0`'s lazy hop, declares `t4` and
		// reaches that place again, which the walk does not enter twice, so `__safeDI_t0Builder` takes `t4` from that path too.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated(fulfilledByType: "T2") let t2Builder: ErasedInstantiator<(), T2>
					    @Instantiated let t4: T4
					    public init(t2Builder: ErasedInstantiator<(), T2>, t4: T4) { self.t2Builder = t2Builder; self.t4 = t4 }
					}

					@Instantiable public final class T0: Instantiable {
					    @Instantiated let t2Builder: Instantiator<T2>
					    @Instantiated let lazyT3: LazilyInstantiated<T3>
					    @Received(onlyIfAvailable: true) let t4: T4?
					    public init(t2Builder: Instantiator<T2>, lazyT3: LazilyInstantiated<T3>, t4: T4?) { self.t2Builder = t2Builder; self.lazyT3 = lazyT3; self.t4 = t4 }
					}

					@Instantiable public final class T2: Instantiable {
					    @Instantiated let t0Builder: Instantiator<T0>
					    @Received let t4: T4
					    public init(t0Builder: Instantiator<T0>, t4: T4) { self.t0Builder = t0Builder; self.t4 = t4 }
					}

					@Instantiable public final class T3: Instantiable {
					    @Instantiated let t4: T4
					    @Instantiated let t2Builder: Instantiator<T2>
					    public init(t4: T4, t2Builder: Instantiator<T2>) { self.t4 = t4; self.t2Builder = t2Builder }
					}

					@Instantiable public final class T4: Instantiable { public init() {} }
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let t4 = T4()
			        func __safeDI_t2Builder(t4: T4, t4_above: T4?) -> T2 {
			            let t0Builder = Instantiator<T0> {
			                __safeDI_t0Builder(t4: t4_above, t4_above: t4)
			            }
			            return T2(t0Builder: t0Builder, t4: t4)
			        }
			        func __safeDI_t0Builder(t4: T4?, t4_above: T4) -> T0 {
			            let t2Builder = Instantiator<T2> {
			                __safeDI_t2Builder(t4: t4_above, t4_above: t4)
			            }
			            let lazyT3 = LazilyInstantiated<T3>(__safeDI_lazyT3)
			            return T0(t2Builder: t2Builder, lazyT3: lazyT3, t4: t4)
			        }
			        func __safeDI_lazyT3() -> T3 {
			            let t4 = T4()
			            let t2Builder = Instantiator<T2> {
			                __safeDI_t2Builder(t4: t4, t4_above: t4)
			            }
			            return T3(t4: t4, t2Builder: t2Builder)
			        }
			        let t2Builder = ErasedInstantiator<(), T2> {
			            __safeDI_t2Builder(t4: t4, t4_above: t4)
			        }
			        self.init(t2Builder: t2Builder, t4: t4)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenLabelDeclaredBetweenFunctionAndItsCloserIsOfAnotherForm() async throws {
		// `Detail` receives `mark: Stamp?` only if available beneath `Flow`, which forwards `mark: Mark?`, and closes the
		// cycle on `Screen`'s place. The facts hide `mark` from `Screen` behind `Flow`'s declaration, while today's tree
		// takes it as a parameter of `Screen`'s function, which a call passes `nil`: the records join it, in the order the
		// walk of `Screen`'s body first meets a receive of it, and the root is laid out as the tree writes it.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let screenBuilder: Instantiator<Screen>
					    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
					}

					@Instantiable public final class Screen: Instantiable {
					    @Instantiated let flowBuilder: Instantiator<Flow>
					    public init(flowBuilder: Instantiator<Flow>) { self.flowBuilder = flowBuilder }
					}

					@Instantiable public final class Flow: Instantiable {
					    @Forwarded let mark: Mark?
					    @Instantiated let detailBuilder: Instantiator<Detail>
					    public init(mark: Mark?, detailBuilder: Instantiator<Detail>) { self.mark = mark; self.detailBuilder = detailBuilder }
					}

					@Instantiable public final class Detail: Instantiable {
					    @Received(onlyIfAvailable: true) let mark: Stamp?
					    @Instantiated let screenBuilder: Instantiator<Screen>
					    public init(mark: Stamp?, screenBuilder: Instantiator<Screen>) { self.mark = mark; self.screenBuilder = screenBuilder }
					}

					public final class Mark {}

					public final class Stamp {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_screenBuilder() -> Screen {
			            let flowBuilder = Instantiator<Flow> {
			                __safeDI_flowBuilder(mark: $0)
			            }
			            return Screen(flowBuilder: flowBuilder)
			        }
			        func __safeDI_flowBuilder(mark: Mark?) -> Flow {
			            let detailBuilder = Instantiator<Detail>(__safeDI_detailBuilder)
			            return Flow(mark: mark, detailBuilder: detailBuilder)
			        }
			        func __safeDI_detailBuilder() -> Detail {
			            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
			            return Detail(mark: nil, screenBuilder: screenBuilder)
			        }
			        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
			        self.init(screenBuilder: screenBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenCycleFunctionTakesLazyWrapperThatReceiveOnlyIfAvailableReadsInstanceOf() async throws {
		// Each member declares its label lazily and builds the hub again, whose leaf receives every label only if available:
		// the hub's function takes each label as an optional wrapper, the leaf reads its instance through the optional, and
		// each member's call passes its own wrapper and the parameter it took. The tree records those reads in the value's
		// form, which the records' comparison names as an optional parameter's arguments, and the texts are equal.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let hubBuilder: Instantiator<Hub>
					    public init(hubBuilder: Instantiator<Hub>) { self.hubBuilder = hubBuilder }
					}

					@Instantiable public final class Hub: Instantiable {
					    @Instantiated let member0Builder: Instantiator<Member0>
					    @Instantiated let member1Builder: Instantiator<Member1>
					    @Instantiated let leaf: Leaf
					    public init(member0Builder: Instantiator<Member0>, member1Builder: Instantiator<Member1>, leaf: Leaf) {
					        self.member0Builder = member0Builder
					        self.member1Builder = member1Builder
					        self.leaf = leaf
					    }
					}

					@Instantiable public final class Leaf: Instantiable {
					    @Received(onlyIfAvailable: true) let label0: Label0?
					    @Received(onlyIfAvailable: true) let label1: Label1?
					    public init(label0: Label0?, label1: Label1?) { self.label0 = label0; self.label1 = label1 }
					}

					@Instantiable public final class Member0: Instantiable {
					    @Instantiated let label0: LazilyInstantiated<Label0>
					    @Instantiated let hubBuilder: Instantiator<Hub>
					    public init(label0: LazilyInstantiated<Label0>, hubBuilder: Instantiator<Hub>) { self.label0 = label0; self.hubBuilder = hubBuilder }
					}

					@Instantiable public final class Member1: Instantiable {
					    @Instantiated let label1: LazilyInstantiated<Label1>
					    @Instantiated let hubBuilder: Instantiator<Hub>
					    public init(label1: LazilyInstantiated<Label1>, hubBuilder: Instantiator<Hub>) { self.label1 = label1; self.hubBuilder = hubBuilder }
					}

					@Instantiable public final class Label0: Instantiable {
					    public init() {}
					}

					@Instantiable public final class Label1: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_hubBuilder(label0: LazilyInstantiated<Label0?>, label1: LazilyInstantiated<Label1?>) -> Hub {
			            let member0Builder = Instantiator<Member0> {
			                __safeDI_member0Builder(label1: label1)
			            }
			            let member1Builder = Instantiator<Member1> {
			                __safeDI_member1Builder(label0: label0)
			            }
			            let leaf = Leaf(label0: label0.instance, label1: label1.instance)
			            return Hub(member0Builder: member0Builder, member1Builder: member1Builder, leaf: leaf)
			        }
			        func __safeDI_member0Builder(label1: LazilyInstantiated<Label1?>) -> Member0 {
			            let label0 = LazilyInstantiated<Label0>(__safeDI_label0)
			            let hubBuilder = Instantiator<Hub> {
			                __safeDI_hubBuilder(label0: LazilyInstantiated<Label0?> { label0.instance }, label1: label1)
			            }
			            return Member0(label0: label0, hubBuilder: hubBuilder)
			        }
			        func __safeDI_member1Builder(label0: LazilyInstantiated<Label0?>) -> Member1 {
			            let label1 = LazilyInstantiated<Label1>(__safeDI_label1)
			            let hubBuilder = Instantiator<Hub> {
			                __safeDI_hubBuilder(label0: label0, label1: LazilyInstantiated<Label1?> { label1.instance })
			            }
			            return Member1(label1: label1, hubBuilder: hubBuilder)
			        }
			        func __safeDI_label0() -> Label0 {
			            Label0()
			        }
			        func __safeDI_label1() -> Label1 {
			            Label1()
			        }
			        let hubBuilder = Instantiator<Hub> {
			            __safeDI_hubBuilder(label0: LazilyInstantiated<Label0?> { nil }, label1: LazilyInstantiated<Label1?> { nil })
			        }
			        self.init(hubBuilder: hubBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenCycleClosedBeforeBodyReceivesItsParametersInAnotherOrder() async throws {
		// The cycle's function takes p1 to p6, which `Reopener` declares between the function and the call that closes it.
		// The walk that orders them meets that call before `User`, whose receives order them, and the root declares them in
		// a third order: the records take the order `User` receives them in, as the tree does, never the root's.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let p1: P1
					    @Instantiated let p2: P2
					    @Instantiated let p3: P3
					    @Instantiated let p4: P4
					    @Instantiated let p5: P5
					    @Instantiated let p6: P6
					    @Instantiated let cycle: Cycle
					    public init(p1: P1, p2: P2, p3: P3, p4: P4, p5: P5, p6: P6, cycle: Cycle) { self.p1 = p1; self.p2 = p2; self.p3 = p3; self.p4 = p4; self.p5 = p5; self.p6 = p6; self.cycle = cycle }
					}

					@Instantiable public final class Cycle: Instantiable {
					    @Instantiated let reopenerBuilder: Instantiator<Reopener>
					    @Instantiated let user: User
					    public init(reopenerBuilder: Instantiator<Reopener>, user: User) { self.reopenerBuilder = reopenerBuilder; self.user = user }
					}

					@Instantiable public final class Reopener: Instantiable {
					    @Instantiated let p2: P2
					    @Instantiated let p4: P4
					    @Instantiated let p6: P6
					    @Instantiated let p1: P1
					    @Instantiated let p3: P3
					    @Instantiated let p5: P5
					    @Instantiated let cycle: Cycle
					    public init(p2: P2, p4: P4, p6: P6, p1: P1, p3: P3, p5: P5, cycle: Cycle) { self.p2 = p2; self.p4 = p4; self.p6 = p6; self.p1 = p1; self.p3 = p3; self.p5 = p5; self.cycle = cycle }
					}

					@Instantiable public final class User: Instantiable {
					    @Received let p3: P3
					    @Received let p1: P1
					    @Received let p6: P6
					    @Received let p2: P2
					    @Received let p5: P5
					    @Received let p4: P4
					    public init(p3: P3, p1: P1, p6: P6, p2: P2, p5: P5, p4: P4) { self.p3 = p3; self.p1 = p1; self.p6 = p6; self.p2 = p2; self.p5 = p5; self.p4 = p4 }
					}

					@Instantiable public final class P1: Instantiable { public init() {} }
					@Instantiable public final class P2: Instantiable { public init() {} }
					@Instantiable public final class P3: Instantiable { public init() {} }
					@Instantiable public final class P4: Instantiable { public init() {} }
					@Instantiable public final class P5: Instantiable { public init() {} }
					@Instantiable public final class P6: Instantiable { public init() {} }
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let p1 = P1()
			        let p2 = P2()
			        let p3 = P3()
			        let p4 = P4()
			        let p5 = P5()
			        let p6 = P6()
			        func __safeDI_cycle(p3: P3, p1: P1, p6: P6, p2: P2, p5: P5, p4: P4) -> Cycle {
			            let reopenerBuilder = Instantiator<Reopener>(__safeDI_reopenerBuilder)
			            let user = User(p3: p3, p1: p1, p6: p6, p2: p2, p5: p5, p4: p4)
			            return Cycle(reopenerBuilder: reopenerBuilder, user: user)
			        }
			        func __safeDI_reopenerBuilder() -> Reopener {
			            let p2 = P2()
			            let p4 = P4()
			            let p6 = P6()
			            let p1 = P1()
			            let p3 = P3()
			            let p5 = P5()
			            let cycle: Cycle = __safeDI_cycle(p3: p3, p1: p1, p6: p6, p2: p2, p5: p5, p4: p4)
			            return Reopener(p2: p2, p4: p4, p6: p6, p1: p1, p3: p3, p5: p5, cycle: cycle)
			        }
			        let cycle: Cycle = __safeDI_cycle(p3: p3, p1: p1, p6: p6, p2: p2, p5: p5, p4: p4)
			        self.init(p1: p1, p2: p2, p3: p3, p4: p4, p5: p5, p6: p6, cycle: cycle)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	/// `Outer` and `Inner` open each other in functions that take `label`, which `Reader` beneath `Outer` receives by value
	/// from `Root`'s lazily instantiated declaration, and `Redeclarer`, beneath `Inner`, declares `label` again above another
	/// `Inner`: the first call of `Inner`'s function passes its enclosing function's parameter, and the place beneath
	/// `Redeclarer` passes its own declaration's instance.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenTypeBeneathCycleDeclaresLazyLabelItsFunctionsTakeAgain() async throws {
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let label: LazilyInstantiated<Label>
					    @Instantiated let outerBuilder: Instantiator<Outer>
					    @Instantiated let outer: Outer
					    public init(label: LazilyInstantiated<Label>, outerBuilder: Instantiator<Outer>, outer: Outer) { self.label = label; self.outerBuilder = outerBuilder; self.outer = outer }
					}

					@Instantiable public final class Outer: Instantiable {
					    @Instantiated let innerBuilder: Instantiator<Inner>
					    @Instantiated let readerBuilder: Instantiator<Reader>
					    public init(innerBuilder: Instantiator<Inner>, readerBuilder: Instantiator<Reader>) { self.innerBuilder = innerBuilder; self.readerBuilder = readerBuilder }
					}

					@Instantiable public final class Inner: Instantiable {
					    @Instantiated let outerBuilder: Instantiator<Outer>
					    @Instantiated let redeclarerBuilder: Instantiator<Redeclarer>
					    public init(outerBuilder: Instantiator<Outer>, redeclarerBuilder: Instantiator<Redeclarer>) { self.outerBuilder = outerBuilder; self.redeclarerBuilder = redeclarerBuilder }
					}

					@Instantiable public final class Redeclarer: Instantiable {
					    @Instantiated let label: LazilyInstantiated<Label>
					    @Instantiated let innerBuilder: Instantiator<Inner>
					    public init(label: LazilyInstantiated<Label>, innerBuilder: Instantiator<Inner>) { self.label = label; self.innerBuilder = innerBuilder }
					}

					@Instantiable public final class Reader: Instantiable {
					    @Received let label: Label
					    public init(label: Label) { self.label = label }
					}

					@Instantiable public final class Label: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_label() -> Label {
			            Label()
			        }
			        let label = LazilyInstantiated<Label>(__safeDI_label)
			        func __safeDI_outerBuilder(label: LazilyInstantiated<Label>) -> Outer {
			            let innerBuilder = Instantiator<Inner> {
			                __safeDI_innerBuilder(label: label)
			            }
			            let readerBuilder = Instantiator<Reader> {
			                __safeDI_readerBuilder(label: label)
			            }
			            return Outer(innerBuilder: innerBuilder, readerBuilder: readerBuilder)
			        }
			        func __safeDI_innerBuilder(label: LazilyInstantiated<Label>) -> Inner {
			            let outerBuilder = Instantiator<Outer> {
			                __safeDI_outerBuilder(label: label)
			            }
			            let redeclarerBuilder = Instantiator<Redeclarer>(__safeDI_redeclarerBuilder)
			            return Inner(outerBuilder: outerBuilder, redeclarerBuilder: redeclarerBuilder)
			        }
			        func __safeDI_redeclarerBuilder() -> Redeclarer {
			            let label = LazilyInstantiated<Label>(__safeDI_label)
			            let innerBuilder = Instantiator<Inner> {
			                __safeDI_innerBuilder(label: label)
			            }
			            return Redeclarer(label: label, innerBuilder: innerBuilder)
			        }
			        func __safeDI_readerBuilder(label: LazilyInstantiated<Label>) -> Reader {
			            Reader(label: label.instance)
			        }
			        let outerBuilder = Instantiator<Outer> {
			            __safeDI_outerBuilder(label: label)
			        }
			        let outer: Outer = __safeDI_outerBuilder(label: label)
			        self.init(label: label, outerBuilder: outerBuilder, outer: outer)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	/// `Outer` and `Inner` open each other, and `Root` holds a lazy `Outer`; each `Outer` declares its own `feedBuilder`,
	/// which `Inner` receives, so `Inner`'s function takes it as a parameter that each call passes from the `Outer` above it,
	/// whose builders all of one type the type key would otherwise capture as one declaration.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenEachPlaceOfCycleIsPassedItsOwnEnclosingDeclaration() async throws {
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated(fulfilledByType: "Feed", erasedToConcreteExistential: true) let anyFeedBuilder: ErasedInstantiator<(), AnyFeed>
					    @Instantiated let pageBuilder: Instantiator<Page>
					    @Instantiated let outer: LazilyInstantiated<Outer>
					    public init(anyFeedBuilder: ErasedInstantiator<(), AnyFeed>, pageBuilder: Instantiator<Page>, outer: LazilyInstantiated<Outer>) { self.anyFeedBuilder = anyFeedBuilder; self.pageBuilder = pageBuilder; self.outer = outer }
					}

					@Instantiable public final class Feed: Instantiable {
					    @Received(onlyIfAvailable: true) let pageBuilder: Instantiator<Page>?
					    public init(pageBuilder: Instantiator<Page>?) { self.pageBuilder = pageBuilder }
					}

					public final class AnyFeed {
					    public init(_ value: Feed) { self.value = value }
					    public let value: Feed
					}

					@Instantiable public final class Page: Instantiable {
					    @Received(onlyIfAvailable: true) let anyFeedBuilder: ErasedInstantiator<(), AnyFeed>?
					    public init(anyFeedBuilder: ErasedInstantiator<(), AnyFeed>?) { self.anyFeedBuilder = anyFeedBuilder }
					}

					@Instantiable public final class Outer: Instantiable {
					    @Instantiated let innerBuilder: Instantiator<Inner>
					    @Instantiated let feedBuilder: Instantiator<Feed>
					    public init(innerBuilder: Instantiator<Inner>, feedBuilder: Instantiator<Feed>) { self.innerBuilder = innerBuilder; self.feedBuilder = feedBuilder }
					}

					@Instantiable public final class Inner: Instantiable {
					    @Instantiated let outerBuilder: Instantiator<Outer>
					    @Received let feedBuilder: Instantiator<Feed>
					    public init(outerBuilder: Instantiator<Outer>, feedBuilder: Instantiator<Feed>) { self.outerBuilder = outerBuilder; self.feedBuilder = feedBuilder }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_anyFeedBuilder(pageBuilder: Instantiator<Page>?) -> Feed {
			            Feed(pageBuilder: pageBuilder)
			        }
			        func __safeDI_pageBuilder(anyFeedBuilder: ErasedInstantiator<(), AnyFeed>?) -> Page {
			            Page(anyFeedBuilder: anyFeedBuilder)
			        }
			        func __safeDI_make_anyFeedBuilder() -> ErasedInstantiator<(), AnyFeed> {
			            ErasedInstantiator<(), AnyFeed> {
			                AnyFeed(__safeDI_anyFeedBuilder(pageBuilder: __safeDI_make_pageBuilder()))
			            }
			        }
			        func __safeDI_make_pageBuilder() -> Instantiator<Page> {
			            Instantiator<Page> {
			                __safeDI_pageBuilder(anyFeedBuilder: __safeDI_make_anyFeedBuilder())
			            }
			        }
			        let anyFeedBuilder = __safeDI_make_anyFeedBuilder()
			        let pageBuilder = __safeDI_make_pageBuilder()
			        func __safeDI_outer() -> Outer {
			            let feedBuilder = Instantiator<Feed> {
			                __safeDI_anyFeedBuilder(pageBuilder: pageBuilder)
			            }
			            let innerBuilder = Instantiator<Inner> {
			                __safeDI_innerBuilder(feedBuilder: feedBuilder)
			            }
			            return Outer(innerBuilder: innerBuilder, feedBuilder: feedBuilder)
			        }
			        func __safeDI_innerBuilder(feedBuilder: Instantiator<Feed>) -> Inner {
			            let outerBuilder = Instantiator<Outer>(__safeDI_outer)
			            return Inner(outerBuilder: outerBuilder, feedBuilder: feedBuilder)
			        }
			        let outer = LazilyInstantiated<Outer>(__safeDI_outer)
			        self.init(anyFeedBuilder: anyFeedBuilder, pageBuilder: pageBuilder, outer: outer)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	/// `Screen`, `Middle` and `Holder` open each other in a ring that `Root` enters at each, and `Screen` receives `mark` only
	/// if available as a `Middle`, which nothing declares; `Holder`, between `Screen`'s function and the call that closes on
	/// it, forwards a `mark` of another type, which hides nothing from `Screen`'s receive: `Screen`'s function takes no `mark`,
	/// and its body passes `nil`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenTypeBetweenCycleAndItsCloserDeclaresLabelOnlyInAnotherForm() async throws {
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated(fulfilledByType: "Holder", erasedToConcreteExistential: true) let anyHolderBuilder: ErasedInstantiator<Screen?, AnyHolder>
					    @Instantiated(fulfilledByType: "Middle", erasedToConcreteExistential: true) let anyMiddleBuilder: ErasedInstantiator<(), AnyMiddle>
					    @Instantiated let screenBuilder: Instantiator<Screen>
					    public init(anyHolderBuilder: ErasedInstantiator<Screen?, AnyHolder>, anyMiddleBuilder: ErasedInstantiator<(), AnyMiddle>, screenBuilder: Instantiator<Screen>) { self.anyHolderBuilder = anyHolderBuilder; self.anyMiddleBuilder = anyMiddleBuilder; self.screenBuilder = screenBuilder }
					}

					@Instantiable public final class Middle: Instantiable {
					    @Instantiated let nextBuilder: Instantiator<Holder>
					    public init(nextBuilder: Instantiator<Holder>) { self.nextBuilder = nextBuilder }
					}

					public final class AnyMiddle {
					    public init(_ value: Middle) { self.value = value }
					    public let value: Middle
					}

					@Instantiable public final class Holder: Instantiable {
					    @Forwarded let mark: Screen?
					    @Instantiated let nextBuilder: Instantiator<Screen>
					    public init(mark: Screen?, nextBuilder: Instantiator<Screen>) { self.mark = mark; self.nextBuilder = nextBuilder }
					}

					public final class AnyHolder {
					    public init(_ value: Holder) { self.value = value }
					    public let value: Holder
					}

					@Instantiable public final class Screen: Instantiable {
					    @Forwarded let token: Token
					    @Instantiated let middleBuilder: Instantiator<Middle>
					    @Received(onlyIfAvailable: true) let mark: Middle?
					    public init(token: Token, middleBuilder: Instantiator<Middle>, mark: Middle?) { self.token = token; self.middleBuilder = middleBuilder; self.mark = mark }
					}

					public final class Token {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_anyHolderBuilder(mark: Screen?) -> Holder {
			            let nextBuilder = Instantiator<Screen> {
			                __safeDI_nextBuilder(token: $0)
			            }
			            return Holder(mark: mark, nextBuilder: nextBuilder)
			        }
			        func __safeDI_nextBuilder(token: Token) -> Screen {
			            let middleBuilder = Instantiator<Middle>(__safeDI_middleBuilder)
			            return Screen(token: token, middleBuilder: middleBuilder, mark: nil)
			        }
			        func __safeDI_middleBuilder() -> Middle {
			            let nextBuilder = Instantiator<Holder> {
			                __safeDI_anyHolderBuilder(mark: $0)
			            }
			            return Middle(nextBuilder: nextBuilder)
			        }
			        let anyHolderBuilder = ErasedInstantiator<Screen?, AnyHolder> {
			            AnyHolder(__safeDI_anyHolderBuilder(mark: $0))
			        }
			        let anyMiddleBuilder = ErasedInstantiator<(), AnyMiddle> {
			            AnyMiddle(__safeDI_middleBuilder())
			        }
			        let screenBuilder = Instantiator<Screen> {
			            __safeDI_nextBuilder(token: $0)
			        }
			        self.init(anyHolderBuilder: anyHolderBuilder, anyMiddleBuilder: anyMiddleBuilder, screenBuilder: screenBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	private static func layingOutRoots<Output>(
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> Output,
	) async throws -> (Output, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await body(&filesMade)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream {
			reports.append(report)
		}
		return (output, reports)
	}

	/// `B` builds `A` beside its own `SendableInstantiator<B>`, whose function its body names apart, as it shares the name of
	/// the `B` that `A`'s `bBuilder` closes on. `A`'s place is held by that body and by the body of that renamed function,
	/// and `A`'s tree closes only on the outer `B`: both bodies hand it the same names, so the records lay the root out as
	/// the tree does.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenTypeIsPlacedInBodiesThatNameAFunctionTheyEncloseApart() async throws {
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public final class AnyA {
					    public init(_ a: A) {}
					}

					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) let anyABuilder: ErasedInstantiator<B, AnyA>
					    public init(anyABuilder: ErasedInstantiator<B, AnyA>) { self.anyABuilder = anyABuilder }
					}

					@Instantiable public final class A: Instantiable {
					    @Forwarded let b: B
					    @Instantiated let bBuilder: Instantiator<B>
					    public init(b: B, bBuilder: Instantiator<B>) {
					        self.b = b
					        self.bBuilder = bBuilder
					    }
					}

					@Instantiable public final class B: Instantiable {
					    @Instantiated let aBuilder: Instantiator<A>
					    @Instantiated let bBuilder: SendableInstantiator<B>
					    public init(aBuilder: Instantiator<A>, bBuilder: SendableInstantiator<B>) {
					        self.aBuilder = aBuilder
					        self.bBuilder = bBuilder
					    }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_anyABuilder(b: B) -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            return A(b: b, bBuilder: bBuilder)
			        }
			        func __safeDI_bBuilder() -> B {
			            let aBuilder = Instantiator<A> {
			                __safeDI_anyABuilder(b: $0)
			            }
			            let bBuilder = SendableInstantiator<B>(__safeDI_bBuilder_)
			            return B(aBuilder: aBuilder, bBuilder: bBuilder)
			        }
			        @Sendable nonisolated func __safeDI_bBuilder_() -> B {
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(b: $0)
			            }
			            let bBuilder = SendableInstantiator<B>(__safeDI_bBuilder_)
			            return B(aBuilder: aBuilder, bBuilder: bBuilder)
			        }
			        @Sendable nonisolated func __safeDI_aBuilder(b: B) -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder_)
			            return A(b: b, bBuilder: bBuilder)
			        }
			        let anyABuilder = ErasedInstantiator<B, AnyA> {
			            AnyA(__safeDI_anyABuilder(b: $0))
			        }
			        self.init(anyABuilder: anyABuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	/// `Hub`, which `Left` and `Right` each build on the cycle back to `Top`, builds `Leaf` before `Holder`, so its call passes
	/// `holder` `nil`, and `Looper` builds `Leaf` again from the `holder` its own function takes and only hands on. The plan
	/// types `Looper`'s parameter after `Leaf`'s calls are read, so it reads them again, and `Leaf`'s function takes
	/// `holder` optionally, as 2.4.5 writes the root.
	@Test
	mutating func generate_laysOutRootFromNodeRecords_whenSharedFunctionTakesLabelOneCallPassesNilAndAnotherHandsOnFromItsOwnParameter() async throws {
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Top: Instantiable {
					    public init(left: Left, right: Right) {
					        self.left = left
					        self.right = right
					    }

					    @Instantiated let left: Left
					    @Instantiated let right: Right
					}
					""",
					"""
					@Instantiable
					public final class Left: Instantiable {
					    public init(hub: Hub, topBuilder: Instantiator<Top>) {
					        self.hub = hub
					        self.topBuilder = topBuilder
					    }

					    @Instantiated let hub: Hub
					    @Instantiated let topBuilder: Instantiator<Top>
					}
					""",
					"""
					@Instantiable
					public final class Right: Instantiable {
					    public init(hub: Hub, topBuilder: Instantiator<Top>) {
					        self.hub = hub
					        self.topBuilder = topBuilder
					    }

					    @Instantiated let hub: Hub
					    @Instantiated let topBuilder: Instantiator<Top>
					}
					""",
					"""
					@Instantiable
					public final class Hub: Instantiable {
					    public init(leafBuilder: Instantiator<Leaf>, holder: Holder, looperBuilder: Instantiator<Looper>) {
					        self.leafBuilder = leafBuilder
					        self.holder = holder
					        self.looperBuilder = looperBuilder
					    }

					    @Instantiated let leafBuilder: Instantiator<Leaf>
					    @Instantiated let holder: Holder
					    @Instantiated let looperBuilder: Instantiator<Looper>
					}
					""",
					"""
					@Instantiable
					public final class Holder: Instantiable {
					    public init(leafBuilder: Instantiator<Leaf>) {
					        self.leafBuilder = leafBuilder
					    }

					    @Received let leafBuilder: Instantiator<Leaf>
					}
					""",
					"""
					@Instantiable
					public final class Looper: Instantiable {
					    public init(leafBuilder: Instantiator<Leaf>, looperBuilder: Instantiator<Looper>) {
					        self.leafBuilder = leafBuilder
					        self.looperBuilder = looperBuilder
					    }

					    @Instantiated let leafBuilder: Instantiator<Leaf>
					    @Instantiated let looperBuilder: Instantiator<Looper>
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable {
					    public init(holder: Holder?) {
					        self.holder = holder
					    }

					    @Received(onlyIfAvailable: true) let holder: Holder?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == [
			"Top+SafeDI.swift": generatedFileHeader + """
			extension Top {
			    public convenience init() {
			        func __safeDI_left() -> Left {
			            let hub: Hub = __safeDI_hub()
			            let topBuilder = Instantiator<Top>(__safeDI_topBuilder)
			            return Left(hub: hub, topBuilder: topBuilder)
			        }
			        func __safeDI_topBuilder() -> Top {
			            let left: Left = __safeDI_left()
			            let right: Right = __safeDI_right()
			            return Top(left: left, right: right)
			        }
			        func __safeDI_right() -> Right {
			            let hub: Hub = __safeDI_hub()
			            let topBuilder = Instantiator<Top>(__safeDI_topBuilder)
			            return Right(hub: hub, topBuilder: topBuilder)
			        }
			        func __safeDI_hub() -> Hub {
			            let leafBuilder = Instantiator<Leaf> {
			                __safeDI_leafBuilder(holder: nil)
			            }
			            let holder = Holder(leafBuilder: leafBuilder)
			            let looperBuilder = Instantiator<Looper> {
			                __safeDI_looperBuilder(holder: holder)
			            }
			            return Hub(leafBuilder: leafBuilder, holder: holder, looperBuilder: looperBuilder)
			        }
			        func __safeDI_leafBuilder(holder: Holder?) -> Leaf {
			            Leaf(holder: holder)
			        }
			        func __safeDI_looperBuilder(holder: Holder?) -> Looper {
			            let leafBuilder = Instantiator<Leaf> {
			                __safeDI_leafBuilder(holder: holder)
			            }
			            let looperBuilder = Instantiator<Looper> {
			                __safeDI_looperBuilder(holder: holder)
			            }
			            return Looper(leafBuilder: leafBuilder, looperBuilder: looperBuilder)
			        }
			        let left: Left = __safeDI_left()
			        let right: Right = __safeDI_right()
			        self.init(left: left, right: right)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	// MARK: One protocol spelled with and without any around a loop

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesLabelLoopRedeclares_whenTypesOutsideLoopSpellItsProtocolWithAny() async throws {
		// `LiveDocument` and `Page` build each other, and `Page` declares `tag` again, which `LiveDocument` receives, so the
		// function each builds it in takes `tag`: the ones for `Reader` and `Shelf`, which spell the protocol with `any`, and
		// the one for `Editor`, which spells it as the loop does. `theme` is bound lazily for the first two alone.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [Self.loopOfProtocolSpelledTwoWays],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles == [
			"Tag+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let tag = Tag()
			        func __safeDI_theme() -> Theme {
			            Theme()
			        }
			        func __safeDI_document(tag: Tag, theme: LazilyInstantiated<Theme>) -> LiveDocument {
			            let pageBuilder = Instantiator<Page> {
			                __safeDI_pageBuilder(theme: theme)
			            }
			            return LiveDocument(tag: tag, theme: theme.instance, pageBuilder: pageBuilder)
			        }
			        func __safeDI_pageBuilder(theme: LazilyInstantiated<Theme>) -> Page {
			            let tag = Tag()
			            let document: Document = __safeDI_document(tag: tag, theme: theme)
			            return Page(tag: tag, document: document)
			        }
			        func __safeDI_reader() -> Reader {
			            let theme = LazilyInstantiated<Theme>(__safeDI_theme)
			            let document: any Document = __safeDI_document(tag: tag, theme: theme)
			            return Reader(theme: theme, document: document)
			        }
			        let reader: Reader = __safeDI_reader()
			        func __safeDI_shelf() -> Shelf {
			            let theme = LazilyInstantiated<Theme>(__safeDI_theme)
			            let document = LazilyInstantiated<any Document> {
			                __safeDI_document(tag: tag, theme: theme)
			            }
			            return Shelf(theme: theme, document: document)
			        }
			        let shelf: Shelf = __safeDI_shelf()
			        func __safeDI_editor() -> Editor {
			            let theme = Theme()
			            let document: Document = __safeDI_document(tag: tag, theme: LazilyInstantiated<Theme> { theme })
			            return Editor(theme: theme, document: document)
			        }
			        let editor: Editor = __safeDI_editor()
			        self.init(tag: tag, reader: reader, shelf: shelf, editor: editor)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_walksLoopFunctionsBeneathEachSpelling_whenTypesOutsideLoopSpellItsProtocolWithAny() async throws {
		// The two declarations that spell the protocol with `any` are twins, a cycle group apart from the loop, whose own
		// declaration has the same cycle identity. Told apart by identity alone, not by group, the loop's own function was
		// taken for one no call closes on, and the count was 20.
		let workTotals = GenerationWorkTotals()
		try await GenerationWork.$observer.withValue(workTotals.observer) {
			_ = try await executeSafeDIToolTest(
				swiftFileContent: [Self.loopOfProtocolSpelledTwoWays, unrelatedLibraryType],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				// Only the counted work is checked.
				skipCompileVerification: true,
			)
		}
		#expect(workTotals.recorded.filter { $0.step == .walkingCycleFunctionBodies }.map(\.elementCount).reduce(0, +) == 26)
	}

	/// A loop of `LiveDocument` and `Page` through `document: Document`, which `Editor` also holds, beside `Reader` and
	/// `Shelf`, which hold `document` as `any Document`, as a value and lazily.
	private static let loopOfProtocolSpelledTwoWays = """
	public protocol Document {}

	@Instantiable
	public struct Tag: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Reader: Instantiable {
	    public init(theme: LazilyInstantiated<Theme>, document: any Document) {
	        self.theme = theme
	        self.document = document
	    }

	    @Instantiated let theme: LazilyInstantiated<Theme>
	    @Instantiated let document: any Document
	}

	@Instantiable
	public final class Shelf: Instantiable {
	    public init(theme: LazilyInstantiated<Theme>, document: LazilyInstantiated<any Document>) {
	        self.theme = theme
	        self.document = document
	    }

	    @Instantiated let theme: LazilyInstantiated<Theme>
	    @Instantiated let document: LazilyInstantiated<any Document>
	}

	@Instantiable
	public final class Editor: Instantiable {
	    public init(theme: Theme, document: Document) {
	        self.theme = theme
	        self.document = document
	    }

	    @Instantiated let theme: Theme
	    @Instantiated let document: Document
	}

	@Instantiable
	public struct Theme: Instantiable {
	    public init() {}
	}

	@Instantiable(fulfillingAdditionalTypes: [Document.self])
	public final class LiveDocument: Instantiable, Document {
	    public init(tag: Tag, theme: Theme, pageBuilder: Instantiator<Page>) {
	        self.tag = tag
	        self.theme = theme
	        self.pageBuilder = pageBuilder
	    }

	    @Received let tag: Tag
	    @Received let theme: Theme
	    @Instantiated let pageBuilder: Instantiator<Page>
	}

	@Instantiable
	public final class Page: Instantiable {
	    public init(tag: Tag, document: Document) {
	        self.tag = tag
	        self.document = document
	    }

	    @Instantiated let tag: Tag
	    @Instantiated let document: Document
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(tag: Tag, reader: Reader, shelf: Shelf, editor: Editor) {
	        self.tag = tag
	        self.reader = reader
	        self.shelf = shelf
	        self.editor = editor
	    }

	    @Instantiated let tag: Tag
	    @Instantiated let reader: Reader
	    @Instantiated let shelf: Shelf
	    @Instantiated let editor: Editor
	}
	"""
}

/// A module whose loops each hold a type that receives `labelCount` labels as lazy wrappers only if available, which its
/// `callerCount` callers outside the loop build beneath `rootCount` roots that declare the labels' values.
struct LazyReceiveLoops {
	/// One count of `LazyReceiveLoops` doubled, and the work at each size.
	struct Growth: CustomTestStringConvertible, Sendable {
		let testDescription: String
		let loops: [LazyReceiveLoops]
		let expectedWork: [Int]
	}

	static let growing = [
		Growth(testDescription: "roots", loops: [1, 2, 4, 8].map { LazyReceiveLoops(rootCount: $0) }, expectedWork: [12, 24, 48, 96]),
		Growth(testDescription: "loops", loops: [5, 10, 20, 40].map { LazyReceiveLoops(loopCount: $0) }, expectedWork: [56, 111, 221, 441]),
		Growth(testDescription: "labels", loops: [1, 2, 4, 8].map { LazyReceiveLoops(labelCount: $0) }, expectedWork: [12, 21, 39, 75]),
		Growth(testDescription: "types in a loop", loops: [2, 4, 8, 16].map { LazyReceiveLoops(typesInLoop: $0) }, expectedWork: [12, 18, 30, 54]),
		Growth(testDescription: "callers", loops: [1, 2, 4, 8].map { LazyReceiveLoops(callerCount: $0) }, expectedWork: [12, 18, 30, 54]),
	]

	var rootCount = 1
	var loopCount = 1
	var labelCount = 1
	var typesInLoop = 2
	var callerCount = 1

	var swiftFileContent: String {
		let labels = (0..<labelCount).map { "tag\($0)" }
		var declarations = ["@Instantiable public struct Tag: Instantiable, Sendable { public init() {} }"]
		var rootDependencies = labels.map { Self.instantiated($0, "Tag") }
		for loop in 0..<loopCount {
			declarations.append(Self.type("M\(loop)", dependencies: labels.map {
				(macro: "@Received(onlyIfAvailable: true)", label: $0, type: "LazilyInstantiated<Tag>?")
			} + [Self.instantiated("y", "Instantiator<Y\(loop)x0>")]))
			for member in 0..<(typesInLoop - 1) {
				let next = member < typesInLoop - 2 ? "Y\(loop)x\(member + 1)" : "M\(loop)"
				let declared = member == 0 ? [Self.instantiated("tag0", "LazilyInstantiated<Tag>")] : []
				declarations.append(Self.type("Y\(loop)x\(member)", dependencies: declared + [Self.instantiated("next", next)]))
			}
			for caller in 0..<callerCount {
				declarations.append(Self.type("H\(loop)x\(caller)", dependencies: [Self.instantiated("m", "M\(loop)")]))
				rootDependencies.append(Self.instantiated("h\(loop)x\(caller)", "H\(loop)x\(caller)"))
			}
		}
		for root in 0..<rootCount {
			declarations.append(Self.type("Root\(root)", macro: "@Instantiable(isRoot: true)", dependencies: rootDependencies))
		}
		return declarations.joined(separator: "\n")
	}

	private static func instantiated(_ label: String, _ type: String) -> (macro: String, label: String, type: String) {
		(macro: "@Instantiated", label: label, type: type)
	}

	private static func type(_ name: String, macro: String = "@Instantiable", dependencies: [(macro: String, label: String, type: String)]) -> String {
		"""
		\(macro) public final class \(name): Instantiable {
		\(dependencies.map { "    \($0.macro) let \($0.label): \($0.type)" }.joined(separator: "\n"))
		    public init(\(dependencies.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) { \(dependencies.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")) }
		}
		"""
	}
}
