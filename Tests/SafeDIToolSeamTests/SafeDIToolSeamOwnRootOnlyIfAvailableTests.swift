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

/// A seam whose own tree holds a cycle whose two calls of one member see a label read only if available beneath it
/// differently is laid out from its node records where neither call answers the label apart from the other, and its
/// code equals the tree's.
struct SafeDIToolSeamOwnRootOnlyIfAvailableTests: ~Copyable {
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
	mutating func generate_refusesNothingOfSeamOwnRootRecords_whenOneCallOfCycleMemberSeesLabelOnlyHiddenBySendableFunction() async throws {
		let (stream, continuation) = AsyncStream.makeStream(of: TreeFallback.self)
		var filesMade = [URL]()
		_ = try await TreeFallbackObservation.$observer.withValue(TaskLocalFunction { root, fallback in
			if root == "Seam" {
				continuation.yield(fallback)
			}
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.hiddenLabelModules, integration: .moduleInfo, filesToDelete: &filesMade, generatesAsRunNoTestObserves: true)
		}
		filesToDelete += filesMade
		continuation.finish()
		var fallbacks = [TreeFallback]()
		for await fallback in stream {
			fallbacks.append(fallback)
		}
		#expect(fallbacks.isEmpty, "The seam's own root built a tree: \(fallbacks)")
	}

	@Test
	mutating func generate_laysSeamOutFromNodeRecords_whenCallsOfCycleMemberSeeDeferredOptionalParameterAndDeclarationByValue() async throws {
		let (stream, continuation) = AsyncStream.makeStream(of: TreeFallback.self)
		var filesMade = [URL]()
		_ = try await TreeFallbackObservation.$observer.withValue(TaskLocalFunction { root, fallback in
			if root == "Seam" {
				continuation.yield(fallback)
			}
		}) {
			try await executeSafeDIToolTest(swiftFileContent: Self.deferredOptionalParameterFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
		}
		filesToDelete += filesMade
		continuation.finish()
		var fallbacks = [TreeFallback]()
		for await fallback in stream {
			fallbacks.append(fallback)
		}
		#expect(fallbacks.isEmpty, "The seam's own root built a tree: \(fallbacks)")
	}

	@Test
	mutating func generate_laysSeamOutFromNodeRecords_whenTypeBuiltOutsideCycleReadsDeferredParameterItsCycleMemberReadsAsNil() async throws {
		// `B` receives `b` only if available. Built by `bBuilder`, it reads the seam's deferred parameter `b`; built again as
		// `A`'s `b` around the cycle through the erased `anyABuilder`, it reads `nil`, since `b` is being built. Its two
		// places are two functions: the cycle's member takes no parameter for `b`.
		let output = try await executeSafeDIToolTest(swiftFileContent: Self.typeBuiltOutsideCycleFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.dependencyTreeFiles == [
			"Seam+SafeDI.swift": generatedFileHeader + """
			extension Seam {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_b __safeDI_b_: @autoclosure @escaping @Sendable () -> B?) {
			        let b = SendableLazilyInstantiated<B?>(__safeDI_b_)
			        @inline(never) @Sendable nonisolated func __safeDI_aBuilder() -> A {
			            let b: B = __safeDI_b()
			            return A(b: b)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_b() -> B {
			            let anyABuilder = SendableErasedInstantiator<(), AnyA> {
			                AnyA(__safeDI_aBuilder())
			            }
			            return B(anyABuilder: anyABuilder, b: nil)
			        }
			        let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
			        @inline(never) @Sendable nonisolated func __safeDI_bBuilder() -> B {
			            let anyABuilder = SendableErasedInstantiator<(), AnyA> {
			                AnyA(__safeDI_aBuilder())
			            }
			            return B(anyABuilder: anyABuilder, b: b.instance)
			        }
			        let bBuilder = SendableInstantiator<B>(__safeDI_bBuilder)
			        self.init(aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}

			extension Seam {
			    public enum __safeDI_Seam_402890B5DFA90C35 {}
			}
			""",
		])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Seam` builds `A` and `B` through `Sendable` instantiators. `A` builds `B`, which builds `A` again through an erased
	/// instantiator, a cycle, and receives `b` only if available, which the seam takes as a deferred parameter.
	private static let typeBuiltOutsideCycleFiles = [
		"""
		@Instantiable(generateDependencyTree: true)
		public final class Seam: Instantiable, Sendable {
			public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {
				self.aBuilder = aBuilder
				self.bBuilder = bBuilder
			}

			@Instantiated let aBuilder: SendableInstantiator<A>
			@Instantiated let bBuilder: SendableInstantiator<B>
		}
		""",
		"""
		@Instantiable
		public final class A: Instantiable, Sendable {
			public init(b: B) {
				self.b = b
			}

			@Instantiated let b: B
		}

		public final class AnyA: Sendable {
			public init(_ value: A) {
				self.value = value
			}

			public let value: A
		}
		""",
		"""
		@Instantiable
		public final class B: Instantiable, Sendable {
			public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, b: B?) {
				self.anyABuilder = anyABuilder
				self.b = b
			}

			@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) let anyABuilder: SendableErasedInstantiator<(), AnyA>
			@Received(onlyIfAvailable: true) let b: B?
		}
		""",
	]

	/// `Seam` receives `tag` only if available from its caller, a deferred optional parameter, and builds `A` through an
	/// instantiator. `A` builds `Reader`, which receives `tag` only if available, and `B` lazily. `B` builds `Impl`, which
	/// receives `tag` only if available, `A` again through an instantiator, and `tag` by value. So one call of `A`'s
	/// function sees the seam's memo of `tag` and the other `B`'s `tag`: the function takes `Tag?`, which the first call
	/// passes as the memo's instance.
	private static let deferredOptionalParameterFiles = [
		"""
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(tag: Tag, note: Note, seam: Seam) {
				self.tag = tag
				self.note = note
				self.seam = seam
			}

			@Instantiated let tag: Tag
			@Instantiated let note: Note
			@Instantiated let seam: Seam
		}
		""",
		"""
		@Instantiable(generateDependencyTree: true)
		public final class Seam: Instantiable {
			public init(aBuilder: Instantiator<A>) {
				self.aBuilder = aBuilder
			}

			@Instantiated let aBuilder: Instantiator<A>
		}

		public protocol Service {}
		""",
		"""
		@Instantiable
		public final class A: Instantiable {
			public init(reader: Reader, b: LazilyInstantiated<B>) {
				self.reader = reader
				self.b = b
			}

			@Instantiated let reader: Reader
			@Instantiated let b: LazilyInstantiated<B>
		}
		""",
		"""
		@Instantiable
		public final class B: Instantiable {
			public init(service: any Service, aBuilder: Instantiator<A>, tag: Tag) {
				self.service = service
				self.aBuilder = aBuilder
				self.tag = tag
			}

			@Instantiated let service: any Service
			@Instantiated let aBuilder: Instantiator<A>
			@Instantiated let tag: Tag
		}
		""",
		"""
		@Instantiable(fulfillingAdditionalTypes: [Service.self])
		public final class Impl: Instantiable, Service {
			public init(tag: Tag?, note: Note) {
				self.tag = tag
				self.note = note
			}

			@Received(onlyIfAvailable: true) let tag: Tag?
			@Received let note: Note
		}
		""",
		"""
		@Instantiable
		public final class Reader: Instantiable {
			public init(tag: Tag?) {
				self.tag = tag
			}

			@Received(onlyIfAvailable: true) let tag: Tag?
		}
		""",
		"""
		@Instantiable
		public final class Tag: Instantiable {
			public init() {}
		}
		""",
		"""
		@Instantiable
		public final class Note: Instantiable {
			public init() {}
		}
		""",
	]

	/// `Seam` binds `tag` and builds `A` through a `SendableInstantiator`. `A` builds `Reader`, which requires `tag`,
	/// `Side`, which receives `tag` only if available, and `B` through a `SendableInstantiator`. `B` builds a place of
	/// `Service`, which `App`'s `Impl` fills reading `tag`, binds `tag` itself, and builds `A` again through a
	/// `SendableInstantiator`. So one call of `A`'s function sees `tag` only hidden, bound outside the `@Sendable`
	/// function the call is made in, and the other sees `B`'s `tag`, which `Side` reads only if available.
	private static let hiddenLabelModules = [
		ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
			"""
			@Instantiable(generateDependencyTree: true)
			public final class Seam: Instantiable, Sendable {
				public init(tag: Tag, aBuilder: SendableInstantiator<A>) {
					self.tag = tag
					self.aBuilder = aBuilder
				}

				@Instantiated let tag: Tag
				@Instantiated let aBuilder: SendableInstantiator<A>
			}

			public protocol Service: Sendable {}
			""",
			"""
			@Instantiable
			public final class A: Instantiable, Sendable {
				public init(reader: Reader, side: Side, bBuilder: SendableInstantiator<B>) {
					self.reader = reader
					self.side = side
					self.bBuilder = bBuilder
				}

				@Instantiated let reader: Reader
				@Instantiated let side: Side
				@Instantiated let bBuilder: SendableInstantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable, Sendable {
				public init(service: any Service, tag: Tag, aBuilder: SendableInstantiator<A>) {
					self.service = service
					self.tag = tag
					self.aBuilder = aBuilder
				}

				@Instantiated let service: any Service
				@Instantiated let tag: Tag
				@Instantiated let aBuilder: SendableInstantiator<A>
			}
			""",
			"""
			@Instantiable
			public final class Reader: Instantiable, Sendable {
				public init(tag: Tag) {
					self.tag = tag
				}

				@Received let tag: Tag
			}
			""",
			"""
			@Instantiable
			public final class Side: Instantiable, Sendable {
				public init(tag: Tag?, note: Note) {
					self.tag = tag
					self.note = note
				}

				@Received(onlyIfAvailable: true) let tag: Tag?
				@Received let note: Note
			}
			""",
			"""
			@Instantiable
			public final class Tag: Instantiable, Sendable {
				public init() {}
			}
			""",
			"""
			@Instantiable
			public final class Note: Instantiable, Sendable {
				public init() {}
			}
			""",
		]),
		ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
			"""
			import Feature

			@Instantiable(isRoot: true)
			public final class Root: Instantiable, Sendable {
				public init(note: Note, seam: Seam) {
					self.note = note
					self.seam = seam
				}

				@Instantiated let note: Note
				@Instantiated let seam: Seam
			}
			""",
			"""
			import Feature

			@Instantiable(fulfillingAdditionalTypes: [Service.self])
			public final class Impl: Instantiable, Service {
				public init(tag: Tag) {
					self.tag = tag
				}

				@Received let tag: Tag
			}
			""",
		], dependencies: ["Feature"]),
	]
}
