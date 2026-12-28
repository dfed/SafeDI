import Foundation
import Testing
@testable import SafeDIToolTestSupport

actor Old412ModulesBox {
	@TaskLocal static var current: Old412ModulesBox?
	var modules: [ModuleFixture]?
	func set(_ modules: [ModuleFixture]) {
		self.modules = modules
	}
}

/// Notes which modules a test ran.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
func executeSafeDIToolMultiModuleTest(modules: [ModuleFixture], integration: MultiModuleIntegration, compileVerification: MultiModuleCompileVerification = .recordingIssues, filesToDelete: inout [URL], sourceLocation: SourceLocation = #_sourceLocation) async throws -> MultiModuleTestOutput {
	await Old412ModulesBox.current?.set(modules)
	do {
		let name = "\(Test.current?.name.prefix(150) ?? "x")".replacingOccurrences(of: "(", with: "").replacingOccurrences(of: ")", with: "")
		let folder = URL(fileURLWithPath: "/root/rm/dump/\(name)/\(UInt.random(in: 0...999_999))")
		for (index, module) in modules.enumerated() {
			let moduleFolder = folder.appendingPathComponent("\(index)_\(module.name)")
			try FileManager.default.createDirectory(at: moduleFolder, withIntermediateDirectories: true)
			for (file, text) in module.swiftFileContent.enumerated() {
				try Data(text.utf8).write(to: moduleFolder.appendingPathComponent("f\(file).swift"))
			}
			for (file, text) in module.swiftFileContentByFilePath {
				try Data(text.utf8).write(to: moduleFolder.appendingPathComponent(file.replacingOccurrences(of: "/", with: "_")))
			}
			try Data(module.dependencies.joined(separator: ",").utf8).write(to: moduleFolder.appendingPathComponent("deps"))
		}
	}
	return try await SafeDIToolTestSupport.executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, compileVerification: Old412ModulesBox.current == nil ? compileVerification : .recordingIssues, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
}

/// As the shared one, but where the app is accepted, its values are compared with those of the same modules without a
/// library type.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
func assertThrowsMultiModuleError(
	inModule expectedModuleName: String,
	diagnostics expectedDiagnostics: (_ fixtures: [String: FixturePaths]) -> String,
	sourceLocation: SourceLocation = #_sourceLocation,
	block: () async throws -> some Sendable,
) async {
	let box = Old412ModulesBox()
	let test = "\(Test.current?.name ?? "?") \(Test.Case.current.map { "\($0)" }?.hashValue ?? 0)"
	do {
		let output = try await Old412ModulesBox.$current.withValue(box) { try await block() }
		Issue.record("Did not throw error!", sourceLocation: sourceLocation)
		guard let modules = await box.modules, let multiModuleOutput = output as? MultiModuleTestOutput else {
			print("VALUE \(test): NOT COMPARED, no modules")
			return
		}
		var filesToDelete = [URL]()
		defer { filesToDelete.forEach { try? FileManager.default.removeItem(at: $0) } }
		var inlineModules = modules.map { ModuleFixture(name: $0.name, packageName: $0.packageName, swiftFileContent: inlineFixture($0.swiftFileContent), swiftFileContentByFilePath: $0.swiftFileContentByFilePath.mapValues { inlineFixture([$0])[0] }, dependencies: $0.dependencies) }
		let text = modules.flatMap { $0.swiftFileContent + $0.swiftFileContentByFilePath.values }.joined(separator: "\n")
		var roots = text.matches(of: /isRoot: true[^\n]*\)\n[^\n]*?(?:class|struct|actor) (\w+)/).map { String($0.1) }
		inlineModules = inlineModules.map { ModuleFixture(name: $0.name, packageName: $0.packageName, swiftFileContent: $0.swiftFileContent.map { $0.replacingOccurrences(of: "generateDependencyTree: true, fulfilling", with: "fulfilling") }, swiftFileContentByFilePath: $0.swiftFileContentByFilePath, dependencies: $0.dependencies) }
		if roots.isEmpty, let app = modules.last {
			roots = app.swiftFileContentByFilePath.values.flatMap { $0.matches(of: /generateDependencyTree: true\)\n[^\n]*?(?:class|struct|actor) (\w+)/).map { String($0.1) } }
			inlineModules[inlineModules.count - 1] = app
		}
		print("VALUE \(test): accepted, roots \(roots)")
		do {
			let inlineOutput = try await SafeDIToolTestSupport.executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			let comparison = try await DifferentialValueOracle.compare(
				feature: DifferentialValuePath(output: multiModuleOutput, modules: modules),
				knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
				probes: roots.map { DifferentialValueProbe("\($0)()") },
				limits: DifferentialValueLimits(probeTimeLimitInSeconds: 120, traversalsPerProbe: 50_000, traversalContextLength: 3, countsInstancesNotMet: true),
				filesToDelete: &filesToDelete,
			)
			guard let comparison else { print("VALUE \(test): NOT COMPARED, nil"); return }
			let described = comparison.featureDescription
			print("VALUE \(test): \(comparison.differences.isEmpty ? "EQUAL" : "DIFFERS") lines \(described.split(separator: "\n").count), not traversed \(described.components(separatedBy: "not traversed").count - 1)")
			for difference in comparison.differences.prefix(4) {
				print("VALUE \(test):    \(difference)")
			}
			if !comparison.differences.isEmpty {
				Issue.record("VALUES DIFFER", sourceLocation: sourceLocation)
			}
		} catch {
			print("VALUE \(test): COMPARISON FAILED \(String("\(error)".prefix(1_500)))")
		}
	} catch let error as SafeDIToolMultiModuleTestError {
		if error.moduleName == expectedModuleName {
			#expect(expectedDiagnostics(error.fixtures) == "\(error.underlyingError)", sourceLocation: sourceLocation)
		} else {
			Issue.record("Threw in module \(error.moduleName), not \(expectedModuleName): \(error.underlyingError)", sourceLocation: sourceLocation)
		}
	} catch {
		Issue.record("Incorrect error type thrown! \(error)", sourceLocation: sourceLocation)
	}
}
