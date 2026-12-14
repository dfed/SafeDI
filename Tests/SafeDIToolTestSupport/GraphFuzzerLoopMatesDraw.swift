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

/// The loop mates draw, built from the template (`GraphFuzzerTemplateDraw`): a loop member reached through a builder of
/// the loop builds its own copies of the loop's builders and of a value its mate receives.
///
/// `Root` builds `Screen`'s and `Panel`'s builders and a `Badge`. `Screen` receives `panelBuilder` and `badge`, and builds
/// a `Child`, which builds its own `Badge` and `Screen`'s builder again (or, in about a quarter of the graphs each,
/// receives them) and, in half the graphs, receives `panelBuilder` too. `Panel` receives `screenBuilder` and `badge`, and builds a `Row`, which builds its own `Badge`, `screenBuilder`
/// and `panelBuilder`. A `Screen` that `Row`'s `screenBuilder` builds must read `Row`'s `panelBuilder` and `badge`, not
/// `Root`'s. The line found no statement building that `Screen` in `Row`'s body (it is entered only through `Row`'s
/// `_received` function), so it laid the `Screen` out in the root's body, where its received functions are the root's:
/// `Row`'s `Screen` got `Root`'s `Panel` and `Badge`. 2.4.5 declares that `Screen`'s function inside `Row`'s.
///
/// The loop's types live in the feature module in half the graphs, and in the app module with `Root` in the rest
/// (`Badge` always in the feature module). The tool runs as Bazel runs it (`.moduleInfo`) in half the graphs, and as the
/// SwiftPM plugin does in the rest.
///
/// The axes of the shape matrix, each drawn or argued:
/// - Declaration order: drawn (`rootReversed`, `screenReversed`, `childReversed`, `panelReversed`, `rowReversed`
///   reverse each type's properties). The order of the types in a file is argued: the tool reads each type's
///   declaration by its name and builds every tree from the root, and generated code never depends on the order of
///   declarations ("What may follow names", `CLAUDE.md`); `buildingSite(of:memberSet:)` reads the statements and call
///   sites of the built layout.
/// - A type reached under two parents: drawn. `Screen` is built by `Root`, by `Row` and, where it builds its own
///   `screenBuilder`, by `Child`; `Panel` by `Root` and by `Row`; `Badge` by `Root`, `Row` and, where it builds its own,
///   `Child`. Each reads the declarations of the scope it is built in.
/// - The type's own property versus the tree's: drawn. `Row` builds its own `badge` and `panelBuilder` where the fix's
///   shape has them, and receives them from above in the rest (`rowBuildsOwnBadge`, `rowBuildsOwnPanelBuilder`).
///   `Child` receives `badge` and `screenBuilder` from above in about a quarter of the graphs each
///   (`childReceivesBadge`, `childReceivesScreenBuilder`) and builds its own in the rest. `Row` receiving
///   `screenBuilder` is argued: `Row` then builds no `Screen`, so no loop member builds the loop's `Screen` again in
///   its own body, the call `buildingSite(of:memberSet:)` places; that is not the fix's shape. `Screen`, `Panel` or
///   `Child` building its own copy of a loop builder or of `badge` it now receives is argued: a second member that
///   builds the loop again is drawn (`Child` builds its own `screenBuilder` and `badge` in most graphs, beside `Row`),
///   and which member does it changes the names in the loop, which the fix does not read, not the shape of the calls it
///   places.
/// - Wrapper kinds: drawn. `Panel` holds `Row` by value in a fifth of the graphs and in each of the six builder and
///   lazy wrappers in the rest (`panelRowWrapper`, each `Sendable` where the types are); the loop's builders
///   (`screenBuilder`, `panelBuilder`) are plain or erased (`loopWrapper`, each `Sendable` where the types are). A
///   `Sendable` graph of the fix's shape where `Child` builds its own `screenBuilder` is refused today ("production
///   root tree (kind notLaidOut)", "seam own root tree (not laid out)" beneath a seam, or "seam-world root tree (kind
///   notLaidOut)" in a fill) on the line with the fix and without it, where 2.4.5 generates it, board cause
///   loopmates-sendable; where its loop builders are received only if available it may generate instead and pass a
///   builder `nil` (seed 13), board cause renamed-onlyIfAvailable-nil-at-hub: the tests' `knownIssues`. The `Sendable`
///   half's wrappers are judged only where a seed of it generates (seeds 1 and 23, where `Child` receives
///   `screenBuilder`); the rest of it waits on that known issue, whose fix moves the entries and then judges each
///   `Sendable` wrapper. The `Sendable` half is drawn so that its fix fails
///   `outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds` until it moves the entries; the fix's shape is judged in its
///   plain half (14 graphs of the floor). A holder of a loop builder in another wrapper kind than the other holders is
///   argued: `Screen` and `Panel` are each built beneath the top and beneath `Row`, so one receive must match both
///   holders, and a run of `Row` holding `panelBuilder` erased where the top holds it plain is refused on the line and
///   by 2.4.5 alike ("Give `panelBuilder: ErasedInstantiator<(), Panel>` on `Row` a different label"). A receiver that
///   takes the instance (`panel: Panel`) where every holder keeps a builder is refused as an unfulfilled `@Received` on
///   the line and by 2.4.5 alike. `badge` held in a builder or lazy wrapper is argued: `buildingSite(of:memberSet:)`
///   places only the calls between the loop's members, and `badge` is a value they read, not a member. `Child` holding
///   `screen: Screen` by value, closed through `Screen`'s builder of `Child`, is argued from a run: on the line it
///   generates the values 2.4.5 does, in both modes of the value kit. The top holding `screen` or `panel` by value is
///   refused on the line and by 2.4.5 alike: `Screen`'s and `Panel`'s receives of the builders then have no provider
///   ("Declare `@Instantiated let panelBuilder: Instantiator<Panel>` on `Root` or on another type in the chain").
///   `Screen`'s `childBuilder` is the same kind of edge as `Panel`'s `rowBuilder`, a member built by a mate through a
///   wrapper, whose seven wrappers are drawn. `Host`'s hole and `Root`'s `host` are held by value: their wrapper
///   changes how `Root` calls into `Host`'s tree or its fill, not the layout inside the body where the fix places the
///   loop's calls. A `Sendable` wrapper in a type that is not `Sendable` is a spelling of the wrapper, which the fix
///   does not read.
/// - A loop builder lazy: argued. A lazy `Screen` built inside its own subtree is a cycle of instances that no
///   instantiator closes, which the tool rejects.
/// - A loop builder's type held by value, where every other holder keeps the builder: argued, a known issue. `Row`
///   holding `screen: Screen` by value is refused ("production root tree (kind notLaidOut)") on the line with the fix and
///   without it, where 2.4.5 generates it; board cause loopmates-row-holds-screen. Every holder by value is a cycle of
///   instances the tool rejects.
/// - A wrapper that is not `Sendable` stored in a `Sendable` type: argued, a Swift error, not a SafeDI input.
/// - Receive kinds: drawn. Every type that builds `badge` declares it `@Instantiated(onlyIfAvailable: true)` as
///   `Badge?` in about a third of the graphs (`badgeDeclaredOnlyIfAvailable`), and every receiver receives it
///   `@Received(onlyIfAvailable: true)` as `Badge?` in about a third, independently (`receivesBadgeOnlyIfAvailable`),
///   so a required `Badge?` receive beneath an only-if-available declaration and an only-if-available receive beneath a
///   required one are both drawn. Every receiver of the loop's builders (`Screen`'s, `Child`'s and a receiving `Row`'s
///   `panelBuilder`, `Panel`'s and a receiving `Child`'s `screenBuilder`) receives it `@Received(onlyIfAvailable:
///   true)` as an optional of its wrapper in about three tenths (`receivesBuildersOnlyIfAvailable`); a probe steps
///   through it with `!`. A builder declared only if available is argued: the macro rejects
///   `@Instantiated(onlyIfAvailable: true)` on a SafeDI wrapper (`InjectableMacro`,
///   `onlyIfAvailableInstantiatedWrapper`). A renamed receive is argued: the fix decides where a member's function is
///   declared from the call its `_received` function returns (`buildingSite(of:memberSet:)`), and reads no receive's
///   label; what a received label resolves to is the function's place, which the drawn receives probe. An erased
///   receive under its own label, or not only if available, is a macro error. A required receive of `T?` where the
///   provider builds `T` by value is an unsupported shape ("Unsupported shapes get no test or draw", `test-design.md`).
/// - The spelling of the types: plain and `Sendable` (`isSendable`), drawn. Another spelling is argued: the fix reads
///   statements and call sites, never a type's text.
/// - Two readers of `panelBuilder` beneath `Screen`: drawn (`childReceivesPanelBuilder`), the neighbour the hand test
///   `…_whenTwoMatesReceiveTheBuilderItMakesAgain` covers.
/// - The boundary type itself and beneath it: drawn. Where the loop is in the feature module, `Screen` and `Panel` are
///   the types `Root` (app) builds across the boundary, and the loop's members are beneath them.
/// - Beneath a seam: drawn (`top == .seam`). A seam `Host` (`generateDependencyTree: true`), declared beside the loop
///   (in the feature module, called across the boundary, where the loop is there), builds the loop's builders and
///   `badge`, and `Root` builds `Host`. The seam's own tree lays the loop out with the fixed code.
/// - Inside a fill: drawn (`top == .fill`, where the loop is in the feature module). `Host` instantiates `any
///   Dashboarding`, a hole only the app module fulfills (`Dashboard`, `fulfillingAdditionalTypes`), and the fill
///   `Root`'s code builds for it lays out `Dashboard`, which builds the loop's builders and `badge`. A fill where `Row`
///   receives `badge` and builds its own `panelBuilder`, and `Child` builds its own values, is argued from a run of an
///   earlier draw of it (seed 42 before `Child` received its values): it is refused there ("seam-world root tree (kind
///   notLaidOut)") on the line with the fix and without it, where 2.4.5 generates it: a known issue, board cause
///   loopmates-fill-received.
/// - Both integrations: drawn (`integration`), and each fix shape, the fill and the seam in the feature module under
///   each (`draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds`). `.moduleInfo` stands for Bazel and Tuist, which run
///   `generate` per module alike and differ only in a path flag the emission does not read; The Xcode project plugin is
///   argued: it knows no module and writes no target graph (`module-membership-and-access.md`), so what it generates
///   for one target is the shape with the loop in the app module beside `Root`, which both integrations draw, with a
///   seam across targets built inline as the `.root` top is.
///
/// Cells not drawn, each with its reason:
/// - Two laps of the loop in a probe: argued. The probes go one lap deep (`lapLimit: 1`), which reaches the `Screen`
///   that `Row` builds and its reads, the reads the fix changes; a second lap goes round the same members through the
///   same statements of the same bodies, so it reaches no building site the first lap does not.
/// - Outside a cycle: argued. The fix runs only for a component of more than one member, a loop
///   (`TypeKeyBody+Placement.swift`, the `members.count > 1` branch that calls
///   `nestingAsThePathKeyDoes(_:memberSet:)`), so a read with no loop around it never reaches it.
/// - A mate's `_received` function whose class has more than one member, or whose call is not its last statement, or
///   whose statement is outside the component, a component with several entries, and a closing call whose target the
///   nesting would declare in a body that does not enclose it: argued. `buildingSite(of:memberSet:)` returns `nil` for
///   the first three, and `nestingAsThePathKeyDoes(_:memberSet:)` returns `nil` for the last two, so the component is
///   placed as the line placed it before the fix; a graph that reaches them is judged against 2.4.5 like any other. The
///   placement's other branches (a loop whose members one body's statements each build once, a component not nested,
///   the path key's declaration turned off) run before the fix's code and do not call it, so they are judged as any
///   graph is, with no new cell.
/// - Mocks: a known issue. The fix also runs where a mock's layout nests a loop, but the mock of the fix's smallest
///   graph (`generateMock: true` on `Root`) is refused ("mock built after records refused (notLaidOut)") on the line
///   with the fix and without it, where 2.4.5 generates it; board cause loopmates-mock. Its fix draws `generateMock`
///   with probes through `mock()`.
/// - `Row` built under two labels of one loop member (`Panel` holding `rowBuilder` and `otherRowBuilder`): a known issue,
///   not the fix's. `Row` then has two building sites, the component is not nested, and each `Row`'s `Screen` reads the
///   root's `Panel` and `Badge` on the line and on the fix alike; board cause loopmates-two-labels, owned by cycles.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the
/// template's oracle (`GraphFuzzerTemplateOracle`), given this draw's graphs and probes, which
/// `GraphFuzzerLoopOwnerAgainDraw.probePaths(root:propertiesByType:stepsByLabel:receivedStepsByLabel:declaredLabels:lapLimit:maximumProbeCount:)`
/// derives: each instance sees the declarations of the scope it is built in, as 2.4.5 builds it.
enum GraphFuzzerLoopMatesDraw {
	/// "LoopMate" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C6F6F704D617465

	/// Where the loop's top sits.
	enum Top: CaseIterable, Equatable {
		/// `Root` builds the loop's builders and `badge`.
		case root
		/// A seam `Host`, declared beside the loop, builds them, and `Root` builds `Host`.
		case seam
		/// A seam `Host` in the feature module instantiates `any Dashboarding`, a hole only the app module fulfills:
		/// `Root`'s fill of it builds a `Dashboard`, which builds the loop's builders and `badge`.
		case fill
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// Whether the types are `Sendable` and their wrappers `Sendable`.
		let isSendable: Bool
		/// Whether each type's properties are in reversed order.
		let rootReversed: Bool
		let screenReversed: Bool
		let childReversed: Bool
		let panelReversed: Bool
		let rowReversed: Bool
		/// Whether the loop's types are declared in the feature module, beside `Badge`, rather than in the app module.
		let loopInFeatureModule: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
		/// How the loop's builders (`screenBuilder`, `panelBuilder`) are held: plain or erased, each `Sendable` where the
		/// types are.
		let loopWrapper: GraphFuzzerTemplateDraw.Wrapper
		/// How `Panel` holds `Row`: by value, or a builder or a lazy wrapper, plain or erased, each `Sendable` where the
		/// types are.
		let panelRowWrapper: GraphFuzzerTemplateDraw.Wrapper
		/// Whether `Child` receives `panelBuilder` too, a second reader of it beneath `Screen`.
		let childReceivesPanelBuilder: Bool
		/// Whether `Row` builds its own `badge`, rather than receiving it.
		let rowBuildsOwnBadge: Bool
		/// Whether `Row` builds its own `panelBuilder`, rather than receiving it.
		let rowBuildsOwnPanelBuilder: Bool
		/// Whether every type that builds `badge` declares it `@Instantiated(onlyIfAvailable: true)`, as `Badge?`, so that
		/// every receiver receives `Badge?`.
		let badgeDeclaredOnlyIfAvailable: Bool
		/// Whether every receiver of `badge` receives it `@Received(onlyIfAvailable: true)`, as `Badge?`, beneath either
		/// declaration.
		let receivesBadgeOnlyIfAvailable: Bool
		/// Where the loop's top sits: in `Root`, in a seam `Host` that `Root` builds, or in the `Dashboard` that `Root`'s
		/// fill of `Host`'s hole builds (`Top`).
		let top: Top
		/// Whether every receiver of the loop's builders (`Screen`'s, `Child`'s and a receiving `Row`'s `panelBuilder`,
		/// `Panel`'s and a receiving `Child`'s `screenBuilder`) receives it `@Received(onlyIfAvailable: true)`, as an
		/// optional of its wrapper.
		let receivesBuildersOnlyIfAvailable: Bool
		/// Whether `Child` receives `badge`, rather than building its own.
		let childReceivesBadge: Bool
		/// Whether `Child` receives `screenBuilder`, rather than building its own.
		let childReceivesScreenBuilder: Bool

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// Whether this is the fix's shape: `Row` builds its own copies of the loop's builders and of `badge`, which the
		/// `Screen` it builds receives.
		var isTheFixShape: Bool {
			rowBuildsOwnBadge && rowBuildsOwnPanelBuilder
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let isSendable = random.percentChance(50)
		let rootReversed = random.percentChance(50)
		let screenReversed = random.percentChance(50)
		let childReversed = random.percentChance(50)
		let panelReversed = random.percentChance(50)
		let rowReversed = random.percentChance(50)
		let loopInFeatureModule = random.percentChance(50)
		let integration: MultiModuleIntegration = random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin
		let builders: [GraphFuzzerTemplateDraw.Wrapper] = isSendable ? [.sendableInstantiator, .sendableErasedInstantiator] : [.instantiator, .erasedInstantiator]
		let loopWrapper = random.element(of: builders)
		let panelRowBuilder = random.element(of: builders + (isSendable ? [.sendableLazy] : [.lazy]))
		let childReceivesPanelBuilder = random.percentChance(50)
		let rowBuildsOwnBadge = random.percentChance(80)
		let rowBuildsOwnPanelBuilder = random.percentChance(80)
		// The fields from here on are drawn after the others, in this order.
		let panelRowWrapper: GraphFuzzerTemplateDraw.Wrapper = random.percentChance(20) ? .value : panelRowBuilder
		let badgeDeclaredOnlyIfAvailable = random.percentChance(30)
		let receivesBadgeOnlyIfAvailable = random.percentChance(30)
		// A hole's fulfiller names the loop's types from the module that fulfills the hole, and the seam's protocol names
		// them from the feature module, so a fill is drawn where the loop is in the feature module.
		let top: Top = if random.percentChance(40) {
			random.percentChance(50) && loopInFeatureModule ? .fill : .seam
		} else {
			.root
		}
		let receivesBuildersOnlyIfAvailable = random.percentChance(30)
		let childReceivesBadge = random.percentChance(25)
		let childReceivesScreenBuilder = random.percentChance(25)
		return Draw(
			seed: seed,
			isSendable: isSendable,
			rootReversed: rootReversed,
			screenReversed: screenReversed,
			childReversed: childReversed,
			panelReversed: panelReversed,
			rowReversed: rowReversed,
			loopInFeatureModule: loopInFeatureModule,
			integration: integration,
			loopWrapper: loopWrapper,
			panelRowWrapper: panelRowWrapper,
			childReceivesPanelBuilder: childReceivesPanelBuilder,
			rowBuildsOwnBadge: rowBuildsOwnBadge,
			rowBuildsOwnPanelBuilder: rowBuildsOwnPanelBuilder,
			badgeDeclaredOnlyIfAvailable: badgeDeclaredOnlyIfAvailable,
			receivesBadgeOnlyIfAvailable: receivesBadgeOnlyIfAvailable,
			top: top,
			receivesBuildersOnlyIfAvailable: receivesBuildersOnlyIfAvailable,
			childReceivesBadge: childReceivesBadge,
			childReceivesScreenBuilder: childReceivesScreenBuilder,
		)
	}

	/// The modules of `draw`: `Feature`, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		modules(prefix: draw.typePrefix, properties: properties(of: draw), isSendable: draw.isSendable, loopInFeatureModule: draw.loopInFeatureModule)
	}

	/// The modules of a loop draw's `properties`: `Feature`, holding `Badge` and, where `loopInFeatureModule`, the loop's
	/// types, and `App`, which depends on it and holds `Root`, each in a package of its own. Shared with the loop mates
	/// chain draw (`GraphFuzzerLoopMatesChainDraw`).
	static func modules(prefix: String, properties: [(type: String, members: [GraphFuzzerLoopOwnerAgainDraw.DrawnProperty])], isSendable: Bool, loopInFeatureModule: Bool) -> [ModuleFixture] {
		func members(of type: String) -> [GraphFuzzerLoopOwnerAgainDraw.DrawnProperty]? {
			properties.first { $0.type == type }?.members
		}
		var feature = "import SafeDI\n\n" + declaration(of: "Badge", prefix: prefix, members: [], isSendable: isSendable)
		var app = "import Feature\nimport SafeDI\n\n"
		var loop = ""
		for (type, members) in properties where !["Root", "Host", "Dashboard", "Badge"].contains(type) {
			loop += "\n" + declaration(of: type, prefix: prefix, members: members, isSendable: isSendable)
		}
		if let hostMembers = members(of: "Host") {
			loop += "\n" + declaration(of: "Host", prefix: prefix, members: hostMembers, isSendable: isSendable, macro: "@Instantiable(generateDependencyTree: true)")
		}
		if let dashboardMembers = members(of: "Dashboard") {
			var protocolLines = [String]()
			if isSendable {
				protocolLines.append("public protocol \(prefix)Dashboarding: AnyObject, Sendable {")
			} else {
				protocolLines.append("public protocol \(prefix)Dashboarding: AnyObject {")
			}
			for member in dashboardMembers {
				protocolLines.append("    var \(member.property.label): \(member.spelling) { get }")
			}
			protocolLines.append("}")
			protocolLines.append("")
			loop += "\n" + protocolLines.joined(separator: "\n")
			app += declaration(of: "Dashboard", prefix: prefix, members: dashboardMembers, isSendable: isSendable, macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Dashboarding).self])", conformances: ", \(prefix)Dashboarding") + "\n"
		}
		if loopInFeatureModule {
			feature += loop
		} else {
			app += loop + "\n"
		}
		app += declaration(of: "Root", prefix: prefix, members: members(of: "Root") ?? [], isSendable: false, macro: "@Instantiable(isRoot: true)")
		return [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": feature]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app], dependencies: ["Feature"]),
		]
	}

	/// The probes of `draw`'s graph: the nearest-declaration probes from `Root()`, each instance seeing the declarations of
	/// the scope it is built in, one lap of each loop deep.
	static func probePaths(of draw: Draw) throws -> [GraphFuzzerTemplateDraw.ProbePath] {
		try probePaths(prefix: draw.typePrefix, properties: properties(of: draw))
	}

	/// The nearest-declaration probes of a loop draw's `properties` from `Root()`, one lap of each loop deep. Shared with
	/// the loop mates chain draw, which goes `lapLimit` laps deep and allows up to `maximumProbeCount` probes.
	static func probePaths(prefix: String, properties: [(type: String, members: [GraphFuzzerLoopOwnerAgainDraw.DrawnProperty])], lapLimit: Int = 1, maximumProbeCount: Int = 200) throws -> [GraphFuzzerTemplateDraw.ProbePath] {
		var propertiesByType = [String: [GraphFuzzerNearestDeclarationProbes.Property]]()
		var stepsByLabel = [String: String]()
		var receivedStepsByLabel = [String: String]()
		for (type, members) in properties {
			propertiesByType[prefix + type] = members.map(\.property)
			for member in members {
				switch member.property.kind {
				case .instantiated:
					stepsByLabel[member.property.label] = member.step
				case .received:
					receivedStepsByLabel[member.property.label] = member.step
				}
			}
		}
		return try GraphFuzzerLoopOwnerAgainDraw.probePaths(root: prefix + "Root", propertiesByType: propertiesByType, stepsByLabel: stepsByLabel, receivedStepsByLabel: receivedStepsByLabel, lapLimit: lapLimit, maximumProbeCount: maximumProbeCount)
	}

	/// How a loop draw spells its properties: the loop's builders in one wrapper, `badge` and the builders' receives each
	/// required or only if available. Shared with the loop mates chain draw.
	struct PropertySpelling {
		let prefix: String
		let loopWrapper: GraphFuzzerTemplateDraw.Wrapper
		let badgeDeclaredOnlyIfAvailable: Bool
		let receivesBadgeOnlyIfAvailable: Bool
		let receivesBuildersOnlyIfAvailable: Bool

		func property(_ kind: GraphFuzzerNearestDeclarationProbes.Property.Kind, _ name: String, _ type: String, wrapper: GraphFuzzerTemplateDraw.Wrapper = .value) -> GraphFuzzerLoopOwnerAgainDraw.DrawnProperty {
			GraphFuzzerLoopOwnerAgainDraw.DrawnProperty(
				property: .init(label: wrapper.label(of: name), type: prefix + type, kind: kind, form: wrapper == .value ? .value : .instantiator),
				attribute: kind == .instantiated ? wrapper.attribute(building: prefix + type) : "@Received",
				spelling: wrapper.spelling(of: prefix + type),
				step: wrapper.step(to: name),
			)
		}

		/// A loop builder the type builds, in the loop's wrapper.
		func builder(_ name: String, _ type: String) -> GraphFuzzerLoopOwnerAgainDraw.DrawnProperty {
			property(.instantiated, name, type, wrapper: loopWrapper)
		}

		func badge(_ kind: GraphFuzzerNearestDeclarationProbes.Property.Kind) -> GraphFuzzerLoopOwnerAgainDraw.DrawnProperty {
			let plain = property(kind, "badge", "Badge")
			let (attribute, isOptional) = switch kind {
			case .instantiated:
				(badgeDeclaredOnlyIfAvailable ? "@Instantiated(onlyIfAvailable: true)" : plain.attribute, badgeDeclaredOnlyIfAvailable)
			case .received:
				(receivesBadgeOnlyIfAvailable ? "@Received(onlyIfAvailable: true)" : plain.attribute, badgeDeclaredOnlyIfAvailable || receivesBadgeOnlyIfAvailable)
			}
			return GraphFuzzerLoopOwnerAgainDraw.DrawnProperty(property: plain.property, attribute: attribute, spelling: plain.spelling + (isOptional ? "?" : ""), step: plain.step)
		}

		/// A receive of one of the loop's builders: required, or only if available as an optional of its wrapper, which a
		/// probe steps through with `!`, since a builder passed `nil` is a wrong value.
		func receivedBuilder(_ name: String, _ type: String) -> GraphFuzzerLoopOwnerAgainDraw.DrawnProperty {
			let plain = property(.received, name, type, wrapper: loopWrapper)
			guard receivesBuildersOnlyIfAvailable else { return plain }
			return GraphFuzzerLoopOwnerAgainDraw.DrawnProperty(property: plain.property, attribute: "@Received(onlyIfAvailable: true)", spelling: plain.spelling + "?", step: ".\(plain.property.label)!.instantiate()")
		}
	}

	/// The types above the loop and the top's `members`: in `Root`, in a seam `Host` that `Root` builds, or in the
	/// `Dashboard` that `Root`'s fill of `Host`'s hole builds. Shared with the loop mates chain draw.
	static func roots(holding members: [GraphFuzzerLoopOwnerAgainDraw.DrawnProperty], top: Top, prefix: String) -> [(type: String, members: [GraphFuzzerLoopOwnerAgainDraw.DrawnProperty])] {
		let host = GraphFuzzerLoopOwnerAgainDraw.DrawnProperty(property: .init(label: "host", type: prefix + "Host", kind: .instantiated, form: .value), attribute: "@Instantiated", spelling: prefix + "Host", step: ".host")
		return switch top {
		case .root:
			[("Root", members)]
		case .seam:
			[("Root", [host]), ("Host", members)]
		case .fill:
			[
				("Root", [host]),
				("Host", [GraphFuzzerLoopOwnerAgainDraw.DrawnProperty(property: .init(label: "dashboard", type: prefix + "Dashboard", kind: .instantiated, form: .value), attribute: "@Instantiated", spelling: "any \(prefix)Dashboarding", step: ".dashboard")]),
				("Dashboard", members),
			]
		}
	}

	/// Each type of `draw` with its properties, in declaration order.
	static func properties(of draw: Draw) -> [(type: String, members: [GraphFuzzerLoopOwnerAgainDraw.DrawnProperty])] {
		let spelling = PropertySpelling(
			prefix: draw.typePrefix,
			loopWrapper: draw.loopWrapper,
			badgeDeclaredOnlyIfAvailable: draw.badgeDeclaredOnlyIfAvailable,
			receivesBadgeOnlyIfAvailable: draw.receivesBadgeOnlyIfAvailable,
			receivesBuildersOnlyIfAvailable: draw.receivesBuildersOnlyIfAvailable,
		)
		func ordered(_ members: [GraphFuzzerLoopOwnerAgainDraw.DrawnProperty], reversed isReversed: Bool) -> [GraphFuzzerLoopOwnerAgainDraw.DrawnProperty] {
			isReversed ? members.reversed() : members
		}
		let loop = draw.loopWrapper
		let top = ordered([
			spelling.property(.instantiated, "screen", "Screen", wrapper: loop),
			spelling.badge(.instantiated),
			spelling.property(.instantiated, "panel", "Panel", wrapper: loop),
		], reversed: draw.rootReversed)
		var typesAndMembers = roots(holding: top, top: draw.top, prefix: draw.typePrefix)
		typesAndMembers.append(("Screen", ordered([
			spelling.receivedBuilder("panel", "Panel"),
			spelling.badge(.received),
			spelling.property(.instantiated, "child", "Child", wrapper: loop),
		], reversed: draw.screenReversed)))
		var childMembers = [
			draw.childReceivesBadge ? spelling.badge(.received) : spelling.badge(.instantiated),
			draw.childReceivesScreenBuilder ? spelling.receivedBuilder("screen", "Screen") : spelling.property(.instantiated, "screen", "Screen", wrapper: loop),
		]
		if draw.childReceivesPanelBuilder {
			childMembers.append(spelling.receivedBuilder("panel", "Panel"))
		}
		typesAndMembers.append(("Child", ordered(childMembers, reversed: draw.childReversed)))
		typesAndMembers.append(("Panel", ordered([
			spelling.receivedBuilder("screen", "Screen"),
			spelling.property(.instantiated, "row", "Row", wrapper: draw.panelRowWrapper),
			spelling.badge(.received),
		], reversed: draw.panelReversed)))
		let rowBadgeKind: GraphFuzzerNearestDeclarationProbes.Property.Kind = if draw.rowBuildsOwnBadge {
			.instantiated
		} else {
			.received
		}
		let rowPanelBuilder = if draw.rowBuildsOwnPanelBuilder {
			spelling.property(.instantiated, "panel", "Panel", wrapper: loop)
		} else {
			spelling.receivedBuilder("panel", "Panel")
		}
		typesAndMembers.append(("Row", ordered([
			spelling.badge(rowBadgeKind),
			spelling.property(.instantiated, "screen", "Screen", wrapper: loop),
			rowPanelBuilder,
		], reversed: draw.rowReversed)))
		typesAndMembers.append(("Badge", []))
		return typesAndMembers
	}

	private static func declaration(of type: String, prefix: String, members: [GraphFuzzerLoopOwnerAgainDraw.DrawnProperty], isSendable: Bool, macro: String = "@Instantiable", conformances: String = "") -> String {
		let parameters = members.map { "\($0.property.label): \($0.spelling)" }.joined(separator: ", ")
		var lines = [macro, "public final class \(prefix)\(type): Instantiable\(conformances)\(isSendable ? ", Sendable" : "") {", "    public init(\(parameters)) {"]
		lines += members.map { "        self.\($0.property.label) = \($0.property.label)" }
		lines += ["    }", ""]
		lines += members.map { "    \($0.attribute) public let \($0.property.label): \($0.spelling)" }
		lines += ["}", ""]
		return lines.joined(separator: "\n")
	}
}
