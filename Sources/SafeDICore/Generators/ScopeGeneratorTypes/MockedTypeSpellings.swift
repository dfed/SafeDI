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

/// How a mock spells each dependency it binds in a form it does not build itself: a promoted dependency
/// (`DependencyTreeGenerator.createMockRootScopeGenerator`), a flat `mock()` parameter, and an `onlyIfAvailable` override
/// or parameter (`mockRootParameters`). `==` reads `any P` and `P` as one type, so the properties a mock's tree receives
/// would hold whichever spelling a walk met first, and a protocol spelled with `any` could lose it in the mock, which
/// warns in a module that enables the `ExistentialAny` upcoming feature. A dependency the mocked type receives, directly
/// or through an alias, takes the mocked type's spelling; any other takes the most explicit of its receivers' spellings
/// in the tree (`ValueSpellings`), which the sets of received properties keep (`insertKeepingMostExplicitSpelling(_:)`).
///
/// A deliberate gap, commented where the closure types are built (`MockLowering.ConstantNode.builderClosureType`) and where the arguments are
/// bound (`emitReceiverBindings`): the override closure of a type the mock builds, and the bindings of its arguments in
/// that type's builder function, take that type's initializer's parameters as they are declared.
struct MockedTypeSpellings {
	/// - Parameter treeReceivedProperties: The properties the mock's tree receives, each in its receivers' most explicit
	///   spelling.
	init(of instantiable: Instantiable, treeReceivedProperties: some Sequence<Property>) {
		// An alias spells the dependency as its property's type does, where that type is the one `ofType:` names, and never
		// as `ofType:` does: `Service.self` is an expression, which the `ExistentialAny` upcoming feature does not flag.
		// A direct receive decides over an alias, whichever the type declares first; of two of one kind, the first decides.
		var aliasSpelledInstanceProperties = [Property: Property]()
		for dependency in instantiable.dependencies {
			switch dependency.source {
			case .received:
				let instanceProperty = ValueSpellings.instanceProperty(of: dependency.property)
				if spelledInstanceProperties[instanceProperty] == nil {
					spelledInstanceProperties[instanceProperty] = instanceProperty
				}
			case let .aliased(fulfillingProperty, _, _):
				let instanceProperty = ValueSpellings.instanceProperty(of: fulfillingProperty)
				let declaredInstanceProperty = ValueSpellings.instanceProperty(of: Property(label: fulfillingProperty.label, typeDescription: dependency.property.typeDescription))
				if declaredInstanceProperty == instanceProperty, aliasSpelledInstanceProperties[instanceProperty] == nil {
					aliasSpelledInstanceProperties[instanceProperty] = declaredInstanceProperty
				}
			case .instantiated, .forwarded:
				continue
			}
		}
		spelledInstanceProperties.merge(aliasSpelledInstanceProperties) { directlyReceivedProperty, _ in directlyReceivedProperty }
		treeSpellings = ValueSpellings(of: treeReceivedProperties)
	}

	/// `property` with the mock's spelling of the dependency it is a form of: its optional, its unwrapped form, and a
	/// `LazilyInstantiated` or `SendableLazilyInstantiated` of its instance are each a form of one dependency, which the
	/// mock binds once.
	func spelling(of property: Property) -> Property {
		let ownSpelling = spelledInstanceProperties.isEmpty ? nil : spelledInstanceProperties[ValueSpellings.instanceProperty(of: property)]
		return if let ownSpelling {
			ValueSpellings.property(property, spellingInstanceAs: ownSpelling)
		} else {
			treeSpellings.spelling(ofValueOf: property)
		}
	}

	/// `properties`, each spelled as `spelling(of:)` spells it.
	func spellings(of properties: Set<Property>) -> Set<Property> {
		Set(properties.lazy.map(spelling(of:)))
	}

	/// The mocked type's own spelling of the instance of each dependency it receives (`ValueSpellings.instanceProperty(of:)`),
	/// keyed by that instance.
	private var spelledInstanceProperties = [Property: Property]()
	/// The most explicit spelling of each dependency the mock's tree receives.
	private let treeSpellings: ValueSpellings
}
