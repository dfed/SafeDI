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

/// The draw of a value that a test sets in a public mock beside a place of the same label: which types beneath the place get
/// it. One graph is one mock.
///
/// `Porch` is the mocked type and is forwarded a `lamp`. `Vault`, which it builds itself or through `Hall`, instantiates
/// `lamp` only if available. A `Hall` may read the lamp itself or be forwarded one of its own, optional or not (`Hall`). Nothing
/// builds a `Lamp`, so an app leaves it `nil`, and `mock()` takes a builder for it. `Reader`
/// receives `lamp` as `spare`, so `mock()` takes a value for that beside the builder. `Shelf`, which `Vault` builds itself or
/// through `Cupboard`, reads `lamp` beneath the place (`Reading`). In some graphs `Cupboard` instantiates `lamp` only if
/// available too, and in some an `Attic` does so with a `torch`, which the same builder serves unless
/// a `Sendable` wrapper builds `Vault`.
///
/// `Shelf` gets the value a test sets, or else what the builder gives; a rename of an optional names the place, and so gets
/// what the builder gives alone. So does every type beneath a `Hall` that is forwarded a `Lamp`, not a `Lamp?`: that is the
/// value a test sets by its type, and nearer. `Vault`, `Cupboard` and `Attic` hold what the builder gives. SafeDI 2.4.6 builds these values
/// in every graph of the draw. No type gets what `Porch` is forwarded, since the place stands between.
///
/// Every type’s name starts with `P<seed>_`, so that the comparator compiles many seeds’ graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges.
///
/// Cells not drawn, each with its reason:
/// - A loop through `Vault`: SafeDI 2.4.6 gives its later rounds the value on some ways and not on others.
/// - `Vault` as an `actor`: a function that builds one takes what it reads as any other does (`GraphFuzzerActorInMockLoopDraw`).
/// - The mock called by another module’s mock: `GraphFuzzerCallingMockDraw` fills such places.
/// - The integrations apart: the graph is one module without a library type, which both write alike.
enum GraphFuzzerSetMockValueBesidePlaceDraw {
	/// "BesidePl" in ASCII.
	static let randomSeedMask: UInt64 = 0x426573696465506C

	/// How a type builds another.
	enum Edge: String, CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator

		func spelling(of type: String) -> String {
			switch self {
			case .value:
				type
			case .instantiator:
				"Instantiator<\(type)>"
			case .sendableInstantiator:
				"SendableInstantiator<\(type)>"
			}
		}

		/// The step a probe takes across this edge, after the property’s label.
		var step: String {
			switch self {
			case .value:
				""
			case .instantiator, .sendableInstantiator:
				".instantiate()"
			}
		}
	}

	/// How `Shelf` reads the lamp.
	enum Reading: String, CaseIterable, Equatable {
		case receives
		case renames
		/// It renames the optional, `ofType: Lamp?.self`.
		case renamesOptional
	}

	/// What `Hall` holds beside `Vault`.
	enum Hall: String, CaseIterable, Equatable {
		case nothing
		/// The lamp of `Porch`’s mock, which it renames.
		case renamedLamp
		/// A `lamp` that it is forwarded itself, as an optional.
		case forwardedLamp
		/// A `lamp` that it is forwarded itself, which it can’t be without.
		case forwardedRequiredLamp
	}

	/// What `Vault` builds `Shelf` through.
	enum Between: String, CaseIterable, Equatable {
		case nothing
		case cupboard
		/// A `Cupboard` that instantiates `lamp` only if available itself.
		case cupboardWithPlace
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// `nil` where `Porch` builds `Vault` itself.
		let hall: Hall?
		let vaultEdge: Edge
		let between: Between
		let shelfEdge: Edge
		let reading: Reading
		let hasAttic: Bool
		let isReversed: Bool

		var typePrefix: String {
			"P\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let hall = random.percentChance(50) ? random.element(of: Hall.allCases) : nil
		return Draw(
			seed: seed,
			hall: hall,
			vaultEdge: random.element(of: Edge.allCases),
			between: random.element(of: Between.allCases),
			shelfEdge: random.element(of: Edge.allCases),
			reading: random.element(of: Reading.allCases),
			hasAttic: random.percentChance(50),
			isReversed: random.percentChance(50),
		)
	}

	/// `App`, the one module of `draw`.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		[ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import SafeDI\n\n" + declarations(of: draw).joined(separator: "\n")])]
	}

	/// The probes of `draw`’s graph: the value set or not, and the builder given or not. Where a `Sendable` wrapper
	/// builds `Vault`, its place has a `@Sendable` builder, and `Attic`’s a plain one beside it.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = draw.typePrefix
		let hall = switch draw.hall {
		case nil: ""
		case .nothing, .renamedLamp: ".hall"
		case .forwardedLamp, .forwardedRequiredLamp: ".hallBuilder.instantiate(\(prefix)Lamp())"
		}
		let vault = "porch\(hall).vault\(draw.vaultEdge.step)"
		let isSendable = draw.vaultEdge == .sendableInstantiator
		let builders = (draw.hasAttic || !isSendable ? ["\(prefix.lowercased())LampOptionalBuilder: { built }"] : []) + (isSendable ? ["\(prefix.lowercased())LampOptionalSendableBuilder: { built }"] : [])
		return [(true, false), (false, true), (true, true), (false, false)].map { setsValue, givesBuilder in
			let held = givesBuilder ? "built" : "nil"
			let beneath = setsValue && draw.hall != .forwardedRequiredLamp ? "set" : held
			let shelf = draw.between == .nothing ? "vault.shelf\(draw.shelfEdge.step)" : "vault.cupboard.shelf\(draw.shelfEdge.step)"
			var reads = [("vault.lamp", held), draw.reading == .receives ? ("\(shelf).lamp", beneath) : ("\(shelf).spare", draw.reading == .renames ? beneath : held)]
			if draw.between == .cupboardWithPlace {
				reads.append(("vault.cupboard.lamp", held))
			}
			if draw.hasAttic {
				reads.append(("porch.attic.torch", held))
			}
			if setsValue {
				reads.append(("porch.reader.spare", "set"))
			}
			let arguments = ["lamp: forwarded"] + (givesBuilder ? builders : []) + (setsValue ? ["lamp_\(prefix)Lamp: set"] : [])
			return .init(
				name: [setsValue ? "set" : nil, givesBuilder ? "built" : nil].compactMap(\.self).joined(separator: " and "),
				expression: "{ () -> String in let (forwarded, built, set) = (\(prefix)Lamp(), \(prefix)Lamp(), \(prefix)Lamp()); let porch = \(prefix)Porch.mock(\(arguments.joined(separator: ", "))); let vault = \(vault); let lamps: [\(prefix)Lamp?] = [\(reads.map(\.0).joined(separator: ", "))]; return lamps.map { $0 == nil ? \"nil\" : $0 === set ? \"set\" : $0 === built ? \"built\" : $0 === forwarded ? \"forwarded\" : \"another\" }.joined(separator: \" \") }()",
				expected: reads.map(\.1).joined(separator: " "),
			)
		}
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "mock value beside place seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}

	// MARK: Private

	private static func declarations(of draw: Draw) -> [String] {
		let prefix = draw.typePrefix
		let place = ("@Instantiated(onlyIfAvailable: true)", "\(prefix)Lamp?")
		let vault = ("@Instantiated", "vault", draw.vaultEdge.spelling(of: "\(prefix)Vault"))
		let shelf = ("@Instantiated", "shelf", draw.shelfEdge.spelling(of: "\(prefix)Shelf"))
		let reading = switch draw.reading {
		case .receives: ("@Received(onlyIfAvailable: true)", "lamp", "\(prefix)Lamp?")
		case .renames: ("@Received(fulfilledByDependencyNamed: \"lamp\", ofType: \(prefix)Lamp.self, onlyIfAvailable: true)", "spare", "\(prefix)Lamp?")
		case .renamesOptional: ("@Received(fulfilledByDependencyNamed: \"lamp\", ofType: \(prefix)Lamp?.self, onlyIfAvailable: true)", "spare", "\(prefix)Lamp?")
		}
		let hall = switch draw.hall {
		case nil: vault
		case .nothing, .renamedLamp: ("@Instantiated", "hall", "\(prefix)Hall")
		case .forwardedLamp, .forwardedRequiredLamp: ("@Instantiated", "hallBuilder", "Instantiator<\(prefix)Hall>")
		}
		let heldByHall = switch draw.hall {
		case nil, .nothing: [(String, String, String)]()
		case .renamedLamp: [("@Received(fulfilledByDependencyNamed: \"lamp\", ofType: \(prefix)Lamp.self, onlyIfAvailable: true)", "own", "\(prefix)Lamp?")]
		case .forwardedLamp: [("@Forwarded", "lamp", "\(prefix)Lamp?")]
		case .forwardedRequiredLamp: [("@Forwarded", "lamp", "\(prefix)Lamp")]
		}
		func type(_ name: String, attribute: String = "@Instantiable", _ properties: [(String, String, String)]) -> String {
			declaration(of: "\(prefix)\(name)", attribute: attribute, draw.isReversed ? properties.reversed() : properties)
		}
		return [
			"public final class \(prefix)Lamp: Sendable {\n    public init() {}\n}\n",
			type("Porch", attribute: "@Instantiable(generateMock: .public)", [("@Forwarded", "lamp", "\(prefix)Lamp?"), ("@Instantiated", "reader", "\(prefix)Reader"), hall] + (draw.hasAttic ? [("@Instantiated", "attic", "\(prefix)Attic")] : [])),
			type("Reader", [("@Received(fulfilledByDependencyNamed: \"lamp\", ofType: \(prefix)Lamp.self, onlyIfAvailable: true)", "spare", "\(prefix)Lamp?")]),
			type("Vault", [(place.0, "lamp", place.1), draw.between == .nothing ? shelf : ("@Instantiated", "cupboard", "\(prefix)Cupboard")]),
			type("Shelf", [reading]),
		]
			+ (draw.hall == nil ? [] : [type("Hall", heldByHall + [vault])])
			+ (draw.hasAttic ? [type("Attic", [(place.0, "torch", place.1)])] : [])
			+ (draw.between == .nothing ? [] : [type("Cupboard", (draw.between == .cupboardWithPlace ? [(place.0, "lamp", place.1)] : []) + [shelf])])
	}

	private static func declaration(of name: String, attribute: String, _ properties: [(attribute: String, label: String, type: String)]) -> String {
		"""
		\(attribute)
		public final class \(name): Instantiable, @unchecked Sendable {
		    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }

		\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}

		"""
	}
}
