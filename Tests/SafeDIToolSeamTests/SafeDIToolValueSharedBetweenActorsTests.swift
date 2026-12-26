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
@testable import SafeDIToolTestSupport

/// Apps in which two actors, or two threads, would share one value, first with values that aren’t `Sendable`, then with one
/// that is. Only Swift finds the first kind, and it reads the generated code: code that hides the value inside a closure
/// or a builder compiles, and the app races. Each app is judged as its modules and with the same types in one module.
struct SafeDIToolValueSharedBetweenActorsTests: ~Copyable {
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

	@Test(arguments: SharedValue.notSendable.flatMap { value in apps(sharing: value).indices.map { (value, $0) } }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesCodeSwiftRefuses_whenActorsWouldShareValueThatIsNotSendable(appOfValue: (value: SharedValue, index: Int), reversed: Bool) async throws {
		let app = Self.apps(sharing: appOfValue.value)[appOfValue.index]
		for (form, modules) in [("its modules", app.modules(reversed: reversed)), ("one module", app.oneModule(reversed: reversed))] {
			let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

			guard compileVerificationIsEnabled else { continue }
			let standardError = output.compilation?.failure?.standardError
			#expect(standardError.map(Self.isDataRaceError) == true, "As \(form), with \(appOfValue.value): \(standardError ?? "Swift accepts the code") for \(app.name)")
		}
	}

	@Test(arguments: apps(sharing: .sendable).indices, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesCodeThatCompiles_whenActorsShareSendableValue(index: Int, reversed: Bool) async throws {
		let app = Self.apps(sharing: .sendable)[index]
		for modules in [app.modules(reversed: reversed), app.oneModule(reversed: reversed)] {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Internal

	/// The value the actors of an app share.
	enum SharedValue: CaseIterable {
		case classInstance
		case structHoldingClassInstance
		case closure
		case sendable

		static let notSendable: [SharedValue] = [.classInstance, .structHoldingClassInstance, .closure]

		var type: String {
			switch self {
			case .classInstance: "Ledger"
			case .structHoldingClassInstance: "Book"
			case .closure: "() -> Void"
			case .sendable: "User"
			}
		}

		var parameterType: String {
			switch self {
			case .closure: "@escaping () -> Void"
			case .classInstance, .structHoldingClassInstance, .sendable: type
			}
		}

		/// What reads the value stands where an actor holds it, so it is `Sendable` exactly where the value is.
		var badgeConformance: String {
			switch self {
			case .sendable: ": Sendable"
			case .classInstance, .structHoldingClassInstance, .closure: ""
			}
		}

		var pinConformance: String {
			switch self {
			case .sendable: ", @unchecked Sendable"
			case .classInstance, .structHoldingClassInstance, .closure: ""
			}
		}

		/// The value’s type, which SafeDI builds in an app that forwards no value.
		func declaration(isInstantiable: Bool) -> String {
			let attribute = isInstantiable ? "@Instantiable\n" : ""
			let conformance = isInstantiable ? "Instantiable, " : ""
			let ledger = "public final class Ledger\(isInstantiable ? ": Instantiable" : "") { public init() {}; public var entries = 0 }"
			return switch self {
			case .classInstance: attribute + ledger
			case .structHoldingClassInstance: "public final class Ledger { public init() {}; public var entries = 0 }\n\(attribute)public struct Book\(isInstantiable ? ": Instantiable" : "") { public init() {}; public let ledger = Ledger() }"
			case .closure: ""
			case .sendable: "\(attribute)public final class User: \(conformance)Sendable { public init() {} }"
			}
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Whether Swift refuses code for a value that crosses to another actor or thread, in the words of Swift 6.2 and 6.4.
	private static func isDataRaceError(_ standardError: String) -> Bool {
		["risks causing data races", "isolated value cannot be sent", "in a '@Sendable'"].contains { standardError.contains($0) }
	}

	private static func apps(sharing value: SharedValue) -> [LibraryOwnTreeApp] {
		func app(_ name: String, _ text: String) -> LibraryOwnTreeApp {
			LibraryOwnTreeApp(name: name, text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}
		// A closure has no type SafeDI could build.
		let appsThatBuildTheValue = switch value {
		case .classInstance, .structHoldingClassInstance, .sendable: [
				app("the app hands the value to what fills a library actor’s place", """
				// module: Core package: Shop
				public protocol Badge\(value.badgeConformance) {}
				@Instantiable(generateDependencyTree: true)
				public actor Sheet: Instantiable {
					public init(badge: any Badge) { self.badge = badge }
					@Instantiated(fulfilledByType: "Pin") let badge: any Badge
				}
				// module: App package: Shop
				import Core
				\(value.declaration(isInstantiable: true))
				@Instantiable
				public final class Page: Instantiable {
					public init(ledger: \(value.parameterType), sheetBuilder: Instantiator<Sheet>) { self.ledger = ledger; self.sheetBuilder = sheetBuilder }
					@Received let ledger: \(value.type)
					@Instantiated let sheetBuilder: Instantiator<Sheet>
				}
				@Instantiable
				public final class Pin: Instantiable, Badge\(value.pinConformance) {
					public init(ledger: \(value.parameterType)) { self.ledger = ledger }
					@Received let ledger: \(value.type)
				}
				@Instantiable(isRoot: true)
				public final class Main: Instantiable {
					public init(ledger: \(value.parameterType), page: Page) { self.ledger = ledger; self.page = page }
					@Instantiated let ledger: \(value.type)
					@Instantiated let page: Page
				}
				"""),
				app("a `@Sendable` function builds a library’s actor", """
				// module: Core package: Shop
				public protocol Badge\(value.badgeConformance) {}
				@Instantiable(generateDependencyTree: true)
				public actor Sheet: Instantiable {
					public init(badge: any Badge) { self.badge = badge }
					@Instantiated(fulfilledByType: "Pin") let badge: any Badge
				}
				// module: App package: Shop
				import Core
				\(value.declaration(isInstantiable: true))
				@Instantiable
				public final class Page: Instantiable {
					public init(ledger: \(value.parameterType), sheetBuilder: SendableInstantiator<Sheet>) { self.ledger = ledger; self.sheetBuilder = sheetBuilder }
					@Received let ledger: \(value.type)
					@Instantiated let sheetBuilder: SendableInstantiator<Sheet>
				}
				@Instantiable
				public final class Pin: Instantiable, Badge\(value.pinConformance) {
					public init(ledger: \(value.parameterType)) { self.ledger = ledger }
					@Received let ledger: \(value.type)
				}
				@Instantiable(isRoot: true)
				public final class Main: Instantiable {
					public init(ledger: \(value.parameterType), page: Page) { self.ledger = ledger; self.page = page }
					@Instantiated let ledger: \(value.type)
					@Instantiated let page: Page
				}
				"""),
				app("two types that build the value hold the builders of one loop", """
				// module: App package: Shop
				\(value.declaration(isInstantiable: true))
				@Instantiable
				public final class Service: Instantiable {
					public init(screenBuilder: Instantiator<Screen>, ledger: \(value.parameterType)) { self.screenBuilder = screenBuilder; self.ledger = ledger }
					@Received let screenBuilder: Instantiator<Screen>
					@Received let ledger: \(value.type)
				}
				@Instantiable
				public final class Screen: Instantiable {
					public init(cache: Cache) { self.cache = cache }
					@Instantiated let cache: Cache
				}
				@Instantiable
				public actor Cache: Instantiable {
					public init(serviceBuilder: Instantiator<Service>) { self.serviceBuilder = serviceBuilder }
					@Received let serviceBuilder: Instantiator<Service>
				}
				@Instantiable
				public final class Home: Instantiable {
					public init(ledger: \(value.parameterType), serviceBuilder: Instantiator<Service>, screenBuilder: Instantiator<Screen>) { self.ledger = ledger; self.serviceBuilder = serviceBuilder; self.screenBuilder = screenBuilder }
					@Instantiated let ledger: \(value.type)
					@Instantiated let serviceBuilder: Instantiator<Service>
					@Instantiated let screenBuilder: Instantiator<Screen>
				}
				@Instantiable(isRoot: true)
				public final class Main: Instantiable {
					public init(home: Home, ledger: \(value.parameterType), serviceBuilder: Instantiator<Service>, screenBuilder: Instantiator<Screen>) { self.home = home; self.ledger = ledger; self.serviceBuilder = serviceBuilder; self.screenBuilder = screenBuilder }
					@Instantiated let home: Home
					@Instantiated let ledger: \(value.type)
					@Instantiated let serviceBuilder: Instantiator<Service>
					@Instantiated let screenBuilder: Instantiator<Screen>
				}
				"""),
				app("a library that builds the value holds the builders of the loop", """
				// module: Core package: Shop
				\(value.declaration(isInstantiable: true))
				@Instantiable
				public final class Service: Instantiable {
					public init(screenBuilder: Instantiator<Screen>, clip: Clip) { self.screenBuilder = screenBuilder; self.clip = clip }
					@Received let screenBuilder: Instantiator<Screen>
					@Instantiated let clip: Clip
				}
				@Instantiable
				public final class Clip: Instantiable {
					public init(ledger: \(value.parameterType)) { self.ledger = ledger }
					@Received let ledger: \(value.type)
				}
				@Instantiable
				public final class Screen: Instantiable {
					public init(cache: Cache) { self.cache = cache }
					@Instantiated let cache: Cache
				}
				@Instantiable
				public actor Cache: Instantiable {
					public init(serviceBuilder: Instantiator<Service>) { self.serviceBuilder = serviceBuilder }
					@Received let serviceBuilder: Instantiator<Service>
				}
				@Instantiable(generateDependencyTree: true)
				public final class Home: Instantiable {
					public init(ledger: \(value.parameterType), serviceBuilder: Instantiator<Service>, screenBuilder: Instantiator<Screen>) { self.ledger = ledger; self.serviceBuilder = serviceBuilder; self.screenBuilder = screenBuilder }
					@Instantiated let ledger: \(value.type)
					@Instantiated let serviceBuilder: Instantiator<Service>
					@Instantiated let screenBuilder: Instantiator<Screen>
				}
				// module: App package: Shop
				import Core
				@Instantiable(isRoot: true)
				public final class Main: Instantiable {
					public init(home: Home) { self.home = home }
					@Instantiated let home: Home
				}
				"""),
			]
		case .closure: [LibraryOwnTreeApp]()
		}
		return [
			app("a library forwards the value, and what the app puts in the actor’s place reads it", """
			// module: Core package: Shop
			public protocol Badge\(value.badgeConformance) {}
			@Instantiable(generateDependencyTree: true)
			public actor Sheet: Instantiable {
				public init(badge: any Badge) { self.badge = badge }
				@Instantiated(fulfilledByType: "Pin") let badge: any Badge
			}
			// module: Home package: Shop
			import Core
			\(value.declaration(isInstantiable: false))
			@Instantiable(generateDependencyTree: true)
			public final class Page: Instantiable {
				public init(ledger: \(value.parameterType), sheetBuilder: Instantiator<Sheet>) { self.ledger = ledger; self.sheetBuilder = sheetBuilder }
				@Forwarded let ledger: \(value.type)
				@Instantiated let sheetBuilder: Instantiator<Sheet>
			}
			// module: App package: Shop
			import Core
			import Home
			@Instantiable
			public final class Pin: Instantiable, Badge\(value.pinConformance) {
				public init(ledger: \(value.parameterType)) { self.ledger = ledger }
				@Received let ledger: \(value.type)
			}
			@Instantiable(isRoot: true)
			public final class Main: Instantiable {
				public init(page: Instantiator<Page>) { self.page = page }
				@Instantiated let page: Instantiator<Page>
			}
			"""),
			app("a library forwards the value and holds the actor lazily", """
			// module: Core package: Shop
			public protocol Badge\(value.badgeConformance) {}
			@Instantiable(generateDependencyTree: true)
			public actor Sheet: Instantiable {
				public init(badge: any Badge) { self.badge = badge }
				@Instantiated(fulfilledByType: "Pin") let badge: any Badge
			}
			// module: Home package: Shop
			import Core
			\(value.declaration(isInstantiable: false))
			@Instantiable(generateDependencyTree: true)
			public final class Page: Instantiable {
				public init(ledger: \(value.parameterType), sheet: LazilyInstantiated<Sheet>) { self.ledger = ledger; self.sheet = sheet }
				@Forwarded let ledger: \(value.type)
				@Instantiated let sheet: LazilyInstantiated<Sheet>
			}
			// module: App package: Shop
			import Core
			import Home
			@Instantiable
			public final class Pin: Instantiable, Badge\(value.pinConformance) {
				public init(ledger: \(value.parameterType)) { self.ledger = ledger }
				@Received let ledger: \(value.type)
			}
			@Instantiable(isRoot: true)
			public final class Main: Instantiable {
				public init(page: Instantiator<Page>) { self.page = page }
				@Instantiated let page: Instantiator<Page>
			}
			"""),
			app("a library forwards the value, with public mocks", """
			// module: Core package: Shop
			public protocol Badge\(value.badgeConformance) {}
			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public actor Sheet: Instantiable {
				public init(badge: any Badge) { self.badge = badge }
				@Instantiated(fulfilledByType: "Pin") let badge: any Badge
			}
			// module: Home package: Shop
			import Core
			\(value.declaration(isInstantiable: false))
			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Page: Instantiable {
				public init(ledger: \(value.parameterType), sheetBuilder: Instantiator<Sheet>) { self.ledger = ledger; self.sheetBuilder = sheetBuilder }
				@Forwarded let ledger: \(value.type)
				@Instantiated let sheetBuilder: Instantiator<Sheet>
			}
			// module: App package: Shop
			import Core
			import Home
			@Instantiable
			public final class Pin: Instantiable, Badge\(value.pinConformance) {
				public init(ledger: \(value.parameterType)) { self.ledger = ledger }
				@Received let ledger: \(value.type)
			}
			@Instantiable(isRoot: true)
			public final class Main: Instantiable {
				public init(page: Instantiator<Page>) { self.page = page }
				@Instantiated let page: Instantiator<Page>
			}
			"""),
			app("a library forwards the value and holds the actor itself", """
			// module: Core package: Shop
			public protocol Badge\(value.badgeConformance) {}
			@Instantiable(generateDependencyTree: true)
			public actor Sheet: Instantiable {
				public init(badge: any Badge) { self.badge = badge }
				@Instantiated(fulfilledByType: "Pin") let badge: any Badge
			}
			// module: Home package: Shop
			import Core
			\(value.declaration(isInstantiable: false))
			@Instantiable(generateDependencyTree: true)
			public final class Page: Instantiable {
				public init(ledger: \(value.parameterType), sheet: Sheet) { self.ledger = ledger; self.sheet = sheet }
				@Forwarded let ledger: \(value.type)
				@Instantiated let sheet: Sheet
			}
			// module: App package: Shop
			import Core
			import Home
			@Instantiable
			public final class Pin: Instantiable, Badge\(value.pinConformance) {
				public init(ledger: \(value.parameterType)) { self.ledger = ledger }
				@Received let ledger: \(value.type)
			}
			@Instantiable(isRoot: true)
			public final class Main: Instantiable {
				public init(page: Instantiator<Page>) { self.page = page }
				@Instantiated let page: Instantiator<Page>
			}
			"""),
			app("the actor reads the value itself and builds itself again", """
			// module: Core package: Shop
			public protocol Badge\(value.badgeConformance) {}
			\(value.declaration(isInstantiable: false))
			@Instantiable
			public actor Sheet: Instantiable {
				public init(ledger: \(value.parameterType), againBuilder: Instantiator<Sheet>) { self.ledger = ledger; self.againBuilder = againBuilder }
				@Received let ledger: \(value.type)
				@Instantiated let againBuilder: Instantiator<Sheet>
			}
			@Instantiable(generateDependencyTree: true)
			public final class Page: Instantiable {
				public init(ledger: \(value.parameterType), sheetBuilder: Instantiator<Sheet>) { self.ledger = ledger; self.sheetBuilder = sheetBuilder }
				@Forwarded let ledger: \(value.type)
				@Instantiated let sheetBuilder: Instantiator<Sheet>
			}
			// module: App package: Shop
			import Core
			@Instantiable(isRoot: true)
			public final class Main: Instantiable {
				public init(page: Instantiator<Page>) { self.page = page }
				@Instantiated let page: Instantiator<Page>
			}
			"""),
			app("a class the actor builds reads the value, and the actor opens the page again", """
			// module: Core package: Shop
			public protocol Badge\(value.badgeConformance) {}
			\(value.declaration(isInstantiable: false))
			@Instantiable
			public actor Sheet: Instantiable {
				public init(clip: Clip, pageBuilder: Instantiator<Page>) { self.clip = clip; self.pageBuilder = pageBuilder }
				@Instantiated let clip: Clip
				@Instantiated let pageBuilder: Instantiator<Page>
			}
			@Instantiable(generateDependencyTree: true)
			public final class Page: Instantiable {
				public init(ledger: \(value.parameterType), sheetBuilder: Instantiator<Sheet>) { self.ledger = ledger; self.sheetBuilder = sheetBuilder }
				@Forwarded let ledger: \(value.type)
				@Instantiated let sheetBuilder: Instantiator<Sheet>
			}
			@Instantiable
			public final class Clip: Instantiable {
				public init(ledger: \(value.parameterType)) { self.ledger = ledger }
				@Received let ledger: \(value.type)
			}
			// module: App package: Shop
			import Core
			@Instantiable(isRoot: true)
			public final class Main: Instantiable {
				public init(page: Instantiator<Page>) { self.page = page }
				@Instantiated let page: Instantiator<Page>
			}
			"""),
			app("a `@Sendable` function builds the actor", """
			// module: App package: Shop
			public protocol Badge\(value.badgeConformance) {}
			\(value.declaration(isInstantiable: false))
			@Instantiable
			public actor Sheet: Instantiable {
				public init(badge: any Badge) { self.badge = badge }
				@Instantiated(fulfilledByType: "Pin") let badge: any Badge
			}
			@Instantiable
			public final class Page: Instantiable {
				public init(ledger: \(value.parameterType), sheetBuilder: SendableInstantiator<Sheet>) { self.ledger = ledger; self.sheetBuilder = sheetBuilder }
				@Forwarded let ledger: \(value.type)
				@Instantiated let sheetBuilder: SendableInstantiator<Sheet>
			}
			@Instantiable
			public final class Pin: Instantiable, Badge\(value.pinConformance) {
				public init(ledger: \(value.parameterType)) { self.ledger = ledger }
				@Received let ledger: \(value.type)
			}
			@Instantiable(isRoot: true)
			public final class Main: Instantiable {
				public init(page: Instantiator<Page>) { self.page = page }
				@Instantiated let page: Instantiator<Page>
			}
			"""),
			app("a `@Sendable` function builds the actor, in a mock too", """
			// module: App package: Shop
			public protocol Badge\(value.badgeConformance) {}
			\(value.declaration(isInstantiable: false))
			@Instantiable(generateMock: true)
			public actor Sheet: Instantiable {
				public init(ledger: \(value.parameterType)) { self.ledger = ledger }
				@Received let ledger: \(value.type)
			}
			@Instantiable(generateMock: true)
			public final class Page: Instantiable {
				public init(ledger: \(value.parameterType), sheetBuilder: SendableInstantiator<Sheet>) { self.ledger = ledger; self.sheetBuilder = sheetBuilder }
				@Forwarded let ledger: \(value.type)
				@Instantiated let sheetBuilder: SendableInstantiator<Sheet>
			}
			@Instantiable(isRoot: true)
			public final class Main: Instantiable {
				public init(page: Instantiator<Page>) { self.page = page }
				@Instantiated let page: Instantiator<Page>
			}
			"""),
			app("two types that are forwarded the value hold the builders of one loop, and an actor in the loop takes one", """
			// module: App package: Shop
			\(value.declaration(isInstantiable: false))
			@Instantiable
			public final class Service: Instantiable {
				public init(screenBuilder: Instantiator<Screen>, ledger: \(value.parameterType)) { self.screenBuilder = screenBuilder; self.ledger = ledger }
				@Received let screenBuilder: Instantiator<Screen>
				@Received let ledger: \(value.type)
			}
			@Instantiable
			public final class Screen: Instantiable {
				public init(cache: Cache) { self.cache = cache }
				@Instantiated let cache: Cache
			}
			@Instantiable
			public actor Cache: Instantiable {
				public init(serviceBuilder: Instantiator<Service>) { self.serviceBuilder = serviceBuilder }
				@Received let serviceBuilder: Instantiator<Service>
			}
			@Instantiable
			public final class Attic: Instantiable {
				public init(ledger: \(value.parameterType), serviceBuilder: Instantiator<Service>, screenBuilder: Instantiator<Screen>) { self.ledger = ledger; self.serviceBuilder = serviceBuilder; self.screenBuilder = screenBuilder }
				@Forwarded let ledger: \(value.type)
				@Instantiated let serviceBuilder: Instantiator<Service>
				@Instantiated let screenBuilder: Instantiator<Screen>
			}
			@Instantiable
			public final class Home: Instantiable {
				public init(ledger: \(value.parameterType), serviceBuilder: Instantiator<Service>, screenBuilder: Instantiator<Screen>) { self.ledger = ledger; self.serviceBuilder = serviceBuilder; self.screenBuilder = screenBuilder }
				@Forwarded let ledger: \(value.type)
				@Instantiated let serviceBuilder: Instantiator<Service>
				@Instantiated let screenBuilder: Instantiator<Screen>
			}
			@Instantiable(isRoot: true)
			public final class Main: Instantiable {
				public init(homeBuilder: Instantiator<Home>, atticBuilder: Instantiator<Attic>) { self.homeBuilder = homeBuilder; self.atticBuilder = atticBuilder }
				@Instantiated let homeBuilder: Instantiator<Home>
				@Instantiated let atticBuilder: Instantiator<Attic>
			}
			"""),
			app("a library that is forwarded the value holds the builders of the loop", """
			// module: Core package: Shop
			\(value.declaration(isInstantiable: false))
			@Instantiable
			public final class Service: Instantiable {
				public init(screenBuilder: Instantiator<Screen>, ledger: \(value.parameterType)) { self.screenBuilder = screenBuilder; self.ledger = ledger }
				@Received let screenBuilder: Instantiator<Screen>
				@Received let ledger: \(value.type)
			}
			@Instantiable
			public final class Screen: Instantiable {
				public init(cache: Cache) { self.cache = cache }
				@Instantiated let cache: Cache
			}
			@Instantiable
			public actor Cache: Instantiable {
				public init(serviceBuilder: Instantiator<Service>) { self.serviceBuilder = serviceBuilder }
				@Received let serviceBuilder: Instantiator<Service>
			}
			@Instantiable(generateDependencyTree: true)
			public final class Home: Instantiable {
				public init(ledger: \(value.parameterType), serviceBuilder: Instantiator<Service>, screenBuilder: Instantiator<Screen>) { self.ledger = ledger; self.serviceBuilder = serviceBuilder; self.screenBuilder = screenBuilder }
				@Forwarded let ledger: \(value.type)
				@Instantiated let serviceBuilder: Instantiator<Service>
				@Instantiated let screenBuilder: Instantiator<Screen>
			}
			// module: App package: Shop
			import Core
			@Instantiable(isRoot: true)
			public final class Main: Instantiable {
				public init(homeBuilder: Instantiator<Home>) { self.homeBuilder = homeBuilder }
				@Instantiated let homeBuilder: Instantiator<Home>
			}
			"""),
		] + appsThatBuildTheValue
	}
}
