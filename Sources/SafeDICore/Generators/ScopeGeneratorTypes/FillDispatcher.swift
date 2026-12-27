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
/// levels is ordinary mutual recursion. A public mock's caller declares its level functions through
/// `PublicMockLevelFunctions`, which fills some places of a level and passes the others up.
///
/// Over an enum nested by type, a case carries what its type binds before the case's property, and the fill or
/// dispatcher it hands its value to may read a value a type further out binds: that one takes it as a parameter, which
/// each case that leads to it passes from its own payload, or, where its payload does not hold it, from the dispatcher's
/// own parameter, so the value read is the one the nearest type on the actual route binds, as inline. The root
/// dispatcher, which the builder is, takes none: a value no type on the route binds is the caller's own declaration of
/// it, in scope where the dispatchers are declared. The parameters are found when the code is generated, from what the
/// fills read (`dispatcherParameters(of:fillReads:)`), a fixed point over the enums, which can recurse.
///
/// A public mock's caller decides per route (`decidesPerRoute`) when its code is generated: each route hands a fill the
/// value nearest the place, or the caller's where no level on the route binds one (`PublicMockLevelFunctions`), so
/// every route of a filled place fills it.
struct FillDispatcher: Sendable {
	struct Case: Sendable {
		let name: String
		/// Whether a place's case carries a payload struct, which every case does but one of a `@Sendable` enum nested by
		/// type, whose place is held in a `Sendable` wrapper.
		var carriesPayload = true
		let hasForwardedValue: Bool
		/// For a place's case of a level on a carried route, whether the place is held in an instantiator, so the case's member
		/// returns the builder the wrapper keeps over the struct of the fill's level, which takes the forwarded value.
		var returnsWrapperBuilder = false
		/// The fill or dispatcher the case is handed to, or `nil` when every place it reaches is passed up: in a seam's call,
		/// whose dispatcher then hands the case to `passUp`. A call of another module's public mock passes no place up by
		/// route: it declares level functions only for the builders it fills, every place of each (`PublicMockLevelFunctions`).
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
		/// How a member of a seam's carrier takes the case's values (`SeamCarrierValues`): the struct of the run they end,
		/// then each value after it; `nil` where the case's values travel positionally or as a payload struct.
		var carrierUse: SeamCarrierValues.Use?

		/// Whether the case's enum is of a seam the called seam calls, which binds the case's deferred parameters from a
		/// call of its own: their memo holds what that call passed, which no declaration of the caller's is.
		var carriesDeferredFields = false

		/// The labels the case hands on from its payload: every field but one bound from a deferred parameter of the
		/// called seam, whose memo inline never reads where the caller's own declaration is in scope.
		var carriedLabels: Set<String> {
			Set((values ?? []).filter { carriesDeferredFields || !$0.isDeferredParameter }.map(\.property.label))
		}

		/// Whether the case hands on, from its payload, `field`, a form a target takes of a label of `carriedLabels`: every
		/// form but, for a deferred parameter's field, which holds the value and its memo, a wrapper a type further out
		/// declares of the label, which a target that reads only that wrapper takes as the place's field
		/// (`ScopeGenerator.fillLabelsReadOnlyAsPlaceField`), handed on from further out, as inline reads that declaration.
		func handsOn(_ field: SeamSignature.Hole.Field) -> Bool {
			guard let carried = values?.first(where: { $0.property.label == field.property.label }), carried.isDeferredParameter else { return true }
			return field.bindsMemo || field.property.asUnwrappedProperty == carried.property.asUnwrappedProperty
		}

		struct Target: Sendable {
			var name: String
			let key: String
			/// Whether the target is a dispatcher that takes `passUp`.
			let takesPassUp: Bool
			/// For a level function an enclosing call declares, which a call inside its fill reuses by name, the structs it
			/// takes (`FillDispatcher.carriedInnerScopes`): this call's level function hands it its own struct of each type
			/// under the reused function's name for it. Empty for every other target.
			var reusedCarriedInnerScopes = [CarriedInnerScope]()
		}
	}

	let key: String
	var functionName: String
	/// What the call's allocator was asked to claim for `functionName`, which names the dispatcher apart from the call's
	/// fills and the dispatchers claimed before it (`FillNames`).
	let functionNameStem: String
	let enumType: TypeDescription
	let returnType: TypeDescription
	let isSendableFamily: Bool
	/// Whether a place the enum reaches is passed up, which the dispatcher hands to `passUp`.
	let takesPassUp: Bool
	var cases: [Case]
	/// Whether the enum is nested in a root enum, so the dispatcher can take what the types further out bind.
	var takesValuesOfOuterTypes = false
	/// The seam whose extension declares the enum.
	var seamType: TypeDescription?
	/// For the dispatcher of a seam's root enum, the name of the scope value it is handed where a fill it leads to takes
	/// that value (`SeamHoles.innerScope(at:innerKey:)`): the dispatcher's parameter is named so, and every dispatcher and
	/// fill it leads to takes the value under it.
	var innerScopeName: String?
	/// Whether the call is of a public mock, whose caller declares a level function per level and per set of values its
	/// routes bind (`PublicMockLevelFunctions`).
	var decidesPerRoute = false
	/// Whether the enum declares a builder struct the dispatcher returns, as one function per level of the seam's tree
	/// (`structDeclaration`), rather than switching over the enum: where the called seam takes the builder struct and no
	/// case of the calling seam carries the scope value the call hands its fills (`SeamHoles.innerScope(at:innerKey:)`),
	/// which its dispatchers, in their enum form, pass on.
	var returnsBuilderStruct = false
	/// For a level function of a seam's builder struct on the route to a place inside a fill of the call, one per hole type
	/// and family of the calling seam whose places the fill holds, in the order of their names
	/// (`SeamHoles.innerScopes(at:innerKey:)`): the name and type of the parameter each fill there takes the struct of its
	/// own level under, and the name the function takes the struct of its level that the caller's member for the call's case
	/// returns under, claimed by the call's allocator apart from every name in scope there. The function hands each level
	/// beneath it, and each fill, what that struct's member returns.
	var carriedInnerScopes = [CarriedInnerScope]()

	struct CarriedInnerScope: Sendable {
		let name: String
		let type: TypeDescription
		let upName: String
	}

	/// What each level function an enclosing call declares, which a case of `dispatchers` reuses by name, takes from this
	/// call, by its key: this call's struct of the type of each struct it takes, in its order, under the name the fills
	/// take that struct under, so the level functions on the way to it take those structs in turn (`dispatcherParameters`).
	static func reusedTargetReads(of dispatchers: [FillDispatcher]) -> [String: [SeamSignature.Hole.Field]] {
		var reads = [String: [SeamSignature.Hole.Field]]()
		for dispatcher in dispatchers {
			for target in dispatcher.cases.compactMap(\.target) where !target.reusedCarriedInnerScopes.isEmpty {
				reads[target.key] = target.reusedCarriedInnerScopes.compactMap { reused in
					dispatcher.carriedInnerScopes.first { $0.type == reused.type }.map { carried in
						SeamSignature.Hole.Field(property: Property(label: carried.name, typeDescription: carried.type), access: .public, declaringType: carried.type, declarationLocation: nil)
					}
				}
			}
		}
		return reads
	}

	/// The parameters each dispatcher of `dispatchers` takes, by key, labeled and typed as the fields they pass on, in the
	/// order of their labels, given the fields each fill reads that its case's payload may not carry, by the fill's key.
	/// Found as a fixed point: a dispatcher takes each value a case's target reads that the case's payload does not
	/// carry, and a root dispatcher takes none.
	///
	/// A dispatcher takes a label once per form its targets take of it, transitively, so each target is handed the label in
	/// its own form, as the root dispatcher hands it (`ScopeGenerator.FillCallerReads`): two places of one hole type, one
	/// beneath a type that binds the label lazily and one beneath a type that binds it by value, each take their own form
	/// of a level that binds none above them. An optional form whose unwrapped form a target takes too is taken as that
	/// form, since every route that reaches such a target hands it a value that is no optional. Nothing is chosen among
	/// forms, so none depends on the order the enums are met in. A form some target takes as a deferred parameter's memo
	/// (`Field.bindsMemo`) is taken as the memo (`handsForm(_:inPlaceOf:)`), which the dispatcher hands a target that takes
	/// the value as its instance (`structDeclaration`). Two forms of one label are named apart (`parameterNames(of:)`).
	static func dispatcherParameters(of dispatchers: [FillDispatcher], fillReads: [String: [SeamSignature.Hole.Field]]) -> [String: [SeamSignature.Hole.Field]] {
		var formsByLabelByKey = [String: [String: [Property: SeamSignature.Hole.Field]]]()
		for (key, fields) in fillReads {
			for field in fields {
				formsByLabelByKey[key, default: [:]][field.property.label, default: [:]][field.property] = field
			}
		}
		var changed = true
		while changed {
			changed = false
			for dispatcher in dispatchers where dispatcher.takesValuesOfOuterTypes {
				for dispatcherCase in dispatcher.cases {
					guard let target = dispatcherCase.target else { continue }
					let carried = dispatcherCase.carriedLabels
					for (label, forms) in formsByLabelByKey[target.key, default: [:]] {
						for (property, field) in forms where !carried.contains(label) || !dispatcherCase.handsOn(field) {
							guard Self.handsForm(field, inPlaceOf: formsByLabelByKey[dispatcher.key]?[label]?[property]) else { continue }
							formsByLabelByKey[dispatcher.key, default: [:]][label, default: [:]][property] = field
							changed = true
						}
					}
				}
			}
		}
		var parametersByKey = [String: [SeamSignature.Hole.Field]]()
		for dispatcher in dispatchers where dispatcher.takesValuesOfOuterTypes {
			guard let formsByLabel = formsByLabelByKey[dispatcher.key] else { continue }
			parametersByKey[dispatcher.key] = formsByLabel.keys.sorted().flatMap { label in
				let forms = formsByLabel[label, default: [:]]
				return forms.keys.sorted().compactMap { property in
					Self.unwrappedForm(of: property, among: forms) == nil ? forms[property] : nil
				}
			}
		}
		return parametersByKey
	}

	/// The form of `property`'s label among `forms` that a dispatcher takes in its place: the unwrapped form of an optional
	/// `property`, where `forms` holds it, else `nil`.
	private static func unwrappedForm(of property: Property, among forms: [Property: some Any]) -> Property? {
		guard property.typeDescription.isOptional else { return nil }
		let unwrapped = Property(label: property.label, typeDescription: property.typeDescription.unwrapped)
		return forms[unwrapped] == nil ? nil : unwrapped
	}

	/// The parameter of `parameters`, a dispatcher's, that hands `parameter`, a target's: the one of its form, or of its
	/// unwrapped form, which the dispatcher takes in place of an optional one (`dispatcherParameters(of:fillReads:)`).
	static func parameter(handing parameter: SeamSignature.Hole.Field, among parameters: [SeamSignature.Hole.Field]) -> SeamSignature.Hole.Field? {
		let formsOfLabel = Dictionary(parameters.filter { $0.property.label == parameter.property.label }.map { ($0.property, $0) }) { first, _ in first }
		return formsOfLabel[Self.unwrappedForm(of: parameter.property, among: formsOfLabel) ?? parameter.property]
	}

	/// The name each of `parameters`, a function's, is declared and passed under, by its property: its label, where no
	/// other parameter has that label, else the label and its type (`token_LazilyInstantiated__Token`), with `_` appended
	/// while another parameter has that name.
	static func parameterNames(of parameters: [SeamSignature.Hole.Field]) -> [Property: String] {
		let labelCounts = Dictionary(parameters.map { ($0.property.label, 1) }, uniquingKeysWith: +)
		var names = [Property: String]()
		var usedNames = Set(parameters.map(\.property.label).filter { labelCounts[$0] == 1 })
		for parameter in parameters {
			if labelCounts[parameter.property.label] == 1 {
				names[parameter.property] = parameter.property.label
			} else {
				var name = "\(parameter.property.label)_\(parameter.property.typeDescription.asIdentifier)"
				while usedNames.contains(name) {
					name += "_"
				}
				usedNames.insert(name)
				names[parameter.property] = name
			}
		}
		return names
	}

	/// Whether a dispatcher takes `field`, a form a target takes, in place of `existing`, the field of the same property it
	/// takes so far: a memo in place of the value, and a `SendableLazilyInstantiated` in place of a `LazilyInstantiated`. A
	/// target takes a `SendableLazilyInstantiated` only where every route that hands a memo hands it one, and another route
	/// a value only where its tree reads that wrapper too (`memosHanded(toFillOf:labels:readingSendableWrapper:among:)`), so
	/// a dispatcher on its routes is handed one too, or a value it makes one of, which it hands a target that takes the other
	/// as a memo of its own (`structDeclaration`). The order makes the form independent of the order the targets are met in.
	private static func handsForm(_ field: SeamSignature.Hole.Field, inPlaceOf existing: SeamSignature.Hole.Field?) -> Bool {
		guard let existing else { return true }
		return field.bindsMemo && (!existing.bindsMemo || (field.deferral == .deferred(isSendable: true) && existing.deferral != .deferred(isSendable: true)))
	}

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
	/// the wrapper itself at the root dispatcher (`FillCallerReads.memoArgumentByMemo`). So the tree reads the wrapper where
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
			if !labelsHandedAsMemo.isEmpty {
				for dispatcher in dispatchers {
					for dispatcherCase in dispatcher.cases {
						guard let target = dispatcherCase.target else { continue }
						let values = dispatcherCase.values ?? []
						work += values.count
						let deferredFields = dispatcherCase.carriesDeferredFields ? values.filter(\.isDeferredParameter) : []
						casesByTargetKey[target.key, default: []].append(CaseOnRoute(
							dispatcher: dispatcher,
							carriedLabels: dispatcherCase.carriedLabels,
							deferredFieldsByLabel: Dictionary(deferredFields.map { ($0.property.label, $0) }, uniquingKeysWith: { first, _ in first }),
						))
					}
				}
			}
			self.labelsHandedAsMemo = labelsHandedAsMemo
			self.casesByTargetKey = casesByTargetKey
			dispatcherKeys = dispatchers.map(\.key)
		}

		/// The labels some case hands on as a memo.
		let labelsHandedAsMemo: Set<String>

		/// What the routes to the fill or dispatcher of `key` hand of `label`.
		mutating func formsHanded(to key: String, of label: String) -> HandedForms {
			if formsByDispatcherKeyByLabel[label] == nil {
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
				if let field = route.deferredFieldsByLabel[label], route.carriedLabels.contains(label) {
					forms.memos.insert(HandedMemo(property: field.property, deferral: field.deferral))
					if let origin = field.seamParameterOrigin {
						forms.insert(origin)
					}
					if field.deferral == .deferred(isSendable: false), let seamType = route.dispatcher.seamType {
						forms.plainMemoRoutes.insert(PlainMemoRoute(seamType: seamType, receivingType: field.declaringType, receivedProperty: field.property, receivedAt: field.declarationLocation))
					}
				} else if !route.carriedLabels.contains(label), route.dispatcher.takesValuesOfOuterTypes {
					forms.formUnion(formsByDispatcherKey[route.dispatcher.key] ?? HandedForms())
				} else {
					// The case carries the value, or the root dispatcher hands the caller's declaration.
					forms.handsValue = true
				}
			}
			return forms
		}

		/// A case of a dispatcher that leads to a fill or another dispatcher, with its labels listed once, not again for each
		/// label looked up in it.
		private struct CaseOnRoute {
			let dispatcher: FillDispatcher
			let carriedLabels: Set<String>
			/// The deferred parameters' fields that a level on a carried route hands on, by label.
			let deferredFieldsByLabel: [String: SeamSignature.Hole.Field]
		}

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
	/// reaches the enum (see `dispatchers(of:filledSites:enclosingDispatchers:builderKeysDispatchedOverTheEnum:fillNames:names:innerScopeNameByKey:carriedInnerScopesByKey:decidesPerRoute:)`).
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
	/// its arguments first reach them with an explicit stack: one for each enum that reaches a filled place, which no
	/// enclosing call declares.
	///
	/// A public mock's caller passes up a place it does not fill, so a dispatcher that reaches one takes `passUp`. The plain
	/// and the `@Sendable` root enum of a hole type hold the same enums nested by type, but each one's routes reach only its
	/// own places (`CalledBuilders.routesReachOnly(_:by:)`). A caller fills every place of a hole type of a call or
	/// none (`DependencyTreeGenerator.holesFilled(byCallsOf:in:)`), so an enum both roots reach is filled on both roots'
	/// routes alike, and one dispatcher serves both.
	/// - Parameters:
	///   - enclosingCarriedInnerScopes: The structs each level function of `enclosingDispatchers` takes, by its key.
	///   - decidesPerRoute: Whether the call is of a public mock (see `FillDispatcher.decidesPerRoute`).
	static func dispatchers(
		of calledBuilders: CalledBuilders,
		filledSites: Set<SeamSignature.Hole.Site>,
		enclosingDispatchers: [String: String],
		fillNames: [String: String],
		names: inout GeneratedNameAllocator,
		innerScopeNameByKey: [SeamSignature.ScopeEnum.Key: String] = [:],
		carriedInnerScopesByKey: [SeamSignature.ScopeEnum.Key: [(name: String, type: TypeDescription)]] = [:],
		enclosingCarriedInnerScopes: [String: [CarriedInnerScope]] = [:],
		decidesPerRoute: Bool = false,
	) -> [FillDispatcher] {
		let enumsByKey = calledBuilders.enumsByKey
		let holesBySite = calledBuilders.holeBySite
		let builtTypeByHoleType = calledBuilders.holes.builtTypeByHoleType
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
		// The hole types of the builders whose enums an enclosing call declares dispatchers over, found once for the call.
		var holeTypesEnclosingDispatchersServe = Set<SeamSignature.HoleType>()
		for builder in calledBuilders.builders where !enclosingDispatchers.isEmpty && enclosingDispatchers[Self.key(of: builder.enumKey)] != nil {
			holeTypesEnclosingDispatchersServe.insert(builder.enumKey.holeType)
		}
		// Whether each enum's dispatcher returns its builder struct, found once for each enum the call asks about, which each
		// instance and each case that holds the enum asks again.
		var returnsBuilderStructByKey = [SeamSignature.ScopeEnum.Key: Bool]()
		/// Whether the dispatcher of the enum of `key` returns its builder struct (`FillDispatcher.returnsBuilderStruct`).
		/// An enclosing call that declares its dispatchers over the enum, which this call reuses, keeps it from declaring
		/// any of its own of the hole type. A public mock's caller's dispatchers are the struct's levels by other means
		/// (`PublicMockLevelFunctions`).
		func returnsBuilderStruct(_ key: SeamSignature.ScopeEnum.Key) -> Bool {
			if let found = returnsBuilderStructByKey[key] {
				return found
			} else {
				let returns = !decidesPerRoute
					&& builderStructKeys.contains(key)
					&& !innerScopeNameByKey.keys.contains { $0.seamType == key.seamType && $0.holeType == key.holeType && carriedInnerScopesByKey[$0] == nil }
					&& !holeTypesEnclosingDispatchersServe.contains(key.holeType)
				returnsBuilderStructByKey[key] = returns
				return returns
			}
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
				      enclosingDispatchers.isEmpty || enclosingDispatchers[Self.key(of: key, returnsBuilderStruct: returnsBuilderStruct(key))] == nil,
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
		// The call's own dispatchers' names, read before the enclosing calls', which they hide: the enclosing calls' are read
		// where they are, never copied, since a call deep in a chain of fills has every call above it enclosing it.
		var dispatcherNames = [String: String]()
		// Each declared instance's name stem, in the order of `instancesToDeclare`: `nil` for one of no enum of the call.
		var dispatcherNameStems = [String?]()
		for (instance, dispatcherKey) in instancesToDeclare {
			let stem = enumsByKey[instance.enumKey].map { scopeEnum in
				// An enum nested by type is named after its own enum too.
				let enumName = scopeEnum.rootTypeName == nil ? "" : "_\(scopeEnum.typeName)"
				return ScopeGenerator.functionName(toBuildPropertyNamed: "\(scopeEnum.builderLabel.spelledWithoutBackticks)_\(DependencyTreeGenerator.seamStem(of: instance.enumKey.seamType))\(enumName)".spelledAsIdentifier)
			}
			dispatcherNameStems.append(stem)
			if let stem {
				dispatcherNames[dispatcherKey] = names.claim(stem)
			}
		}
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
		var dispatchers = zip(instancesToDeclare, dispatcherNameStems).compactMap { declared, functionNameStem -> FillDispatcher? in
			let (instance, dispatcherKey) = declared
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
					return Case(name: enumCase.name, carriesPayload: enumCase.values != nil, hasForwardedValue: hole.forwardedType != nil, target: Case.Target(name: fillNames[targetKey] ?? "", key: targetKey, takesPassUp: false), values: enumCase.values?.fields, labelsBoundLater: enumCase.values?.labelsBoundLater ?? [])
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
						target: Case.Target(name: dispatcherNames[targetKey] ?? enclosingDispatchers[targetKey] ?? "", key: targetKey, takesPassUp: takesPassUp(innerKey, onRoutesOf: target.family), reusedCarriedInnerScopes: enclosingCarriedInnerScopes[targetKey] ?? []),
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
			let carrierValues = calledBuilders.carrierValuesBySeam[key.seamType]
			var dispatcher = FillDispatcher(
				key: dispatcherKey,
				functionName: dispatcherNames[dispatcherKey] ?? "",
				functionNameStem: functionNameStem ?? "",
				enumType: scopeEnum.type,
				// The most explicit of the places' spellings, as the called seam's builder spells it (`builtTypeByHoleType`).
				returnType: builtTypeByHoleType[key.holeType] ?? key.holeType.builtType,
				isSendableFamily: key.isSendable,
				takesPassUp: takesPassUp(key, onRoutesOf: family),
				cases: cases.map { dispatcherCase in
					var dispatcherCase = dispatcherCase
					dispatcherCase.carriesDeferredFields = carriesDeferredFields
					// As `calledBuilders.carrierUse(ofEnum:fields:)` finds it.
					if let fields = dispatcherCase.values, !fields.isEmpty, let carrierValues {
						dispatcherCase.carrierUse = carrierValues.use(ofEnum: scopeEnum.type, fields: fields)
					}
					return dispatcherCase
				},
			)
			dispatcher.takesValuesOfOuterTypes = key.describedType != nil
			dispatcher.seamType = key.seamType
			dispatcher.innerScopeName = key.describedType == nil ? innerScopeNameByKey[key] : nil
			dispatcher.decidesPerRoute = decidesPerRoute
			dispatcher.returnsBuilderStruct = instance.returnsBuilderStruct
			return dispatcher
		}
		// A seam's case for a builder the call's caller fills with a type whose tree leads to a place returns the called seam's
		// struct over the struct of the fill's own level: a level function for each level of the called seam, and of each seam it
		// passes a place up from, carrying that struct, whose places return the fill's own level's struct.
		// The fill's level each level function of a seam the called seam calls on the way to a fill leads to, by the function's
		// key: where this call's own caller carries a struct to that level, the function carries it too.
		var fillLevelKeyByCarriedDispatcherKey = [String: SeamSignature.ScopeEnum.Key]()
		// A public mock's caller's dispatchers are each a level function that returns the level's struct, as one that returns
		// its builder struct is (`PublicMockLevelFunctions`).
		func returnsLevelStruct(_ dispatcher: FillDispatcher) -> Bool {
			dispatcher.returnsBuilderStruct || decidesPerRoute
		}
		do {
			/// A level of a seam on a carried route, and the fills' levels its places lead to, nearest first: the last is a level
			/// of the called seam's own enums, which the call's dispatchers return; each before it is a level of a seam whose
			/// fill of a deeper seam's place the route passes through, itself carried by the levels after it.
			struct CarriedLevel: Hashable {
				let key: SeamSignature.ScopeEnum.Key
				let fillLevelKeys: [SeamSignature.ScopeEnum.Key]
			}
			func carriedDispatcherKey(of level: CarriedLevel) -> String {
				"\(Self.key(of: level.key, returnsBuilderStruct: true)) carrying \(level.fillLevelKeys.map(\.spelling).joined(separator: " carrying "))"
			}
			var carriedDispatchers = [FillDispatcher]()
			var declaredLevels = Set<CarriedLevel>()
			// The function each carried level's key names, and the first dispatcher over each enum that returns its level's struct,
			// each looked up once per level: a call has as many levels as places. The table is made at the first look-up, and what
			// it is made of is counted there, so making it again for each level would show.
			var functionNameByCarriedDispatcherKey = [String: String]()
			lazy var levelDispatcherIndexByKey = Dictionary(
				GenerationWork.taking(dispatchers.indices.compactMap { index in
					returnsLevelStruct(dispatchers[index]) ? dispatcherKeys[dispatchers[index].key].map { ($0, index) } : nil
				}, by: .findingFunctionsOfCarriedLevels),
				uniquingKeysWith: { first, _ in first },
			)
			var lookUps = 0
			/// What a level's struct whose places lead to `fillLevelKeys` is generic over: the struct of the nearest fill's level,
			/// over what the levels after it make of the built type.
			func carriedReturnType(of fillLevelKeys: ArraySlice<SeamSignature.ScopeEnum.Key>, builtType: TypeDescription) -> TypeDescription? {
				guard let nearestFillLevelKey = fillLevelKeys.first, let fillLevelEnum = enumsByKey[nearestFillLevelKey] else { return nil }
				let generic = fillLevelKeys.count == 1 ? builtType : carriedReturnType(of: fillLevelKeys.dropFirst(), builtType: builtType)
				return generic.map { ReservedName.levelType(ofEnum: fillLevelEnum.type, built: $0) }
			}
			/// What declaring `level`'s function needs, or `nil` where it declares none.
			func parts(of level: CarriedLevel) -> (nearestFillLevelKey: SeamSignature.ScopeEnum.Key, ownFillLevelKey: SeamSignature.ScopeEnum.Key, fillLevelDispatcher: FillDispatcher, fillLevelEnum: SeamSignature.ScopeEnum, scopeEnum: SeamSignature.ScopeEnum, returnType: TypeDescription)? {
				lookUps += 1
				guard let nearestFillLevelKey = level.fillLevelKeys.first,
				      let ownFillLevelKey = level.fillLevelKeys.last,
				      let fillLevelDispatcher = levelDispatcherIndexByKey[ownFillLevelKey].map({ dispatchers[$0] }),
				      let fillLevelEnum = enumsByKey[nearestFillLevelKey],
				      let scopeEnum = enumsByKey[level.key],
				      let returnType = carriedReturnType(of: level.fillLevelKeys[...], builtType: fillLevelDispatcher.returnType)
				else { return nil }
				return (nearestFillLevelKey, ownFillLevelKey, fillLevelDispatcher, fillLevelEnum, scopeEnum, returnType)
			}
			/// The level a case of `level` leads on to: `nil` for a place's case where the places are the fill's own level's,
			/// and for a fill's case that leads no further.
			func nextLevel(after enumCase: SeamSignature.ScopeEnum.Case, of level: CarriedLevel) -> CarriedLevel? {
				switch enumCase.kind {
				case .place:
					// A place of a seam further out on the route leads to that seam's level, itself carried.
					level.fillLevelKeys.count == 1 ? nil : level.fillLevelKeys.first.map { CarriedLevel(key: $0, fillLevelKeys: Array(level.fillLevelKeys.dropFirst())) }
				case let .nested(heldKey, _, _),
				     let .inner(heldKey, _, _):
					CarriedLevel(key: heldKey, fillLevelKeys: level.fillLevelKeys)
				case let .fill(innerKey, innerEnumType, fillLevelKey, _, _):
					// A fill of a deeper seam's place that leads on: its levels lead to the fill's level, then on as this level does.
					innerEnumType == nil ? nil : CarriedLevel(key: innerKey, fillLevelKeys: [fillLevelKey] + level.fillLevelKeys)
				}
			}
			/// The name of `level`'s function before it is claimed: the builder label of the nearest fill's level, the stems of
			/// that level's seam and `level`'s, and, for a nested enum or where `qualifiesEnum`, the enum's name.
			func unclaimedFunctionName(of level: CarriedLevel, nearestFillLevelKey: SeamSignature.ScopeEnum.Key, fillLevelEnum: SeamSignature.ScopeEnum, scopeEnum: SeamSignature.ScopeEnum, qualifiesEnum: Bool) -> String {
				let enumName = if qualifiesEnum {
					"_" + [scopeEnum.rootTypeName, scopeEnum.typeName].compactMap(\.self).joined(separator: "_")
				} else {
					scopeEnum.rootTypeName == nil ? "" : "_\(scopeEnum.typeName)"
				}
				return "\(fillLevelEnum.builderLabel.spelledWithoutBackticks)_\(DependencyTreeGenerator.seamStem(of: nearestFillLevelKey.seamType))_\(DependencyTreeGenerator.seamStem(of: level.key.seamType))\(enumName)"
			}
			// The levels the cases below lead to, each with the case it carries.
			var carriedFillCases = [(index: Int, caseIndex: Int, level: CarriedLevel)]()
			for index in dispatchers.indices where returnsLevelStruct(dispatchers[index]) {
				guard let enumKey = dispatcherKeys[dispatchers[index].key], let scopeEnum = enumsByKey[enumKey] else { continue }
				for (caseIndex, enumCase) in scopeEnum.cases.enumerated() {
					guard case let .fill(innerKey, _?, fillLevelKey, _, _) = enumCase.kind,
					      caseIndex < dispatchers[index].cases.count,
					      dispatchers[index].cases[caseIndex].target != nil
					else { continue }
					carriedFillCases.append((index, caseIndex, CarriedLevel(key: innerKey, fillLevelKeys: [fillLevelKey])))
				}
			}
			// The enums of the levels that declare a function, by the name each would take: two levels of one builder label and
			// seam pair whose enums are roots, as a seam's plain and `@Sendable` root enums or two root enums under one fill's
			// builder are, would take one name, which the allocator would name apart in the order it meets them, the builder
			// labels' order. Each such level takes its enum's name instead, and none keeps the bare one.
			var enumKeysByUnclaimedFunctionName = [String: Set<SeamSignature.ScopeEnum.Key>]()
			var levelsToReach = carriedFillCases.map(\.level)
			var reachedLevels = Set<CarriedLevel>()
			while let level = levelsToReach.popLast() {
				guard reachedLevels.insert(level).inserted, let levelParts = parts(of: level) else { continue }
				enumKeysByUnclaimedFunctionName[unclaimedFunctionName(of: level, nearestFillLevelKey: levelParts.nearestFillLevelKey, fillLevelEnum: levelParts.fillLevelEnum, scopeEnum: levelParts.scopeEnum, qualifiesEnum: false), default: []].insert(level.key)
				levelsToReach += levelParts.scopeEnum.cases.compactMap { nextLevel(after: $0, of: level) }
			}
			/// The target of a case that leads to `level`, declaring its function and those of the levels beneath it first.
			func carriedTarget(_ level: CarriedLevel) -> Case.Target? {
				guard case let (nearestFillLevelKey, ownFillLevelKey, fillLevelDispatcher, fillLevelEnum, scopeEnum, returnType)? = parts(of: level) else { return nil }
				let key = carriedDispatcherKey(of: level)
				if declaredLevels.insert(level).inserted {
					let unclaimedName = unclaimedFunctionName(of: level, nearestFillLevelKey: nearestFillLevelKey, fillLevelEnum: fillLevelEnum, scopeEnum: scopeEnum, qualifiesEnum: false)
					let qualifiesEnum = enumKeysByUnclaimedFunctionName[unclaimedName, default: []].count > 1
					let functionNameStem = ScopeGenerator.functionName(toBuildPropertyNamed: unclaimedFunctionName(of: level, nearestFillLevelKey: nearestFillLevelKey, fillLevelEnum: fillLevelEnum, scopeEnum: scopeEnum, qualifiesEnum: qualifiesEnum).spelledAsIdentifier)
					let functionName = names.claim(functionNameStem)
					functionNameByCarriedDispatcherKey[key] = functionNameByCarriedDispatcherKey[key] ?? functionName
					let index = carriedDispatchers.count
					carriedDispatchers.append(FillDispatcher(
						key: key,
						functionName: functionName,
						functionNameStem: functionNameStem,
						enumType: scopeEnum.type,
						returnType: returnType,
						isSendableFamily: level.key.isSendable,
						takesPassUp: false,
						cases: [],
					))
					carriedDispatchers[index].seamType = level.key.seamType
					let cases = scopeEnum.cases.map { enumCase -> Case in
						// Every place of the called seam's builder is filled with the one fulfilling type, whose own level the fill's
						// struct is: the call's, or a seam's further out on the route, itself carried.
						let target: Case.Target? = if case .place = enumCase.kind, level.fillLevelKeys.count == 1 {
							Case.Target(name: fillLevelDispatcher.functionName, key: fillLevelDispatcher.key, takesPassUp: false)
						} else {
							nextLevel(after: enumCase, of: level).flatMap(carriedTarget)
						}
						var dispatcherCase = Case(name: enumCase.name, carriesPayload: enumCase.values != nil, hasForwardedValue: false, target: target, values: enumCase.values?.fields, labelsBoundLater: enumCase.values?.labelsBoundLater ?? [])
						// The called seam's levels are bound by calls the caller's seam makes.
						dispatcherCase.carriesDeferredFields = true
						dispatcherCase.isLetChild = enumCase.isLetChildOfCarrier(inSendableEnum: scopeEnum.key.isSendable) && ReservedName.seamCarrier(ofEnum: scopeEnum.type) != nil
						dispatcherCase.carrierUse = calledBuilders.carrierUse(ofEnum: scopeEnum, fields: enumCase.values?.fields ?? [])
						// A place's site path ends at its property.
						if case let .place(sites) = enumCase.kind {
							dispatcherCase.returnsWrapperBuilder = sites.first?.path.last?.propertyType.isAnyInstantiator ?? false
						}
						return dispatcherCase
					}
					carriedDispatchers[index].cases = cases
					carriedDispatchers[index].takesValuesOfOuterTypes = true
					carriedDispatchers[index].returnsBuilderStruct = true
					fillLevelKeyByCarriedDispatcherKey[key] = ownFillLevelKey
				}
				lookUps += 1
				return Case.Target(name: functionNameByCarriedDispatcherKey[key] ?? "", key: key, takesPassUp: false)
			}
			for (index, caseIndex, level) in carriedFillCases {
				guard let target = carriedTarget(level) else { continue }
				var carriedCase = Case(
					name: dispatchers[index].cases[caseIndex].name,
					hasForwardedValue: false,
					target: target,
					values: dispatchers[index].cases[caseIndex].values,
					labelsBoundLater: dispatchers[index].cases[caseIndex].labelsBoundLater,
				)
				// The case hands on the memo of a deferred parameter its payload carries, as the case it replaces does: the seam the
				// called seam calls bound it from what its call passed, which no declaration of the caller's is.
				carriedCase.carriesDeferredFields = dispatchers[index].cases[caseIndex].carriesDeferredFields
				dispatchers[index].cases[caseIndex] = carriedCase
			}
			dispatchers += carriedDispatchers
			if lookUps > 0 {
				GenerationWork.record(lookUps, by: .findingFunctionsOfCarriedLevels)
			}
		}
		// The level functions on the route from the called seam's root to a place inside a fill take the struct of their level.
		// A fill that holds places of several hole types or families of the calling seam is handed a struct for each, so its
		// level functions take each under a name of its own, after the fill's parameter it leads to, which names the builder
		// whose route leads there: never a position, which would move to another type when the types are renamed.
		// A level reached from two roots takes the list of the root whose key spells first. Every root here is the called
		// seam's root of a hole type and family, and a level a root reaches has its hole type, so two roots that share a level
		// differ only in family, and the `@Sendable` root's list comes first, whatever the names. That is the list the level
		// needs: the `@Sendable` root reaches it from inside a `@Sendable` function, so each place beneath it is built in one on
		// that route, and a case whose places are built in one on one route and not on another, with a fill that holds a place,
		// is rejected (`placeInsideFillOfCaseOfBothRootEnums`); each fill beneath the level that the list reaches is a fill of a
		// `@Sendable` place, which takes the `@Sendable` family's structs.
		var carriedInnerScopesByLevel = [SeamSignature.ScopeEnum.Key: [(name: String, type: TypeDescription)]]()
		for (rootKey, carried) in carriedInnerScopesByKey.sorted(by: { $0.key.spelling < $1.key.spelling }) {
			var keysToVisit = [rootKey]
			while let key = keysToVisit.popLast() {
				guard carriedInnerScopesByLevel[key] == nil else { continue }
				carriedInnerScopesByLevel[key] = carried
				keysToVisit += enumsByKey[key]?.cases.compactMap(SeamSignature.ScopeEnum.heldKey(of:)) ?? []
			}
		}
		if !carriedInnerScopesByLevel.isEmpty {
			// A level function takes the values its cases' targets read under their labels beside the struct of its level, so
			// that struct's name is claimed apart from every label a carried level's cases hold too, which stay unclaimed: no
			// other name moves for them.
			var labelsOfCarriedLevels = Set<String>()
			for key in carriedInnerScopesByLevel.keys {
				for enumCase in enumsByKey[key]?.cases ?? [] {
					labelsOfCarriedLevels.formUnion((enumCase.values?.fields ?? []).map(\.property.label))
				}
			}
			func claimUpName(_ base: String) -> String {
				var name = base
				while labelsOfCarriedLevels.contains(name) || names.taken.contains(name) {
					name = "\(name)_".spelledAsJoinedIdentifier
				}
				return names.claim(name)
			}
			var upNameByCarriedName = [String: String]()
			var singleUpName: String?
			for (_, carried) in carriedInnerScopesByKey.sorted(by: { $0.key.spelling < $1.key.spelling }) {
				if carried.count == 1 {
					singleUpName = singleUpName ?? claimUpName("up")
				} else {
					for carriedInnerScope in carried where upNameByCarriedName[carriedInnerScope.name] == nil {
						upNameByCarriedName[carriedInnerScope.name] = claimUpName("up_\(carriedInnerScope.name.dropFirst(ReservedName.builderFunctionNamePrefix.count))")
					}
				}
			}
			dispatchers = dispatchers.map { dispatcher in
				var dispatcher = dispatcher
				guard returnsLevelStruct(dispatcher), let key = dispatcherKeys[dispatcher.key] ?? fillLevelKeyByCarriedDispatcherKey[dispatcher.key], let carried = carriedInnerScopesByLevel[key] else { return dispatcher }
				dispatcher.carriedInnerScopes = carried.map { CarriedInnerScope(name: $0.name, type: $0.type, upName: (carried.count == 1 ? singleUpName : upNameByCarriedName[$0.name]) ?? "") }
				// A deeper seam's root on the route takes the struct of its level as a level nested by type does; the called seam's
				// root is handed it by the call.
				if carriedInnerScopesByKey[key] == nil {
					dispatcher.takesValuesOfOuterTypes = true
				}
				return dispatcher
			}
		}
		return dispatchers
	}

	/// The type a level's struct is generic over on a carried route, given `returnType`, what the level's function returns
	/// its struct over: `carriedType`, the caller's struct of the fill's own level, in place of the built type, inside the
	/// structs of the fills' levels a deeper seam's level returns its struct over.
	static func carried(_ carriedType: TypeDescription, through returnType: TypeDescription) -> TypeDescription {
		switch returnType {
		case let .nested(name, parentType, generics) where ReservedName.namesLevelType(name) && generics.count == 1:
			.nested(name: name, parentType: parentType, generics: [carried(carriedType, through: generics[0])])
		// A level a route carries is always spelled qualified: a carrier by its seam, which another module fills, and a
		// builder struct by its enum.
		case .void, .simple, .nested, .composition, .optional, .implicitlyUnwrappedOptional, .some, .any, .metatype, .attributed, .array, .dictionary, .tuple, .closure, .variadic, .unknown:
			carriedType
		}
	}
}
