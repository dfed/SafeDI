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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a production cycle member that receives another type's label
/// only if available and is built two ways: by the root before the label, and again beneath a loop the root builds after
/// it, the shape of row 146's fix (a construction inside the member's cycle function read the label as `nil` where 2.4.5
/// reads the function's parameter).
///
/// `Root` (app) builds `t1Builder` (`T1`), `t3` (`T3`, by value or as the lazy wrapper) and `t2Builder` (`T2`). `T1`
/// receives `t3: T3?` only if available, beside it a renamed receive `t3Alias` (`fulfilledByDependencyNamed: "t3",
/// onlyIfAvailable: true`), or only the renamed one (`Read`), and builds `t2Builder` itself. `T2` builds `t4Builder`
/// (`T4`), and `T4` builds `t1Builder` (`T1` again), directly or through `Mid` (`midBuilder`), so `T1`, `T2` and `T4` are
/// a cycle of builders that closes on `T1`. In most graphs `Root` also builds `anyT3Builder`, an erased instantiator of
/// `T3` (`AnyT3`, which `T1` receives), and `T3` receives `t1Builder`: a loop through `T3` (`holdsLoop`), which makes
/// `Root` build its `t1Builder` before `t3` whatever order it declares them in. Now and then `Root` builds `t5Builder`,
/// a second instantiator of `T4` (`rootBuildsSecondCloser`).
///
/// What each `T1` reads, as 2.4.5 reads it: `Root`'s `t3` (the instance, or the lazy wrapper's instance) wherever the
/// `T1` is built in a scope where `t3` is available, and `nil` where it is not. A `T1` that `Root`'s own `t1Builder`
/// builds, directly or through a `T3`'s received `t1Builder`, reads `nil` where the loop makes `Root` build that builder
/// before `t3`, and `t3` otherwise; a `T1` built beneath `Root`'s `t2Builder` or `t5Builder` reads `t3`; and a `T1` built
/// beneath another `T1`'s `t2Builder` reads what that `T1` read (`probePaths(of:)`). Each `T1`'s reads are probed by
/// identity, one lap of the cycle again included.
///
/// `T1` to `T4`, `Mid`, `T3` and `AnyT3` live in the feature module in half the graphs, beside `Root` in the app module in
/// the rest, where `T3` and `AnyT3` stay in the feature module unless `T3` receives `t1Builder`, which the feature module
/// cannot name. The tool runs as Bazel runs it (`.moduleInfo`) in half the graphs, and as the SwiftPM plugin does in the
/// rest.
///
/// The axes of the shape matrix, each drawn or argued:
/// - Declaration order: drawn (`rootDeclaresMemberFirst` puts `t1Builder` before or after `t3`); `holdsLoop` builds the
///   member first whatever the order, and without the loop the tool builds `t3` first in either.
/// - Integrations: both are drawn, `.moduleInfo` as Bazel and Tuist run the tool in half the graphs and
///   `.swiftPackagePlugin` in the rest.
/// - Module boundary: the read across the boundary and the read within one module are both drawn
///   (`cycleInFeatureModule`).
/// - The top: drawn. `Root` is a root (`@Instantiable(isRoot: true)`) or, three graphs in ten, a seam
///   (`@Instantiable(generateDependencyTree: true)`), whose own tree is generated as a root's (`rootIsSeam`). A mock
///   top is argued below.
/// - A position inside a fill: the seam takes no builder and holds no place, so no fill exists in the shape; a fix in a
///   fill draws the seam or public mock that makes one.
/// - A type reached under two parents: drawn. `T1` is built by `Root`, by `T4` (or `Mid`) and, through the builder it
///   receives, by `T3`; `T4` by `T2` and by `Root`'s `t5Builder`. The probes read each.
/// - The type's own property versus the tree's: `T1` only receives `t3`. A type that builds its own value reads that one
///   by the nearest-declaration rule, another read than the one under test, which `GraphFuzzerNearestDeclarationProbes`
///   judges on its own graphs (`outcomes_pass_whenAPanelBuiltBeneathASecondHubReadsItsNearestGadget` fails without that
///   judgment).
/// - Receive kinds: drawn (`Read`): only if available under the label, beside a renamed one, or the renamed one alone.
///   Each is drawn with `t3` by value and lazy, with the loop and without. A required receive of `t3` may be a parameter
///   of the cycle function too, but the fix changes only labels received only if available.
/// - What the root holds of `t3`: the instance or a `LazilyInstantiated` (`SendableLazilyInstantiated` in `Sendable`
///   graphs) is drawn (`labelDeclaredLazily`), and each `T1` reads the instance. A receive of the wrapper itself is not
///   drawn. The fix reads it where the function's parameter is that wrapper, and where every call answers `nil` each
///   passes `nil`, as
///   `generate_passesNil_whenCycleMemberBuiltInTwoSpellingsReceivesAWrapperOnlyIfAvailableWhoseLabelIsDeclaredInAnotherForm`
///   pins.
/// - The wrappers of the cycle: plain or `Sendable` instantiators, with the erased instantiator of `T3`, are drawn
///   (`isSendable`). A lazy wrapper on a cycle that an instantiator also closes is accepted, and is not drawn here
///   (`generate_handsEnclosingBuilderToWrapper_whenLazilyInstantiatedDependencyClosesCycleOnConstant` is one such cycle).
/// - Spellings of a received property's type: the fix compares the label and the type, each with its optional removed; one
///   spelling is drawn. The label of another type is
///   `generate_readsEachCallsValue_whenCycleMemberIsDeclaredAsTheLabelOfAnotherType`'s. A required receive spelled
///   other than its declaration is rejected as 2.4.5 rejects it
///   (`SafeDIToolGraphFuzzerTemplateDrawTests.outcomes_reject_whenALeafSpellsARequiredReceiveOtherThanItsDeclaration`);
///   an optional closure received only if available is another dependency, which reads `nil` as in 2.4.5
///   (`outcomes_readNil_whenALeafReceivesAnOptionalClosureOfTheTypeOnlyIfAvailable`); `Optional<T>` received only if
///   available is a macro error, which no tool run sees.
/// - An erased receive: the macro rejects one under its own label. An erased rename is not drawn: a required one is no
///   label received only if available, and the fix leaves a rename to the facts' answer, as it does `t3Alias`.
/// - A required receive of `T3?` where the provider builds `T3` by value: an unsupported shape ("Unsupported shapes get no
///   test or draw", `test-design.md`).
/// - A wrapper that is not `Sendable` stored in a `Sendable` type: a Swift error, not a SafeDI input; a `Sendable` graph
///   uses `Sendable` wrappers throughout.
/// - The fixed shape's neighbouring cases: the graphs without the loop, whose root builds `t3` first, and the renamed read
///   alone, which the fix leaves alone, are drawn beside the fixed ones (`isTheFixShape`).
///
/// Cells not drawn, each with its reason:
/// - Mocks: the fix is in production code, and a mock's cycles answer each call apart (`labelsAnsweredApartPerCall(of:)`,
///   so the fix's `!world.isMockWorld` leaves them); the shape declares no `generateMock`.
///   `mock_buildsTheWalksValues_whenCycleMemberReceivesValueOnlyIfAvailable` judges a mock's cycle.
/// - `t3` declared only if available, forwarded, or provided by a rename: the fix reads the function's parameter by its
///   label and type, whatever declares the value the call passes.
/// - A member of the cycle that is itself declared as `t3`: `T1` keeps `nil`, which
///   `generate_passesNil_whenCycleMemberReceivesOnlyIfAvailableLabelAnotherCycleMemberIsDeclaredAs` and the tests beside it
///   (erased, lazy, optional, renamed) pin.
/// - A member of the cycle built by value: every member here is built through an instantiator.
/// - A cycle that also runs through a seam a root calls: its read is still `nil` with the fix, a defect of its own, whose
///   fix draws it.
/// - A `T1` received by value where `Root` does not declare `t3`: `nil` with or without the fix, since no scope has the
///   label; the fix reads only a parameter its function already takes.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerLabelAfterCycleMemberDrawTests`), with its other
/// tests about 55 s of processor time in a debug build.
enum GraphFuzzerLabelAfterCycleMemberDraw {
	/// "LblAftMb" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C626C4166744D62

	/// How `T1` receives `t3`.
	enum Read: CaseIterable, Equatable {
		/// `@Received(onlyIfAvailable: true) let t3: T3?`.
		case onlyIfAvailable
		/// That receive, and before it `t3Alias`, renamed from `t3` only if available.
		case aliasBeside
		/// `t3Alias` alone.
		case aliasOnly

		/// The labels under which `T1` holds `t3`.
		var labels: [String] {
			switch self {
			case .onlyIfAvailable:
				["t3"]
			case .aliasBeside:
				["t3Alias", "t3"]
			case .aliasOnly:
				["t3Alias"]
			}
		}
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// Whether every type of the cycle is `Sendable` and every wrapper is the `Sendable` one.
		let isSendable: Bool
		/// How `T1` receives `t3`.
		let read: Read
		/// Whether `Root` declares `t3` as the lazy wrapper rather than the instance.
		let labelDeclaredLazily: Bool
		/// Whether `Root` builds `anyT3Builder`, which `T1` receives, and `T3` receives `t1Builder`: a loop through `T3`.
		let holdsLoop: Bool
		/// Whether `Root` also builds `t5Builder`, a second instantiator of `T4`.
		let rootBuildsSecondCloser: Bool
		/// Whether `T4` builds `T1` through `Mid` rather than directly.
		let closesThroughMid: Bool
		/// Whether `Root` declares `t1Builder` before `t3`.
		let rootDeclaresMemberFirst: Bool
		/// Whether `Root` is a seam rather than a root.
		let rootIsSeam: Bool
		/// Whether the cycle's types are declared in the feature module rather than beside `Root`.
		let cycleInFeatureModule: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// Whether `T3` and `AnyT3` are declared in the feature module.
		var labelTypeInFeatureModule: Bool {
			cycleInFeatureModule || !holdsLoop
		}

		/// Whether this is row 146's shape: a loop makes `Root` build `T1` before `t3`, and `T1` reads `t3` under its own
		/// label, so that every `T1` built again beneath `t2Builder` is built in `T1`'s cycle function, whose construction
		/// read `nil` with the fix reverted.
		var isTheFixShape: Bool {
			holdsLoop && read != .aliasOnly
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let isSendable = random.percentChance(50)
		let holdsLoop = random.percentChance(60)
		let labelDeclaredLazily = random.percentChance(40)
		let read = random.element(of: Read.allCases)
		let rootBuildsSecondCloser = random.percentChance(40)
		let closesThroughMid = random.percentChance(40)
		let rootDeclaresMemberFirst = random.percentChance(50)
		let rootIsSeam = random.percentChance(30)
		let cycleInFeatureModule = random.percentChance(50)
		let integration: MultiModuleIntegration = random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin
		return Draw(
			seed: seed,
			isSendable: isSendable,
			read: read,
			labelDeclaredLazily: labelDeclaredLazily,
			holdsLoop: holdsLoop,
			rootBuildsSecondCloser: rootBuildsSecondCloser,
			closesThroughMid: closesThroughMid,
			rootDeclaresMemberFirst: rootDeclaresMemberFirst,
			rootIsSeam: rootIsSeam,
			cycleInFeatureModule: cycleInFeatureModule,
			integration: integration,
		)
	}

	/// The modules of `draw`: `Feature`, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let sendable = draw.isSendable ? ", Sendable" : ""
		func builder(_ type: String) -> String {
			(draw.isSendable ? "SendableInstantiator<" : "Instantiator<") + prefix + type + ">"
		}
		let erasedBuilder = (draw.isSendable ? "SendableErasedInstantiator<(), " : "ErasedInstantiator<(), ") + prefix + "AnyT3>"
		let erasedAttribute = "@Instantiated(fulfilledByType: \"\(prefix)T3\", erasedToConcreteExistential: true)"
		let labelType = draw.labelDeclaredLazily ? (draw.isSendable ? "SendableLazilyInstantiated<" : "LazilyInstantiated<") + prefix + "T3>" : prefix + "T3"
		let memberMember = Member(attribute: "@Instantiated", label: "t1Builder", type: builder("T1"))
		let labelMember = Member(attribute: "@Instantiated", label: "t3", type: labelType)
		var rootMembers = draw.rootDeclaresMemberFirst ? [memberMember, labelMember] : [labelMember, memberMember]
		rootMembers.append(Member(attribute: "@Instantiated", label: "t2Builder", type: builder("T2")))
		if draw.holdsLoop {
			rootMembers.append(Member(attribute: erasedAttribute, label: "anyT3Builder", type: erasedBuilder))
		}
		if draw.rootBuildsSecondCloser {
			rootMembers.append(Member(attribute: "@Instantiated", label: "t5Builder", type: builder("T4")))
		}
		var memberReads = [Member(attribute: "@Instantiated", label: "t2Builder", type: builder("T2"))]
		if draw.read != .onlyIfAvailable {
			memberReads.append(Member(attribute: "@Received(fulfilledByDependencyNamed: \"t3\", ofType: \(prefix)T3.self, onlyIfAvailable: true)", label: "t3Alias", type: prefix + "T3?"))
		}
		if draw.read != .aliasOnly {
			memberReads.append(Member(attribute: "@Received(onlyIfAvailable: true)", label: "t3", type: prefix + "T3?"))
		}
		if draw.holdsLoop {
			memberReads.append(Member(attribute: "@Received", label: "anyT3Builder", type: erasedBuilder))
		}
		var cycle = declaration(of: "T1", prefix: prefix, members: memberReads, conformances: sendable)
		cycle += "\n" + declaration(of: "T2", prefix: prefix, members: [Member(attribute: "@Instantiated", label: "t4Builder", type: builder("T4"))], conformances: sendable)
		if draw.closesThroughMid {
			cycle += "\n" + declaration(of: "T4", prefix: prefix, members: [Member(attribute: "@Instantiated", label: "midBuilder", type: builder("Mid"))], conformances: sendable)
			cycle += "\n" + declaration(of: "Mid", prefix: prefix, members: [memberMember], conformances: sendable)
		} else {
			cycle += "\n" + declaration(of: "T4", prefix: prefix, members: [memberMember], conformances: sendable)
		}
		var labelTypes = declaration(of: "T3", prefix: prefix, members: draw.holdsLoop ? [Member(attribute: "@Received", label: "t1Builder", type: builder("T1"))] : [], conformances: sendable)
		labelTypes += "\npublic final class \(prefix)AnyT3\(draw.isSendable ? ": Sendable" : "") {\n    public init(_ value: \(prefix)T3) {\n        self.value = value\n    }\n\n    public let value: \(prefix)T3\n}\n"
		var feature = "import SafeDI\n"
		var app = "import Feature\nimport SafeDI\n"
		if draw.labelTypeInFeatureModule {
			feature += "\n" + labelTypes
		} else {
			app += "\n" + labelTypes
		}
		if draw.cycleInFeatureModule {
			feature += "\n" + cycle
		} else {
			app += "\n" + cycle
		}
		app += "\n" + declaration(of: "Root", prefix: prefix, members: rootMembers, macro: draw.rootIsSeam ? "@Instantiable(generateDependencyTree: true)" : "@Instantiable(isRoot: true)")
		return [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": feature]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app], dependencies: ["Feature"]),
		]
	}

	/// One way to a `T1` from `Root()`: the steps, and whether `t3` is available where the `T1` is built.
	struct MemberPath: Equatable {
		let name: String
		let steps: String
		let readsLabel: Bool
	}

	/// Every way to a `T1` the probes take: each builder of `T1` that `Root` reaches, and one lap of the cycle again beneath
	/// the first two.
	static func memberPaths(of draw: Draw) -> [MemberPath] {
		let closing = (draw.closesThroughMid ? ".midBuilder.instantiate()" : "") + ".t1Builder.instantiate()"
		let lap = MemberPath(name: "t2Builder", steps: ".t2Builder.instantiate().t4Builder.instantiate()" + closing, readsLabel: true)
		// The loop makes `Root` build its `t1Builder` before `t3`.
		let rootsBuilder = MemberPath(name: "t1Builder", steps: ".t1Builder.instantiate()", readsLabel: !draw.holdsLoop)
		var paths = [rootsBuilder, lap]
		if draw.rootBuildsSecondCloser {
			paths.append(MemberPath(name: "t5Builder", steps: ".t5Builder.instantiate()" + closing, readsLabel: true))
		}
		let throughErasedBuilder = MemberPath(name: "anyT3Builder", steps: ".anyT3Builder.instantiate().value.t1Builder.instantiate()", readsLabel: false)
		if draw.holdsLoop {
			paths.append(throughErasedBuilder)
			paths.append(MemberPath(name: "t3 t1Builder", steps: (draw.labelDeclaredLazily ? ".t3.instance" : ".t3") + ".t1Builder.instantiate()", readsLabel: false))
		}
		// A `T1` built beneath another `T1` reads what that one read; one built through a `T3`'s builder is `Root`'s.
		paths.append(MemberPath(name: "t1Builder t2Builder", steps: rootsBuilder.steps + lap.steps, readsLabel: rootsBuilder.readsLabel))
		paths.append(MemberPath(name: "t2Builder t2Builder", steps: lap.steps + lap.steps, readsLabel: true))
		if draw.holdsLoop {
			paths.append(MemberPath(name: "t2Builder anyT3Builder", steps: lap.steps + throughErasedBuilder.steps, readsLabel: false))
		}
		return paths
	}

	/// The probes of `draw`'s graph: for each way to a `T1` and each label it reads `t3` under, which instance it holds,
	/// named by identity: `Root`'s `t3` (`node0.t3`), `nil`, or another.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let rootsInstance = draw.labelDeclaredLazily ? "node0.t3.instance" : "node0.t3"
		return memberPaths(of: draw).flatMap { path in
			draw.read.labels.map { label in
				GraphFuzzerTemplateDraw.ProbePath(
					name: "Root \(path.name) \(label)",
					expression: "{ () -> String in let node0 = \(draw.typePrefix)Root(); let node1 = node0\(path.steps); guard let read = node1.\(label) else { return \"nil\" }; return read === \(rootsInstance) ? \"node0.t3\" : \"other\" }()",
					expected: path.readsLabel ? "node0.t3" : "nil",
				)
			}
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, prefix: String, members: [Member], macro: String = "@Instantiable", conformances: String = "") -> String {
		let parameters = members.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
		var lines = [macro, "public final class \(prefix)\(type): Instantiable\(conformances) {", "    public init(\(parameters)) {"]
		lines += members.map { "        self.\($0.label) = \($0.label)" }
		lines += ["    }", ""]
		lines += members.map { "    \($0.attribute) public let \($0.label): \($0.type)" }
		lines += ["}", ""]
		return lines.joined(separator: "\n")
	}
}
