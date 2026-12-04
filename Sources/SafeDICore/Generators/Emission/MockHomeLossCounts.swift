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

/// A measurement, not for landing: where `SAFEDI_MOCK_HOME_COUNTS` is set, each `generate` run that lays out mocks prints
/// to standard error, per module, how many of its mock rows have a home and how many lose it to each cause. Counts only:
/// no type, label, file or module name.
enum MockHomeLossCounts {
	static let isAsked = ProcessInfo.processInfo.environment["SAFEDI_MOCK_HOME_COUNTS"] != nil
	// A measurement only: worlds lower concurrently, and this branch never lands.
	nonisolated(unsafe) private static var referenceCounts = [String: Int]()
	private static let lock = NSLock()

	/// Counts one world laid out from the module's pass of rows, by whether it can call homes.
	static func countWorld(_ outcome: String) {
		countReference("world: \(outcome)")
	}

	/// Counts one reference of a laid out world to a row that has a home, by what the world does with it.
	static func countReference(_ outcome: String) {
		guard isAsked else { return }
		let outcome = outcome.hasPrefix("world: ") ? outcome : "reference to a homed row: \(outcome)"
		lock.lock()
		referenceCounts[outcome, default: 0] += 1
		lock.unlock()
	}

	static func printIfAsked(sharing: MockWorldsSharing?, prelaid: PrelaidRows?, isDeclaredInModule: (Instantiable) -> Bool) {
		guard ProcessInfo.processInfo.environment["SAFEDI_MOCK_HOME_COUNTS"] != nil else { return }
		var lines = [String]()
		guard let sharing else {
			FileHandle.standardError.write(Data("mock-home-counts: no rows (the module's mocks are not shared)\n".utf8))
			return
		}
		let decisions = sharing.homes(isDeclaredInModule: isDeclaredInModule)
		let inputs = sharing.prelaidRowInputs()
		let table = MockHomes.Table(decisions: decisions, inputs: inputs, calleesByRow: sharing.rows.rows.map(\.callees))
		let homes = prelaid.flatMap { prelaid in MockHomes(table: table, prelaid: prelaid) }
		var counts = [String: Int]()
		func count(_ cause: String) {
			counts[cause, default: 0] += 1
		}
		var homedRows = [Int32]()
		for (index, decision) in decisions.enumerated() {
			let row = Int32(index)
			switch decision {
			case let .local(reason):
				count("decision: \(reason.description)")
			case .home:
				if let cause = table.lossCause(ofHomedRow: row) {
					count("table: \(cause)")
				} else {
					homedRows.append(row)
				}
			}
		}
		// What only the pass's layout decides of a row the table homes (`MockHomes.init(table:prelaid:)`).
		for row in homedRows {
			guard let prelaid else { count("pass: the module has no pass of rows"); continue }
			guard let skeleton = prelaid.skeletons[row] else { count("pass: no skeleton"); continue }
			let prelaidClass = prelaid.classes[skeleton.passClass]
			if prelaidClass.isSendableOfItself {
				count("pass: its class is Sendable of itself"); continue
			}
			guard prelaid.texts[RowTextKey(row: row, isSendable: false, parameters: prelaidClass.parameters)] != nil else { count("pass: no text"); continue }
			guard let homes, let home = homes.homeByRow[row] else { count("homes: a home of the module cannot be spelled, so none is"); continue }
			// A world calls a home only where its `mock()` spells the home's attributes (`MockHomes.may(callFromAttributes:_:)`).
			let worldsOfOtherAttributes = sharing.worlds.filter { world in
				guard let level = world.level else { return false }
				return !MockHomes.may(callFromAttributes: level.instantiable.mockAttributes, home)
			}.count
			count(worldsOfOtherAttributes == 0 ? "homed" : "homed, but a mock of the module spells other attributes")
		}
		let laidOut = sharing.isLaidOut.count(where: { $0 })
		lines.append("mock-home-counts: worlds \(sharing.worlds.count), taking rows \(laidOut), rows \(decisions.count), attribute spellings \(Set(sharing.worlds.compactMap { $0.level?.instantiable.mockAttributes }).count)")
		for (cause, number) in counts.sorted(by: { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }) {
			lines.append("mock-home-counts:   \(number)\t\(cause)")
		}
		FileHandle.standardError.write(Data((lines.joined(separator: "\n") + "\n").utf8))
	}

	/// Each of the module's mock worlds by why the pre-pass builds it whole (`MockWorldSharingReport.BuiltWholeReason`), or
	/// that it is clean, read once the worlds are lowered.
	static func printBuiltWholeReasonsIfAsked(sharing: MockWorldsSharing?) {
		guard isAsked, let sharing else { return }
		var counts = [String: Int]()
		for index in sharing.worlds.indices {
			let reason = sharing.reasonWorldIsBuiltWhole(ofWorld: index)
			let outcome = if let reason {
				"built whole: \(reason.rawValue)"
			} else if sharing.isLaidOut[index] {
				"clean, takes rows"
			} else {
				"clean, one call of its own type's home"
			}
			counts[outcome, default: 0] += 1
		}
		var lines = ["mock-home-counts: worlds \(sharing.worlds.count) by built-whole reason"]
		for (outcome, number) in counts.sorted(by: { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }) {
			lines.append("mock-home-counts:   \(number)\t\(outcome)")
		}
		// Of the worlds that reach a shared variant that is no row: each cause by the worlds that meet it first, by the
		// worlds that meet it at all, and by the distinct shared variants that hold it.
		var firstCauses = [String: Int]()
		var worldsMeeting = [String: Int]()
		var variantsByCause = [String: Set<Int32>]()
		for index in sharing.worlds.indices {
			let causes = sharing.noRowCauses(ofWorld: index)
			guard let first = causes.first else { continue }
			firstCauses[first.cause, default: 0] += 1
			for cause in Set(causes.map(\.cause)) {
				worldsMeeting[cause, default: 0] += 1
			}
			for case let (variant?, cause) in causes {
				variantsByCause[cause, default: []].insert(variant)
			}
		}
		if !firstCauses.isEmpty {
			lines.append("mock-home-counts: worlds reaching a shared variant that is no row, by the cause each meets first")
			for (cause, number) in firstCauses.sorted(by: { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }) {
				lines.append("mock-home-counts:   \(number)\t\(cause)")
			}
			lines.append("mock-home-counts: the same worlds by every cause each meets: worlds, distinct shared variants")
			for (cause, number) in worldsMeeting.sorted(by: { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }) {
				lines.append("mock-home-counts:   \(number)\t\(variantsByCause[cause]?.count ?? 0)\t\(cause)")
			}
		}
		FileHandle.standardError.write(Data((lines.joined(separator: "\n") + "\n").utf8))
	}

	/// The same module's mock roots: those that keep their trees, which call no home, those laid out from rows, and those
	/// that call one; and its homes, and those declared because a mock or a home calls them.
	static func printCallsIfAsked(rootsKeepingTrees: Int, rootsLaidOut: Int, rootsCallingHomes: Int, homes: Int, homesDeclared: Int) {
		guard ProcessInfo.processInfo.environment["SAFEDI_MOCK_HOME_COUNTS"] != nil else { return }
		lock.lock()
		let references = referenceCounts.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
		lock.unlock()
		FileHandle.standardError.write(Data("mock-home-counts: laid out worlds and their references to homed rows\n".utf8))
		for (outcome, number) in references {
			FileHandle.standardError.write(Data("mock-home-counts:   \(number)\t\(outcome)\n".utf8))
		}
		FileHandle.standardError.write(Data("mock-home-counts: mock roots keeping trees \(rootsKeepingTrees), laid out without \(rootsLaidOut), calling a home \(rootsCallingHomes); homes \(homes), declared \(homesDeclared)\n".utf8))
	}
}
