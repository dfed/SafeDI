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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library type called inside what fills another library type’s
/// place, whose own place the same type fills: the call leads back into the code that the first fill wrote. SafeDI looked
/// that way up by the called type’s own place, which no fill has, and refused some of the apps.
///
/// `Kit`’s seams `Lamp`, `Torch` and `Desk` each open `Socket`, which has the places `cover` and `shade`. `Feature`’s seam
/// `House` calls `Lamp` and fills `cover` with `Lid`, which calls `Desk`, whose own `cover` is `Lid` again. `App`’s `Paper`
/// fills `shade` everywhere and receives a value of `Root`’s. Every type’s name starts with `S<seed>_`, so that the
/// comparator compiles many seeds’ graphs into one batch.
///
/// What each probe reads: whether each of four rounds from one of `House`’s ways in holds a `Paper` and a `Lid` of its own,
/// and whether that `Paper` holds `Root`’s value.
///
/// The axes of the shape matrix the draw draws:
/// - What `Lid` may lead back into: drawn (`Shape`), one fill, the fills of two calls, one of them opened by a `Sendable`
///   builder, or the fills of two places of one call, held by `Socket` and by `Plug`.
/// - Whether the two calls are of one library type: drawn.
/// - Whether `Lid`’s builder of `Desk` is `Sendable`: drawn.
/// - How `cover` is held: drawn, by value, lazily and through an instantiator.
/// - Whether `shade` is built only if available: drawn.
/// - Declaration order: drawn, one roll for every type (`declaresInReverse`).
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A `Lid` that leads back to the place of the same library type: `GraphFuzzerFillInSendableLoopDraw` draws that.
/// - A value that a round binds: `GraphFuzzerValueHandedOnDraw` and `GraphFuzzerLaterRoundValueDraw` draw those.
/// - A mock: `mock()` takes a library type’s places as its own parameters, and hands them nothing.
/// - Two parents of one fill: a builder makes a new `Lid` for each caller, so a second parent repeats the first.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerFillCallsLibraryItFillsDraw {
	/// "FillCall" in ASCII.
	static let randomSeedMask: UInt64 = 0x46696C6C43616C6C

	/// Which fills `Lid` stands in where `House` calls `Kit`.
	enum Shape: CaseIterable, Equatable {
		/// One place of one call.
		case oneFill
		/// The same place of two calls, the second opened by a `Sendable` builder.
		case plainAndSendableCall
		/// Two places of one call, held by two types.
		case twoPlaces
	}

	/// How `Socket` and `Plug` hold the place that `Lid` fills.
	enum Wrapper: CaseIterable, Equatable {
		case value
		case lazy
		case instantiator
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let shape: Shape
		/// Whether both of `House`’s calls are of `Lamp`; only where there are two.
		let callsOneType: Bool
		let deskBuilderIsSendable: Bool
		let wrapper: Wrapper
		let shadeIsOnlyIfAvailable: Bool
		let declaresInReverse: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let shape = random.element(of: Shape.allCases)
		return Draw(
			seed: seed,
			shape: shape,
			callsOneType: random.percentChance(50) && shape == .plainAndSendableCall,
			deskBuilderIsSendable: random.percentChance(50),
			wrapper: random.element(of: Wrapper.allCases),
			shadeIsOnlyIfAvailable: random.percentChance(50),
			declaresInReverse: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	/// - Parameter isOneModule: Whether one module declares all of the types, none of them a library’s.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isOneModule: Bool = false) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "fill calls library it fills seed \(draw.seed)\(isOneModule ? " in one module" : "")",
			modules: modules(of: draw, isOneModule: isOneModule),
			integration: draw.integration,
			probePaths: probePaths(of: draw, isOneModule: isOneModule),
		)
	}

	/// The modules of `draw`: `Kit`, `Feature` above it and `App` above both, each in a package of its own.
	static func modules(of draw: Draw, isOneModule: Bool = false) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, isOneModule: isOneModule)
		let library = isOneModule ? "@Instantiable" : "@Instantiable(generateDependencyTree: true)"
		func fulfilling(_ type: String) -> String {
			"@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\(type)).self])"
		}
		func builder(_ label: String, of type: String, isSendable: Bool = false) -> Member {
			Member(attribute: "@Instantiated", label: label, type: "\(isSendable ? "Sendable" : "")Instantiator<\(prefix)\(type)>")
		}
		func declaration(of type: String, macro: String = "@Instantiable", conformances: String = "", _ members: [Member] = []) -> String {
			let members = draw.declaresInReverse ? members.reversed() : members
			return """
			\(macro)
			public final class \(prefix)\(type): Instantiable\(conformances), @unchecked Sendable {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		let coverType = switch draw.wrapper {
		case .value: "any \(prefix)Cover"
		case .lazy: "LazilyInstantiated<any \(prefix)Cover>"
		case .instantiator: "ErasedInstantiator<(), any \(prefix)Cover>"
		}
		let places = [
			draw.shadeIsOnlyIfAvailable
				? Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "shade", type: "(any \(prefix)Shade)?")
				: Member(attribute: "@Instantiated", label: "shade", type: "any \(prefix)Shade"),
			Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Lid\")", label: "cover", type: coverType),
		]
		let holders = draw.shape == .twoPlaces ? ["Socket", "Plug"] : ["Socket"]
		let holderBuilders = holders.map { builder("\($0.lowercased())Builder", of: $0) }
		let calls = switch draw.shape {
		case .oneFill, .twoPlaces: [builder("lampBuilder", of: "Lamp")]
		case .plainAndSendableCall: [builder("lampBuilder", of: "Lamp"), builder("torchBuilder", of: draw.callsOneType ? "Lamp" : "Torch", isSendable: true)]
		}
		let value = Member(attribute: "@Received", label: "value", type: "\(prefix)Value")
		let kit = [
			"public protocol \(prefix)Shade: Sendable {}\n",
			"public protocol \(prefix)Cover: Sendable {}\n",
		] + holders.map { declaration(of: $0, places) } + ["Lamp", "Torch", "Desk"].map { declaration(of: $0, macro: library, holderBuilders) }
		let feature = [
			declaration(of: "Lid", macro: fulfilling("Cover"), conformances: ", \(prefix)Cover", [builder("deskBuilder", of: "Desk", isSendable: draw.deskBuilderIsSendable)]),
			declaration(of: "House", macro: library, calls),
		]
		let app = [
			declaration(of: "Value"),
			declaration(of: "Paper", macro: fulfilling("Shade"), conformances: ", \(prefix)Shade", [value]),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", [
				Member(attribute: "@Instantiated", label: "value", type: "\(prefix)Value"),
				Member(attribute: "@Instantiated", label: "house", type: "\(prefix)House"),
			]),
		]
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		return isOneModule
			? [module("App", kit + feature + app, dependencies: [])]
			: [
				module("Kit", kit, dependencies: []),
				module("Feature", feature, dependencies: ["Kit"]),
				module("App", app, dependencies: ["Feature", "Kit"]),
			]
	}

	/// The probes of `draw`'s graph: one from each way into the loop, whose rounds change between `Socket` and `Plug` where
	/// both are there.
	static func probePaths(of draw: Draw, isOneModule: Bool = false) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isOneModule: isOneModule)
		let waysIn = switch draw.shape {
		case .oneFill: [["lampBuilder", "socketBuilder"]]
		case .plainAndSendableCall: [["lampBuilder", "socketBuilder"], ["torchBuilder", "socketBuilder"]]
		case .twoPlaces: [["lampBuilder", "socketBuilder"], ["lampBuilder", "plugBuilder"]]
		}
		let cover = switch draw.wrapper {
		case .value: "cover"
		case .lazy: "cover.instance"
		case .instantiator: "cover.instantiate()"
		}
		func lid(of holder: String) -> String {
			"{ holder in note(holder.shade); return holder.\(cover) as! \(prefix)Lid }(\(holder))"
		}
		let nextFromSocket = lid(of: "lid.deskBuilder.instantiate().socketBuilder.instantiate()")
		let next = draw.shape == .twoPlaces
			? "round.isMultiple(of: 2) ? \(lid(of: "lid.deskBuilder.instantiate().plugBuilder.instantiate()")) : \(nextFromSocket)"
			: nextFromSocket
		return waysIn.map { wayIn in
			GraphFuzzerTemplateDraw.ProbePath(
				name: "shade of each round from \(wayIn.joined(separator: "."))",
				expression: "{ (root: \(prefix)Root) -> String in var papers = [\(prefix)Paper](); var lids = [\(prefix)Lid](); var isWrong = false; func note(_ shade: (any \(prefix)Shade)?) { if let paper = shade as? \(prefix)Paper, paper.value === root.value, !papers.contains(where: { $0 === paper }) { papers.append(paper) } else { isWrong = true } }; var lid = \(lid(of: "root.house.\(wayIn.map { "\($0).instantiate()" }.joined(separator: "."))")); for \(draw.shape == .twoPlaces ? "round" : "_") in 0..<4 { if lids.contains(where: { $0 === lid }) { isWrong = true }; lids.append(lid); lid = \(next) }; return isWrong ? \"none or another\" : \"one of its own\" }(\(prefix)Root())",
				expected: "one of its own",
			)
		}
	}

	/// What starts the name of each of the graph's types.
	private static func typePrefix(of draw: Draw, isOneModule: Bool) -> String {
		"\(isOneModule ? "M" : "S")\(draw.seed)_"
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
