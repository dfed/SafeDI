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

/// The small apps whose mock calls another module’s public mock, whose type is built again beneath the call. They are listed
/// cell by cell rather than drawn by seed.
///
/// `Kit`’s `Feed` leaves an `Api` and a `Spare` open, and its `Archive` may open `Feed` again. `App`’s types fulfill both: one
/// reads the `Log` that `Home` holds, in a wrapper or by value, the other may open `Feed` again. `Home.mock()` has to take the
/// same builders whichever build system runs SafeDI. Bazel and Tuist read what `Feed`’s mock stored, which lists each place
/// once, and SwiftPM’s plugin works it out. The mock once took the two builders as parameters with a default under Bazel alone.
///
/// The judge compares the two texts of the parameters, or the two errors, so nothing is compiled. No corpus graph changes with this draw.
enum GraphFuzzerMockTakesBuildersAlikeDraw {
	/// What `App`’s `LiveSpare` holds.
	enum Spare: CaseIterable, Equatable {
		/// A builder of `Feed` under the label `Archive` gives its own.
		case feedBuilderOfSameLabel
		/// A builder of `Feed` under a label of its own.
		case feedBuilderOfOtherLabel
		/// The `Log`, as `LiveApi` reads it.
		case log
	}

	struct Cell: Equatable {
		/// How `Home` holds the `Log`.
		let logType: String
		/// How `Archive` opens `Feed` again, or `nil` where it doesn’t.
		let archiveBuilderType: String?
		let spare: Spare
		/// Whether the readers of the `Log` take it only if it’s available.
		let readsOnlyIfAvailable: Bool
		/// Whether `Archive` builds the `Api`, and otherwise `Feed`.
		let archiveBuildsApi: Bool
		/// Whether every type declares its properties in the opposite order.
		let isReversed: Bool

		/// Whether the parameters differed before the fix.
		var hasShapeOfFault: Bool {
			logType == "LazilyInstantiated<Log>" && archiveBuilderType == "Instantiator<Feed>" && spare == .feedBuilderOfOtherLabel && !archiveBuildsApi
		}
	}

	static let cells: [Cell] = {
		let logTypes = ["LazilyInstantiated<Log>", "SendableLazilyInstantiated<Log>", "Log"]
		let archiveBuilderTypes: [String?] = ["Instantiator<Feed>", "SendableInstantiator<Feed>", nil]
		var cells = [Cell]()
		for logType in logTypes {
			for archiveBuilderType in archiveBuilderTypes {
				for spare in Spare.allCases {
					for number in 0..<8 {
						cells.append(Cell(logType: logType, archiveBuilderType: archiveBuilderType, spare: spare, readsOnlyIfAvailable: number & 1 == 0, archiveBuildsApi: number & 2 == 0, isReversed: number & 4 == 0))
					}
				}
			}
		}
		return cells
	}()

	static func modules(of cell: Cell) -> [ModuleFixture] {
		func type(_ name: String, attribute: String = "@Instantiable", conformances: String = "Instantiable", initializerAccess: String = "public ", _ properties: [(attribute: String, label: String, type: String)]) -> String {
			let properties = cell.isReversed ? properties.reversed() : properties
			return """
			\(attribute)
			public final class \(name): \(conformances), @unchecked Sendable {
			    \(initializerAccess)init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		let api = (attribute: "@Instantiated", label: "api", type: "any Api")
		let log = cell.readsOnlyIfAvailable ? (attribute: "@Received(onlyIfAvailable: true)", label: "log", type: "Log?") : (attribute: "@Received", label: "log", type: "Log")
		let spare = switch cell.spare {
		case .feedBuilderOfSameLabel:
			(attribute: "@Instantiated", label: "feedBuilder", type: "Instantiator<Feed>")
		case .feedBuilderOfOtherLabel:
			(attribute: "@Instantiated", label: "again", type: "Instantiator<Feed>")
		case .log:
			log
		}
		let archiveBuilders = cell.archiveBuilderType.map { [(attribute: "@Instantiated", label: "feedBuilder", type: $0)] } ?? []
		return [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: [
				"public protocol Api: AnyObject {}\npublic protocol Spare: AnyObject {}\n",
				type("Archive", archiveBuilders + (cell.archiveBuildsApi ? [api] : [])),
				type("Feed", attribute: "@Instantiable(generateMock: .public)", initializerAccess: "", (cell.archiveBuildsApi ? [] : [api]) + [
					("@Instantiated", "spare", "any Spare"),
					("@Instantiated", "archive", "Archive"),
				]),
			]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
				"import Kit\n" + type("Log", []),
				"import Kit\n" + type("LiveApi", attribute: "@Instantiable(fulfillingAdditionalTypes: [(any Api).self])", conformances: "Api, Instantiable", [log]),
				"import Kit\n" + type("LiveSpare", attribute: "@Instantiable(fulfillingAdditionalTypes: [(any Spare).self])", conformances: "Spare, Instantiable", [spare]),
				"import Kit\n" + type("Home", attribute: "@Instantiable(generateMock: true)", [("@Instantiated", "log", cell.logType), ("@Instantiated", "feed", "Feed")]),
			], dependencies: ["Kit"]),
		]
	}

	/// What `App`’s run under one build system says about `Home.mock`.
	enum Answer: Equatable {
		/// The lines of the mock’s parameters.
		case parameters([String])
		/// The errors, each with its file’s path from the module’s folder on: a `Log`’s wrapper captured in a `@Sendable`
		/// function, or a fill that opens the builder its place is built beneath.
		case refused(String)
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func answer(for cell: Cell, integration: MultiModuleIntegration, filesToDelete: inout [URL]) async throws -> Answer {
		let output: MultiModuleTestOutput
		do {
			output = try await executeSafeDIToolMultiModuleTest(
				modules: modules(of: cell),
				integration: integration,
				compileVerification: .skipped,
				filesToDelete: &filesToDelete,
			)
		} catch let error as SafeDIToolMultiModuleTestError {
			return .refused(error.description.components(separatedBy: "\n").map { $0.components(separatedBy: "/Sources/").last ?? $0 }.joined(separator: "\n"))
		}
		let fileName = switch integration {
		case .moduleInfo:
			"App.swift"
		case .swiftPackagePlugin:
			"Home+SafeDIMock.swift"
		}
		let lines = (output.modules["App"]?.generatedFiles[fileName] ?? "").components(separatedBy: "\n")
		return .parameters(Array(lines.drop { $0 != "    static func mock(" }.prefix { $0 != "    ) -> Home {" }))
	}
}
