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

/// A library type’s place carries the label of a value that a library type it opens is forwarded. SafeDI starts a library
/// type’s properties in an order that gives each place the siblings its implementation receives, so the forwarded value, which
/// only a call of the opened library type has, may not count as one that the type hands on itself.
struct SafeDIToolLibraryPlaceLabelledLikeForwardedValueTests: ~Copyable {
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

	@Test(arguments: TypeWithLabel.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlaceItsSiblings_whenOpenedLibraryTypeIsForwardedValueOfThePlacesLabel(type: TypeWithLabel, reversed: Bool) async throws {
		for isLoggerRequired in [false, true] {
			try await compareWithOneModule(Self.app(type: type, isLoggerRequired: isLoggerRequired), reversed: reversed, probe: Self.probe(type: type))
		}
	}

	/// `Panel`, which `House` opens, is forwarded nothing. `House` itself is, and `Street`, which opens it, has the place.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlaceItsSiblings_whenOpenedLibraryTypeForwardsThePlacesLabelAndOpensAnotherLibraryType(reversed: Bool) async throws {
		try await compareWithOneModule(Self.appWithForwardingLibraryTypeBetween, reversed: reversed, probe: """
		{
			let street = Root().street
			return [(street.token as! RealToken).logger === street.logger, street.houseBuilder.instantiate("token").panelBuilder.instantiate().plugBuilder.instantiate() is RealPlug]
		}()
		""")
	}

	/// `Room` is forwarded a `lamp`, and `Hall`, which it opens and which opens it again, has a place labelled `lamp`. What
	/// fills the place receives `Hall`’s builder for `Room`, so `Hall` builds that builder before the place.
	@Test(arguments: LampReader.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlaceTheBuilder_whenTypeThatOpensItsLoopIsForwardedValueOfThePlacesLabel(reader: LampReader, reversed: Bool) async throws {
		try await compareWithOneModule(Self.appWithLoopThatForwardsLabel(reader: reader), reversed: reversed, probe: """
		{
			let lamps = [PlainLamp(), PlainLamp(), PlainLamp()]
			let room = Home().room.instantiate(lamps[0])
			let hall = room.hall.instantiate()
			let roomOfHall = hall.room.instantiate(lamps[1])
			let lantern = hall.lamp as! Lantern
			let roomOfLantern = lantern.room.instantiate(lamps[2])
			let rooms = [room, roomOfHall, roomOfLantern]
			return rooms.map { room in lamps.firstIndex { $0 === room.lamp } } + rooms.map { room in lamps.firstIndex { $0 === room.lampOfReader } } + rooms.map { ($0.hall.instantiate().lamp as? Lantern) == nil ? nil : 0 }
		}()
		""")
	}

	/// How the tree of the forwarded type reads what the type is forwarded.
	enum LampReader: CaseIterable {
		case required
		case onlyIfAvailable
		case underAnotherName

		var declaration: String {
			switch self {
			case .required:
				"@Received public let lamp: any Lamp"
			case .onlyIfAvailable:
				"@Received(onlyIfAvailable: true) public let lamp: (any Lamp)?"
			case .underAnotherName:
				#"@Received(fulfilledByDependencyNamed: "lamp", ofType: (any Lamp).self) public let light: any Lamp"#
			}
		}

		/// The lamp that a `Cabin` was handed, read from `cabin`.
		var lampOfCabin: String {
			switch self {
			case .required, .onlyIfAvailable:
				"lamp"
			case .underAnotherName:
				"light"
			}
		}
	}

	/// Whose property is labelled `token`, as the value that `Panel` is forwarded.
	enum TypeWithLabel: CaseIterable {
		/// The place of `House`, a library type that the app’s root builds.
		case placeOfOutermostLibraryType
		/// The place of `House`, which another library type opens.
		case placeOfMiddleLibraryType
		/// A property of `House` that builds a type with the place.
		case propertyThatLeadsToPlace
	}

	// MARK: Private

	/// Whether `RealToken` was handed the `Logger` that `House` builds, and whether `Panel` opens what the app fills.
	private static func probe(type: TypeWithLabel) -> String {
		"""
		{
			let house = Root().\(type == .placeOfMiddleLibraryType ? "street.houseBuilder.instantiate()" : "house")
			let token = house.token\(type == .propertyThatLeadsToPlace ? ".badge" : "")
			let logger: Logger? = house.logger
			return [logger != nil, (token as! RealToken).logger === logger, house.panelBuilder.instantiate("token").plugBuilder.instantiate() is RealPlug]
		}()
		"""
	}

	private static func app(type: TypeWithLabel, isLoggerRequired: Bool) -> LibraryOwnTreeApp {
		let builder = isLoggerRequired ? "Instantiator<Panel>" : "SendableInstantiator<Panel>"
		let logger = isLoggerRequired ? "Logger" : "Logger?"
		let onlyIfAvailable = isLoggerRequired ? "" : "(onlyIfAvailable: true)"
		let token = type == .propertyThatLeadsToPlace ? "Holder" : "any TokenProviding"
		let opened = type == .placeOfMiddleLibraryType ? (label: "street", type: "Street") : (label: "house", type: "House")
		return LibraryOwnTreeApp(name: "place-labelled-like-forwarded-value", text: """
		// module: Core package: Shop
		public protocol Plug: AnyObject, Sendable {}
		@Instantiable(generateDependencyTree: true)
		public final class Panel: Instantiable, Sendable {
			public init(token: String, plugBuilder: SendableErasedInstantiator<(), any Plug>) { self.token = token; self.plugBuilder = plugBuilder }
			@Forwarded public let token: String
			@Instantiated(fulfilledByType: "RealPlug") public let plugBuilder: SendableErasedInstantiator<(), any Plug>
		}
		// module: Home package: Shop
		import Core
		public protocol TokenProviding: AnyObject {}
		@Instantiable
		public final class Logger: Instantiable {
			public init() {}
		}
		\(type == .propertyThatLeadsToPlace ? """
		@Instantiable
		public final class Holder: Instantiable {
			public init(badge: any TokenProviding) { self.badge = badge }
			@Instantiated(fulfilledByType: "RealToken") public let badge: any TokenProviding
		}
		""" : "")
		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable {
			public init(panelBuilder: \(builder), token: \(token), logger: \(logger)) { self.panelBuilder = panelBuilder; self.token = token; self.logger = logger }
			@Instantiated public let panelBuilder: \(builder)
			@Instantiated\(type == .propertyThatLeadsToPlace ? "" : "(fulfilledByType: \"RealToken\")") public let token: \(token)
			@Instantiated\(onlyIfAvailable) public let logger: \(logger)
		}
		\(type == .placeOfMiddleLibraryType ? """
		// module: Streets package: Shop
		import Home
		@Instantiable(generateDependencyTree: true)
		public final class Street: Instantiable {
			public init(houseBuilder: Instantiator<House>) { self.houseBuilder = houseBuilder }
			@Instantiated public let houseBuilder: Instantiator<House>
		}
		""" : "")
		// module: App package: Shop
		import Core
		import Home
		\(type == .placeOfMiddleLibraryType ? "import Streets" : "")
		@Instantiable(fulfillingAdditionalTypes: [(any Plug).self])
		public final class RealPlug: Plug, Instantiable {
			public init() {}
		}
		@Instantiable(fulfillingAdditionalTypes: [(any TokenProviding).self])
		public final class RealToken: TokenProviding, Instantiable {
			public init(logger: \(logger)) { self.logger = logger }
			@Received\(onlyIfAvailable) public let logger: \(logger)
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(\(opened.label): \(opened.type)) { self.\(opened.label) = \(opened.label) }
			@Instantiated public let \(opened.label): \(opened.type)
		}
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static let appWithForwardingLibraryTypeBetween = LibraryOwnTreeApp(name: "place-labelled-like-forwarded-value-two-libraries-apart", text: """
	// module: Core package: Shop
	public protocol Plug: AnyObject, Sendable {}
	@Instantiable(generateDependencyTree: true)
	public final class Panel: Instantiable, Sendable {
		public init(plugBuilder: SendableErasedInstantiator<(), any Plug>) { self.plugBuilder = plugBuilder }
		@Instantiated(fulfilledByType: "RealPlug") public let plugBuilder: SendableErasedInstantiator<(), any Plug>
	}
	// module: Home package: Shop
	import Core
	@Instantiable(generateDependencyTree: true)
	public final class House: Instantiable {
		public init(token: String, panelBuilder: SendableInstantiator<Panel>) { self.token = token; self.panelBuilder = panelBuilder }
		@Forwarded public let token: String
		@Instantiated public let panelBuilder: SendableInstantiator<Panel>
	}
	// module: Streets package: Shop
	import Core
	import Home
	public protocol TokenProviding: AnyObject {}
	@Instantiable
	public final class Logger: Instantiable {
		public init() {}
	}
	@Instantiable(generateDependencyTree: true)
	public final class Street: Instantiable {
		public init(houseBuilder: Instantiator<House>, token: any TokenProviding, logger: Logger) { self.houseBuilder = houseBuilder; self.token = token; self.logger = logger }
		@Instantiated public let houseBuilder: Instantiator<House>
		@Instantiated(fulfilledByType: "RealToken") public let token: any TokenProviding
		@Instantiated public let logger: Logger
	}
	// module: App package: Shop
	import Core
	import Home
	import Streets
	@Instantiable(fulfillingAdditionalTypes: [(any Plug).self])
	public final class RealPlug: Plug, Instantiable {
		public init() {}
	}
	@Instantiable(fulfillingAdditionalTypes: [(any TokenProviding).self])
	public final class RealToken: TokenProviding, Instantiable {
		public init(logger: Logger) { self.logger = logger }
		@Received public let logger: Logger
	}
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(street: Street) { self.street = street }
		@Instantiated public let street: Street
	}
	""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)

	private static func appWithLoopThatForwardsLabel(reader: LampReader) -> LibraryOwnTreeApp {
		let received = reader.declaration.components(separatedBy: " public let ")[1]
		let label = received.components(separatedBy: ": ")[0]
		return LibraryOwnTreeApp(name: "loop-that-forwards-the-places-label", text: """
		// module: Kit package: Shop
		public protocol Lamp: AnyObject, Sendable {}
		public final class PlainLamp: Lamp {
			public init() {}
		}
		@Instantiable
		public final class Hall: Instantiable {
			public init(room: Instantiator<Room>, lamp: any Lamp) { self.room = room; self.lamp = lamp }
			@Instantiated public let room: Instantiator<Room>
			@Instantiated public let lamp: any Lamp
		}
		@Instantiable(generateDependencyTree: true)
		public final class Room: Instantiable {
			public init(hall: Instantiator<Hall>, lamp: any Lamp, cabin: Instantiator<Cabin>) { self.hall = hall; self.lamp = lamp; self.cabin = cabin }
			@Instantiated public let hall: Instantiator<Hall>
			@Forwarded public let lamp: any Lamp
			@Instantiated public let cabin: Instantiator<Cabin>
			public var lampOfReader: (any Lamp)? { cabin.instantiate().\(reader.lampOfCabin) }
		}
		@Instantiable
		public final class Cabin: Instantiable {
			public init(\(received)) { self.\(label) = \(label) }
			\(reader.declaration)
		}
		// module: App package: Shop
		import Kit
		@Instantiable(fulfillingAdditionalTypes: [(any Lamp).self])
		public final class Lantern: Instantiable, Lamp, @unchecked Sendable {
			public init(room: Instantiator<Room>) { self.room = room }
			@Received public let room: Instantiator<Room>
		}
		@Instantiable(isRoot: true)
		public final class Home: Instantiable {
			public init(room: Instantiator<Room>) { self.room = room }
			@Instantiated public let room: Instantiator<Room>
		}
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool, probe: String) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: probe, splitProbe: probe, filesToDelete: &files)
	}
}
