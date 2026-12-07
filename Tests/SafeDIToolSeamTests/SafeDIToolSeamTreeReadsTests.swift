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

/// A seam's signature is read from the per-type facts of its tree (`seamRootFromFacts`). `Screen`'s tree requires `config`
/// and `onTap` of its caller, receives `theme` only if available, requires `token` only through `Detail`'s
/// `onlyIfAvailable` alias of it, and declares `OnTap` `@escaping`.
struct SafeDIToolSeamTreeReadsTests: ~Copyable {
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
	mutating func generate_readsParameterLabelsOfFactsWithWorkFlatInModulesOtherDeclarations_whenModuleAddsTypesSeamsTreeDoesNotReach() async throws {
		// The facts' reads of a seam's parameters read the labels the seam's world reads or binds, never the graph's label
		// table, which holds the module's labels once its IDs are the module's: so twenty-four types beside the seams, each
		// declaring labels of its own that no seam's tree reaches, add no work. Before the table holds the module's labels
		// this equality holds either way; it fails on a branch that makes the table the module's where a walk reads it.
		var work = [Int]()
		for extraTypeCount in [0, 24] {
			var modules = Self.modules
			let feature = try #require(modules.firstIndex { $0.name == "Feature" })
			var extraFiles = [String]()
			for index in 0..<extraTypeCount {
				extraFiles.append("""
				@Instantiable
				public final class ExtraPart\(index): Instantiable {
				    public init() {}
				}
				""")
				extraFiles.append("""
				@Instantiable
				public final class Extra\(index): Instantiable {
				    public init(extraPart\(index): ExtraPart\(index), extraLabel\(index): Theme?) { self.extraPart\(index) = extraPart\(index); self.extraLabel\(index) = extraLabel\(index) }
				    @Instantiated let extraPart\(index): ExtraPart\(index)
				    @Received(onlyIfAvailable: true) let extraLabel\(index): Theme?
				}
				""")
			}
			modules[feature] = ModuleFixture(name: modules[feature].name, packageName: modules[feature].packageName, swiftFileContent: modules[feature].swiftFileContent + extraFiles, dependencies: modules[feature].dependencies)
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [modules] in
				try await executeSafeDIToolMultiModuleTest(
					modules: modules,
					integration: .moduleInfo,
					compileVerification: .skipped,
					filesToDelete: &filesToDelete,
				)
			}
			continuation.finish()
			var elements = 0
			for await counted in stream where counted.step == .readingParameterLabelsOfFacts {
				elements += counted.elementCount
			}
			work.append(elements)
		}
		#expect(work[0] > 0)
		#expect(work[1] == work[0])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let modules = [
		ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
			"""
			public typealias OnTap = (Int) -> Void
			""",
			"""
			@Instantiable
			public final class Config: Instantiable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class Theme: Instantiable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class TapReader: Instantiable {
			    public init(onTap: @escaping OnTap, config: Config) { self.onTap = onTap; self.config = config }
			    @Received let onTap: OnTap
			    @Received let config: Config
			}
			""",
			"""
			@Instantiable
			public final class Badge: Instantiable {
			    public init(theme: Theme?) { self.theme = theme }
			    @Received(onlyIfAvailable: true) let theme: Theme?
			}
			""",
			"""
			@Instantiable
			public final class Child: Instantiable {
			    public init(authToken: Token?) { self.authToken = authToken }
			    @Received let authToken: Token?
			}
			""",
			"""
			@Instantiable
			public final class Detail: Instantiable {
			    public init(authToken: Token?, child: Child) { self.authToken = authToken; self.child = child }
			    @Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true) let authToken: Token?
			    @Instantiated let child: Child
			}
			""",
			"""
			@Instantiable
			public final class Session: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class Poller: Instantiable, Sendable {
			    public init(session: Session) { self.session = session }
			    @Received let session: Session
			}
			""",
			"""
			@Instantiable
			public final class Clock: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class Ticker: Instantiable, Sendable {
			    public init(clock: Clock) { self.clock = clock }
			    @Received let clock: Clock
			}
			""",
			"""
			@Instantiable(generateDependencyTree: true)
			public final class Panel: Instantiable {
			    public init(tickerBuilder: SendableInstantiator<Ticker>) { self.tickerBuilder = tickerBuilder }
			    @Instantiated let tickerBuilder: SendableInstantiator<Ticker>
			}
			""",
			"""
			@Instantiable(generateDependencyTree: true)
			public final class Screen: Instantiable {
			    public init(reader: TapReader, badge: Badge, detail: Detail, pollerBuilder: SendableInstantiator<Poller>, panel: Panel) { self.reader = reader; self.badge = badge; self.detail = detail; self.pollerBuilder = pollerBuilder; self.panel = panel }
			    @Instantiated let reader: TapReader
			    @Instantiated let badge: Badge
			    @Instantiated let detail: Detail
			    @Instantiated let pollerBuilder: SendableInstantiator<Poller>
			    @Instantiated let panel: Panel
			}
			""",
		]),
		ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
			"""
			import Feature

			@Instantiable
			public final class Home: Instantiable {
			    public init(onTap: @escaping OnTap, config: Config, token: Token, session: Session, clock: Clock, screen: Screen) { self.onTap = onTap; self.config = config; self.token = token; self.session = session; self.clock = clock; self.screen = screen }
			    @Forwarded let onTap: OnTap
			    @Instantiated let config: Config
			    @Instantiated let token: Token
			    @Instantiated let session: Session
			    @Instantiated let clock: Clock
			    @Instantiated let screen: Screen
			}
			""",
			"""
			import Feature

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(homeBuilder: Instantiator<Home>) { self.homeBuilder = homeBuilder }
			    @Instantiated let homeBuilder: Instantiator<Home>
			}
			""",
		], dependencies: ["Feature"]),
	]
}
