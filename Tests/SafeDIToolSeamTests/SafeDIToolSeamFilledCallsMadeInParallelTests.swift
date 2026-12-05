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

/// A production root whose filled seam calls and the hole arguments they pass number at least
/// `NodeRecordsObservation.fewestCallsAndHoleArgumentsMadeInParallel` makes their records in parallel before the walk that reads them
/// (`FilledCallRecordsMemo.madeInParallel(in:seamTree:declaredTypeNames:)`); one with fewer makes each as the
/// walk reaches it. Both write the code the walk writes when it makes every call's records itself, one after another. The
/// tests move the number to `fewestCallsAndHoleArguments`, so that a graph of a few calls sits on either side of it; each
/// call passes one hole argument, so counts two.
struct SafeDIToolSeamFilledCallsMadeInParallelTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	/// `Root` opens one `Panel` fewer than half the number, each call filling `Panel`'s hole with `AppScreen`: the walk makes each
	/// call's records as it reaches it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheSerialWalksCode_whenFilledCallsAndHoleArgumentsAreTwoFewerThanAreMadeInParallel() async throws {
		let modules = Self.panelModules(callCount: Self.fewestCallsAndHoleArguments / 2 - 1)
		let serialOutput = try await NodeRecordsObservation.$fewestCallsAndHoleArgumentsMadeInParallel.withValue(Int.max) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		let output = try await NodeRecordsObservation.$fewestCallsAndHoleArgumentsMadeInParallel.withValue(Self.fewestCallsAndHoleArguments) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}

		#expect(serialOutput.modules["App"]?.generatedFiles["App.swift"] != nil)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == serialOutput.modules["App"]?.generatedFiles["App.swift"])
	}

	/// The same shape with as many `Panel` calls as the number: their records are made in parallel, in runs of neighbors
	/// whose length follows the width, and read in the walk's order, at each width.
	@Test(arguments: [1, 2, 8])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheSerialWalksCode_whenFilledCallsAndHoleArgumentsAreAsManyAsAreMadeInParallel(width: Int) async throws {
		let modules = Self.panelModules(callCount: Self.fewestCallsAndHoleArguments / 2)
		let serialOutput = try await NodeRecordsObservation.$fewestCallsAndHoleArgumentsMadeInParallel.withValue(Int.max) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		let output = try await NodeRecordsObservation.$fewestCallsAndHoleArgumentsMadeInParallel.withValue(Self.fewestCallsAndHoleArguments) {
			try await NodeRecordsObservation.$filledCallRecordsWidth.withValue(width) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
			}
		}

		#expect(serialOutput.modules["App"]?.generatedFiles["App.swift"] != nil)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == serialOutput.modules["App"]?.generatedFiles["App.swift"])
	}

	/// `Root` opens as many `Service` seams as the number, each call filling `Service`'s hole `userService` with
	/// `DefaultUserService`, which receives `badge` only if available, and `badge` is built after the call in the seam's
	/// tree: each call's records refuse it for the fill's finding, and the first refusal stops the runs started after it,
	/// as the walk reaches no call after it. The tree reports the findings, the same at each width as after the serial walk.
	@Test(arguments: [1, 8])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsTheSerialWalksFindings_whenFilledCallsRecordsRefuseThemInParallel(width: Int) async throws {
		let modules = Self.serviceModules(callCount: Self.fewestCallsAndHoleArguments / 2)
		let serialDiagnostics = try await NodeRecordsObservation.$fewestCallsAndHoleArgumentsMadeInParallel.withValue(Int.max) {
			try await diagnostics(of: modules)
		}
		let parallelDiagnostics = try await NodeRecordsObservation.$fewestCallsAndHoleArgumentsMadeInParallel.withValue(Self.fewestCallsAndHoleArguments) {
			try await NodeRecordsObservation.$filledCallRecordsWidth.withValue(width) {
				try await diagnostics(of: modules)
			}
		}

		#expect(serialDiagnostics != nil)
		#expect(parallelDiagnostics == serialDiagnostics)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The number of hole arguments the tests make parallel records start from: enough calls for several runs on a
	/// machine of a few processors.
	private static let fewestCallsAndHoleArguments = 48

	/// `Seam`'s `Panel`, whose hole `screenBuilder` only `App` fills, with `AppScreen`, and `App`'s `Root`, which opens
	/// `callCount` panels, each a filled call of `Panel`.
	private static func panelModules(callCount: Int) -> [ModuleFixture] {
		let labels = (0..<callCount).map { "panel\($0)" }
		let parameters = labels.map { "\($0): Panel" }.joined(separator: ", ")
		let assignments = labels.map { "self.\($0) = \($0)" }.joined(separator: "; ")
		let properties = labels.map { "    @Instantiated let \($0): Panel" }.joined(separator: "\n")
		return [
			ModuleFixture(name: "Seam", packageName: "pkg", swiftFileContentByFilePath: ["Types.swift": """
			import SafeDI

			public final class AnyScreen {
			    public init(_ screen: AnyObject) { self.screen = screen }
			    public let screen: AnyObject
			}

			@Instantiable(generateDependencyTree: true)
			public final class Panel: Instantiable {
			    public init(screenBuilder: ErasedInstantiator<Int, AnyScreen>) {
			        self.screenBuilder = screenBuilder
			    }
			    @Instantiated(fulfilledByType: "AppScreen", erasedToConcreteExistential: true) let screenBuilder: ErasedInstantiator<Int, AnyScreen>
			}
			"""]),
			ModuleFixture(name: "App", packageName: "pkg", swiftFileContentByFilePath: ["Root.swift": """
			import Seam
			import SafeDI

			@Instantiable
			public final class AppScreen: Instantiable {
			    public init(id: Int) {
			        self.id = id
			    }
			    @Forwarded let id: Int
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(\(parameters)) {
			        \(assignments)
			    }
			\(properties)
			}
			"""], dependencies: ["Seam"]),
		]
	}

	/// What generating `modules` reports, with each fixture's directory left out, or `nil` where it generates.
	private mutating func diagnostics(of modules: [ModuleFixture]) async throws -> String? {
		do {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			return nil
		} catch let error as SafeDIToolMultiModuleTestError {
			return "\(error)".replacing(#/\/[^\s:]*\/[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}\//#, with: "/")
		}
	}

	/// `Seam`'s `Service`, whose hole `userService` only `App` fills, with `DefaultUserService`, which receives `badge`, built
	/// after `profile` in `Service`'s tree, only if available; and `App`'s `Root`, which opens `callCount` services.
	private static func serviceModules(callCount: Int) -> [ModuleFixture] {
		let labels = (0..<callCount).map { "service\($0)" }
		let parameters = labels.map { "\($0): Service" }.joined(separator: ", ")
		let assignments = labels.map { "self.\($0) = \($0)" }.joined(separator: "; ")
		let properties = labels.map { "    @Instantiated let \($0): Service" }.joined(separator: "\n")
		return [
			ModuleFixture(name: "Seam", packageName: "pkg", swiftFileContentByFilePath: ["Types.swift": """
			import SafeDI

			public protocol UserService {}

			@Instantiable
			public struct Profile: Instantiable {
			    public init(userService: any UserService) {
			        self.userService = userService
			    }
			    @Instantiated let userService: any UserService
			}

			@Instantiable
			public struct Badge: Instantiable {
			    public init(profile: Profile) {
			        self.profile = profile
			    }
			    @Received let profile: Profile
			}

			@Instantiable(generateDependencyTree: true)
			public struct Service: Instantiable {
			    public init(profile: Profile, badge: Badge) {
			        self.profile = profile
			        self.badge = badge
			    }
			    @Instantiated let profile: Profile
			    @Instantiated let badge: Badge
			}
			"""]),
			ModuleFixture(name: "App", packageName: "pkg", swiftFileContentByFilePath: ["Root.swift": """
			import Seam
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [UserService.self])
			public struct DefaultUserService: Instantiable, UserService {
			    public init(badge: Badge?) {
			        self.badge = badge
			    }
			    @Received(onlyIfAvailable: true) let badge: Badge?
			}

			@Instantiable(isRoot: true)
			public struct Root: Instantiable {
			    public init(\(parameters)) {
			        \(assignments)
			    }
			\(properties)
			}
			"""], dependencies: ["Seam"]),
		]
	}
}
