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

/// Loops that call one library type in several places, each inside what the app builds in another call’s place: the inner
/// call passes the outer call’s fills on by name, and what a place builds still reads the values of its own round. Each app
/// is judged by its first three rounds, each opened with values of its own, against the same types in one module.
struct SafeDIToolLaterRoundPassedOnFillTests: ~Copyable {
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

	@Test(
		arguments: [
			LoopValues(nameType: "String", labelsPlaceReads: ["name"]),
			LoopValues(nameType: "any Named", labelsPlaceReads: ["name"]),
			LoopValues(nameType: "String?", labelsPlaceReads: ["name"]),
			LoopValues(nameType: "String", forwardsCount: true, labelsPlaceReads: ["name"]),
			LoopValues(nameType: "any Named", forwardsCount: true, labelsPlaceReads: ["name"]),
			LoopValues(nameType: "String?", forwardsCount: true, labelsPlaceReads: ["name"]),
			LoopValues(nameType: "String?", forwardsCount: true, labelsPlaceReads: ["count"]),
			LoopValues(nameType: "String?", forwardsCount: true, labelsPlaceReads: ["name", "count"]),
		],
		[false, true],
	)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlaceTheValuesOfItsRound_whenCallInsideFillPassesTheFillOn(values: LoopValues, reversed: Bool) async throws {
		// `Screen` and `Editor`, both built for places of `Badge`’s loop, call `Badge` again.
		let badges = ["first.badge", "first.badge.screen.badge", "second.badge", "second.badge.screen.badge", "third.badge", "third.badge.screen.badge"]
		try await expectSameValuesAsOneModule(
			LibraryOwnTreeApp(
				name: values.testDescription,
				text: Self.appWhosePlaceIsFilledAbove(values),
				openAsWrittenUntil: nil,
				openReversedUntil: nil,
				rejection: nil,
				reversedRejection: nil,
				openedValues: """
				{
					let first = Root().cacheBuilder.instantiate(\(values.arguments(ofRound: 1)))
					let second = first.badge.gateBuilder.instantiate().cacheBuilder.instantiate(\(values.arguments(ofRound: 2)))
					let third = second.badge.screen.badge.gateBuilder.instantiate().cacheBuilder.instantiate(\(values.arguments(ofRound: 3)))
					return [\(badges.map { "\($0).tag as Any" }.joined(separator: ", "))] as [Any]
				}()
				""",
			),
			reversed: reversed,
		)
	}

	@Test(
		arguments: [
			MiddleLibrary(forwardedLabels: ["name"], hasSecondPlace: false),
			MiddleLibrary(forwardedLabels: ["name", "note"], hasSecondPlace: true),
			// More values than a call takes one by one, so a struct carries them.
			MiddleLibrary(forwardedLabels: ["name"] + (1...8).map { "note\($0)" }, hasSecondPlace: false),
		],
		[false, true],
	)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlaceTheValuesOfItsRound_whenPassedOnFillBuildsAnotherModulesLibraryType(library: MiddleLibrary, reversed: Bool) async throws {
		// `Cache`, which `Gate` builds in the loop, is a library type of `Mid`, and its own place is filled above.
		let caches = zip(["first", "second", "second.screen.badge"], 1...).map { badge, round in
			"(\(badge).gateBuilder.instantiate().cacheBuilder.instantiate(\(library.arguments(ofRound: round))) as! Cache)"
		}
		try await expectSameValuesAsOneModule(
			LibraryOwnTreeApp(
				name: library.testDescription,
				text: Self.appWithMiddleLibrary(library),
				openAsWrittenUntil: nil,
				openReversedUntil: nil,
				rejection: nil,
				reversedRejection: nil,
				openedValues: """
				{
					let first = Root().shell.badgeBuilder.instantiate()
					let second = first.screen.badge
					return [\(caches.joined(separator: ", "))] as [Any]
				}()
				""",
			),
			reversed: reversed,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	/// `Badge`’s place `tag` is filled by the app above `App`, whose `Screen`, `Editor` and `Cache` call `Badge` again.
	private static func appWhosePlaceIsFilledAbove(_ values: LoopValues) -> String {
		"""
		// module: Base package: shop

		public protocol Named: Sendable {}

		public struct Name: Named {
		    public init(_ text: String) {
		        self.text = text
		    }

		    public let text: String
		}

		public protocol Screening: Sendable {
		    var badge: Badge { get }
		}

		public protocol Caching: Sendable, AnyObject {
		    var badge: Badge { get }
		}

		public protocol Tag: Sendable {}

		@Instantiable(generateDependencyTree: true)
		public final class Badge: Instantiable {
		    public init(gateBuilder: Instantiator<Gate>, screen: any Screening, tag: (any Tag)?) {
		        self.gateBuilder = gateBuilder
		        self.screen = screen
		        self.tag = tag
		    }

		    @Instantiated public let gateBuilder: Instantiator<Gate>
		    @Instantiated public let screen: any Screening
		    @Instantiated(onlyIfAvailable: true) public let tag: (any Tag)?
		}

		@Instantiable(generateDependencyTree: true)
		public final class Gate: Instantiable {
		    public init(cacheBuilder: ErasedInstantiator<\(values.forwardedType), any Caching>) {
		        self.cacheBuilder = cacheBuilder
		    }

		    @Instantiated(fulfilledByType: "Cache") public let cacheBuilder: ErasedInstantiator<\(values.forwardedType), any Caching>
		}

		// module: App package: shop
		import Base

		@Instantiable(fulfillingAdditionalTypes: [Screening.self])
		public final class Screen: Screening, Instantiable {
		    public init(screenBadgeBuilder: SendableInstantiator<Badge>) {
		        self.screenBadgeBuilder = screenBadgeBuilder
		    }

		    @Instantiated public let screenBadgeBuilder: SendableInstantiator<Badge>

		    public var badge: Badge {
		        screenBadgeBuilder.instantiate()
		    }
		}

		@Instantiable
		public final class Editor: Instantiable, Sendable {
		    public init(editorBadgeBuilder: SendableInstantiator<Badge>) {
		        self.editorBadgeBuilder = editorBadgeBuilder
		    }

		    @Instantiated public let editorBadgeBuilder: SendableInstantiator<Badge>
		}

		@Instantiable(generateDependencyTree: true)
		public final class Cache: Caching, Instantiable {
		    public init(editorBuilder: SendableInstantiator<Editor>, \(values.parameters(of: values.labels))) {
		        self.editorBuilder = editorBuilder
		\(values.assignments(of: values.labels))
		    }

		    @Instantiated public let editorBuilder: SendableInstantiator<Editor>
		\(values.properties(of: values.labels, macro: "@Forwarded"))

		    public var badge: Badge {
		        editorBuilder.instantiate().editorBadgeBuilder.instantiate()
		    }
		}

		// module: Top package: shop
		import App
		import Base

		@Instantiable(fulfillingAdditionalTypes: [Tag.self])
		public final class Flag: Tag, Instantiable {
		    public init(\(values.parameters(of: values.labelsPlaceReads))) {
		\(values.assignments(of: values.labelsPlaceReads))
		    }

		\(values.properties(of: values.labelsPlaceReads, macro: "@Received"))
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(cacheBuilder: Instantiator<Cache>) {
		        self.cacheBuilder = cacheBuilder
		    }

		    @Instantiated public let cacheBuilder: Instantiator<Cache>
		}
		"""
	}

	/// `Cache`, a library type of `Mid` that `Gate`’s place builds, has places of its own.
	private static func appWithMiddleLibrary(_ library: MiddleLibrary) -> String {
		"""
		// module: Base package: shop

		public protocol Screening: Sendable {
		    var badge: Badge { get }
		}

		public protocol Caching: Sendable, AnyObject {}

		public protocol Tag: Sendable {}

		public protocol Extra: Sendable {}

		@Instantiable(generateDependencyTree: true)
		public final class Badge: Instantiable {
		    public init(gateBuilder: Instantiator<Gate>, screen: any Screening) {
		        self.gateBuilder = gateBuilder
		        self.screen = screen
		    }

		    @Instantiated public let gateBuilder: Instantiator<Gate>
		    @Instantiated public let screen: any Screening
		}

		@Instantiable(generateDependencyTree: true)
		public final class Gate: Instantiable {
		    public init(cacheBuilder: ErasedInstantiator<\(library.forwardedType), any Caching>) {
		        self.cacheBuilder = cacheBuilder
		    }

		    @Instantiated(fulfilledByType: "Cache") public let cacheBuilder: ErasedInstantiator<\(library.forwardedType), any Caching>
		}

		// module: Mid package: shop
		import Base

		@Instantiable(generateDependencyTree: true)
		public final class Cache: Caching, Instantiable {
		    public init(tag: (any Tag)?, \(library.hasSecondPlace ? "extra: any Extra, " : "")\(library.forwardedLabels.map { "\($0): String?" }.joined(separator: ", "))) {
		        self.tag = tag
		\(((library.hasSecondPlace ? ["extra"] : []) + library.forwardedLabels).map { "        self.\($0) = \($0)" }.joined(separator: "\n"))
		    }

		    @Instantiated(onlyIfAvailable: true) public let tag: (any Tag)?
		\(((library.hasSecondPlace ? ["    @Instantiated public let extra: any Extra"] : []) + library.forwardedLabels.map { "    @Forwarded public let \($0): String?" }).joined(separator: "\n"))
		}

		// module: App package: shop
		import Base
		import Mid

		@Instantiable(fulfillingAdditionalTypes: [Screening.self])
		public final class Screen: Screening, Instantiable {
		    public init(screenBadgeBuilder: SendableInstantiator<Badge>) {
		        self.screenBadgeBuilder = screenBadgeBuilder
		    }

		    @Instantiated public let screenBadgeBuilder: SendableInstantiator<Badge>

		    public var badge: Badge {
		        screenBadgeBuilder.instantiate()
		    }
		}

		\(!library.hasSecondPlace ? "" : """
		@Instantiable(fulfillingAdditionalTypes: [Extra.self])
		public final class Extras: Extra, Instantiable {
		    public init(tag: (any Tag)?) {
		        self.tag = tag
		    }

		    @Instantiated(onlyIfAvailable: true) public let tag: (any Tag)?
		}

		""")
		@Instantiable(generateDependencyTree: true)
		public final class Shell: Instantiable {
		    public init(badgeBuilder: SendableInstantiator<Badge>) {
		        self.badgeBuilder = badgeBuilder
		    }

		    @Instantiated public let badgeBuilder: SendableInstantiator<Badge>
		}

		// module: Top package: shop
		import App
		import Base
		import Mid

		@Instantiable(fulfillingAdditionalTypes: [Tag.self])
		public final class Flag: Tag, Instantiable {
		    public init(name: String?) {
		        self.name = name
		    }

		    @Received public let name: String?
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(shell: Shell) {
		        self.shell = shell
		    }

		    @Instantiated public let shell: Shell
		}
		"""
	}

	/// What `Cache` is forwarded in each round, and which of it the place `tag` reads.
	struct LoopValues: CustomTestStringConvertible {
		let nameType: String
		var forwardsCount = false
		let labelsPlaceReads: [String]

		var testDescription: String {
			"\(nameType)\(forwardsCount ? " and a count" : ""), place reads \(labelsPlaceReads.joined(separator: " and "))"
		}

		var labels: [String] {
			forwardsCount ? ["count", "name"] : ["name"]
		}

		var forwardedType: String {
			forwardsCount ? "(count: Int, name: \(nameType))" : nameType
		}

		func arguments(ofRound round: Int) -> String {
			let name = nameType == "any Named" ? "Name(\"\(round)\")" : "\"\(round)\""
			return forwardsCount ? "(count: \(round), name: \(name))" : name
		}

		func parameters(of labels: [String]) -> String {
			labels.map { "\($0): \(type(of: $0))" }.joined(separator: ", ")
		}

		func assignments(of labels: [String]) -> String {
			labels.map { "        self.\($0) = \($0)" }.joined(separator: "\n")
		}

		func properties(of labels: [String], macro: String) -> String {
			labels.map { "    \(macro) public let \($0): \(type(of: $0))" }.joined(separator: "\n")
		}

		private func type(of label: String) -> String {
			label == "count" ? "Int" : nameType
		}
	}

	/// What `Cache` of the module `Mid` is forwarded, and whether it has a second place, which `App` fills with a type whose
	/// own place is filled above.
	struct MiddleLibrary: CustomTestStringConvertible {
		let forwardedLabels: [String]
		let hasSecondPlace: Bool

		var testDescription: String {
			"\(forwardedLabels.count) forwarded\(hasSecondPlace ? ", a second place" : "")"
		}

		var forwardedType: String {
			forwardedLabels.count == 1 ? "String?" : "(\(forwardedLabels.map { "\($0): String?" }.joined(separator: ", ")))"
		}

		func arguments(ofRound round: Int) -> String {
			forwardedLabels.count == 1 ? "\"\(round)\"" : "(\(forwardedLabels.map { "\($0): \"\($0) \(round)\"" }.joined(separator: ", ")))"
		}
	}
}
