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

/// The small apps in which a mock's loop hands an actor the loop's own builder. They are listed cell by cell rather than drawn
/// by seed.
///
/// `Page` opens the actor `Sheet`, which receives the builder of `Sheet` and holds a `Clip`, by itself or through the protocol it
/// fulfills. `Clip` reads the `User` that `Page` builds or receives. An actor takes its initializer's arguments across its
/// isolation, so in Swift 6 the builder it is handed must not share a region with what `mock()` takes. The function that makes the
/// builder again captured `mock()`'s `safeDIOverrides`, and none of the cells compiled; SafeDI 2.4.6 builds all of them.
///
/// The probes open three rounds of the loop and read which `User` each `Clip` holds, with and without an override of `Clip`.
///
/// Every type's name starts with `H<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. No corpus graph changes with this draw.
///
/// Cells not listed, each with its reason:
/// - A `SendableInstantiator`: what it captures is `Sendable`, so it shares no region.
/// - A `Page` that is a library type with a public mock: 2.4.6's code for it doesn't compile in Swift 6 either.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerActorHandedOwnBuilderDraw {
	struct Cell: Equatable {
		let number: Int
		/// Whether `Page` receives the `User` rather than building it.
		let pageReceivesUser: Bool
		/// Whether `Sheet` holds its `Clip` as `any Badge`.
		let clipIsErased: Bool
		let overridesClip: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"H\(number)_"
		}
	}

	static let cells: [Cell] = [false, true].flatMap { pageReceivesUser in
		[false, true].flatMap { clipIsErased in
			[false, true].flatMap { overridesClip in
				[false, true].map { isReversed in
					(pageReceivesUser: pageReceivesUser, clipIsErased: clipIsErased, overridesClip: overridesClip, isReversed: isReversed)
				}
			}
		}
	}.enumerated().map { number, choices in
		Cell(number: number, pageReceivesUser: choices.pageReceivesUser, clipIsErased: choices.clipIsErased, overridesClip: choices.overridesClip, isReversed: choices.isReversed)
	}

	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func type(_ name: String, keyword: String = "final class", attribute: String = "@Instantiable(generateMock: true)", conformances: String = "", _ properties: [(declaration: String, label: String, type: String)]) -> String {
			let properties = cell.isReversed ? properties.reversed() : properties
			return """
			\(attribute)
			public \(keyword) \(prefix)\(name): Instantiable\(conformances) {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    \($0.declaration) let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}

			"""
		}
		let sheetBuilder = "Instantiator<\(prefix)Sheet>"
		let types = [
			"public protocol \(prefix)Badge {}\n",
			type("User", conformances: ", Sendable", []),
			type("Clip", conformances: ", \(prefix)Badge", [("@Received", "user", "\(prefix)User")]),
			type("Sheet", keyword: "actor", [
				cell.clipIsErased ? ("@Instantiated(fulfilledByType: \"\(prefix)Clip\")", "clip", "any \(prefix)Badge") : ("@Instantiated", "clip", "\(prefix)Clip"),
				("@Received", "sheetBuilder", sheetBuilder),
			]),
			type("Page", [
				(cell.pageReceivesUser ? "@Received" : "@Instantiated", "user", "\(prefix)User"),
				("@Instantiated", "sheetBuilder", sheetBuilder),
			]),
		]
		return [ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import SafeDI\n\n" + types.joined(separator: "\n")])]
	}

	/// Reads the `User` of each round's `Clip`. A mirror reads the actor's properties, since a probe can't `await` them.
	static func probePaths(of cell: Cell) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = cell.typePrefix
		let statements = [
			"let set = \(prefix)User()",
			"let page = \(prefix)Page.mock(\(cell.overridesClip ? "safeDIOverrides: .init(sheetBuilder: .init(clip: { _ in \(prefix)Clip(user: set) }))" : ""))",
			"let first = Mirror(reflecting: page.sheetBuilder.instantiate())",
			"let second = Mirror(reflecting: (first.descendant(\"sheetBuilder\") as! Instantiator<\(prefix)Sheet>).instantiate())",
			"let third = Mirror(reflecting: (second.descendant(\"sheetBuilder\") as! Instantiator<\(prefix)Sheet>).instantiate())",
			"let users: [\(prefix)User] = [first, second, third].map { ($0.descendant(\"clip\") as! \(prefix)Clip).user }",
			"return users.map { $0 === set ? \"set\" : $0 === page.user ? \"page\" : \"other\" }.joined(separator: \" \")",
		]
		return [
			.init(
				name: "clips' users",
				expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
				expected: cell.overridesClip ? "set set set" : "page page page",
			),
		]
	}

	static func graph(of cell: Cell) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "actor handed its loop's own builder, cell \(cell.number)", modules: modules(of: cell), probePaths: probePaths(of: cell))
	}
}
