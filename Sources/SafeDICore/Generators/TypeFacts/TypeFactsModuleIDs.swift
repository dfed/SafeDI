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

/// The module's IDs of what its worlds of type facts read, which mean one value in every world of the module, where a
/// world's own IDs (`TypeFactsWorldIDs`) mean one only in that world. Every ID is dense here, in the order the module's
/// worlds first give each value, worlds in the order the driver builds them: never hash order, and never an order of
/// identities. Labels, reads, types and properties are numbered in the module's tables (`TypeFactsModuleTables`), where
/// a world's ID of each is already the module's; module names and locations are found here by value. No ID reaches
/// output: what is ordered by one is ordered by value too.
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
	struct Builder {
		/// The module IDs of what `world` gives its own IDs, by its own IDs.
		mutating func moduleIDs(of world: TypeFactsGraph) -> TypeFactsWorldModuleIDs {
			TypeFactsWorldModuleIDs(
				// By text: a label the generator gave an ID and one held by value are one label where their texts are equal.
				modules: world.moduleNames.map { moduleNames.id(of: $0) },
				declarationLocations: world.declarationLocations.map { declarationLocations.id(of: $0) },
				declarations: world.graph.nodes.map { declarations.id(of: $0) },
			)
		}

		/// The module's ID of `property`, which `interner` gave `propertyID`: found by its class.
		mutating func id(of propertyID: PropertyID, interner: ConstructionInterner) -> Int32 {
			properties.id(ofClass: interner.classID(of: propertyID).raw, global: propertyID.raw, hashed: &valuesHashed) { interner.property(propertyID) }
		}

		/// The module's ID of `property`, which no record holds an ID of: found by its value.
		mutating func id(of property: Property) -> Int32 {
			properties.id(ofValue: property, hashed: &valuesHashed)
		}

		mutating func id(of location: Dependency.DeclarationLocation) -> Int32 {
			declarationLocations.id(of: location)
		}

		mutating func id(ofModuleNamed name: String) -> Int32 {
			moduleNames.id(of: name)
		}

		/// The ID `tables` give `label`, which `interner` gave: found by its class, as a world finds it.
		mutating func labelID(of label: LabelID, interner: ConstructionInterner, in tables: inout TypeFactsModuleTables) -> Int32 {
			tables.labels.id(ofClass: interner.classID(of: label).raw, global: label.raw, hashed: &valuesHashed) { interner.label(label) }
		}

		/// The ID `tables` give the label `text`, which no record holds an ID of: found by its text, as a world finds it.
		mutating func labelID(ofText text: String, in tables: inout TypeFactsModuleTables) -> Int32 {
			tables.labels.id(ofValue: text, hashed: &valuesHashed)
		}

		/// The property, location and module name of a module ID, for an observer's descriptions alone.
		func property(_ id: Int32) -> Property {
			properties.values[Int(id)]
		}

		func declarationLocation(_ id: Int32) -> Dependency.DeclarationLocation {
			declarationLocations.values[Int(id)]
		}

		func moduleName(_ id: Int32) -> String {
			moduleNames.values[Int(id)]
		}

		/// How many declarations the module has given IDs.
		var declarationCount: Int32 {
			Int32(declarations.values.count)
		}

		/// The module's IDs, which give no more.
		func frozen() -> TypeFactsModuleIDs {
			TypeFactsModuleIDs(moduleNames: moduleNames.values, declarationLocations: declarationLocations.values, declarations: declarations.values)
		}

		private var moduleNames = TypeFactsInterner<String>()
		private var declarationLocations = TypeFactsInterner<Dependency.DeclarationLocation>()
		private var declarations = TypeFactsInterner<TypeFactsDeclaration>()
	}
}

/// The module ID (`TypeFactsModuleIDs`) of each value and declaration a world gives an ID, by the world's ID: one map per
/// kind, as long as the world's own table of that kind.
struct TypeFactsWorldModuleIDs: Sendable {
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
		// A world numbers its labels in the module's tables (`TypeFactsModuleTables`), so its ID of each is the module's.
		for label in world.labelIDs {
			labels[world.labelTexts[Int(label)]] = IDs(world: label, module: label)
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
