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

/// How a fill reads a value the app's own root declares in a lazy wrapper, where the seam's tree beneath the place
/// receives only the instance. The root hands the seam the wrapper, the fill reads that wrapper, and the seam's tree reads
/// its instance, so the app builds the values the same graph builds with no type a seam, and makes the value no earlier
/// than that graph does.
struct SafeDIToolSeamFillReadsWrapperOfRootsValueTests: ~Copyable {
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
	mutating func generate_buildsInlineValues_whenRootDeclaresLazyWrapperSeamsTreeReceivesItsInstanceAndFillReceivesTheWrapper() async throws {
		// `Root` declares `cache: LazilyInstantiated<Cache>` and builds `Host`, a seam whose `Row` receives `cache: Cache`
		// and instantiates the place `gadget`. The app fills `gadget` with `DefaultGadget`, which receives the wrapper.
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["""
			import SafeDI

			public protocol Gadget: AnyObject, Sendable {}

			@Instantiable
			public final class Cache: Instantiable, Sendable {
				public init() {}
			}

			@Instantiable(generateDependencyTree: true)
			public final class Host: Instantiable, Sendable {
				public init(row: Row) { self.row = row }
				@Instantiated public let row: Row
			}

			@Instantiable
			public final class Row: Instantiable, Sendable {
				public init(cache: Cache, gadget: any Gadget) {
					self.cache = cache
					self.gadget = gadget
				}
				@Received public let cache: Cache
				@Instantiated public let gadget: any Gadget
			}
			"""]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["""
			import Feature
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [Gadget.self])
			public final class DefaultGadget: Gadget, Instantiable, @unchecked Sendable {
				public init(cache: LazilyInstantiated<Cache>) { self.cache = cache }
				@Received public let cache: LazilyInstantiated<Cache>
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
				public init(cache: LazilyInstantiated<Cache>, host: Host) {
					self.cache = cache
					self.host = host
				}
				@Instantiated public let cache: LazilyInstantiated<Cache>
				@Instantiated public let host: Host
			}
			"""], dependencies: ["Feature"]),
		]
		try await expectSeamBuildsInlineValues(modules, probe: DifferentialValueProbe("Root()"))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenRootDeclaresSendableWrapperSeamsTreeReceivesItsInstanceInsideSendableInstantiatorAndFillReceivesTheWrapper() async throws {
		// `Root` declares `token: SendableLazilyInstantiated<Token>` and builds `Outer`, which builds `Host`, a seam whose
		// `leafBuilder` builds `Leaf`, which receives `token: Token`, inside a `SendableInstantiator`, and whose place
		// `service` the app fills with `LiveService`. Its tree receives the wrapper.
		let modules = Self.sendableWrapperModules(
			leafBuilder: "SendableInstantiator<Leaf>",
			readerReceives: "SendableLazilyInstantiated<Token>",
		)
		try await expectSeamBuildsInlineValues(modules, probe: DifferentialValueProbe("Root()"))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenRootDeclaresSendableWrapperNothingReadsWhileRootIsBuiltAndFillReceivesItsInstance() async throws {
		// As above, but `Leaf` is built in an `Instantiator` and the fill's tree receives `token: Token`. Nothing reads
		// the token while `Root` is built, so inline it is never made: the seam is handed the wrapper, not its instance.
		// The probe counts the tokens `Root()` makes, since the values it builds are the same either way.
		let modules = Self.sendableWrapperModules(
			leafBuilder: "Instantiator<Leaf>",
			readerReceives: "Token",
		)
		try await expectSeamBuildsInlineValues(modules, probe: DifferentialValueProbe("{ _ = Root(); return TokenCount.made }()"))
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Core` (`Token`, which counts the tokens made in `TokenCount.made`), `Feature` (the seams `Host`, whose place `service` its tree builds beside `leafBuilder`, and `Outer`),
	/// `Fills` (`LiveService`, which fills `service` and builds a `Worker` whose `reader` receives `token` as
	/// `readerReceives`, and the seam `Middle`) and `App`, whose root declares `token: SendableLazilyInstantiated<Token>`.
	private static func sendableWrapperModules(leafBuilder: String, readerReceives: String) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContent: ["""
			import SafeDI

			public enum TokenCount {
				nonisolated(unsafe) public static var made = 0
			}

			@Instantiable
			public final class Token: Instantiable, Sendable {
				public init() { TokenCount.made += 1 }
			}

			@Instantiable
			public final class Leaf: Instantiable, Sendable {
				public init(token: Token) { self.token = token }
				@Received let token: Token
			}

			public protocol Service: Sendable {}
			public protocol Work: Sendable {}
			"""]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["""
			import Core
			import SafeDI

			@Instantiable(generateDependencyTree: true)
			public final class Host: Instantiable, @unchecked Sendable {
				public init(leafBuilder: \(leafBuilder), service: any Service) {
					self.leafBuilder = leafBuilder
					self.service = service
				}
				@Instantiated public let leafBuilder: \(leafBuilder)
				@Instantiated public let service: any Service
			}

			@Instantiable(generateDependencyTree: true)
			public final class Outer: Instantiable, @unchecked Sendable {
				public init(host: Host) { self.host = host }
				@Instantiated public let host: Host
			}
			"""], dependencies: ["Core"]),
			ModuleFixture(name: "Fills", packageName: "Shop", swiftFileContent: ["""
			import Core
			import Feature
			import SafeDI

			@Instantiable
			public final class Worker: Instantiable, Sendable {
				public init(work: any Work) { self.work = work }
				@Instantiated let work: any Work
			}

			@Instantiable(fulfillingAdditionalTypes: [Service.self])
			public final class LiveService: Instantiable, Service, @unchecked Sendable {
				public init(workerBuilder: Instantiator<Worker>) { self.workerBuilder = workerBuilder }
				@Instantiated public let workerBuilder: Instantiator<Worker>
			}

			@Instantiable(generateDependencyTree: true)
			public final class Middle: Instantiable {
				public init(outer: Outer) { self.outer = outer }
				@Instantiated public let outer: Outer
			}
			"""], dependencies: ["Core", "Feature"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["""
			import Core
			import Feature
			import Fills
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [Work.self])
			public final class LiveWork: Instantiable, Work {
				public init(reader: Reader) { self.reader = reader }
				@Instantiated let reader: Reader
			}

			@Instantiable
			public final class Reader: Instantiable, Sendable {
				public init(token: \(readerReceives)) { self.token = token }
				@Received let token: \(readerReceives)
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
				public init(token: SendableLazilyInstantiated<Token>, middle: Middle) {
					self.token = token
					self.middle = middle
				}
				@Instantiated let token: SendableLazilyInstantiated<Token>
				@Instantiated public let middle: Middle
			}
			"""], dependencies: ["Core", "Feature", "Fills"]),
		]
	}

	/// Expects `modules` to generate and compile in every module, and their seam build to construct the values that `probe`
	/// describes as the same modules do with no type a seam, which their root builds inline.
	private mutating func expectSeamBuildsInlineValues(_ modules: [ModuleFixture], probe: DifferentialValueProbe, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		guard compileVerificationIsEnabled else { return }
		let inlineModules = modules.map { ModuleFixture(name: $0.name, packageName: $0.packageName, swiftFileContent: inlineFixture($0.swiftFileContent), dependencies: $0.dependencies) }
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: [probe],
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}
}
