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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// What a generated `mock()` hands an `actor` of a value nothing in the module builds, where another mock of the module needs
/// that value in a thread-safe builder. An `actor`’s initializer takes only what Swift can send to it, so `mock()` may
/// capture nothing but the value, and may hide from Swift that it does. Each answer is published SafeDI 2.4.6’s for the same
/// fixture. Under `SAFEDI_SKIP_COMPILE_CHECK` only the generation runs.
struct SafeDIToolMockValueForActorTests: ~Copyable {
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

	@Test(arguments: ["actor", "final class"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsValueNothingBuildsToEveryRound_whenTypeBuildsItselfAndAnotherMockNeedsValueInSendableBuilder(keyword: String, isReversed: Bool) async throws {
		let fixtureFiles = ["App.swift": Self.fixture(sheetIs: keyword, isReversed: isReversed)]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			running: #"""
			func rounds(from first: Sheet) async -> String {
			    var sheet = first
			    var described = [String]()
			    for _ in 0..<3 {
			        await described.append(sheet.badge.name)
			        sheet = await sheet.again()
			    }
			    return described.joined(separator: ", ")
			}
			let author = Author()
			print("sheet: \(await rounds(from: Sheet.mock(author: author, badge: Pin(name: "taken"))))")
			print("sheets overridden: \(await rounds(from: Sheet.mock(author: author, badge: Pin(name: "taken"), safeDIOverrides: .init(againBuilder: .init { author, _, againBuilder in Sheet(author: author, badge: Pin(name: "set"), againBuilder: againBuilder) }))))")
			print("book: \(await rounds(from: Book.mock(author: author, badge: Pin(name: "book's")).sheetBuilder.instantiate()))")
			"""#,
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == """
		sheet: taken, taken, taken
		sheets overridden: taken, set, set
		book: book's, book's, book's

		""")
	}

	/// The loop closes at `Page`, so `mock()` takes no override for the `Client`, and none for what it builds. 2.4.6 builds each
	/// with its initializer alone. A call of a builder that a test can’t pass would send the `actor` two values, one of which
	/// holds the other, and Swift refuses that.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsActorOfTwoSharedLazyValuesInEveryRound_whenNoOverrideReachesActor(isReversed: Bool) async throws {
		func inOrder(_ properties: [String]) -> [String] {
			isReversed ? properties.reversed() : properties
		}
		let fixtureFiles = ["App.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable, @unchecked Sendable {
		    public init(page: Page) { self.page = page }
		    @Instantiated public let page: Page
		}

		@Instantiable
		public final class Page: Instantiable, @unchecked Sendable {
		    public init(client: Client) { self.client = client }
		    @Instantiated public let client: Client
		}

		@Instantiable
		public actor Client: Instantiable {
		    public init(\(inOrder(["service: LazilyInstantiated<Service>", "router: LazilyInstantiated<Router>"]).joined(separator: ", "))) {
		        self.service = service
		        self.router = router
		    }
		\(inOrder(["    @Instantiated let service: LazilyInstantiated<Service>", "    @Instantiated let router: LazilyInstantiated<Router>"]).joined(separator: "\n"))
		    func summary() -> String { "\\(service.instance.router.instance === router.instance) \\(service.instance.retries)" }
		    func next() -> Client { router.instance.pageBuilder.instantiate().client }
		}

		@Instantiable
		public final class Service: Instantiable, @unchecked Sendable {
		    public init(router: LazilyInstantiated<Router>, retries: Int = 3) {
		        self.router = router
		        self.retries = retries
		    }
		    @Received let router: LazilyInstantiated<Router>
		    let retries: Int
		}

		@Instantiable
		public final class Router: Instantiable, @unchecked Sendable {
		    public init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }
		    @Instantiated let pageBuilder: Instantiator<Page>
		}

		"""]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			running: #"""
			let client = Root.mock().page.client
			let next = await client.next()
			print("\(await client.summary()), \(await next.summary()), \(await next.next().summary()), \(client === next)")
			"""#,
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == """
		true 3, true 3, true 3, false

		""")
	}

	/// A `mock()` that hands an `actor` what the test may go on using has a data race, so Swift has to refuse it. Swift 6.2 takes
	/// what a plain closure returns for a value nothing else holds, so a `mock()` that reads the value out of one compiles.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles Swift only when compile verification is enabled"), arguments: unsafeShapes, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_doesNotCompile_whenItHandsActorWhatTheTestMayGoOnUsing(shape: Shape, isReversed: Bool) async throws {
		let fixture = shape.swiftFileContent(isReversed: isReversed)
		let output = try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		let directory = TestTemporaryDirectory.root.appendingPathComponent("mock-value-for-actor-\(UUID().uuidString)")
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		filesToDelete.append(directory)
		let fixtureFile = directory.appendingPathComponent("App.swift")
		try fixture.write(to: fixtureFile, atomically: true, encoding: .utf8)
		let compilation = try await verifyModulesCompile(
			[ModuleCompileSources(
				moduleName: "App",
				packageName: nil,
				dependencyModuleNames: [],
				inputSwiftFiles: [fixtureFile],
				generatedFiles: #require(output.generatedFiles),
				activeCompilationConditions: [],
				mockConditionalCompilation: nil,
			)],
			recordsIssues: false,
			filesToDelete: &filesToDelete,
		)
		let module = try #require(compilation?.modules.first)
		// Swift 6.2 ends the message with its diagnostic group, and may report an error more than once.
		let errors = Set(module.standardError.split(separator: "\n").compactMap { line in
			line.range(of: ": error: ").map { String(line[$0.upperBound...].prefix { $0 != "[" }).trimmingCharacters(in: .whitespaces) }
		})
		#expect(errors == ["sending '\(shape.sentLabel)' risks causing data races"], "Unexpected errors \(module.standardError)")
	}

	/// The neighbors of the shapes Swift refuses that 2.4.6 builds: what a thread-safe builder of the test’s returns may go to
	/// an `actor`. The test’s compile check is what it asserts.
	@Test(arguments: safeShapes, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_compiles_whenActorBuiltByThreadSafeBuilderCallsTestsThreadSafeBuilder(shape: Shape, isReversed: Bool) async throws {
		_ = try await executeSafeDIToolTest(swiftFileContent: [shape.swiftFileContent(isReversed: isReversed)], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
	}

	/// An `actor`, `Sheet`, that needs a `Badge` nothing in the module builds, and `Page`, whose mock builds it.
	struct Shape: CustomTestStringConvertible, Sendable {
		let testDescription: String
		/// Whether the `Badge` is `Sendable`.
		var isBadgeSendable = false
		var isMockPublic = true
		/// What `Leaf` needs, which the `actor` builds.
		var leafProperties = [String]()
		let sheetProperties: [String]
		let pageProperties: [String]
		/// Whether another mock of the module needs the `Badge` for a thread-safe function.
		var isBesideSendableBuilder = false
		/// What Swift says is sent.
		var sentLabel = "badge"

		func swiftFileContent(isReversed: Bool) -> String {
			let mock = "generateMock: \(isMockPublic ? ".public" : "true")"
			let leaf = leafProperties.isEmpty ? [] : [Self.type("public final class Leaf", properties: leafProperties, isReversed: isReversed)]
			return (leaf + [
				"public final class Badge\(isBadgeSendable ? ": Sendable" : "") { public init() {} }",
				Self.type("public actor Sheet", properties: sheetProperties, isReversed: isReversed),
				Self.type("public final class Page", arguments: mock, properties: pageProperties, isReversed: isReversed),
			] + (isBesideSendableBuilder ? [Self.type("public final class Book", arguments: mock, properties: ["sheetBuilder: SendableInstantiator<Sheet>"], isReversed: isReversed)] : [])).joined(separator: "\n\n")
		}

		private static func type(_ declaration: String, arguments: String = "", properties: [String], isReversed: Bool) -> String {
			let labels = properties.map { $0.prefix { $0 != ":" } }
			return """
			@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
			\(declaration): Instantiable {
			    public init(\(properties.joined(separator: ", "))) {
			\(labels.map { "        self.\($0) = \($0)" }.joined(separator: "\n"))
			    }

			\((isReversed ? properties.reversed() : properties).map { "    @Instantiated public let \($0)" }.joined(separator: "\n"))
			}
			"""
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Sheet` builds itself through a plain `Instantiator` and needs a `Badge`, which nothing in the module builds. `Book`
	/// builds sheets through a `SendableInstantiator`, so its mock takes the `Badge` for a thread-safe function.
	private static func fixture(sheetIs keyword: String, isReversed: Bool) -> String {
		func arranged(_ properties: [String]) -> String {
			(isReversed ? properties.reversed() : properties).map { "    \($0)" }.joined(separator: "\n")
		}
		return """
		public protocol Badge: Sendable {
		    var name: String { get }
		}

		public struct Pin: Badge {
		    public init(name: String) {
		        self.name = name
		    }

		    public let name: String
		}

		public final class Author: Sendable {
		    public init() {}
		}

		@Instantiable(generateMock: true)
		public final class Book: Instantiable {
		    public init(author: Author, sheetBuilder: SendableInstantiator<Sheet>) {
		        self.author = author
		        self.sheetBuilder = sheetBuilder
		    }

		\(arranged([
			"@Forwarded public let author: Author",
			"@Instantiated public let sheetBuilder: SendableInstantiator<Sheet>",
		]))
		}

		@Instantiable(generateMock: true)
		public \(keyword) Sheet: Instantiable {
		    public init(author: Author, badge: any Badge, againBuilder: Instantiator<Sheet>) {
		        self.author = author
		        self.badge = badge
		        self.againBuilder = againBuilder
		    }

		\(arranged([
			"@Received public let author: Author",
			"@Instantiated public let badge: any Badge",
			"@Instantiated public let againBuilder: Instantiator<Sheet>",
		]))

		    public func again() -> Sheet {
		        againBuilder.instantiate()
		    }
		}
		"""
	}

	private static let unsafeShapes = [
		Shape(testDescription: "actor takes the value mock() is passed", isMockPublic: false, sheetProperties: ["badge: Badge"], pageProperties: ["sheet: Sheet"], isBesideSendableBuilder: true),
		Shape(testDescription: "actor takes a lazy value the test's builder makes", sheetProperties: ["badge: LazilyInstantiated<Badge>"], pageProperties: ["sheet: Sheet"]),
		Shape(testDescription: "actor behind a builder takes a lazy value the test's builder makes", sheetProperties: ["badge: LazilyInstantiated<Badge>"], pageProperties: ["sheetBuilder: Instantiator<Sheet>"]),
		Shape(testDescription: "lazy actor takes a lazy value the test's builder makes", sheetProperties: ["badge: LazilyInstantiated<Badge>"], pageProperties: ["sheet: LazilyInstantiated<Sheet>"]),
		Shape(testDescription: "actor that builds itself calls the test's builder in each round", isBadgeSendable: true, sheetProperties: ["badge: Badge", "againBuilder: Instantiator<Sheet>"], pageProperties: ["sheet: Sheet"], sentLabel: "againBuilder"),
	]

	private static let safeShapes = [
		Shape(testDescription: "actor behind a thread-safe builder", sheetProperties: ["badge: LazilyInstantiated<Badge>"], pageProperties: ["sheetBuilder: SendableInstantiator<Sheet>"]),
		Shape(testDescription: "class beneath an actor behind a thread-safe builder", leafProperties: ["badge: LazilyInstantiated<Badge>"], sheetProperties: ["leafBuilder: Instantiator<Leaf>"], pageProperties: ["sheetBuilder: SendableInstantiator<Sheet>"]),
	]
}
