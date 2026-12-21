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

/// A type in a loop that receives a label only if available in a form its caller does not declare: the call passes `nil`
/// (`NodeRecords.labelsAnsweredNil(byCallOf:from:atEdge:in:)`), never a wrapper of the caller’s declaration of another form.
struct SafeDIToolNodeRecordsLoopReceivedFormTests: ~Copyable {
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

	@Test(arguments: ["LazilyInstantiated", "SendableLazilyInstantiated"], [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNil_whenRootHoldsValueAndLoopMemberReceivesItsLazyWrapperOnlyIfAvailable(wrapper: String, declaresTagFirst: Bool) async throws {
		// `Model` receives `tag` as a lazy wrapper only if available, and `Y`, with which it forms a loop, declares that wrapper.
		// `Root` declares the value, which is no wrapper, so `Root`'s calls pass `nil`, wherever `Root` declares `tag`.
		let sendable = wrapper == "SendableLazilyInstantiated" ? "@Sendable nonisolated " : ""
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable
			public struct Tag: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class Model: Instantiable {
			    public init(tag: \(wrapper)<Tag>?, yBuilder: Instantiator<Y>) {
			        self.tag = tag
			        self.yBuilder = yBuilder
			    }

			    @Received(onlyIfAvailable: true) let tag: \(wrapper)<Tag>?
			    @Instantiated let yBuilder: Instantiator<Y>
			}
			""",
			"""
			@Instantiable
			public final class Y: Instantiable {
			    public init(tag: \(wrapper)<Tag>, model: Model) {
			        self.tag = tag
			        self.model = model
			    }

			    @Instantiated let tag: \(wrapper)<Tag>
			    @Instantiated let model: Model
			}
			""",
			declaresTagFirst ? """
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(tag: Tag, modelBuilder: Instantiator<Model>, model: Model) {
			        self.tag = tag
			        self.modelBuilder = modelBuilder
			        self.model = model
			    }

			    @Instantiated let tag: Tag
			    @Instantiated let modelBuilder: Instantiator<Model>
			    @Instantiated let model: Model
			}
			""" : """
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(modelBuilder: Instantiator<Model>, model: Model, tag: Tag) {
			        self.modelBuilder = modelBuilder
			        self.model = model
			        self.tag = tag
			    }

			    @Instantiated let modelBuilder: Instantiator<Model>
			    @Instantiated let model: Model
			    @Instantiated let tag: Tag
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + (
				declaresTagFirst ? """
				extension Root {
				    public convenience init() {
				        let tag = Tag()
				        func __safeDI_modelBuilder(tag: \(wrapper)<Tag>?) -> Model {
				            let yBuilder = Instantiator<Y>(__safeDI_yBuilder)
				            return Model(tag: tag, yBuilder: yBuilder)
				        }
				        func __safeDI_yBuilder() -> Y {
				            let tag = \(wrapper)<Tag>(__safeDI_tag)
				            let model: Model = __safeDI_modelBuilder(tag: tag)
				            return Y(tag: tag, model: model)
				        }
				        \(sendable)func __safeDI_tag() -> Tag {
				            Tag()
				        }
				        let modelBuilder = Instantiator<Model> {
				            __safeDI_modelBuilder(tag: nil)
				        }
				        let model: Model = __safeDI_modelBuilder(tag: nil)
				        self.init(tag: tag, modelBuilder: modelBuilder, model: model)
				    }
				}
				""" : """
				extension Root {
				    public convenience init() {
				        func __safeDI_modelBuilder(tag: \(wrapper)<Tag>?) -> Model {
				            let yBuilder = Instantiator<Y>(__safeDI_yBuilder)
				            return Model(tag: tag, yBuilder: yBuilder)
				        }
				        func __safeDI_yBuilder() -> Y {
				            let tag = \(wrapper)<Tag>(__safeDI_tag)
				            let model: Model = __safeDI_modelBuilder(tag: tag)
				            return Y(tag: tag, model: model)
				        }
				        \(sendable)func __safeDI_tag() -> Tag {
				            Tag()
				        }
				        let modelBuilder = Instantiator<Model> {
				            __safeDI_modelBuilder(tag: nil)
				        }
				        let model: Model = __safeDI_modelBuilder(tag: nil)
				        let tag = Tag()
				        self.init(modelBuilder: modelBuilder, model: model, tag: tag)
				    }
				}
				"""
			),
		])
	}

	@Test(arguments: [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNil_whenHolderReadsRootsErasedBuilderAndLoopMemberOfOtherModuleReceivesPlainBuilderOnlyIfAvailable(declaresLeafFirst: Bool) async throws {
		// `Mid` reads `Root`'s `leaf` as the erased builder it is, so `Root`'s call of `Mid` has a value for the label. `C`, in the
		// loop beneath `Mid`, receives a plain builder, which that `leaf` is not: `Mid`'s call into the loop has none.
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			ModuleFixture(name: "Library", packageName: "shop", swiftFileContent: [
				"""
				@Instantiable
				public final class Leaf: Instantiable, @unchecked Sendable {
				    public init() {
				    }
				}
				""",
				"""
				public final class AnyLeaf: Sendable {
				    public init(_ value: Leaf) { self.value = value }
				    public let value: Leaf
				}
				""",
				"""
				public final class AnyA: Sendable {
				    public init(_ value: A) { self.value = value }
				    public let value: A
				}
				""",
				"""
				@Instantiable
				public final class A: Instantiable, @unchecked Sendable {
				    public init(b: B) {
				        self.b = b
				    }

				    @Instantiated public let b: B
				}
				""",
				"""
				@Instantiable
				public final class B: Instantiable, @unchecked Sendable {
				    public init(c: C) {
				        self.c = c
				    }

				    @Instantiated public let c: C
				}
				""",
				"""
				@Instantiable
				public final class C: Instantiable, @unchecked Sendable {
				    public init(aBuilder: SendableInstantiator<A>, leaf: Instantiator<Leaf>?) {
				        self.aBuilder = aBuilder
				        self.leaf = leaf
				    }

				    @Instantiated public let aBuilder: SendableInstantiator<A>
				    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Leaf>?
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContent: [
				declaresLeafFirst ? """
				import Library

				@Instantiable(isRoot: true)
				public final class Root: Instantiable, @unchecked Sendable {
				    public init(leaf: SendableErasedInstantiator<(), AnyLeaf>, mid: Mid) {
				        self.leaf = leaf
				        self.mid = mid
				    }

				    @Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true) public let leaf: SendableErasedInstantiator<(), AnyLeaf>
				    @Instantiated public let mid: Mid
				}
				""" : """
				import Library

				@Instantiable(isRoot: true)
				public final class Root: Instantiable, @unchecked Sendable {
				    public init(mid: Mid, leaf: SendableErasedInstantiator<(), AnyLeaf>) {
				        self.mid = mid
				        self.leaf = leaf
				    }

				    @Instantiated public let mid: Mid
				    @Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true) public let leaf: SendableErasedInstantiator<(), AnyLeaf>
				}
				""",
				"""
				import Library

				@Instantiable
				public final class Mid: Instantiable, @unchecked Sendable {
				    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: SendableErasedInstantiator<(), AnyLeaf>?) {
				        self.anyABuilder = anyABuilder
				        self.leaf = leaf
				    }

				    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>
				    @Received(onlyIfAvailable: true) public let leaf: SendableErasedInstantiator<(), AnyLeaf>?
				}
				""",
			], dependencies: ["Library"]),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == [
			"App.swift": generatedFileHeader + (
				declaresLeafFirst ? """
				#if canImport(Library)
				import Library
				#endif

				extension Root {
				    public convenience init() {
				        @Sendable nonisolated func __safeDI_leaf() -> Leaf {
				            Leaf()
				        }
				        let leaf = SendableErasedInstantiator<(), AnyLeaf> {
				            AnyLeaf(__safeDI_leaf())
				        }
				        @Sendable nonisolated func __safeDI_anyABuilder() -> A {
				            let b: B = __safeDI_b()
				            return A(b: b)
				        }
				        @Sendable nonisolated func __safeDI_b() -> B {
				            let c: C = __safeDI_c()
				            return B(c: c)
				        }
				        @Sendable nonisolated func __safeDI_c() -> C {
				            let aBuilder = SendableInstantiator<A>(__safeDI_anyABuilder)
				            return C(aBuilder: aBuilder, leaf: nil)
				        }
				        func __safeDI_mid() -> Mid {
				            let anyABuilder = SendableErasedInstantiator<(), AnyA> {
				                AnyA(__safeDI_anyABuilder())
				            }
				            return Mid(anyABuilder: anyABuilder, leaf: leaf)
				        }
				        let mid: Mid = __safeDI_mid()
				        self.init(leaf: leaf, mid: mid)
				    }
				}
				""" : """
				#if canImport(Library)
				import Library
				#endif

				extension Root {
				    public convenience init() {
				        @Sendable nonisolated func __safeDI_leaf() -> Leaf {
				            Leaf()
				        }
				        let leaf = SendableErasedInstantiator<(), AnyLeaf> {
				            AnyLeaf(__safeDI_leaf())
				        }
				        @Sendable nonisolated func __safeDI_anyABuilder() -> A {
				            let b: B = __safeDI_b()
				            return A(b: b)
				        }
				        @Sendable nonisolated func __safeDI_b() -> B {
				            let c: C = __safeDI_c()
				            return B(c: c)
				        }
				        @Sendable nonisolated func __safeDI_c() -> C {
				            let aBuilder = SendableInstantiator<A>(__safeDI_anyABuilder)
				            return C(aBuilder: aBuilder, leaf: nil)
				        }
				        func __safeDI_mid() -> Mid {
				            let anyABuilder = SendableErasedInstantiator<(), AnyA> {
				                AnyA(__safeDI_anyABuilder())
				            }
				            return Mid(anyABuilder: anyABuilder, leaf: leaf)
				        }
				        let mid: Mid = __safeDI_mid()
				        self.init(mid: mid, leaf: leaf)
				    }
				}
				"""
			),
		])
	}

	@Test(arguments: [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNil_whenHolderRenamesRootsErasedBuilderAndLoopMemberReceivesPlainBuilderOnlyIfAvailable(declaresLeafFirst: Bool) async throws {
		// `Mid` reads `Root`'s `leaf` under another name, as the erased builder it is. `B`, in the loop beneath `Mid`, receives a
		// plain builder, which that `leaf` is not, so `Mid`'s call into the loop has no value for it.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable
			public final class Leaf: Instantiable, @unchecked Sendable {
			    public init() {
			    }
			}
			""",
			"""
			public final class AnyLeaf: Sendable {
			    public init(_ value: Leaf) { self.value = value }
			    public let value: Leaf
			}
			""",
			"""
			public final class AnyA: Sendable {
			    public init(_ value: A) { self.value = value }
			    public let value: A
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable, @unchecked Sendable {
			    public init(bBuilder: SendableInstantiator<B>) {
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let bBuilder: SendableInstantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable, @unchecked Sendable {
			    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: Instantiator<Leaf>?) {
			        self.anyABuilder = anyABuilder
			        self.leaf = leaf
			    }

			    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>
			    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Leaf>?
			}
			""",
			declaresLeafFirst ? """
			@Instantiable(isRoot: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(leaf: ErasedInstantiator<(), AnyLeaf>, midBuilder: Instantiator<Mid>) {
			        self.leaf = leaf
			        self.midBuilder = midBuilder
			    }

			    @Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true) public let leaf: ErasedInstantiator<(), AnyLeaf>
			    @Instantiated public let midBuilder: Instantiator<Mid>
			}
			""" : """
			@Instantiable(isRoot: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(midBuilder: Instantiator<Mid>, leaf: ErasedInstantiator<(), AnyLeaf>) {
			        self.midBuilder = midBuilder
			        self.leaf = leaf
			    }

			    @Instantiated public let midBuilder: Instantiator<Mid>
			    @Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true) public let leaf: ErasedInstantiator<(), AnyLeaf>
			}
			""",
			"""
			@Instantiable
			public final class Mid: Instantiable, @unchecked Sendable {
			    public init(a: SendableLazilyInstantiated<A>, renamed: ErasedInstantiator<(), AnyLeaf>?) {
			        self.a = a
			        self.renamed = renamed
			    }

			    @Instantiated public let a: SendableLazilyInstantiated<A>
			    @Received(fulfilledByDependencyNamed: "leaf", ofType: (ErasedInstantiator<(), AnyLeaf>).self, onlyIfAvailable: true) public let renamed: ErasedInstantiator<(), AnyLeaf>?
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + (
				declaresLeafFirst ? """
				extension Root {
				    public convenience init() {
				        func __safeDI_leaf() -> Leaf {
				            Leaf()
				        }
				        let leaf = ErasedInstantiator<(), AnyLeaf> {
				            AnyLeaf(__safeDI_leaf())
				        }
				        @Sendable nonisolated func __safeDI_a() -> A {
				            let bBuilder = SendableInstantiator<B>(__safeDI_bBuilder)
				            return A(bBuilder: bBuilder)
				        }
				        @Sendable nonisolated func __safeDI_bBuilder() -> B {
				            let anyABuilder = ErasedInstantiator<(), AnyA> {
				                AnyA(__safeDI_a())
				            }
				            return B(anyABuilder: anyABuilder, leaf: nil)
				        }
				        func __safeDI_midBuilder() -> Mid {
				            let a = SendableLazilyInstantiated<A>(__safeDI_a)
				            let renamed: ErasedInstantiator<(), AnyLeaf>? = leaf // Declared as Mid.renamed
				            return Mid(a: a, renamed: renamed)
				        }
				        let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
				        self.init(leaf: leaf, midBuilder: midBuilder)
				    }
				}
				""" : """
				extension Root {
				    public convenience init() {
				        func __safeDI_leaf() -> Leaf {
				            Leaf()
				        }
				        let leaf = ErasedInstantiator<(), AnyLeaf> {
				            AnyLeaf(__safeDI_leaf())
				        }
				        @Sendable nonisolated func __safeDI_a() -> A {
				            let bBuilder = SendableInstantiator<B>(__safeDI_bBuilder)
				            return A(bBuilder: bBuilder)
				        }
				        @Sendable nonisolated func __safeDI_bBuilder() -> B {
				            let anyABuilder = ErasedInstantiator<(), AnyA> {
				                AnyA(__safeDI_a())
				            }
				            return B(anyABuilder: anyABuilder, leaf: nil)
				        }
				        func __safeDI_midBuilder() -> Mid {
				            let a = SendableLazilyInstantiated<A>(__safeDI_a)
				            let renamed: ErasedInstantiator<(), AnyLeaf>? = leaf // Declared as Mid.renamed
				            return Mid(a: a, renamed: renamed)
				        }
				        let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
				        self.init(midBuilder: midBuilder, leaf: leaf)
				    }
				}
				"""
			),
		])
	}

	@Test(arguments: [
		("String?", "String?", "String?"),
		("() -> Int", "@escaping () -> Int", "(() -> Int)?"),
		("@Sendable () -> Int", "@escaping @Sendable () -> Int", "(@Sendable () -> Int)?"),
		("(() -> Int)?", "(() -> Int)?", "(() -> Int)?"),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsForwardedValueOnOrPassesNil_whenLoopMemberReceivesOnlyIfAvailableALabelRootDeclaresInAnotherForm(forms: (forwarded: String, parameter: String, received: String)) async throws {
		// `A` is handed `tag` by its caller and hands it, in the form `Model` receives, to the loop of `Model` and `Y`. `B`
		// enters the loop beneath `Root`'s own `tag` alone, which `Model` cannot receive, so `B`'s call passes `nil`.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable
			public struct Tag: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class Model: Instantiable {
			    public init(tag: \(forms.received), yBuilder: Instantiator<Y>) {
			        self.tag = tag
			        self.yBuilder = yBuilder
			    }

			    @Received(onlyIfAvailable: true) let tag: \(forms.received)
			    @Instantiated let yBuilder: Instantiator<Y>
			}
			""",
			"""
			@Instantiable
			public final class Y: Instantiable {
			    public init(model: Model) {
			        self.model = model
			    }

			    @Instantiated let model: Model
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(tag: \(forms.parameter), modelBuilder: Instantiator<Model>) {
			        self.tag = tag
			        self.modelBuilder = modelBuilder
			    }

			    @Forwarded let tag: \(forms.forwarded)
			    @Instantiated let modelBuilder: Instantiator<Model>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(model: Model) {
			        self.model = model
			    }

			    @Instantiated let model: Model
			}
			""",
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(tag: Tag, aBuilder: Instantiator<A>, b: B) {
			        self.tag = tag
			        self.aBuilder = aBuilder
			        self.b = b
			    }

			    @Instantiated let tag: Tag
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let b: B
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        let tag = Tag()
		        func __safeDI_modelBuilder(tag: \(forms.received)) -> Model {
		            let yBuilder = Instantiator<Y> {
		                __safeDI_yBuilder(tag: tag)
		            }
		            return Model(tag: tag, yBuilder: yBuilder)
		        }
		        func __safeDI_yBuilder(tag: \(forms.received)) -> Y {
		            let model: Model = __safeDI_modelBuilder(tag: tag)
		            return Y(model: model)
		        }
		        func __safeDI_aBuilder(tag: \(forms.parameter)) -> A {
		            let modelBuilder = Instantiator<Model> {
		                __safeDI_modelBuilder(tag: tag)
		            }
		            return A(tag: tag, modelBuilder: modelBuilder)
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(tag: $0)
		        }
		        func __safeDI_b() -> B {
		            let model: Model = __safeDI_modelBuilder(tag: nil)
		            return B(model: model)
		        }
		        let b: B = __safeDI_b()
		        self.init(tag: tag, aBuilder: aBuilder, b: b)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsSendableBuilderOnOrPassesNil_whenSendableLoopMemberReceivesOnlyIfAvailableALabelRootDeclaresInAnotherForm() async throws {
		// `A` hands its `Sendable` builder `tag` to the `@Sendable` functions of the loop of `Model` and `Y`. `B` enters the loop
		// beneath `Root`'s own `tag` alone, which `Model` cannot receive, so `B`'s call passes `nil`.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable
			public struct Tag: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class Model: Instantiable {
			    public init(tag: SendableInstantiator<Tag>?, yBuilder: SendableInstantiator<Y>) {
			        self.tag = tag
			        self.yBuilder = yBuilder
			    }

			    @Received(onlyIfAvailable: true) let tag: SendableInstantiator<Tag>?
			    @Instantiated let yBuilder: SendableInstantiator<Y>
			}
			""",
			"""
			@Instantiable
			public final class Y: Instantiable {
			    public init(model: Model) {
			        self.model = model
			    }

			    @Instantiated let model: Model
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(tag: SendableInstantiator<Tag>, modelBuilder: SendableInstantiator<Model>) {
			        self.tag = tag
			        self.modelBuilder = modelBuilder
			    }

			    @Instantiated let tag: SendableInstantiator<Tag>
			    @Instantiated let modelBuilder: SendableInstantiator<Model>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(model: Instantiator<Model>) {
			        self.model = model
			    }

			    @Instantiated let model: Instantiator<Model>
			}
			""",
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(tag: Tag, aBuilder: Instantiator<A>, b: B) {
			        self.tag = tag
			        self.aBuilder = aBuilder
			        self.b = b
			    }

			    @Instantiated let tag: Tag
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let b: B
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        let tag = Tag()
		        @Sendable nonisolated func __safeDI_tag() -> Tag {
		            Tag()
		        }
		        @Sendable nonisolated func __safeDI_modelBuilder(tag: SendableInstantiator<Tag>?) -> Model {
		            let yBuilder = SendableInstantiator<Y> {
		                __safeDI_yBuilder(tag: tag)
		            }
		            return Model(tag: tag, yBuilder: yBuilder)
		        }
		        @Sendable nonisolated func __safeDI_yBuilder(tag: SendableInstantiator<Tag>?) -> Y {
		            let model: Model = __safeDI_modelBuilder(tag: tag)
		            return Y(model: model)
		        }
		        func __safeDI_aBuilder() -> A {
		            let tag = SendableInstantiator<Tag>(__safeDI_tag)
		            let modelBuilder = SendableInstantiator<Model> {
		                __safeDI_modelBuilder(tag: tag)
		            }
		            return A(tag: tag, modelBuilder: modelBuilder)
		        }
		        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
		        func __safeDI_model() -> Model {
		            let yBuilder = SendableInstantiator<Y> {
		                __safeDI_yBuilder(tag: nil)
		            }
		            return Model(tag: nil, yBuilder: yBuilder)
		        }
		        func __safeDI_b() -> B {
		            let model = Instantiator<Model>(__safeDI_model)
		            return B(model: model)
		        }
		        let b: B = __safeDI_b()
		        self.init(tag: tag, aBuilder: aBuilder, b: b)
		    }
		}
		"""])
	}

	@Test(arguments: ["LazilyInstantiated", "SendableLazilyInstantiated"], [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNil_whenRootHoldsValueAndLoopMemberReceivesItsLazyWrapperOnlyIfAvailableAndHolderHandsNilOn(wrapper: String, declaresTagFirst: Bool) async throws {
		// `Holder`, which neither declares nor receives `tag`, stands between `Root`'s value and the loop's calls, which pass `nil`.
		let sendable = wrapper == "SendableLazilyInstantiated" ? "@Sendable nonisolated " : ""
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable
			public struct Tag: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class Model: Instantiable {
			    public init(tag: \(wrapper)<Tag>?, yBuilder: Instantiator<Y>) {
			        self.tag = tag
			        self.yBuilder = yBuilder
			    }

			    @Received(onlyIfAvailable: true) let tag: \(wrapper)<Tag>?
			    @Instantiated let yBuilder: Instantiator<Y>
			}
			""",
			"""
			@Instantiable
			public final class Y: Instantiable {
			    public init(tag: \(wrapper)<Tag>, model: Model) {
			        self.tag = tag
			        self.model = model
			    }

			    @Instantiated let tag: \(wrapper)<Tag>
			    @Instantiated let model: Model
			}
			""",
			"""
			@Instantiable
			public final class Holder: Instantiable {
			    public init(modelBuilder: Instantiator<Model>, model: Model) {
			        self.modelBuilder = modelBuilder
			        self.model = model
			    }

			    @Instantiated let modelBuilder: Instantiator<Model>
			    @Instantiated let model: Model
			}
			""",
			declaresTagFirst ? """
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(tag: Tag, holder: Holder) {
			        self.tag = tag
			        self.holder = holder
			    }

			    @Instantiated let tag: Tag
			    @Instantiated let holder: Holder
			}
			""" : """
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(holder: Holder, tag: Tag) {
			        self.holder = holder
			        self.tag = tag
			    }

			    @Instantiated let holder: Holder
			    @Instantiated let tag: Tag
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + (
				declaresTagFirst ? """
				extension Root {
				    public convenience init() {
				        let tag = Tag()
				        func __safeDI_modelBuilder(tag: \(wrapper)<Tag>?) -> Model {
				            let yBuilder = Instantiator<Y>(__safeDI_yBuilder)
				            return Model(tag: tag, yBuilder: yBuilder)
				        }
				        func __safeDI_yBuilder() -> Y {
				            let tag = \(wrapper)<Tag>(__safeDI_tag)
				            let model: Model = __safeDI_modelBuilder(tag: tag)
				            return Y(tag: tag, model: model)
				        }
				        \(sendable)func __safeDI_tag() -> Tag {
				            Tag()
				        }
				        func __safeDI_holder() -> Holder {
				            let modelBuilder = Instantiator<Model> {
				                __safeDI_modelBuilder(tag: nil)
				            }
				            let model: Model = __safeDI_modelBuilder(tag: nil)
				            return Holder(modelBuilder: modelBuilder, model: model)
				        }
				        let holder: Holder = __safeDI_holder()
				        self.init(tag: tag, holder: holder)
				    }
				}
				""" : """
				extension Root {
				    public convenience init() {
				        func __safeDI_modelBuilder(tag: \(wrapper)<Tag>?) -> Model {
				            let yBuilder = Instantiator<Y>(__safeDI_yBuilder)
				            return Model(tag: tag, yBuilder: yBuilder)
				        }
				        func __safeDI_yBuilder() -> Y {
				            let tag = \(wrapper)<Tag>(__safeDI_tag)
				            let model: Model = __safeDI_modelBuilder(tag: tag)
				            return Y(tag: tag, model: model)
				        }
				        \(sendable)func __safeDI_tag() -> Tag {
				            Tag()
				        }
				        func __safeDI_holder() -> Holder {
				            let modelBuilder = Instantiator<Model> {
				                __safeDI_modelBuilder(tag: nil)
				            }
				            let model: Model = __safeDI_modelBuilder(tag: nil)
				            return Holder(modelBuilder: modelBuilder, model: model)
				        }
				        let holder: Holder = __safeDI_holder()
				        let tag = Tag()
				        self.init(holder: holder, tag: tag)
				    }
				}
				"""
			),
		])
	}

	@Test(arguments: ["LazilyInstantiated", "SendableLazilyInstantiated"], [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNil_whenRootHoldsValueAndLoopMemberReceivesItsLazyWrapperOnlyIfAvailableAcrossModules(wrapper: String, declaresTagFirst: Bool) async throws {
		// The loop is in `Feature`, whose declarations `App` reads from its module info; `Root`'s calls into it pass `nil`.
		let sendable = wrapper == "SendableLazilyInstantiated" ? "@Sendable nonisolated " : ""
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			ModuleFixture(name: "Feature", packageName: "shop", swiftFileContent: [
				"""
				@Instantiable
				public struct Tag: Instantiable, Sendable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Model: Instantiable {
				    public init(tag: \(wrapper)<Tag>?, yBuilder: Instantiator<Y>) {
				        self.tag = tag
				        self.yBuilder = yBuilder
				    }

				    @Received(onlyIfAvailable: true) let tag: \(wrapper)<Tag>?
				    @Instantiated let yBuilder: Instantiator<Y>
				}
				""",
				"""
				@Instantiable
				public final class Y: Instantiable {
				    public init(tag: \(wrapper)<Tag>, model: Model) {
				        self.tag = tag
				        self.model = model
				    }

				    @Instantiated let tag: \(wrapper)<Tag>
				    @Instantiated let model: Model
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContent: [
				declaresTagFirst ? """
				import Feature

				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(tag: Tag, modelBuilder: Instantiator<Model>, model: Model) {
				        self.tag = tag
				        self.modelBuilder = modelBuilder
				        self.model = model
				    }

				    @Instantiated let tag: Tag
				    @Instantiated let modelBuilder: Instantiator<Model>
				    @Instantiated let model: Model
				}
				""" : """
				import Feature

				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(modelBuilder: Instantiator<Model>, model: Model, tag: Tag) {
				        self.modelBuilder = modelBuilder
				        self.model = model
				        self.tag = tag
				    }

				    @Instantiated let modelBuilder: Instantiator<Model>
				    @Instantiated let model: Model
				    @Instantiated let tag: Tag
				}
				""",
			], dependencies: ["Feature"]),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == [
			"App.swift": generatedFileHeader + (
				declaresTagFirst ? """
				#if canImport(Feature)
				import Feature
				#endif

				extension Root {
				    public convenience init() {
				        let tag = Tag()
				        func __safeDI_modelBuilder(tag: \(wrapper)<Tag>?) -> Model {
				            let yBuilder = Instantiator<Y>(__safeDI_yBuilder)
				            return Model(tag: tag, yBuilder: yBuilder)
				        }
				        func __safeDI_yBuilder() -> Y {
				            let tag = \(wrapper)<Tag>(__safeDI_tag)
				            let model: Model = __safeDI_modelBuilder(tag: tag)
				            return Y(tag: tag, model: model)
				        }
				        \(sendable)func __safeDI_tag() -> Tag {
				            Tag()
				        }
				        let modelBuilder = Instantiator<Model> {
				            __safeDI_modelBuilder(tag: nil)
				        }
				        let model: Model = __safeDI_modelBuilder(tag: nil)
				        self.init(tag: tag, modelBuilder: modelBuilder, model: model)
				    }
				}
				""" : """
				#if canImport(Feature)
				import Feature
				#endif

				extension Root {
				    public convenience init() {
				        func __safeDI_modelBuilder(tag: \(wrapper)<Tag>?) -> Model {
				            let yBuilder = Instantiator<Y>(__safeDI_yBuilder)
				            return Model(tag: tag, yBuilder: yBuilder)
				        }
				        func __safeDI_yBuilder() -> Y {
				            let tag = \(wrapper)<Tag>(__safeDI_tag)
				            let model: Model = __safeDI_modelBuilder(tag: tag)
				            return Y(tag: tag, model: model)
				        }
				        \(sendable)func __safeDI_tag() -> Tag {
				            Tag()
				        }
				        let modelBuilder = Instantiator<Model> {
				            __safeDI_modelBuilder(tag: nil)
				        }
				        let model: Model = __safeDI_modelBuilder(tag: nil)
				        let tag = Tag()
				        self.init(modelBuilder: modelBuilder, model: model, tag: tag)
				    }
				}
				"""
			),
		])
	}

	@Test(arguments: ["LazilyInstantiated", "SendableLazilyInstantiated"], [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNil_whenRootHoldsValueAndLoopMemberReceivesItsLazyWrapperOnlyIfAvailableBeneathFill(wrapper: String, declaresTagFirst: Bool) async throws {
		// `LiveScreen` fills a seam's `screen` and declares `tag` as the value, so the calls into the loop beneath the fill pass `nil`.
		let sendable = wrapper == "SendableLazilyInstantiated" ? "@Sendable nonisolated " : ""
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			ModuleFixture(name: "FeatureModule", packageName: "shop", swiftFileContent: [
				"""
				@Instantiable
				public struct Tag: Instantiable, Sendable {
				    public init() {}
				}
				""",
				"""
				public protocol Screen {}
				""",
				"""
				@Instantiable(generateDependencyTree: true)
				public final class Feature: Instantiable {
				    public init(screen: any Screen) {
				        self.screen = screen
				    }

				    @Instantiated let screen: any Screen
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContent: [
				"""
				import FeatureModule

				@Instantiable
				public final class Model: Instantiable {
				    public init(tag: \(wrapper)<Tag>?, yBuilder: Instantiator<Y>) {
				        self.tag = tag
				        self.yBuilder = yBuilder
				    }

				    @Received(onlyIfAvailable: true) let tag: \(wrapper)<Tag>?
				    @Instantiated let yBuilder: Instantiator<Y>
				}
				""",
				"""
				import FeatureModule

				@Instantiable
				public final class Y: Instantiable {
				    public init(tag: \(wrapper)<Tag>, model: Model) {
				        self.tag = tag
				        self.model = model
				    }

				    @Instantiated let tag: \(wrapper)<Tag>
				    @Instantiated let model: Model
				}
				""",
				declaresTagFirst ? """
				import FeatureModule

				@Instantiable(fulfillingAdditionalTypes: [Screen.self])
				public final class LiveScreen: Instantiable, Screen {
				    public init(tag: Tag, modelBuilder: Instantiator<Model>, model: Model) {
				        self.tag = tag
				        self.modelBuilder = modelBuilder
				        self.model = model
				    }

				    @Instantiated let tag: Tag
				    @Instantiated let modelBuilder: Instantiator<Model>
				    @Instantiated let model: Model
				}
				""" : """
				import FeatureModule

				@Instantiable(fulfillingAdditionalTypes: [Screen.self])
				public final class LiveScreen: Instantiable, Screen {
				    public init(modelBuilder: Instantiator<Model>, model: Model, tag: Tag) {
				        self.modelBuilder = modelBuilder
				        self.model = model
				        self.tag = tag
				    }

				    @Instantiated let modelBuilder: Instantiator<Model>
				    @Instantiated let model: Model
				    @Instantiated let tag: Tag
				}
				""",
				"""
				import FeatureModule

				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(feature: Feature) {
				        self.feature = feature
				    }

				    @Instantiated let feature: Feature
				}
				""",
			], dependencies: ["FeatureModule"]),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == [
			"App.swift": generatedFileHeader + (
				declaresTagFirst ? """
				#if canImport(FeatureModule)
				import FeatureModule
				#endif

				extension Root {
				    public convenience init() {
				        func __safeDI_screenBuilder_Feature_screen() -> any Screen {
				            func __safeDI_screen() -> LiveScreen {
				                let tag = Tag()
				                func __safeDI_modelBuilder(tag: \(wrapper)<Tag>?) -> Model {
				                    let yBuilder = Instantiator<Y>(__safeDI_yBuilder)
				                    return Model(tag: tag, yBuilder: yBuilder)
				                }
				                func __safeDI_yBuilder() -> Y {
				                    \(sendable)func __safeDI_tag() -> Tag {
				                        Tag()
				                    }
				                    let tag = \(wrapper)<Tag>(__safeDI_tag)
				                    let model: Model = __safeDI_modelBuilder(tag: tag)
				                    return Y(tag: tag, model: model)
				                }
				                let modelBuilder = Instantiator<Model> {
				                    __safeDI_modelBuilder(tag: nil)
				                }
				                let model: Model = __safeDI_modelBuilder(tag: nil)
				                return LiveScreen(tag: tag, modelBuilder: modelBuilder, model: model)
				            }
				            let screen: any Screen = __safeDI_screen()
				            return screen
				        }
				        func __safeDI_screenBuilder_Feature() -> Feature.__safeDI_ScreenCarrier<any Screen> {
				            .init(screen: { __safeDI_screenBuilder_Feature_screen() })
				        }
				        func __safeDI_feature() -> Feature {
				            _ = Feature.__safeDI_Feature_CC2962546C97639B.self // If this line does not compile, compile the code SafeDI generates for module FeatureModule into FeatureModule: under Bazel, add FeatureModule’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Feature(__safeDI_screenBuilder: __safeDI_screenBuilder_Feature())
				        }
				        let feature: Feature = __safeDI_feature()
				        self.init(feature: feature)
				    }
				}
				""" : """
				#if canImport(FeatureModule)
				import FeatureModule
				#endif

				extension Root {
				    public convenience init() {
				        func __safeDI_screenBuilder_Feature_screen() -> any Screen {
				            func __safeDI_screen() -> LiveScreen {
				                func __safeDI_modelBuilder(tag: \(wrapper)<Tag>?) -> Model {
				                    let yBuilder = Instantiator<Y>(__safeDI_yBuilder)
				                    return Model(tag: tag, yBuilder: yBuilder)
				                }
				                func __safeDI_yBuilder() -> Y {
				                    \(sendable)func __safeDI_tag() -> Tag {
				                        Tag()
				                    }
				                    let tag = \(wrapper)<Tag>(__safeDI_tag)
				                    let model: Model = __safeDI_modelBuilder(tag: tag)
				                    return Y(tag: tag, model: model)
				                }
				                let modelBuilder = Instantiator<Model> {
				                    __safeDI_modelBuilder(tag: nil)
				                }
				                let model: Model = __safeDI_modelBuilder(tag: nil)
				                let tag = Tag()
				                return LiveScreen(modelBuilder: modelBuilder, model: model, tag: tag)
				            }
				            let screen: any Screen = __safeDI_screen()
				            return screen
				        }
				        func __safeDI_screenBuilder_Feature() -> Feature.__safeDI_ScreenCarrier<any Screen> {
				            .init(screen: { __safeDI_screenBuilder_Feature_screen() })
				        }
				        func __safeDI_feature() -> Feature {
				            _ = Feature.__safeDI_Feature_CC2962546C97639B.self // If this line does not compile, compile the code SafeDI generates for module FeatureModule into FeatureModule: under Bazel, add FeatureModule’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Feature(__safeDI_screenBuilder: __safeDI_screenBuilder_Feature())
				        }
				        let feature: Feature = __safeDI_feature()
				        self.init(feature: feature)
				    }
				}
				"""
			),
		])
	}

	@Test(arguments: ["LazilyInstantiated", "SendableLazilyInstantiated"], [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilForWrapperAndReadsValue_whenRootHoldsValueAndLoopMatesReceiveBothFormsOnlyIfAvailable(wrapper: String, declaresTagFirst: Bool) async throws {
		// `Model` receives `tag` as a lazy wrapper and `Y`, on the same loop, as the value, each only if available. `Root` declares the
		// value: `Model` is passed `nil` and `Y` the value.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable
			public struct Tag: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class Model: Instantiable {
			    public init(tag: \(wrapper)<Tag>?, yBuilder: Instantiator<Y>) {
			        self.tag = tag
			        self.yBuilder = yBuilder
			    }

			    @Received(onlyIfAvailable: true) let tag: \(wrapper)<Tag>?
			    @Instantiated let yBuilder: Instantiator<Y>
			}
			""",
			"""
			@Instantiable
			public final class Y: Instantiable {
			    public init(tag: Tag?, modelBuilder: Instantiator<Model>) {
			        self.tag = tag
			        self.modelBuilder = modelBuilder
			    }

			    @Received(onlyIfAvailable: true) let tag: Tag?
			    @Instantiated let modelBuilder: Instantiator<Model>
			}
			""",
			declaresTagFirst ? """
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(tag: Tag, model: Model) {
			        self.tag = tag
			        self.model = model
			    }

			    @Instantiated let tag: Tag
			    @Instantiated let model: Model
			}
			""" : """
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(model: Model, tag: Tag) {
			        self.model = model
			        self.tag = tag
			    }

			    @Instantiated let model: Model
			    @Instantiated let tag: Tag
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let tag = Tag()
			        func __safeDI_model() -> Model {
			            let yBuilder = Instantiator<Y>(__safeDI_yBuilder)
			            return Model(tag: nil, yBuilder: yBuilder)
			        }
			        func __safeDI_yBuilder() -> Y {
			            let modelBuilder = Instantiator<Model>(__safeDI_model)
			            return Y(tag: tag, modelBuilder: modelBuilder)
			        }
			        let model: Model = __safeDI_model()
			        self.init(\(declaresTagFirst ? "tag: tag, model: model" : "model: model, tag: tag"))
			    }
			}
			""",
		])
	}

	@Test(arguments: [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRoot_whenRootDeclaresWrapperOfAnotherFormBesideLoop(declaresTagFirst: Bool) async throws {
		// `Model` receives a builder of `tag` only if available. `Root` declares a lazy wrapper of it and `Y`, on the loop, the value, so
		// every `Model` is passed `nil`. Where `Root` declares `tag` is no reason to refuse it.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable
			public struct Tag: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class Model: Instantiable {
			    public init(yBuilder: SendableInstantiator<Y>, tag: Instantiator<Tag>?) {
			        self.yBuilder = yBuilder
			        self.tag = tag
			    }

			    @Instantiated let yBuilder: SendableInstantiator<Y>
			    @Received(onlyIfAvailable: true) let tag: Instantiator<Tag>?
			}
			""",
			"""
			@Instantiable
			public final class Y: Instantiable {
			    public init(model: Model, tag: Tag) {
			        self.model = model
			        self.tag = tag
			    }

			    @Instantiated let model: Model
			    @Instantiated let tag: Tag
			}
			""",
			declaresTagFirst ? """
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(tag: SendableLazilyInstantiated<Tag>, model: LazilyInstantiated<Model>) {
			        self.tag = tag
			        self.model = model
			    }

			    @Instantiated let tag: SendableLazilyInstantiated<Tag>
			    @Instantiated let model: LazilyInstantiated<Model>
			}
			""" : """
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(model: LazilyInstantiated<Model>, tag: SendableLazilyInstantiated<Tag>) {
			        self.model = model
			        self.tag = tag
			    }

			    @Instantiated let model: LazilyInstantiated<Model>
			    @Instantiated let tag: SendableLazilyInstantiated<Tag>
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + (
				declaresTagFirst ? """
				extension Root {
				    public convenience init() {
				        @Sendable nonisolated func __safeDI_tag() -> Tag {
				            Tag()
				        }
				        let tag = SendableLazilyInstantiated<Tag>(__safeDI_tag)
				        @Sendable nonisolated func __safeDI_yBuilder() -> Y {
				            let model: Model = __safeDI_model_()
				            let tag = Tag()
				            return Y(model: model, tag: tag)
				        }
				        @Sendable nonisolated func __safeDI_model_() -> Model {
				            let yBuilder = SendableInstantiator<Y>(__safeDI_yBuilder)
				            return Model(yBuilder: yBuilder, tag: nil)
				        }
				        func __safeDI_model() -> Model {
				            let yBuilder = SendableInstantiator<Y>(__safeDI_yBuilder)
				            return Model(yBuilder: yBuilder, tag: nil)
				        }
				        let model = LazilyInstantiated<Model>(__safeDI_model)
				        self.init(tag: tag, model: model)
				    }
				}
				""" : """
				extension Root {
				    public convenience init() {
				        @Sendable nonisolated func __safeDI_yBuilder() -> Y {
				            let model: Model = __safeDI_model_()
				            let tag = Tag()
				            return Y(model: model, tag: tag)
				        }
				        @Sendable nonisolated func __safeDI_model_() -> Model {
				            let yBuilder = SendableInstantiator<Y>(__safeDI_yBuilder)
				            return Model(yBuilder: yBuilder, tag: nil)
				        }
				        func __safeDI_model() -> Model {
				            let yBuilder = SendableInstantiator<Y>(__safeDI_yBuilder)
				            return Model(yBuilder: yBuilder, tag: nil)
				        }
				        let model = LazilyInstantiated<Model>(__safeDI_model)
				        @Sendable nonisolated func __safeDI_tag() -> Tag {
				            Tag()
				        }
				        let tag = SendableLazilyInstantiated<Tag>(__safeDI_tag)
				        self.init(model: model, tag: tag)
				    }
				}
				"""
			),
		])
	}

	@Test(arguments: [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNil_whenLoopMemberCallsIntoLoopWhileLabelReceivedOnlyIfAvailableInAnotherFormIsBuilt(declaresLazyMemberFirst: Bool) async throws {
		// `B`'s `leaf` makes an `A`, whose loop builds a `B` again. `A` reads no `leaf` itself, but `Reader`, beneath it, receives
		// one only if available, in a form `B`'s `leaf` is not. The call of `A`'s function is made while `leaf` is still being
		// built, so it has none to hand on.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Instantiated public let aBuilder: Instantiator<A>
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: Instantiator<B>) {
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let bBuilder: Instantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(leaf: Leaf, a: A, readerBuilder: Instantiator<Reader>) {
			        self.leaf = leaf
			        self.a = a
			        self.readerBuilder = readerBuilder
			    }

			    @Instantiated public let leaf: Leaf
			    @Instantiated public let a: A
			    @Instantiated public let readerBuilder: Instantiator<Reader>
			}
			""",
			"""
			@Instantiable
			public final class Reader: Instantiable {
			    public init(leaf: LazilyInstantiated<Leaf>?) {
			        self.leaf = leaf
			    }

			    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Leaf>?
			}
			""",
			declaresLazyMemberFirst ? """
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(a: LazilyInstantiated<A>, otherBuilder: Instantiator<A>) {
			        self.a = a
			        self.otherBuilder = otherBuilder
			    }

			    @Instantiated public let a: LazilyInstantiated<A>
			    @Instantiated public let otherBuilder: Instantiator<A>
			}
			""" : """
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(otherBuilder: Instantiator<A>, a: LazilyInstantiated<A>) {
			        self.otherBuilder = otherBuilder
			        self.a = a
			    }

			    @Instantiated public let otherBuilder: Instantiator<A>
			    @Instantiated public let a: LazilyInstantiated<A>
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + (
				declaresLazyMemberFirst ? """
				extension Root {
				    public convenience init() {
				        func __safeDI_a() -> A {
				            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
				            return A(bBuilder: bBuilder)
				        }
				        func __safeDI_bBuilder() -> B {
				            let leaf: Leaf = __safeDI_leaf()
				            let a: A = __safeDI_a()
				            let readerBuilder = Instantiator<Reader>(__safeDI_readerBuilder)
				            return B(leaf: leaf, a: a, readerBuilder: readerBuilder)
				        }
				        func __safeDI_leaf() -> Leaf {
				            let aBuilder = Instantiator<A>(__safeDI_a)
				            return Leaf(aBuilder: aBuilder)
				        }
				        func __safeDI_readerBuilder() -> Reader {
				            Reader(leaf: nil)
				        }
				        let a = LazilyInstantiated<A>(__safeDI_a)
				        let otherBuilder = Instantiator<A>(__safeDI_a)
				        self.init(a: a, otherBuilder: otherBuilder)
				    }
				}
				""" : """
				extension Root {
				    public convenience init() {
				        func __safeDI_otherBuilder() -> A {
				            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
				            return A(bBuilder: bBuilder)
				        }
				        func __safeDI_bBuilder() -> B {
				            let leaf: Leaf = __safeDI_leaf()
				            let a: A = __safeDI_otherBuilder()
				            let readerBuilder = Instantiator<Reader>(__safeDI_readerBuilder)
				            return B(leaf: leaf, a: a, readerBuilder: readerBuilder)
				        }
				        func __safeDI_leaf() -> Leaf {
				            let aBuilder = Instantiator<A>(__safeDI_otherBuilder)
				            return Leaf(aBuilder: aBuilder)
				        }
				        func __safeDI_readerBuilder() -> Reader {
				            Reader(leaf: nil)
				        }
				        let otherBuilder = Instantiator<A>(__safeDI_otherBuilder)
				        let a = LazilyInstantiated<A>(__safeDI_otherBuilder)
				        self.init(otherBuilder: otherBuilder, a: a)
				    }
				}
				"""
			),
		])
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
