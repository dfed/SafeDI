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

/// The small apps in which a public mock hands the builder of its place a wrapper that the function around it may not be
/// allowed to capture. They are listed cell by cell rather than drawn by seed.
///
/// `Kit`’s `Page` (`generateMock: .public`) belongs to a loop with a type that makes a `token`, and one of the two leaves `gate`
/// open (`Cell.Shape`). `App`’s `Motor` fills it, and `Home`’s mock builds `Page`. Where a `@Sendable` function builds the type
/// that holds `gate` and `token` is in a wrapper that isn’t `Sendable`, that function captures the wrapper:
/// - Where `Motor` receives the wrapper, SafeDI refuses the app and names `Motor`.
/// - Where it doesn’t, SafeDI writes the mock, as 2.4.6 does. It compiles in the Swift 5 language mode, with a warning.
/// Every other cell compiles in Swift 6, and `Motor` gets the wrapper of the nearest type above it, in the second round of the
/// loop too.
///
/// Where `Page` holds `gate` itself, `Kit`’s own mock captures the wrapper only to hand it on. A check that counts that as a read
/// refuses `Kit` in those cells; one that counts nothing accepts the cells whose `Motor` receives the wrapper. A `Sendable`
/// wrapper is never refused.
///
/// Every type’s name starts with `W<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. No corpus graph changes with this draw.
///
/// Cells not listed, each with its reason:
/// - A place that nothing fills, or one in the mock of an `App` that can’t see `Page`’s initializer: `mock()` then takes the
///   builders from the test, so no `Motor` reads there. `SafeDIToolMockWrapperHandedToPlaceTests` builds both.
/// - The erased instantiators: each is captured under the same rule as the instantiator it erases, which the cells hold.
/// - A `Motor` that requires the wrapper where `Page` holds `gate`: the first `Page` stands beneath no type that makes one.
/// - `Page` with a dependency tree of its own (`generateDependencyTree: true`): an app that reads the wrapper there is
///   refused by another check, and one that doesn’t was never refused.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerWrapperHandedToPlaceDraw {
	/// The wrapper of a `token`, or the one that builds the type with the place.
	enum Wrapper: String, CaseIterable, Equatable {
		case instantiator = "Instantiator"
		case sendableInstantiator = "SendableInstantiator"
		case lazy = "LazilyInstantiated"
		case sendableLazy = "SendableLazilyInstantiated"

		var isSendable: Bool {
			switch self {
			case .instantiator, .lazy:
				false
			case .sendableInstantiator, .sendableLazy:
				true
			}
		}

		var isBuilder: Bool {
			switch self {
			case .instantiator, .sendableInstantiator:
				true
			case .lazy, .sendableLazy:
				false
			}
		}
	}

	/// What `Motor` does with the wrapper.
	enum Reader: CaseIterable, Equatable {
		case nothing
		case receivesOnlyIfAvailable
		case receives
	}

	struct Cell: Equatable {
		/// Which type of the loop leaves `gate` open.
		enum Shape: CaseIterable, Equatable {
			/// `Page` makes the `token` and builds `Room`, which holds `gate` and opens `Page` again.
			case roomHoldsPlace
			/// `Page` holds `gate` and opens `Panel`, which makes the `token` and builds `Page` again. `Panel` receives `Twin`, and
			/// `Twin` the `token`, so that `Page`’s mock binds that label at its root, too.
			case pageHoldsPlace

			/// The type that makes the `token`, and builds the one that holds `gate`.
			var makerName: String {
				switch self {
				case .roomHoldsPlace: "Page"
				case .pageHoldsPlace: "Panel"
				}
			}

			var holderName: String {
				switch self {
				case .roomHoldsPlace: "Room"
				case .pageHoldsPlace: "Page"
				}
			}

			var readers: [Reader] {
				switch self {
				case .roomHoldsPlace: Reader.allCases
				case .pageHoldsPlace: [.nothing, .receivesOnlyIfAvailable]
				}
			}
		}

		let number: Int
		let shape: Shape
		let token: Wrapper
		/// The wrapper through which the maker of `token` builds the type that holds `gate`.
		let holder: Wrapper
		let reader: Reader
		/// Whether that maker declares `token` before the type that holds `gate`.
		let declaresTokenFirst: Bool

		var typePrefix: String {
			"W\(number)_"
		}

		var tokenLabel: String {
			token.isBuilder ? "tokenBuilder" : "token"
		}

		var holderLabel: String {
			shape.holderName.lowercased() + (holder.isBuilder ? "Builder" : "")
		}

		/// Whether a `@Sendable` function captures a wrapper that isn’t `Sendable`.
		var capturesUnsendableWrapper: Bool {
			holder.isSendable && !token.isSendable
		}

		/// The first line of the error SafeDI stops the app with, or `nil` where it writes the mock.
		var expectedCauseLine: String? {
			guard capturesUnsendableWrapper else { return nil }
			let tokenType = "\(token.rawValue)<\(typePrefix)Token>"
			let holderType = "\(holder.rawValue)<\(typePrefix)\(shape.holderName)>"
			let maker = "\(typePrefix)\(shape.makerName)"
			let receivedType: String
			switch reader {
			case .nothing:
				return nil
			case .receivesOnlyIfAvailable:
				receivedType = "\(tokenType)?"
			case .receives:
				receivedType = tokenType
			}
			let sendableType = "Sendable\(tokenType)"
			let consequence = if token.isBuilder {
				"`\(sendableType)` builds `\(typePrefix)Token` in a `@Sendable` function, so what the tree of `\(typePrefix)Token` receives from outside that function must be `Sendable` too."
			} else {
				"A `SendableLazilyInstantiated` requires its instance type, `\(typePrefix)Token`, to be `Sendable`."
			}
			let typesInChain = switch shape {
			case .roomHoldsPlace: ["Home", "Page", "Room", "Motor"]
			case .pageHoldsPlace: ["Home", "Page", "Panel", "Page", "Motor"]
			}
			let chain = typesInChain.map { typePrefix + $0 }.joined(separator: " -> ")
			return "App.swift:10:5: error: @Received property `\(tokenLabel): \(receivedType)` cannot be received inside a `@Sendable` function in chain: \(chain). SafeDI builds `\(holderLabel): \(holderType)` on `\(maker)` in a `@Sendable` function, which cannot capture `\(tokenLabel): \(tokenType)` on `\(maker)`, because `\(tokenType)` is not `Sendable`. Declare `\(tokenLabel)` on `\(maker)`, and this property, as `\(sendableType)` to fix. \(consequence)"
		}
	}

	static let cells: [Cell] = Cell.Shape.allCases.flatMap { shape in
		Wrapper.allCases.flatMap { token in
			Wrapper.allCases.flatMap { holder in
				shape.readers.flatMap { reader in
					[false, true].map { (shape: shape, token: token, holder: holder, reader: reader, declaresTokenFirst: $0) }
				}
			}
		}
	}.enumerated().map { number, choices in
		Cell(number: number, shape: choices.shape, token: choices.token, holder: choices.holder, reader: choices.reader, declaresTokenFirst: choices.declaresTokenFirst)
	}

	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", conformances: String = "", _ properties: [(declaration: String, label: String, type: String)]) -> String {
			"""
			\(attribute)
			public final class \(prefix)\(name): Instantiable\(conformances), @unchecked Sendable {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    \($0.declaration) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}

			"""
		}
		let tokenType = "\(cell.token.rawValue)<\(prefix)Token>"
		let gate = (declaration: "@Instantiated", label: "gate", type: "any \(prefix)Gate")
		let members = [
			(declaration: "@Instantiated", label: cell.holderLabel, type: "\(cell.holder.rawValue)<\(prefix)\(cell.shape.holderName)>"),
			(declaration: "@Instantiated", label: cell.tokenLabel, type: tokenType),
		]
		let membersInOrder = cell.declaresTokenFirst ? members.reversed() : members
		let typesOfLoop: [String] = switch cell.shape {
		case .roomHoldsPlace:
			[
				type("Page", attribute: "@Instantiable(generateMock: .public)", membersInOrder),
				type("Room", [gate, ("@Instantiated", "pageBuilder", "SendableInstantiator<\(prefix)Page>")]),
			]
		case .pageHoldsPlace:
			[
				type("Twin", [("@Received(onlyIfAvailable: true)", cell.tokenLabel, tokenType + "?")]),
				type("Page", attribute: "@Instantiable(generateMock: .public)", [gate, ("@Instantiated", "panelBuilder", "Instantiator<\(prefix)Panel>")]),
				type("Panel", membersInOrder + [("@Received", "twin", "\(prefix)Twin")]),
			]
		}
		let membersOfHome: [(declaration: String, label: String, type: String)] = [("@Instantiated", "page", "\(prefix)Page")] + (cell.shape == .pageHoldsPlace ? [("@Instantiated", "twin", "\(prefix)Twin")] : [])
		let received: [(declaration: String, label: String, type: String)] = switch cell.reader {
		case .nothing: []
		case .receivesOnlyIfAvailable: [("@Received(onlyIfAvailable: true)", cell.tokenLabel, tokenType + "?")]
		case .receives: [("@Received", cell.tokenLabel, tokenType)]
		}
		// Swift 6 refuses the capture, and Swift 5 warns.
		let compilerSettings = VerificationCompilerSettings(swiftLanguageMode: cell.capturesUnsendableWrapper ? "5" : "6")
		return [
			ModuleFixture(name: "Kit", packageName: "shop", swiftFileContentByFilePath: ["Kit.swift": "import SafeDI\n\n" + ([
				"public protocol \(prefix)Gate: AnyObject, Sendable {}\n",
				type("Token", []),
			] + typesOfLoop).joined(separator: "\n")], compilerSettings: compilerSettings),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContentByFilePath: ["App.swift": "import Kit\nimport SafeDI\n\n" + [
				type("Motor", attribute: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Gate).self])", conformances: ", \(prefix)Gate", received),
				type("Home", attribute: "@Instantiable(generateMock: true)", membersOfHome),
			].joined(separator: "\n")], dependencies: ["Kit"], compilerSettings: compilerSettings),
		]
	}

	/// Reads in three rounds of the loop whether `Motor` holds the wrapper of the nearest type above it that makes one.
	static func probePaths(of cell: Cell) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = cell.typePrefix
		let open = cell.holder.isBuilder ? "instantiate()" : "instance"
		let maker = prefix + cell.shape.makerName
		let comparison = switch cell.reader {
		case .nothing:
			"_ = motor; return \"built\""
		case .receivesOnlyIfAvailable, .receives:
			// Each builder makes a `Token` of its own, so only the presence of one can be read.
			cell.token.isBuilder
				? "return (motor.tokenBuilder as \(cell.token.rawValue)<\(prefix)Token>?) == nil ? \"nothing\" : \"builder\""
				: "let token: \(cell.token.rawValue)<\(prefix)Token>? = motor.token; return token.map { $0.instance === maker?.token.instance ? \"own\" : \"other\" } ?? \"nothing\""
		}
		let word = switch cell.reader {
		case .nothing: "built"
		case .receivesOnlyIfAvailable, .receives: cell.token.isBuilder ? "builder" : "own"
		}
		let read = "let read: (any \(prefix)Gate, \(maker)?) -> String = { gate, maker in let motor = gate as! \(prefix)Motor; \(comparison) }"
		let statements: [String]
		let expected: [String]
		switch cell.shape {
		case .roomHoldsPlace:
			statements = [
				read,
				"let first = \(prefix)Home.mock().page",
				"let second = first.\(cell.holderLabel).\(open).pageBuilder.instantiate()",
				"let third = second.\(cell.holderLabel).\(open).pageBuilder.instantiate()",
				"return [first, second, third].map { read($0.\(cell.holderLabel).\(open).gate, $0) }.joined(separator: \" \")",
			]
			expected = [word, word, word]
		case .pageHoldsPlace:
			statements = [
				read,
				"let first = \(prefix)Home.mock().page",
				"let firstPanel = first.panelBuilder.instantiate()",
				"let second = firstPanel.\(cell.holderLabel).\(open)",
				"let secondPanel = second.panelBuilder.instantiate()",
				"let third = secondPanel.\(cell.holderLabel).\(open)",
				"return [read(first.gate, nil), read(second.gate, firstPanel), read(third.gate, secondPanel)].joined(separator: \" \")",
			]
			// No type above the first `Page` makes a `token`.
			expected = [cell.reader == .nothing ? word : "nothing", word, word]
		}
		return [.init(name: "motors", expression: "{ () -> String in \(statements.joined(separator: "; ")) }()", expected: expected.joined(separator: " "))]
	}

	static func graph(of cell: Cell) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "wrapper handed to a mock's place, cell \(cell.number)", modules: modules(of: cell), allowsWarnings: cell.capturesUnsendableWrapper, probePaths: probePaths(of: cell))
	}
}
