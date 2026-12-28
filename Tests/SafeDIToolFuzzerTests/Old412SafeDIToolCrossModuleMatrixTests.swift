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
@testable import SafeDIToolTestSupport

struct Old412SafeDIToolCrossModuleMatrixTests {
	// MARK: The lists

	// MARK: Fixture

	// MARK: The connect apps

	@Test
	func probes_skipTheEntry_whenItRequiresAGenericClassTheAppDeclares() throws {
		let source = try GraphFuzzerCrossModuleListedSet.types.source(forSeed: 376).source
		let probes = source.probes(generatedFiles: ["Root.swift": """
		extension S376_Root {
		    public init(leaf: S376_Box<Int>) {}
		    public init() {}
		}
		"""], seed: 376)
		#expect(probes.map(\.expression) == ["S376_Root()"])
	}

	// MARK: Helpers

	/// The properties of `source`'s types that SafeDI's macro rejects by their attribute and type alone. An app that declares
	/// one never compiles, so release acceptance puts it in class A and compares nothing.
	private static func propertiesTheMacroRejects(of source: GraphFuzzerLoopMatrixSource) -> [GraphFuzzerLoopMatrixSource.Property] {
		source.types.flatMap(\.properties).filter(isRejectedByTheMacro)
	}

	private static func isRejectedByTheMacro(_ property: GraphFuzzerLoopMatrixSource.Property) -> Bool {
		guard property.attribute.hasPrefix("@Instantiated") else { return false }
		let isOnlyIfAvailable = property.attribute.contains("onlyIfAvailable: true")
		let namesFulfillingType = property.attribute.contains("fulfilledByType: ")
		let erasesToConcreteExistential = property.attribute.contains("erasedToConcreteExistential: true")
		let isErasedBuilder = property.type.range(of: "^(Sendable)?ErasedInstantiator<", options: .regularExpression) != nil
		let isBuilder = property.type.range(of: "^(Sendable)?Instantiator<", options: .regularExpression) != nil
		let isLazy = property.type.range(of: "^(Sendable)?LazilyInstantiated<", options: .regularExpression) != nil
		return isOnlyIfAvailable && (isErasedBuilder || isBuilder || isLazy)
			|| isOnlyIfAvailable != property.type.hasSuffix("?")
			|| isErasedBuilder && !namesFulfillingType
			|| isBuilder && namesFulfillingType
			|| erasesToConcreteExistential && (property.type.hasPrefix("any ") || isLazy && property.type.contains("<any "))
	}
}

/// A class or actor a listed app declares `@Instantiable`.
private struct Old412FixtureClass {
	let name: String
	let inheritedNames: [String]
	/// How many creation stamps the class stores itself.
	let stampCount: Int
}

/// Finds the classes and actors declared `@Instantiable`.
private final class Old412FixtureClassVisitor: SyntaxVisitor {
	private(set) var classes = [Old412FixtureClass]()

	override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
		record(name: node.name, attributes: node.attributes, inheritance: node.inheritanceClause, members: node.memberBlock.members)
		return .visitChildren
	}

	override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
		record(name: node.name, attributes: node.attributes, inheritance: node.inheritanceClause, members: node.memberBlock.members)
		return .visitChildren
	}

	private func record(name: TokenSyntax, attributes: AttributeListSyntax, inheritance: InheritanceClauseSyntax?, members: MemberBlockItemListSyntax) {
		let isInstantiable = attributes.contains { attribute in
			attribute.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "Instantiable"
		}
		guard isInstantiable else { return }
		classes.append(Old412FixtureClass(
			name: name.text,
			inheritedNames: inheritance?.inheritedTypes.map(\.type.trimmedDescription) ?? [],
			stampCount: members.count { $0.decl.trimmedDescription == GraphFuzzerLoopMatrixSource.creationStamp },
		))
	}
}
