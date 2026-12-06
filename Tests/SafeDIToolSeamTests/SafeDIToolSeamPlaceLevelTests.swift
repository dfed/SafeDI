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

/// A seam's places on paths that close cycles: what each type on a place's path binds before the next property is the same
/// on every build of the type, because a type's children start in an order that is a fact of the type.
struct SafeDIToolSeamPlaceLevelTests: ~Copyable {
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
	mutating func holes_draftAChildsOnlyIfAvailableSiblingsInBuildOrderAsTheTreeStoresThem_whenTheChildDeclaresThemInAnotherOrder() async throws {
		// `T` builds `first`, `second` and `third` before `reader`, which receives each only if available and declares them
		// third, first, second: the drafts of `T`'s level list them in the order `T` builds them, as its stored places do.
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		_ = try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolTest(
					swiftFileContent: [
						"public protocol Api {}",
						seamFixtureType(named: "Mark", declarations: []),
						seamFixtureType(named: "MarkReader", declarations: ["@Received(onlyIfAvailable: true) let third: Mark?", "@Received(onlyIfAvailable: true) let first: Mark?", "@Received(onlyIfAvailable: true) let second: Mark?"]),
						seamFixtureType(named: "T", isFinalClass: true, declarations: ["@Instantiated let first: Mark", "@Instantiated let second: Mark", "@Instantiated let third: Mark", "@Instantiated let reader: MarkReader", "@Instantiated let api: any Api"]),
						seamFixtureType(named: "Hub", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let t: T"]),
					],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					moduleMembershipArguments: ["--module-name", "Feature"],
				)
			}
		}
		continuation.finish()
		var draftDifferencesBySeam = [String: [String]]()
		for await report in stream {
			if let placesDraftDifferences = report.placesDraftDifferences {
				draftDifferencesBySeam[report.root] = placesDraftDifferences.filter { !$0.hasPrefix("report: ") }
			}
		}
		#expect(draftDifferencesBySeam == ["Hub": []])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsAPlaceBeforeASiblingThatClosesACycle_whenTheSiblingHoldsAPlaceOnAnotherPath() async throws {
		let output = try await generatedOutput(of: Self.tangledCycleFiles)

		// Each type builds `api` first on every path, so no place is handed the instantiator a sibling closes the cycle with.
		#expect(output.dependencyTreeFiles["Hub+SafeDI.swift"] == generatedFileHeader + """
		extension Hub {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
		        public let tBuilder: __safeDI_ApiCarrier_T<__safeDI_Built>
		        public let cBuilder: (Instantiator<T>) -> __safeDI_ApiCarrier_C<__safeDI_Built>

		        public init(tBuilder: __safeDI_ApiCarrier_T<__safeDI_Built>, cBuilder: @escaping (Instantiator<T>) -> __safeDI_ApiCarrier_C<__safeDI_Built>) {
		            self.tBuilder = tBuilder
		            self.cBuilder = cBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_T<__safeDI_Built> {
		        public let api: () -> __safeDI_Built
		        public let cBuilder: (any Api) -> __safeDI_ApiCarrier_C<__safeDI_Built>

		        public init(api: @escaping () -> __safeDI_Built, cBuilder: @escaping (any Api) -> __safeDI_ApiCarrier_C<__safeDI_Built>) {
		            self.api = api
		            self.cBuilder = cBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_C<__safeDI_Built> {
		        public let api: () -> __safeDI_Built
		        public let tBuilder: (any Api) -> __safeDI_ApiCarrier_T<__safeDI_Built>

		        public init(api: @escaping () -> __safeDI_Built, tBuilder: @escaping (any Api) -> __safeDI_ApiCarrier_T<__safeDI_Built>) {
		            self.api = api
		            self.tBuilder = tBuilder
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
		        let __safeDI_apiBuilder_tBuilder = __safeDI_apiBuilder.tBuilder
		        @inline(never) func __safeDI_tBuilder(__safeDI_apiBuilder_tBuilder: __safeDI_ApiCarrier_T<any Api>) -> T {
		            let api: any Api = __safeDI_apiBuilder_tBuilder.api()
		            let __safeDI_apiBuilder_cBuilder = __safeDI_apiBuilder_tBuilder.cBuilder(api)
		            let cBuilder = Instantiator<C> {
		                __safeDI_cBuilder(__safeDI_apiBuilder_cBuilder: __safeDI_apiBuilder_cBuilder)
		            }
		            return T(api: api, cBuilder: cBuilder)
		        }
		        @inline(never) func __safeDI_cBuilder(__safeDI_apiBuilder_cBuilder: __safeDI_ApiCarrier_C<any Api>) -> C {
		            let api: any Api = __safeDI_apiBuilder_cBuilder.api()
		            let __safeDI_apiBuilder_tBuilder = __safeDI_apiBuilder_cBuilder.tBuilder(api)
		            let tBuilder = Instantiator<T> {
		                __safeDI_tBuilder(__safeDI_apiBuilder_tBuilder: __safeDI_apiBuilder_tBuilder)
		            }
		            return C(api: api, tBuilder: tBuilder)
		        }
		        let tBuilder = Instantiator<T> {
		            __safeDI_tBuilder(__safeDI_apiBuilder_tBuilder: __safeDI_apiBuilder_tBuilder)
		        }
		        let __safeDI_apiBuilder_cBuilder = __safeDI_apiBuilder.cBuilder(tBuilder)
		        let cBuilder = Instantiator<C> {
		            __safeDI_cBuilder(__safeDI_apiBuilder_cBuilder: __safeDI_apiBuilder_cBuilder)
		        }
		        self.init(tBuilder: tBuilder, cBuilder: cBuilder)
		    }
		}

		extension Hub {
		    public enum __safeDI_Hub_3D75CCE171D19C35 {}
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsAPlaceBeforeASiblingThatClosesACycle_whenAnotherDeclarationOfItsTypeBuildsTheSiblingOutsideTheCycle() async throws {
		let output = try await generatedOutput(of: Self.typeBuiltInsideAndOutsideACycleFiles)

		// The `T` that `otherT` builds builds `r`, and so `api`, before the `uBuilder` that closes the cycle, as the `T` that
		// `tBuilder` builds does, so the place `api` beneath `otherT` is handed `q` alone.
		#expect(output.dependencyTreeFiles["Hub+SafeDI.swift"] == generatedFileHeader + """
		extension Hub {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
		        public let tBuilder: __safeDI_ApiCarrier_T<__safeDI_Built>

		        public init(tBuilder: __safeDI_ApiCarrier_T<__safeDI_Built>) {
		            self.tBuilder = tBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_T<__safeDI_Built> {
		        public let r: (Q) -> __safeDI_ApiCarrier_R<__safeDI_Built>
		        public let uBuilder: (Q, R) -> __safeDI_ApiCarrier_U<__safeDI_Built>

		        public init(r: @escaping (Q) -> __safeDI_ApiCarrier_R<__safeDI_Built>, uBuilder: @escaping (Q, R) -> __safeDI_ApiCarrier_U<__safeDI_Built>) {
		            self.r = r
		            self.uBuilder = uBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_R<__safeDI_Built> {
		        public let api: () -> __safeDI_Built

		        public init(api: @escaping () -> __safeDI_Built) {
		            self.api = api
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_U<__safeDI_Built> {
		        public let api: () -> __safeDI_Built
		        public let otherT: (any Api) -> __safeDI_ApiCarrier_T<__safeDI_Built>

		        public init(api: @escaping () -> __safeDI_Built, otherT: @escaping (any Api) -> __safeDI_ApiCarrier_T<__safeDI_Built>) {
		            self.api = api
		            self.otherT = otherT
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
		        let __safeDI_apiBuilder_tBuilder = __safeDI_apiBuilder.tBuilder
		        @inline(never) func __safeDI_r(__safeDI_apiBuilder_r: __safeDI_ApiCarrier_R<any Api>) -> R {
		            let api: any Api = __safeDI_apiBuilder_r.api()
		            return R(api: api)
		        }
		        @inline(never) func __safeDI_uBuilder(__safeDI_apiBuilder_uBuilder: __safeDI_ApiCarrier_U<any Api>) -> U {
		            let api: any Api = __safeDI_apiBuilder_uBuilder.api()
		            let __safeDI_apiBuilder_otherT = __safeDI_apiBuilder_uBuilder.otherT(api)
		            let otherT = Instantiator<T> {
		                __safeDI_otherT(__safeDI_apiBuilder_otherT: __safeDI_apiBuilder_otherT, __safeDI_apiBuilder_uBuilder: __safeDI_apiBuilder_uBuilder)
		            }
		            return U(api: api, otherT: otherT)
		        }
		        @inline(never) func __safeDI_otherT(__safeDI_apiBuilder_otherT: __safeDI_ApiCarrier_T<any Api>, __safeDI_apiBuilder_uBuilder: __safeDI_ApiCarrier_U<any Api>) -> T {
		            let q = Q()
		            let __safeDI_apiBuilder_r = __safeDI_apiBuilder_otherT.r(q)
		            let r: R = __safeDI_r(__safeDI_apiBuilder_r: __safeDI_apiBuilder_r)
		            let uBuilder = Instantiator<U> {
		                __safeDI_uBuilder(__safeDI_apiBuilder_uBuilder: __safeDI_apiBuilder_uBuilder)
		            }
		            return T(r: r, uBuilder: uBuilder, q: q)
		        }
		        @inline(never) func __safeDI_tBuilder() -> T {
		            let q = Q()
		            let __safeDI_apiBuilder_r = __safeDI_apiBuilder_tBuilder.r(q)
		            let r: R = __safeDI_r(__safeDI_apiBuilder_r: __safeDI_apiBuilder_r)
		            let __safeDI_apiBuilder_uBuilder = __safeDI_apiBuilder_tBuilder.uBuilder(q, r)
		            let uBuilder = Instantiator<U> {
		                __safeDI_uBuilder(__safeDI_apiBuilder_uBuilder: __safeDI_apiBuilder_uBuilder)
		            }
		            return T(r: r, uBuilder: uBuilder, q: q)
		        }
		        let tBuilder = Instantiator<T>(__safeDI_tBuilder)
		        self.init(tBuilder: tBuilder)
		    }
		}

		extension Hub {
		    public enum __safeDI_Hub_88A95028E46E54DE {}
		}
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Hub`'s `tBuilder` builds `T`, whose `uBuilder` builds `U`, whose `otherT` builds `T` again, in which `uBuilder`
	/// closes the cycle on every build: `U` encloses it, so no cycle is tangled, but `T` is built by two declarations, one
	/// of them always inside the cycle. `R` and `U` hold the place `api`; `q` holds none.
	private static let typeBuiltInsideAndOutsideACycleFiles = [
		"public protocol Api {}",
		seamFixtureType(named: "Hub", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let tBuilder: Instantiator<T>"]),
		seamFixtureType(named: "T", isFinalClass: true, declarations: ["@Instantiated let r: R", "@Instantiated let uBuilder: Instantiator<U>", "@Instantiated let q: Q"]),
		seamFixtureType(named: "U", isFinalClass: true, declarations: ["@Instantiated let api: any Api", "@Instantiated let otherT: Instantiator<T>"]),
		seamFixtureType(named: "R", isFinalClass: true, declarations: ["@Instantiated let api: any Api"]),
		seamFixtureType(named: "Q", isFinalClass: true, declarations: []),
	]

	/// `Hub`'s `tBuilder` builds `T`, whose `cBuilder` builds `C`, whose `tBuilder` closes the cycle on `Hub`'s; and the
	/// reverse from `Hub`'s `cBuilder`. Neither type is above the other on every path: a tangle of cycles. Both hold the
	/// place `api`.
	/// `tangledCycleFiles` with a `mark` that `C` instantiates and `T`'s `reader` receives.
	private static let tangledCycleFilesWithMarkReader = [
		"public protocol Api {}",
		seamFixtureType(named: "Mark", declarations: []),
		seamFixtureType(named: "MarkReader", declarations: ["@Received(onlyIfAvailable: true) let mark: Mark?"]),
		seamFixtureType(named: "T", isFinalClass: true, declarations: ["@Instantiated let reader: MarkReader", "@Instantiated let api: any Api", "@Instantiated let cBuilder: Instantiator<C>"]),
		seamFixtureType(named: "C", isFinalClass: true, declarations: ["@Instantiated let mark: Mark", "@Instantiated let api: any Api", "@Instantiated let tBuilder: Instantiator<T>"]),
		seamFixtureType(named: "Hub", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let tBuilder: Instantiator<T>", "@Instantiated let cBuilder: Instantiator<C>"]),
	]

	private static let tangledCycleFiles = [
		"public protocol Api {}",
		seamFixtureType(named: "T", isFinalClass: true, declarations: ["@Instantiated let api: any Api", "@Instantiated let cBuilder: Instantiator<C>"]),
		seamFixtureType(named: "C", isFinalClass: true, declarations: ["@Instantiated let api: any Api", "@Instantiated let tBuilder: Instantiator<T>"]),
		seamFixtureType(named: "Hub", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let tBuilder: Instantiator<T>", "@Instantiated let cBuilder: Instantiator<C>"]),
	]

	/// What the tool outputs for `files`, a module named `Feature`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func generatedOutput(of files: [String]) async throws -> TestOutput {
		try await executeSafeDIToolTest(
			swiftFileContent: files,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			moduleMembershipArguments: ["--module-name", "Feature"],
		)
	}
}
