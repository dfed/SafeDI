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

/// The draw of an erased instantiator whose first generic argument isn’t what the type it builds forwards, where a call of
/// another module’s type leads to it: the shape of a fault where a mock was written over such a declaration, and Swift refused
/// the mock or it dropped a forwarded value without a word.
///
/// `Lamp` (module `Kit`) leaves `oil` open and holds a `Wick` that `App` can’t see, so `App`’s `House` builds it by calling its
/// public mock or, as a library type, its own initializer. `Filler` fills the place. The wrong instantiator stands on `Filler`,
/// on the `Pump` that it builds, or it is the place itself. In some graphs a `Shed` beside the call holds a wrong one too, and
/// in some every instantiator is right.
///
/// What each graph expects is the error that SafeDI 2.4.6 gives: it names the wrong instantiator that `House` builds first, in
/// the order it declares what it builds. A graph with none generates code that compiles.
///
/// The axes of the shape matrix the draw draws:
/// - What `House` calls: drawn (`Callee`).
/// - Where the wrong instantiator stands: drawn (`Position`), and how it is wrong (`Mismatch`).
/// - Loops: drawn (`Loop`), none, `Lamp` building itself again, or `Filler` calling the `Lamp` whose place it fills.
/// - The wrapper, which is the loop’s too: plain and `Sendable`.
/// - Declaration order: drawn, each type’s properties as listed or in reverse.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A `Shed` beside a library’s own tree: SafeDI has named the first of the two in the library’s order since before the fault,
///   and 2.4.6 the first in the property order. Either names a mistake that is there.
/// - Values: a refused graph has none, and other draws read those of erased instantiators that are right.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it.
enum GraphFuzzerWrongErasedInstantiatorDraw {
	/// "WrongErs" in ASCII.
	static let randomSeedMask: UInt64 = 0x57726F6E67457273

	/// How `Lamp` lets another module build it.
	enum Callee: CaseIterable, Equatable {
		case publicMock
		case publicMockOfLibraryType
		/// `House` is a root, and no mock is generated.
		case libraryType

		var arguments: String {
			switch self {
			case .publicMock: "generateMock: .public"
			case .publicMockOfLibraryType: "generateDependencyTree: true, generateMock: .public"
			case .libraryType: "generateDependencyTree: true"
			}
		}
	}

	/// Where the drawn instantiator stands.
	enum Position: CaseIterable, Equatable {
		case filler
		/// On `Pump`, which `Filler` builds.
		case beneathFiller
		/// The place of `Lamp`, which builds a `Filler`.
		case place
	}

	enum Loop: CaseIterable, Equatable {
		case none
		case lampBuildsItself
		case fillerCallsLamp
	}

	/// The first generic argument as declared against what the built type forwards.
	enum Mismatch: CaseIterable, Equatable {
		case none
		/// Without the error, the generated code compiles and drops `c`.
		case elementNothingForwards
		case otherType
		case optionalType
		case otherLabels
		case swappedLabels
		case erasedForwardedType

		var declared: String {
			switch self {
			case .none: "(a: Int, b: Int)"
			case .elementNothingForwards: "(a: Int, b: Int, c: Int)"
			case .otherType, .erasedForwardedType: "Int"
			case .optionalType: "Int?"
			case .otherLabels: "(x: Int, y: Int)"
			case .swappedLabels: "(b: Int, a: Int)"
			}
		}

		var forwarded: [(label: String, type: String)] {
			switch self {
			case .none, .elementNothingForwards, .otherLabels, .swappedLabels: [("a", "Int"), ("b", "Int")]
			case .otherType: [("name", "String")]
			case .optionalType: [("name", "Int")]
			case .erasedForwardedType: [("name", "Any")]
			}
		}

		/// The first generic argument that the error asks for.
		var expected: String {
			forwarded.count == 1 ? forwarded[0].type : "(\(forwarded.map { "\($0.label): \($0.type)" }.joined(separator: ", ")))"
		}
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let callee: Callee
		let position: Position
		let loop: Loop
		let mismatch: Mismatch
		let isSendable: Bool
		/// Whether `House` builds, beside `Lamp`, a `Shed` with an instantiator like the drawn one.
		let hasShed: Bool
		/// Whether every type declares its properties in reverse, but for those it forwards.
		let isReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// The type and property that the error names, in the module and file that declare it, or `nil` where nothing is wrong.
		var wrongDeclaration: (module: String, type: String, property: String, built: String, existential: String)? {
			guard mismatch != .none else { return nil }
			if hasShed, isReversed {
				return ("App", "Shed", "gear", "Gear", "any Cog")
			} else {
				return switch position {
				case .filler: ("App", "Filler", "gear", "Gear", "any Cog")
				case .beneathFiller: ("App", "Pump", "gear", "Gear", "any Cog")
				case .place: ("Kit", "Lamp", "oil", "Filler", "any Oil")
				}
			}
		}

		/// Whether a mock is refused for an instantiator that only a fill or a place leads to, which the fix is for.
		var isShapeOfFix: Bool {
			callee != .libraryType && mismatch != .none && !(hasShed && isReversed)
		}

		var wrapper: String {
			isSendable ? "SendableErasedInstantiator" : "ErasedInstantiator"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let callee = random.element(of: Callee.allCases + [.publicMock, .publicMockOfLibraryType])
		let hasShed = random.percentChance(40)
		return Draw(
			seed: seed,
			callee: callee,
			position: random.element(of: Position.allCases),
			loop: random.element(of: Loop.allCases),
			mismatch: random.element(of: Mismatch.allCases),
			isSendable: random.percentChance(50),
			hasShed: hasShed && callee != .libraryType,
			isReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The modules of `draw`: `Kit`, and `App` above it, in another package.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		func type(_ name: String, arguments: String? = nil, access: String = "public ", initializerAccess: String = "public ", conformances: String = "", forwarding forwarded: [(label: String, type: String)] = [], _ properties: [(attribute: String, label: String, type: String)] = []) -> String {
			let properties = forwarded.map { (attribute: "@Forwarded", label: $0.label, type: $0.type) } + (draw.isReversed ? properties.reversed() : properties)
			return """
			@Instantiable\(arguments.map { "(\($0))" } ?? "")
			\(access)struct \(name): Instantiable\(conformances) {
			    \(initializerAccess)init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(properties.map { "    \($0.attribute) let \($0.label): \($0.type)\n" }.joined())}
			"""
		}
		let lampBuilder = (attribute: "@Instantiated", label: "lampBuilder", type: draw.isSendable ? "SendableInstantiator<Lamp>" : "Instantiator<Lamp>")
		let gear = (attribute: #"@Instantiated(fulfilledByType: "Gear")"#, label: "gear", type: "\(draw.wrapper)<\(draw.mismatch.declared), any Cog>")
		let place = draw.position == .place
			? (attribute: #"@Instantiated(fulfilledByType: "Oil")"#, label: "oil", type: "\(draw.wrapper)<\(draw.mismatch.declared), any Oil>")
			: (attribute: "@Instantiated", label: "oil", type: "any Oil")
		let kit = [
			"public protocol Oil {}",
			type("Wick", access: "", initializerAccess: ""),
			type("Lamp", arguments: draw.callee.arguments, initializerAccess: "", [place, ("@Instantiated", "wick", "Wick")] + (draw.loop == .lampBuildsItself ? [lampBuilder] : [])),
		]
		let app = [
			"public protocol Cog {}",
			type("Gear", arguments: "fulfillingAdditionalTypes: [Cog.self]", conformances: ", Cog", forwarding: draw.mismatch.forwarded),
			type(
				"Filler",
				arguments: "fulfillingAdditionalTypes: [Oil.self]",
				conformances: ", Oil",
				forwarding: draw.position == .place ? draw.mismatch.forwarded : [],
				(draw.position == .filler ? [gear] : [])
					+ (draw.position == .beneathFiller ? [("@Instantiated", "pump", "Pump")] : [])
					+ (draw.loop == .fillerCallsLamp ? [lampBuilder] : []),
			),
			type("House", arguments: draw.callee == .libraryType ? "isRoot: true" : "generateMock: true", [("@Instantiated", "lamp", "Lamp")] + (draw.hasShed ? [("@Instantiated", "shed", "Shed")] : [])),
		]
			+ (draw.position == .beneathFiller ? [type("Pump", [gear])] : [])
			+ (draw.hasShed ? [type("Shed", [gear])] : [])
		return [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: kit),
			ModuleFixture(name: "App", packageName: "Store", swiftFileContent: app.map { "import Kit\n\n\($0)" }, dependencies: ["Kit"]),
		]
	}

	/// The error that `App`’s `generate` ends with, or `nil` where every instantiator is right.
	/// - Parameter path: The path of a file, given its module and name.
	static func expectedDiagnostic(of draw: Draw, path: (_ module: String, _ file: String) -> String) -> String? {
		guard let (module, type, property, built, existential) = draw.wrongDeclaration else { return nil }
		let source = modules(of: draw).filter { $0.name == module }.flatMap(\.swiftFileContent).filter { $0.contains("struct \(type): ") }.joined()
		let line = 1 + source.components(separatedBy: "\n").prefix { !$0.contains(" let \(property): ") }.count
		return "\(path(module, "\(type).swift")):\(line):5: error: The first generic argument of `\(property): \(draw.wrapper)<\(draw.mismatch.declared), \(existential)>` on `\(type)` must be the @Forwarded properties of `\(built)`, which it builds. Declare it as `\(draw.wrapper)<\(draw.mismatch.expected), \(existential)>`."
	}
}
