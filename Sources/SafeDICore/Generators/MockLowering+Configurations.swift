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

/// Stage D1, lane D: the `SafeDIMockConfiguration` structs of a module's mocks, lowered from the configuration records of
/// every root's lowering, as `generateMockCode` generates them from the emitter's nodes: one struct per concrete type,
/// from the first record of the type in root order, merged into the code of the mock root of that type, or else into
/// the module's shared configuration code.
extension MockLowering {
	/// The module's configuration code lowered from `roots`' records: each root's code with the configuration of its own
	/// type merged in, in `roots`' order, the module's shared configuration code, `nil` where it has none, and the
	/// declarations whose modules that code imports. `moduleDeclarations` follow the shared configurations at file scope,
	/// in the module's one configuration file, which no rename of a type or a file moves.
	static func configurationCode(
		of roots: [LoweredRoot],
		moduleDeclarations: [String],
		mockConditionalCompilation: String?,
		sendableConfigurationTypeNames: Set<String>,
		publicMockContext: PublicMockContext?,
	) -> (rootedConfigurationCodes: [String?], configurationCode: String?, fulfillers: Set<FulfillerImports.Fulfiller>) {
		// Only the records: the roots' code, the largest text of the module's mocks, is the caller's, which appends each root's
		// own configuration to it in place rather than holding a merged copy beside it.
		let recordsByRoot = roots.map(\.lowered.configurations)
		// A configuration `@Sendable`-typed, as a type a `Sendable` wrapper builds anywhere in the module has, takes
		// `@Sendable` closures (`configurationStruct(amongConfigurationsTypedSendable:tellsWhetherSet:)`); a public mock's, and a public mock's
		// module-level one too (`publicConfigurationDeclarations`).
		let rootedTypeNames = Set(roots.map(\.mockedType.asSource))
		var seenTypeNames = Set<String>()
		var rootedRecords = [String: ConfigurationRecord]()
		var sharedRecords = [(typeName: String, record: ConfigurationRecord)]()
		let rootsInOrder = zip(roots, recordsByRoot).sorted { $0.0.mockedType < $1.0.mockedType }
		let recordsReadingConfiguration = Self.recordsReadingConfiguration(of: recordsByRoot)
		// The declarations the shared file's configurations build, with the mocked type of each root
		// one comes from, as `generateMockCode`'s `recordFulfillers(configuredBy:inMockOf:)` records them.
		var fulfillers = Set<FulfillerImports.Fulfiller>()
		func recordFulfillers(of record: ConfigurationRecord, inMockOf root: LoweredRoot) {
			fulfillers.formUnion(record.fulfillers)
			fulfillers.formUnion([root.mockedTypeFulfiller].compactMap(\.self))
		}
		for (root, records) in rootsInOrder {
			// A public mock's records describe its module-level configurations, which are lowered after these.
			for record in records where record.publicConstruction == nil && seenTypeNames.insert(record.concreteType.asSource).inserted {
				let typeName = record.concreteType.asSource
				// The first record can be of a node that reads no overrides from the configuration, beneath a cycle edge,
				// built the other way from the nodes that read them: the configuration describes those that read them.
				let structRecord = recordsReadingConfiguration[record.concreteType].flatMap { recordReadingConfiguration in
					recordReadingConfiguration.oneWayConstruction?.requirements == record.oneWayConstruction?.requirements ? nil : recordReadingConfiguration
				} ?? record
				if rootedTypeNames.contains(typeName) {
					rootedRecords[typeName] = structRecord
				} else {
					sharedRecords.append((typeName: typeName, record: structRecord))
					recordFulfillers(of: structRecord, inMockOf: root)
				}
			}
		}
		let typeNamesTellingWhetherSet = Self.typeNamesTellingWhetherSet(
			askedOf: recordsByRoot,
			declaredBy: rootedRecords.merging(sharedRecords.map { ($0.typeName, $0.record) }, uniquingKeysWith: { rooted, _ in rooted }),
		)
		func structCode(of record: ConfigurationRecord, named typeName: String) -> String {
			record.configurationStruct(amongConfigurationsTypedSendable: sendableConfigurationTypeNames, tellsWhetherSet: typeNamesTellingWhetherSet.contains(typeName))
		}
		let sharedExtensions = sharedRecords.map { typeName, record in
			(typeName: typeName, structCode: structCode(of: record, named: typeName))
		}
		// Each root's own configuration, which follows its code in its file.
		let rootedConfigurationCodes = roots.map { root in
			let typeName = root.mockedType.asSource
			return rootedRecords[typeName].map { record in
				Self.configurationCode(
					extensions: [(typeName: typeName, structCode: structCode(of: record, named: typeName))],
					publicDeclarations: [],
					mockConditionalCompilation: mockConditionalCompilation,
				).trimmingCharacters(in: .whitespacesAndNewlines)
			}
		}
		// Each construction carries the mocked type of the root whose walk recorded it.
		let publicRecords = rootsInOrder.flatMap { root, records in
			records.compactMap { record in
				record.publicConstruction.map { publicConstruction in
					var publicConstruction = publicConstruction
					publicConstruction.mockedTypeFulfiller = root.mockedTypeFulfiller
					return publicConstruction
				}
			}
		}
		var publicDeclarations = [String]()
		if let publicMockContext {
			let (declarations, publicFulfillers) = Self.publicConfigurationDeclarations(of: publicRecords, context: publicMockContext, sendableConfigurationTypeNames: sendableConfigurationTypeNames)
			publicDeclarations = declarations
			fulfillers.formUnion(publicFulfillers)
		}
		let configurationCode = sharedExtensions.isEmpty && publicDeclarations.isEmpty && moduleDeclarations.isEmpty
			? nil
			: Self.configurationCode(extensions: sharedExtensions, publicDeclarations: publicDeclarations + moduleDeclarations, mockConditionalCompilation: mockConditionalCompilation)
		return (rootedConfigurationCodes: rootedConfigurationCodes, configurationCode: configurationCode, fulfillers: fulfillers)
	}

	/// The types whose configurations tell whether a test set them: those that an internal mock asks, by a record in
	/// `recordsByRoot`, and each whose configuration such a one holds, by the records that `recordsByTypeName` declares the
	/// configurations from. Each type’s fields are looked at once.
	private static func typeNamesTellingWhetherSet(askedOf recordsByRoot: [[ConfigurationRecord]], declaredBy recordsByTypeName: [String: ConfigurationRecord]) -> Set<String> {
		var typeNames = Set<String>()
		var typeNamesToAsk = recordsByRoot.flatMap { records in records.filter(\.tellsWhetherSet).map(\.concreteType.asSource) }
		while let typeName = typeNamesToAsk.popLast() {
			guard typeNames.insert(typeName).inserted, let record = recordsByTypeName[typeName] else { continue }
			GenerationWork.record(record.childFieldSources.count, by: .recordingConfigurationsOfMockTypes)
			typeNamesToAsk.append(contentsOf: record.childFieldSources.compactMap(\.configuredTypeName))
		}
		return typeNames
	}

	/// For each type, the first record, across `recordsByRoot` in the roots' order and each root's records in the order its
	/// walk entered them, of a node that reads its configuration, no edge in `cycleEdges` above it: of one built with the
	/// type's initializer where there is one, else of one built with its hand-written mock, as
	/// `DependencyTreeGenerator.validateConfigurationsAreBuiltOneWay` returns its nodes.
	private static func recordsReadingConfiguration(of recordsByRoot: [[ConfigurationRecord]]) -> [TypeDescription: ConfigurationRecord] {
		var firstRecords = [TypeDescription: (builtWithoutMock: ConfigurationRecord?, builtByMock: ConfigurationRecord?)]()
		for records in recordsByRoot {
			let recordsInWalkOrder = records.compactMap { record in record.oneWayConstruction.map { (record: record, construction: $0) } }
				.sorted { $0.construction.walkOrder < $1.construction.walkOrder }
			for (record, construction) in recordsInWalkOrder where !construction.isBeneathCycleEdge {
				var first = firstRecords[record.concreteType] ?? (builtWithoutMock: nil, builtByMock: nil)
				if record.usesMockInitializer {
					first.builtByMock = first.builtByMock ?? record
				} else {
					first.builtWithoutMock = first.builtWithoutMock ?? record
				}
				firstRecords[record.concreteType] = first
			}
		}
		return firstRecords.compactMapValues { $0.builtWithoutMock ?? $0.builtByMock }
	}

	/// The code that declares each of `extensions`' structs in an extension of its type, then `publicDeclarations`, under the
	/// mock condition.
	private static func configurationCode(
		extensions: [(typeName: String, structCode: String)],
		publicDeclarations: [String],
		mockConditionalCompilation: String?,
	) -> String {
		let body = (extensions.map { "extension \($0.typeName) {\n\($0.structCode)\n}" } + publicDeclarations).joined(separator: "\n\n")
		return if let mockConditionalCompilation {
			"#if \(mockConditionalCompilation)\n\(body)\n#endif\n"
		} else {
			"\(body)\n"
		}
	}
}

extension MockLowering.ConfigurationRecord {
	/// The `SafeDIMockConfiguration` this record describes, nested in an extension of its type: a field per child, one per
	/// default-valued parameter, then the builder that overrides how the type is built, each held in the configuration's storage.
	///
	/// A configuration that tells whether a test set it (`tellsWhetherSet`) reads that from its fields. Where a field can’t
	/// tell, since it holds a default where no test set it, an initializer without such fields comes first, which Swift picks
	/// for a call that names none of them, and the configuration holds whether it was made with the one that takes them
	/// (`ScopeGenerator.publicStructBody(members:tellsWhetherSet:indent:)`).
	// A configuration `@Sendable`-typed, `typeNames` naming the types whose configurations are.
	func configurationStruct(amongConfigurationsTypedSendable typeNames: Set<String>, tellsWhetherSet: Bool) -> String {
		let requiresSendable = typeNames.contains(concreteType.asSource)
		let indent = ScopeGenerator.standardIndent
		let innerIndent = "\(indent)\(ScopeGenerator.standardIndent)"
		let parameterIndent = "\(innerIndent)\(ScopeGenerator.standardIndent)"
		var parameters = [String]()
		var fields = [ConfigurationStorage.Field]()
		// For each field, what says that no test set it, `nil` where the field can’t tell, and what it holds then.
		var unsetTests = [String?]()
		var omittedValues = [String]()
		for (childField, source) in zip(childFields, childFieldSources) {
			// A child's field in a configuration `@Sendable`-typed is `@Sendable`, proven `Sendable` (`configurationField`).
			let (typeSource, defaultValue, isProvenSendable) = if requiresSendable, let sendableForm = childField.sendableForm {
				(sendableForm.typeSource, sendableForm.defaultValue, sendableForm.configuredTypeName.map(typeNames.contains) ?? true)
			} else {
				(childField.typeSource, childField.defaultValue, false)
			}
			parameters.append("\(parameterIndent)\(childField.name): \(typeSource) = \(defaultValue)")
			fields.append(ConfigurationStorage.Field(
				name: childField.name,
				typeSource: typeSource,
				parameterTypeSource: typeSource,
				accessPrefix: "",
				documentation: nil,
				isProvenSendable: isProvenSendable,
			))
			unsetTests.append(source.configuredTypeName != nil ? "\(childField.name).\(ReservedName.mockConfigurationIsUnsetPropertyName)" : defaultValue == "nil" ? "\(childField.name) == nil" : nil)
			omittedValues.append(defaultValue)
		}
		for defaultField in defaultFields {
			let (parameter, field) = requiresSendable
				? defaultField.sendableConfigurationParameter(indent: parameterIndent)
				: defaultField.configurationParameter(indent: parameterIndent)
			parameters.append(parameter)
			fields.append(field)
			unsetTests.append(nil)
			omittedValues.append(defaultField.omittedValue(requiresSendable: requiresSendable))
		}
		let builderType = "(\(requiresSendable ? "@Sendable " : "")\(concreteBuilderClosureType))?"
		parameters.append("\(parameterIndent)_ \(ReservedName.configurationBuilderPropertyName): \(builderType) = nil")
		fields.append(ConfigurationStorage.Field(
			name: ReservedName.configurationBuilderPropertyName,
			typeSource: builderType,
			parameterTypeSource: builderType,
			accessPrefix: "",
			documentation: Self.builderDocumentation,
			isProvenSendable: requiresSendable,
		))
		unsetTests.append("\(ReservedName.configurationBuilderPropertyName) == nil")
		omittedValues.append("nil")
		let holdsFieldThatCannotTell = tellsWhetherSet && unsetTests.contains(nil)
		let mayHoldSetValue = ReservedName.mockConfigurationMayHoldSetValuePropertyName
		let storage = ConfigurationStorage(fields: fields + (holdsFieldThatCannotTell ? [ConfigurationStorage.Field(name: mayHoldSetValue, typeSource: "Bool", parameterTypeSource: "Bool", accessPrefix: "private ", documentation: nil, isProvenSendable: true)] : []))
		// A configuration built in a `@Sendable` function whose every field is proven `Sendable` is `nonisolated` and
		// `Sendable`, so a `@Sendable nonisolated` function can take it and read its members in a module whose
		// declarations default to the main actor. A plain configuration keeps the module's isolation: its default
		// expressions may read main-actor state, which SafeDI cannot see and a `nonisolated` initializer could not read. So an
		// actor's `mock()` there cannot read a plain configuration, a deliberate gap (issue 661; the actor cell of
		// `SafeDIToolMockSendableConfigurationIsolationTests` says the same).
		let isSendable = requiresSendable && fields.allSatisfy(\.isProvenSendable)
		var lines = [
			"\(indent)/// Configuration for how this type is constructed within a mock tree.",
			isSendable
				? "\(indent)nonisolated struct \(ScopeGenerator.mockConfigurationStructName): Sendable {"
				: "\(indent)struct \(ScopeGenerator.mockConfigurationStructName) {",
		]
		for takesFieldsThatCannotTell in holdsFieldThatCannotTell ? [false, true] : [true] {
			let isTaken = unsetTests.map { takesFieldsThatCannotTell || $0 != nil }
			lines.append("\(innerIndent)init(")
			lines.append(zip(parameters, isTaken).filter(\.1).map(\.0).joined(separator: ",\n"))
			lines.append("\(innerIndent)) {")
			let values = fields.indices.map { isTaken[$0] ? fields[$0].name : omittedValues[$0] }
			lines.append(contentsOf: storage.initialization(to: values + (holdsFieldThatCannotTell ? ["\(takesFieldsThatCannotTell)"] : []), indent: parameterIndent))
			lines.append("\(innerIndent)}")
			lines.append("")
		}
		lines.append(contentsOf: storage.readers(indent: innerIndent))
		if tellsWhetherSet {
			let tests = unsetTests.compactMap(\.self) + (holdsFieldThatCannotTell ? ["!\(mayHoldSetValue)"] : [])
			lines.append("\(innerIndent)/// Whether it overrides nothing, as where a test leaves it out.")
			lines.append("\(innerIndent)var \(ReservedName.mockConfigurationIsUnsetPropertyName): Bool { \(tests.joined(separator: " && ")) }")
		}
		lines.append("")
		lines.append(contentsOf: storage.declarations(indent: innerIndent))
		lines.append("\(indent)}")
		return lines.joined(separator: "\n")
	}

	/// The documentation of the builder a configuration holds.
	private static let builderDocumentation = "Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used."
}

extension MockLowering.ConfigurationRecord.ChildFieldSource {
	/// The type whose configuration the field is; `nil` for any other field.
	fileprivate var configuredTypeName: String? {
		switch self {
		case let .built(_, hasConfiguration, _, concreteType, _, _):
			hasConfiguration ? concreteType.asSource : nil
		case .spelled:
			nil
		}
	}
}

extension MockLowering.DefaultField {
	/// What a configuration holds for the field where its initializer doesn’t take it.
	func omittedValue(requiresSendable: Bool) -> String {
		isAutoclosure || requiresSendable && !isClosureType ? "{ \(ScopeGenerator.autoclosureDefault(defaultExpression)) }" : defaultExpression
	}

	// A default-valued field of a configuration `@Sendable`-typed.
	/// The field's parameter of a configuration `@Sendable`-typed, at `indent`, and the field its storage holds: a closure
	/// `@Sendable` at its top, or, for any other value, a `@Sendable` closure that returns it, which the construction calls
	/// (`ScopeGenerator.generateConfigurationStruct`).
	func sendableConfigurationParameter(indent: String) -> (parameter: String, field: ConfigurationStorage.Field) {
		let field = { (typeSource: String, parameterTypeSource: String) in
			ConfigurationStorage.Field(
				name: label,
				typeSource: typeSource,
				parameterTypeSource: parameterTypeSource,
				accessPrefix: "",
				documentation: nil,
				isProvenSendable: true,
			)
		}
		if isClosureType, !isAutoclosure {
			let closureSendable = valueTypeDescription.isSendableFunction ? "" : "@Sendable "
			return (
				parameter: "\(indent)\(label): \(closureSendable)@escaping \(valueTypeSource) = \(defaultExpression)",
				field: field("\(closureSendable)\(valueTypeSource)", "\(closureSendable)@escaping \(valueTypeSource)"),
			)
		} else {
			return (
				parameter: "\(indent)\(label): @autoclosure @escaping @Sendable () -> \(valueTypeSource) = \(ScopeGenerator.autoclosureDefault(defaultExpression))",
				field: field("@Sendable () -> \(valueTypeSource)", "@escaping @Sendable () -> \(valueTypeSource)"),
			)
		}
	}
}
