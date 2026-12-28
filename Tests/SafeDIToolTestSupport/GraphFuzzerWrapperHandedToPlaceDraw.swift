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
/// `Kit`’s `Page` (`generateMock: .public`) makes a `token` and opens `Room`, which leaves `gate` open. `App`’s `Motor` fills
/// it, and `Home`’s mock calls `Page`’s. Where a `@Sendable` function builds `Room` and `token` is in a wrapper that isn’t
/// `Sendable`, that function captures the wrapper to hand it to the builder of `gate`:
/// - Where `Motor` receives the wrapper, SafeDI refuses the app and names `Motor`.
/// - Where it doesn’t, SafeDI writes the mock, as 2.4.6 does. It compiles in the Swift 5 language mode, with a warning.
/// Every other cell compiles in Swift 6, and `Motor` gets the wrapper that the `Page` above it holds, in the second round of
/// the loop too, where `Room` opens `Page` again.
///
/// A check that counts what the mock only hands on refuses the cells of the second kind; one that counts nothing accepts those
/// of the first. A `Sendable` wrapper is never refused.
///
/// Every type’s name starts with `W<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. No corpus graph changes with this draw.
///
/// Cells not listed, each with its reason:
/// - A place that nothing fills: `SafeDIToolMockWrapperHandedToPlaceTests` builds one, and `Page`’s mock is the same.
/// - `Page` with a dependency tree of its own (`generateDependencyTree: true`): an app that reads the wrapper there is
///   refused by another check, and one that doesn’t was never refused.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerWrapperHandedToPlaceDraw {
	/// The wrapper in which `Page` holds its `token`, or `Room`.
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
		let number: Int
		let token: Wrapper
		let room: Wrapper
		let reader: Reader
		/// Whether `Page` declares `token` before `room`.
		let declaresTokenFirst: Bool

		var typePrefix: String {
			"W\(number)_"
		}

		var tokenLabel: String {
			token.isBuilder ? "tokenBuilder" : "token"
		}

		var roomLabel: String {
			room.isBuilder ? "roomBuilder" : "room"
		}

		/// Whether a `@Sendable` function captures a wrapper that isn’t `Sendable`.
		var capturesUnsendableWrapper: Bool {
			room.isSendable && !token.isSendable
		}

		/// The first line of the error SafeDI stops the app with, or `nil` where it writes the mock.
		var expectedCauseLine: String? {
			guard capturesUnsendableWrapper else { return nil }
			let tokenType = "\(token.rawValue)<\(typePrefix)Token>"
			let roomType = "\(room.rawValue)<\(typePrefix)Room>"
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
			let chain = ["Home", "Page", "Room", "Motor"].map { typePrefix + $0 }.joined(separator: " -> ")
			return "App.swift:10:5: error: @Received property `\(tokenLabel): \(receivedType)` cannot be received inside a `@Sendable` function in chain: \(chain). SafeDI builds `\(roomLabel): \(roomType)` on `\(typePrefix)Page` in a `@Sendable` function, which cannot capture `\(tokenLabel): \(tokenType)` on `\(typePrefix)Page`, because `\(tokenType)` is not `Sendable`. Declare `\(tokenLabel)` on `\(typePrefix)Page`, and this property, as `\(sendableType)` to fix. \(consequence)"
		}
	}

	static let cells: [Cell] = Wrapper.allCases.flatMap { token in
		Wrapper.allCases.flatMap { room in
			Reader.allCases.flatMap { reader in
				[false, true].map { (token: token, room: room, reader: reader, declaresTokenFirst: $0) }
			}
		}
	}.enumerated().map { number, choices in
		Cell(number: number, token: choices.token, room: choices.room, reader: choices.reader, declaresTokenFirst: choices.declaresTokenFirst)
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
		let members = [
			("@Instantiated", cell.roomLabel, "\(cell.room.rawValue)<\(prefix)Room>"),
			("@Instantiated", cell.tokenLabel, tokenType),
		]
		let received: [(declaration: String, label: String, type: String)] = switch cell.reader {
		case .nothing: []
		case .receivesOnlyIfAvailable: [("@Received(onlyIfAvailable: true)", cell.tokenLabel, tokenType + "?")]
		case .receives: [("@Received", cell.tokenLabel, tokenType)]
		}
		// Swift 6 refuses the capture, and Swift 5 warns.
		let compilerSettings = VerificationCompilerSettings(swiftLanguageMode: cell.capturesUnsendableWrapper ? "5" : "6")
		return [
			ModuleFixture(name: "Kit", packageName: "shop", swiftFileContentByFilePath: ["Kit.swift": "import SafeDI\n\n" + [
				"public protocol \(prefix)Gate: AnyObject, Sendable {}\n",
				type("Token", []),
				type("Page", attribute: "@Instantiable(generateMock: .public)", cell.declaresTokenFirst ? members.reversed() : members),
				type("Room", [
					("@Instantiated", "gate", "any \(prefix)Gate"),
					("@Instantiated", "pageBuilder", "SendableInstantiator<\(prefix)Page>"),
				]),
			].joined(separator: "\n")], compilerSettings: compilerSettings),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContentByFilePath: ["App.swift": "import Kit\nimport SafeDI\n\n" + [
				type("Motor", attribute: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Gate).self])", conformances: ", \(prefix)Gate", received),
				type("Home", attribute: "@Instantiable(generateMock: true)", [("@Instantiated", "page", "\(prefix)Page")]),
			].joined(separator: "\n")], dependencies: ["Kit"], compilerSettings: compilerSettings),
		]
	}

	/// Reads in three rounds of the loop whether `Motor` holds the wrapper of the `Page` above it.
	static func probePaths(of cell: Cell) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = cell.typePrefix
		let open = cell.room.isBuilder ? "instantiate()" : "instance"
		let comparison = switch cell.reader {
		case .nothing:
			"_ = motor; return \"built\""
		case .receivesOnlyIfAvailable, .receives:
			// Each builder makes a `Token` of its own, so only the presence of one can be read.
			cell.token.isBuilder
				? "return (motor.tokenBuilder as \(cell.token.rawValue)<\(prefix)Token>?) == nil ? \"nothing\" : \"builder\""
				: "let token: \(cell.token.rawValue)<\(prefix)Token>? = motor.token; return token.map { $0.instance === page.token.instance ? \"own\" : \"other\" } ?? \"nothing\""
		}
		let statements = [
			"let first = \(prefix)Home.mock().page",
			"let second = first.\(cell.roomLabel).\(open).pageBuilder.instantiate()",
			"let third = second.\(cell.roomLabel).\(open).pageBuilder.instantiate()",
			"let read: (\(prefix)Page) -> String = { page in let motor = page.\(cell.roomLabel).\(open).gate as! \(prefix)Motor; \(comparison) }",
			"return [first, second, third].map(read).joined(separator: \" \")",
		]
		let word = switch cell.reader {
		case .nothing: "built"
		case .receivesOnlyIfAvailable, .receives: cell.token.isBuilder ? "builder" : "own"
		}
		return [.init(name: "motors", expression: "{ () -> String in \(statements.joined(separator: "; ")) }()", expected: [word, word, word].joined(separator: " "))]
	}

	static func graph(of cell: Cell) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "wrapper handed to a mock's place, cell \(cell.number)", modules: modules(of: cell), allowsWarnings: cell.capturesUnsendableWrapper, probePaths: probePaths(of: cell))
	}
}
