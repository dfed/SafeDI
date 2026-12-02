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

/// A site of the generator at which node records refuse a mock root's world, named so that a test can tell the sites of one
/// refusal kind apart (`NodeRecordRefusalSiteObservation`). The kinds three of them share (`NodeRecordRefusal`) say what
/// the records lack; the site says which shape lacks it.
///
/// Two sites of `mockOverrideNotParentField` are not named, since no test meets them and a site's name is a changed line
/// a test must run: two children of one label under a node other than the root, or not both named apart, and a root
/// child named apart under a label pinned from above, built ahead of an earlier child
/// (`NodeRecords.refusalOfNamingApart(_:in:)`, `refusalOfOrderingRootChildren(in:)`). The plan of the refusal lifts
/// calls them `A3` and `A4`; a refusal there is observed at no site.
public enum NodeRecordRefusalSite: String, Sendable, CaseIterable {
	/// A child of the mock root, named apart there, whose property is optional (`NodeRecords.refusalOfNamingApart(_:in:)`).
	case optionalChildNamedApartAtRoot = "A1"
	/// A child of the mock root, named apart there, that another parent builds too, other than by a call.
	case childNamedApartBuiltByAnotherParent = "A2"
	/// A call of another module's public mock that takes overrides, whose parents hold its overrides in both forms
	/// (`NodeRecords.callReadsOverridesOfSendableForm(_:in:)`).
	case callReadsOverridesOfBothForms = "A5"
	/// A public mock root that takes an override of a receive only if available, which its records bind before its nodes
	/// and its walk does not (`MockLowering.bindsOnlyNodesBesideNames(of:signature:inlinePlacesReadNoBuilder:bindsSendableFilledCallBuilderApart:)`).
	case publicMockBindsOverrideBeforeNodes = "B1"
	/// A root whose `mock()` takes a dependency it cannot build as a `@Sendable` autoclosure, read into a local before its
	/// nodes.
	case uncoveredSendableAutoclosureParameter = "B2"
	/// A root whose tree builds a place of another module's public mock inline from a builder `mock()` takes.
	case inlinePlaceReadsBuilderMockTakes = "B3"
	/// A root that binds before its nodes another count of values than its records bind there: the mocked type's own
	/// uncovered dependency taken as a `@Sendable` autoclosure. No site is B4.
	case bindingsBeforeNodesDifferFromRecords = "B5"
	/// A root whose `mock()` binds apart from its label a builder of a call's fills of the `@Sendable` family, which the
	/// record of a call built inside a `@Sendable` function does not read.
	case sendableFilledCallBuilderBoundApart = "B8"
	/// A root that passes the mocked type a name apart no record binds (`MockLowering.RootBindings.namesAreBindings`).
	case rootNameApartNoRecordBinds = "B6"
	/// A call of another module's public mock in a variant where `mock()` passes a wrapper it makes by a name apart, which
	/// the call's record does not read (`NodeRecords.mockNamesReadApart(in:)`).
	case callPassedWrapperNamedApart = "B7"
	/// A construction that takes a `@Sendable` `@autoclosure` default-valued argument
	/// (`NodeRecords.passesValueNoRecordMakes(_:given:)`).
	case sendableAutoclosureArgument = "C1a"
	/// A construction that takes an argument a dependency's label names without fulfilling it.
	case argumentNamedLikeDependencyItDoesNotTake = "C1b"
	/// A construction that takes an argument with no default value that no dependency fulfills.
	case argumentNothingFulfills = "C1c"
	/// An actor built with its initializer beside a configuration of the `Sendable` form with a field, which the walk reads
	/// whole into a local before the function of the actor's argument
	/// (`TypeFactsActorFold.readsSendableFieldBeneathActor(inWorldBuiltWhole:sendableConfigurationTypeNames:)`).
	case sendableConfigurationBeneathActorArgument = "C2"

	/// The name of the refusal the site reports (`NodeRecordRefusal`), as a `NodeRecordsReport` names it.
	public var refusalName: String {
		refusal.rawValue
	}

	/// The refusal the site reports.
	var refusal: NodeRecordRefusal {
		switch self {
		case .optionalChildNamedApartAtRoot, .childNamedApartBuiltByAnotherParent, .callReadsOverridesOfBothForms:
			.mockOverrideNotParentField
		case .publicMockBindsOverrideBeforeNodes, .uncoveredSendableAutoclosureParameter, .inlinePlaceReadsBuilderMockTakes, .sendableFilledCallBuilderBoundApart, .bindingsBeforeNodesDifferFromRecords, .rootNameApartNoRecordBinds, .callPassedWrapperNamedApart:
			.mockRootBindsOtherThanNodes
		case .sendableAutoclosureArgument, .argumentNamedLikeDependencyItDoesNotTake, .argumentNothingFulfills, .sendableConfigurationBeneathActorArgument:
			.mockDefaultValuedParameter
		}
	}

	/// The file under `Sources/SafeDICore/Generators` whose code holds the site.
	public var file: String {
		switch self {
		case .optionalChildNamedApartAtRoot, .childNamedApartBuiltByAnotherParent:
			"NodeRecords/NodeRecords+MockOverrideNotParentField.swift"
		case .callReadsOverridesOfBothForms:
			"NodeRecords/NodeRecords+PublicMockCall.swift"
		case .publicMockBindsOverrideBeforeNodes, .uncoveredSendableAutoclosureParameter, .inlinePlaceReadsBuilderMockTakes, .sendableFilledCallBuilderBoundApart, .bindingsBeforeNodesDifferFromRecords:
			"MockLowering+LevelNames.swift"
		case .rootNameApartNoRecordBinds, .sendableConfigurationBeneathActorArgument:
			"MockLowering+NodeRecords.swift"
		case .callPassedWrapperNamedApart:
			"NodeRecords/NodeRecords.swift"
		case .sendableAutoclosureArgument, .argumentNamedLikeDependencyItDoesNotTake, .argumentNothingFulfills:
			"NodeRecords/NodeRecords+MockDefaultValuedParameter.swift"
		}
	}
}

/// A mock root and a site at which node records refuse its world, as the generator meets it
/// (`NodeRecordRefusalSiteObservation.observer`).
public struct NodeRecordRefusalSiteReport: Sendable, Hashable {
	/// The concrete type of the root of the world refused.
	public let root: String
	/// The site.
	public let site: NodeRecordRefusalSite
}

/// What a test learns of the sites at which node records refuse mock roots' worlds. Only a test sets the observer; a run
/// no test observes reads it only where a site refuses, and computes nothing more.
public enum NodeRecordRefusalSiteObservation {
	/// Handed each site that refuses a mock root's world, each time the generator meets it, where set. A site can be met
	/// more than once for one root: the records are asked again for every refusal a world holds.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (NodeRecordRefusalSiteReport) -> Void>?

	/// Hands `observer`, where a test set it, each of `sites` of the world rooted at `root`. Neither is computed otherwise.
	static func observe(root: @autoclosure () -> String, sites: @autoclosure () -> [NodeRecordRefusalSite]) {
		guard let observer else { return }
		let root = root()
		for site in sites() {
			observer(NodeRecordRefusalSiteReport(root: root, site: site))
		}
	}

	/// Hands `observer`, where a test set it, each of `sites` of `world`, where the world has a root. A row of the mock
	/// worlds' shared graph has none (`TypeFactsGraph.noRoot`): what it refuses is met again where a root's world is built
	/// whole, which names the root.
	static func observe(in world: some NodeRecordVariantFacts, sites: @autoclosure () -> [NodeRecordRefusalSite]) {
		guard observer != nil, world.rootDeclaration != TypeFactsGraph.noRoot else { return }
		observe(root: world.scope(of: world.rootDeclaration).instantiable.concreteInstantiable.asSource, sites: sites())
	}
}
