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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type that fills a place, is forwarded a value and is
/// filled itself, the shape of a fault where a `@Sendable` builder the app fills beneath the second library type was handed
/// `nil` for that value, while a plain place there was handed the value.
///
/// `Base`'s seam `Outer` has the place `first`, which `First`'s seam `FirstFill` fills. `FirstFill` forwards `value` and has
/// the place `second`, which `Second`'s seam `SecondFill` fills. `SecondFill` leaves `place` open for `App`'s `Live`, which
/// receives `value`; `FirstFill` may have such a place of its own (`ownPlace`). `Upper`'s seam `Caller` builds `Outer` where
/// `callerIsBetween`, and `App`'s `Root` builds it otherwise. Where `hasPorch`, `Base`'s seam `Porch` stands beside `Outer`
/// and has a place `first` too. Every type's name starts with `S<seed>_`, so that the
/// comparator compiles many seeds' graphs into one batch.
///
/// What each probe reads: whether the `Live` of an opened place holds the value of the very `FirstFill` it stands beneath,
/// and the tag of the very `SecondFill`, in the first one a builder opens and in the second.
///
/// The axes of the shape matrix the draw draws:
/// - How each place is held: drawn, only if available by value, through an instantiator and through a `Sendable` one.
/// - How `second` is held: drawn, by value, through an instantiator and through a `Sendable` one.
/// - Whether `first` is opened by a `Sendable` builder: drawn.
/// - Whether the second library type reads the value itself: drawn (`secondReadsValue`).
/// - Whether the second library type is forwarded a value of its own, under another label: drawn (`secondForwardsTag`). The
///   app then reads both, that one only if available, since a place of `FirstFill`'s has none.
/// - How the app reads the value: drawn, required or only if available.
/// - Where the value is declared: drawn, before or after `FirstFill`'s places.
/// - Whether the second library type builds `Outer` again, so that the loop leads through three libraries: drawn
///   (`secondBuildsOuterAgain`). The probes then read three rounds, each with a value of its own.
/// - Two parents of the fill between: drawn (`hasPorch`). `Porch` opens `FirstFill` by a builder of the other wrapper than
///   `Outer`'s, so that its two parents call it in two forms.
/// - A library between, which fills the places in the app's stead: drawn. Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A `Sendable` builder of `second` whose `SecondFill` does not read the value, or has a `Sendable` builder place itself:
///   SafeDI refuses it, since the value is bound outside the `@Sendable` function that would read it.
/// - A value `FirstFill` builds or receives, more than eight forwarded values in all, and three fills inside each other: the
///   apps of `SafeDIToolSeamFillFilledItselfTests` hold them.
/// - The tag a place of `FirstFill`'s reads after a round where `Caller` builds the loop: it is `nil`, since a library's loop
///   hands a place only the values that the loop's own library types read. A required read of one is refused.
/// - A loop of one or two libraries: `GraphFuzzerValueHandedOnDraw` and `GraphFuzzerLaterRoundValueDraw` draw those.
/// - A mock: `mock()` takes a library type's places as its own parameters, and hands them nothing.
/// - Declaration order beyond the value's: which place stands first decides nothing here, since no place reads another.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerFillFilledItselfDrawTests`), with its other tests
/// about 70 s of processor time in a debug build.
enum GraphFuzzerFillFilledItselfDraw {
	/// "FillFill" in ASCII.
	static let randomSeedMask: UInt64 = 0x46696C6C46696C6C

	/// How a library type holds a place the app fills.
	enum Place: CaseIterable, Equatable {
		case onlyIfAvailable
		case instantiator
		case sendableInstantiator
	}

	/// How `FirstFill` holds the place that `SecondFill` fills.
	enum Wrapper: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let valueIsDeclaredFirst: Bool
		/// The place of `FirstFill`'s own that the app fills, if it has one.
		let ownPlace: Place?
		let secondWrapper: Wrapper
		/// The place of `SecondFill`; no `Sendable` builder where `secondWrapper` is one.
		let place: Place
		/// Whether `SecondFill` receives the value; always where `secondWrapper` is a `Sendable` builder.
		let secondReadsValue: Bool
		let firstBuilderIsSendable: Bool
		let readIsOnlyIfAvailable: Bool
		let callerIsBetween: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
		/// Whether `SecondFill` forwards `tag`; never where `secondWrapper` is no builder.
		let secondForwardsTag: Bool
		/// Whether `SecondFill` builds `Outer` again.
		let secondBuildsOuterAgain: Bool
		/// Whether `Porch` opens `FirstFill` beside `Outer`.
		let hasPorch: Bool

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let secondWrapper = random.element(of: Wrapper.allCases)
		let secondIsSendable = secondWrapper == .sendableInstantiator
		return Draw(
			seed: seed,
			valueIsDeclaredFirst: random.percentChance(50),
			ownPlace: random.percentChance(40) ? random.element(of: Place.allCases) : nil,
			secondWrapper: secondWrapper,
			place: random.element(of: secondIsSendable ? [.onlyIfAvailable, .instantiator] : Place.allCases),
			secondReadsValue: random.percentChance(40) || secondIsSendable,
			firstBuilderIsSendable: random.percentChance(50),
			readIsOnlyIfAvailable: random.percentChance(50),
			callerIsBetween: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
			secondForwardsTag: random.percentChance(50) && secondWrapper != .value,
			secondBuildsOuterAgain: random.percentChance(40),
			hasPorch: random.percentChance(50),
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "fill filled itself seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Base`, then `First` and `Second`, which don't see each other, `Upper` above them and `App`
	/// above all, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let seam = "@Instantiable(generateDependencyTree: true)"
		func fulfilling(_ type: String, isSeam: Bool) -> String {
			"@Instantiable(\(isSeam ? "generateDependencyTree: true, " : "")fulfillingAdditionalTypes: [(any \(prefix)\(type)).self])"
		}
		func builder(_ label: String, of type: String, fulfilledBy fulfiller: String, forwarding forwarded: String = "()", isSendable: Bool) -> Member {
			Member(
				attribute: "@Instantiated(fulfilledByType: \"\(prefix)\(fulfiller)\")",
				label: label,
				type: "\(isSendable ? "Sendable" : "")ErasedInstantiator<\(forwarded), any \(prefix)\(type)>",
			)
		}
		func member(of place: Place) -> Member {
			switch place {
			case .onlyIfAvailable:
				Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "place", type: "(any \(prefix)Place)?")
			case .instantiator:
				builder("placeBuilder", of: "Place", fulfilledBy: "Live", isSendable: false)
			case .sendableInstantiator:
				builder("placeBuilder", of: "Place", fulfilledBy: "Live", isSendable: true)
			}
		}
		let received = Member(attribute: "@Received", label: "value", type: "\(prefix)Value")
		let outers = [Member(attribute: "@Instantiated", label: "outer", type: "\(prefix)Outer")]
			+ (draw.hasPorch ? [Member(attribute: "@Instantiated", label: "porch", type: "\(prefix)Porch")] : [])
		func opener(_ type: String, isSendable: Bool) -> String {
			declaration(of: "\(prefix)\(type)", macro: seam, members: [builder("first", of: "First", fulfilledBy: "FirstFill", forwarding: "\(prefix)Value", isSendable: isSendable)])
		}
		let forwardedBySecond = draw.secondForwardsTag ? "\(prefix)Tag" : "()"
		let second = switch draw.secondWrapper {
		case .value:
			Member(attribute: "@Instantiated", label: "second", type: "any \(prefix)Second")
		case .instantiator:
			builder("second", of: "Second", fulfilledBy: "SecondFill", forwarding: forwardedBySecond, isSendable: false)
		case .sendableInstantiator:
			builder("second", of: "Second", fulfilledBy: "SecondFill", forwarding: forwardedBySecond, isSendable: true)
		}
		let forwarded = Member(attribute: "@Forwarded", label: "value", type: "\(prefix)Value")
		let firstPlaces = (draw.ownPlace.map { [member(of: $0)] } ?? []) + [second]
		let base = [
			"import SafeDI\n",
			"public protocol \(prefix)Place: Sendable {}\n",
			"public protocol \(prefix)First: Sendable {}\n",
			"public protocol \(prefix)Second: Sendable {}\n",
			declaration(of: "\(prefix)Value"),
			declaration(of: "\(prefix)Tag"),
			opener("Outer", isSendable: draw.firstBuilderIsSendable),
			draw.hasPorch ? opener("Porch", isSendable: !draw.firstBuilderIsSendable) : "",
		]
		let first = [
			"import Base\nimport SafeDI\n",
			declaration(of: "\(prefix)FirstFill", macro: fulfilling("First", isSeam: true), conformances: ", \(prefix)First", members: draw.valueIsDeclaredFirst ? [forwarded] + firstPlaces : firstPlaces + [forwarded]),
		]
		let secondFill = [
			"import Base\nimport SafeDI\n",
			declaration(of: "\(prefix)SecondFill", macro: fulfilling("Second", isSeam: true), conformances: ", \(prefix)Second", members: (draw.secondReadsValue ? [received] : []) + (draw.secondForwardsTag ? [Member(attribute: "@Forwarded", label: "tag", type: "\(prefix)Tag")] : []) + [member(of: draw.place)] + (draw.secondBuildsOuterAgain ? [Member(attribute: "@Instantiated", label: "again", type: "SendableInstantiator<\(prefix)Outer>")] : [])),
		]
		// A module holds a declaration in every graph, so that one compile takes the graphs with and without `Caller`.
		let upper = [
			"import Base\nimport First\nimport SafeDI\nimport Second\n",
			draw.callerIsBetween ? declaration(of: "\(prefix)Caller", macro: seam, members: outers) : "public enum \(prefix)Upper {}\n",
		]
		let app = [
			"import Base\nimport First\nimport SafeDI\nimport Second\nimport Upper\n",
			declaration(of: "\(prefix)Live", macro: fulfilling("Place", isSeam: false), conformances: ", \(prefix)Place", members: [draw.readIsOnlyIfAvailable
					? Member(attribute: "@Received(onlyIfAvailable: true)", label: "value", type: "\(prefix)Value?")
					: received] + (draw.secondForwardsTag ? [Member(attribute: "@Received(onlyIfAvailable: true)", label: "tag", type: "\(prefix)Tag?")] : [])),
			declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true)", members: draw.callerIsBetween
				? [Member(attribute: "@Instantiated", label: "caller", type: "\(prefix)Caller")]
				: outers),
		]
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": content.joined(separator: "\n")], dependencies: dependencies)
		}
		return [
			module("Base", base, dependencies: []),
			module("First", first, dependencies: ["Base"]),
			module("Second", secondFill, dependencies: ["Base"]),
			module("Upper", upper, dependencies: ["Base", "First", "Second"]),
			module("App", app, dependencies: ["Base", "First", "Second", "Upper"]),
		]
	}

	/// The probes of `draw`'s graph: whether the app's type at each place holds the value of the `FirstFill` above it, and the
	/// tag of the `SecondFill` above it.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let holder = "\(prefix)Root()\(draw.callerIsBetween ? ".caller" : "")"
		let open = "(builder.instantiate(\(prefix)Value()) as! \(prefix)FirstFill)"
		let second = "(first.second\(draw.secondWrapper == .value ? "" : ".instantiate(\(draw.secondForwardsTag ? "\(prefix)Tag()" : ""))") as! \(prefix)SecondFill)"
		func probe(_ name: String, fromPorch isFromPorch: Bool = false, opensOneBefore: Bool = false, roundsBefore: Int = 0, _ place: Place, of placeHolder: String, tag: String?) -> GraphFuzzerTemplateDraw.ProbePath {
			let step = switch place {
			case .onlyIfAvailable: ".place"
			case .instantiator, .sendableInstantiator: ".placeBuilder.instantiate()"
			}
			let readsTag = if draw.secondForwardsTag, let tag {
				" && live?.tag === \(tag)"
			} else {
				""
			}
			return GraphFuzzerTemplateDraw.ProbePath(
				name: name,
				expression: "{ (builder: \(draw.firstBuilderIsSendable != isFromPorch ? "Sendable" : "")ErasedInstantiator<\(prefix)Value, any \(prefix)First>) -> String in \(opensOneBefore ? "_ = \(open); " : "")\(roundsBefore > 0 ? "var first = \(open); \(draw.secondForwardsTag ? "var tagBefore: \(prefix)Tag?; " : "")for _ in 0..<\(roundsBefore) { let second = \(second); \(draw.secondForwardsTag ? "tagBefore = second.tag; " : "")first = second.again.instantiate().first.instantiate(\(prefix)Value()) as! \(prefix)FirstFill }" : "let first = \(open)"); let holder = \(placeHolder); let live = holder\(step) as? \(prefix)Live; return live?.value === first.value\(readsTag) ? \"its own value\" : \"another value or none\" }(\(holder).\(isFromPorch ? "porch" : "outer").first)",
				expected: "its own value",
			)
		}
		let probesFromPorch = draw.hasPorch
			? [probe("place of the second beneath the porch", fromPorch: true, draw.place, of: second, tag: "holder.tag")]
			+ (draw.ownPlace.map { [probe("place of the first beneath the porch", fromPorch: true, $0, of: "first", tag: "nil")] } ?? [])
			+ (draw.secondBuildsOuterAgain ? [probe("place of the second after 1 round from the porch", fromPorch: true, roundsBefore: 1, draw.place, of: second, tag: "holder.tag")] : [])
			: []
		return probesFromPorch + [
			probe("place of the second", draw.place, of: second, tag: "holder.tag"),
			probe("place of the second, opened again", opensOneBefore: true, draw.place, of: second, tag: "holder.tag"),
		] + (draw.ownPlace.map { [probe("place of the first", $0, of: "first", tag: "nil")] } ?? [])
			// From the second round on a tag stands above `FirstFill` too, that of the round before. Where `App` builds the loop,
			// its place reads that one; `Caller`'s functions hand on only what the library types of the loop read.
			+ (draw.secondBuildsOuterAgain ? [1, 2] : []).flatMap { rounds in
				[probe("place of the second after \(rounds) rounds", roundsBefore: rounds, draw.place, of: second, tag: "holder.tag")]
					+ (draw.ownPlace.map { [probe("place of the first after \(rounds) rounds", roundsBefore: rounds, $0, of: "first", tag: draw.callerIsBetween ? nil : "tagBefore")] } ?? [])
			}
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
