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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// The arguments that `generate` reads without ArgumentParser (`Generate.init(spelledPlainly:)`).
struct SafeDIToolGenerateArgumentsTests {
	// MARK: Read as ArgumentParser reads them

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func init_readsEveryOption_whenAllAreGiven() throws {
		let arguments = [
			"generate",
			"sources.csv",
			"--include",
			"first",
			"second",
			"--additional-imported-modules",
			"first",
			"second",
			"--module-info-output",
			"some/moduleInfoOutput",
			"--dependent-module-info-file-path",
			"some/dependentModuleInfoFilePath",
			"--transitive-module-info-file-path",
			"some/transitiveModuleInfoFilePath",
			"--unused-inputs-list-output",
			"some/unusedInputsListOutput",
			"--module-types-output",
			"some/moduleTypesOutput",
			"--module-types-beside-module-info",
			"--module-projection-output",
			"some/moduleProjectionOutput",
			"--module-projections-beside-module-info",
			"--swift-manifest",
			"some/swiftManifest",
			"--output-directory",
			"some/outputDirectory",
			"--mock-scoped-files",
			"first",
			"second",
			"--project-root",
			"some/projectRoot",
			"--active-compilation-conditions",
			"first",
			"second",
			"--build-setting-active-compilation-conditions=[A B]",
			"--build-setting-other-swift-flags=[A B]",
			"--combined-output",
			"some/combinedOutput",
			"--split-combined-output-mocks",
			"--dot-file-output",
			"some/dotFileOutput",
			"--module-name",
			"some/moduleName",
			"--package-name",
			"some/packageName",
			"--module-info-positions-in-own-file",
			"--warnings-may-be-replayed-from-cache",
			"--module-info-views-refer-to-modules",
			"--compiler-receives-input-paths-unchanged",
		]
		let values = try #require(Generate(spelledPlainly: arguments)).optionValuesDigested
		let valuesOfNone = try Generate.parse([]).optionValuesDigested

		#expect(values.map(\.value) == (try Generate.parse(Array(arguments.dropFirst())).optionValuesDigested.map(\.value)))
		// An option that this list lacks has the value it has where it isn't given.
		#expect(zip(values, valuesOfNone).filter { $0.value == $1.value }.map(\.0.label) == [])
	}

	@Test(arguments: [
		["generate"],
		["generate", "sources.csv"],
		["sources.csv"],
		["directory/sources.csv", "--combined-output", "Out.swift", "--compiler-receives-input-paths-unchanged"],
		["generate", "--module-name", "Lamps", "sources.csv", "--package-name", "shop"],
		["generate", "sources.csv", "--active-compilation-conditions", "DEBUG", "BETA", "--module-name", "Lamps"],
		["generate", "--include", "Sources", "Generated", "sources.csv"],
		["generate", "sources.csv", "--build-setting-other-swift-flags=[-D BETA=1 --flag]"],
		["generate", "sources.csv", "--module-name=Lamps"],
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func init_readsWhatArgumentParserReads_whenArgumentsAreSpelledPlainly(arguments: [String]) throws {
		let parsed = try #require(try SafeDITool.parseAsRoot(arguments) as? Generate)

		#expect(Generate(spelledPlainly: arguments)?.optionValuesDigested.map(\.value) == parsed.optionValuesDigested.map(\.value))
	}

	// MARK: Run by the executable

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func runGenerate_writesTheFile_whenArgumentsAreSpelledPlainly() async throws {
		let sources = TestTemporaryDirectory.uniquePath(prefix: "Arguments", pathExtension: "csv")
		let output = TestTemporaryDirectory.uniquePath(prefix: "Arguments", pathExtension: "swift")
		defer {
			try? FileManager.default.removeItem(at: sources)
			try? FileManager.default.removeItem(at: output)
		}
		try "".write(to: sources, atomically: true, encoding: .utf8)

		#expect(try await SafeDIToolCommandLine.runGenerate(spelledPlainly: ["generate", sources.path, "--combined-output", output.path]))
		#expect(FileManager.default.fileExists(atPath: output.path))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func runGenerate_writesNothing_whenArgumentsAreLeftToArgumentParser() async throws {
		let output = TestTemporaryDirectory.uniquePath(prefix: "Arguments", pathExtension: "swift")

		#expect(try await !SafeDIToolCommandLine.runGenerate(spelledPlainly: ["generate", "--combined-output", output.path, "--help"]))
		#expect(!FileManager.default.fileExists(atPath: output.path))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func runGenerate_throws_whenTheListOfSourcesIsMissing() async throws {
		let sources = TestTemporaryDirectory.uniquePath(prefix: "Arguments", pathExtension: "csv")

		await #expect(throws: (any Error).self) {
			try await SafeDIToolCommandLine.runGenerate(spelledPlainly: ["generate", sources.path])
		}
	}

	// MARK: Left to ArgumentParser

	@Test(arguments: [
		[],
		["--help"],
		["--version"],
		["scan"],
		["query", "--help"],
		["sources.txt"],
		["generate", "--help"],
		["generate", "-h"],
		["generate", "--"],
		["generate", "--module-nam", "Lamps"],
		["generate", "sources.csv", "others.csv"],
		["generate", ""],
		["generate", "--module-name"],
		["generate", "--module-name", ""],
		["generate", "--module-name="],
		["generate", "--module-name", "--package-name", "shop"],
		["generate", "--module-name", "Lamps", "--module-name", "Shades"],
		["generate", "--include"],
		["generate", "--include", "--module-name", "Lamps"],
		["generate", "--include", "Sources", ""],
		["generate", "--include=Sources"],
		["generate", "-sources.csv"],
		["-sources.csv"],
		["generate", "--module-name", "-Lamps"],
		["generate", "--module-name=-Lamps"],
		["generate", "--include", "Sources", "-Generated"],
		["generate", "--unknown=value"],
		["generate", "--include", "Sources", "--include", "Generated"],
		["generate", "--split-combined-output-mocks=true"],
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func init_returnsNil_whenArgumentsAreSpelledAnotherWay(arguments: [String]) {
		#expect(Generate(spelledPlainly: arguments)?.optionValuesDigested.map(\.value) == nil)
	}

	@Test(arguments: argumentPieces)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func init_readsOnlyWhatArgumentParserReadsAlike_whenPiecesOfArgumentsAreCombined(first: String) throws {
		let combinations = [[first]] + Self.argumentPieces.flatMap { second in
			[[first, second]] + Self.argumentPieces.map { [first, second, $0] }
		}
		for combination in combinations {
			for arguments in [combination, ["generate"] + combination] {
				if let readPlainly = Generate(spelledPlainly: arguments) {
					let parsed = try #require(try SafeDITool.parseAsRoot(arguments) as? Generate, "\(arguments)")
					#expect(readPlainly.optionValuesDigested.map(\.value) == parsed.optionValuesDigested.map(\.value), "\(arguments)")
				}
			}
		}
	}

	private static let argumentPieces = [
		"sources.csv",
		"generate",
		"scan",
		"Lamps",
		"",
		"-",
		"--",
		"-Lamps",
		"--help",
		"--module-name",
		"--module-name=Lamps=1",
		"--include",
		"--split-combined-output-mocks",
		"--unknown",
	]
}
