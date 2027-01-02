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

/// The small finished apps whose library builds an actor `Engine`, of another library, whose `Store` opens the loop again, listed
/// cell by cell rather than drawn by seed. `Tab` holds a `Screen`, the screen holds the engine and a place that the app’s
/// `LiveBanner` fills, and the store builds the screen, the engine or both again. `LiveBanner` holds a `Ledger`, which isn’t
/// `Sendable`: its own, or the one that the app’s root keeps.
///
/// The draw judges which level the builders that an actor keeps read: the library’s caller hands it one level for its first
/// screen, and Swift 6 has to refuse an app whose actor would reach the root’s ledger, and must not refuse one of the apps that
/// release 2.4.6 builds.
///
/// Every type’s name starts with `C<number>_`, so one compile judges many apps: each error is traced to its cell by the
/// declaration it stands in (`GraphFuzzerActorPageDraw.cellNumbers(refusedIn:)`).
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: every type’s properties as written, and in reverse (`isReversed`).
/// - How `Tab` holds `Screen`: by value, in a builder and in a `Sendable` one (`Hold`).
/// - Which builders the store holds, and of which kind (`screenAgain`, `engineAgain`).
/// - Whether the place is asked for only if available, and whether the app fills it (`Place`).
/// - Whether `Screen` is an actor.
///
/// Cells not drawn, each with its reason:
/// - The store builds nothing again: there is no loop.
/// - The store holds the screen lazily: SafeDI refuses the loop.
/// - `LiveBanner` receives the engine: SafeDI refuses the app, as release 2.4.6 does.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerActorLoopStoreDraw {
	/// How a type holds another one.
	enum Hold: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator

		func property(_ label: String, _ type: String) -> Property {
			switch self {
			case .value: ("@Instantiated", label, type)
			case .instantiator: ("@Instantiated", "\(label)Builder", "Instantiator<\(type)>")
			case .sendableInstantiator: ("@Instantiated", "\(label)Builder", "SendableInstantiator<\(type)>")
			}
		}
	}

	enum Place: CaseIterable, Equatable {
		/// Asked for only if available, and the app fills it with nothing.
		case unfilled
		case optional
		case required
	}

	struct Cell: Equatable {
		let number: Int
		let hold: Hold
		/// How the store builds the screen again, or `nil` where it doesn’t.
		let screenAgain: Hold?
		/// How the store builds the engine again, or `nil` where it doesn’t.
		let engineAgain: Hold?
		let place: Place
		/// Whether `LiveBanner` reads the root’s ledger rather than build its own.
		let sharesLedger: Bool
		let isScreenActor: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"C\(number)_"
		}

		/// Where Swift 6 refuses the cell’s generated code: recorded from all 480 apps. Release 2.4.6 builds no app that has one.
		var refusal: Refusal? {
			if screenAgain == .instantiator, engineAgain == .instantiator || engineAgain == nil && hold == .instantiator {
				// The library’s caller hands it no level through a `Sendable` builder that the store’s closures could read.
				.inLibrary
			} else if sharesLedger, screenAgain == .instantiator, engineAgain == nil, hold == .value {
				.inApp
			} else if sharesLedger, screenAgain != nil || hold == .sendableInstantiator {
				// The app’s function that fills the place of a `Sendable` builder is `@Sendable`, so it can’t capture the ledger.
				.inAppAsCapture
			} else {
				nil
			}
		}

		/// Whether the app shares its ledger with an actor and yet compiles, as with release 2.4.6: `Tab` hands the place’s value on
		/// to `Screen`, and no `sending` says so to the app.
		var isKnownSilentRace: Bool {
			refusal == nil && sharesLedger && isScreenActor
		}
	}

	enum Refusal: CaseIterable, Equatable {
		case inLibrary
		/// The app gives an actor what the root keeps, which Swift finds only in code whose types it has checked.
		case inApp
		/// A `@Sendable` function of the app captures the ledger, which Swift finds as it checks the types.
		case inAppAsCapture
	}

	typealias Property = (attribute: String, label: String, type: String)

	static let cells: [Cell] = {
		let builders: [Hold?] = [nil, .instantiator, .sendableInstantiator]
		var cells = [Cell]()
		for isReversed in [false, true] {
			for hold in Hold.allCases {
				for screenAgain in builders {
					for engineAgain in builders where screenAgain != nil || engineAgain != nil {
						for place in Place.allCases {
							for sharesLedger in place == .unfilled ? [false] : [false, true] {
								for isScreenActor in [false, true] {
									cells.append(Cell(number: cells.count, hold: hold, screenAgain: screenAgain, engineAgain: engineAgain, place: place, sharesLedger: sharesLedger, isScreenActor: isScreenActor, isReversed: isReversed))
								}
							}
						}
					}
				}
			}
		}
		return cells
	}()

	/// The apps of `cells` together: `Engines`, `Screens`, which depends on it, and `App`.
	static func modules(of cells: [Cell]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Engines", packageName: "Shop", swiftFileContentByFilePath: ["Engines.swift": cells.map(engineContent(of:)).joined()]),
			ModuleFixture(name: "Screens", packageName: "Shop", swiftFileContentByFilePath: ["Screens.swift": "import Engines\n" + cells.map { screenContent(of: $0, isTabGeneratedApart: true) }.joined()], dependencies: ["Engines"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": "import Engines\nimport Screens\n" + cells.map(appContent(of:)).joined()], dependencies: ["Engines", "Screens"]),
		]
	}

	/// The apps of `cells` with every type in one module, whose generated code hands nothing over between modules, so Swift
	/// itself sees what each app shares.
	static func oneModule(of cells: [Cell]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": cells.map { engineContent(of: $0) + screenContent(of: $0, isTabGeneratedApart: false) + appContent(of: $0) }.joined()]),
		]
	}

	// MARK: Private

	private static func type(_ keyword: String, _ name: String, of cell: Cell, attribute: String = "@Instantiable", conformances: String = "", members: String = "", _ properties: [Property]) -> String {
		let properties = cell.isReversed ? properties.reversed() : properties
		return """
		\(attribute)
		public \(keyword) \(cell.typePrefix)\(name): Instantiable\(conformances) {
		    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())\(members)}

		"""
	}

	private static func engineContent(of cell: Cell) -> String {
		"public protocol \(cell.typePrefix)Storing: AnyObject {}\n"
			+ type("actor", "Engine", of: cell, [("@Instantiated", "store", "any \(cell.typePrefix)Storing")])
	}

	private static func screenContent(of cell: Cell, isTabGeneratedApart: Bool) -> String {
		let prefix = cell.typePrefix
		let banner: Property = if cell.place == .required {
			("@Instantiated", "banner", "any \(prefix)Banner")
		} else {
			("@Instantiated(onlyIfAvailable: true)", "banner", "(any \(prefix)Banner)?")
		}
		return "public protocol \(prefix)Banner: AnyObject {}\n"
			+ type(cell.isScreenActor ? "actor" : "final class", "Screen", of: cell, [banner, ("@Instantiated", "engine", "\(prefix)Engine")])
			+ type("final class", "Store", of: cell, attribute: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Storing).self])", conformances: ", \(prefix)Storing", [cell.engineAgain?.property("engine", "\(prefix)Engine"), cell.screenAgain?.property("screen", "\(prefix)Screen")].compactMap(\.self))
			+ type("final class", "Tab", of: cell, attribute: isTabGeneratedApart ? "@Instantiable(generateDependencyTree: true)" : "@Instantiable", [cell.hold.property("screen", "\(prefix)Screen")])
	}

	private static func appContent(of cell: Cell) -> String {
		let prefix = cell.typePrefix
		let ledger = "\(prefix)Ledger"
		let banner = if cell.place == .unfilled {
			""
		} else {
			type("final class", "Ledger", of: cell, members: "    public var count = 0\n", [])
				+ type("final class", "LiveBanner", of: cell, attribute: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Banner).self])", conformances: ", \(prefix)Banner", [(cell.sharesLedger ? "@Received" : "@Instantiated", "ledger", ledger)])
		}
		return banner
			+ type("final class", "Root", of: cell, attribute: "@Instantiable(isRoot: true)", (cell.sharesLedger ? [("@Instantiated", "ledger", ledger)] : []) + [("@Instantiated", "tab", "\(prefix)Tab")])
	}
}
