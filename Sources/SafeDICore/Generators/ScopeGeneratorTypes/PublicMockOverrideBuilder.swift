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

/// What an override closure of a call of another module's public mock is handed for one builder
/// (`publicMockOverrideBuilders`).
enum PublicMockOverrideBuilder: Sendable {
	/// The builder the calling internal mock takes, which it passes up whole.
	case callersBuilder(String)
	/// A function over the fill of `key`, `functionName`, which takes the values of `parameterLabels`. A fill that returns
	/// a wrapper's builder is handed as its call, which returns the builder, unless its place forwards nothing
	/// (`forwardsNothing`): the called `mock()` then takes a builder that takes nothing, so it is handed a closure that
	/// calls the wrapper's builder with `()`.
	case fill(key: String, functionName: String, parameterLabels: [String], returnsWrapperBuilder: Bool, forwardsNothing: Bool)

	/// The expression handed, given the expression the call passes the called mock's parameter of each label, and the
	/// builder `mock()` takes for the places of the fill, if any (`FillPlaceBindings.HoleBuilder`), which the closure calls
	/// in place of the fill where it is passed, so that it is never ignored.
	func expression(argumentByLabel: [String: String], holeBuilder: FillPlaceBindings.HoleBuilder?) -> String {
		switch self {
		case let .callersBuilder(value):
			return value
		case let .fill(_, functionName, parameterLabels, returnsWrapperBuilder, forwardsNothing):
			let arguments = parameterLabels.map { "\($0.spelledAsArgumentLabel): \(argumentByLabel[$0] ?? $0)" }.joined(separator: ", ")
			let call = "\(functionName)(\(arguments))"
			if !returnsWrapperBuilder {
				return holeBuilder?.overrideValue(fillsCall: call) ?? "{ \(call) }"
			} else if forwardsNothing {
				return holeBuilder?.overrideValue(fillsCall: "\(call)(())") ?? "{ \(call)(()) }"
			} else {
				return holeBuilder?.wrapperBuilderValue(fillsCall: call) ?? call
			}
		}
	}
}
