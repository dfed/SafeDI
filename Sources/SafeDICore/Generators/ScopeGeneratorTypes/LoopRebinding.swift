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

/// How a member of a loop of builders is wrapped again inside the functions of the members whose trees receive it: its
/// declaration, and, where the declaration hands the member's own builder function, the cycle-closing place the type key
/// reads of it. A rebinding is a closer on the function a statement of the loop's body declares, rather than one an
/// enclosing scope declares (`TypeKeyLayout.read(_:)` resolves it as Swift does).
struct LoopRebinding: Hashable {
	/// The rebinding, unindented.
	let declaration: String
	/// What the type key reads of the rebinding, or `nil` where it hands a `__safeDI_<label>_received` function, which the
	/// type key does not lay out.
	let closer: Closer?

	struct Closer: Hashable {
		let property: Property
		let isErased: Bool
		let isExtension: Bool
		let functionName: String
		let forwardedProperties: [Property]
		/// The rename of the member `property` the rebinding declares, or `nil` where it declares the member itself.
		var rebindsRenameAs: Property?

		/// This closer, declaring `rename` of its member.
		func rebinding(renameAs rename: Property) -> Closer {
			var closer = self
			closer.rebindsRenameAs = rename
			return closer
		}
	}

	/// The place the type key reads, where it lays the rebinding out.
	var record: PlaceRecord? {
		closer.map { closer in
			.closer(ClosingPlaceRecord(
				property: closer.property,
				isErased: closer.isErased,
				isExtension: closer.isExtension,
				closedOnFunctionName: closer.functionName,
				forwardedProperties: closer.forwardedProperties,
				cycleArguments: [],
				rebindsLoopMember: true,
				rebindsRenameAs: closer.rebindsRenameAs,
			))
		}
	}
}
