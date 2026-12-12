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

/// The declarations a mock root's places carry a hole's scope builders with (`NodeRecords+MockCarriers.swift`).
extension MockEnteredSlot {
	/// The lines, unindented, a mock root whose places carry a hole's scope builders writes after the plain places
	/// (`mockEnteredPlacesDeclaration(form:entersNearest:passes:leavesOut:slotCount:)`) and before the value with none
	/// entered: a struct a place boxes its configuration and its carriers in; the struct a function of a type that carries
	/// them is handed, which reads its carriers and hands on the places as the plain struct does; and the functions that
	/// enter a place with carriers.
	///
	/// A place carries the scope builder of its type's level: what 2.4.5 binds in the function it declares for that place,
	/// which a lap of a cycle that closes on the place reads. Entering a place under a slot entered before returns that
	/// place with its own carriers, and makes none of the carriers handed; a new place makes the carriers handed the first
	/// time they are read. A slot is one label and declared type, built by one concrete type, so every place of a slot
	/// boxes one configuration type and one carriers type: the cast of a place found under its slot succeeds wherever it
	/// is reached, and its `nil` branch, which enters a new place as the plain function does, is never taken.
	///
	/// The text is one text on every run: no world whose places carry builders enters a place as the nearest of its type
	/// alone (`NodeRecords.carriedPayloads`).
	static func mockEnteredCarriersDeclaration() -> [String] {
		let indent = ScopeGenerator.standardIndent
		let place = ReservedName.mockEnteredPlaceTypeName
		let made = ReservedName.mockEnteredMadeTypeName
		let entered = ReservedName.mockEnteredTypeName
		let carried = ReservedName.mockEnteredCarriedTypeName
		let carrying = ReservedName.mockEnteredCarryingTypeName
		let configuration = ReservedName.mockEnteredConfigurationMemberName
		let carriers = ReservedName.mockEnteredCarriersMemberName
		let nearestOfType = ReservedName.mockEnteringNearestOfTypeArgumentLabel
		let entering = ReservedName.mockEnteringFunctionName
		return [
			"struct \(carried)<Configuration, Carriers> {",
			"\(indent)let made: \(made)<Configuration>",
			"\(indent)let \(carriers): \(made)<Carriers>",
			"}",
			"struct \(carrying)<Configuration, Carriers> {",
			"\(indent)let entered: \(entered)<Configuration>",
			"\(indent)let carried: \(made)<Carriers>",
			"\(indent)var \(configuration): Configuration { entered.\(configuration) }",
			"\(indent)var \(carriers): Carriers { carried.\(configuration) }",
			"\(indent)var top: \(place)? { entered.top }",
			"\(indent)func \(entering)<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, \(nearestOfType): Bool = false) -> \(entered)<Handed> {",
			"\(indent)\(indent)entered.\(entering)(slot, handed(), \(nearestOfType): \(nearestOfType))",
			"\(indent)}",
			"}",
			"enum \(ReservedName.mockCarryingNamespaceName) {",
			"\(indent)static func nearest<Handed, Carriers>(_: Handed.Type, _: Carriers.Type, above top: \(place)?) -> \(made)<Handed>? {",
			"\(indent)\(indent)let type = ObjectIdentifier(\(carried)<Handed, Carriers>.self)",
			"\(indent)\(indent)var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }",
			"\(indent)\(indent)if let candidate = place, candidate.configuredType != type {",
			"\(indent)\(indent)\(indent)place = candidate.nearestOfEachTypeAbove[type]",
			"\(indent)\(indent)}",
			"\(indent)\(indent)guard let place, let found = place.configured as? \(carried)<Handed, Carriers> else { return nil }",
			"\(indent)\(indent)return found.made",
			"\(indent)}",
			"\(indent)static func \(entering)<Handed, Carriers>(_ top: \(place)?, _ slot: Int, _ handed: @autoclosure @escaping () -> Handed, \(carriers): @autoclosure @escaping () -> Carriers, \(nearestOfType): Bool = false) -> \(carrying)<Handed, Carriers> {",
			"\(indent)\(indent)if var place = top, place.has(slot) {",
			"\(indent)\(indent)\(indent)while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {",
			"\(indent)\(indent)\(indent)\(indent)place = next",
			"\(indent)\(indent)\(indent)}",
			"\(indent)\(indent)\(indent)if let found = place.configured as? \(carried)<Handed, Carriers> {",
			"\(indent)\(indent)\(indent)\(indent)return .init(entered: .init(made: found.made, top: place), carried: found.\(carriers))",
			"\(indent)\(indent)\(indent)}",
			"\(indent)\(indent)}",
			"\(indent)\(indent)let carried = \(made)(\(carriers))",
			"\(indent)\(indent)if \(nearestOfType), let nearest = nearest(Handed.self, Carriers.self, above: top) {",
			"\(indent)\(indent)\(indent)return .init(entered: .init(made: nearest, top: \(place)(slot: slot, isNearestOfType: true, configured: \(carried)(made: nearest, \(carriers): carried), above: top)), carried: carried)",
			"\(indent)\(indent)}",
			"\(indent)\(indent)let made = \(made)(handed)",
			"\(indent)\(indent)return .init(entered: .init(made: made, top: \(place)(slot: slot, isNearestOfType: \(nearestOfType), configured: \(carried)(made: made, \(carriers): carried), above: top)), carried: carried)",
			"\(indent)}",
			"}",
		]
	}
}
