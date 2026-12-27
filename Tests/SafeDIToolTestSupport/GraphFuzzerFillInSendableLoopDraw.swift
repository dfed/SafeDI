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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type that fills another library’s place with a type that
/// opens that place again, the shape of a fault where the fill’s function stayed plain though a `Sendable` builder beneath it
/// opened it again: from the second round on the fill’s own place got `nil`, or SafeDI refused the library.
///
/// `Base`’s seam `Screen` builds `Row`, which leaves the place `badge` open. `Upper`’s seam `Caller` builds `Screen` and fills
/// `badge` with `Fill`, which leads back to that place and has the place `extra`, filled by `App`’s `Live`. `Outer`’s seam
/// builds `Caller` where `libraryIsBetween`, and `App`’s `Root` builds it otherwise. Every type’s name starts with `S<seed>_`,
/// so that the comparator compiles many seeds’ graphs into one batch.
///
/// What each probe reads: whether every round of the loop holds a `Live` of its own, with a note where it reads one, four rounds deep, in the first `Screen`
/// `Caller`’s builder opens and in the second.
///
/// The axes of the shape matrix the draw draws:
/// - The way back to the place: drawn (`Way`), from the fill itself, from a type it builds, or through two builders in turn.
///   `draw(seed:liveReadsNote:leadsThroughSecondLibrary:)` draws the ways through another library type of `Base`, `Second`,
///   which opens `Row` itself and binds a value of `Screen`’s type in half of them.
/// - Whether the builder that closes the loop is `Sendable`: drawn, but for `Way.row` (below).
/// - Whether `Caller` opens `Screen` with a `Sendable` builder: drawn.
/// - Two ways back at once: `drawLeadingBackTwoWays(seed:)` draws a fill with a plain builder of `Screen`, held by the fill
///   itself or by a type it builds, beside a `Sendable` builder of `Row`, which binds a note that the fill receives, always or
///   only if available, and `Live` reads. `Caller` opens no `Row` itself, or one with a plain or a `Sendable` builder, declared before or after `Screen`’s.
///   With `callerHoldsFill` it holds a `Fill` of its own too, before or after them, which receives no note, and its `Live` none.
/// - How `Row` holds `badge`: drawn, by value, lazily and through an instantiator.
/// - Whether `extra` is built only if available: drawn. Declaration order in `Fill`: drawn.
/// - A library between: drawn. Integrations: both are drawn.
/// - Whether `Fill` requires the value that `Live` reads: drawn, where `Live` reads one.
/// - Whether `Live` reads a value that `Screen` binds: the caller of the draw says. Where a `Sendable` builder builds a reader
///   without a library type that binds the value anew (`Draw.isRefused`), SafeDI refuses it, as release 2.4.6 does.
///
/// Cells not drawn, each with its reason:
/// - A plain builder in `Way.row`: SafeDI refuses it, as release 2.4.6 does.
/// - A value the loop hands on: `GraphFuzzerValueHandedOnDraw` and `GraphFuzzerLaterRoundValueDraw` draw those, and
///   `GraphFuzzerLoopBuilderReadByFillDraw` the loop’s own builder read as a value.
/// - A value that isn’t `Sendable` beside a `Sendable` builder: Swift refuses the capture, as with release 2.4.6.
/// - A mock: `mock()` takes a library type’s places as its own parameters, and hands them nothing.
/// - Two parents of one fill: a builder makes a new `Fill` for each caller, so a second parent repeats the first.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerFillInSendableLoopDraw {
	/// "FillLoop" in ASCII.
	static let randomSeedMask: UInt64 = 0x46696C6C4C6F6F70

	/// How the fill leads back to the place it fills.
	enum Way: CaseIterable, Equatable {
		/// `Fill` holds a builder of `Row`, beneath `Screen`.
		case row
		/// `Fill` holds a builder of `Screen`, under the label `Caller` holds it by.
		case screen
		/// `Fill` holds a builder of `Screen` under another label.
		case screenByAnotherLabel
		/// `Fill` builds `Link`, whose builder makes `Back`, which builds `Link` again; both read `extra`.
		case child
		/// `Fill` holds a builder of `Other`, which holds a plain builder of `Screen`; both read `extra`.
		case inTurn
		/// `Fill` holds a builder of `Second`, a library type beside `Screen` that opens `Row` itself.
		case secondLibrary
		/// `Fill` holds a builder of `Other`, which holds a plain builder of `Second`.
		case secondLibraryInTurn
		/// `Fill` holds a `Sendable` builder of `Row` and a plain one of `Screen`.
		case rowAndScreen
		/// `Fill` holds a `Sendable` builder of `Row` and builds `Link`, which holds a plain one of `Screen`.
		case rowAndScreenThroughChild

		static let throughOneLibrary: [Way] = [.row, .screen, .screenByAnotherLabel, .child, .inTurn]
		static let throughSecondLibrary: [Way] = [.secondLibrary, .secondLibraryInTurn]
		static let twoAtOnce: [Way] = [.rowAndScreen, .rowAndScreenThroughChild]
	}

	/// How `Row` holds the place that `Fill` fills.
	enum Wrapper: CaseIterable, Equatable {
		case value
		case lazy
		case instantiator
	}

	/// How `Caller` opens a `Row` of its own beside `Screen`, where the fill leads back two ways.
	enum CallersRowBuilder: CaseIterable, Equatable {
		case missing
		case plain
		case sendable
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let way: Way
		/// Whether the builder in `Fill` (`Link`’s for `Way.child`) is `Sendable`; always for `Way.row`.
		let loopIsSendable: Bool
		let callerBuilderIsSendable: Bool
		let wrapper: Wrapper
		let extraIsOnlyIfAvailable: Bool
		let extraIsDeclaredFirst: Bool
		let libraryIsBetween: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
		/// Whether `Screen` binds a `Note` that `Live` receives only if available.
		let liveReadsNote: Bool
		/// Whether `Second` binds a `Note` of its own, where the way back leads through it.
		let secondLibraryBindsNote: Bool
		/// Whether `Fill` receives the note that `Live` reads.
		let fillReceivesNote: Bool
		/// Whether the fill that leads back two ways receives the note only if available.
		let twoWaysFillReceivesNoteOnlyIfAvailable: Bool
		let callersRowBuilder: CallersRowBuilder
		/// Whether `Caller` declares its builder of `Row` before the one of `Screen`.
		let callersRowIsDeclaredFirst: Bool
		/// Whether `Caller` holds a `Fill` beside its builders. It stands in no `Row`, so nothing hands it a note.
		let callerHoldsFill: Bool
		/// Whether `Caller` declares that `Fill` before its builders.
		let callersFillIsDeclaredFirst: Bool

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			let wayPrefix = Way.throughSecondLibrary.contains(way) ? "T" : callerHoldsFill ? "H" : Way.twoAtOnce.contains(way) ? (twoWaysFillReceivesNoteOnlyIfAvailable ? "O" : "W") : ""
			return "\(wayPrefix)\(liveReadsNote ? "N" : "S")\(seed)_"
		}

		/// Whether SafeDI refuses the graph: a `Sendable` builder builds a type that has the place `extra` without a library type
		/// that binds a new note, in a `@Sendable` function that can’t capture the note, which needn’t be `Sendable`.
		var isRefused: Bool {
			switch way {
			case .row, .child, .inTurn:
				liveReadsNote && loopIsSendable
			case .screen, .screenByAnotherLabel, .rowAndScreen, .rowAndScreenThroughChild:
				false
			case .secondLibrary, .secondLibraryInTurn:
				liveReadsNote && loopIsSendable && !secondLibraryBindsNote
			}
		}
	}

	static func draw(seed: UInt64, liveReadsNote: Bool = false, leadsThroughSecondLibrary: Bool = false) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let way = random.element(of: leadsThroughSecondLibrary ? Way.throughSecondLibrary : Way.throughOneLibrary)
		return Draw(
			seed: seed,
			way: way,
			loopIsSendable: random.percentChance(60) || way == .row,
			callerBuilderIsSendable: random.percentChance(50),
			wrapper: random.element(of: Wrapper.allCases),
			extraIsOnlyIfAvailable: random.percentChance(50),
			extraIsDeclaredFirst: random.percentChance(50),
			libraryIsBetween: random.percentChance(40),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
			liveReadsNote: liveReadsNote,
			secondLibraryBindsNote: random.percentChance(50) && leadsThroughSecondLibrary,
			fillReceivesNote: random.percentChance(50) && liveReadsNote,
			twoWaysFillReceivesNoteOnlyIfAvailable: false,
			callersRowBuilder: .missing,
			callersRowIsDeclaredFirst: false,
			callerHoldsFill: false,
			callersFillIsDeclaredFirst: false,
		)
	}

	/// The draw of `seed` whose fill leads back two ways at once, with a note that each `Row` binds and the fill receives, only
	/// if available where `callerHoldsFill`, since nothing hands that fill one.
	static func drawLeadingBackTwoWays(seed: UInt64, twoWaysFillReceivesNoteOnlyIfAvailable: Bool = false, callerHoldsFill: Bool = false) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			way: random.element(of: Way.twoAtOnce),
			loopIsSendable: true,
			callerBuilderIsSendable: random.percentChance(30),
			wrapper: random.element(of: Wrapper.allCases),
			extraIsOnlyIfAvailable: random.percentChance(50),
			extraIsDeclaredFirst: random.percentChance(50),
			libraryIsBetween: random.percentChance(40),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
			liveReadsNote: true,
			secondLibraryBindsNote: false,
			fillReceivesNote: false,
			twoWaysFillReceivesNoteOnlyIfAvailable: twoWaysFillReceivesNoteOnlyIfAvailable || callerHoldsFill,
			callersRowBuilder: random.element(of: CallersRowBuilder.allCases),
			callersRowIsDeclaredFirst: random.percentChance(50),
			callerHoldsFill: callerHoldsFill,
			callersFillIsDeclaredFirst: random.percentChance(50) && callerHoldsFill,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "fill in Sendable loop seed \(draw.seed)\(draw.liveReadsNote ? " with a note" : "")\(Way.throughSecondLibrary.contains(draw.way) ? " through a second library" : "")\(Way.twoAtOnce.contains(draw.way) ? " two ways" : "")\(draw.callerHoldsFill ? " beside a fill" : "")", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Base`, `Upper` above it, `Outer` above both and `App` above all, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let seam = "@Instantiable(generateDependencyTree: true)"
		func fulfilling(_ type: String) -> String {
			"@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\(type)).self])"
		}
		func builder(_ label: String, of type: String, isSendable: Bool) -> Member {
			Member(attribute: "@Instantiated", label: label, type: "\(isSendable ? "Sendable" : "")Instantiator<\(prefix)\(type)>")
		}
		let badgeType = switch draw.wrapper {
		case .value: "any \(prefix)Badge"
		case .lazy: "LazilyInstantiated<any \(prefix)Badge>"
		case .instantiator: "ErasedInstantiator<(), any \(prefix)Badge>"
		}
		let badge = Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Fill\")", label: "badge", type: badgeType)
		let extra = draw.extraIsOnlyIfAvailable
			? Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "extra", type: "(any \(prefix)Extra)?")
			: Member(attribute: "@Instantiated", label: "extra", type: "any \(prefix)Extra")
		func withExtra(_ members: Member...) -> [Member] {
			draw.extraIsDeclaredFirst ? [extra] + members.reversed() : members + [extra]
		}
		let note = Member(attribute: "@Instantiated", label: "note", type: "\(prefix)Note")
		let receivedNote = Member(attribute: "@Received", label: "note", type: "\(prefix)Note")
		let twoWaysNote = draw.twoWaysFillReceivesNoteOnlyIfAvailable ? Member(attribute: "@Received(onlyIfAvailable: true)", label: "note", type: "\(prefix)Note?") : receivedNote
		let isTwoWays = Way.twoAtOnce.contains(draw.way)
		let link = Member(attribute: "@Instantiated", label: "link", type: "\(prefix)Link")
		let fillMembers = switch draw.way {
		case .row: withExtra(builder("rowBuilder", of: "Row", isSendable: draw.loopIsSendable))
		case .screen: withExtra(builder("screenBuilder", of: "Screen", isSendable: draw.loopIsSendable))
		case .screenByAnotherLabel: withExtra(builder("againBuilder", of: "Screen", isSendable: draw.loopIsSendable))
		case .child: withExtra(link)
		case .inTurn, .secondLibraryInTurn: withExtra(builder("otherBuilder", of: "Other", isSendable: draw.loopIsSendable))
		case .secondLibrary: withExtra(builder("secondBuilder", of: "Second", isSendable: draw.loopIsSendable))
		case .rowAndScreen: withExtra(twoWaysNote, builder("screenBuilder", of: "Screen", isSendable: false), builder("rowBuilder", of: "Row", isSendable: draw.loopIsSendable))
		case .rowAndScreenThroughChild: withExtra(twoWaysNote, link, builder("rowBuilder", of: "Row", isSendable: draw.loopIsSendable))
		}
		let beneathFill = switch draw.way {
		case .row, .screen, .screenByAnotherLabel, .secondLibrary, .rowAndScreen:
			[String]()
		case .child:
			[
				declaration(of: "\(prefix)Link", members: withExtra(builder("backBuilder", of: "Back", isSendable: draw.loopIsSendable))),
				declaration(of: "\(prefix)Back", members: [link]),
			]
		case .inTurn:
			[declaration(of: "\(prefix)Other", members: withExtra(builder("againBuilder", of: "Screen", isSendable: false)))]
		case .secondLibraryInTurn:
			[declaration(of: "\(prefix)Other", members: [builder("secondBuilder", of: "Second", isSendable: false)])]
		case .rowAndScreenThroughChild:
			[declaration(of: "\(prefix)Link", members: [builder("screenBuilder", of: "Screen", isSendable: false)])]
		}
		let callersScreen = builder("screenBuilder", of: "Screen", isSendable: draw.callerBuilderIsSendable)
		let callersRow: Member? = switch draw.callersRowBuilder {
		case .missing: nil
		case .plain: builder("rowBuilder", of: "Row", isSendable: false)
		case .sendable: builder("rowBuilder", of: "Row", isSendable: true)
		}
		let callersBuilders = (draw.callersRowIsDeclaredFirst ? [callersRow, callersScreen] : [callersScreen, callersRow]).compactMap(\.self)
		let callersFill = draw.callerHoldsFill ? [Member(attribute: "@Instantiated", label: "fill", type: "\(prefix)Fill")] : []
		let base = [
			"import SafeDI\n",
			"public protocol \(prefix)Badge: Sendable {}\n",
			"public protocol \(prefix)Extra: Sendable {}\n",
			declaration(of: "\(prefix)Row", members: isTwoWays ? [badge, note] : [badge]),
			declaration(of: "\(prefix)Screen", macro: seam, members: [builder("rowBuilder", of: "Row", isSendable: false)] + (draw.liveReadsNote && !isTwoWays ? [note] : [])),
		] + (Way.throughSecondLibrary.contains(draw.way) ? [
			declaration(of: "\(prefix)Second", macro: seam, members: [builder("rowBuilder", of: "Row", isSendable: false)] + (draw.liveReadsNote && draw.secondLibraryBindsNote ? [note] : [])),
		] : []) + (draw.liveReadsNote ? [declaration(of: "\(prefix)Note")] : [])
		let upper = [
			"import Base\nimport SafeDI\n",
			declaration(of: "\(prefix)Fill", macro: fulfilling("Badge"), conformances: ", \(prefix)Badge", members: (draw.fillReceivesNote ? [Member(attribute: "@Received", label: "note", type: "\(prefix)Note")] : []) + fillMembers),
		] + beneathFill + [
			declaration(of: "\(prefix)Caller", macro: seam, members: draw.callersFillIsDeclaredFirst ? callersFill + callersBuilders : callersBuilders + callersFill),
		]
		let caller = Member(attribute: "@Instantiated", label: "caller", type: "\(prefix)Caller")
		// A module holds a declaration in every graph, so that one compile takes the graphs with and without a library between.
		let outer = [
			"import Base\nimport SafeDI\nimport Upper\n",
			draw.libraryIsBetween ? declaration(of: "\(prefix)Outer", macro: seam, members: [caller]) : "public enum \(prefix)NoOuter {}\n",
		]
		let app = [
			"import Base\nimport Outer\nimport SafeDI\nimport Upper\n",
			declaration(of: "\(prefix)Live", macro: fulfilling("Extra"), conformances: ", \(prefix)Extra", members: draw.liveReadsNote ? [Member(attribute: "@Received(onlyIfAvailable: true)", label: "note", type: "\(prefix)Note?")] : []),
			declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true)", members: [draw.libraryIsBetween
					? Member(attribute: "@Instantiated", label: "outer", type: "\(prefix)Outer")
					: caller]),
		]
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": content.joined(separator: "\n")], dependencies: dependencies)
		}
		return [
			module("Base", base, dependencies: []),
			module("Upper", upper, dependencies: ["Base"]),
			module("Outer", outer, dependencies: ["Base", "Upper"]),
			module("App", app, dependencies: ["Base", "Upper", "Outer"]),
		]
	}

	/// The probes of `draw`'s graph: whether each of four rounds holds a `Live` of its own.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let caller = "\(prefix)Root()\(draw.libraryIsBetween ? ".outer" : "").caller"
		let builder = "\(caller).screenBuilder"
		let builderType = "\(draw.callerBuilderIsSendable ? "Sendable" : "")Instantiator<\(prefix)Screen>"
		func fill(ofRow row: String) -> String {
			switch draw.wrapper {
			case .value: "(\(row).badge as! \(prefix)Fill)"
			case .lazy: "(\(row).badge.instance as! \(prefix)Fill)"
			case .instantiator: "(\(row).badge.instantiate() as! \(prefix)Fill)"
			}
		}
		// Each way back in turn, after the round's place is compared with the note of the round's own `Row`.
		func roundOfTwoWays(screenBuilder: String) -> String {
			"note(holder.extra); if (holder.extra as? \(prefix)Live)?.note !== holder.note { isMissingOrOld = true }; holder = \(fill(ofRow: "(round.isMultiple(of: 2) ? holder.rowBuilder.instantiate() : \(screenBuilder).instantiate().rowBuilder.instantiate())"))"
		}
		let round = switch draw.way {
		case .row: "note(holder.extra); holder = \(fill(ofRow: "holder.rowBuilder.instantiate()"))"
		case .screen: "note(holder.extra); holder = \(fill(ofRow: "holder.screenBuilder.instantiate().rowBuilder.instantiate()"))"
		case .screenByAnotherLabel: "note(holder.extra); holder = \(fill(ofRow: "holder.againBuilder.instantiate().rowBuilder.instantiate()"))"
		case .child: "note(holder.extra); holder = holder.backBuilder.instantiate().link"
		case .inTurn: "note(holder.extra); let other = holder.otherBuilder.instantiate(); note(other.extra); holder = \(fill(ofRow: "other.againBuilder.instantiate().rowBuilder.instantiate()"))"
		case .secondLibrary: "note(holder.extra); holder = \(fill(ofRow: "holder.secondBuilder.instantiate().rowBuilder.instantiate()"))"
		case .secondLibraryInTurn: "note(holder.extra); holder = \(fill(ofRow: "holder.otherBuilder.instantiate().secondBuilder.instantiate().rowBuilder.instantiate()"))"
		case .rowAndScreen: roundOfTwoWays(screenBuilder: "holder.screenBuilder")
		case .rowAndScreenThroughChild: roundOfTwoWays(screenBuilder: "holder.link.screenBuilder")
		}
		let hasNote = draw.liveReadsNote ? ", live.note != nil" : ""
		let seen = "var seen = [\(prefix)Live](); var isMissingOrOld = false; func note(_ extra: (any \(prefix)Extra)?) { if let live = extra as? \(prefix)Live, !seen.contains(where: { $0 === live })\(hasNote) { seen.append(live) } else { isMissingOrOld = true } }"
		let rounds = "for \(Way.twoAtOnce.contains(draw.way) ? "round" : "_") in 0..<4 { \(round) }; return isMissingOrOld ? \"none or an earlier one\" : \"one of its own\""
		func probe(_ name: String, opensOneBefore: Bool, opensCallersRow: Bool = false) -> GraphFuzzerTemplateDraw.ProbePath {
			let first = fill(ofRow: opensCallersRow ? "builder.instantiate()" : "builder.instantiate().rowBuilder.instantiate()")
			let builder = opensCallersRow ? "\(caller).rowBuilder" : builder
			let builderType = opensCallersRow ? "\(draw.callersRowBuilder == .sendable ? "Sendable" : "")Instantiator<\(prefix)Row>" : builderType
			return GraphFuzzerTemplateDraw.ProbePath(
				name: name,
				expression: "{ (builder: \(builderType)) -> String in \(seen); \(opensOneBefore ? "_ = builder.instantiate(); " : "")var holder = \(first)\(draw.way == .child ? ".link" : ""); \(rounds) }(\(builder))",
				expected: "one of its own",
			)
		}
		// The way from the fill that `Caller` holds, whose own place reads no note, by each of the fill's builders.
		func probeFromCallersFill(by way: String, row: String) -> GraphFuzzerTemplateDraw.ProbePath {
			GraphFuzzerTemplateDraw.ProbePath(
				name: "extra of each round from the caller’s own fill by its \(way)",
				expression: "{ (callersFill: \(prefix)Fill) -> String in \(seen); if let live = callersFill.extra as (any \(prefix)Extra)? as? \(prefix)Live, live.note == nil {} else { isMissingOrOld = true }; var holder = \(fill(ofRow: row)); \(rounds) }(\(caller).fill)",
				expected: "one of its own",
			)
		}
		let callersFillsScreenBuilder = draw.way == .rowAndScreenThroughChild ? "callersFill.link.screenBuilder" : "callersFill.screenBuilder"
		return [
			probe("extra of each round", opensOneBefore: false),
			probe("extra of each round, opened again", opensOneBefore: true),
		] + (draw.callersRowBuilder == .missing ? [] : [probe("extra of each round from the caller’s own row", opensOneBefore: false, opensCallersRow: true)]) + (draw.callerHoldsFill ? [
			probeFromCallersFill(by: "row", row: "callersFill.rowBuilder.instantiate()"),
			probeFromCallersFill(by: "screen", row: "\(callersFillsScreenBuilder).instantiate().rowBuilder.instantiate()"),
		] : [])
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String = "@Instantiable", conformances: String = "", members: [Member] = []) -> String {
		"""
		\(macro)
		public final class \(type): Instantiable\(conformances), @unchecked Sendable {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
