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

/// The small apps in which a library holds one card in two forms within a loop, as after a developer has changed only one of
/// two places to a `Sendable` form, and a type on that loop has a place that only the app fills. They are listed cell by cell
/// rather than drawn by seed.
///
/// `Extras`'s `Tab` holds a `Card` in one form. The card opens `Screens`'s `Mailbox`, whose preview is `Extras`'s `Photo`. A
/// `Photo` holds a `Card` in another form, so the loop closes, and it has the place `share`, which `App`'s `Share` fills with
/// the account of the `Mailbox` around it. Where a plain function and a `@Sendable` one both built a `Photo`, the code once
/// left the place `nil` from the second round on, without a word.
///
/// The probe walks four mailboxes deep and reads, in each, whether the preview has its share button and whose account that
/// button holds. SafeDI 2.4.6 reads the same in forty cells. In the other eight, the fault's two among them, its code doesn't
/// compile.
///
/// Every type's name starts with `C<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. No corpus graph changes with this draw.
///
/// Cells not listed, each with its reason:
/// - Both places in one form: there is no second form.
/// - A place that the library requires: SafeDI refuses it wherever a `Photo` is built in a plain function and again in a
///   `@Sendable` one, and names the place.
/// - A `SendableErasedInstantiator` for the preview: SafeDI refuses the app, since the account is declared outside.
/// - A held type without a place: `GraphFuzzerTwoFormsInLoopDraw` lists those.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerPlaceBesideCardInTwoFormsDraw {
	/// The form in which a type holds another.
	enum Form: CaseIterable, Equatable {
		case lazy
		case sendableLazy
		case builder
		case sendableBuilder

		func type(of type: String) -> String {
			switch self {
			case .lazy: "LazilyInstantiated<\(type)>"
			case .sendableLazy: "SendableLazilyInstantiated<\(type)>"
			case .builder: "Instantiator<\(type)>"
			case .sendableBuilder: "SendableInstantiator<\(type)>"
			}
		}

		/// The step a probe takes from the property to what it holds.
		var step: String {
			switch self {
			case .lazy, .sendableLazy: ".instance"
			case .builder, .sendableBuilder: ".instantiate()"
			}
		}
	}

	struct Cell: Equatable {
		let number: Int
		let tabForm: Form
		let photoForm: Form
		/// The form in which `Card` holds the `Mailbox` it leads back to.
		let mailboxForm: Form
		/// Whether every type declares its properties in the opposite order.
		let isReversed: Bool
		let integration: MultiModuleIntegration

		var typePrefix: String {
			"C\(number)_"
		}
	}

	/// Every ordered pair of two forms of the card, with every form of the way back. The order of the properties and the
	/// integration change from cell to cell, so that each of them meets every form.
	static let cells: [Cell] = Form.allCases
		.flatMap { tabForm in Form.allCases.filter { $0 != tabForm }.map { (tabForm, $0) } }
		.enumerated()
		.flatMap { pair, forms in
			Form.allCases.enumerated().map { variant, mailboxForm in
				Cell(
					number: pair * 4 + variant,
					tabForm: forms.0,
					photoForm: forms.1,
					mailboxForm: mailboxForm,
					isReversed: (pair + variant) & 1 == 1,
					integration: (pair + variant / 2) & 1 == 1 ? .moduleInfo : .swiftPackagePlugin,
				)
			}
		}

	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", conformance: String = "", _ properties: [(declaration: String, label: String, type: String)] = []) -> String {
			let properties = cell.isReversed ? properties.reversed() : properties
			return """
			\(attribute)
			public final class \(prefix)\(name): Instantiable, \(conformance)@unchecked Sendable {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(properties.map { "    \($0.declaration) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		let ownTree = "@Instantiable(generateDependencyTree: true)"
		let account = (declaration: "@Instantiated", label: "account", type: "\(prefix)Account")
		let screens = [
			"public protocol \(prefix)Previewing: AnyObject, Sendable {}\n",
			"public protocol \(prefix)Sharing: AnyObject, Sendable {}\n",
			type("Account"),
			type("Mailbox", attribute: ownTree, [
				account,
				("@Instantiated(fulfilledByType: \"\(prefix)Photo\")", "previewBuilder", "ErasedInstantiator<(), any \(prefix)Previewing>"),
			]),
		]
		let extras = [
			type("Photo", attribute: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Previewing).self])", conformance: "\(prefix)Previewing, ", [
				("@Instantiated(onlyIfAvailable: true)", "share", "(any \(prefix)Sharing)?"),
				("@Instantiated", "card", cell.photoForm.type(of: "\(prefix)Card")),
			]),
			type("Card", [("@Instantiated", "mailbox", cell.mailboxForm.type(of: "\(prefix)Mailbox"))]),
			type("Tab", attribute: ownTree, [account, ("@Instantiated", "card", cell.tabForm.type(of: "\(prefix)Card"))]),
		]
		let app = [
			type("Share", attribute: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Sharing).self])", conformance: "\(prefix)Sharing, ", [("@Received", "account", "\(prefix)Account")]),
			type("Root", attribute: "@Instantiable(isRoot: true)", [("@Instantiated", "tab", "\(prefix)Tab")]),
		]
		return [
			ModuleFixture(name: "Screens", packageName: "screenspkg", swiftFileContentByFilePath: ["Screens.swift": "import SafeDI\n\n" + screens.joined(separator: "\n")]),
			ModuleFixture(name: "Extras", packageName: "extraspkg", swiftFileContentByFilePath: ["Extras.swift": "import SafeDI\nimport Screens\n\n" + extras.joined(separator: "\n")], dependencies: ["Screens"]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import Extras\nimport SafeDI\nimport Screens\n\n" + app.joined(separator: "\n")], dependencies: ["Extras", "Screens"]),
		]
	}

	/// The probe of `cell`'s graph.
	static func probePaths(of cell: Cell) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = cell.typePrefix
		let statements = [
			"var mailbox = \(prefix)Root().tab.card\(cell.tabForm.step).mailbox\(cell.mailboxForm.step)",
			"var reads = [String]()",
			"for _ in 0..<4 { let photo = mailbox.previewBuilder.instantiate() as! \(prefix)Photo; let share = photo.share as? \(prefix)Share; reads.append(share == nil ? \"none\" : share?.account === mailbox.account ? \"its mailbox's\" : \"another's\"); mailbox = photo.card\(cell.photoForm.step).mailbox\(cell.mailboxForm.step) }",
			"return reads.joined(separator: \", \")",
		]
		return [
			.init(
				name: "share buttons",
				expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
				expected: "its mailbox's, its mailbox's, its mailbox's, its mailbox's",
			),
		]
	}

	static func graph(of cell: Cell) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "place beside a card in two forms, cell \(cell.number)", modules: modules(of: cell), integration: cell.integration, probePaths: probePaths(of: cell))
	}
}
