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

/// Library types whose `actor` holds a `Tray`, and the app fills a place of that `Tray`. Swift 6 lets the actor hold it where it’s
/// `Sendable`, and a protocol, an extension or the class behind a protocol can say so, which SafeDI can’t always find out. A library’s initializer takes the level
/// that leads to the place as a plain parameter, and gives it to nobody. What it reads from a member of that level the member may
/// have kept too, so the functions beneath take it as a plain parameter as well.
struct SafeDIToolSeamSendableTypeHeldByActorTests: ~Copyable {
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

	/// One app holds a page for each tray and each way to its actor, so that Swift compiles them in one go.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsSameValuesAsInOneModule_whenActorOfLibraryHoldsTypeThatIsSendable(reversed: Bool) async throws {
		let app = Self.app(holding: Self.sendableTrays)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	/// The actor may share with the app what isn’t `Sendable`, so Swift refuses the library, and names the tray of each page. With
	/// `sending` on the function that builds the actor, Swift 6.2 would build most of these pages.
	@Test(arguments: [TrayOfPage.Way.held, .inAnotherLibrary], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesCodeSwiftRefuses_whenActorOfLibraryHoldsTypeThatIsNotSendable(way: TrayOfPage.Way, reversed: Bool) async throws {
		// Swift stops at the first module it refuses, which for the actors of another library is that library.
		let trays = Self.traysThatAreNotSendable.filter { ($0.way == .inAnotherLibrary) == (way == .inAnotherLibrary) }
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.app(holding: trays).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		guard compileVerificationIsEnabled else { return }
		let failure = try #require(output.compilation?.failure)
		#expect(failure.moduleName == (way == .inAnotherLibrary ? "Desks" : "Pages"))
		for (index, tray) in trays.enumerated() {
			#expect(failure.standardError.contains("sending 'tray\(index)' risks causing data races"), "\(tray): \(failure.standardError)")
		}
	}

	/// The functions that build the actor and its tray take their levels as plain parameters: with `sending`, Swift 6.2 refuses
	/// the library’s own code (“sending '__safeDI_badgeBuilder.sheet' risks causing data races”).
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesLevelsAsPlainParameters_whenActorOfLibraryHoldsTypeByItsProtocol() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(
					name: "Pages",
					packageName: "shop",
					swiftFileContent: [
						"public protocol Badge {}",
						"public protocol Holding: Sendable {}",
						"""
						@Instantiable(fulfillingAdditionalTypes: [(any Holding).self])
						public final class Tray: Instantiable, Holding, @unchecked Sendable {
						    public init(badge: any Badge) {
						        self.badge = badge
						    }

						    @Instantiated public let badge: any Badge
						}
						""",
						"""
						@Instantiable
						public actor Sheet: Instantiable {
						    public init(tray: any Holding) {
						        self.tray = tray
						    }

						    @Instantiated public let tray: any Holding
						}
						""",
						seamFixtureType(named: "Page", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let sheet: Sheet"]),
					],
				),
			],
			integration: .swiftPackagePlugin,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["Pages"]?.generatedFiles["Page+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Page {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_BadgeCarrier<__safeDI_Built> {
		        public let sheet: __safeDI_BadgeCarrier_Sheet<__safeDI_Built>

		        public init(sheet: __safeDI_BadgeCarrier_Sheet<__safeDI_Built>) {
		            self.sheet = sheet
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_BadgeCarrier_Sheet<__safeDI_Built> {
		        public let tray: __safeDI_BadgeCarrier_Tray<__safeDI_Built>

		        public init(tray: __safeDI_BadgeCarrier_Tray<__safeDI_Built>) {
		            self.tray = tray
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_BadgeCarrier_Tray<__safeDI_Built> {
		        public let badge: () -> __safeDI_Built

		        public init(badge: @escaping () -> __safeDI_Built) {
		            self.badge = badge
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_badgeBuilder: __safeDI_BadgeCarrier<any Badge>) {
		        @inline(never) func __safeDI_tray(up: __safeDI_BadgeCarrier_Tray<any Badge>) -> Tray {
		            let badge: any Badge = up.badge()
		            return Tray(badge: badge)
		        }
		        @inline(never) func __safeDI_sheet(up: __safeDI_BadgeCarrier_Sheet<any Badge>) -> Sheet {
		            let tray: any Holding = __safeDI_tray(up: up.tray)
		            return Sheet(tray: tray)
		        }
		        let sheet: Sheet = __safeDI_sheet(up: __safeDI_badgeBuilder.sheet)
		        self.init(sheet: sheet)
		    }
		}

		public typealias __safeDI_Pages_Page = Page

		extension Page {
		    public enum __safeDI_Page_8E5FB2DA54F16597 {}
		}
		""", "Unexpected output \(output.modules["Pages"]?.generatedFiles["Page+SafeDI.swift"] ?? "")")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A page of the library `Pages`, whose actor holds a tray with a place that the app fills.
	struct TrayOfPage {
		/// What the tray is, and how the actor names it.
		enum Kind: CaseIterable {
			case classByOwnType
			case classByProtocol
			case classByOptionalProtocol
			/// The class says that it’s `Sendable`, and the protocol that the actor names it by doesn’t.
			case classByProtocolThatIsNotSendable
			/// Its protocol says that it’s `Sendable`, and the actor names it by its own type.
			case classByOwnTypeUnderSendableProtocol
			case classWithExtension
			case structByProtocol
			case actorByProtocol
			case classThatIsNotSendableByOwnType
			case classThatIsNotSendableByProtocol
		}

		/// How the page leads to the actor.
		enum Way: CaseIterable {
			case held
			case inClass
			case inBuilder
			case inSendableBuilder
			case inLazyValue
			case twice
			/// In a class that builds itself again.
			case inLoop
			/// Beside a place of the page itself.
			case besidePlace
			/// Beside a value that the page builds, before the actor or after it. The level that leads to the actor takes such a value
			/// where it’s built first.
			case besideClip
			/// Beside a builder of the page, before the actor or after it.
			case besideBuilder
			/// Beside a lazy value of the page.
			case besideLazyValue
			/// The class between the page and the actor builds a value too.
			case inClassWithClip
			/// The actor itself builds a value too.
			case actorWithClip
			/// In a library type of another module, which the page builds.
			case inAnotherLibrary
		}

		/// How the tray holds its place.
		enum Place: CaseIterable {
			case value
			case optional
			case lazy
			/// In a class that the tray builds.
			case inClass
		}

		let kind: Kind
		let way: Way
		let place: Place

		/// The protocol of what fills the place. `Seal` is `Sendable`, which Swift asks of what a type that it checks to be `Sendable`
		/// holds, and SafeDI of what a `@Sendable` function returns. `Badge` isn’t.
		var placeProtocol: String {
			switch kind {
			case .classByOwnTypeUnderSendableProtocol, .structByProtocol, .actorByProtocol:
				"Seal"
			case .classByOwnType, .classByProtocol, .classByOptionalProtocol, .classByProtocolThatIsNotSendable, .classWithExtension, .classThatIsNotSendableByOwnType, .classThatIsNotSendableByProtocol:
				way == .inSendableBuilder ? "Seal" : "Badge"
			}
		}

		var placeType: String {
			switch place {
			case .value, .inClass: "any \(placeProtocol)"
			case .optional: "(any \(placeProtocol))?"
			case .lazy: "LazilyInstantiated<any \(placeProtocol)>"
			}
		}
	}

	/// Each tray in an actor that the page holds, and each way and place with a tray that the actor names by its protocol.
	private static let sendableTrays = [TrayOfPage.Kind.classByOwnType, .classByOptionalProtocol, .classByProtocolThatIsNotSendable, .classByOwnTypeUnderSendableProtocol, .classWithExtension, .structByProtocol, .actorByProtocol].map { TrayOfPage(kind: $0, way: .held, place: .value) }
		+ TrayOfPage.Way.allCases.flatMap { way in TrayOfPage.Place.allCases.map { TrayOfPage(kind: .classByProtocol, way: way, place: $0) } }

	private static let traysThatAreNotSendable = [TrayOfPage.Kind.classThatIsNotSendableByOwnType, .classThatIsNotSendableByProtocol].flatMap { kind in
		TrayOfPage.Place.allCases.map { TrayOfPage(kind: kind, way: .held, place: $0) }
			+ [.inClass, .besideClip, .inClassWithClip, .besideBuilder, .besideLazyValue, .inAnotherLibrary].map { TrayOfPage(kind: kind, way: $0, place: .value) }
	}

	/// An app that holds a page for each of `trays`. The names of the types of a page end with its number.
	private static func app(holding trays: [TrayOfPage]) -> LibraryOwnTreeApp {
		let libraries = trays.enumerated().map { index, tray in source(of: tray, numbered: index) }
		return LibraryOwnTreeApp(
			name: "actors-that-hold-trays",
			text: """
			// module: Desks package: shop
			public protocol Badge {}
			public protocol Seal: Sendable {}
			@Instantiable
			public final class Clip: Instantiable, Sendable {
			    public init() {}
			}
			\(libraries.map(\.desks).joined())\
			// module: Pages package: shop
			import Desks
			\(libraries.map(\.pages).joined())\
			// module: App package: shop
			import Desks
			import Pages
			@Instantiable(fulfillingAdditionalTypes: [(any Badge).self, (any Seal).self])
			public final class Pin: Instantiable, Badge, Seal {
			    public init() {}
			}
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(\(trays.indices.map { "page\($0): Page\($0)" }.joined(separator: ", "))) {
			\(trays.indices.map { "        self.page\($0) = page\($0)\n" }.joined())\
			    }

			\(trays.indices.map { "    @Instantiated public let page\($0): Page\($0)\n" }.joined())\
			}
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		)
	}

	/// What the page numbered `index` adds to the module `Desks`, and to `Pages`. The tray builds a `Clip` too, so that the order of
	/// its properties matters. The actor doesn’t: Swift 6.2 then refuses no tray, also in the code of SafeDI 2.4.6.
	private static func source(of tray: TrayOfPage, numbered index: Int) -> (desks: String, pages: String) {
		func type(_ declared: String, macro: String = "@Instantiable", keyword: String = "final class", _ members: [(label: String, type: String)]) -> String {
			"""
			\(macro)
			public \(keyword) \(declared) {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())\
			    }

			\(members.map { "    @Instantiated\($0.type.hasSuffix("?") ? "(onlyIfAvailable: true)" : "") public let \($0.label): \($0.type)\n" }.joined())\
			}

			"""
		}
		let holding = "any Holding\(index)"
		let conformsToHolding = "@Instantiable(fulfillingAdditionalTypes: [(\(holding)).self])"
		let libraryMacro = "@Instantiable(generateDependencyTree: true)"
		let trayName = "Tray\(index): Instantiable, Holding\(index)"
		let clip = (label: "clip", type: "Clip")
		let place: (label: String, type: String) = tray.place == .inClass ? (label: "card", type: "Card\(index)") : (label: "badge", type: tray.placeType)
		let isProtocolSendable: Bool
		let trayDeclaration: String
		let heldType: String
		switch tray.kind {
		case .classByOwnType:
			isProtocolSendable = false
			trayDeclaration = type("\(trayName), @unchecked Sendable", macro: conformsToHolding, [place, clip])
			heldType = "Tray\(index)"
		case .classByProtocol:
			isProtocolSendable = true
			trayDeclaration = type("\(trayName), @unchecked Sendable", macro: conformsToHolding, [place, clip])
			heldType = holding
		case .classByOptionalProtocol:
			isProtocolSendable = true
			trayDeclaration = type("\(trayName), @unchecked Sendable", macro: conformsToHolding, [place, clip])
			heldType = "(\(holding))?"
		case .classByProtocolThatIsNotSendable:
			isProtocolSendable = false
			trayDeclaration = type("\(trayName), @unchecked Sendable", macro: conformsToHolding, [place, clip])
			heldType = holding
		case .classByOwnTypeUnderSendableProtocol:
			isProtocolSendable = true
			trayDeclaration = type(trayName, macro: conformsToHolding, [place, clip])
			heldType = "Tray\(index)"
		case .classWithExtension:
			isProtocolSendable = false
			trayDeclaration = type(trayName, macro: conformsToHolding, [place, clip]) + "extension Tray\(index): @unchecked Sendable {}\n"
			heldType = "Tray\(index)"
		case .structByProtocol:
			isProtocolSendable = true
			trayDeclaration = type(trayName, macro: conformsToHolding, keyword: "struct", [place, clip])
			heldType = holding
		case .actorByProtocol:
			isProtocolSendable = true
			trayDeclaration = type(trayName, macro: conformsToHolding, keyword: "actor", [place, clip])
			heldType = holding
		case .classThatIsNotSendableByOwnType:
			isProtocolSendable = false
			trayDeclaration = type(trayName, macro: conformsToHolding, [place, clip])
			heldType = "Tray\(index)"
		case .classThatIsNotSendableByProtocol:
			isProtocolSendable = false
			trayDeclaration = type(trayName, macro: conformsToHolding, [place, clip])
			heldType = holding
		}
		let sheet = "public protocol Holding\(index)\(isProtocolSendable ? ": Sendable" : "") {}\n"
			+ (tray.place == .inClass ? type("Card\(index): Instantiable", [(label: "badge", type: tray.placeType)]) : "")
			+ trayDeclaration
			+ type("Sheet\(index): Instantiable", keyword: "actor", [(label: "tray\(index)", type: heldType)] + (tray.way == .actorWithClip ? [clip] : []))
		func page(_ members: [(label: String, type: String)]) -> String {
			type("Page\(index): Instantiable", macro: libraryMacro, members)
		}
		let heldSheet = (label: "sheet", type: "Sheet\(index)")
		let room = (label: "room", type: "Room\(index)")
		switch tray.way {
		case .held, .actorWithClip:
			return ("", sheet + page([heldSheet]))
		case .inClass:
			return ("", sheet + type("Room\(index): Instantiable", [heldSheet]) + page([room]))
		case .inBuilder:
			return ("", sheet + page([(label: "sheetBuilder", type: "Instantiator<Sheet\(index)>")]))
		case .inSendableBuilder:
			return ("", sheet + page([(label: "sheetBuilder", type: "SendableInstantiator<Sheet\(index)>")]))
		case .inLazyValue:
			return ("", sheet + page([(label: "sheet", type: "LazilyInstantiated<Sheet\(index)>")]))
		case .twice:
			return ("", sheet + type("Room\(index): Instantiable", [heldSheet]) + page([heldSheet, room]))
		case .inLoop:
			return ("", sheet + type("Room\(index): Instantiable", [heldSheet, (label: "nextBuilder", type: "Instantiator<Room\(index)>")]) + page([room]))
		case .besidePlace:
			return ("", sheet + page([heldSheet, (label: "badge", type: "any Badge")]))
		case .besideClip:
			return ("", sheet + page([heldSheet, clip]))
		case .besideBuilder:
			return ("", sheet + page([heldSheet, (label: "clipBuilder", type: "Instantiator<Clip>")]))
		case .besideLazyValue:
			return ("", sheet + page([heldSheet, (label: "clip", type: "LazilyInstantiated<Clip>")]))
		case .inClassWithClip:
			return ("", sheet + type("Room\(index): Instantiable", [heldSheet, clip]) + page([room]))
		case .inAnotherLibrary:
			return (sheet + type("Desk\(index): Instantiable", macro: libraryMacro, [heldSheet]), page([(label: "desk", type: "Desk\(index)")]))
		}
	}
}
