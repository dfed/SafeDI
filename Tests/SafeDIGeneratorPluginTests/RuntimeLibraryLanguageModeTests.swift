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

/// Without complete concurrency checking, Swift keeps quiet in a Swift 5 module about a value of a type from another
/// module that is not `Sendable`, when that module was itself compiled in Swift 5. SafeDI's library compiled in Swift 5
/// would so hide a builder or a lazy value that generated code captures in a `@Sendable` closure. Package.swift
/// compiles the library in Swift 6, and Sources/SafeDI/BUILD.bazel has to ask for the same mode, because rules_swift
/// passes none by itself.
struct RuntimeLibraryLanguageModeTests {
	@Test
	func runtimeLibrary_compilesInSwift6_inPackageManifestAndBazel() throws {
		#expect(try Self.packageManifestLanguageMode() == ".v6")
		#expect(try Self.bazelLanguageMode() == "6")
	}

	// MARK: Private

	/// The argument of `.swiftLanguageMode` in the `.target(name: "SafeDI", …)` of Package.swift, or `nil` without one.
	private static func packageManifestLanguageMode() throws -> String? {
		let finder = LanguageModeFinder(viewMode: .sourceAccurate)
		try finder.walk(Parser.parse(source: text(of: "Package.swift")))
		return finder.languageMode
	}

	/// What follows `-swift-version` in the `copts` of the `SafeDI` library in Sources/SafeDI/BUILD.bazel, or `nil` when
	/// nothing does.
	private static func bazelLanguageMode() throws -> String? {
		let library = try text(of: "Sources/SafeDI/BUILD.bazel")
			.split(separator: "\n")
			.filter { !$0.drop(while: \.isWhitespace).hasPrefix("#") }
			.joined(separator: "\n")
		// A rule ends at the first line that starts with its closing parenthesis.
		guard let rule = library.firstMatch(of: #/(?m)^swift_library\(\s*name = "SafeDI",(?:\n[^\n)][^\n]*)*/#),
		      let options = rule.output.firstMatch(of: #/copts = \[[^\]]*"-swift-version",\s*"([^"]+)"/#)
		else {
			return nil
		}
		return String(options.output.1)
	}

	private static func text(of path: String) throws -> String {
		try String(contentsOf: RepositorySwiftFile.repositoryRoot.appendingPathComponent(path), encoding: .utf8)
	}
}

/// Finds the language mode of the `.target(name: "SafeDI", …)` target in a package manifest.
private final class LanguageModeFinder: SyntaxVisitor {
	private(set) var languageMode: String?
	private var isInLibraryTarget = false

	override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
		switch node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text {
		case "target" where Self.isNamedSafeDI(node):
			isInLibraryTarget = true
		case "swiftLanguageMode" where isInLibraryTarget:
			languageMode = node.arguments.first?.expression.trimmedDescription
		default:
			break
		}
		return .visitChildren
	}

	override func visitPost(_ node: FunctionCallExprSyntax) {
		if node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "target", Self.isNamedSafeDI(node) {
			isInLibraryTarget = false
		}
	}

	private static func isNamedSafeDI(_ node: FunctionCallExprSyntax) -> Bool {
		node.arguments.contains { argument in
			argument.label?.text == "name"
				&& argument.expression.as(StringLiteralExprSyntax.self)?.representedLiteralValue == "SafeDI"
		}
	}
}
