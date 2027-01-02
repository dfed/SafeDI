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
import SwiftParser
import SwiftSyntax
import Testing

/// Runs the shell script the Tuist plugin embeds in a target’s script phase, with a stand-in for SafeDITool that does
/// nothing, to check what the script prints about its own inputs. `SafeDI.swift` imports `ProjectDescription`, which only
/// Tuist has, so the script is read from the source of `scriptBody` rather than made by calling it.
struct TuistScriptTests {
	@Test(arguments: ToolInput.allCases)
	func script_printsNoWarning_whenSafeDIToolIsAmongItsInputs(toolInput: ToolInput) throws {
		let workspace = try Workspace()
		defer { workspace.delete() }

		let input = try workspace.path(to: toolInput)
		let result = try workspace.runScript(inputFiles: [workspace.sourceFile, input])

		#expect(result == ScriptResult(terminationStatus: 0, standardError: ""))
	}

	@Test
	func script_warns_whenSafeDIToolIsNotAmongItsInputs() throws {
		let workspace = try Workspace()
		defer { workspace.delete() }

		let result = try workspace.runScript(inputFiles: [workspace.sourceFile])

		#expect(result == ScriptResult(terminationStatus: 0, standardError: workspace.warning))
	}

	@Test
	func script_warns_whenInputNamesSafeDIToolWhereNoFileIs() throws {
		let workspace = try Workspace()
		defer { workspace.delete() }

		// What Tuist lists for a project that is a git repository of its own inside the workspace.
		let missingTool = "\(workspace.projectDirectory)/\(Workspace.toolPath)"
		let result = try workspace.runScript(inputFiles: [workspace.sourceFile, missingTool])

		#expect(result == ScriptResult(terminationStatus: 0, standardError: workspace.warning))
	}

	@Test
	func script_warns_whenItHasNoInputs() throws {
		let workspace = try Workspace()
		defer { workspace.delete() }

		let result = try workspace.runScript(inputFiles: [])

		#expect(result == ScriptResult(terminationStatus: 0, standardError: workspace.warning))
	}

	/// How an input spells the path of the SafeDITool the script runs.
	enum ToolInput: CaseIterable {
		case absolutePath
		case throughParentDirectories
		case throughSymbolicLink
	}

	// MARK: Private

	private struct ScriptResult: Equatable {
		let terminationStatus: Int32
		let standardError: String
	}

	/// A Tuist workspace whose `Tuist/.build` holds the stand-in, with a project in a subdirectory.
	private struct Workspace {
		init() throws {
			directory = TestTemporaryDirectory.uniquePath(prefix: "Tuist workspace ")
			root = directory.appendingPathComponent("Workspace").path
			let toolDirectory = URL(fileURLWithPath: tool).deletingLastPathComponent()
			try FileManager.default.createDirectory(at: toolDirectory, withIntermediateDirectories: true)
			try "#!/bin/sh\nexit 0\n".write(toFile: tool, atomically: true, encoding: .utf8)
			try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tool)
			try "".write(toFile: "\(root)/Tuist/Package.swift", atomically: true, encoding: .utf8)
			try FileManager.default.createDirectory(atPath: "\(projectDirectory)/Feature", withIntermediateDirectories: true)
			try "".write(toFile: sourceFile, atomically: true, encoding: .utf8)
		}

		/// The SafeDITool `tuist install` unpacks for this machine, relative to the directory that holds `Tuist`.
		static let toolPath = "Tuist/.build/artifacts/safedi/SafeDIToolBinary/SafeDITool.artifactbundle/\(toolVariant)/bin/SafeDITool"

		var projectDirectory: String {
			"\(root)/Projects/Feature"
		}

		var sourceFile: String {
			"\(projectDirectory)/Feature/Feature.swift"
		}

		/// All the script prints to standard error when its inputs do not include `tool`.
		var warning: String {
			"warning: SafeDI plugin: this script’s inputs do not include the SafeDITool it runs, \(tool), so Xcode does not generate this target’s code again after an update of SafeDI. Run `tuist generate`. If this warning stays, clean the build folder after each update of SafeDI.\n"
		}

		func path(to toolInput: ToolInput) throws -> String {
			switch toolInput {
			case .absolutePath:
				return tool
			case .throughParentDirectories:
				return "\(projectDirectory)/../../\(Self.toolPath)"
			case .throughSymbolicLink:
				let link = directory.appendingPathComponent("Link").path
				try FileManager.default.createSymbolicLink(atPath: link, withDestinationPath: root)
				return "\(link)/\(Self.toolPath)"
			}
		}

		/// Runs the script as Xcode does for the project’s target, which names each input file in a variable of its own.
		func runScript(inputFiles: [String]) throws -> ScriptResult {
			var environment = TestTemporaryDirectory.environment(
				withTemporaryDirectory: directory,
				from: [
					"PATH": "/usr/bin:/bin",
					"SRCROOT": projectDirectory,
					"DERIVED_FILE_DIR": "\(root)/DerivedSources",
					"BUILT_PRODUCTS_DIR": "\(root)/Products",
					"PRODUCT_MODULE_NAME": "Feature",
					"SCRIPT_INPUT_FILE_COUNT": "\(inputFiles.count)",
				],
			)
			for (index, inputFile) in inputFiles.enumerated() {
				environment["SCRIPT_INPUT_FILE_\(index)"] = inputFile
			}
			let process = Process()
			process.executableURL = URL(fileURLWithPath: "/bin/sh")
			process.arguments = try ["-c", TuistScriptTests.script()]
			process.environment = environment
			process.standardOutput = FileHandle.nullDevice
			let standardError = Pipe()
			process.standardError = standardError
			try process.run()
			let errorText = String(decoding: standardError.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
			process.waitUntilExit()
			return ScriptResult(terminationStatus: process.terminationStatus, standardError: errorText)
		}

		func delete() {
			try? FileManager.default.removeItem(at: directory)
		}

		private let directory: URL
		private let root: String

		private var tool: String {
			"\(root)/\(Self.toolPath)"
		}

		private static var toolVariant: String {
			#if os(macOS)
				let platform = "macos"
			#else
				let platform = "linux"
			#endif
			#if arch(arm64)
				return "SafeDITool-\(platform)-arm64"
			#else
				return "SafeDITool-\(platform)-x86_64"
			#endif
		}
	}

	/// The script `scriptBody(module: "Feature", dependencies: [], isDependedUpon: true)` returns.
	private static func script() throws -> String {
		let pluginFile = "TuistPlugins/SafeDITuist/ProjectDescriptionHelpers/SafeDI.swift"
		let source = try String(
			contentsOf: RepositorySwiftFile.repositoryRoot.appendingPathComponent(pluginFile),
			encoding: .utf8,
		)
		let finder = ScriptBodyFinder(viewMode: .sourceAccurate)
		finder.walk(Parser.parse(source: source))
		var literal = finder.literal ?? ""
		for (interpolation, value) in [
			(#"\(escapedModule)"#, "'Feature'"),
			(#"\(escapedDependencyNames)"#, "''"),
			(#"\(isDependedUpon ? "1" : "0")"#, "1"),
		] {
			literal = literal.replacingOccurrences(of: interpolation, with: value)
		}
		// A literal with an interpolation not replaced above represents no value.
		var parser = Parser(literal)
		guard let script = ExprSyntax.parse(from: &parser).as(StringLiteralExprSyntax.self)?.representedLiteralValue else {
			throw UnreadableScriptError(file: pluginFile)
		}
		return script
	}

	private struct UnreadableScriptError: Error {
		let file: String
	}
}

/// Finds the string literal the function `scriptBody` returns.
private final class ScriptBodyFinder: SyntaxVisitor {
	/// The literal’s source, or `nil` when the file declares no such function that returns one.
	private(set) var literal: String?

	override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
		node.name.text == "scriptBody" ? .visitChildren : .skipChildren
	}

	override func visit(_ node: ReturnStmtSyntax) -> SyntaxVisitorContinueKind {
		literal = node.expression?.as(StringLiteralExprSyntax.self)?.trimmedDescription
		return .skipChildren
	}
}
