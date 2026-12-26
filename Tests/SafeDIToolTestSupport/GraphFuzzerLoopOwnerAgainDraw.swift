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
/// - Declaration order: drawn (`rootReversed`, `ownerReversed`, `memberReversed`, `mateReversed` reverse each type's
///   properties), and `Member` builds `Owner` inside the loop's own tree, beneath the `Owner` it builds again.
/// - A type reached under two parents: drawn. `Member` and `Mate` are each reached from `Owner` and, through the builder
///   each receives, from each other; `Owner` from `Root` and from `Member`. A probe's scope is where each instance is
///   built (`probePaths`), so a `Mate` that a `Member` builds through the builder it receives reads the `againValue`
///   above the `Owner` that declares that builder. Only one of the two parents declares `againValue` (`Owner` in the
///   `.owner` branch, `Root` and `Member` in the other), so the nearest declaration differs by parent.
/// - The type's own property versus the tree's: drawn, since `Member` builds `againValue` in one branch and receives it in
///   the other.
/// - Wrapper kinds: drawn. `Root` holds `Owner` in each of the seven wrappers (`rootOwnerWrapper`); `Member` holds the
///   `Owner` it builds again plain, erased or lazy (`memberOwnerWrapper`, each `Sendable` where the types are; by value
///   would be a cycle of values the compiler rejects); `Owner` holds `Member`'s and `Mate`'s builders plain or erased
///   (`loopWrapper`). A lazy wrapper there is argued: the draw with it is rejected as the dependency cycle `@Instantiated
///   lazyAgainMate -> @Received lazyAgainMember -> @Received lazyAgainMate`, which no instantiator closes (run over 100
///   seeds, 29 rejected with exactly that error and none with another).
/// - The spelling of the property's type: plain and `Sendable` spellings are drawn (`isSendable`), and `any P`: `Mate`'s
///   renamed receive is retyped to `any Valuing` (`ofType: Value.self`) in half the graphs that rename it
///   (`matesValueRetyped`). A closure, tuple, nested, generic or typealias spelling of `Value` is argued: the fixes read
///   labels and builders, not the received type's text; a required receive spelled otherwise than its declaration and not
///   retyped by `ofType:` is rejected (`outcomes_reject_whenALeafSpellsARequiredReceiveOtherThanItsDeclaration`, the
///   template's), and a spelling that matches its declaration is, to the tool, the same type name.
/// - Receive kinds: drawn. Every receiver of `againValue` receives it required or, in half the graphs, `onlyIfAvailable` as
///   `Value?` (`receivesOnlyIfAvailable`), and `Mate` receives it under its own label or, in half the graphs, renamed
///   (`fulfilledByDependencyNamed`, `matesValueRenamed`). Where `againValue` is declared as `Value?`
///   (`valueDeclaredOnlyIfAvailable`), a required receive is of `Value?` too, the supported optional receive: a required
///   `@Received let againValue: Value?` that the optional declaration fulfills, and, where `Mate`'s is renamed,
///   `fulfilledByDependencyNamed: "againValue", ofType: Value?.self`. A required receive of `Value?` over a non-optional
///   declaration is an unsupported shape ("Unsupported shapes get no test or draw", `test-design.md`), so it gets no
///   cell.
/// - `againValue` declared only if available by the types that build it (`@Instantiated(onlyIfAvailable: true) let
///   againValue: Value?` on `Root` and `Member`, or on `Owner`): drawn (`valueDeclaredOnlyIfAvailable`), with every
///   receiver of it receiving `Value?`.
/// - The fixed shapes' neighbouring cases: both branches are drawn beside each other, with and without `Owner`
///   receiving `againValue`.
/// - The boundary type itself: drawn. Where the loop is in the feature module, `Owner` is the type `Root` (app) builds
///   across the boundary (`loopInFeatureModule`).
/// - Beneath the boundary type: drawn. `Member` and `Mate`, and the `Owner` each `Member` builds again, are beneath it in
///   the feature module, and every path through them (one lap of the loop again, `lapLimit: 1`) is probed.
/// - Inside a fill: argued. The shape declares no seam and no public mock, so no fill exists in it; a fix in a fill draws
///   the seam or public mock that makes one.
/// - Both integrations: drawn (`integration`, `.moduleInfo` as Bazel and Tuist run the tool, `.swiftPackagePlugin` as the
///   plugin's scan does), and each position across the boundary and each fix's shape is drawn under each
///   (`draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds`).
/// - What the caller holds of `againValue` (the instance, a lazy wrapper, the other lazy wrapper): argued. Every
///   declaration of `againValue` builds the instance, and a receiver holds the instance; a lazy declaration of it is another
///   dependency than the instance the receivers read, which the template draws as a wrapper of its holder, not of the
///   received value (GraphFuzzerTemplateDraw's "What the receiver holds").
///
/// Cells not drawn, each with its reason:
/// - Mocks: the shape is production's. `Root`'s generated mock of this loop is refused ("mock built after records
///   refused (notLaidOut)") in D-1's branch, where 2.4.5 generates one that compiles, and does not compile in
///   row213-production's: a finding of its own for each branch in `Tests/GraphFuzzerFindings.md`, open, each held by
///   the place tree's queue until a fix of its own lands with its own draw.
/// - A rename of the loop's builders: the rename is drawn for `againValue` on `Mate`; the loop's builders keep their labels,
///   since a renamed builder is a received builder of another label, read by the lookup that reads the renamed
///   `againValue`.
/// - `Mate`'s renamed receive erased to a concrete existential (`erasedToConcreteExistential: true`): the receiver then
///   holds a new wrapper of the value, which no nearest-declaration probe can compare by identity with the declaration;
///   the fixes choose the declaration by label, through the lookup that the retyped receive (`matesValueRetyped`) draws.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`), and its probes are `GraphFuzzerNearestDeclarationProbes`' with each instance's scope
/// taken where it is built (`probePaths(root:propertiesByType:lapLimit:maximumProbeCount:)`): from `Root()`, along every
/// path that goes round the loop at most once more, each receiver holds the object of its label's nearest declaration above
/// the scope it is built in, as 2.4.5 reads it.
///
/// Cost: the ordinary suite judges 50 seeds (`SafeDIToolGraphFuzzerLoopOwnerAgainDrawTests`), with its other tests
/// about 60 s of processor time in a debug build.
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
		/// How `Root` holds `Owner`, in any of the template's seven wrappers (a `Sendable` one only where the types are
		/// `Sendable`).
		let rootOwnerWrapper: GraphFuzzerTemplateDraw.Wrapper
		/// How `Member` holds the `Owner` it builds again, in the plain, erased or lazy wrapper, each `Sendable` where the types
		/// are (a `Sendable` class stores only `Sendable` wrappers; by value it would be a cycle of values the compiler rejects).
		let memberOwnerWrapper: GraphFuzzerTemplateDraw.Wrapper
		/// Whether `Mate` receives `againValue` under another label (`renamedAgainValue`, `fulfilledByDependencyNamed`).
		let matesValueRenamed: Bool
		/// How `Owner` holds the builders of `Member` and `Mate`, which `Member` and `Mate` receive from each other: the
		/// plain or erased instantiator, each `Sendable` where the types are (a lazy wrapper there is the dependency cycle the
		/// tool rejects, since no instantiator closes it).
		let loopWrapper: GraphFuzzerTemplateDraw.Wrapper
		/// Whether every receiver of `againValue` receives it `onlyIfAvailable`, as `Value?`, which each finds declared above it.
		let receivesOnlyIfAvailable: Bool
		/// Whether every type that builds `againValue` declares it `@Instantiated(onlyIfAvailable: true)`, as `Value?`, so that
		/// every receiver receives `Value?`: required, or `onlyIfAvailable` where `receivesOnlyIfAvailable` is set.
		let valueDeclaredOnlyIfAvailable: Bool
		/// Whether `Mate`'s renamed receive is retyped to `any Valuing`, which `Value` conforms to (only where it is renamed).
		let matesValueRetyped: Bool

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
		let isSendable = random.percentChance(50)
		let rootReversed = random.percentChance(50)
		let ownerReversed = random.percentChance(50)
		let memberReversed = random.percentChance(50)
		let mateReversed = random.percentChance(50)
		let loopInFeatureModule = random.percentChance(50)
		let integration: MultiModuleIntegration = random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin
		let rootOwnerWrappers = GraphFuzzerTemplateDraw.Wrapper.allCases.filter { isSendable || !$0.isSendable }
		let rootOwnerWrapper = random.element(of: rootOwnerWrappers)
		let memberOwnerWrappers: [GraphFuzzerTemplateDraw.Wrapper] = isSendable ? [.sendableInstantiator, .sendableErasedInstantiator, .sendableLazy] : [.instantiator, .erasedInstantiator, .lazy]
		let memberOwnerWrapper = random.element(of: memberOwnerWrappers)
		let matesValueRenamed = random.percentChance(50)
		let loopWrapper = random.element(of: memberOwnerWrappers.filter { $0 != .lazy && $0 != .sendableLazy })
		let receivesOnlyIfAvailable = random.percentChance(50)
		// Drawn last, so that the fields above stay what earlier seeds drew.
		let valueDeclaredOnlyIfAvailable = random.percentChance(30)
		let matesValueRetyped = random.percentChance(50)
		return Draw(
			seed: seed,
			valueSource: valueSource,
			ownerReceivesValue: valueSource == .memberAndRoot && ownerReceivesValue,
			isSendable: isSendable,
			rootReversed: rootReversed,
			ownerReversed: ownerReversed,
			memberReversed: memberReversed,
			mateReversed: mateReversed,
			loopInFeatureModule: loopInFeatureModule,
			integration: integration,
			rootOwnerWrapper: rootOwnerWrapper,
			memberOwnerWrapper: memberOwnerWrapper,
			matesValueRenamed: matesValueRenamed,
			loopWrapper: loopWrapper,
			receivesOnlyIfAvailable: receivesOnlyIfAvailable,
			valueDeclaredOnlyIfAvailable: valueDeclaredOnlyIfAvailable,
			matesValueRetyped: matesValueRenamed && matesValueRetyped,
		)
	}

	/// The modules of `draw`: `Feature`, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		var feature = "import SafeDI\n\npublic protocol \(prefix)Valuing: AnyObject\(draw.isSendable ? ", Sendable" : "") {}\n\n" + declaration(of: "Value", prefix: prefix, members: [], isSendable: draw.isSendable, conformances: ", \(prefix)Valuing")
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
		var stepsByLabel = [String: String]()
		for (type, members) in properties(of: draw) {
			propertiesByType[draw.typePrefix + type] = members.map(\.property)
			for member in members {
				stepsByLabel[member.property.label] = member.step
			}
		}
		// One lap of the loop again reaches the inner build, where both fixes' reads differ, and keeps the batch's probes
		// to a size its one compile checks in seconds.
		return try probePaths(root: draw.typePrefix + "Root", propertiesByType: propertiesByType, stepsByLabel: stepsByLabel, declaredLabels: draw.matesValueRenamed ? ["renamedAgainValue": "againValue"] : [:], lapLimit: 1)
	}

	/// The nearest-declaration probes of `GraphFuzzerNearestDeclarationProbes`, with each instance's scope taken where it
	/// is built: an instance a received builder builds is built in the scope of the type that declares the builder, as
	/// 2.4.5 builds it (a `Mate` that a `Member` builds through the `againMateBuilder` it receives is the `Owner`'s, and
	/// reads the `againValue` above that `Owner`, not the `Member`'s). `GraphFuzzerNearestDeclarationProbes` takes the
	/// whole path as the scope, so it expects the `Member`'s there.
	/// A step through a property takes `stepsByLabel`'s text for its label, or, through a received one,
	/// `receivedStepsByLabel`'s where it has the label (an only-if-available receive of a builder is stepped through with
	/// `!`, where the declaration is not optional).
	/// - Throws: `GraphFuzzerNearestDeclarationProbes.TooManyPathsError` past `maximumProbeCount` probes.
	static func probePaths(root: String, propertiesByType: [String: [GraphFuzzerNearestDeclarationProbes.Property]], stepsByLabel: [String: String] = [:], receivedStepsByLabel: [String: String] = [:], declaredLabels: [String: String] = [:], lapLimit: Int = 2, maximumProbeCount: Int = 200) throws -> [GraphFuzzerTemplateDraw.ProbePath] {
		var probes = [(length: Int, probe: GraphFuzzerTemplateDraw.ProbePath)]()
		/// `types` is the path from the root; `scope`, the indices into it of the instances whose declarations the last
		/// one sees, outermost first, ending with the last one.
		func visit(_ types: [String], _ steps: [GraphFuzzerNearestDeclarationProbes.Property], _ scope: [Int]) throws {
			let type = types[types.count - 1]
			func declarers(of property: GraphFuzzerNearestDeclarationProbes.Property) -> [Int] {
				let declaredLabel = declaredLabels[property.label] ?? property.label
				return scope.dropLast().filter { index in
					(propertiesByType[types[index]] ?? []).contains { $0.kind == .instantiated && $0.form == property.form && $0.label == declaredLabel && $0.type == property.type }
				}
			}
			for read in propertiesByType[type] ?? [] where read.kind == .received && read.form == .value {
				let holders = declarers(of: read)
				guard let nearest = holders.last else { continue }
				var statements = ["let node0 = \(root)()"]
				for (index, step) in steps.enumerated() {
					let stepText = (step.kind == .received ? receivedStepsByLabel[step.label] : nil) ?? stepsByLabel[step.label] ?? ".\(step.label)"
					statements.append("let node\(index + 1) = node\(index)\(stepText)")
				}
				statements.append("let read = node\(steps.count).\(read.label)")
				// Every instance on the path that holds the label is named, so that a wrong read says which one it is.
				let declaredLabel = declaredLabels[read.label] ?? read.label
				let pathHolders = types.indices.dropLast().filter { index in
					(propertiesByType[types[index]] ?? []).contains { $0.kind == .instantiated && $0.form == .value && $0.label == declaredLabel && $0.type == read.type }
				}
				statements.append("return " + pathHolders.reversed().map { "read === node\($0).\(declaredLabel) ? \"node\($0).\(declaredLabel)\" : " }.joined() + "\"other\"")
				probes.append((steps.count, GraphFuzzerTemplateDraw.ProbePath(
					name: ([root] + steps.map(\.label) + [read.label]).joined(separator: " "),
					expression: "{ () -> String in " + statements.joined(separator: "; ") + " }()",
					expected: "node\(nearest).\(declaredLabel)",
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
		/// The step a probe takes from the holder to the built instance, in the property's wrapper.
		let step: String
	}

	/// Each type of `draw` with its properties, in declaration order.
	static func properties(of draw: Draw) -> [(type: String, members: [DrawnProperty])] {
		let prefix = draw.typePrefix
		let loopWrapper = draw.loopWrapper
		func property(_ kind: GraphFuzzerNearestDeclarationProbes.Property.Kind, _ name: String, _ type: String, wrapper: GraphFuzzerTemplateDraw.Wrapper? = nil, attribute: String? = nil) -> DrawnProperty {
			let heldBy = wrapper ?? .value
			let attributeText = attribute ?? (kind == .instantiated ? heldBy.attribute(building: prefix + type) : "@Received")
			return DrawnProperty(
				property: .init(label: heldBy.label(of: name), type: prefix + type, kind: kind, form: heldBy == .value ? .value : .instantiator),
				attribute: attributeText,
				spelling: heldBy.spelling(of: prefix + type),
				step: heldBy.step(to: name),
			)
		}
		func ordered(_ members: [DrawnProperty], reversed isReversed: Bool) -> [DrawnProperty] {
			isReversed ? members.reversed() : members
		}
		let declaredValue = property(.instantiated, "againValue", "Value")
		let builtValue = draw.valueDeclaredOnlyIfAvailable
			? DrawnProperty(property: declaredValue.property, attribute: "@Instantiated(onlyIfAvailable: true)", spelling: declaredValue.spelling + "?", step: declaredValue.step)
			: declaredValue
		let onlyIfAvailableText = draw.receivesOnlyIfAvailable ? ", onlyIfAvailable: true" : ""
		let receivesOptional = draw.receivesOnlyIfAvailable || draw.valueDeclaredOnlyIfAvailable
		func receive(_ label: String, attribute: String) -> DrawnProperty {
			let value = property(.received, label, "Value", attribute: attribute)
			return DrawnProperty(property: value.property, attribute: value.attribute, spelling: value.spelling + (receivesOptional ? "?" : ""), step: value.step)
		}
		let receivedValue = receive("againValue", attribute: draw.receivesOnlyIfAvailable ? "@Received(onlyIfAvailable: true)" : "@Received")
		let renamedValue = draw.matesValueRenamed ? receive("renamedAgainValue", attribute: "@Received(fulfilledByDependencyNamed: \"againValue\", ofType: \(prefix)Value\(draw.valueDeclaredOnlyIfAvailable ? "?" : "").self\(onlyIfAvailableText))") : receivedValue
		let matesValue = draw.matesValueRetyped
			? DrawnProperty(property: renamedValue.property, attribute: renamedValue.attribute, spelling: receivesOptional ? "(any \(prefix)Valuing)?" : "any \(prefix)Valuing", step: renamedValue.step)
			: renamedValue
		let rootMembers = [property(.instantiated, "againOwner", "Owner", wrapper: draw.rootOwnerWrapper)] + (draw.valueSource == .memberAndRoot ? [builtValue] : [])
		let ownersValue: [DrawnProperty] = switch draw.valueSource {
		case .memberAndRoot:
			draw.ownerReceivesValue ? [receivedValue] : []
		case .owner:
			[builtValue]
		}
		return [
			("Root", ordered(rootMembers, reversed: draw.rootReversed)),
			("Owner", ordered([
				property(.instantiated, "againMember", "Member", wrapper: loopWrapper),
				property(.instantiated, "againMate", "Mate", wrapper: loopWrapper),
			] + ownersValue, reversed: draw.ownerReversed)),
			("Member", ordered([
				property(.received, "againMate", "Mate", wrapper: loopWrapper),
				draw.valueSource == .memberAndRoot ? builtValue : receivedValue,
				property(.instantiated, "againOwner", "Owner", wrapper: draw.memberOwnerWrapper),
			], reversed: draw.memberReversed)),
			("Mate", ordered([
				property(.received, "againMember", "Member", wrapper: loopWrapper),
				matesValue,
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
