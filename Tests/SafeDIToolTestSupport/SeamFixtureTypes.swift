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

/// The source of a public `@Instantiable` type named `name` for a seam test's fixture, with `declarations` and an
/// initializer taking each, conforming to `Instantiable` and to the `conformances` that follow it: a struct, or a
/// final class where a value type would contain itself.
func seamFixtureType(
	named name: String,
	isSeam: Bool = false,
	isRoot: Bool = false,
	isFinalClass: Bool = false,
	declarations: [String],
	conformances: String = "",
) -> String {
	let properties = declarations.map { declaration -> (label: String, type: String) in
		let property = declaration[declaration.range(of: " let ")!.upperBound...]
		return (String(property.prefix { $0 != ":" }), property.drop { $0 != ":" }.dropFirst().trimmingCharacters(in: .whitespaces))
	}
	let parameters = properties.map { "\($0.label): \(GraphFuzzerSpelling.isFunctionType($0.type) ? "@escaping " : "")\($0.type)" }.joined(separator: ", ")
	let body = properties.isEmpty ? "public init() {}" : "public init(\(parameters)) {\n" + properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n") + "\n    }\n\n" + declarations.map { "    \($0)" }.joined(separator: "\n")
	return """
	@Instantiable\(isSeam ? "(generateDependencyTree: true)" : isRoot ? "(isRoot: true)" : "")
	public \(isFinalClass ? "final class" : "struct") \(name): Instantiable\(conformances) {
	    \(body)
	}
	"""
}

/// The configuration file of a module whose seams code a person writes calls, which sets
/// `generatePlainDependencyTreeInitializers: true`, for a fixture's `swiftFileContentByFilePath`.
let plainDependencyTreeInitializersConfiguration = ["SafeDIConfiguration.swift": "#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)\n"]

/// `files` with no type declared as a seam, so every tree is built inline.
func inlineFixture(_ files: [String]) -> [String] {
	files.map { $0.replacingOccurrences(of: "@Instantiable(generateDependencyTree: true)", with: "@Instantiable") }
}

/// Expects the seam build of `files`, `seamOutput`, to construct the values its inline build, `inlineOutput`, constructs
/// for `Root()`. Each file is named after the type it declares first.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
func expectSeamBuildsInlineValues(
	of files: [String],
	seamOutput: TestOutput,
	inlineOutput: TestOutput,
	filesToDelete: inout [URL],
	sourceLocation: SourceLocation = #_sourceLocation,
) async throws {
	func fixtureFiles(_ files: [String]) -> [String: String] {
		var fixtureFiles = [String: String]()
		for (index, file) in files.enumerated() {
			let name = file.split(separator: "\n").compactMap { line -> String? in
				guard let range = ["class ", "struct ", "enum ", "protocol ", "typealias "].lazy.compactMap({ line.range(of: $0) }).first else { return nil }
				return String(line[range.upperBound...].prefix { $0.isLetter || $0.isNumber || $0 == "_" })
			}.first ?? "File\(index)"
			fixtureFiles["\(name).swift"] = file
		}
		return fixtureFiles
	}
	try await expectDifferentialValuesAgree(
		feature: DifferentialValuePath(fixtureFiles: fixtureFiles(files), generatedFiles: seamOutput.dependencyTreeFiles),
		knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles(inlineFixture(files)), generatedFiles: inlineOutput.dependencyTreeFiles),
		probes: [DifferentialValueProbe("Root()")],
		filesToDelete: &filesToDelete,
		sourceLocation: sourceLocation,
	)
}

/// `Hubs`, in package `Shop`, whose `@Instantiable` `Hub` a fixture declares `Hub.Theme` in an extension of
/// (`hubTheme(declarations:)`).
let hubsModule = ModuleFixture(name: "Hubs", packageName: "Shop", swiftFileContent: ["@Instantiable\npublic struct Hub: Instantiable {\n    public init() {}\n}"])

/// `Hub.Theme`, or `Hub.<name>`, a `public` `@Instantiable` final class with `declarations`, in an unspelled extension of
/// `hubsModule`'s `Hub`,
/// in a file that imports `Hubs`. SafeDI bounds a type in an extension of another module's type by that extension, which
/// counts as `internal`, and raises it only by the mentions in its module or in one whose declaration receives it, so a
/// module in another package can name it while SafeDI proves it narrower: what a type in a clause the conditions select
/// could be before SafeDI read such a type's declaration exactly.
func hubTheme(named name: String = "Theme", declarations: [String] = []) -> String {
	let theme = seamFixtureType(named: name, isFinalClass: true, declarations: declarations)
		.split(separator: "\n", omittingEmptySubsequences: false)
		.map { $0.isEmpty ? "" : "    \($0)" }
		.joined(separator: "\n")
	return "import Hubs\n\nextension Hub {\n\(theme)\n}"
}

/// `declaration`, of a type that is not `@Instantiable`, inside `#if canImport(Foundation)`, which SafeDI records from
/// every clause: a platform condition is one only the compiler decides, so the type counts as the narrowest level any
/// clause declares it at, here the one `declaration` spells.
func platformConditionedDeclaration(_ declaration: String) -> String {
	"#if canImport(Foundation)\n\(declaration)\n#endif"
}

/// A library type that nothing else in a fixture builds or reads, for a module that generates one beside its roots.
let unrelatedLibraryType = seamFixtureType(named: "UnrelatedLibrary", isSeam: true, declarations: [])

/// `modules` with `unrelatedLibraryType` among the types of `App`.
func addingLibraryType(to modules: [ModuleFixture]) -> [ModuleFixture] {
	modules.map { module in
		module.name == "App"
			? ModuleFixture(
				name: module.name,
				packageName: module.packageName,
				swiftFileContent: module.swiftFileContent + [unrelatedLibraryType],
				swiftFileContentByFilePath: module.swiftFileContentByFilePath,
				dependencies: module.dependencies,
			)
			: module
	}
}

/// A receive only if available that wraps the `service` above its type under its own label, for a fixture beside
/// `wrappedServiceFixtureTypes`.
let ownLabelRenameDeclaration = #"@Received(fulfilledByDependencyNamed: "service", ofType: AnyService.self, erasedToConcreteExistential: true, onlyIfAvailable: true) let service: AnyService?"#

/// What makes the `service` that `ownLabelRenameDeclaration` reads: `RealService`, `AnyService`, which wraps it, and
/// `OtherService`, a value of another type that a type between the two may declare under the same label.
let wrappedServiceFixtureTypes = [
	"""
	public protocol Service {}

	public final class AnyService: Service {
	    public init(_ service: any Service) {
	        self.service = service
	    }

	    private let service: any Service
	}

	@Instantiable(fulfillingAdditionalTypes: [Service.self])
	public final class RealService: Service, Instantiable {
	    public init() {}
	}
	""",
	seamFixtureType(named: "OtherService", isFinalClass: true, declarations: []),
]

/// Makes the `service` that `ownLabelRenameDeclaration` reads, in a fixture beside `wrappedServiceFixtureTypes`.
let wrappedServiceDeclaration = #"@Instantiated(fulfilledByType: "RealService", erasedToConcreteExistential: true) let service: AnyService"#
