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

/// The configurations of a module's mocks that tell whether a test set them: those that a mock asks
/// (`MockOverridesBeforePassedValues`), and those that such a one holds.
///
/// A configuration reads that from its fields. A field with a default other than `nil` can’t tell: Swift makes the same call
/// of `.init()` and of `.init(count: 5)` where 5 is the default. Such a configuration has a value that stands for being left
/// out (`ReservedName.mockConfigurationLeftOutName`), which whatever holds the configuration defaults to, so one that a test
/// writes counts as set, even an empty one.
///
/// Made once per module. The work grows with the fields of the configurations.
struct MockConfigurationsTellingWhetherSet: Sendable {
	init(asked: Set<TypeDescription>, askedByPublicMocks: Set<TypeDescription>, recordsByRoot: [[MockLowering.ConfigurationRecord]], sendableConfigurationTypeNames: Set<String>) {
		guard !asked.isEmpty || !askedByPublicMocks.isEmpty else { return }
		var fields = [Kind: [String: Fields]]()
		for record in recordsByRoot.joined() {
			let typeName = record.concreteType.asSource
			let kind: Kind = record.publicConstruction == nil ? .internal : .public
			let requiresSendable = sendableConfigurationTypeNames.contains(typeName)
			var found = fields[kind, default: [:]][typeName] ?? Fields()
			if let construction = record.publicConstruction {
				GenerationWork.record(construction.childMembers.count, by: .recordingConfigurationsOfMockTypes)
				for member in construction.childMembers {
					switch member.source {
					case .built(isConfigured: true, _, _, _):
						found.configuredTypeNames.append(member.concreteType.asSource)
					case .built(isConfigured: false, _, _, _):
						continue
					case let .calledMockOverrides(_, defaultValue, _):
						found.canTell = found.canTell && defaultValue == "nil"
					}
				}
				found.canTell = found.canTell && !construction.defaultFields.contains { requiresSendable || $0.hasPublicProvider }
			} else {
				GenerationWork.record(record.childFieldSources.count, by: .recordingConfigurationsOfMockTypes)
				for source in record.childFieldSources {
					if let configuredTypeName = source.configuredTypeName {
						found.configuredTypeNames.append(configuredTypeName)
					} else {
						found.canTell = found.canTell && source.childField.defaultValue == "nil"
					}
				}
				found.canTell = found.canTell && !record.defaultFields.contains { !$0.isNilWhereUnset(requiresSendable: requiresSendable) }
			}
			fields[kind, default: [:]][typeName] = found
		}
		(typeNames, typeNamesLeftOutApart) = Self.typeNames(askedOf: asked, among: fields[.internal, default: [:]])
		(publicTypeNames, publicTypeNamesLeftOutApart) = Self.typeNames(askedOf: askedByPublicMocks, among: fields[.public, default: [:]])
	}

	/// The names of the types whose internal configuration tells whether a test set it.
	private(set) var typeNames = Set<String>()
	/// Those of them that have a value of their own for being left out.
	private(set) var typeNamesLeftOutApart = Set<String>()
	/// The same two for the configurations of the module’s public mocks.
	private(set) var publicTypeNames = Set<String>()
	private(set) var publicTypeNamesLeftOutApart = Set<String>()

	/// The default of a member that holds the configuration of the type named `typeName`.
	func defaultValue(ofConfigurationOf typeName: String) -> String {
		typeNamesLeftOutApart.contains(typeName) ? Self.leftOut : ".init()"
	}

	/// The same for the member of a public mock’s overrides or configuration.
	func publicDefaultValue(ofConfigurationOf typeName: String) -> String {
		publicTypeNamesLeftOutApart.contains(typeName) ? Self.leftOut : ".init()"
	}

	// MARK: Private

	private enum Kind {
		case `internal`
		case `public`
	}

	/// What the constructions of one type say of the fields of its configuration.
	private struct Fields {
		/// Whether every field that is no configuration is `nil` where no test set it.
		var canTell = true
		var configuredTypeNames = [String]()
	}

	private static let leftOut = ".\(ReservedName.mockConfigurationLeftOutName)"

	private static func typeNames(askedOf types: Set<TypeDescription>, among fields: [String: Fields]) -> (all: Set<String>, leftOutApart: Set<String>) {
		var typeNames = Set(types.map(\.asSource))
		var typeNamesToAsk = Array(typeNames)
		while let typeName = typeNamesToAsk.popLast() {
			let configuredTypeNames = fields[typeName]?.configuredTypeNames ?? []
			GenerationWork.record(configuredTypeNames.count, by: .recordingConfigurationsOfMockTypes)
			typeNamesToAsk.append(contentsOf: configuredTypeNames.filter { typeNames.insert($0).inserted })
		}
		return (all: typeNames, leftOutApart: typeNames.filter { fields[$0]?.canTell == false })
	}
}
