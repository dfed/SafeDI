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
/// Each writer lands beside its walk with an oracle on the printed diagnostics (`TierOmissionsOracleObservation`); the walk
/// and every guard the writer retires go in the same head. Production: `seamTierOmissions(of:seamSignature:world:isReadableFile:isOwnFile:)`
/// (tier omissions lane). Mocks: `publicMockTierOmissions(world:)`, the writer for
/// `ScopeGenerator.publicMockTierOmissions(ofTreeRootedAt:)` (cycles).
enum TierOmissionsFromFacts {
	/// Why facts do not judge a root yet, where the walk still does. Every case is a reason a later head removes; no case
	/// stays once its writer lands.
	enum Unread: String, Sendable, Hashable, CaseIterable {
		/// A level that lists a parameter of a builder function a lazy cycle closes on is reached along several routes,
		/// and the function takes different parameters at different places (`SeamTierOmissionsFromPlaces.Fallback`).
		case cycleParameterReachedAlongSeveralRoutes
		/// The provider is a parameter of a builder function a lazy cycle closes on, judged at each call of the function.
		case providerIsCycleParameter
		/// A call of another module's public mock that omits a parameter may be made inside a fill, whose fields the place
		/// graph's levels do not hold (`PublicMockTierOmissionsFromPlaces.Fallback.callInsideFill`).
		case callInsideFill
	}

	/// What facts find of one root.
	enum Outcome<Finding: Sendable>: Sendable {
		/// Every finding, each once, in the order the walk reports them.
		case judged([Finding])
		/// Facts do not judge the root yet: the walk does.
		case declined(Unread)

		/// The findings, where facts judged the root.
		var judged: [Finding]? {
			guard case let .judged(findings) = self else { return nil }
			return findings
		}

		/// Why facts declined, where they did.
		var declined: Unread? {
			guard case let .declined(unread) = self else { return nil }
			return unread
		}
	}

	/// Every value the production tree of `instantiable` holds for a parameter a seam tier it calls omits, as
	/// `ScopeGenerator.seamTierOmissions(ofTreeRootedAt:isOwnFile:)` finds it, each with the receives that make its
	/// provider a parameter of the seam (`ScopeGenerator.withProviderReceivers(_:)`), read from `world`, the root's world
	/// built with `forMockGeneration: false`.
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
	) -> Outcome<ScopeGenerator.SeamTierOmission> {
		switch SeamTierOmissionsFromPlaces.judgement(ofTreeIn: world, root: instantiable, parameters: seamSignature?.parameters ?? [], isReadableFile: isReadableFile, isOwnFile: isOwnFile) {
		case let .omissions(omissions):
			return .judged(omissions.map { omission in
				// A provider no type declares is a parameter of the seam, which the seam's signature names the receives of.
				guard omission.providerDeclaringType == nil else { return omission }
				var omission = omission
				omission.providerReceivers = seamSignature?.parameters.first { $0.property == omission.providerProperty }?.receivers ?? []
				return omission
			})
		case let .fallback(fallback):
			// The walk judges the tree instead, and the step counts it.
			GenerationWork.record(1, by: fallback.workStep)
			switch fallback {
			case .cycleParameterReachedAlongSeveralRoutes:
				return .declined(.cycleParameterReachedAlongSeveralRoutes)
			case .providerIsCycleParameter:
				return .declined(.providerIsCycleParameter)
			}
		}
	}

	/// Every value the mock tree `world` was built from holds for a parameter a tier of another module's public mock it
	/// calls omits, as `ScopeGenerator.publicMockTierOmissions(ofTreeRootedAt:)` finds it.
	/// - Parameter world: The mock root's world, built with `forMockGeneration: true`.
	static func publicMockTierOmissions(world: TypeFactsGraph) -> Outcome<ScopeGenerator.PublicMockTierOmission> {
		switch PublicMockTierOmissionsFromPlaces.judgement(ofTreeIn: world) {
		case let .omissions(omissions):
			return .judged(omissions)
		case let .fallback(fallback):
			// The walk judges the tree instead, and the step counts it.
			GenerationWork.record(1, by: fallback.workStep)
			switch fallback {
			case .callInsideFill:
				return .declined(.callInsideFill)
			case .cycleParameterReachedAlongSeveralRoutes:
				return .declined(.cycleParameterReachedAlongSeveralRoutes)
			case .providerIsCycleParameter:
				return .declined(.providerIsCycleParameter)
			}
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
		/// Why facts declined (`TierOmissionsFromFacts.Unread`), or `nil` where they judged.
		public let declined: String?
	}
}
