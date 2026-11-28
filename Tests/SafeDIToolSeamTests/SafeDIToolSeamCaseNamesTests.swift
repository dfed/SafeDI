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

/// The names of a seam's places by case (`SeamSignature.Places.CaseNames`): every place of one case – one owner type, one
/// property, one family – takes the names its case settles once, which equal the names its own site gives it.
struct SafeDIToolSeamCaseNamesTests: ~Copyable {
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func shapedBuilders_namesEveryPlaceOfOneCaseAsItsSiteDoes_whenTwentyOneRowsBuildTheSamePlace() async throws {
		let rowLabels = (1...21).map { "row\($0)" }
		let comparisons = try await caseNamesComparisons(of: [
			"public protocol Gadget {}",
			seamFixtureType(named: "Host", isSeam: true, declarations: rowLabels.map { "@Instantiated let \($0): Row" }),
			seamFixtureType(named: "Row", declarations: ["@Instantiated let title: Title", "@Instantiated let gadget: any Gadget"]),
			seamFixtureType(named: "Title", declarations: []),
		])

		// Twenty-one paths, one case: `Row`'s `gadget` in the plain family.
		#expect(Set(comparisons.map { $0.sitePath.map(\.label).joined(separator: ".") }) == Set(rowLabels.map { "\($0).gadget" }))
		#expect(comparisons.count == 21)
		#expect(Set(comparisons.map { Self.rendered($0.namedByCase) }) == [
			"label gadgetBuilder internal __safeDI_gadgetBuilder isSendable false wrapper - in SafeDICarrierScope_Gadget.Row_Scope.gadget values gadget_Values [title]",
		])
		#expect(comparisons.map { Self.rendered($0.namedByCase) } == comparisons.map { Self.rendered($0.namedBySite) })
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func shapedBuilders_namesEachCaseNestedByTypeAsItsSitesDo_whenCasesOfBothFamiliesShareAHoleType() async throws {
		let comparisons = try await caseNamesComparisons(of: [
			"public protocol Gadget {}",
			seamFixtureType(named: "Host", isSeam: true, declarations: ["@Instantiated let gadget: any Gadget", "@Instantiated let screen: Screen", "@Instantiated let panel: Panel"]),
			seamFixtureType(named: "Screen", declarations: ["@Instantiated let title: Title", "@Instantiated let gadget: any Gadget", "@Instantiated let panel: Panel"]),
			"public protocol Note {}",
			seamFixtureType(named: "Panel", declarations: ["@Instantiated let gadget: any Gadget", "@Instantiated let cardBuilder: SendableInstantiator<Card>", "@Instantiated let noteBuilder: LazilyInstantiated<any Note>"]),
			seamFixtureType(named: "Card", declarations: ["@Instantiated let gadget: any Gadget"]),
			seamFixtureType(named: "Title", declarations: []),
		])

		// Four cases of one hole type: `Host`'s, `Screen`'s and `Panel`'s own `gadget`, and `Card`'s, built in `cardBuilder`'s
		// `@Sendable` function, whose case is in `Card`'s plain enum on the `@Sendable` builder's route; and `Panel`'s
		// `noteBuilder`, of another hole type, which a wrapper function builds, named apart from the builder of its label. Every case of `Panel` and `Card` is reached on two paths, and
		// named once.
		var renderedByPath = [String: String]()
		for comparison in comparisons {
			renderedByPath[comparison.sitePath.map(\.label).joined(separator: ".")] = Self.rendered(comparison.namedByCase)
		}
		#expect(renderedByPath == [
			"gadget": "label gadgetBuilder internal __safeDI_gadgetBuilder isSendable false wrapper - in SafeDICarrierScope_Gadget.gadget values gadget_Values []",
			"screen.gadget": "label gadgetBuilder internal __safeDI_gadgetBuilder isSendable false wrapper - in SafeDICarrierScope_Gadget.Screen_Scope.gadget values gadget_Values [title]",
			"panel.gadget": "label gadgetBuilder internal __safeDI_gadgetBuilder isSendable false wrapper - in SafeDICarrierScope_Gadget.Panel_Scope.gadget values gadget_Values []",
			"screen.panel.gadget": "label gadgetBuilder internal __safeDI_gadgetBuilder isSendable false wrapper - in SafeDICarrierScope_Gadget.Panel_Scope.gadget values gadget_Values []",
			"panel.cardBuilder.gadget": "label gadgetSendableBuilder internal __safeDI_gadgetSendableBuilder isSendable true wrapper - in SafeDICarrierScope_Gadget.Card_Scope.gadget values gadget_Values [] sendable",
			"screen.panel.cardBuilder.gadget": "label gadgetSendableBuilder internal __safeDI_gadgetSendableBuilder isSendable true wrapper - in SafeDICarrierScope_Gadget.Card_Scope.gadget values gadget_Values [] sendable",
			"panel.noteBuilder": "label noteBuilder internal __safeDI_noteBuilder isSendable false wrapper __safeDI_noteBuilder_ in SafeDICarrierScope_Note.Panel_Scope.noteBuilder values noteBuilder_Values [gadget, cardBuilder]",
			"screen.panel.noteBuilder": "label noteBuilder internal __safeDI_noteBuilder isSendable false wrapper __safeDI_noteBuilder_ in SafeDICarrierScope_Note.Panel_Scope.noteBuilder values noteBuilder_Values [gadget, cardBuilder]",
		])
		#expect(comparisons.map { Self.rendered($0.namedByCase) } == comparisons.map { Self.rendered($0.namedBySite) })
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Every comparison of a place named by its case with the same place named by its site, of the seam's last computation
	/// of its places, in site order.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func caseNamesComparisons(of files: [String]) async throws -> [SeamCaseNamesComparison] {
		let (stream, continuation) = AsyncStream.makeStream(of: SeamPlaceLevels.self)
		_ = try await SeamPlaceLevels.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(
				swiftFileContent: files,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				moduleMembershipArguments: ["--module-name", "Feature"],
			)
		}
		continuation.finish()
		var lastPlaceLevels: SeamPlaceLevels?
		for await placeLevels in stream {
			lastPlaceLevels = placeLevels
		}
		return lastPlaceLevels?.caseNamesComparisons ?? []
	}

	/// What `hole` is named: its builder's names, its wrapper function, and the case of the scope enums that holds it.
	private static func rendered(_ hole: SeamSignature.Hole) -> String {
		let enumPlace = hole.enumPlace.map { enumPlace in
			"\(enumPlace.rootEnumTypeName.map { "\($0)." } ?? "")\(enumPlace.enumTypeName).\(enumPlace.caseName) values \(enumPlace.valuesTypeName ?? "-") [\(enumPlace.values.map(\.property.label).joined(separator: ", "))]\(enumPlace.isBuiltBySendableBuilder ? " sendable" : "")"
		} ?? "none"
		return "label \(hole.builderLabel) internal \(hole.internalName) isSendable \(hole.isSendable) wrapper \(hole.wrapperFunctionName ?? "-") in \(enumPlace)"
	}
}
