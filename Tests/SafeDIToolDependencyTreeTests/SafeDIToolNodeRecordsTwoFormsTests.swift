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

/// Types that receive one label only if available in different forms, such as the value and its lazy wrapper: each form is
/// answered on its own, so a reader gets the value its own form asks for, or `nil` where nothing above declares that form.
struct SafeDIToolNodeRecordsTwoFormsTests: ~Copyable {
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

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesValueToItsReader_whenLoopMateReceivesLabelOnlyIfAvailableAsTypeNothingProvides(sendable: Bool) async throws {
		// `A` and `B` form a loop and receive `leaf` only if available: `A` as `LeafP`, which `Mid` and `Root` declare, and `B` as
		// `AbsentP`, which nothing provides. `B` takes `leaf` as `LeafP` to hand it to `A`, and passes itself `nil`.
		let prefix = sendable ? "Sendable" : ""
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			public protocol LeafP: AnyObject, Sendable {}
			""",
			"""
			public protocol AbsentP: AnyObject, Sendable {}
			""",
			"""
			@Instantiable
			public final class A: Instantiable, @unchecked Sendable {
			    public init(b: B, leaf: LeafP?) {
			        self.b = b
			        self.leaf = leaf
			    }

			    @Instantiated public let b: B
			    @Received(onlyIfAvailable: true) public let leaf: LeafP?
			}
			""",
			"""
			@Instantiable(fulfillingAdditionalTypes: [LeafP.self])
			public final class B: LeafP, Instantiable, @unchecked Sendable {
			    public init(aBuilder: \(prefix)Instantiator<A>, leaf: (any AbsentP)?) {
			        self.aBuilder = aBuilder
			        self.leaf = leaf
			    }

			    @Instantiated public let aBuilder: \(prefix)Instantiator<A>
			    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?
			}
			""",
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(mid: Mid, leaf: LeafP) {
			        self.mid = mid
			        self.leaf = leaf
			    }

			    @Instantiated public let mid: Mid
			    @Instantiated public let leaf: LeafP
			}
			""",
			"""
			@Instantiable
			public final class Mid: Instantiable, @unchecked Sendable {
			    public init(a: A, otherBuilder: \(prefix)Instantiator<A>, leaf: LeafP) {
			        self.a = a
			        self.otherBuilder = otherBuilder
			        self.leaf = leaf
			    }

			    @Instantiated public let a: A
			    @Instantiated public let otherBuilder: \(prefix)Instantiator<A>
			    @Instantiated public let leaf: LeafP
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + (sendable ? """
			extension Root {
			    public convenience init() {
			        func __safeDI_leaf(leaf: LeafP?) -> B {
			            let aBuilder = SendableInstantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            return B(aBuilder: aBuilder, leaf: nil)
			        }
			        @Sendable nonisolated func __safeDI_aBuilder(leaf: LeafP?) -> A {
			            let b: B = __safeDI_b(leaf: leaf)
			            return A(b: b, leaf: leaf)
			        }
			        @Sendable nonisolated func __safeDI_b(leaf: LeafP?) -> B {
			            let aBuilder = SendableInstantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            return B(aBuilder: aBuilder, leaf: nil)
			        }
			        func __safeDI_a(leaf: LeafP?) -> A {
			            let b: B = __safeDI_leaf(leaf: leaf)
			            return A(b: b, leaf: leaf)
			        }
			        func __safeDI_mid() -> Mid {
			            let leaf: LeafP = __safeDI_leaf(leaf: nil)
			            let a: A = __safeDI_a(leaf: leaf)
			            let otherBuilder = SendableInstantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            return Mid(a: a, otherBuilder: otherBuilder, leaf: leaf)
			        }
			        let mid: Mid = __safeDI_mid()
			        let leaf: LeafP = __safeDI_leaf(leaf: nil)
			        self.init(mid: mid, leaf: leaf)
			    }
			}
			""" : """
			extension Root {
			    public convenience init() {
			        func __safeDI_leaf(leaf: LeafP?) -> B {
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            return B(aBuilder: aBuilder, leaf: nil)
			        }
			        func __safeDI_aBuilder(leaf: LeafP?) -> A {
			            let b: B = __safeDI_leaf(leaf: leaf)
			            return A(b: b, leaf: leaf)
			        }
			        func __safeDI_mid() -> Mid {
			            let leaf: LeafP = __safeDI_leaf(leaf: nil)
			            let a: A = __safeDI_aBuilder(leaf: leaf)
			            let otherBuilder = Instantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            return Mid(a: a, otherBuilder: otherBuilder, leaf: leaf)
			        }
			        let mid: Mid = __safeDI_mid()
			        let leaf: LeafP = __safeDI_leaf(leaf: nil)
			        self.init(mid: mid, leaf: leaf)
			    }
			}
			"""),
		])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesValueToItsReader_whenLoopMateReceivesLabelAsTypeNothingProvidesAndOrderIsReversed(sendable: Bool) async throws {
		// As above, with each type’s properties and the types themselves in the opposite order.
		let prefix = sendable ? "Sendable" : ""
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			public protocol LeafP: AnyObject, Sendable {}
			""",
			"""
			public protocol AbsentP: AnyObject, Sendable {}
			""",
			"""
			@Instantiable
			public final class A: Instantiable, @unchecked Sendable {
			    public init(leaf: LeafP?, b: B) {
			        self.b = b
			        self.leaf = leaf
			    }

			    @Received(onlyIfAvailable: true) public let leaf: LeafP?
			    @Instantiated public let b: B
			}
			""",
			"""
			@Instantiable(fulfillingAdditionalTypes: [LeafP.self])
			public final class B: LeafP, Instantiable, @unchecked Sendable {
			    public init(leaf: (any AbsentP)?, aBuilder: \(prefix)Instantiator<A>) {
			        self.aBuilder = aBuilder
			        self.leaf = leaf
			    }

			    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?
			    @Instantiated public let aBuilder: \(prefix)Instantiator<A>
			}
			""",
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(leaf: LeafP, mid: Mid) {
			        self.mid = mid
			        self.leaf = leaf
			    }

			    @Instantiated public let leaf: LeafP
			    @Instantiated public let mid: Mid
			}
			""",
			"""
			@Instantiable
			public final class Mid: Instantiable, @unchecked Sendable {
			    public init(leaf: LeafP, otherBuilder: \(prefix)Instantiator<A>, a: A) {
			        self.a = a
			        self.otherBuilder = otherBuilder
			        self.leaf = leaf
			    }

			    @Instantiated public let leaf: LeafP
			    @Instantiated public let otherBuilder: \(prefix)Instantiator<A>
			    @Instantiated public let a: A
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + (sendable ? """
			extension Root {
			    public convenience init() {
			        func __safeDI_leaf(leaf: LeafP?) -> B {
			            let aBuilder = SendableInstantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            return B(leaf: nil, aBuilder: aBuilder)
			        }
			        @Sendable nonisolated func __safeDI_aBuilder(leaf: LeafP?) -> A {
			            let b: B = __safeDI_b(leaf: leaf)
			            return A(leaf: leaf, b: b)
			        }
			        @Sendable nonisolated func __safeDI_b(leaf: LeafP?) -> B {
			            let aBuilder = SendableInstantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            return B(leaf: nil, aBuilder: aBuilder)
			        }
			        let leaf: LeafP = __safeDI_leaf(leaf: nil)
			        func __safeDI_a(leaf: LeafP?) -> A {
			            let b: B = __safeDI_leaf(leaf: leaf)
			            return A(leaf: leaf, b: b)
			        }
			        func __safeDI_mid() -> Mid {
			            let leaf: LeafP = __safeDI_leaf(leaf: nil)
			            let otherBuilder = SendableInstantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            let a: A = __safeDI_a(leaf: leaf)
			            return Mid(leaf: leaf, otherBuilder: otherBuilder, a: a)
			        }
			        let mid: Mid = __safeDI_mid()
			        self.init(leaf: leaf, mid: mid)
			    }
			}
			""" : """
			extension Root {
			    public convenience init() {
			        func __safeDI_leaf(leaf: LeafP?) -> B {
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            return B(leaf: nil, aBuilder: aBuilder)
			        }
			        func __safeDI_aBuilder(leaf: LeafP?) -> A {
			            let b: B = __safeDI_leaf(leaf: leaf)
			            return A(leaf: leaf, b: b)
			        }
			        let leaf: LeafP = __safeDI_leaf(leaf: nil)
			        func __safeDI_mid() -> Mid {
			            let leaf: LeafP = __safeDI_leaf(leaf: nil)
			            let otherBuilder = Instantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            let a: A = __safeDI_aBuilder(leaf: leaf)
			            return Mid(leaf: leaf, otherBuilder: otherBuilder, a: a)
			        }
			        let mid: Mid = __safeDI_mid()
			        self.init(leaf: leaf, mid: mid)
			    }
			}
			"""),
		])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesLazyWrapperToItsReader_whenLoopMateReceivesLabelOnlyIfAvailableAsTypeNothingProvides(sendable: Bool) async throws {
		// `Root` declares `leaf` as a lazy wrapper, which `Reader` receives only if available, and `B` receives `leaf` as `AbsentP`,
		// which nothing provides: the loop’s functions take the wrapper, and `B` gets `nil`.
		let prefix = sendable ? "Sendable" : ""
		let attribute = sendable ? "@Sendable nonisolated " : ""
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			public protocol AbsentP: AnyObject, Sendable {}
			""",
			"""
			@Instantiable
			public final class A: Instantiable, @unchecked Sendable {
			    public init(bBuilder: \(prefix)Instantiator<B>, readerBuilder: \(prefix)Instantiator<Reader>) {
			        self.bBuilder = bBuilder
			        self.readerBuilder = readerBuilder
			    }

			    @Instantiated public let bBuilder: \(prefix)Instantiator<B>
			    @Instantiated public let readerBuilder: \(prefix)Instantiator<Reader>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable, @unchecked Sendable {
			    public init(aBuilder: \(prefix)Instantiator<A>, leaf: (any AbsentP)?) {
			        self.aBuilder = aBuilder
			        self.leaf = leaf
			    }

			    @Instantiated public let aBuilder: \(prefix)Instantiator<A>
			    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?
			}
			""",
			"""
			@Instantiable
			public final class Reader: Instantiable, @unchecked Sendable {
			    public init(leaf: \(prefix)LazilyInstantiated<A>?) {
			        self.leaf = leaf
			    }

			    @Received(onlyIfAvailable: true) public let leaf: \(prefix)LazilyInstantiated<A>?
			}
			""",
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(leaf: \(prefix)LazilyInstantiated<A>, a: \(prefix)LazilyInstantiated<A>, b: \(prefix)LazilyInstantiated<B>) {
			        self.leaf = leaf
			        self.a = a
			        self.b = b
			    }

			    @Instantiated public let leaf: \(prefix)LazilyInstantiated<A>
			    @Instantiated public let a: \(prefix)LazilyInstantiated<A>
			    @Instantiated public let b: \(prefix)LazilyInstantiated<B>
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        \(attribute)func __safeDI_leaf(leaf: \(prefix)LazilyInstantiated<A>?) -> A {
			            let bBuilder = \(prefix)Instantiator<B> {
			                __safeDI_bBuilder(leaf: leaf)
			            }
			            let readerBuilder = \(prefix)Instantiator<Reader> {
			                __safeDI_readerBuilder(leaf: leaf)
			            }
			            return A(bBuilder: bBuilder, readerBuilder: readerBuilder)
			        }
			        \(attribute)func __safeDI_bBuilder(leaf: \(prefix)LazilyInstantiated<A>?) -> B {
			            let aBuilder = \(prefix)Instantiator<A> {
			                __safeDI_leaf(leaf: leaf)
			            }
			            return B(aBuilder: aBuilder, leaf: nil)
			        }
			        \(attribute)func __safeDI_readerBuilder(leaf: \(prefix)LazilyInstantiated<A>?) -> Reader {
			            Reader(leaf: leaf)
			        }
			        let leaf = \(prefix)LazilyInstantiated<A> {
			            __safeDI_leaf(leaf: nil)
			        }
			        let a = \(prefix)LazilyInstantiated<A> {
			            __safeDI_leaf(leaf: leaf)
			        }
			        let b = \(prefix)LazilyInstantiated<B> {
			            __safeDI_bBuilder(leaf: leaf)
			        }
			        self.init(leaf: leaf, a: a, b: b)
			    }
			}
			""",
		])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesBuilderToItsReaderAndNilToReaderOfValue_whenLoopMatesReceiveBoth(sendable: Bool) async throws {
		// `Mid` declares `leaf` as a builder. `Reader` receives the builder only if available, and `Second` the value, which nothing
		// above it declares under that label.
		let prefix = sendable ? "Sendable" : ""
		let attribute = sendable ? "@Sendable nonisolated " : ""
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable
			public final class Leaf: Instantiable, @unchecked Sendable {
			    public init(aBuilder: \(prefix)Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Instantiated public let aBuilder: \(prefix)Instantiator<A>
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable, @unchecked Sendable {
			    public init(bBuilder: \(prefix)Instantiator<B>, reader: Reader) {
			        self.bBuilder = bBuilder
			        self.reader = reader
			    }

			    @Instantiated public let bBuilder: \(prefix)Instantiator<B>
			    @Instantiated public let reader: Reader
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable, @unchecked Sendable {
			    public init(aBuilder: \(prefix)Instantiator<A>, second: Second) {
			        self.aBuilder = aBuilder
			        self.second = second
			    }

			    @Instantiated public let aBuilder: \(prefix)Instantiator<A>
			    @Instantiated public let second: Second
			}
			""",
			"""
			@Instantiable
			public final class Reader: Instantiable, @unchecked Sendable {
			    public init(leaf: \(prefix)Instantiator<Leaf>?) {
			        self.leaf = leaf
			    }

			    @Received(onlyIfAvailable: true) public let leaf: \(prefix)Instantiator<Leaf>?
			}
			""",
			"""
			@Instantiable
			public final class Second: Instantiable, @unchecked Sendable {
			    public init(leaf: Leaf?) {
			        self.leaf = leaf
			    }

			    @Received(onlyIfAvailable: true) public let leaf: Leaf?
			}
			""",
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(midBuilder: \(prefix)Instantiator<Mid>) {
			        self.midBuilder = midBuilder
			    }

			    @Instantiated public let midBuilder: \(prefix)Instantiator<Mid>
			}
			""",
			"""
			@Instantiable
			public final class Mid: Instantiable, @unchecked Sendable {
			    public init(a: A, b: B, leaf: \(prefix)Instantiator<Leaf>) {
			        self.a = a
			        self.b = b
			        self.leaf = leaf
			    }

			    @Instantiated public let a: A
			    @Instantiated public let b: B
			    @Instantiated public let leaf: \(prefix)Instantiator<Leaf>
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        \(attribute)func __safeDI_leaf(leaf: \(prefix)Instantiator<Leaf>?) -> Leaf {
			            let aBuilder = \(prefix)Instantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            return Leaf(aBuilder: aBuilder)
			        }
			        \(attribute)func __safeDI_aBuilder(leaf: \(prefix)Instantiator<Leaf>?) -> A {
			            let bBuilder = \(prefix)Instantiator<B> {
			                __safeDI_bBuilder(leaf: leaf)
			            }
			            let reader = Reader(leaf: leaf)
			            return A(bBuilder: bBuilder, reader: reader)
			        }
			        \(attribute)func __safeDI_bBuilder(leaf: \(prefix)Instantiator<Leaf>?) -> B {
			            let aBuilder = \(prefix)Instantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            let second = Second(leaf: nil)
			            return B(aBuilder: aBuilder, second: second)
			        }
			        \(attribute)func __safeDI_midBuilder() -> Mid {
			            \(attribute)func __safeDI_make_leaf() -> \(prefix)Instantiator<Leaf> {
			                \(prefix)Instantiator<Leaf> {
			                    __safeDI_leaf(leaf: __safeDI_make_leaf())
			                }
			            }
			            let leaf = __safeDI_make_leaf()
			            let a: A = __safeDI_aBuilder(leaf: leaf)
			            let b: B = __safeDI_bBuilder(leaf: leaf)
			            return Mid(a: a, b: b, leaf: leaf)
			        }
			        let midBuilder = \(prefix)Instantiator<Mid>(__safeDI_midBuilder)
			        self.init(midBuilder: midBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesRequiredValueAndNilToReaderOfItsLazyWrapper_whenLoopReceivesBoth() async throws {
		// `Second` requires `leaf` as the value, which each function beneath `Mid` takes, and `A` receives its lazy wrapper only if
		// available, which nothing declares.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable
			public final class Leaf: Instantiable, @unchecked Sendable {
			    public init() {
			    }
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable, @unchecked Sendable {
			    public init(b: LazilyInstantiated<B>, leaf: SendableLazilyInstantiated<Leaf>?) {
			        self.b = b
			        self.leaf = leaf
			    }

			    @Instantiated public let b: LazilyInstantiated<B>
			    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Leaf>?
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable, @unchecked Sendable {
			    public init(aBuilder: Instantiator<A>, secondBuilder: Instantiator<Second>) {
			        self.aBuilder = aBuilder
			        self.secondBuilder = secondBuilder
			    }

			    @Instantiated public let aBuilder: Instantiator<A>
			    @Instantiated public let secondBuilder: Instantiator<Second>
			}
			""",
			"""
			@Instantiable
			public final class Second: Instantiable, @unchecked Sendable {
			    public init(leaf: Leaf) {
			        self.leaf = leaf
			    }

			    @Received public let leaf: Leaf
			}
			""",
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(leaf: Leaf?, midBuilder: Instantiator<Mid>) {
			        self.leaf = leaf
			        self.midBuilder = midBuilder
			    }

			    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?
			    @Instantiated public let midBuilder: Instantiator<Mid>
			}
			""",
			"""
			@Instantiable
			public final class Mid: Instantiable, @unchecked Sendable {
			    public init(leaf: Leaf, aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {
			        self.leaf = leaf
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let leaf: Leaf
			    @Instantiated public let aBuilder: SendableInstantiator<A>
			    @Instantiated public let bBuilder: SendableInstantiator<B>
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let leaf: Leaf? = Leaf()
			        @Sendable nonisolated func __safeDI_aBuilder(leaf: Leaf) -> A {
			            let b = LazilyInstantiated<B> {
			                __safeDI_b(leaf: leaf)
			            }
			            return A(b: b, leaf: nil)
			        }
			        @Sendable nonisolated func __safeDI_b(leaf: Leaf) -> B {
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            let secondBuilder = Instantiator<Second> {
			                __safeDI_secondBuilder(leaf: leaf)
			            }
			            return B(aBuilder: aBuilder, secondBuilder: secondBuilder)
			        }
			        @Sendable nonisolated func __safeDI_secondBuilder(leaf: Leaf) -> Second {
			            Second(leaf: leaf)
			        }
			        func __safeDI_midBuilder() -> Mid {
			            let leaf = Leaf()
			            let aBuilder = SendableInstantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            let bBuilder = SendableInstantiator<B> {
			                __safeDI_b(leaf: leaf)
			            }
			            return Mid(leaf: leaf, aBuilder: aBuilder, bBuilder: bBuilder)
			        }
			        let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
			        self.init(leaf: leaf, midBuilder: midBuilder)
			    }
			}
			""",
		])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesValueToItsReader_whenSiblingReceivesItsLazyWrapperOnlyIfAvailable(sendable: Bool) async throws {
		// `Root` declares `leaf` as the value, which `Second` receives only if available. `Reader` receives the lazy wrapper, which
		// nothing declares, so it gets `nil`, and `Second` still gets the value.
		let prefix = sendable ? "Sendable" : ""
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable
			public final class A: Instantiable, @unchecked Sendable {
			    public init(bBuilder: \(prefix)Instantiator<B>, readerBuilder: \(prefix)Instantiator<Reader>) {
			        self.bBuilder = bBuilder
			        self.readerBuilder = readerBuilder
			    }

			    @Instantiated public let bBuilder: \(prefix)Instantiator<B>
			    @Instantiated public let readerBuilder: \(prefix)Instantiator<Reader>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable, @unchecked Sendable {
			    public init(aBuilder: \(prefix)Instantiator<A>, second: Second) {
			        self.aBuilder = aBuilder
			        self.second = second
			    }

			    @Instantiated public let aBuilder: \(prefix)Instantiator<A>
			    @Instantiated public let second: Second
			}
			""",
			"""
			@Instantiable
			public final class Reader: Instantiable, @unchecked Sendable {
			    public init(leaf: \(prefix)LazilyInstantiated<B>?) {
			        self.leaf = leaf
			    }

			    @Received(onlyIfAvailable: true) public let leaf: \(prefix)LazilyInstantiated<B>?
			}
			""",
			"""
			@Instantiable
			public final class Second: Instantiable, @unchecked Sendable {
			    public init(leaf: B?) {
			        self.leaf = leaf
			    }

			    @Received(onlyIfAvailable: true) public let leaf: B?
			}
			""",
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(leaf: B, midBuilder: \(prefix)Instantiator<Mid>) {
			        self.leaf = leaf
			        self.midBuilder = midBuilder
			    }

			    @Instantiated public let leaf: B
			    @Instantiated public let midBuilder: \(prefix)Instantiator<Mid>
			}
			""",
			"""
			@Instantiable
			public final class Mid: Instantiable, @unchecked Sendable {
			    public init(aBuilder: \(prefix)Instantiator<A>, bBuilder: \(prefix)Instantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let aBuilder: \(prefix)Instantiator<A>
			    @Instantiated public let bBuilder: \(prefix)Instantiator<B>
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + (sendable ? """
			extension Root {
			    public convenience init() {
			        @Sendable nonisolated func __safeDI_aBuilder(leaf: B?) -> A {
			            let bBuilder = SendableInstantiator<B> {
			                __safeDI_bBuilder(leaf: leaf)
			            }
			            let readerBuilder = SendableInstantiator<Reader>(__safeDI_readerBuilder)
			            return A(bBuilder: bBuilder, readerBuilder: readerBuilder)
			        }
			        @Sendable nonisolated func __safeDI_bBuilder(leaf: B?) -> B {
			            let aBuilder = SendableInstantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            let second = Second(leaf: leaf)
			            return B(aBuilder: aBuilder, second: second)
			        }
			        @Sendable nonisolated func __safeDI_readerBuilder() -> Reader {
			            Reader(leaf: nil)
			        }
			        func __safeDI_leaf() -> B {
			            let aBuilder = SendableInstantiator<A> {
			                __safeDI_aBuilder(leaf: nil)
			            }
			            let second = Second(leaf: nil)
			            return B(aBuilder: aBuilder, second: second)
			        }
			        let leaf: B = __safeDI_leaf()
			        @Sendable nonisolated func __safeDI_midBuilder() -> Mid {
			            let aBuilder = SendableInstantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            let bBuilder = SendableInstantiator<B> {
			                __safeDI_bBuilder(leaf: leaf)
			            }
			            return Mid(aBuilder: aBuilder, bBuilder: bBuilder)
			        }
			        let midBuilder = SendableInstantiator<Mid>(__safeDI_midBuilder)
			        self.init(leaf: leaf, midBuilder: midBuilder)
			    }
			}
			""" : """
			extension Root {
			    public convenience init() {
			        func __safeDI_leaf(leaf: B?) -> B {
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            let second = Second(leaf: leaf)
			            return B(aBuilder: aBuilder, second: second)
			        }
			        func __safeDI_aBuilder(leaf: B?) -> A {
			            let bBuilder = Instantiator<B> {
			                __safeDI_leaf(leaf: leaf)
			            }
			            let readerBuilder = Instantiator<Reader>(__safeDI_readerBuilder)
			            return A(bBuilder: bBuilder, readerBuilder: readerBuilder)
			        }
			        func __safeDI_readerBuilder() -> Reader {
			            Reader(leaf: nil)
			        }
			        let leaf: B = __safeDI_leaf(leaf: nil)
			        func __safeDI_midBuilder() -> Mid {
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            let bBuilder = Instantiator<B> {
			                __safeDI_leaf(leaf: leaf)
			            }
			            return Mid(aBuilder: aBuilder, bBuilder: bBuilder)
			        }
			        let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
			        self.init(leaf: leaf, midBuilder: midBuilder)
			    }
			}
			"""),
		])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsRenameToErasedBuilder_whenLoopMateReceivesSourceLabelOnlyIfAvailableAsPlainBuilder(sendable: Bool) async throws {
		// `C` renames `anyBBuilder` as `A` declares it, erased, and `Second` receives the label as a builder of `B`, which nothing declares.
		let prefix = sendable ? "Sendable" : ""
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			public final class AnyB: Sendable {
			    public init(_ value: B) { self.value = value }
			    public let value: B
			}
			""",
			"""
			public final class AnyC: Sendable {
			    public init(_ value: C) { self.value = value }
			    public let value: C
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable, @unchecked Sendable {
			    public init(anyBBuilder: \(prefix)ErasedInstantiator<(), AnyB>) {
			        self.anyBBuilder = anyBBuilder
			    }

			    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: \(prefix)ErasedInstantiator<(), AnyB>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable, @unchecked Sendable {
			    public init(anyCBuilder: \(prefix)ErasedInstantiator<(), AnyC>, secondBuilder: \(prefix)Instantiator<Second>) {
			        self.anyCBuilder = anyCBuilder
			        self.secondBuilder = secondBuilder
			    }

			    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: \(prefix)ErasedInstantiator<(), AnyC>
			    @Instantiated public let secondBuilder: \(prefix)Instantiator<Second>
			}
			""",
			"""
			@Instantiable
			public final class C: Instantiable, @unchecked Sendable {
			    public init(aBuilder: \(prefix)Instantiator<A>, renamed: \(prefix)ErasedInstantiator<(), AnyB>?) {
			        self.aBuilder = aBuilder
			        self.renamed = renamed
			    }

			    @Instantiated public let aBuilder: \(prefix)Instantiator<A>
			    @Received(fulfilledByDependencyNamed: "anyBBuilder", ofType: (\(prefix)ErasedInstantiator<(), AnyB>).self, onlyIfAvailable: true) public let renamed: \(prefix)ErasedInstantiator<(), AnyB>?
			}
			""",
			"""
			@Instantiable
			public final class Second: Instantiable, @unchecked Sendable {
			    public init(anyBBuilder: \(prefix)Instantiator<B>?) {
			        self.anyBBuilder = anyBBuilder
			    }

			    @Received(onlyIfAvailable: true) public let anyBBuilder: \(prefix)Instantiator<B>?
			}
			""",
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(mid: Mid) {
			        self.mid = mid
			    }

			    @Instantiated public let mid: Mid
			}
			""",
			"""
			@Instantiable
			public final class Mid: Instantiable, @unchecked Sendable {
			    public init(aBuilder: \(prefix)Instantiator<A>, other: A) {
			        self.aBuilder = aBuilder
			        self.other = other
			    }

			    @Instantiated public let aBuilder: \(prefix)Instantiator<A>
			    @Instantiated public let other: A
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + (sendable ? """
			extension Root {
			    public convenience init() {
			        @Sendable nonisolated func __safeDI_aBuilder() -> A {
			            @Sendable nonisolated func __safeDI_make_anyBBuilder() -> SendableErasedInstantiator<(), AnyB> {
			                SendableErasedInstantiator<(), AnyB> {
			                    AnyB(__safeDI_anyBBuilder(anyBBuilder: __safeDI_make_anyBBuilder()))
			                }
			            }
			            let anyBBuilder = __safeDI_make_anyBBuilder()
			            return A(anyBBuilder: anyBBuilder)
			        }
			        @Sendable nonisolated func __safeDI_anyBBuilder(anyBBuilder: SendableErasedInstantiator<(), AnyB>?) -> B {
			            let anyCBuilder = SendableErasedInstantiator<(), AnyC> {
			                AnyC(__safeDI_anyCBuilder(anyBBuilder: anyBBuilder))
			            }
			            let secondBuilder = SendableInstantiator<Second>(__safeDI_secondBuilder)
			            return B(anyCBuilder: anyCBuilder, secondBuilder: secondBuilder)
			        }
			        @Sendable nonisolated func __safeDI_anyCBuilder(anyBBuilder: SendableErasedInstantiator<(), AnyB>?) -> C {
			            let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
			            let renamed: SendableErasedInstantiator<(), AnyB>? = anyBBuilder // Declared as C.renamed
			            return C(aBuilder: aBuilder, renamed: renamed)
			        }
			        @Sendable nonisolated func __safeDI_secondBuilder() -> Second {
			            Second(anyBBuilder: nil)
			        }
			        func __safeDI_other() -> A {
			            @Sendable nonisolated func __safeDI_make_anyBBuilder_() -> SendableErasedInstantiator<(), AnyB> {
			                SendableErasedInstantiator<(), AnyB> {
			                    AnyB(__safeDI_anyBBuilder(anyBBuilder: __safeDI_make_anyBBuilder_()))
			                }
			            }
			            let anyBBuilder = __safeDI_make_anyBBuilder_()
			            return A(anyBBuilder: anyBBuilder)
			        }
			        func __safeDI_mid() -> Mid {
			            let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
			            let other: A = __safeDI_other()
			            return Mid(aBuilder: aBuilder, other: other)
			        }
			        let mid: Mid = __safeDI_mid()
			        self.init(mid: mid)
			    }
			}
			""" : """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder() -> A {
			            func __safeDI_make_anyBBuilder() -> ErasedInstantiator<(), AnyB> {
			                ErasedInstantiator<(), AnyB> {
			                    AnyB(__safeDI_anyBBuilder(anyBBuilder: __safeDI_make_anyBBuilder()))
			                }
			            }
			            let anyBBuilder = __safeDI_make_anyBBuilder()
			            return A(anyBBuilder: anyBBuilder)
			        }
			        func __safeDI_anyBBuilder(anyBBuilder: ErasedInstantiator<(), AnyB>?) -> B {
			            let anyCBuilder = ErasedInstantiator<(), AnyC> {
			                AnyC(__safeDI_anyCBuilder(anyBBuilder: anyBBuilder))
			            }
			            let secondBuilder = Instantiator<Second>(__safeDI_secondBuilder)
			            return B(anyCBuilder: anyCBuilder, secondBuilder: secondBuilder)
			        }
			        func __safeDI_anyCBuilder(anyBBuilder: ErasedInstantiator<(), AnyB>?) -> C {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            let renamed: ErasedInstantiator<(), AnyB>? = anyBBuilder // Declared as C.renamed
			            return C(aBuilder: aBuilder, renamed: renamed)
			        }
			        func __safeDI_secondBuilder() -> Second {
			            Second(anyBBuilder: nil)
			        }
			        func __safeDI_mid() -> Mid {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            let other: A = __safeDI_aBuilder()
			            return Mid(aBuilder: aBuilder, other: other)
			        }
			        let mid: Mid = __safeDI_mid()
			        self.init(mid: mid)
			    }
			}
			"""),
		])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsRenameThroughProtocol_whenLoopReceivesSourceLabelOnlyIfAvailableAsBuilder(sendable: Bool) async throws {
		// `Reader` renames the `leaf` that `Mid` declares as `LeafP`. `A` receives `leaf` as a builder of `Leaf`, which nothing
		// declares: `Mid` declares the value, and so does `B`.
		let prefix = sendable ? "Sendable" : ""
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			public protocol LeafP: AnyObject, Sendable {}
			""",
			"""
			@Instantiable(fulfillingAdditionalTypes: [LeafP.self])
			public final class Leaf: LeafP, Instantiable, @unchecked Sendable {
			    public init(aBuilder: \(prefix)Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Instantiated public let aBuilder: \(prefix)Instantiator<A>
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable, @unchecked Sendable {
			    public init(leaf: \(prefix)Instantiator<Leaf>?, b: B) {
			        self.b = b
			        self.leaf = leaf
			    }

			    @Received(onlyIfAvailable: true) public let leaf: \(prefix)Instantiator<Leaf>?
			    @Instantiated public let b: B
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable, @unchecked Sendable {
			    public init(leaf: Leaf, aBuilder: \(prefix)Instantiator<A>) {
			        self.aBuilder = aBuilder
			        self.leaf = leaf
			    }

			    @Instantiated public let leaf: Leaf
			    @Instantiated public let aBuilder: \(prefix)Instantiator<A>
			}
			""",
			"""
			@Instantiable
			public final class Reader: Instantiable, @unchecked Sendable {
			    public init(renamed: LeafP?) {
			        self.renamed = renamed
			    }

			    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafP.self, onlyIfAvailable: true) public let renamed: LeafP?
			}
			""",
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(mid: Mid) {
			        self.mid = mid
			    }

			    @Instantiated public let mid: Mid
			}
			""",
			"""
			@Instantiable
			public final class Mid: Instantiable, @unchecked Sendable {
			    public init(reader: Reader, leaf: LeafP, bBuilder: \(prefix)Instantiator<B>, aBuilder: \(prefix)Instantiator<A>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			        self.leaf = leaf
			        self.reader = reader
			    }

			    @Instantiated public let reader: Reader
			    @Instantiated public let leaf: LeafP
			    @Instantiated public let bBuilder: \(prefix)Instantiator<B>
			    @Instantiated public let aBuilder: \(prefix)Instantiator<A>
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + (sendable ? """
			extension Root {
			    public convenience init() {
			        func __safeDI_leaf() -> Leaf {
			            let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
			            return Leaf(aBuilder: aBuilder)
			        }
			        @Sendable nonisolated func __safeDI_aBuilder() -> A {
			            let b: B = __safeDI_b()
			            return A(leaf: nil, b: b)
			        }
			        @Sendable nonisolated func __safeDI_b() -> B {
			            let leaf: Leaf = __safeDI_leaf_()
			            let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
			            return B(leaf: leaf, aBuilder: aBuilder)
			        }
			        @Sendable nonisolated func __safeDI_leaf_() -> Leaf {
			            let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
			            return Leaf(aBuilder: aBuilder)
			        }
			        func __safeDI_reader(leaf: LeafP?) -> Reader {
			            let renamed: LeafP? = leaf // Declared as Reader.renamed
			            return Reader(renamed: renamed)
			        }
			        func __safeDI_mid() -> Mid {
			            let leaf: LeafP = __safeDI_leaf()
			            let reader: Reader = __safeDI_reader(leaf: leaf)
			            let bBuilder = SendableInstantiator<B>(__safeDI_b)
			            let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
			            return Mid(reader: reader, leaf: leaf, bBuilder: bBuilder, aBuilder: aBuilder)
			        }
			        let mid: Mid = __safeDI_mid()
			        self.init(mid: mid)
			    }
			}
			""" : """
			extension Root {
			    public convenience init() {
			        func __safeDI_leaf() -> Leaf {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return Leaf(aBuilder: aBuilder)
			        }
			        func __safeDI_aBuilder() -> A {
			            let b: B = __safeDI_b()
			            return A(leaf: nil, b: b)
			        }
			        func __safeDI_b() -> B {
			            let leaf: Leaf = __safeDI_leaf()
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return B(leaf: leaf, aBuilder: aBuilder)
			        }
			        func __safeDI_reader(leaf: LeafP?) -> Reader {
			            let renamed: LeafP? = leaf // Declared as Reader.renamed
			            return Reader(renamed: renamed)
			        }
			        func __safeDI_mid() -> Mid {
			            let leaf: LeafP = __safeDI_leaf()
			            let reader: Reader = __safeDI_reader(leaf: leaf)
			            let bBuilder = Instantiator<B>(__safeDI_b)
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return Mid(reader: reader, leaf: leaf, bBuilder: bBuilder, aBuilder: aBuilder)
			        }
			        let mid: Mid = __safeDI_mid()
			        self.init(mid: mid)
			    }
			}
			"""),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilBeneathSeamFills_whenSeamHandsValueAndReaderReceivesBuilderOnlyIfAvailable() async throws {
		// The seam `Mid` hands its fills `leaf` as the value only if available, and `Reader`, beneath each fill, receives a builder of
		// it, which nothing declares: no function beneath a fill takes `leaf`, and `Reader` gets `nil`.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Library", packageName: "App", swiftFileContent: [
					"""
					@Instantiable
					public final class Leaf: Instantiable, @unchecked Sendable {
					    public init() {
					    }
					}
					""",
					"""
					public protocol AP: AnyObject, Sendable {}
					""",
					"""
					public protocol BP: AnyObject, Sendable {}
					""",
					"""
					@Instantiable(generateDependencyTree: true)
					public final class Mid: Instantiable, @unchecked Sendable {
					    public init(a: LazilyInstantiated<any AP>, b: LazilyInstantiated<any BP>, leaf: Leaf?) {
					        self.a = a
					        self.b = b
					        self.leaf = leaf
					    }

					    @Instantiated public let a: LazilyInstantiated<any AP>
					    @Instantiated public let b: LazilyInstantiated<any BP>
					    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?
					}
					""",
				]),
				ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
					"""
					import Library

					public final class AnyB: Sendable {
					    public init(_ value: B) { self.value = value }
					    public let value: B
					}
					""",
					"""
					import Library

					public final class AnyC: Sendable {
					    public init(_ value: C) { self.value = value }
					    public let value: C
					}
					""",
					"""
					import Library

					@Instantiable(fulfillingAdditionalTypes: [AP.self])
					public final class A: AP, Instantiable, @unchecked Sendable {
					    public init(anyBBuilder: ErasedInstantiator<(), AnyB>) {
					        self.anyBBuilder = anyBBuilder
					    }

					    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>
					}
					""",
					"""
					import Library

					@Instantiable(fulfillingAdditionalTypes: [BP.self])
					public final class B: BP, Instantiable, @unchecked Sendable {
					    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, aBuilder: Instantiator<A>, reader: Reader) {
					        self.anyCBuilder = anyCBuilder
					        self.aBuilder = aBuilder
					        self.reader = reader
					    }

					    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>
					    @Instantiated public let aBuilder: Instantiator<A>
					    @Instantiated public let reader: Reader
					}
					""",
					"""
					import Library

					@Instantiable
					public final class C: Instantiable, @unchecked Sendable {
					    public init(aBuilder: Instantiator<A>) {
					        self.aBuilder = aBuilder
					    }

					    @Instantiated public let aBuilder: Instantiator<A>
					}
					""",
					"""
					import Library

					@Instantiable
					public final class Reader: Instantiable, @unchecked Sendable {
					    public init(leaf: Instantiator<Leaf>?) {
					        self.leaf = leaf
					    }

					    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Leaf>?
					}
					""",
					"""
					import Library

					@Instantiable(isRoot: true)
					public final class Root: Instantiable, @unchecked Sendable {
					    public init(mid: Mid) {
					        self.mid = mid
					    }

					    @Instantiated public let mid: Mid
					}
					""",
				], dependencies: ["Library"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles == [
			"App.swift": generatedFileHeader + """
			#if canImport(Library)
			import Library
			#endif

			extension Root {
			    public convenience init() {
			        func __safeDI_mid() -> Mid {
			            _ = Mid.__safeDI_Mid_6766373E8329BFD7.self // If this line does not compile, compile the code SafeDI generates for module Library into Library: under Bazel, add Library’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            func __safeDI_apBuilder_Mid_a(_ scope_leaf: Leaf?) -> any AP {
			                func __safeDI_a() -> A {
			                    let anyBBuilder = ErasedInstantiator<(), AnyB> {
			                        AnyB(__safeDI_anyBBuilder())
			                    }
			                    return A(anyBBuilder: anyBBuilder)
			                }
			                func __safeDI_anyBBuilder() -> B {
			                    let anyCBuilder = ErasedInstantiator<(), AnyC> {
			                        AnyC(__safeDI_anyCBuilder())
			                    }
			                    let aBuilder = Instantiator<A>(__safeDI_a)
			                    let reader = Reader(leaf: nil)
			                    return B(anyCBuilder: anyCBuilder, aBuilder: aBuilder, reader: reader)
			                }
			                func __safeDI_anyCBuilder() -> C {
			                    let aBuilder = Instantiator<A>(__safeDI_a)
			                    return C(aBuilder: aBuilder)
			                }
			                return __safeDI_a()
			            }
			            func __safeDI_bpBuilder_Mid_b(_ scope_leaf: Leaf?, _ scope_a: LazilyInstantiated<any AP>) -> any BP {
			                func __safeDI_b() -> B {
			                    let anyCBuilder = ErasedInstantiator<(), AnyC> {
			                        AnyC(__safeDI_anyCBuilder())
			                    }
			                    let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			                    let reader = Reader(leaf: nil)
			                    return B(anyCBuilder: anyCBuilder, aBuilder: aBuilder, reader: reader)
			                }
			                func __safeDI_anyCBuilder() -> C {
			                    let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			                    return C(aBuilder: aBuilder)
			                }
			                func __safeDI_aBuilder() -> A {
			                    let anyBBuilder = ErasedInstantiator<(), AnyB> {
			                        AnyB(__safeDI_b())
			                    }
			                    return A(anyBBuilder: anyBBuilder)
			                }
			                return __safeDI_b()
			            }
			            func __safeDI_apBuilder_Mid() -> Mid.__safeDI_APCarrier<any AP> {
			                .init(a: { scope_leaf in __safeDI_apBuilder_Mid_a(scope_leaf) })
			            }
			            func __safeDI_bpBuilder_Mid() -> Mid.__safeDI_BPCarrier<any BP> {
			                .init(b: { scope_leaf, scope_a in __safeDI_bpBuilder_Mid_b(scope_leaf, scope_a) })
			            }
			            return Mid(__safeDI_apBuilder: __safeDI_apBuilder_Mid(), __safeDI_bpBuilder: __safeDI_bpBuilder_Mid())
			        }
			        let mid: Mid = __safeDI_mid()
			        self.init(mid: mid)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilBeneathSeamFills_whenSeamHandsValueAndReaderReceivesBuilderOnlyIfAvailableInSendableLoop() async throws {
		// As above, with the loop closed by `Sendable` builders.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Library", packageName: "App", swiftFileContent: [
					"""
					@Instantiable
					public final class Leaf: Instantiable, @unchecked Sendable {
					    public init() {
					    }
					}
					""",
					"""
					public protocol AP: AnyObject, Sendable {}
					""",
					"""
					public protocol BP: AnyObject, Sendable {}
					""",
					"""
					@Instantiable(generateDependencyTree: true)
					public final class Mid: Instantiable, @unchecked Sendable {
					    public init(a: LazilyInstantiated<any AP>, b: LazilyInstantiated<any BP>, leaf: Leaf?) {
					        self.a = a
					        self.b = b
					        self.leaf = leaf
					    }

					    @Instantiated public let a: LazilyInstantiated<any AP>
					    @Instantiated public let b: LazilyInstantiated<any BP>
					    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?
					}
					""",
				]),
				ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
					"""
					import Library

					public final class AnyB: Sendable {
					    public init(_ value: B) { self.value = value }
					    public let value: B
					}
					""",
					"""
					import Library

					public final class AnyC: Sendable {
					    public init(_ value: C) { self.value = value }
					    public let value: C
					}
					""",
					"""
					import Library

					@Instantiable(fulfillingAdditionalTypes: [AP.self])
					public final class A: AP, Instantiable, @unchecked Sendable {
					    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>) {
					        self.anyBBuilder = anyBBuilder
					    }

					    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>
					}
					""",
					"""
					import Library

					@Instantiable(fulfillingAdditionalTypes: [BP.self])
					public final class B: BP, Instantiable, @unchecked Sendable {
					    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>, aBuilder: SendableInstantiator<A>, reader: Reader) {
					        self.anyCBuilder = anyCBuilder
					        self.aBuilder = aBuilder
					        self.reader = reader
					    }

					    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>
					    @Instantiated public let aBuilder: SendableInstantiator<A>
					    @Instantiated public let reader: Reader
					}
					""",
					"""
					import Library

					@Instantiable
					public final class C: Instantiable, @unchecked Sendable {
					    public init(aBuilder: SendableInstantiator<A>) {
					        self.aBuilder = aBuilder
					    }

					    @Instantiated public let aBuilder: SendableInstantiator<A>
					}
					""",
					"""
					import Library

					@Instantiable
					public final class Reader: Instantiable, @unchecked Sendable {
					    public init(leaf: Instantiator<Leaf>?) {
					        self.leaf = leaf
					    }

					    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Leaf>?
					}
					""",
					"""
					import Library

					@Instantiable(isRoot: true)
					public final class Root: Instantiable, @unchecked Sendable {
					    public init(mid: Mid) {
					        self.mid = mid
					    }

					    @Instantiated public let mid: Mid
					}
					""",
				], dependencies: ["Library"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles == [
			"App.swift": generatedFileHeader + """
			#if canImport(Library)
			import Library
			#endif

			extension Root {
			    public convenience init() {
			        func __safeDI_mid() -> Mid {
			            _ = Mid.__safeDI_Mid_6766373E8329BFD7.self // If this line does not compile, compile the code SafeDI generates for module Library into Library: under Bazel, add Library’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            func __safeDI_apBuilder_Mid_a(_ scope_leaf: Leaf?) -> any AP {
			                func __safeDI_a() -> A {
			                    @Sendable nonisolated func __safeDI_anyBBuilder() -> B {
			                        let anyCBuilder = SendableErasedInstantiator<(), AnyC> {
			                            AnyC(__safeDI_anyCBuilder())
			                        }
			                        let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
			                        let reader = Reader(leaf: nil)
			                        return B(anyCBuilder: anyCBuilder, aBuilder: aBuilder, reader: reader)
			                    }
			                    @Sendable nonisolated func __safeDI_anyCBuilder() -> C {
			                        let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
			                        return C(aBuilder: aBuilder)
			                    }
			                    @Sendable nonisolated func __safeDI_aBuilder() -> A {
			                        let anyBBuilder = SendableErasedInstantiator<(), AnyB> {
			                            AnyB(__safeDI_anyBBuilder())
			                        }
			                        return A(anyBBuilder: anyBBuilder)
			                    }
			                    let anyBBuilder = SendableErasedInstantiator<(), AnyB> {
			                        AnyB(__safeDI_anyBBuilder())
			                    }
			                    return A(anyBBuilder: anyBBuilder)
			                }
			                return __safeDI_a()
			            }
			            func __safeDI_bpBuilder_Mid_b(_ scope_leaf: Leaf?, _ scope_a: LazilyInstantiated<any AP>) -> any BP {
			                func __safeDI_b() -> B {
			                    @Sendable nonisolated func __safeDI_anyCBuilder() -> C {
			                        let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
			                        return C(aBuilder: aBuilder)
			                    }
			                    @Sendable nonisolated func __safeDI_aBuilder() -> A {
			                        let anyBBuilder = SendableErasedInstantiator<(), AnyB> {
			                            AnyB(__safeDI_anyBBuilder())
			                        }
			                        return A(anyBBuilder: anyBBuilder)
			                    }
			                    @Sendable nonisolated func __safeDI_anyBBuilder() -> B {
			                        let anyCBuilder = SendableErasedInstantiator<(), AnyC> {
			                            AnyC(__safeDI_anyCBuilder())
			                        }
			                        let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
			                        let reader = Reader(leaf: nil)
			                        return B(anyCBuilder: anyCBuilder, aBuilder: aBuilder, reader: reader)
			                    }
			                    let anyCBuilder = SendableErasedInstantiator<(), AnyC> {
			                        AnyC(__safeDI_anyCBuilder())
			                    }
			                    let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
			                    let reader = Reader(leaf: nil)
			                    return B(anyCBuilder: anyCBuilder, aBuilder: aBuilder, reader: reader)
			                }
			                return __safeDI_b()
			            }
			            func __safeDI_apBuilder_Mid() -> Mid.__safeDI_APCarrier<any AP> {
			                .init(a: { scope_leaf in __safeDI_apBuilder_Mid_a(scope_leaf) })
			            }
			            func __safeDI_bpBuilder_Mid() -> Mid.__safeDI_BPCarrier<any BP> {
			                .init(b: { scope_leaf, scope_a in __safeDI_bpBuilder_Mid_b(scope_leaf, scope_a) })
			            }
			            return Mid(__safeDI_apBuilder: __safeDI_apBuilder_Mid(), __safeDI_bpBuilder: __safeDI_bpBuilder_Mid())
			        }
			        let mid: Mid = __safeDI_mid()
			        self.init(mid: mid)
			    }
			}
			""",
		])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsRenameToValue_whenLoopMateReceivesItsSourceLabelOnlyIfAvailableAsLazyWrapper(sendable: Bool) async throws {
		// `C` renames the `leaf` that `Root` declares as `LeafP`, and `Second` receives `leaf` as a lazy wrapper of `A`, which nothing
		// declares: the loop’s functions take the value for the rename, and `Second` gets `nil`.
		let prefix = sendable ? "Sendable" : ""
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			public protocol LeafP: AnyObject, Sendable {}
			""",
			"""
			public final class AnyB: Sendable {
			    public init(_ value: B) { self.value = value }
			    public let value: B
			}
			""",
			"""
			public final class AnyC: Sendable {
			    public init(_ value: C) { self.value = value }
			    public let value: C
			}
			""",
			"""
			@Instantiable(fulfillingAdditionalTypes: [LeafP.self])
			public final class A: LeafP, Instantiable, @unchecked Sendable {
			    public init(anyBBuilder: \(prefix)ErasedInstantiator<(), AnyB>) {
			        self.anyBBuilder = anyBBuilder
			    }

			    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: \(prefix)ErasedInstantiator<(), AnyB>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable, @unchecked Sendable {
			    public init(anyCBuilder: \(prefix)ErasedInstantiator<(), AnyC>, second: Second) {
			        self.anyCBuilder = anyCBuilder
			        self.second = second
			    }

			    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: \(prefix)ErasedInstantiator<(), AnyC>
			    @Instantiated public let second: Second
			}
			""",
			"""
			@Instantiable
			public final class C: Instantiable, @unchecked Sendable {
			    public init(a: A, renamed: LeafP?) {
			        self.a = a
			        self.renamed = renamed
			    }

			    @Instantiated public let a: A
			    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafP.self, onlyIfAvailable: true) public let renamed: LeafP?
			}
			""",
			"""
			@Instantiable
			public final class Second: Instantiable, @unchecked Sendable {
			    public init(leaf: \(prefix)LazilyInstantiated<A>?) {
			        self.leaf = leaf
			    }

			    @Received(onlyIfAvailable: true) public let leaf: \(prefix)LazilyInstantiated<A>?
			}
			""",
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(a: \(prefix)LazilyInstantiated<A>, leaf: LeafP) {
			        self.a = a
			        self.leaf = leaf
			    }

			    @Instantiated public let a: \(prefix)LazilyInstantiated<A>
			    @Instantiated public let leaf: LeafP
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + (sendable ? """
			extension Root {
			    public convenience init() {
			        @Sendable nonisolated func __safeDI_anyBBuilder(leaf: LeafP?) -> B {
			            let anyCBuilder = SendableErasedInstantiator<(), AnyC> {
			                AnyC(__safeDI_anyCBuilder(leaf: leaf))
			            }
			            let second = Second(leaf: nil)
			            return B(anyCBuilder: anyCBuilder, second: second)
			        }
			        @Sendable nonisolated func __safeDI_anyCBuilder(leaf: LeafP?) -> C {
			            let a: A = __safeDI_a(leaf: leaf)
			            let renamed: LeafP? = leaf // Declared as C.renamed
			            return C(a: a, renamed: renamed)
			        }
			        @Sendable nonisolated func __safeDI_a(leaf: LeafP?) -> A {
			            let anyBBuilder = SendableErasedInstantiator<(), AnyB> {
			                AnyB(__safeDI_anyBBuilder(leaf: leaf))
			            }
			            return A(anyBBuilder: anyBBuilder)
			        }
			        func __safeDI_leaf() -> A {
			            let anyBBuilder = SendableErasedInstantiator<(), AnyB> {
			                AnyB(__safeDI_anyBBuilder(leaf: nil))
			            }
			            return A(anyBBuilder: anyBBuilder)
			        }
			        let leaf: LeafP = __safeDI_leaf()
			        let a = SendableLazilyInstantiated<A> {
			            __safeDI_a(leaf: leaf)
			        }
			        self.init(a: a, leaf: leaf)
			    }
			}
			""" : """
			extension Root {
			    public convenience init() {
			        func __safeDI_leaf(leaf: LeafP?) -> A {
			            let anyBBuilder = ErasedInstantiator<(), AnyB> {
			                AnyB(__safeDI_anyBBuilder(leaf: leaf))
			            }
			            return A(anyBBuilder: anyBBuilder)
			        }
			        func __safeDI_anyBBuilder(leaf: LeafP?) -> B {
			            let anyCBuilder = ErasedInstantiator<(), AnyC> {
			                AnyC(__safeDI_anyCBuilder(leaf: leaf))
			            }
			            let second = Second(leaf: nil)
			            return B(anyCBuilder: anyCBuilder, second: second)
			        }
			        func __safeDI_anyCBuilder(leaf: LeafP?) -> C {
			            let a: A = __safeDI_leaf(leaf: leaf)
			            let renamed: LeafP? = leaf // Declared as C.renamed
			            return C(a: a, renamed: renamed)
			        }
			        let leaf: LeafP = __safeDI_leaf(leaf: nil)
			        let a = LazilyInstantiated<A> {
			            __safeDI_leaf(leaf: leaf)
			        }
			        self.init(a: a, leaf: leaf)
			    }
			}
			"""),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNestedValueAndNilToReaderOfItsLazyWrapper_whenLoopReceivesBoth() async throws {
		// The shape of `generate_passesRequiredValueAndNilToReaderOfItsLazyWrapper_whenLoopReceivesBoth`, with the label’s type nested
		// in another type.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			public enum Outer {
			    @Instantiable
			    public final class Leaf: Instantiable, @unchecked Sendable {
			        public init() {
			        }
			    }
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable, @unchecked Sendable {
			    public init(b: LazilyInstantiated<B>, leaf: SendableLazilyInstantiated<Outer.Leaf>?) {
			        self.b = b
			        self.leaf = leaf
			    }

			    @Instantiated public let b: LazilyInstantiated<B>
			    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Outer.Leaf>?
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable, @unchecked Sendable {
			    public init(aBuilder: Instantiator<A>, secondBuilder: Instantiator<Second>) {
			        self.aBuilder = aBuilder
			        self.secondBuilder = secondBuilder
			    }

			    @Instantiated public let aBuilder: Instantiator<A>
			    @Instantiated public let secondBuilder: Instantiator<Second>
			}
			""",
			"""
			@Instantiable
			public final class Second: Instantiable, @unchecked Sendable {
			    public init(leaf: Outer.Leaf) {
			        self.leaf = leaf
			    }

			    @Received public let leaf: Outer.Leaf
			}
			""",
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(leaf: Outer.Leaf?, midBuilder: Instantiator<Mid>) {
			        self.leaf = leaf
			        self.midBuilder = midBuilder
			    }

			    @Instantiated(onlyIfAvailable: true) public let leaf: Outer.Leaf?
			    @Instantiated public let midBuilder: Instantiator<Mid>
			}
			""",
			"""
			@Instantiable
			public final class Mid: Instantiable, @unchecked Sendable {
			    public init(leaf: Outer.Leaf, aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {
			        self.leaf = leaf
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let leaf: Outer.Leaf
			    @Instantiated public let aBuilder: SendableInstantiator<A>
			    @Instantiated public let bBuilder: SendableInstantiator<B>
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let leaf: Outer.Leaf? = Outer.Leaf()
			        @Sendable nonisolated func __safeDI_aBuilder(leaf: Outer.Leaf) -> A {
			            let b = LazilyInstantiated<B> {
			                __safeDI_b(leaf: leaf)
			            }
			            return A(b: b, leaf: nil)
			        }
			        @Sendable nonisolated func __safeDI_b(leaf: Outer.Leaf) -> B {
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            let secondBuilder = Instantiator<Second> {
			                __safeDI_secondBuilder(leaf: leaf)
			            }
			            return B(aBuilder: aBuilder, secondBuilder: secondBuilder)
			        }
			        @Sendable nonisolated func __safeDI_secondBuilder(leaf: Outer.Leaf) -> Second {
			            Second(leaf: leaf)
			        }
			        func __safeDI_midBuilder() -> Mid {
			            let leaf = Outer.Leaf()
			            let aBuilder = SendableInstantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            let bBuilder = SendableInstantiator<B> {
			                __safeDI_b(leaf: leaf)
			            }
			            return Mid(leaf: leaf, aBuilder: aBuilder, bBuilder: bBuilder)
			        }
			        let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
			        self.init(leaf: leaf, midBuilder: midBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesGenericValueAndNilToReaderOfItsLazyWrapper_whenLoopReceivesBoth() async throws {
		// The same shape, with the label’s type a generic one, instantiated through an extension.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			public final class Box<Value: Sendable>: @unchecked Sendable {
			    public init(value: Value) {
			        self.value = value
			    }
			    public let value: Value
			}

			@Instantiable
			extension Box: Instantiable {
			    public static func instantiate() -> Box<Int> {
			        Box<Int>(value: 1)
			    }
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable, @unchecked Sendable {
			    public init(b: LazilyInstantiated<B>, leaf: SendableLazilyInstantiated<Box<Int>>?) {
			        self.b = b
			        self.leaf = leaf
			    }

			    @Instantiated public let b: LazilyInstantiated<B>
			    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Box<Int>>?
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable, @unchecked Sendable {
			    public init(aBuilder: Instantiator<A>, secondBuilder: Instantiator<Second>) {
			        self.aBuilder = aBuilder
			        self.secondBuilder = secondBuilder
			    }

			    @Instantiated public let aBuilder: Instantiator<A>
			    @Instantiated public let secondBuilder: Instantiator<Second>
			}
			""",
			"""
			@Instantiable
			public final class Second: Instantiable, @unchecked Sendable {
			    public init(leaf: Box<Int>) {
			        self.leaf = leaf
			    }

			    @Received public let leaf: Box<Int>
			}
			""",
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(leaf: Box<Int>?, midBuilder: Instantiator<Mid>) {
			        self.leaf = leaf
			        self.midBuilder = midBuilder
			    }

			    @Instantiated(onlyIfAvailable: true) public let leaf: Box<Int>?
			    @Instantiated public let midBuilder: Instantiator<Mid>
			}
			""",
			"""
			@Instantiable
			public final class Mid: Instantiable, @unchecked Sendable {
			    public init(leaf: Box<Int>, aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {
			        self.leaf = leaf
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let leaf: Box<Int>
			    @Instantiated public let aBuilder: SendableInstantiator<A>
			    @Instantiated public let bBuilder: SendableInstantiator<B>
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let leaf: Box<Int>? = Box<Int>.instantiate()
			        @Sendable nonisolated func __safeDI_aBuilder(leaf: Box<Int>) -> A {
			            let b = LazilyInstantiated<B> {
			                __safeDI_b(leaf: leaf)
			            }
			            return A(b: b, leaf: nil)
			        }
			        @Sendable nonisolated func __safeDI_b(leaf: Box<Int>) -> B {
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            let secondBuilder = Instantiator<Second> {
			                __safeDI_secondBuilder(leaf: leaf)
			            }
			            return B(aBuilder: aBuilder, secondBuilder: secondBuilder)
			        }
			        @Sendable nonisolated func __safeDI_secondBuilder(leaf: Box<Int>) -> Second {
			            Second(leaf: leaf)
			        }
			        func __safeDI_midBuilder() -> Mid {
			            let leaf: Box<Int> = Box<Int>.instantiate()
			            let aBuilder = SendableInstantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            let bBuilder = SendableInstantiator<B> {
			                __safeDI_b(leaf: leaf)
			            }
			            return Mid(leaf: leaf, aBuilder: aBuilder, bBuilder: bBuilder)
			        }
			        let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
			        self.init(leaf: leaf, midBuilder: midBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesForwardedClosureAndNilToReaderOfItsLazyWrapper_whenLoopReceivesBoth() async throws {
		// The same shape, with the label a closure that `Mid` is forwarded, spelled through a typealias, which `Second` receives only
		// if available.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			public typealias Action = @Sendable () -> Void

			@Instantiable
			public final class Other: Instantiable, @unchecked Sendable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable, @unchecked Sendable {
			    public init(b: LazilyInstantiated<B>, leaf: SendableLazilyInstantiated<Action>?) {
			        self.b = b
			        self.leaf = leaf
			    }

			    @Instantiated public let b: LazilyInstantiated<B>
			    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Action>?
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable, @unchecked Sendable {
			    public init(aBuilder: Instantiator<A>, secondBuilder: Instantiator<Second>) {
			        self.aBuilder = aBuilder
			        self.secondBuilder = secondBuilder
			    }

			    @Instantiated public let aBuilder: Instantiator<A>
			    @Instantiated public let secondBuilder: Instantiator<Second>
			}
			""",
			"""
			@Instantiable
			public final class Second: Instantiable, @unchecked Sendable {
			    public init(leaf: Action?) {
			        self.leaf = leaf
			    }

			    @Received(onlyIfAvailable: true) public let leaf: Action?
			}
			""",
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(other: Other, midBuilder: Instantiator<Mid>) {
			        self.other = other
			        self.midBuilder = midBuilder
			    }

			    @Instantiated public let other: Other
			    @Instantiated public let midBuilder: Instantiator<Mid>
			}
			""",
			"""
			@Instantiable
			public final class Mid: Instantiable, @unchecked Sendable {
			    public init(leaf: @escaping Action, aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {
			        self.leaf = leaf
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }

			    @Forwarded public let leaf: Action
			    @Instantiated public let aBuilder: SendableInstantiator<A>
			    @Instantiated public let bBuilder: SendableInstantiator<B>
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let other = Other()
			        @Sendable nonisolated func __safeDI_aBuilder(leaf: Action?) -> A {
			            let b = LazilyInstantiated<B> {
			                __safeDI_b(leaf: leaf)
			            }
			            return A(b: b, leaf: nil)
			        }
			        @Sendable nonisolated func __safeDI_b(leaf: Action?) -> B {
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            let secondBuilder = Instantiator<Second> {
			                __safeDI_secondBuilder(leaf: leaf)
			            }
			            return B(aBuilder: aBuilder, secondBuilder: secondBuilder)
			        }
			        @Sendable nonisolated func __safeDI_secondBuilder(leaf: Action?) -> Second {
			            Second(leaf: leaf)
			        }
			        func __safeDI_midBuilder(leaf: @escaping Action) -> Mid {
			            let aBuilder = SendableInstantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            let bBuilder = SendableInstantiator<B> {
			                __safeDI_b(leaf: leaf)
			            }
			            return Mid(leaf: leaf, aBuilder: aBuilder, bBuilder: bBuilder)
			        }
			        let midBuilder = Instantiator<Mid> {
			            __safeDI_midBuilder(leaf: $0)
			        }
			        self.init(other: other, midBuilder: midBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesValueAndNilToReaderOfItsLazyWrapper_whenLoopOfAnotherModuleReceivesBoth() async throws {
		// The same shape, with the loop in `Feature` and the label’s type in `Model`, beneath the root’s module.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Model", packageName: "App", swiftFileContent: [
					"""
					@Instantiable
					public final class Leaf: Instantiable, @unchecked Sendable {
					    public init() {
					    }
					}
					""",
				]),
				ModuleFixture(name: "Feature", packageName: "App", swiftFileContent: [
					"""
					import Model

					@Instantiable
					public final class A: Instantiable, @unchecked Sendable {
					    public init(b: LazilyInstantiated<B>, leaf: SendableLazilyInstantiated<Leaf>?) {
					        self.b = b
					        self.leaf = leaf
					    }

					    @Instantiated public let b: LazilyInstantiated<B>
					    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Leaf>?
					}
					""",
					"""
					import Model

					@Instantiable
					public final class B: Instantiable, @unchecked Sendable {
					    public init(aBuilder: Instantiator<A>, secondBuilder: Instantiator<Second>) {
					        self.aBuilder = aBuilder
					        self.secondBuilder = secondBuilder
					    }

					    @Instantiated public let aBuilder: Instantiator<A>
					    @Instantiated public let secondBuilder: Instantiator<Second>
					}
					""",
					"""
					import Model

					@Instantiable
					public final class Second: Instantiable, @unchecked Sendable {
					    public init(leaf: Leaf) {
					        self.leaf = leaf
					    }

					    @Received public let leaf: Leaf
					}
					""",
				], dependencies: ["Model"]),
				ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
					"""
					import Feature
					import Model

					@Instantiable(isRoot: true)
					public final class Root: Instantiable, @unchecked Sendable {
					    public init(leaf: Leaf?, midBuilder: Instantiator<Mid>) {
					        self.leaf = leaf
					        self.midBuilder = midBuilder
					    }

					    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?
					    @Instantiated public let midBuilder: Instantiator<Mid>
					}
					""",
					"""
					import Feature
					import Model

					@Instantiable
					public final class Mid: Instantiable, @unchecked Sendable {
					    public init(leaf: Leaf, aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {
					        self.leaf = leaf
					        self.aBuilder = aBuilder
					        self.bBuilder = bBuilder
					    }

					    @Instantiated public let leaf: Leaf
					    @Instantiated public let aBuilder: SendableInstantiator<A>
					    @Instantiated public let bBuilder: SendableInstantiator<B>
					}
					""",
				], dependencies: ["Model", "Feature"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles == [
			"App.swift": generatedFileHeader + """
			#if canImport(Feature)
			import Feature
			#endif
			#if canImport(Model)
			import Model
			#endif

			extension Root {
			    public convenience init() {
			        let leaf: Leaf? = Leaf()
			        @Sendable nonisolated func __safeDI_aBuilder(leaf: Leaf) -> A {
			            let b = LazilyInstantiated<B> {
			                __safeDI_b(leaf: leaf)
			            }
			            return A(b: b, leaf: nil)
			        }
			        @Sendable nonisolated func __safeDI_b(leaf: Leaf) -> B {
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            let secondBuilder = Instantiator<Second> {
			                __safeDI_secondBuilder(leaf: leaf)
			            }
			            return B(aBuilder: aBuilder, secondBuilder: secondBuilder)
			        }
			        @Sendable nonisolated func __safeDI_secondBuilder(leaf: Leaf) -> Second {
			            Second(leaf: leaf)
			        }
			        func __safeDI_midBuilder() -> Mid {
			            let leaf = Leaf()
			            let aBuilder = SendableInstantiator<A> {
			                __safeDI_aBuilder(leaf: leaf)
			            }
			            let bBuilder = SendableInstantiator<B> {
			                __safeDI_b(leaf: leaf)
			            }
			            return Mid(leaf: leaf, aBuilder: aBuilder, bBuilder: bBuilder)
			        }
			        let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
			        self.init(leaf: leaf, midBuilder: midBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilInFill_whenSeamHandsLazyWrapperAndLoopReceivesSendableOneOnlyIfAvailable() async throws {
		// `Seam` hands its fills `x` as a `LazilyInstantiated`. `Leaf`, beneath the fill’s loop, receives `x` as a
		// `SendableLazilyInstantiated`, which `Y` declares inside the loop and nothing above it does: the loop’s function takes that
		// wrapper, and the fill passes it `nil`.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Feature", packageName: "App", swiftFileContent: [
					"""
					public protocol Api {}
					@Instantiable
					public struct X: Instantiable, Sendable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public final class Mid: Instantiable {
					    public init(api2: any Api) {
					        self.api2 = api2
					    }

					    @Instantiated let api2: any Api
					}
					""",
					"""
					@Instantiable
					public final class Wrap0: Instantiable {
					    public init(mid: Mid) {
					        self.mid = mid
					    }

					    @Instantiated let mid: Mid
					}
					""",
					"""
					@Instantiable
					public final class Wrap1: Instantiable {
					    public init(mid: Mid) {
					        self.mid = mid
					    }

					    @Instantiated let mid: Mid
					}
					""",
					"""
					@Instantiable
					public final class Wrap2: Instantiable {
					    public init(mid: Mid) {
					        self.mid = mid
					    }

					    @Instantiated let mid: Mid
					}
					""",
					"""
					@Instantiable(generateDependencyTree: true)
					public final class Seam: Instantiable {
					    public init(x: LazilyInstantiated<X>, mid: Mid, wrap0: Wrap0, wrap1: Wrap1, wrap2: Wrap2, api2: any Api) {
					        self.x = x
					        self.mid = mid
					        self.wrap0 = wrap0
					        self.wrap1 = wrap1
					        self.wrap2 = wrap2
					        self.api2 = api2
					    }

					    @Instantiated let x: LazilyInstantiated<X>
					    @Instantiated let mid: Mid
					    @Instantiated let wrap0: Wrap0
					    @Instantiated let wrap1: Wrap1
					    @Instantiated let wrap2: Wrap2
					    @Instantiated let api2: any Api
					}
					""",
				]),
				ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
					"""
					import Feature

					@Instantiable
					public final class Model: Instantiable {
					    public init(b: Instantiator<Y>, leaf: Leaf) {
					        self.b = b
					        self.leaf = leaf
					    }

					    @Instantiated let b: Instantiator<Y>
					    @Instantiated let leaf: Leaf
					}
					""",
					"""
					import Feature

					@Instantiable
					public final class Y: Instantiable {
					    public init(x: SendableLazilyInstantiated<X>, model: Model) {
					        self.x = x
					        self.model = model
					    }

					    @Instantiated let x: SendableLazilyInstantiated<X>
					    @Instantiated let model: Model
					}
					""",
					"""
					import Feature

					@Instantiable
					public final class Leaf: Instantiable {
					    public init(x: SendableLazilyInstantiated<X>?) {
					        self.x = x
					    }

					    @Received(onlyIfAvailable: true) let x: SendableLazilyInstantiated<X>?
					}
					""",
					"""
					import Feature

					@Instantiable(fulfillingAdditionalTypes: [Api.self])
					public final class Live: Instantiable, Api {
					    public init(model: Model) {
					        self.model = model
					    }

					    @Instantiated let model: Model
					}
					""",
					"""
					import Feature

					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(seam: Seam, x: Instantiator<X>) {
					        self.seam = seam
					        self.x = x
					    }

					    @Instantiated let seam: Seam
					    @Instantiated let x: Instantiator<X>
					}
					""",
				], dependencies: ["Feature"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles == [
			"App.swift": generatedFileHeader + """
			#if canImport(Feature)
			import Feature
			#endif

			extension Root {
			    public convenience init() {
			        func __safeDI_seam() -> Seam {
			            _ = Seam.__safeDI_Seam_15A94BFC90D2C32E.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            func __safeDI_apiBuilder_Seam_api2(_ scope_x: LazilyInstantiated<X>, _ scope_mid: Mid, _ scope_wrap0: Wrap0, _ scope_wrap1: Wrap1, _ scope_wrap2: Wrap2) -> any Api {
			                func __safeDI_api2() -> Live {
			                    func __safeDI_model(x: SendableLazilyInstantiated<X>?) -> Model {
			                        func __safeDI_b() -> Y {
			                            @Sendable nonisolated func __safeDI_x() -> X {
			                                X()
			                            }
			                            let x = SendableLazilyInstantiated<X>(__safeDI_x)
			                            let model: Model = __safeDI_model(x: x)
			                            return Y(x: x, model: model)
			                        }
			                        let b = Instantiator<Y>(__safeDI_b)
			                        let leaf = Leaf(x: x)
			                        return Model(b: b, leaf: leaf)
			                    }
			                    let model: Model = __safeDI_model(x: nil)
			                    return Live(model: model)
			                }
			                let api2: any Api = __safeDI_api2()
			                return api2
			            }
			            func __safeDI_apiBuilder_Seam_Mid_Scope_api2() -> any Api {
			                func __safeDI_api2() -> Live {
			                    func __safeDI_model(x: SendableLazilyInstantiated<X>?) -> Model {
			                        func __safeDI_b() -> Y {
			                            @Sendable nonisolated func __safeDI_x() -> X {
			                                X()
			                            }
			                            let x = SendableLazilyInstantiated<X>(__safeDI_x)
			                            let model: Model = __safeDI_model(x: x)
			                            return Y(x: x, model: model)
			                        }
			                        let b = Instantiator<Y>(__safeDI_b)
			                        let leaf = Leaf(x: x)
			                        return Model(b: b, leaf: leaf)
			                    }
			                    let model: Model = __safeDI_model(x: nil)
			                    return Live(model: model)
			                }
			                let api2: any Api = __safeDI_api2()
			                return api2
			            }
			            func __safeDI_apiBuilder_Seam() -> Seam.__safeDI_ApiCarrier<any Api> {
			                .init(mid: { values_x in __safeDI_apiBuilder_Seam_Mid_Scope() }, wrap0: { values_x, values_mid in __safeDI_apiBuilder_Seam_Wrap0_Scope() }, wrap1: { values_x, values_mid, values_wrap0 in __safeDI_apiBuilder_Seam_Wrap1_Scope() }, wrap2: { values_x, values_mid, values_wrap0, values_wrap1 in __safeDI_apiBuilder_Seam_Wrap2_Scope() }, api2: { scope_x, scope_mid, scope_wrap0, scope_wrap1, scope_wrap2 in __safeDI_apiBuilder_Seam_api2(scope_x, scope_mid, scope_wrap0, scope_wrap1, scope_wrap2) })
			            }
			            func __safeDI_apiBuilder_Seam_Mid_Scope() -> Seam.__safeDI_ApiCarrier_Mid<any Api> {
			                .init(api2: { __safeDI_apiBuilder_Seam_Mid_Scope_api2() })
			            }
			            func __safeDI_apiBuilder_Seam_Wrap0_Scope() -> Seam.__safeDI_ApiCarrier_Wrap0<any Api> {
			                .init(mid: __safeDI_apiBuilder_Seam_Mid_Scope())
			            }
			            func __safeDI_apiBuilder_Seam_Wrap1_Scope() -> Seam.__safeDI_ApiCarrier_Wrap1<any Api> {
			                .init(mid: __safeDI_apiBuilder_Seam_Mid_Scope())
			            }
			            func __safeDI_apiBuilder_Seam_Wrap2_Scope() -> Seam.__safeDI_ApiCarrier_Wrap2<any Api> {
			                .init(mid: __safeDI_apiBuilder_Seam_Mid_Scope())
			            }
			            return Seam(__safeDI_apiBuilder: __safeDI_apiBuilder_Seam())
			        }
			        let seam: Seam = __safeDI_seam()
			        func __safeDI_x() -> X {
			            X()
			        }
			        let x = Instantiator<X>(__safeDI_x)
			        self.init(seam: seam, x: x)
			    }
			}
			""",
		])
	}

	@Test(arguments: LoopsReadingLabelsInTwoForms.growing)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsFormWorkWithWhatEachFunctionReads_whenLoopsRootsCallersOrLabelsDouble(growth: LoopsReadingLabelsInTwoForms.Growth) async throws {
		// A merge of two calls of a function asks for the forms of the function's own reads, and each variant's forms answered
		// are indexed once, however many parameters its function takes: types that read the same labels in other loops, or
		// beneath other roots, cost it nothing.
		var workByStep = [GenerationWork.Step: [Int]]()
		for loops in growth.loops {
			let work = try await Self.countingWork(in: loops, filesToDelete: &filesToDelete)
			for step in LoopsReadingLabelsInTwoForms.countedSteps {
				workByStep[step, default: []].append(work[step, default: 0])
			}
		}
		#expect(workByStep == growth.expectedWork)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private static func countingWork(in loops: LoopsReadingLabelsInTwoForms, filesToDelete: inout [URL]) async throws -> [GenerationWork.Step: Int] {
		let workTotals = GenerationWorkTotals()
		_ = try await GenerationWork.$observer.withValue(workTotals.observer) {
			try await executeSafeDIToolTest(
				swiftFileContent: [loops.swiftFileContent, unrelatedLibraryType],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				skipCompileVerification: true,
			)
		}
		return workTotals.recorded.reduce(into: [:]) { $0[$1.step, default: 0] += $1.elementCount }
	}
}

/// A module whose loops of `A` and `B` read labels in two forms, the value and its lazy wrapper, and rename them too. Each
/// of `rootCount` roots holds `groupCount` loops of its own, every one with types of its own under the same labels, and
/// `callerCount` outer types beneath it that build the loop's types and declare the `labelCount` labels: every other one
/// the value, and the ones between a builder of it, which no read asks for, so that the calls of one function see
/// declarations that differ. `B` receives the lazy wrapper of `core`, which each outer type declares as the value that
/// `Reader` requires.
struct LoopsReadingLabelsInTwoForms {
	/// One count of `LoopsReadingLabelsInTwoForms` doubled, and the work at each size.
	struct Growth: CustomTestStringConvertible, Sendable {
		let testDescription: String
		let loops: [LoopsReadingLabelsInTwoForms]
		let expectedWork: [GenerationWork.Step: [Int]]
	}

	static let countedSteps: [GenerationWork.Step] = [.readingFormsWhereCallsMerge, .comparingReadableForms, .indexingFormsAnswered, .matchingReceivesWithParameters]

	static let growing = [
		Growth(testDescription: "loops, each with its own type of the label", loops: [1, 2, 4, 8].map { LoopsReadingLabelsInTwoForms(groupCount: $0) }, expectedWork: [.readingFormsWhereCallsMerge: [37, 74, 148, 296], .comparingReadableForms: [20, 40, 80, 160], .indexingFormsAnswered: [44, 88, 176, 352], .matchingReceivesWithParameters: [11, 22, 44, 88]]),
		Growth(testDescription: "roots, each with its own type of the label", loops: [1, 2, 4, 8].map { LoopsReadingLabelsInTwoForms(rootCount: $0) }, expectedWork: [.readingFormsWhereCallsMerge: [37, 74, 148, 296], .comparingReadableForms: [20, 40, 80, 160], .indexingFormsAnswered: [44, 88, 176, 352], .matchingReceivesWithParameters: [11, 22, 44, 88]]),
		Growth(testDescription: "callers", loops: [2, 4, 8, 16].map { LoopsReadingLabelsInTwoForms(callerCount: $0, labelCount: 4) }, expectedWork: [.readingFormsWhereCallsMerge: [100, 152, 256, 464], .comparingReadableForms: [80, 120, 200, 360], .indexingFormsAnswered: [113, 115, 119, 127], .matchingReceivesWithParameters: [26, 26, 26, 26]]),
		Growth(testDescription: "labels", loops: [2, 4, 8, 16].map { LoopsReadingLabelsInTwoForms(callerCount: 4, labelCount: $0) }, expectedWork: [.readingFormsWhereCallsMerge: [88, 152, 280, 536], .comparingReadableForms: [60, 120, 240, 480], .indexingFormsAnswered: [69, 115, 207, 391], .matchingReceivesWithParameters: [16, 26, 46, 86]]),
		Growth(testDescription: "callers and labels", loops: [2, 4, 8, 16].map { LoopsReadingLabelsInTwoForms(callerCount: $0, labelCount: $0) }, expectedWork: [.readingFormsWhereCallsMerge: [58, 152, 472, 1_640], .comparingReadableForms: [40, 120, 400, 1_440], .indexingFormsAnswered: [67, 115, 211, 403], .matchingReceivesWithParameters: [16, 26, 46, 86]]),
	]

	var rootCount = 1
	var groupCount = 1
	var callerCount = 2
	var labelCount = 1

	var swiftFileContent: String {
		(0..<rootCount).map { root in
			let groups = (0..<groupCount).map { "\(root)x\($0)" }
			return Self.type("Root\(root)", macro: "@Instantiable(isRoot: true)", dependencies: groups.flatMap { group in
				(0..<callerCount).map { Dependency(macro: "@Instantiated", label: "outer\(group)x\($0)", type: "Outer\(group)x\($0)") }
			}) + groups.map(declarations(ofGroup:)).joined()
		}.joined()
	}

	private struct Dependency {
		let macro: String
		let label: String
		let type: String
	}

	private func declarations(ofGroup group: String) -> String {
		var types = [
			Self.type("Core\(group)", dependencies: []),
			Self.type("Reader\(group)", dependencies: [Dependency(macro: "@Received", label: "core", type: "Core\(group)")]),
		]
		var values = [Dependency]()
		var builders = [Dependency]()
		var renamers = [Dependency]()
		var receivedValues = [Dependency]()
		var receivedLazyWrappers = [Dependency]()
		for index in 0..<labelCount {
			let label = "leaf\(index)"
			let type = "Leaf\(group)x\(index)"
			let renamer = "Renamer\(group)x\(index)"
			types.append(Self.type(type, dependencies: []))
			types.append(Self.type(renamer, dependencies: [Dependency(macro: "@Received(fulfilledByDependencyNamed: \"\(label)\", ofType: \(type).self, onlyIfAvailable: true)", label: "renamed", type: "\(type)?")]))
			values.append(Dependency(macro: "@Instantiated", label: label, type: type))
			builders.append(Dependency(macro: "@Instantiated", label: label, type: "Instantiator<\(type)>"))
			renamers.append(Dependency(macro: "@Instantiated", label: "renamer\(index)", type: renamer))
			receivedValues.append(Dependency(macro: "@Received(onlyIfAvailable: true)", label: label, type: "\(type)?"))
			receivedLazyWrappers.append(Dependency(macro: "@Received(onlyIfAvailable: true)", label: label, type: "LazilyInstantiated<\(type)>?"))
		}
		let loopBuilders = [
			Dependency(macro: "@Instantiated", label: "aBuilder", type: "SendableInstantiator<A\(group)>"),
			Dependency(macro: "@Instantiated", label: "bBuilder", type: "SendableInstantiator<B\(group)>"),
		]
		for caller in 0..<callerCount {
			let core = [Dependency(macro: "@Instantiated", label: "core", type: "Core\(group)")]
			types.append(Self.type("Outer\(group)x\(caller)", dependencies: core + (caller.isMultiple(of: 2) ? values : builders) + renamers + loopBuilders))
		}
		types.append(Self.type("A\(group)", dependencies: [Dependency(macro: "@Instantiated", label: "bBuilder", type: "Instantiator<B\(group)>")] + receivedValues + renamers))
		types.append(Self.type("B\(group)", dependencies: [
			Dependency(macro: "@Instantiated", label: "aBuilder", type: "Instantiator<A\(group)>"),
			Dependency(macro: "@Instantiated", label: "reader", type: "Reader\(group)"),
			Dependency(macro: "@Received(onlyIfAvailable: true)", label: "core", type: "LazilyInstantiated<Core\(group)>?"),
		] + receivedLazyWrappers))
		return types.joined()
	}

	private static func type(_ name: String, macro: String = "@Instantiable", dependencies: [Dependency]) -> String {
		"""
		\(macro) public final class \(name): Instantiable, @unchecked Sendable {
		\(dependencies.map { "    \($0.macro) let \($0.label): \($0.type)" }.joined(separator: "\n"))
		    public init(\(dependencies.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) { \(dependencies.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")) }
		}

		"""
	}
}
