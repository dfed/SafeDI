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

/// The tier omission errors written from facts (item 6 of the 2.4.7 deletion plan): at each call of a seam's tier, or of
/// another module's public mock's tier, each parameter the tier omits that the call's leaf would be handed a binding for
/// built inline, found from a root's world instead of a walk of its tree. A finding is the walk's own type, so the
/// existing message code prints it (`DependencyTreeGeneratorError.seamTierOmitsProvidedValue`,
/// `.publicMockTierOmitsProvidedValue`), and the text and order of the diagnostics cannot drift.
///
/// Production: `seamTierOmissions(of:seamSignature:world:isReadableFile:isOwnFile:)`, which replaced the walk of each tree.
/// The mock twin, a writer for `ScopeGenerator.publicMockTierOmissions(ofTreeRootedAt:)`, lands here beside its walk with
/// an oracle on the printed diagnostics (`TierOmissionsOracleObservation`).
enum TierOmissionsFromFacts {
	/// Every value the production tree of `instantiable` holds for a parameter a seam tier it calls omits, or no tier takes,
	/// that the call's leaf would be handed a binding for rather than `nil`, each once, with the receives that make its
	/// provider a parameter of the seam, read from `world`, the root's world built with `forMockGeneration: false`.
	/// - Parameters:
	///   - instantiable: The root's type.
	///   - seamSignature: The signature of the seam whose own tree this is, whose parameters its root declares first;
	///     `nil` for any other root.
	///   - world: The root's world.
	///   - isReadableFile: Whether the run can read a file a declaration records.
	///   - isOwnFile: Whether a file a declaration records is one of the module's own files.
	static func seamTierOmissions(
		of instantiable: Instantiable,
		seamSignature: SeamSignature?,
		world: TypeFactsGraph,
		isReadableFile: (String) -> Bool,
		isOwnFile: (String) -> Bool,
	) -> [ScopeGenerator.SeamTierOmission] {
		SeamTierOmissionsFromPlaces.omissions(ofTreeIn: world, root: instantiable, parameters: seamSignature?.parameters ?? [], isReadableFile: isReadableFile, isOwnFile: isOwnFile).map { omission in
			// A provider no type declares is a parameter of the seam, which the seam's signature names the receives of.
			guard omission.providerDeclaringType == nil else { return omission }
			var omission = omission
			omission.providerReceivers = seamSignature?.parameters.first { $0.property == omission.providerProperty }?.receivers ?? []
			return omission
		}
	}
}

/// What a test learns of the tier omission writers: for each root the walk judges where a test observes, the
/// diagnostics the walk's findings print and those facts' findings print, or why facts declined. Nothing is emitted in a
/// run no test observes.
public enum TierOmissionsOracleObservation {
	/// Handed each report, where set. Only a test sets it.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (Report) -> Void>?

	public struct Report: Sendable, Equatable {
		public enum Kind: String, Sendable {
			case seamTier
			case publicMockTier
		}

		/// The root's type.
		public let root: String
		public let kind: Kind
		/// The walk's findings, printed by the error's message code, one line each.
		public let walk: [String]
		/// Facts' findings printed the same way, or `nil` where facts declined.
		public let facts: [String]?
		/// Why facts declined, or `nil` where they judged.
		public let declined: String?
	}
}
