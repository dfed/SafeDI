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

/// A closer of a loop of builders hands the function it calls only the labels that function reads a value of. The order of
/// the closer and the forwarding child's builder, and the other forms of the loop's edges, are the fuzzer's axes: the base
/// corpus's draw `addingLoopCloserOverNilReceiveBelowForwardedLabel` pins how many of its graphs declare the closer first
/// (`SafeDIToolGraphFuzzerNilCloserDrawTests`).
struct SafeDIToolLoopCloserNilReadTests: ~Copyable {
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
	mutating func generate_buildsTheReceiveOfAnotherTypeWithNil_whenALoopCloserCallsABodyThatReadsTheLabelOnlyAsNil() async throws {
		// `T0` receives `t6` only if available as a `T0`, which no declaration gives, so every `T0` is built with `nil`; `T4`
		// forwards a `t6` of another type, `T6`, and builds `T0`, whose `t6Builder` closes the loop `T6` -> `T0` -> `T6`. The
		// function that closer calls reads `t6` only as that `nil`, so the closer hands it no `t6`, and no function takes
		// `T4`'s `t6` for it: `T0`'s function, called from `T6` as well as from `T4`, stays one function of the root.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(lazyT6: LazilyInstantiated<T6>) {
				        self.lazyT6 = lazyT6
				    }

				    @Instantiated let lazyT6: LazilyInstantiated<T6>
				}
				""",
				"""
				@Instantiable
				public final class T0: Instantiable, T0Protocol {
				    public init(t4Builder: Instantiator<T4>, t6Builder: Instantiator<T6>, t6: T0?) {
				        self.t4Builder = t4Builder
				        self.t6Builder = t6Builder
				        self.t6 = t6
				    }

				    @Instantiated let t4Builder: Instantiator<T4>
				    @Instantiated let t6Builder: Instantiator<T6>
				    @Received(onlyIfAvailable: true) let t6: T0?
				}

				public protocol T0Protocol: AnyObject {}

				public final class AnyT0 {
				    public init(_ value: T0) {
				        self.value = value
				    }

				    public let value: T0
				}
				""",
				"""
				@Instantiable
				public final class T1: Instantiable, T1Protocol {
				    public init(t6Builder: Instantiator<T6>) {
				        self.t6Builder = t6Builder
				    }

				    @Instantiated let t6Builder: Instantiator<T6>
				}

				public protocol T1Protocol: AnyObject {}

				public final class AnyT1 {
				    public init(_ value: T1) {
				        self.value = value
				    }

				    public let value: T1
				}
				""",
				"""
				@Instantiable
				public final class T4: Instantiable, T4Protocol {
				    public init(t6: T6, t0Builder: Instantiator<T0>) {
				        self.t6 = t6
				        self.t0Builder = t0Builder
				    }

				    @Forwarded let t6: T6
				    @Instantiated let t0Builder: Instantiator<T0>
				}

				public protocol T4Protocol: AnyObject {}
				""",
				"""
				@Instantiable
				public final class T6: Instantiable, T6Protocol {
				    public init(anyT0Builder: ErasedInstantiator<(), AnyT0>, anyT1Builder: ErasedInstantiator<(), AnyT1>) {
				        self.anyT0Builder = anyT0Builder
				        self.anyT1Builder = anyT1Builder
				    }

				    @Instantiated(fulfilledByType: "T0", erasedToConcreteExistential: true) let anyT0Builder: ErasedInstantiator<(), AnyT0>
				    @Instantiated(fulfilledByType: "T1", erasedToConcreteExistential: true) let anyT1Builder: ErasedInstantiator<(), AnyT1>
				}

				public protocol T6Protocol: AnyObject {}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        func __safeDI_lazyT6() -> T6 {
		            let anyT0Builder = ErasedInstantiator<(), AnyT0> {
		                AnyT0(__safeDI_anyT0Builder())
		            }
		            let anyT1Builder = ErasedInstantiator<(), AnyT1> {
		                AnyT1(__safeDI_anyT1Builder())
		            }
		            return T6(anyT0Builder: anyT0Builder, anyT1Builder: anyT1Builder)
		        }
		        func __safeDI_anyT0Builder() -> T0 {
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(t6: $0)
		            }
		            let t6Builder = Instantiator<T6>(__safeDI_lazyT6)
		            return T0(t4Builder: t4Builder, t6Builder: t6Builder, t6: nil)
		        }
		        func __safeDI_t4Builder(t6: T6) -> T4 {
		            let t0Builder = Instantiator<T0>(__safeDI_anyT0Builder)
		            return T4(t6: t6, t0Builder: t0Builder)
		        }
		        func __safeDI_anyT1Builder() -> T1 {
		            let t6Builder = Instantiator<T6>(__safeDI_lazyT6)
		            return T1(t6Builder: t6Builder)
		        }
		        let lazyT6 = LazilyInstantiated<T6>(__safeDI_lazyT6)
		        self.init(lazyT6: lazyT6)
		    }
		}
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
