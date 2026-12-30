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

/// The short form of the types a module's mocks enter the places of their loops with, for loops with few places
/// (`MockEnteredPlacesUse.takesShortForm`).
extension MockEnteredSlot {
	/// The lines, unindented, a module writes once before its mocks where a path in them holds few places: the types
	/// `mockEnteredPlacesDeclaration` declares, with the members a mock's code calls and what those need, and no others.
	///
	/// A place holds its slot, its configuration and the place above it, and a lookup walks up from the nearest place. It
	/// finds the place `mockEnteredPlacesDeclaration`'s lookup finds, and takes no more steps than a path holds places. A
	/// module's loops are nearly always this small, and the bits, jumps and tables by type that make the lookup of a long
	/// path fast took the compiler longer than the rest of a small module's mocks.
	///
	/// The box of a plain place is the class that makes its configuration, since a cast to that class finds the places of one
	/// configuration type alone, as a cast to the struct around it does.
	/// - Parameter form: The form the places take, as in `mockEnteredPlacesDeclaration`.
	/// - Parameter use: What the calls of the module's mocks ask of the places.
	static func mockEnteredShortPlacesDeclaration(form: MockEnteredPlacesDeclarationForm, use: MockEnteredPlacesUse) -> [String] {
		let writer = ShortPlacesWriter(form: form, use: use)
		return writer.boxDeclaration + writer.placeDeclaration + writer.enteredDeclaration
			+ ["let \(form.noneEnteredName) = \(form.enteredTypeName)(\(ReservedName.mockEnteredConfigurationMemberName): ())"]
	}

	/// Writes the declarations of the short form.
	private struct ShortPlacesWriter {
		let form: MockEnteredPlacesDeclarationForm
		let use: MockEnteredPlacesUse

		private var isSendable: Bool {
			form != .plain
		}

		private var readsNearest: Bool {
			use.readsNearestOfType || use.entersNearest || use.readsFieldBeforeNearest
		}

		/// The type a place holds its configuration in.
		private var box: String {
			isSendable ? form.configuredTypeName : made
		}

		/// The label a place's box and the struct a function is handed take a configuration under.
		private var boxLabel: String {
			isSendable ? configuration : "made"
		}

		/// The configuration a function is handed, boxed: the class that makes a plain one, or a `Sendable` one itself.
		private var boxedType: String {
			isSendable ? "Handed" : "\(made)<Handed>"
		}

		private var constraint: String {
			isSendable ? "<Handed: Sendable>" : "<Handed>"
		}

		private var handedType: String {
			isSendable ? "@autoclosure () -> Handed" : "@autoclosure @escaping () -> Handed"
		}

		private var boxedHanded: String {
			isSendable ? "handed()" : "\(made)<Handed>(handed)"
		}

		private var indent: String {
			ScopeGenerator.standardIndent
		}

		private var made: String {
			ReservedName.mockEnteredMadeTypeName
		}

		private var configuration: String {
			ReservedName.mockEnteredConfigurationMemberName
		}

		private var hidden: String {
			ReservedName.mockEnteredHiddenValuesMemberName
		}

		private var isLeftOut: String {
			ReservedName.mockEnteredIsLeftOutMemberName
		}

		private var sharedWalkKey: String {
			ReservedName.mockEnteringSharingWalkKeyArgumentLabel
		}

		private var builtAlike: String {
			ReservedName.mockEnteringBuiltAlikeArgumentLabel
		}

		/// The numbers a call of a slot hands beside it, which its place keeps: of the walk key it shares, and of the way it
		/// builds its type.
		private var groups: [String] {
			(use.sharesWalkKeys ? [sharedWalkKey] : []) + (use.tellsConstructionsApart ? [builtAlike] : [])
		}

		/// What each place and value made of a value that hides others carries on.
		private var hiddenCarriedOn: String {
			use.hidesValues ? ", \(hidden): \(hidden)" : ""
		}

		/// What a place holds of a value of the type `boxedType` named `value`.
		private func boxing(_ value: String) -> String {
			isSendable ? "\(box)(\(configuration): \(value))" : value
		}

		var boxDeclaration: [String] {
			guard !isSendable else {
				return [
					"nonisolated struct \(box)<Configuration: Sendable>: Sendable {",
					"\(indent)let \(configuration): Configuration",
					"}",
				]
			}
			return MockEnteredSlot.madeDeclaration
		}

		var placeDeclaration: [String] {
			let members = [("slot", "Int")]
				+ (readsNearest ? [("isNearestOfType", "Bool")] : [])
				+ (use.leavesOut ? [(isLeftOut, "Bool")] : [])
				+ (use.hidesValues ? [(hidden, "Set<Int>")] : [])
				+ [("configured", isSendable ? "any Sendable" : "AnyObject"), ("above", "\(form.placeTypeName)?")]
			let kept = members + groups.map { ($0, "Int?") }
			let parameters = members.map { "\($0.0): \($0.1)" } + groups.map { "\($0): Int? = nil" }
			return ["nonisolated final class \(form.placeTypeName)\(isSendable ? ": Sendable" : "") {"]
				+ kept.map { "\(indent)let \($0.0): \($0.1)" }
				+ ["\(indent)init(\(parameters.joined(separator: ", "))) {"]
				+ kept.map { "\(indent)\(indent)self.\($0.0) = \($0.0)" }
				+ ["\(indent)}", "}"]
		}

		var enteredDeclaration: [String] {
			var lines = ["nonisolated struct \(form.enteredTypeName)<Configuration\(isSendable ? ": Sendable" : "")>\(isSendable ? ": Sendable" : "") {"]
			let leftOutParameter = (use.leavesOut ? ", \(isLeftOut): Bool = false" : "") + (use.hidesValues ? ", \(hidden): Set<Int> = []" : "")
			let leftOutArgument = (use.leavesOut ? ", \(isLeftOut): \(isLeftOut)" : "") + hiddenCarriedOn
			if isSendable {
				lines += [
					"\(indent)let \(configuration): Configuration",
					"\(indent)var top: \(form.placeTypeName)?",
				]
				if use.leavesOut {
					lines.append("\(indent)var \(isLeftOut) = false")
				}
				if use.hidesValues {
					lines.append("\(indent)var \(hidden): Set<Int> = []")
				}
			} else {
				lines += [
					"\(indent)init(\(configuration): @autoclosure @escaping () -> Configuration) {",
					"\(indent)\(indent)self.init(made: \(made)<Configuration>(\(configuration)), top: nil)",
					"\(indent)}",
					"\(indent)init(made: \(made)<Configuration>, top: \(form.placeTypeName)?\(leftOutParameter)) {",
					"\(indent)\(indent)self.made = made",
					"\(indent)\(indent)self.top = top",
				]
				if use.leavesOut {
					lines.append("\(indent)\(indent)self.\(isLeftOut) = \(isLeftOut)")
				}
				if use.hidesValues {
					lines.append("\(indent)\(indent)self.\(hidden) = \(hidden)")
				}
				lines += [
					"\(indent)}",
					"\(indent)let made: \(made)<Configuration>",
					"\(indent)var \(configuration): Configuration { made.\(configuration) }",
					"\(indent)let top: \(form.placeTypeName)?",
				]
				if use.leavesOut {
					lines.append("\(indent)let \(isLeftOut): Bool")
				}
				if use.hidesValues {
					lines.append("\(indent)let \(hidden): Set<Int>")
				}
			}
			if use.leavesOut {
				lines.append("\(indent)var \(ReservedName.mockEnteredLeavingOutMemberName): \(form.enteredTypeName)<Configuration> { \(form.enteredTypeName)<Configuration>(\(boxLabel): \(boxLabel), top: top, \(isLeftOut): true\(hiddenCarriedOn)) }")
			}
			if use.hidesValues {
				lines += hidingValuesFunction(form: form, leavesOut: use.leavesOut)
			}
			if use.slotCount > 0 {
				lines += [
					"\(indent)func place(of slot: Int) -> \(form.placeTypeName)? {",
					"\(indent)\(indent)var next = top",
					"\(indent)\(indent)while let place = next, place.slot != slot {",
					"\(indent)\(indent)\(indent)next = place.above",
					"\(indent)\(indent)}",
					"\(indent)\(indent)return next",
					"\(indent)}",
				]
			}
			if readsNearest {
				lines += nearestFunction(tellsConstructionsApart: false)
			}
			if use.slotCount > 0 {
				if use.readsFieldBeforeNearest {
					lines += enteringFieldFirstFunction
				}
				if !use.readsFieldBeforeNearest || use.alsoEntersNearestFirst {
					lines += enteringFunction
				}
			}
			if use.entersNearest {
				lines += [
					"\(indent)func \(ReservedName.mockEnteringNearestFunctionName)\(constraint)(_ handed: \(handedType)) -> \(form.enteredTypeName)<Handed> {",
					"\(indent)\(indent)let \(boxLabel) = \(boxedHanded)",
					"\(indent)\(indent)return \(entered(slot: "-1", isNearestOfType: "true", isLeftOut: isLeftOut))",
					"\(indent)}",
				]
			}
			if use.passes {
				lines += [
					"\(indent)func \(ReservedName.mockPassingFunctionName)\(constraint)(_ handed: \(handedType)) -> \(form.enteredTypeName)<Handed> {",
					"\(indent)\(indent)\(form.enteredTypeName)<Handed>(\(boxLabel): \(boxedHanded), top: top\(leftOutArgument))",
					"\(indent)}",
				]
			}
			lines.append("}")
			return lines
		}

		/// The value a function is handed that has entered a new place, whose configuration is the local value `boxLabel`.
		/// - Parameter groups: The numbers the place keeps beside its slot, each under its own name.
		private func entered(slot: String, isNearestOfType: String, isLeftOut leftOut: String, groups: [String] = []) -> String {
			let nearestArgument = readsNearest ? ", isNearestOfType: \(isNearestOfType)" : ""
			let leftOutArgument = (use.leavesOut ? ", \(isLeftOut): \(leftOut)" : "") + hiddenCarriedOn
			return "\(form.enteredTypeName)<Handed>(\(boxLabel): \(boxLabel), top: \(form.placeTypeName)(slot: \(slot)\(nearestArgument)\(leftOutArgument), configured: \(boxing(boxLabel)), above: top\(groups.map { ", \($0): \($0)" }.joined()))\(leftOutArgument))"
		}

		/// The function that finds the nearest place of a type, `nil` where that place is left out, or where it isn't and the
		/// caller asks for one left out (`MockEnteredPlacesUse.findsNearestLeftOut`); where
		/// `tellsConstructionsApart`, only among the places entered to build the type the way it is handed.
		private func nearestFunction(tellsConstructionsApart: Bool) -> [String] {
			let found = "found\(isSendable ? ".\(configuration)" : "")"
			let findsLeftOut = use.findsNearestLeftOut && !tellsConstructionsApart
			let value = if findsLeftOut {
				"place.\(isLeftOut) == \(isLeftOut) ? \(found) : nil"
			} else {
				use.leavesOut ? "place.\(isLeftOut) ? nil : \(found)" : found
			}
			return [
				"\(indent)func nearest\(constraint)(_: Handed.Type\(tellsConstructionsApart ? ", \(builtAlike): Int?" : "")\(findsLeftOut ? ", \(isLeftOut): Bool = false" : "")) -> \(boxedType)? {",
				"\(indent)\(indent)var next = top",
				"\(indent)\(indent)while let place = next {",
				"\(indent)\(indent)\(indent)if place.isNearestOfType\(tellsConstructionsApart ? ", place.\(builtAlike) == \(builtAlike)" : ""), let found = place.configured as? \(box)<Handed> {",
				"\(indent)\(indent)\(indent)\(indent)return \(value)",
				"\(indent)\(indent)\(indent)}",
				"\(indent)\(indent)\(indent)next = place.above",
				"\(indent)\(indent)}",
				"\(indent)\(indent)return nil",
				"\(indent)}",
			]
		}

		/// The lines that return a function to the place entered before under its call's slot.
		private var returnToPlaceOfSlot: [String] {
			let found = "found\(isSendable ? ".\(configuration)" : "")"
			let value = use.leavesOut ? "place.\(isLeftOut) && \(isLeftOut) ? \(boxedHanded) : \(found)" : found
			return [
				"\(indent)\(indent)if let place = place(of: slot), let found = place.configured as? \(box)<Handed> {",
				"\(indent)\(indent)\(indent)return \(form.enteredTypeName)<Handed>(\(boxLabel): \(value), top: place\(use.leavesOut ? ", \(isLeftOut): place.\(isLeftOut)" : "")\(hiddenValuesOfPlace(hidesValues: use.hidesValues, keepsValuesHidden: use.keepsValuesHidden)))",
				"\(indent)\(indent)}",
			]
		}

		private var enteringFunction: [String] {
			let nearestOfType = ReservedName.mockEnteringNearestOfTypeArgumentLabel
			let nearestLeftOut = ReservedName.mockEnteringNearestLeftOutArgumentLabel
			var lines = ["\(indent)func \(ReservedName.mockEnteringFunctionName)\(constraint)(_ slot: Int, _ handed: \(handedType)\(readsNearest ? ", \(nearestOfType): Bool = false" : "")\(use.findsNearestLeftOut ? ", \(nearestLeftOut): Bool = false" : "")) -> \(form.enteredTypeName)<Handed> {"]
				+ returnToPlaceOfSlot
			if readsNearest {
				lines += [
					"\(indent)\(indent)if \(nearestOfType), let \(boxLabel) = nearest(Handed.self) {",
					"\(indent)\(indent)\(indent)return \(entered(slot: "slot", isNearestOfType: "true", isLeftOut: "false"))",
					"\(indent)\(indent)}",
				]
				if use.findsNearestLeftOut {
					lines += [
						"\(indent)\(indent)if \(nearestLeftOut), !\(isLeftOut), let \(boxLabel) = nearest(Handed.self, \(isLeftOut): true) {",
						"\(indent)\(indent)\(indent)return \(entered(slot: "slot", isNearestOfType: "true", isLeftOut: "true"))",
						"\(indent)\(indent)}",
					]
				}
			}
			return lines + [
				"\(indent)\(indent)let \(boxLabel) = \(boxedHanded)",
				"\(indent)\(indent)return \(entered(slot: "slot", isNearestOfType: nearestOfType, isLeftOut: isLeftOut))",
				"\(indent)}",
			]
		}

		private var enteringFieldFirstFunction: [String] {
			let ownFieldLeftOut = ReservedName.mockEnteringOwnFieldLeftOutArgumentLabel
			let withoutOverrides = ReservedName.mockEnteringWithoutOverridesArgumentLabel
			let handsNoOverrides = use.leavesRepeatsOut && use.sharesWalkKeys
			let parameters = ["_ slot: Int", "_ handed: \(handedType)", "\(ownFieldLeftOut): Bool = false"]
				+ (use.sharesWalkKeys ? ["\(sharedWalkKey): Int? = nil"] : [])
				+ (handsNoOverrides ? ["\(withoutOverrides): \(handedType)? = nil"] : [])
				+ (use.tellsConstructionsApart ? ["\(builtAlike): Int? = nil"] : [])
			var lines = ["\(indent)func \(ReservedName.mockEnteringFieldFirstFunctionName)\(constraint)(\(parameters.joined(separator: ", "))) -> \(form.enteredTypeName)<Handed> {"]
				+ returnToPlaceOfSlot
			if use.sharesWalkKeys {
				lines.append("\(indent)\(indent)let repeats = \(repeatsFunctionName)(\(sharedWalkKey))")
			}
			let leftOut = [ownFieldLeftOut] + (use.sharesWalkKeys ? ["repeats"] : []) + (use.leavesOut ? ["self.\(isLeftOut)"] : [])
			let nearest = use.tellsConstructionsApart
				? "\(builtAlike) == nil ? nearest(Handed.self) : nearest(Handed.self, \(builtAlike): \(builtAlike))"
				: "nearest(Handed.self)"
			lines += [
				"\(indent)\(indent)let leftOut = \(leftOut.joined(separator: " || "))",
				"\(indent)\(indent)if leftOut, let \(boxLabel) = \(nearest) {",
				"\(indent)\(indent)\(indent)return \(entered(slot: "slot", isNearestOfType: "true", isLeftOut: "false", groups: groups))",
				"\(indent)\(indent)}",
			]
			let handed = "(repeats ? \(withoutOverrides)() : nil) ?? handed()"
			let newValue = switch (handsNoOverrides, isSendable) {
			case (false, _): boxedHanded
			case (true, true): handed
			case (true, false): "\(made)<Handed> { \(handed) }"
			}
			lines += [
				"\(indent)\(indent)let \(boxLabel) = \(newValue)",
				"\(indent)\(indent)return \(entered(slot: "slot", isNearestOfType: "!leftOut", isLeftOut: "leftOut", groups: groups))",
				"\(indent)}",
			]
			return lines + (use.sharesWalkKeys ? repeatsFunction : []) + (use.tellsConstructionsApart ? nearestFunction(tellsConstructionsApart: true) : [])
		}

		private var repeatsFunctionName: String {
			"isEntered"
		}

		/// The function that says whether a place whose slot shares the walk key it is handed is entered above.
		private var repeatsFunction: [String] {
			[
				"\(indent)func \(repeatsFunctionName)(_ \(sharedWalkKey): Int?) -> Bool {",
				"\(indent)\(indent)guard let \(sharedWalkKey) else { return false }",
				"\(indent)\(indent)var next = top",
				"\(indent)\(indent)while let place = next, place.\(sharedWalkKey) != \(sharedWalkKey) {",
				"\(indent)\(indent)\(indent)next = place.above",
				"\(indent)\(indent)}",
				"\(indent)\(indent)return next != nil",
				"\(indent)}",
			]
		}
	}
}
