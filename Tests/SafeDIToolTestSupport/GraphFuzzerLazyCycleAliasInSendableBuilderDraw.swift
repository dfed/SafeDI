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

/// The lazy cycle alias draw: a lazy cycle built two ways, whose label is held in a `LazilyInstantiated` that is not
/// `Sendable` and read inside a builder of a `@Sendable` function. `LazyAliasRoot` (app), a root, builds `LazyAliasScreen`
/// by value and `lazyAliasStore: LazilyInstantiated<LazyAliasStore>`, in either order. `LazyAliasStore`, an actor, builds
/// the screen again, lazily or through an `Instantiator` (`ScreenHold`), so the cycle closes on the store whichever path
/// built it first. The screen builds `LazyAliasRow`, an actor, in one of three builders (`RowBuilder`: a plain, a
/// `Sendable` and a `Sendable` erased instantiator); the row builds `LazyAliasCell`, which builds the store lazily, and
/// `LazyAliasNote` of the feature module, and reads the root's store renamed and only if available:
/// `@Received(fulfilledByDependencyNamed: "lazyAliasStore", ofType: LazyAliasStore.self, onlyIfAvailable: true)`, its
/// type spelled in one of five ways (`ReadSpelling`): `LazyAliasStore?`, a typealias, the module-qualified name, a name
/// nested in an enum, or `(any LazyAliasStoring)?`. In a
/// `Sendable` builder the wrapper may not cross into the row's function, so the screen's function takes what the row
/// reads; a tool that reads the wrapper inside the builder refuses the graph. The row's two built properties come in
/// either order, and in half the graphs the root and the screen generate mocks too, public in half of those. In half the
/// graphs `LazyAliasMid`, which the root builds and which receives the root's wrapper, builds the screen in the root's
/// place (`screenBuiltBeneathReceiver`). Where the builder is `Sendable`, a second holder may build the screen or the store
/// again (`SecondHolder`): a class depot the root holds lazily holds the screen lazily, and its row reads the root's
/// store too; where the depot is an actor, or a hub holds the store again, the closure that builds the screen captures the
/// root's wrapper and would be sent to an actor's initializer, and the tool refuses the graph as the line, 2.4.5 and 2.4.6
/// do (2.4.5's code for the hub does not compile). Every type's name starts with
/// `S<seed>_` (`typePrefix`), so that the comparator compiles many seeds' graphs into one batch.
///
/// The tool runs on the modules as Bazel runs it (`.moduleInfo`) in half the graphs, and as the SwiftPM plugin does
/// (`.swiftPackagePlugin`) in the rest.
///
/// The read is probed from `LazyAliasRoot()`, and from `LazyAliasRoot.mock()` where mocks are generated (and through the
/// depot's screen where a class depot holds one), through
/// the row's `nonisolated` accessor `probedAlias`: 2.4.5's generated code hands the row the instance of the root's
/// `lazyAliasStore`, which the probe compares by identity with `node0.lazyAliasStore.instance`. Where the store builds
/// the screen through an `Instantiator`, 2.4.5 and 2.4.6 refuse the graph with the line's refusal ("cannot be received
/// inside a `@Sendable` function"), so no release shows the read; the probe expects what the Manual's "`@Received`"
/// says, the object of the label's nearest declaration above the row, the root's store, as 2.4.5 reads it where the
/// store builds the screen lazily. Where mocks are generated, `LazyAliasScreen.mock()`'s row is probed too: no parent of
/// that mock provides the label, so the row reads `nil`, as the Manual's "`@Received`" says of a read only if available.
///
/// The axes of the shape matrix, each drawn or argued:
/// - Declaration order: drawn (`rootDeclaresScreenFirst` in the root, `rowDeclaresReadFirst` in the row).
/// - A type reached under two parents: drawn in every graph, since the screen is built by the root and again by the
///   store, and the store by the root and again by the cell; a third parent of the screen (a depot) or of the store (a
///   hub) is drawn too (`SecondHolder`). The parent that provides no label, the screen's own mock, is probed.
/// - The owner of the label: drawn, the root instantiating it, or `LazyAliasMid` receiving it from the root and building
///   the screen beneath it (`screenBuiltBeneathReceiver`).
/// - An actor between the label's declaration and the `Sendable` builder, sent a closure that reads the wrapper's
///   instance: drawn (`SecondHolder.depotActor`, `.hub`), refused as the line refuses it; a class there is drawn beside it
///   (`.depotClass`).
/// - Mocks: drawn, internal and public (`mocksArePublic`), with production in every graph.
/// - Integrations: both are drawn, `.moduleInfo` as Bazel and Tuist run the tool in half the graphs and
///   `.swiftPackagePlugin` in the rest.
/// - The type's own property versus the tree's: drawn in every graph, since the cell beneath the row builds a store of
///   its own while the row reads the root's.
/// - The spelling of the property's type: the five spellings the tool and 2.4.5 accept are drawn (`ReadSpelling`). A
///   generic type (`Box<LazyAliasStore>?`), a closure, a `@Sendable` closure, an optional closure or a tuple of the store
///   is a type that cannot hold the `LazyAliasStore` the read is `ofType:`, so the code 2.4.5 and the tool generate for
///   it does not compile alike ("cannot assign value of type 'LazyAliasStore?'"), the user's error, which
///   `outcomes_doNotCompile_whenTheRowSpellsItsReadAsATypeThatCannotHoldTheStore` shows; `Optional<LazyAliasStore>` is a
///   macro error ("must be optional, spelled with `?`"), which no tool run sees.
/// - The fixed shape's neighbouring cases: the plain `Instantiator` of the row beside the two `Sendable` builders, and
///   both holds of the screen in the store, are drawn beside the fixed one (`isTheFixShape`).
///
/// Cells not drawn, each with its reason:
/// - A read of the store on the path that begins at the store itself (`node0.lazyAliasStore.instance`'s screen's row): the
///   store and the row are actors, and the screen is not `Sendable`, so no synchronous probe reaches that row; the
///   hand-written tests of `SafeDIToolLazyCycleSendableValueParameterTests` compare that path's code whole.
/// - The renamed read required, not only if available: the tool rejects it, as 2.4.5 does ("Dependency cycle: ... which
///   is still being built when `LazyAliasRow` is built"), since the store's own path builds the row while the store is
///   being built.
/// - The wrapper read under its own label, `@Received(onlyIfAvailable: true)` of `LazilyInstantiated<LazyAliasStore>?`:
///   in a `Sendable` builder the tool rejects it, as 2.4.5 does ("cannot be received inside a `@Sendable` function"); in
///   a plain one 2.4.5's code does not compile either, since the actor's initializer takes a wrapper that is not
///   `Sendable` ("sending 'lazyAliasStore' risks causing data races").
/// - The store, the screen or the cell in the feature module, or a reader beneath a feature type: the cycle runs through
///   the root's module, and a module cannot import the module that imports it, so no type of `Feature` can name the store
///   or build a type that reads it; the read crosses the module boundary through `LazyAliasNote` only.
/// - A position inside a fill: the shape has no seam, and its public mocks fill no seam's hole, so no fill exists in the
///   shape.
/// - An owner that forwards the store (`@Forwarded`, built through an `Instantiator`): the line refuses the root ("cannot
///   yet generate code ... (notLaidOut)") with this fix and without it, where 2.4.5 compiles it, a cause of its own in the
///   work queue (`lz-alias-forwarded-owner`); it joins the draw with that cause's fix. An owner instantiated only if
///   available does not exist: `@Instantiated` has no such form.
/// - The store held through an `Instantiator` or a `SendableInstantiator`: no lazy wrapper's instance is read, so the fix
///   never meets it (`NodeRecords.crossesIntoSendableFunction(_:)` asks for a `LazilyInstantiated`); the tool writes the
///   line's code for it, which 2.4.5 also compiles, and all three refuse its mock alike ("is hidden in chain").
/// - The row reading the other wrapper (`ofType: SendableLazilyInstantiated<LazyAliasStore>.self`): a dependency of
///   another type than the declaration, which the fix never reads; the tool, the line and 2.4.5 compile its production
///   code alike and refuse its mock alike.
/// - A second holder beside a plain `Instantiator` of the row: no `@Sendable` function is built, so no wrapper crosses
///   into one and the fix never meets it; the row captures the wrapper as on the line.
/// - `SendableLazilyInstantiated` for the store: a `Sendable` wrapper crosses into the `@Sendable` function as 2.4.5
///   passes it, so the fix never meets it.
/// - The row as a class: a type a `Sendable` builder builds must be `Sendable`, and the row holds the cell, which holds a
///   wrapper that is not, so only an actor fits without `@unchecked Sendable`.
/// - The store holding the screen by value: the screen's function then already takes the store from the store's own
///   function before the row's builder hands it on, a path of the records' code apart from the fixed one, which
///   `generate_passesLazyWrappersInstanceInTreeAndMock_whenStoreBuildsScreenByValueAndRowReadsStoreInsideSendableBuilder`
///   compares whole; its probe reads the root's store as the drawn holds do.
/// - Mocks beside a plain `Instantiator` of the row: the root's mock is refused ("mock built after records refused
///   (notLaidOut)") on the line and with this fix alike, where 2.4.5 compiles it, a cause of its own in the work queue
///   (`lz-alias-mock-plain`, Tests/GraphFuzzerFindings.md); the plain builder is drawn without mocks, and its mock
///   joins the draw with that cause's fix.
/// - The cycle built one way (the root not building the screen): every row is built beneath a store still being built
///   and reads `nil`, so no function takes the wrapper's value; no synchronous probe reaches such a row, and
///   `generate_passesNilInTreeAndMock_whenLazyCycleBuiltOneWayReadsWrapperInsideSendableBuilder` compares its code whole.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is its own
/// (`GraphFuzzerLazyCycleAliasInSendableBuilderOracle`): what each row reads follows from the draw alone: the store the
/// root built.
enum GraphFuzzerLazyCycleAliasInSendableBuilderDraw {
	/// "LzCyAlSB" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C7A4379416C5342

	/// How `LazyAliasScreen` builds `LazyAliasRow`.
	enum RowBuilder: CaseIterable, Equatable {
		case instantiator
		case sendableInstantiator
		case sendableErasedInstantiator

		/// The property's attribute in `LazyAliasScreen`: an erased instantiator names the type it builds.
		func attribute(prefix: String) -> String {
			switch self {
			case .sendableErasedInstantiator:
				"@Instantiated(fulfilledByType: \"\(prefix)LazyAliasRow\")"
			case .instantiator, .sendableInstantiator:
				"@Instantiated"
			}
		}

		func spelling(of type: String) -> String {
			switch self {
			case .instantiator:
				"Instantiator<\(type)>"
			case .sendableInstantiator:
				"SendableInstantiator<\(type)>"
			case .sendableErasedInstantiator:
				"SendableErasedInstantiator<(), \(type)>"
			}
		}

		/// Whether the builder's function is `@Sendable`, so that a wrapper that is not `Sendable` may not cross into it.
		var isSendable: Bool {
			switch self {
			case .instantiator:
				false
			case .sendableInstantiator, .sendableErasedInstantiator:
				true
			}
		}
	}

	/// How `LazyAliasStore` builds `LazyAliasScreen`.
	enum ScreenHold: CaseIterable, Equatable {
		case lazy
		case instantiator
	}

	/// What, beside the root and the store, builds the screen or the store again on a path of its own from the root.
	enum SecondHolder: CaseIterable, Equatable {
		case none
		/// `LazyAliasDepot`, a class the root holds lazily, holds the screen lazily: the row beneath it reads the root's store.
		case depotClass
		/// The same depot as an actor: the closure that builds its screen reads the root's store wrapper's instance, so it
		/// captures the wrapper, which is not `Sendable`, and is sent to the actor's initializer. The tool refuses the graph
		/// with the line's refusal, as 2.4.5 and 2.4.6 do.
		case depotActor
		/// `LazyAliasHub`, a class the root builds, holds the store again lazily under a label of its own: the store's
		/// screen beneath it is built in a closure sent to the store's initializer, an actor's, which reads the root's store
		/// wrapper's instance, so the tool refuses the graph as above (2.4.5's code for it does not compile).
		case hub

		/// Whether the tool refuses the graph: an actor's initializer would be sent a closure that captures the root's
		/// wrapper.
		var sendsWrapperToActor: Bool {
			switch self {
			case .none, .depotClass:
				false
			case .depotActor, .hub:
				true
			}
		}
	}

	/// How the row spells the type of its read.
	enum ReadSpelling: CaseIterable, Equatable {
		/// `LazyAliasStore?`.
		case plain
		/// `LazyAliasStoreAlias?`, where `typealias LazyAliasStoreAlias = LazyAliasStore`.
		case typeAlias
		/// `App.LazyAliasStore?`.
		case moduleQualified
		/// `LazyAliasNamespace.LazyAliasStore?`, a typealias nested in an enum.
		case nested
		/// `(any LazyAliasStoring)?`, a protocol the store conforms to.
		case existential

		func spelling(prefix: String) -> String {
			switch self {
			case .plain:
				"\(prefix)LazyAliasStore?"
			case .typeAlias:
				"\(prefix)LazyAliasStoreAlias?"
			case .moduleQualified:
				"App.\(prefix)LazyAliasStore?"
			case .nested:
				"\(prefix)LazyAliasNamespace.LazyAliasStore?"
			case .existential:
				"(any \(prefix)LazyAliasStoring)?"
			}
		}
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// Whether `LazyAliasRoot` declares the screen before the store.
		let rootDeclaresScreenFirst: Bool
		/// How the screen builds the row.
		let rowBuilder: RowBuilder
		/// How the store builds the screen.
		let screenHold: ScreenHold
		/// How the row spells the type of its read.
		let readSpelling: ReadSpelling
		/// Whether the row declares its read before the properties it builds.
		let rowDeclaresReadFirst: Bool
		/// Whether the root and the screen generate mocks.
		let generatesMocks: Bool
		/// Whether the mocks are public (`generateMock: .public`).
		let mocksArePublic: Bool
		/// What builds the screen or the store again on a path of its own.
		let secondHolder: SecondHolder
		/// Whether the root's screen is built by `LazyAliasMid`, which the root builds and which receives the root's
		/// `lazyAliasStore` wrapper, rather than by the root itself.
		let screenBuiltBeneathReceiver: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// Whether this is the shape of the fix: the shape whose graphs fail with the fix reverted.
		var isTheFixShape: Bool {
			rowBuilder.isSendable && !secondHolder.sendsWrapperToActor
		}
	}

	/// A read of one probe: its name, its expression, and what it reads by the draw.
	struct ProbePath: Equatable {
		let name: String
		let expression: String
		let expected: String
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		// The fix's shape, a `Sendable` builder, in two graphs of three.
		let rootDeclaresScreenFirst = random.percentChance(50)
		let rowBuilder = random.element(of: RowBuilder.allCases)
		let screenHold = random.element(of: ScreenHold.allCases)
		let readSpelling = random.element(of: ReadSpelling.allCases)
		let rowDeclaresReadFirst = random.percentChance(50)
		// Mocks beside a plain `Instantiator` of the row are not drawn ("Cells not drawn"); the choice is still taken from the
		// stream, so every other graph is the one its seed named before.
		let generatesMocks = random.percentChance(50) && rowBuilder.isSendable
		let integration: MultiModuleIntegration = random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin
		// Drawn after every choice above, so that each of those is the one its seed named before. A second holder beneath a
		// plain builder is not drawn ("Cells not drawn").
		let mocksArePublic = random.percentChance(50) && generatesMocks
		let secondHolder = random.element(of: SecondHolder.allCases)
		let screenBuiltBeneathReceiver = random.percentChance(50)
		return Draw(
			seed: seed,
			rootDeclaresScreenFirst: rootDeclaresScreenFirst,
			rowBuilder: rowBuilder,
			screenHold: screenHold,
			readSpelling: readSpelling,
			rowDeclaresReadFirst: rowDeclaresReadFirst,
			generatesMocks: generatesMocks,
			mocksArePublic: mocksArePublic,
			secondHolder: rowBuilder.isSendable ? secondHolder : .none,
			screenBuiltBeneathReceiver: screenBuiltBeneathReceiver,
			integration: integration,
		)
	}

	/// The modules of `draw`: `Feature`, and `App`, which depends on it, each in a package of its own, and each with a
	/// `SafeDIConfiguration.swift` that sets `mockConditionalCompilation: nil`.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let store = "\(prefix)LazyAliasStore"
		let lazyStore = Member(attribute: "@Instantiated", label: "lazyAliasStore", type: "LazilyInstantiated<\(store)>")
		let configuration = "import SafeDI\n\n#SafeDIConfiguration(mockConditionalCompilation: nil)\n"
		let feature = "import SafeDI\n\n" + declaration(of: "LazyAliasNote", prefix: prefix, members: [], conformances: ", Sendable")
		let mock = draw.generatesMocks ? (draw.mocksArePublic ? ", generateMock: .public" : ", generateMock: true") : ""
		let screen = Member(attribute: "@Instantiated", label: "lazyAliasScreen", type: "\(prefix)LazyAliasScreen")
		let mid = Member(attribute: "@Instantiated", label: "lazyAliasMid", type: "\(prefix)LazyAliasMid")
		let screenOwner = draw.screenBuiltBeneathReceiver ? mid : screen
		var rootMembers = draw.rootDeclaresScreenFirst ? [screenOwner, lazyStore] : [lazyStore, screenOwner]
		let depotScreen = Member(attribute: "@Instantiated", label: "lazyAliasDepotScreen", type: "LazilyInstantiated<\(prefix)LazyAliasScreen>")
		switch draw.secondHolder {
		case .none:
			break
		case .depotClass, .depotActor:
			rootMembers.append(Member(attribute: "@Instantiated", label: "lazyAliasDepot", type: "LazilyInstantiated<\(prefix)LazyAliasDepot>"))
		case .hub:
			rootMembers.append(Member(attribute: "@Instantiated", label: "lazyAliasHub", type: "\(prefix)LazyAliasHub"))
		}
		let storeScreen = switch draw.screenHold {
		case .lazy:
			Member(attribute: "@Instantiated", label: "lazyAliasScreen", type: "LazilyInstantiated<\(prefix)LazyAliasScreen>")
		case .instantiator:
			Member(attribute: "@Instantiated", label: "lazyAliasScreenBuilder", type: "Instantiator<\(prefix)LazyAliasScreen>")
		}
		let read = Member(attribute: "@Received(fulfilledByDependencyNamed: \"lazyAliasStore\", ofType: \(store).self, onlyIfAvailable: true)", label: "lazyAliasStoreAlias", type: draw.readSpelling.spelling(prefix: prefix))
		let built = [
			Member(attribute: "@Instantiated", label: "lazyAliasCell", type: "\(prefix)LazyAliasCell"),
			Member(attribute: "@Instantiated", label: "lazyAliasNote", type: "\(prefix)LazyAliasNote"),
		]
		// The row's read, handed out of the actor for the probes: the store is an actor, so `Sendable`.
		let accessor = ["    public nonisolated var probedAlias: AnyObject? {", "        lazyAliasStoreAlias", "    }", ""]
		var app = "import Feature\nimport SafeDI\n\n"
		app += "public protocol \(prefix)LazyAliasStoring: Actor {}\n\npublic typealias \(prefix)LazyAliasStoreAlias = \(store)\n\n"
		app += "public enum \(prefix)LazyAliasNamespace {\n    public typealias LazyAliasStore = App.\(store)\n}\n\n"
		app += declaration(of: "LazyAliasRoot", prefix: prefix, members: rootMembers, macro: "@Instantiable(isRoot: true\(mock))")
		app += "\n" + declaration(of: "LazyAliasScreen", prefix: prefix, members: [Member(attribute: draw.rowBuilder.attribute(prefix: prefix), label: "lazyAliasRowBuilder", type: draw.rowBuilder.spelling(of: "\(prefix)LazyAliasRow"))], macro: draw.generatesMocks ? "@Instantiable(\(mock.dropFirst(2)))" : "@Instantiable")
		if draw.screenBuiltBeneathReceiver {
			let receivedStore = Member(attribute: "@Received", label: "lazyAliasStore", type: "LazilyInstantiated<\(store)>")
			app += "\n" + declaration(of: "LazyAliasMid", prefix: prefix, members: [receivedStore, screen], macro: draw.generatesMocks ? "@Instantiable(\(mock.dropFirst(2)))" : "@Instantiable")
		}
		switch draw.secondHolder {
		case .none:
			break
		case .depotClass:
			app += "\n" + declaration(of: "LazyAliasDepot", prefix: prefix, members: [depotScreen])
		case .depotActor:
			app += "\n" + declaration(of: "LazyAliasDepot", prefix: prefix, members: [depotScreen], kind: "actor")
		case .hub:
			app += "\n" + declaration(of: "LazyAliasHub", prefix: prefix, members: [Member(attribute: "@Instantiated", label: "lazyAliasHubStore", type: "LazilyInstantiated<\(store)>")])
		}
		app += "\n" + declaration(of: "LazyAliasStore", prefix: prefix, members: [storeScreen], kind: "actor", conformances: ", \(prefix)LazyAliasStoring")
		app += "\n" + declaration(of: "LazyAliasRow", prefix: prefix, members: draw.rowDeclaresReadFirst ? [read] + built : built + [read], kind: "actor", extraLines: accessor)
		app += "\n" + declaration(of: "LazyAliasCell", prefix: prefix, members: [lazyStore])
		return [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": feature, "SafeDIConfiguration.swift": configuration]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app, "SafeDIConfiguration.swift": configuration], dependencies: ["Feature"]),
		]
	}

	/// The probes of `draw`'s graph: each binds the instances on its path from the root as `node<index>`, and names the
	/// instance the row's read is, by identity.
	static func probePaths(of draw: Draw) -> [ProbePath] {
		let prefix = draw.typePrefix
		func read(_ name: String, root: String) -> ProbePath {
			let statements = [
				"let node0 = \(root)",
				draw.screenBuiltBeneathReceiver ? "let node1 = node0.lazyAliasMid.lazyAliasScreen" : "let node1 = node0.lazyAliasScreen",
				"let node2 = node1.lazyAliasRowBuilder.instantiate()",
				"guard let read = node2.probedAlias else { return \"nil\" }",
				"return read === node0.lazyAliasStore.instance ? \"node0.lazyAliasStore\" : \"other\"",
			]
			return ProbePath(name: name, expression: "{ () -> String in " + statements.joined(separator: "; ") + " }()", expected: "node0.lazyAliasStore")
		}
		// The row beneath the depot's screen, a class's, reads the root's store as the row beneath the root's screen does.
		func readThroughDepot(_ name: String, root: String) -> ProbePath {
			let statements = [
				"let node0 = \(root)",
				"let node1 = node0.lazyAliasDepot.instance",
				"let node2 = node1.lazyAliasDepotScreen.instance",
				"let node3 = node2.lazyAliasRowBuilder.instantiate()",
				"guard let read = node3.probedAlias else { return \"nil\" }",
				"return read === node0.lazyAliasStore.instance ? \"node0.lazyAliasStore\" : \"other\"",
			]
			return ProbePath(name: name, expression: "{ () -> String in " + statements.joined(separator: "; ") + " }()", expected: "node0.lazyAliasStore")
		}
		var roots = [(name: "root", expression: "\(prefix)LazyAliasRoot()")]
		if draw.generatesMocks {
			roots.append((name: "mock root", expression: "\(prefix)LazyAliasRoot.mock()"))
		}
		var paths = [ProbePath]()
		if draw.generatesMocks {
			// The screen's own mock has no store above the row: the row's read of a label no parent provides reads `nil`.
			let statements = [
				"let node0 = \(prefix)LazyAliasScreen.mock()",
				"let node1 = node0.lazyAliasRowBuilder.instantiate()",
				"return node1.probedAlias == nil ? \"nil\" : \"other\"",
			]
			paths.append(ProbePath(name: "screen mock row lazyAliasStoreAlias", expression: "{ () -> String in " + statements.joined(separator: "; ") + " }()", expected: "nil"))
		}
		for root in roots {
			paths.append(read("\(root.name) screen row lazyAliasStoreAlias", root: root.expression))
			if draw.secondHolder == .depotClass {
				paths.append(readThroughDepot("\(root.name) depot screen row lazyAliasStoreAlias", root: root.expression))
			}
		}
		return paths
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, prefix: String, members: [Member], macro: String = "@Instantiable", kind: String = "final class", conformances: String = "", extraLines: [String] = []) -> String {
		let parameters = members.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
		var lines = [macro, "public \(kind) \(prefix)\(type): Instantiable\(conformances) {", "    public init(\(parameters)) {"]
		lines += members.map { "        self.\($0.label) = \($0.label)" }
		lines += ["    }", ""]
		lines += extraLines
		lines += members.map { "    \($0.attribute) public let \($0.label): \($0.type)" }
		lines += ["}", ""]
		return lines.joined(separator: "\n")
	}
}

/// The judge of a graph of `GraphFuzzerLazyCycleAliasInSendableBuilderDraw`, built from the shared oracles alone. The tool generates each module
/// as Bazel does (`.moduleInfo`); the shared compile check (`verifyModulesCompile`) compiles each module with its
/// generated code, with `-package-name`, `ExistentialAny` enabled and the verifier's warning filter, so that generated
/// code that does not compile, or draws a warning its fixture does not, fails the graph; and the shared value comparator
/// (`DifferentialValueOracle.compare(graphs:)`) runs every probe of every graph that compiled in one batch, each a pair of
/// the probe and the `String` the draw says it reads, so that a batch costs one compile of each module and one link.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerLazyCycleAliasInSendableBuilderOracle {
	/// How a graph fared: accepted and judged sound, accepted and not judged, or the first way it failed.
	enum Outcome: Equatable {
		case passed
		/// The tool accepts the graph, and nothing compiled it or judged what it builds: compile verification is off.
		case valuesNotJudged
		case rejected(causeLine: String)
		case generatedCodeDoesNotCompile(causeLine: String)
		case generatedCodeDrawsWarning(causeLine: String)
		case probesDoNotRun(causeLine: String)
		case readsOtherValues(causeLine: String)
		/// The graph compiled and has no probe, so nothing judged what it builds: it neither passes nor counts toward a
		/// judged floor, and one such graph does not stop the rest of a draw.
		case noProbes

		/// Whether the oracle compared what the graph builds with the draw.
		var isJudged: Bool {
			switch self {
			case .passed, .readsOtherValues:
				true
			case .valuesNotJudged, .rejected, .generatedCodeDoesNotCompile, .generatedCodeDrawsWarning, .probesDoNotRun, .noProbes:
				false
			}
		}
	}

	/// Whether the tool accepts `draw`'s graph, without compiling anything.
	static func isAccepted(_ draw: GraphFuzzerLazyCycleAliasInSendableBuilderDraw.Draw) async throws -> Bool {
		try await generation(of: Graph(name: "lazy cycle alias seed \(draw.seed)", modules: GraphFuzzerLazyCycleAliasInSendableBuilderDraw.modules(of: draw), integration: draw.integration, probePaths: [])).isAccepted
	}

	/// One graph to judge: its name, its modules, and its probes with what each reads.
	struct Graph {
		let name: String
		let modules: [ModuleFixture]
		var integration: MultiModuleIntegration = .moduleInfo
		let probePaths: [GraphFuzzerLazyCycleAliasInSendableBuilderDraw.ProbePath]
	}

	/// Judges each of `draws`' graphs, in the order of `draws`, by the probes `probePaths` gives. Where compile
	/// verification is disabled, a graph the tool accepts is `.valuesNotJudged`.
	/// - Parameters:
	///   - probePaths: The probes of a draw, by default the draw's own; the check that the value comparison can fail
	///     passes probes that expect what no graph reads.
	///   - editingGeneratedCode: An edit of each generated file before anything compiles it, by default none; the checks
	///     that the compile can fail pass one that breaks the code or adds a warning.
	static func outcomes(
		of draws: [GraphFuzzerLazyCycleAliasInSendableBuilderDraw.Draw],
		probePaths: (GraphFuzzerLazyCycleAliasInSendableBuilderDraw.Draw) -> [GraphFuzzerLazyCycleAliasInSendableBuilderDraw.ProbePath] = GraphFuzzerLazyCycleAliasInSendableBuilderDraw.probePaths(of:),
		editingGeneratedCode: @escaping @Sendable (String) -> String = { $0 },
	) async throws -> [Outcome] {
		try await outcomes(of: draws.map { Graph(name: "lazy cycle alias seed \($0.seed)", modules: GraphFuzzerLazyCycleAliasInSendableBuilderDraw.modules(of: $0), integration: $0.integration, probePaths: probePaths($0)) }, editingGeneratedCode: editingGeneratedCode)
	}

	/// Judges each of `graphs`, in their order, as `outcomes(of:probePaths:editingGeneratedCode:)` judges a draw's.
	static func outcomes(of graphs: [Graph], editingGeneratedCode: @escaping @Sendable (String) -> String = { $0 }) async throws -> [Outcome] {
		let generations = try await GraphFuzzerOracle.valuesInOrder(of: graphs, concurrent: ProcessInfo.processInfo.activeProcessorCount) { graph in
			try await generation(of: graph, editingGeneratedCode: editingGeneratedCode)
		}
		var outcomes = [Outcome?](repeating: nil, count: graphs.count)
		var accepted = [(index: Int, modules: [GeneratedModule])]()
		for (index, generation) in generations.enumerated() {
			switch generation {
			case let .rejected(causeLine):
				outcomes[index] = .rejected(causeLine: causeLine)
			case let .accepted(modules):
				accepted.append((index, modules))
			}
		}
		guard compileVerificationIsEnabled else {
			return outcomes.map { $0 ?? .valuesNotJudged }
		}
		// One compile of each module for every graph of one layout; a graph's files carry its index (`g<index>_`).
		var compiled = [(index: Int, modules: [GeneratedModule])]()
		for batch in Dictionary(grouping: accepted, by: { $0.modules.map(\.layout) }).values.sorted(by: { $0[0].index < $1[0].index }) {
			for (index, outcome) in try await compileOutcomes(of: batch) {
				if let outcome {
					outcomes[index] = outcome
				} else if let graph = batch.first(where: { $0.index == index }) {
					compiled.append(graph)
				}
			}
		}
		compiled.sort { $0.index < $1.index }
		// A graph with no probe compiled, and nothing compares what it builds.
		for graph in compiled where graphs[graph.index].probePaths.isEmpty {
			outcomes[graph.index] = .noProbes
		}
		compiled.removeAll { graphs[$0.index].probePaths.isEmpty }
		let valueGraphs = compiled.map { graph in
			DifferentialValueGraph(
				name: graphs[graph.index].name,
				path: DifferentialValuePath(modules: graph.modules.map { $0.valueModule(prefix: "") }),
				probePairs: graphs[graph.index].probePaths.map { DifferentialValueProbePair(name: $0.name, featureExpression: $0.expression, knownRightExpression: "\"\($0.expected)\"") },
			)
		}
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		let comparisons = try await DifferentialValueOracle.compare(graphs: valueGraphs, filesToDelete: &filesToDelete) ?? []
		for (graph, comparison) in zip(compiled, comparisons) {
			outcomes[graph.index] = try outcome(of: comparison.result, probePaths: graphs[graph.index].probePaths)
		}
		return outcomes.map { $0 ?? .valuesNotJudged }
	}

	/// One module of an accepted graph: its fixture's files and the code generated for it, both by file name.
	private struct GeneratedModule: Sendable {
		let name: String
		let packageName: String
		let dependencies: [String]
		let fixtureFiles: [String: String]
		let generatedFiles: [String: String]

		/// What a batch of graphs must share to compile together: each module's name, package and dependencies.
		var layout: String {
			"\(name) \(packageName) \(dependencies.joined(separator: ","))"
		}

		/// The module for the value comparator, its files' names starting with `prefix`.
		func valueModule(prefix: String) -> DifferentialValueModule {
			DifferentialValueModule(
				name: name,
				packageName: packageName,
				dependencyModuleNames: dependencies,
				fixtureFiles: Dictionary(fixtureFiles.map { (prefix + $0.key, $0.value) }, uniquingKeysWith: { first, _ in first }),
				generatedFiles: Dictionary(generatedFiles.map { (prefix + $0.key, $0.value) }, uniquingKeysWith: { first, _ in first }),
			)
		}
	}

	/// What the tool made of one graph: the error it reported, or each module's files and generated code.
	private enum Generation: Sendable {
		case rejected(causeLine: String)
		case accepted([GeneratedModule])

		var isAccepted: Bool {
			switch self {
			case .rejected:
				false
			case .accepted:
				true
			}
		}
	}

	private static func generation(of graph: Graph, editingGeneratedCode: (String) -> String = { $0 }) async throws -> Generation {
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		let output: MultiModuleTestOutput
		do {
			// The batched compile check below compiles the generated code as the tool's own would, and the edit of the checks
			// that it can fail applies before it.
			output = try await executeSafeDIToolMultiModuleTest(modules: graph.modules, integration: graph.integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		} catch let error as SafeDIToolMultiModuleTestError {
			return .rejected(causeLine: causeLine(of: error.description))
		}
		return try .accepted(graph.modules.map { module in
			let sourceDirectory = output.fixtureRoot.appendingPathComponent(module.packageName).appendingPathComponent("Sources").appendingPathComponent(module.name)
			var fixtureFiles = [String: String]()
			for fileName in try FileManager.default.contentsOfDirectory(atPath: sourceDirectory.path) where fileName.hasSuffix(".swift") {
				fixtureFiles[fileName] = try String(contentsOf: sourceDirectory.appendingPathComponent(fileName), encoding: .utf8)
			}
			return GeneratedModule(
				name: module.name,
				packageName: module.packageName,
				dependencies: module.dependencies,
				fixtureFiles: fixtureFiles,
				generatedFiles: (output.modules[module.name]?.generatedFiles ?? [:]).mapValues(editingGeneratedCode),
			)
		})
	}

	/// Compiles `batch`, graphs of one layout, with the shared compile check (`verifyModulesCompile`): each module of every
	/// graph in one compile, with `-package-name`, `ExistentialAny` and the verifier's warning filter. A warning is its
	/// graph's by the prefix of its file's name. When the batch does not compile, each graph is compiled alone, so that a
	/// failure is its own graph's.
	/// - Returns: Each graph's outcome by its index: `nil` for one that compiled without a warning in its generated code.
	private static func compileOutcomes(of batch: [(index: Int, modules: [GeneratedModule])]) async throws -> [(Int, Outcome?)] {
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		let directory = TestTemporaryDirectory.root.appendingPathComponent("lazy-cycle-alias-draw-\(UUID().uuidString)")
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		filesToDelete.append(directory)
		var sources = [ModuleCompileSources]()
		for (moduleIndex, module) in batch[0].modules.enumerated() {
			var inputFiles = [URL]()
			var generatedFiles = [String: String]()
			for graph in batch {
				let prefixed = graph.modules[moduleIndex].valueModule(prefix: "g\(graph.index)_")
				for (fileName, content) in prefixed.fixtureFiles.sorted(by: { $0.key < $1.key }) {
					let file = directory.appendingPathComponent(module.name).appendingPathComponent(fileName)
					try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
					try content.write(to: file, atomically: true, encoding: .utf8)
					inputFiles.append(file)
				}
				generatedFiles.merge(prefixed.generatedFiles) { first, _ in first }
			}
			sources.append(ModuleCompileSources(
				moduleName: module.name,
				packageName: module.packageName,
				dependencyModuleNames: module.dependencies,
				inputSwiftFiles: inputFiles,
				generatedFiles: generatedFiles,
				activeCompilationConditions: [],
				mockConditionalCompilation: nil,
			))
		}
		guard let compilation = try await verifyModulesCompile(sources, recordsIssues: false, passedCheckCache: nil, filesToDelete: &filesToDelete) else {
			return batch.map { ($0.index, .valuesNotJudged) }
		}
		guard let failure = compilation.failure else {
			return batch.map { graph in
				let prefix = "g\(graph.index)_"
				let warnings = compilation.modules.lazy.compactMap { module in
					module.generatedCodeWarnings.first(where: { $0.contains("/" + prefix) || $0.hasPrefix(prefix) }).map { "\(module.moduleName): " + causeLine(of: $0) }
				}
				if let warning = warnings.first {
					return (graph.index, .generatedCodeDrawsWarning(causeLine: warning))
				} else {
					return (graph.index, nil)
				}
			}
		}
		guard batch.count > 1 else {
			// Fixture source that does not compile on its own is the draw's error, not the generator's.
			guard case let .inputsFailedOnTheirOwn(result) = failure.failure else {
				return [(batch[0].index, .generatedCodeDoesNotCompile(causeLine: "\(failure.moduleName): " + causeLine(of: firstErrorLine(of: failure.result.stderr + failure.result.stdout))))]
			}
			throw GraphFuzzerInfrastructureError(description: "The fixture of graph \(batch[0].index) does not compile on its own: " + firstErrorLine(of: result.stderr + result.stdout))
		}
		var outcomes = [(Int, Outcome?)]()
		for graph in batch {
			try await outcomes += compileOutcomes(of: [graph])
		}
		return outcomes
	}

	/// The outcome of one graph's comparison, whose pairs are `probePaths`' probes beside what the draw says each reads.
	private static func outcome(of result: Result<DifferentialValueComparison, DifferentialValueOracleError>, probePaths: [GraphFuzzerLazyCycleAliasInSendableBuilderDraw.ProbePath]) throws -> Outcome {
		switch result {
		case let .success(comparison):
			guard let difference = comparison.differences.first else { return .passed }
			let expected = probePaths.first { $0.name == difference.probe }?.expected ?? "(no probe)"
			return .readsOtherValues(causeLine: "\(difference.probe): reads \(difference.feature) where the draw reads \(expected)")
		case let .failure(error):
			switch error.stage {
			case let .compilingModule(moduleName):
				return .generatedCodeDoesNotCompile(causeLine: "\(moduleName): " + causeLine(of: firstErrorLine(of: error.description)))
			case .compilingProbes, .runningProbes:
				return .probesDoNotRun(causeLine: causeLine(of: firstErrorLine(of: error.description)))
			case .locatingBuildArtifacts, .compilingRuntime:
				throw error
			}
		}
	}

	/// The first line of `details`, with every path cut to its file name, so that it names no directory of one run.
	static func causeLine(of details: String) -> String {
		String(details.prefix { $0 != "\n" })
			.replacingOccurrences(of: #"\S*/([^/\s]+\.swift)"#, with: "$1", options: .regularExpression)
			// The batched compile's names of one graph's files (`g<index>_`).
			.replacingOccurrences(of: #"(^|[\s_/])g[0-9]+_"#, with: "$1", options: .regularExpression)
	}

	/// The first line of `output` that reports an error, or its first line where none does.
	private static func firstErrorLine(of output: String) -> String {
		let lines = output.components(separatedBy: "\n")
		return lines.first { $0.contains("error:") } ?? lines.first { !$0.isEmpty } ?? ""
	}

	private static func deleting(_ files: [URL]) {
		for file in files {
			try? FileManager.default.removeItem(at: file)
		}
	}
}
