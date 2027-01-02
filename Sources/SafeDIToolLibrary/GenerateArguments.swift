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

@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
extension Generate {
	/// The command as `arguments`, the tool's arguments after its own path, spell it; `nil` where they are anything but what a
	/// build tool writes: the name `generate`, or in its place the path of a CSV file, then each option at most once, by its
	/// whole name, with a value that is not empty and begins with no hyphen, or with values where it takes several. What this
	/// returns is what ArgumentParser parses the same arguments into. ArgumentParser reads everything else, and words every
	/// error and all help.
	///
	/// ArgumentParser describes every command and option it knows through reflection before it reads an argument, whose first
	/// uses of each type cost about an eighth of the run of a small module, and a build runs `generate` once for every module.
	public init?(spelledPlainly arguments: [String]) {
		self.init()
		// An option that was never parsed traps when it is read, so each gets the value it has where it isn't given.
		swiftSourcesFilePath = nil
		include = []
		additionalImportedModules = []
		moduleInfoOutput = nil
		dependentModuleInfoFilePath = nil
		transitiveModuleInfoFilePath = nil
		unusedInputsListOutput = nil
		moduleTypesOutput = nil
		moduleTypesBesideModuleInfo = false
		moduleProjectionOutput = nil
		moduleProjectionsBesideModuleInfo = false
		swiftManifest = nil
		outputDirectory = nil
		mockScopedFiles = []
		projectRoot = nil
		activeCompilationConditions = []
		buildSettingActiveCompilationConditions = nil
		buildSettingOtherSwiftFlags = nil
		combinedOutput = nil
		splitCombinedOutputMocks = false
		dotFileOutput = nil
		moduleName = nil
		packageName = nil
		moduleInfoPositionsInOwnFile = false
		warningsMayBeReplayedFromCache = false
		moduleInfoViewsReferToModules = false
		compilerReceivesInputPathsUnchanged = false
		guard let first = arguments.first, first == "generate" || Self.isPlainValue(first) && first.hasSuffix(".csv") else { return nil }
		var remaining = arguments.dropFirst(first == "generate" ? 1 : 0)
		var namesRead = Set<String>()
		var isSpelledPlainly = true
		while isSpelledPlainly, let argument = remaining.popFirst() {
			guard argument.utf8.first == Self.hyphen else {
				isSpelledPlainly = swiftSourcesFilePath == nil && !argument.isEmpty
				swiftSourcesFilePath = argument
				continue
			}
			let equalsSign = argument.firstIndex(of: "=")
			let name = String(argument[..<(equalsSign ?? argument.endIndex)])
			let valueAfterEqualsSign = equalsSign.map { String(argument[argument.index(after: $0)...]) }
			func readFlag() -> Bool {
				isSpelledPlainly = valueAfterEqualsSign == nil
				return true
			}
			func readValue() -> String? {
				let value = valueAfterEqualsSign ?? remaining.popFirst()
				isSpelledPlainly = value.map(Self.isPlainValue) == true
				return value
			}
			func readValues() -> [String] {
				let values = remaining.prefix { $0.utf8.first != Self.hyphen }
				remaining = remaining.dropFirst(values.count)
				isSpelledPlainly = valueAfterEqualsSign == nil && !values.isEmpty && !values.contains("")
				return Array(values)
			}
			switch name {
			case "--include":
				include = readValues()
			case "--additional-imported-modules":
				additionalImportedModules = readValues()
			case "--module-info-output":
				moduleInfoOutput = readValue()
			case "--dependent-module-info-file-path":
				dependentModuleInfoFilePath = readValue()
			case "--transitive-module-info-file-path":
				transitiveModuleInfoFilePath = readValue()
			case "--unused-inputs-list-output":
				unusedInputsListOutput = readValue()
			case "--module-types-output":
				moduleTypesOutput = readValue()
			case "--module-types-beside-module-info":
				moduleTypesBesideModuleInfo = readFlag()
			case "--module-projection-output":
				moduleProjectionOutput = readValue()
			case "--module-projections-beside-module-info":
				moduleProjectionsBesideModuleInfo = readFlag()
			case "--swift-manifest":
				swiftManifest = readValue()
			case "--output-directory":
				outputDirectory = readValue()
			case "--mock-scoped-files":
				mockScopedFiles = readValues()
			case "--project-root":
				projectRoot = readValue()
			case "--active-compilation-conditions":
				activeCompilationConditions = readValues()
			case "--build-setting-active-compilation-conditions":
				buildSettingActiveCompilationConditions = readValue()
			case "--build-setting-other-swift-flags":
				buildSettingOtherSwiftFlags = readValue()
			case "--combined-output":
				combinedOutput = readValue()
			case "--split-combined-output-mocks":
				splitCombinedOutputMocks = readFlag()
			case "--dot-file-output":
				dotFileOutput = readValue()
			case "--module-name":
				moduleName = readValue()
			case "--package-name":
				packageName = readValue()
			case "--module-info-positions-in-own-file":
				moduleInfoPositionsInOwnFile = readFlag()
			case "--warnings-may-be-replayed-from-cache":
				warningsMayBeReplayedFromCache = readFlag()
			case "--module-info-views-refer-to-modules":
				moduleInfoViewsReferToModules = readFlag()
			case "--compiler-receives-input-paths-unchanged":
				compilerReceivesInputPathsUnchanged = readFlag()
			default:
				return nil
			}
			guard namesRead.insert(name).inserted else { return nil }
		}
		guard isSpelledPlainly else { return nil }
	}

	private static let hyphen = UInt8(ascii: "-")

	private static func isPlainValue(_ value: String) -> Bool {
		!value.isEmpty && value.utf8.first != hyphen
	}
}
