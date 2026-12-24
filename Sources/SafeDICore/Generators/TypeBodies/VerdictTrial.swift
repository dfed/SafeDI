// Distributed under the MIT License
//
// TRIAL, never to be merged: runs `VerdictFromLookups` beside today's checks and logs both.

import Foundation

/// TRIAL: the app of a batch that runs now.
public enum VerdictTrialTag {
	nonisolated(unsafe) public static var current: String?
}

struct VerdictTrial {
	/// SAFEDI_VERDICT_LOG=FILE logs one JSON line per module without library types; SAFEDI_VERDICT_ALONE=1 leaves today's
	/// checks out.
	static let logPath = ProcessInfo.processInfo.environment["SAFEDI_VERDICT_LOG"]
	static let isAlone = ProcessInfo.processInfo.environment["SAFEDI_VERDICT_ALONE"] != nil
	/// SAFEDI_VERDICT_LABEL_ORDER=1 names chains in the order of labels instead of the order of the properties.
	static let namesChainsInLabelOrder = ProcessInfo.processInfo.environment["SAFEDI_VERDICT_LABEL_ORDER"] != nil
	static var isOn: Bool {
		logPath != nil || isAlone
	}

	init(roots: [Scope], frozenScopeMap: FrozenScopeMap, declaredTypeNames: DeclaredTypeNames, module: String?) throws {
		self.module = VerdictTrialTag.current ?? module ?? ""
		let start = ContinuousClock.now
		let (table, records) = frozenScopeMap.freezing(seamRoots: roots)
		var facts = TypeFactsModuleSet()
		let declarations = facts.declarations(of: records.map { ConstructionScope(table: table, record: $0) }, forMockGeneration: false)
		bodies = try TypeBodies(of: declarations, boundByRoots: [], declaredTypeNames: declaredTypeNames, instantiables: [:])
		let made = ContinuousClock.now
		verdict = VerdictFromLookups(of: bodies)
		bodiesTime = made - start
		newTime = ContinuousClock.now - made
	}

	let module: String
	let bodies: TypeBodies
	let verdict: VerdictFromLookups
	let bodiesTime: Duration
	let newTime: Duration
	var walkTime = Duration.zero
	var oldTime = Duration.zero

	struct Refused: Error, CustomStringConvertible {
		let description: String
	}

	func throwIfRefused() throws {
		if !verdict.findings.isEmpty {
			throw Refused(description: "error: VERDICT " + verdict.described().joined(separator: "; "))
		}
	}

	private struct Line: Encodable {
		let module: String
		let old: String
		let oldTexts: [String]
		let new: [String]
		let newTexts: [String]
		let types: Int
		let work: Int
		let bodies: Double
		let verdict: Double
		let walk: Double
		let all: Double
	}

	static func text(of error: DependencyTreeGenerator.DependencyTreeGeneratorError) -> [String] {
		error.sourceDiagnostics.map { diagnostic in
			"\(diagnostic.location.map(\.short) ?? "-") \(diagnostic.severity) \(diagnostic.message)" + diagnostic.fixIts.map { " FIXIT \($0.replacement)" }.joined()
		}
	}

	func log(_ error: DependencyTreeGenerator.DependencyTreeGeneratorError?) {
		guard let path = Self.logPath else { return }
		func milliseconds(_ duration: Duration) -> Double {
			Double(duration.components.seconds) * 1_000 + Double(duration.components.attoseconds) / 1e15
		}
		let line = Line(
			module: module,
			old: error.map { Mirror(reflecting: $0).children.first?.label ?? "?" } ?? "accepted",
			oldTexts: error.map(Self.text(of:)) ?? [],
			new: verdict.described(),
			newTexts: verdict.texts(),
			types: bodies.bodies.count,
			work: verdict.work,
			bodies: milliseconds(bodiesTime),
			verdict: milliseconds(newTime),
			walk: milliseconds(walkTime),
			all: milliseconds(oldTime),
		)
		guard var data = try? JSONEncoder().encode(line) else { return }
		data.append(10)
		if !FileManager.default.fileExists(atPath: path) {
			FileManager.default.createFile(atPath: path, contents: nil)
		}
		if let handle = FileHandle(forWritingAtPath: path) {
			handle.seekToEndOfFile()
			handle.write(data)
			handle.closeFile()
		}
	}
}

extension Dependency.DeclarationLocation {
	/// TRIAL: the file's name, line and column.
	var short: String {
		"\(filePath.split(separator: "/").last ?? ""):\(position?.line ?? 0):\(position?.column ?? 0)"
	}
}
