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

/// The run's IDs of what an entry of the mock worlds' table (`MockWorldsTable`) names across worlds. A value's ID is its

/// The module's IDs of what its worlds of type facts read, which mean one value in every world of the module, where a
/// world's own IDs (`TypeFactsWorldIDs`) mean one only in that world. A property's, type's or label's is the class the
/// generator's interner gives it (`ConstructionInterner`), which compares values as `==` does and is never renumbered;
/// a value a world holds by value is interned into the generator's space for it, in the order the module's worlds are
/// built (`ConstructionInternerMiss.typeFactsModuleIDs`). A module's, a declaration location's and a declaration's are
/// dense here, in the order the module's worlds first give each, worlds in the order the driver builds them: never hash
/// order, and never an order of identities. No ID reaches output: what is ordered by one is ordered by value too.
///
/// It holds each module name, location and declaration once, a declaration's record with it, for as long as the
/// module's type facts live (`TypeFactsModuleSet`).
struct TypeFactsModuleIDs: Sendable {
	/// The name of each module ID.
	let moduleNames: [String]
	/// The location of each declaration location ID.
	let declarationLocations: [Dependency.DeclarationLocation]
	/// The declaration of each declaration ID.
	let declarations: [TypeFactsDeclaration]

	/// The serial builder of a module's IDs, which gives each world built in the driver's serial phase its module IDs.
	/// Not `Sendable`: it holds the generator's ID space.
	struct Builder {
		init(internerSpace: ConstructionInternerSpace) {
			self.internerSpace = internerSpace
		}

		/// The module IDs of what `world` gives its own IDs, by its own IDs.
		mutating func moduleIDs(of world: TypeFactsGraph) -> TypeFactsWorldModuleIDs {
			let globalIDs = world.valueGlobalIDs
			let space = internerSpace
			return space.interning(countingMissesIn: .typeFactsModuleIDs) {
				TypeFactsWorldModuleIDs(
					properties: zip(globalIDs.properties, world.propertyTable).map { global, property in
						(global >= 0 ? space.classID(ofPropertyRaw: global) : space.classID(interning: property)).raw
					},
					types: zip(globalIDs.types, world.typeTable).map { global, type in
						(global >= 0 ? space.classID(ofTypeRaw: global) : space.classID(interning: type)).raw
					},
					labels: zip(globalIDs.labels, world.labelTexts).map { global, label in
						(global >= 0 ? space.classID(ofLabelRaw: global) : space.classID(interningLabel: label)).raw
					},
					modules: world.moduleNames.map { moduleNames.id(of: $0) },
					declarationLocations: world.declarationLocations.map { declarationLocations.id(of: $0) },
					declarations: world.graph.nodes.map { declarations.id(of: $0) },
				)
			}
		}

		/// The module's IDs, which give no more.
		func frozen() -> TypeFactsModuleIDs {
			TypeFactsModuleIDs(moduleNames: moduleNames.values, declarationLocations: declarationLocations.values, declarations: declarations.values)
		}

		private let internerSpace: ConstructionInternerSpace
		private var moduleNames = TypeFactsInterner<String>()
		private var declarationLocations = TypeFactsInterner<Dependency.DeclarationLocation>()
		private var declarations = TypeFactsInterner<TypeFactsDeclaration>()
	}
}

/// The generator's ID of each property, type and label a world gives an ID (`TypeFactsWorldIDs`), by the world's ID: -1
/// for one the world holds by value.
struct TypeFactsWorldGlobalIDs: Sendable {
	let properties: [Int32]
	let types: [Int32]
	let labels: [Int32]
}

/// The module ID (`TypeFactsModuleIDs`) of each value and declaration a world gives an ID, by the world's ID: one map per
/// kind, as long as the world's own table of that kind.
struct TypeFactsWorldModuleIDs: Sendable {
	let properties: [Int32]
	let types: [Int32]
	let labels: [Int32]
	let modules: [Int32]
	let declarationLocations: [Int32]
	/// By the world's node index.
	let declarations: [Int32]
}

/// What a test sees of one world's module IDs: each label and each built declaration, with the world's own ID and the
/// module's. Made only where a test observes, never by the tool.
public struct TypeFactsModuleIDsObservation: Sendable {
	/// An ID a world gives a value of its own, beside the module's ID of the value.
	public struct IDs: Equatable, Sendable {
		public let world: Int32
		public let module: Int32
	}

	/// The root's type, as its declaration spells it.
	public let root: String
	/// Each label the world gives an ID, by its text.
	public let labels: [String: IDs]
	/// Each declaration that builds a property, by the property's label, in the world's node order.
	public let declarations: [(label: String, ids: IDs)]

	init(world: TypeFactsGraph, moduleIDs: TypeFactsWorldModuleIDs) {
		root = world.graph.nodes.first?.scope.instantiable.concreteInstantiable.asSource ?? ""
		var labels = [String: IDs]()
		for (worldID, text) in world.labelTexts.enumerated() {
			labels[text] = IDs(world: Int32(worldID), module: moduleIDs.labels[worldID])
		}
		self.labels = labels
		var declarations = [(label: String, ids: IDs)]()
		for (index, node) in world.graph.nodes.enumerated() {
			if let property = node.property, node.alias == nil {
				declarations.append((label: property.label, ids: IDs(world: Int32(index), module: moduleIDs.declarations[index])))
			}
		}
		self.declarations = declarations
	}

	/// Called with each world the driver builds, as it is built, when set: by the tests, never by the tool.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (TypeFactsModuleIDsObservation) -> Void>?
}
