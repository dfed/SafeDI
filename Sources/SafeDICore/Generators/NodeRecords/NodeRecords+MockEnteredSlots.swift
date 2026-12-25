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

/// A member of a mock root's entered places: a property of the mock's tree a path can close on, which a step to it
/// returns to the place entered there (the slot form of a mock's cycle).
struct MockEnteredSlot: Hashable, Sendable {
	/// The member of the entered places: the property's label, or a reserved name where an earlier slot already has
	/// that label.
	let name: String
	/// The `T` of `T.SafeDIMockConfiguration`: the concrete type the property builds.
	let configurationType: TypeDescription
	/// The member that holds the nearest place of `configurationType`, set where that type is reached under several
	/// slots: one name per type.
	let nearestOfTypeSlotName: String?
}

/// Which of the functions a mock root declares for the places its cycles enter its calls use, beside the one that looks
/// a slot up.
struct MockEnteredPlacesUse: Hashable, Sendable {
	/// Whether some call enters the nearest place of its function's type alone.
	let entersNearest: Bool
	/// Whether some call only hands the places on.
	let passes: Bool
	/// Whether some call enters a place left out, or from one entered so.
	let leavesOut: Bool
	/// Whether some call hands a configuration without overrides beside its own field (`MockTypePlaces.leavesRepeatsOut`).
	var leavesRepeatsOut = false
	/// Whether the calls read their own field before the nearest of their type (`MockEnteredSlots.readsFieldBeforeNearest`).
	let readsFieldBeforeNearest: Bool
	/// Whether other mocks of the module enter a slot without reading its own field first, where `readsFieldBeforeNearest`:
	/// the module then declares the function of either kind.
	var alsoEntersNearestFirst = false
	/// Whether some call hands the number of a walk key its slot shares (`MockEnteredSlots.sharedWalkKeyBySlot`).
	let sharesWalkKeys: Bool
	/// Whether some call names the way it builds its type (`MockTypePlaces.constructionBySlot`).
	var tellsConstructionsApart = false
	/// How many slots the calls enter, and walk keys these share, numbered after them: a call names each by its position.
	let slotCount: Int
	/// Whether some call of a slot enters a new place with the nearest configuration of its type.
	var readsNearestOfType = true
	/// The most places one path can hold: one for each slot, since a call of a slot entered above returns to its place, and
	/// one for each type entered under no slot, since its function is on no cycle. Nil where the mock was not counted.
	var mostPlacesOnPath: Int?
	/// The forms the module declares the functions in.
	var forms: Set<MockEnteredPlacesDeclarationForm> = [.plain]

	/// Whether the paths hold so few places that a lookup may walk past each of them
	/// (`MockEnteredSlot.mockEnteredShortPlacesDeclaration(form:use:)`).
	var takesShortForm: Bool {
		mostPlacesOnPath.map { $0 <= Self.mostPlacesOfShortForm } ?? false
	}

	/// The most places a lookup of the short form may pass.
	static let mostPlacesOfShortForm = 16
}

extension MockEnteredPlacesUse {
	/// What the calls of every use ask, for the types a module declares once for them; nil where there is none.
	init?(joining uses: [Self], form: MockEnteredPlacesDeclarationForm) {
		let uses = uses.filter { $0.forms.contains(form) }
		guard let most = uses.map(\.slotCount).max() else { return nil }
		let places = uses.compactMap(\.mostPlacesOnPath)
		self.init(
			entersNearest: uses.contains(where: \.entersNearest),
			passes: uses.contains(where: \.passes),
			leavesOut: uses.contains(where: \.leavesOut),
			leavesRepeatsOut: uses.contains(where: \.leavesRepeatsOut),
			readsFieldBeforeNearest: uses.contains(where: \.readsFieldBeforeNearest),
			alsoEntersNearestFirst: uses.contains(where: \.readsFieldBeforeNearest) && uses.contains { !$0.readsFieldBeforeNearest && $0.slotCount > 0 },
			sharesWalkKeys: uses.contains(where: \.sharesWalkKeys),
			tellsConstructionsApart: uses.contains(where: \.tellsConstructionsApart),
			slotCount: most,
			readsNearestOfType: uses.contains(where: \.readsNearestOfType),
			mostPlacesOnPath: places.count == uses.count ? places.max() : nil,
			forms: [form],
		)
	}
}

