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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of an app in which two modules use one type name, as large apps do with
/// `Notification`, `Color` or `Session`. Generated code of the app’s module spells types that the app’s own source never
/// names, so a name that its imports make ambiguous shows only there.
///
/// `Screens` declares the seam `Room`, whose place `window` or `windowBuilder` the app fills, and optionally the seam `Hall`
/// around it. `Accounts` declares `Session`, `Pane`, which fills the place and receives `session`, and one or two owners
/// (`Red`, `Blue`), each of which builds a `session` and holds the screen. `App` declares `Root` only. `Palette` or `Screens`
/// declares the second `Session`, or `App` a second `Window`. Every type’s name starts with `T<seed>_`, so that the comparator
/// compiles many seeds’ graphs into one batch.
///
/// What each probe reads: whether the `Pane` in an owner’s screen holds the owner’s own `session`, or, where nothing fills the
/// place, that the place is empty.
///
/// The axes of the shape matrix the draw draws:
/// - Where the second `Session` stands: drawn (`SecondSession`), in a module `App` imports, in the library of the place, public
///   or not, or nowhere.
/// - What declares it: drawn (`Kind`), a class, a struct, an enumeration, a protocol or a typealias.
/// - What the app’s `Window` is: drawn (`Claim`), nothing, an unrelated type of the app’s own, or a protocol of `Palette` that
///   `Pane` fulfills under its module’s name while the library’s optional place stays empty.
/// - How the owners hold the screen, and through how many library types: drawn (`Wrapper`, `hasHall`).
/// - The place: drawn (`Place`), a value, an optional value or a builder, `Sendable` or not.
/// - How the value is read: drawn, required or only if available.
/// - Whether `Session` has a dependency, so that its initializer takes an argument: drawn.
/// - Declaration order and integration: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A second `Session` of Foundation: its name can’t start with `T<seed>_`, so two seeds of a batch would share one.
/// - Two `@Instantiable` types of one name: SafeDI refuses a module that sees both, and `SafeDIToolDuplicateTypeNameTests`
///   holds it.
/// - `Session` in `App` itself: Swift prefers a module’s own type, and no version of SafeDI had trouble with one.
/// - One module: it cannot declare two types of one name.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerSharedTypeNameDraw {
	/// "OneName2" in ASCII.
	static let randomSeedMask: UInt64 = 0x4F6E654E616D6532

	/// Where a second type named `Session` stands.
	enum SecondSession: CaseIterable, Equatable {
		case importedModule
		case publicInLibrary
		case hiddenInLibrary
		case nowhere
	}

	/// What declares the second `Session`.
	enum Kind: CaseIterable, Equatable {
		case finalClass
		case structure
		case enumeration
		case existential
		case alias
	}

	/// What the app has beside the library’s `Window`.
	enum Claim: CaseIterable, Equatable {
		case fillsThePlace
		case ownsUnrelatedType
		case fulfillsUnrelatedProtocol
	}

	/// How an owner holds its screen.
	enum Wrapper: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator
		case lazy
	}

	/// The library’s place.
	enum Place: CaseIterable, Equatable {
		case value
		case optionalValue
		case builder
		case sendableBuilder
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let secondSession: SecondSession
		let kind: Kind
		let claim: Claim
		let place: Place
		let wrappers: [Wrapper]
		let hasHall: Bool
		let readIsOnlyIfAvailable: Bool
		let sessionHasDependency: Bool
		let declaresSessionFirst: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// Whether the code generated for `App` can spell a type only with its module’s name: `App`’s
		/// file sees two types named `Session` or `Window`, and the code names one.
		var appNeedsModuleName: Bool {
			switch claim {
			case .fillsThePlace: appSeesTwoSessions
			case .fulfillsUnrelatedProtocol: true
			// No `Pane` receives `session`, so the code names its type only to make one with an argument.
			case .ownsUnrelatedType: appSeesTwoSessions && sessionHasDependency
			}
		}

		/// Whether `App`’s code names `Session` only as what a function returns, since no `Pane` receives a `session`, and `App`’s
		/// file sees two types of the name. A file imports by itself only a type that a function takes, so Swift refuses the app, as
		/// it does with the code of SafeDI 2.4.6.
		var returnsTypeOfUnclearName: Bool {
			switch claim {
			case .fillsThePlace: false
			case .ownsUnrelatedType, .fulfillsUnrelatedProtocol: appSeesTwoSessions && sessionHasDependency
			}
		}

		private var appSeesTwoSessions: Bool {
			switch secondSession {
			case .importedModule, .publicInLibrary: true
			case .hiddenInLibrary, .nowhere: false
			}
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let claim: Claim = random.percentChance(70) ? .fillsThePlace : random.element(of: [.ownsUnrelatedType, .fulfillsUnrelatedProtocol])
		let place = random.element(of: Place.allCases)
		return Draw(
			seed: seed,
			secondSession: random.element(of: SecondSession.allCases),
			kind: random.element(of: Kind.allCases),
			claim: claim,
			// SafeDI refuses an app that leaves any other place empty.
			place: claim == .fillsThePlace ? place : .optionalValue,
			wrappers: (0..<(random.percentChance(70) ? 2 : 1)).map { _ in random.element(of: Wrapper.allCases) },
			hasHall: random.percentChance(30),
			readIsOnlyIfAvailable: random.percentChance(40),
			sessionHasDependency: random.percentChance(50),
			declaresSessionFirst: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "shared type name seed \(draw.seed)",
			modules: modules(of: draw),
			integration: draw.integration,
			probePaths: probePaths(of: draw),
		)
	}

	/// The modules of `draw`, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = "T\(draw.seed)_"
		let library = "@Instantiable(generateDependencyTree: true)"
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		func declaration(of type: String, macro: String = "@Instantiable", conformance: String? = nil, _ members: [Member] = []) -> String {
			let ordered = draw.declaresSessionFirst ? members : members.reversed()
			return """
			\(macro)
			public final class \(prefix)\(type): Instantiable\(conformance.map { ", \($0)" } ?? ""), @unchecked Sendable {
			    public init(\(ordered.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(ordered.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(ordered.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		let secondSession = switch draw.kind {
		case .finalClass: "final class \(prefix)Session: Sendable { public init(text: String) {} }"
		case .structure: "struct \(prefix)Session: Sendable { public init(text: String) {} }"
		case .enumeration: "enum \(prefix)Session: Sendable { case plain }"
		case .existential: "protocol \(prefix)Session: Sendable {}"
		case .alias: "typealias \(prefix)Session = Int"
		}
		let window = "any \(prefix)Window"
		let place = switch draw.place {
		case .value: instantiated("window", window)
		case .optionalValue: Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "window", type: "(\(window))?")
		case .builder: Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Pane\")", label: "windowBuilder", type: "ErasedInstantiator<(), \(window)>")
		case .sendableBuilder: Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Pane\")", label: "windowBuilder", type: "SendableErasedInstantiator<(), \(window)>")
		}
		var screens = [
			"public protocol \(prefix)Window: AnyObject, Sendable {}\n",
			declaration(of: "Room", macro: library, [place]),
		]
		if draw.hasHall {
			screens.append(declaration(of: "Hall", macro: library, [instantiated("room", "\(prefix)Room")]))
		}
		var palette = ["public enum \(prefix)Shade: Sendable { case plain }\n"]
		switch draw.secondSession {
		case .importedModule: palette.append("public \(secondSession)\n")
		case .publicInLibrary: screens.append("public \(secondSession)\n")
		case .hiddenInLibrary: screens.append("\(secondSession.replacingOccurrences(of: "public ", with: ""))\n")
		case .nowhere: break
		}
		let paneMacro: String
		let paneConformance: String?
		var app = [declaration(of: "Root", macro: "@Instantiable(isRoot: true)", zip(ownerNames, draw.wrappers).map { name, _ in
			instantiated(name.lowercased(), "\(prefix)\(name)")
		})]
		switch draw.claim {
		case .fillsThePlace:
			paneMacro = "@Instantiable(fulfillingAdditionalTypes: [(\(window)).self])"
			paneConformance = "\(prefix)Window"
		case .ownsUnrelatedType:
			paneMacro = "@Instantiable"
			paneConformance = nil
			app.append("final class \(prefix)Window: Sendable {}\n")
		case .fulfillsUnrelatedProtocol:
			paneMacro = "@Instantiable(fulfillingAdditionalTypes: [(any Palette.\(prefix)Window).self])"
			paneConformance = "Palette.\(prefix)Window"
			palette.append("public protocol \(prefix)Window: AnyObject, Sendable {}\n")
		}
		let screen = draw.hasHall ? "\(prefix)Hall" : "\(prefix)Room"
		let accounts = [
			declaration(of: "Engine"),
			declaration(of: "Session", draw.sessionHasDependency ? [instantiated("engine", "\(prefix)Engine")] : []),
			declaration(of: "Pane", macro: paneMacro, conformance: paneConformance, [
				draw.readIsOnlyIfAvailable
					? Member(attribute: "@Received(onlyIfAvailable: true)", label: "session", type: "\(prefix)Session?")
					: Member(attribute: "@Received", label: "session", type: "\(prefix)Session"),
			]),
		] + zip(ownerNames, draw.wrappers).map { name, wrapper in
			let screenType = switch wrapper {
			case .value: screen
			case .instantiator: "Instantiator<\(screen)>"
			case .sendableInstantiator: "SendableInstantiator<\(screen)>"
			case .lazy: "LazilyInstantiated<\(screen)>"
			}
			return declaration(of: name, [instantiated("session", "\(prefix)Session"), instantiated("screen", screenType)])
		}
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		// `Accounts` sees `Palette` only where `Pane` fulfills its protocol, and then no second `Session` is drawn there.
		return [
			module("Screens", screens, dependencies: []),
			module("Palette", palette, dependencies: []),
			module("Accounts", accounts, dependencies: draw.claim == .fulfillsUnrelatedProtocol ? ["Palette", "Screens"] : ["Screens"]),
			module("App", app, dependencies: ["Accounts", "Palette", "Screens"]),
		]
	}

	/// The probes of `draw`’s graph, one for each owner. None names a type that two modules declare.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = "T\(draw.seed)_"
		return zip(ownerNames, draw.wrappers).map { name, wrapper in
			let owner = name.lowercased()
			let screen = switch wrapper {
			case .value: "\(owner).screen"
			case .instantiator, .sendableInstantiator: "\(owner).screen.instantiate()"
			case .lazy: "\(owner).screen.instance"
			}
			let room = "\(screen)\(draw.hasHall ? ".room" : "")"
			let window = switch draw.place {
			case .value: "\(room).window as AnyObject?"
			case .optionalValue: "\(room).window as AnyObject?"
			case .builder, .sendableBuilder: "\(room).windowBuilder.instantiate() as AnyObject?"
			}
			return GraphFuzzerTemplateDraw.ProbePath(
				name: "the window of `\(name)`",
				expression: "{ (root: \(prefix)Root) -> String in let \(owner) = root.\(owner); "
					+ "guard let window = \(window) else { return \"no window\" }; "
					+ "return (window as! \(prefix)Pane).session === \(owner).session ? \"the owner’s session\" : \"another session\" }(\(prefix)Root())",
				expected: draw.claim == .fillsThePlace ? "the owner’s session" : "no window",
			)
		}
	}

	private static let ownerNames = ["Red", "Blue"]

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
