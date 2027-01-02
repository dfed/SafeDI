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

/// The parameters a mock root's `mock()` takes, before the labels of flat parameters that collide are
/// named apart. `generateMockRootCode` emits them; `DependencyTreeGenerator.mockRequirements(forTypeNamed:)`
/// reports them.
struct MockRootParameters {
	/// The names of the mock's tree the parameters were classified from.
	let treeNames: ScopeGenerator.MockTreeNames
	/// The name of each child the mock root builds, by label and property type: its label,
	/// unless a sibling or a `@Forwarded` or default-valued parameter of `mock()` shares the label. See
	/// `disambiguatePropertyLabels`.
	let rootLabelMap: [String: [TypeDescription: String]]
	/// The mocked type's `@Forwarded` dependencies, in the order they are parameters of `mock()`.
	let forwardedDependencies: [Dependency]
	/// The default of each of `forwardedDependencies` that has one, by label: the default `rootConstructionInitializer`
	/// gives the parameter of its label, else the hand-written mock of its type.
	let forwardedParameterDefaults: [String: ForwardedParameterDefault]
	/// The initializer the mock constructs the mocked type with: its hand-written mock when it has one.
	let rootConstructionInitializer: Initializer?
	/// The non-dependency parameters of `rootConstructionInitializer` that have defaults.
	let rootDefaultParameters: [RootDefaultParameter]
	/// The received properties the mock cannot build, as the caller of `mock()` provides them: by value.
	let flatReceivedProperties: [Property]
	/// The hand-written mock each of `flatReceivedProperties` whose type has one defaults to.
	let flatReceivedParameterMockDefaults: [Property: FlatParameterMockDefault]
	/// The received properties every receiver receives only if available and nothing in the mock provides, and
	/// `unavailableDependencyOverrideProperties`.
	let onlyIfAvailableReceivedProperties: [Property]
	/// The properties instantiated only if available that nothing fulfills (`ScopeGenerator.MockTreeNames.unavailableDependencyProperties`)
	/// that `mock()` takes an override of, which the type that declares one binds it from: each but one of the label and
	/// type of a value `mock()` already takes, which stays `nil`, since that value is another declaration's.
	let unavailableDependencyOverrideProperties: Set<Property>
	/// For an internal mock, those of `onlyIfAvailableReceivedProperties` that only the calls of other modules' public mocks
	/// in its tree receive, whose overrides are named apart from the builders and the flat received parameters. Empty for a
	/// public mock, which takes them as parameters that the others are named apart from.
	let onlyIfAvailableReceivedPropertiesOnlyPublicMockCallsReceive: Set<Property>
	/// The `@Instantiated` dependencies, of the mocked type and of the types in its tree, that no node builds, but those a
	/// builder of `seamMockBuilders` builds.
	let flatUncoveredParameters: [UncoveredParameter]
	/// The `@Instantiated` dependencies, of the mocked type and of the types in its tree, that no node builds, each named.
	let uncoveredParameters: [UncoveredParameter]
	/// For the internal mock of a type that generates its dependency tree, the builders `mock()` takes in place of the
	/// parameters of the places they build (`ScopeGenerator.seamMockBuilders(of:otherParameterLabels:builderFunctionNames:namesBoundInTheTree:)`).
	let seamMockBuilders: [SeamMockBuilder]
	/// The builder `mock()` takes for each family, as the records of its calls read it, where `seamMockBuilders` are the
	/// ones the driver made once for the root's one filled call (`SharedFilledCallBuilders.buildersByFamily`).
	var filledCallBuildersByFamilyOfSharedCall: [MockFilledCallBuilder.Family: MockFilledCallBuilder]?
	/// The lazily instantiated dependencies the tree receives and the mock cannot build.
	let lazilyInstantiatedReceivedProperties: [Property]
	/// The `LazilyInstantiated`, among `lazilyInstantiatedReceivedProperties`, that each entry of
	/// `flatReceivedProperties` or `onlyIfAvailableReceivedProperties` is the instance of, for the entries whose label
	/// and type a forwarded property of the mocked type has. Such an entry is named after its `LazilyInstantiated`,
	/// and no receive of the forwarded property is passed it.
	let lazilyInstantiatedPropertyByInstanceBesideForwardedProperty: [Property: Property]
	/// For a public mock, the wrapper it takes in place of each entry of `flatReceivedProperties` or
	/// `onlyIfAvailableReceivedProperties` that is the instance of a `LazilyInstantiated` or `SendableLazilyInstantiated`
	/// its tree receives (`publicMockWrapperParameters(…)`), keyed by that entry. Empty for an internal mock.
	let publicMockWrapperParameterByInstance: [Property: Property]
	/// The properties only the calls of other modules' public mocks in the tree receive that the mock takes no
	/// parameter or override for (`receivedOnlyByPublicMockCallsLeftOut`).
	let receivedOnlyByPublicMockCallsLeftOut: Set<Property>
	/// `ScopeGenerator.typesDeclaredEscaping` of the mock root.
	let typesDeclaredEscaping: Set<TypeDescription>
	/// For a public mock, the builders `mock()` takes (`ScopeGenerator.mockBuilders`); `nil` for a mock that takes none.
	let mockBuilders: DependencyTreeGenerator.ShapedBuilders?

	struct RootDefaultParameter {
		let label: String
		let typeSource: String
		let defaultExpression: String
		/// The parameter's type, without `@escaping`.
		let typeDescription: TypeDescription
	}

	/// A builder the internal mock of a type that generates its dependency tree takes for one hole type in one family, as
	/// the type's readable initializer does: the builder a person writes, which the builder function of each type that
	/// instantiates a place of it calls once per build, or builds the place's wrapper around, as the type's own tree calls
	/// the builder its initializer takes. The mock builds every seam inline, so it hands no struct on. An internal mock whose
	/// tree calls other modules' public mocks takes one too for each hole type and family those calls pass up, as its
	/// production tree's initializer takes one, which the calls are handed.
	struct SeamMockBuilder: Sendable {
		/// The parameter's label.
		let label: String
		/// The name the body calls the builder by: `label`, or a name apart where a binding of the tree has the label.
		var internalName: String
		let family: Family
		/// The uncovered dependencies the builder builds, which `mock()` takes no parameter for.
		let places: [UncoveredParameter]
		/// The places inside the fills of the tree's calls of other modules' public mocks the builder builds (`FillPlace`).
		let fillPlaces: [FillPlace]
		/// The received properties under which the tree's calls of other modules' public mocks pass a builder of the same
		/// hole type and family up, in any form, which `mock()` takes no parameter for: the calls are handed this builder,
		/// or, where a call's form takes a value this builder does not, an adapter of it (`adapters`).
		let passedUpProperties: [Property]
		/// The parameter's type, the type the twin's builder of these places and of the places the calls pass up takes
		/// from a person.
		let parameterType: TypeDescription
		/// The adapters of the builder to the passed-up properties whose form takes a value it does not take.
		var adapters = [PassedUpAdapter]()
		/// The builders of the tree's calls of other modules' public mocks of this builder's hole type and family whose
		/// places a call fills (`FilledCall`), in the order the calls are generated: each call hands the called builder's
		/// struct from this builder, or, where `mock()` takes it optional and is passed `nil`, from its fills.
		var filledCallBuilders = [FilledCallBuilder]()
		/// Whether `mock()` takes the builder optional, `= nil`: a call fills every place of its hole type and family, and
		/// keeps its fills where the builder is `nil`.
		var isOptional = false

		/// A builder of a call of another module's public mock whose places the call fills.
		struct FilledCallBuilder: Sendable {
			/// The generator of the call, or, where the builders are read from the root's world, which holds no generator,
			/// the call's scope record (`FilledFamily.families(ofCallsFillingEveryBuilder:)`), which no reader looks a call up by.
			let call: ObjectIdentifier
			/// The called builder's label.
			let label: String
		}

		/// A local `mock()` binds before its tree, the builder adapted to a call that passes it up in a form that takes a
		/// value, `T.ForwardedProperties`, where the builder takes nothing: the call is handed the adapter, which calls
		/// the builder and drops the value.
		struct PassedUpAdapter {
			/// The passed-up property the adapter stands in for.
			let property: Property
			/// The name `mock()` binds the adapter under.
			let name: String
			/// The adapter's type, as the call passes the builder up, `@Sendable` where a `@Sendable` function captures it.
			let typeDescription: TypeDescription
		}

		/// A builder a call of another module's public mock passes up, which the mock takes as one of its own builders.
		struct PassedUpBuilder {
			let family: Family
			/// The builders of the called mocks the passed-up property stands for, each with what its mock's builders reach.
			let calledBuilders: [(builder: SeamSignature.Builder, calledBuilders: CalledBuilders)]

			/// The properties of the places the called builders reach, in the order of the calls and of each called mock's
			/// holes, which decide, with the mock's own places, the form of a builder that takes the calls' builders where
			/// they pass it up in other forms.
			var placeProperties: [Property] {
				calledBuilders.flatMap { called in
					called.calledBuilders.holesOfItsHoleTypeReached(by: called.builder).map(\.property)
				}
			}
		}

		/// The type a seam's builder of the places of `placeProperties` in `family` takes from a person
		/// (`DependencyTreeGenerator.builderForm(ofPlaceProperties:)`): a closure that takes nothing and returns what the
		/// builder builds, as the first place spells it, `@Sendable` in the `@Sendable` family, or, where every place is an
		/// instantiator, the `Builder` of its wrapper.
		static func parameterType(ofPlaceProperties placeProperties: [Property], in family: Family) -> TypeDescription {
			DependencyTreeGenerator.readableBuilderType(
				of: DependencyTreeGenerator.builderForm(ofPlaceProperties: placeProperties),
				returning: placeProperties.first?.typeDescription.builtTypeOfWrapper ?? family.holeType.builtType,
				isSendable: family.isSendable,
			)
		}

		/// A hole type, and whether its places are built inside a `@Sendable` function or held in a `Sendable` wrapper,
		/// whose builder the seam takes in its `@Sendable` family.
		struct Family: Hashable, Sendable {
			let holeType: SeamSignature.HoleType
			let isSendable: Bool
			/// Whether the builder is `@Sendable` only because a `@Sendable` builder function of the mock captures it: the mocks
			/// the tree calls take it as a plain one, so it has the plain builder’s label.
			let isLabeledPlain: Bool

			init(holeType: SeamSignature.HoleType, isSendable: Bool, isLabeledPlain: Bool = false) {
				self.holeType = holeType
				self.isSendable = isSendable
				self.isLabeledPlain = isLabeledPlain
			}

			/// The family of a place inside a fill (`FillPlace`): the `@Sendable` one where the place is bound inside a
			/// `@Sendable` function or held in a `Sendable` wrapper, as for a place of the type's own tree.
			init(of fillPlace: FillPlace) {
				let property = fillPlace.dependency.property
				self.init(
					holeType: SeamSignature.HoleType(instantiatedType: fillPlace.dependency.asInstantiatedType.spelledCanonically, builtType: property.typeDescription.builtTypeOfWrapper.spelledCanonically),
					isSendable: fillPlace.isInsideSendableFunction || property.propertyType.isSendable,
				)
			}
		}
	}

	struct UncoveredParameter: Sendable {
		/// The dependency's property.
		let property: Property
		/// The parameter's name, the dependency's label unless it is named apart from another name in scope.
		let label: String
		/// The type of the value the caller passes, which `mock()` spells as the parameter's type unless
		/// `isSendableAutoclosure`.
		let typeSource: String
		/// The type the dependency instantiates, which no `@Instantiable` declaration fulfills.
		let instantiatedType: TypeDescription
		/// Whether `mock()` takes the parameter as `@autoclosure @escaping @Sendable () -> T`, because a type
		/// built inside a `@Sendable` builder function instantiates the dependency: that function cannot
		/// capture the value when its type is not `Sendable`, and SafeDI cannot tell whether it is, so each
		/// type that instantiates the dependency calls the closure where it is built
		/// (`sendableAutoclosureBindings(for:parameters:indent:)`), which creates the value once per
		/// construction, as production does. The caller still passes a value.
		let isSendableAutoclosure: Bool
		/// The types that create the dependency, each once (`typesCreatingDependencies`).
		let creatingTypes: [TypeDescription]
		/// Whether the name could be the property's label for all SafeDI knows
		/// (`MockTreeNames.UncoveredDependency.mayBeReadUnderItsLabel`).
		let mayBeReadUnderItsPropertysLabel: Bool

		/// The lines that document, above `mock()`, a parameter whose one value is handed to several types that each
		/// create the dependency in the app, and one whose name holds its type for want of an answer; none for another
		/// parameter that one type creates. A `@Sendable` autoclosure, which each type calls for a value of its own, hands
		/// no value to several. Swift reads a parameter's documented name as
		/// plain text and a code span ends at a backtick, so neither name is spelled with backticks. The lines offer only
		/// a `mockOnly` fake: `safeDIOverrides` has no entry for the mocked type or for a type built beneath a `cycleEdges`
		/// edge, and an override of a type leaves the types beneath it that receive the dependency holding this parameter.
		var sharedValueDocumentation: [String] {
			let name = label.spelledWithoutBackticks
			let reasonForName = mayBeReadUnderItsPropertysLabel && label != property.label
				? ["Named with its type, as a loop here has more ways round than SafeDI follows to tell whether `\(property.label.spelledWithoutBackticks)` alone would do."]
				: []
			guard !isSendableAutoclosure, creatingTypes.count > 1 else {
				return reasonForName.map { "/// - Parameter \(name): \($0)" }
			}
			let creatingProperties = creatingTypes.map { creatingType in
				"`\("\(creatingType.asSource).\(property.label)".spelledWithoutBackticks)`"
			}
			return [
				"/// - Parameter \(name): Passed to every type that creates this dependency:",
				"///   \(creatingProperties.joinedAsList). The app creates one for each.",
				"///   To give each its own, declare a `mockOnly` fake.",
			] + reasonForName.map { "///   \($0)" }
		}
	}
}
