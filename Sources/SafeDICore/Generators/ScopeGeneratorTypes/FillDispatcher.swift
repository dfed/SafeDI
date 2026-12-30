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

/// A level of a seam's or a public mock's tree a caller generates a function for, which returns the level's builder
/// struct: each member hands its case to the fill of its place or the function of the level it leads to. A cycle of
/// levels is ordinary mutual recursion. A public mock's caller fills some places of a level and passes the others up.
///
/// Over an enum nested by type, a case carries what its type binds before the case's property, and the fill or
/// dispatcher it hands its value to may read a value a type further out binds: that one takes it as a parameter, which
/// each case that leads to it passes from its own payload, or, where its payload does not hold it, from the dispatcher's
/// own parameter, so the value read is the one the nearest type on the actual route binds, as inline. The root
/// dispatcher, which the builder is, takes none: a value no type on the route binds is the caller's own declaration of
/// it, in scope where the dispatchers are declared. The parameters are found when the code is generated, from what the
/// fills read, a fixed point over the enums, which can recurse.
///
/// A public mock's caller decides per route (`decidesPerRoute`) when its code is generated: each route hands a fill the
/// value nearest the place, or the caller's where no level on the route binds one, so
/// every route of a filled place fills it.
struct FillDispatcher: Sendable {
	struct Case: Sendable {
		let name: String
		let hasForwardedValue: Bool
		/// The fill or dispatcher the case is handed to, or `nil` when every place it reaches is passed up: in a seam's call,
		/// whose dispatcher then hands the case to `passUp`. A call of another module's public mock passes no place up by
		/// route: it declares level functions only for the builders it fills, every place of each.
		var target: Target?
		/// What the case carries before the value it hands on, in an enum nested by type: the fields of its payload.
		var values: [SeamSignature.Hole.Field]?
		/// For a call's case for a builder it fills (`SeamSignature.ScopeEnum.Case.Kind.fill`), whether the case carries the
		/// scope value the inner seam handed the fill, before the value it hands on, and the key of that value's enum, which a
		/// reader reads a value its target takes from (`InnerScopeReaders`).
		var isFillCase = false
		var carriedInnerKey: SeamSignature.ScopeEnum.Key?
		/// The labels the case's type binds from the case's property on, in an enum nested by type, which hide every value
		/// of the label a type further out binds (`SeamSignature.ScopeEnum.Values.labelsBoundLater`).
		let labelsBoundLater: Set<String>
		/// Whether the case's level is a carrier's `let` child (`SeamSignature.ScopeEnum.Case.isLetChildOfCarrier`), which the
		/// caller's carrier is formed with, not a closure that forms it.
		var isLetChild = false

		/// Whether the case's enum is of a seam the called seam calls, which binds the case's deferred parameters from a
		/// call of its own: their memo holds what that call passed, which no declaration of the caller's is.
		var carriesDeferredFields = false

		/// The labels the case hands on from its payload: every field but one bound from a deferred parameter of the
		/// called seam, whose memo inline never reads where the caller's own declaration is in scope.
		var carriedLabels: Set<String> {
			Set((values ?? []).filter { carriesDeferredFields || !$0.isDeferredParameter }.map(\.property.label))
		}

		struct Target: Sendable {
			let key: String
			/// Whether the target is a dispatcher that takes `passUp`.
			let takesPassUp: Bool
			/// The key of the level of a called seam that the case leads into on its way to the target (`isPassedThrough`): the
			/// target is where the ways out of that level go on. `nil` where the case leads to the target itself.
			var levelPassedThrough: String?
		}

		/// Whether the case is a place of a level that a route passes through, where the route leaves the called seam again: it
		/// goes on to the target of the case that led in, which the level doesn't know.
		var leavesCalledSeam = false
	}

	let key: String
	let isSendableFamily: Bool
	/// Whether a place the enum reaches is passed up, which the dispatcher hands to `passUp`.
	let takesPassUp: Bool
	var cases: [Case]
	/// Whether the enum is nested in a root enum, so the dispatcher can take what the types further out bind.
	var takesValuesOfOuterTypes = false
	/// The seam whose extension declares the enum.
	var seamType: TypeDescription?
	/// Whether this is a level of a seam the called seam calls that routes to the fills pass through, not a function of the call:
	/// a fill of that seam's place leads into it, and its places lead out again to the level that the fill goes on with. What
	/// happens in between is the same whichever fill led in, so each such level is listed once (`LevelsPassedThrough`): a
	/// chain of libraries that each fill two places has twice as many routes with each library, and as many levels more.
	var isPassedThrough = false
	/// Whether the enum declares a builder struct the dispatcher returns, as one function per level of the seam's tree
	/// (`structDeclaration`), rather than switching over the enum: where the called seam takes the builder struct and no
	/// case of the calling seam carries the scope value the call hands its fills (`SeamHoles.innerScope(at:innerKey:)`),
	/// which its dispatchers, in their enum form, pass on.
	var returnsBuilderStruct = false
	/// The memo a fill takes of a label some route hands it as the memo of a deferred parameter a level on a carried route
	/// holds (see `memosHanded(toFillOf:labels:readingSendableWrapper:among:)`): the form of that parameter, and its deferral.
	struct HandedMemo: Hashable {
		let property: Property
		let deferral: SeamSignature.Parameter.Deferral
	}

	/// A route that hands a fill the `LazilyInstantiated` memo of a seam's deferred parameter: the seam whose enum's case
	/// carries it, and the type in that seam's tree that receives the parameter, which reads it outside a `@Sendable`
	/// function, with its property and where it receives it.
	struct PlainMemoRoute: Hashable, Sendable {
		let seamType: TypeDescription
		let receivingType: TypeDescription
		let receivedProperty: Property
		let receivedAt: Dependency.DeclarationLocation?
	}

	/// What `memosHanded(toFillOf:labels:readingSendableWrapper:among:)` finds: the memo the fill takes of each label, and,
	/// for each label it takes a `LazilyInstantiated` of while its tree reads the label as a `SendableLazilyInstantiated`
	/// of the memo's form too, the routes that hand a seam's `LazilyInstantiated`, in the order of their seams' names, then
	/// where each receives the value.
	struct HandedMemos {
		var memoByLabel = [String: HandedMemo]()
		var plainMemoRoutesOfSendableWrapperReads = [String: [PlainMemoRoute]]()
		/// By each label of `memoByLabel`, the deferred parameters whose memos the routes hand, in the order the routes are
		/// met: which seam's error validation reports first is decided by where the seam is declared.
		var memoOriginsByLabel = [String: [SeamSignature.Hole.Field.SeamParameterOrigin]]()
	}

	/// What the routes to a fill or dispatcher hand of one label: the memos of deferred parameters levels on carried routes
	/// hold, the routes among them that hand a `LazilyInstantiated`, and whether a route hands the value instead.
	private struct HandedForms: Equatable {
		var memos = Set<HandedMemo>()
		var plainMemoRoutes = Set<PlainMemoRoute>()
		/// The deferred parameters whose memos they are, one of each seam, which has one parameter of a label, in the order the
		/// routes are first met.
		var memoOrigins = [SeamSignature.Hole.Field.SeamParameterOrigin]()
		var handsValue = false

		mutating func insert(_ origin: SeamSignature.Hole.Field.SeamParameterOrigin) {
			if !memoOrigins.contains(where: { $0.seamType == origin.seamType }) {
				memoOrigins.append(origin)
			}
		}

		mutating func formUnion(_ other: HandedForms) {
			memos.formUnion(other.memos)
			plainMemoRoutes.formUnion(other.plainMemoRoutes)
			for origin in other.memoOrigins {
				insert(origin)
			}
			handsValue = handsValue || other.handsValue
		}

		func union(_ other: HandedForms) -> HandedForms {
			var union = self
			union.formUnion(other)
			return union
		}
	}

	/// The memo the fill of `fillKey` takes, by each label among `labels` some route of `dispatchers` hands it as a memo: on
	/// a route, the nearest case that carries the label hands the memo where it is a case of a level on a carried route
	/// (`Case.carriesDeferredFields`) whose field of it is a deferred parameter's, and the value where it carries the label
	/// by value; a route on which no case carries it hands the value too, the caller's declaration, which the root
	/// dispatcher reads. Where every route hands one memo, the fill takes it; where routes hand memos that differ in
	/// deferral or optionality, or a route hands the value, the fill takes a `LazilyInstantiated`, of the optional form
	/// where the memos' forms differ in optionality, which each route makes of what it hands where that is another form
	/// (`structDeclaration`), so the value is created where the fill's tree reads it on every route, as inline. A label no
	/// route hands as a memo is left out, and so is one whose memos differ in more than optionality, which no one memo
	/// type holds: the fill takes the value. Found as a fixed point over the dispatchers, which can recurse: a route that comes back to a dispatcher already
	/// on it hands what that dispatcher's other routes hand.
	///
	/// Where the fill's tree also reads the label as a `SendableLazilyInstantiated` of the memo's form
	/// (`readingSendableWrapper`, by that wrapper's instance property) and every route that hands a memo hands that one, the
	/// fill takes it although another route hands the value, which that route makes the memo of: the caller's declaration of
	/// the wrapper itself at the root dispatcher. So the tree reads the wrapper where
	/// it reads the wrapper and its instance where it reads the value, as inline reads one declaration both ways; a
	/// `LazilyInstantiated` it would take instead is no `SendableLazilyInstantiated`. Where a route hands a seam's
	/// `LazilyInstantiated` instead, which no `@Sendable` function can capture, the fill takes a `LazilyInstantiated`, and those
	/// routes are found too (`HandedMemos.plainMemoRoutesOfSendableWrapperReads`), which validation reports.
	private static func memosHanded(toFillOf fillKey: String, labels: Set<String>, readingSendableWrapper: [String: Property], among routes: inout RoutesHandingMemos) -> HandedMemos {
		var handedMemos = HandedMemos()
		// Only a label some case hands on as a memo can reach the fill as one, and a place many types stand above is handed
		// hundreds of others.
		GenerationWork.record(min(labels.count, routes.labelsHandedAsMemo.count), by: .findingMemosHandedToFills)
		for label in labels.intersection(routes.labelsHandedAsMemo) {
			// Memos whose forms differ only in optionality are taken in the optional form, which each of them provides.
			let handed = routes.formsHanded(to: fillKey, of: label)
			guard let memo = handed.memos.first,
			      handed.memos.allSatisfy({ $0.property.asUnwrappedProperty == memo.property.asUnwrappedProperty }),
			      let property = handed.memos.allSatisfy({ $0.property == memo.property }) ? memo.property : handed.memos.first(where: { $0.property.typeDescription.isOptional })?.property
			else { continue }
			let takesSendableWrapperReadToo = readingSendableWrapper[label] == memo.property && memo.deferral == .deferred(isSendable: true)
			let takenMemo = handed.memos.count == 1 && (!handed.handsValue || takesSendableWrapperReadToo) ? memo : HandedMemo(property: property, deferral: .deferred(isSendable: false))
			handedMemos.memoByLabel[label] = takenMemo
			handedMemos.memoOriginsByLabel[label] = handed.memoOrigins
			if takenMemo.deferral == .deferred(isSendable: false), readingSendableWrapper[label] == takenMemo.property.asUnwrappedProperty, !handed.plainMemoRoutes.isEmpty {
				handedMemos.plainMemoRoutesOfSendableWrapperReads[label] = handed.plainMemoRoutes.sorted { lhs, rhs in
					lhs.seamType.asSource < rhs.seamType.asSource || (lhs.seamType.asSource == rhs.seamType.asSource && [lhs.receivedAt].lexicographicallyPrecedes([rhs.receivedAt], by: Dependency.DeclarationLocation.precedesInSourceOrder))
				}
			}
		}
		return handedMemos
	}

	/// The routes of one call's dispatchers, gone through once for all of the call’s fills.
	private struct RoutesHandingMemos {
		init(among dispatchers: [FillDispatcher]) {
			var work = 0
			defer { GenerationWork.record(work, by: .findingMemosHandedToFills) }
			var labelsHandedAsMemo = Set<String>()
			for dispatcher in dispatchers {
				for dispatcherCase in dispatcher.cases where dispatcherCase.carriesDeferredFields {
					let values = dispatcherCase.values ?? []
					work += values.count
					for field in values where field.isDeferredParameter {
						labelsHandedAsMemo.insert(field.property.label)
					}
				}
			}
			var casesByTargetKey = [String: [CaseOnRoute]]()
			levelsPassedThrough = LevelsPassedThrough(among: labelsHandedAsMemo.isEmpty ? [] : dispatchers)
			if !labelsHandedAsMemo.isEmpty {
				let levelsLeft = levelsPassedThrough.passesSendableLevel(countedAs: .findingMemosHandedToFills)
				for dispatcher in dispatchers where !dispatcher.isPassedThrough {
					for dispatcherCase in dispatcher.cases {
						guard let target = dispatcherCase.target, target.levelPassedThrough.map({ levelsLeft[$0] != nil }) ?? true else { continue }
						let values = dispatcherCase.values ?? []
						work += values.count
						let deferredFields = dispatcherCase.carriesDeferredFields ? values.filter(\.isDeferredParameter) : []
						casesByTargetKey[target.key, default: []].append(CaseOnRoute(
							dispatcher: dispatcher,
							carriedLabels: dispatcherCase.carriedLabels,
							deferredFieldsByLabel: Dictionary(deferredFields.map { ($0.property.label, $0) }, uniquingKeysWith: { first, _ in first }),
							levelPassedThrough: target.levelPassedThrough,
						))
					}
				}
			}
			self.labelsHandedAsMemo = labelsHandedAsMemo
			self.casesByTargetKey = casesByTargetKey
			dispatcherKeys = dispatchers.filter { !$0.isPassedThrough }.map(\.key)
		}

		/// The labels some case hands on as a memo.
		let labelsHandedAsMemo: Set<String>

		/// What the routes to the fill or dispatcher of `key` hand of `label`.
		mutating func formsHanded(to key: String, of label: String) -> HandedForms {
			if formsByDispatcherKeyByLabel[label] == nil {
				waysOutByLabel[label] = waysOut(of: label)
				// What the routes to each dispatcher hand so far, which only grows.
				var formsByDispatcherKey = [String: HandedForms]()
				var changed = true
				while changed {
					changed = false
					for dispatcherKey in dispatcherKeys {
						let forms = formsHanded(to: dispatcherKey, of: label, byDispatchers: formsByDispatcherKey)
						if formsByDispatcherKey[dispatcherKey] != forms {
							formsByDispatcherKey[dispatcherKey] = forms
							changed = true
						}
					}
				}
				formsByDispatcherKeyByLabel[label] = formsByDispatcherKey
			}
			return formsHanded(to: key, of: label, byDispatchers: formsByDispatcherKeyByLabel[label] ?? [:])
		}

		/// What the cases that lead to `key` hand of `label`, where the dispatchers are handed `formsByDispatcherKey`.
		private func formsHanded(to key: String, of label: String, byDispatchers formsByDispatcherKey: [String: HandedForms]) -> HandedForms {
			// A node no case leads to is handed nothing this call's dispatchers carry.
			guard let cases = casesByTargetKey[key] else { return HandedForms(handsValue: true) }
			GenerationWork.record(cases.count, by: .findingMemosHandedToFills)
			var forms = HandedForms()
			for route in cases {
				let passed = route.levelPassedThrough.flatMap { waysOutByLabel[label]?[$0] }
				if let passed {
					forms.formUnion(passed.forms)
				}
				// A level nearer the fill hands its own on every way through: what the case hands isn't read then.
				guard passed?.passesOn ?? true else { continue }
				if let handed = Self.formsCarried(by: route.deferredFieldsByLabel[label], carriesLabel: route.carriedLabels.contains(label), seamType: route.dispatcher.seamType) {
					forms.formUnion(handed)
				} else if route.dispatcher.takesValuesOfOuterTypes {
					forms.formUnion(formsByDispatcherKey[route.dispatcher.key] ?? HandedForms())
				} else {
					// The root dispatcher hands the caller's declaration.
					forms.handsValue = true
				}
			}
			return forms
		}

		/// What a case hands of a label that it carries itself, as a memo where `field` is the deferred parameter it carries, and
		/// otherwise as the value; `nil` where it carries none, and hands on what its level is handed.
		private static func formsCarried(by field: SeamSignature.Hole.Field?, carriesLabel: Bool, seamType: TypeDescription?) -> HandedForms? {
			guard carriesLabel else { return nil }
			guard let field else { return HandedForms(handsValue: true) }
			var forms = HandedForms(memos: [HandedMemo(property: field.property, deferral: field.deferral)])
			if let origin = field.seamParameterOrigin {
				forms.insert(origin)
			}
			if field.deferral == .deferred(isSendable: false), let seamType {
				forms.plainMemoRoutes.insert(PlainMemoRoute(seamType: seamType, receivingType: field.declaringType, receivedProperty: field.property, receivedAt: field.declarationLocation))
			}
			return forms
		}

		/// What the ways out of a level passed through hand of one label: what their levels carry nearest the way out, and whether
		/// some way carries none, and so hands on what the level is handed.
		private struct WaysOut: Equatable {
			var forms: HandedForms
			var passesOn: Bool

			/// The ways that go on with `second` after these.
			func followed(by second: WaysOut) -> WaysOut {
				guard second.passesOn else { return second }
				return WaysOut(forms: second.forms.union(forms), passesOn: passesOn)
			}
		}

		private func waysOut(of label: String) -> [String: WaysOut] {
			levelsPassedThrough.waysOut(
				outside: WaysOut(forms: HandedForms(), passesOn: true),
				reading: { level, levelCase, ways in
					let field = levelCase.values?.first { $0.property.label == label && $0.isDeferredParameter }
					let forms = Self.formsCarried(by: field, carriesLabel: levelCase.carriedLabels.contains(label), seamType: level.seamType)
					return WaysOut(forms: forms ?? HandedForms(), passesOn: forms == nil).followed(by: ways)
				},
				following: { $0.followed(by: $1) },
				joining: { WaysOut(forms: $0.forms.union($1.forms), passesOn: $0.passesOn || $1.passesOn) },
				countedAs: .findingMemosHandedToFills,
			)
		}

		/// A case of a dispatcher that leads to a fill or another dispatcher, with its labels listed once, not again for each
		/// label looked up in it.
		private struct CaseOnRoute {
			let dispatcher: FillDispatcher
			let carriedLabels: Set<String>
			/// The deferred parameters' fields that a level on a carried route hands on, by label.
			let deferredFieldsByLabel: [String: SeamSignature.Hole.Field]
			/// The level of a called seam that the case leads through (`FillDispatcher.Case.Target.levelPassedThrough`).
			let levelPassedThrough: String?
		}

		private let levelsPassedThrough: LevelsPassedThrough
		/// What the ways out of each level passed through hand of a label, found with `formsByDispatcherKeyByLabel`.
		private var waysOutByLabel = [String: [String: WaysOut]]()

		private let casesByTargetKey: [String: [CaseOnRoute]]
		private let dispatcherKeys: [String]
		/// What each dispatcher is handed of a label, found when a fill first asks for the label.
		private var formsByDispatcherKeyByLabel = [String: [String: HandedForms]]()
	}

	/// A fill of a seam call whose code is emitted, as `memosHanded(toFills:ofPublicMockCall:labelsReadOnlyAsPlaceField:readingSendableWrapper:among:)`
	/// reads it: its key, the place it fills, and the fields it takes (`ScopeGenerator.caseFields(of:)` for a case nested
	/// by type, else the place's own).
	struct EmittedFill {
		let key: String
		let hole: SeamSignature.Hole
		let fields: [SeamSignature.Hole.Field]
	}

	/// The memo each fill of `fills` takes of each label some route of `dispatchers` hands it as a memo
	/// (`memosHanded(toFillOf:labels:readingSendableWrapper:among:)`), by the fill's key: only of a seam's call whose
	/// dispatchers hold a level on a carried route that carries a deferred parameter's field, a field of the fill's that
	/// is not a deferred parameter's itself, its case's payload does not carry, and its tree does not read only as the
	/// place's own field (`labelsReadOnlyAsPlaceField`, which the pass before finds: `readsOnlyAsPlaceField(_:placeFields:reads:carriedBySites:)`).
	/// A public mock's caller hands values. Empty for nearly every call.
	///
	/// One rule for the tree, which builds each fill with the memos it takes (`Scope`), and for the per-type facts, which
	/// hide along a fill edge what the fill binds (`TypeFactsGraph`). Which labels are handed and in which form reads the
	/// dispatchers' keys and cases alone, never their names. `readingSendableWrapper` decides only a memo's deferral, never
	/// which labels are handed nor the memo's property.
	static func memosHanded(
		toFills fills: [EmittedFill],
		ofPublicMockCall isPublicMockCall: Bool,
		labelsReadOnlyAsPlaceField: [String: Set<String>],
		readingSendableWrapper: [String: [String: Property]],
		among dispatchers: [FillDispatcher],
	) -> [String: HandedMemos] {
		guard !isPublicMockCall, dispatchers.contains(where: { dispatcher in
			dispatcher.cases.contains { $0.carriesDeferredFields && $0.values?.contains(where: \.isDeferredParameter) == true }
		}) else { return [:] }
		var routes = RoutesHandingMemos(among: dispatchers)
		var handedMemosByKey = [String: HandedMemos]()
		for fill in fills {
			GenerationWork.record(fill.fields.count, by: .findingMemosHandedToFills)
			let payloadLabels = Set(fill.hole.enumPlace?.values.map(\.property.label) ?? [])
			let readOnlyAsPlaceField = labelsReadOnlyAsPlaceField[fill.key] ?? []
			handedMemosByKey[fill.key] = memosHanded(
				toFillOf: fill.key,
				labels: Set(fill.fields.filter { !$0.isDeferredParameter && !payloadLabels.contains($0.property.label) && !readOnlyAsPlaceField.contains($0.property.label) }.map(\.property.label)),
				readingSendableWrapper: readingSendableWrapper[fill.key] ?? [:],
				among: &routes,
			)
		}
		return handedMemosByKey
	}

	/// The `SendableLazilyInstantiated` a fill's tree, which receives `receivedProperties`, reads of each label among
	/// `labelsHandedAsMemo` (the labels some route hands it a memo of) but those it reads only as the place's own field
	/// (`labelsReadOnlyAsPlaceField`), by that wrapper's instance property: the `readingSendableWrapper` of
	/// `memosHanded(toFills:ofPublicMockCall:labelsReadOnlyAsPlaceField:readingSendableWrapper:among:)`. The optional
	/// wrapper only if available is left out (`ScopeGenerator.fillSendableWrapperReads` says why); of two wrappers of one
	/// label, the one that sorts first. One rule for the tree, which finds these reads on the pass before, and the
	/// per-type facts, which find them in the fill target's received fold.
	static func sendableWrapperReads(ofLabelsHandedAsMemo labelsHandedAsMemo: Set<String>, labelsReadOnlyAsPlaceField: Set<String>, among receivedProperties: Set<Property>) -> [String: Property] {
		var instancePropertyByLabel = [String: Property]()
		for property in receivedProperties.sorted() where labelsHandedAsMemo.contains(property.label) && !labelsReadOnlyAsPlaceField.contains(property.label) && property.propertyType == .sendableLazilyInstantiated && !property.typeDescription.isOptional && instancePropertyByLabel[property.label] == nil {
			instancePropertyByLabel[property.label] = property.asLazilyInstantiatedInstanceProperty
		}
		return instancePropertyByLabel
	}

	/// Whether a fill that takes `field`, a memo some route hands it, reads its label only as the place's own field of it,
	/// the wrapper a type further out declares: its tree, which reads what `reads` says, reads neither the memo's value
	/// nor its memo, no site inside it carries the field (`carriedBySites`), and it reads the field of the label the
	/// first of `placeFields` that has one is. Such a fill takes that field on the next pass
	/// (`ScopeGenerator.fillLabelsReadOnlyAsPlaceField`). One rule for the tree and the per-type facts.
	static func readsOnlyAsPlaceField(_ field: SeamSignature.Hole.Field, placeFields: [SeamSignature.Hole.Field], reads: (Property) -> Bool, carriedBySites: Set<Property>) -> Bool {
		guard !reads(field.property), !carriedBySites.contains(field.property), let placeField = placeFields.first(where: { $0.property.label == field.property.label }) else { return false }
		return reads(placeField.property)
	}

	/// What identifies a dispatcher among the fills and dispatchers enclosing a call.
	/// - Parameter returnsBuilderStruct: Whether the dispatcher is one that returns the enum's builder struct
	///   (`returnsBuilderStruct`), which a call passes by calling it, and which is never one a call that hands the enum's
	///   cases on shares: each is declared apart.
	static func key(of enumKey: SeamSignature.ScopeEnum.Key, returnsBuilderStruct: Bool = false) -> String {
		"dispatcher \(enumKey.spelling)\(returnsBuilderStruct ? " returning its builder struct" : "")"
	}

	/// A dispatcher of an enum, for the routes of one family's root enum, or `nil` for one that serves every route that
	/// reaches the enum (see `dispatchers(of:filledSites:decidesPerRoute:)`).
	struct Instance: Hashable {
		let enumKey: SeamSignature.ScopeEnum.Key
		/// Whether the routes are the `@Sendable` root enum's, where the instance serves one family.
		let family: Bool?
		/// Whether the dispatcher returns the enum's builder struct (`FillDispatcher.returnsBuilderStruct`).
		let returnsBuilderStruct: Bool

		/// The key that identifies the dispatcher: the enum's.
		var dispatcherKey: String {
			FillDispatcher.key(of: enumKey, returnsBuilderStruct: returnsBuilderStruct)
		}
	}

	/// The dispatchers a call that passes `calledBuilders` and fills the places of `filledSites` declares, in the order
	/// its arguments first reach them with an explicit stack: one for each enum that reaches a filled place.
	///
	/// A public mock's caller passes up a place it does not fill, so a dispatcher that reaches one takes `passUp`. The plain
	/// and the `@Sendable` root enum of a hole type hold the same enums nested by type, but each one's routes reach only its
	/// own places (`CalledBuilders.routesReachOnly(_:by:)`). A caller fills every place of a hole type of a call or
	/// none (`DependencyTreeGenerator.holesFilled(byCallsOf:in:)`), so an enum both roots reach is filled on both roots'
	/// routes alike, and one dispatcher serves both.
	/// - Parameters:
	///   - decidesPerRoute: Whether the call is of a public mock (see `FillDispatcher`).
	static func dispatchers(
		of calledBuilders: CalledBuilders,
		filledSites: Set<SeamSignature.Hole.Site>,
		decidesPerRoute: Bool = false,
	) -> [FillDispatcher] {
		let enumsByKey = calledBuilders.enumsByKey
		let holesBySite = calledBuilders.holeBySite
		let calledSeamTypes = Set(calledBuilders.builders.map(\.enumKey.seamType))
		let filledSiteNumbers = calledBuilders.siteNumbers(of: filledSites)
		/// The root enum whose routes from the enum of `key` a dispatcher for `family` serves: none, so every site the enum
		/// reaches counts, where the call is not of a public mock or the dispatcher serves both families.
		func routeRootKey(of key: SeamSignature.ScopeEnum.Key, family: Bool?) -> SeamSignature.ScopeEnum.Key? {
			guard decidesPerRoute, let family else { return nil }
			return rootKey(ofFamily: family, holeType: key.holeType)
		}
		/// Whether the routes of `family`'s root enum reach a filled site from the enum of `key`.
		func reachesFilledSite(from key: SeamSignature.ScopeEnum.Key, onRoutesOf family: Bool?) -> Bool {
			calledBuilders.reaches(anyOf: filledSiteNumbers, from: key, onRoutesOf: routeRootKey(of: key, family: family))
		}
		// The called seam's root enum of each hole type, of each family: the first builder's, in the order of the builders.
		// Looked up for each enum and place case of a public mock's call, the only call that decides per route, where a
		// scan of the builders made the call's dispatchers grow with the square of its builders.
		var rootKeysByFamilyAndHoleType = [Bool: [SeamSignature.HoleType: SeamSignature.ScopeEnum.Key]]()
		for builder in GenerationWork.taking(decidesPerRoute ? calledBuilders.builders : [], by: .findingRootEnumOfAFamily) where rootKeysByFamilyAndHoleType[builder.enumKey.isSendable]?[builder.enumKey.holeType] == nil {
			rootKeysByFamilyAndHoleType[builder.enumKey.isSendable, default: [:]][builder.enumKey.holeType] = builder.enumKey
		}
		/// The key of the called seam's root enum of `holeType` of `family`.
		func rootKey(ofFamily family: Bool, holeType: SeamSignature.HoleType) -> SeamSignature.ScopeEnum.Key? {
			GenerationWork.record(1, by: .findingRootEnumOfAFamily)
			return rootKeysByFamilyAndHoleType[family]?[holeType]
		}
		// The enums a builder the call passes a builder struct for reaches: an enum the call reaches only as the value a case
		// of another seam's enum carries keeps its dispatcher over the enum, which that case's dispatcher hands it.
		var builderStructKeys = Set<SeamSignature.ScopeEnum.Key>()
		var builderStructKeysToVisit = calledBuilders.builders.filter(\.takesBuilderStruct).map(\.enumKey)
		while let key = builderStructKeysToVisit.popLast() {
			guard builderStructKeys.insert(key).inserted else { continue }
			builderStructKeysToVisit += enumsByKey[key]?.cases.compactMap(SeamSignature.ScopeEnum.heldKey(of:)) ?? []
		}
		/// Whether the dispatcher of the enum of `key` returns its builder struct (`FillDispatcher.returnsBuilderStruct`).
		/// A public mock's caller's dispatchers are the struct's levels by other means.
		func returnsBuilderStruct(_ key: SeamSignature.ScopeEnum.Key) -> Bool {
			!decidesPerRoute && builderStructKeys.contains(key)
		}
		// The enums each family's routes reach that lead to a filled place, in the order the builders first reach them.
		var reachedKeys = [SeamSignature.ScopeEnum.Key]()
		var familiesByKey = [SeamSignature.ScopeEnum.Key: [Bool]]()
		for builder in calledBuilders.builders {
			let family = builder.enumKey.isSendable
			var visited = Set<SeamSignature.ScopeEnum.Key>()
			var keysToVisit = [builder.enumKey]
			while let key = keysToVisit.popLast() {
				guard reachesFilledSite(from: key, onRoutesOf: family),
				      visited.insert(key).inserted,
				      let scopeEnum = enumsByKey[key]
				else { continue }
				if familiesByKey[key] == nil {
					reachedKeys.append(key)
				}
				if familiesByKey[key]?.contains(family) != true {
					familiesByKey[key, default: []].append(family)
				}
				keysToVisit.append(contentsOf: scopeEnum.cases.reversed().compactMap(SeamSignature.ScopeEnum.heldKey(of:)))
			}
		}
		/// Whether a dispatcher of the enum of `key` for `family`'s routes takes `passUp`.
		func takesPassUp(_ key: SeamSignature.ScopeEnum.Key, onRoutesOf family: Bool?) -> Bool {
			!calledBuilders.reachesOnly(filledSiteNumbers, from: key, onRoutesOf: routeRootKey(of: key, family: family))
		}
		// Each enum's instance with its dispatcher's key, made once for the call, though every case that holds the enum asks.
		var keyedInstanceByKey = [SeamSignature.ScopeEnum.Key: (instance: Instance, dispatcherKey: String)]()
		func keyedInstance(of key: SeamSignature.ScopeEnum.Key) -> (instance: Instance, dispatcherKey: String) {
			if let found = keyedInstanceByKey[key] {
				return found
			} else {
				let instance = Instance(enumKey: key, family: familiesByKey[key]?.count == 1 ? familiesByKey[key]?.first : nil, returnsBuilderStruct: returnsBuilderStruct(key))
				let keyed = (instance: instance, dispatcherKey: instance.dispatcherKey)
				keyedInstanceByKey[key] = keyed
				return keyed
			}
		}
		// The instance that dispatches each reached enum, with its dispatcher's key, spelled once: one instance serves every
		// family that reaches the enum, which a caller fills on every family's routes alike.
		let instancesToDeclare = reachedKeys.map(keyedInstance(of:))
		// The places a case nested by type stands for are filled by the fill of the first that the builders reach: each hole's
		// index by its site, the first at a site, found the first time a case has two filled sites to order.
		var holeIndexBySite: [SeamSignature.Hole.Site: Int]?
		func holeIndex(of site: SeamSignature.Hole.Site) -> Int {
			let found = holeIndexBySite ?? Dictionary(calledBuilders.holes.enumerated().map { ($0.element.site, $0.offset) }, uniquingKeysWith: { first, _ in first })
			holeIndexBySite = found
			return found[site, default: .max]
		}
		var dispatcherKeys = [String: SeamSignature.ScopeEnum.Key]()
		for (instance, dispatcherKey) in instancesToDeclare {
			dispatcherKeys[dispatcherKey] = instance.enumKey
		}
		var dispatchers = instancesToDeclare.compactMap { instance, dispatcherKey -> FillDispatcher? in
			let key = instance.enumKey
			let family = instance.family
			guard let scopeEnum = enumsByKey[key] else { return nil }
			let cases = scopeEnum.cases.compactMap { enumCase -> Case? in
				switch enumCase.kind {
				case let .place(sites):
					let rootKey = decidesPerRoute ? family.flatMap { rootKey(ofFamily: $0, holeType: key.holeType) } : nil
					// A dispatcher is declared for an enum only where its routes reach a filled place, and a caller fills every
					// place of a hole type of a call or none, so some site of every place case is filled on the routes it serves:
					// the first in hole order, of the case's sites in their order.
					let candidateSites = sites.filter { site in filledSites.contains(site) && rootKey.map { calledBuilders.isSite(site, onRoutesOf: $0) } ?? true }
					let filledSite = candidateSites.count < 2 ? candidateSites.first : candidateSites.min { holeIndex(of: $0) < holeIndex(of: $1) }
					guard let site = filledSite, let hole = holesBySite[site] else { return nil }
					let targetKey = ScopeGenerator.fillKey(of: hole)
					return Case(name: enumCase.name, hasForwardedValue: hole.forwardedType != nil, target: Case.Target(key: targetKey, takesPassUp: false), values: enumCase.values?.fields, labelsBoundLater: enumCase.values?.labelsBoundLater ?? [])
				case let .nested(innerKey, _, _),
				     let .inner(innerKey, _, _),
				     let .fill(_, _, innerKey, _, _):
					// The routes this dispatcher serves reach the places of the enum the case holds that are on them.
					var dispatcherCase = Case(name: enumCase.name, hasForwardedValue: false, target: nil, values: enumCase.values?.fields, labelsBoundLater: enumCase.values?.labelsBoundLater ?? [])
					dispatcherCase.isLetChild = enumCase.isLetChildOfCarrier(inSendableEnum: scopeEnum.key.isSendable) && ReservedName.seamCarrier(ofEnum: scopeEnum.type) != nil
					if case .fill = enumCase.kind {
						dispatcherCase.isFillCase = true
						dispatcherCase.carriedInnerKey = SeamSignature.ScopeEnum.carriedInnerKey(of: enumCase)
					}
					guard reachesFilledSite(from: innerKey, onRoutesOf: family) else { return dispatcherCase }
					let (target, targetKey) = keyedInstance(of: innerKey)
					return Case(
						name: dispatcherCase.name,
						hasForwardedValue: false,
						target: Case.Target(key: targetKey, takesPassUp: takesPassUp(innerKey, onRoutesOf: target.family)),
						values: dispatcherCase.values,
						isFillCase: dispatcherCase.isFillCase,
						carriedInnerKey: dispatcherCase.carriedInnerKey,
						labelsBoundLater: dispatcherCase.labelsBoundLater,
						isLetChild: dispatcherCase.isLetChild,
					)
				}
			}
			// A seam's enum of a seam the called seam calls carries the deferred parameters that call passed.
			let carriesDeferredFields = !decidesPerRoute && !calledSeamTypes.contains(key.seamType)
			var dispatcher = FillDispatcher(
				key: dispatcherKey,
				isSendableFamily: key.isSendable,
				takesPassUp: takesPassUp(key, onRoutesOf: family),
				cases: cases.map { dispatcherCase in
					var dispatcherCase = dispatcherCase
					dispatcherCase.carriesDeferredFields = carriesDeferredFields
					return dispatcherCase
				},
			)
			dispatcher.takesValuesOfOuterTypes = key.describedType != nil
			dispatcher.seamType = key.seamType
			dispatcher.returnsBuilderStruct = instance.returnsBuilderStruct
			return dispatcher
		}
		// A seam's case for a builder the call's caller fills with a type whose tree leads to a place leads into the called seam's
		// levels, and out of its places to the fill's own level, whose function the call declares: the levels between are listed
		// once each (`isPassedThrough`).
		// A public mock's caller's dispatchers are each a level function that returns the level's struct, as one that returns
		// its builder struct is.
		func returnsLevelStruct(_ dispatcher: FillDispatcher) -> Bool {
			dispatcher.returnsBuilderStruct || decidesPerRoute
		}
		do {
			// The key of the first dispatcher over each enum that returns its level's struct, looked up once per case that leads into
			// a called seam. The table is made at the first look-up, and what it is made of is counted there, so making it again
			// for each case would show.
			lazy var levelDispatcherKeyByEnumKey = Dictionary(
				GenerationWork.taking(dispatchers.indices.compactMap { index in
					returnsLevelStruct(dispatchers[index]) ? dispatcherKeys[dispatchers[index].key].map { ($0, dispatchers[index].key) } : nil
				}, by: .findingFunctionsOfCarriedLevels),
				uniquingKeysWith: { first, _ in first },
			)
			func passedLevelKey(of key: SeamSignature.ScopeEnum.Key) -> String {
				"\(Self.key(of: key)) passed through"
			}
			// The levels that the cases below lead into, and those beneath them, each once.
			var levelsToPass = [SeamSignature.ScopeEnum]()
			var isPassed = Set<SeamSignature.ScopeEnum.Key>()
			/// The dispatcher key of the level of `key`, which is listed if it isn't yet, or `nil` where the call knows no such enum.
			func passedLevel(_ key: SeamSignature.ScopeEnum.Key) -> String? {
				GenerationWork.record(1, by: .findingFunctionsOfCarriedLevels)
				guard let scopeEnum = enumsByKey[key] else { return nil }
				if isPassed.insert(key).inserted {
					levelsToPass.append(scopeEnum)
				}
				return passedLevelKey(of: key)
			}
			for index in dispatchers.indices where returnsLevelStruct(dispatchers[index]) {
				guard let enumKey = dispatcherKeys[dispatchers[index].key], let scopeEnum = enumsByKey[enumKey] else { continue }
				for (caseIndex, enumCase) in scopeEnum.cases.enumerated() {
					guard case let .fill(innerKey, _?, fillLevelKey, _, _) = enumCase.kind,
					      caseIndex < dispatchers[index].cases.count,
					      dispatchers[index].cases[caseIndex].target != nil,
					      let fillLevelDispatcherKey = levelDispatcherKeyByEnumKey[fillLevelKey],
					      let levelPassedThrough = passedLevel(innerKey)
					else { continue }
					var carriedCase = Case(
						name: enumCase.name,
						hasForwardedValue: false,
						target: Case.Target(key: fillLevelDispatcherKey, takesPassUp: false, levelPassedThrough: levelPassedThrough),
						values: dispatchers[index].cases[caseIndex].values,
						labelsBoundLater: dispatchers[index].cases[caseIndex].labelsBoundLater,
					)
					// The case hands on the memo of a deferred parameter its payload carries, as the case it replaces does: the seam the
					// called seam calls bound it from what its call passed, which no declaration of the caller's is.
					carriedCase.carriesDeferredFields = dispatchers[index].cases[caseIndex].carriesDeferredFields
					dispatchers[index].cases[caseIndex] = carriedCase
				}
			}
			var passedCount = 0
			while passedCount < levelsToPass.count {
				let scopeEnum = levelsToPass[passedCount]
				passedCount += 1
				var level = FillDispatcher(
					key: passedLevelKey(of: scopeEnum.key),
					isSendableFamily: scopeEnum.key.isSendable,
					takesPassUp: false,
					cases: scopeEnum.cases.map { enumCase in
						let target: Case.Target? = switch enumCase.kind {
						case .place:
							nil
						case let .nested(heldKey, _, _),
						     let .inner(heldKey, _, _):
							passedLevel(heldKey).map { Case.Target(key: $0, takesPassUp: false) }
						case let .fill(innerKey, innerEnumType, fillLevelKey, _, _):
							// A fill of a deeper seam's place leads into that seam, and goes on at the fill's own level.
							if innerEnumType != nil, let fillLevel = passedLevel(fillLevelKey), let innerLevel = passedLevel(innerKey) {
								Case.Target(key: fillLevel, takesPassUp: false, levelPassedThrough: innerLevel)
							} else {
								nil
							}
						}
						var levelCase = Case(name: enumCase.name, hasForwardedValue: false, target: target, values: enumCase.values?.fields, labelsBoundLater: enumCase.values?.labelsBoundLater ?? [])
						// The called seam's levels are bound by calls the caller's seam makes.
						levelCase.carriesDeferredFields = true
						if case .place = enumCase.kind {
							levelCase.leavesCalledSeam = true
						}
						return levelCase
					},
				)
				level.seamType = scopeEnum.key.seamType
				level.takesValuesOfOuterTypes = true
				level.returnsBuilderStruct = true
				level.isPassedThrough = true
				dispatchers.append(level)
			}
		}
		return dispatchers
	}
}

// MARK: - Levels passed through

/// The levels of called seams that routes to a call's fills pass through (`FillDispatcher.isPassedThrough`), and what the ways
/// from each until it leaves its seam again have in common.
///
/// A fill leads into a level of a called seam, whose place leads out to the level that the fill goes on with. A way inside
/// is the same whatever comes after it, so what the ways out of a level come to is worked out once for the level, and a
/// case that leads into another seam joins two answers: the one of the level it leads into, and the one of the level it
/// goes on with. No route is listed.
struct LevelsPassedThrough {
	/// - Parameter dispatchers: A call's dispatchers (`FillDispatcher.dispatchers(of:filledSites:decidesPerRoute:)`), of which
	///   only the levels passed through are read.
	init(among dispatchers: [FillDispatcher]) {
		levels = dispatchers.filter(\.isPassedThrough)
		for (index, level) in levels.enumerated() {
			for target in level.cases.compactMap(\.target) {
				for key in [target.key, target.levelPassedThrough].compactMap(\.self) {
					readersByKey[key, default: []].append(index)
				}
			}
		}
	}

	/// What the ways from each level until it leaves its seam again come to, by the level's key. A level that no way leaves has
	/// no answer.
	///
	/// Levels can recurse, so an answer grows until no case adds to it: the work is the cases, each once for every time that
	/// an answer it reads grows.
	/// - Parameters:
	///   - outside: The answer of a way that has just left.
	///   - reading: The answer of the ways that a case of a level leads on to, with what the level and the case add in front.
	///   - following: The answer of ways that go on, after a first part, with a second.
	///   - joining: The answer of two sets of ways together.
	///   - step: What the work counts as.
	func waysOut<Ways: Equatable>(
		outside: Ways,
		reading: (FillDispatcher, FillDispatcher.Case, Ways) -> Ways,
		following: (_ first: Ways, _ second: Ways) -> Ways,
		joining: (Ways, Ways) -> Ways,
		countedAs step: GenerationWork.Step,
	) -> [String: Ways] {
		var work = 0
		defer { GenerationWork.record(work, by: step) }
		var waysByKey = [String: Ways]()
		var toVisit = Array(levels.indices)
		var isWaiting = [Bool](repeating: true, count: levels.count)
		while let index = toVisit.popLast() {
			isWaiting[index] = false
			let level = levels[index]
			var ways = waysByKey[level.key]
			for levelCase in level.cases {
				work += 1
				let waysOn: Ways? = if levelCase.leavesCalledSeam {
					outside
				} else if let target = levelCase.target, let waysAtTarget = waysByKey[target.key] {
					if let passed = target.levelPassedThrough {
						waysByKey[passed].map { following($0, waysAtTarget) }
					} else {
						waysAtTarget
					}
				} else {
					nil
				}
				guard let waysOn else { continue }
				let waysOfCase = reading(level, levelCase, waysOn)
				ways = ways.map { joining($0, waysOfCase) } ?? waysOfCase
			}
			guard ways != waysByKey[level.key] else { continue }
			waysByKey[level.key] = ways
			for reader in readersByKey[level.key, default: []] where !isWaiting[reader] {
				isWaiting[reader] = true
				toVisit.append(reader)
			}
		}
		return waysByKey
	}

	/// Whether the ways out of each level that some way leaves pass a `Sendable` level, by the level's key.
	func passesSendableLevel(countedAs step: GenerationWork.Step) -> [String: Bool] {
		guard !levels.isEmpty else { return [:] }
		return waysOut(
			outside: false,
			reading: { level, _, passes in level.isSendableFamily || passes },
			following: { $0 || $1 },
			joining: { $0 || $1 },
			countedAs: step,
		)
	}

	private let levels: [FillDispatcher]
	/// The levels, by their index, with a case that leads to the level of a key or into it.
	private var readersByKey = [String: [Int]]()
}
