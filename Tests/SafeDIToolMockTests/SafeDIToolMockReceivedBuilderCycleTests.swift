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

/// A mock builds a loop of instantiators that receive one another as production does: each builder function on the loop
/// starts by wrapping again the functions of the members its tree receives inside the loop, and reads its own override,
/// so a type built through a wrapper made again is built by the same override. A mock that promotes a received
/// instantiator whose tree receives another instantiator back builds both as a loop at the mock root.
struct SafeDIToolMockReceivedBuilderCycleTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests – A root's mock

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsEachOtherBuilderInsideEachFunction_whenRootsBuildersReceiveEachOther() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true, generateMock: true)", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("A", "@Received let bBuilder: Instantiator<B>"),
			Self.type("B", "@Received let aBuilder: Instantiator<A>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            aBuilder: ((Instantiator<B>) -> A)? = nil,
			            bBuilder: ((Instantiator<A>) -> B)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                aBuilder: aBuilder,
			                bBuilder: bBuilder
			            )
			        }

			        var aBuilder: ((Instantiator<B>) -> A)? { __safeDI_storage.aBuilder }
			        var bBuilder: ((Instantiator<A>) -> B)? { __safeDI_storage.bBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                aBuilder: ((Instantiator<B>) -> A)?,
			                bBuilder: ((Instantiator<A>) -> B)?
			            ) {
			                self.aBuilder = aBuilder
			                self.bBuilder = bBuilder
			            }

			            let aBuilder: ((Instantiator<B>) -> A)?
			            let bBuilder: ((Instantiator<A>) -> B)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_aBuilder() -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            return if let safeDIBuilder = safeDIOverrides.aBuilder { safeDIBuilder(bBuilder) } else { A(bBuilder: bBuilder) }
			        }
			        func __safeDI_bBuilder() -> B {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return if let safeDIBuilder = safeDIOverrides.bBuilder { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			        return Root(aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_emitsEachLoopAsItsOwnUnit_whenRootBuildsTwoLoopsOfBuildersOneAfterTheOther() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true, generateMock: true)", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>", "@Instantiated let cBuilder: Instantiator<C>", "@Instantiated let dBuilder: Instantiator<D>"),
			Self.type("A", "@Received let bBuilder: Instantiator<B>"),
			Self.type("B", "@Received let aBuilder: Instantiator<A>"),
			Self.type("C", "@Received let dBuilder: Instantiator<D>"),
			Self.type("D", "@Received let cBuilder: Instantiator<C>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            aBuilder: ((Instantiator<B>) -> A)? = nil,
			            bBuilder: ((Instantiator<A>) -> B)? = nil,
			            cBuilder: ((Instantiator<D>) -> C)? = nil,
			            dBuilder: ((Instantiator<C>) -> D)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                aBuilder: aBuilder,
			                bBuilder: bBuilder,
			                cBuilder: cBuilder,
			                dBuilder: dBuilder
			            )
			        }

			        var aBuilder: ((Instantiator<B>) -> A)? { __safeDI_storage.aBuilder }
			        var bBuilder: ((Instantiator<A>) -> B)? { __safeDI_storage.bBuilder }
			        var cBuilder: ((Instantiator<D>) -> C)? { __safeDI_storage.cBuilder }
			        var dBuilder: ((Instantiator<C>) -> D)? { __safeDI_storage.dBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                aBuilder: ((Instantiator<B>) -> A)?,
			                bBuilder: ((Instantiator<A>) -> B)?,
			                cBuilder: ((Instantiator<D>) -> C)?,
			                dBuilder: ((Instantiator<C>) -> D)?
			            ) {
			                self.aBuilder = aBuilder
			                self.bBuilder = bBuilder
			                self.cBuilder = cBuilder
			                self.dBuilder = dBuilder
			            }

			            let aBuilder: ((Instantiator<B>) -> A)?
			            let bBuilder: ((Instantiator<A>) -> B)?
			            let cBuilder: ((Instantiator<D>) -> C)?
			            let dBuilder: ((Instantiator<C>) -> D)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_aBuilder() -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            return if let safeDIBuilder = safeDIOverrides.aBuilder { safeDIBuilder(bBuilder) } else { A(bBuilder: bBuilder) }
			        }
			        func __safeDI_bBuilder() -> B {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return if let safeDIBuilder = safeDIOverrides.bBuilder { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			        func __safeDI_cBuilder() -> C {
			            let dBuilder = Instantiator<D>(__safeDI_dBuilder)
			            return if let safeDIBuilder = safeDIOverrides.cBuilder { safeDIBuilder(dBuilder) } else { C(dBuilder: dBuilder) }
			        }
			        func __safeDI_dBuilder() -> D {
			            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
			            return if let safeDIBuilder = safeDIOverrides.dBuilder { safeDIBuilder(cBuilder) } else { D(cBuilder: cBuilder) }
			        }
			        let cBuilder = Instantiator<C>(__safeDI_cBuilder)
			        let dBuilder = Instantiator<D>(__safeDI_dBuilder)
			        return Root(aBuilder: aBuilder, bBuilder: bBuilder, cBuilder: cBuilder, dBuilder: dBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_growsByTheSameLinesForEachScreen_whenRootsErasedScreenBuildersOpenOneAnother() async throws {
		// Each screen's builder function wraps again only the three builders its screen receives, so the root's mock holds a
		// fixed number of lines for each screen, as production does.
		let output = try await executeSafeDIToolTest(swiftFileContent: Self.screensOpeningOneAnother(screenCount: 24), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            s0Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil,
			            s1Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil,
			            s2Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil,
			            s3Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil,
			            s4Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil,
			            s5Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil,
			            s6Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil,
			            s7Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil,
			            s8Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil,
			            s9Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil,
			            s10Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil,
			            s11Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil,
			            s12Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil,
			            s13Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil,
			            s14Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil,
			            s15Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil,
			            s16Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil,
			            s17Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil,
			            s18Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil,
			            s19Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil,
			            s20Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil,
			            s21Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil,
			            s22Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil,
			            s23Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                s0Builder: s0Builder,
			                s1Builder: s1Builder,
			                s2Builder: s2Builder,
			                s3Builder: s3Builder,
			                s4Builder: s4Builder,
			                s5Builder: s5Builder,
			                s6Builder: s6Builder,
			                s7Builder: s7Builder,
			                s8Builder: s8Builder,
			                s9Builder: s9Builder,
			                s10Builder: s10Builder,
			                s11Builder: s11Builder,
			                s12Builder: s12Builder,
			                s13Builder: s13Builder,
			                s14Builder: s14Builder,
			                s15Builder: s15Builder,
			                s16Builder: s16Builder,
			                s17Builder: s17Builder,
			                s18Builder: s18Builder,
			                s19Builder: s19Builder,
			                s20Builder: s20Builder,
			                s21Builder: s21Builder,
			                s22Builder: s22Builder,
			                s23Builder: s23Builder
			            )
			        }

			        var s0Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s0Builder }
			        var s1Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s1Builder }
			        var s2Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s2Builder }
			        var s3Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s3Builder }
			        var s4Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s4Builder }
			        var s5Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s5Builder }
			        var s6Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s6Builder }
			        var s7Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s7Builder }
			        var s8Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s8Builder }
			        var s9Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s9Builder }
			        var s10Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s10Builder }
			        var s11Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s11Builder }
			        var s12Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s12Builder }
			        var s13Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s13Builder }
			        var s14Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s14Builder }
			        var s15Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s15Builder }
			        var s16Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s16Builder }
			        var s17Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s17Builder }
			        var s18Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s18Builder }
			        var s19Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s19Builder }
			        var s20Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s20Builder }
			        var s21Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s21Builder }
			        var s22Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s22Builder }
			        var s23Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)? { __safeDI_storage.s23Builder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                s0Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?,
			                s1Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?,
			                s2Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?,
			                s3Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?,
			                s4Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?,
			                s5Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?,
			                s6Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?,
			                s7Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?,
			                s8Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?,
			                s9Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?,
			                s10Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?,
			                s11Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?,
			                s12Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?,
			                s13Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?,
			                s14Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?,
			                s15Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?,
			                s16Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?,
			                s17Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?,
			                s18Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?,
			                s19Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?,
			                s20Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?,
			                s21Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?,
			                s22Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?,
			                s23Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            ) {
			                self.s0Builder = s0Builder
			                self.s1Builder = s1Builder
			                self.s2Builder = s2Builder
			                self.s3Builder = s3Builder
			                self.s4Builder = s4Builder
			                self.s5Builder = s5Builder
			                self.s6Builder = s6Builder
			                self.s7Builder = s7Builder
			                self.s8Builder = s8Builder
			                self.s9Builder = s9Builder
			                self.s10Builder = s10Builder
			                self.s11Builder = s11Builder
			                self.s12Builder = s12Builder
			                self.s13Builder = s13Builder
			                self.s14Builder = s14Builder
			                self.s15Builder = s15Builder
			                self.s16Builder = s16Builder
			                self.s17Builder = s17Builder
			                self.s18Builder = s18Builder
			                self.s19Builder = s19Builder
			                self.s20Builder = s20Builder
			                self.s21Builder = s21Builder
			                self.s22Builder = s22Builder
			                self.s23Builder = s23Builder
			            }

			            let s0Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            let s1Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            let s2Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            let s3Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            let s4Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            let s5Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            let s6Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            let s7Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            let s8Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            let s9Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            let s10Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            let s11Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            let s12Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            let s13Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            let s14Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            let s15Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            let s16Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            let s17Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            let s18Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            let s19Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            let s20Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            let s21Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            let s22Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			            let s23Builder: ((ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>, ErasedInstantiator<(), any Screen>) -> any Screen)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_s0Builder() -> any Screen {
			            let s1Builder = ErasedInstantiator<(), any Screen>(__safeDI_s1Builder)
			            let s2Builder = ErasedInstantiator<(), any Screen>(__safeDI_s2Builder)
			            let s5Builder = ErasedInstantiator<(), any Screen>(__safeDI_s5Builder)
			            return if let safeDIBuilder = safeDIOverrides.s0Builder { safeDIBuilder(s1Builder, s2Builder, s5Builder) } else { S0(s1Builder: s1Builder, s2Builder: s2Builder, s5Builder: s5Builder) }
			        }
			        func __safeDI_s1Builder() -> any Screen {
			            let s2Builder = ErasedInstantiator<(), any Screen>(__safeDI_s2Builder)
			            let s3Builder = ErasedInstantiator<(), any Screen>(__safeDI_s3Builder)
			            let s6Builder = ErasedInstantiator<(), any Screen>(__safeDI_s6Builder)
			            return if let safeDIBuilder = safeDIOverrides.s1Builder { safeDIBuilder(s2Builder, s3Builder, s6Builder) } else { S1(s2Builder: s2Builder, s3Builder: s3Builder, s6Builder: s6Builder) }
			        }
			        func __safeDI_s2Builder() -> any Screen {
			            let s3Builder = ErasedInstantiator<(), any Screen>(__safeDI_s3Builder)
			            let s4Builder = ErasedInstantiator<(), any Screen>(__safeDI_s4Builder)
			            let s7Builder = ErasedInstantiator<(), any Screen>(__safeDI_s7Builder)
			            return if let safeDIBuilder = safeDIOverrides.s2Builder { safeDIBuilder(s3Builder, s4Builder, s7Builder) } else { S2(s3Builder: s3Builder, s4Builder: s4Builder, s7Builder: s7Builder) }
			        }
			        func __safeDI_s3Builder() -> any Screen {
			            let s4Builder = ErasedInstantiator<(), any Screen>(__safeDI_s4Builder)
			            let s5Builder = ErasedInstantiator<(), any Screen>(__safeDI_s5Builder)
			            let s8Builder = ErasedInstantiator<(), any Screen>(__safeDI_s8Builder)
			            return if let safeDIBuilder = safeDIOverrides.s3Builder { safeDIBuilder(s4Builder, s5Builder, s8Builder) } else { S3(s4Builder: s4Builder, s5Builder: s5Builder, s8Builder: s8Builder) }
			        }
			        func __safeDI_s4Builder() -> any Screen {
			            let s5Builder = ErasedInstantiator<(), any Screen>(__safeDI_s5Builder)
			            let s6Builder = ErasedInstantiator<(), any Screen>(__safeDI_s6Builder)
			            let s9Builder = ErasedInstantiator<(), any Screen>(__safeDI_s9Builder)
			            return if let safeDIBuilder = safeDIOverrides.s4Builder { safeDIBuilder(s5Builder, s6Builder, s9Builder) } else { S4(s5Builder: s5Builder, s6Builder: s6Builder, s9Builder: s9Builder) }
			        }
			        func __safeDI_s5Builder() -> any Screen {
			            let s6Builder = ErasedInstantiator<(), any Screen>(__safeDI_s6Builder)
			            let s7Builder = ErasedInstantiator<(), any Screen>(__safeDI_s7Builder)
			            let s10Builder = ErasedInstantiator<(), any Screen>(__safeDI_s10Builder)
			            return if let safeDIBuilder = safeDIOverrides.s5Builder { safeDIBuilder(s6Builder, s7Builder, s10Builder) } else { S5(s6Builder: s6Builder, s7Builder: s7Builder, s10Builder: s10Builder) }
			        }
			        func __safeDI_s6Builder() -> any Screen {
			            let s7Builder = ErasedInstantiator<(), any Screen>(__safeDI_s7Builder)
			            let s8Builder = ErasedInstantiator<(), any Screen>(__safeDI_s8Builder)
			            let s11Builder = ErasedInstantiator<(), any Screen>(__safeDI_s11Builder)
			            return if let safeDIBuilder = safeDIOverrides.s6Builder { safeDIBuilder(s7Builder, s8Builder, s11Builder) } else { S6(s7Builder: s7Builder, s8Builder: s8Builder, s11Builder: s11Builder) }
			        }
			        func __safeDI_s7Builder() -> any Screen {
			            let s8Builder = ErasedInstantiator<(), any Screen>(__safeDI_s8Builder)
			            let s9Builder = ErasedInstantiator<(), any Screen>(__safeDI_s9Builder)
			            let s12Builder = ErasedInstantiator<(), any Screen>(__safeDI_s12Builder)
			            return if let safeDIBuilder = safeDIOverrides.s7Builder { safeDIBuilder(s8Builder, s9Builder, s12Builder) } else { S7(s8Builder: s8Builder, s9Builder: s9Builder, s12Builder: s12Builder) }
			        }
			        func __safeDI_s8Builder() -> any Screen {
			            let s9Builder = ErasedInstantiator<(), any Screen>(__safeDI_s9Builder)
			            let s10Builder = ErasedInstantiator<(), any Screen>(__safeDI_s10Builder)
			            let s13Builder = ErasedInstantiator<(), any Screen>(__safeDI_s13Builder)
			            return if let safeDIBuilder = safeDIOverrides.s8Builder { safeDIBuilder(s9Builder, s10Builder, s13Builder) } else { S8(s9Builder: s9Builder, s10Builder: s10Builder, s13Builder: s13Builder) }
			        }
			        func __safeDI_s9Builder() -> any Screen {
			            let s10Builder = ErasedInstantiator<(), any Screen>(__safeDI_s10Builder)
			            let s11Builder = ErasedInstantiator<(), any Screen>(__safeDI_s11Builder)
			            let s14Builder = ErasedInstantiator<(), any Screen>(__safeDI_s14Builder)
			            return if let safeDIBuilder = safeDIOverrides.s9Builder { safeDIBuilder(s10Builder, s11Builder, s14Builder) } else { S9(s10Builder: s10Builder, s11Builder: s11Builder, s14Builder: s14Builder) }
			        }
			        func __safeDI_s10Builder() -> any Screen {
			            let s11Builder = ErasedInstantiator<(), any Screen>(__safeDI_s11Builder)
			            let s12Builder = ErasedInstantiator<(), any Screen>(__safeDI_s12Builder)
			            let s15Builder = ErasedInstantiator<(), any Screen>(__safeDI_s15Builder)
			            return if let safeDIBuilder = safeDIOverrides.s10Builder { safeDIBuilder(s11Builder, s12Builder, s15Builder) } else { S10(s11Builder: s11Builder, s12Builder: s12Builder, s15Builder: s15Builder) }
			        }
			        func __safeDI_s11Builder() -> any Screen {
			            let s12Builder = ErasedInstantiator<(), any Screen>(__safeDI_s12Builder)
			            let s13Builder = ErasedInstantiator<(), any Screen>(__safeDI_s13Builder)
			            let s16Builder = ErasedInstantiator<(), any Screen>(__safeDI_s16Builder)
			            return if let safeDIBuilder = safeDIOverrides.s11Builder { safeDIBuilder(s12Builder, s13Builder, s16Builder) } else { S11(s12Builder: s12Builder, s13Builder: s13Builder, s16Builder: s16Builder) }
			        }
			        func __safeDI_s12Builder() -> any Screen {
			            let s13Builder = ErasedInstantiator<(), any Screen>(__safeDI_s13Builder)
			            let s14Builder = ErasedInstantiator<(), any Screen>(__safeDI_s14Builder)
			            let s17Builder = ErasedInstantiator<(), any Screen>(__safeDI_s17Builder)
			            return if let safeDIBuilder = safeDIOverrides.s12Builder { safeDIBuilder(s13Builder, s14Builder, s17Builder) } else { S12(s13Builder: s13Builder, s14Builder: s14Builder, s17Builder: s17Builder) }
			        }
			        func __safeDI_s13Builder() -> any Screen {
			            let s14Builder = ErasedInstantiator<(), any Screen>(__safeDI_s14Builder)
			            let s15Builder = ErasedInstantiator<(), any Screen>(__safeDI_s15Builder)
			            let s18Builder = ErasedInstantiator<(), any Screen>(__safeDI_s18Builder)
			            return if let safeDIBuilder = safeDIOverrides.s13Builder { safeDIBuilder(s14Builder, s15Builder, s18Builder) } else { S13(s14Builder: s14Builder, s15Builder: s15Builder, s18Builder: s18Builder) }
			        }
			        func __safeDI_s14Builder() -> any Screen {
			            let s15Builder = ErasedInstantiator<(), any Screen>(__safeDI_s15Builder)
			            let s16Builder = ErasedInstantiator<(), any Screen>(__safeDI_s16Builder)
			            let s19Builder = ErasedInstantiator<(), any Screen>(__safeDI_s19Builder)
			            return if let safeDIBuilder = safeDIOverrides.s14Builder { safeDIBuilder(s15Builder, s16Builder, s19Builder) } else { S14(s15Builder: s15Builder, s16Builder: s16Builder, s19Builder: s19Builder) }
			        }
			        func __safeDI_s15Builder() -> any Screen {
			            let s16Builder = ErasedInstantiator<(), any Screen>(__safeDI_s16Builder)
			            let s17Builder = ErasedInstantiator<(), any Screen>(__safeDI_s17Builder)
			            let s20Builder = ErasedInstantiator<(), any Screen>(__safeDI_s20Builder)
			            return if let safeDIBuilder = safeDIOverrides.s15Builder { safeDIBuilder(s16Builder, s17Builder, s20Builder) } else { S15(s16Builder: s16Builder, s17Builder: s17Builder, s20Builder: s20Builder) }
			        }
			        func __safeDI_s16Builder() -> any Screen {
			            let s17Builder = ErasedInstantiator<(), any Screen>(__safeDI_s17Builder)
			            let s18Builder = ErasedInstantiator<(), any Screen>(__safeDI_s18Builder)
			            let s21Builder = ErasedInstantiator<(), any Screen>(__safeDI_s21Builder)
			            return if let safeDIBuilder = safeDIOverrides.s16Builder { safeDIBuilder(s17Builder, s18Builder, s21Builder) } else { S16(s17Builder: s17Builder, s18Builder: s18Builder, s21Builder: s21Builder) }
			        }
			        func __safeDI_s17Builder() -> any Screen {
			            let s18Builder = ErasedInstantiator<(), any Screen>(__safeDI_s18Builder)
			            let s19Builder = ErasedInstantiator<(), any Screen>(__safeDI_s19Builder)
			            let s22Builder = ErasedInstantiator<(), any Screen>(__safeDI_s22Builder)
			            return if let safeDIBuilder = safeDIOverrides.s17Builder { safeDIBuilder(s18Builder, s19Builder, s22Builder) } else { S17(s18Builder: s18Builder, s19Builder: s19Builder, s22Builder: s22Builder) }
			        }
			        func __safeDI_s18Builder() -> any Screen {
			            let s19Builder = ErasedInstantiator<(), any Screen>(__safeDI_s19Builder)
			            let s20Builder = ErasedInstantiator<(), any Screen>(__safeDI_s20Builder)
			            let s23Builder = ErasedInstantiator<(), any Screen>(__safeDI_s23Builder)
			            return if let safeDIBuilder = safeDIOverrides.s18Builder { safeDIBuilder(s19Builder, s20Builder, s23Builder) } else { S18(s19Builder: s19Builder, s20Builder: s20Builder, s23Builder: s23Builder) }
			        }
			        func __safeDI_s19Builder() -> any Screen {
			            let s20Builder = ErasedInstantiator<(), any Screen>(__safeDI_s20Builder)
			            let s21Builder = ErasedInstantiator<(), any Screen>(__safeDI_s21Builder)
			            let s0Builder = ErasedInstantiator<(), any Screen>(__safeDI_s0Builder)
			            return if let safeDIBuilder = safeDIOverrides.s19Builder { safeDIBuilder(s20Builder, s21Builder, s0Builder) } else { S19(s20Builder: s20Builder, s21Builder: s21Builder, s0Builder: s0Builder) }
			        }
			        func __safeDI_s20Builder() -> any Screen {
			            let s21Builder = ErasedInstantiator<(), any Screen>(__safeDI_s21Builder)
			            let s22Builder = ErasedInstantiator<(), any Screen>(__safeDI_s22Builder)
			            let s1Builder = ErasedInstantiator<(), any Screen>(__safeDI_s1Builder)
			            return if let safeDIBuilder = safeDIOverrides.s20Builder { safeDIBuilder(s21Builder, s22Builder, s1Builder) } else { S20(s21Builder: s21Builder, s22Builder: s22Builder, s1Builder: s1Builder) }
			        }
			        func __safeDI_s21Builder() -> any Screen {
			            let s22Builder = ErasedInstantiator<(), any Screen>(__safeDI_s22Builder)
			            let s23Builder = ErasedInstantiator<(), any Screen>(__safeDI_s23Builder)
			            let s2Builder = ErasedInstantiator<(), any Screen>(__safeDI_s2Builder)
			            return if let safeDIBuilder = safeDIOverrides.s21Builder { safeDIBuilder(s22Builder, s23Builder, s2Builder) } else { S21(s22Builder: s22Builder, s23Builder: s23Builder, s2Builder: s2Builder) }
			        }
			        func __safeDI_s22Builder() -> any Screen {
			            let s23Builder = ErasedInstantiator<(), any Screen>(__safeDI_s23Builder)
			            let s0Builder = ErasedInstantiator<(), any Screen>(__safeDI_s0Builder)
			            let s3Builder = ErasedInstantiator<(), any Screen>(__safeDI_s3Builder)
			            return if let safeDIBuilder = safeDIOverrides.s22Builder { safeDIBuilder(s23Builder, s0Builder, s3Builder) } else { S22(s23Builder: s23Builder, s0Builder: s0Builder, s3Builder: s3Builder) }
			        }
			        func __safeDI_s23Builder() -> any Screen {
			            let s0Builder = ErasedInstantiator<(), any Screen>(__safeDI_s0Builder)
			            let s1Builder = ErasedInstantiator<(), any Screen>(__safeDI_s1Builder)
			            let s4Builder = ErasedInstantiator<(), any Screen>(__safeDI_s4Builder)
			            return if let safeDIBuilder = safeDIOverrides.s23Builder { safeDIBuilder(s0Builder, s1Builder, s4Builder) } else { S23(s0Builder: s0Builder, s1Builder: s1Builder, s4Builder: s4Builder) }
			        }
			        let s0Builder = ErasedInstantiator<(), any Screen>(__safeDI_s0Builder)
			        let s1Builder = ErasedInstantiator<(), any Screen>(__safeDI_s1Builder)
			        let s2Builder = ErasedInstantiator<(), any Screen>(__safeDI_s2Builder)
			        let s3Builder = ErasedInstantiator<(), any Screen>(__safeDI_s3Builder)
			        let s4Builder = ErasedInstantiator<(), any Screen>(__safeDI_s4Builder)
			        let s5Builder = ErasedInstantiator<(), any Screen>(__safeDI_s5Builder)
			        let s6Builder = ErasedInstantiator<(), any Screen>(__safeDI_s6Builder)
			        let s7Builder = ErasedInstantiator<(), any Screen>(__safeDI_s7Builder)
			        let s8Builder = ErasedInstantiator<(), any Screen>(__safeDI_s8Builder)
			        let s9Builder = ErasedInstantiator<(), any Screen>(__safeDI_s9Builder)
			        let s10Builder = ErasedInstantiator<(), any Screen>(__safeDI_s10Builder)
			        let s11Builder = ErasedInstantiator<(), any Screen>(__safeDI_s11Builder)
			        let s12Builder = ErasedInstantiator<(), any Screen>(__safeDI_s12Builder)
			        let s13Builder = ErasedInstantiator<(), any Screen>(__safeDI_s13Builder)
			        let s14Builder = ErasedInstantiator<(), any Screen>(__safeDI_s14Builder)
			        let s15Builder = ErasedInstantiator<(), any Screen>(__safeDI_s15Builder)
			        let s16Builder = ErasedInstantiator<(), any Screen>(__safeDI_s16Builder)
			        let s17Builder = ErasedInstantiator<(), any Screen>(__safeDI_s17Builder)
			        let s18Builder = ErasedInstantiator<(), any Screen>(__safeDI_s18Builder)
			        let s19Builder = ErasedInstantiator<(), any Screen>(__safeDI_s19Builder)
			        let s20Builder = ErasedInstantiator<(), any Screen>(__safeDI_s20Builder)
			        let s21Builder = ErasedInstantiator<(), any Screen>(__safeDI_s21Builder)
			        let s22Builder = ErasedInstantiator<(), any Screen>(__safeDI_s22Builder)
			        let s23Builder = ErasedInstantiator<(), any Screen>(__safeDI_s23Builder)
			        return Root(s0Builder: s0Builder, s1Builder: s1Builder, s2Builder: s2Builder, s3Builder: s3Builder, s4Builder: s4Builder, s5Builder: s5Builder, s6Builder: s6Builder, s7Builder: s7Builder, s8Builder: s8Builder, s9Builder: s9Builder, s10Builder: s10Builder, s11Builder: s11Builder, s12Builder: s12Builder, s13Builder: s13Builder, s14Builder: s14Builder, s15Builder: s15Builder, s16Builder: s16Builder, s17Builder: s17Builder, s18Builder: s18Builder, s19Builder: s19Builder, s20Builder: s20Builder, s21Builder: s21Builder, s22Builder: s22Builder, s23Builder: s23Builder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWhatProductionBuilds_whenLoopMemberFunctionTakesCycleParameter() async throws {
		let fixture = Self.loopMemberTakingCycleParameterFixture
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		try await expectMockBuildsWhatProductionBuilds(fixture: fixture, output: output)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsTheCycleTheBindingOfItsOwnDeclaration_whenTwoRoutesEnterTheTypeThatInstantiatesALabelTheMockNamesApart() async throws {
		// `T5` instantiates `t1`, which the mock names apart as `t1_Unbuildable` beside the root's flat `t1`, and closes the
		// cycle on `T0`, whose `T1` receives `t1`: each of the two routes into `T5` hands the cycle its own `t1_Unbuildable`,
		// as 2.4.5 does, never the root's `t1`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class T0: Instantiable, Sendable {
					public init(t1Builder: SendableInstantiator<T1>) {
						self.t1Builder = t1Builder
					}

					@Instantiated let t1Builder: SendableInstantiator<T1>
				}

				@Instantiable
				public final class T1: Instantiable, Sendable {
					public init(t5Builder: SendableInstantiator<T5>, anyT5Builder: SendableErasedInstantiator<(), AnyT5>, t1: Unbuildable) {
						self.t5Builder = t5Builder
						self.anyT5Builder = anyT5Builder
						self.t1 = t1
					}

					@Instantiated let t5Builder: SendableInstantiator<T5>
					@Instantiated(fulfilledByType: "T5", erasedToConcreteExistential: true) let anyT5Builder: SendableErasedInstantiator<(), AnyT5>
					@Received let t1: Unbuildable
				}

				@Instantiable
				public final class T5: Instantiable, Sendable {
					public init(t0Builder: SendableInstantiator<T0>, t1: Unbuildable) {
						self.t0Builder = t0Builder
						self.t1 = t1
					}

					@Instantiated let t0Builder: SendableInstantiator<T0>
					@Instantiated let t1: Unbuildable
				}

				public final class AnyT5: Sendable {
					public init(_ value: T5) {
						self.value = value
					}

					public let value: T5
				}

				public final class Unbuildable: Sendable {}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles == [
			"T0+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension T0 {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            t1Builder: T1.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                t1Builder: t1Builder
			            )
			        }

			        var t1Builder: T1.SafeDIMockConfiguration { __safeDI_storage.t1Builder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                t1Builder: T1.SafeDIMockConfiguration
			            ) {
			                self.t1Builder = t1Builder
			            }

			            let t1Builder: T1.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        t1: Unbuildable,
			        t1_Unbuildable: @autoclosure @escaping @Sendable () -> Unbuildable,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> T0 {
			        let __safeDI_t1_Unbuildable = t1_Unbuildable
			        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
			            let configuration: Configuration
			        }
			        nonisolated final class __safeDI_Place: Sendable {
			            let slot: Int?
			            let isNearestOfType: Bool
			            let configured: any Sendable
			            let above: __safeDI_Place?
			            let jump: __safeDI_Place?
			            let nearestOfTypeAbove: __safeDI_Place?
			            let configuredType: ObjectIdentifier
			            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
			            let depth: Int
			            let isLeftOut: Bool
			            let entered0: UInt64
			            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, isLeftOut: Bool, above: __safeDI_Place?) {
			                self.slot = slot
			                self.isNearestOfType = isNearestOfType
			                self.configured = configured
			                self.above = above
			                self.isLeftOut = isLeftOut
			                let depthAbove = above?.depth ?? 0
			                let near = above?.jump
			                let nearDepth = near?.depth ?? 0
			                depth = depthAbove + 1
			                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
			                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
			                nearestOfTypeAbove = nearestAbove
			                configuredType = ObjectIdentifier(type(of: configured))
			                if isNearestOfType, let nearestAbove {
			                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
			                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
			                    nearestOfEachTypeAbove = nearestOfEachType
			                } else {
			                    nearestOfEachTypeAbove = [:]
			                }
			                let word = slot.map { $0 >> 6 } ?? -1
			                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
			                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
			            }
			            func has(_ slot: Int) -> Bool {
			                let bit: UInt64 = 1 << UInt64(slot & 63)
			                switch slot >> 6 {
			                case 0: return entered0 & bit != 0
			                default: return false
			                }
			            }
			        }
			        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
			            let configuration: Configuration
			            var top: __safeDI_Place?
			            var isLeftOut = false
			            var leavingOut: __safeDI_Entered<Configuration> { .init(configuration: configuration, top: top, isLeftOut: true) }
			            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
			                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
			                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
			                if let candidate = place, candidate.configuredType != type {
			                    place = candidate.nearestOfEachTypeAbove[type]
			                }
			                guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
			                return found.configuration
			            }
			            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
			                if var place = top, place.has(slot) {
			                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
			                        place = next
			                    }
			                    if let found = place.configured as? __safeDI_Configured<Handed> {
			                        return .init(configuration: place.isLeftOut && isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)
			                    }
			                }
			                if nearestOfType, let nearest = nearest(Handed.self) {
			                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), isLeftOut: false, above: top))
			                }
			                let configuration = handed()
			                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
			            }
			            func enteringFieldFirst<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, ownFieldLeftOut: Bool = false) -> __safeDI_Entered<Handed> {
			                if var place = top, place.has(slot) {
			                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
			                        place = next
			                    }
			                    if let found = place.configured as? __safeDI_Configured<Handed> {
			                        return .init(configuration: place.isLeftOut && isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)
			                    }
			                }
			                let leftOut = ownFieldLeftOut || self.isLeftOut
			                if leftOut, let nearest = nearest(Handed.self) {
			                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), isLeftOut: false, above: top))
			                }
			                let configuration = handed()
			                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: !leftOut, configured: __safeDI_Configured(configuration: configuration), isLeftOut: leftOut, above: top), isLeftOut: leftOut)
			            }
			        }
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        let __safeDI_t1Builder__overrides = safeDIOverrides.t1Builder
			        @Sendable nonisolated func __safeDI_t5Builder(__safeDI_entered: __safeDI_Entered<T5.SafeDIMockConfiguration>) -> T5 {
			            let t1_Unbuildable = __safeDI_t1_Unbuildable()
			            let t0Builder = SendableInstantiator<T0> { __safeDI_t0Builder(t1_Unbuildable: t1_Unbuildable, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(2, T0.SafeDIMockConfiguration(), ownFieldLeftOut: true)) }
			            return if __safeDI_entered.isLeftOut { T5(t0Builder: t0Builder, t1: t1_Unbuildable) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t0Builder, t1_Unbuildable) } else { T5(t0Builder: t0Builder, t1: t1_Unbuildable) }
			        }
			        @Sendable nonisolated func __safeDI_t0Builder(t1_Unbuildable: Unbuildable, __safeDI_entered: __safeDI_Entered<T0.SafeDIMockConfiguration>) -> T0 {
			            let t1Builder = SendableInstantiator<T1> { __safeDI_t1Builder_(t1_Unbuildable: t1_Unbuildable, __safeDI_entered: __safeDI_entered.enteringFieldFirst(0, __safeDI_entered.isLeftOut ? T1.SafeDIMockConfiguration() : __safeDI_entered.configuration.t1Builder)) }
			            return T0(t1Builder: t1Builder)
			        }
			        @Sendable nonisolated func __safeDI_t1Builder_(t1_Unbuildable: Unbuildable, __safeDI_entered: __safeDI_Entered<T1.SafeDIMockConfiguration>) -> T1 {
			            let t1: Unbuildable = t1_Unbuildable
			            let t5Builder = SendableInstantiator<T5> { __safeDI_t5Builder(__safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? T5.SafeDIMockConfiguration() : __safeDI_entered.configuration.t5Builder)) }
			            let anyT5Builder = SendableErasedInstantiator<(), AnyT5> { __safeDI_anyT5Builder(__safeDI_entered: __safeDI_entered.enteringFieldFirst(3, __safeDI_entered.isLeftOut ? T5.SafeDIMockConfiguration() : __safeDI_entered.configuration.anyT5Builder)) }
			            return if __safeDI_entered.isLeftOut { T1(t5Builder: t5Builder, anyT5Builder: anyT5Builder, t1: t1) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t5Builder, anyT5Builder, t1) } else { T1(t5Builder: t5Builder, anyT5Builder: anyT5Builder, t1: t1) }
			        }
			        @Sendable nonisolated func __safeDI_anyT5Builder(__safeDI_entered: __safeDI_Entered<T5.SafeDIMockConfiguration>) -> AnyT5 {
			            let t1_Unbuildable = __safeDI_t1_Unbuildable()
			            let t0Builder = SendableInstantiator<T0> { __safeDI_t0Builder(t1_Unbuildable: t1_Unbuildable, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(2, T0.SafeDIMockConfiguration(), ownFieldLeftOut: true)) }
			            return if __safeDI_entered.isLeftOut { AnyT5(T5(t0Builder: t0Builder, t1: t1_Unbuildable)) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { AnyT5(safeDIBuilder(t0Builder, t1_Unbuildable)) } else { AnyT5(T5(t0Builder: t0Builder, t1: t1_Unbuildable)) }
			        }
			        @Sendable nonisolated func __safeDI_t1Builder(__safeDI_entered: __safeDI_Entered<T1.SafeDIMockConfiguration>) -> T1 {
			            let t5Builder = SendableInstantiator<T5> { __safeDI_t5Builder(__safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? T5.SafeDIMockConfiguration() : __safeDI_entered.configuration.t5Builder)) }
			            let anyT5Builder = SendableErasedInstantiator<(), AnyT5> { __safeDI_anyT5Builder(__safeDI_entered: __safeDI_entered.enteringFieldFirst(3, __safeDI_entered.isLeftOut ? T5.SafeDIMockConfiguration() : __safeDI_entered.configuration.anyT5Builder)) }
			            return if __safeDI_entered.isLeftOut { T1(t5Builder: t5Builder, anyT5Builder: anyT5Builder, t1: t1) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t5Builder, anyT5Builder, t1) } else { T1(t5Builder: t5Builder, anyT5Builder: anyT5Builder, t1: t1) }
			        }
			        let t1Builder = SendableInstantiator<T1> { __safeDI_t1Builder(__safeDI_entered: __safeDI_entered.enteringFieldFirst(0, __safeDI_t1Builder__overrides)) }
			        return T0(t1Builder: t1Builder)
			    }
			}
			#endif

			#if DEBUG
			extension T0 {
			    /// Configuration for how this type is constructed within a mock tree.
			    nonisolated struct SafeDIMockConfiguration: Sendable {
			        init(
			            t1Builder: T1.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: (@Sendable (SendableInstantiator<T1>) -> T0)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                t1Builder: t1Builder,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var t1Builder: T1.SafeDIMockConfiguration { __safeDI_storage.t1Builder }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: (@Sendable (SendableInstantiator<T1>) -> T0)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                t1Builder: T1.SafeDIMockConfiguration,
			                safeDIBuilder: (@Sendable (SendableInstantiator<T1>) -> T0)?
			            ) {
			                self.t1Builder = t1Builder
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let t1Builder: T1.SafeDIMockConfiguration
			            let safeDIBuilder: (@Sendable (SendableInstantiator<T1>) -> T0)?
			        }
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsTheCycleTheNameItsCallingBodyBindsApart_whenTwoRoutesEnterACycleWhoseMemberInstantiatesALabelTheRootReceivesOnlyIfAvailable() async throws {
		// `Bottom` instantiates `unbuildable`, which the mock names apart as `unbuildable_Unbuildable`, and closes the cycle
		// on `Top`, which receives `unbuildable` only if available: the cycle function of the `Top` that `Bottom` builds
		// takes the name its calling body binds, as 2.4.5 does, on both routes into `Middle`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public final class Unbuildable: Sendable {}

				@Instantiable(generateMock: true)
				public final class Top: Instantiable, Sendable {
					public init(middleBuilder: SendableInstantiator<Middle>, otherMiddleBuilder: SendableInstantiator<Middle>, unbuildable: Unbuildable?) {
						self.middleBuilder = middleBuilder
						self.otherMiddleBuilder = otherMiddleBuilder
						self.unbuildable = unbuildable
					}

					@Instantiated let middleBuilder: SendableInstantiator<Middle>
					@Instantiated let otherMiddleBuilder: SendableInstantiator<Middle>
					@Received(onlyIfAvailable: true) let unbuildable: Unbuildable?
				}

				@Instantiable
				public final class Middle: Instantiable, Sendable {
					public init(bottomBuilder: SendableInstantiator<Bottom>) {
						self.bottomBuilder = bottomBuilder
					}

					@Instantiated let bottomBuilder: SendableInstantiator<Bottom>
				}

				@Instantiable
				public final class Bottom: Instantiable, Sendable {
					public init(topBuilder: SendableInstantiator<Top>, unbuildable: Unbuildable) {
						self.topBuilder = topBuilder
						self.unbuildable = unbuildable
					}

					@Instantiated let topBuilder: SendableInstantiator<Top>
					@Instantiated let unbuildable: Unbuildable
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles == [
			"Top+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Top {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            middleBuilder: Middle.SafeDIMockConfiguration = .init(),
			            otherMiddleBuilder: Middle.SafeDIMockConfiguration = .init(),
			            unbuildable: Unbuildable? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                middleBuilder: middleBuilder,
			                otherMiddleBuilder: otherMiddleBuilder
			            )
			            self.unbuildable = unbuildable
			        }

			        var middleBuilder: Middle.SafeDIMockConfiguration { __safeDI_storage.middleBuilder }
			        var otherMiddleBuilder: Middle.SafeDIMockConfiguration { __safeDI_storage.otherMiddleBuilder }
			        let unbuildable: Unbuildable?

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                middleBuilder: Middle.SafeDIMockConfiguration,
			                otherMiddleBuilder: Middle.SafeDIMockConfiguration
			            ) {
			                self.middleBuilder = middleBuilder
			                self.otherMiddleBuilder = otherMiddleBuilder
			            }

			            let middleBuilder: Middle.SafeDIMockConfiguration
			            let otherMiddleBuilder: Middle.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        unbuildable_Unbuildable: @autoclosure @escaping @Sendable () -> Unbuildable,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Top {
			        let __safeDI_unbuildable_Unbuildable = unbuildable_Unbuildable
			        let unbuildable: Unbuildable? = safeDIOverrides.unbuildable
			        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
			            let configuration: Configuration
			        }
			        nonisolated final class __safeDI_Place: Sendable {
			            let slot: Int?
			            let isNearestOfType: Bool
			            let configured: any Sendable
			            let above: __safeDI_Place?
			            let jump: __safeDI_Place?
			            let nearestOfTypeAbove: __safeDI_Place?
			            let configuredType: ObjectIdentifier
			            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
			            let depth: Int
			            let entered0: UInt64
			            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
			                self.slot = slot
			                self.isNearestOfType = isNearestOfType
			                self.configured = configured
			                self.above = above
			                let depthAbove = above?.depth ?? 0
			                let near = above?.jump
			                let nearDepth = near?.depth ?? 0
			                depth = depthAbove + 1
			                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
			                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
			                nearestOfTypeAbove = nearestAbove
			                configuredType = ObjectIdentifier(type(of: configured))
			                if isNearestOfType, let nearestAbove {
			                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
			                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
			                    nearestOfEachTypeAbove = nearestOfEachType
			                } else {
			                    nearestOfEachTypeAbove = [:]
			                }
			                let word = slot.map { $0 >> 6 } ?? -1
			                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
			                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
			            }
			            func has(_ slot: Int) -> Bool {
			                let bit: UInt64 = 1 << UInt64(slot & 63)
			                switch slot >> 6 {
			                case 0: return entered0 & bit != 0
			                default: return false
			                }
			            }
			        }
			        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
			            let configuration: Configuration
			            var top: __safeDI_Place?
			            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
			                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
			                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
			                if let candidate = place, candidate.configuredType != type {
			                    place = candidate.nearestOfEachTypeAbove[type]
			                }
			                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
			                return found.configuration
			            }
			            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
			                if var place = top, place.has(slot) {
			                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
			                        place = next
			                    }
			                    if let found = place.configured as? __safeDI_Configured<Handed> {
			                        return .init(configuration: found.configuration, top: place)
			                    }
			                }
			                if nearestOfType, let nearest = nearest(Handed.self) {
			                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
			                }
			                let configuration = handed()
			                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
			            }
			        }
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        let __safeDI_middleBuilder__overrides = safeDIOverrides.middleBuilder
			        @Sendable nonisolated func __safeDI_middleBuilder(__safeDI_entered: __safeDI_Entered<Middle.SafeDIMockConfiguration>) -> Middle {
			            let bottomBuilder = SendableInstantiator<Bottom> { __safeDI_bottomBuilder(__safeDI_entered: __safeDI_entered.entering(1, Bottom.SafeDIMockConfiguration())) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bottomBuilder) } else { Middle(bottomBuilder: bottomBuilder) }
			        }
			        @Sendable nonisolated func __safeDI_bottomBuilder(__safeDI_entered: __safeDI_Entered<Bottom.SafeDIMockConfiguration>) -> Bottom {
			            let unbuildable_Unbuildable = __safeDI_unbuildable_Unbuildable()
			            let topBuilder = SendableInstantiator<Top> { __safeDI_topBuilder(unbuildable_Unbuildable: unbuildable_Unbuildable, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.topBuilder)) }
			            return Bottom(topBuilder: topBuilder, unbuildable: unbuildable_Unbuildable)
			        }
			        @Sendable nonisolated func __safeDI_topBuilder(unbuildable_Unbuildable: Unbuildable?, __safeDI_entered: __safeDI_Entered<Top.SafeDIMockConfiguration>) -> Top {
			            let unbuildable: Unbuildable? = unbuildable_Unbuildable
			            let middleBuilder = SendableInstantiator<Middle> { __safeDI_middleBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.middleBuilder, nearestOfType: true)) }
			            let otherMiddleBuilder = SendableInstantiator<Middle> { __safeDI_middleBuilder(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.otherMiddleBuilder, nearestOfType: true)) }
			            return Top(middleBuilder: middleBuilder, otherMiddleBuilder: otherMiddleBuilder, unbuildable: unbuildable)
			        }
			        let middleBuilder = SendableInstantiator<Middle> { __safeDI_middleBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_middleBuilder__overrides, nearestOfType: true)) }
			        let __safeDI_otherMiddleBuilder__overrides = safeDIOverrides.otherMiddleBuilder
			        let otherMiddleBuilder = SendableInstantiator<Middle> { __safeDI_middleBuilder(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_otherMiddleBuilder__overrides, nearestOfType: true)) }
			        return Top(middleBuilder: middleBuilder, otherMiddleBuilder: otherMiddleBuilder, unbuildable: unbuildable)
			    }
			}
			#endif

			#if DEBUG
			extension Top {
			    /// Configuration for how this type is constructed within a mock tree.
			    nonisolated struct SafeDIMockConfiguration: Sendable {
			        init(
			            middleBuilder: Middle.SafeDIMockConfiguration = .init(),
			            otherMiddleBuilder: Middle.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: (@Sendable (SendableInstantiator<Middle>, SendableInstantiator<Middle>, Unbuildable?) -> Top)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                middleBuilder: middleBuilder,
			                otherMiddleBuilder: otherMiddleBuilder,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var middleBuilder: Middle.SafeDIMockConfiguration { __safeDI_storage.middleBuilder }
			        var otherMiddleBuilder: Middle.SafeDIMockConfiguration { __safeDI_storage.otherMiddleBuilder }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: (@Sendable (SendableInstantiator<Middle>, SendableInstantiator<Middle>, Unbuildable?) -> Top)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                middleBuilder: Middle.SafeDIMockConfiguration,
			                otherMiddleBuilder: Middle.SafeDIMockConfiguration,
			                safeDIBuilder: (@Sendable (SendableInstantiator<Middle>, SendableInstantiator<Middle>, Unbuildable?) -> Top)?
			            ) {
			                self.middleBuilder = middleBuilder
			                self.otherMiddleBuilder = otherMiddleBuilder
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let middleBuilder: Middle.SafeDIMockConfiguration
			            let otherMiddleBuilder: Middle.SafeDIMockConfiguration
			            let safeDIBuilder: (@Sendable (SendableInstantiator<Middle>, SendableInstantiator<Middle>, Unbuildable?) -> Top)?
			        }
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWithOverride_whenTypeIsBuiltThroughWrapperMadeAgainInsideLoop() async throws {
		// Each `B` the probe builds is built through the wrapper of `bBuilder` that `__safeDI_aBuilder` makes again, so the
		// override counts two builds.
		let fixture = [
			Self.type("Root", attributes: "(isRoot: true, generateMock: true)", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("A", "@Received let bBuilder: Instantiator<B>"),
			Self.type("B", "@Received let aBuilder: Instantiator<A>"),
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let fixtureFiles = Self.fixtureFiles(fixture)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: output.dependencyTreeFiles),
			probes: [DifferentialValueProbe(
				name: "builds through the override",
				expression: """
				{ () -> Int in
				    var builds = 0
				    let root = Root.mock(safeDIOverrides: .init(bBuilder: { aBuilder in
				        builds += 1
				        return B(aBuilder: aBuilder)
				    }))
				    _ = root.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()
				    return builds
				}()
				""",
				knownRightExpression: "2",
			)],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsBuilderInsideItsOwnFunction_whenItsTypeRenamesItBesideAnOnlyIfAvailableReceiveOfABuilderWaitingOnItThroughAValue() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: Self.builderRenamedByItsTypeBesideBuilderWaitingOnItThroughValueFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            t4Builder: ((Instantiator<T4>, Instantiator<T2>?) -> T4)? = nil,
			            t3: T3.SafeDIMockConfiguration = .init(),
			            t2Builder: ((T3?) -> T2)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                t4Builder: t4Builder,
			                t3: t3,
			                t2Builder: t2Builder
			            )
			        }

			        var t4Builder: ((Instantiator<T4>, Instantiator<T2>?) -> T4)? { __safeDI_storage.t4Builder }
			        var t3: T3.SafeDIMockConfiguration { __safeDI_storage.t3 }
			        var t2Builder: ((T3?) -> T2)? { __safeDI_storage.t2Builder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                t4Builder: ((Instantiator<T4>, Instantiator<T2>?) -> T4)?,
			                t3: T3.SafeDIMockConfiguration,
			                t2Builder: ((T3?) -> T2)?
			            ) {
			                self.t4Builder = t4Builder
			                self.t3 = t3
			                self.t2Builder = t2Builder
			            }

			            let t4Builder: ((Instantiator<T4>, Instantiator<T2>?) -> T4)?
			            let t3: T3.SafeDIMockConfiguration
			            let t2Builder: ((T3?) -> T2)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_t4Builder() -> T4 {
			            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
			            let t4BuilderAlias: Instantiator<T4> = t4Builder // Declared as T4.t4BuilderAlias
			            return if let safeDIBuilder = safeDIOverrides.t4Builder { safeDIBuilder(t4BuilderAlias, nil) } else { T4(t4BuilderAlias: t4BuilderAlias, t2Builder: nil) }
			        }
			        let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
			        func __safeDI_t4(safeDIOverrides: ((Instantiator<T4>, Instantiator<T2>?) -> T4)?) -> T4 {
			            let t4BuilderAlias: Instantiator<T4> = t4Builder // Declared as T4.t4BuilderAlias
			            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(t4BuilderAlias, nil) } else { T4(t4BuilderAlias: t4BuilderAlias, t2Builder: nil) }
			        }
			        func __safeDI_t3(safeDIOverrides: T3.SafeDIMockConfiguration) -> T3 {
			            let t4: T4 = __safeDI_t4(safeDIOverrides: safeDIOverrides.t4)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(t4) } else { T3(t4: t4) }
			        }
			        let t3: T3 = __safeDI_t3(safeDIOverrides: safeDIOverrides.t3)
			        func __safeDI_t2Builder() -> T2 {
			            if let safeDIBuilder = safeDIOverrides.t2Builder { safeDIBuilder(t3) } else { T2(t3: t3) }
			        }
			        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			        return Root(t2Builder: t2Builder, t4Builder: t4Builder, t3: t3)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWhatProductionBuilds_whenBuildersTypeRenamesItBesideAnOnlyIfAvailableReceiveOfABuilderWaitingOnItThroughAValue() async throws {
		let fixture = Self.builderRenamedByItsTypeBesideBuilderWaitingOnItThroughValueFixture
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		try await expectMockBuildsWhatProductionBuilds(fixture: fixture, output: output)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWhatProductionBuilds_whenOneMemberOfTwoBuilderLoopReceivesOnlyIfAvailableABuilderWaitingOnTheLoopThroughAValue() async throws {
		let fixture = Self.twoBuilderLoopBesideReceiveWaitingOnItThroughValueFixture
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		try await expectMockBuildsWhatProductionBuilds(fixture: fixture, output: output)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesBuilderToTypeItBuilds_whenThatTypeReceivesItOnlyIfAvailableBesideAReceiveLeftNilThroughAValue() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: Self.typeReceivingItsBuilderOnlyIfAvailableBesideReceiveLeftNilThroughValueFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            t4Builder: ((Instantiator<T4>?, Instantiator<T2>?) -> T4)? = nil,
			            t3: ((Instantiator<T4>) -> T3)? = nil,
			            t2Builder: ((T3?) -> T2)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                t4Builder: t4Builder,
			                t3: t3,
			                t2Builder: t2Builder
			            )
			        }

			        var t4Builder: ((Instantiator<T4>?, Instantiator<T2>?) -> T4)? { __safeDI_storage.t4Builder }
			        var t3: ((Instantiator<T4>) -> T3)? { __safeDI_storage.t3 }
			        var t2Builder: ((T3?) -> T2)? { __safeDI_storage.t2Builder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                t4Builder: ((Instantiator<T4>?, Instantiator<T2>?) -> T4)?,
			                t3: ((Instantiator<T4>) -> T3)?,
			                t2Builder: ((T3?) -> T2)?
			            ) {
			                self.t4Builder = t4Builder
			                self.t3 = t3
			                self.t2Builder = t2Builder
			            }

			            let t4Builder: ((Instantiator<T4>?, Instantiator<T2>?) -> T4)?
			            let t3: ((Instantiator<T4>) -> T3)?
			            let t2Builder: ((T3?) -> T2)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_t4Builder() -> T4 {
			            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
			            return if let safeDIBuilder = safeDIOverrides.t4Builder { safeDIBuilder(t4Builder, nil) } else { T4(t4Builder: t4Builder, t2Builder: nil) }
			        }
			        let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
			        let t3 = if let safeDIBuilder = safeDIOverrides.t3 { safeDIBuilder(t4Builder) } else { T3(t4Builder: t4Builder) }
			        func __safeDI_t2Builder() -> T2 {
			            if let safeDIBuilder = safeDIOverrides.t2Builder { safeDIBuilder(t3) } else { T2(t3: t3) }
			        }
			        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
			        return Root(t2Builder: t2Builder, t4Builder: t4Builder, t3: t3)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWhatProductionBuilds_whenTypeReceivesItsBuilderOnlyIfAvailableBesideAReceiveLeftNilThroughAValue() async throws {
		let fixture = Self.typeReceivingItsBuilderOnlyIfAvailableBesideReceiveLeftNilThroughValueFixture
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		try await expectMockBuildsWhatProductionBuilds(fixture: fixture, output: output)
	}

	// MARK: Tests – Promotion

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_promotesBothBuildersAsLoopAndBindsOnlyTheOneItsTypeReceives_whenPromotedBuildersTreeRequiresMockedTypesBuilder() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("A", attributes: "(generateMock: true)", "@Received let bBuilder: Instantiator<B>"),
			Self.type("B", "@Received let aBuilder: Instantiator<A>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"A+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension A {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            bBuilder: ((Instantiator<A>) -> B)? = nil,
			            aBuilder: ((Instantiator<B>) -> A)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                bBuilder: bBuilder,
			                aBuilder: aBuilder
			            )
			        }

			        var bBuilder: ((Instantiator<A>) -> B)? { __safeDI_storage.bBuilder }
			        var aBuilder: ((Instantiator<B>) -> A)? { __safeDI_storage.aBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                bBuilder: ((Instantiator<A>) -> B)?,
			                aBuilder: ((Instantiator<B>) -> A)?
			            ) {
			                self.bBuilder = bBuilder
			                self.aBuilder = aBuilder
			            }

			            let bBuilder: ((Instantiator<A>) -> B)?
			            let aBuilder: ((Instantiator<B>) -> A)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> A {
			        func __safeDI_bBuilder() -> B {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return if let safeDIBuilder = safeDIOverrides.bBuilder { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
			        }
			        func __safeDI_aBuilder() -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            return if let safeDIBuilder = safeDIOverrides.aBuilder { safeDIBuilder(bBuilder) } else { A(bBuilder: bBuilder) }
			        }
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			        return A(bBuilder: bBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsEveryPromotedMember_whenMockedTypeAlsoReceivesBuilderThatBuildsIt() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("A", attributes: "(generateMock: true)", "@Received let aBuilder: Instantiator<A>", "@Received let bBuilder: Instantiator<B>"),
			Self.type("B", "@Received let aBuilder: Instantiator<A>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"A+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension A {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            aBuilder: ((Instantiator<A>, Instantiator<B>) -> A)? = nil,
			            bBuilder: ((Instantiator<A>) -> B)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                aBuilder: aBuilder,
			                bBuilder: bBuilder
			            )
			        }

			        var aBuilder: ((Instantiator<A>, Instantiator<B>) -> A)? { __safeDI_storage.aBuilder }
			        var bBuilder: ((Instantiator<A>) -> B)? { __safeDI_storage.bBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                aBuilder: ((Instantiator<A>, Instantiator<B>) -> A)?,
			                bBuilder: ((Instantiator<A>) -> B)?
			            ) {
			                self.aBuilder = aBuilder
			                self.bBuilder = bBuilder
			            }

			            let aBuilder: ((Instantiator<A>, Instantiator<B>) -> A)?
			            let bBuilder: ((Instantiator<A>) -> B)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> A {
			        func __safeDI_aBuilder() -> A {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            return if let safeDIBuilder = safeDIOverrides.aBuilder { safeDIBuilder(aBuilder, bBuilder) } else { A(aBuilder: aBuilder, bBuilder: bBuilder) }
			        }
			        func __safeDI_bBuilder() -> B {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return if let safeDIBuilder = safeDIOverrides.bBuilder { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			        return A(aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsPromotedBuilderInsideItsOwnFunction_whenMockedTypeReceivesBuilderThatBuildsIt() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Screen", attributes: "(generateMock: true)", "@Received let screenBuilder: Instantiator<Screen>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"Screen+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Screen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            screenBuilder: ((Instantiator<Screen>) -> Screen)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                screenBuilder: screenBuilder
			            )
			        }

			        var screenBuilder: ((Instantiator<Screen>) -> Screen)? { __safeDI_storage.screenBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                screenBuilder: ((Instantiator<Screen>) -> Screen)?
			            ) {
			                self.screenBuilder = screenBuilder
			            }

			            let screenBuilder: ((Instantiator<Screen>) -> Screen)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        func __safeDI_screenBuilder() -> Screen {
			            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
			            return if let safeDIBuilder = safeDIOverrides.screenBuilder { safeDIBuilder(screenBuilder) } else { Screen(screenBuilder: screenBuilder) }
			        }
			        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
			        return Screen(screenBuilder: screenBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsUnderSiblingDisambiguatedName_whenPromotedMemberSharesItsLabelWithMockedTypesProperty() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Screen", attributes: "(generateMock: true)", "@Instantiated let x: X", "@Received let bBuilder: Instantiator<B>"),
			Self.type("B", "@Received let x: Instantiator<X>"),
			Self.type("X", "@Received let bBuilder: Instantiator<B>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"Screen+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Screen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            bBuilder: ((Instantiator<X>) -> B)? = nil,
			            x_Instantiator__X: ((Instantiator<B>) -> X)? = nil,
			            x_X: ((Instantiator<B>) -> X)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                bBuilder: bBuilder,
			                x_Instantiator__X: x_Instantiator__X,
			                x_X: x_X
			            )
			        }

			        var bBuilder: ((Instantiator<X>) -> B)? { __safeDI_storage.bBuilder }
			        var x_Instantiator__X: ((Instantiator<B>) -> X)? { __safeDI_storage.x_Instantiator__X }
			        var x_X: ((Instantiator<B>) -> X)? { __safeDI_storage.x_X }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                bBuilder: ((Instantiator<X>) -> B)?,
			                x_Instantiator__X: ((Instantiator<B>) -> X)?,
			                x_X: ((Instantiator<B>) -> X)?
			            ) {
			                self.bBuilder = bBuilder
			                self.x_Instantiator__X = x_Instantiator__X
			                self.x_X = x_X
			            }

			            let bBuilder: ((Instantiator<X>) -> B)?
			            let x_Instantiator__X: ((Instantiator<B>) -> X)?
			            let x_X: ((Instantiator<B>) -> X)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        func __safeDI_bBuilder() -> B {
			            let x_Instantiator__X = Instantiator<X>(__safeDI_x_Instantiator__X)
			            let x: Instantiator<X> = x_Instantiator__X
			            return if let safeDIBuilder = safeDIOverrides.bBuilder { safeDIBuilder(x) } else { B(x: x) }
			        }
			        func __safeDI_x_Instantiator__X() -> X {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            return if let safeDIBuilder = safeDIOverrides.x_Instantiator__X { safeDIBuilder(bBuilder) } else { X(bBuilder: bBuilder) }
			        }
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			        let x_X = if let safeDIBuilder = safeDIOverrides.x_X { safeDIBuilder(bBuilder) } else { X(bBuilder: bBuilder) }
			        return Screen(x: x_X, bBuilder: bBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsPromotedSendableTwins_whenPromotedSendableBuildersReceiveEachOther() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("A", attributes: "(generateMock: true)", "@Received let bBuilder: SendableInstantiator<B>", conformances: ", Sendable"),
			Self.type("B", "@Received let aBuilder: SendableInstantiator<A>", conformances: ", Sendable"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"A+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension A {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            bBuilder: (@Sendable (SendableInstantiator<A>) -> B)? = nil,
			            aBuilder: (@Sendable (SendableInstantiator<B>) -> A)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                bBuilder: bBuilder,
			                aBuilder: aBuilder
			            )
			        }

			        var bBuilder: (@Sendable (SendableInstantiator<A>) -> B)? { __safeDI_storage.bBuilder }
			        var aBuilder: (@Sendable (SendableInstantiator<B>) -> A)? { __safeDI_storage.aBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                bBuilder: (@Sendable (SendableInstantiator<A>) -> B)?,
			                aBuilder: (@Sendable (SendableInstantiator<B>) -> A)?
			            ) {
			                self.bBuilder = bBuilder
			                self.aBuilder = aBuilder
			            }

			            let bBuilder: (@Sendable (SendableInstantiator<A>) -> B)?
			            let aBuilder: (@Sendable (SendableInstantiator<B>) -> A)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> A {
			        let __safeDI_bBuilder__safeDIBuilder = safeDIOverrides.bBuilder
			        let __safeDI_aBuilder__safeDIBuilder = safeDIOverrides.aBuilder
			        @Sendable nonisolated func __safeDI_bBuilder() -> B {
			            let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
			            return if let safeDIBuilder = __safeDI_bBuilder__safeDIBuilder { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
			        }
			        @Sendable nonisolated func __safeDI_aBuilder() -> A {
			            let bBuilder = SendableInstantiator<B>(__safeDI_bBuilder)
			            return if let safeDIBuilder = __safeDI_aBuilder__safeDIBuilder { safeDIBuilder(bBuilder) } else { A(bBuilder: bBuilder) }
			        }
			        let bBuilder = SendableInstantiator<B>(__safeDI_bBuilder)
			        return A(bBuilder: bBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsPromotedRenameOfMember_whenMockedTypeRenamesBuilderWhoseTreeReceivesTheRename() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Screen", attributes: "(generateMock: true)", "@Received(fulfilledByDependencyNamed: \"nodeBuilder\", ofType: Instantiator<Node>.self) let middleBuilder: Instantiator<Node>"),
			Self.type("Node", "@Received(fulfilledByDependencyNamed: \"middleBuilder\", ofType: Instantiator<Node>.self) let childBuilder: Instantiator<Node>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"Screen+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Screen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            nodeBuilder: ((Instantiator<Node>) -> Node)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                nodeBuilder: nodeBuilder
			            )
			        }

			        var nodeBuilder: ((Instantiator<Node>) -> Node)? { __safeDI_storage.nodeBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                nodeBuilder: ((Instantiator<Node>) -> Node)?
			            ) {
			                self.nodeBuilder = nodeBuilder
			            }

			            let nodeBuilder: ((Instantiator<Node>) -> Node)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        func __safeDI_nodeBuilder() -> Node {
			            let middleBuilder: Instantiator<Node> = Instantiator<Node>(__safeDI_nodeBuilder)
			            let childBuilder: Instantiator<Node> = middleBuilder // Declared as Node.childBuilder
			            return if let safeDIBuilder = safeDIOverrides.nodeBuilder { safeDIBuilder(childBuilder) } else { Node(childBuilder: childBuilder) }
			        }
			        let nodeBuilder = Instantiator<Node>(__safeDI_nodeBuilder)
			        let middleBuilder: Instantiator<Node> = nodeBuilder // Declared as Screen.middleBuilder
			        return Screen(middleBuilder: middleBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsNoPromotedMemberOnlyItsLoopReads_whenPromotedMembersTreeReceivesBuilderMockedTypeInstantiates() async throws {
		// `X`, which `B` requires, receives `bBuilder` back, so `xBuilder` is promoted onto a loop with `A`'s own `bBuilder`,
		// and only `__safeDI_bBuilder`'s rebinding reads it.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let xBuilder: Instantiator<X>", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("B", "@Received let xBuilder: Instantiator<X>"),
			Self.type("A", attributes: "(generateMock: true)", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("X", "@Received let bBuilder: Instantiator<B>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"A+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension A {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            bBuilder: ((Instantiator<X>) -> B)? = nil,
			            xBuilder: ((Instantiator<B>) -> X)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                bBuilder: bBuilder,
			                xBuilder: xBuilder
			            )
			        }

			        var bBuilder: ((Instantiator<X>) -> B)? { __safeDI_storage.bBuilder }
			        var xBuilder: ((Instantiator<B>) -> X)? { __safeDI_storage.xBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                bBuilder: ((Instantiator<X>) -> B)?,
			                xBuilder: ((Instantiator<B>) -> X)?
			            ) {
			                self.bBuilder = bBuilder
			                self.xBuilder = xBuilder
			            }

			            let bBuilder: ((Instantiator<X>) -> B)?
			            let xBuilder: ((Instantiator<B>) -> X)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> A {
			        func __safeDI_bBuilder() -> B {
			            let xBuilder = Instantiator<X>(__safeDI_xBuilder)
			            return if let safeDIBuilder = safeDIOverrides.bBuilder { safeDIBuilder(xBuilder) } else { B(xBuilder: xBuilder) }
			        }
			        func __safeDI_xBuilder() -> X {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            return if let safeDIBuilder = safeDIOverrides.xBuilder { safeDIBuilder(bBuilder) } else { X(bBuilder: bBuilder) }
			        }
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			        return A(bBuilder: bBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsNoPromotedMemberOnlyItsLoopReads_whenPromotedMembersTreeReceivesBuilderMockedTypeInstantiatesThroughRename() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let xBuilder: Instantiator<X>", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("B", "@Received(fulfilledByDependencyNamed: \"xBuilder\", ofType: Instantiator<X>.self) let xAlias: Instantiator<X>"),
			Self.type("A", attributes: "(generateMock: true)", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("X", "@Received let bBuilder: Instantiator<B>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"A+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension A {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            bBuilder: ((Instantiator<X>) -> B)? = nil,
			            xBuilder: ((Instantiator<B>) -> X)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                bBuilder: bBuilder,
			                xBuilder: xBuilder
			            )
			        }

			        var bBuilder: ((Instantiator<X>) -> B)? { __safeDI_storage.bBuilder }
			        var xBuilder: ((Instantiator<B>) -> X)? { __safeDI_storage.xBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                bBuilder: ((Instantiator<X>) -> B)?,
			                xBuilder: ((Instantiator<B>) -> X)?
			            ) {
			                self.bBuilder = bBuilder
			                self.xBuilder = xBuilder
			            }

			            let bBuilder: ((Instantiator<X>) -> B)?
			            let xBuilder: ((Instantiator<B>) -> X)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> A {
			        func __safeDI_bBuilder() -> B {
			            let xBuilder = Instantiator<X>(__safeDI_xBuilder)
			            let xAlias: Instantiator<X> = xBuilder // Declared as B.xAlias
			            return if let safeDIBuilder = safeDIOverrides.bBuilder { safeDIBuilder(xAlias) } else { B(xAlias: xAlias) }
			        }
			        func __safeDI_xBuilder() -> X {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            return if let safeDIBuilder = safeDIOverrides.xBuilder { safeDIBuilder(bBuilder) } else { X(bBuilder: bBuilder) }
			        }
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			        return A(bBuilder: bBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsNoPromotedMemberOnlyItsLoopReads_whenPromotedMembersTreeReceivesSendableBuilderMockedTypeInstantiates() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let xBuilder: SendableInstantiator<X>", "@Instantiated let bBuilder: SendableInstantiator<B>"),
			Self.type("B", "@Received let xBuilder: SendableInstantiator<X>", conformances: ", Sendable"),
			Self.type("A", attributes: "(generateMock: true)", "@Instantiated let bBuilder: SendableInstantiator<B>", conformances: ", Sendable"),
			Self.type("X", "@Received let bBuilder: SendableInstantiator<B>", conformances: ", Sendable"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"A+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension A {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            bBuilder: (@Sendable (SendableInstantiator<X>) -> B)? = nil,
			            xBuilder: (@Sendable (SendableInstantiator<B>) -> X)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                bBuilder: bBuilder,
			                xBuilder: xBuilder
			            )
			        }

			        var bBuilder: (@Sendable (SendableInstantiator<X>) -> B)? { __safeDI_storage.bBuilder }
			        var xBuilder: (@Sendable (SendableInstantiator<B>) -> X)? { __safeDI_storage.xBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                bBuilder: (@Sendable (SendableInstantiator<X>) -> B)?,
			                xBuilder: (@Sendable (SendableInstantiator<B>) -> X)?
			            ) {
			                self.bBuilder = bBuilder
			                self.xBuilder = xBuilder
			            }

			            let bBuilder: (@Sendable (SendableInstantiator<X>) -> B)?
			            let xBuilder: (@Sendable (SendableInstantiator<B>) -> X)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> A {
			        let __safeDI_bBuilder__safeDIBuilder = safeDIOverrides.bBuilder
			        let __safeDI_xBuilder__safeDIBuilder = safeDIOverrides.xBuilder
			        @Sendable nonisolated func __safeDI_bBuilder() -> B {
			            let xBuilder = SendableInstantiator<X>(__safeDI_xBuilder)
			            return if let safeDIBuilder = __safeDI_bBuilder__safeDIBuilder { safeDIBuilder(xBuilder) } else { B(xBuilder: xBuilder) }
			        }
			        @Sendable nonisolated func __safeDI_xBuilder() -> X {
			            let bBuilder = SendableInstantiator<B>(__safeDI_bBuilder)
			            return if let safeDIBuilder = __safeDI_xBuilder__safeDIBuilder { safeDIBuilder(bBuilder) } else { X(bBuilder: bBuilder) }
			        }
			        let bBuilder = SendableInstantiator<B>(__safeDI_bBuilder)
			        return A(bBuilder: bBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsPromotedMember_whenMockedTypesValueChildReceivesItBesideBuilderItsLoopReads() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let xBuilder: Instantiator<X>", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("B", "@Received let xBuilder: Instantiator<X>"),
			Self.type("A", attributes: "(generateMock: true)", "@Instantiated let bBuilder: Instantiator<B>", "@Instantiated let c: C"),
			Self.type("C", "@Received let xBuilder: Instantiator<X>"),
			Self.type("X", "@Received let bBuilder: Instantiator<B>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"A+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension A {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            bBuilder: ((Instantiator<X>) -> B)? = nil,
			            xBuilder: ((Instantiator<B>) -> X)? = nil,
			            c: ((Instantiator<X>) -> C)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                bBuilder: bBuilder,
			                xBuilder: xBuilder,
			                c: c
			            )
			        }

			        var bBuilder: ((Instantiator<X>) -> B)? { __safeDI_storage.bBuilder }
			        var xBuilder: ((Instantiator<B>) -> X)? { __safeDI_storage.xBuilder }
			        var c: ((Instantiator<X>) -> C)? { __safeDI_storage.c }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                bBuilder: ((Instantiator<X>) -> B)?,
			                xBuilder: ((Instantiator<B>) -> X)?,
			                c: ((Instantiator<X>) -> C)?
			            ) {
			                self.bBuilder = bBuilder
			                self.xBuilder = xBuilder
			                self.c = c
			            }

			            let bBuilder: ((Instantiator<X>) -> B)?
			            let xBuilder: ((Instantiator<B>) -> X)?
			            let c: ((Instantiator<X>) -> C)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> A {
			        func __safeDI_bBuilder() -> B {
			            let xBuilder = Instantiator<X>(__safeDI_xBuilder)
			            return if let safeDIBuilder = safeDIOverrides.bBuilder { safeDIBuilder(xBuilder) } else { B(xBuilder: xBuilder) }
			        }
			        func __safeDI_xBuilder() -> X {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            return if let safeDIBuilder = safeDIOverrides.xBuilder { safeDIBuilder(bBuilder) } else { X(bBuilder: bBuilder) }
			        }
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			        let xBuilder = Instantiator<X>(__safeDI_xBuilder)
			        let c = if let safeDIBuilder = safeDIOverrides.c { safeDIBuilder(xBuilder) } else { C(xBuilder: xBuilder) }
			        return A(bBuilder: bBuilder, c: c)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	mutating func mock_handsMemberRebuildingItselfItsMatesConfiguration_whenPromotedLoopMemberBuildsItselfAgainThroughErasedBuilder() async throws {
		// The mock promotes `t3Builder` and `t5Builder`, which receive each other, to its root, so each is made through a
		// `_received` function. `T3`, through `T0`, builds `T4` again, whose `anyT5Builder` reads `t3Builder`, so `T3`’s
		// function makes `t3Builder` again too: the `_received` function of `t3Builder` takes what its rebinding of itself
		// hands it beside what its rebinding of `t5Builder` takes, and `t5Builder`’s function hands it both, reading the loop’s
		// configuration it is itself handed.
		let output = try await executeSafeDIToolTest(swiftFileContent: Self.promotedLoopMemberBuildingItselfAgainFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"T4+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension T4 {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            t5Builder: ((Instantiator<T3>) -> T5)? = nil,
			            t3Builder: T3.SafeDIMockConfiguration = .init(),
			            anyT3Builder: T3.SafeDIMockConfiguration = .init(),
			            anyT5Builder: ((Instantiator<T3>) -> AnyT5)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                t5Builder: t5Builder,
			                t3Builder: t3Builder,
			                anyT3Builder: anyT3Builder,
			                anyT5Builder: anyT5Builder
			            )
			        }

			        var t5Builder: ((Instantiator<T3>) -> T5)? { __safeDI_storage.t5Builder }
			        var t3Builder: T3.SafeDIMockConfiguration { __safeDI_storage.t3Builder }
			        var anyT3Builder: T3.SafeDIMockConfiguration { __safeDI_storage.anyT3Builder }
			        var anyT5Builder: ((Instantiator<T3>) -> AnyT5)? { __safeDI_storage.anyT5Builder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                t5Builder: ((Instantiator<T3>) -> T5)?,
			                t3Builder: T3.SafeDIMockConfiguration,
			                anyT3Builder: T3.SafeDIMockConfiguration,
			                anyT5Builder: ((Instantiator<T3>) -> AnyT5)?
			            ) {
			                self.t5Builder = t5Builder
			                self.t3Builder = t3Builder
			                self.anyT3Builder = anyT3Builder
			                self.anyT5Builder = anyT5Builder
			            }

			            let t5Builder: ((Instantiator<T3>) -> T5)?
			            let t3Builder: T3.SafeDIMockConfiguration
			            let anyT3Builder: T3.SafeDIMockConfiguration
			            let anyT5Builder: ((Instantiator<T3>) -> AnyT5)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> T4 {
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        func __safeDI_t5Builder(__safeDI_T4_loopConfiguration: SafeDIOverrides) -> T5 {
			            let t3Builder = Instantiator<T3> {
			                __safeDI_t3Builder_received(__safeDI_entered: __safeDI_entered.enteringNearest(__safeDI_T4_loopConfiguration.t3Builder), __safeDI_T4_loopConfiguration_t5Builder: __safeDI_T4_loopConfiguration, __safeDI_entered_t3Builder: __safeDI_entered.enteringNearest(__safeDI_T4_loopConfiguration.t3Builder))
			            }
			            return if let safeDIBuilder = safeDIOverrides.t5Builder { safeDIBuilder(t3Builder) } else { T5(t3Builder: t3Builder) }
			        }
			        func __safeDI_t5Builder_received(__safeDI_T4_loopConfiguration: SafeDIOverrides) -> T5 {
			            __safeDI_t5Builder(__safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration)
			        }
			        func __safeDI_t3Builder_received(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration_t5Builder: SafeDIOverrides, __safeDI_entered_t3Builder: __safeDI_Entered<T3.SafeDIMockConfiguration>) -> T3 {
			            let t5Builder = Instantiator<T5> {
			                __safeDI_t5Builder_received(__safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration_t5Builder)
			            }
			            let t3Builder = Instantiator<T3> {
			                __safeDI_t3Builder_received(__safeDI_entered: __safeDI_entered_t3Builder, __safeDI_T4_loopConfiguration_t5Builder: __safeDI_T4_loopConfiguration_t5Builder, __safeDI_entered_t3Builder: __safeDI_entered_t3Builder)
			            }
			            return __safeDI_t3Builder(t5Builder: t5Builder, t3Builder: t3Builder, __safeDI_entered: __safeDI_entered)
			        }
			        func __safeDI_t3Builder(t5Builder: Instantiator<T5>, t3Builder: Instantiator<T3>, __safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>) -> T3 {
			            let t0Builder = Instantiator<T0> { __safeDI_t0Builder(t4: $0, t5Builder: t5Builder, t3Builder: t3Builder, __safeDI_entered: __safeDI_entered.entering(1, T0.SafeDIMockConfiguration())) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t0Builder, t5Builder) } else { T3(t0Builder: t0Builder, t5Builder: t5Builder) }
			        }
			        func __safeDI_t0Builder(t4: T4, t5Builder: Instantiator<T5>, t3Builder: Instantiator<T3>, __safeDI_entered: __safeDI_Entered<T0.SafeDIMockConfiguration>) -> T0 {
			            let t4Builder = Instantiator<T4> { __safeDI_t4Builder(t5Builder: t5Builder, t3Builder: t3Builder, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.t4Builder)) }
			            return T0(t4: t4, t4Builder: t4Builder)
			        }
			        func __safeDI_t4Builder(t5Builder: Instantiator<T5>, t3Builder: Instantiator<T3>, __safeDI_entered: __safeDI_Entered<T4.SafeDIMockConfiguration>) -> T4 {
			            let anyT3Builder = ErasedInstantiator<(), AnyT3> { __safeDI_anyT3Builder(t5Builder: t5Builder, t3Builder: t3Builder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.anyT3Builder, nearestOfType: true)) }
			            let anyT5Builder = ErasedInstantiator<(), AnyT5> {
			                __safeDI_anyT5Builder(t3Builder: t3Builder, safeDIOverrides: __safeDI_entered.configuration.anyT5Builder)
			            }
			            return T4(anyT3Builder: anyT3Builder, anyT5Builder: anyT5Builder)
			        }
			        func __safeDI_anyT3Builder(t5Builder: Instantiator<T5>, t3Builder: Instantiator<T3>, __safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>) -> AnyT3 {
			            let t0Builder = Instantiator<T0> { __safeDI_t0Builder(t4: $0, t5Builder: t5Builder, t3Builder: t3Builder, __safeDI_entered: __safeDI_entered.entering(1, T0.SafeDIMockConfiguration())) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { AnyT3(safeDIBuilder(t0Builder, t5Builder)) } else { AnyT3(T3(t0Builder: t0Builder, t5Builder: t5Builder)) }
			        }
			        func __safeDI_anyT5Builder(t3Builder: Instantiator<T3>, safeDIOverrides: ((Instantiator<T3>) -> AnyT5)?) -> AnyT5 {
			            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(t3Builder) } else { AnyT5(T5(t3Builder: t3Builder)) }
			        }
			        let t5Builder = Instantiator<T5> {
			            __safeDI_t5Builder_received(__safeDI_T4_loopConfiguration: safeDIOverrides)
			        }
			        let t3Builder = Instantiator<T3> {
			            __safeDI_t3Builder_received(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.t3Builder), __safeDI_T4_loopConfiguration_t5Builder: safeDIOverrides, __safeDI_entered_t3Builder: __safeDI_entered.enteringNearest(safeDIOverrides.t3Builder))
			        }
			        let anyT3Builder = ErasedInstantiator<(), AnyT3> { __safeDI_anyT3Builder(t5Builder: t5Builder, t3Builder: t3Builder, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.anyT3Builder, nearestOfType: true)) }
			        let anyT5Builder = ErasedInstantiator<(), AnyT5> {
			            __safeDI_anyT5Builder(t3Builder: t3Builder, safeDIOverrides: safeDIOverrides.anyT5Builder)
			        }
			        return T4(anyT3Builder: anyT3Builder, anyT5Builder: anyT5Builder)
			    }
			}
			#endif

			#if DEBUG
			extension T4 {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            anyT3Builder: T3.SafeDIMockConfiguration = .init(),
			            anyT5Builder: ((Instantiator<T3>) -> AnyT5)? = nil,
			            _ safeDIBuilder: ((ErasedInstantiator<(), AnyT3>, ErasedInstantiator<(), AnyT5>) -> T4)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                anyT3Builder: anyT3Builder,
			                anyT5Builder: anyT5Builder,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var anyT3Builder: T3.SafeDIMockConfiguration { __safeDI_storage.anyT3Builder }
			        var anyT5Builder: ((Instantiator<T3>) -> AnyT5)? { __safeDI_storage.anyT5Builder }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((ErasedInstantiator<(), AnyT3>, ErasedInstantiator<(), AnyT5>) -> T4)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                anyT3Builder: T3.SafeDIMockConfiguration,
			                anyT5Builder: ((Instantiator<T3>) -> AnyT5)?,
			                safeDIBuilder: ((ErasedInstantiator<(), AnyT3>, ErasedInstantiator<(), AnyT5>) -> T4)?
			            ) {
			                self.anyT3Builder = anyT3Builder
			                self.anyT5Builder = anyT5Builder
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let anyT3Builder: T3.SafeDIMockConfiguration
			            let anyT5Builder: ((Instantiator<T3>) -> AnyT5)?
			            let safeDIBuilder: ((ErasedInstantiator<(), AnyT3>, ErasedInstantiator<(), AnyT5>) -> T4)?
			        }
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	private static let promotedLoopMemberBuildingItselfAgainFixture = [
		type("T0", "@Forwarded let t4: T4", "@Instantiated let t4Builder: Instantiator<T4>"),
		type("T3", "@Instantiated let t0Builder: Instantiator<T0>", "@Received let t5Builder: Instantiator<T5>"),
		type(
			"T4",
			attributes: "(generateMock: true)",
			#"@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>"#,
			#"@Instantiated(fulfilledByType: "T5", erasedToConcreteExistential: true) let anyT5Builder: ErasedInstantiator<(), AnyT5>"#,
		),
		type("T5", "@Received let t3Builder: Instantiator<T3>"),
		"""
		public final class AnyT3 {
		    public init(_ value: T3) {
		        self.value = value
		    }

		    public let value: T3
		}
		""",
		"""
		public final class AnyT5 {
		    public init(_ value: T5) {
		        self.value = value
		    }

		    public let value: T5
		}
		""",
	]

	// MARK: Tests – Receives only if available

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesDefaultNilEntry_whenTypeInMockedTypesTreeReceivesItsBuilderOnlyIfAvailable() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let aBuilder: Instantiator<A>"),
			Self.type("A", attributes: "(generateMock: true)", "@Instantiated let b: B"),
			Self.type("B", "@Received(onlyIfAvailable: true) let aBuilder: Instantiator<A>?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"A+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension A {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            b: ((Instantiator<A>?) -> B)? = nil,
			            aBuilder: Instantiator<A>? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                b: b
			            )
			            self.aBuilder = aBuilder
			        }

			        var b: ((Instantiator<A>?) -> B)? { __safeDI_storage.b }
			        let aBuilder: Instantiator<A>?

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                b: ((Instantiator<A>?) -> B)?
			            ) {
			                self.b = b
			            }

			            let b: ((Instantiator<A>?) -> B)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> A {
			        let aBuilder: Instantiator<A>? = safeDIOverrides.aBuilder
			        let b = if let safeDIBuilder = safeDIOverrides.b { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
			        return A(b: b)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesEachPromotedBuilderTheOther_whenPromotedBuildersReceiveEachOtherOnlyIfAvailable() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(generateMock: true)", "@Received let aBuilder: Instantiator<A>", "@Received let bBuilder: Instantiator<B>"),
			Self.type("A", "@Received(onlyIfAvailable: true) let bBuilder: Instantiator<B>?"),
			Self.type("B", "@Received(onlyIfAvailable: true) let aBuilder: Instantiator<A>?"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            aBuilder: ((Instantiator<B>?) -> A)? = nil,
			            bBuilder: ((Instantiator<A>?) -> B)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                aBuilder: aBuilder,
			                bBuilder: bBuilder
			            )
			        }

			        var aBuilder: ((Instantiator<B>?) -> A)? { __safeDI_storage.aBuilder }
			        var bBuilder: ((Instantiator<A>?) -> B)? { __safeDI_storage.bBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                aBuilder: ((Instantiator<B>?) -> A)?,
			                bBuilder: ((Instantiator<A>?) -> B)?
			            ) {
			                self.aBuilder = aBuilder
			                self.bBuilder = bBuilder
			            }

			            let aBuilder: ((Instantiator<B>?) -> A)?
			            let bBuilder: ((Instantiator<A>?) -> B)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_aBuilder() -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            return if let safeDIBuilder = safeDIOverrides.aBuilder { safeDIBuilder(bBuilder) } else { A(bBuilder: bBuilder) }
			        }
			        func __safeDI_bBuilder() -> B {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return if let safeDIBuilder = safeDIOverrides.bBuilder { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			        return Root(aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsSendableCaptureError_whenTypeInsideSendableBuilderReceivesBuilderThatIsNotSendableOnlyIfAvailableInsideTreeItBuilds() async {
		// The root's mock reports the error production does.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Inner.swift"]):7:5: error: @Received property `t4Builder: Instantiator<T4>?` cannot be received inside a `@Sendable` function in chain: Root -> T4 -> Inner. SafeDI builds `innerBuilder: SendableInstantiator<Inner>` on `T4` in a `@Sendable` function, which cannot capture `t4Builder: Instantiator<T4>` on `Root`, because `Instantiator<T4>` is not `Sendable`. Declare `t4Builder` on `Root`, and this property, as `SendableInstantiator<T4>` to fix. `SendableInstantiator<T4>` builds `T4` in a `@Sendable` function, so what the tree of `T4` receives from outside that function must be `Sendable` too.
				\(fixtures["Root.swift"]):7:5: note: `t4Builder: Instantiator<T4>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(swiftFileContent: [
				Self.type("Root", attributes: "(isRoot: true, generateMock: true)", "@Instantiated let t4Builder: Instantiator<T4>"),
				Self.type("T4", "@Instantiated let innerBuilder: SendableInstantiator<Inner>"),
				Self.type("Inner", "@Received(onlyIfAvailable: true) let t4Builder: Instantiator<T4>?"),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsSendableCaptureError_whenTypeInsideSendableBuilderReadsBuilderThatIsNotSendableThroughOnlyIfAvailableRename() async {
		// Nothing declares `outerBuilder`, so production passes the rename `nil`; the root's mock binds it from its overrides,
		// which the `@Sendable` function would capture, and reports the error 2.4.6 reports, as for a receive of the label itself.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Inner.swift"]):7:5: error: @Received property `outerBuilder: Instantiator<Outer>` cannot be received inside a `@Sendable` function in chain: Root -> Inner. SafeDI builds `innerBuilder: SendableInstantiator<Inner>` on `Root` in a `@Sendable` function, which cannot capture `outerBuilder: Instantiator<Outer>`, which the tree of `Root` receives from outside it, because `Instantiator<Outer>` is not `Sendable`. Declare `outerBuilder` as `SendableInstantiator<Outer>` where it is declared and where it is received as `Instantiator<Outer>` to fix. `SendableInstantiator<Outer>` builds `Outer` in a `@Sendable` function, so what the tree of `Outer` receives from outside that function must be `Sendable` too.
				"""
			},
		) {
			try await executeSafeDIToolTest(swiftFileContent: [
				Self.type("Outer"),
				Self.type("Root", attributes: "(isRoot: true, generateMock: true)", "@Instantiated let innerBuilder: SendableInstantiator<Inner>"),
				Self.type("Inner", #"@Received(fulfilledByDependencyNamed: "outerBuilder", ofType: Instantiator<Outer>.self, onlyIfAvailable: true) let renamedOuterBuilder: Instantiator<Outer>?"#),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Tests – Builders whose functions take cycle parameters

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_declaresReceivedFunction_whenLoopMemberFunctionTakesCycleParameter() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Session"),
			Self.type("Screen", "@Received let session: Session", "@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail"),
			Self.type("Detail", "@Received let screenBuilder: Instantiator<Screen>"),
			Self.type("Step", "@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"),
			Self.type("Root", attributes: "(isRoot: true, generateMock: true)", "@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            session: (() -> Session)? = nil,
			            screenBuilder: Screen.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                session: session,
			                screenBuilder: screenBuilder
			            )
			        }

			        var session: (() -> Session)? { __safeDI_storage.session }
			        var screenBuilder: Screen.SafeDIMockConfiguration { __safeDI_storage.screenBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                session: (() -> Session)?,
			                screenBuilder: Screen.SafeDIMockConfiguration
			            ) {
			                self.session = session
			                self.screenBuilder = screenBuilder
			            }

			            let session: (() -> Session)?
			            let screenBuilder: Screen.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
			        func __safeDI_screenBuilder(session: Session, __safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
			            let screenBuilder = Instantiator<Screen> {
			                __safeDI_screenBuilder(session: session, __safeDI_entered: __safeDI_entered)
			            }
			            let stepBuilder = Instantiator<Step> { __safeDI_stepBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.stepBuilder)) }
			            let detail = if let safeDIBuilder = __safeDI_entered.configuration.detail { safeDIBuilder(screenBuilder) } else { Detail(screenBuilder: screenBuilder) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(session, stepBuilder, detail) } else { Screen(session: session, stepBuilder: stepBuilder, detail: detail) }
			        }
			        func __safeDI_stepBuilder(__safeDI_entered: __safeDI_Entered<Step.SafeDIMockConfiguration>) -> Step {
			            let session = if let safeDIBuilder = __safeDI_entered.configuration.session { safeDIBuilder() } else { Session() }
			            let screenBuilder = Instantiator<Screen> {
			                __safeDI_screenBuilder(session: session, __safeDI_entered: __safeDI_entered.entering(0, Screen.SafeDIMockConfiguration()))
			            }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(session, screenBuilder) } else { Step(session: session, screenBuilder: screenBuilder) }
			        }
			        func __safeDI_screenBuilder_received(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
			            __safeDI_screenBuilder(session: session, __safeDI_entered: __safeDI_entered)
			        }
			        let screenBuilder = Instantiator<Screen> {
			            __safeDI_screenBuilder_received(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.screenBuilder))
			        }
			        return Root(session: session, screenBuilder: screenBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEachBodysEnteredPlacesToLoopMember_whenMockRootIsBuiltAgainBeneathItsLoop() async throws {
		// `Screen` is the mock's root and a member of its own loop of builders: `Panel` builds it again, so the loop's members
		// are built two ways, and `Row`'s `_received` function is written in the root's body and in `Panel`'s, each handing
		// what its own body holds.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Screen", attributes: "(generateMock: true)", "@Received let rowBuilder: Instantiator<Row>", "@Instantiated let panelBuilder: Instantiator<Panel>"),
			Self.type("Row", "@Received let screenBuilder: Instantiator<Screen>"),
			Self.type("Panel", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let rowBuilder: Instantiator<Row>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"Screen+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Screen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            panelBuilder: Panel.SafeDIMockConfiguration = .init(),
			            rowBuilder: ((Instantiator<Screen>) -> Row)? = nil,
			            screenBuilder: Screen.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                panelBuilder: panelBuilder,
			                rowBuilder: rowBuilder,
			                screenBuilder: screenBuilder
			            )
			        }

			        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }
			        var rowBuilder: ((Instantiator<Screen>) -> Row)? { __safeDI_storage.rowBuilder }
			        var screenBuilder: Screen.SafeDIMockConfiguration { __safeDI_storage.screenBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                panelBuilder: Panel.SafeDIMockConfiguration,
			                rowBuilder: ((Instantiator<Screen>) -> Row)?,
			                screenBuilder: Screen.SafeDIMockConfiguration
			            ) {
			                self.panelBuilder = panelBuilder
			                self.rowBuilder = rowBuilder
			                self.screenBuilder = screenBuilder
			            }

			            let panelBuilder: Panel.SafeDIMockConfiguration
			            let rowBuilder: ((Instantiator<Screen>) -> Row)?
			            let screenBuilder: Screen.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        func __safeDI_panelBuilder(__safeDI_entered: __safeDI_Entered<Panel.SafeDIMockConfiguration>) -> Panel {
			            let screenBuilder = Instantiator<Screen> {
			                __safeDI_screenBuilder_received(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.screenBuilder), __safeDI_Screen_loopConfiguration: .init(rowBuilder: __safeDI_entered.configuration.rowBuilder, screenBuilder: __safeDI_entered.configuration.screenBuilder))
			            }
			            let rowBuilder = Instantiator<Row> {
			                __safeDI_rowBuilder_received(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.rowBuilder), __safeDI_Screen_loopConfiguration: .init(rowBuilder: __safeDI_entered.configuration.rowBuilder, screenBuilder: __safeDI_entered.configuration.screenBuilder))
			            }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screenBuilder, rowBuilder) } else { Panel(screenBuilder: screenBuilder, rowBuilder: rowBuilder) }
			        }
			        func __safeDI_screenBuilder_received(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>, __safeDI_Screen_loopConfiguration: SafeDIOverrides) -> Screen {
			            __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered, __safeDI_Screen_loopConfiguration: __safeDI_Screen_loopConfiguration)
			        }
			        func __safeDI_screenBuilder(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>, __safeDI_Screen_loopConfiguration: SafeDIOverrides) -> Screen {
			            let rowBuilder = Instantiator<Row> {
			                __safeDI_rowBuilder_received(__safeDI_entered: __safeDI_entered.passing(__safeDI_Screen_loopConfiguration.rowBuilder), __safeDI_Screen_loopConfiguration: __safeDI_Screen_loopConfiguration)
			            }
			            let panelBuilder = Instantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_entered.entering(0, Panel.SafeDIMockConfiguration())) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(rowBuilder, panelBuilder) } else { Screen(rowBuilder: rowBuilder, panelBuilder: panelBuilder) }
			        }
			        func __safeDI_rowBuilder(__safeDI_entered: __safeDI_Entered<((Instantiator<Screen>) -> Row)?>, __safeDI_Screen_loopConfiguration: SafeDIOverrides) -> Row {
			            let screenBuilder = Instantiator<Screen> {
			                __safeDI_screenBuilder_received(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_Screen_loopConfiguration.screenBuilder), __safeDI_Screen_loopConfiguration: __safeDI_Screen_loopConfiguration)
			            }
			            return if let safeDIBuilder = __safeDI_entered.configuration { safeDIBuilder(screenBuilder) } else { Row(screenBuilder: screenBuilder) }
			        }
			        func __safeDI_rowBuilder_received(__safeDI_entered: __safeDI_Entered<((Instantiator<Screen>) -> Row)?>, __safeDI_Screen_loopConfiguration: SafeDIOverrides) -> Row {
			            __safeDI_rowBuilder(__safeDI_entered: __safeDI_entered, __safeDI_Screen_loopConfiguration: __safeDI_Screen_loopConfiguration)
			        }
			        let panelBuilder = Instantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.panelBuilder)) }
			        let rowBuilder = Instantiator<Row> {
			            __safeDI_rowBuilder_received(__safeDI_entered: __safeDI_entered.passing(safeDIOverrides.rowBuilder), __safeDI_Screen_loopConfiguration: .init(rowBuilder: safeDIOverrides.rowBuilder, screenBuilder: safeDIOverrides.screenBuilder))
			        }
			        return Screen(rowBuilder: rowBuilder, panelBuilder: panelBuilder)
			    }
			}
			#endif

			#if DEBUG
			extension Screen {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            _ safeDIBuilder: ((Instantiator<Row>, Instantiator<Panel>) -> Screen)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Instantiator<Row>, Instantiator<Panel>) -> Screen)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                safeDIBuilder: ((Instantiator<Row>, Instantiator<Panel>) -> Screen)?
			            ) {
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let safeDIBuilder: ((Instantiator<Row>, Instantiator<Panel>) -> Screen)?
			        }
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsMatesThroughLevelsConfiguration_whenCycleParameterIsMemberOfSameLoop() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Other", "@Received let screenBuilder: Instantiator<Screen>"),
			Self.type("Detail", "@Received let otherBuilder: Instantiator<Other>"),
			Self.type("Screen", "@Instantiated let detail: Detail", "@Instantiated let stepBuilder: Instantiator<Step>"),
			Self.type("Step", "@Instantiated let otherBuilder: Instantiator<Other>", "@Instantiated let screenBuilder: Instantiator<Screen>"),
			Self.type("Root", attributes: "(isRoot: true, generateMock: true)", "@Instantiated let otherBuilder: Instantiator<Other>", "@Instantiated let screenBuilder: Instantiator<Screen>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            otherBuilder: ((Instantiator<Screen>) -> Other)? = nil,
			            screenBuilder: Screen.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                otherBuilder: otherBuilder,
			                screenBuilder: screenBuilder
			            )
			        }

			        var otherBuilder: ((Instantiator<Screen>) -> Other)? { __safeDI_storage.otherBuilder }
			        var screenBuilder: Screen.SafeDIMockConfiguration { __safeDI_storage.screenBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                otherBuilder: ((Instantiator<Screen>) -> Other)?,
			                screenBuilder: Screen.SafeDIMockConfiguration
			            ) {
			                self.otherBuilder = otherBuilder
			                self.screenBuilder = screenBuilder
			            }

			            let otherBuilder: ((Instantiator<Screen>) -> Other)?
			            let screenBuilder: Screen.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        func __safeDI_otherBuilder(__safeDI_entered: __safeDI_Entered<((Instantiator<Screen>) -> Other)?>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Other {
			            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_Entered(configuration: (), top: __safeDI_entered.top?.has(0) == true ? __safeDI_entered.top : nil).entering(0, __safeDI_Root_loopConfiguration.screenBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
			            return if let safeDIBuilder = __safeDI_entered.configuration { safeDIBuilder(screenBuilder) } else { Other(screenBuilder: screenBuilder) }
			        }
			        func __safeDI_screenBuilder(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Screen {
			            let otherBuilder = Instantiator<Other> { __safeDI_otherBuilder(__safeDI_entered: __safeDI_entered.passing(__safeDI_Root_loopConfiguration.otherBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
			            let detail = if let safeDIBuilder = __safeDI_entered.configuration.detail { safeDIBuilder(otherBuilder) } else { Detail(otherBuilder: otherBuilder) }
			            let stepBuilder = Instantiator<Step> { __safeDI_stepBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.stepBuilder)) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(detail, stepBuilder) } else { Screen(detail: detail, stepBuilder: stepBuilder) }
			        }
			        func __safeDI_stepBuilder(__safeDI_entered: __safeDI_Entered<Step.SafeDIMockConfiguration>) -> Step {
			            let otherBuilder = Instantiator<Other> { __safeDI_otherBuilder(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.otherBuilder), __safeDI_Root_loopConfiguration: .init(otherBuilder: __safeDI_entered.configuration.otherBuilder, screenBuilder: safeDIOverrides.screenBuilder)) }
			            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(0, Screen.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: .init(otherBuilder: __safeDI_entered.configuration.otherBuilder, screenBuilder: safeDIOverrides.screenBuilder)) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(otherBuilder, screenBuilder) } else { Step(otherBuilder: otherBuilder, screenBuilder: screenBuilder) }
			        }
			        let otherBuilder = Instantiator<Other> { __safeDI_otherBuilder(__safeDI_entered: __safeDI_entered.passing(safeDIOverrides.otherBuilder), __safeDI_Root_loopConfiguration: .init(otherBuilder: safeDIOverrides.otherBuilder, screenBuilder: safeDIOverrides.screenBuilder)) }
			        let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.screenBuilder), __safeDI_Root_loopConfiguration: safeDIOverrides) }
			        return Root(otherBuilder: otherBuilder, screenBuilder: screenBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesReceivedFunctionApart_whenSiblingsBuilderFunctionHasItsName() async throws {
		// `Root` declares `screenBuilder_received`, whose builder function is `__safeDI_screenBuilder_received`, so the
		// function every wrapper of `screenBuilder` hands takes another name, as in production.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Session"),
			Self.type("Other"),
			Self.type("Screen", "@Received let session: Session", "@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail"),
			Self.type("Detail", "@Received let screenBuilder: Instantiator<Screen>"),
			Self.type("Step", "@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"),
			Self.type("Root", attributes: "(isRoot: true, generateMock: true)", "@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let screenBuilder_received: Instantiator<Other>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            session: (() -> Session)? = nil,
			            screenBuilder: Screen.SafeDIMockConfiguration = .init(),
			            screenBuilder_received: (() -> Other)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                session: session,
			                screenBuilder: screenBuilder,
			                screenBuilder_received: screenBuilder_received
			            )
			        }

			        var session: (() -> Session)? { __safeDI_storage.session }
			        var screenBuilder: Screen.SafeDIMockConfiguration { __safeDI_storage.screenBuilder }
			        var screenBuilder_received: (() -> Other)? { __safeDI_storage.screenBuilder_received }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                session: (() -> Session)?,
			                screenBuilder: Screen.SafeDIMockConfiguration,
			                screenBuilder_received: (() -> Other)?
			            ) {
			                self.session = session
			                self.screenBuilder = screenBuilder
			                self.screenBuilder_received = screenBuilder_received
			            }

			            let session: (() -> Session)?
			            let screenBuilder: Screen.SafeDIMockConfiguration
			            let screenBuilder_received: (() -> Other)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
			        func __safeDI_screenBuilder(session: Session, __safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
			            let screenBuilder = Instantiator<Screen> {
			                __safeDI_screenBuilder(session: session, __safeDI_entered: __safeDI_entered)
			            }
			            let stepBuilder = Instantiator<Step> { __safeDI_stepBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.stepBuilder)) }
			            let detail = if let safeDIBuilder = __safeDI_entered.configuration.detail { safeDIBuilder(screenBuilder) } else { Detail(screenBuilder: screenBuilder) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(session, stepBuilder, detail) } else { Screen(session: session, stepBuilder: stepBuilder, detail: detail) }
			        }
			        func __safeDI_stepBuilder(__safeDI_entered: __safeDI_Entered<Step.SafeDIMockConfiguration>) -> Step {
			            let session = if let safeDIBuilder = __safeDI_entered.configuration.session { safeDIBuilder() } else { Session() }
			            let screenBuilder = Instantiator<Screen> {
			                __safeDI_screenBuilder(session: session, __safeDI_entered: __safeDI_entered.entering(0, Screen.SafeDIMockConfiguration()))
			            }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(session, screenBuilder) } else { Step(session: session, screenBuilder: screenBuilder) }
			        }
			        func __safeDI_screenBuilder_received_(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
			            __safeDI_screenBuilder(session: session, __safeDI_entered: __safeDI_entered)
			        }
			        let screenBuilder = Instantiator<Screen> {
			            __safeDI_screenBuilder_received_(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.screenBuilder))
			        }
			        func __safeDI_screenBuilder_received() -> Other {
			            if let safeDIBuilder = safeDIOverrides.screenBuilder_received { safeDIBuilder() } else { Other() }
			        }
			        let screenBuilder_received = Instantiator<Other>(__safeDI_screenBuilder_received)
			        return Root(session: session, screenBuilder: screenBuilder, screenBuilder_received: screenBuilder_received)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesReceivedFunctionApart_whenAnotherMembersLevelDeclaresBuilderFunctionOfItsName() async throws {
		// `Peer`, on the loop with `screenBuilder`, declares `screenBuilder_received`, whose builder function in `__safeDI_peerBuilder`'s body would hide the function `Peer`'s rebinding of `screenBuilder` hands, so that function takes another name, as in production.
		let fixture = [
			Self.type("Session"),
			Self.type("Other"),
			Self.type("Screen", "@Received let session: Session", "@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail"),
			Self.type("Detail", "@Received let peerBuilder: Instantiator<Peer>"),
			Self.type("Peer", "@Received let screenBuilder: Instantiator<Screen>", "@Instantiated let screenBuilder_received: Instantiator<Other>"),
			Self.type("Step", "@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"),
			Self.type("Root", attributes: "(isRoot: true, generateMock: true)", "@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let peerBuilder: Instantiator<Peer>"),
		]
		// `Step`’s function, between `Screen`’s and the call in it that makes `Screen` again, takes the loop’s level to hand that call, as the walk’s function nested in `Screen`’s reads `Screen`’s.
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            session: (() -> Session)? = nil,
			            screenBuilder: Screen.SafeDIMockConfiguration = .init(),
			            peerBuilder: Peer.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                session: session,
			                screenBuilder: screenBuilder,
			                peerBuilder: peerBuilder
			            )
			        }

			        var session: (() -> Session)? { __safeDI_storage.session }
			        var screenBuilder: Screen.SafeDIMockConfiguration { __safeDI_storage.screenBuilder }
			        var peerBuilder: Peer.SafeDIMockConfiguration { __safeDI_storage.peerBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                session: (() -> Session)?,
			                screenBuilder: Screen.SafeDIMockConfiguration,
			                peerBuilder: Peer.SafeDIMockConfiguration
			            ) {
			                self.session = session
			                self.screenBuilder = screenBuilder
			                self.peerBuilder = peerBuilder
			            }

			            let session: (() -> Session)?
			            let screenBuilder: Screen.SafeDIMockConfiguration
			            let peerBuilder: Peer.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        let session = if let safeDIBuilder = safeDIOverrides.session { safeDIBuilder() } else { Session() }
			        func __safeDI_screenBuilder(session: Session, __safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Screen {
			            let peerBuilder = Instantiator<Peer> {
			                __safeDI_peerBuilder(safeDIOverrides: __safeDI_Root_loopConfiguration.peerBuilder, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
			            }
			            let stepBuilder = Instantiator<Step> { __safeDI_stepBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.stepBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
			            let detail = if let safeDIBuilder = __safeDI_entered.configuration.detail { safeDIBuilder(peerBuilder) } else { Detail(peerBuilder: peerBuilder) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(session, stepBuilder, detail) } else { Screen(session: session, stepBuilder: stepBuilder, detail: detail) }
			        }
			        func __safeDI_stepBuilder(__safeDI_entered: __safeDI_Entered<Step.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Step {
			            let session = if let safeDIBuilder = __safeDI_entered.configuration.session { safeDIBuilder() } else { Session() }
			            let screenBuilder = Instantiator<Screen> {
			                __safeDI_screenBuilder(session: session, __safeDI_entered: __safeDI_entered.entering(0, Screen.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
			            }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(session, screenBuilder) } else { Step(session: session, screenBuilder: screenBuilder) }
			        }
			        func __safeDI_screenBuilder_received_(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Screen {
			            __safeDI_screenBuilder(session: session, __safeDI_entered: __safeDI_entered, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
			        }
			        func __safeDI_peerBuilder(safeDIOverrides: Peer.SafeDIMockConfiguration, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Peer {
			            let screenBuilder = Instantiator<Screen> {
			                __safeDI_screenBuilder_received_(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Root_loopConfiguration.screenBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
			            }
			            let screenBuilder_received = Instantiator<Other> {
			                __safeDI_screenBuilder_received(safeDIOverrides: safeDIOverrides.screenBuilder_received)
			            }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(screenBuilder, screenBuilder_received) } else { Peer(screenBuilder: screenBuilder, screenBuilder_received: screenBuilder_received) }
			        }
			        func __safeDI_screenBuilder_received(safeDIOverrides: (() -> Other)?) -> Other {
			            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Other() }
			        }
			        let screenBuilder = Instantiator<Screen> {
			            __safeDI_screenBuilder_received_(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.screenBuilder), __safeDI_Root_loopConfiguration: safeDIOverrides)
			        }
			        let peerBuilder = Instantiator<Peer> {
			            __safeDI_peerBuilder(safeDIOverrides: safeDIOverrides.peerBuilder, __safeDI_Root_loopConfiguration: safeDIOverrides)
			        }
			        return Root(session: session, screenBuilder: screenBuilder, peerBuilder: peerBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
		try await expectMockBuildsWhatProductionBuilds(fixture: fixture, output: output)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_spellsReceivedFunctionAsRawIdentifier_whenLoopMembersLabelIsRawIdentifier() async throws {
		let fixture = [
			Self.type("Session"),
			Self.type("Screen", "@Received let `c d`: Session", "@Instantiated let `a b`: Instantiator<Step>", "@Instantiated let detail: Detail"),
			Self.type("Detail", "@Received let `some thing`: Instantiator<Screen>", "@Received let peer: Instantiator<Peer>"),
			Self.type("Peer", "@Received let `some thing`: Instantiator<Screen>"),
			Self.type("Step", "@Instantiated let `c d`: Session", "@Instantiated let `some thing`: Instantiator<Screen>"),
			Self.type("Root", attributes: "(isRoot: true, generateMock: true)", "@Instantiated let `c d`: Session", "@Instantiated let `some thing`: Instantiator<Screen>", "@Instantiated let peer: Instantiator<Peer>"),
		]
		// `Step`’s function, between `Screen`’s and the call in it that makes `Screen` again, takes the loop’s level to hand that call, as the walk’s function nested in `Screen`’s reads `Screen`’s.
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            `c d`: (() -> Session)? = nil,
			            `some thing`: Screen.SafeDIMockConfiguration = .init(),
			            peer: ((Instantiator<Screen>) -> Peer)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                `c d`: `c d`,
			                `some thing`: `some thing`,
			                peer: peer
			            )
			        }

			        var `c d`: (() -> Session)? { __safeDI_storage.`c d` }
			        var `some thing`: Screen.SafeDIMockConfiguration { __safeDI_storage.`some thing` }
			        var peer: ((Instantiator<Screen>) -> Peer)? { __safeDI_storage.peer }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                `c d`: (() -> Session)?,
			                `some thing`: Screen.SafeDIMockConfiguration,
			                peer: ((Instantiator<Screen>) -> Peer)?
			            ) {
			                self.`c d` = `c d`
			                self.`some thing` = `some thing`
			                self.peer = peer
			            }

			            let `c d`: (() -> Session)?
			            let `some thing`: Screen.SafeDIMockConfiguration
			            let peer: ((Instantiator<Screen>) -> Peer)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        let `c d` = if let safeDIBuilder = safeDIOverrides.`c d` { safeDIBuilder() } else { Session() }
			        func `__safeDI_some thing`(`c d`: Session, __safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Screen {
			            let `some thing` = Instantiator<Screen> {
			                `__safeDI_some thing`(`c d`: `c d`, __safeDI_entered: __safeDI_Entered(configuration: (), top: __safeDI_entered.top?.has(0) == true ? __safeDI_entered.top : nil).entering(0, __safeDI_Root_loopConfiguration.`some thing`), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
			            }
			            let peer = Instantiator<Peer> {
			                __safeDI_peer(__safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
			            }
			            let `a b` = Instantiator<Step> { `__safeDI_a b`(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.`a b`), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
			            let detail = if let safeDIBuilder = __safeDI_entered.configuration.detail { safeDIBuilder(`some thing`, peer) } else { Detail(`some thing`: `some thing`, peer: peer) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(`c d`, `a b`, detail) } else { Screen(`c d`: `c d`, `a b`: `a b`, detail: detail) }
			        }
			        func `__safeDI_a b`(__safeDI_entered: __safeDI_Entered<Step.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Step {
			            let `c d` = if let safeDIBuilder = __safeDI_entered.configuration.`c d` { safeDIBuilder() } else { Session() }
			            let `some thing` = Instantiator<Screen> {
			                `__safeDI_some thing`(`c d`: `c d`, __safeDI_entered: __safeDI_entered.entering(0, Screen.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
			            }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(`c d`, `some thing`) } else { Step(`c d`: `c d`, `some thing`: `some thing`) }
			        }
			        func `__safeDI_some thing_received`(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Screen {
			            `__safeDI_some thing`(`c d`: `c d`, __safeDI_entered: __safeDI_entered, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
			        }
			        func __safeDI_peer(__safeDI_Root_loopConfiguration: SafeDIOverrides) -> Peer {
			            let `some thing` = Instantiator<Screen> {
			                `__safeDI_some thing_received`(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Root_loopConfiguration.`some thing`), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
			            }
			            return if let safeDIBuilder = safeDIOverrides.peer { safeDIBuilder(`some thing`) } else { Peer(`some thing`: `some thing`) }
			        }
			        let `some thing` = Instantiator<Screen> {
			            `__safeDI_some thing_received`(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.`some thing`), __safeDI_Root_loopConfiguration: safeDIOverrides)
			        }
			        let peer = Instantiator<Peer> {
			            __safeDI_peer(__safeDI_Root_loopConfiguration: safeDIOverrides)
			        }
			        return Root(`c d`: `c d`, `some thing`: `some thing`, peer: peer)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
		try await expectMockBuildsWhatProductionBuilds(fixture: fixture, output: output)
	}

	// MARK: Tests – Public mocks

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsPromotedBuildersFromCallersValue_whenPublicMocksPromotedBuildersReceiveEachOther() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("A", attributes: "(generateMock: .public)", "@Received let bBuilder: Instantiator<B>"),
			Self.type("B", "@Received let aBuilder: Instantiator<A>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"A+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension A {
			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            bBuilder: ((Instantiator<A>) -> B)? = nil,
			            aBuilder: ((Instantiator<B>) -> A)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                bBuilder: bBuilder,
			                aBuilder: aBuilder
			            )
			        }

			        public var bBuilder: ((Instantiator<A>) -> B)? { __safeDI_storage.bBuilder }
			        public var aBuilder: ((Instantiator<B>) -> A)? { __safeDI_storage.aBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                bBuilder: ((Instantiator<A>) -> B)?,
			                aBuilder: ((Instantiator<B>) -> A)?
			            ) {
			                self.bBuilder = bBuilder
			                self.aBuilder = aBuilder
			            }

			            let bBuilder: ((Instantiator<A>) -> B)?
			            let aBuilder: ((Instantiator<B>) -> A)?
			        }
			    }

			    public static func mock(
			        aBuilder: Instantiator<A>? = nil,
			        bBuilder: Instantiator<B>? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> A {
			        A.__safeDI_mock(aBuilder: aBuilder, bBuilder: bBuilder, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        aBuilder: Instantiator<A>? = nil,
			        bBuilder: Instantiator<B>? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> A {
			        func __safeDI_bBuilder() -> B {
			            let aBuilder = if let aBuilder { aBuilder } else { Instantiator<A>(__safeDI_aBuilder) }
			            return if let safeDIBuilder = safeDIOverrides.bBuilder { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
			        }
			        func __safeDI_aBuilder() -> A {
			            let bBuilder = if let bBuilder { bBuilder } else { Instantiator<B>(__safeDI_bBuilder) }
			            return if let safeDIBuilder = safeDIOverrides.aBuilder { safeDIBuilder(bBuilder) } else { A(bBuilder: bBuilder) }
			        }
			        let bBuilder = if let bBuilder { bBuilder } else { Instantiator<B>(__safeDI_bBuilder) }
			        return A(bBuilder: bBuilder)
			    }
			}

			extension A {
			    public enum __safeDI_A_mock_DC87377F9DD950EC {}
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	// MARK: Tests – Loops a mock reaches beside or beneath the mocked type

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsBuilderInsideItsFunction_whenConstantInsideItsTreeReceivesIt_withRoot() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true, generateMock: true)
				public struct Root: Instantiable {
				    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				    @Instantiated let aBuilder: Instantiator<A>
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public struct A: Instantiable {
				    public init(b: B) { self.b = b }
				    @Instantiated let b: B
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public struct B: Instantiable {
				    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				    @Received let aBuilder: Instantiator<A>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles == [
			"A+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension A {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            aBuilder: A.SafeDIMockConfiguration = .init(),
			            b: ((Instantiator<A>) -> B)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                aBuilder: aBuilder,
			                b: b
			            )
			        }

			        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
			        var b: ((Instantiator<A>) -> B)? { __safeDI_storage.b }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                aBuilder: A.SafeDIMockConfiguration,
			                b: ((Instantiator<A>) -> B)?
			            ) {
			                self.aBuilder = aBuilder
			                self.b = b
			            }

			            let aBuilder: A.SafeDIMockConfiguration
			            let b: ((Instantiator<A>) -> B)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> A {
			        func __safeDI_aBuilder(safeDIOverrides: A.SafeDIMockConfiguration) -> A {
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(safeDIOverrides: safeDIOverrides)
			            }
			            let b = if let safeDIBuilder = safeDIOverrides.b { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(b) } else { A(b: b) }
			        }
			        let aBuilder = Instantiator<A> {
			            __safeDI_aBuilder(safeDIOverrides: safeDIOverrides.aBuilder)
			        }
			        let b = if let safeDIBuilder = safeDIOverrides.b { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
			        return A(b: b)
			    }
			}
			#endif

			#if DEBUG
			extension A {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            b: ((Instantiator<A>) -> B)? = nil,
			            _ safeDIBuilder: ((B) -> A)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                b: b,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var b: ((Instantiator<A>) -> B)? { __safeDI_storage.b }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((B) -> A)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                b: ((Instantiator<A>) -> B)?,
			                safeDIBuilder: ((B) -> A)?
			            ) {
			                self.b = b
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let b: ((Instantiator<A>) -> B)?
			            let safeDIBuilder: ((B) -> A)?
			        }
			    }
			}
			#endif
			""",
			"B+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension B {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            aBuilder: A.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                aBuilder: aBuilder
			            )
			        }

			        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                aBuilder: A.SafeDIMockConfiguration
			            ) {
			                self.aBuilder = aBuilder
			            }

			            let aBuilder: A.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> B {
			        func __safeDI_aBuilder(safeDIOverrides: A.SafeDIMockConfiguration) -> A {
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(safeDIOverrides: safeDIOverrides)
			            }
			            let b = if let safeDIBuilder = safeDIOverrides.b { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(b) } else { A(b: b) }
			        }
			        let aBuilder = Instantiator<A> {
			            __safeDI_aBuilder(safeDIOverrides: safeDIOverrides.aBuilder)
			        }
			        return B(aBuilder: aBuilder)
			    }
			}
			#endif
			""",
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            aBuilder: A.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                aBuilder: aBuilder
			            )
			        }

			        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                aBuilder: A.SafeDIMockConfiguration
			            ) {
			                self.aBuilder = aBuilder
			            }

			            let aBuilder: A.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_aBuilder(safeDIOverrides: A.SafeDIMockConfiguration) -> A {
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(safeDIOverrides: safeDIOverrides)
			            }
			            let b = if let safeDIBuilder = safeDIOverrides.b { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(b) } else { A(b: b) }
			        }
			        let aBuilder = Instantiator<A> {
			            __safeDI_aBuilder(safeDIOverrides: safeDIOverrides.aBuilder)
			        }
			        return Root(aBuilder: aBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsBuilderInsideItsFunction_whenConstantInsideItsTreeReceivesIt_withoutRoot() async throws {
		// The loop of the _withRoot test with no root: `B`'s mock promotes `aBuilder`, whose tree receives it.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public struct A: Instantiable {
				    public init(b: B) { self.b = b }
				    @Instantiated let b: B
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public struct B: Instantiable {
				    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				    @Received let aBuilder: Instantiator<A>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles == [
			"A+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension A {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            aBuilder: A.SafeDIMockConfiguration = .init(),
			            b: ((Instantiator<A>) -> B)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                aBuilder: aBuilder,
			                b: b
			            )
			        }

			        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
			        var b: ((Instantiator<A>) -> B)? { __safeDI_storage.b }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                aBuilder: A.SafeDIMockConfiguration,
			                b: ((Instantiator<A>) -> B)?
			            ) {
			                self.aBuilder = aBuilder
			                self.b = b
			            }

			            let aBuilder: A.SafeDIMockConfiguration
			            let b: ((Instantiator<A>) -> B)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> A {
			        func __safeDI_aBuilder(safeDIOverrides: A.SafeDIMockConfiguration) -> A {
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(safeDIOverrides: safeDIOverrides)
			            }
			            let b = if let safeDIBuilder = safeDIOverrides.b { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(b) } else { A(b: b) }
			        }
			        let aBuilder = Instantiator<A> {
			            __safeDI_aBuilder(safeDIOverrides: safeDIOverrides.aBuilder)
			        }
			        let b = if let safeDIBuilder = safeDIOverrides.b { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
			        return A(b: b)
			    }
			}
			#endif

			#if DEBUG
			extension A {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            b: ((Instantiator<A>) -> B)? = nil,
			            _ safeDIBuilder: ((B) -> A)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                b: b,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var b: ((Instantiator<A>) -> B)? { __safeDI_storage.b }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((B) -> A)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                b: ((Instantiator<A>) -> B)?,
			                safeDIBuilder: ((B) -> A)?
			            ) {
			                self.b = b
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let b: ((Instantiator<A>) -> B)?
			            let safeDIBuilder: ((B) -> A)?
			        }
			    }
			}
			#endif
			""",
			"B+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension B {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            aBuilder: A.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                aBuilder: aBuilder
			            )
			        }

			        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                aBuilder: A.SafeDIMockConfiguration
			            ) {
			                self.aBuilder = aBuilder
			            }

			            let aBuilder: A.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> B {
			        func __safeDI_aBuilder(safeDIOverrides: A.SafeDIMockConfiguration) -> A {
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(safeDIOverrides: safeDIOverrides)
			            }
			            let b = if let safeDIBuilder = safeDIOverrides.b { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(b) } else { A(b: b) }
			        }
			        let aBuilder = Instantiator<A> {
			            __safeDI_aBuilder(safeDIOverrides: safeDIOverrides.aBuilder)
			        }
			        return B(aBuilder: aBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsEachOtherBuilderInsideEachFunction_whenNonRootMockedTypesBuildersReceiveEachOther() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public struct Parent: Instantiable {
				    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
				        self.aBuilder = aBuilder
				        self.bBuilder = bBuilder
				    }

				    @Instantiated let aBuilder: Instantiator<A>
				    @Instantiated let bBuilder: Instantiator<B>
				}
				""",
				"""
				@Instantiable
				public struct A: Instantiable {
				    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }
				    @Received let bBuilder: Instantiator<B>
				}
				""",
				"""
				@Instantiable
				public struct B: Instantiable {
				    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				    @Received let aBuilder: Instantiator<A>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles == [
			"Parent+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Parent {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            aBuilder: ((Instantiator<B>) -> A)? = nil,
			            bBuilder: ((Instantiator<A>) -> B)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                aBuilder: aBuilder,
			                bBuilder: bBuilder
			            )
			        }

			        var aBuilder: ((Instantiator<B>) -> A)? { __safeDI_storage.aBuilder }
			        var bBuilder: ((Instantiator<A>) -> B)? { __safeDI_storage.bBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                aBuilder: ((Instantiator<B>) -> A)?,
			                bBuilder: ((Instantiator<A>) -> B)?
			            ) {
			                self.aBuilder = aBuilder
			                self.bBuilder = bBuilder
			            }

			            let aBuilder: ((Instantiator<B>) -> A)?
			            let bBuilder: ((Instantiator<A>) -> B)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Parent {
			        func __safeDI_aBuilder() -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            return if let safeDIBuilder = safeDIOverrides.aBuilder { safeDIBuilder(bBuilder) } else { A(bBuilder: bBuilder) }
			        }
			        func __safeDI_bBuilder() -> B {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return if let safeDIBuilder = safeDIOverrides.bBuilder { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			        return Parent(aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsEachOtherBuilderInsideEachFunction_whenBuildersOfPromotedScopeReceiveEachOther() async throws {
		// Only `Top`'s mock reaches `Holder`, by promoting the `holder` that `Top` receives.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public struct Top: Instantiable {
				    public init(holder: Holder) { self.holder = holder }
				    @Received let holder: Holder
				}
				""",
				"""
				@Instantiable
				public struct Holder: Instantiable {
				    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
				        self.aBuilder = aBuilder
				        self.bBuilder = bBuilder
				    }

				    @Instantiated let aBuilder: Instantiator<A>
				    @Instantiated let bBuilder: Instantiator<B>
				}
				""",
				"""
				@Instantiable
				public struct A: Instantiable {
				    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }
				    @Received let bBuilder: Instantiator<B>
				}
				""",
				"""
				@Instantiable
				public struct B: Instantiable {
				    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				    @Received let aBuilder: Instantiator<A>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles == [
			"Top+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Top {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            holder: Holder.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                holder: holder
			            )
			        }

			        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                holder: Holder.SafeDIMockConfiguration
			            ) {
			                self.holder = holder
			            }

			            let holder: Holder.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Top {
			        func __safeDI_aBuilder(safeDIOverrides: ((Instantiator<B>) -> A)?, __safeDI_Holder_loopConfiguration: Holder.SafeDIMockConfiguration) -> A {
			            let bBuilder = Instantiator<B> {
			                __safeDI_bBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration.bBuilder, __safeDI_Holder_loopConfiguration: __safeDI_Holder_loopConfiguration)
			            }
			            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(bBuilder) } else { A(bBuilder: bBuilder) }
			        }
			        func __safeDI_bBuilder(safeDIOverrides: ((Instantiator<A>) -> B)?, __safeDI_Holder_loopConfiguration: Holder.SafeDIMockConfiguration) -> B {
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration.aBuilder, __safeDI_Holder_loopConfiguration: __safeDI_Holder_loopConfiguration)
			            }
			            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
			        }
			        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(safeDIOverrides: safeDIOverrides.aBuilder, __safeDI_Holder_loopConfiguration: safeDIOverrides)
			            }
			            let bBuilder = Instantiator<B> {
			                __safeDI_bBuilder(safeDIOverrides: safeDIOverrides.bBuilder, __safeDI_Holder_loopConfiguration: safeDIOverrides)
			            }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(aBuilder, bBuilder) } else { Holder(aBuilder: aBuilder, bBuilder: bBuilder) }
			        }
			        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
			        return Top(holder: holder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsBuilders_whenSiblingInstantiatorIsReceivedInsideLazyCycleOfEarlierSibling() async throws {
		let fixture = [
			"Parent.swift": """
			@Instantiable(generateMock: true)
			public struct Parent: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, qBuilder: Instantiator<Q>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			        self.qBuilder = qBuilder
			    }

			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let bBuilder: Instantiator<B>
			    @Instantiated let qBuilder: Instantiator<Q>
			}
			""",
			"A.swift": """
			@Instantiable
			public struct A: Instantiable {
			    public init(innerBBuilder: Instantiator<B>, qBuilder: Instantiator<Q>) {
			        self.innerBBuilder = innerBBuilder
			        self.qBuilder = qBuilder
			    }

			    @Instantiated let innerBBuilder: Instantiator<B>
			    @Received let qBuilder: Instantiator<Q>
			}
			""",
			"B.swift": """
			@Instantiable
			public struct B: Instantiable {
			    public init(innerABuilder: Instantiator<A>) { self.innerABuilder = innerABuilder }
			    @Instantiated let innerABuilder: Instantiator<A>
			}
			""",
			"Q.swift": """
			@Instantiable
			public struct Q: Instantiable {
			    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }
			    @Received let bBuilder: Instantiator<B>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: fixture,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles == [
			"Parent+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Parent {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            bBuilder: B.SafeDIMockConfiguration = .init(),
			            qBuilder: ((Instantiator<B>) -> Q)? = nil,
			            aBuilder: A.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                bBuilder: bBuilder,
			                qBuilder: qBuilder,
			                aBuilder: aBuilder
			            )
			        }

			        var bBuilder: B.SafeDIMockConfiguration { __safeDI_storage.bBuilder }
			        var qBuilder: ((Instantiator<B>) -> Q)? { __safeDI_storage.qBuilder }
			        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                bBuilder: B.SafeDIMockConfiguration,
			                qBuilder: ((Instantiator<B>) -> Q)?,
			                aBuilder: A.SafeDIMockConfiguration
			            ) {
			                self.bBuilder = bBuilder
			                self.qBuilder = qBuilder
			                self.aBuilder = aBuilder
			            }

			            let bBuilder: B.SafeDIMockConfiguration
			            let qBuilder: ((Instantiator<B>) -> Q)?
			            let aBuilder: A.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Parent {
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        func __safeDI_bBuilder(qBuilder: Instantiator<Q>, __safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>) -> B {
			            let innerABuilder = Instantiator<A> { __safeDI_innerABuilder(qBuilder: qBuilder, __safeDI_entered: __safeDI_entered.entering(1, A.SafeDIMockConfiguration(), nearestOfType: true)) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(innerABuilder) } else { B(innerABuilder: innerABuilder) }
			        }
			        func __safeDI_innerABuilder(qBuilder: Instantiator<Q>, __safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
			            let innerBBuilder = Instantiator<B> {
			                __safeDI_bBuilder(qBuilder: qBuilder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.innerBBuilder, nearestOfType: true))
			            }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(innerBBuilder, qBuilder) } else { A(innerBBuilder: innerBBuilder, qBuilder: qBuilder) }
			        }
			        func __safeDI_bBuilder_received(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>, __safeDI_Parent_loopConfiguration_qBuilder: SafeDIOverrides) -> B {
			            let qBuilder = Instantiator<Q> {
			                __safeDI_qBuilder_received(__safeDI_Parent_loopConfiguration: __safeDI_Parent_loopConfiguration_qBuilder)
			            }
			            return __safeDI_bBuilder(qBuilder: qBuilder, __safeDI_entered: __safeDI_entered)
			        }
			        func __safeDI_qBuilder(__safeDI_Parent_loopConfiguration: SafeDIOverrides) -> Q {
			            let bBuilder = Instantiator<B> {
			                __safeDI_bBuilder_received(__safeDI_entered: __safeDI_entered.enteringNearest(__safeDI_Parent_loopConfiguration.bBuilder), __safeDI_Parent_loopConfiguration_qBuilder: __safeDI_Parent_loopConfiguration)
			            }
			            return if let safeDIBuilder = safeDIOverrides.qBuilder { safeDIBuilder(bBuilder) } else { Q(bBuilder: bBuilder) }
			        }
			        func __safeDI_qBuilder_received(__safeDI_Parent_loopConfiguration: SafeDIOverrides) -> Q {
			            __safeDI_qBuilder(__safeDI_Parent_loopConfiguration: __safeDI_Parent_loopConfiguration)
			        }
			        let bBuilder = Instantiator<B> {
			            __safeDI_bBuilder_received(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.bBuilder), __safeDI_Parent_loopConfiguration_qBuilder: safeDIOverrides)
			        }
			        let qBuilder = Instantiator<Q> {
			            __safeDI_qBuilder_received(__safeDI_Parent_loopConfiguration: safeDIOverrides)
			        }
			        let aBuilder = Instantiator<A> { __safeDI_innerABuilder(qBuilder: qBuilder, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.aBuilder)) }
			        return Parent(aBuilder: aBuilder, bBuilder: bBuilder, qBuilder: qBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
		// The records make `qBuilder` again in `bBuilder`'s `_received` function, which hands it to the one function `B`'s
		// builds share, where the walk makes it again at the top of `bBuilder`'s own function: the values are the walk's.
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("Parent.mock()"),
				DifferentialValueProbe("Parent.mock().bBuilder.instantiate().innerABuilder.instantiate().qBuilder.instantiate().bBuilder.instantiate().innerABuilder.instantiate().innerBBuilder.instantiate()"),
				DifferentialValueProbe("Parent.mock().qBuilder.instantiate().bBuilder.instantiate().innerABuilder.instantiate().qBuilder.instantiate()"),
				DifferentialValueProbe("Parent.mock().aBuilder.instantiate().innerBBuilder.instantiate().innerABuilder.instantiate().qBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(#"""
				{
				    var log = [String]()
				    let parent = Parent.mock(safeDIOverrides: .init(
				        qBuilder: { bBuilder in log.append("qBuilder"); return Q(bBuilder: bBuilder) }
				    ))
				    _ = parent.bBuilder.instantiate().innerABuilder.instantiate().qBuilder.instantiate().bBuilder.instantiate()
				    _ = parent.qBuilder.instantiate().bBuilder.instantiate().innerABuilder.instantiate().qBuilder.instantiate()
				    _ = parent.aBuilder.instantiate().qBuilder.instantiate()
				    return log
				}()
				"""#),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsDisambiguatedBuilder_whenTreeOfTypeReceivedByValueReceivesItsInstantiator_andTypeSortsBeforeInstantiator() async throws {
		// Consumer receives `x: Abc`, and the Inner that Abc instantiates receives `x: Instantiator<Abc>`. The mock
		// builds both forms, under names of their own, and the Abc that the Instantiator builds is passed the wrapper its
		// function makes again of itself.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public struct Root: Instantiable {
				    public init(consumer: Consumer) { self.consumer = consumer }
				    @Instantiated let consumer: Consumer
				}
				""",
				"""
				@Instantiable
				public struct Consumer: Instantiable {
				    public init(x: Abc) { self.x = x }
				    @Received let x: Abc
				}
				""",
				"""
				@Instantiable
				public struct Abc: Instantiable {
				    public init(inner: Inner) { self.inner = inner }
				    @Instantiated let inner: Inner
				}
				""",
				"""
				@Instantiable
				public struct Inner: Instantiable {
				    public init(x: Instantiator<Abc>) { self.x = x }
				    @Received let x: Instantiator<Abc>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles == [
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            x_Instantiator__Abc: Abc.SafeDIMockConfiguration = .init(),
			            x_Abc: Abc.SafeDIMockConfiguration = .init(),
			            consumer: ((Abc) -> Consumer)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                x_Instantiator__Abc: x_Instantiator__Abc,
			                x_Abc: x_Abc,
			                consumer: consumer
			            )
			        }

			        var x_Instantiator__Abc: Abc.SafeDIMockConfiguration { __safeDI_storage.x_Instantiator__Abc }
			        var x_Abc: Abc.SafeDIMockConfiguration { __safeDI_storage.x_Abc }
			        var consumer: ((Abc) -> Consumer)? { __safeDI_storage.consumer }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                x_Instantiator__Abc: Abc.SafeDIMockConfiguration,
			                x_Abc: Abc.SafeDIMockConfiguration,
			                consumer: ((Abc) -> Consumer)?
			            ) {
			                self.x_Instantiator__Abc = x_Instantiator__Abc
			                self.x_Abc = x_Abc
			                self.consumer = consumer
			            }

			            let x_Instantiator__Abc: Abc.SafeDIMockConfiguration
			            let x_Abc: Abc.SafeDIMockConfiguration
			            let consumer: ((Abc) -> Consumer)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_x_Instantiator__Abc(safeDIOverrides: Abc.SafeDIMockConfiguration) -> Abc {
			            let x_Instantiator__Abc = Instantiator<Abc> {
			                __safeDI_x_Instantiator__Abc(safeDIOverrides: safeDIOverrides)
			            }
			            let inner: Inner = __safeDI_inner(x_Instantiator__Abc: x_Instantiator__Abc, safeDIOverrides: safeDIOverrides.inner)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(inner) } else { Abc(inner: inner) }
			        }
			        func __safeDI_inner(x_Instantiator__Abc: Instantiator<Abc>, safeDIOverrides: ((Instantiator<Abc>) -> Inner)?) -> Inner {
			            let x: Instantiator<Abc> = x_Instantiator__Abc
			            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(x) } else { Inner(x: x) }
			        }
			        let x_Instantiator__Abc = Instantiator<Abc> {
			            __safeDI_x_Instantiator__Abc(safeDIOverrides: safeDIOverrides.x_Instantiator__Abc)
			        }
			        func __safeDI_x_Abc(safeDIOverrides: Abc.SafeDIMockConfiguration) -> Abc {
			            let inner: Inner = __safeDI_inner(x_Instantiator__Abc: x_Instantiator__Abc, safeDIOverrides: safeDIOverrides.inner)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(inner) } else { Abc(inner: inner) }
			        }
			        let x_Abc: Abc = __safeDI_x_Abc(safeDIOverrides: safeDIOverrides.x_Abc)
			        func __safeDI_consumer() -> Consumer {
			            let x: Abc = x_Abc
			            return if let safeDIBuilder = safeDIOverrides.consumer { safeDIBuilder(x) } else { Consumer(x: x) }
			        }
			        let consumer: Consumer = __safeDI_consumer()
			        return Root(consumer: consumer)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsDisambiguatedBuilder_whenTreeOfTypeReceivedByValueReceivesItsInstantiator_andTypeSortsAfterInstantiator() async throws {
		// The graph of the test above with `Abc` renamed to `Xyz`, which sorts after `Instantiator<Xyz>`. The mock is
		// the same, with the type renamed.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public struct Root: Instantiable {
				    public init(consumer: Consumer) { self.consumer = consumer }
				    @Instantiated let consumer: Consumer
				}
				""",
				"""
				@Instantiable
				public struct Consumer: Instantiable {
				    public init(x: Xyz) { self.x = x }
				    @Received let x: Xyz
				}
				""",
				"""
				@Instantiable
				public struct Xyz: Instantiable {
				    public init(inner: Inner) { self.inner = inner }
				    @Instantiated let inner: Inner
				}
				""",
				"""
				@Instantiable
				public struct Inner: Instantiable {
				    public init(x: Instantiator<Xyz>) { self.x = x }
				    @Received let x: Instantiator<Xyz>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles == [
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            x_Instantiator__Xyz: Xyz.SafeDIMockConfiguration = .init(),
			            x_Xyz: Xyz.SafeDIMockConfiguration = .init(),
			            consumer: ((Xyz) -> Consumer)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                x_Instantiator__Xyz: x_Instantiator__Xyz,
			                x_Xyz: x_Xyz,
			                consumer: consumer
			            )
			        }

			        var x_Instantiator__Xyz: Xyz.SafeDIMockConfiguration { __safeDI_storage.x_Instantiator__Xyz }
			        var x_Xyz: Xyz.SafeDIMockConfiguration { __safeDI_storage.x_Xyz }
			        var consumer: ((Xyz) -> Consumer)? { __safeDI_storage.consumer }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                x_Instantiator__Xyz: Xyz.SafeDIMockConfiguration,
			                x_Xyz: Xyz.SafeDIMockConfiguration,
			                consumer: ((Xyz) -> Consumer)?
			            ) {
			                self.x_Instantiator__Xyz = x_Instantiator__Xyz
			                self.x_Xyz = x_Xyz
			                self.consumer = consumer
			            }

			            let x_Instantiator__Xyz: Xyz.SafeDIMockConfiguration
			            let x_Xyz: Xyz.SafeDIMockConfiguration
			            let consumer: ((Xyz) -> Consumer)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        func __safeDI_x_Instantiator__Xyz(safeDIOverrides: Xyz.SafeDIMockConfiguration) -> Xyz {
			            let x_Instantiator__Xyz = Instantiator<Xyz> {
			                __safeDI_x_Instantiator__Xyz(safeDIOverrides: safeDIOverrides)
			            }
			            let inner: Inner = __safeDI_inner(x_Instantiator__Xyz: x_Instantiator__Xyz, safeDIOverrides: safeDIOverrides.inner)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(inner) } else { Xyz(inner: inner) }
			        }
			        func __safeDI_inner(x_Instantiator__Xyz: Instantiator<Xyz>, safeDIOverrides: ((Instantiator<Xyz>) -> Inner)?) -> Inner {
			            let x: Instantiator<Xyz> = x_Instantiator__Xyz
			            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(x) } else { Inner(x: x) }
			        }
			        let x_Instantiator__Xyz = Instantiator<Xyz> {
			            __safeDI_x_Instantiator__Xyz(safeDIOverrides: safeDIOverrides.x_Instantiator__Xyz)
			        }
			        func __safeDI_x_Xyz(safeDIOverrides: Xyz.SafeDIMockConfiguration) -> Xyz {
			            let inner: Inner = __safeDI_inner(x_Instantiator__Xyz: x_Instantiator__Xyz, safeDIOverrides: safeDIOverrides.inner)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(inner) } else { Xyz(inner: inner) }
			        }
			        let x_Xyz: Xyz = __safeDI_x_Xyz(safeDIOverrides: safeDIOverrides.x_Xyz)
			        func __safeDI_consumer() -> Consumer {
			            let x: Xyz = x_Xyz
			            return if let safeDIBuilder = safeDIOverrides.consumer { safeDIBuilder(x) } else { Consumer(x: x) }
			        }
			        let consumer: Consumer = __safeDI_consumer()
			        return Root(consumer: consumer)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	// No time limit; see `mock_generatesWithinTimeLimit_whenReceivedDependenciesFormDeepChainOfDiamonds`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_generatesWithinTimeLimit_whenEveryReceivedInstantiatorPathFromEarlierSiblingsEndsInLoopOfInstantiators() async throws {
		// Each layer holds a Left and a Right service that both receive Instantiators of the two
		// services of the next layer, and the last layer's services receive an Instantiator of Ping,
		// which receives one of Pong, which receives one of Ping. Feature's mock promotes every one of
		// those Instantiators, so the number of received paths from any layer to that loop doubles
		// with each layer.
		let layerCount = 40
		let layerFiles = (0..<layerCount).flatMap { layer in
			let receivedProperties = layer == layerCount - 1
				? ["pingBuilder: Instantiator<Ping>"]
				: ["left\(layer + 1)Builder: Instantiator<Left\(layer + 1)>", "right\(layer + 1)Builder: Instantiator<Right\(layer + 1)>"]
			return ["Left\(layer)", "Right\(layer)"].map { type in
				"""
				@Instantiable
				public struct \(type): Instantiable {
				    public init(\(receivedProperties.joined(separator: ", "))) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				\(receivedProperties.map { "    @Received let \($0)" }.joined(separator: "\n"))
				}
				"""
			}
		}
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public struct Feature: Instantiable {
				    public init(left0Builder: Instantiator<Left0>, right0Builder: Instantiator<Right0>) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let left0Builder: Instantiator<Left0>
				    @Instantiated let right0Builder: Instantiator<Right0>
				}
				""",
				"""
				@Instantiable
				public struct Ping: Instantiable {
				    public init(pongBuilder: Instantiator<Pong>) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received let pongBuilder: Instantiator<Pong>
				}
				""",
				"""
				@Instantiable
				public struct Pong: Instantiable {
				    public init(pingBuilder: Instantiator<Ping>) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received let pingBuilder: Instantiator<Ping>
				}
				""",
			] + layerFiles,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			skipCompileVerification: true,
		)
		#expect(output.mockFiles.keys.sorted() == ["Feature+SafeDIMock.swift"])
		#expect(output.dependencyTreeFiles.isEmpty)
	}

	// No time limit; see `mock_generatesWithinTimeLimit_whenReceivedDependenciesFormDeepChainOfDiamonds`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_generatesWithinTimeLimit_whenEveryReceivedAliasPathFromEarlierSiblingsEndsInLoopOfInstantiatorsOfLazyCycles() async throws {
		// Each layer holds a Left and a Right service that instantiate Instantiators of each other and
		// receive aliases of the Instantiators of the two services of the next layer. The last layer's
		// services receive an alias of Ping's Instantiator, and Ping and Pong receive aliases of each other's.
		// Feature declares the aliases of the last layer first.
		let layerCount = 40
		let layerFiles = (0..<layerCount).flatMap { layer in
			let receivedProperties = layer == layerCount - 1
				? ["pingAlias: Instantiator<Ping>"]
				: ["left\(layer + 1)Alias: Instantiator<Left\(layer + 1)>", "right\(layer + 1)Alias: Instantiator<Right\(layer + 1)>"]
			return [("Left\(layer)", "Right\(layer)"), ("Right\(layer)", "Left\(layer)")].map { type, otherType in
				let instantiatedProperty = "inner\(otherType)Builder: Instantiator<\(otherType)>"
				return """
				@Instantiable
				public struct \(type): Instantiable {
				    public init(\(([instantiatedProperty] + receivedProperties).joined(separator: ", "))) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let \(instantiatedProperty)
				\(receivedProperties.map { "    @Received let \($0)" }.joined(separator: "\n"))
				}
				"""
			}
		}
		func alias(_ label: String, of fulfillingLabel: String, type: String) -> (property: String, declaration: String) {
			("\(label): \(type)", "@Received(fulfilledByDependencyNamed: \"\(fulfillingLabel)\", ofType: \(type).self) let \(label): \(type)")
		}
		let featureBuilders = (0..<layerCount).flatMap { ["left\($0)Builder: Instantiator<Left\($0)>", "right\($0)Builder: Instantiator<Right\($0)>"] } + ["pingBuilder: Instantiator<Ping>", "pongBuilder: Instantiator<Pong>"]
		let featureAliases = (0..<layerCount).reversed().flatMap { layer in
			["Left\(layer)", "Right\(layer)"].map { type in
				let label = type.prefix(1).lowercased() + type.dropFirst()
				return alias("\(label)Alias", of: "\(label)Builder", type: "Instantiator<\(type)>")
			}
		}
			+ [
				alias("pingAlias", of: "pingBuilder", type: "Instantiator<Ping>"),
				alias("pongAlias", of: "pongBuilder", type: "Instantiator<Pong>"),
			]
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public struct Feature: Instantiable {
				    public init(\((featureBuilders + featureAliases.map(\.property)).joined(separator: ", "))) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				\(featureBuilders.map { "    @Instantiated let \($0)" }.joined(separator: "\n"))
				\(featureAliases.map { "    \($0.declaration)" }.joined(separator: "\n"))
				}
				""",
				"""
				@Instantiable
				public struct Ping: Instantiable {
				    public init(pongAlias: Instantiator<Pong>) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received let pongAlias: Instantiator<Pong>
				}
				""",
				"""
				@Instantiable
				public struct Pong: Instantiable {
				    public init(pingAlias: Instantiator<Ping>) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received let pingAlias: Instantiator<Ping>
				}
				""",
			] + layerFiles,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			skipCompileVerification: true,
		)
		#expect(output.mockFiles.keys.sorted() == ["Feature+SafeDIMock.swift"])
		#expect(output.dependencyTreeFiles.isEmpty)
	}

	// MARK: Tests – Renames of a builder that builds the type renaming it

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsPromotedBuilderForTypesOwnRename_whenMockedTypeRenamesBuilderThatBuildsIt() async throws {
		// The mock promotes `nodeBuilder` to build Node, and the Node it builds aliases `nodeBuilder`
		// itself, so `__safeDI_nodeBuilder` wraps itself again for the alias.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Node: Instantiable {
				    public init(childBuilder: Instantiator<Node>) { self.childBuilder = childBuilder }
				    @Received(fulfilledByDependencyNamed: "nodeBuilder", ofType: Instantiator<Node>.self) let childBuilder: Instantiator<Node>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles == [
			"Node+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Node {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            nodeBuilder: ((Instantiator<Node>) -> Node)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                nodeBuilder: nodeBuilder
			            )
			        }

			        var nodeBuilder: ((Instantiator<Node>) -> Node)? { __safeDI_storage.nodeBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                nodeBuilder: ((Instantiator<Node>) -> Node)?
			            ) {
			                self.nodeBuilder = nodeBuilder
			            }

			            let nodeBuilder: ((Instantiator<Node>) -> Node)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Node {
			        func __safeDI_nodeBuilder() -> Node {
			            let nodeBuilder = Instantiator<Node>(__safeDI_nodeBuilder)
			            let childBuilder: Instantiator<Node> = nodeBuilder // Declared as Node.childBuilder
			            return if let safeDIBuilder = safeDIOverrides.nodeBuilder { safeDIBuilder(childBuilder) } else { Node(childBuilder: childBuilder) }
			        }
			        let nodeBuilder = Instantiator<Node>(__safeDI_nodeBuilder)
			        let childBuilder: Instantiator<Node> = nodeBuilder // Declared as Node.childBuilder
			        return Node(childBuilder: childBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsPromotedSendableBuilderForTypesOwnRename_whenMockedTypeRenamesSendableBuilderThatBuildsIt() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Node: Instantiable, Sendable {
				    public init(childBuilder: SendableInstantiator<Node>) { self.childBuilder = childBuilder }
				    @Received(fulfilledByDependencyNamed: "nodeBuilder", ofType: SendableInstantiator<Node>.self) let childBuilder: SendableInstantiator<Node>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles == [
			"Node+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Node {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            nodeBuilder: (@Sendable (SendableInstantiator<Node>) -> Node)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                nodeBuilder: nodeBuilder
			            )
			        }

			        var nodeBuilder: (@Sendable (SendableInstantiator<Node>) -> Node)? { __safeDI_storage.nodeBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                nodeBuilder: (@Sendable (SendableInstantiator<Node>) -> Node)?
			            ) {
			                self.nodeBuilder = nodeBuilder
			            }

			            let nodeBuilder: (@Sendable (SendableInstantiator<Node>) -> Node)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Node {
			        let __safeDI_nodeBuilder__safeDIBuilder = safeDIOverrides.nodeBuilder
			        @Sendable nonisolated func __safeDI_nodeBuilder() -> Node {
			            let nodeBuilder = SendableInstantiator<Node>(__safeDI_nodeBuilder)
			            let childBuilder: SendableInstantiator<Node> = nodeBuilder // Declared as Node.childBuilder
			            return if let safeDIBuilder = __safeDI_nodeBuilder__safeDIBuilder { safeDIBuilder(childBuilder) } else { Node(childBuilder: childBuilder) }
			        }
			        let nodeBuilder = SendableInstantiator<Node>(__safeDI_nodeBuilder)
			        let childBuilder: SendableInstantiator<Node> = nodeBuilder // Declared as Node.childBuilder
			        return Node(childBuilder: childBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_erasesBuilderMadeAgain_whenMockedTypeRenamesBuilderThatBuildsItErasingIt() async throws {
		// Holder's erasure lets the mock build `nodeBuilder: ErasedInstantiator<(), AnyNode>` from Node,
		// and the Node it builds aliases that instantiator, erased to another wrapper, which wraps the
		// instantiator `__safeDI_nodeBuilder` makes again of itself.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public final class AnyNode {
				    public init(_ node: Node) { self.node = node }
				    let node: Node
				}
				public struct AnyNodeFactory {
				    public init(_ builder: ErasedInstantiator<(), AnyNode>) { self.builder = builder }
				    let builder: ErasedInstantiator<(), AnyNode>
				}
				@Instantiable
				public final class Holder: Instantiable {
				    public init(nodeBuilder: ErasedInstantiator<(), AnyNode>) { self.nodeBuilder = nodeBuilder }
				    @Instantiated(fulfilledByType: "Node", erasedToConcreteExistential: true) let nodeBuilder: ErasedInstantiator<(), AnyNode>
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Node: Instantiable {
				    public init(childBuilder: AnyNodeFactory) { self.childBuilder = childBuilder }
				    @Received(fulfilledByDependencyNamed: "nodeBuilder", ofType: ErasedInstantiator<(), AnyNode>.self, erasedToConcreteExistential: true) let childBuilder: AnyNodeFactory
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles == [
			"Node+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Node {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            nodeBuilder: ((AnyNodeFactory) -> AnyNode)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                nodeBuilder: nodeBuilder
			            )
			        }

			        var nodeBuilder: ((AnyNodeFactory) -> AnyNode)? { __safeDI_storage.nodeBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                nodeBuilder: ((AnyNodeFactory) -> AnyNode)?
			            ) {
			                self.nodeBuilder = nodeBuilder
			            }

			            let nodeBuilder: ((AnyNodeFactory) -> AnyNode)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Node {
			        func __safeDI_nodeBuilder() -> AnyNode {
			            let nodeBuilder = ErasedInstantiator<(), AnyNode>(__safeDI_nodeBuilder)
			            let childBuilder: AnyNodeFactory = AnyNodeFactory(nodeBuilder) // Declared as Node.childBuilder
			            return if let safeDIBuilder = safeDIOverrides.nodeBuilder { safeDIBuilder(childBuilder) } else { AnyNode(Node(childBuilder: childBuilder)) }
			        }
			        let nodeBuilder = ErasedInstantiator<(), AnyNode>(__safeDI_nodeBuilder)
			        let childBuilder: AnyNodeFactory = AnyNodeFactory(nodeBuilder) // Declared as Node.childBuilder
			        return Node(childBuilder: childBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsPromotedBuilder_whenChildRenamesAgainMockedTypesRenameOfBuilderThatBuildsIt() async throws {
		// Node renames `nodeBuilder` to `middleBuilder`, and its child renames `middleBuilder` to
		// `childBuilder`. The Node that the promoted `nodeBuilder` builds renames the wrapper its
		// function makes again of itself.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Node: Instantiable {
				    public init(middleBuilder: Instantiator<Node>, child: Child) { self.middleBuilder = middleBuilder; self.child = child }
				    @Received(fulfilledByDependencyNamed: "nodeBuilder", ofType: Instantiator<Node>.self) let middleBuilder: Instantiator<Node>
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(childBuilder: Instantiator<Node>) { self.childBuilder = childBuilder }
				    @Received(fulfilledByDependencyNamed: "middleBuilder", ofType: Instantiator<Node>.self) let childBuilder: Instantiator<Node>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles == [
			"Node+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Node {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            nodeBuilder: Node.SafeDIMockConfiguration = .init(),
			            child: ((Instantiator<Node>) -> Child)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                nodeBuilder: nodeBuilder,
			                child: child
			            )
			        }

			        var nodeBuilder: Node.SafeDIMockConfiguration { __safeDI_storage.nodeBuilder }
			        var child: ((Instantiator<Node>) -> Child)? { __safeDI_storage.child }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                nodeBuilder: Node.SafeDIMockConfiguration,
			                child: ((Instantiator<Node>) -> Child)?
			            ) {
			                self.nodeBuilder = nodeBuilder
			                self.child = child
			            }

			            let nodeBuilder: Node.SafeDIMockConfiguration
			            let child: ((Instantiator<Node>) -> Child)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Node {
			        func __safeDI_nodeBuilder(safeDIOverrides: Node.SafeDIMockConfiguration) -> Node {
			            let nodeBuilder = Instantiator<Node> {
			                __safeDI_nodeBuilder(safeDIOverrides: safeDIOverrides)
			            }
			            let middleBuilder: Instantiator<Node> = nodeBuilder // Declared as Node.middleBuilder
			            let child: Child = __safeDI_child(middleBuilder: middleBuilder, safeDIOverrides: safeDIOverrides.child)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(middleBuilder, child) } else { Node(middleBuilder: middleBuilder, child: child) }
			        }
			        func __safeDI_child(middleBuilder: Instantiator<Node>, safeDIOverrides: ((Instantiator<Node>) -> Child)?) -> Child {
			            let childBuilder: Instantiator<Node> = middleBuilder // Declared as Child.childBuilder
			            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(childBuilder) } else { Child(childBuilder: childBuilder) }
			        }
			        let nodeBuilder = Instantiator<Node> {
			            __safeDI_nodeBuilder(safeDIOverrides: safeDIOverrides.nodeBuilder)
			        }
			        let middleBuilder: Instantiator<Node> = nodeBuilder // Declared as Node.middleBuilder
			        let child: Child = __safeDI_child(middleBuilder: middleBuilder, safeDIOverrides: safeDIOverrides.child)
			        return Node(middleBuilder: middleBuilder, child: child)
			    }
			}
			#endif

			#if DEBUG
			extension Node {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            child: ((Instantiator<Node>) -> Child)? = nil,
			            _ safeDIBuilder: ((Instantiator<Node>, Child) -> Node)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                child: child,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var child: ((Instantiator<Node>) -> Child)? { __safeDI_storage.child }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Instantiator<Node>, Child) -> Node)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                child: ((Instantiator<Node>) -> Child)?,
			                safeDIBuilder: ((Instantiator<Node>, Child) -> Node)?
			            ) {
			                self.child = child
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let child: ((Instantiator<Node>) -> Child)?
			            let safeDIBuilder: ((Instantiator<Node>, Child) -> Node)?
			        }
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsPromotedBuilder_whenRenameInsideItsTreeReceivesIt() async throws {
		// Screen receives `nodeBuilder`, which the mock promotes. Child, built inside the Node it builds,
		// aliases `nodeBuilder`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(nodeBuilder: Instantiator<Node>) { self.nodeBuilder = nodeBuilder }
				    @Received let nodeBuilder: Instantiator<Node>
				}
				""",
				"""
				@Instantiable
				public final class Node: Instantiable {
				    public init(child: Child) { self.child = child }
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(childBuilder: Instantiator<Node>) { self.childBuilder = childBuilder }
				    @Received(fulfilledByDependencyNamed: "nodeBuilder", ofType: Instantiator<Node>.self) let childBuilder: Instantiator<Node>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.mockFiles == [
			"Screen+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Screen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            nodeBuilder: Node.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                nodeBuilder: nodeBuilder
			            )
			        }

			        var nodeBuilder: Node.SafeDIMockConfiguration { __safeDI_storage.nodeBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                nodeBuilder: Node.SafeDIMockConfiguration
			            ) {
			                self.nodeBuilder = nodeBuilder
			            }

			            let nodeBuilder: Node.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        func __safeDI_nodeBuilder(safeDIOverrides: Node.SafeDIMockConfiguration) -> Node {
			            let nodeBuilder = Instantiator<Node> {
			                __safeDI_nodeBuilder(safeDIOverrides: safeDIOverrides)
			            }
			            let child: Child = __safeDI_child(nodeBuilder: nodeBuilder, safeDIOverrides: safeDIOverrides.child)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(child) } else { Node(child: child) }
			        }
			        func __safeDI_child(nodeBuilder: Instantiator<Node>, safeDIOverrides: ((Instantiator<Node>) -> Child)?) -> Child {
			            let childBuilder: Instantiator<Node> = nodeBuilder // Declared as Child.childBuilder
			            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(childBuilder) } else { Child(childBuilder: childBuilder) }
			        }
			        let nodeBuilder = Instantiator<Node> {
			            __safeDI_nodeBuilder(safeDIOverrides: safeDIOverrides.nodeBuilder)
			        }
			        return Screen(nodeBuilder: nodeBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsPromotedBuilder_whenTypeListedInAdditionalMocksToGenerateRenamesBuilderThatBuildsIt() async throws {
		// Node is defined in a dependent module without generateMock: true.
		let dependentModuleOutput = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public final class Node: Instantiable {
				    public init(childBuilder: Instantiator<Node>) { self.childBuilder = childBuilder }
				    @Received(fulfilledByDependencyNamed: "nodeBuilder", ofType: Instantiator<Node>.self) let childBuilder: Instantiator<Node>
				}
				""",
			],
			filesToDelete: &filesToDelete,
			moduleMembershipArguments: ["--module-name", "DependentModule", "--package-name", "Example"],
		)

		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				#SafeDIConfiguration(
				    additionalMocksToGenerate: [
				        "Node",
				    ]
				)
				""",
			],
			dependentModuleInfoPaths: [dependentModuleOutput.writtenModuleInfoOutputPath],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			// The verifier compiles one module, and `Node` is declared in another.
			skipCompileVerification: true,
		)
		#expect(output.mockFiles == [
			"Node+SafeDIMock.swift": generatedFileHeader + """
			#if canImport(DependentModule)
			import DependentModule
			#endif

			#if DEBUG
			extension Node {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            nodeBuilder: ((Instantiator<Node>) -> Node)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                nodeBuilder: nodeBuilder
			            )
			        }

			        var nodeBuilder: ((Instantiator<Node>) -> Node)? { __safeDI_storage.nodeBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                nodeBuilder: ((Instantiator<Node>) -> Node)?
			            ) {
			                self.nodeBuilder = nodeBuilder
			            }

			            let nodeBuilder: ((Instantiator<Node>) -> Node)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Node {
			        func __safeDI_nodeBuilder() -> Node {
			            let nodeBuilder = Instantiator<Node>(__safeDI_nodeBuilder)
			            let childBuilder: Instantiator<Node> = nodeBuilder // Declared as Node.childBuilder
			            return if let safeDIBuilder = safeDIOverrides.nodeBuilder { safeDIBuilder(childBuilder) } else { Node(childBuilder: childBuilder) }
			        }
			        let nodeBuilder = Instantiator<Node>(__safeDI_nodeBuilder)
			        let childBuilder: Instantiator<Node> = nodeBuilder // Declared as Node.childBuilder
			        return Node(childBuilder: childBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsMockedTypesRenameUnderItsOwnBindingName_whenRenameOnLoopSharesLabelWithPromotedDependency() async throws {
		// `Screen` renames `nodeBuilder` as `middleBuilder`, which `Node` renames again, so the rename is on the loop of
		// `nodeBuilder`. `Other` requires `middleBuilder: Tool`, which the mock promotes beside the rename, so the mock binds
		// the rename under a name of its own, and `__safeDI_nodeBuilder` wraps it again under that name.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Screen", attributes: "(generateMock: true)", "@Received(fulfilledByDependencyNamed: \"nodeBuilder\", ofType: Instantiator<Node>.self) let middleBuilder: Instantiator<Node>", "@Received let other: Other"),
			Self.type("Node", "@Received(fulfilledByDependencyNamed: \"middleBuilder\", ofType: Instantiator<Node>.self) let childBuilder: Instantiator<Node>"),
			Self.type("Other", "@Received let middleBuilder: Tool"),
			Self.type("Tool"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"Screen+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Screen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            nodeBuilder: ((Instantiator<Node>) -> Node)? = nil,
			            middleBuilder: (() -> Tool)? = nil,
			            other: ((Tool) -> Other)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                nodeBuilder: nodeBuilder,
			                middleBuilder: middleBuilder,
			                other: other
			            )
			        }

			        var nodeBuilder: ((Instantiator<Node>) -> Node)? { __safeDI_storage.nodeBuilder }
			        var middleBuilder: (() -> Tool)? { __safeDI_storage.middleBuilder }
			        var other: ((Tool) -> Other)? { __safeDI_storage.other }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                nodeBuilder: ((Instantiator<Node>) -> Node)?,
			                middleBuilder: (() -> Tool)?,
			                other: ((Tool) -> Other)?
			            ) {
			                self.nodeBuilder = nodeBuilder
			                self.middleBuilder = middleBuilder
			                self.other = other
			            }

			            let nodeBuilder: ((Instantiator<Node>) -> Node)?
			            let middleBuilder: (() -> Tool)?
			            let other: ((Tool) -> Other)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        func __safeDI_nodeBuilder() -> Node {
			            let middleBuilder_Instantiator__Node: Instantiator<Node> = Instantiator<Node>(__safeDI_nodeBuilder)
			            let childBuilder: Instantiator<Node> = middleBuilder_Instantiator__Node // Declared as Node.childBuilder
			            return if let safeDIBuilder = safeDIOverrides.nodeBuilder { safeDIBuilder(childBuilder) } else { Node(childBuilder: childBuilder) }
			        }
			        let nodeBuilder = Instantiator<Node>(__safeDI_nodeBuilder)
			        let middleBuilder_Instantiator__Node: Instantiator<Node> = nodeBuilder // Declared as Screen.middleBuilder
			        let middleBuilder = if let safeDIBuilder = safeDIOverrides.middleBuilder { safeDIBuilder() } else { Tool() }
			        let other = if let safeDIBuilder = safeDIOverrides.other { safeDIBuilder(middleBuilder) } else { Other(middleBuilder: middleBuilder) }
			        return Screen(middleBuilder: middleBuilder_Instantiator__Node, other: other)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	// MARK: Tests – Receives through a cycle-closing scope

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsNothingInsideClosedOnBuildersTree_whenOnlyCycleClosingCallReceivesBuilderThroughRequiredRename() async throws {
		// The `B` inside `A` calls the enclosing `__safeDI_bBuilder`, which binds its own `aBuilder`: nothing in `A`'s function reads one.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("Consumer", attributes: "(generateMock: true)", "@Received let bBuilder: Instantiator<B>"),
			Self.type("B", "@Instantiated let aBuilder: Instantiator<A>", "@Received(fulfilledByDependencyNamed: \"aBuilder\", ofType: Instantiator<A>.self) let aBuilderAlias: Instantiator<A>"),
			Self.type("A", "@Instantiated let bBuilder: Instantiator<B>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"Consumer+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Consumer {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            bBuilder: B.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                bBuilder: bBuilder
			            )
			        }

			        var bBuilder: B.SafeDIMockConfiguration { __safeDI_storage.bBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                bBuilder: B.SafeDIMockConfiguration
			            ) {
			                self.bBuilder = bBuilder
			            }

			            let bBuilder: B.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Consumer {
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>) -> B {
			            let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(1, A.SafeDIMockConfiguration())) }
			            let aBuilderAlias: Instantiator<A> = aBuilder // Declared as B.aBuilderAlias
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder, aBuilderAlias) } else { B(aBuilder: aBuilder, aBuilderAlias: aBuilderAlias) }
			        }
			        func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
			            let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.bBuilder, nearestOfType: true)) }
			            return A(bBuilder: bBuilder)
			        }
			        let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.bBuilder, nearestOfType: true)) }
			        return Consumer(bBuilder: bBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsNothingInsideClosedOnBuildersTree_whenOnlyCycleClosingCallReceivesBuilderThroughOnlyIfAvailableRename() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("Consumer", attributes: "(generateMock: true)", "@Received let bBuilder: Instantiator<B>"),
			Self.type("B", "@Instantiated let aBuilder: Instantiator<A>", "@Received(fulfilledByDependencyNamed: \"aBuilder\", ofType: Instantiator<A>.self, onlyIfAvailable: true) let aBuilderAlias: Instantiator<A>?"),
			Self.type("A", "@Instantiated let bBuilder: Instantiator<B>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"Consumer+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Consumer {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            bBuilder: B.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                bBuilder: bBuilder
			            )
			        }

			        var bBuilder: B.SafeDIMockConfiguration { __safeDI_storage.bBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                bBuilder: B.SafeDIMockConfiguration
			            ) {
			                self.bBuilder = bBuilder
			            }

			            let bBuilder: B.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Consumer {
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>) -> B {
			            let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(1, A.SafeDIMockConfiguration())) }
			            let aBuilderAlias: Instantiator<A>? = aBuilder // Declared as B.aBuilderAlias
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder, aBuilderAlias) } else { B(aBuilder: aBuilder, aBuilderAlias: aBuilderAlias) }
			        }
			        func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
			            let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.bBuilder, nearestOfType: true)) }
			            return A(bBuilder: bBuilder)
			        }
			        let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.bBuilder, nearestOfType: true)) }
			        return Consumer(bBuilder: bBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsBuilderInsideItsOwnFunction_whenItsTypeReceivesItBesideCycleClosingCallThatReceivesItThroughRename() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("Consumer", attributes: "(generateMock: true)", "@Received let bBuilder: Instantiator<B>"),
			Self.type("B", "@Instantiated let aBuilder: Instantiator<A>", "@Received(fulfilledByDependencyNamed: \"aBuilder\", ofType: Instantiator<A>.self, onlyIfAvailable: true) let aBuilderAlias: Instantiator<A>?"),
			Self.type("A", "@Instantiated let bBuilder: Instantiator<B>", "@Received let aBuilder: Instantiator<A>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"Consumer+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Consumer {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            bBuilder: B.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                bBuilder: bBuilder
			            )
			        }

			        var bBuilder: B.SafeDIMockConfiguration { __safeDI_storage.bBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                bBuilder: B.SafeDIMockConfiguration
			            ) {
			                self.bBuilder = bBuilder
			            }

			            let bBuilder: B.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Consumer {
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>) -> B {
			            let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(1, A.SafeDIMockConfiguration())) }
			            let aBuilderAlias: Instantiator<A>? = aBuilder // Declared as B.aBuilderAlias
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder, aBuilderAlias) } else { B(aBuilder: aBuilder, aBuilderAlias: aBuilderAlias) }
			        }
			        func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
			            let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered) }
			            let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.bBuilder, nearestOfType: true)) }
			            return A(bBuilder: bBuilder, aBuilder: aBuilder)
			        }
			        let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.bBuilder, nearestOfType: true)) }
			        return Consumer(bBuilder: bBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsValueBeforeBuilderThatReceivesIt_whenValuesTreeCallsEnclosingFunctionOfTypeThatRenamesTheBuilder() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true)", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("Consumer", attributes: "(generateMock: true)", "@Received let bBuilder: Instantiator<B>"),
			Self.type("B", "@Instantiated let c: C", "@Instantiated let aBuilder: Instantiator<A>", "@Received(fulfilledByDependencyNamed: \"aBuilder\", ofType: Instantiator<A>.self) let aBuilderAlias: Instantiator<A>"),
			Self.type("C", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("A", "@Received let c: C"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"Consumer+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Consumer {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            bBuilder: B.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                bBuilder: bBuilder
			            )
			        }

			        var bBuilder: B.SafeDIMockConfiguration { __safeDI_storage.bBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                bBuilder: B.SafeDIMockConfiguration
			            ) {
			                self.bBuilder = bBuilder
			            }

			            let bBuilder: B.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Consumer {
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>) -> B {
			            let c: C = __safeDI_c(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.c))
			            let aBuilder = Instantiator<A> {
			                __safeDI_aBuilder(c: c, safeDIOverrides: __safeDI_entered.configuration.aBuilder)
			            }
			            let aBuilderAlias: Instantiator<A> = aBuilder // Declared as B.aBuilderAlias
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(c, aBuilder, aBuilderAlias) } else { B(c: c, aBuilder: aBuilder, aBuilderAlias: aBuilderAlias) }
			        }
			        func __safeDI_c(__safeDI_entered: __safeDI_Entered<C.SafeDIMockConfiguration>) -> C {
			            let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(0, B.SafeDIMockConfiguration(), nearestOfType: true)) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder) } else { C(bBuilder: bBuilder) }
			        }
			        func __safeDI_aBuilder(c: C, safeDIOverrides: ((C) -> A)?) -> A {
			            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(c) } else { A(c: c) }
			        }
			        let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.bBuilder, nearestOfType: true)) }
			        return Consumer(bBuilder: bBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsMatesThroughLevelsConfiguration_whenMemberTakesLaterMemberAsCycleParameter() async throws {
		// `aBuilder` receives `bBuilder`, which `C` builds again beneath it, and `bBuilder` is built after it on the root’s
		// loop: `aBuilder`’s function takes no `bBuilder` but its level’s configuration, of which it makes `bBuilder` again,
		// and `C`, a level that leaves out `aBuilder`’s configuration, hands one whose `aBuilder` field takes its default.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("Root", attributes: "(isRoot: true, generateMock: true)", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"),
			Self.type("A", "@Received let bBuilder: Instantiator<B>", "@Instantiated let cBuilder: Instantiator<C>"),
			Self.type("B", "@Received let aBuilder: Instantiator<A>"),
			Self.type("C", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            aBuilder: A.SafeDIMockConfiguration = .init(),
			            bBuilder: ((Instantiator<A>) -> B)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                aBuilder: aBuilder,
			                bBuilder: bBuilder
			            )
			        }

			        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
			        var bBuilder: ((Instantiator<A>) -> B)? { __safeDI_storage.bBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                aBuilder: A.SafeDIMockConfiguration,
			                bBuilder: ((Instantiator<A>) -> B)?
			            ) {
			                self.aBuilder = aBuilder
			                self.bBuilder = bBuilder
			            }

			            let aBuilder: A.SafeDIMockConfiguration
			            let bBuilder: ((Instantiator<A>) -> B)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> A {
			            let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.passing(__safeDI_Root_loopConfiguration.bBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
			            let cBuilder = Instantiator<C> { __safeDI_cBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.cBuilder)) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder, cBuilder) } else { A(bBuilder: bBuilder, cBuilder: cBuilder) }
			        }
			        func __safeDI_cBuilder(__safeDI_entered: __safeDI_Entered<C.SafeDIMockConfiguration>) -> C {
			            let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: .init(aBuilder: safeDIOverrides.aBuilder, bBuilder: __safeDI_entered.configuration.bBuilder)) }
			            let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.bBuilder), __safeDI_Root_loopConfiguration: .init(aBuilder: safeDIOverrides.aBuilder, bBuilder: __safeDI_entered.configuration.bBuilder)) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder, bBuilder) } else { C(aBuilder: aBuilder, bBuilder: bBuilder) }
			        }
			        func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<((Instantiator<A>) -> B)?>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> B {
			            let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered(configuration: (), top: __safeDI_entered.top?.has(0) == true ? __safeDI_entered.top : nil).entering(0, __safeDI_Root_loopConfiguration.aBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
			            return if let safeDIBuilder = __safeDI_entered.configuration { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
			        }
			        let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.aBuilder), __safeDI_Root_loopConfiguration: safeDIOverrides) }
			        let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.passing(safeDIOverrides.bBuilder), __safeDI_Root_loopConfiguration: .init(aBuilder: safeDIOverrides.aBuilder, bBuilder: safeDIOverrides.bBuilder)) }
			        return Root(aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	// MARK: Tests – A call of another module's public mock on a loop

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsCallsWrapperInsideItsFunction_whenPublicMockCallIsMemberOfLoopOfBuilders() async throws {
		// `Node`’s tree receives `nodeBuilder`, so `Screen`’s mock promotes it, a loop of one builder whose function calls
		// `Node`’s public mock: the function first wraps itself again, binds the `apiBuilder` the call passes up, and returns
		// the call.
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			ModuleFixture(name: "Feature", packageName: "Feature", swiftFileContent: [
				"""
				import SafeDI

				public protocol Api {}

				@Instantiable(generateMock: .public)
				public final class Node: Instantiable {
				    init(api: any Api, step: Step) { self.api = api; self.step = step }
				    @Instantiated let api: any Api
				    @Instantiated let step: Step
				}

				@Instantiable
				public final class Step: Instantiable {
				    public init(nodeBuilder: Instantiator<Node>) { self.nodeBuilder = nodeBuilder }
				    @Received let nodeBuilder: Instantiator<Node>
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
				"""
				import SafeDI
				import Feature

				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(node: Node) { self.node = node }
				    @Instantiated let node: Node
				}
				""",
			], dependencies: ["Feature"]),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            nodeBuilder: Node.SafeDIOverrides = .init(),
		            node: Node.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                nodeBuilder: nodeBuilder,
		                node: node
		            )
		        }

		        var nodeBuilder: Node.SafeDIOverrides { __safeDI_storage.nodeBuilder }
		        var node: Node.SafeDIOverrides { __safeDI_storage.node }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                nodeBuilder: Node.SafeDIOverrides,
		                node: Node.SafeDIOverrides
		            ) {
		                self.nodeBuilder = nodeBuilder
		                self.node = node
		            }

		            let nodeBuilder: Node.SafeDIOverrides
		            let node: Node.SafeDIOverrides
		        }
		    }

		    static func mock(
		        apiBuilder: @escaping () -> any Api,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let __safeDI_apiBuilder = apiBuilder
		        _ = Node.__safeDI_Node_mock_836E5FB7AC49A953.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        func __safeDI_nodeBuilder() -> Node {
		            let nodeBuilder = Instantiator<Node>(__safeDI_nodeBuilder)
		            let apiBuilder: () -> any Api = __safeDI_apiBuilder
		            return Node.__safeDI_mock(apiBuilder: .init(__safeDI_noScope: apiBuilder), nodeBuilder: nodeBuilder, safeDIOverrides: safeDIOverrides.nodeBuilder)
		        }
		        let nodeBuilder = Instantiator<Node>(__safeDI_nodeBuilder)
		        _ = Node.__safeDI_Node_mock_836E5FB7AC49A953.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        func __safeDI_node() -> Node {
		            let apiBuilder: () -> any Api = __safeDI_apiBuilder
		            return Node.__safeDI_mock(apiBuilder: .init(__safeDI_noScope: apiBuilder), nodeBuilder: nodeBuilder, safeDIOverrides: safeDIOverrides.node)
		        }
		        let node: Node = __safeDI_node()
		        return Screen(node: node)
		    }
		}
		#endif
		"""])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A root that declares an erased builder of each of `screenCount` screens, each of which receives the builders of the
	/// screens one, two and five after it, round the ring.
	private static func screensOpeningOneAnother(screenCount: Int) -> [String] {
		var files = ["public protocol Screen {}"]
		for index in 0..<screenCount {
			files.append(type("S\(index)", openedScreenIndices(from: index, screenCount: screenCount).map { "@Received let s\($0)Builder: ErasedInstantiator<(), any Screen>" }, conformances: ", Screen"))
		}
		files.append(type("Root", attributes: "(isRoot: true, generateMock: true)", (0..<screenCount).map { "@Instantiated(fulfilledByType: \"S\($0)\") let s\($0)Builder: ErasedInstantiator<(), any Screen>" }))
		return files
	}

	/// The screens the screen at `index` opens, among `screenCount` (see `screensOpeningOneAnother(screenCount:)`).
	private static func openedScreenIndices(from index: Int, screenCount: Int) -> [Int] {
		[1, 2, 5].map { (index + $0) % screenCount }
	}

	/// `Step` declares its own `session` and closes a cycle on `screenBuilder`, so `__safeDI_screenBuilder` takes
	/// `session`, and `Detail` receives `screenBuilder` inside its tree.
	private static let loopMemberTakingCycleParameterFixture = [
		type("Session"),
		type("Screen", "@Received let session: Session", "@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail"),
		type("Detail", "@Received let screenBuilder: Instantiator<Screen>"),
		type("Step", "@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"),
		type("Root", attributes: "(isRoot: true, generateMock: true)", "@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"),
	]

	/// `T4` receives `t4Builder`, which builds it, only if available, and `t2Builder` only if available, which waits on
	/// `t3`, which requires `t4Builder`: that receive is left `nil`, and `t4Builder` still receives itself.
	private static let typeReceivingItsBuilderOnlyIfAvailableBesideReceiveLeftNilThroughValueFixture = [
		type("Root", attributes: "(isRoot: true, generateMock: true)", "@Instantiated let t2Builder: Instantiator<T2>", "@Instantiated let t4Builder: Instantiator<T4>", "@Instantiated let t3: T3"),
		type("T2", "@Received(onlyIfAvailable: true) let t3: T3?"),
		type("T3", "@Received let t4Builder: Instantiator<T4>"),
		type("T4", "@Received(onlyIfAvailable: true) let t4Builder: Instantiator<T4>?", "@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?"),
	]

	/// `T4` receives `t4Builder`, which builds it, through a rename, and `t2Builder` only if available, which waits on `t3`,
	/// which waits on `t4Builder`: that receive is left `nil`, and `t4Builder` still receives itself.
	private static let builderRenamedByItsTypeBesideBuilderWaitingOnItThroughValueFixture = [
		type("Root", attributes: "(isRoot: true, generateMock: true)", "@Instantiated let t2Builder: Instantiator<T2>", "@Instantiated let t4Builder: Instantiator<T4>", "@Instantiated let t3: T3"),
		type("T2", "@Received(onlyIfAvailable: true) let t3: T3?"),
		type("T3", "@Instantiated let t4: T4"),
		type("T4", "@Received(fulfilledByDependencyNamed: \"t4Builder\", ofType: Instantiator<T4>.self) let t4BuilderAlias: Instantiator<T4>", "@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?"),
	]

	/// `aBuilder` and `bBuilder` receive each other, and `A` receives `cBuilder` only if available; `cBuilder` waits on `v`,
	/// which waits on `aBuilder`: that receive is left `nil`, and the two builders are still a loop.
	private static let twoBuilderLoopBesideReceiveWaitingOnItThroughValueFixture = [
		type("Root", attributes: "(isRoot: true, generateMock: true)", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>", "@Instantiated let cBuilder: Instantiator<C>", "@Instantiated let v: V"),
		type("A", "@Received let bBuilder: Instantiator<B>", "@Received(onlyIfAvailable: true) let cBuilder: Instantiator<C>?"),
		type("B", "@Received let aBuilder: Instantiator<A>"),
		type("C", "@Received let v: V"),
		type("V", "@Received let aBuilder: Instantiator<A>"),
	]

	/// `fixture`'s files, named by their position.
	private static func fixtureFiles(_ fixture: [String]) -> [String: String] {
		var fixtureFiles = [String: String]()
		for (index, file) in fixture.enumerated() {
			fixtureFiles["File\(index).swift"] = file
		}
		return fixtureFiles
	}

	/// Expects `Root.mock()` to build the values `Root()` builds, with the code `output` generated for `fixture`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectMockBuildsWhatProductionBuilds(fixture: [String], output: TestOutput, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let fixtureFiles = Self.fixtureFiles(fixture)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(
				fixtureFiles: fixtureFiles,
				generatedFiles: output.dependencyTreeFiles.merging(["Root+ProductionMock.swift": "extension Root {\n    static func mock() -> Root {\n        Root()\n    }\n}\n"]) { first, _ in first },
			),
			probes: [DifferentialValueProbe("Root.mock()")],
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}

	@Test
	mutating func mock_rebindsInstantiatedMemberBesidePromotedMember_whenPublicMocksLoopHoldsBoth() async throws {
		// `B`, built at the mock’s root, rebinds two members of its loop: `aBuilder`, which the public mock promotes and its caller
		// may pass, and `cBuilder`, which `A` instantiates and no caller passes, so only `aBuilder` reads the parameter.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			Self.type("A", attributes: "(generateMock: .public)", "@Received let bBuilder: Instantiator<B>", "@Instantiated let cBuilder: Instantiator<C>"),
			Self.type("B", "@Received let aBuilder: Instantiator<A>", "@Received let cBuilder: Instantiator<C>"),
			Self.type("C", "@Received let bBuilder: Instantiator<B>"),
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"A+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension A {
			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            cBuilder: ((Instantiator<B>) -> C)? = nil,
			            bBuilder: ((Instantiator<A>, Instantiator<C>) -> B)? = nil,
			            aBuilder: __safeDI_A_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                cBuilder: cBuilder,
			                bBuilder: bBuilder,
			                aBuilder: aBuilder
			            )
			        }

			        public var cBuilder: ((Instantiator<B>) -> C)? { __safeDI_storage.cBuilder }
			        public var bBuilder: ((Instantiator<A>, Instantiator<C>) -> B)? { __safeDI_storage.bBuilder }
			        public var aBuilder: __safeDI_A_MockConfiguration { __safeDI_storage.aBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                cBuilder: ((Instantiator<B>) -> C)?,
			                bBuilder: ((Instantiator<A>, Instantiator<C>) -> B)?,
			                aBuilder: __safeDI_A_MockConfiguration
			            ) {
			                self.cBuilder = cBuilder
			                self.bBuilder = bBuilder
			                self.aBuilder = aBuilder
			            }

			            let cBuilder: ((Instantiator<B>) -> C)?
			            let bBuilder: ((Instantiator<A>, Instantiator<C>) -> B)?
			            let aBuilder: __safeDI_A_MockConfiguration
			        }
			    }

			    public static func mock(
			        aBuilder: Instantiator<A>? = nil,
			        bBuilder: Instantiator<B>? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> A {
			        A.__safeDI_mock(aBuilder: aBuilder, bBuilder: bBuilder, safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        aBuilder: Instantiator<A>? = nil,
			        bBuilder: Instantiator<B>? = nil,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> A {
			        func __safeDI_cBuilder(safeDIOverrides: ((Instantiator<B>) -> C)?, __safeDI_A_loopConfiguration: SafeDIOverrides) -> C {
			            let bBuilder = if let bBuilder { bBuilder } else { Instantiator<B> {
			                __safeDI_bBuilder(__safeDI_A_loopConfiguration: __safeDI_A_loopConfiguration)
			            } }
			            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(bBuilder) } else { C(bBuilder: bBuilder) }
			        }
			        func __safeDI_bBuilder(__safeDI_A_loopConfiguration: SafeDIOverrides) -> B {
			            let aBuilder = if let aBuilder { aBuilder } else { Instantiator<A> {
			                __safeDI_aBuilder(safeDIOverrides: __safeDI_A_loopConfiguration.aBuilder, __safeDI_A_loopConfiguration: __safeDI_A_loopConfiguration)
			            } }
			            let cBuilder = Instantiator<C> {
			                __safeDI_cBuilder(safeDIOverrides: __safeDI_A_loopConfiguration.cBuilder, __safeDI_A_loopConfiguration: __safeDI_A_loopConfiguration)
			            }
			            return if let safeDIBuilder = safeDIOverrides.bBuilder { safeDIBuilder(aBuilder, cBuilder) } else { B(aBuilder: aBuilder, cBuilder: cBuilder) }
			        }
			        func __safeDI_aBuilder(safeDIOverrides: __safeDI_A_MockConfiguration, __safeDI_A_loopConfiguration: SafeDIOverrides) -> A {
			            let bBuilder = if let bBuilder { bBuilder } else { Instantiator<B> {
			                __safeDI_bBuilder(__safeDI_A_loopConfiguration: __safeDI_A_loopConfiguration)
			            } }
			            let cBuilder = Instantiator<C> {
			                __safeDI_cBuilder_(bBuilder: bBuilder, safeDIOverrides: safeDIOverrides.cBuilder)
			            }
			            return A.__safeDI_init(bBuilder: bBuilder, cBuilder: cBuilder, safeDIBuilder: safeDIOverrides.safeDIBuilder)
			        }
			        func __safeDI_cBuilder_(bBuilder: Instantiator<B>, safeDIOverrides: ((Instantiator<B>) -> C)?) -> C {
			            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(bBuilder) } else { C(bBuilder: bBuilder) }
			        }
			        let cBuilder = Instantiator<C> {
			            __safeDI_cBuilder(safeDIOverrides: safeDIOverrides.cBuilder, __safeDI_A_loopConfiguration: safeDIOverrides)
			        }
			        let bBuilder = if let bBuilder { bBuilder } else { Instantiator<B> {
			            __safeDI_bBuilder(__safeDI_A_loopConfiguration: safeDIOverrides)
			        } }
			        return A(bBuilder: bBuilder, cBuilder: cBuilder)
			    }
			}

			extension A {
			    public enum __safeDI_A_mock_DC87377F9DD950EC {}
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_entersRootsLoopFunctionFromRootsPlaces_whenBodyBelowRootCallsIt() async throws {
		// `T5`, deep in `T3`’s tree, reads `T1`’s builder only if available, which the root’s own loop function makes: the
		// function is entered from the root’s places, as 2.4.5 builds it, not from the places `T3`’s tree entered, so `T1`
		// made there reads none of `T3`’s configuration of it.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(generateMock: true)
			public final class T1: Instantiable {
				public init(t1Builder: Instantiator<T1>, t3Builder: Instantiator<T3>, t4Builder: Instantiator<T4>) { self.t1Builder = t1Builder; self.t3Builder = t3Builder; self.t4Builder = t4Builder }
				@Instantiated let t1Builder: Instantiator<T1>
				@Received let t3Builder: Instantiator<T3>
				@Received let t4Builder: Instantiator<T4>
			}

			@Instantiable
			public final class T3: Instantiable {
				public init(t5: T5, t4Builder: Instantiator<T4>) { self.t5 = t5; self.t4Builder = t4Builder }
				@Instantiated let t5: T5
				@Instantiated let t4Builder: Instantiator<T4>
			}

			@Instantiable
			public final class T4: Instantiable {
				public init(t3Builder: Instantiator<T3>) { self.t3Builder = t3Builder }
				@Instantiated let t3Builder: Instantiator<T3>
			}

			@Instantiable
			public final class T5: Instantiable {
				public init(t1Builder: Instantiator<T1>?) { self.t1Builder = t1Builder }
				@Received(onlyIfAvailable: true) let t1Builder: Instantiator<T1>?
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"T1+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension T1 {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            t1Builder: T1.SafeDIMockConfiguration = .init(),
			            t3Builder: T3.SafeDIMockConfiguration = .init(),
			            t4Builder: T4.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                t1Builder: t1Builder,
			                t3Builder: t3Builder,
			                t4Builder: t4Builder
			            )
			        }

			        var t1Builder: T1.SafeDIMockConfiguration { __safeDI_storage.t1Builder }
			        var t3Builder: T3.SafeDIMockConfiguration { __safeDI_storage.t3Builder }
			        var t4Builder: T4.SafeDIMockConfiguration { __safeDI_storage.t4Builder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                t1Builder: T1.SafeDIMockConfiguration,
			                t3Builder: T3.SafeDIMockConfiguration,
			                t4Builder: T4.SafeDIMockConfiguration
			            ) {
			                self.t1Builder = t1Builder
			                self.t3Builder = t3Builder
			                self.t4Builder = t4Builder
			            }

			            let t1Builder: T1.SafeDIMockConfiguration
			            let t3Builder: T3.SafeDIMockConfiguration
			            let t4Builder: T4.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> T1 {
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        func __safeDI_t1Builder(__safeDI_entered: __safeDI_Entered<T1.SafeDIMockConfiguration>, __safeDI_T1_loopConfiguration: SafeDIOverrides) -> T1 {
			            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_Entered(configuration: (), top: __safeDI_entered.top?.has(1) == true ? __safeDI_entered.top : nil).entering(1, __safeDI_T1_loopConfiguration.t3Builder), __safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration) }
			            let t4Builder = Instantiator<T4> { __safeDI_t4Builder_(__safeDI_entered: __safeDI_Entered(configuration: (), top: __safeDI_entered.top?.has(2) == true ? __safeDI_entered.top : nil).entering(2, __safeDI_T1_loopConfiguration.t4Builder), __safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration) }
			            let t1Builder = Instantiator<T1> { __safeDI_t1Builder(__safeDI_entered: __safeDI_entered.entering(0, T1.SafeDIMockConfiguration()), __safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t1Builder, t3Builder, t4Builder) } else { T1(t1Builder: t1Builder, t3Builder: t3Builder, t4Builder: t4Builder) }
			        }
			        func __safeDI_t3Builder(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_T1_loopConfiguration: SafeDIOverrides) -> T3 {
			            let t1Builder = Instantiator<T1> { __safeDI_t1Builder(__safeDI_entered: __safeDI_Entered(configuration: (), top: __safeDI_entered.top?.has(0) == true ? __safeDI_entered.top : nil).entering(0, __safeDI_T1_loopConfiguration.t1Builder), __safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration) }
			            let t5 = if let safeDIBuilder = __safeDI_entered.configuration.t5 { safeDIBuilder(t1Builder) } else { T5(t1Builder: t1Builder) }
			            let t4Builder = Instantiator<T4> { __safeDI_t4Builder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.t4Builder), __safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t5, t4Builder) } else { T3(t5: t5, t4Builder: t4Builder) }
			        }
			        func __safeDI_t4Builder(__safeDI_entered: __safeDI_Entered<T4.SafeDIMockConfiguration>, __safeDI_T1_loopConfiguration: SafeDIOverrides) -> T4 {
			            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(1, T3.SafeDIMockConfiguration()), __safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder) } else { T4(t3Builder: t3Builder) }
			        }
			        func __safeDI_t4Builder_(__safeDI_entered: __safeDI_Entered<T4.SafeDIMockConfiguration>, __safeDI_T1_loopConfiguration: SafeDIOverrides) -> T4 {
			            let t1Builder = Instantiator<T1> { __safeDI_t1Builder(__safeDI_entered: __safeDI_Entered(configuration: (), top: __safeDI_entered.top?.has(0) == true ? __safeDI_entered.top : nil).entering(0, __safeDI_T1_loopConfiguration.t1Builder), __safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration) }
			            let t3Builder = Instantiator<T3> { __safeDI_t3Builder_(t1Builder: t1Builder, __safeDI_entered: __safeDI_entered.entering(1, T3.SafeDIMockConfiguration()), __safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder) } else { T4(t3Builder: t3Builder) }
			        }
			        func __safeDI_t3Builder_(t1Builder: Instantiator<T1>?, __safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_T1_loopConfiguration: SafeDIOverrides) -> T3 {
			            let t5 = if let safeDIBuilder = __safeDI_entered.configuration.t5 { safeDIBuilder(t1Builder) } else { T5(t1Builder: t1Builder) }
			            let t4Builder = Instantiator<T4> { __safeDI_t4Builder_(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.t4Builder), __safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t5, t4Builder) } else { T3(t5: t5, t4Builder: t4Builder) }
			        }
			        let t1Builder = Instantiator<T1> { __safeDI_t1Builder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t1Builder), __safeDI_T1_loopConfiguration: safeDIOverrides) }
			        let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.t3Builder), __safeDI_T1_loopConfiguration: safeDIOverrides) }
			        let t4Builder = Instantiator<T4> { __safeDI_t4Builder_(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.t4Builder), __safeDI_T1_loopConfiguration: safeDIOverrides) }
			        return T1(t1Builder: t1Builder, t3Builder: t3Builder, t4Builder: t4Builder)
			    }
			}
			#endif

			#if DEBUG
			extension T1 {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            _ safeDIBuilder: ((Instantiator<T1>, Instantiator<T3>, Instantiator<T4>) -> T1)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Instantiator<T1>, Instantiator<T3>, Instantiator<T4>) -> T1)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                safeDIBuilder: ((Instantiator<T1>, Instantiator<T3>, Instantiator<T4>) -> T1)?
			            ) {
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let safeDIBuilder: ((Instantiator<T1>, Instantiator<T3>, Instantiator<T4>) -> T1)?
			        }
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_entersRootsLoopFunctionFromRootsPlaces_whenAnotherBodyAlsoBuildsMemberOfAnotherTypeThanRoot() async throws {
		// `T4` receives `t2Builder` and `t8Builder`, which its mock builds as a loop the root is home to, and `T3` builds a `T2`
		// of its own. A `T4` that `T8`’s tree builds is handed `T8`’s function’s rebinding of the root’s `t2Builder`, which
		// 2.4.5 builds from the root’s own field, with none of the places `T8`’s tree entered: `T2` repeats no type above it in
		// the root’s tree. So the `T8` that `T2`’s `T3` builds takes its own field, `t2Builder.t3Builder.t8Builder`, rather than
		// the root’s `t8Builder` place the path entered. `T3` building a `T2` too does not change that: only a member of the
		// root’s own type is built again from the nearest place of its type.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable
			public final class T2: Instantiable {
				public init(t4Builder: Instantiator<T4>, t3Builder: Instantiator<T3>) { self.t4Builder = t4Builder; self.t3Builder = t3Builder }
				@Instantiated let t4Builder: Instantiator<T4>
				@Instantiated let t3Builder: Instantiator<T3>
			}

			@Instantiable(generateMock: true)
			public final class T3: Instantiable {
				public init(t2Builder: Instantiator<T2>, t8Builder: Instantiator<T8>) { self.t2Builder = t2Builder; self.t8Builder = t8Builder }
				@Instantiated let t2Builder: Instantiator<T2>
				@Instantiated let t8Builder: Instantiator<T8>
			}

			@Instantiable
			public final class T8: Instantiable {
				public init(t3Builder: Instantiator<T3>, t4Builder: Instantiator<T4>) { self.t3Builder = t3Builder; self.t4Builder = t4Builder }
				@Instantiated let t3Builder: Instantiator<T3>
				@Instantiated let t4Builder: Instantiator<T4>
			}

			@Instantiable(generateMock: true)
			public final class T4: Instantiable {
				public init(t3: T3?, t2Builder: Instantiator<T2>, t8Builder: Instantiator<T8>) { self.t3 = t3; self.t2Builder = t2Builder; self.t8Builder = t8Builder }
				@Received(onlyIfAvailable: true) let t3: T3?
				@Received let t2Builder: Instantiator<T2>
				@Received let t8Builder: Instantiator<T8>
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"T2+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension T3 {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            t2Builder: T2.SafeDIMockConfiguration = .init(),
			            t8Builder: T8.SafeDIMockConfiguration = .init(),
			            t3: T3? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                t2Builder: t2Builder,
			                t8Builder: t8Builder
			            )
			            self.t3 = t3
			        }

			        var t2Builder: T2.SafeDIMockConfiguration { __safeDI_storage.t2Builder }
			        var t8Builder: T8.SafeDIMockConfiguration { __safeDI_storage.t8Builder }
			        let t3: T3?

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                t2Builder: T2.SafeDIMockConfiguration,
			                t8Builder: T8.SafeDIMockConfiguration
			            ) {
			                self.t2Builder = t2Builder
			                self.t8Builder = t8Builder
			            }

			            let t2Builder: T2.SafeDIMockConfiguration
			            let t8Builder: T8.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> T3 {
			        let t3: T3? = safeDIOverrides.t3
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        func __safeDI_t2Builder_received(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T2 {
			            __safeDI_t2Builder(__safeDI_entered: __safeDI_entered, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
			        }
			        func __safeDI_t2Builder(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T2 {
			            let t2Builder = Instantiator<T2> { __safeDI_t2Builder(__safeDI_entered: __safeDI_Entered(configuration: (), top: __safeDI_entered.top?.has(0) == true ? __safeDI_entered.top : nil).entering(0, __safeDI_T3_loopConfiguration.t2Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration) }
			            let t8Builder = Instantiator<T8> {
			                __safeDI_t8Builder_received(__safeDI_entered: __safeDI_Entered(configuration: (), top: __safeDI_entered.top?.has(2) == true ? __safeDI_entered.top : nil).entering(2, __safeDI_T3_loopConfiguration.t8Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
			            }
			            let t4Builder = Instantiator<T4> {
			                __safeDI_t4Builder(t2Builder: t2Builder, t8Builder: t8Builder, safeDIOverrides: __safeDI_entered.configuration.t4Builder)
			            }
			            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t3Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t4Builder, t3Builder) } else { T2(t4Builder: t4Builder, t3Builder: t3Builder) }
			        }
			        func __safeDI_t3Builder(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T3 {
			            let t2Builder = Instantiator<T2> {
			                __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered.entering(0, T2.SafeDIMockConfiguration()), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
			            }
			            let t8Builder = Instantiator<T8> {
			                __safeDI_t8Builder_received(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.t8Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
			            }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t2Builder, t8Builder) } else { T3(t2Builder: t2Builder, t8Builder: t8Builder) }
			        }
			        func __safeDI_t8Builder_received(__safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T8 {
			            __safeDI_t8Builder(__safeDI_entered: __safeDI_entered, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
			        }
			        func __safeDI_t8Builder(__safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T8 {
			            let t2Builder = Instantiator<T2> {
			                __safeDI_t2Builder_received(__safeDI_entered: __safeDI_Entered(configuration: (), top: __safeDI_entered.top?.has(0) == true ? __safeDI_entered.top : nil).entering(0, __safeDI_T3_loopConfiguration.t2Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
			            }
			            let t8Builder = Instantiator<T8> { __safeDI_t8Builder(__safeDI_entered: __safeDI_Entered(configuration: (), top: __safeDI_entered.top?.has(2) == true ? __safeDI_entered.top : nil).entering(2, __safeDI_T3_loopConfiguration.t8Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration) }
			            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(1, T3.SafeDIMockConfiguration()), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration) }
			            let t4Builder = Instantiator<T4> {
			                __safeDI_t4Builder(t2Builder: t2Builder, t8Builder: t8Builder, safeDIOverrides: __safeDI_entered.configuration.t4Builder)
			            }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder, t4Builder) } else { T8(t3Builder: t3Builder, t4Builder: t4Builder) }
			        }
			        func __safeDI_t4Builder(t2Builder: Instantiator<T2>, t8Builder: Instantiator<T8>, safeDIOverrides: ((T3?, Instantiator<T2>, Instantiator<T8>) -> T4)?) -> T4 {
			            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(t3, t2Builder, t8Builder) } else { T4(t3: t3, t2Builder: t2Builder, t8Builder: t8Builder) }
			        }
			        let t2Builder = Instantiator<T2> {
			            __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t2Builder), __safeDI_T3_loopConfiguration: safeDIOverrides)
			        }
			        let t8Builder = Instantiator<T8> {
			            __safeDI_t8Builder_received(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.t8Builder), __safeDI_T3_loopConfiguration: safeDIOverrides)
			        }
			        return T3(t2Builder: t2Builder, t8Builder: t8Builder)
			    }
			}
			#endif

			#if DEBUG
			extension T3 {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            t8Builder: T8.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((Instantiator<T2>, Instantiator<T8>) -> T3)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                t8Builder: t8Builder,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var t8Builder: T8.SafeDIMockConfiguration { __safeDI_storage.t8Builder }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Instantiator<T2>, Instantiator<T8>) -> T3)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                t8Builder: T8.SafeDIMockConfiguration,
			                safeDIBuilder: ((Instantiator<T2>, Instantiator<T8>) -> T3)?
			            ) {
			                self.t8Builder = t8Builder
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let t8Builder: T8.SafeDIMockConfiguration
			            let safeDIBuilder: ((Instantiator<T2>, Instantiator<T8>) -> T3)?
			        }
			    }
			}
			#endif

			#if DEBUG
			extension T4 {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            t2Builder: T2.SafeDIMockConfiguration = .init(),
			            t8Builder: T8.SafeDIMockConfiguration = .init(),
			            t3: T3? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                t2Builder: t2Builder,
			                t8Builder: t8Builder
			            )
			            self.t3 = t3
			        }

			        var t2Builder: T2.SafeDIMockConfiguration { __safeDI_storage.t2Builder }
			        var t8Builder: T8.SafeDIMockConfiguration { __safeDI_storage.t8Builder }
			        let t3: T3?

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                t2Builder: T2.SafeDIMockConfiguration,
			                t8Builder: T8.SafeDIMockConfiguration
			            ) {
			                self.t2Builder = t2Builder
			                self.t8Builder = t8Builder
			            }

			            let t2Builder: T2.SafeDIMockConfiguration
			            let t8Builder: T8.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> T4 {
			        let t3: T3? = safeDIOverrides.t3
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        func __safeDI_t2Builder_received(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides) -> T2 {
			            __safeDI_t2Builder(__safeDI_entered: __safeDI_entered, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration)
			        }
			        func __safeDI_t2Builder(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides) -> T2 {
			            let t2Builder = Instantiator<T2> { __safeDI_t2Builder(__safeDI_entered: __safeDI_Entered(configuration: (), top: __safeDI_entered.top?.has(0) == true ? __safeDI_entered.top : nil).entering(0, __safeDI_T4_loopConfiguration.t2Builder), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration) }
			            let t8Builder = Instantiator<T8> {
			                __safeDI_t8Builder_received(__safeDI_entered: __safeDI_Entered(configuration: (), top: __safeDI_entered.top?.has(2) == true ? __safeDI_entered.top : nil).entering(2, __safeDI_T4_loopConfiguration.t8Builder), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration)
			            }
			            let t4Builder = Instantiator<T4> {
			                __safeDI_t4Builder(t2Builder: t2Builder, t8Builder: t8Builder, safeDIOverrides: __safeDI_entered.configuration.t4Builder)
			            }
			            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t3Builder), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t4Builder, t3Builder) } else { T2(t4Builder: t4Builder, t3Builder: t3Builder) }
			        }
			        func __safeDI_t3Builder(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides) -> T3 {
			            let t2Builder = Instantiator<T2> {
			                __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered.entering(0, T2.SafeDIMockConfiguration()), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration)
			            }
			            let t8Builder = Instantiator<T8> {
			                __safeDI_t8Builder_received(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.t8Builder), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration)
			            }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t2Builder, t8Builder) } else { T3(t2Builder: t2Builder, t8Builder: t8Builder) }
			        }
			        func __safeDI_t8Builder_received(__safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides) -> T8 {
			            __safeDI_t8Builder(__safeDI_entered: __safeDI_entered, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration)
			        }
			        func __safeDI_t8Builder(__safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides) -> T8 {
			            let t2Builder = Instantiator<T2> {
			                __safeDI_t2Builder_received(__safeDI_entered: __safeDI_Entered(configuration: (), top: __safeDI_entered.top?.has(0) == true ? __safeDI_entered.top : nil).entering(0, __safeDI_T4_loopConfiguration.t2Builder), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration)
			            }
			            let t8Builder = Instantiator<T8> { __safeDI_t8Builder(__safeDI_entered: __safeDI_Entered(configuration: (), top: __safeDI_entered.top?.has(2) == true ? __safeDI_entered.top : nil).entering(2, __safeDI_T4_loopConfiguration.t8Builder), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration) }
			            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(1, T3.SafeDIMockConfiguration()), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration) }
			            let t4Builder = Instantiator<T4> {
			                __safeDI_t4Builder(t2Builder: t2Builder, t8Builder: t8Builder, safeDIOverrides: __safeDI_entered.configuration.t4Builder)
			            }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder, t4Builder) } else { T8(t3Builder: t3Builder, t4Builder: t4Builder) }
			        }
			        func __safeDI_t4Builder(t2Builder: Instantiator<T2>, t8Builder: Instantiator<T8>, safeDIOverrides: ((T3?, Instantiator<T2>, Instantiator<T8>) -> T4)?) -> T4 {
			            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(t3, t2Builder, t8Builder) } else { T4(t3: t3, t2Builder: t2Builder, t8Builder: t8Builder) }
			        }
			        let t2Builder = Instantiator<T2> {
			            __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t2Builder), __safeDI_T4_loopConfiguration: safeDIOverrides)
			        }
			        let t8Builder = Instantiator<T8> {
			            __safeDI_t8Builder_received(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.t8Builder), __safeDI_T4_loopConfiguration: safeDIOverrides)
			        }
			        return T4(t3: t3, t2Builder: t2Builder, t8Builder: t8Builder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesApartEachBodysReceivedFunction_whenBodyBelowRootTakesAsParameterWhatRootsFunctionCaptures() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(generateMock: true)
			public final class T0: Instantiable {
				public init(t2Builder: Instantiator<T2>, t3: LazilyInstantiated<T3>) { self.t2Builder = t2Builder; self.t3 = t3 }
				@Instantiated let t2Builder: Instantiator<T2>
				@Instantiated let t3: LazilyInstantiated<T3>
			}

			@Instantiable
			public final class T1: Instantiable {
				public init(t3Builder: Instantiator<T3>, t2Builder: Instantiator<T2>) { self.t3Builder = t3Builder; self.t2Builder = t2Builder }
				@Instantiated let t3Builder: Instantiator<T3>
				@Received let t2Builder: Instantiator<T2>
			}

			@Instantiable
			public final class T2: Instantiable {
				public init(t1Builder: Instantiator<T1>, t3Builder: Instantiator<T3>?) { self.t1Builder = t1Builder; self.t3Builder = t3Builder }
				@Instantiated let t1Builder: Instantiator<T1>
				@Received(onlyIfAvailable: true) let t3Builder: Instantiator<T3>?
			}

			@Instantiable
			public final class T3: Instantiable {
				public init(t2Builder: Instantiator<T2>) { self.t2Builder = t2Builder }
				@Instantiated let t2Builder: Instantiator<T2>
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"T0+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension T0 {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            t2Builder: T2.SafeDIMockConfiguration = .init(),
			            t3: T3.SafeDIMockConfiguration = .init(),
			            t3Builder: Instantiator<T3>? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                t2Builder: t2Builder,
			                t3: t3
			            )
			            self.t3Builder = t3Builder
			        }

			        var t2Builder: T2.SafeDIMockConfiguration { __safeDI_storage.t2Builder }
			        var t3: T3.SafeDIMockConfiguration { __safeDI_storage.t3 }
			        let t3Builder: Instantiator<T3>?

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                t2Builder: T2.SafeDIMockConfiguration,
			                t3: T3.SafeDIMockConfiguration
			            ) {
			                self.t2Builder = t2Builder
			                self.t3 = t3
			            }

			            let t2Builder: T2.SafeDIMockConfiguration
			            let t3: T3.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> T0 {
			        let t3Builder: Instantiator<T3>? = safeDIOverrides.t3Builder
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        func __safeDI_t2Builder(t3Builder: Instantiator<T3>?, __safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>) -> T2 {
			            let t2Builder = Instantiator<T2> {
			                __safeDI_t2Builder(t3Builder: t3Builder, __safeDI_entered: __safeDI_entered)
			            }
			            let t1Builder = Instantiator<T1> { __safeDI_t1Builder(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t1Builder)) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t1Builder, t3Builder) } else { T2(t1Builder: t1Builder, t3Builder: t3Builder) }
			        }
			        func __safeDI_t1Builder(t2Builder: Instantiator<T2>, __safeDI_entered: __safeDI_Entered<T1.SafeDIMockConfiguration>) -> T1 {
			            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.t3Builder, nearestOfType: true)) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder, t2Builder) } else { T1(t3Builder: t3Builder, t2Builder: t2Builder) }
			        }
			        func __safeDI_t3Builder(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>) -> T3 {
			            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered) }
			            let t2Builder = Instantiator<T2> {
			                __safeDI_t2Builder(t3Builder: t3Builder, __safeDI_entered: __safeDI_entered.entering(0, T2.SafeDIMockConfiguration()))
			            }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t2Builder) } else { T3(t2Builder: t2Builder) }
			        }
			        func __safeDI_t2Builder_received(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>) -> T2 {
			            __safeDI_t2Builder(t3Builder: t3Builder, __safeDI_entered: __safeDI_entered)
			        }
			        let t2Builder = Instantiator<T2> {
			            __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t2Builder))
			        }
			        func __safeDI_t2Builder_received_(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, t3Builder: Instantiator<T3>?) -> T2 {
			            __safeDI_t2Builder(t3Builder: t3Builder, __safeDI_entered: __safeDI_entered)
			        }
			        func __safeDI_t3(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>) -> T3 {
			            let t2Builder = Instantiator<T2> {
			                __safeDI_t2Builder_received_(__safeDI_entered: __safeDI_entered.entering(0, T2.SafeDIMockConfiguration()), t3Builder: t3Builder)
			            }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t2Builder) } else { T3(t2Builder: t2Builder) }
			        }
			        let t3 = LazilyInstantiated<T3> { __safeDI_t3(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.t3)) }
			        return T0(t2Builder: t2Builder, t3: t3)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsMateItsOwnOverrides_whenAnotherMembersReceivedFunctionMakesTheMateAgain() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(generateMock: true)
			public final class T0: Instantiable {
				public init(t3Builder: Instantiator<T3>, t1Builder: Instantiator<T1>) { self.t3Builder = t3Builder; self.t1Builder = t1Builder }
				@Instantiated let t3Builder: Instantiator<T3>
				@Instantiated let t1Builder: Instantiator<T1>
			}

			@Instantiable
			public final class T1: Instantiable {
				public init(t4Builder: Instantiator<T4>, t3Builder: Instantiator<T3>?) { self.t4Builder = t4Builder; self.t3Builder = t3Builder }
				@Instantiated let t4Builder: Instantiator<T4>
				@Received(onlyIfAvailable: true) let t3Builder: Instantiator<T3>?
			}

			@Instantiable
			public final class T2: Instantiable {
				public init(t3: LazilyInstantiated<T3>, t1Builder: Instantiator<T1>?) { self.t3 = t3; self.t1Builder = t1Builder }
				@Instantiated let t3: LazilyInstantiated<T3>
				@Received(onlyIfAvailable: true) let t1Builder: Instantiator<T1>?
			}

			@Instantiable
			public final class T3: Instantiable {
				public init(t4: LazilyInstantiated<T4>) { self.t4 = t4 }
				@Instantiated let t4: LazilyInstantiated<T4>
			}

			@Instantiable
			public final class T4: Instantiable {
				public init(t2Builder: Instantiator<T2>) { self.t2Builder = t2Builder }
				@Instantiated let t2Builder: Instantiator<T2>
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"T0+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension T0 {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            t3Builder: T3.SafeDIMockConfiguration = .init(),
			            t1Builder: T1.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                t3Builder: t3Builder,
			                t1Builder: t1Builder
			            )
			        }

			        var t3Builder: T3.SafeDIMockConfiguration { __safeDI_storage.t3Builder }
			        var t1Builder: T1.SafeDIMockConfiguration { __safeDI_storage.t1Builder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                t3Builder: T3.SafeDIMockConfiguration,
			                t1Builder: T1.SafeDIMockConfiguration
			            ) {
			                self.t3Builder = t3Builder
			                self.t1Builder = t1Builder
			            }

			            let t3Builder: T3.SafeDIMockConfiguration
			            let t1Builder: T1.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> T0 {
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        func __safeDI_t3Builder(t1Builder: Instantiator<T1>?, __safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>) -> T3 {
			            let t4 = LazilyInstantiated<T4> { __safeDI_t4(t1Builder: t1Builder, __safeDI_entered: __safeDI_entered.entering(0, T4.SafeDIMockConfiguration(), nearestOfType: true)) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t4) } else { T3(t4: t4) }
			        }
			        func __safeDI_t4(t1Builder: Instantiator<T1>?, __safeDI_entered: __safeDI_Entered<T4.SafeDIMockConfiguration>) -> T4 {
			            let t2Builder = Instantiator<T2> { __safeDI_t2Builder(t1Builder: t1Builder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t2Builder)) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t2Builder) } else { T4(t2Builder: t2Builder) }
			        }
			        func __safeDI_t2Builder(t1Builder: Instantiator<T1>?, __safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>) -> T2 {
			            let t3 = LazilyInstantiated<T3> {
			                __safeDI_t3Builder(t1Builder: t1Builder, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.t3, nearestOfType: true))
			            }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3, t1Builder) } else { T2(t3: t3, t1Builder: t1Builder) }
			        }
			        func __safeDI_t3Builder_received(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, safeDIOverrides_t1Builder: T1.SafeDIMockConfiguration, __safeDI_T0_loopConfiguration_t1Builder: SafeDIOverrides) -> T3 {
			            let t1Builder = Instantiator<T1> {
			                __safeDI_t1Builder_received(safeDIOverrides: safeDIOverrides_t1Builder, __safeDI_T0_loopConfiguration: __safeDI_T0_loopConfiguration_t1Builder)
			            }
			            return __safeDI_t3Builder(t1Builder: t1Builder, __safeDI_entered: __safeDI_entered)
			        }
			        func __safeDI_t1Builder(safeDIOverrides: T1.SafeDIMockConfiguration, __safeDI_T0_loopConfiguration: SafeDIOverrides) -> T1 {
			            let t3Builder = Instantiator<T3> {
			                __safeDI_t3Builder_received(__safeDI_entered: __safeDI_entered.enteringNearest(__safeDI_T0_loopConfiguration.t3Builder), safeDIOverrides_t1Builder: safeDIOverrides, __safeDI_T0_loopConfiguration_t1Builder: __safeDI_T0_loopConfiguration)
			            }
			            let t1Builder = Instantiator<T1> {
			                __safeDI_t1Builder(safeDIOverrides: __safeDI_T0_loopConfiguration.t1Builder, __safeDI_T0_loopConfiguration: __safeDI_T0_loopConfiguration)
			            }
			            let t4Builder = Instantiator<T4> { __safeDI_t4(t1Builder: t1Builder, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.t4Builder)) }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(t4Builder, t3Builder) } else { T1(t4Builder: t4Builder, t3Builder: t3Builder) }
			        }
			        func __safeDI_t1Builder_received(safeDIOverrides: T1.SafeDIMockConfiguration, __safeDI_T0_loopConfiguration: SafeDIOverrides) -> T1 {
			            __safeDI_t1Builder(safeDIOverrides: safeDIOverrides, __safeDI_T0_loopConfiguration: __safeDI_T0_loopConfiguration)
			        }
			        let t3Builder = Instantiator<T3> {
			            __safeDI_t3Builder_received(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.t3Builder), safeDIOverrides_t1Builder: safeDIOverrides.t1Builder, __safeDI_T0_loopConfiguration_t1Builder: safeDIOverrides)
			        }
			        let t1Builder = Instantiator<T1> {
			            __safeDI_t1Builder_received(safeDIOverrides: safeDIOverrides.t1Builder, __safeDI_T0_loopConfiguration: safeDIOverrides)
			        }
			        return T0(t3Builder: t3Builder, t1Builder: t1Builder)
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	private static func type(_ name: String, attributes: String = "", _ declarations: String..., conformances: String = "") -> String {
		type(name, attributes: attributes, declarations, conformances: conformances)
	}

	private static func type(_ name: String, attributes: String = "", _ declarations: [String], conformances: String = "") -> String {
		let type = seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: conformances)
		guard !attributes.isEmpty else { return type }
		return "@Instantiable\(attributes)" + type.dropFirst("@Instantiable".count)
	}
}
