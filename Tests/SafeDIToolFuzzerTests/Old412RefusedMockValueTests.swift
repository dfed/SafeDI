import Foundation
import Testing
@testable import SafeDIToolTestSupport

/// Mocks that bc7985a623 refused and this tree builds, against the published 2.4.6's code for the same app.
struct Old412RefusedMockValueTests {
	private static let probes: [(folder: String, probe: String)] = [
		("ref1R", "R.mock(engineBuilder: { Engine(route: \"e\") })"),
		("ref2Root", "Root.mock(engineBuilder: { Engine(route: \"e\") }, otherBuilder: { Other() })"),
		("ref3Root0", "Root0.mock()"),
		("ref3Root1", "Root1.mock()"),
		("ref4Root", "Root.mock(engine: Engine())"),
		("ref5Root", "Root.mock()"),
		("ref6Root", "Root.mock()"),
		("ref7Node", "Node.mock()"),
		("ref8Panel", "Panel.mock()"),
		("ref9Root", "Root.mock()"),
		("ref10Root", "Root.mock()"),
		("ref11Root", "Root.mock(holeFill_AnyHoleSendableBuilder: { AnyHole(HoleMarker(\"h\")) })"),
		("ref12Menu", "Menu.mock(engineSendableBuilder: { Engine() }, player_SendableSendableBuilder: { \"player\" })"),
	]

	private static func path(_ folder: String) throws -> DifferentialValuePath {
		let directory = URL(fileURLWithPath: folder)
		let files = try FileManager.default.contentsOfDirectory(atPath: folder)
		var modules = [(order: Int, module: DifferentialValueModule)]()
		for file in files where file.hasSuffix(".gen.swift") {
			let name = String(file.dropLast(".gen.swift".count))
			var fixtureFiles = [String: String]()
			for source in files where source.hasPrefix("\(name)_") && source.hasSuffix(".swift") {
				fixtureFiles[source] = try String(contentsOf: directory.appendingPathComponent(source), encoding: .utf8).replacingOccurrences(of: "import SafeDI\n", with: "")
			}
			let dependencies = try String(contentsOf: directory.appendingPathComponent("\(name).deps"), encoding: .utf8).split(separator: ",").map { String($0.split(separator: "/").last!.dropLast(".safedi".count)) }
			modules.append((dependencies.count, DifferentialValueModule(name: name, packageName: "Shop", dependencyModuleNames: dependencies, fixtureFiles: fixtureFiles, generatedFiles: ["Generated.swift": try String(contentsOf: directory.appendingPathComponent(file), encoding: .utf8)])))
		}
		return DifferentialValuePath(modules: modules.sorted { $0.order < $1.order }.map(\.module))
	}

	private struct Job: Codable {
		let test: String
		let n: Int
		let dir: String
		let tip: String?
		let rel: String?
		let t412: String?
		let probes: [String]
	}

	/// Every app of a removed test that is red only over text, as this tree writes it, against 2.4.6 and bc7985a623.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func textApps_equalOlderCode() async throws {
		let environment = ProcessInfo.processInfo.environment
		let shard = try #require(Int(environment["JOB_SHARD"] ?? "0")), count = try #require(Int(environment["JOB_COUNT"] ?? "1"))
		let jobs = try JSONDecoder().decode([Job].self, from: Data(contentsOf: URL(fileURLWithPath: "/root/rm/jobs.json")))
		for (index, job) in jobs.enumerated() where index % count == shard && job.tip == nil {
			for (older, refusal) in [("rel", job.rel), ("t412", job.t412)] {
				let name = "\(job.test.prefix(90))#\(job.n) \(older)"
				if refusal != nil {
					print("TEXT \(name) REFUSED"); continue
				}
				for probe in job.probes {
					var filesToDelete = [URL]()
					defer { filesToDelete.forEach { try? FileManager.default.removeItem(at: $0) } }
					do {
						let comparison = try await DifferentialValueOracle.compare(
							feature: Self.path("\(job.dir)/tip"),
							knownRight: Self.path("\(job.dir)/\(older)"),
							probes: [DifferentialValueProbe(probe)],
							limits: DifferentialValueLimits(probeTimeLimitInSeconds: 40, traversalsPerProbe: 20_000, traversalContextLength: 3, countsInstancesNotMet: true),
							filesToDelete: &filesToDelete,
						)
						guard let comparison else { continue }
						print("TEXT \(name) \(probe.prefix(40)) \(comparison.differences.isEmpty ? "EQUAL" : "DIFFERS") lines \(comparison.featureDescription.split(separator: "\n").count) \(comparison.differences.prefix(2).map { $0.description.replacingOccurrences(of: "\n", with: " ") })")
					} catch {
						print("TEXT \(name) \(probe.prefix(40)) FAILED \("\(error)".split(separator: "\n").filter { $0.contains("does not") || $0.contains("do not") || $0.contains("error:") }.prefix(3).map { $0.split(separator: "/").last.map(String.init) ?? "" }.joined(separator: " | ").prefix(400))")
					}
				}
			}
		}
	}

	private struct FinishedApp: Codable {
		let test: String
		let n: Int
		let root: String
		let mock: String
		let app: String
		let err: String?
	}

	/// The mocks whose values differ from an older version's, each against the finished app of the same types in one module.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func textMocks_equalFinishedApp() async throws {
		let apps = try JSONDecoder().decode([FinishedApp].self, from: Data(contentsOf: URL(fileURLWithPath: "/root/rm/fin.json")))
		for app in apps where app.err == nil {
			for version in ["tip", "rel", "t412"] {
				var filesToDelete = [URL]()
				defer { filesToDelete.forEach { try? FileManager.default.removeItem(at: $0) } }
				let name = "\(app.test.prefix(90))#\(app.n) \(app.root) \(version)"
				do {
					var finished = try Self.path(app.app).modules
					var mock = try Self.path("\(app.mock)/\(version)").modules
					finished[finished.count - 1].generatedFiles["Probe.swift"] = "public func made() -> \(app.root) { \(app.root)() }"
					mock[mock.count - 1].generatedFiles["Probe.swift"] = "public func made() -> \(app.root) { \(app.root)\(app.test.hasPrefix("mock_") ? ".mock" : "")() }"
					let comparison = try await DifferentialValueOracle.compare(
						feature: DifferentialValuePath(modules: mock),
						knownRight: DifferentialValuePath(modules: finished),
						probes: [DifferentialValueProbe("made()")],
						limits: DifferentialValueLimits(probeTimeLimitInSeconds: 40, traversalsPerProbe: 20_000, traversalContextLength: 3, countsInstancesNotMet: true),
						filesToDelete: &filesToDelete,
					)
					guard let comparison else { continue }
					print("FINISHED \(name) \(comparison.differences.isEmpty ? "EQUAL" : "DIFFERS") lines \(comparison.featureDescription.split(separator: "\n").count) \(comparison.differences.prefix(2).map { $0.description.replacingOccurrences(of: "\n", with: " ") })")
				} catch {
					print("FINISHED \(name) FAILED \("\(error)".split(separator: "\n").filter { $0.contains("does not") || $0.contains("do not") || $0.contains("error:") }.prefix(3).joined(separator: " | ").prefix(400))")
				}
			}
		}
	}

	@Test(arguments: ["Root0", "Root1"], ["tool-tip6", "tool-2466"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func refusedMock_equalsFinishedApp(root: String, tool: String) async throws {
		var filesToDelete = [URL]()
		defer { filesToDelete.forEach { try? FileManager.default.removeItem(at: $0) } }
		do {
			let appPath = try Self.path("/root/rm/cmpv/fin3\(root)/tool-tip6")
			let mockPath = try Self.path("/root/rm/cmpv/ref3\(root)/\(tool)")
			var app = appPath.modules
			var mock = mockPath.modules
			app[app.count - 1].generatedFiles["Probe.swift"] = "public func made() -> \(root) { \(root)() }"
			mock[mock.count - 1].generatedFiles["Probe.swift"] = "public func made() -> \(root) { \(root).mock() }"
			let comparison = try await DifferentialValueOracle.compare(
				feature: DifferentialValuePath(modules: mock),
				knownRight: DifferentialValuePath(modules: app),
				probes: [DifferentialValueProbe("made()")],
				limits: DifferentialValueLimits(probeTimeLimitInSeconds: 60, traversalsPerProbe: 50_000, traversalContextLength: 3, countsInstancesNotMet: true),
				filesToDelete: &filesToDelete,
			)
			guard let comparison else { return }
			print("APP \(root) \(tool) \(comparison.differences.isEmpty ? "EQUAL" : "DIFFERS") lines \(comparison.featureDescription.split(separator: "\n").count) \(comparison.differences.prefix(2).map(\.description))")
		} catch {
			print("APP \(root) \(tool) FAILED \("\(error)".prefix(1_200))")
		}
	}

	@Test(arguments: 0..<13)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func refusedMock_equalsRelease(index: Int) async throws {
		let (folder, probe) = Self.probes[index]
		var filesToDelete = [URL]()
		defer { filesToDelete.forEach { try? FileManager.default.removeItem(at: $0) } }
		do {
			let comparison = try await DifferentialValueOracle.compare(
				feature: Self.path("/root/rm/cmpv/\(folder)/tool-tip6"),
				knownRight: Self.path("/root/rm/cmpv/\(folder)/tool-2466"),
				probes: [DifferentialValueProbe(probe)],
				limits: DifferentialValueLimits(probeTimeLimitInSeconds: 60, traversalsPerProbe: 50_000, traversalContextLength: 3, countsInstancesNotMet: true),
				filesToDelete: &filesToDelete,
			)
			guard let comparison else { return }
			print("MOCK \(folder) \(comparison.differences.isEmpty ? "EQUAL" : "DIFFERS") lines \(comparison.featureDescription.split(separator: "\n").count) not traversed \(comparison.featureDescription.components(separatedBy: "not traversed").count - 1) \(comparison.differences.prefix(4).map(\.description))")
		} catch {
			print("MOCK \(folder) FAILED \("\(error)".prefix(1_200))")
		}
	}
}
