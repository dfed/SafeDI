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
import Testing

/// The draw of a closure that nothing in an app provides and that a type beneath a `SendableInstantiator` reads. `Shelf`, the
/// app’s root, declares `onTap` `@Instantiated(onlyIfAvailable: true)`, and `Hook` receives it only if available. Between the
/// two stand none to two `Tray`s, each reached by value, through a plain builder or through a `Sendable` one.
///
/// The function that builds `Hook` is `@Sendable`, so it can’t capture a closure that isn’t `Sendable`, not even one that is
/// `nil`: it writes `nil` itself. Where a `Tray` receives the closure too, the plain function that builds it takes the closure.
///
/// In a third of the graphs, `Shelf` also opens a `Screen`, which is forwarded a closure and hands it to a `Hook` of its own
/// through the same function. The closure’s type is `@Sendable` there, since Swift rightly refuses the capture otherwise.
///
/// Every type’s name starts with `E<seed>_`, so that the comparator compiles many seeds’ graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges in the Swift 6 language mode. The draw takes a stream of its own
/// (`randomSeedMask`), so no corpus graph changes with it.
///
/// Cells not drawn, each with its reason:
/// - A value that isn’t a closure: the function reads a value that nothing provides alike, whatever its type.
/// - A `SendableErasedInstantiator`: it builds its type through the same function as a `SendableInstantiator`.
/// - A mock: its caller can set the closure, so its functions have to take it.
/// - A dependency loop: the stored apps hold such reads, and `SafeDIToolSendableFunctionReadsNilTests` names what they share.
/// - Several modules: a library’s types get the closure from the app through a place, which other draws cover.
enum GraphFuzzerEmptyClosureDraw {
	/// "EmptyClo" in ASCII.
	static let randomSeedMask: UInt64 = 0x456D707479436C6F

	/// How a type builds another.
	typealias Edge = GraphFuzzerNilMockArgumentsDraw.Edge

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// How each `Tray` between `Shelf` and `Hook` is reached, the outermost first.
		let trayEdges: [Edge]
		/// Whether each `Tray` receives the closure too.
		let traysReadClosure: Bool
		/// Whether `Shelf` holds a `Hook` by value as well.
		let hasPlainHook: Bool
		/// Whether `Shelf` opens a `Screen` that is forwarded a closure.
		let hasScreen: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"E\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			trayEdges: (0..<random.element(of: [0, 1, 2])).map { _ in random.element(of: [.value, .instantiator, .sendableInstantiator]) },
			traysReadClosure: random.percentChance(50),
			hasPlainHook: random.percentChance(50),
			hasScreen: random.percentChance(33),
			isReversed: random.percentChance(50),
		)
	}

	/// The module of `draw`.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let closure = draw.hasScreen ? "(@Sendable () -> Void)?" : "(() -> Void)?"
		func type(_ name: String, attribute: String = "@Instantiable", _ properties: [(attribute: String, label: String, type: String)]) -> String {
			let properties = draw.isReversed ? properties.reversed() : properties
			return """
			\(attribute)
			public final class \(prefix)\(name): Instantiable, @unchecked Sendable {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}

			"""
		}
		let received = ("@Received(onlyIfAvailable: true)", "onTap", closure)
		let hookBuilder = ("@Instantiated", "next", Edge.sendableInstantiator.spelling(of: "\(prefix)Hook"))
		/// What the type above the `Tray` at `index` holds to reach it, or to reach `Hook` past the last one.
		func next(_ index: Int) -> (attribute: String, label: String, type: String) {
			index < draw.trayEdges.count ? ("@Instantiated", "next", draw.trayEdges[index].spelling(of: "\(prefix)Tray\(index)")) : hookBuilder
		}
		let declarations = [
			type("Shelf", attribute: "@Instantiable(isRoot: true)", [("@Instantiated(onlyIfAvailable: true)", "onTap", closure), next(0)]
				+ (draw.hasPlainHook ? [("@Instantiated", "hook", "\(prefix)Hook")] : [])
				+ (draw.hasScreen ? [("@Instantiated", "screenBuilder", "Instantiator<\(prefix)Screen>")] : [])),
			type("Hook", [received]),
		] + draw.trayEdges.indices.map { type("Tray\($0)", (draw.traysReadClosure ? [received] : []) + [next($0 + 1)]) }
			+ (draw.hasScreen ? [type("Screen", [("@Forwarded", "onTap", closure), hookBuilder])] : [])
		return [ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import SafeDI\n\n" + declarations.joined(separator: "\n")])]
	}

	/// The probes of `draw`’s graph, each reading whether one type’s closure is set.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		func probe(_ name: String, at path: String, expected: String = "nil") -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
			.init(name: name, expression: "\(draw.typePrefix)Shelf()\(path).onTap == nil ? \"nil\" : \"set\"", expected: expected)
		}
		let trays = draw.trayEdges.indices.map { index in
			draw.trayEdges[...index].map { ".next\($0.step)" }.joined()
		}
		return [probe("hook", at: (trays.last ?? "") + ".next.instantiate()")]
			+ (draw.traysReadClosure ? trays.enumerated().map { probe("tray \($0.offset)", at: $0.element) } : [])
			+ (draw.hasPlainHook ? [probe("plain hook", at: ".hook")] : [])
			+ (draw.hasScreen ? [probe("screen’s hook", at: ".screenBuilder.instantiate({}).next.instantiate()", expected: "set")] : [])
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "empty closure, seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}
}
