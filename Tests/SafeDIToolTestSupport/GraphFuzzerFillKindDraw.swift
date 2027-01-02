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

/// A draw of the plainest call that hands an app’s type a value of a library: a library type builds a value beside an open
/// place, and the app’s type at the place receives that value. It varies what kind of type stands at the place, which no
/// other draw varies together with the value it reads.
///
/// `Library`’s library type `Display` builds `Clip` and has the place `picture`. `App` fills it with `Picture`, which receives
/// the clip. In half, `Clip` is a library type with an open place of its own, `hook`, which `App` fills too. Every type’s name
/// starts with `L<seed>_`, or with `R<seed>_` where the properties are in reverse, so that the comparator compiles many seeds’
/// apps into one batch.
///
/// The probe reads, in `Root()` or in its mock, whether the picture holds the clip of the `Display` it stands in, or builds
/// clips where it receives a builder, and whether it holds the title it is forwarded.
///
/// The axes of the shape matrix the draw draws, the first four in every combination:
/// - The kind of `Picture`: every one (`Fill`), a plain class, one on the main actor, a type SafeDI builds through an
///   extension’s `instantiate(…)`, one at a place whose protocol is generic, one that declares a hand-written mock, and one
///   beside a `mockOnly` type that stands in for it.
/// - The form of the place: by value, and an `ErasedInstantiator` that forwards a title.
/// - Whether `Clip` has a place of its own.
/// - Production and mock; the mock is `Root`’s, which calls `Display`’s public one.
/// - The form of the received value: drawn (`Value`).
/// - Declaration order: each app as drawn and with every type’s properties in reverse.
///
/// Cells not drawn, each with its reason:
/// - A title forwarded to the type built through an extension, and a value it receives only if available: a parameter of
///   `instantiate(…)` spells neither, so its builder forwards nothing and it receives the clip itself.
/// - A `Clip` that is built again elsewhere in the library: `GraphFuzzerPlaceReadsNeighborDraw` draws that.
/// - The SwiftPM plugin’s integration: it doesn’t decide how a fill is built.
enum GraphFuzzerFillKindDraw {
	/// "FillKind" in ASCII.
	static let randomSeedMask: UInt64 = 0x46696C6C4B696E64

	/// What kind of type `Picture` is.
	enum Fill: CaseIterable, Equatable {
		case plainClass
		/// `Picture`, `Display` and `Root` are on the main actor.
		case mainActorClass
		case externalType
		/// The place’s protocol has a primary associated type.
		case genericProtocol
		/// `Picture` declares a `mock` method.
		case handWrittenMock
		/// Beside `Picture`, the `mockOnly` type `StandIn` fulfills the place’s protocol, for mocks alone.
		case besideMockOnlyType
	}

	/// The form `Display` declares `Clip` in, and `Picture` receives it in.
	enum Value: CaseIterable, Equatable {
		case required
		case onlyIfAvailable
		case lazy
		case instantiator

		/// `Display`’s declaration and `Picture`’s, of `type`.
		func declarations(of type: String) -> (built: String, received: String) {
			switch self {
			case .required:
				("@Instantiated public let clip: \(type)", "@Received public let clip: \(type)")
			case .onlyIfAvailable:
				("@Instantiated public let clip: \(type)", "@Received(onlyIfAvailable: true) public let clip: \(type)?")
			case .lazy:
				("@Instantiated public let lazyClip: LazilyInstantiated<\(type)>", "@Received public let lazyClip: LazilyInstantiated<\(type)>")
			case .instantiator:
				("@Instantiated public let clipBuilder: Instantiator<\(type)>", "@Received public let clipBuilder: Instantiator<\(type)>")
			}
		}

		/// Whether `picture`’s value is `display`’s, as an expression. Two builders have no identity to compare, so theirs says
		/// that each makes a value of its own.
		var isRight: String {
			switch self {
			case .required:
				"picture.clip === display.clip"
			case .onlyIfAvailable:
				"picture.clip != nil && picture.clip === display.clip"
			case .lazy:
				"picture.lazyClip.instance === display.lazyClip.instance"
			case .instantiator:
				"picture.clipBuilder.instantiate() !== display.clipBuilder.instantiate()"
			}
		}
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let fill: Fill
		let value: Value
		/// Whether the place is an `ErasedInstantiator`.
		let placeIsBuilder: Bool
		let clipHasPlace: Bool
		let isMock: Bool

		/// Whether the builder of the place forwards a title.
		var forwardsTitle: Bool {
			placeIsBuilder && fill != .externalType
		}

		/// Whether `StandIn` is at the place: in a mock, also where the place names `Picture`.
		var mockBuildsStandIn: Bool {
			fill == .besideMockOnlyType && isMock
		}
	}

	/// How many seeds hold every combination of the first four axes once.
	static let cellCount = UInt64(Fill.allCases.count * 8)

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let fill = Fill.allCases[Int(seed % UInt64(Fill.allCases.count))]
		let cell = seed / UInt64(Fill.allCases.count)
		let value = random.element(of: Value.allCases)
		return Draw(
			seed: seed,
			fill: fill,
			value: fill == .externalType && value == .onlyIfAvailable ? .required : value,
			placeIsBuilder: cell & 1 == 1,
			clipHasPlace: cell & 2 == 2,
			isMock: cell & 4 == 4,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isReversed: Bool) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "fill kind seed \(draw.seed)\(isReversed ? " reversed" : "")", modules: modules(of: draw, isReversed: isReversed), integration: .moduleInfo, probePaths: probePaths(of: draw, isReversed: isReversed))
	}

	/// The probe of `draw`’s app.
	static func probePaths(of draw: Draw, isReversed: Bool) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		let picture = draw.placeIsBuilder ? "display.pictureBuilder.instantiate(\(draw.forwardsTitle ? "\"title\"" : ""))" : "display.picture"
		let displayStatement = "let display = \(prefix)Root\(draw.isMock ? ".mock" : "")().display"
		if draw.mockBuildsStandIn {
			let condition = "\(picture) as? \(prefix)StandIn"
			let title = draw.forwardsTitle ? "standIn.title" : "\"title\""
			return [GraphFuzzerTemplateDraw.ProbePath(name: "the stand-in", expression: "{ () -> String in \(displayStatement); guard let standIn = \(condition) else { return \"another picture\" }; return withExtendedLifetime(standIn) { \(title) } }()", expected: "title")]
		}
		let statements = [
			displayStatement,
			"guard let picture = \(picture) as? \(prefix)Picture else { return \"no picture\" }",
			"guard \(draw.value.isRight) else { return \"another clip\" }",
		]
			+ (draw.forwardsTitle ? ["guard picture.title == \"title\" else { return \"another title\" }"] : [])
			+ ["return \"the clip of its display\""]
		let closure = "{ () -> String in \(statements.joined(separator: "; ")) }"
		return [GraphFuzzerTemplateDraw.ProbePath(name: "the picture’s clip", expression: draw.fill == .mainActorClass ? "MainActor.assumeIsolated \(closure)" : "\(closure)()", expected: "the clip of its display")]
	}

	/// The modules of `draw`: `Library` and `App`, with every type’s properties in reverse where `isReversed`.
	static func modules(of draw: Draw, isReversed: Bool) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		let isolation = draw.fill == .mainActorClass ? "@MainActor\n" : ""
		func type(_ name: String, macro: String = "@Instantiable", conformances: String = "", _ declarations: [String]) -> String {
			seamFixtureType(named: "\(prefix)\(name)", isFinalClass: true, declarations: isReversed ? declarations.reversed() : declarations, conformances: conformances + ", @unchecked Sendable")
				.replacingOccurrences(of: "@Instantiable\n", with: macro + "\n")
		}
		let libraryMacro = "@Instantiable(generateDependencyTree: true\(draw.isMock ? ", generateMock: .public" : ""))"
		let hanging = "any \(prefix)Hanging\(draw.fill == .genericProtocol ? "<\(prefix)Clip>" : "")"
		let clip = draw.value.declarations(of: "\(prefix)Clip")
		let place = draw.placeIsBuilder
			? "@Instantiated(fulfilledByType: \"\(prefix)Picture\") public let pictureBuilder: ErasedInstantiator<\(draw.forwardsTitle ? "String" : "()"), \(hanging)>"
			: "@Instantiated public let picture: \(hanging)"
		let library = [
			"import SafeDI",
			draw.fill == .genericProtocol
				? "public protocol \(prefix)Hanging<Subject>: AnyObject, Sendable {\n    associatedtype Subject\n}"
				: "public protocol \(prefix)Hanging: AnyObject, Sendable {}",
			"public protocol \(prefix)Hooking: AnyObject, Sendable {}",
			type("Clip", macro: draw.clipHasPlace ? libraryMacro : "@Instantiable", draw.clipHasPlace ? ["@Instantiated public let hook: any \(prefix)Hooking"] : []),
			isolation + type("Display", macro: libraryMacro, [place, clip.built]),
		]
		let app = [
			"import Library\nimport SafeDI",
			isolation + type("Root", macro: draw.isMock ? "@Instantiable(isRoot: true, generateMock: true)" : "@Instantiable(isRoot: true)", ["@Instantiated public let display: \(prefix)Display"]),
			isolation + picture(of: draw, received: clip.received, hanging: hanging, prefix: prefix, type: { type("Picture", macro: $0, conformances: ", \(prefix)Hanging", $1) }),
		]
			+ (draw.clipHasPlace ? [type("Hook", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Hooking).self])", conformances: ", \(prefix)Hooking", [])] : [])
		return [
			ModuleFixture(name: "Library", packageName: "Shop", swiftFileContentByFilePath: ["Library.swift": library.joined(separator: "\n\n")]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n\n")], dependencies: ["Library"]),
		]
	}

	/// `Picture`’s declarations. `type` spells its class with a macro and properties.
	private static func picture(of draw: Draw, received: String, hanging: String, prefix: String, type: (String, [String]) -> String) -> String {
		let macro = "@Instantiable(fulfillingAdditionalTypes: [(\(hanging)).self])"
		let declarations = (draw.forwardsTitle ? ["@Forwarded public let title: String"] : []) + [received]
		let property = received[received.range(of: " let ")!.upperBound...]
		let label = property.prefix { $0 != ":" }
		switch draw.fill {
		case .plainClass, .mainActorClass:
			return type(macro, declarations)
		case .genericProtocol:
			return type(macro, declarations).replacingOccurrences(of: "    public init(", with: "    public typealias Subject = \(prefix)Clip\n\n    public init(")
		case .externalType:
			return """
			public final class \(prefix)Picture: \(prefix)Hanging, @unchecked Sendable {
			    public init(\(property)) {
			        self.\(label) = \(label)
			    }

			    public let \(property)
			}

			\(macro)
			extension \(prefix)Picture: Instantiable {
			    public static func instantiate(\(property)) -> \(prefix)Picture {
			        \(prefix)Picture(\(label): \(label))
			    }
			}
			"""
		case .handWrittenMock:
			let production = type(macro, declarations)
			// The mock takes what the initializer takes, in its order.
			let parameters = production[production.range(of: "public init(")!.upperBound...].prefix { $0 != ")" }
			let arguments = parameters.components(separatedBy: ", ").map { $0.prefix { $0 != ":" } }.map { "\($0): \($0)" }.joined(separator: ", ")
			return """
			\(production.dropLast())
			    #if DEBUG
			    public static func mock(\(parameters)) -> \(prefix)Picture {
			        \(prefix)Picture(\(arguments))
			    }
			    #endif
			}
			"""
		case .besideMockOnlyType:
			// The builder of the place hands the stand-in the title too, so it declares one.
			let titleProperty = draw.forwardsTitle ? "title: String" : ""
			return """
			\(type(macro, declarations))

			#if DEBUG
			@Instantiable(fulfillingAdditionalTypes: [(\(hanging)).self], mockOnly: true)
			public final class \(prefix)StandIn: \(prefix)Hanging, @unchecked Sendable {
			    public init(\(titleProperty)) {\(draw.forwardsTitle ? "\n        self.title = title\n    " : "")}
			\(draw.forwardsTitle ? "\n    @Forwarded public let title: String\n" : "")
			    public static func mock(\(titleProperty)) -> \(prefix)StandIn {
			        \(prefix)StandIn(\(draw.forwardsTitle ? "title: title" : ""))
			    }
			}
			#endif
			"""
		}
	}

	/// What starts the name of each of the app’s types.
	private static func typePrefix(of draw: Draw, isReversed: Bool) -> String {
		"\(isReversed ? "R" : "L")\(draw.seed)_"
	}
}
