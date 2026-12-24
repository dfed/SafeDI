import Foundation

/// TRIAL, never to be merged: today's checks of mocks go on after an error, which is kept, so that the bodies of the mocks
/// are made for a refused module too, and `VerdictFromLookups` judges them beside.
enum MockVerdictTrial {
	static let path = ProcessInfo.processInfo.environment["SAFEDI_MOCK_VERDICT_LOG"]
	static let isOn = path != nil
	/// Writes the mocks although today's checks refuse them.
	static let goesOn = ProcessInfo.processInfo.environment["SAFEDI_MOCK_VERDICT_GOES_ON"] != nil
	nonisolated(unsafe) static var errors = [(check: String, error: any Error)]()
	nonisolated(unsafe) static var module: String?

	static var keptErrors: [(check: String, error: any Error)] {
		module == VerdictTrialTag.current ? errors : []
	}

	/// Throws `error` again, or keeps it where the trial is on.
	static func keep(_ error: any Error, of check: String) throws {
		guard isOn else { throw error }
		if module != VerdictTrialTag.current {
			errors = []; module = VerdictTrialTag.current
		}
		errors.append((check, error))
	}

	private struct Line: Encodable {
		let module: String
		/// The check, the kind of error and its text.
		let old: [[String]]
		let hasBodies: Bool
		let new: [String]
		let types: Int
		let work: Int
	}

	static func log(bodies: TypeBodies?) {
		guard let path else { return }
		if module != VerdictTrialTag.current {
			errors = []
		}
		let verdict = bodies.map { VerdictFromLookups(of: $0) }
		let old = errors.map { entry -> [String] in
			guard let error = entry.error as? DependencyTreeGenerator.DependencyTreeGeneratorError else { return [entry.check, "?", "\(entry.error)"] }
			return [entry.check, Mirror(reflecting: error).children.first?.label ?? "?"] + VerdictTrial.text(of: error)
		}
		errors = []
		let line = Line(module: VerdictTrialTag.current ?? "", old: old, hasBodies: bodies != nil, new: verdict?.described() ?? [], types: bodies?.bodies.count ?? 0, work: verdict?.work ?? 0)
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
