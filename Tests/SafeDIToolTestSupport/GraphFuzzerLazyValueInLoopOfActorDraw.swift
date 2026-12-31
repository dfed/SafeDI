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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library’s loop whose actor takes a value that the root holds, the
/// shape of a fault where the actor’s function took a `SendableLazilyInstantiated` and its caller handed it the plain wrapper that
/// it had captured from the root, which doesn’t compile.
///
/// `Entry` opens `Den`, an actor, whose `Study` receives the `Lamp` of `Root` and holds an `Attic`, which opens a `Den` again by a
/// plain builder. In some seeds the `Den` takes the `Lamp` in place of its `Study`, and those compile in Swift 6, where SafeDI 2.4.6’s
/// code is refused if the root holds the lamp lazily. Every type’s name starts with `S<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// What each probe reads: how many lamps there are once `Root` is built, once the first `Den` is open and once its `Study` is
/// built, so that a lazy one made early shows, and whether the reader of each of three rounds has the lamp of `Root`. SafeDI
/// 2.4.6 gives the same where its code compiles.
///
/// The axes of the shape matrix the draw draws:
/// - How `Root` holds the lamp, and how `Entry` opens `Den`: each combination in turn, by seed.
/// - Whether `Den` holds its `Study` or opens it later: drawn.
/// - Whether `Study` or `Den` receives the lamp, and whether only if available: drawn.
/// - How many classes stand between `Study` and `Attic` (none in half of the seeds, one, two): drawn. Only with none did it fail.
/// - Whether libraries of their own declare the types, or the app alone: drawn, the app in one seed of four.
/// - Declaration order: drawn, each type’s properties as listed or reversed.
///
/// Cells not drawn, each with its reason:
/// - The Swift 6 language mode where `Study` receives the lamp: Swift refuses there that an actor takes a wrapper that isn’t
///   `Sendable`, as with SafeDI 2.4.6.
/// - A builder of `Attic` that is `Sendable`: `GraphFuzzerLazyValueForActorDraw` and `GraphFuzzerLoopThroughActorDraw` draw those.
/// - A mock: it takes the lamp as a parameter, and no function captures it.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLazyValueInLoopOfActorDraw {
	/// "LampActr" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C616D7041637472

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let isLampLazy: Bool
		let isEntryBuilder: Bool
		let opensStudyLater: Bool
		let mayLampBeMissing: Bool
		let classesBetween: Int
		let typesAreInLibraries: Bool
		let propertiesAreReversed: Bool
		let doesDenTakeLamp: Bool

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			isLampLazy: seed % 2 == 0,
			isEntryBuilder: seed % 4 >= 2,
			opensStudyLater: random.percentChance(50),
			mayLampBeMissing: random.percentChance(30),
			classesBetween: random.element(of: [0, 0, 1, 2]),
			typesAreInLibraries: random.percentChance(75),
			propertiesAreReversed: random.percentChance(50),
			doesDenTakeLamp: random.percentChance(40),
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "lazy value in loop of actor seed \(draw.seed)", modules: modules(of: draw), probePaths: [probePath(of: draw)])
	}

	/// The modules of `draw`: `Base`, `Rooms`, `Roof` and `Houses`, and `App`, which declares the root, or `App` alone.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func declaration(of type: String, as kind: String = "final class", macroArguments: [String]? = nil, conformances: String = ", @unchecked Sendable", _ properties: [(attribute: String, label: String, type: String)]) -> String {
			let properties = draw.propertiesAreReversed ? properties.reversed() : properties
			let macroArguments = macroArguments ?? (draw.typesAreInLibraries ? ["generateDependencyTree: true"] : [])
			return """
			@Instantiable\(macroArguments.isEmpty ? "" : "(\(macroArguments.joined(separator: ", ")))")
			public \(kind) \(prefix)\(type): Instantiable\(conformances) {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(properties.map { "    \($0.attribute) public \(kind == "actor" ? "nonisolated(unsafe) " : "")let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func fills(_ protocolName: String) -> [String] {
			(draw.typesAreInLibraries ? ["generateDependencyTree: true"] : []) + ["fulfillingAdditionalTypes: [(any \(prefix)\(protocolName)).self]"]
		}
		let gate = "any \(prefix)Gate"
		let attic = (attribute: "@Instantiated", label: "attic", type: "any \(prefix)Arch")
		let lamp = draw.mayLampBeMissing
			? (attribute: "@Received(onlyIfAvailable: true)", label: "lamp", type: "\(prefix)Lamp?")
			: (attribute: "@Received", label: "lamp", type: "\(prefix)Lamp")
		func stair(_ index: Int) -> (attribute: String, label: String, type: String) {
			index == draw.classesBetween ? attic : (attribute: "@Instantiated", label: "stair\(index)", type: "\(prefix)Stair\(index)")
		}
		let base = [
			"public protocol \(prefix)Gate: AnyObject, Sendable {}\npublic protocol \(prefix)Arch: AnyObject, Sendable {}\n",
			"@Instantiable\npublic final class \(prefix)Lamp: Instantiable, @unchecked Sendable {\n    public init() { Self.count += 1 }\n    public nonisolated(unsafe) static var count = 0\n}\n",
			declaration(of: "Entry", [draw.isEntryBuilder
					? (attribute: "@Instantiated(fulfilledByType: \"\(prefix)Den\")", label: "den", type: "ErasedInstantiator<(), \(gate)>")
					: (attribute: "@Instantiated", label: "den", type: "LazilyInstantiated<\(gate)>")]),
		]
		let rooms = [
			declaration(of: "Den", as: "actor", macroArguments: fills("Gate"), conformances: ", \(prefix)Gate", (draw.doesDenTakeLamp ? [lamp] : []) + [draw.opensStudyLater
					? (attribute: "@Instantiated", label: "study", type: "Instantiator<\(prefix)Study>")
					: (attribute: "@Instantiated", label: "study", type: "\(prefix)Study")]),
			declaration(of: "Study", (draw.doesDenTakeLamp ? [] : [lamp]) + [stair(0)]),
		] + (0..<draw.classesBetween).map { declaration(of: "Stair\($0)", [stair($0 + 1)]) }
		let roof = [declaration(of: "Attic", macroArguments: fills("Arch"), conformances: ", \(prefix)Arch, @unchecked Sendable", [
			(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Den\")", label: "den", type: "ErasedInstantiator<(), \(gate)>"),
		])]
		let houses = [declaration(of: "House", [(attribute: "@Instantiated", label: "entry", type: "\(prefix)Entry")])]
		let app = [declaration(of: "Root", macroArguments: ["isRoot: true"], [
			(attribute: "@Instantiated", label: "lamp", type: draw.isLampLazy ? "LazilyInstantiated<\(prefix)Lamp>" : "\(prefix)Lamp"),
			(attribute: "@Instantiated", label: "house", type: "\(prefix)House"),
		])]
		func module(_ name: String, seeing dependencies: [String], _ declarations: [String]) -> ModuleFixture {
			ModuleFixture(
				name: name,
				packageName: "shop",
				swiftFileContentByFilePath: ["\(name).swift": ((dependencies + ["SafeDI"]).map { "import \($0)\n" } + declarations).joined(separator: "\n")],
				dependencies: dependencies,
				compilerSettings: VerificationCompilerSettings(swiftLanguageMode: draw.doesDenTakeLamp ? "6" : "5"),
			)
		}
		guard draw.typesAreInLibraries else {
			return [module("App", seeing: [], base + rooms + roof + houses + app)]
		}
		return [
			module("Base", seeing: [], base),
			module("Rooms", seeing: ["Base"], rooms),
			module("Roof", seeing: ["Base"], roof),
			module("Houses", seeing: ["Base", "Rooms", "Roof"], houses),
			module("App", seeing: ["Base", "Rooms", "Roof", "Houses"], app),
		]
	}

	/// The probe of `draw`’s graph: how many lamps are made as the loop is opened, and whether each round’s `Study` has the root’s.
	static func probePath(of draw: Draw) -> GraphFuzzerTemplateDraw.ProbePath {
		let prefix = draw.typePrefix
		var statements = [
			"let count = \(prefix)Lamp.count",
			"let root = \(prefix)Root()",
			"var made = [\(prefix)Lamp.count - count]",
			"let den0 = root.house.entry.den.\(draw.isEntryBuilder ? "instantiate()" : "instance") as! \(prefix)Den",
			"made.append(\(prefix)Lamp.count - count)",
		]
		let roundCount = 3
		for round in 0..<roundCount {
			statements.append("let study\(round) = den\(round).study\(draw.opensStudyLater ? ".instantiate()" : "")")
			if round == 0 {
				statements.append("made.append(\(prefix)Lamp.count - count)")
			}
			if round + 1 < roundCount {
				statements.append("let den\(round + 1) = (study\(round)\((0..<draw.classesBetween).map { ".stair\($0)" }.joined()).attic as! \(prefix)Attic).den.instantiate() as! \(prefix)Den")
			}
		}
		statements += [
			"let lamp = root.lamp\(draw.isLampLazy ? ".instance" : "")",
			"return (made.map(\\.description) + [\((0..<roundCount).map { "\(draw.doesDenTakeLamp ? "den" : "study")\($0).lamp" }.joined(separator: ", "))].map { ($0 === lamp).description }).joined(separator: \" \")",
		]
		let made = draw.isLampLazy ? [0, draw.opensStudyLater && !draw.doesDenTakeLamp ? 0 : 1, 1] : [1, 1, 1]
		return GraphFuzzerTemplateDraw.ProbePath(
			name: "lamps made and handed on",
			expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
			expected: (made.map(\.description) + [String](repeating: "true", count: roundCount)).joined(separator: " "),
		)
	}
}
