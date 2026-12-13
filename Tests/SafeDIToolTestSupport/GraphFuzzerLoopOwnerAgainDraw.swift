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
///
/// Cells not drawn, each with its reason:
/// - Mocks: the shape is production's. `Root`'s generated mock of this loop is refused ("mock built after records
///   refused (notLaidOut)"), a finding of its own for each branch in `Tests/GraphFuzzerFindings.md`.
/// - Erased and lazy wrappers around the loop's builders: an erased instantiator's function is declared as a plain
///   instantiator's, and a lazy wrapper builds once, so it does not build the loop again.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`), and each probe is `GraphFuzzerNearestDeclarationProbes`': from `Root()`, along every
/// path that goes round the loop at most twice, each receiver holds the object of its label's nearest declaration, as
/// 2.4.5 reads it.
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
			ModuleFixture(name: "Feature", packageName: "featurepkg", swiftFileContentByFilePath: ["Feature.swift": feature]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": app], dependencies: ["Feature"]),
		]
	}

	/// The probes of `draw`'s graph: `GraphFuzzerNearestDeclarationProbes`' from `Root()`.
	static func probePaths(of draw: Draw) throws -> [GraphFuzzerTemplateDraw.ProbePath] {
		var propertiesByType = [String: [GraphFuzzerNearestDeclarationProbes.Property]]()
		for (type, members) in properties(of: draw) {
			propertiesByType[draw.typePrefix + type] = members.map(\.property)
		}
		return try GraphFuzzerNearestDeclarationProbes.probePaths(root: draw.typePrefix + "Root", propertiesByType: propertiesByType)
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
