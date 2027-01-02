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

/// The draw of a value that a test sets and nothing builds, read by types that a mock’s thread-safe builders make. `App`’s
/// types read `lamp: Lamp?` only if available, and `Lamp`, a class of `Kit`, isn’t `@Instantiable`, so a mock takes the value
/// as an override alone. Each graph holds three shapes, whose types have names of their own:
///
/// - One mock: `Screen` instantiates `lamp` only if available and builds `First`, the top of a chain of one to three types
///   above `Leaf`, in one of five wrappers. Each type of the chain instantiates `lamp` only if available or doesn’t declare
///   it, and builds the next one by value, lazily or by a plain builder. `Leaf` receives `lamp` only if available. In nine
///   graphs of ten `Screen` builds a `Leaf` of its own too, in one of the five wrappers and under the same label or another,
///   so one type gets the mocked type’s value in one place and a nearer one in another. `Screen` also builds `Last`, which
///   instantiates `lamp` only if available, in one of the five wrappers.
/// - Two mocks that share functions: `Main` and `Other` both build `Holder`, whose builder makes a `Hall` that is forwarded a
///   `lamp` of its own. `Main` also builds `Vault`, which instantiates `lamp` only if available, and `End`, which does so in a
///   thread-safe builder in half the graphs. `Hall` and `Vault` reach `Peek`, which receives `lamp`, directly or through
///   `Mid`, a type both of them share. Each of `Holder`, `Hall`, `Mid` and `Peek` has a parameter with a default value in most
///   graphs.
/// - One mock whose value isn’t `Sendable` and has a reader that renames it: `Stage` and `Cabin` instantiate `bulb: Bulb?` only
///   if available, and `Viewer` receives `bulb` only if available as `seen`. `Viewer` is built twice (`ViewerPlaces`): by
///   `Stage` and by `Cabin`, which stands outside a thread-safe builder or in one, or twice by a `Cabin` in one. `Stage` also
///   builds `Rear`, which instantiates `bulb` only if available, in a thread-safe wrapper.
///
/// The probe sets `lamp` in the overrides of `Screen` and of `Main`, reads the name of the value that each type holds, and
/// expects the set value everywhere, but for `Hall` and what stands beneath it, which hold the forwarded one. SafeDI 2.4.6
/// gives the same names, and so does an app that builds the same types and a `Lamp`. It sets `bulb` in those of `Stage` and
/// expects the set value outside thread-safe wrappers and `nil` inside, as SafeDI 2.4.6 gives. An app that builds the same
/// types and a `Bulb` gives a value inside too; a mock that did would capture the override and not compile.
///
/// Every type’s name starts with `T<seed>_`, so that the comparator compiles many seeds’ graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own (`randomSeedMask`), so no corpus graph
/// changes with it.
///
/// Cells not drawn, each with its reason:
/// - A mock that gives `nil` in its thread-safe functions, as SafeDI 2.4.6 does: a lazily instantiated `lamp`, a mocked
///   type that receives `lamp` beside a type that instantiates it, a type of the chain that builds the next one in a
///   thread-safe builder, and the two shapes that `draw(seed:)` names.
/// - A `Lamp` that isn’t `Sendable`: a mock that captures it in a thread-safe function doesn’t compile in SafeDI 2.4.6
///   either. Nor does the third shape’s where `Stage` and a `Cabin` in a thread-safe wrapper build `Viewer` as one property,
///   so they don’t.
/// - Two parents of which one provides the label: `Peek` beneath `Hall` and beneath `Vault` is that cell.
/// - A loop: `SafeDIToolMockLoopUnprovidedReleasedValueTests` holds the loops of a mock.
/// - The integrations apart: `Kit` is a module without a dependency tree and holds only the value, so both integrations
///   write `App` alike.
enum GraphFuzzerSetMockValueDraw {
	/// "SetValue" in ASCII.
	static let randomSeedMask: UInt64 = 0x53657456616C7565
	/// "Viewer" in ASCII. The third shape’s stream.
	static let viewerRandomSeedMask: UInt64 = 0x566965776572

	/// How a type builds another.
	enum Edge: String, CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator
		case lazy
		case sendableLazy

		var isThreadSafe: Bool {
			switch self {
			case .sendableInstantiator, .sendableLazy:
				true
			case .value, .instantiator, .lazy:
				false
			}
		}

		func spelling(of type: String) -> String {
			switch self {
			case .value:
				type
			case .instantiator:
				"Instantiator<\(type)>"
			case .sendableInstantiator:
				"SendableInstantiator<\(type)>"
			case .lazy:
				"LazilyInstantiated<\(type)>"
			case .sendableLazy:
				"SendableLazilyInstantiated<\(type)>"
			}
		}

		/// The step a probe takes across this edge, after the property’s label.
		var step: String {
			switch self {
			case .value:
				""
			case .instantiator, .sendableInstantiator:
				".instantiate()"
			case .lazy, .sendableLazy:
				".instance"
			}
		}
	}

	/// A type of the chain beneath `Screen`.
	struct Link: Equatable {
		/// How the type above builds this one.
		let edge: Edge
		/// Whether the type instantiates `lamp` only if available.
		let declaresValue: Bool
	}

	/// Where the third shape builds `Viewer`.
	enum ViewerPlaces: CaseIterable, Equatable {
		/// In `Stage` and in a `Cabin` that stands outside thread-safe wrappers.
		case outsideTwice
		/// In `Stage` and in a `Cabin` that a thread-safe wrapper builds.
		case outsideAndInside
		/// As two properties of a `Cabin` that a thread-safe wrapper builds.
		case insideTwice
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// The types between `Screen` and `Leaf`, from the top.
		let chain: [Link]
		/// How the last type of the chain builds `Leaf`.
		let leafEdge: Edge
		/// How `Screen` builds a `Leaf` of its own, or `nil` where it doesn’t.
		let screenLeafEdge: Edge?
		/// Whether that `Leaf` has the label of the chain’s.
		let screenLeafHasLabelOfChains: Bool
		/// How `Screen` builds `Last`.
		let lastEdge: Edge
		/// How `Holder` builds `Hall`.
		let hallEdge: Edge
		/// How `Main` builds `End`.
		let endEdge: Edge
		/// Whether `Hall` and `Vault` reach `Peek` through `Mid`.
		let hallReachesPeekThroughMid: Bool
		let vaultReachesPeekThroughMid: Bool
		/// The types of the second shape whose initializer has a parameter with a default value, which a mock can set, so that
		/// the mocks build the type in a function of its own.
		let typesWithDefaultValue: [String]
		/// Whether `Other` builds `Vault` too.
		let otherBuildsVault: Bool
		/// Whether every type’s declaration order is reversed.
		let isReversed: Bool
		let viewerPlaces: ViewerPlaces
		/// How `Stage` builds `Cabin`.
		let cabinEdge: Edge
		/// How `Cabin` builds `Viewer`.
		let viewerEdge: Edge
		/// How `Stage`, or `Cabin` itself, builds the other `Viewer`.
		let otherViewerEdge: Edge
		/// Whether both types build `Viewer` under the same label.
		let viewersShareLabel: Bool
		/// How `Stage` builds `Rear`.
		let rearEdge: Edge

		var typePrefix: String {
			"T\(seed)_"
		}

		var otherViewerLabel: String {
			viewersShareLabel ? "viewer" : "otherViewer"
		}

		var screenLeafLabel: String {
			screenLeafHasLabelOfChains ? "leaf" : "ownLeaf"
		}

		/// Whether `Leaf` gets `Screen`’s value in one thread-safe function and a nearer one in another.
		var readerGetsTwoValuesInThreadSafeFunctions: Bool {
			chain[0].edge.isThreadSafe && chain.contains(where: \.declaresValue) && screenLeafEdge?.isThreadSafe == true
		}

		/// Whether `Leaf` gets `Screen`’s value as one property and a nearer one as another, neither in a thread-safe function,
		/// while `Screen` builds `Last` in one.
		var readerGetsTwoValuesAsTwoProperties: Bool {
			!chain[0].edge.isThreadSafe && chain.contains(where: \.declaresValue) && screenLeafEdge?.isThreadSafe == false && (!screenLeafHasLabelOfChains || screenLeafEdge != leafEdge) && lastEdge.isThreadSafe
		}

		/// Whether both mocks share the function that builds `Peek`, which `Hall` calls in one thread-safe function while
		/// `Main` builds `End` in another.
		var mocksShareThreadSafeBuilder: Bool {
			hallEdge.isThreadSafe && endEdge.isThreadSafe && vaultReachesPeekThroughMid && typesWithDefaultValue.contains("Peek")
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let inner = [Edge.value, .instantiator, .lazy]
		let mostlyThreadSafe = Edge.allCases + [.sendableInstantiator, .sendableLazy]
		let chain = (0..<random.integer(in: 1...3)).map { position in
			Link(edge: random.element(of: position == 0 ? Edge.allCases : inner), declaresValue: random.percentChance(70))
		}
		// 2.4.6 gives thread-safe functions `nil` where `Screen` and the chain build `Leaf` as one property and the chain has a
		// nearer value or stands in such a function itself, and where a thread-safe `Hall` reaches `Peek` through `Mid`.
		let leafEdge = random.element(of: inner)
		let screenLeafEdge = random.percentChance(90) ? random.element(of: Edge.allCases) : nil
		let hallEdge = random.percentChance(70) ? Edge.sendableInstantiator : .instantiator
		let hallReachesPeekThroughMid = random.percentChance(50) && !hallEdge.isThreadSafe
		var viewerRandom = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask ^ viewerRandomSeedMask)
		let threadSafe = Edge.allCases.filter(\.isThreadSafe)
		let viewerPlaces = viewerRandom.element(of: ViewerPlaces.allCases)
		let viewerEdge = viewerRandom.element(of: inner)
		let otherViewerEdge = viewerRandom.element(of: inner)
		let viewersCanShareLabel = switch viewerPlaces {
		case .outsideTwice:
			true
		case .outsideAndInside:
			viewerEdge != otherViewerEdge
		case .insideTwice:
			false
		}
		return Draw(
			seed: seed,
			chain: chain,
			leafEdge: leafEdge,
			screenLeafEdge: screenLeafEdge,
			screenLeafHasLabelOfChains: random.percentChance(50) && !(screenLeafEdge == leafEdge && (chain[0].edge.isThreadSafe || chain.contains(where: \.declaresValue))),
			lastEdge: random.element(of: mostlyThreadSafe),
			hallEdge: hallEdge,
			endEdge: random.element(of: mostlyThreadSafe),
			hallReachesPeekThroughMid: hallReachesPeekThroughMid,
			vaultReachesPeekThroughMid: random.percentChance(70),
			typesWithDefaultValue: ["Holder", "Hall", "Mid", "Peek"].filter { _ in random.percentChance(70) },
			otherBuildsVault: random.percentChance(30),
			isReversed: random.percentChance(50),
			viewerPlaces: viewerPlaces,
			cabinEdge: viewerRandom.element(of: viewerPlaces == .outsideTwice ? inner : threadSafe),
			viewerEdge: viewerEdge,
			otherViewerEdge: otherViewerEdge,
			viewersShareLabel: viewerRandom.percentChance(50) && viewersCanShareLabel,
			rearEdge: viewerRandom.element(of: threadSafe),
		)
	}

	/// The modules of `draw`: `Kit`, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let kit = """
		public final class \(prefix)Lamp: Sendable {
		    public init(_ name: String) { self.name = name }
		    public let name: String
		}
		public final class \(prefix)Bulb {
		    public init(_ name: String) { self.name = name }
		    public let name: String
		}

		"""
		func type(_ name: String, attribute: String = "@Instantiable", _ properties: [(attribute: String, label: String, type: String)]) -> String {
			let properties = draw.isReversed ? properties.reversed() : properties
			let parameters = properties.map { "\($0.label): \($0.type)" } + (draw.typesWithDefaultValue.contains(name) ? ["size: Int = 1"] : [])
			return """
			\(attribute)
			public final class \(prefix)\(name): Instantiable, @unchecked Sendable {
			    public init(\(parameters.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}

			"""
		}
		let mocked = "@Instantiable(generateMock: true)"
		let value = "\(prefix)Lamp?"
		let ownValue = (attribute: "@Instantiated(onlyIfAvailable: true)", label: "lamp", type: value)
		let receivedValue = (attribute: "@Received(onlyIfAvailable: true)", label: "lamp", type: value)
		func built(_ name: String, _ edge: Edge) -> (attribute: String, label: String, type: String) {
			("@Instantiated", name.lowercased(), edge.spelling(of: prefix + name))
		}
		let ownBulb = (attribute: "@Instantiated(onlyIfAvailable: true)", label: "bulb", type: "\(prefix)Bulb?")
		let otherViewer = (attribute: "@Instantiated", label: draw.otherViewerLabel, type: draw.otherViewerEdge.spelling(of: "\(prefix)Viewer"))
		let cabinBuildsBothViewers = draw.viewerPlaces == .insideTwice
		let links = draw.chain.indices.map { index in
			let next = index + 1 < draw.chain.count ? built(linkNames[index + 1], draw.chain[index + 1].edge) : built("Leaf", draw.leafEdge)
			return type(linkNames[index], (draw.chain[index].declaresValue ? [ownValue] : []) + [next])
		}
		let declarations = [
			type("Screen", attribute: mocked, [ownValue, built(linkNames[0], draw.chain[0].edge)] + (draw.screenLeafEdge.map { [("@Instantiated", draw.screenLeafLabel, $0.spelling(of: "\(prefix)Leaf"))] } ?? []) + [built("Last", draw.lastEdge)]),
		] + links + [
			type("Leaf", [receivedValue]),
			type("Last", [ownValue]),
			type("Main", attribute: mocked, [built("Vault", .value), built("Holder", .value), built("End", draw.endEdge)]),
			type("Other", attribute: mocked, [built("Holder", .value)] + (draw.otherBuildsVault ? [built("Vault", .value)] : [])),
			type("Holder", [built("Hall", draw.hallEdge)]),
			type("Hall", [("@Forwarded", "lamp", value), built(draw.hallReachesPeekThroughMid ? "Mid" : "Peek", .value)]),
			type("Vault", [ownValue, built(draw.vaultReachesPeekThroughMid ? "Mid" : "Peek", .value)]),
			type("Peek", [receivedValue]),
			type("End", [ownValue]),
			type("Stage", attribute: mocked, [ownBulb, built("Cabin", draw.cabinEdge), built("Rear", draw.rearEdge)] + (cabinBuildsBothViewers ? [] : [otherViewer])),
			type("Cabin", [ownBulb, built("Viewer", draw.viewerEdge)] + (cabinBuildsBothViewers ? [otherViewer] : [])),
			type("Viewer", [("@Received(fulfilledByDependencyNamed: \"bulb\", ofType: \(prefix)Bulb.self, onlyIfAvailable: true)", "seen", "\(prefix)Bulb?")]),
			type("Rear", [ownBulb]),
		] + (draw.hallReachesPeekThroughMid || draw.vaultReachesPeekThroughMid ? [type("Mid", [built("Peek", .value)])] : [])
		return [
			ModuleFixture(name: "Kit", packageName: "kitpkg", swiftFileContentByFilePath: ["Kit.swift": kit]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import Kit\nimport SafeDI\n\n" + declarations.joined(separator: "\n")], dependencies: ["Kit"]),
		]
	}

	/// The probes of `draw`’s graph, one for each mock whose value it sets, each reading the names of the values that the mock’s types hold.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = draw.typePrefix
		func probe(_ name: String, _ statements: [String], _ reads: [(holder: String, name: String)]) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
			probeOfValues(name, statements, reads.map { ("\($0.holder).lamp", $0.name) })
		}
		func probeOfValues(_ name: String, _ statements: [String], _ reads: [(value: String, name: String)]) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
			let read = "return [\(reads.map(\.value).joined(separator: ", "))].map { $0?.name ?? \"nil\" }.joined(separator: \" \")"
			return .init(name: name, expression: "{ () -> String in \((statements + [read]).joined(separator: "; ")) }()", expected: reads.map(\.name).joined(separator: " "))
		}
		func mock(_ name: String) -> String {
			"\(prefix)\(name).mock(safeDIOverrides: .init(lamp: \(prefix)Lamp(\"set\")))"
		}
		var statements = ["let screen = \(mock("Screen"))"]
		var reads = [(holder: "screen", name: "set")]
		var above = "screen"
		for (link, name) in zip(draw.chain, linkNames.map { $0.lowercased() }) {
			statements.append("let \(name) = \(above).\(name)\(link.edge.step)")
			if link.declaresValue {
				reads.append((name, "set"))
			}
			above = name
		}
		reads.append(("\(above).leaf\(draw.leafEdge.step)", "set"))
		if let screenLeafEdge = draw.screenLeafEdge {
			reads.append(("screen.\(draw.screenLeafLabel)\(screenLeafEdge.step)", "set"))
		}
		reads.append(("screen.last\(draw.lastEdge.step)", "set"))
		let nameInCabin = draw.cabinEdge.isThreadSafe ? "nil" : "set"
		return [
			probe("screen", statements, reads),
			probe("main", ["let main = \(mock("Main"))", "let hall = main.holder.hall.instantiate(\(prefix)Lamp(\"own\"))"], [
				("main.vault", "set"),
				("main.vault\(draw.vaultReachesPeekThroughMid ? ".mid" : "").peek", "set"),
				("main.end\(draw.endEdge.step)", "set"),
				("hall", "own"),
				("hall\(draw.hallReachesPeekThroughMid ? ".mid" : "").peek", "own"),
			]),
			probeOfValues("stage", ["let stage = \(prefix)Stage.mock(safeDIOverrides: .init(bulb: \(prefix)Bulb(\"set\")))", "let cabin = stage.cabin\(draw.cabinEdge.step)"], [
				("stage.bulb", "set"),
				("cabin.bulb", nameInCabin),
				("cabin.viewer\(draw.viewerEdge.step).seen", nameInCabin),
				("\(draw.viewerPlaces == .insideTwice ? "cabin" : "stage").\(draw.otherViewerLabel)\(draw.otherViewerEdge.step).seen", draw.viewerPlaces == .insideTwice ? nameInCabin : "set"),
				("stage.rear\(draw.rearEdge.step).bulb", "nil"),
			]),
		]
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "set mock value seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}

	// MARK: Private

	private static let linkNames = ["First", "Second", "Third"]
}
