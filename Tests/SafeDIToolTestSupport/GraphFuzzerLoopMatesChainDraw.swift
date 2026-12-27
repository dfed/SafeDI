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

/// The loop mates chain draw, built from the template (`GraphFuzzerTemplateDraw`): a loop whose mates a `_received`
/// function makes again, beneath a chain that declares one mate's label and not another's.
///
/// The loop's top (`Root`) builds `panelBuilder`, `childBuilder`, `otherPanelBuilder` and a `Badge`, and, where `Row`
/// builds `Child` (`rowBuildsChildBuilder`), `rowBuilder`. `Panel` builds `screenBuilder` and receives `panelBuilder`,
/// `childBuilder` and `badge`. `Screen` builds its own `panelBuilder` and its own `badge` (or, in about three tenths of
/// the graphs, receives the top's), and receives `otherPanelBuilder`. `Child` builds its own `panelBuilder` (or, in a
/// fifth of the graphs, receives it). `Row` builds its own `childBuilder`. `Screen`'s `panelBuilder` closes the `Panel`,
/// `Screen` cycle, so its `_received` function makes `Panel`'s mates `childBuilder` and `otherPanelBuilder` again; `Row`
/// declares `childBuilder` on a chain down to `Screen`, and in most graphs only the top declares `otherPanelBuilder`. The line refused
/// to make the mates again through the top's `_received` functions where any chain declared one mate's label, and its
/// retry made every mate again through its own function, which reads `Screen`'s declarations: the `Panel` that
/// `otherPanelBuilder` builds round the loop got `Screen`'s `Badge`, where 2.4.5 hands it the top's, or, where `Screen`
/// receives the top's `badge`, the production root was refused. The fix makes only the mates whose labels such a chain
/// declares again through their own functions (`NodeRecords.rootReceivedFunctionNames(of:madeAgainIn:)`).
///
/// The fix's shape (`isTheFixShape`) also needs the top's properties in declaration order: with the order reversed
/// (`rootReversed`), the graphs of that shape read 2.4.5's values with the fix and without it (seeds 0, 4, 11, 12, 13,
/// 15, 19, 63 and 146 of the floor), and so does a seam top whose `Screen` receives the top's `badge` (seeds 17 and 22).
/// Those cells are drawn and judged, and the suite's `outcomes_pass_forTheSeedsThatReFindTheFix` names the seeds that
/// fail without the fix.
///
/// The axes of the shape matrix, each drawn or argued:
/// - Declaration order: drawn (`rootReversed`, `screenReversed`, `panelReversed` reverse each type's properties;
///   `Child` holds one and `Row` one or two). The order of the types in a file is argued as the loop mates draw argues it
///   (`GraphFuzzerLoopMatesDraw`).
/// - A type reached under two parents: drawn. `Child` is built by the top and, where `Row` builds it, by `Row`; `Panel`
///   by the top under two labels and by `Screen` and `Child`; `Screen` by every `Panel`.
/// - The type's own property versus the tree's: drawn. `Screen` builds its own `badge` or receives the top's
///   (`screenBuildsOwnBadge`); `Child` builds its own `panelBuilder` or receives the nearest
///   (`childReceivesPanelBuilder`); `Row` builds `childBuilder`, or is not drawn and only the top builds `Child`
///   (`rowBuildsChildBuilder`). `Row` also builds `otherPanelBuilder` (`rowBuildsOtherPanelBuilder`), so that a chain
///   declares every mate's label, and `Screen`, the body that makes the mates again, builds its own `childBuilder`
///   (`screenBuildsChildBuilder`), a label the fix reads from the body's own type. `Screen` building its own
///   `otherPanelBuilder` is argued: `otherPanelBuilder` is a mate only because `Screen` receives it, so built there it
///   drops out of the mates, leaving `childBuilder` alone: with `Row`'s `childBuilder` that is the drawn graph where every
///   mate's label is declared, and without `Row` the drawn graph where none is. `Panel` building its own
///   `panelBuilder` or `childBuilder` is argued: `Panel`'s function then no longer takes that label, so the builder is no
///   mate; `Panel` building its own `badge` is argued: `badge` is a value the mates read, never a mate. `Row` builds its
///   own `badge` (`rowBuildsOwnBadge`), declaring again on the chain down to `Screen` a label the top declares, so that
///   the `Badge` a `Panel` reads beneath `Row`'s `Child` is `Row`'s; where a chain declares every mate's label too (seeds
///   16 and 159), the line before the hand-on of mates a body does not declare gave that `Panel` the top's. `Row`
///   holding that `badge` in another wrapper, or declaring a lazy property that reads it, is argued: the hand-on reads
///   which labels a chain declares, never how it holds them, and a property that reads `badge` receives it as `Panel`
///   does.
/// - Wrapper kinds: drawn for the loop's builders (`loopWrapper`: plain or erased, each `Sendable` where the types are),
///   which is also how the top holds `Row`. One holder in another wrapper kind than the others is argued as the loop
///   mates draw argues it: one receive must match every holder. `Panel` or `Screen` held lazily or by value on one
///   edge of the loop is argued: the other edge's builder still closes the cycle, so the body whose `_received` function
///   makes the mates again moves to the other type, beneath the same chains (`Row`'s `childBuilder` is above `Panel` as
///   it is above `Screen`), and the fix decides from the same labels; the loop mates draw draws such a holder
///   (`GraphFuzzerLoopMatesDraw`).
///   `Child` held lazily or by value by `Row` is argued: `Row` then declares `child` or `lazyChild`, no mate's label,
///   which is the drawn graph where no chain declares a mate's label; held so by the top, the `Panel` that the top's `panelBuilder`
///   builds receives `childBuilder` with no provider above it, which the tool rejects. `Row` held by value or lazily by the top is argued: `Row` is
///   no mate and is built by the top alone, and the fix reads the labels `Row` declares, which its holder's wrapper does
///   not change. `badge` in a builder or lazy
///   wrapper is argued: the fix chooses which function makes a mate, and `badge` is a value the mates read, not a mate.
/// - Receive kinds: drawn. `badge` declared `@Instantiated(onlyIfAvailable: true)` (`badgeDeclaredOnlyIfAvailable`) and
///   received `@Received(onlyIfAvailable: true)` (`receivesBadgeOnlyIfAvailable`), and every receive of a loop builder
///   received only if available as an optional of its wrapper (`receivesBuildersOnlyIfAvailable`), which a probe steps
///   through with `!`. A renamed or forwarded declaration of a mate's label on the chain is argued: `Scope`'s
///   `declaredLabels` holds aliased and forwarded properties beside instantiated ones, so the fix reads such a label as
///   it reads the drawn `childBuilder` that `Row` declares, and makes that mate again through its own function.
/// - The spelling of the types: plain and `Sendable` (`isSendable`), drawn. Another spelling is argued: the fix reads
///   labels and functions, never a type's text.
/// - The boundary type and beneath it, beneath a seam and inside a fill: drawn (`loopInFeatureModule`, `top`), as in the
///   loop mates draw. The fix's shape inside a fill is refused today (the suite's known issues).
/// - Both integrations: drawn (`integration`), as in the loop mates draw.
///
/// Cells not drawn, each with its reason:
/// - Outside a cycle: argued. `rootReceivedFunctionNames(of:madeAgainIn:)` runs only for a `_received` function that
///   closes a cycle.
/// - Mocks: a known issue. The mock of the fix's smallest graph (`generateMock: true` on `Root` of the hand test's
///   fixture) is refused ("mock built after records refused (notLaidOut)") on the line with the fix and without it,
///   where 2.4.5 generates it; board cause loopmates-mock, whose fix draws `generateMock`.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the
/// template's oracle (`GraphFuzzerTemplateOracle`), given this draw's graphs and the probes
/// `GraphFuzzerLoopOwnerAgainDraw.probePaths(root:propertiesByType:stepsByLabel:receivedStepsByLabel:declaredLabels:lapLimit:maximumProbeCount:)`
/// derives, one lap of each loop deep, or two (`lapLimit`): the `Panel` whose `Badge` the fix changes is built round the
/// loop twice from the top (`panelBuilder`, `screenBuilder`, `panelBuilder`, `screenBuilder`, `otherPanelBuilder`),
/// which one lap does not reach, while a graph the fix's absence refuses is judged at one lap. Two laps hold about
/// twice the probes, and the floor judged at two laps took about 350 s in a cloud container, so the ordinary suite
/// judges one seed at two laps, and the whole floor at two laps runs only when `SAFEDI_LOOP_MATES_CHAIN_TWO_LAPS` is set.
///
/// Cost: the ordinary suite judges 39 seeds (`SafeDIToolGraphFuzzerLoopMatesChainDrawTests`), with its other tests
/// about 130 s of processor time in a debug build.
enum GraphFuzzerLoopMatesChainDraw {
	/// "MateChan" in ASCII.
	static let randomSeedMask: UInt64 = 0x4D6174654368616E

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// Whether the types are `Sendable` and their wrappers `Sendable`.
		let isSendable: Bool
		/// Whether each type's properties are in reversed order.
		let rootReversed: Bool
		let screenReversed: Bool
		let panelReversed: Bool
		/// Whether the loop's types are declared in the feature module, beside `Badge`, rather than in the app module.
		let loopInFeatureModule: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
		/// How the loop's builders are held: plain or erased, each `Sendable` where the types are.
		let loopWrapper: GraphFuzzerTemplateDraw.Wrapper
		/// Whether the top builds `rowBuilder` and `Row` builds its own `childBuilder`, a second parent of `Child`.
		let rowBuildsChildBuilder: Bool
		/// Whether `Child` receives `panelBuilder`, rather than building its own.
		let childReceivesPanelBuilder: Bool
		/// Whether `Screen` builds its own `badge`, rather than receiving it.
		let screenBuildsOwnBadge: Bool
		/// Whether every type that builds `badge` declares it `@Instantiated(onlyIfAvailable: true)`, as `Badge?`.
		let badgeDeclaredOnlyIfAvailable: Bool
		/// Whether every receiver of `badge` receives it `@Received(onlyIfAvailable: true)`, as `Badge?`.
		let receivesBadgeOnlyIfAvailable: Bool
		/// Where the loop's top sits (`GraphFuzzerLoopMatesDraw.Top`).
		let top: GraphFuzzerLoopMatesDraw.Top
		/// Whether every receiver of a loop builder receives it `@Received(onlyIfAvailable: true)`, as an optional of its
		/// wrapper.
		let receivesBuildersOnlyIfAvailable: Bool
		/// Whether `Row` also builds `otherPanelBuilder`, so that a chain down to `Screen` declares every mate's label.
		let rowBuildsOtherPanelBuilder: Bool
		/// Whether `Screen`, the body that makes the mates again, builds its own `childBuilder`, a mate's label.
		let screenBuildsChildBuilder: Bool
		/// Whether `Row` builds its own `badge`, declaring again on the chain down to `Screen` a label the top declares.
		let rowBuildsOwnBadge: Bool

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"C\(seed)_"
		}

		/// Whether this is the fix's shape: `Row` declares `childBuilder` on the chain down to `Screen` and not
		/// `otherPanelBuilder` (where a chain declares every mate's label the fix makes every mate again through its own
		/// function, as the line did before it), `Child` builds its own `panelBuilder`, and the top declares its properties
		/// in order.
		var isTheFixShape: Bool {
			rowBuildsChildBuilder && !rowBuildsOtherPanelBuilder && !childReceivesPanelBuilder && !rootReversed
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let isSendable = random.percentChance(50)
		let rootReversed = random.percentChance(50)
		let screenReversed = random.percentChance(50)
		let panelReversed = random.percentChance(50)
		let loopInFeatureModule = random.percentChance(50)
		let integration: MultiModuleIntegration = random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin
		let builders: [GraphFuzzerTemplateDraw.Wrapper] = isSendable ? [.sendableInstantiator, .sendableErasedInstantiator] : [.instantiator, .erasedInstantiator]
		let loopWrapper = random.element(of: builders)
		let rowBuildsChildBuilder = random.percentChance(80)
		let childReceivesPanelBuilder = random.percentChance(20)
		let screenBuildsOwnBadge = random.percentChance(70)
		let badgeDeclaredOnlyIfAvailable = random.percentChance(30)
		let receivesBadgeOnlyIfAvailable = random.percentChance(30)
		// A hole's fulfiller names the loop's types from the module that fulfills the hole, and the seam's protocol names
		// them from the feature module, so a fill is drawn where the loop is in the feature module.
		let top: GraphFuzzerLoopMatesDraw.Top = if random.percentChance(40) {
			random.percentChance(50) && loopInFeatureModule ? .fill : .seam
		} else {
			.root
		}
		let receivesBuildersOnlyIfAvailable = random.percentChance(30)
		// Drawn last, so that every earlier choice of a seed stays as it was before these two cells were drawn.
		let rowBuildsOtherPanelBuilder = rowBuildsChildBuilder && random.percentChance(25)
		let screenBuildsChildBuilder = random.percentChance(25)
		// Drawn last too, for the same reason.
		let rowBuildsOwnBadge = rowBuildsChildBuilder && random.percentChance(25)
		return Draw(
			seed: seed,
			isSendable: isSendable,
			rootReversed: rootReversed,
			screenReversed: screenReversed,
			panelReversed: panelReversed,
			loopInFeatureModule: loopInFeatureModule,
			integration: integration,
			loopWrapper: loopWrapper,
			rowBuildsChildBuilder: rowBuildsChildBuilder,
			childReceivesPanelBuilder: childReceivesPanelBuilder,
			screenBuildsOwnBadge: screenBuildsOwnBadge,
			badgeDeclaredOnlyIfAvailable: badgeDeclaredOnlyIfAvailable,
			receivesBadgeOnlyIfAvailable: receivesBadgeOnlyIfAvailable,
			top: top,
			receivesBuildersOnlyIfAvailable: receivesBuildersOnlyIfAvailable,
			rowBuildsOtherPanelBuilder: rowBuildsOtherPanelBuilder,
			screenBuildsChildBuilder: screenBuildsChildBuilder,
			rowBuildsOwnBadge: rowBuildsOwnBadge,
		)
	}

	/// The modules of `draw`: `Feature`, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		GraphFuzzerLoopMatesDraw.modules(prefix: draw.typePrefix, properties: properties(of: draw), isSendable: draw.isSendable, loopInFeatureModule: draw.loopInFeatureModule)
	}

	/// The probes of `draw`'s graph: the nearest-declaration probes from `Root()`, each instance seeing the declarations of
	/// the scope it is built in, `lapLimit` laps of each loop deep.
	static func probePaths(of draw: Draw, lapLimit: Int = 1) throws -> [GraphFuzzerTemplateDraw.ProbePath] {
		// Two laps round a loop whose chain declares every mate's label, or whose `Screen` builds its own `childBuilder`, take
		// more than the 200 probes one lap's graphs stay under.
		try GraphFuzzerLoopMatesDraw.probePaths(prefix: draw.typePrefix, properties: properties(of: draw), lapLimit: lapLimit, maximumProbeCount: 200 * lapLimit)
	}

	/// Each type of `draw` with its properties, in declaration order.
	static func properties(of draw: Draw) -> [(type: String, members: [GraphFuzzerLoopOwnerAgainDraw.DrawnProperty])] {
		let spelling = GraphFuzzerLoopMatesDraw.PropertySpelling(
			prefix: draw.typePrefix,
			loopWrapper: draw.loopWrapper,
			badgeDeclaredOnlyIfAvailable: draw.badgeDeclaredOnlyIfAvailable,
			receivesBadgeOnlyIfAvailable: draw.receivesBadgeOnlyIfAvailable,
			receivesBuildersOnlyIfAvailable: draw.receivesBuildersOnlyIfAvailable,
		)
		func ordered(_ members: [GraphFuzzerLoopOwnerAgainDraw.DrawnProperty], reversed isReversed: Bool) -> [GraphFuzzerLoopOwnerAgainDraw.DrawnProperty] {
			isReversed ? members.reversed() : members
		}
		var topMembers = [
			spelling.builder("panel", "Panel"),
			spelling.builder("child", "Child"),
		]
		if draw.rowBuildsChildBuilder {
			topMembers.append(spelling.builder("row", "Row"))
		}
		topMembers += [
			spelling.builder("otherPanel", "Panel"),
			spelling.badge(.instantiated),
		]
		var typesAndMembers = GraphFuzzerLoopMatesDraw.roots(holding: ordered(topMembers, reversed: draw.rootReversed), top: draw.top, prefix: draw.typePrefix)
		var screenMembers = [
			spelling.builder("panel", "Panel"),
			spelling.receivedBuilder("otherPanel", "Panel"),
			spelling.badge(draw.screenBuildsOwnBadge ? .instantiated : .received),
		]
		if draw.screenBuildsChildBuilder {
			screenMembers.append(spelling.builder("child", "Child"))
		}
		typesAndMembers.append(("Screen", ordered(screenMembers, reversed: draw.screenReversed)))
		typesAndMembers.append(("Child", [
			draw.childReceivesPanelBuilder ? spelling.receivedBuilder("panel", "Panel") : spelling.builder("panel", "Panel"),
		]))
		typesAndMembers.append(("Panel", ordered([
			spelling.builder("screen", "Screen"),
			spelling.receivedBuilder("panel", "Panel"),
			spelling.receivedBuilder("child", "Child"),
			spelling.badge(.received),
		], reversed: draw.panelReversed)))
		if draw.rowBuildsChildBuilder {
			var rowMembers = [spelling.builder("child", "Child")]
			if draw.rowBuildsOtherPanelBuilder {
				rowMembers.append(spelling.builder("otherPanel", "Panel"))
			}
			if draw.rowBuildsOwnBadge {
				rowMembers.append(spelling.badge(.instantiated))
			}
			typesAndMembers.append(("Row", rowMembers))
		}
		typesAndMembers.append(("Badge", []))
		return typesAndMembers
	}
}
