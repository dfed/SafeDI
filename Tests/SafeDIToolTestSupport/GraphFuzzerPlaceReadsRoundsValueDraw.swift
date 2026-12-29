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

/// The small apps in which a public mock’s loop leads back through a place of another module’s public mock, and what fills a place
/// reads a value that each round of the loop may make anew. They are listed cell by cell rather than drawn by seed.
///
/// `Root` (module `Final`) builds a `Tone` and a `Harbor` (module `App`, `generateMock: .public`), whose `Reader` leaves
/// `detecting` open and makes `Queue` (module `Drawing`, `generateMock: .public`) through a builder. `Queue`’s `Side` leaves
/// `harbor` open, which `Harbor` fills, so the loop goes round. `Final`’s `Live` fills `detecting` and reads the `Tone`.
///
/// Where the `Side` builds a `Tone` of its own (`Cell.sideBuildsTone`), the `Live` of each round should read that round’s, which
/// `Harbor`’s mock can’t hand on, and SafeDI refuses the graph. The new mocks once handed the older `Tone` where `Live` requires
/// one, and `nil` where it reads one only if available. Everywhere else the probe walks three rounds and reads `Root`’s `Tone` in each,
/// but where the place is built only if available: from the second round on it’s empty there.
///
/// Every type’s name starts with `T<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. No corpus graph changes with this draw.
///
/// A cell not listed: a `Harbor` that receives the `Tone` itself. `SafeDIToolPublicMockPlaceReadsRoundsValueTests` holds what its
/// place gets.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerPlaceReadsRoundsValueDraw {
	/// Why SafeDI refuses a cell’s graph.
	enum Refusal: Equatable {
		/// A round makes a `Tone` that the mock can’t hand to the place.
		case valueOfEachRound
		/// The place takes a `Tone?`, for the `Bell`, and `Live` requires a `Tone`. SafeDI 2.4.6 says the same.
		case placeHoldsValueOnlyIfAvailable
		/// The mock builds the next `Harbor` inside the `@Sendable` function of `Queue`, which can’t read the plain builder that
		/// `mock()` takes for the place.
		case builderOfPlaceIsNotSendable
	}

	struct Cell: Equatable {
		let number: Int
		let sideBuildsTone: Bool
		/// Whether `Reader` requires `detecting` rather than building it only if available.
		let isPlaceRequired: Bool
		/// Whether `Live` requires the `Tone` rather than reading it only if available.
		let liveRequiresTone: Bool
		/// Whether `Harbor` builds a `Bell`, which reads the `Tone` only if available.
		let hasBell: Bool
		/// Whether `Harbor` makes `Reader` with a `SendableInstantiator`.
		let isReaderBuilderSendable: Bool
		/// Whether `Reader` makes `Queue` with a `SendableInstantiator`.
		let isQueueBuilderSendable: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"T\(number)_"
		}

		/// A place built only if available gets nothing from the second round on, as in SafeDI 2.4.6.
		var isPlaceEmptyInLaterRounds: Bool {
			!isPlaceRequired
		}

		var refusal: Refusal? {
			if isPlaceRequired, isQueueBuilderSendable, !isReaderBuilderSendable {
				.builderOfPlaceIsNotSendable
			} else if sideBuildsTone, !isPlaceEmptyInLaterRounds {
				.valueOfEachRound
			} else if hasBell, liveRequiresTone, !isReaderBuilderSendable {
				.placeHoldsValueOnlyIfAvailable
			} else {
				nil
			}
		}
	}

	static let cells: [Cell] = [false, true].flatMap { sideBuildsTone in
		[true, false].flatMap { isPlaceRequired in
			[false, true].flatMap { liveRequiresTone in
				[false, true].flatMap { hasBell in
					[false, true].flatMap { isReaderBuilderSendable in
						[false, true].flatMap { isQueueBuilderSendable in
							[false, true].map { isReversed in
								(sideBuildsTone: sideBuildsTone, isPlaceRequired: isPlaceRequired, liveRequiresTone: liveRequiresTone, hasBell: hasBell, isReaderBuilderSendable: isReaderBuilderSendable, isQueueBuilderSendable: isQueueBuilderSendable, isReversed: isReversed)
							}
						}
					}
				}
			}
		}
	}.enumerated().map { number, choices in
		Cell(
			number: number,
			sideBuildsTone: choices.sideBuildsTone,
			isPlaceRequired: choices.isPlaceRequired,
			liveRequiresTone: choices.liveRequiresTone,
			hasBell: choices.hasBell,
			isReaderBuilderSendable: choices.isReaderBuilderSendable,
			isQueueBuilderSendable: choices.isQueueBuilderSendable,
			isReversed: choices.isReversed,
		)
	}

	/// The modules of `cell`: `Drawing`, `App` above it, and `Final` above both, each in a package of its own.
	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", conformances: String = "", initializerAccess: String = "public ", _ properties: [(declaration: String, label: String, type: String)] = []) -> String {
			let properties = cell.isReversed ? properties.reversed() : properties
			return """
			\(attribute)
			public final class \(prefix)\(name): Instantiable\(conformances), @unchecked Sendable {
			    \(initializerAccess)init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(properties.map { "    \($0.declaration) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func builder(of name: String, isSendable: Bool) -> String {
			"\(isSendable ? "Sendable" : "")Instantiator<\(prefix)\(name)>"
		}
		let tone = (declaration: "@Instantiated", label: "tone", type: "\(prefix)Tone")
		let readsTone = (declaration: "@Received(onlyIfAvailable: true)", label: "tone", type: "\(prefix)Tone?")
		let drawing = [
			"import SafeDI\n",
			"public protocol \(prefix)Beacon: Sendable {}\n",
			"public protocol \(prefix)Detecting: Sendable {}\n",
			type("Tone"),
			type("Side", [("@Instantiated", "harbor", "any \(prefix)Beacon")] + (cell.sideBuildsTone ? [tone] : [])),
			type("Queue", attribute: "@Instantiable(generateMock: .public)", initializerAccess: "", [("@Instantiated", "side", "\(prefix)Side")]),
		]
		let app = [
			"import Drawing\nimport SafeDI\n",
			type("Bell", [readsTone]),
			type("Reader", [
				("@Instantiated", "queueBuilder", builder(of: "Queue", isSendable: cell.isQueueBuilderSendable)),
				cell.isPlaceRequired ? ("@Instantiated", "detecting", "any \(prefix)Detecting") : ("@Instantiated(onlyIfAvailable: true)", "detecting", "(any \(prefix)Detecting)?"),
			]),
			type(
				"Harbor",
				attribute: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Beacon).self], generateMock: .public)",
				conformances: ", \(prefix)Beacon",
				initializerAccess: "",
				[("@Instantiated", "readerBuilder", builder(of: "Reader", isSendable: cell.isReaderBuilderSendable))] + (cell.hasBell ? [("@Instantiated", "bell", "\(prefix)Bell")] : []),
			),
		]
		let final = [
			"import App\nimport Drawing\nimport SafeDI\n",
			type("Live", attribute: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Detecting).self])", conformances: ", \(prefix)Detecting", [
				cell.liveRequiresTone ? ("@Received", "tone", "\(prefix)Tone") : readsTone,
			]),
			type("Root", attribute: "@Instantiable(generateMock: true)", [tone, ("@Instantiated", "harbor", "\(prefix)Harbor")]),
		]
		return [
			ModuleFixture(name: "Drawing", packageName: "drawingpackage", swiftFileContentByFilePath: ["Drawing.swift": drawing.joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Drawing"]),
			ModuleFixture(name: "Final", packageName: "finalpackage", swiftFileContentByFilePath: ["Final.swift": final.joined(separator: "\n")], dependencies: ["Drawing", "App"]),
		]
	}

	/// The probe of `cell`’s graph: whose `Tone` the `Live` of each of three rounds reads, and the `Bell` of its `Harbor`.
	static func probePaths(of cell: Cell) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = cell.typePrefix
		let bell = cell.hasBell ? " + name(harbor.bell.tone)" : ""
		let firstRound = cell.hasBell ? "RR" : "R"
		let laterRound = (cell.isPlaceEmptyInLaterRounds ? "none" : "R") + (cell.hasBell ? cell.sideBuildsTone ? "?" : "R" : "")
		let statements = [
			"let root = \(prefix)Root.mock()",
			"func name(_ tone: \(prefix)Tone?) -> String { tone.map { $0 === root.tone ? \"R\" : \"?\" } ?? \"-\" }",
			"var harbor = root.harbor",
			"var rounds = [String]()",
			"for _ in 0..<3 { let reader = harbor.readerBuilder.instantiate(); rounds.append(((reader.detecting as (any \(prefix)Detecting)?).map { name(($0 as! \(prefix)Live).tone) } ?? \"none\")\(bell)); harbor = reader.queueBuilder.instantiate().side.harbor as! \(prefix)Harbor }",
			"return rounds.joined(separator: \" \")",
		]
		return [
			.init(
				name: "tones",
				expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
				expected: [firstRound, laterRound, laterRound].joined(separator: " "),
			),
		]
	}

	static func graph(of cell: Cell, integration: MultiModuleIntegration) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "place that reads a round’s value, cell \(cell.number)", modules: modules(of: cell), integration: integration, probePaths: probePaths(of: cell))
	}
}
