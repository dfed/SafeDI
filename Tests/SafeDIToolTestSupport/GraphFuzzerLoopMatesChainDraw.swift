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
/// The loop's top (`Root`) builds `panelBuilder`, `otherPanelBuilder`, `childBuilder` and a `Badge`, and, where `Row`
/// builds `Child` (`rowBuildsChildBuilder`), `rowBuilder`. `Panel` builds `screenBuilder` and receives `panelBuilder`,
/// `childBuilder` and `badge`. `Screen` builds its own `panelBuilder` and (or, in about three tenths of the graphs,
/// receives) its own `badge`, and receives `otherPanelBuilder`. `Child` builds its own `panelBuilder` (or, in a fifth of
/// the graphs, receives it). `Row` builds its own `childBuilder`. `Child` is then built under two parents, the top and
/// `Row`, and `Screen` declares `panelBuilder`, a mate's label, on the chain down to the `Panel` that
/// `otherPanelBuilder` builds. The line refused to make that loop's mates again through the top's `_received`
/// functions where any chain declared one mate's label, and the retry laid the loop out with each mate's own function,
/// which reads the body's declarations: the `Panel` round the loop got `Screen`'s `Badge` where 2.4.5 hands it the
/// top's. The fix makes only the mates whose labels such a chain declares again through their own functions
/// (`NodeRecords.rootReceivedFunctionNames(of:madeAgainIn:)`).
///
/// The axes of the shape matrix, each drawn or argued:
/// - Declaration order: drawn (`rootReversed`, `screenReversed`, `panelReversed` reverse each type's properties;
///   `Child` and `Row` hold one each). The order of the types in a file is argued as the loop mates draw argues it
///   (`GraphFuzzerLoopMatesDraw`).
/// - A type reached under two parents: drawn. `Child` is built by the top and, where `Row` builds it, by `Row`; `Panel`
///   by the top under two labels and by `Screen` and `Child`; `Screen` by every `Panel`.
/// - The type's own property versus the tree's: drawn. `Screen` builds its own `badge` or receives the top's
///   (`screenBuildsOwnBadge`); `Child` builds its own `panelBuilder` or receives the nearest
///   (`childReceivesPanelBuilder`); `Row` builds `childBuilder` or is not drawn (`rowBuildsChildBuilder`), where no
///   second parent builds `Child`. `Panel` building its own `badge`, `panelBuilder` or `childBuilder` is argued: it then
///   reads none of the top's, so no mate made again reads what the top's place reads, which is what the fix chooses.
/// - Wrapper kinds: drawn for the loop's builders (`loopWrapper`: plain or erased, each `Sendable` where the types are).
///   One holder in another wrapper kind than the others is argued as the loop mates draw argues it: one receive must
///   match every holder. A loop builder lazy, or a member held by value, is argued: a lazy or by-value member built
///   inside its own subtree is a cycle of instances that no instantiator closes, which the tool rejects. `badge` in a
///   builder or lazy wrapper is argued: the fix chooses which function makes a mate, and `badge` is a value the mates
///   read, not a mate.
/// - Receive kinds: drawn. `badge` declared `@Instantiated(onlyIfAvailable: true)` (`badgeDeclaredOnlyIfAvailable`) and
///   received `@Received(onlyIfAvailable: true)` (`receivesBadgeOnlyIfAvailable`), and every receive of a loop builder
///   received only if available as an optional of its wrapper (`receivesBuildersOnlyIfAvailable`), which a probe steps
///   through with `!`. A renamed receive is argued: the fix compares the labels a chain declares with each mate's own
///   property's label, and a renamed receive reads a label no mate holds, as the drawn `otherPanelBuilder` does.
/// - The spelling of the types: plain and `Sendable` (`isSendable`), drawn. Another spelling is argued: the fix reads
///   labels and functions, never a type's text.
/// - The boundary type and beneath it, beneath a seam and inside a fill: drawn (`loopInFeatureModule`, `top`), as in the
///   loop mates draw.
/// - Both integrations: drawn (`integration`), as in the loop mates draw.
///
/// Cells not drawn, each with its reason:
/// - Outside a cycle: argued. `rootReceivedFunctionNames(of:madeAgainIn:)` runs only for a `_received` function that
///   closes a cycle.
/// - Mocks: argued. The fix chooses among the root's `_received` functions, which a mock's layout reaches through the
///   same `NodeRecords` walk; the loop mates draw's mock is a known issue (board cause loopmates-mock), and its fix
///   draws `generateMock`.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the
/// template's oracle (`GraphFuzzerTemplateOracle`), given this draw's graphs and the probes
/// `GraphFuzzerLoopOwnerAgainDraw.probePaths(root:propertiesByType:stepsByLabel:receivedStepsByLabel:declaredLabels:lapLimit:maximumProbeCount:)`
/// derives, two laps of each loop deep: the `Panel` the fix changes is built round the loop twice from the top
/// (`panelBuilder`, `screenBuilder`, `panelBuilder`, `screenBuilder`, `otherPanelBuilder`), which one lap does not
/// reach.
enum GraphFuzzerLoopMatesChainDraw {
	/// "MateChan" in ASCII.
	static let randomSeedMask: UInt64 = 0x4D61_7465_4368_616E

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

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"C\(seed)_"
		}

		/// Whether this is the fix's shape: `Child` is built under two parents, and builds its own `panelBuilder`.
		var isTheFixShape: Bool {
			rowBuildsChildBuilder && !childReceivesPanelBuilder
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
		)
	}

	/// The modules of `draw`: `Feature`, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		GraphFuzzerLoopMatesDraw.modules(prefix: draw.typePrefix, properties: properties(of: draw), isSendable: draw.isSendable, loopInFeatureModule: draw.loopInFeatureModule)
	}

	/// The probes of `draw`'s graph: the nearest-declaration probes from `Root()`, each instance seeing the declarations of
	/// the scope it is built in, two laps of each loop deep.
	static func probePaths(of draw: Draw) throws -> [GraphFuzzerTemplateDraw.ProbePath] {
		try GraphFuzzerLoopMatesDraw.probePaths(prefix: draw.typePrefix, properties: properties(of: draw), lapLimit: 2)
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
		typesAndMembers.append(("Screen", ordered([
			spelling.builder("panel", "Panel"),
			spelling.receivedBuilder("otherPanel", "Panel"),
			spelling.badge(draw.screenBuildsOwnBadge ? .instantiated : .received),
		], reversed: draw.screenReversed)))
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
			typesAndMembers.append(("Row", [spelling.builder("child", "Child")]))
		}
		typesAndMembers.append(("Badge", []))
		return typesAndMembers
	}
}
