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

/// A loop whose members read a label only if available that the loop itself declares beneath where a root enters it. The
/// loop's function takes the label as an optional parameter for one member's read; every other read of the label only if
/// available in the loop, a renamed one included, reads that parameter too.
struct SafeDIToolOnlyIfAvailableLoopParameterTests: ~Copyable {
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
	mutating func generate_passesLoopParameterToRenamedReceive_whenLoopDeclaresLabelOnlyBeneathItsEntryAndAnotherTypeDeclaresItOnlyIfAvailable() async throws {
		// `Hub`, `Reader` and `Opener` are a loop that the root enters twice without `leaf`, and `Opener` declares `leaf` lazily. `Hub`'s
		// function takes `leaf` from the loop for `Reader`, and `RenamedReader`, which renames `leaf` only if available, reads it
		// there too, as 2.4.5 does, instead of being passed `nil`. `Provider` declares `leaf` only if available.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(hub: Hub, hubBuilder: Instantiator<Hub>) { self.hub = hub; self.hubBuilder = hubBuilder }
				    @Instantiated public let hub: Hub
				    @Instantiated public let hubBuilder: Instantiator<Hub>
				}

				@Instantiable
				public final class Hub: Instantiable {
				    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>, renamedReaderBuilder: Instantiator<RenamedReader>) { self.readerBuilder = readerBuilder; self.providerBuilder = providerBuilder; self.renamedReaderBuilder = renamedReaderBuilder }
				    @Instantiated public let readerBuilder: Instantiator<Reader>
				    @Instantiated public let providerBuilder: Instantiator<Provider>
				    @Instantiated public let renamedReaderBuilder: Instantiator<RenamedReader>
				}

				@Instantiable
				public final class Reader: Instantiable {
				    public init(openerBuilder: Instantiator<Opener>, leaf: Leaf?) { self.openerBuilder = openerBuilder; self.leaf = leaf }
				    @Instantiated public let openerBuilder: Instantiator<Opener>
				    @Received(onlyIfAvailable: true) public let leaf: Leaf?
				}

				@Instantiable
				public final class Opener: Instantiable {
				    public init(hub: Hub, leaf: LazilyInstantiated<Leaf>) { self.hub = hub; self.leaf = leaf }
				    @Instantiated public let hub: Hub
				    @Instantiated public let leaf: LazilyInstantiated<Leaf>
				}

				@Instantiable
				public final class RenamedReader: Instantiable {
				    public init(currentLeaf: Leaf?) { self.currentLeaf = currentLeaf }
				    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) public let currentLeaf: Leaf?
				}

				@Instantiable
				public final class Leaf: Instantiable {
				    public init() {}
				}

				@Instantiable
				public final class Provider: Instantiable {
				    public init(readerBuilder: Instantiator<Reader>, leaf: Leaf?) { self.readerBuilder = readerBuilder; self.leaf = leaf }
				    @Instantiated public let readerBuilder: Instantiator<Reader>
				    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_hub(leaf: Leaf?) -> Hub {
			            let readerBuilder = Instantiator<Reader> {
			                __safeDI_readerBuilder(leaf: leaf)
			            }
			            let providerBuilder = Instantiator<Provider>(__safeDI_providerBuilder)
			            let renamedReaderBuilder = Instantiator<RenamedReader> {
			                __safeDI_renamedReaderBuilder(leaf: leaf)
			            }
			            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder, renamedReaderBuilder: renamedReaderBuilder)
			        }
			        func __safeDI_readerBuilder(leaf: Leaf?) -> Reader {
			            let openerBuilder = Instantiator<Opener>(__safeDI_openerBuilder)
			            return Reader(openerBuilder: openerBuilder, leaf: leaf)
			        }
			        func __safeDI_openerBuilder() -> Opener {
			            let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf)
			            let hub: Hub = __safeDI_hub(leaf: leaf.instance)
			            return Opener(hub: hub, leaf: leaf)
			        }
			        func __safeDI_providerBuilder() -> Provider {
			            let leaf: Leaf? = Leaf()
			            let readerBuilder = Instantiator<Reader> {
			                __safeDI_readerBuilder(leaf: leaf)
			            }
			            return Provider(readerBuilder: readerBuilder, leaf: leaf)
			        }
			        func __safeDI_leaf() -> Leaf {
			            Leaf()
			        }
			        func __safeDI_renamedReaderBuilder(leaf: Leaf?) -> RenamedReader {
			            let currentLeaf: Leaf? = leaf // Declared as RenamedReader.currentLeaf
			            return RenamedReader(currentLeaf: currentLeaf)
			        }
			        let hub: Hub = __safeDI_hub(leaf: nil)
			        let hubBuilder = Instantiator<Hub> {
			            __safeDI_hub(leaf: nil)
			        }
			        self.init(hub: hub, hubBuilder: hubBuilder)
			    }
			}
			""",
		])
	}

	@Test
	mutating func generate_passesLoopParameterToRenamedReceive_whenSendableLoopDeclaresLabelOnlyBeneathItsEntry() async throws {
		// The `Sendable` form of the loop above: `Hub`'s function is built alike in both of its calls whatever their `@Sendable`
		// mark, so the label the loop's members read only if available is answered for both, and `RenamedReader` reads it.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable, Sendable {
				    public init(hub: Hub, hubBuilder: SendableInstantiator<Hub>) { self.hub = hub; self.hubBuilder = hubBuilder }
				    @Instantiated public let hub: Hub
				    @Instantiated public let hubBuilder: SendableInstantiator<Hub>
				}

				@Instantiable
				public final class Hub: Instantiable, Sendable {
				    public init(readerBuilder: SendableInstantiator<Reader>, providerBuilder: SendableInstantiator<Provider>, renamedReaderBuilder: SendableInstantiator<RenamedReader>) { self.readerBuilder = readerBuilder; self.providerBuilder = providerBuilder; self.renamedReaderBuilder = renamedReaderBuilder }
				    @Instantiated public let readerBuilder: SendableInstantiator<Reader>
				    @Instantiated public let providerBuilder: SendableInstantiator<Provider>
				    @Instantiated public let renamedReaderBuilder: SendableInstantiator<RenamedReader>
				}

				@Instantiable
				public final class Reader: Instantiable, Sendable {
				    public init(openerBuilder: SendableInstantiator<Opener>, leaf: Leaf?) { self.openerBuilder = openerBuilder; self.leaf = leaf }
				    @Instantiated public let openerBuilder: SendableInstantiator<Opener>
				    @Received(onlyIfAvailable: true) public let leaf: Leaf?
				}

				@Instantiable
				public final class Opener: Instantiable, Sendable {
				    public init(hub: Hub, leaf: SendableLazilyInstantiated<Leaf>) { self.hub = hub; self.leaf = leaf }
				    @Instantiated public let hub: Hub
				    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>
				}

				@Instantiable
				public final class RenamedReader: Instantiable, Sendable {
				    public init(currentLeaf: Leaf?) { self.currentLeaf = currentLeaf }
				    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) public let currentLeaf: Leaf?
				}

				@Instantiable
				public final class Leaf: Instantiable, Sendable {
				    public init() {}
				}

				@Instantiable
				public final class Provider: Instantiable, Sendable {
				    public init(readerBuilder: SendableInstantiator<Reader>, leaf: Leaf?) { self.readerBuilder = readerBuilder; self.leaf = leaf }
				    @Instantiated public let readerBuilder: SendableInstantiator<Reader>
				    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        @Sendable nonisolated func __safeDI_hub(leaf: Leaf?) -> Hub {
			            let readerBuilder = SendableInstantiator<Reader> {
			                __safeDI_readerBuilder(leaf: leaf)
			            }
			            let providerBuilder = SendableInstantiator<Provider>(__safeDI_providerBuilder)
			            let renamedReaderBuilder = SendableInstantiator<RenamedReader> {
			                __safeDI_renamedReaderBuilder(leaf: leaf)
			            }
			            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder, renamedReaderBuilder: renamedReaderBuilder)
			        }
			        @Sendable nonisolated func __safeDI_readerBuilder(leaf: Leaf?) -> Reader {
			            let openerBuilder = SendableInstantiator<Opener>(__safeDI_openerBuilder)
			            return Reader(openerBuilder: openerBuilder, leaf: leaf)
			        }
			        @Sendable nonisolated func __safeDI_openerBuilder() -> Opener {
			            let leaf = SendableLazilyInstantiated<Leaf>(__safeDI_leaf)
			            let hub: Hub = __safeDI_hub(leaf: leaf.instance)
			            return Opener(hub: hub, leaf: leaf)
			        }
			        @Sendable nonisolated func __safeDI_providerBuilder() -> Provider {
			            let leaf: Leaf? = Leaf()
			            let readerBuilder = SendableInstantiator<Reader> {
			                __safeDI_readerBuilder(leaf: leaf)
			            }
			            return Provider(readerBuilder: readerBuilder, leaf: leaf)
			        }
			        @Sendable nonisolated func __safeDI_leaf() -> Leaf {
			            Leaf()
			        }
			        @Sendable nonisolated func __safeDI_renamedReaderBuilder(leaf: Leaf?) -> RenamedReader {
			            let currentLeaf: Leaf? = leaf // Declared as RenamedReader.currentLeaf
			            return RenamedReader(currentLeaf: currentLeaf)
			        }
			        let hub: Hub = __safeDI_hub(leaf: nil)
			        @Sendable nonisolated func __safeDI_hubBuilder() -> Hub {
			            let readerBuilder = SendableInstantiator<Reader> {
			                __safeDI_readerBuilder(leaf: nil)
			            }
			            let providerBuilder = SendableInstantiator<Provider>(__safeDI_providerBuilder)
			            let renamedReaderBuilder = SendableInstantiator<RenamedReader> {
			                __safeDI_renamedReaderBuilder(leaf: nil)
			            }
			            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder, renamedReaderBuilder: renamedReaderBuilder)
			        }
			        let hubBuilder = SendableInstantiator<Hub>(__safeDI_hubBuilder)
			        self.init(hub: hub, hubBuilder: hubBuilder)
			    }
			}
			""",
		])
	}

	@Test
	mutating func generate_passesLoopParameterToRenamedReceive_whenLoopDeclaresLabelOnlyBeneathItsEntryAndAnotherTypeDeclaresItAsValue() async throws {
		// The loop above, where `Provider` declares `leaf` as a value: `RenamedReader` still reads the loop's `leaf`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(hub: Hub, hubBuilder: Instantiator<Hub>) { self.hub = hub; self.hubBuilder = hubBuilder }
				    @Instantiated public let hub: Hub
				    @Instantiated public let hubBuilder: Instantiator<Hub>
				}

				@Instantiable
				public final class Hub: Instantiable {
				    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>, renamedReaderBuilder: Instantiator<RenamedReader>) { self.readerBuilder = readerBuilder; self.providerBuilder = providerBuilder; self.renamedReaderBuilder = renamedReaderBuilder }
				    @Instantiated public let readerBuilder: Instantiator<Reader>
				    @Instantiated public let providerBuilder: Instantiator<Provider>
				    @Instantiated public let renamedReaderBuilder: Instantiator<RenamedReader>
				}

				@Instantiable
				public final class Reader: Instantiable {
				    public init(openerBuilder: Instantiator<Opener>, leaf: Leaf?) { self.openerBuilder = openerBuilder; self.leaf = leaf }
				    @Instantiated public let openerBuilder: Instantiator<Opener>
				    @Received(onlyIfAvailable: true) public let leaf: Leaf?
				}

				@Instantiable
				public final class Opener: Instantiable {
				    public init(hub: Hub, leaf: LazilyInstantiated<Leaf>) { self.hub = hub; self.leaf = leaf }
				    @Instantiated public let hub: Hub
				    @Instantiated public let leaf: LazilyInstantiated<Leaf>
				}

				@Instantiable
				public final class RenamedReader: Instantiable {
				    public init(currentLeaf: Leaf?) { self.currentLeaf = currentLeaf }
				    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) public let currentLeaf: Leaf?
				}

				@Instantiable
				public final class Leaf: Instantiable {
				    public init() {}
				}

				@Instantiable
				public final class Provider: Instantiable {
				    public init(readerBuilder: Instantiator<Reader>, leaf: Leaf) { self.readerBuilder = readerBuilder; self.leaf = leaf }
				    @Instantiated public let readerBuilder: Instantiator<Reader>
				    @Instantiated public let leaf: Leaf
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_hub(leaf: Leaf?) -> Hub {
			            let readerBuilder = Instantiator<Reader> {
			                __safeDI_readerBuilder(leaf: leaf)
			            }
			            let providerBuilder = Instantiator<Provider>(__safeDI_providerBuilder)
			            let renamedReaderBuilder = Instantiator<RenamedReader> {
			                __safeDI_renamedReaderBuilder(leaf: leaf)
			            }
			            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder, renamedReaderBuilder: renamedReaderBuilder)
			        }
			        func __safeDI_readerBuilder(leaf: Leaf?) -> Reader {
			            let openerBuilder = Instantiator<Opener>(__safeDI_openerBuilder)
			            return Reader(openerBuilder: openerBuilder, leaf: leaf)
			        }
			        func __safeDI_openerBuilder() -> Opener {
			            let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf)
			            let hub: Hub = __safeDI_hub(leaf: leaf.instance)
			            return Opener(hub: hub, leaf: leaf)
			        }
			        func __safeDI_providerBuilder() -> Provider {
			            let leaf = Leaf()
			            let readerBuilder = Instantiator<Reader> {
			                __safeDI_readerBuilder(leaf: leaf)
			            }
			            return Provider(readerBuilder: readerBuilder, leaf: leaf)
			        }
			        func __safeDI_leaf() -> Leaf {
			            Leaf()
			        }
			        func __safeDI_renamedReaderBuilder(leaf: Leaf?) -> RenamedReader {
			            let currentLeaf: Leaf? = leaf // Declared as RenamedReader.currentLeaf
			            return RenamedReader(currentLeaf: currentLeaf)
			        }
			        let hub: Hub = __safeDI_hub(leaf: nil)
			        let hubBuilder = Instantiator<Hub> {
			            __safeDI_hub(leaf: nil)
			        }
			        self.init(hub: hub, hubBuilder: hubBuilder)
			    }
			}
			""",
		])
	}

	@Test
	mutating func generate_passesLoopParameterToReceive_whenLoopDeclaresLabelOnlyBeneathItsEntry() async throws {
		// The loop above, where `RenamedReader` receives `leaf` only if available under its own label: it reads the loop's `leaf`,
		// which the loop's function takes as `Opener`'s lazy wrapper, as every member here only reads it only if available.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(hub: Hub, hubBuilder: Instantiator<Hub>) { self.hub = hub; self.hubBuilder = hubBuilder }
				    @Instantiated public let hub: Hub
				    @Instantiated public let hubBuilder: Instantiator<Hub>
				}

				@Instantiable
				public final class Hub: Instantiable {
				    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>, renamedReaderBuilder: Instantiator<RenamedReader>) { self.readerBuilder = readerBuilder; self.providerBuilder = providerBuilder; self.renamedReaderBuilder = renamedReaderBuilder }
				    @Instantiated public let readerBuilder: Instantiator<Reader>
				    @Instantiated public let providerBuilder: Instantiator<Provider>
				    @Instantiated public let renamedReaderBuilder: Instantiator<RenamedReader>
				}

				@Instantiable
				public final class Reader: Instantiable {
				    public init(openerBuilder: Instantiator<Opener>, leaf: Leaf?) { self.openerBuilder = openerBuilder; self.leaf = leaf }
				    @Instantiated public let openerBuilder: Instantiator<Opener>
				    @Received(onlyIfAvailable: true) public let leaf: Leaf?
				}

				@Instantiable
				public final class Opener: Instantiable {
				    public init(hub: Hub, leaf: LazilyInstantiated<Leaf>) { self.hub = hub; self.leaf = leaf }
				    @Instantiated public let hub: Hub
				    @Instantiated public let leaf: LazilyInstantiated<Leaf>
				}

				@Instantiable
				public final class RenamedReader: Instantiable {
				    public init(leaf: Leaf?) { self.leaf = leaf }
				    @Received(onlyIfAvailable: true) public let leaf: Leaf?
				}

				@Instantiable
				public final class Leaf: Instantiable {
				    public init() {}
				}

				@Instantiable
				public final class Provider: Instantiable {
				    public init(readerBuilder: Instantiator<Reader>, leaf: Leaf?) { self.readerBuilder = readerBuilder; self.leaf = leaf }
				    @Instantiated public let readerBuilder: Instantiator<Reader>
				    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_hub(leaf: LazilyInstantiated<Leaf>?) -> Hub {
			            let readerBuilder = Instantiator<Reader> {
			                __safeDI_readerBuilder(leaf: leaf)
			            }
			            let providerBuilder = Instantiator<Provider>(__safeDI_providerBuilder)
			            let renamedReaderBuilder = Instantiator<RenamedReader> {
			                __safeDI_renamedReaderBuilder(leaf: leaf)
			            }
			            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder, renamedReaderBuilder: renamedReaderBuilder)
			        }
			        func __safeDI_readerBuilder(leaf: LazilyInstantiated<Leaf>?) -> Reader {
			            let openerBuilder = Instantiator<Opener>(__safeDI_openerBuilder)
			            return Reader(openerBuilder: openerBuilder, leaf: leaf?.instance)
			        }
			        func __safeDI_openerBuilder() -> Opener {
			            let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf)
			            let hub: Hub = __safeDI_hub(leaf: leaf)
			            return Opener(hub: hub, leaf: leaf)
			        }
			        func __safeDI_providerBuilder() -> Provider {
			            let leaf: Leaf? = Leaf()
			            let readerBuilder = Instantiator<Reader> {
			                __safeDI_readerBuilder(leaf: leaf.map { value in LazilyInstantiated<Leaf>({ value }) })
			            }
			            return Provider(readerBuilder: readerBuilder, leaf: leaf)
			        }
			        func __safeDI_leaf() -> Leaf {
			            Leaf()
			        }
			        func __safeDI_renamedReaderBuilder(leaf: LazilyInstantiated<Leaf>?) -> RenamedReader {
			            RenamedReader(leaf: leaf?.instance)
			        }
			        let hub: Hub = __safeDI_hub(leaf: nil)
			        let hubBuilder = Instantiator<Hub> {
			            __safeDI_hub(leaf: nil)
			        }
			        self.init(hub: hub, hubBuilder: hubBuilder)
			    }
			}
			""",
		])
	}

	@Test
	mutating func generate_passesRootsValueThroughLoop_whenRootDeclaresLabelTheLoopDeclaresAgainBeneathItsEntry() async throws {
		// The loop above, where the root declares `leaf` too: every member reads the root's `leaf` or the loop's, as before.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(leaf: Leaf, hub: Hub, hubBuilder: Instantiator<Hub>) { self.leaf = leaf; self.hub = hub; self.hubBuilder = hubBuilder }
				    @Instantiated public let leaf: Leaf
				    @Instantiated public let hub: Hub
				    @Instantiated public let hubBuilder: Instantiator<Hub>
				}

				@Instantiable
				public final class Hub: Instantiable {
				    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>, renamedReaderBuilder: Instantiator<RenamedReader>) { self.readerBuilder = readerBuilder; self.providerBuilder = providerBuilder; self.renamedReaderBuilder = renamedReaderBuilder }
				    @Instantiated public let readerBuilder: Instantiator<Reader>
				    @Instantiated public let providerBuilder: Instantiator<Provider>
				    @Instantiated public let renamedReaderBuilder: Instantiator<RenamedReader>
				}

				@Instantiable
				public final class Reader: Instantiable {
				    public init(openerBuilder: Instantiator<Opener>, leaf: Leaf?) { self.openerBuilder = openerBuilder; self.leaf = leaf }
				    @Instantiated public let openerBuilder: Instantiator<Opener>
				    @Received(onlyIfAvailable: true) public let leaf: Leaf?
				}

				@Instantiable
				public final class Opener: Instantiable {
				    public init(hub: Hub, leaf: LazilyInstantiated<Leaf>) { self.hub = hub; self.leaf = leaf }
				    @Instantiated public let hub: Hub
				    @Instantiated public let leaf: LazilyInstantiated<Leaf>
				}

				@Instantiable
				public final class RenamedReader: Instantiable {
				    public init(currentLeaf: Leaf?) { self.currentLeaf = currentLeaf }
				    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) public let currentLeaf: Leaf?
				}

				@Instantiable
				public final class Leaf: Instantiable {
				    public init() {}
				}

				@Instantiable
				public final class Provider: Instantiable {
				    public init(readerBuilder: Instantiator<Reader>, leaf: Leaf?) { self.readerBuilder = readerBuilder; self.leaf = leaf }
				    @Instantiated public let readerBuilder: Instantiator<Reader>
				    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let leaf = Leaf()
			        func __safeDI_hub(leaf: Leaf?) -> Hub {
			            let readerBuilder = Instantiator<Reader> {
			                __safeDI_readerBuilder(leaf: leaf)
			            }
			            let providerBuilder = Instantiator<Provider>(__safeDI_providerBuilder)
			            let renamedReaderBuilder = Instantiator<RenamedReader> {
			                __safeDI_renamedReaderBuilder(leaf: leaf)
			            }
			            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder, renamedReaderBuilder: renamedReaderBuilder)
			        }
			        func __safeDI_readerBuilder(leaf: Leaf?) -> Reader {
			            let openerBuilder = Instantiator<Opener>(__safeDI_openerBuilder)
			            return Reader(openerBuilder: openerBuilder, leaf: leaf)
			        }
			        func __safeDI_openerBuilder() -> Opener {
			            let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf)
			            let hub: Hub = __safeDI_hub(leaf: leaf.instance)
			            return Opener(hub: hub, leaf: leaf)
			        }
			        func __safeDI_providerBuilder() -> Provider {
			            let leaf: Leaf? = Leaf()
			            let readerBuilder = Instantiator<Reader> {
			                __safeDI_readerBuilder(leaf: leaf)
			            }
			            return Provider(readerBuilder: readerBuilder, leaf: leaf)
			        }
			        func __safeDI_leaf() -> Leaf {
			            Leaf()
			        }
			        func __safeDI_renamedReaderBuilder(leaf: Leaf?) -> RenamedReader {
			            let currentLeaf: Leaf? = leaf // Declared as RenamedReader.currentLeaf
			            return RenamedReader(currentLeaf: currentLeaf)
			        }
			        let hub: Hub = __safeDI_hub(leaf: leaf)
			        let hubBuilder = Instantiator<Hub> {
			            __safeDI_hub(leaf: leaf)
			        }
			        self.init(leaf: leaf, hub: hub, hubBuilder: hubBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsLoopMembersTwiceMoreThanBefore_whenLoopDeclaresLabelOnlyBeneathItsEntry() async throws {
		// The walk that answers reads only if available visits the loop of
		// `generate_passesLoopParameterToRenamedReceive_whenLoopDeclaresLabelOnlyBeneathItsEntryAndAnotherTypeDeclaresItOnlyIfAvailable`
		// 19 times, where it visited it 17 times before: the labels a loop member reads only if available are stored in its own
		// row when it is first visited, and two variants are visited once more as the loop's parameter reaches them.
		let workTotals = GenerationWorkTotals()
		try await GenerationWork.$observer.withValue(workTotals.observer) {
			_ = try await executeSafeDIToolTest(
				swiftFileContent: [Self.loopDeclaringLabelBeneathItsEntry],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				skipCompileVerification: true,
				generatesAsRunNoTestObserves: true,
			)
		}
		var visits = 0
		for step in workTotals.recorded where step.step == .foldingOnlyIfAvailableCallContexts {
			visits += step.elementCount
		}
		#expect(visits == 19)
	}

	@Test(arguments: [
		LoopGrowth(memberCount: 2, labelCount: 1, expectedSeeding: 28, expectedVisits: 9),
		LoopGrowth(memberCount: 4, labelCount: 1, expectedSeeding: 42, expectedVisits: 13),
		LoopGrowth(memberCount: 8, labelCount: 1, expectedSeeding: 70, expectedVisits: 21),
		LoopGrowth(memberCount: 16, labelCount: 1, expectedSeeding: 126, expectedVisits: 37),
		LoopGrowth(memberCount: 2, labelCount: 2, expectedSeeding: 39, expectedVisits: 11),
		LoopGrowth(memberCount: 2, labelCount: 4, expectedSeeding: 61, expectedVisits: 15),
		LoopGrowth(memberCount: 2, labelCount: 8, expectedSeeding: 105, expectedVisits: 23),
		LoopGrowth(memberCount: 2, labelCount: 16, expectedSeeding: 193, expectedVisits: 39),
	])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_seedsLoopParametersLinearly_whenLoopMembersOrLabelsDouble(growth: LoopGrowth) async throws {
		let workTotals = GenerationWorkTotals()
		try await GenerationWork.$observer.withValue(workTotals.observer) {
			_ = try await executeSafeDIToolTest(
				swiftFileContent: [Self.loop(growth)],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				skipCompileVerification: true,
				generatesAsRunNoTestObserves: true,
			)
		}
		var seeding = 0
		var visits = 0
		for step in workTotals.recorded where step.step == .seedingOnlyIfAvailableLoopParameters {
			seeding += step.elementCount
		}
		for step in workTotals.recorded where step.step == .foldingOnlyIfAvailableCallContexts {
			visits += step.elementCount
		}
		// Linear in the members (7 per member, plus 14) and in the labels (11 per label, plus 17): each declaration's
		// dependencies are read once for the forms the world declares and reads only if available, and each loop member's
		// reads once, with the labels it reads only if available at or beneath it. The walk visits the loop as often as it
		// did before this step was added.
		#expect(seeding == growth.expectedSeeding)
		#expect(visits == growth.expectedVisits)
	}

	struct LoopGrowth: CustomTestStringConvertible, Sendable {
		let memberCount: Int
		let labelCount: Int
		/// The seeding work counted for this growth, measured.
		let expectedSeeding: Int
		/// The walk's visits counted for this growth, measured: the line's.
		let expectedVisits: Int

		var testDescription: String {
			"\(memberCount) members, \(labelCount) labels"
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let loopDeclaringLabelBeneathItsEntry = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(hub: Hub, hubBuilder: Instantiator<Hub>) { self.hub = hub; self.hubBuilder = hubBuilder }
	    @Instantiated public let hub: Hub
	    @Instantiated public let hubBuilder: Instantiator<Hub>
	}

	@Instantiable
	public final class Hub: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>, renamedReaderBuilder: Instantiator<RenamedReader>) { self.readerBuilder = readerBuilder; self.providerBuilder = providerBuilder; self.renamedReaderBuilder = renamedReaderBuilder }
	    @Instantiated public let readerBuilder: Instantiator<Reader>
	    @Instantiated public let providerBuilder: Instantiator<Provider>
	    @Instantiated public let renamedReaderBuilder: Instantiator<RenamedReader>
	}

	@Instantiable
	public final class Reader: Instantiable {
	    public init(openerBuilder: Instantiator<Opener>, leaf: Leaf?) { self.openerBuilder = openerBuilder; self.leaf = leaf }
	    @Instantiated public let openerBuilder: Instantiator<Opener>
	    @Received(onlyIfAvailable: true) public let leaf: Leaf?
	}

	@Instantiable
	public final class Opener: Instantiable {
	    public init(hub: Hub, leaf: LazilyInstantiated<Leaf>) { self.hub = hub; self.leaf = leaf }
	    @Instantiated public let hub: Hub
	    @Instantiated public let leaf: LazilyInstantiated<Leaf>
	}

	@Instantiable
	public final class RenamedReader: Instantiable {
	    public init(currentLeaf: Leaf?) { self.currentLeaf = currentLeaf }
	    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) public let currentLeaf: Leaf?
	}

	@Instantiable
	public final class Leaf: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Provider: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>, leaf: Leaf?) { self.readerBuilder = readerBuilder; self.leaf = leaf }
	    @Instantiated public let readerBuilder: Instantiator<Reader>
	    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?
	}
	"""

	/// A root that builds `M1` of a loop `M1 -> … -> M{memberCount} -> M1` of builders; `M1` builds a `Reader` that receives
	/// `labelCount` leaves only if available, which the loop's last member declares lazily.
	private static func loop(_ growth: LoopGrowth) -> String {
		var source = """
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(m1: M1) { self.m1 = m1 }
		    @Instantiated public let m1: M1
		}

		"""
		for member in 1...growth.memberCount {
			let next = member == growth.memberCount ? 1 : member + 1
			var properties = [(label: "m\(next)Builder", type: "Instantiator<M\(next)>")]
			if member == 1 {
				properties.append((label: "readerBuilder", type: "Instantiator<Reader>"))
			}
			if member == growth.memberCount {
				properties += (1...growth.labelCount).map { (label: "leaf\($0)", type: "LazilyInstantiated<Leaf\($0)>") }
			}
			source += """
			@Instantiable
			public final class M\(member): Instantiable {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) { \(properties.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")) }
			\(properties.map { "    @Instantiated public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}

			"""
		}
		let leaves = (1...growth.labelCount).map { (label: "leaf\($0)", type: "Leaf\($0)") }
		source += """
		@Instantiable
		public final class Reader: Instantiable {
		    public init(\(leaves.map { "\($0.label): \($0.type)?" }.joined(separator: ", "))) { \(leaves.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")) }
		\(leaves.map { "    @Received(onlyIfAvailable: true) public let \($0.label): \($0.type)?" }.joined(separator: "\n"))
		}

		"""
		for leaf in leaves {
			source += """
			@Instantiable
			public final class \(leaf.type): Instantiable {
			    public init() {}
			}

			"""
		}
		return source
	}
}
