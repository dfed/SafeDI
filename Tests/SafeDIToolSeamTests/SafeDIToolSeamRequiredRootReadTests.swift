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

/// A seam's or a mock's root whose subtree receives a label as required is always passed it, so a function its tree calls
/// in a lazy loop takes the label's wrapper as the root holds it, not the optional wrapper, and a required read beneath
/// the function reads the wrapper's instance (`TypeFactsReadArrivals.init(world:)`).
struct SafeDIToolSeamRequiredRootReadTests: ~Copyable {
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
	mutating func generate_takesWrapperNonOptional_whenSeamsTreeRequiresLabelReaderReceivesOnlyIfAvailable() async throws {
		// `Inner` requires `leaf`, which no type above it declares on the first lap, so the seam `Root` receives it. `Opener`
		// declares `leaf` lazily inside the loop `Hub` -> `Reader` -> `Opener` -> `Hub`, and `Provider` declares it by value,
		// so `Reader`'s function takes the wrapper: the seam's caller always passes `leaf`, so it takes it non-optional.
		let output = try await executeSafeDIToolTest(swiftFileContent: [Self.seamFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			#if canImport(SafeDI)
			import SafeDI
			#endif

			extension Root {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_leaf __safeDI_leaf_: @autoclosure @escaping () -> Leaf) {
			        let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf_)
			        @inline(never) func __safeDI_hub(leaf: LazilyInstantiated<Leaf>) -> Hub {
			            let readerBuilder = Instantiator<Reader> {
			                __safeDI_readerBuilder(leaf: leaf)
			            }
			            let providerBuilder = Instantiator<Provider>(__safeDI_providerBuilder)
			            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder)
			        }
			        @inline(never) func __safeDI_readerBuilder(leaf: LazilyInstantiated<Leaf>) -> Reader {
			            let opener: Opener = __safeDI_opener()
			            let innerBuilder = Instantiator<Inner> {
			                __safeDI_innerBuilder_(leaf: leaf)
			            }
			            return Reader(opener: opener, leaf: leaf.instance, innerBuilder: innerBuilder)
			        }
			        @inline(never) func __safeDI_opener() -> Opener {
			            let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf)
			            let hubBuilder = Instantiator<Hub> {
			                __safeDI_hub(leaf: leaf)
			            }
			            return Opener(leaf: leaf, hubBuilder: hubBuilder)
			        }
			        @inline(never) func __safeDI_providerBuilder() -> Provider {
			            let leaf = Leaf()
			            let reader: Reader = __safeDI_reader(leaf: leaf)
			            return Provider(leaf: leaf, reader: reader)
			        }
			        @inline(never) func __safeDI_reader(leaf: Leaf) -> Reader {
			            let opener: Opener = __safeDI_opener()
			            let innerBuilder = Instantiator<Inner> {
			                __safeDI_innerBuilder(leaf: leaf)
			            }
			            return Reader(opener: opener, leaf: leaf, innerBuilder: innerBuilder)
			        }
			        @inline(never) func __safeDI_leaf() -> Leaf {
			            Leaf()
			        }
			        @inline(never) func __safeDI_innerBuilder(leaf: Leaf) -> Inner {
			            Inner(leaf: leaf)
			        }
			        @inline(never) func __safeDI_innerBuilder_(leaf: LazilyInstantiated<Leaf>) -> Inner {
			            Inner(leaf: leaf.instance)
			        }
			        let hub: Hub = __safeDI_hub(leaf: leaf)
			        self.init(hub: hub)
			    }
			}

			extension Root {
			    public enum __safeDI_Root_C67080079DB98F1C {}
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesSendableWrapperNonOptional_whenSeamsTreeRequiresLabelReaderReceivesOnlyIfAvailable() async throws {
		// The `@Sendable` form of the seam above: every type is `Sendable`, and builds through `SendableInstantiator` and
		// `SendableLazilyInstantiated`.
		let output = try await executeSafeDIToolTest(swiftFileContent: [Self.sendableSeamFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			#if canImport(SafeDI)
			import SafeDI
			#endif

			extension Root {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_leaf __safeDI_leaf_: @autoclosure @escaping @Sendable () -> Leaf) {
			        let leaf = SendableLazilyInstantiated<Leaf>(__safeDI_leaf_)
			        @inline(never) @Sendable nonisolated func __safeDI_readerBuilder(leaf: SendableLazilyInstantiated<Leaf>) -> Reader {
			            let opener: Opener = __safeDI_opener()
			            let innerBuilder = SendableInstantiator<Inner> {
			                __safeDI_innerBuilder_(leaf: leaf)
			            }
			            return Reader(opener: opener, leaf: leaf.instance, innerBuilder: innerBuilder)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_opener() -> Opener {
			            let leaf = SendableLazilyInstantiated<Leaf>(__safeDI_leaf)
			            let hubBuilder = SendableInstantiator<Hub> {
			                __safeDI_hubBuilder(leaf: leaf)
			            }
			            return Opener(leaf: leaf, hubBuilder: hubBuilder)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_hubBuilder(leaf: SendableLazilyInstantiated<Leaf>) -> Hub {
			            let readerBuilder = SendableInstantiator<Reader> {
			                __safeDI_readerBuilder(leaf: leaf)
			            }
			            let providerBuilder = SendableInstantiator<Provider>(__safeDI_providerBuilder)
			            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_providerBuilder() -> Provider {
			            let leaf = Leaf()
			            let reader: Reader = __safeDI_reader(leaf: leaf)
			            return Provider(leaf: leaf, reader: reader)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_reader(leaf: Leaf) -> Reader {
			            let opener: Opener = __safeDI_opener()
			            let innerBuilder = SendableInstantiator<Inner> {
			                __safeDI_innerBuilder(leaf: leaf)
			            }
			            return Reader(opener: opener, leaf: leaf, innerBuilder: innerBuilder)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_leaf() -> Leaf {
			            Leaf()
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_innerBuilder(leaf: Leaf) -> Inner {
			            Inner(leaf: leaf)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_innerBuilder_(leaf: SendableLazilyInstantiated<Leaf>) -> Inner {
			            Inner(leaf: leaf.instance)
			        }
			        @inline(never) func __safeDI_hub() -> Hub {
			            let readerBuilder = SendableInstantiator<Reader> {
			                __safeDI_readerBuilder(leaf: leaf)
			            }
			            let providerBuilder = SendableInstantiator<Provider>(__safeDI_providerBuilder)
			            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder)
			        }
			        let hub: Hub = __safeDI_hub()
			        self.init(hub: hub)
			    }
			}

			extension Root {
			    public enum __safeDI_Root_E8BD4E9D4C16EAAE {}
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesWrapperNonOptional_whenMockedSeamsTreeRequiresLabelReaderReceivesOnlyIfAvailable() async throws {
		// The seam `Root`'s own mock, whose `mock()` takes `leaf`, which `Inner` requires beneath the loop
		// `Hub` -> `Reader` -> `Opener` -> `Hub` that `Opener` declares `leaf` lazily inside.
		let output = try await executeSafeDIToolTest(swiftFileContent: [Self.mockedSeamFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if canImport(SafeDI)
			import SafeDI
			#endif

			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            leaf: (() -> Leaf)? = nil,
			            hub: Hub.SafeDIMockConfiguration = .init(),
			            otherHub: Hub.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                leaf: leaf,
			                hub: hub,
			                otherHub: otherHub
			            )
			        }

			        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }
			        var hub: Hub.SafeDIMockConfiguration { __safeDI_storage.hub }
			        var otherHub: Hub.SafeDIMockConfiguration { __safeDI_storage.otherHub }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                leaf: (() -> Leaf)?,
			                hub: Hub.SafeDIMockConfiguration,
			                otherHub: Hub.SafeDIMockConfiguration
			            ) {
			                self.leaf = leaf
			                self.hub = hub
			                self.otherHub = otherHub
			            }

			            let leaf: (() -> Leaf)?
			            let hub: Hub.SafeDIMockConfiguration
			            let otherHub: Hub.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
			        func __safeDI_hub(__safeDI_entered: __safeDI_Entered<Hub.SafeDIMockConfiguration>) -> Hub {
			            let readerBuilder = Instantiator<Reader> { __safeDI_readerBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.readerBuilder)) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(readerBuilder) } else { Hub(readerBuilder: readerBuilder) }
			        }
			        func __safeDI_readerBuilder(__safeDI_entered: __safeDI_Entered<Reader.SafeDIMockConfiguration>) -> Reader {
			            let opener: Opener = __safeDI_opener(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.opener))
			            let inner = if let safeDIBuilder = __safeDI_entered.configuration.inner { safeDIBuilder(leaf) } else { Inner(leaf: leaf) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(opener, leaf, inner) } else { Reader(opener: opener, leaf: leaf, inner: inner) }
			        }
			        func __safeDI_opener(__safeDI_entered: __safeDI_Entered<Opener.SafeDIMockConfiguration>) -> Opener {
			            let leaf = LazilyInstantiated<Leaf> {
			                __safeDI_leaf(safeDIOverrides: __safeDI_entered.configuration.leaf)
			            }
			            let hub: Hub = __safeDI_hub_(leaf: leaf, __safeDI_entered: __safeDI_entered.entering(0, Hub.SafeDIMockConfiguration(), nearestOfType: true))
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(leaf, hub) } else { Opener(leaf: leaf, hub: hub) }
			        }
			        func __safeDI_hub_(leaf: LazilyInstantiated<Leaf>, __safeDI_entered: __safeDI_Entered<Hub.SafeDIMockConfiguration>) -> Hub {
			            let readerBuilder = Instantiator<Reader> { __safeDI_readerBuilder_(leaf: leaf, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.readerBuilder)) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(readerBuilder) } else { Hub(readerBuilder: readerBuilder) }
			        }
			        func __safeDI_readerBuilder_(leaf: LazilyInstantiated<Leaf>, __safeDI_entered: __safeDI_Entered<Reader.SafeDIMockConfiguration>) -> Reader {
			            let opener: Opener = __safeDI_opener(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.opener))
			            let inner = if let safeDIBuilder = __safeDI_entered.configuration.inner { safeDIBuilder(leaf.instance) } else { Inner(leaf: leaf.instance) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(opener, leaf.instance, inner) } else { Reader(opener: opener, leaf: leaf.instance, inner: inner) }
			        }
			        func __safeDI_leaf(safeDIOverrides: (() -> Leaf)?) -> Leaf {
			            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Leaf() }
			        }
			        let hub: Hub = __safeDI_hub(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.hub, nearestOfType: true))
			        let otherHub: Hub = __safeDI_hub(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.otherHub))
			        return Root(hub: hub, otherHub: otherHub)
			    }
			}
			#endif
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesWrapperNonOptional_whenHubDeclaresProviderBeforeReader() async throws {
		// `Hub` declares `providerBuilder` before `readerBuilder`: the same required read, met in the other order.
		let output = try await executeSafeDIToolTest(swiftFileContent: [Self.revFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			#if canImport(SafeDI)
			import SafeDI
			#endif

			extension Root {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_leaf __safeDI_leaf_: @autoclosure @escaping () -> Leaf) {
			        let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf_)
			        @inline(never) func __safeDI_hub(leaf: LazilyInstantiated<Leaf>) -> Hub {
			            let providerBuilder = Instantiator<Provider>(__safeDI_providerBuilder)
			            let readerBuilder = Instantiator<Reader> {
			                __safeDI_readerBuilder(leaf: leaf)
			            }
			            return Hub(providerBuilder: providerBuilder, readerBuilder: readerBuilder)
			        }
			        @inline(never) func __safeDI_providerBuilder() -> Provider {
			            let leaf = Leaf()
			            let reader: Reader = __safeDI_reader(leaf: leaf)
			            return Provider(leaf: leaf, reader: reader)
			        }
			        @inline(never) func __safeDI_reader(leaf: Leaf) -> Reader {
			            let opener: Opener = __safeDI_opener()
			            let innerBuilder = Instantiator<Inner> {
			                __safeDI_innerBuilder_(leaf: leaf)
			            }
			            return Reader(opener: opener, leaf: leaf, innerBuilder: innerBuilder)
			        }
			        @inline(never) func __safeDI_opener() -> Opener {
			            let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf)
			            let hubBuilder = Instantiator<Hub> {
			                __safeDI_hub(leaf: leaf)
			            }
			            return Opener(leaf: leaf, hubBuilder: hubBuilder)
			        }
			        @inline(never) func __safeDI_readerBuilder(leaf: LazilyInstantiated<Leaf>) -> Reader {
			            let opener: Opener = __safeDI_opener()
			            let innerBuilder = Instantiator<Inner> {
			                __safeDI_innerBuilder(leaf: leaf)
			            }
			            return Reader(opener: opener, leaf: leaf.instance, innerBuilder: innerBuilder)
			        }
			        @inline(never) func __safeDI_leaf() -> Leaf {
			            Leaf()
			        }
			        @inline(never) func __safeDI_innerBuilder(leaf: LazilyInstantiated<Leaf>) -> Inner {
			            Inner(leaf: leaf.instance)
			        }
			        @inline(never) func __safeDI_innerBuilder_(leaf: Leaf) -> Inner {
			            Inner(leaf: leaf)
			        }
			        let hub: Hub = __safeDI_hub(leaf: leaf)
			        self.init(hub: hub)
			    }
			}

			extension Root {
			    public enum __safeDI_Root_C67080079DB98F1C {}
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesWrapperNonOptional_whenReaderReceivesRenamedOnlyIfAvailable() async throws {
		// `Reader` receives `leaf` only if available under another name: `Inner`'s required read still makes the seam's caller pass `leaf`.
		let output = try await executeSafeDIToolTest(swiftFileContent: [Self.renamedOnlyIfAvailableFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			#if canImport(SafeDI)
			import SafeDI
			#endif

			extension Root {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_leaf __safeDI_leaf_: @autoclosure @escaping () -> Leaf) {
			        let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf_)
			        @inline(never) func __safeDI_hub(leaf: LazilyInstantiated<Leaf>) -> Hub {
			            let readerBuilder = Instantiator<Reader> {
			                __safeDI_readerBuilder(leaf: leaf)
			            }
			            let providerBuilder = Instantiator<Provider>(__safeDI_providerBuilder)
			            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder)
			        }
			        @inline(never) func __safeDI_readerBuilder(leaf: LazilyInstantiated<Leaf>) -> Reader {
			            let opener: Opener = __safeDI_opener()
			            let renamed: Leaf? = leaf.instance // Declared as Reader.renamed
			            let innerBuilder = Instantiator<Inner> {
			                __safeDI_innerBuilder_(leaf: leaf)
			            }
			            return Reader(opener: opener, renamed: renamed, innerBuilder: innerBuilder)
			        }
			        @inline(never) func __safeDI_opener() -> Opener {
			            let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf)
			            let hubBuilder = Instantiator<Hub> {
			                __safeDI_hub(leaf: leaf)
			            }
			            return Opener(leaf: leaf, hubBuilder: hubBuilder)
			        }
			        @inline(never) func __safeDI_providerBuilder() -> Provider {
			            let leaf = Leaf()
			            let reader: Reader = __safeDI_reader(leaf: leaf)
			            return Provider(leaf: leaf, reader: reader)
			        }
			        @inline(never) func __safeDI_reader(leaf: Leaf) -> Reader {
			            let opener: Opener = __safeDI_opener()
			            let renamed: Leaf? = leaf // Declared as Reader.renamed
			            let innerBuilder = Instantiator<Inner> {
			                __safeDI_innerBuilder(leaf: leaf)
			            }
			            return Reader(opener: opener, renamed: renamed, innerBuilder: innerBuilder)
			        }
			        @inline(never) func __safeDI_leaf() -> Leaf {
			            Leaf()
			        }
			        @inline(never) func __safeDI_innerBuilder(leaf: Leaf) -> Inner {
			            Inner(leaf: leaf)
			        }
			        @inline(never) func __safeDI_innerBuilder_(leaf: LazilyInstantiated<Leaf>) -> Inner {
			            Inner(leaf: leaf.instance)
			        }
			        let hub: Hub = __safeDI_hub(leaf: leaf)
			        self.init(hub: hub)
			    }
			}

			extension Root {
			    public enum __safeDI_Root_C67080079DB98F1C {}
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesWrapperNonOptional_whenInnerReceivesLabelRenamed() async throws {
		// `Inner` requires `leaf` under another name: the seam's caller still always passes `leaf`.
		let output = try await executeSafeDIToolTest(swiftFileContent: [Self.innerRenamedFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			#if canImport(SafeDI)
			import SafeDI
			#endif

			extension Root {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_leaf __safeDI_leaf_: @autoclosure @escaping () -> Leaf) {
			        let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf_)
			        @inline(never) func __safeDI_hub(leaf: LazilyInstantiated<Leaf>) -> Hub {
			            let readerBuilder = Instantiator<Reader> {
			                __safeDI_readerBuilder(leaf: leaf)
			            }
			            let providerBuilder = Instantiator<Provider>(__safeDI_providerBuilder)
			            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder)
			        }
			        @inline(never) func __safeDI_readerBuilder(leaf: LazilyInstantiated<Leaf>) -> Reader {
			            let opener: Opener = __safeDI_opener()
			            let innerBuilder = Instantiator<Inner> {
			                __safeDI_innerBuilder_(leaf: leaf)
			            }
			            return Reader(opener: opener, leaf: leaf.instance, innerBuilder: innerBuilder)
			        }
			        @inline(never) func __safeDI_opener() -> Opener {
			            let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf)
			            let hubBuilder = Instantiator<Hub> {
			                __safeDI_hub(leaf: leaf)
			            }
			            return Opener(leaf: leaf, hubBuilder: hubBuilder)
			        }
			        @inline(never) func __safeDI_providerBuilder() -> Provider {
			            let leaf = Leaf()
			            let reader: Reader = __safeDI_reader(leaf: leaf)
			            return Provider(leaf: leaf, reader: reader)
			        }
			        @inline(never) func __safeDI_reader(leaf: Leaf) -> Reader {
			            let opener: Opener = __safeDI_opener()
			            let innerBuilder = Instantiator<Inner> {
			                __safeDI_innerBuilder(leaf: leaf)
			            }
			            return Reader(opener: opener, leaf: leaf, innerBuilder: innerBuilder)
			        }
			        @inline(never) func __safeDI_leaf() -> Leaf {
			            Leaf()
			        }
			        @inline(never) func __safeDI_innerBuilder(leaf: Leaf) -> Inner {
			            let renamed: Leaf = leaf // Declared as Inner.renamed
			            return Inner(renamed: renamed)
			        }
			        @inline(never) func __safeDI_innerBuilder_(leaf: LazilyInstantiated<Leaf>) -> Inner {
			            let renamed: Leaf = leaf.instance // Declared as Inner.renamed
			            return Inner(renamed: renamed)
			        }
			        let hub: Hub = __safeDI_hub(leaf: leaf)
			        self.init(hub: hub)
			    }
			}

			extension Root {
			    public enum __safeDI_Root_C67080079DB98F1C {}
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesWrapperNonOptional_whenLeafIsNestedType() async throws {
		// `Leaf` is nested in `Space`: the wrapper is spelled with the nested type.
		let output = try await executeSafeDIToolTest(swiftFileContent: [Self.nestedLeafFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			#if canImport(SafeDI)
			import SafeDI
			#endif

			extension Root {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_leaf __safeDI_leaf_: @autoclosure @escaping () -> Space.Leaf) {
			        let leaf = LazilyInstantiated<Space.Leaf>(__safeDI_leaf_)
			        @inline(never) func __safeDI_hub(leaf: LazilyInstantiated<Space.Leaf>) -> Hub {
			            let readerBuilder = Instantiator<Reader> {
			                __safeDI_readerBuilder(leaf: leaf)
			            }
			            let providerBuilder = Instantiator<Provider>(__safeDI_providerBuilder)
			            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder)
			        }
			        @inline(never) func __safeDI_readerBuilder(leaf: LazilyInstantiated<Space.Leaf>) -> Reader {
			            let opener: Opener = __safeDI_opener()
			            let innerBuilder = Instantiator<Inner> {
			                __safeDI_innerBuilder_(leaf: leaf)
			            }
			            return Reader(opener: opener, leaf: leaf.instance, innerBuilder: innerBuilder)
			        }
			        @inline(never) func __safeDI_opener() -> Opener {
			            let leaf = LazilyInstantiated<Space.Leaf>(__safeDI_leaf)
			            let hubBuilder = Instantiator<Hub> {
			                __safeDI_hub(leaf: leaf)
			            }
			            return Opener(leaf: leaf, hubBuilder: hubBuilder)
			        }
			        @inline(never) func __safeDI_providerBuilder() -> Provider {
			            let leaf = Space.Leaf()
			            let reader: Reader = __safeDI_reader(leaf: leaf)
			            return Provider(leaf: leaf, reader: reader)
			        }
			        @inline(never) func __safeDI_reader(leaf: Space.Leaf) -> Reader {
			            let opener: Opener = __safeDI_opener()
			            let innerBuilder = Instantiator<Inner> {
			                __safeDI_innerBuilder(leaf: leaf)
			            }
			            return Reader(opener: opener, leaf: leaf, innerBuilder: innerBuilder)
			        }
			        @inline(never) func __safeDI_leaf() -> Space.Leaf {
			            Space.Leaf()
			        }
			        @inline(never) func __safeDI_innerBuilder(leaf: Space.Leaf) -> Inner {
			            Inner(leaf: leaf)
			        }
			        @inline(never) func __safeDI_innerBuilder_(leaf: LazilyInstantiated<Space.Leaf>) -> Inner {
			            Inner(leaf: leaf.instance)
			        }
			        let hub: Hub = __safeDI_hub(leaf: leaf)
			        self.init(hub: hub)
			    }
			}

			extension Root {
			    public enum __safeDI_Root_E60625B783DA4AA8 {}
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsOutput_whenReaderRequiresLabelItself() async throws {
		// `Reader` requires `leaf` itself, so every function of the loop takes the value: nothing moves.
		let output = try await executeSafeDIToolTest(swiftFileContent: [Self.readerRequiresFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			#if canImport(SafeDI)
			import SafeDI
			#endif

			extension Root {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_leaf __safeDI_leaf_: @autoclosure @escaping () -> Leaf) {
			        let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf_)
			        @inline(never) func __safeDI_hub(leaf: LazilyInstantiated<Leaf>) -> Hub {
			            let readerBuilder = Instantiator<Reader> {
			                __safeDI_readerBuilder(leaf: leaf)
			            }
			            let providerBuilder = Instantiator<Provider>(__safeDI_providerBuilder)
			            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder)
			        }
			        @inline(never) func __safeDI_readerBuilder(leaf: LazilyInstantiated<Leaf>) -> Reader {
			            let opener: Opener = __safeDI_opener()
			            let innerBuilder = Instantiator<Inner> {
			                __safeDI_innerBuilder_(leaf: leaf)
			            }
			            return Reader(opener: opener, leaf: leaf.instance, innerBuilder: innerBuilder)
			        }
			        @inline(never) func __safeDI_opener() -> Opener {
			            let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf)
			            let hubBuilder = Instantiator<Hub> {
			                __safeDI_hub(leaf: leaf)
			            }
			            return Opener(leaf: leaf, hubBuilder: hubBuilder)
			        }
			        @inline(never) func __safeDI_providerBuilder() -> Provider {
			            let leaf = Leaf()
			            let reader: Reader = __safeDI_reader(leaf: leaf)
			            return Provider(leaf: leaf, reader: reader)
			        }
			        @inline(never) func __safeDI_reader(leaf: Leaf) -> Reader {
			            let opener: Opener = __safeDI_opener()
			            let innerBuilder = Instantiator<Inner> {
			                __safeDI_innerBuilder(leaf: leaf)
			            }
			            return Reader(opener: opener, leaf: leaf, innerBuilder: innerBuilder)
			        }
			        @inline(never) func __safeDI_leaf() -> Leaf {
			            Leaf()
			        }
			        @inline(never) func __safeDI_innerBuilder(leaf: Leaf) -> Inner {
			            Inner(leaf: leaf)
			        }
			        @inline(never) func __safeDI_innerBuilder_(leaf: LazilyInstantiated<Leaf>) -> Inner {
			            Inner(leaf: leaf.instance)
			        }
			        let hub: Hub = __safeDI_hub(leaf: leaf)
			        self.init(hub: hub)
			    }
			}

			extension Root {
			    public enum __safeDI_Root_C67080079DB98F1C {}
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsOutput_whenSeamReceivesLabelItself() async throws {
		// The seam `Root` receives `leaf` itself and passes it down: no loop function takes an optional wrapper.
		let output = try await executeSafeDIToolTest(swiftFileContent: [Self.rootReceivesFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			#if canImport(SafeDI)
			import SafeDI
			#endif

			extension Root {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_leaf leaf: Leaf) {
			        @inline(never) func __safeDI_readerBuilder(leaf: LazilyInstantiated<Leaf>) -> Reader {
			            let opener: Opener = __safeDI_opener()
			            let innerBuilder = Instantiator<Inner> {
			                __safeDI_innerBuilder(leaf: leaf)
			            }
			            return Reader(opener: opener, leaf: leaf.instance, innerBuilder: innerBuilder)
			        }
			        @inline(never) func __safeDI_opener() -> Opener {
			            let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf)
			            let hubBuilder = Instantiator<Hub> {
			                __safeDI_hubBuilder(leaf: leaf)
			            }
			            return Opener(leaf: leaf, hubBuilder: hubBuilder)
			        }
			        @inline(never) func __safeDI_hubBuilder(leaf: LazilyInstantiated<Leaf>) -> Hub {
			            let readerBuilder = Instantiator<Reader> {
			                __safeDI_readerBuilder(leaf: leaf)
			            }
			            let providerBuilder = Instantiator<Provider>(__safeDI_providerBuilder)
			            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder)
			        }
			        @inline(never) func __safeDI_providerBuilder() -> Provider {
			            let leaf = Leaf()
			            let reader: Reader = __safeDI_reader(leaf: leaf)
			            return Provider(leaf: leaf, reader: reader)
			        }
			        @inline(never) func __safeDI_reader(leaf: Leaf) -> Reader {
			            let opener: Opener = __safeDI_opener()
			            let innerBuilder = Instantiator<Inner> {
			                __safeDI_innerBuilder(leaf: LazilyInstantiated<Leaf> { leaf })
			            }
			            return Reader(opener: opener, leaf: leaf, innerBuilder: innerBuilder)
			        }
			        @inline(never) func __safeDI_leaf() -> Leaf {
			            Leaf()
			        }
			        @inline(never) func __safeDI_innerBuilder(leaf: LazilyInstantiated<Leaf>) -> Inner {
			            Inner(leaf: leaf.instance)
			        }
			        @inline(never) func __safeDI_hub() -> Hub {
			            let readerBuilder = Instantiator<Reader> {
			                __safeDI_readerBuilder(leaf: LazilyInstantiated<Leaf> { leaf })
			            }
			            let providerBuilder = Instantiator<Provider>(__safeDI_providerBuilder)
			            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder)
			        }
			        let hub: Hub = __safeDI_hub()
			        self.init(hub: hub, leaf: leaf)
			    }
			}

			extension Root {
			    public enum __safeDI_Root_6F7520E844D40C00 {}
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsOutput_whenOpenerClosesNoLoop() async throws {
		// `Opener` builds no `Hub`, so no function closes a loop and no read arrives folded.
		let output = try await executeSafeDIToolTest(swiftFileContent: [Self.noLoopFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			#if canImport(SafeDI)
			import SafeDI
			#endif

			extension Root {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_leaf __safeDI_leaf_: @autoclosure @escaping () -> Leaf) {
			        let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf_)
			        @inline(never) func __safeDI_readerBuilder() -> Reader {
			            let opener: Opener = __safeDI_opener()
			            let innerBuilder = Instantiator<Inner>(__safeDI_innerBuilder)
			            return Reader(opener: opener, leaf: leaf.instance, innerBuilder: innerBuilder)
			        }
			        @inline(never) func __safeDI_opener() -> Opener {
			            let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf)
			            return Opener(leaf: leaf)
			        }
			        @inline(never) func __safeDI_leaf() -> Leaf {
			            Leaf()
			        }
			        @inline(never) func __safeDI_innerBuilder() -> Inner {
			            Inner(leaf: leaf.instance)
			        }
			        @inline(never) func __safeDI_providerBuilder() -> Provider {
			            let leaf = Leaf()
			            let reader: Reader = __safeDI_reader(leaf: leaf)
			            return Provider(leaf: leaf, reader: reader)
			        }
			        @inline(never) func __safeDI_reader(leaf: Leaf) -> Reader {
			            let opener: Opener = __safeDI_opener()
			            let innerBuilder = Instantiator<Inner> {
			                __safeDI_innerBuilder_(leaf: leaf)
			            }
			            return Reader(opener: opener, leaf: leaf, innerBuilder: innerBuilder)
			        }
			        @inline(never) func __safeDI_innerBuilder_(leaf: Leaf) -> Inner {
			            Inner(leaf: leaf)
			        }
			        @inline(never) func __safeDI_hub() -> Hub {
			            let readerBuilder = Instantiator<Reader>(__safeDI_readerBuilder)
			            let providerBuilder = Instantiator<Provider>(__safeDI_providerBuilder)
			            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder)
			        }
			        let hub: Hub = __safeDI_hub()
			        self.init(hub: hub)
			    }
			}

			extension Root {
			    public enum __safeDI_Root_C67080079DB98F1C {}
			}
			""",
		])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_seedsRootReadsInWorkLinearInSeams_whenEachSeamAndItsMockHoldsTheLoop() async throws {
		// One, two and four copies of each fixture above, each seam with its own types: noting which labels a root requires is
		// one step per label each seam's and each mock root's subtree requires, so the work grows with the roots and no faster.
		for fixture in [Self.seamFixture, Self.mockedSeamFixture] {
			var work = [Int]()
			for copies in [1, 2, 4] {
				let workTotals = GenerationWorkTotals()
				let content = Self.copies(copies, of: fixture)
				try await GenerationWork.$observer.withValue(workTotals.observer) {
					_ = try await executeSafeDIToolTest(
						swiftFileContent: [content],
						buildSwiftOutputDirectory: true,
						filesToDelete: &filesToDelete,
						skipCompileVerification: copies != 1,
						generatesAsRunNoTestObserves: true,
					)
				}
				work.append(workTotals.recorded.filter { $0.step == .seedingRootReadArrivals }.map(\.elementCount).reduce(0, +))
			}
			#expect(work[0] > 0)
			#expect(work == [work[0], 2 * work[0], 4 * work[0]])
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_seedsRootReadsInWorkLinearInLabels_whenInnerRequiresMoreLabelsFromTheSeam() async throws {
		// `Inner` requires one, two and four more labels, each a type of its own that only the seam's caller passes: the work
		// grows by one step per added label of each root that folds arrivals, so linearly in the labels a root requires.
		for fixture in [Self.seamFixture, Self.mockedSeamFixture] {
			var work = [Int]()
			for width in [1, 2, 4] {
				let workTotals = GenerationWorkTotals()
				let content = Self.widened(width, fixture)
				try await GenerationWork.$observer.withValue(workTotals.observer) {
					_ = try await executeSafeDIToolTest(
						swiftFileContent: [content],
						buildSwiftOutputDirectory: true,
						filesToDelete: &filesToDelete,
						skipCompileVerification: width != 1,
						generatesAsRunNoTestObserves: true,
					)
				}
				work.append(workTotals.recorded.filter { $0.step == .seedingRootReadArrivals }.map(\.elementCount).reduce(0, +))
			}
			#expect(work[0] > 0)
			#expect(work[2] - work[1] == 2 * (work[1] - work[0]))
			#expect(work[1] > work[0])
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let seamFixture = """
	import SafeDI

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }
	    @Instantiated let hub: Hub
	}
	@Instantiable
	public final class Hub: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>) {
	        self.readerBuilder = readerBuilder
	        self.providerBuilder = providerBuilder
	    }
	    @Instantiated let readerBuilder: Instantiator<Reader>
	    @Instantiated let providerBuilder: Instantiator<Provider>
	}
	@Instantiable
	public final class Provider: Instantiable {
	    public init(leaf: Leaf, reader: Reader) {
	        self.leaf = leaf
	        self.reader = reader
	    }
	    @Instantiated let leaf: Leaf
	    @Instantiated let reader: Reader
	}
	@Instantiable
	public final class Reader: Instantiable {
	    public init(opener: Opener, leaf: Leaf?, innerBuilder: Instantiator<Inner>) {
	        self.opener = opener
	        self.leaf = leaf
	        self.innerBuilder = innerBuilder
	    }
	    @Instantiated let opener: Opener
	    @Received(onlyIfAvailable: true) let leaf: Leaf?
	    @Instantiated let innerBuilder: Instantiator<Inner>
	}
	@Instantiable
	public final class Inner: Instantiable {
	    public init(leaf: Leaf) {
	        self.leaf = leaf
	    }
	    @Received let leaf: Leaf
	}
	@Instantiable
	public final class Opener: Instantiable {
	    public init(leaf: LazilyInstantiated<Leaf>, hubBuilder: Instantiator<Hub>) {
	        self.leaf = leaf
	        self.hubBuilder = hubBuilder
	    }
	    @Instantiated let leaf: LazilyInstantiated<Leaf>
	    @Instantiated let hubBuilder: Instantiator<Hub>
	}
	@Instantiable
	public final class Leaf: Instantiable {
	    public init() {}
	}
	"""

	private static let sendableSeamFixture = """
	import SafeDI

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable, Sendable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }
	    @Instantiated let hub: Hub
	}
	@Instantiable
	public final class Hub: Instantiable, Sendable {
	    public init(readerBuilder: SendableInstantiator<Reader>, providerBuilder: SendableInstantiator<Provider>) {
	        self.readerBuilder = readerBuilder
	        self.providerBuilder = providerBuilder
	    }
	    @Instantiated let readerBuilder: SendableInstantiator<Reader>
	    @Instantiated let providerBuilder: SendableInstantiator<Provider>
	}
	@Instantiable
	public final class Provider: Instantiable, Sendable {
	    public init(leaf: Leaf, reader: Reader) {
	        self.leaf = leaf
	        self.reader = reader
	    }
	    @Instantiated let leaf: Leaf
	    @Instantiated let reader: Reader
	}
	@Instantiable
	public final class Reader: Instantiable, Sendable {
	    public init(opener: Opener, leaf: Leaf?, innerBuilder: SendableInstantiator<Inner>) {
	        self.opener = opener
	        self.leaf = leaf
	        self.innerBuilder = innerBuilder
	    }
	    @Instantiated let opener: Opener
	    @Received(onlyIfAvailable: true) let leaf: Leaf?
	    @Instantiated let innerBuilder: SendableInstantiator<Inner>
	}
	@Instantiable
	public final class Inner: Instantiable, Sendable {
	    public init(leaf: Leaf) {
	        self.leaf = leaf
	    }
	    @Received let leaf: Leaf
	}
	@Instantiable
	public final class Opener: Instantiable, Sendable {
	    public init(leaf: SendableLazilyInstantiated<Leaf>, hubBuilder: SendableInstantiator<Hub>) {
	        self.leaf = leaf
	        self.hubBuilder = hubBuilder
	    }
	    @Instantiated let leaf: SendableLazilyInstantiated<Leaf>
	    @Instantiated let hubBuilder: SendableInstantiator<Hub>
	}
	@Instantiable
	public final class Leaf: Instantiable, Sendable {
	    public init() {}
	}
	"""

	private static let mockedSeamFixture = """
	import SafeDI

	@Instantiable(generateDependencyTree: true, generateMock: true)
	public final class Root: Instantiable {
	    public init(hub: Hub, otherHub: Hub) {
	        self.hub = hub
	        self.otherHub = otherHub
	    }
	    @Instantiated let hub: Hub
	    @Instantiated let otherHub: Hub
	}
	@Instantiable
	public final class Hub: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>) {
	        self.readerBuilder = readerBuilder
	    }
	    @Instantiated let readerBuilder: Instantiator<Reader>
	}
	@Instantiable
	public final class Reader: Instantiable {
	    public init(opener: Opener, leaf: Leaf?, inner: Inner) {
	        self.opener = opener
	        self.leaf = leaf
	        self.inner = inner
	    }
	    @Instantiated let opener: Opener
	    @Received(onlyIfAvailable: true) let leaf: Leaf?
	    @Instantiated let inner: Inner
	}
	@Instantiable
	public final class Inner: Instantiable {
	    public init(leaf: Leaf) {
	        self.leaf = leaf
	    }
	    @Received let leaf: Leaf
	}
	@Instantiable
	public final class Opener: Instantiable {
	    public init(leaf: LazilyInstantiated<Leaf>, hub: Hub) {
	        self.leaf = leaf
	        self.hub = hub
	    }
	    @Instantiated let leaf: LazilyInstantiated<Leaf>
	    @Instantiated let hub: Hub
	}
	@Instantiable
	public final class Leaf: Instantiable {
	    public init() {}
	}
	"""

	private static let revFixture = """
	import SafeDI

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }
	    @Instantiated let hub: Hub
	}
	@Instantiable
	public final class Hub: Instantiable {
	    public init(providerBuilder: Instantiator<Provider>, readerBuilder: Instantiator<Reader>) {
	        self.providerBuilder = providerBuilder
	        self.readerBuilder = readerBuilder
	    }
	    @Instantiated let providerBuilder: Instantiator<Provider>
	    @Instantiated let readerBuilder: Instantiator<Reader>
	}
	@Instantiable
	public final class Provider: Instantiable {
	    public init(leaf: Leaf, reader: Reader) {
	        self.leaf = leaf
	        self.reader = reader
	    }
	    @Instantiated let leaf: Leaf
	    @Instantiated let reader: Reader
	}
	@Instantiable
	public final class Reader: Instantiable {
	    public init(opener: Opener, leaf: Leaf?, innerBuilder: Instantiator<Inner>) {
	        self.opener = opener
	        self.leaf = leaf
	        self.innerBuilder = innerBuilder
	    }
	    @Instantiated let opener: Opener
	    @Received(onlyIfAvailable: true) let leaf: Leaf?
	    @Instantiated let innerBuilder: Instantiator<Inner>
	}
	@Instantiable
	public final class Inner: Instantiable {
	    public init(leaf: Leaf) {
	        self.leaf = leaf
	    }
	    @Received let leaf: Leaf
	}
	@Instantiable
	public final class Opener: Instantiable {
	    public init(leaf: LazilyInstantiated<Leaf>, hubBuilder: Instantiator<Hub>) {
	        self.leaf = leaf
	        self.hubBuilder = hubBuilder
	    }
	    @Instantiated let leaf: LazilyInstantiated<Leaf>
	    @Instantiated let hubBuilder: Instantiator<Hub>
	}
	@Instantiable
	public final class Leaf: Instantiable {
	    public init() {}
	}
	"""

	private static let renamedOnlyIfAvailableFixture = """
	import SafeDI

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }
	    @Instantiated let hub: Hub
	}
	@Instantiable
	public final class Hub: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>) {
	        self.readerBuilder = readerBuilder
	        self.providerBuilder = providerBuilder
	    }
	    @Instantiated let readerBuilder: Instantiator<Reader>
	    @Instantiated let providerBuilder: Instantiator<Provider>
	}
	@Instantiable
	public final class Provider: Instantiable {
	    public init(leaf: Leaf, reader: Reader) {
	        self.leaf = leaf
	        self.reader = reader
	    }
	    @Instantiated let leaf: Leaf
	    @Instantiated let reader: Reader
	}
	@Instantiable
	public final class Reader: Instantiable {
	    public init(opener: Opener, renamed: Leaf?, innerBuilder: Instantiator<Inner>) {
	        self.opener = opener
	        self.renamed = renamed
	        self.innerBuilder = innerBuilder
	    }
	    @Instantiated let opener: Opener
	    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) let renamed: Leaf?
	    @Instantiated let innerBuilder: Instantiator<Inner>
	}
	@Instantiable
	public final class Inner: Instantiable {
	    public init(leaf: Leaf) {
	        self.leaf = leaf
	    }
	    @Received let leaf: Leaf
	}
	@Instantiable
	public final class Opener: Instantiable {
	    public init(leaf: LazilyInstantiated<Leaf>, hubBuilder: Instantiator<Hub>) {
	        self.leaf = leaf
	        self.hubBuilder = hubBuilder
	    }
	    @Instantiated let leaf: LazilyInstantiated<Leaf>
	    @Instantiated let hubBuilder: Instantiator<Hub>
	}
	@Instantiable
	public final class Leaf: Instantiable {
	    public init() {}
	}
	"""

	private static let innerRenamedFixture = """
	import SafeDI

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }
	    @Instantiated let hub: Hub
	}
	@Instantiable
	public final class Hub: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>) {
	        self.readerBuilder = readerBuilder
	        self.providerBuilder = providerBuilder
	    }
	    @Instantiated let readerBuilder: Instantiator<Reader>
	    @Instantiated let providerBuilder: Instantiator<Provider>
	}
	@Instantiable
	public final class Provider: Instantiable {
	    public init(leaf: Leaf, reader: Reader) {
	        self.leaf = leaf
	        self.reader = reader
	    }
	    @Instantiated let leaf: Leaf
	    @Instantiated let reader: Reader
	}
	@Instantiable
	public final class Reader: Instantiable {
	    public init(opener: Opener, leaf: Leaf?, innerBuilder: Instantiator<Inner>) {
	        self.opener = opener
	        self.leaf = leaf
	        self.innerBuilder = innerBuilder
	    }
	    @Instantiated let opener: Opener
	    @Received(onlyIfAvailable: true) let leaf: Leaf?
	    @Instantiated let innerBuilder: Instantiator<Inner>
	}
	@Instantiable
	public final class Inner: Instantiable {
	    public init(renamed: Leaf) {
	        self.renamed = renamed
	    }
	    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self) let renamed: Leaf
	}
	@Instantiable
	public final class Opener: Instantiable {
	    public init(leaf: LazilyInstantiated<Leaf>, hubBuilder: Instantiator<Hub>) {
	        self.leaf = leaf
	        self.hubBuilder = hubBuilder
	    }
	    @Instantiated let leaf: LazilyInstantiated<Leaf>
	    @Instantiated let hubBuilder: Instantiator<Hub>
	}
	@Instantiable
	public final class Leaf: Instantiable {
	    public init() {}
	}
	"""

	private static let nestedLeafFixture = """
	import SafeDI

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }
	    @Instantiated let hub: Hub
	}
	@Instantiable
	public final class Hub: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>) {
	        self.readerBuilder = readerBuilder
	        self.providerBuilder = providerBuilder
	    }
	    @Instantiated let readerBuilder: Instantiator<Reader>
	    @Instantiated let providerBuilder: Instantiator<Provider>
	}
	@Instantiable
	public final class Provider: Instantiable {
	    public init(leaf: Space.Leaf, reader: Reader) {
	        self.leaf = leaf
	        self.reader = reader
	    }
	    @Instantiated let leaf: Space.Leaf
	    @Instantiated let reader: Reader
	}
	@Instantiable
	public final class Reader: Instantiable {
	    public init(opener: Opener, leaf: Space.Leaf?, innerBuilder: Instantiator<Inner>) {
	        self.opener = opener
	        self.leaf = leaf
	        self.innerBuilder = innerBuilder
	    }
	    @Instantiated let opener: Opener
	    @Received(onlyIfAvailable: true) let leaf: Space.Leaf?
	    @Instantiated let innerBuilder: Instantiator<Inner>
	}
	@Instantiable
	public final class Inner: Instantiable {
	    public init(leaf: Space.Leaf) {
	        self.leaf = leaf
	    }
	    @Received let leaf: Space.Leaf
	}
	@Instantiable
	public final class Opener: Instantiable {
	    public init(leaf: LazilyInstantiated<Space.Leaf>, hubBuilder: Instantiator<Hub>) {
	        self.leaf = leaf
	        self.hubBuilder = hubBuilder
	    }
	    @Instantiated let leaf: LazilyInstantiated<Space.Leaf>
	    @Instantiated let hubBuilder: Instantiator<Hub>
	}
	public enum Space {}
	extension Space {
	@Instantiable
	public final class Leaf: Instantiable {
	    public init() {}
	}

	}
	"""

	private static let readerRequiresFixture = """
	import SafeDI

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }
	    @Instantiated let hub: Hub
	}
	@Instantiable
	public final class Hub: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>) {
	        self.readerBuilder = readerBuilder
	        self.providerBuilder = providerBuilder
	    }
	    @Instantiated let readerBuilder: Instantiator<Reader>
	    @Instantiated let providerBuilder: Instantiator<Provider>
	}
	@Instantiable
	public final class Provider: Instantiable {
	    public init(leaf: Leaf, reader: Reader) {
	        self.leaf = leaf
	        self.reader = reader
	    }
	    @Instantiated let leaf: Leaf
	    @Instantiated let reader: Reader
	}
	@Instantiable
	public final class Reader: Instantiable {
	    public init(opener: Opener, leaf: Leaf, innerBuilder: Instantiator<Inner>) {
	        self.opener = opener
	        self.leaf = leaf
	        self.innerBuilder = innerBuilder
	    }
	    @Instantiated let opener: Opener
	    @Received let leaf: Leaf
	    @Instantiated let innerBuilder: Instantiator<Inner>
	}
	@Instantiable
	public final class Inner: Instantiable {
	    public init(leaf: Leaf) {
	        self.leaf = leaf
	    }
	    @Received let leaf: Leaf
	}
	@Instantiable
	public final class Opener: Instantiable {
	    public init(leaf: LazilyInstantiated<Leaf>, hubBuilder: Instantiator<Hub>) {
	        self.leaf = leaf
	        self.hubBuilder = hubBuilder
	    }
	    @Instantiated let leaf: LazilyInstantiated<Leaf>
	    @Instantiated let hubBuilder: Instantiator<Hub>
	}
	@Instantiable
	public final class Leaf: Instantiable {
	    public init() {}
	}
	"""

	private static let rootReceivesFixture = """
	import SafeDI

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable {
	    public init(hub: Hub, leaf: Leaf) {
	        self.hub = hub
	        self.leaf = leaf
	    }
	    @Instantiated let hub: Hub
	    @Received let leaf: Leaf
	}
	@Instantiable
	public final class Hub: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>) {
	        self.readerBuilder = readerBuilder
	        self.providerBuilder = providerBuilder
	    }
	    @Instantiated let readerBuilder: Instantiator<Reader>
	    @Instantiated let providerBuilder: Instantiator<Provider>
	}
	@Instantiable
	public final class Provider: Instantiable {
	    public init(leaf: Leaf, reader: Reader) {
	        self.leaf = leaf
	        self.reader = reader
	    }
	    @Instantiated let leaf: Leaf
	    @Instantiated let reader: Reader
	}
	@Instantiable
	public final class Reader: Instantiable {
	    public init(opener: Opener, leaf: Leaf?, innerBuilder: Instantiator<Inner>) {
	        self.opener = opener
	        self.leaf = leaf
	        self.innerBuilder = innerBuilder
	    }
	    @Instantiated let opener: Opener
	    @Received(onlyIfAvailable: true) let leaf: Leaf?
	    @Instantiated let innerBuilder: Instantiator<Inner>
	}
	@Instantiable
	public final class Inner: Instantiable {
	    public init(leaf: Leaf) {
	        self.leaf = leaf
	    }
	    @Received let leaf: Leaf
	}
	@Instantiable
	public final class Opener: Instantiable {
	    public init(leaf: LazilyInstantiated<Leaf>, hubBuilder: Instantiator<Hub>) {
	        self.leaf = leaf
	        self.hubBuilder = hubBuilder
	    }
	    @Instantiated let leaf: LazilyInstantiated<Leaf>
	    @Instantiated let hubBuilder: Instantiator<Hub>
	}
	@Instantiable
	public final class Leaf: Instantiable {
	    public init() {}
	}
	"""

	private static let noLoopFixture = """
	import SafeDI

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }
	    @Instantiated let hub: Hub
	}
	@Instantiable
	public final class Hub: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>) {
	        self.readerBuilder = readerBuilder
	        self.providerBuilder = providerBuilder
	    }
	    @Instantiated let readerBuilder: Instantiator<Reader>
	    @Instantiated let providerBuilder: Instantiator<Provider>
	}
	@Instantiable
	public final class Provider: Instantiable {
	    public init(leaf: Leaf, reader: Reader) {
	        self.leaf = leaf
	        self.reader = reader
	    }
	    @Instantiated let leaf: Leaf
	    @Instantiated let reader: Reader
	}
	@Instantiable
	public final class Reader: Instantiable {
	    public init(opener: Opener, leaf: Leaf?, innerBuilder: Instantiator<Inner>) {
	        self.opener = opener
	        self.leaf = leaf
	        self.innerBuilder = innerBuilder
	    }
	    @Instantiated let opener: Opener
	    @Received(onlyIfAvailable: true) let leaf: Leaf?
	    @Instantiated let innerBuilder: Instantiator<Inner>
	}
	@Instantiable
	public final class Inner: Instantiable {
	    public init(leaf: Leaf) {
	        self.leaf = leaf
	    }
	    @Received let leaf: Leaf
	}
	@Instantiable
	public final class Opener: Instantiable {
	    public init(leaf: LazilyInstantiated<Leaf>) {
	        self.leaf = leaf
	    }
	    @Instantiated let leaf: LazilyInstantiated<Leaf>
	}
	@Instantiable
	public final class Leaf: Instantiable {
	    public init() {}
	}
	"""

	/// `count` copies of `fixture`, each with its own types: copy `index` suffixes each type's name with `index`.
	private static func copies(_ count: Int, of fixture: String) -> String {
		let typeNames = ["Root", "Hub", "Provider", "Reader", "Inner", "Opener", "Leaf"]
		let declarations = fixture.replacingOccurrences(of: "import SafeDI\n", with: "")
		return "import SafeDI\n" + (0..<count).map { index in
			typeNames.reduce(declarations) { copy, name in
				copy.replacingOccurrences(of: "\\b\(name)\\b", with: "\(name)\(index)", options: .regularExpression)
			}
		}.joined(separator: "\n")
	}

	/// `fixture` whose `Inner` also requires `extra0` to `extra{width - 1}`, each an `Extra` type of its own.
	private static func widened(_ width: Int, _ fixture: String) -> String {
		let labels = (0..<width).map { "extra\($0)" }
		let parameters = labels.enumerated().map { ", \($1): Extra\($0)" }.joined()
		let assignments = labels.map { "\n        self.\($0) = \($0)" }.joined()
		let receives = labels.enumerated().map { "\n    @Received let \($1): Extra\($0)" }.joined()
		let extras = (0..<width).map { "\n@Instantiable\npublic final class Extra\($0): Instantiable {\n    public init() {}\n}" }.joined()
		return fixture
			.replacingOccurrences(of: "public init(leaf: Leaf) {\n        self.leaf = leaf", with: "public init(leaf: Leaf\(parameters)) {\n        self.leaf = leaf\(assignments)")
			.replacingOccurrences(of: "    @Received let leaf: Leaf\n}", with: "    @Received let leaf: Leaf\(receives)\n}") + extras
	}
}
