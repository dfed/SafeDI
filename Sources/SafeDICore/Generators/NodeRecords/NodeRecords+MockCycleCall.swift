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

/// What one call of a function of a mock root's world passes, from the scope it is made in: the one answer every call of
/// such a function reads, a call of a built place, a call that closes a cycle, a rebinding of a loop member, a
/// `_received` function and a fill of another module's public mock alike, so two calls of one function differ only by
/// the scope each is made in.
extension NodeRecords {
	/// The scope a call of a mock's function is made in, which decides what the call hands the function before its cycle
	/// parameters.
	enum MockCallScope: Sendable {
		/// The body of `parent`'s place, the mock root's own body where `parent` is the root: the call hands the callee its
		/// field of the configuration that body reads, with the places that body holds entered
		/// (`mockArgumentsHanded(to:labeled:by:in:slots:)`), where the callee's function takes them (`slots`).
		case body(of: DeclarationID, slots: MockEnteredSlots)
		/// The function of `reboundIn`, which makes the callee, a member of its loop of builders, again, handing it its
		/// level's overrides `level` (`mockLoopLevelArgument(of:variant:in:loopsOfBuilders:levels:)`) as `levels` say, with the places the
		/// mock's cycles entered where `slots` say the callee's function takes them.
		case loopRebinding(reboundIn: DeclarationID, level: PassedArgument, levels: MockLoopLevels, slots: MockEnteredSlots?)
		/// The callee's own function, which makes only itself again: the call hands what the function was handed, under
		/// the names it takes it by.
		case ownFunction(handed: [PassedArgument])
	}

	/// What a call of a mock's function passes (`mockCallArguments(to:labeled:from:bodyValues:in:)`).
	struct MockCallArguments: Sendable, Equatable {
		/// The arguments before the cycle parameters: the callee's overrides, with the places the mock's cycles entered
		/// where its function takes them, the fields it hands `@Sendable` autoclosures, and its level's overrides where
		/// its function takes them.
		var passed: [PassedArgument]
		/// What the call passes the function's cycle parameters: the body values the scope binds.
		var bodyValues: [PlaceRead]
	}

	/// What a call of `callee`'s function, which builds the property labeled `label`, made in `scope`, passes it: its overrides and the places entered
	/// (`MockCallArguments.passed`), and `bodyValues`, what the scope binds of each label the function takes as a cycle
	/// parameter (`cycleArguments(of:lazilyInstantiatedInstanceProperties:)`, or the walk's answer at the call, which
	/// passes `nil` where nothing above answers a read only if available).
	static func mockCallArguments(
		to callee: DeclarationID,
		labeled label: String,
		from scope: MockCallScope,
		bodyValues: [PlaceRead],
		in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts,
	) -> MockCallArguments {
		let passed: [PassedArgument] = switch scope {
		case let .body(parent, slots):
			mockArgumentsHanded(to: callee, labeled: label, by: parent, in: world, slots: slots)
		case let .loopRebinding(reboundIn, level, levels, slots):
			mockLoopRebindingArguments(of: callee, level: level, reboundIn: reboundIn, in: world, levels: levels, slots: slots)
		case let .ownFunction(handed):
			handed.map { argument in
				PassedArgument(parameterName: argument.parameterName, type: argument.type, value: .passedArgument(argument.parameterName), staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
			}
		}
		return MockCallArguments(passed: passed, bodyValues: bodyValues)
	}
}
