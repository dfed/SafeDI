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

/// A public mock that builds its own type again inside a `@Sendable` function, which can't read the builders `mock()` takes.
/// `App`'s `Planner` fills `any Uplanding`, a place of `Commons`' `Gateway`, which `Gateway` builds again behind the
/// `SendableInstantiator` of its loop, and `Planner` passes up `Cache`'s place for `any QuartzDetecting`, which nothing
/// provides.
struct SafeDIToolPublicMockUnreachableBuilderTests: ~Copyable {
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

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenPublicMockBuildsItsTypeAgainInsideSendableFunction() async throws {
		try await expectReleasedValues(
			of: Self.modules(generateMock: ".public"),
			showing: """
			final class Detector: QuartzDetecting {}
			for (title, planner) in [("nothing passed", Planner.mock()), ("quartz passed", Planner.mock(quartzDetectingOptionalBuilder: { Detector() }))] {
				let cache = planner.otherGatewayBuilder.instantiate(User()).cache.instance
				let innerPlanner = cache.panel.uplanding as! Planner
				walk.show("\\(title), quartz", cache.quartz as Any)
				walk.show("\\(title), the inner planner’s quartz", innerPlanner.otherGatewayBuilder.instantiate(User()).cache.instance.quartz as Any)
			}
			""",
			printed: """
			nothing passed, quartz = nil
			nothing passed, the inner planner’s quartz = nil
			quartz passed, quartz = Detector#1
			quartz passed, the inner planner’s quartz = Detector#2
			""",
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_compiles_whenInternalMockBuildsItsTypeAgainInsideSendableFunction() async throws {
		try await executeSafeDIToolMultiModuleTest(modules: Self.modules(generateMock: "true"), integration: .moduleInfo, filesToDelete: &filesToDelete)
	}

	/// `Gateway`’s `quartz` has a plain place, and one in the function that builds a `Cache` thread-safely again, so the mock takes a
	/// builder for each. Every `Gateway` holds what the builder of its own place makes. A digit of a path says how many times
	/// a `Cache` opened the next one before a `Planner` opened a `Gateway` again.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEachGatewayTheBuilderOfItsPlace_whenLibrarysMockCallHoldsThePlaceInsideSendableFunction(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modulesOfLibrarysMockCall(generateMock: ".public", reversed: reversed),
			showing: """
			final class PlainDetector: QuartzDetecting {}
			final class SendableDetector: QuartzDetecting {}
			@MainActor func show(_ title: String, _ planner: Planner, openedAt path: String) {
				let gateway = planner.gatewayBuilder.instantiate()
				walk.show("\\(title), opened at \\(path.isEmpty ? "the root" : path)", gateway.quartz as Any)
				guard path.count < 2 else { return }
				for steps in 0...2 {
					var cache = gateway.cacheBuilder.instantiate()
					for _ in 0..<steps {
						cache = cache.nextCacheBuilder.instantiate()
					}
					show(title, cache.panel.uplanding as! Planner, openedAt: "\\(path)\\(steps)")
				}
			}
			show("both passed", Planner.mock(quartzDetectingOptionalBuilder: { PlainDetector() }, quartzDetectingOptionalSendableBuilder: { SendableDetector() }), openedAt: "")
			show("plain passed", Planner.mock(quartzDetectingOptionalBuilder: { PlainDetector() }), openedAt: "")
			""",
			printed: """
			both passed, opened at the root = PlainDetector#1
			both passed, opened at 0 = PlainDetector#2
			both passed, opened at 00 = PlainDetector#3
			both passed, opened at 01 = SendableDetector#1
			both passed, opened at 02 = SendableDetector#2
			both passed, opened at 1 = SendableDetector#3
			both passed, opened at 10 = SendableDetector#4
			both passed, opened at 11 = SendableDetector#5
			both passed, opened at 12 = SendableDetector#6
			both passed, opened at 2 = SendableDetector#7
			both passed, opened at 20 = SendableDetector#8
			both passed, opened at 21 = SendableDetector#9
			both passed, opened at 22 = SendableDetector#10
			plain passed, opened at the root = PlainDetector#4
			plain passed, opened at 0 = PlainDetector#5
			plain passed, opened at 00 = PlainDetector#6
			plain passed, opened at 01 = nil
			plain passed, opened at 02 = nil
			plain passed, opened at 1 = nil
			plain passed, opened at 10 = nil
			plain passed, opened at 11 = nil
			plain passed, opened at 12 = nil
			plain passed, opened at 2 = nil
			plain passed, opened at 20 = nil
			plain passed, opened at 21 = nil
			plain passed, opened at 22 = nil
			""",
			filesToDelete: &filesToDelete,
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_compiles_whenLibrarysMockCallHoldsThePlaceAndTheMockIsInternal(reversed: Bool) async throws {
		try await executeSafeDIToolMultiModuleTest(modules: Self.modulesOfLibrarysMockCall(generateMock: "true", reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_compiles_whenLibrarysMockCallHoldsThePlaceAndATypeFulfillsIt(reversed: Bool) async throws {
		try await executeSafeDIToolMultiModuleTest(modules: Self.modulesOfLibrarysMockCall(generateMock: ".public", reversed: reversed, detector: """
		@Instantiable(fulfillingAdditionalTypes: [(any QuartzDetecting).self])
		public final class Detector: Instantiable, QuartzDetecting {
		    public init() {}
		}
		"""), integration: .moduleInfo, filesToDelete: &filesToDelete)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Commons`, whose `Cache` only its own module can build and which opens itself again in a `@Sendable` function, and
	/// `App`, whose `Planner` fills `Panel`’s place there and opens `Gateway`, which reads `quartz`.
	private static func modulesOfLibrarysMockCall(generateMock: String, reversed: Bool, detector: String = "") -> [ModuleFixture] {
		func lines(_ first: String, _ second: String, separator: String = "\n    ") -> String {
			(reversed ? [second, first] : [first, second]).joined(separator: separator)
		}
		return [
			ModuleFixture(name: "Commons", packageName: "Shop", swiftFileContentByFilePath: ["Gateway.swift": """
			public protocol Uplanding {}

			public protocol QuartzDetecting: Sendable {}

			@Instantiable(generateMock: .public)
			public final class Gateway: Instantiable {
			    \(lines("@Instantiated(onlyIfAvailable: true) let quartz: (any QuartzDetecting)?", "@Instantiated let cacheBuilder: Instantiator<Cache>"))
			    public init(\(lines("quartz: (any QuartzDetecting)?", "cacheBuilder: Instantiator<Cache>", separator: ", "))) {
			        self.quartz = quartz
			        self.cacheBuilder = cacheBuilder
			    }
			}

			@Instantiable
			public final class Cache: Instantiable {
			    \(lines("@Instantiated let nextCacheBuilder: SendableInstantiator<Cache>", "@Instantiated let panel: Panel"))
			    package init(\(lines("nextCacheBuilder: SendableInstantiator<Cache>", "panel: Panel", separator: ", "))) {
			        self.nextCacheBuilder = nextCacheBuilder
			        self.panel = panel
			    }
			}

			@Instantiable
			public final class Panel: Instantiable {
			    @Instantiated let uplanding: any Uplanding
			    public init(uplanding: any Uplanding) {
			        self.uplanding = uplanding
			    }
			}
			"""]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["Planner.swift": """
			import Commons

			@Instantiable(fulfillingAdditionalTypes: [(any Uplanding).self], generateMock: \(generateMock))
			public final class Planner: Instantiable, Uplanding {
			    @Instantiated let gatewayBuilder: Instantiator<Gateway>
			    public init(gatewayBuilder: Instantiator<Gateway>) {
			        self.gatewayBuilder = gatewayBuilder
			    }
			}

			\(detector)
			"""], dependencies: ["Commons"]),
		]
	}

	/// `Commons`, whose types build one another again, and `App`, whose `Planner` generates the mock `generateMock` says.
	private static func modules(generateMock: String) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Commons", packageName: "Shop", swiftFileContentByFilePath: ["Gateway.swift": """
			public protocol Uplanding {}

			public protocol QuartzDetecting: Sendable {}

			public struct User: Sendable { public init() {} }

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Gateway: Instantiable {
			    @Forwarded let user: User
			    @Received(onlyIfAvailable: true) let panelBuilder: SendableInstantiator<Panel>?
			    @Instantiated let cache: LazilyInstantiated<Cache>
			    package init(user: User, panelBuilder: SendableInstantiator<Panel>?, cache: LazilyInstantiated<Cache>) {
			        self.user = user
			        self.panelBuilder = panelBuilder
			        self.cache = cache
			    }
			}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public struct Cache: Instantiable {
			    @Received(onlyIfAvailable: true) let gatewayBuilder: SendableInstantiator<Gateway>?
			    @Instantiated(onlyIfAvailable: true) let quartz: (any QuartzDetecting)?
			    @Instantiated let panel: Panel
			    init(gatewayBuilder: SendableInstantiator<Gateway>?, quartz: (any QuartzDetecting)?, panel: Panel) {
			        self.gatewayBuilder = gatewayBuilder
			        self.quartz = quartz
			        self.panel = panel
			    }
			}

			@Instantiable(generateDependencyTree: true, generateMock: true)
			public final class Panel: Instantiable {
			    @Received(onlyIfAvailable: true) let gatewayBuilder: SendableInstantiator<Gateway>?
			    @Instantiated let uplanding: any Uplanding
			    public init(gatewayBuilder: SendableInstantiator<Gateway>?, uplanding: any Uplanding) {
			        self.gatewayBuilder = gatewayBuilder
			        self.uplanding = uplanding
			    }
			}
			"""]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["Planner.swift": """
			import Commons

			@Instantiable(fulfillingAdditionalTypes: [(any Uplanding).self], generateMock: \(generateMock))
			public struct Planner: Instantiable, Uplanding {
			    @Instantiated let otherGatewayBuilder: Instantiator<Gateway>
			    init(otherGatewayBuilder: Instantiator<Gateway>) {
			        self.otherGatewayBuilder = otherGatewayBuilder
			    }
			}
			"""], dependencies: ["Commons"]),
		]
	}
}
