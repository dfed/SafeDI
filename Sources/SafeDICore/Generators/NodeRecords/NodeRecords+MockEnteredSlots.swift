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
///
/// A mock's function on a cycle cannot tell from its text whether a call of it enters a new place or returns to one a
/// function above it entered: the builders that close the cycle are called when the mock runs, as often as the test
/// calls them. So each call of a function that a path can close on looks its slot up among the places entered above the
/// call (`ReservedName.mockEnteringFunctionName`, which `mock()` declares once: `MockEnteredSlot`'s declaration): a
/// place found there is the one entered before, whose configuration the function reads, as the mock's walk reads the
/// override of the nearest place on the path that builds the same property;
/// otherwise the call enters a new place with the configuration it hands. The function is handed that configuration
/// and the places entered, its own included, in one argument (`ReservedName.mockEnteredPlacesParameterName`), so it
/// begins with no statement of its own and is as long as a function on no cycle. No record of the form is a closer's
/// alone: a call that closes a cycle and a call that enters it hand the same argument,
/// and the node's record is the mock construction record with it.
///
/// A configuration has no field for a child along an edge the module's configurations leave out, which keeps a
/// configuration from holding itself (`DependencyTreeGenerator.computeCycleEdges(in:)`), so a call along such an edge
/// hands an empty configuration: the function called finds its place among those entered, or builds as a mock with no
/// override does, which is what the walk builds beneath such an edge.
enum MockEnteredSlot {}

/// Which of the functions a mock root declares for the places its cycles enter its calls use, beside the one that looks
/// a slot up.
struct MockEnteredPlacesUse: Hashable, Sendable {
	/// Whether some call enters the nearest place of its function's type alone.
	let entersNearest: Bool
	/// Whether some call only hands the places on.
	let passes: Bool
	/// Whether some call enters a place left out, or from one entered so.
	let leavesOut: Bool
	/// Whether a call that reads its caller’s configuration can find that the nearest place of its type was left out
	/// (`MockTypePlaces.mayFindNearestLeftOut(in:)`). Where the places are `Sendable`, the call then enters its place left
	/// out too. Where they are plain, it takes its caller’s member. Both are what 2.4.6 does, which writes a loop that a
	/// `@Sendable` function is part of place by place, and any other as one function per property. Where 2.4.6’s answer for a
	/// loop with a `@Sendable` function hangs on the order of the properties, this one doesn’t.
	var findsNearestLeftOut = false
	/// Whether some call hands a configuration without overrides beside its own field (`MockTypePlaces.leavesRepeatsOut`).
	var leavesRepeatsOut = false
	/// Whether the calls read their own field before the nearest of their type.
	let readsFieldBeforeNearest: Bool
	/// Whether other mocks of the module enter a slot without reading its own field first, where `readsFieldBeforeNearest`:
	/// the module then declares the function of either kind.
	var alsoEntersNearestFirst = false
	/// Whether some call hands the number of a walk key its slot shares.
	let sharesWalkKeys: Bool
	/// Whether some call names the way it builds its type (`MockTypePlaces.constructionBySlot`).
	var tellsConstructionsApart = false
	/// Whether some type hides a value that a test sets from what it builds in a loop (`TypeBodies.valuesKeptByLoops(_:)`).
	var hidesValues = false
	/// Whether some such value stays hidden at a place entered before (`TypeBody.Call.valuesHiddenForGood`).
	var keepsValuesHidden = false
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
			findsNearestLeftOut: form != .plain && uses.contains(where: \.findsNearestLeftOut),
			leavesRepeatsOut: uses.contains(where: \.leavesRepeatsOut),
			readsFieldBeforeNearest: uses.contains(where: \.readsFieldBeforeNearest),
			alsoEntersNearestFirst: uses.contains(where: \.readsFieldBeforeNearest) && uses.contains { !$0.readsFieldBeforeNearest && $0.slotCount > 0 },
			sharesWalkKeys: uses.contains(where: \.sharesWalkKeys),
			tellsConstructionsApart: uses.contains(where: \.tellsConstructionsApart),
			hidesValues: uses.contains(where: \.hidesValues),
			keepsValuesHidden: uses.contains(where: \.keepsValuesHidden),
			slotCount: most,
			readsNearestOfType: uses.contains(where: \.readsNearestOfType),
			mostPlacesOnPath: places.count == uses.count ? places.max() : nil,
			forms: [form],
		)
	}
}
