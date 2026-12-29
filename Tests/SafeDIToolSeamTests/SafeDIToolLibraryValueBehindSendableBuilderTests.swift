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
@testable import SafeDIToolTestSupport

/// A library’s loop through a second library, whose type makes a badge on the way back round: `Shelf` opens `Row`, `Service`
/// fills `Row`’s place and leads back to `Shelf` through `Relay`, and `Relay` makes the badge before it builds `Shelf`. The
/// app’s `Label` fills the place that `Service` leaves open and reads the badge only if available.
///
/// A `Sendable` builder takes no value. So a badge made in an earlier round doesn’t get past one between `Row`’s place and
/// `Label`, whatever the property order.
struct SafeDIToolLibraryValueBehindSendableBuilderTests: ~Copyable {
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

	@Test(arguments: [SendableStep.placeOfRow, .helperOfService, .placeOfHelper, .secondPlaceOfHelper], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsReenteringCall_whenSendableBuilderStandsBetweenTheFilledPlaceAndTheReader(step: SendableStep, reversed: Bool) async throws {
		let messages = try await messages(ofRunning: Self.app(sendable: step).modules(reversed: reversed))
		#expect(messages == [
			"error: `Label` receives `badge: Badge?`, which `Relay` declares between the builder for `Row`’s `service: \(step == .placeOfRow ? "SendableErasedInstantiator<(), any Serving>" : "any Serving")` (`service` of `\(step == .placeOfRow ? "service_ServingSendableBuilder" : "servingBuilder")`) and the call by which `Relay` instantiates `Shelf` again (`shelf`), but that call passes the builder on as module `Middle` fills it, which cannot hand it `Relay`’s values. \(reversed ? step.remedyWhereBadgeIsDeclaredLater : step.remedy)",
			"note: `Relay` declares `badge: Badge` here.",
		])
	}

	/// `Label` reads the badge of its own round where every builder between is plain, and where the `Sendable` one stands above
	/// `Row`’s place: the library’s own types hand their levels on. With `Relay`’s properties in reverse the badge doesn’t exist
	/// yet where `Relay` builds `Shelf`, and the app is refused for that.
	@Test(arguments: [SendableStep.none, .rowOfShelf])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheReaderTheBadgeOfItsRound_whenNoSendableBuilderStandsBetweenTheFilledPlaceAndTheReader(step: SendableStep) async throws {
		let app = Self.app(sendable: step)
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: false), oneModule: app.oneModule(reversed: false), probe: app.probe, filesToDelete: &filesToDelete)
	}

	/// The first way out that the error advises, where the `Sendable` builder stands beneath `Row`’s place: `Shelf` receives the
	/// badge. It reaches that builder, and a second error says what the builder can be handed.
	@Test(arguments: [SendableStep.helperOfService, .placeOfHelper, .secondPlaceOfHelper], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsOutsideSendableFunction_whenShelfReceivesTheBadgeThatSendableBuilderCannotTake(step: SendableStep, reversed: Bool) async throws {
		let messages = try await messages(ofRunning: Self.app(sendable: step, shelfReceivesBadge: true).modules(reversed: reversed))
		let (function, place, remedy) = switch step {
		case .none, .rowOfShelf, .placeOfRow, .helperOfService:
			("helper: SendableInstantiator<Helper>", "label: any Labeling` (`label` of `labelingSendableBuilder`)", "Declare `@Forwarded let badge: Badge?` on `Helper`, so that function binds it, or declare an @Instantiable type that fulfills `Labeling`")
		case .placeOfHelper:
			("label: SendableErasedInstantiator<(), any Labeling>", "label: SendableErasedInstantiator<(), any Labeling>` (`label` of `label_LabelingSendableBuilder`)", "Declare an @Instantiable type that fulfills `Label`")
		case .secondPlaceOfHelper:
			("labelBuilder: SendableErasedInstantiator<(), any Labeling>", "labelBuilder: SendableErasedInstantiator<(), any Labeling>` (`labelBuilder` of `label_LabelingSendableBuilder`)", "Declare an @Instantiable type that fulfills `Label`")
		}
		#expect(messages == [
			"error: `Label` receives `badge: Badge?`, which `Shelf` declares outside the `@Sendable` function that builds `\(function)`, and SafeDI hands the builder for `Helper`’s `\(place) only what that function binds. \(remedy) in module `Middle` or a module it lists among its SafeDI dependencies.",
			"note: `Shelf` declares `badge: Badge?` here.",
		])
	}

	/// What the error advises: the library declares the types that fill its places.
	@Test(arguments: [SendableStep.placeOfRow, .helperOfService, .placeOfHelper, .secondPlaceOfHelper], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheReaderTheBadgeOfItsRound_whenTheLibraryFillsItsPlacesItself(step: SendableStep, reversed: Bool) async throws {
		let app = Self.app(sendable: step, libraryFillsItsPlaces: true)
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &filesToDelete)
	}

	/// Which builder of the way from `Shelf` to `Label` is `Sendable`. With `secondPlaceOfHelper`, `Helper` has the plain place
	/// too, whose `Label` alone is handed the badge.
	enum SendableStep {
		case none
		case rowOfShelf
		case placeOfRow
		case helperOfService
		case placeOfHelper
		case secondPlaceOfHelper

		/// What the error advises. The builder of `Row`’s place takes no value where it is `Sendable` itself. Where it’s plain, a
		/// badge that `Shelf` receives reaches the `Sendable` builder beneath it, where a second error says what that one takes.
		var remedy: String {
			switch self {
			case .placeOfRow:
				"SafeDI hands the builder for `Row`’s `service: SendableErasedInstantiator<(), any Serving>` (`service` of `service_ServingSendableBuilder`) only what a `@Sendable` function binds, so no value `Shelf` receives reaches it: declare an @Instantiable type that fulfills `Service` in module `Library` or a module it lists among its SafeDI dependencies."
			case .none, .rowOfShelf, .helperOfService, .placeOfHelper, .secondPlaceOfHelper:
				"Declare `@Received(onlyIfAvailable: true) let badge: Badge?` on `Shelf`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Serving` in module `Library` or a module it lists among its SafeDI dependencies."
			}
		}

		/// The same where `Relay` declares its badge after the `Shelf` it builds. A call hands on only what its type built before.
		var remedyWhereBadgeIsDeclaredLater: String {
			switch self {
			case .placeOfRow:
				remedy
			case .none, .rowOfShelf, .helperOfService, .placeOfHelper, .secondPlaceOfHelper:
				"Declare `badge` before `shelf` in `Relay`, so that call hands it to the builder; declare `@Received(onlyIfAvailable: true) let badge: Badge?` on `Shelf`, so SafeDI hands it to the builder; or declare an @Instantiable type that fulfills `Serving` in module `Library` or a module it lists among its SafeDI dependencies."
			}
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The messages `generate` fails with for `modules`, each without the place it points at, or none where it succeeds.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func messages(ofRunning modules: [ModuleFixture]) async throws -> [String] {
		do {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			return []
		} catch let error as SafeDIToolMultiModuleTestError {
			return "\(error.underlyingError)".split(separator: "\n").map { line in
				["error: ", "note: "].lazy.compactMap { line.range(of: $0) }.first.map { String(line[$0.lowerBound...]) } ?? String(line)
			}
		}
	}

	private static func app(sendable step: SendableStep, libraryFillsItsPlaces: Bool = false, shelfReceivesBadge: Bool = false) -> LibraryOwnTreeApp {
		let typeOfRow = step == .rowOfShelf ? "SendableInstantiator<Row>" : "Row"
		let typeOfService = step == .placeOfRow ? "SendableErasedInstantiator<(), any Serving>" : "any Serving"
		let typeOfHelper = step == .helperOfService ? "SendableInstantiator<Helper>" : "Helper"
		let typeOfLabel = step == .placeOfHelper ? "SendableErasedInstantiator<(), any Labeling>" : "any Labeling"
		let typesOfMiddle = """
		@Instantiable
		public final class Helper: Instantiable, @unchecked Sendable {
			public init(label: \(typeOfLabel)\(step == .secondPlaceOfHelper ? ", labelBuilder: SendableErasedInstantiator<(), any Labeling>" : "")) { self.label = label\(step == .secondPlaceOfHelper ? "; self.labelBuilder = labelBuilder" : "") }
			@Instantiated\(step == .placeOfHelper ? "(fulfilledByType: \"Label\")" : "") public let label: \(typeOfLabel)
			\(step == .secondPlaceOfHelper ? "@Instantiated(fulfilledByType: \"Label\") public let labelBuilder: SendableErasedInstantiator<(), any Labeling>" : "")
		}
		@Instantiable
		public final class Relay: Instantiable, @unchecked Sendable {
			public init(badge: Badge, shelf: Shelf) { self.badge = badge; self.shelf = shelf }
			@Instantiated public let badge: Badge
			@Instantiated public let shelf: Shelf
		}
		@Instantiable(fulfillingAdditionalTypes: [(any Serving).self])
		public final class Service: Serving, Instantiable, @unchecked Sendable {
			public init(helper: \(typeOfHelper), relayBuilder: Instantiator<Relay>) { self.helper = helper; self.relayBuilder = relayBuilder }
			@Instantiated public let helper: \(typeOfHelper)
			@Instantiated public let relayBuilder: Instantiator<Relay>
		}
		"""
		let label = """
		@Instantiable(fulfillingAdditionalTypes: [(any Labeling).self])
		public final class Label: Labeling, Instantiable, @unchecked Sendable {
			public init(badge: Badge?) { self.badge = badge }
			@Received(onlyIfAvailable: true) public let badge: Badge?
		}
		"""
		return LibraryOwnTreeApp(
			name: "badge-behind-\(step)\(libraryFillsItsPlaces ? "-filled-by-library" : "")",
			text: """
			// module: Library package: Shop
			public protocol Serving: AnyObject, Sendable {}
			public protocol Labeling: AnyObject, Sendable {}
			@Instantiable
			public final class Badge: Instantiable, @unchecked Sendable {
				public init() {}
			}
			@Instantiable
			public final class Row: Instantiable, @unchecked Sendable {
				public init(service: \(typeOfService)) { self.service = service }
				@Instantiated\(step == .placeOfRow ? "(fulfilledByType: \"Service\")" : "") public let service: \(typeOfService)
			}
			@Instantiable(generateDependencyTree: true)
			public final class Shelf: Instantiable, @unchecked Sendable {
				public init(\(shelfReceivesBadge ? "badge: Badge?, " : "")row: \(typeOfRow)) { \(shelfReceivesBadge ? "self.badge = badge; " : "")self.row = row }
				\(shelfReceivesBadge ? "@Received(onlyIfAvailable: true) public let badge: Badge?" : "")
				@Instantiated public let row: \(typeOfRow)
			}
			\(libraryFillsItsPlaces ? "\(typesOfMiddle)\n\(label)" : "")
			// module: Middle package: Shop
			import Library
			\(libraryFillsItsPlaces ? "" : typesOfMiddle)
			@Instantiable(generateDependencyTree: true)
			public final class Screen: Instantiable, @unchecked Sendable {
				public init(shelf: Shelf) { self.shelf = shelf }
				@Instantiated public let shelf: Shelf
			}
			// module: App package: Shop
			import Library
			import Middle
			\(libraryFillsItsPlaces ? "" : label)
			@Instantiable(isRoot: true)
			public final class Root: Instantiable, @unchecked Sendable {
				public init(screen: Screen) { self.screen = screen }
				@Instantiated public let screen: Screen
			}
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		)
	}
}
