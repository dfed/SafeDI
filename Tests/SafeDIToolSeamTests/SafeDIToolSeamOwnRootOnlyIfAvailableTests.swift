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
			            let b: B = __safeDI_b(b: SendableLazilyInstantiated<B?> { nil })
			            return A(b: b)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_b(b: SendableLazilyInstantiated<B?>) -> B {
			            let anyABuilder = SendableErasedInstantiator<(), AnyA> {
			                AnyA(__safeDI_aBuilder())
			            }
			            return B(anyABuilder: anyABuilder, b: b.instance)
			        }
			        let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
			        let bBuilder = SendableInstantiator<B> {
			            __safeDI_b(b: b)
			        }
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

}
