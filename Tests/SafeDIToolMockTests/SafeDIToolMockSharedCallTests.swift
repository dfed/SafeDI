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

/// Mock roots that call another module's public mock alike share the call's place in the construction memo, its fills
/// included (`.claude/rules/construction-memo-calls.md`). Every test runs module `App` with the memo shared between mock
/// roots, shared with the roots built in reverse order, shared by drawn schedules, and off, and expects the same generated
/// files each time; the multi-module executor also builds every tree with the memo and without it and compares them by
/// reflection, so a shared call that holds what another place's build would not fails each test.
struct SafeDIToolMockSharedCallTests: ~Copyable {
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
	mutating func mock_buildsWalksValuesInWalksOrder_whenRecordsWriteFillBodyInPlaceThatWalkShares() async throws {
		// Entry 65: `Root` reaches `F` beneath `A` and beneath `B`, and each call fills `F`'s `api` with `Live`. The walk
		// declares the fill's body once in `mock()`'s body, `__safeDI_fillBody_…()`, and calls it from each place's builder
		// function; the records write the body in place in each. Every class is stamped when it is built
		// (`DifferentialValueCreationStamp`), so the comparator sees each value, which values are one instance, and the
		// order they are built in.
		let stamp = DifferentialValueCreationStamp.property(counterNamed: "FillStamp")
		let feat = """
		import SafeDI

		\(DifferentialValueCreationStamp.counterDeclaration(named: "FillStamp"))

		public protocol Api: AnyObject {}

		@Instantiable(generateMock: .public)
		public final class F: Instantiable {
		    init(api: any Api) {
		        self.api = api
		    }

		    @Instantiated let api: any Api
		    \(stamp)
		}
		"""
		let app = """
		import Feat
		import SafeDI

		@Instantiable(fulfillingAdditionalTypes: [Api.self])
		public final class Live: Instantiable, Api {
		    public init() {}
		    \(stamp)
		}

		@Instantiable
		public final class A: Instantiable {
		    public init(f: F) {
		        self.f = f
		    }

		    @Instantiated let f: F
		    \(stamp)
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(f: F) {
		        self.f = f
		    }

		    @Instantiated let f: F
		    \(stamp)
		}

		@Instantiable(generateMock: true)
		public final class Other: Instantiable {
		    public init(f: F) {
		        self.f = f
		    }

		    @Instantiated let f: F
		    \(stamp)
		}

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(a: A, b: B) {
		        self.a = a
		        self.b = b
		    }

		    @Instantiated let a: A
		    @Instantiated let b: B
		    \(stamp)
		}
		"""
		let modules = [
			ModuleFixture(name: "Feat", packageName: "Feat", swiftFileContentByFilePath: ["FeatTypes.swift": feat]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: ["AppTypes.swift": app], dependencies: ["Feat"]),
		]
		// Each mode is pinned, so that the cell compares the walk with the records whatever the sweep's switches say.
		let walkOutput = try await generatingMocksByTheWalk { [modules] in
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		let recordsOutput = try await NodeRecordsChecks.$pinnedLaysOutMockRoots.withValue(true) { [modules] in
			try await NodeRecordsChecks.$pinnedRecordsFilledCalls.withValue(true) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
			}
		}
		let walkText = try #require(walkOutput.modules["App"]).generatedFiles.values.sorted().joined()
		let recordsText = try #require(recordsOutput.modules["App"]).generatedFiles.values.sorted().joined()
		#expect(walkText.contains("func __safeDI_fillBody_"))
		#expect(!recordsText.contains("__safeDI_fillBody_"))
		func path(of output: MultiModuleTestOutput) throws -> DifferentialValuePath {
			try DifferentialValuePath(modules: modules.map { module in
				try DifferentialValueModule(
					name: module.name,
					packageName: module.packageName,
					dependencyModuleNames: module.dependencies,
					fixtureFiles: module.swiftFileContentByFilePath,
					generatedFiles: #require(output.modules[module.name]).generatedFiles,
				)
			})
		}
		try await expectDifferentialValuesAgree(
			feature: path(of: recordsOutput),
			knownRight: path(of: walkOutput),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe("Other.mock()"),
				DifferentialValueProbe("(Root.mock(), Root.mock())"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValuesInWalksOrder_whenRecordsWriteFillBodyReadingMocksBuilderInPlace() async throws {
		// Entry 65 where the fill body reads a builder `mock()` takes: `Root` reaches `F` beneath `A` and beneath `B`, and
		// each call fills `F`'s `api` with `Live`, which instantiates `logger: any Logger`, which nothing fulfills, so
		// `mock()` takes `loggerBuilder`. The walk declares the fill's body once in `mock()`'s body, where it calls the
		// builder; the records write the body in place in each place's function, which calls the same builder. Every class
		// is stamped when it is built (`DifferentialValueCreationStamp`), the logger the probes' builder makes included.
		let stamp = DifferentialValueCreationStamp.property(counterNamed: "FillStamp")
		let feat = """
		import SafeDI

		\(DifferentialValueCreationStamp.counterDeclaration(named: "FillStamp"))

		public protocol Api: AnyObject {}

		@Instantiable(generateMock: .public)
		public final class F: Instantiable {
		    init(api: any Api) {
		        self.api = api
		    }

		    @Instantiated let api: any Api
		    \(stamp)
		}
		"""
		let app = """
		import Feat
		import SafeDI

		public protocol Logger: AnyObject {}

		public final class StampedLogger: Logger {
		    public init() {}
		    \(stamp)
		}

		@Instantiable(fulfillingAdditionalTypes: [Api.self])
		public final class Live: Instantiable, Api {
		    public init(logger: any Logger) {
		        self.logger = logger
		    }

		    @Instantiated let logger: any Logger
		    \(stamp)
		}

		@Instantiable
		public final class A: Instantiable {
		    public init(f: F) {
		        self.f = f
		    }

		    @Instantiated let f: F
		    \(stamp)
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(f: F) {
		        self.f = f
		    }

		    @Instantiated let f: F
		    \(stamp)
		}

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(a: A, b: B) {
		        self.a = a
		        self.b = b
		    }

		    @Instantiated let a: A
		    @Instantiated let b: B
		    \(stamp)
		}
		"""
		let modules = [
			ModuleFixture(name: "Feat", packageName: "Feat", swiftFileContentByFilePath: ["FeatTypes.swift": feat]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: ["AppTypes.swift": app], dependencies: ["Feat"]),
		]
		// Each mode is pinned, so that the cell compares the walk with the records whatever the sweep's switches say.
		let walkOutput = try await generatingMocksByTheWalk { [modules] in
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		let recordsOutput = try await NodeRecordsChecks.$pinnedLaysOutMockRoots.withValue(true) { [modules] in
			try await NodeRecordsChecks.$pinnedRecordsFilledCalls.withValue(true) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
			}
		}
		let walkText = try #require(walkOutput.modules["App"]).generatedFiles.values.sorted().joined()
		let recordsText = try #require(recordsOutput.modules["App"]).generatedFiles.values.sorted().joined()
		// The shape under test, as counts: the walk declares the fill's body once and calls the builder there; the
		// records declare no body and call the builder in each place's function.
		func count(of text: String, in generated: String) -> Int {
			generated.components(separatedBy: text).count - 1
		}
		#expect(count(of: "func __safeDI_fillBody_", in: walkText) == 1)
		#expect(count(of: "loggerBuilder()", in: walkText) == 1)
		#expect(count(of: "__safeDI_fillBody_", in: recordsText) == 0)
		#expect(count(of: "loggerBuilder()", in: recordsText) == 2)
		func path(of output: MultiModuleTestOutput) throws -> DifferentialValuePath {
			try DifferentialValuePath(modules: modules.map { module in
				try DifferentialValueModule(
					name: module.name,
					packageName: module.packageName,
					dependencyModuleNames: module.dependencies,
					fixtureFiles: module.swiftFileContentByFilePath,
					generatedFiles: #require(output.modules[module.name]).generatedFiles,
				)
			})
		}
		try await expectDifferentialValuesAgree(
			feature: path(of: recordsOutput),
			knownRight: path(of: walkOutput),
			probes: [
				DifferentialValueProbe("Root.mock(loggerBuilder: { StampedLogger() })"),
				DifferentialValueProbe("(Root.mock(loggerBuilder: { StampedLogger() }), Root.mock(loggerBuilder: { StampedLogger() }))"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenOverrideClosureIsHandedFunctionOverFillOfErasedPlaceThatForwardsNothing() async throws {
		// `Screen`'s mock takes no overrides, so `Root`'s hold a closure that builds `Screen`. The call hands it a function
		// over the fill of `serviceBuilder`, an erased instantiator that forwards nothing, whose fill returns the wrapper's
		// builder: the function calls it with `()`, in the walk and in the records. The probes set the override, with and
		// without the builder `mock()` takes for the place. Every class is stamped when it is built
		// (`DifferentialValueCreationStamp`).
		let stamp = DifferentialValueCreationStamp.property(counterNamed: "OverrideStamp")
		let feat = """
		import SafeDI

		\(DifferentialValueCreationStamp.counterDeclaration(named: "OverrideStamp"))

		public final class Session: Instantiable {
		    public init() {}
		    \(stamp)
		}

		public protocol Service: AnyObject {}

		@Instantiable(generateMock: .public)
		public final class Screen: Instantiable {
		    init(session: Session, serviceBuilder: ErasedInstantiator<(), any Service>) {
		        self.session = session
		        self.serviceBuilder = serviceBuilder
		        service = serviceBuilder.instantiate()
		    }

		    @Received let session: Session
		    @Instantiated(fulfilledByType: "DefaultService") let serviceBuilder: ErasedInstantiator<(), any Service>
		    public let service: any Service
		    \(stamp)
		}
		"""
		let app = """
		import Feat
		import SafeDI

		@Instantiable(conformsElsewhere: true)
		extension Session {
		    public static func instantiate() -> Session {
		        Session()
		    }
		}

		@Instantiable(fulfillingAdditionalTypes: [Service.self])
		public final class DefaultService: Instantiable, Service {
		    public init() {}
		    \(stamp)
		}

		public final class PassedService: Service {
		    public init() {}
		    \(stamp)
		}

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(session: Session, screen: Screen) {
		        self.session = session
		        self.screen = screen
		    }

		    @Instantiated let session: Session
		    @Instantiated let screen: Screen
		    \(stamp)
		}
		"""
		let modules = [
			ModuleFixture(name: "Feat", packageName: "Feat", swiftFileContentByFilePath: ["FeatTypes.swift": feat]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: ["AppTypes.swift": app], dependencies: ["Feat"]),
		]
		// Each mode is pinned, so that the cell compares the walk with the records whatever the sweep's switches say.
		let walkOutput = try await generatingMocksByTheWalk { [modules] in
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		let recordsOutput = try await NodeRecordsChecks.$pinnedLaysOutMockRoots.withValue(true) { [modules] in
			try await NodeRecordsChecks.$pinnedRecordsFilledCalls.withValue(true) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
			}
		}
		// The texts are `SafeDIToolNodeRecordsPublicMockCallTests`' `…IsHandedErasedPlaceThatForwardsNothing` cell's.
		func path(of output: MultiModuleTestOutput) throws -> DifferentialValuePath {
			try DifferentialValuePath(modules: modules.map { module in
				try DifferentialValueModule(
					name: module.name,
					packageName: module.packageName,
					dependencyModuleNames: module.dependencies,
					fixtureFiles: module.swiftFileContentByFilePath,
					generatedFiles: #require(output.modules[module.name]).generatedFiles,
				)
			})
		}
		let override = ".init(screen: { session, serviceBuilder in Screen.mock(session: session, defaultService_ServiceBuilder: serviceBuilder) })"
		try await expectDifferentialValuesAgree(
			feature: path(of: recordsOutput),
			knownRight: path(of: walkOutput),
			probes: [
				DifferentialValueProbe("Root.mock(safeDIOverrides: \(override))"),
				DifferentialValueProbe("Root.mock(defaultService_ServiceBuilder: { PassedService() }, safeDIOverrides: \(override))"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenOverrideBuildsCallerValueThatMockRootsDeclareInDifferentForms() async throws {
		// `Live`, the fill of `F`'s `api`, receives `token`, which `F` does not hold, so the fill reads the caller's: `Root0`
		// declares the value and `Root1` declares it lazily, so `Root1`'s fill reads the wrapper's instance. The mock worlds
		// are shared, so the call's part is made once for both roots where its fills read nothing of the caller's. The probes
		// set the override of `token`, whose instance `Live` must hold beside the root's. Every class is stamped when it is
		// built (`DifferentialValueCreationStamp`).
		let stamp = DifferentialValueCreationStamp.property(counterNamed: "TokenStamp")
		let feat = """
		import SafeDI

		\(DifferentialValueCreationStamp.counterDeclaration(named: "TokenStamp"))

		public protocol Api: AnyObject {}

		@Instantiable(generateMock: .public)
		public final class F: Instantiable {
		    init(api: any Api) {
		        self.api = api
		    }

		    @Instantiated let api: any Api
		    \(stamp)
		}
		"""
		let app = """
		import Feat
		import SafeDI

		@Instantiable
		public final class Token: Instantiable {
		    public init() {}
		    \(stamp)
		}

		@Instantiable(fulfillingAdditionalTypes: [Api.self])
		public final class Live: Instantiable, Api {
		    public init(token: Token) {
		        self.token = token
		    }

		    @Received let token: Token
		    \(stamp)
		}

		@Instantiable(generateMock: true)
		public final class Root0: Instantiable {
		    public init(token: Token, f: F) {
		        self.token = token
		        self.f = f
		    }

		    @Instantiated let token: Token
		    @Instantiated let f: F
		    \(stamp)
		}

		@Instantiable(generateMock: true)
		public final class Root1: Instantiable {
		    public init(token: LazilyInstantiated<Token>, f: F) {
		        self.token = token
		        self.f = f
		        tokenInstance = token.instance
		    }

		    @Instantiated let token: LazilyInstantiated<Token>
		    @Instantiated let f: F
		    let tokenInstance: Token
		    \(stamp)
		}
		"""
		let modules = [
			ModuleFixture(name: "Feat", packageName: "Feat", swiftFileContentByFilePath: ["FeatTypes.swift": feat]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: ["AppTypes.swift": app], dependencies: ["Feat"]),
		]
		// Each mode is pinned, so that the cell compares the walk with the shared worlds' records whatever the sweep's
		// switches say.
		let walkOutput = try await NodeRecordsChecks.$pinnedLaysOutMockRoots.withValue(false) { [modules] in
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		let recordsOutput = try await NodeRecordsChecks.$pinnedLaysOutMockRoots.withValue(true) { [modules] in
			try await NodeRecordsChecks.$pinnedRecordsFilledCalls.withValue(true) {
				try await NodeRecordsChecks.$pinnedSharesMockWorlds.withValue(true) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
				}
			}
		}
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: recordsOutput, modules: modules),
			knownRight: DifferentialValuePath(output: walkOutput, modules: modules),
			probes: [
				DifferentialValueProbe("Root0.mock()"),
				DifferentialValueProbe("Root1.mock()"),
				DifferentialValueProbe("Root0.mock(safeDIOverrides: .init(token: { Token() }))"),
				DifferentialValueProbe("Root1.mock(safeDIOverrides: .init(token: { Token() }))"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

}
