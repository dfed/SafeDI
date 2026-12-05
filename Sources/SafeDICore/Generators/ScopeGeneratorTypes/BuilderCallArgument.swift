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

/// What a seam call passes one builder: the label it takes it under and the expression passed.
struct BuilderCallArgument: Sendable {
	init(label: String, value: String, enclosingFill: EnclosingFill? = nil, isSendable: Bool = false, builderStruct: PublicMockBuilderStruct? = nil, overrideHanding: OverrideHanding = .none, passesPlacesUp: Bool = false, passedUpStruct: PassedUpStruct? = nil, builtCall: BuiltCall? = nil, levelFunctionNames: [String] = []) {
		self.label = label
		self.value = value
		self.levelFunctionNames = levelFunctionNames
		self.passesPlacesUp = passesPlacesUp
		self.passedUpStruct = passedUpStruct
		self.builtCall = builtCall
		self.enclosingFill = enclosingFill
		self.isSendable = isSendable
		self.builderStruct = builderStruct
		self.overrideHanding = overrideHanding
	}

	/// What a call of another module's public mock can hand an override closure that builds the called mock for one of
	/// its builders, which the closure passes on to the called `mock()`: a builder a person writes.
	enum OverrideHanding: Sendable {
		/// Nothing a person writes: the call is made in a public mock's body, which holds only the builder struct its
		/// caller built, and passes the builder up whole.
		case none
		/// The builder the calling internal mock takes, `value`, which it passes up whole.
		case callersBuilder
		/// A function over the call's fill, where the root level function's every member fills the one place the builder
		/// reaches: a call that passes a place up, or fills some places and passes others up, offers none
		/// (`publicMockOverrideBuilders`).
		case fills
	}

	/// What a call passes a public mock's builder: the call of the root level function of the dispatcher of
	/// `rootDispatcherKey` (`PublicMockLevelFunctions`), or, where the call fills no place of the builder, `upValue` itself.
	struct PublicMockBuilderStruct: Sendable {
		/// The key of the dispatcher whose level function the call passes, or `nil` where the call fills no place of the
		/// builder.
		let rootDispatcherKey: String?
		/// The struct the caller passes up, of the called mock's root level: the member of the caller's own struct, or the
		/// struct of the builder the caller takes.
		let upValue: String
		/// On a route to a place inside a fill of the call, the name the caller's tree binds the struct its own member for the
		/// call's case returns under, by the name a fill takes the struct of its level under.
		let carriedStructs: [String: String]
	}

	/// The enclosing fill or dispatcher a call passes by name, whatever expression passes it: its key and its name.
	struct EnclosingFill: Sendable {
		let key: String
		let name: String
	}

	let label: String
	let value: String
	/// The enclosing fill or dispatcher passed by name, or `nil` when the call declares it or passes a builder up.
	let enclosingFill: EnclosingFill?
	/// Whether the seam takes the builder `@Sendable`.
	let isSendable: Bool
	/// For a builder of a public mock that takes a builder struct, what the call passes in place of `value`.
	let builderStruct: PublicMockBuilderStruct?
	/// For a builder of another module's public mock, what an override closure of the call can be handed for it.
	let overrideHanding: OverrideHanding
	/// Whether the call hands on what its own member of the struct of the seam or public mock whose tree makes the call
	/// returns, passing the builder's places up.
	let passesPlacesUp: Bool
	/// Where a seam's call passes the builder's places up, the struct `value` calls a member of, which the type key records
	/// as the call's read, where a binding of the caller's tree types it; `nil` for every other argument.
	let passedUpStruct: PassedUpStruct?
	/// The functions `value` declares inside the closure it calls, in the order it declares them: the levels of a builder
	/// built from one that returns `nil`, for places only if available that nothing fulfills (`LevelsWithoutScope`).
	let levelFunctionNames: [String]

	/// Whether `value` is the levels of a builder built from one that returns `nil` (`levelFunctionNames`), which a record
	/// spells as the tree does (`LevelsWithoutScope.passingNil`).
	var passesNilLevels: Bool {
		!levelFunctionNames.isEmpty
	}

	/// The builder or level struct a seam's call passing places up calls its member on, by the name the caller's tree binds
	/// it under and its type there, and the member read: of the call's own case.
	struct PassedUpStruct: Sendable {
		let name: String
		let type: TypeDescription
		let caseName: String
		let member: PassedOnMember
	}

	/// Where a seam's call fills the builder's places and declares the dispatchers that fill them, the call of the root
	/// level's dispatcher `value` writes; `nil` for every other argument, and for a call that re-enters an enclosing call's.
	let builtCall: BuiltCall?

	/// The call of the dispatcher of a builder's root level a seam's call passes the builder, handed the struct the case of
	/// the caller's own enum for the call returns, for each struct of a level its fills take.
	struct BuiltCall: Sendable {
		let dispatcherKey: String
		let dispatcherName: String
		let carriedStructs: [CarriedStruct]

		/// A struct the dispatcher is handed: under the label its fills take it by, of its type, bound as `name`.
		struct CarriedStruct: Sendable {
			let upName: String
			let type: TypeDescription
			let name: String
		}

		/// The call, as the argument's value.
		var spelled: String {
			"\(dispatcherName)(\(carriedStructs.map { "\($0.upName.spelledAsArgumentLabel): \($0.name)" }.joined(separator: ", ")))"
		}
	}
}
