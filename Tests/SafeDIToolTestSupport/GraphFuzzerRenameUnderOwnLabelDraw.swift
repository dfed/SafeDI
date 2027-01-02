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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of layers that wrap a `service` under its own name: SafeDI took the property that such a
/// rename declares for the one it reads, so a nearer `service` of another type was skipped for a farther one without an error.
///
/// `Root` holds `Layer0`, which opens or holds `Layer1`, down to `Layer4`. Each of them may make a `service`, as the wrapper `AnyService` or as another
/// type, or receive one only if available and wrap it under its own name; `Layer4` always does the last. Every type's name starts with `X<seed>_`, so that
/// the comparator compiles many seeds' graphs into one batch.
///
/// What a wrapping layer holds follows from the layers above it: the nearest `service`, if it is a wrapper, and none where nothing above makes a wrapper.
/// Where the nearest is of another type and a wrapper is made farther up, SafeDI refuses the graph, and no other.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: drawn, of every type's two properties at once.
/// - What each layer, and the `Root`, does with the `service`: nothing, makes a wrapper, makes another type, or wraps the one above it.
/// - How each layer holds the next: as a constant or a builder.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A library type among the layers: what it declares itself hides the `service` whatever a caller hands, which
///   `SafeDIToolSeamHiddenReceiveTests` holds.
/// - A loop: there a later round is refused for a value that the first lacks, which `SafeDIToolHiddenReceiveDeclarationsTests` holds.
/// - A mock: `mock()` takes the `service` as a parameter.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerRenameUnderOwnLabelDraw {
	/// "Rename" in ASCII.
	static let randomSeedMask: UInt64 = 0x52656E616D65

	/// What a type does with the `service`.
	enum Role: CaseIterable {
		case nothing
		case makesWrapper
		case makesOtherType
		case wrapsServiceAbove
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// The role of the `Root`, then of each layer.
		let roles: [Role]
		/// Whether each type but the last holds the next through a builder.
		let opensNextByBuilder: [Bool]
		let declaresServiceFirst: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"X\(seed)_"
		}
	}

	/// What the types of a graph hold.
	enum Expectation: Equatable {
		/// A nearer `service` of another type hides one that a layer wraps.
		case isRefused
		/// For each type that wraps the `service` above it, the index of the type that makes what it holds, or `nil` where it holds none.
		case holds([Int: Int?])
	}

	static let typeCount = 6

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			// The root has no layer above it to read from.
			roles: [random.element(of: [.nothing, .makesWrapper, .makesOtherType])] + (0..<(typeCount - 2)).map { _ in random.element(of: [.nothing] + Role.allCases) } + [.wrapsServiceAbove],
			opensNextByBuilder: (0..<(typeCount - 1)).map { _ in random.percentChance(50) },
			declaresServiceFirst: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	static func expectation(of draw: Draw) -> Expectation {
		var makers = [Int: Int?]()
		/// What makes the nearest wrapper above, if one is made there.
		var makerOfWrapper: Int?
		var nearestIsOtherType = false
		for (index, role) in draw.roles.enumerated() {
			switch role {
			case .nothing:
				continue
			case .makesWrapper:
				makerOfWrapper = index
				nearestIsOtherType = false
			case .makesOtherType:
				nearestIsOtherType = true
			case .wrapsServiceAbove:
				guard !nearestIsOtherType || makerOfWrapper == nil else { return .isRefused }
				makers[index] = .some(makerOfWrapper)
				nearestIsOtherType = false
			}
		}
		return .holds(makers)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "rename under own label seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: [probePath(of: draw)])
	}

	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let types = draw.roles.enumerated().map { index, role in
			let services: [Member] = switch role {
			case .nothing:
				[]
			case .makesWrapper:
				[Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Impl\", erasedToConcreteExistential: true)", label: "service", type: "\(prefix)AnyService")]
			case .makesOtherType:
				[Member(attribute: "@Instantiated", label: "service", type: "\(prefix)Other")]
			case .wrapsServiceAbove:
				[Member(attribute: "@Received(fulfilledByDependencyNamed: \"service\", ofType: \(prefix)AnyService.self, erasedToConcreteExistential: true, onlyIfAvailable: true)", label: "service", type: "\(prefix)AnyService?")]
			}
			let next = index < typeCount - 1
				? [Member(attribute: "@Instantiated", label: "next", type: draw.opensNextByBuilder[index] ? "Instantiator<\(prefix)\(typeName(at: index + 1))>" : "\(prefix)\(typeName(at: index + 1))")]
				: []
			return declaration(of: "\(prefix)\(typeName(at: index))", macro: index == 0 ? "@Instantiable(isRoot: true)" : "@Instantiable", members: draw.declaresServiceFirst ? services + next : next + services)
		}
		let app = [
			"import SafeDI\n",
			"public protocol \(prefix)Service: AnyObject {}\n",
			"""
			public final class \(prefix)AnyService: \(prefix)Service {
			    public init(_ wrapped: any \(prefix)Service) { self.wrapped = wrapped }
			    public let wrapped: any \(prefix)Service
			    /// What is wrapped, however often.
			    public var innermost: any \(prefix)Service { (wrapped as? \(prefix)AnyService)?.innermost ?? wrapped }
			}

			""",
			declaration(of: "\(prefix)Impl", macro: "@Instantiable(fulfillingAdditionalTypes: [\(prefix)Service.self])", conformances: ", \(prefix)Service", members: []),
			declaration(of: "\(prefix)Other", macro: "@Instantiable", members: []),
		] + types
		return [ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")])]
	}

	/// The probe of `draw`'s graph: the first type that holds another `service` than the nearest one, if there is one.
	static func probePath(of draw: Draw) -> GraphFuzzerTemplateDraw.ProbePath {
		let prefix = draw.typePrefix
		let layers = (1..<typeCount).map { index in
			"let type\(index) = type\(index - 1).next\(draw.opensNextByBuilder[index - 1] ? ".instantiate()" : "")"
		}
		let comparisons: [String] = switch expectation(of: draw) {
		case .isRefused:
			[]
		case let .holds(makers):
			makers.sorted { $0.key < $1.key }.map { index, maker in
				"guard type\(index).service?.innermost === \(maker.map { "type\($0).service.innermost" } ?? "nil") else { return \"\(typeName(at: index))\" }"
			}
		}
		return GraphFuzzerTemplateDraw.ProbePath(
			name: "services",
			expression: "{ (type0: \(prefix)Root) -> String in \((layers + comparisons).joined(separator: "; ")); return \"the nearest everywhere\" }(\(prefix)Root())",
			expected: "the nearest everywhere",
		)
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func typeName(at index: Int) -> String {
		index == 0 ? "Root" : "Layer\(index - 1)"
	}

	private static func declaration(of type: String, macro: String, conformances: String = "", members: [Member]) -> String {
		"""
		\(macro)
		public final class \(type): Instantiable\(conformances) {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
