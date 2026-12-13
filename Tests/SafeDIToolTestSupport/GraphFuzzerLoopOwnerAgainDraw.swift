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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a loop of builders whose owner a member builds again, with a
/// value of its own: the shape of two fixes of where the type key declares a loop member's function.
///
/// `Root` (app) builds `againOwner` (`Owner`) by value. `Owner` builds `againMemberBuilder` and `againMateBuilder`,
/// whose `Member` and `Mate` receive each other's builder; `Member` builds `Owner` again through `againOwnerBuilder`, so
/// the loop is built once beneath `Root` and again beneath every `Member`. `Value` is `againValue`, which each build
/// reads where its nearest declaration binds it. Two branches (`ValueSource`) place that declaration:
/// - `.memberAndRoot` (D-1): `Root` and every `Member` build `againValue`; `Mate` receives it, and in half the graphs
///   `Owner` receives it too. With `Member`'s function declared where the root's `_received` function returns its call,
///   which writes it nowhere, the root's code called a function it never declared, so the graph did not compile; 2.4.5
///   declares it beside that `_received` function.
/// - `.owner` (row213-production): every `Owner` builds `againValue`, and `Member` and `Mate` receive it, so each build
///   reads its own owner's. With the inner build's `Mate` function declared beside the outer `Member`'s, its call of the
///   `_received` function by name found the outer build's, and the inner `Member` read the outer owner's `againValue`.
///
/// The loop's types and `Value` live in the feature module in half the graphs, and in the app module with `Root` in the
/// rest (`Value` always in the feature module), so the loop is laid out across the module boundary or within one. The
/// tool runs as Bazel runs it (`.moduleInfo`) in half the graphs, and as the SwiftPM plugin does in the rest.
///
/// The axes of the shape matrix, each drawn or argued:
/// - Declaration order: drawn (each type's properties are in an order drawn apart).
/// - A type reached under two parents: `Member` and `Mate` are each reached from `Owner` and from each other, and `Owner`
///   from `Root` and from `Member`; every path is probed.
/// - The type's own property versus the tree's: both are drawn, since `Member` builds `againValue` in one branch and
///   receives it in the other.
/// - The spelling of the property's type: `Instantiator` and, in the `Sendable` half, `SendableInstantiator` are drawn
///   for the loop's builders. The fixes decide where a builder function is declared, which no spelling of `againValue`
///   changes: a closure, tuple, `any P`, nested, generic or typealias spelling of a received value is the template's
///   `outcomes_reject_whenALeafSpellsARequiredReceiveOtherThanItsDeclaration`, rejected as 2.4.5 rejects it.
/// - The fixed shapes' neighbouring cases: both branches are drawn beside each other, with and without `Owner`
///   receiving `againValue`.
/// - The boundary type itself: drawn. Where the loop is in the feature module, `Owner` is the type `Root` (app) builds
///   across the boundary (`loopInFeatureModule`).
/// - Beneath the boundary type: drawn. `Member` and `Mate`, and the `Owner` each `Member` builds again, are beneath it in
///   the feature module, and every path through them is probed.
/// - Inside a fill: argued. The shape declares no seam and no public mock, so no fill exists in it; a fix in a fill draws
///   the seam or public mock that makes one.
/// - Both integrations: drawn (`integration`, `.moduleInfo` as Bazel and Tuist run the tool, `.swiftPackagePlugin` as
///   the plugin's scan does).
/// - What the caller holds of `againValue` (the instance, a lazy wrapper, the other lazy wrapper): argued. Every
///   declaration of `againValue` builds the instance; a `LazilyInstantiated` or `SendableLazilyInstantiated` declaration
///   of it is another dependency than the instance the receivers read, and the fixes decide where a builder function is
///   declared and nested, from the calls and the bodies that declare their targets, which the declaration's wrapper does
///   not enter.
/// - `againValue` declared optionally or only if available by its owner (`@Instantiated(onlyIfAvailable: true)`):
///   argued. A receiver of such a declaration receives `againValue` optionally, and the fixes' decisions read no
///   receive's kind, as the line on optional receives below says; the declaration's kind changes only what value it
///   binds, never where a builder function is declared.
///
/// Cells not drawn, each with its reason:
/// - Mocks: the shape is production's. `Root`'s generated mock of this loop is refused ("mock built after records
///   refused (notLaidOut)") in D-1's branch and does not compile in row213-production's, a finding of its own for each
///   branch in `Tests/GraphFuzzerFindings.md`.
/// - `againValue` received optionally or only if available by `Mate`, `Member` or `Owner`: every receiver has a
///   declaration of `againValue` above it in both branches, so such a receive finds the same declaration a required one
///   does, and the fixes decide where a builder function is declared and in which body it nests, from the calls and the
///   bodies that declare their targets, which the receive's kind does not enter. A receive only if available with no
///   declaration above it reads `nil`, the template's
///   `outcomes_readNil_whenALeafReceivesAnOptionalClosureOfTheTypeOnlyIfAvailable`.
/// - Erased and lazy wrappers around the loop's builders: an erased instantiator's function is declared as a plain
///   instantiator's, and a lazy wrapper builds once, so it does not build the loop again.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`), and its probes are `GraphFuzzerNearestDeclarationProbes`' with each instance's scope
/// taken where it is built (`probePaths(root:propertiesByType:lapLimit:maximumProbeCount:)`): from `Root()`, along every
/// path that goes round the loop at most once more, each receiver holds the object of its label's nearest declaration above
/// the scope it is built in, as 2.4.5 reads it.
enum GraphFuzzerLoopOwnerAgainDraw {
	/// "LoopOwnA" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C6F6F704F776E41

	/// Where `againValue` is declared.
	enum ValueSource: CaseIterable, Equatable {
		/// `Root` and every `Member` build it (D-1's shape).
		case memberAndRoot
		/// Every `Owner` builds it, and `Member` receives it (row213-production's shape).
		case owner
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// Where `againValue` is declared.
		let valueSource: ValueSource
		/// Whether `Owner` receives `againValue` too, where `Root` and `Member` build it.
		let ownerReceivesValue: Bool
		/// Whether the types are `Sendable` and the loop's builders `SendableInstantiator`s.
		let isSendable: Bool
		/// Whether each type's properties are in reversed order: `Root`'s, `Owner`'s, `Member`'s and `Mate`'s.
		let rootReversed: Bool
		let ownerReversed: Bool
		let memberReversed: Bool
		let mateReversed: Bool
		/// Whether `Owner`, `Member` and `Mate` are declared in the feature module, beside `Value`, rather than in the app
		/// module.
		let loopInFeatureModule: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// Whether this is D-1's shape, whose graphs do not compile with D-1's fix reverted.
		var isDOneShape: Bool {
			valueSource == .memberAndRoot
		}

		/// Whether this is row213-production's shape, whose graphs read another owner's value with its fix reverted.
		var isRowTwoThirteenShape: Bool {
			valueSource == .owner
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let valueSource = random.element(of: ValueSource.allCases)
		let ownerReceivesValue = random.percentChance(50)
		return Draw(
			seed: seed,
			valueSource: valueSource,
			ownerReceivesValue: valueSource == .memberAndRoot && ownerReceivesValue,
			isSendable: random.percentChance(50),
			rootReversed: random.percentChance(50),
			ownerReversed: random.percentChance(50),
			memberReversed: random.percentChance(50),
			mateReversed: random.percentChance(50),
			loopInFeatureModule: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The modules of `draw`: `Feature`, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		var feature = "import SafeDI\n\npublic protocol \(prefix)Valuing: AnyObject {}\n\n" + declaration(of: "Value", prefix: prefix, members: [], isSendable: draw.isSendable, conformances: ", \(prefix)Valuing")
		var app = "import Feature\nimport SafeDI\n\n"
		var loop = ""
		for (type, members) in properties(of: draw) where type != "Root" && type != "Value" {
			loop += "\n" + declaration(of: type, prefix: prefix, members: members.map { Member(attribute: $0.attribute, label: $0.property.label, type: $0.spelling) }, isSendable: draw.isSendable)
		}
		if draw.loopInFeatureModule {
			feature += loop
		} else {
			app += loop + "\n"
		}
		let rootMembers = properties(of: draw).first { $0.type == "Root" }?.members ?? []
		app += declaration(of: "Root", prefix: prefix, members: rootMembers.map { Member(attribute: $0.attribute, label: $0.property.label, type: $0.spelling) }, isSendable: false, macro: "@Instantiable(isRoot: true)")
		return [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": feature]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app], dependencies: ["Feature"]),
		]
	}

	/// The probes of `draw`'s graph: the nearest-declaration probes from `Root()`, each instance seeing the declarations of
	/// the scope it is built in.
	static func probePaths(of draw: Draw) throws -> [GraphFuzzerTemplateDraw.ProbePath] {
		var propertiesByType = [String: [GraphFuzzerNearestDeclarationProbes.Property]]()
		for (type, members) in properties(of: draw) {
			propertiesByType[draw.typePrefix + type] = members.map(\.property)
		}
		// One lap of the loop again reaches the inner build, where both fixes' reads differ, and keeps the batch's probes
		// to a size its one compile checks in seconds.
		return try probePaths(root: draw.typePrefix + "Root", propertiesByType: propertiesByType, lapLimit: 1)
	}

	/// The nearest-declaration probes of `GraphFuzzerNearestDeclarationProbes`, with each instance's scope taken where it
	/// is built: an instance a received builder builds is built in the scope of the type that declares the builder, as
	/// 2.4.5 builds it (a `Mate` that a `Member` builds through the `againMateBuilder` it receives is the `Owner`'s, and
	/// reads the `againValue` above that `Owner`, not the `Member`'s). `GraphFuzzerNearestDeclarationProbes` takes the
	/// whole path as the scope, so it expects the `Member`'s there.
	/// - Throws: `GraphFuzzerNearestDeclarationProbes.TooManyPathsError` past `maximumProbeCount` probes.
	static func probePaths(root: String, propertiesByType: [String: [GraphFuzzerNearestDeclarationProbes.Property]], lapLimit: Int = 2, maximumProbeCount: Int = 200) throws -> [GraphFuzzerTemplateDraw.ProbePath] {
		var probes = [(length: Int, probe: GraphFuzzerTemplateDraw.ProbePath)]()
		/// `types` is the path from the root; `scope`, the indices into it of the instances whose declarations the last
		/// one sees, outermost first, ending with the last one.
		func visit(_ types: [String], _ steps: [GraphFuzzerNearestDeclarationProbes.Property], _ scope: [Int]) throws {
			let type = types[types.count - 1]
			func declarers(of property: GraphFuzzerNearestDeclarationProbes.Property) -> [Int] {
				scope.dropLast().filter { index in
					(propertiesByType[types[index]] ?? []).contains { $0.kind == .instantiated && $0.form == property.form && $0.label == property.label && $0.type == property.type }
				}
			}
			for read in propertiesByType[type] ?? [] where read.kind == .received && read.form == .value {
				let holders = declarers(of: read)
				guard let nearest = holders.last else { continue }
				var statements = ["let node0 = \(root)()"]
				for (index, step) in steps.enumerated() {
					statements.append("let node\(index + 1) = node\(index).\(step.label)" + (step.form == .instantiator ? ".instantiate()" : ""))
				}
				statements.append("let read = node\(steps.count).\(read.label)")
				// Every instance on the path that holds the label is named, so that a wrong read says which one it is.
				let pathHolders = types.indices.dropLast().filter { index in
					(propertiesByType[types[index]] ?? []).contains { $0.kind == .instantiated && $0.form == .value && $0.label == read.label && $0.type == read.type }
				}
				statements.append("return " + pathHolders.reversed().map { "read === node\($0).\(read.label) ? \"node\($0).\(read.label)\" : " }.joined() + "\"other\"")
				probes.append((steps.count, GraphFuzzerTemplateDraw.ProbePath(
					name: ([root] + steps.map(\.label) + [read.label]).joined(separator: " "),
					expression: "{ () -> String in " + statements.joined(separator: "; ") + " }()",
					expected: "node\(nearest).\(read.label)",
				)))
				guard probes.count <= maximumProbeCount else {
					throw GraphFuzzerNearestDeclarationProbes.TooManyPathsError(probeCount: probes.count, maximumProbeCount: maximumProbeCount)
				}
			}
			for step in propertiesByType[type] ?? [] where propertiesByType[step.type] != nil && types.count(where: { $0 == step.type }) <= lapLimit {
				let builtScope: [Int]
				switch step.kind {
				case .instantiated:
					builtScope = scope + [types.count]
				case .received:
					guard let declarer = declarers(of: step).last, let position = scope.firstIndex(of: declarer) else { continue }
					builtScope = Array(scope[...position]) + [types.count]
				}
				try visit(types + [step.type], steps + [step], builtScope)
			}
		}
		try visit([root], [], [0])
		return probes.indices.sorted { (probes[$0].length, $0) < (probes[$1].length, $1) }.map { probes[$0].probe }
	}

	/// One property of a type of the draw, with its attribute and spelling.
	struct DrawnProperty {
		let property: GraphFuzzerNearestDeclarationProbes.Property
		let attribute: String
		let spelling: String
	}

	/// Each type of `draw` with its properties, in declaration order.
	static func properties(of draw: Draw) -> [(type: String, members: [DrawnProperty])] {
		let prefix = draw.typePrefix
		let builder = draw.isSendable ? "SendableInstantiator" : "Instantiator"
		func property(_ kind: GraphFuzzerNearestDeclarationProbes.Property.Kind, _ label: String, _ type: String, builds: Bool) -> DrawnProperty {
			DrawnProperty(
				property: .init(label: label, type: prefix + type, kind: kind, form: builds ? .instantiator : .value),
				attribute: kind == .instantiated ? "@Instantiated" : "@Received",
				spelling: builds ? "\(builder)<\(prefix)\(type)>" : prefix + type,
			)
		}
		func ordered(_ members: [DrawnProperty], reversed isReversed: Bool) -> [DrawnProperty] {
			isReversed ? members.reversed() : members
		}
		let builtValue = property(.instantiated, "againValue", "Value", builds: false)
		let receivedValue = property(.received, "againValue", "Value", builds: false)
		let rootMembers = [property(.instantiated, "againOwner", "Owner", builds: false)] + (draw.valueSource == .memberAndRoot ? [builtValue] : [])
		let ownersValue: [DrawnProperty] = switch draw.valueSource {
		case .memberAndRoot:
			draw.ownerReceivesValue ? [receivedValue] : []
		case .owner:
			[builtValue]
		}
		return [
			("Root", ordered(rootMembers, reversed: draw.rootReversed)),
			("Owner", ordered([
				property(.instantiated, "againMemberBuilder", "Member", builds: true),
				property(.instantiated, "againMateBuilder", "Mate", builds: true),
			] + ownersValue, reversed: draw.ownerReversed)),
			("Member", ordered([
				property(.received, "againMateBuilder", "Mate", builds: true),
				draw.valueSource == .memberAndRoot ? builtValue : receivedValue,
				property(.instantiated, "againOwnerBuilder", "Owner", builds: true),
			], reversed: draw.memberReversed)),
			("Mate", ordered([
				property(.received, "againMemberBuilder", "Member", builds: true),
				receivedValue,
			], reversed: draw.mateReversed)),
			("Value", []),
		]
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, prefix: String, members: [Member], isSendable: Bool, macro: String = "@Instantiable", conformances: String = "") -> String {
		let parameters = members.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
		var lines = [macro, "public final class \(prefix)\(type): Instantiable\(isSendable ? ", Sendable" : "")\(conformances) {", "    public init(\(parameters)) {"]
		lines += members.map { "        self.\($0.label) = \($0.label)" }
		lines += ["    }", ""]
		lines += members.map { "    \($0.attribute) public let \($0.label): \($0.type)" }
		lines += ["}", ""]
		return lines.joined(separator: "\n")
	}
}
