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

/// The messages of the warnings `generatedFiles` draw beside the fixture `swiftFileContent` in the Swift 5 language mode, in
/// the compiler's order, without the diagnostic group that ends each, which compilers spell apart. `nil` where compile
/// verification is off. For code that Swift 6 refuses and that SafeDI leaves to the compiler to report; a fixture or generated
/// code that does not compile in Swift 5 either records an `Issue`.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
func warningsGeneratedCodeDrawsInSwift5(
	besideFixture swiftFileContent: [String],
	generatedFiles: [String: String],
	filesToDelete: inout [URL],
	sourceLocation: SourceLocation = #_sourceLocation,
) async throws -> [String]? {
	let directory = TestTemporaryDirectory.uniquePath()
	try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
	filesToDelete.append(directory)
	let sources = try ModuleCompileSources(
		moduleName: standaloneVerificationModuleName,
		packageName: nil,
		dependencyModuleNames: [],
		inputSwiftFiles: createSwiftFixtureFiles(from: swiftFileContent, in: directory),
		generatedFiles: generatedFiles,
		activeCompilationConditions: [],
		mockConditionalCompilation: nil,
		compilerSettings: VerificationCompilerSettings(swiftLanguageMode: "5"),
	)
	guard let outcome = try await verifyModulesCompile([sources], recordsIssues: false, filesToDelete: &filesToDelete, sourceLocation: sourceLocation) else { return nil }
	return messagesOfGeneratedCodeWarnings(in: outcome, sourceLocation: sourceLocation)
}

/// The messages of the warnings the generated code of every module of `outcome` draws, spelled as
/// `warningsGeneratedCodeDrawsInSwift5` spells them. A module that does not compile records an `Issue`. For a test of
/// several modules, whose fixtures name the language mode (`ModuleFixture.compilerSettings`) and whose run returns the
/// outcome (`MultiModuleCompileVerification.returningOutcomeOnly`).
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
func messagesOfGeneratedCodeWarnings(in outcome: MultiModuleCompileOutcome, sourceLocation: SourceLocation = #_sourceLocation) -> [String] {
	#expect(outcome.failure == nil, "\(outcome.failure.map { "\($0)" } ?? "")", sourceLocation: sourceLocation)
	return outcome.modules.flatMap(\.generatedCodeWarnings).map { warning in
		let message = warning.split(separator: "warning: ", maxSplits: 1).last.map(String.init) ?? warning
		return message.range(of: " [#", options: .backwards).map { String(message[..<$0.lowerBound]) } ?? message
	}
}
