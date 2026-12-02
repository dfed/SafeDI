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

/// Places that call another module's public mock, whose fills read a value labeled with a Swift keyword, each hand
/// their fill the value of their own type, as the mock built inline does.
struct SafeDIToolCallingMockKeywordLabelValueTests: ~Copyable {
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
	mutating func mock_handsEachSiblingItsOwnValue_whenFillsOfPublicMockCallsReadKeywordLabel() async throws {
		let modules = [
			ModuleFixture(name: "Feature", packageName: "featurepkg", swiftFileContentByFilePath: [
				"Service.swift": """
				import SafeDI

				public protocol UserService { var `default`: Session { get } }

				@Instantiable
				public final class Session: Instantiable {
				    public init() {}
				}

				@Instantiable
				final class Avatar: Instantiable {
				    init(userService: any UserService) {
				        self.userService = userService
				    }

				    @Instantiated let userService: any UserService
				}

				@Instantiable(generateDependencyTree: true, generateMock: .public)
				public final class Service: Instantiable {
				    init(avatar: Avatar) {
				        self.avatar = avatar
				    }

				    @Instantiated let avatar: Avatar
				    public var `default`: Session { avatar.userService.default }
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: [
				"Root.swift": """
				import Feature
				import SafeDI

				@Instantiable(fulfillingAdditionalTypes: [UserService.self])
				public final class DefaultUserService: UserService, Instantiable {
				    public init(default: Session) {
				        self.default = `default`
				    }

				    @Received public let `default`: Session
				}

				@Instantiable
				public final class ScreenA: Instantiable {
				    public init(default: Session, service: Service) {
				        self.default = `default`
				        self.service = service
				    }

				    @Instantiated public let `default`: Session
				    @Instantiated public let service: Service
				}

				@Instantiable
				public final class ScreenB: Instantiable {
				    public init(default: Session, service: Service) {
				        self.default = `default`
				        self.service = service
				    }

				    @Instantiated public let `default`: Session
				    @Instantiated public let service: Service
				}

				@Instantiable(isRoot: true, generateMock: true)
				public final class Root: Instantiable {
				    public init(default: Session, screenA: ScreenA, screenB: ScreenB) {
				        self.default = `default`
				        self.screenA = screenA
				        self.screenB = screenB
				    }

				    @Instantiated public let `default`: Session
				    @Instantiated public let screenA: ScreenA
				    @Instantiated public let screenB: ScreenB
				}
				""",
			], dependencies: ["Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		try await expectValuesAgreeWithInlineMocks(
			of: modules,
			output: output,
			probes: [DifferentialValueProbe("{ let root = Root.mock(); return [root.screenA.service.default === root.screenA.default ? 1 : 0, root.screenB.service.default === root.screenB.default ? 1 : 0, root.screenA.service.default === root.default ? 1 : 0] }()")],
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Compares the values the mocks of `modules`, as `output` generated them, build for `probes` with what internal
	/// mocks build inline when every declaration of `modules` is in one module and every public mock is internal.
	private mutating func expectValuesAgreeWithInlineMocks(
		of modules: [ModuleFixture],
		output: MultiModuleTestOutput,
		probes: [DifferentialValueProbe],
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let moduleNames = Set(modules.map(\.name))
		func inline(_ source: String) -> String {
			source
				.split(separator: "\n", omittingEmptySubsequences: false)
				.filter { line in !moduleNames.contains { line == "import \($0)" } }
				.joined(separator: "\n")
				.replacingOccurrences(of: "generateMock: .public", with: "generateMock: true")
		}
		var inlineFiles = [String: String]()
		for module in modules {
			for (fileName, content) in module.swiftFileContentByFilePath {
				inlineFiles["\(module.name)_\(fileName)"] = inline(content)
			}
		}
		let inlineModules = [ModuleFixture(name: modules[0].name, packageName: modules[0].packageName, swiftFileContentByFilePath: inlineFiles)]
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		func path(of modules: [ModuleFixture], output: MultiModuleTestOutput) throws -> DifferentialValuePath {
			try DifferentialValuePath(modules: modules.map { module in
				try DifferentialValueModule(
					name: module.name,
					packageName: module.packageName,
					dependencyModuleNames: module.dependencies,
					fixtureFiles: module.swiftFileContentByFilePath,
					generatedFiles: #require(output.modules[module.name], sourceLocation: sourceLocation).generatedFiles,
				)
			})
		}
		try await expectDifferentialValuesAgree(
			feature: path(of: modules, output: output),
			knownRight: path(of: inlineModules, output: inlineOutput),
			probes: probes,
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}
}
