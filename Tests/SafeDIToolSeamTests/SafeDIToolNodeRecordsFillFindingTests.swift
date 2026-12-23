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

/// Node records of a production root's filled seam call that the guess of a fill finding fires on
/// (`FillFindingFacts.mayBeReported`): where the world finds nothing beneath the call, the root is laid out from its
/// records, as its tree writes it, rather than kept on its tree.
struct SafeDIToolNodeRecordsFillFindingTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromRecords_whenFillReadsPackageFieldOfSeamInAnotherModuleOfItsPackage() async throws {
		// `Service`, a `package` seam of `Feature`, carries `analytics` to the place `App`'s root fills. The guess refuses a
		// field below `public` read outside the seam's module, but `App` is in `Feature`'s package, so the world finds
		// nothing beneath the call, and the root is laid out from its records.
		let reports = try await Self.reportsOfRoots(Self.packageSeamModules, filesToDelete: &filesToDelete)
		let rootReports = reports.filter { $0.root == "Root" }
		#expect(rootReports.map(\.refusal) == [nil])
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		let outcomes = rootReports.map { NodeRecordsChecks.outcome(of: $0) }
		#expect(outcomes.map(\.differences) == [[]])
		#expect(outcomes.map(\.approvedEntries) == [[]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillSendableWrapperOfCallerAbove_whenSeamHandsLabelOnlyAsPlainMemo() async throws {
		// `Shelf` defers `token`, because its `Instantiator<Leaf>` is not `Sendable`, so the builder of `service` that
		// `Screen` fills through `Outer` is handed `token` only as a `LazilyInstantiated`. `Reader`, beneath the fill, reads
		// it as a `SendableLazilyInstantiated`, which no code can make of that memo, so `Reader` is handed the wrapper
		// `Screen` takes, which makes the same `token`.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(
					name: "Session",
					packageName: "Shop",
					swiftFileContentByFilePath: [
						"Token.swift": """
						import SafeDI

						@Instantiable
						public final class Token: Instantiable, Sendable {
							public init() {}
						}
						""",
						"Leaf.swift": """
						import SafeDI

						@Instantiable
						public final class Leaf: Instantiable {
							public init(token: Token) {
								self.token = token
							}

							@Received let token: Token
						}
						""",
						"Service.swift": """
						public protocol Service {}
						""",
						"Shelf.swift": """
						import SafeDI

						@Instantiable(generateDependencyTree: true)
						public final class Shelf: Instantiable {
							public init(leafBuilder: Instantiator<Leaf>, service: any Service) {
								self.leafBuilder = leafBuilder
								self.service = service
							}

							@Instantiated let leafBuilder: Instantiator<Leaf>
							@Instantiated let service: any Service
						}
						""",
						"Outer.swift": """
						import SafeDI

						@Instantiable(generateDependencyTree: true)
						public final class Outer: Instantiable {
							public init(shelf: Shelf) {
								self.shelf = shelf
							}

							@Instantiated let shelf: Shelf
						}
						""",
					],
				),
				ModuleFixture(
					name: "App",
					packageName: "Shop",
					swiftFileContentByFilePath: [
						"ServiceImpl.swift": """
						import SafeDI
						import Session

						@Instantiable(fulfillingAdditionalTypes: [Service.self])
						public final class ServiceImpl: Instantiable, Service {
							public init(token: Token, reader: Reader) {
								self.token = token
								self.reader = reader
							}

							@Received let token: Token
							@Instantiated let reader: Reader
						}
						""",
						"Reader.swift": """
						import SafeDI
						import Session

						@Instantiable
						public final class Reader: Instantiable {
							public init(token: SendableLazilyInstantiated<Token>) {
								self.token = token
							}

							@Received let token: SendableLazilyInstantiated<Token>
						}
						""",
						"Screen.swift": """
						import SafeDI
						import Session

						@Instantiable(generateDependencyTree: true)
						public final class Screen: Instantiable {
							public init(outer: Outer) {
								self.outer = outer
							}

							@Instantiated let outer: Outer
						}
						""",
					],
					dependencies: ["Session"],
				),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles == [
			"Screen.swift": generatedFileHeader + """
			#if canImport(Session)
			import Session
			#endif

			extension Screen {
			    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained.
			    public convenience init(token: SendableLazilyInstantiated<Token>) {
			        self.init(__safeDI_token: token)
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// From code you write, call the initializer above instead.
			    public convenience init(__safeDI_token token: SendableLazilyInstantiated<Token>) {
			        @inline(never) func __safeDI_serviceBuilder() -> Outer.__safeDI_ServiceCarrier<any Service> {
			            .init(shelf: __safeDI_shelf())
			        }
			        @inline(never) func __safeDI_shelf() -> Shelf.__safeDI_ServiceCarrier<any Service> {
			            .init(service: { values_token, values_leafBuilder in __safeDI_service(token_above: values_token) })
			        }
			        @inline(never) func __safeDI_service(token_above: LazilyInstantiated<Token>) -> ServiceImpl {
			            let reader = Reader(token: token)
			            return ServiceImpl(token: token_above.instance, reader: reader)
			        }
			        @inline(never) func __safeDI_outer() -> Outer {
			            _ = Outer.__safeDI_Outer_D6B4CE84EE1CB0DE.self // If this line does not compile, compile the code SafeDI generates for module Session into Session: under Bazel, add Session’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Outer(__safeDI_token: token.instance, __safeDI_serviceBuilder: __safeDI_serviceBuilder())
			        }
			        let outer: Outer = __safeDI_outer()
			        self.init(outer: outer)
			    }
			}

			extension Screen {
			    public enum __safeDI_Screen_FDB7D2DCBDCAFE2D {}
			}

			""",
		])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Service`, a `package` seam of `Feature` whose place `userService` reads `analytics`, and `Root`, of `App` in the same
	/// package, which fills it.
	private static let packageSeamModules = [
		ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
			"public protocol UserService {}",
			seamFixtureType(named: "Analytics", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Profile", declarations: ["@Instantiated let userService: any UserService", "@Received let analytics: Analytics"]).replacingOccurrences(of: "public init(", with: "package init("),
			seamFixtureType(named: "Service", isSeam: true, declarations: ["@Instantiated let analytics: Analytics", "@Instantiated let profile: Profile"]).replacingOccurrences(of: "public ", with: "package "),
		]),
		ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultUserService", fulfilling: "UserService", declarations: ["@Received let analytics: Analytics"]),
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let service: Service"]).replacingOccurrences(of: "public init(", with: "package init("),
		].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
	]

	/// Every root's report of generating `modules`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func reportsOfRoots(_ modules: [ModuleFixture], filesToDelete: inout [URL]) async throws -> [NodeRecordsReport] {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		_ = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		// A seam's own root also reports how its place graph's drafts differ from its places, which compares no records.
		for await report in stream where report.placesDraftDifferences == nil {
			reports.append(report)
		}
		return reports
	}
}
