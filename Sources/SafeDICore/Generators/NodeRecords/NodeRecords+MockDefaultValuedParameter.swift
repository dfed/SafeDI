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

// The mock kind `mockDefaultValuedParameter`: a node whose construction takes a parameter with a default value, which a
// mock holds as a field of the type's configuration and the node's construction reads.
extension NodeRecords {
	/// The site of each argument of `construction` a call a mock writes passes a value no record makes for, in the order of
	/// the arguments, each site once. An argument a dependency of `dependencies` fulfills is that dependency's read, an
	/// argument a dependency's label names without fulfilling it is passed that dependency, as the mock's walk passes it
	/// (`argumentsPassedDependencyOfTheirLabel(of:given:)`), one without a default no dependency's label names is passed
	/// the value of its own name (`argumentsPassedTheirOwnName(of:given:)`), a default-valued one no dependency's label
	/// names is a field of the node's configuration (`mockConfigurationFieldArguments(of:in:)`) or left to its default
	/// (`Initializer.Argument.isLeftToItsDefault`), and the one other has a site: a `@Sendable` `@autoclosure`, which the
	/// walk passes a local the node's parent reads the configuration into, a site the records lift where the node starts
	/// an extraction of its own (`startsSendableAutoclosureExtraction(_:in:)`).
	static func sitesOfValuesNoRecordMakes(_ construction: Initializer, given dependencies: [Dependency]) -> [NodeRecordRefusalSite] {
		var sites = [NodeRecordRefusalSite]()
		for site in construction.arguments.compactMap({ site(ofValueNoRecordMakes: $0, given: dependencies) }) where !sites.contains(site) {
			sites.append(site)
		}
		return sites
	}

	/// The site of `argument` where a call passes it a value no record makes, and `nil` where a record makes its value.
	private static func site(ofValueNoRecordMakes argument: Initializer.Argument, given dependencies: [Dependency]) -> NodeRecordRefusalSite? {
		guard MockLowering.dependency(passedTo: argument, among: dependencies) == nil, argument.hasDefaultValue else { return nil }
		return !argument.isLeftToItsDefault && MockLowering.isSendableAutoclosure(argument.typeDescription) ? .sendableAutoclosureArgument : nil
	}

	/// The arguments of `construction`, the function that builds a node of a type with `dependencies` in a mock, that a
	/// dependency's label names without fulfilling it, each with that dependency and its position among the arguments the
	/// call passes, in the function's order: the mock's walk passes an argument the dependency of its label, whatever its
	/// type (`MockLowering.dependency(passedTo:among:)`), as a hand-written mock that takes `shared: Shared? = nil` beside
	/// `@Received let shared: Shared` is passed the received value. The positions count as
	/// `mockConfigurationFieldArguments(of:builtBy:)` counts them.
	static func argumentsPassedDependencyOfTheirLabel(of construction: Initializer?, given dependencies: [Dependency]) -> [(position: Int, argument: Initializer.Argument, dependency: Dependency)] {
		guard let construction else { return [] }
		// The first dependency of each label, as the walk takes it, looked up by label: searching every dependency for each
		// argument would make a type of many dependencies quadratic.
		var dependencyByLabel = [String: Dependency]()
		for dependency in dependencies where dependencyByLabel[dependency.property.label] == nil {
			dependencyByLabel[dependency.property.label] = dependency
		}
		var passed = [(position: Int, argument: Initializer.Argument, dependency: Dependency)]()
		var position = 0
		for argument in construction.arguments {
			if let dependency = dependencyByLabel[argument.innerLabel] {
				if !argument.isFulfilled(by: dependency) {
					passed.append((position: position, argument: argument, dependency: dependency))
				}
				position += 1
			} else if !argument.hasDefaultValue || !argument.isLeftToItsDefault {
				position += 1
			}
		}
		return passed
	}

	/// The arguments of `construction`, the function that builds a node of a type with `dependencies` in a mock, without a
	/// default value that no dependency's label names, each with its position among the arguments the call passes, in the
	/// function's order: each is passed the value of its own name, as a fill's call of a hand-written mock passes it
	/// (`Initializer.createHandWrittenMockArgumentList`). Such an argument takes a dependency only an `#if` clause the
	/// build does not select declares, in a build that compiles no generated mock, since
	/// `DependencyTreeGenerator.validateHandWrittenMocksTakeOnlyFulfilledParameters` reports it in every other build: the
	/// mock is inside the mock condition the build leaves inactive, so no compiler reads the call. The mock's walk reads a
	/// member of the node's override there, which no override has; the records write the fill's form instead, a
	/// difference from the walk that only a run leaving the mock condition inactive shows. The positions count
	/// as `mockConfigurationFieldArguments(of:builtBy:)` counts them.
	static func argumentsPassedTheirOwnName(of construction: Initializer?, given dependencies: [Dependency]) -> [(position: Int, argument: Initializer.Argument)] {
		guard let construction else { return [] }
		let dependencyLabels = Set(dependencies.map(\.property.label))
		var passed = [(position: Int, argument: Initializer.Argument)]()
		var position = 0
		for argument in construction.arguments {
			if dependencyLabels.contains(argument.innerLabel) {
				position += 1
			} else if !argument.hasDefaultValue {
				passed.append((position: position, argument: argument))
				position += 1
			} else if !argument.isLeftToItsDefault {
				position += 1
			}
		}
		return passed
	}

	/// The arguments of the function that builds `declaration`'s node in a mock whose values are fields of the node's
	/// configuration: each default-valued one no dependency's label names that the call does not leave to its default, with
	/// its position among the arguments the call passes, in the function's order. An argument a dependency's label names is
	/// passed that dependency (`argumentsPassedDependencyOfTheirLabel(of:given:)`). A node with such a field is configured,
	/// though it builds no child, and is always built in a function of its own, as the mock's walk builds it. Read from
	/// the world, which finds them once per scope and construction (`MockConfigurationFieldArgumentColumn`).
	static func mockConfigurationFieldArguments(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> [(position: Int, argument: Initializer.Argument)] {
		world.mockConfigurationFieldArguments(of: declaration)
	}

	/// Whether evaluating `argument`'s default again makes a value no one can tell from the first: `nil` for an optional, a
	/// `true` or `false` for a `Bool`, an integer for an integer type or a floating-point type, a floating-point literal for
	/// a floating-point type, each perhaps negated, and a string with no interpolation for a `String`, or such a literal an
	/// `@autoclosure` of one of those types returns. A literal of any other type calls that type's initializer, which may
	/// have a side effect.
	static func defaultValueIsTheSameOnEveryEvaluation(of argument: Initializer.Argument) -> Bool {
		// A configuration's field always has a default (`mockConfigurationFieldArguments(of:in:)`).
		var parser = Parser(argument.defaultValueExpression ?? "")
		let expression = ExprSyntax.parse(from: &parser)
		let unsignedExpression = expression.as(PrefixOperatorExprSyntax.self).flatMap { $0.operator.tokenKind == .prefixOperator("-") ? $0.expression : nil } ?? expression
		switch argument.typeDescription.autoclosureValueType ?? argument.typeDescription {
		case .optional:
			return expression.is(NilLiteralExprSyntax.self)
		case let .simple(name, generics) where generics.isEmpty && name == "Bool":
			return expression.is(BooleanLiteralExprSyntax.self)
		case let .simple(name, generics) where generics.isEmpty && name == "String":
			return expression.as(StringLiteralExprSyntax.self)?.segments.allSatisfy { $0.is(StringSegmentSyntax.self) } == true
		case let .simple(name, generics) where generics.isEmpty && Self.integerTypeNames.contains(name):
			return unsignedExpression.is(IntegerLiteralExprSyntax.self)
		case let .simple(name, generics) where generics.isEmpty && Self.floatingPointTypeNames.contains(name):
			return unsignedExpression.is(IntegerLiteralExprSyntax.self) || unsignedExpression.is(FloatLiteralExprSyntax.self)
		case .any, .array, .attributed, .closure, .composition, .dictionary, .implicitlyUnwrappedOptional, .metatype, .nested, .simple, .some, .tuple, .unknown, .variadic, .void:
			return false
		}
	}

	/// Whether every construction of `declaration` evaluates `argument`'s default, where the node's configuration leaves its
	/// field unset, so that a configuration made again evaluates it no more often than the one `mock()` makes: a public
	/// mock's configuration holds the field of a default whose value is not optional, an `@autoclosure`'s closure among
	/// them, as an optional, `nil` unless set, and the construction function evaluates the default where it is `nil`
	/// (`MockLowering.DefaultField.publicValueType`). A field whose value is optional holds the default the configuration
	/// evaluated when it was made. Any other mock's configuration stores an `@autoclosure`'s field, and in a configuration
	/// `@Sendable`-typed every field that is no function, as a closure that returns the default, which the construction
	/// calls (`mockConfigurationStoresAsClosure(_:storesFieldsAsClosures:)`).
	static func mockConfigurationFieldEvaluatesItsDefaultOnEveryConstruction(_ argument: Initializer.Argument, of declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> Bool {
		if world.mockRootNames.publicMock != nil {
			!argument.typeDescription.strippingEscaping.isOptional
		} else {
			mockConfigurationStoresAsClosure(argument, storesFieldsAsClosures: world.mockRootNames.sendableConfigurationTypeNames.contains(world.scope(of: declaration).instantiable.concreteInstantiable.asSource))
		}
	}

	private static let integerTypeNames: Set<String> = ["Int", "Int8", "Int16", "Int32", "Int64", "UInt", "UInt8", "UInt16", "UInt32", "UInt64"]
	private static let floatingPointTypeNames: Set<String> = ["Double", "Float"]

	/// The fields of the configuration of a node of `instantiable` built by `construction`, as
	/// `mockConfigurationFieldArguments(of:in:)` reads them, from no world: what the module's actor fold reads of a
	/// declaration (`TypeFactsActorFold`).
	static func mockConfigurationFieldArguments(of instantiable: Instantiable, builtBy construction: TypeFactsConstruction) -> [(position: Int, argument: Initializer.Argument)] {
		// Each argument is asked only of the dependencies of its label: asked of every dependency, a type that takes many
		// compared every argument with every dependency, on every ask of each of its nodes.
		let dependenciesByLabel = Dictionary(grouping: instantiable.dependencies, by: \.property.label)
		var fieldArguments = [(position: Int, argument: Initializer.Argument)]()
		var position = 0
		for argument in mockConstructionFunction(of: instantiable, builtBy: construction)?.arguments ?? [] {
			let dependenciesOfLabel = dependenciesByLabel[argument.innerLabel] ?? []
			GenerationWork.record(dependenciesOfLabel.count, by: .askingConfigurationFieldArgument)
			if !dependenciesOfLabel.isEmpty {
				// The walk passes the dependency of the argument's label, whatever its type (`MockLowering.dependency(passedTo:among:)`).
				position += 1
			} else if !argument.hasDefaultValue {
				// Passed the value of its own name (`argumentsPassedTheirOwnName(of:given:)`).
				position += 1
			} else if !argument.isLeftToItsDefault {
				fieldArguments.append((position: position, argument: argument))
				position += 1
			}
		}
		return fieldArguments
	}

	/// What a construction is passed for `argument`, a field of the configuration `configuration` reads
	/// (`mockConfigurationFieldArguments(of:in:)`): the field, or, where the field is a closure, a call of it, once where
	/// the node is built. The field is a closure for an `@autoclosure` parameter, and for every value that is no function
	/// where the configuration takes the `Sendable` form (`storesFieldsAsClosures`), as the mock's walk reads it.
	/// A public mock's construction function takes an `@autoclosure` field as the optional closure its configuration stores
	/// and calls it where it builds the type (`isReadByPublicConstructionFunction`), so the field is read, not called,
	/// unless the configuration's `Sendable` form stores it behind a closure of its own, as the walk reads it.
	static func mockConfigurationFieldValue(of argument: Initializer.Argument, readFrom configuration: ValuePath, storesFieldsAsClosures: Bool, isReadByPublicConstructionFunction: Bool = false) -> ValuePath {
		let storesAsClosure = if isReadByPublicConstructionFunction {
			publicMockConfigurationStoresAsClosure(argument, storesFieldsAsClosures: storesFieldsAsClosures)
		} else {
			mockConfigurationStoresAsClosure(argument, storesFieldsAsClosures: storesFieldsAsClosures)
		}
		return if storesAsClosure {
			.call(argument.label, of: configuration, arguments: [], argumentsWrapper: nil)
		} else {
			.member(argument.label, of: configuration)
		}
	}

	/// Whether a configuration stores the field `argument` as a closure a construction calls
	/// (`mockConfigurationFieldValue(of:readFrom:storesFieldsAsClosures:)`).
	static func mockConfigurationStoresAsClosure(_ argument: Initializer.Argument, storesFieldsAsClosures: Bool) -> Bool {
		let typeDescription = argument.typeDescription.strippingEscaping
		return typeDescription.autoclosureValueType != nil || storesFieldsAsClosures && !typeDescription.isClosure
	}

	/// Whether a public mock's configuration stores the field `argument` behind a closure its construction function's
	/// caller calls: only in the `Sendable` form, which stores every value that is no function, an `@autoclosure` field's
	/// optional closure included, behind a `@Sendable` closure. The plain form stores an `@autoclosure` field as the
	/// optional closure the construction function takes.
	static func publicMockConfigurationStoresAsClosure(_ argument: Initializer.Argument, storesFieldsAsClosures: Bool) -> Bool {
		let typeDescription = argument.typeDescription.strippingEscaping
		return storesFieldsAsClosures && (typeDescription.autoclosureValueType != nil || !typeDescription.isClosure)
	}
}
