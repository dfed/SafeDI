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

/// A draw of a library’s loop whose builder a fill may be the only reader of, where a second library fills one place of the
/// loop and leaves another open: the shape of a fault where the second library’s levels held the builder as a value every
/// round has, though nothing declares it before the first round, and the generated code didn’t compile.
///
/// `Library`’s `Courier` and `Cache` build each other, `Cache` through `courierBuilder`. `Courier` builds `Editor`, which
/// holds the library type `Loader`. `Loader` has the place `providing`, and `Loader` or `Editor` the place `detecting`.
/// `Middle`’s library type `Mixer` builds `Courier`, and `Monitor` beside it fills `providing` and receives
/// `courierBuilder`. `App` fills `detecting` with `Detector`, which may receive the builder too.
/// Every type’s name starts with `L<seed>_`, or with `R<seed>_` where the properties are in reverse, so that the comparator
/// compiles many seeds’ apps into one batch.
///
/// Each probe reads whether `Monitor`, and `Editor`, `Loader` and `Detector` where they receive the builder too, hold one in
/// a round of the loop: in the first where `Mixer` declares one, and in each later round.
///
/// The axes of the shape matrix the draw draws:
/// - How the fill reads the builder: drawn, required or only if available.
/// - Whether `Mixer` declares the label above the loop: drawn. A required read has nothing in the first round otherwise.
/// - Whether `Editor` or `Loader` reads it too, and how: drawn for each.
/// - Whether `Detector` reads it, and how: drawn on its own where `Editor` holds its place, and as `Loader` does where `Loader`
///   holds it.
/// - How `Loader` is held: drawn, by value and through an instantiator.
/// - Which type leaves the second place open: drawn.
/// - Declaration order: each type’s properties as drawn and in reverse.
/// - Two parents: always, `Courier` beneath `Mixer` and `Cache` (seeds 0, 1 and 2), so no graph has one alone.
///
/// Cells not drawn, each with its reason:
/// - A `Detector` that fills `Loader`’s place and reads the builder where `Loader` doesn’t receive it: SafeDI refuses it, as
///   2.4.6 does, since `Mixer` passes that place on from a caller that can’t hand it the builder.
/// - A `Detector` that requires the builder at `Editor`’s place where `Editor` doesn’t receive it and `Monitor` reads it only if
///   available: the app’s code doesn’t compile, as with 2.4.6 (“'nil' is not compatible with expected argument type”).
/// - A `Detector` at `Loader`’s place that reads nothing, or in the other form, where `Loader` receives the builder.
/// - A `Monitor` that requires the builder where `Loader` receives it only if available: SafeDI refuses it.
/// - The SwiftPM plugin’s integration: a library’s stored file is read the same way under both, and other draws run both.
/// - A `Sendable` builder on the way: its `@Sendable` function would capture the loop’s plain builder.
/// - A mock: `mock()` takes a library type’s places as its own parameters, and a public mock of `Mixer` takes the builder in
///   its optional form from its own inputs, which count what fills read.
///
/// Seeds 2, 5, 19, 22 and 31 draw the shape whose generated code didn’t compile, in both orders.
enum GraphFuzzerLoopBuilderReadByFillDraw {
	/// "LoopRead" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C6F6F7052656164

	/// How a type receives the loop’s builder.
	enum Read: CaseIterable, Equatable {
		case required
		case onlyIfAvailable

		func declaration(ofBuilderOf type: String) -> String {
			switch self {
			case .required:
				"@Received public let courierBuilder: Instantiator<\(type)>"
			case .onlyIfAvailable:
				"@Received(onlyIfAvailable: true) public let courierBuilder: Instantiator<\(type)>?"
			}
		}
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let fillRead: Read
		/// How `Editor` receives the builder, or `nil` where it doesn’t.
		let editorRead: Read?
		/// How `Loader` receives the builder, or `nil` where it doesn’t.
		let loaderRead: Read?
		let mixerDeclaresBuilder: Bool
		let loaderIsBuiltByInstantiator: Bool
		let editorHoldsDetecting: Bool

		/// How `Detector` receives the builder, or `nil` where it doesn’t.
		let detectorRead: Read?
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let mixerDeclaresBuilder = random.percentChance(50)
		func read(_ random: inout GraphFuzzerRandomNumberGenerator) -> Read {
			mixerDeclaresBuilder && random.percentChance(50) ? .required : .onlyIfAvailable
		}
		let fillRead = read(&random)
		let editorRead = random.percentChance(50) ? read(&random) : nil
		let loaderIsBuiltByInstantiator = random.percentChance(50)
		let editorHoldsDetecting = random.percentChance(30)
		let loaderRead = random.percentChance(40) ? (fillRead == .required ? .required : read(&random)) : nil
		let drawnDetectorRead = editorHoldsDetecting ? (random.percentChance(50) ? read(&random) : nil) : loaderRead
		// The one shape of these whose generated code doesn’t compile (“Cells not drawn”).
		let isRequiredBesideOptionalFillAlone = editorHoldsDetecting && drawnDetectorRead == .required && fillRead == .onlyIfAvailable && editorRead == nil
		return Draw(
			seed: seed,
			fillRead: fillRead,
			editorRead: editorRead,
			loaderRead: loaderRead,
			mixerDeclaresBuilder: mixerDeclaresBuilder,
			loaderIsBuiltByInstantiator: loaderIsBuiltByInstantiator,
			editorHoldsDetecting: editorHoldsDetecting,
			detectorRead: isRequiredBesideOptionalFillAlone ? .onlyIfAvailable : drawnDetectorRead,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isReversed: Bool) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "loop builder read by a fill seed \(draw.seed)\(isReversed ? " reversed" : "")", modules: modules(of: draw, isReversed: isReversed), integration: .moduleInfo, probePaths: probePaths(of: draw, isReversed: isReversed))
	}

	/// The probes of `draw`’s app: whether each reader holds a builder in the first round of the loop, and in the next two.
	static func probePaths(of draw: Draw, isReversed: Bool) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		let loader = draw.loaderIsBuiltByInstantiator ? "loaderBuilder.instantiate()" : "loader"
		return (0..<3).flatMap { round -> [GraphFuzzerTemplateDraw.ProbePath] in
			let editor = "\(prefix)Root().mixer.courier" + String(repeating: ".cache.courierBuilder.instantiate()", count: round) + ".editor"
			func probe(_ reader: String, _ expression: String) -> GraphFuzzerTemplateDraw.ProbePath {
				GraphFuzzerTemplateDraw.ProbePath(
					name: "\(reader) in round \(round + 1)",
					expression: "[\(expression)].compactMap { $0 }.isEmpty ? \"no builder\" : \"a builder\"",
					expected: round == 0 && !draw.mixerDeclaresBuilder ? "no builder" : "a builder",
				)
			}
			let detecting = "\(editor).\(draw.editorHoldsDetecting ? "" : "\(loader).")detecting"
			return [probe("fill", "(\(editor).\(loader).providing as! \(prefix)Monitor).courierBuilder")]
				+ (draw.editorRead == nil ? [] : [probe("editor", "\(editor).courierBuilder")])
				+ (draw.loaderRead == nil ? [] : [probe("loader", "\(editor).\(loader).courierBuilder")])
				+ (draw.detectorRead == nil ? [] : [probe("second fill", "(\(detecting) as! \(prefix)Detector).courierBuilder")])
		}
	}

	/// The modules of `draw`: `Library`, `Middle` above it and `App` above both, with each type’s properties in reverse where
	/// `isReversed`.
	static func modules(of draw: Draw, isReversed: Bool) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		func type(_ name: String, isSeam: Bool = false, isRoot: Bool = false, _ declarations: [String]) -> String {
			seamFixtureType(named: "\(prefix)\(name)", isSeam: isSeam, isRoot: isRoot, isFinalClass: true, declarations: isReversed ? declarations.reversed() : declarations)
		}
		func fill(_ name: String, of place: String, _ declarations: [String]) -> String {
			seamFixtureType(named: "\(prefix)\(name)", isFinalClass: true, declarations: declarations, conformances: ", \(prefix)\(place)")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\(place)).self])\n")
		}
		func builderRead(_ read: Read?) -> [String] {
			[read?.declaration(ofBuilderOf: "\(prefix)Courier")].compactMap(\.self)
		}
		let detecting = "@Instantiated public let detecting: any \(prefix)Detecting"
		let loader = draw.loaderIsBuiltByInstantiator
			? "@Instantiated public let loaderBuilder: Instantiator<\(prefix)Loader>"
			: "@Instantiated public let loader: \(prefix)Loader"
		let library = [
			"import SafeDI",
			"public protocol \(prefix)Detecting {}",
			"public protocol \(prefix)Providing {}",
			type("Loader", isSeam: true, ["@Instantiated public let providing: any \(prefix)Providing"] + (draw.editorHoldsDetecting ? [] : [detecting]) + builderRead(draw.loaderRead)),
			type("Editor", [loader] + (draw.editorHoldsDetecting ? [detecting] : []) + builderRead(draw.editorRead)),
			type("Courier", ["@Instantiated public let editor: \(prefix)Editor", "@Instantiated public let cache: \(prefix)Cache"]),
			type("Cache", ["@Instantiated public let courierBuilder: Instantiator<\(prefix)Courier>"]),
		]
		let middle = [
			"import Library\nimport SafeDI",
			type("Mixer", isSeam: true, ["@Instantiated public let courier: \(prefix)Courier"] + (draw.mixerDeclaresBuilder ? ["@Instantiated public let courierBuilder: Instantiator<\(prefix)Courier>"] : [])),
			fill("Monitor", of: "Providing", builderRead(draw.fillRead)),
		]
		let app = [
			"import Library\nimport Middle\nimport SafeDI",
			type("Root", isRoot: true, ["@Instantiated public let mixer: \(prefix)Mixer"]),
			fill("Detector", of: "Detecting", builderRead(draw.detectorRead)),
		]
		return [
			ModuleFixture(name: "Library", packageName: "Shop", swiftFileContentByFilePath: ["Library.swift": library.joined(separator: "\n\n")]),
			ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContentByFilePath: ["Middle.swift": middle.joined(separator: "\n\n")], dependencies: ["Library"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n\n")], dependencies: ["Library", "Middle"]),
		]
	}

	/// What starts the name of each of the app’s types.
	private static func typePrefix(of draw: Draw, isReversed: Bool) -> String {
		"\(isReversed ? "R" : "L")\(draw.seed)_"
	}
}
