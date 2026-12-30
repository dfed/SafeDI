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

/// The draw of a library type that opens several others, each forwarded values of its own: `House` opens two to five `Room`s, whose
/// places the app’s one `View` fills. `View` opens a `Hall`, whose place the app’s `Picture` fills, and `Picture` reads one of
/// three values. In each room it gets the value that this room is forwarded or builds, else the nearest further out, or SafeDI
/// refuses the app.
///
/// `Core` declares `Hall`, the rooms, `House` and `Manor`, which holds `House`; `Towns` declares `Town`, which opens `Manor` and holds
/// `Hall` too, and which half of the graphs leave out. Every type’s name starts with `F<seed>_`, so that the comparator compiles
/// many seeds’ graphs into one batch.
///
/// What each probe reads: whether the `Picture` in each room, and the `View` there where it reads the value too, hold the nearest
/// value.
///
/// The axes of the shape matrix the draw draws:
/// - The rooms: drawn, two to five, and what each does with each of the values: drawn, nothing, is forwarded it or builds it.
/// - Which value `Picture` reads, required or only if available: drawn.
/// - Which values `Manor` builds: drawn. `Root` builds each, so a value from too far out compiles.
/// - How a room’s place is held, and whether the builder of `Manor` is `Sendable`: drawn.
/// - `Town` between the app and `Manor`: drawn.
/// - Declaration order: drawn for each type.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - Rooms of other libraries: `GraphFuzzerValuePastRowOfLibrariesDraw` draws a value that passes several.
/// - A value that is held lazily, or received under another name: the same draw has both.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerValuesForwardedToRoomsDraw {
	/// "RoomKeys" in ASCII.
	static let randomSeedMask: UInt64 = 0x526F6F6D4B657973

	/// What a room does with one of the values.
	enum Source: CaseIterable, Equatable {
		case none
		case forwarded
		case built
	}

	/// The values’ labels, each of a type of its own.
	static let labels = ["lamp", "rug", "key"]

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// What each room does with each value, by the order of `labels`.
		let rooms: [[Source]]
		/// Whether `Manor` builds each value, by the order of `labels`.
		let manorBuilds: [Bool]
		/// The value that `Picture` reads, as an index of `labels`.
		let valueRead: Int
		let readsOnlyIfAvailable: Bool
		let isReadByView: Bool
		let isPlaceSendable: Bool
		let isManorBuilderSendable: Bool
		let hasTown: Bool
		/// Whether the properties of the rooms, `House`, `Manor`, `Town`, `View` and `Root` stand in the reverse order.
		let isReversed: [Bool]
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// The same app with the properties of every type in the other order.
		var withPropertiesReversed: Draw {
			Draw(
				seed: seed,
				rooms: rooms,
				manorBuilds: manorBuilds,
				valueRead: valueRead,
				readsOnlyIfAvailable: readsOnlyIfAvailable,
				isReadByView: isReadByView,
				isPlaceSendable: isPlaceSendable,
				isManorBuilderSendable: isManorBuilderSendable,
				hasTown: hasTown,
				isReversed: isReversed.map { !$0 },
				integration: integration,
			)
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let valueRead = random.element(of: Array(labels.indices))
		// Where every room has the value itself, the library has nothing to hand past it, so the value read is drawn more often in
		// such graphs than the others.
		let doesEveryRoomHaveTheValue = random.percentChance(60)
		let rooms = (0..<random.element(of: [2, 3, 4, 5])).map { _ in
			labels.indices.map { value in
				value == valueRead && doesEveryRoomHaveTheValue
					? random.element(of: [Source.forwarded, .forwarded, .forwarded, .built])
					: random.element(of: [Source.none, .none, .forwarded, .built])
			}
		}
		return Draw(
			seed: seed,
			rooms: rooms,
			manorBuilds: labels.map { _ in random.percentChance(50) },
			valueRead: valueRead,
			readsOnlyIfAvailable: random.percentChance(40),
			isReadByView: random.percentChance(40),
			isPlaceSendable: random.percentChance(60),
			isManorBuilderSendable: random.percentChance(50),
			hasTown: random.percentChance(50),
			isReversed: (0..<6).map { _ in random.percentChance(50) },
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "values forwarded to rooms seed \(draw.seed)",
			modules: modules(of: draw),
			integration: draw.integration,
			probePaths: probePaths(of: draw),
		)
	}

	/// The modules of `draw`, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = "F\(draw.seed)_"
		let library = "@Instantiable(generateDependencyTree: true)"
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		func value(_ index: Int, attribute: String, isOptional: Bool = false) -> Member {
			Member(attribute: attribute, label: labels[index], type: "\(typeName(ofValue: index, of: draw))\(isOptional ? "?" : "")")
		}
		func declaration(of type: String, macro: String = "@Instantiable", conformance: String? = nil, isReversed: Bool = false, _ members: [Member] = []) -> String {
			let ordered = isReversed ? members.reversed() : members
			return """
			\(macro)
			public final class \(prefix)\(type): Instantiable\(conformance.map { ", \(prefix)\($0)" } ?? ""), @unchecked Sendable {
			    public init(\(ordered.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(ordered.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(ordered.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func fulfilling(_ type: String) -> String {
			"@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\(type)).self])"
		}
		func place(_ label: String, filledBy type: String, of protocolName: String, isSendable: Bool) -> Member {
			Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)\(type)\")", label: label, type: "\(isSendable ? "Sendable" : "")ErasedInstantiator<(), any \(prefix)\(protocolName)>")
		}
		let hallBuilder = instantiated("hallBuilder", "Instantiator<\(prefix)Hall>")
		let manorBuilder = instantiated("manorBuilder", "\(draw.isManorBuilderSendable ? "Sendable" : "")Instantiator<\(prefix)Manor>")
		func room(_ index: Int, _ sources: [Source]) -> String {
			let values: [Member] = sources.enumerated().compactMap { label, source in
				switch source {
				case .none: nil
				case .forwarded: value(label, attribute: "@Forwarded")
				case .built: value(label, attribute: "@Instantiated")
				}
			}
			return declaration(
				of: "Room\(index)",
				macro: library,
				isReversed: draw.isReversed[0],
				values + [place("viewBuilder", filledBy: "View", of: "Viewing", isSendable: draw.isPlaceSendable)],
			)
		}
		let protocols = "public protocol \(prefix)Viewing: AnyObject, Sendable {}\npublic protocol \(prefix)Hanging: AnyObject, Sendable {}\n"
		let values: [String] = labels.map { declaration(of: $0.prefix(1).uppercased() + $0.dropFirst()) }
		let rooms: [String] = draw.rooms.enumerated().map { room($0, $1) }
		let roomBuilders: [Member] = draw.rooms.indices.map { instantiated("room\($0)Builder", "Instantiator<\(prefix)Room\($0)>") }
		let valuesOfManor: [Member] = labels.indices.filter { draw.manorBuilds[$0] }.map { value($0, attribute: "@Instantiated") }
		let core: [String] = [protocols] + values + rooms + [
			declaration(of: "Hall", macro: library, [place("wallBuilder", filledBy: "Picture", of: "Hanging", isSendable: false)]),
			declaration(of: "House", macro: library, isReversed: draw.isReversed[1], roomBuilders),
			declaration(of: "Manor", macro: library, isReversed: draw.isReversed[2], valuesOfManor + [instantiated("house", "\(prefix)House")]),
		]
		let towns = [declaration(of: "Town", macro: library, isReversed: draw.isReversed[3], [manorBuilder, hallBuilder])]
		let read = value(draw.valueRead, attribute: draw.readsOnlyIfAvailable ? "@Received(onlyIfAvailable: true)" : "@Received", isOptional: draw.readsOnlyIfAvailable)
		let valuesOfRoot: [Member] = labels.indices.map { value($0, attribute: "@Instantiated") }
		let app = [
			declaration(of: "Picture", macro: fulfilling("Hanging"), conformance: "Hanging", [read]),
			declaration(of: "View", macro: fulfilling("Viewing"), conformance: "Viewing", isReversed: draw.isReversed[4], (draw.isReadByView ? [read] : []) + [hallBuilder]),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", isReversed: draw.isReversed[5], valuesOfRoot + [draw.hasTown ? instantiated("town", "\(prefix)Town") : manorBuilder]),
		]
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		return [module("Core", core, dependencies: [])]
			+ (draw.hasTown ? [module("Towns", towns, dependencies: ["Core"])] : [])
			+ [module("App", app, dependencies: draw.hasTown ? ["Core", "Towns"] : ["Core"])]
	}

	/// The probes of `draw`’s graph: one for each type that reads the value, in each room.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = "F\(draw.seed)_"
		let label = labels[draw.valueRead]
		return draw.rooms.enumerated().flatMap { index, sources -> [GraphFuzzerTemplateDraw.ProbePath] in
			let forwarded = labels.indices.filter { sources[$0] == .forwarded }
			let nearest = switch sources[draw.valueRead] {
			case .forwarded: "\(label)OfRoom"
			case .built: "room.\(label)"
			case .none: draw.manorBuilds[draw.valueRead] ? "manor.\(label)" : "root.\(label)"
			}
			// An instantiator takes one forwarded value alone, and several as a labeled tuple, in the order the room declares them.
			let ordered = draw.isReversed[0] ? forwarded.reversed() : forwarded
			let arguments = ordered.count == 1
				? "\(labels[ordered[0]])OfRoom"
				: ordered.isEmpty ? "" : "(\(ordered.map { "\(labels[$0]): \(labels[$0])OfRoom" }.joined(separator: ", ")))"
			let statements = ["let root = \(prefix)Root()", "let manor = root.\(draw.hasTown ? "town." : "")manorBuilder.instantiate()"]
				+ forwarded.map { "let \(labels[$0])OfRoom = \(typeName(ofValue: $0, of: draw))()" }
				+ [
					"let room = manor.house.room\(index)Builder.instantiate(\(arguments))",
					"let view = room.viewBuilder.instantiate() as! \(prefix)View",
				]
			func probe(_ name: String, _ read: String) -> GraphFuzzerTemplateDraw.ProbePath {
				.init(
					name: "\(name) in room \(index)",
					expression: "{ () -> String in \(statements.joined(separator: "; ")); return \(read) === \(nearest) ? \"the nearest value\" : \"another value\" }()",
					expected: "the nearest value",
				)
			}
			return (draw.isReadByView ? [probe("the view", "view.\(label)")] : [])
				+ [probe("the picture", "(view.hallBuilder.instantiate().wallBuilder.instantiate() as! \(prefix)Picture).\(label)")]
		}
	}

	private static func typeName(ofValue index: Int, of draw: Draw) -> String {
		"F\(draw.seed)_\(labels[index].prefix(1).uppercased())\(labels[index].dropFirst())"
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
