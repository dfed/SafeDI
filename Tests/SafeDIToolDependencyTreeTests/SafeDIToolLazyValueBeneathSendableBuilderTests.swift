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
@testable import SafeDIToolTestSupport

/// Reads of a plain `LazilyInstantiated` with a property of a `Sendable` wrapper, such as a `SendableInstantiator`, on the
/// way from the declaration to the reader. Its `@Sendable` function cannot capture the plain wrapper, and SafeDI never makes
/// the value early to spare it the capture: the root is refused, in a loop as outside one, whoever else hands the reader the
/// value itself or builds it with no `Sendable` wrapper on the way, and also where the read is only if available.
/// `SafeDIToolReadsFromAboveValueTests` builds each app again with either of the ways out, and apps with no `Sendable` wrapper
/// on the way.
struct SafeDIToolLazyValueBeneathSendableBuilderTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(arguments: LazyValueBeneathSendableBuilder.all, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsError_whenSendableFunctionWouldCaptureThePlainWrapperItsReaderReads(_ app: LazyValueBeneathSendableBuilder, reversesProperties: Bool) async {
		let fixture = UnrolledProductionTree("", app.lines, reversesProperties: reversesProperties).fixture
		await assertThrowsError(diagnostics: { app.diagnostics(in: fixture, at: $0["Root.swift"], reversesProperties: reversesProperties) }) {
			try await executeSafeDIToolTest(
				swiftFileContent: [fixture],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}

/// An app in the lines of `UnrolledProductionTree` in which a `@Sendable` function would capture a plain wrapper.
struct LazyValueBeneathSendableBuilder: Sendable, CustomTestStringConvertible {
	/// One read that is refused, `label: type` on the last type of `chain`.
	struct Read {
		let label: String
		let type: String
		let chain: String
		/// The builder whose `@Sendable` function would capture the wrapper, and the type that declares it.
		let builder: String
		let builderOwner: String
		/// The types that declare the wrapper, the one the read finds first.
		let wrapperOwners: [String]

		var reader: Substring {
			chain.split(separator: " ").last ?? ""
		}
	}

	let name: String
	let lines: String
	let reads: [Read]

	var testDescription: String {
		name
	}

	/// The app with each way out of the error: `Sendable` wrappers, and plain builders.
	var acceptedShapes: [ReadsFromAboveShape] {
		[
			ReadsFromAboveShape("\(name)WithSendableWrappers", lines.replacingOccurrences(of: " LazilyInstantiated<", with: " SendableLazilyInstantiated<")),
			ReadsFromAboveShape("\(name)WithOtherBuilders", lines.replacingOccurrences(of: "SendableInstantiator<", with: "Instantiator<")),
		]
	}

	/// The diagnostics for `fixture`, which `path` holds: those of one reader follow the order it declares its reads in.
	func diagnostics(in fixture: String, at path: String, reversesProperties: Bool) -> String {
		let lines = fixture.components(separatedBy: "\n")
		func location(of property: String, on type: Substring) -> String {
			guard let declaration = lines.firstIndex(where: { $0.hasPrefix("public final class \(type):") }),
			      let line = lines[declaration...].firstIndex(where: { $0.hasSuffix(" let \(property)") })
			else { return "\(property) is not on \(type)" }
			return "\(path):\(line + 1):5"
		}
		let isOneReader = Set(reads.map(\.reader)).count == 1
		return (isOneReader && reversesProperties ? reads.reversed() : reads).map { read in
			let instance = read.type.hasSuffix("?") ? String(read.type.dropLast()) : read.type
			let wrapper = "LazilyInstantiated<\(instance)>"
			let owner = read.wrapperOwners[0]
			return """
			\(location(of: "\(read.label): \(read.type)", on: read.reader)): error: @Received property `\(read.label): \(read.type)` cannot be received inside a `@Sendable` function in chain: \(read.chain). SafeDI builds `\(read.builder)` on `\(read.builderOwner)` in a `@Sendable` function, which cannot capture `\(read.label): \(wrapper)` on `\(owner)`, because `\(wrapper)` is not `Sendable`. Declare `\(read.label)` on \(read.wrapperOwners.map { "`\($0)`" }.joined(separator: " and ")) as `Sendable\(wrapper)` to fix. A `SendableLazilyInstantiated` requires its instance type, `\(instance)`, to be `Sendable`. Or, where it need not be `Sendable`, declare `\(read.builder.prefix { $0 != ":" })` on `\(read.builderOwner)` as `\(read.builder.dropFirst(read.builder.prefix { $0 != ":" }.count + ": Sendable".count))`.
			\(location(of: "\(read.label): \(wrapper)", on: owner[...])): note: `\(read.label): \(wrapper)` is declared here
			"""
		}.joined(separator: "\n")
	}

	static let all = declaringTheWrapper + [
		// The wrapper is forwarded to the type that builds the reader, which the macro warns about: it has no way out to build.
		LazyValueBeneathSendableBuilder(
			name: "Forwarded",
			lines: """
			Root = + pageBuilder: Instantiator<Page>
			Page = > amber: LazilyInstantiated<Amber>; + readerBuilder: SendableInstantiator<Reader>
			Reader = -? amber: Amber
			Sendable Amber
			""",
			reads: [Read(label: "amber", type: "Amber?", chain: "Root -> Page -> Reader", builder: "readerBuilder: SendableInstantiator<Reader>", builderOwner: "Page", wrapperOwners: ["Page"])],
		),
	]

	/// The apps whose wrapper a type instantiates, which build with either way out.
	static let declaringTheWrapper = [
		// No loop: `Left` holds the wrappers, `Right` the values themselves, and both build `Page`.
		LazyValueBeneathSendableBuilder(
			name: "AnotherCallerHoldsTheValue",
			lines: """
			Root = + left: Left; + right: Right
			Left = + amber: LazilyInstantiated<Amber>; + zed: LazilyInstantiated<Zed>; + page: Page
			Right = + amber: Amber; + zed: Zed; + page: Page
			Page = + readerBuilder: SendableInstantiator<Reader>
			Reader = - amber: Amber; - zed: Zed
			Sendable Amber
			Sendable Zed
			""",
			reads: ["Amber", "Zed"].map { Read(label: $0.lowercased(), type: $0, chain: "Root -> Left -> Page -> Reader", builder: "readerBuilder: SendableInstantiator<Reader>", builderOwner: "Page", wrapperOwners: ["Left"]) },
		),
		LazyValueBeneathSendableBuilder(
			name: "OnlyIfAvailable",
			lines: """
			Root = + amber: LazilyInstantiated<Amber>; + page: Page
			Page = + readerBuilder: SendableInstantiator<Reader>
			Reader = -? amber: Amber
			Sendable Amber
			""",
			reads: [Read(label: "amber", type: "Amber?", chain: "Root -> Page -> Reader", builder: "readerBuilder: SendableInstantiator<Reader>", builderOwner: "Page", wrapperOwners: ["Root"])],
		),
		LazyValueBeneathSendableBuilder(
			name: "OnlyIfAvailableAndAnotherCallerHoldsTheValue",
			lines: """
			Root = + left: Left; + right: Right
			Left = + amber: LazilyInstantiated<Amber>; + page: Page
			Right = + amber: Amber; + page: Page
			Page = + readerBuilder: SendableInstantiator<Reader>
			Reader = -? amber: Amber
			Sendable Amber
			""",
			reads: [Read(label: "amber", type: "Amber?", chain: "Root -> Left -> Page -> Reader", builder: "readerBuilder: SendableInstantiator<Reader>", builderOwner: "Page", wrapperOwners: ["Left"])],
		),
		// `Page` receives the instance too, outside the builder. A plain receive declares nothing: it passes the wrapper on.
		LazyValueBeneathSendableBuilder(
			name: "ReceivedOutsideSendableBuilderToo",
			lines: """
			Root = + amber: LazilyInstantiated<Amber>; + page: Page
			Page = - amber: Amber; + readerBuilder: SendableInstantiator<Reader>
			Reader = - amber: Amber
			Sendable Amber
			""",
			reads: [Read(label: "amber", type: "Amber", chain: "Root -> Page -> Reader", builder: "readerBuilder: SendableInstantiator<Reader>", builderOwner: "Page", wrapperOwners: ["Root"])],
		),
		// `Page` builds `Reader` itself too, with no `Sendable` wrapper on the way: one way that has one is enough.
		LazyValueBeneathSendableBuilder(
			name: "ReachedWithAndWithoutSendableBuilder",
			lines: """
			Root = + amber: LazilyInstantiated<Amber>; + page: Page
			Page = + reader: Reader; + readerBuilder: SendableInstantiator<Reader>
			Reader = - amber: Amber
			Sendable Amber
			""",
			reads: [Read(label: "amber", type: "Amber", chain: "Root -> Page -> Reader", builder: "readerBuilder: SendableInstantiator<Reader>", builderOwner: "Page", wrapperOwners: ["Root"])],
		),
		LazyValueBeneathSendableBuilder(
			name: "LoopReachedWithAndWithoutSendableBuilder",
			lines: """
			Root = + amber: LazilyInstantiated<Amber>; + pageBuilder: Instantiator<Page>
			Page = + reader: Reader; + readerBuilder: SendableInstantiator<Reader>
			Reader = - amber: Amber; + pageBuilder: Instantiator<Page>
			Sendable Amber
			""",
			reads: [Read(label: "amber", type: "Amber", chain: "Root -> Page -> Reader", builder: "readerBuilder: SendableInstantiator<Reader>", builderOwner: "Page", wrapperOwners: ["Root"])],
		),
		// A loop whose member reads two values only if available.
		LazyValueBeneathSendableBuilder(
			name: "LoopOnlyIfAvailable",
			lines: """
			Root = + amber: LazilyInstantiated<Amber>; + zed: LazilyInstantiated<Zed>; + pageBuilder: Instantiator<Page>
			Page = + readerBuilder: SendableInstantiator<Reader>
			Reader = -? amber: Amber; -? zed: Zed; + pageBuilder: Instantiator<Page>
			Sendable Amber
			Sendable Zed
			""",
			reads: ["Amber", "Zed"].map { Read(label: $0.lowercased(), type: "\($0)?", chain: "Root -> Page -> Reader", builder: "readerBuilder: SendableInstantiator<Reader>", builderOwner: "Page", wrapperOwners: ["Root"]) },
		),
		// Two wrappers of the loop: `Hop` declares `zed` again as one, and hands it to the next round.
		LazyValueBeneathSendableBuilder(
			name: "LoopDeclaresTheWrapperAgain",
			lines: """
			Root = + zed: LazilyInstantiated<Zed>; + pageBuilder: Instantiator<Page>
			Page = + leftBuilder: SendableInstantiator<Left>
			Left = - zed: Zed; + hopBuilder: Instantiator<Hop>
			Hop = + zed: LazilyInstantiated<Zed>; + pageBuilder: Instantiator<Page>
			Sendable Zed
			""",
			reads: [Read(label: "zed", type: "Zed", chain: "Root -> Page -> Left", builder: "leftBuilder: SendableInstantiator<Left>", builderOwner: "Page", wrapperOwners: ["Root", "Hop"])],
		),
		// `Step` is built above `Hop`’s own `zed` and beneath it.
		LazyValueBeneathSendableBuilder(
			name: "LoopMemberBuiltTwice",
			lines: """
			Root = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + pageBuilder: Instantiator<Page>
			Page = + forkBuilder: SendableInstantiator<Fork>
			Fork = + hop: Hop; + reader: Reader; + step: Step
			Hop = + zed: Zed; + step: Step
			Reader = - amber: Amber
			Step = - zed: Zed; + amber: Amber; + pageBuilder: Instantiator<Page>
			Sendable Zed
			Sendable Amber
			""",
			reads: [
				Read(label: "amber", type: "Amber", chain: "Root -> Page -> Fork -> Reader", builder: "forkBuilder: SendableInstantiator<Fork>", builderOwner: "Page", wrapperOwners: ["Root"]),
				Read(label: "zed", type: "Zed", chain: "Root -> Page -> Fork -> Step", builder: "forkBuilder: SendableInstantiator<Fork>", builderOwner: "Page", wrapperOwners: ["Root"]),
			],
		),
		// Readers beside the loop, each built by a builder of its own.
		LazyValueBeneathSendableBuilder(
			name: "ReadersBesideTheLoop",
			lines: """
			Root = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + pageBuilder: Instantiator<Page>
			Page = + forkBuilder: SendableInstantiator<Fork>
			Fork = + hopBuilder: Instantiator<Hop>; + amberReaderBuilder: Instantiator<AmberReader>; + zedReaderBuilder: Instantiator<ZedReader>
			Hop = + zed: Zed; + amber: Amber; + tailBuilder: Instantiator<Tail>
			Tail = - zed: Zed; + pageBuilder: Instantiator<Page>
			AmberReader = - amber: Amber
			ZedReader = - zed: Zed
			Sendable Zed
			Sendable Amber
			""",
			reads: ["Amber", "Zed"].map { Read(label: $0.lowercased(), type: $0, chain: "Root -> Page -> Fork -> \($0)Reader", builder: "forkBuilder: SendableInstantiator<Fork>", builderOwner: "Page", wrapperOwners: ["Root"]) },
		),
		// A loop that branches: `Left` and `Right` read a value each and both build `Hop`, which holds wrappers of its own.
		LazyValueBeneathSendableBuilder(
			name: "BranchingLoop",
			lines: """
			Root = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + pageBuilder: Instantiator<Page>
			Page = + forkBuilder: SendableInstantiator<Fork>
			Fork = + left: Left; + right: Right
			Left = - zed: Zed; + hopBuilder: Instantiator<Hop>
			Right = - amber: Amber; + hopBuilder: Instantiator<Hop>
			Hop = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + pageBuilder: Instantiator<Page>
			Sendable Zed
			Sendable Amber
			""",
			reads: [("Zed", "Left"), ("Amber", "Right")].map { Read(label: $0.0.lowercased(), type: $0.0, chain: "Root -> Page -> Fork -> \($0.1)", builder: "forkBuilder: SendableInstantiator<Fork>", builderOwner: "Page", wrapperOwners: ["Root", "Hop"]) },
		),
		// `Left` is in the loop and `Side` is not.
		LazyValueBeneathSendableBuilder(
			name: "LoopAndSide",
			lines: """
			Root = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + pageBuilder: Instantiator<Page>
			Page = + forkBuilder: SendableInstantiator<Fork>
			Fork = + left: Left; + side: Side
			Left = - zed: Zed; + hopBuilder: Instantiator<Hop>
			Side = - amber: Amber
			Hop = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + pageBuilder: Instantiator<Page>
			Sendable Zed
			Sendable Amber
			""",
			reads: [("Zed", "Left"), ("Amber", "Side")].map { Read(label: $0.0.lowercased(), type: $0.0, chain: "Root -> Page -> Fork -> \($0.1)", builder: "forkBuilder: SendableInstantiator<Fork>", builderOwner: "Page", wrapperOwners: ["Root", "Hop"]) },
		),
	]
}
