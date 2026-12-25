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

/// What the files of a run's modules say of the labels out of a place's reach, against what the run of each module found. For
/// the tests' harness, which checks it for every library any test over several modules writes.
public struct LevelsRecordChecks: Sendable {
	public init() {}

	private var libraries = LibrariesBeneath()

	/// The labels that `computed`, the signature the run of the module named `moduleName` made, says are out of the reach of
	/// one of the library's places, and that the place read from `read`, the signature in that module's file, doesn't name, by
	/// the case of the place and in its order: a fill that reads such a label would lose its error. A label the file names and
	/// the run doesn't is none of them, as it costs a second run and no error. `nil` where a file beneath was not added.
	///
	/// Adds what `read` says. The files of the modules beneath are added before it.
	public mutating func labelsMissing(in read: SeamSignature, computedAs computed: SeamSignature, byRunOfModuleNamed moduleName: String) -> [(place: String, labels: [String])]? {
		let record = read.levelsRecord
		guard (record.librariesCalled + record.librariesBeneath).allSatisfy(libraries.holds) else { return nil }
		return GenerationWork.unobserved {
			libraries.add(record, of: LevelsRecord.Library(moduleName: moduleName, type: read.seamType))
			let labelsRead = Self.labelsOutOfReach(ofPlacesOf: read.reading(librariesBeneath: libraries))
			return Self.labelsOutOfReach(ofPlacesOf: computed).map { place, labels in
				(place, labels.subtracting(labelsRead[place, default: []]).sorted())
			}.filter { !$0.labels.isEmpty }.sorted { $0.place < $1.place }
		}
	}

	/// The labels that a fill of each place of `signature` cannot read from the place on some way to it, by the case of the
	/// place.
	private static func labelsOutOfReach(ofPlacesOf signature: SeamSignature) -> [String: Set<String>] {
		var labelsByPlace = [String: Set<String>]()
		for hole in signature.holes {
			for way in hole.ways {
				let fieldByLabel = Dictionary(way.fields.map { ($0.property.label, $0.property) }, uniquingKeysWith: { first, _ in first })
				let uncarried = way.uncarriedDeclarations.map(\.property).filter { fieldByLabel[$0.label] != $0 }
				var replaced = way.cycleReentryDeclarations.map(\.property)
				replaced += way.reenteringCallDeclarations.map(\.property)
				replaced += way.reenteringPlaceFields.map(\.carried.field.property)
				labelsByPlace[hole.fillCaseKey, default: []].formUnion((uncarried + replaced).map(\.label))
			}
		}
		return labelsByPlace
	}
}
