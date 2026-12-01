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

/// The entered slots of every mock root of a module, made once over the union of the module's mock worlds
/// (`MockWorldsTable`), which every world's slots read (`MockEnteredSlots.init(world:)`): one numbering and one name per
/// slot for the whole module, where each world numbered and named its own.
///
/// A slot per cycle identity a path of some world can close on (`TypeFactsGraph.CycleIdentity(classOf:)`, the run's IDs
/// of the classes of the property as cycle validation sees it and of the concrete type built, so that two spellings of
/// one property, `any P` and `P`, share a slot as the tree closes one on the other), numbered in the order the table's walk first
/// reaches a declaration of it: worlds in the order the module lowers its mock roots, each from its root, so no world's
/// own order decides another's numbers. A declaration on a cycle of the union is on a cycle of every world that reaches
/// it, since its edges are the same in each, so the identities are those each world's own slots take, and a world reads
/// the slot of each declaration it builds as a property of such an identity, whether or not the world reaches the cycle
/// itself. A slot's name is its property's label unless an earlier slot of the module took it, and a configuration built
/// under two identities anywhere in the module has one nearest-of-type member, named by its first slot's position.
///
/// Made only where the mock worlds' pre-pass runs (`MockWorldsGraph`), from one pass over the table's
/// declarations, and held with the table for as long as `generateMockCode` keeps it: an entry per slot, per identity
/// with a slot and per configuration built under two identities or more.
struct MockModuleEnteredSlots: Sendable {
	init(table: MockWorldsTable) {
		let declarations = (0..<Int32(table.declarationCount)).map(table.declaration(ofID:))
		// The declarations built as properties, with their identities and configurations: the roots are built as none.
		let builtAsProperties = declarations.indices.compactMap { index -> (index: Int, label: String, identity: TypeFactsGraph.CycleIdentity, configuration: MockEnteredConfiguration)? in
			let declaration = declarations[index]
			guard let property = declaration.property, let identity = TypeFactsGraph.CycleIdentity(classOf: declaration) else { return nil }
			return (index, property.label, identity, MockEnteredConfiguration(of: declaration))
		}
		var closableIdentities = Set<TypeFactsGraph.CycleIdentity>()
		for builtAsProperty in builtAsProperties where table.isOnCycle(Int32(builtAsProperty.index)) {
			closableIdentities.insert(builtAsProperty.identity)
		}
		var identitiesByConfiguration = [MockEnteredConfiguration: Set<TypeFactsGraph.CycleIdentity>]()
		for builtAsProperty in builtAsProperties {
			identitiesByConfiguration[builtAsProperty.configuration, default: []].insert(builtAsProperty.identity)
		}
		var slotIndexByIdentity = [TypeFactsGraph.CycleIdentity: Int32]()
		var labelsAndConfigurations = [(label: String, configuration: MockEnteredConfiguration)]()
		for builtAsProperty in builtAsProperties where closableIdentities.contains(builtAsProperty.identity) && slotIndexByIdentity[builtAsProperty.identity] == nil {
			slotIndexByIdentity[builtAsProperty.identity] = Int32(labelsAndConfigurations.count)
			labelsAndConfigurations.append((builtAsProperty.label, builtAsProperty.configuration))
		}
		var labelsTaken = Set<String>()
		var nearestNameByConfiguration = [MockEnteredConfiguration: String]()
		slots = labelsAndConfigurations.enumerated().map { index, labelAndConfiguration in
			let name = labelsTaken.insert(labelAndConfiguration.label).inserted ? labelAndConfiguration.label : "\(ReservedName.builderFunctionNamePrefix)slot\(index)"
			let configuration = labelAndConfiguration.configuration
			let nearestOfTypeSlotName: String? = if identitiesByConfiguration[configuration, default: []].count > 1 {
				nearestNameByConfiguration[configuration, default: "\(ReservedName.builderFunctionNamePrefix)nearest\(index)"]
			} else {
				nil
			}
			nearestNameByConfiguration[configuration] = nearestOfTypeSlotName
			return MockEnteredSlot(name: name, configurationType: configuration.type, nearestOfTypeSlotName: nearestOfTypeSlotName)
		}
		self.slotIndexByIdentity = slotIndexByIdentity
		self.nearestNameByConfiguration = nearestNameByConfiguration
	}

	/// In the order the table's walk first reaches a declaration of each slot's identity.
	let slots: [MockEnteredSlot]

	/// The position in `slots` of the slot of `declaration`'s identity, or `nil` where no path of any world closes on a
	/// declaration of it.
	func slotIndex(of declaration: TypeFactsDeclaration) -> Int32? {
		TypeFactsGraph.CycleIdentity(classOf: declaration).flatMap { slotIndexByIdentity[$0] }
	}

	/// The nearest-of-type member of `configuration`, where a slot builds it and the module builds it under two identities.
	func nearestName(of configuration: MockEnteredConfiguration) -> String? {
		nearestNameByConfiguration[configuration]
	}

	private let slotIndexByIdentity: [TypeFactsGraph.CycleIdentity: Int32]
	private let nearestNameByConfiguration: [MockEnteredConfiguration: String]
}

/// A configuration a new place of a mock's cycle may read (`MockEnteredSlots`): a concrete type, built the one way.
struct MockEnteredConfiguration: Hashable, Sendable {
	let type: TypeDescription
	let isBuiltWithHandWrittenMock: Bool

	init(type: TypeDescription, isBuiltWithHandWrittenMock: Bool) {
		self.type = type
		self.isBuiltWithHandWrittenMock = isBuiltWithHandWrittenMock
	}

	/// The configuration a mock world's declaration builds, as `TypeFactsGraph` decides its construction for a mock.
	init(of declaration: TypeFactsDeclaration) {
		self.init(type: declaration.scope.instantiable.concreteInstantiable, isBuiltWithHandWrittenMock: TypeFactsGraph.construction(of: declaration, forMockGeneration: true) == .handWrittenMock)
	}
}
