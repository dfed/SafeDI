import Foundation
import GeneratedCodeReader

/// read-generated-code TOOL APPS.jsonl OUT.jsonl [JOBS]
///
/// APPS holds a line per app and order: {"id", "order", "text"}, with the modules of a text divided by `// module: Name package: shop`.
/// With KEEP=FILE in the environment, each app is also written there with its generated code, to be read again without TOOL.
/// TOOL is the SafeDITool to judge; it writes each app's code, and the reader follows that code without compiling it.
struct App: Codable {
	var id: String
	var order: String?
	var text: String
	/// Code that was generated before, by module. TOOL isn't run then.
	var made: [String: String]?
	/// With MOCKS=overrides: what other versions wrote for the same text, and the mocks to compare, where not all.
	var others: [String: [String: String]]?
	var only: [String]?
}

struct Row: Codable {
	var id: String, order: String, verdict: String
	/// The SHA-256 of the app's text.
	var sha256 = ""
	var reason = ""
	var counts: [String: Int] = [:]
	var first: [String: String] = [:]
	var all: [String] = []
	var closed: [String] = []
	var states = 0, deepest = 0, steps = 0
	var unreached: [String] = [], uncompared: [String] = [], passedOver: [String] = [], unused: [String] = []
	var findings: [Reading.Finding] = []
	/// How often a builder from outside, or a value that a builder was opened with, couldn't be compared.
	var foreign = 0, unforwarded = 0
	/// Whether the app was read to its end. Only then does the verdict say anything.
	var read = false
	/// Forms of the generated code that aren't in FORMS, with an example each: no really run app has shown them.
	var newForms: [String: String] = [:]
	/// "state repeated" where every loop was followed until nothing new could come, or "stopped at N".
	var end = ""
	var generateSeconds = 0.0, readSeconds = 0.0
	var overrides: [OverrideRow]?

	mutating func fill(_ reading: Reading) {
		verdict = reading.verdict.rawValue
		reason = reading.reason
		counts = reading.counts
		first = reading.first
		all = reading.all.sorted()
		findings = reading.findings
		foreign = reading.counts["foreign"] ?? 0
		unforwarded = reading.counts["unforwarded"] ?? 0
		read = [.right, .wrong, .window, .crash].contains(reading.verdict)
		closed = reading.closed.sorted()
		states = reading.states
		end = reading.isWhole ? "state repeated" : "stopped at \(reading.states)"
		deepest = reading.deepest
		steps = reading.steps
		unreached = reading.unreached
		unused = reading.unused
		uncompared = reading.uncompared.sorted()
		passedOver = reading.passedOver.sorted()
	}
}

struct Section { var name: String, package: String, text: String }

func sections(_ text: String) -> [Section] {
	var found: [Section] = []
	for line in text.components(separatedBy: "\n") {
		if line.hasPrefix("// module: ") {
			let words = line.split(separator: " ").map(String.init)
			let package = words.firstIndex(of: "package:").flatMap { words.indices.contains($0 + 1) ? words[$0 + 1] : nil }
			found.append(Section(name: words[2], package: package ?? "shop", text: ""))
		} else if line.hasPrefix("// main") || line.hasPrefix("// PROBE") {
			break
		} else {
			if found.isEmpty {
				found.append(Section(name: "App", package: "shop", text: ""))
			}
			found[found.count - 1].text += line + "\n"
		}
	}
	// A text may open with a comment before its first module.
	if found.count > 1, found[0].name == "App", !found[0].text.contains("@Instantiable"), !found[0].text.contains("import") {
		found.removeFirst()
	}
	let names = Set(found.map(\.name))
	let hasImports = found.contains { section in section.text.components(separatedBy: "\n").contains { line in line.contains("import ") && names.contains(String(line.split(separator: " ").last ?? "")) } }
	for index in found.indices {
		if found.count > 1, !hasImports {
			found[index].text = found[..<index].map { "import \($0.name)\n" }.joined() + found[index].text
		}
		if !found[index].text.contains("import SafeDI") {
			found[index].text = "import SafeDI\n" + found[index].text
		}
	}
	return found
}

func names(after marker: String, in text: String) -> [String] {
	text.components(separatedBy: "\n").filter { $0.hasPrefix(marker) }.map { $0.dropFirst(marker.count).trimmingCharacters(in: .whitespaces) }
}

/// Foundation's Process wakes up late when many threads wait for one.
func run(_ tool: String, _ arguments: [String], said path: String) throws -> Int32 {
	var actions = posix_spawn_file_actions_t()
	posix_spawn_file_actions_init(&actions)
	defer { posix_spawn_file_actions_destroy(&actions) }
	posix_spawn_file_actions_addopen(&actions, 1, path, O_WRONLY | O_CREAT | O_TRUNC, 0o644)
	posix_spawn_file_actions_adddup2(&actions, 1, 2)
	var words: [UnsafeMutablePointer<CChar>?] = ([tool] + arguments).map { strdup($0) } + [nil]
	defer { for word in words {
		free(word)
	} }
	var child: pid_t = 0
	guard posix_spawn(&child, tool, &actions, nil, &words, environ) == 0 else { throw Refused(text: "\(tool) doesn't start") }
	var status: Int32 = 0
	while waitpid(child, &status, 0) == -1, errno == EINTR {}
	return status
}

struct Refused: Error { let text: String }

func generate(_ tool: String, _ sections: [Section], in folder: String) throws -> [String: String] {
	var made: [String: String] = [:], earlier: [String] = []
	for section in sections {
		let stem = folder + "/" + section.name
		try section.text.write(toFile: stem + ".swift", atomically: false, encoding: .utf8)
		try (stem + ".swift").write(toFile: stem + ".csv", atomically: false, encoding: .utf8)
		let sees = names(after: "// sees: ", in: section.text).map { "\(folder)/\($0).safedi" }
		let beneath = names(after: "// beneath: ", in: section.text).map { "\(folder)/\($0).safedi" }
		var arguments = ["generate", stem + ".csv", "--combined-output", stem + ".generated.swift", "--module-info-output", stem + ".safedi", "--module-name", section.name, "--package-name", section.package]
		if !earlier.isEmpty {
			try (sees.isEmpty ? earlier : sees).joined(separator: ",").write(toFile: stem + ".dependencies", atomically: false, encoding: .utf8)
			arguments += ["--dependent-module-info-file-path", stem + ".dependencies"]
		}
		if !beneath.isEmpty {
			try beneath.joined(separator: ",").write(toFile: stem + ".beneath", atomically: false, encoding: .utf8)
			arguments += ["--transitive-module-info-file-path", stem + ".beneath"]
		}
		if section.text.contains("#if DEBUG") {
			arguments += ["--active-compilation-conditions", "DEBUG"]
		}
		let status = try run(tool, arguments, said: stem + ".errors")
		if status != 0 {
			let said = (try? String(contentsOfFile: stem + ".errors", encoding: .utf8)) ?? ""
			throw Refused(text: section.name + ": " + said.prefix(400))
		}
		earlier.append(stem + ".safedi")
		made[section.name] = try String(contentsOfFile: stem + ".generated.swift", encoding: .utf8)
	}
	return made
}

func judge(_ app: App, tool: String, scratch: String) -> [Row] {
	var row = Row(id: app.id, order: app.order ?? "written", verdict: "NOT-READ")
	row.sha256 = sha256(app.text)
	let folder = scratch + "/" + UUID().uuidString
	defer { try? FileManager.default.removeItem(atPath: folder) }
	do {
		let sections = sections(app.text)
		let start = Date()
		let made: [String: String]
		if let known = app.made {
			made = known
		} else {
			try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
			made = try generate(tool, sections, in: folder)
		}
		let middle = Date()
		if app.made == nil {
			work.keep(App(id: app.id, order: app.order, text: app.text, made: made))
		}
		row.generateSeconds = middle.timeIntervalSince(start)
		let sources = sections.map { ModuleSource(name: $0.name, written: $0.text, generated: made[$0.name] ?? "") }, conditions: Set<String> = app.text.contains("#if DEBUG") ? ["DEBUG"] : []
		if knownForms != nil || learned != nil {
			let forms = forms(sources)
			learned?.add(forms)
			if let knownForms {
				row.newForms = forms.filter { !knownForms.contains($0.key) }
			}
		}
		if comparesOverrides {
			let versions = [("ours", sources)] + (app.others ?? [:]).sorted { $0.key < $1.key }.map { name, code in (name, sections.map { ModuleSource(name: $0.name, written: $0.text, generated: code[$0.name] ?? "") }) }
			row.overrides = compareOverrides(versions.map { (name: $0.0, modules: $0.1) }, only: app.only.map(Set.init), conditions: conditions, stateLimit: stateLimit)
			row.verdict = "COMPARED"
			row.readSeconds = Date().timeIntervalSince(middle)
			return [row]
		}
		if readsMocks {
			return readMocks(sources, conditions: conditions, following: followed, stateLimit: stateLimit).map { name, reading in
				var one = row
				one.id += "#" + name
				one.fill(reading)
				return one
			}
		}
		let reading = read(sources, conditions: conditions, stateLimit: stateLimit)
		row.readSeconds = Date().timeIntervalSince(middle)
		row.fill(reading)
	} catch let error as Refused {
		row.verdict = "REFUSED"
		row.reason = error.text
	} catch {
		row.reason = "\(error)"
	}
	return [row]
}

final class Work: @unchecked Sendable {
	private let lock = NSLock()
	private let input: UnsafeMutablePointer<FILE>, output: FileHandle
	init(_ input: UnsafeMutablePointer<FILE>, _ output: FileHandle) {
		(self.input, self.output) = (input, output)
	}

	/// One app at a time: a file of them can be larger than the memory.
	func take() -> App? {
		while true {
			lock.lock()
			var line: UnsafeMutablePointer<CChar>?, capacity = 0
			let count = getline(&line, &capacity, input)
			lock.unlock()
			defer { free(line) }
			guard count > 0, let line else { return nil }
			let data = Data(bytes: line, count: count)
			guard data.contains(where: { $0 > 32 }) else { continue }
			do { return try JSONDecoder().decode(App.self, from: data) } catch {
				FileHandle.standardError.write(Data("a line isn't an app: \(error)\n".utf8))
				exit(2)
			}
		}
	}

	private let kept = ProcessInfo.processInfo.environment["KEEP"].flatMap { path -> FileHandle? in
		FileManager.default.createFile(atPath: path, contents: nil)
		return FileHandle(forWritingAtPath: path)
	}

	func keep(_ app: App) {
		guard let kept, let data = try? JSONEncoder().encode(app) else { return }
		lock.lock()
		defer { lock.unlock() }
		kept.write(data + Data("\n".utf8))
	}

	func finish(_ row: Row) {
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
		guard let data = try? encoder.encode(row) else { return }
		lock.lock()
		defer { lock.unlock() }
		output.write(data + Data("\n".utf8))
	}
}

let arguments = CommandLine.arguments
guard arguments.count >= 4 else {
	print("read-generated-code TOOL APPS.jsonl OUT.jsonl [JOBS]")
	exit(2)
}

guard let input = fopen(arguments[2], "r") else {
	print("can't read \(arguments[2])")
	exit(2)
}

FileManager.default.createFile(atPath: arguments[3], contents: nil)
guard let output = FileHandle(forWritingAtPath: arguments[3]) else { exit(2) }
let scratch = NSTemporaryDirectory() + "/read-generated-code-\(ProcessInfo.processInfo.processIdentifier)"
let work = Work(input, output)
let tool = arguments[1]
/// With MOCKS=1 the mocks are read instead of the app, a row for each: "id#Module.Type.mock".
/// With MOCKS=passed a row is one mock with one of its optional parameters given: "id#Module.Type.mock(leaf)".
let followed = ProcessInfo.processInfo.environment["MOCKS"].flatMap(FollowedParameters.init) ?? .none
let comparesOverrides = ProcessInfo.processInfo.environment["MOCKS"] == "overrides"
let readsMocks = ProcessInfo.processInfo.environment["MOCKS"] != nil
/// A mock that reaches the limit reads CUT, which is no verdict. Mocks of large loops take minutes to 20,000 states and end no sooner.
let stateLimit = ProcessInfo.processInfo.environment["STATES"].flatMap(Int.init) ?? (readsMocks ? 3_000 : 20_000)
/// FORMS=FILE holds a form a line, and LEARN=FILE is where to write those of the apps read now.
let knownForms = ProcessInfo.processInfo.environment["FORMS"].flatMap { try? String(contentsOfFile: $0, encoding: .utf8) }.map { Set($0.components(separatedBy: "\n")) }
final class Learned: @unchecked Sendable {
	private let lock = NSLock()
	private var counts: [String: Int] = [:]
	func add(_ forms: [String: String]) {
		lock.lock()
		defer { lock.unlock() }
		for form in forms.keys {
			counts[form, default: 0] += 1
		}
	}

	func write(_ path: String) throws {
		try counts.keys.sorted().joined(separator: "\n").write(toFile: path, atomically: true, encoding: .utf8)
	}
}

let learned = ProcessInfo.processInfo.environment["LEARN"].map { _ in Learned() }
let group = DispatchGroup()
for _ in 0..<(arguments.count > 4 ? Int(arguments[4]) ?? 1 : ProcessInfo.processInfo.activeProcessorCount) {
	group.enter()
	// Following calls goes deep: an ordinary thread's stack is too small for it.
	let thread = Thread {
		while let app = work.take() {
			for row in judge(app, tool: tool, scratch: scratch) {
				work.finish(row)
			}
		}
		group.leave()
	}
	thread.stackSize = 1 << 30
	thread.start()
}

group.wait()
if let path = ProcessInfo.processInfo.environment["LEARN"] {
	try learned?.write(path)
}

try? FileManager.default.removeItem(atPath: scratch)
