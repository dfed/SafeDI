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

extension MockLowering {
	/// The statements of the mock of `instantiable`, written from the bodies of the module's types, and what its file imports
	/// for them; `nil` where `types` holds no root of it.
	/// - Throws: Where a type's function needs a value that `mock()` neither takes nor makes.
	static func typeBodyStatements(of instantiable: Instantiable, from types: MockTypeBodies, bindings: RootBindings) throws -> (statements: RootStatements, fulfillers: Set<FulfillerImports.Fulfiller>)? {
		guard let position = types.root(of: instantiable) else { return nil }
		let module = types.module
		let reads = types.reads(ofRoot: module.roots[position], attributes: instantiable.mockAttributes)
		try reads.throwMissingValue(in: module, root: instantiable)
		let form = MockTypeCodeForm(of: types)
		var lines = [String]()
		var moduleEnteredPlacesUse: MockEnteredPlacesUse?
		let formsOfPlaces = Set(reads.functions.filter { types.places.takesPlaces[$0.body] }.map { types.places.form(ofBody: $0.body) })
		if !formsOfPlaces.isEmpty {
			var use = types.enteredPlacesUse
			use.forms = formsOfPlaces
			moduleEnteredPlacesUse = use
			lines = [MockEnteredPlacesDeclarationForm.plain, .sendableBesidePlain].filter(formsOfPlaces.contains).map { "\(TypeKeyBody.rootStatementIndentation)let \($0.noneEnteredName) = \($0.enteredTypeName)(\(ReservedName.mockEnteredConfigurationMemberName): ())" }
		}
		let statements = try RootCode(of: reads, in: module, writtenAs: form).statements()
		if !statements.isEmpty {
			lines.append(GeneratedCode.lines(statements).spelled())
		}
		if let observer = NodeRecordsObservation.observer {
			var report = NodeRecordsReport(root: instantiable.concreteInstantiable.asSource, refusal: nil, everyRefusal: [], isLaidOutFromNodeRecords: true, differences: [], recordCount: reads.functions.count, treeForcers: [])
			report.isMockRoot = true
			observer(report)
		}
		return (
			(
				statements: lines.joined(separator: "\n"),
				surface: types.configurations.surface(ofRoot: position, in: module, places: types.places),
				bindings: bindings,
				calledHomeRows: types.calledHomes(of: reads),
				homeClaims: nil,
				callsOwnHome: false,
				moduleEnteredPlacesUse: moduleEnteredPlacesUse,
			),
			types.fulfillers(of: reads),
		)
	}
}

extension MockLowering.RootSignature {
	/// The signature with the overrides of what `instantiable` itself instantiates and nothing can build bound under their
	/// own names. A name apart keeps such a binding from a function nested beneath another declaration of its label, which
	/// hides it there; a function written from the bodies takes the value as a parameter where it declares the label itself.
	func bindingOverridesReadByNoNestedFunction(of instantiable: Instantiable) -> Self {
		let instantiated = Set(instantiable.dependencies.filter(\.source.isInstantiated).map(\.property))
		var signature = self
		for override in onlyIfAvailableOverrides where instantiated.contains(override.receivedProperty) && unavailableDependencyOverrideNames[override.receivedProperty] != nil {
			signature.unavailableDependencyOverrideNames[override.receivedProperty] = override.name
		}
		return signature
	}
}

extension RootReads {
	/// - Throws: Where some function the root reaches needs a value that no call hands it: the first, in the order the
	///   functions are reached.
	func throwMissingValue(in module: TypeBodies, root: Instantiable) throws {
		for (index, function) in functions.enumerated() where function.sharedName == nil {
			let body = module.bodies[function.body]
			for (row, held) in body.rows.enumerated() where held.isRequired && !rows[self.index(ofRow: Int32(row), in: index)].exists {
				throw missingValue(held, of: body, in: module, root: root)
			}
			for call in body.calls where !call.isInPlace && functions[self.function(ofBody: call.body)].sharedName != nil {
				let called = module.bodies[Int(call.body)]
				for (row, held) in called.rows.enumerated() where held.isRequired && !form(of: call.answers[row], given: call.forms[row], in: index).contains(.exists) {
					throw missingValue(held, of: called, in: module, root: root)
				}
			}
		}
	}

	private func missingValue(_ row: TypeBody.Row, of body: TypeBody, in module: TypeBodies, root: Instantiable) -> DependencyTreeGenerator.DependencyTreeGeneratorError {
		.notLaidOut(.mockValueMissing(value: module.values[Int(row.value)].property.asSource, type: body.scope.instantiable.concreteInstantiable.asSource), root: root)
	}
}
