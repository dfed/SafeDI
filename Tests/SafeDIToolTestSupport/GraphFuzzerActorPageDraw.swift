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

/// The small finished apps whose library page holds an actor, or is one, listed cell by cell rather than drawn by seed. `Library`
/// holds `Page`, which builds a `Cache`; somewhere beneath stands the open place `badge`, which `App`’s `Pin` fills. `Pin` holds a
/// `Ledger`, which isn’t `Sendable`: its own, or the one that `App`’s root keeps, which an actor of the library would then share
/// with the root.
///
/// The draw judges `HolderOfValue`’s rule: what the generated code of a library gives to an actor is either made there or handed
/// over with `sending`, and what somebody else owns is read before the actor is made. So Swift 6 has to refuse an app that shares
/// its ledger with an actor, and must not refuse one of the apps that release 2.4.6 builds.
///
/// Every type’s name starts with `C<number>_`, so one compile judges many apps: each error is traced to its cell by the
/// declaration it stands in (`cellNumbers(refusedIn:)`).
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: every type’s properties as written, and in reverse (`isReversed`).
/// - How `Page` holds `Cache`: by value, in a builder, in a `Sendable` builder and lazily (`Hold`).
///
/// Cells not drawn, with the reason:
/// - Neither `Page` nor `Cache` is an actor: nothing leaves the root’s isolation.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerActorPageDraw {
	/// Which of the library’s types are actors.
	enum Actors: CaseIterable, Equatable {
		case cache
		case pageAndCache
		case page

		var isPageActor: Bool {
			switch self {
			case .cache: false
			case .page, .pageAndCache: true
			}
		}

		var isCacheActor: Bool {
			switch self {
			case .page: false
			case .cache, .pageAndCache: true
			}
		}
	}

	/// How `Page` holds `Cache`.
	enum Hold: CaseIterable, Equatable {
		case value
		case instantiator
		/// The generated function that makes `Cache` is `@Sendable`, so all that it reads of `Page`’s level is `Sendable` too.
		case sendableInstantiator
		case lazilyInstantiated
	}

	/// Which type builds a `Lamp` beside what else it holds.
	enum Lamp: CaseIterable, Equatable {
		case none
		/// `Lamp` is `Sendable`. Swift takes what a member returns for new where everything it is handed is `Sendable`, so with
		/// `sending` on what the page only borrowed an app that races would build.
		case sendableBuiltByPage
		case builtByPage
		case builtByCache
	}

	/// What stands between `Cache` and the place.
	enum Client: CaseIterable, Equatable {
		/// `Cache` holds the place itself.
		case none
		/// A class that isn’t `Sendable` holds the place, and `Cache` names it by its own type.
		case byType
		/// A `Sendable` class holds the place, and `Cache` names it by a protocol that promises `Sendable`.
		case byProtocol
	}

	struct Cell: Equatable {
		let number: Int
		let actors: Actors
		let hold: Hold
		let lamp: Lamp
		let client: Client
		/// Whether the protocol of the place promises `Sendable`.
		let isPlaceSendable: Bool
		/// Whether `Pin` reads the root’s ledger rather than build its own.
		let sharesLedger: Bool
		let isPageMockPublic: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"C\(number)_"
		}

		/// Where Swift 6 refuses the cell’s generated code, as it does the code release 2.4.6 writes for it: recorded from both
		/// orders of all 1,152 apps.
		var refusal: Refusal? {
			if actors.isCacheActor, client == .byType, hold != .sendableInstantiator, lamp != .builtByCache || isPageMockPublic {
				// `Client` isn’t `Sendable` and holds what a caller’s builder made.
				.inLibrary
			} else if actors.isCacheActor, client == .byType, lamp == .builtByCache, isPageMockPublic {
				.inLibrary
			} else if actors.isCacheActor, client == .none, isPageMockPublic, lamp == .builtByCache, !isPlaceSendable {
				.inLibrary
			} else if hold == .sendableInstantiator, sharesLedger {
				// The app’s function that fills the place of a `Sendable` builder is `@Sendable`, so it can’t capture the ledger.
				.inAppAsCapture
			} else if actors.isPageActor, sharesLedger {
				.inApp
			} else {
				nil
			}
		}

		/// Whether the app shares its ledger with an actor and yet compiles, as with release 2.4.6: `Page` is a class that hands
		/// the place’s value on to the actor, and no `sending` says so to the app.
		var isKnownSilentRace: Bool {
			guard refusal == nil, sharesLedger else { return false }
			return switch client {
			case .none: !isPlaceSendable
			case .byType: true
			// Swift takes a protocol’s promise at its word.
			case .byProtocol: false
			}
		}
	}

	enum Refusal: CaseIterable, Equatable {
		case inLibrary
		/// The app gives an actor what the root keeps, which Swift finds only in code whose types it has checked.
		case inApp
		/// A `@Sendable` function of the app captures the ledger, which Swift finds as it checks the types.
		case inAppAsCapture
	}

	static let cells: [Cell] = {
		var cells = [Cell]()
		for isReversed in [false, true] {
			for actors in Actors.allCases {
				for hold in Hold.allCases {
					for lamp in Lamp.allCases {
						for client in Client.allCases {
							for isPlaceSendable in [false, true] {
								for sharesLedger in [false, true] {
									for isPageMockPublic in [false, true] {
										cells.append(Cell(number: cells.count, actors: actors, hold: hold, lamp: lamp, client: client, isPlaceSendable: isPlaceSendable, sharesLedger: sharesLedger, isPageMockPublic: isPageMockPublic, isReversed: isReversed))
									}
								}
							}
						}
					}
				}
			}
		}
		return cells
	}()

	/// The apps of `cells` together: `Library`, and `App`, which depends on it.
	static func modules(of cells: [Cell]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Library", packageName: "Shop", swiftFileContentByFilePath: ["Library.swift": cells.map { libraryContent(of: $0, isPageGeneratedApart: true) }.joined()]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": "import Library\n" + cells.map(appContent(of:)).joined()], dependencies: ["Library"]),
		]
	}

	/// The apps of `cells` with every type in one module, whose generated code hands nothing over between modules, so Swift
	/// itself sees what each app shares.
	static func oneModule(of cells: [Cell]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": cells.map { libraryContent(of: $0, isPageGeneratedApart: false) + appContent(of: $0) }.joined()]),
		]
	}

	/// The numbers of the cells that `failure`’s compiler errors stand in: the nearest declaration above an error’s line that
	/// names a cell’s type.
	static func cellNumbers(refusedIn failure: ModuleCompileOutcome) throws -> Set<Int> {
		var linesByPath = [String: [Substring]]()
		var numbers = Set<Int>()
		for error in failure.standardError.matches(of: #/(?m)^(/[^\n]*?\.swift):(\d+):\d+: error: /#) {
			let path = String(error.1)
			let lines = try linesByPath[path] ?? String(contentsOfFile: path, encoding: .utf8).split(separator: "\n", omittingEmptySubsequences: false)
			linesByPath[path] = lines
			let number = lines.prefix(Int(error.2) ?? 0).reversed().lazy.compactMap { line in
				line.firstMatch(of: #/\bC(\d+)_/#).flatMap { Int($0.1) }
			}.first
			if let number {
				numbers.insert(number)
			}
		}
		return numbers
	}

	// MARK: Private

	private typealias Property = (attribute: String, label: String, type: String)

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

	private static func libraryContent(of cell: Cell, isPageGeneratedApart: Bool) -> String {
		let prefix = cell.typePrefix
		let lamp: Property = ("@Instantiated", "lamp", "\(prefix)Lamp")
		let place: Property = ("@Instantiated", "badge", "any \(prefix)Badge")
		var content = "public protocol \(prefix)Badge\(cell.isPlaceSendable ? ": Sendable" : "") {}\n"
		switch cell.lamp {
		case .none:
			break
		case .sendableBuiltByPage:
			content += type("final class", "Lamp", of: cell, conformances: ", @unchecked Sendable", members: "    public var isOn = false\n", [])
		case .builtByPage, .builtByCache:
			content += type("final class", "Lamp", of: cell, members: "    public var isOn = false\n", [])
		}
		let heldByCache: Property
		switch cell.client {
		case .none:
			heldByCache = place
		case .byType:
			content += type("final class", "Client", of: cell, [place])
			heldByCache = ("@Instantiated", "client", "\(prefix)Client")
		case .byProtocol:
			content += "public protocol \(prefix)Client: Sendable {}\n"
			content += type("final class", "LiveClient", of: cell, attribute: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Client).self])", conformances: ", \(prefix)Client, @unchecked Sendable", [place])
			heldByCache = ("@Instantiated(fulfilledByType: \"\(prefix)LiveClient\")", "client", "any \(prefix)Client")
		}
		content += type(cell.actors.isCacheActor ? "actor" : "final class", "Cache", of: cell, (cell.lamp == .builtByCache ? [lamp] : []) + [heldByCache])
		let cacheType = switch cell.hold {
		case .value: "\(prefix)Cache"
		case .instantiator: "Instantiator<\(prefix)Cache>"
		case .sendableInstantiator: "SendableInstantiator<\(prefix)Cache>"
		case .lazilyInstantiated: "LazilyInstantiated<\(prefix)Cache>"
		}
		let pageAttribute = if !isPageGeneratedApart {
			"@Instantiable"
		} else if cell.isPageMockPublic {
			"@Instantiable(generateDependencyTree: true, generateMock: .public)"
		} else {
			"@Instantiable(generateDependencyTree: true)"
		}
		content += type(cell.actors.isPageActor ? "actor" : "final class", "Page", of: cell, attribute: pageAttribute, (cell.lamp == .builtByPage || cell.lamp == .sendableBuiltByPage ? [lamp] : []) + [("@Instantiated", "cache", cacheType)])
		return content
	}

	private static func appContent(of cell: Cell) -> String {
		let prefix = cell.typePrefix
		let ledger = "\(prefix)Ledger"
		return type("final class", "Ledger", of: cell, members: "    public var count = 0\n", [])
			+ type("final class", "Pin", of: cell, attribute: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Badge).self])", conformances: ", \(prefix)Badge\(cell.isPlaceSendable ? ", @unchecked Sendable" : "")", [(cell.sharesLedger ? "@Received" : "@Instantiated", "ledger", ledger)])
			+ type("final class", "Root", of: cell, attribute: "@Instantiable(isRoot: true)", (cell.sharesLedger ? [("@Instantiated", "ledger", ledger)] : []) + [("@Instantiated", "page", "\(prefix)Page")])
	}
}
