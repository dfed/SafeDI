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
struct Old412SafeDIToolNodeRecordsFillFindingTests: ~Copyable {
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
	mutating func generate_throwsRefusalWithNoteNamingReaderAndSeam_whenFillReadsSendableWrapperOfLabelSeamHandsOnlyAsPlainMemo() async {
		// `Shelf` defers `token`, because its `Instantiator<Leaf>` is not `Sendable`, so the builder of `service` that
		// `Screen` fills through `Outer` is handed `token` only as a `LazilyInstantiated`. `Reader`, beneath the fill, reads
		// it as a `SendableLazilyInstantiated`, which no code can make of that memo, so the root is refused with a note at
		// `Reader`.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["Screen.swift"]):4:1: error: SafeDI cannot yet generate code for `Screen`: seam own root tree (fillFinding). Please file an issue with this graph.
			\(fixtures["App"]!["Reader.swift"]):4:1: note: `Reader` receives `token: SendableLazilyInstantiated<Token>` inside the `service: any Service` that `Screen` builds for `Shelf`, but `Shelf` hands that builder `token` only as `LazilyInstantiated<Token>`, which is not a `SendableLazilyInstantiated`.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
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
				compileVerification: .skipped,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func rootScreen_throwsRefusalWithNoteNamingReaderAndSeam_whenFillReadsSendableWrapperOfLabelSeamHandsOnlyAsPlainMemo() async {
		// `Shelf` defers `token`, because its `Instantiator<Leaf>` is not `Sendable`, so the builder of `service` that
		// `Screen` fills through `Outer` is handed `token` only as a `LazilyInstantiated`. `Reader`, beneath the fill, reads
		// it as a `SendableLazilyInstantiated`, which no code can make of that memo, so the root is refused with a note at
		// `Reader`.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["Screen.swift"]):4:1: error: SafeDI cannot yet generate code for `Screen`: seam own root tree (fillFinding). Please file an issue with this graph.
			\(fixtures["App"]!["Reader.swift"]):4:1: note: `Reader` receives `token: SendableLazilyInstantiated<Token>` inside the `service: any Service` that `Screen` builds for `Shelf`, but `Shelf` hands that builder `token` only as `LazilyInstantiated<Token>`, which is not a `SendableLazilyInstantiated`.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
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

							@Instantiable(isRoot: true)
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
				compileVerification: .skipped,
				filesToDelete: &filesToDelete,
			)
		}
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
			Old412SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultUserService", fulfilling: "UserService", declarations: ["@Received let analytics: Analytics"]),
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
		for await report in stream {
			reports.append(report)
		}
		return reports
	}
}
