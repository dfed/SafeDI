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
	mutating func mock_buildsReleasedValues_whenOverrideClosureIsHandedFunctionOverFillOfErasedPlaceThatForwardsNothing() async throws {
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
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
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
		try await RecordedMockValues.expect(
			.text("""
			probe Root.mock(safeDIOverrides: .init(screen: { session, serviceBuilder in Screen.mock(session: session, defaultService_ServiceBuilder: serviceBuilder) }))
			<1> Root
			  session: <2> Session
			  screen: <3> Screen
			    session: <2> Session (seen)
			    serviceBuilder: ErasedInstantiator<(), Service>
			      instantiate(): <4> DefaultService
			      instantiate() again: <5> DefaultService
			    service: <6> DefaultService
			creation order: <2> <3> <6> <1> <4> <5>
			instances not met: 0
			probe Root.mock(defaultService_ServiceBuilder: { PassedService() }, safeDIOverrides: .init(screen: { session, serviceBuilder in Screen.mock(session: session, defaultService_ServiceBuilder: serviceBuilder) }))
			<1> Root
			  session: <2> Session
			  screen: <3> Screen
			    session: <2> Session (seen)
			    serviceBuilder: ErasedInstantiator<(), Service>
			      instantiate(): <4> PassedService
			      instantiate() again: <5> PassedService
			    service: <6> PassedService
			creation order: <2> <3> <6> <1> <4> <5>
			instances not met: 0

			"""),
			of: path(of: output),
			probes: [
				DifferentialValueProbe("Root.mock(safeDIOverrides: \(override))"),
				DifferentialValueProbe("Root.mock(defaultService_ServiceBuilder: { PassedService() }, safeDIOverrides: \(override))"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsReleasedValues_whenOverrideBuildsCallerValueThatMockRootsDeclareInDifferentForms() async throws {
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
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		try await RecordedMockValues.expect(
			.text("""
			probe Root0.mock()
			<1> Root0
			  token: <2> Token
			  f: <3> F
			    api: <4> Live
			      token: <2> Token (seen)
			creation order: <2> <4> <3> <1>
			instances not met: 0
			probe Root1.mock()
			<1> Root1
			  token: <2> LazilyInstantiated<Token> (instance read last)
			  f: <3> F
			    api: <4> Live
			      token: <5> Token
			  tokenInstance: <5> Token (seen)
			<2>.instance: <5> Token (seen)
			creation order: <5> <4> <3> <1>
			instances not met: 0
			probe Root0.mock(safeDIOverrides: .init(token: { Token() }))
			<1> Root0
			  token: <2> Token
			  f: <3> F
			    api: <4> Live
			      token: <2> Token (seen)
			creation order: <2> <4> <3> <1>
			instances not met: 0
			probe Root1.mock(safeDIOverrides: .init(token: { Token() }))
			<1> Root1
			  token: <2> LazilyInstantiated<Token> (instance read last)
			  f: <3> F
			    api: <4> Live
			      token: <5> Token
			  tokenInstance: <5> Token (seen)
			<2>.instance: <5> Token (seen)
			creation order: <5> <4> <3> <1>
			instances not met: 0

			"""),
			of: DifferentialValuePath(output: output, modules: modules),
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
