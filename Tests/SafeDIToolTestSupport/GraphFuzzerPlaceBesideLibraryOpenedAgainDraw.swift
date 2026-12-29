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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a type that fills a library type’s place, holds a place of its own
/// and builds, beside that place, a library type that stands around it already. What fills the place reads what stands beside
/// it, so the type has to build that first, wherever it declares it.
///
/// `Docks`’ library type `Dock` holds the library types `Crane` and `Winch`, with the places `hook` and `drum`. `Yards`’ `Claw`
/// fills `hook`: it has the place `cable`, a `Tag` of its own, and builds a `Winch` again, itself or through a `Trolley`.
/// `Yards`’ `Spool` fills `drum` and has the place `motor`, so that calling `Winch` leads to a place too. `App`’s `Wire` fills
/// `cable` and reads what `Claw` declares beside it. `App`’s `Engine` fills `motor` and may read the `Tag`, so that `Claw` has to
/// build that before it calls `Winch`. Every type’s name starts with `K<seed>_`, so that the comparator compiles
/// many seeds’ graphs into one batch.
///
/// What each probe reads: whether the `Wire` holds the objects that its `Claw` does, and nothing of the `Winch` in `Dock`, and
/// whether the `Engine` in what `Claw` builds again holds its `Tag`, and the one in `Dock` none.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: each order of `Claw`’s three properties comes up in every six seeds.
/// - What `Claw` builds again, and in which form: a `Winch` or a `Trolley` that builds one, by value, through a builder or
///   lazily, each of the six for six seeds in a row.
/// - How the place is held: drawn, a value, required or only if available, or a lazy value.
/// - How `Wire` reads: drawn, required, only if available or under another label, the `Winch` or `Trolley`, the `Tag` or both.
/// - Whether `Engine` reads the `Tag`: drawn, only if available, as nothing declares one above the `Winch` in `Dock`.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - Reading a builder or a lazy value only if available: the macro refuses it.
/// - A `Sendable` form: it decides which level a builder takes, not in which order a type builds its properties.
///   `GraphFuzzerFillInSendableLoopDraw` draws those.
/// - A mock: it builds the library’s types itself, so `Claw` calls no library type there.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerPlaceBesideLibraryOpenedAgainDraw {
	/// "Winch" in ASCII.
	static let randomSeedMask: UInt64 = 0x57696E6368

	/// How `Claw` holds what it builds again.
	enum Form: String, CaseIterable {
		case value = ""
		case instantiator = "Instantiator"
		case lazy = "LazilyInstantiated"

		func holding(_ type: String) -> String {
			self == .value ? type : "\(rawValue)<\(type)>"
		}
	}

	/// How `Claw` holds its place.
	enum PlaceForm: CaseIterable {
		case required
		case onlyIfAvailable
		case lazy
	}

	/// How `Wire` receives a value.
	enum Reading: CaseIterable {
		case required
		case onlyIfAvailable
		case renamed
	}

	/// What `Claw` declares.
	enum Member: CaseIterable {
		case cable
		case builtAgain
		case tag
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// The properties of `Claw`, in the order in which it declares them.
		let members: [Member]
		/// Whether `Claw` builds the `Winch` again through a `Trolley`.
		let buildsTrolley: Bool
		let form: Form
		let placeForm: PlaceForm
		/// How `Wire` reads what `Claw` builds again, or `nil` where it reads the `Tag` alone.
		let readingOfBuiltAgain: Reading?
		/// How `Wire` reads the `Tag`, or `nil` where it reads only what `Claw` builds again.
		let readingOfTag: Reading?
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
		/// Whether `Engine` reads the `Tag`.
		let engineReadsTag: Bool

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"K\(seed)_"
		}

		/// The label of what `Claw` builds again.
		var labelOfBuiltAgain: String {
			buildsTrolley ? "trolley" : "winch"
		}

		/// The type of that property.
		var typeOfBuiltAgain: String {
			form.holding(typePrefix + (buildsTrolley ? "Trolley" : "Winch"))
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let orders: [[Member]] = [
			[.cable, .builtAgain, .tag],
			[.cable, .tag, .builtAgain],
			[.builtAgain, .cable, .tag],
			[.builtAgain, .tag, .cable],
			[.tag, .cable, .builtAgain],
			[.tag, .builtAgain, .cable],
		]
		// Six seeds, one for each order, share a form.
		let rowOfSeed = Int(seed / UInt64(orders.count))
		let form = Form.allCases[rowOfSeed % Form.allCases.count]
		let readings = Reading.allCases.filter { form == .value || $0 != .onlyIfAvailable }
		let read = random.element(of: [(builtAgain: true, tag: false), (builtAgain: true, tag: true), (builtAgain: false, tag: true)])
		let readingOfBuiltAgain = random.element(of: readings)
		let readingOfTag = random.element(of: Reading.allCases)
		return Draw(
			seed: seed,
			members: orders[Int(seed % UInt64(orders.count))],
			buildsTrolley: rowOfSeed / Form.allCases.count % 2 == 1,
			form: form,
			placeForm: random.element(of: PlaceForm.allCases),
			readingOfBuiltAgain: read.builtAgain ? readingOfBuiltAgain : nil,
			readingOfTag: read.tag ? readingOfTag : nil,
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
			engineReadsTag: random.percentChance(50),
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "place beside library opened again seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Docks`, `Yards` and `App`, each above those before it, all in one package.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let docks = [
			"public protocol \(prefix)Hook {}\n",
			"public protocol \(prefix)Drum {}\n",
			declaration(of: "\(prefix)Crane", isLibraryType: true, [Property(label: "hook", type: "any \(prefix)Hook")]),
			declaration(of: "\(prefix)Winch", isLibraryType: true, [Property(label: "drum", type: "any \(prefix)Drum")]),
			declaration(of: "\(prefix)Dock", isLibraryType: true, [Property(label: "crane", type: "\(prefix)Crane"), Property(label: "winch", type: "\(prefix)Winch")]),
		]
		let cable = switch draw.placeForm {
		case .required: Property(label: "cable", type: "any \(prefix)Cable")
		case .onlyIfAvailable: Property(attribute: "@Instantiated(onlyIfAvailable: true)", label: "cable", type: "(any \(prefix)Cable)?")
		case .lazy: Property(label: "cable", type: "LazilyInstantiated<any \(prefix)Cable>")
		}
		let propertiesOfClaw = draw.members.map { member in
			switch member {
			case .cable: cable
			case .builtAgain: Property(label: draw.labelOfBuiltAgain, type: draw.typeOfBuiltAgain)
			case .tag: Property(label: "tag", type: "\(prefix)Tag")
			}
		}
		let yards = [
			"public protocol \(prefix)Cable {}\n",
			"public protocol \(prefix)Motor {}\n",
			declaration(of: "\(prefix)Tag", []),
		] + (draw.buildsTrolley ? [declaration(of: "\(prefix)Trolley", [Property(label: "winch", type: "\(prefix)Winch")])] : []) + [
			declaration(of: "\(prefix)Claw", filling: "\(prefix)Hook", propertiesOfClaw),
			declaration(of: "\(prefix)Spool", filling: "\(prefix)Drum", [Property(label: "motor", type: "any \(prefix)Motor")]),
			declaration(of: "\(prefix)Harbor", isLibraryType: true, [Property(label: "dock", type: "\(prefix)Dock")]),
		]
		let received = (draw.readingOfBuiltAgain.map { [Self.received(draw.labelOfBuiltAgain, type: draw.typeOfBuiltAgain, $0)] } ?? [])
			+ (draw.readingOfTag.map { [Self.received("tag", type: "\(prefix)Tag", $0)] } ?? [])
		let app = [
			declaration(of: "\(prefix)Wire", filling: "\(prefix)Cable", received),
			declaration(of: "\(prefix)Engine", filling: "\(prefix)Motor", draw.engineReadsTag ? [Self.received("tag", type: "\(prefix)Tag", .onlyIfAvailable)] : []),
			declaration(of: "\(prefix)Root", isRoot: true, [Property(label: "harbor", type: "\(prefix)Harbor")]),
		]
		let names = ["Docks", "Yards", "App"]
		return zip(names, [docks, yards, app]).enumerated().map { index, module in
			let dependencies = Array(names.prefix(index))
			return ModuleFixture(
				name: module.0,
				packageName: "port",
				swiftFileContentByFilePath: ["\(module.0).swift": ((dependencies + ["SafeDI"]).map { "import \($0)\n" } + [""] + module.1).joined(separator: "\n")],
				dependencies: dependencies,
			)
		}
	}

	/// The probes of `draw`’s graph: one for each value that `Wire` reads, and one for the `Tag` of each `Engine` that reads it.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let cable = draw.placeForm == .lazy ? "claw.cable.instance" : "claw.cable"
		func probe(_ label: String, _ reading: Reading?, comparison: (String) -> String) -> [GraphFuzzerTemplateDraw.ProbePath] {
			guard let reading else { return [] }
			return [GraphFuzzerTemplateDraw.ProbePath(
				name: "\(label) of the wire",
				expression: "{ (harbor: \(prefix)Harbor) -> String in guard let claw = harbor.dock.crane.hook as? \(prefix)Claw, let wire = \(cable) as? \(prefix)Wire else { return \"no wire\" }; return \(comparison(Self.label(label, reading))) ? \"the claw’s\" : \"another\" }(\(prefix)Root().harbor)",
				expected: "the claw’s",
			)]
		}
		let builtAgain = draw.labelOfBuiltAgain
		return probe(builtAgain, draw.readingOfBuiltAgain) { label in
			switch draw.form {
			case .value: "wire.\(label) === claw.\(builtAgain)"
			// Each call of a builder builds anew, so what tells is that the builder leads to the whole `Winch`.
			case .instantiator: "wire.\(label).instantiate()\(draw.buildsTrolley ? ".winch" : "").drum is \(prefix)Spool"
			case .lazy: "wire.\(label).instance === claw.\(builtAgain).instance"
			}
		} + probe("tag", draw.readingOfTag) { "wire.\($0) === claw.tag" }
			+ (draw.engineReadsTag ? probesOfEngine(of: draw) : [])
	}

	// MARK: Private

	/// The probe for the `Tag` of the `Engine` in what `Claw` builds again, and of the one in `Dock`.
	private static func probesOfEngine(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let builtAgain = switch draw.form {
		case .value: "claw.\(draw.labelOfBuiltAgain)"
		case .instantiator: "claw.\(draw.labelOfBuiltAgain).instantiate()"
		case .lazy: "claw.\(draw.labelOfBuiltAgain).instance"
		}
		func engine(in winch: String) -> String {
			"(\(winch).drum as? \(prefix)Spool)?.motor as? \(prefix)Engine"
		}
		return [GraphFuzzerTemplateDraw.ProbePath(
			name: "tag of the engines",
			expression: "{ (harbor: \(prefix)Harbor) -> String in guard let claw = harbor.dock.crane.hook as? \(prefix)Claw, let engine = \(engine(in: "\(builtAgain)\(draw.buildsTrolley ? ".winch" : "")")), let outerEngine = \(engine(in: "harbor.dock.winch")) else { return \"no engine\" }; return \"\\(engine.tag === claw.tag ? \"the claw’s\" : engine.tag == nil ? \"none\" : \"another\"), \\(outerEngine.tag == nil ? \"none\" : \"another\")\" }(\(prefix)Root().harbor)",
			expected: "the claw’s, none",
		)]
	}

	private struct Property {
		init(attribute: String = "@Instantiated", label: String, type: String) {
			self.attribute = attribute
			self.label = label
			self.type = type
		}

		let attribute: String
		let label: String
		let type: String
	}

	/// The label under which `Wire` holds what it receives as `label`.
	private static func label(_ label: String, _ reading: Reading) -> String {
		switch reading {
		case .required, .onlyIfAvailable: label
		case .renamed: "own\(label.prefix(1).uppercased())\(label.dropFirst())"
		}
	}

	private static func received(_ label: String, type: String, _ reading: Reading) -> Property {
		switch reading {
		case .required: Property(attribute: "@Received", label: label, type: type)
		case .onlyIfAvailable: Property(attribute: "@Received(onlyIfAvailable: true)", label: label, type: "\(type)?")
		case .renamed: Property(attribute: "@Received(fulfilledByDependencyNamed: \"\(label)\", ofType: \(type).self)", label: Self.label(label, reading), type: type)
		}
	}

	private static func declaration(of type: String, isLibraryType: Bool = false, isRoot: Bool = false, filling: String? = nil, _ properties: [Property]) -> String {
		let arguments = (isRoot ? ["isRoot: true"] : [])
			+ (isLibraryType ? ["generateDependencyTree: true"] : [])
			+ (filling.map { ["fulfillingAdditionalTypes: [(any \($0)).self]"] } ?? [])
		return """
		@Instantiable\(arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))")
		public final class \(type): Instantiable\(filling.map { ", \($0)" } ?? "") {
		    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
