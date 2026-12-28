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
import SafeDICore
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// Types that receive one label only if available in different forms, such as the value and its lazy wrapper: each form is
/// answered on its own, so a reader gets the value its own form asks for, or `nil` where nothing above declares that form.
struct Old412SafeDIToolNodeRecordsTwoFormsTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(arguments: Old412LoopsReadingLabelsInTwoForms.growing)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsFormWorkWithWhatEachFunctionReads_whenLoopsRootsCallersOrLabelsDouble(growth: Old412LoopsReadingLabelsInTwoForms.Growth) async throws {
		// A merge of two calls of a function asks for the forms of the function's own reads, and each variant's forms answered
		// are indexed once, however many parameters its function takes: types that read the same labels in other loops, or
		// beneath other roots, cost it nothing.
		var workByStep = [GenerationWork.Step: [Int]]()
		for loops in growth.loops {
			let work = try await Self.countingWork(in: loops, filesToDelete: &filesToDelete)
			for step in Old412LoopsReadingLabelsInTwoForms.countedSteps {
				workByStep[step, default: []].append(work[step, default: 0])
			}
		}
		#expect(workByStep == growth.expectedWork)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private static func countingWork(in loops: Old412LoopsReadingLabelsInTwoForms, filesToDelete: inout [URL]) async throws -> [GenerationWork.Step: Int] {
		let workTotals = GenerationWorkTotals()
		_ = try await GenerationWork.$observer.withValue(workTotals.observer) {
			try await executeSafeDIToolTest(
				swiftFileContent: [loops.swiftFileContent, unrelatedLibraryType],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				skipCompileVerification: true,
			)
		}
		return workTotals.recorded.reduce(into: [:]) { $0[$1.step, default: 0] += $1.elementCount }
	}
}

/// A module whose loops of `A` and `B` read labels in two forms, the value and its lazy wrapper, and rename them too. Each
/// of `rootCount` roots holds `groupCount` loops of its own, every one with types of its own under the same labels, and
/// `callerCount` outer types beneath it that build the loop's types and declare the `labelCount` labels: every other one
/// the value, and the ones between a builder of it, which no read asks for, so that the calls of one function see
/// declarations that differ. `B` receives the lazy wrapper of `core`, which each outer type declares as the value that
/// `Reader` requires.
struct Old412LoopsReadingLabelsInTwoForms {
	/// One count of `Old412LoopsReadingLabelsInTwoForms` doubled, and the work at each size.
	struct Growth: CustomTestStringConvertible, Sendable {
		let testDescription: String
		let loops: [Old412LoopsReadingLabelsInTwoForms]
		let expectedWork: [GenerationWork.Step: [Int]]
	}

	static let countedSteps: [GenerationWork.Step] = [.readingFormsWhereCallsMerge, .comparingReadableForms, .indexingFormsAnswered, .matchingReceivesWithParameters]

	static let growing = [
		Growth(testDescription: "loops, each with its own type of the label", loops: [1, 2, 4, 8].map { Old412LoopsReadingLabelsInTwoForms(groupCount: $0) }, expectedWork: [.readingFormsWhereCallsMerge: [37, 74, 148, 296], .comparingReadableForms: [20, 40, 80, 160], .indexingFormsAnswered: [44, 88, 176, 352], .matchingReceivesWithParameters: [11, 22, 44, 88]]),
		Growth(testDescription: "roots, each with its own type of the label", loops: [1, 2, 4, 8].map { Old412LoopsReadingLabelsInTwoForms(rootCount: $0) }, expectedWork: [.readingFormsWhereCallsMerge: [37, 74, 148, 296], .comparingReadableForms: [20, 40, 80, 160], .indexingFormsAnswered: [44, 88, 176, 352], .matchingReceivesWithParameters: [11, 22, 44, 88]]),
		Growth(testDescription: "callers", loops: [2, 4, 8, 16].map { Old412LoopsReadingLabelsInTwoForms(callerCount: $0, labelCount: 4) }, expectedWork: [.readingFormsWhereCallsMerge: [100, 152, 256, 464], .comparingReadableForms: [80, 120, 200, 360], .indexingFormsAnswered: [113, 115, 119, 127], .matchingReceivesWithParameters: [26, 26, 26, 26]]),
		Growth(testDescription: "labels", loops: [2, 4, 8, 16].map { Old412LoopsReadingLabelsInTwoForms(callerCount: 4, labelCount: $0) }, expectedWork: [.readingFormsWhereCallsMerge: [88, 152, 280, 536], .comparingReadableForms: [60, 120, 240, 480], .indexingFormsAnswered: [69, 115, 207, 391], .matchingReceivesWithParameters: [16, 26, 46, 86]]),
		Growth(testDescription: "callers and labels", loops: [2, 4, 8, 16].map { Old412LoopsReadingLabelsInTwoForms(callerCount: $0, labelCount: $0) }, expectedWork: [.readingFormsWhereCallsMerge: [58, 152, 472, 1_640], .comparingReadableForms: [40, 120, 400, 1_440], .indexingFormsAnswered: [67, 115, 211, 403], .matchingReceivesWithParameters: [16, 26, 46, 86]]),
	]

	var rootCount = 1
	var groupCount = 1
	var callerCount = 2
	var labelCount = 1

	var swiftFileContent: String {
		(0..<rootCount).map { root in
			let groups = (0..<groupCount).map { "\(root)x\($0)" }
			return Self.type("Root\(root)", macro: "@Instantiable(isRoot: true)", dependencies: groups.flatMap { group in
				(0..<callerCount).map { Dependency(macro: "@Instantiated", label: "outer\(group)x\($0)", type: "Outer\(group)x\($0)") }
			}) + groups.map(declarations(ofGroup:)).joined()
		}.joined()
	}

	private struct Dependency {
		let macro: String
		let label: String
		let type: String
	}

	private func declarations(ofGroup group: String) -> String {
		var types = [
			Self.type("Core\(group)", dependencies: []),
			Self.type("Reader\(group)", dependencies: [Dependency(macro: "@Received", label: "core", type: "Core\(group)")]),
		]
		var values = [Dependency]()
		var builders = [Dependency]()
		var renamers = [Dependency]()
		var receivedValues = [Dependency]()
		var receivedLazyWrappers = [Dependency]()
		for index in 0..<labelCount {
			let label = "leaf\(index)"
			let type = "Leaf\(group)x\(index)"
			let renamer = "Renamer\(group)x\(index)"
			types.append(Self.type(type, dependencies: []))
			types.append(Self.type(renamer, dependencies: [Dependency(macro: "@Received(fulfilledByDependencyNamed: \"\(label)\", ofType: \(type).self, onlyIfAvailable: true)", label: "renamed", type: "\(type)?")]))
			values.append(Dependency(macro: "@Instantiated", label: label, type: type))
			builders.append(Dependency(macro: "@Instantiated", label: label, type: "Instantiator<\(type)>"))
			renamers.append(Dependency(macro: "@Instantiated", label: "renamer\(index)", type: renamer))
			receivedValues.append(Dependency(macro: "@Received(onlyIfAvailable: true)", label: label, type: "\(type)?"))
			receivedLazyWrappers.append(Dependency(macro: "@Received(onlyIfAvailable: true)", label: label, type: "LazilyInstantiated<\(type)>?"))
		}
		let loopBuilders = [
			Dependency(macro: "@Instantiated", label: "aBuilder", type: "SendableInstantiator<A\(group)>"),
			Dependency(macro: "@Instantiated", label: "bBuilder", type: "SendableInstantiator<B\(group)>"),
		]
		for caller in 0..<callerCount {
			let core = [Dependency(macro: "@Instantiated", label: "core", type: "Core\(group)")]
			types.append(Self.type("Outer\(group)x\(caller)", dependencies: core + (caller.isMultiple(of: 2) ? values : builders) + renamers + loopBuilders))
		}
		types.append(Self.type("A\(group)", dependencies: [Dependency(macro: "@Instantiated", label: "bBuilder", type: "Instantiator<B\(group)>")] + receivedValues + renamers))
		types.append(Self.type("B\(group)", dependencies: [
			Dependency(macro: "@Instantiated", label: "aBuilder", type: "Instantiator<A\(group)>"),
			Dependency(macro: "@Instantiated", label: "reader", type: "Reader\(group)"),
			Dependency(macro: "@Received(onlyIfAvailable: true)", label: "core", type: "LazilyInstantiated<Core\(group)>?"),
		] + receivedLazyWrappers))
		return types.joined()
	}

	private static func type(_ name: String, macro: String = "@Instantiable", dependencies: [Dependency]) -> String {
		"""
		\(macro) public final class \(name): Instantiable, @unchecked Sendable {
		\(dependencies.map { "    \($0.macro) let \($0.label): \($0.type)" }.joined(separator: "\n"))
		    public init(\(dependencies.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) { \(dependencies.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")) }
		}

		"""
	}
}
