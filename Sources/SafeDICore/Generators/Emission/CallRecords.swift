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

/// What a place that calls another module's seam records beyond a built place (`BuiltPlaceRecord.callFields`): the
/// statement its builder function begins with, and what it hands each of the seam's builders after its arguments. The
/// engine writes both. Kept out of `PlaceRecord.swift`, whose words name no seam, hole or fill.
final class CallFields: Sendable {
	/// The statement the place's builder function begins with.
	let leadingStatement: CallGuard?
	/// What the call hands each builder the seam takes, after `BuiltPlaceRecord.arguments`, in the signature's builder
	/// order.
	let closureArguments: [ClosureArgumentEntry]
	/// The builders the call builds, which a `.built` closure argument names by index (`BuiltClosure`).
	let builtClosures: [BuiltClosure]

	init(leadingStatement: CallGuard?, closureArguments: [ClosureArgumentEntry], builtClosures: [BuiltClosure] = []) {
		self.leadingStatement = leadingStatement
		self.closureArguments = closureArguments
		self.builtClosures = builtClosures
	}
}

/// The line before a call of a seam's generated initializer: `_ = <calledType>.<guardTypeName>.self`, with the call's
/// comment, so that a call generated from another signature fails to compile there rather than pass `nil` where the
/// initializer expects a value (today `SeamCall.guardLine(for:)`).
struct CallGuard: Hashable, Sendable {
	/// The seam called.
	let calledType: TypeDescription
	/// The guard enum the seam's module declares for the signature the call was generated from
	/// (`SeamSignature.guardTypeName`): a name the call does not allocate.
	let guardTypeName: String
	/// What the line's comment says to do when the line does not compile.
	let comment: SeamCallComment

	/// The line.
	var spelled: String {
		"_ = \(calledType.asSource).\(guardTypeName).self\(comment.lineEnd(for: calledType))"
	}
}

/// One builder a call hands the seam it calls, under the builder's label in the tier called.
struct ClosureArgumentEntry: Hashable, Sendable {
	let label: String
	let value: ClosureArgument
}

/// What a call hands one of the seam's builders.
enum ClosureArgument: Hashable, Sendable {
	/// A builder or level struct the caller's tree binds, which the call passes up whole.
	case passedOn(PassedOnRead)
	/// A builder the call builds (a fill's records), by its index in the call's built closures.
	case built(BuiltClosureID)
	/// Nothing: a builder the tier takes optionally, which the call neither builds nor passes up.
	case `nil`
	/// The levels of the builder of the enum keyed so, built from a builder that returns `nil`, where the call fills none of
	/// the builder's places and each is built only if available (`ScopeGenerator.LevelsWithoutScope.passingNil(toLevelOf:scopeEnums:)`).
	case passingNil(SeamSignature.ScopeEnum.Key)
}

/// A built closure's index in its call's record.
typealias BuiltClosureID = Int32

/// A read of the struct a caller's tree binds for one of the builders of the seam it calls: the member of the struct for
/// the call's own case, which returns the struct the called seam is handed. Keyed by the called seam's builder, under the
/// label its widest tier takes it by, which every tier's call shares, and by the struct's type, never by the name the struct
/// is bound under, which is allocated last.
struct PassedOnRead: Hashable, Sendable {
	/// The seam called.
	let calledType: TypeDescription
	/// The label the called seam's widest tier takes the builder under (`SeamSignature.Builder.label`).
	let builderLabel: String
	/// The type of the struct the member is called on, as the caller's tree binds it: the caller's own builder, or a level
	/// a member on the route returned.
	let structType: TypeDescription
	/// The name of the call's own case, the struct's member read.
	let caseName: String
	/// How the member is read.
	let member: PassedOnMember
}

/// How a call reads the member of the caller's struct for its own case.
enum PassedOnMember: Hashable, Sendable {
	/// A carrier's `let` child: `<struct>.<case>`.
	case carrierChild
	/// A carrier's member, which takes no values: `<struct>.<case>()`.
	case carrierMember
	/// What the member of a case that hands down values returned, bound before the function that makes the call: `<binding>()`.
	case boundMember
	/// A member handed its case's values, which hold nothing for the call's own case: `<struct>.<case>(<values>())`.
	case member(valuesType: TypeDescription)
	/// The struct itself, which a call that fulfills a fill is handed: the struct of the fill's own level
	/// (`SeamSignature.CallRoute.handsFillLevelStruct`), `<struct>`.
	case wholeStruct

	/// The read, as a value of the construction whose argument reads `structRead`, the struct the member is called on; `nil`
	/// for the struct itself, which is the argument's own read.
	func value(reading structRead: PlaceRead, caseName: String) -> ValuePath? {
		switch self {
		case .carrierChild:
			.member(caseName, of: .read(structRead))
		case .carrierMember:
			.call(caseName, of: .read(structRead), arguments: [], argumentsWrapper: nil)
		case .boundMember:
			.spliced([.value(.read(structRead)), .text("()")])
		case let .member(valuesType):
			.call(caseName, of: .read(structRead), arguments: [], argumentsWrapper: valuesType)
		case .wholeStruct:
			nil
		}
	}

	/// The read, of the struct bound as `structName`.
	func spelled(on structName: String, caseName: String) -> String {
		switch self {
		case .carrierChild:
			"\(structName).\(caseName)"
		case .carrierMember:
			"\(structName).\(caseName)()"
		case .boundMember:
			"\(structName)()"
		case let .member(valuesType):
			"\(structName).\(caseName)(\(valuesType.asSource)())"
		case .wholeStruct:
			structName
		}
	}
}
