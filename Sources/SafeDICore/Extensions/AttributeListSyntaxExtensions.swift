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

import SwiftSyntax

extension AttributeListSyntax {
	/// The attributes that say where a declaration can be used, `@available` and `@_spi`, as they are spelled, or `nil` where
	/// one stands inside an `#if` block. What declares another name for the type repeats them.
	var spellingOfAttributesLimitingUse: [String]? {
		var spellings = [String]()
		for element in self {
			switch element {
			case let .attribute(attribute):
				if let name = attribute.attributeName.as(IdentifierTypeSyntax.self)?.name.text, ["available", "_spi"].contains(name) {
					spellings.append(attribute.trimmedDescription)
				}
			case .ifConfigDecl:
				return nil
			}
		}
		return spellings
	}

	/// Whether one of the attributes is `@MainActor`, spelled alone or with its module’s name. An attribute inside an `#if`
	/// clause is not read.
	var namesMainActor: Bool {
		contains {
			switch $0 {
			case let .attribute(attribute):
				attribute.attributeName.as(IdentifierTypeSyntax.self)?.name.text == "MainActor"
					|| attribute.attributeName.as(MemberTypeSyntax.self).map { member in
						member.name.text == "MainActor"
							&& ["Swift", "_Concurrency"].contains(member.baseType.as(IdentifierTypeSyntax.self)?.name.text)
					} == true
			case .ifConfigDecl:
				false
			}
		}
	}

	/// Whether one of the attributes may be a global actor SafeDI doesn’t know: one without arguments besides `@Instantiable`,
	/// `@MainActor` and `@preconcurrency`, or any inside an `#if` clause.
	var mayNameAnotherGlobalActor: Bool {
		contains {
			switch $0 {
			case let .attribute(attribute):
				$0.instantiableMacro == nil && attribute.arguments == nil && attribute.attributeName.trimmedDescription != "preconcurrency"
					&& !AttributeListSyntax([$0]).namesMainActor
			case .ifConfigDecl:
				true
			}
		}
	}

	public var instantiableMacro: AttributeSyntax? {
		guard let attribute = first(where: { element in
			element.instantiableMacro != nil
		}) else {
			return nil
		}
		return AttributeSyntax(attribute)
	}

	public var instantiatedMacro: AttributeSyntax? {
		guard let attribute = first(where: { element in
			element.instantiatedMacro != nil
		}) else {
			return nil
		}
		return AttributeSyntax(attribute)
	}

	public var receivedMacro: AttributeSyntax? {
		guard let attribute = first(where: { element in
			element.receivedMacro != nil
		}) else {
			return nil
		}
		return AttributeSyntax(attribute)
	}

	public var dependencySources: [(source: Dependency.Source, attribute: AttributeSyntax)] {
		compactMap {
			switch $0 {
			case let .attribute(attribute):
				guard let source = Dependency.Source(node: $0) else {
					return nil
				}
				return (source: source, attribute: attribute)
			case .ifConfigDecl:
				return nil
			}
		}
	}
}
