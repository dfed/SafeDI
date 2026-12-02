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

import SwiftParser
import SwiftSyntax

/// The production twin of a mock root that is not a production root: the same sources with only `isRoot: true` added to
/// the root's `@Instantiable`, so that generating them gives the production initializer whose order
/// `MockProgramComparison.compareWithProduction` reads. Where no twin can be made, the root has no production order to
/// show, and a difference in its mock's order stands.
public enum MockProductionTwin {
	/// The output a generation of the twin records the root's production file under: `<Root>+SafeDI.twin.swift`.
	public static let outputNameSuffix = "+SafeDI.twin.swift"

	/// Set to anything, it has a recording test run record each mock root's production twin (`outputNameSuffix`).
	public static let environmentVariable = "SAFEDI_TEST_RECORD_PRODUCTION_TWINS"

	static let mockOutputNameSuffix = "+SafeDIMock.swift"
	static let productionOutputNameSuffix = "+SafeDI.swift"

	/// `sources` with `isRoot: true` added to the one `@Instantiable` declaration of `typeName` (its last component for a
	/// nested type), or `nil` where no declaration, or more than one, carries the macro, or the one that does already
	/// states `isRoot`.
	public static func sources(_ sources: [String], makingRoot typeName: String) -> [String]? {
		let simpleName = typeName.split(separator: ".").last.map(String.init) ?? typeName
		var found: (file: Int, attribute: AttributeSyntax, text: String)?
		for (index, source) in sources.enumerated() {
			let finder = InstantiableAttributeFinder(typeName: simpleName, viewMode: .sourceAccurate)
			finder.walk(Parser.parse(source: source))
			for attribute in finder.attributes {
				guard found == nil else { return nil }
				found = (index, attribute, source)
			}
		}
		guard let (index, attribute, source) = found else { return nil }
		let arguments = attribute.arguments?.as(LabeledExprListSyntax.self)
		guard arguments?.contains(where: { $0.label?.text == "isRoot" }) != true else { return nil }
		let utf8 = Array(source.utf8)
		let rewritten: String
		if let arguments, let first = arguments.first {
			let offset = first.positionAfterSkippingLeadingTrivia.utf8Offset
			rewritten = String(decoding: utf8[..<offset], as: UTF8.self) + "isRoot: true, " + String(decoding: utf8[offset...], as: UTF8.self)
		} else {
			// `@Instantiable` or `@Instantiable()`.
			let offset = attribute.attributeName.endPositionBeforeTrailingTrivia.utf8Offset
			let end = attribute.endPositionBeforeTrailingTrivia.utf8Offset
			rewritten = String(decoding: utf8[..<offset], as: UTF8.self) + "(isRoot: true)" + String(decoding: utf8[end...], as: UTF8.self)
		}
		var twin = sources
		twin[index] = rewritten
		return twin
	}

	private final class InstantiableAttributeFinder: SyntaxVisitor {
		let typeName: String
		var attributes = [AttributeSyntax]()

		init(typeName: String, viewMode: SyntaxTreeViewMode) {
			self.typeName = typeName
			super.init(viewMode: viewMode)
		}

		private func collect(_ attributes: AttributeListSyntax, named name: String) {
			for case let .attribute(attribute) in attributes where name == typeName && attribute.attributeName.trimmedDescription == "Instantiable" {
				self.attributes.append(attribute)
			}
		}

		override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
			collect(node.attributes, named: node.name.text)
			return .visitChildren
		}

		override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
			collect(node.attributes, named: node.name.text)
			return .visitChildren
		}

		override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
			collect(node.attributes, named: node.name.text)
			return .visitChildren
		}

		override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
			collect(node.attributes, named: node.name.text)
			return .visitChildren
		}

		override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
			collect(node.attributes, named: node.extendedType.trimmedDescription.split(separator: ".").last.map(String.init) ?? "")
			return .visitChildren
		}
	}
}
