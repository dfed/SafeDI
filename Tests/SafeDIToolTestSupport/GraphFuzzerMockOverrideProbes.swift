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

// MARK: - The override oracle

/// A dependency a compared mock builds by value beside the mocked type, whose `SafeDIOverrides` field the base corpus's
/// override oracle may pass a sentinel: a root's own constant child, or a mirror's constant declaration – the mocked
/// type's own child or a dependency the mock promotes – built by a scope of the graph and not erased.
struct GraphFuzzerOverrideCandidate: Equatable {
	let label: String
	/// The concrete type whose scope builds the dependency.
	let builtTypeName: String
	/// The type of the dependency's property, without `any` or the types it is nested in.
	let propertyTypeName: String
	/// Whether the property is an `Instantiator` or `SendableInstantiator`, which only the every-depth override oracle
	/// sets: `propertyTypeName` is then the type the instantiator builds.
	var isBuiltByInstantiator = false
	/// The argument the oracle calls such an instantiator with: none for a type that forwards nothing, else the sample of
	/// the type's `ForwardedProperties` the value graph registers.
	var instantiateArgument = ""
}

/// The form of the `SafeDIOverrides` field the override oracle passes its sentinel through.
enum GraphFuzzerOverrideFieldKind: String, CaseIterable, Comparable {
	/// A builder closure, `((…) -> T)?`, for a type with neither a subtree nor a default-valued input of its own.
	case builder
	/// A `T.SafeDIMockConfiguration`, whose unlabeled builder takes the sentinel.
	case configuration

	static func < (lhs: GraphFuzzerOverrideFieldKind, rhs: GraphFuzzerOverrideFieldKind) -> Bool {
		lhs.rawValue < rhs.rawValue
	}
}

/// One override the oracle passes a compared mock: the mock's `SafeDIOverrides` field for `label`, given a builder that
/// builds the type as its own initializer (or `instantiate(…)`, or the hand-written mock the tool builds the property with
/// when that mock returns another of the type's types) does from the arguments the mock hands it, and records what it built (`GraphFuzzerOverrideSentinel`). The pair's feature expression is the mock so called, with that record;
/// its known-right expression is the production build the mock's pair compares with, with the instance production puts
/// in scope under `label`. So the two agree only when the sentinel takes exactly that instance's place: every receiver
/// of the label holds the sentinel, nothing else holds it, and every other value is what production builds, as it is
/// for the mock called without the override.
struct GraphFuzzerOverrideProbe: Equatable {
	let mockedTypeName: String
	let label: String
	let builtTypeName: String
	let fieldKind: GraphFuzzerOverrideFieldKind
	let pair: DifferentialValueProbePair
}

/// Every override the oracle passes a compared mock at once: each field of the mock's `SafeDIOverrides`, and of each
/// configuration nested in it at any depth, that the override oracle could pass a sentinel alone
/// (`GraphFuzzerOverrideProbe`), given a builder that builds the type as production does from the arguments the mock
/// hands it and records what it built under the field's path (`GraphFuzzerOverrideSentinel.recording(at:_:)`). The
/// pair's feature expression is the mock so called, with what the builder at each path built; its known-right
/// expression is the production build the mock's pair compares with, with the instance production holds at each path.
/// So the two agree only when every override is applied once, at its own place: a nested field read from another
/// parent's configuration, a field dropped where another is set, and a builder called a second time each differ.
struct GraphFuzzerEveryDepthOverrideProbe: Equatable {
	let mockedTypeName: String
	/// The path of each field the probe sets, as the labels from the mock's overrides down, joined by `.`, sorted.
	let paths: [String]
	/// The paths of `paths` at or beneath an instantiator the probe calls, sorted.
	var instantiatedPaths = [String]()
	/// The paths of `paths` at or beneath a type that is built again beneath itself, sorted: the fields a lazy cycle may
	/// build once per lap, which are judged by the instance the mock holds and not by how often their builder ran.
	var everyLapPaths = [String]()
	let pair: DifferentialValueProbePair

	/// The fields the probe sets inside a nested configuration.
	var nestedPaths: [String] {
		paths.filter { $0.contains(".") }
	}
}

/// The enum the value-oracle fixture declares beside its mirrors, which records the instance the override oracle's
/// builder built last, and each instance the every-depth override probe's builders built, with its field's path. It is not `@Instantiable`, so the tool reads nothing of it, and its name sorts after every type
/// name of the graph, as a mirror's does.
enum GraphFuzzerOverrideSentinel {
	static func typeName(typeNamePrefix: String) -> String {
		"\(typeNamePrefix)ZOverrideSentinel"
	}

	/// The enum's file, which names itself (`GraphFuzzerFixture.fileNameMarker`), as it declares no `@Instantiable`
	/// type. `recording(_:)` wraps a builder in a `@Sendable` closure, which a builder field of either kind of
	/// graph takes, and which converts to one that is not `@Sendable`; `recorded(_:)` records a value a closure the
	/// oracle writes builds; `nonisolated(unsafe)` lets either write the record, which only the probe executable's one
	/// thread reads. `recording(at:_:)` and `recorded(at:_:)` append to `records` instead, with the path of the field
	/// whose builder built the value, and `built(at:)` is what the builder of the field at a path built: `nil` when it was
	/// not called, the value when it was called once, and every value when it was called more often. The order of the
	/// calls is not compared, since production shows no order of construction to compare it with. `built(at:holding:)`
	/// is instead the instance the mock holds at the path when the builder built it, however often it was called: a lazy
	/// cycle closes on one builder function, which reads the path's override on every lap. `placement(at:holding:builtOnEveryLap:)`
	/// judges a field beneath an instantiator the probe called, inside the expression, as a word: `held` when the instance
	/// held at the path is the one its builder built, once unless the cycle builds it on every lap.
	static func source(typeNamePrefix: String) -> String {
		"""
		\(GraphFuzzerFixture.fileNameMarker)\(typeName(typeNamePrefix: typeNamePrefix)).swift
		enum \(typeName(typeNamePrefix: typeNamePrefix)) {
			nonisolated(unsafe) static var value: Any?
			nonisolated(unsafe) static var records = [(String, Any?)]()

			static func built(at path: String) -> Any? {
				let built = records.filter { $0.0 == path }.map { $0.1 }
				return built.count == 1 ? built[0] : built.isEmpty ? nil : built
			}

			static func isBuilt(_ held: Any?, at path: String) -> Bool {
				guard let held else { return false }
				let heldObject = held as AnyObject
				return records.contains { record in record.0 == path && record.1.map { ($0 as AnyObject) === heldObject } == true }
			}

			static func built(at path: String, holding held: Any?) -> Any? {
				isBuilt(held, at: path) ? held : built(at: path)
			}

			static func placement(at path: String, holding held: Any?, builtOnEveryLap: Bool) -> String {
				let count = records.count { $0.0 == path }
				return if count == 0 {
					"never built"
				} else if count > 1, !builtOnEveryLap {
					"built " + String(count) + " times"
				} else if isBuilt(held, at: path) {
					"held"
				} else {
					"another instance held"
				}
			}

			static func recording<each Argument, Value>(_ build: @escaping @Sendable (repeat each Argument) -> Value) -> @Sendable (repeat each Argument) -> Value {
				{ (argument: repeat each Argument) -> Value in
					recorded(build(repeat each argument))
				}
			}

			static func recorded<Value>(_ value: Value) -> Value {
				\(typeName(typeNamePrefix: typeNamePrefix)).value = value
				return value
			}

			static func recording<each Argument, Value>(at path: String, _ build: @escaping @Sendable (repeat each Argument) -> Value) -> @Sendable (repeat each Argument) -> Value {
				{ (argument: repeat each Argument) -> Value in
					recorded(at: path, build(repeat each argument))
				}
			}

			static func recorded<Value>(at path: String, _ value: Value) -> Value {
				\(typeName(typeNamePrefix: typeNamePrefix)).records.append((path, value))
				return value
			}
		}

		"""
	}
}

extension GraphFuzzerValueOraclePlan {
	/// The override oracle's probes: for each compared pair – each root's, then each mirrored mock's – one override, of
	/// the candidates whose field the generated mock in `generatedFiles` has, chosen by the seed and the pair's position,
	/// so that a seed judges one field per mock and the corpus judges each of a mock's fields over its seeds.
	func overrideProbes(generatedFiles: [String: String]) -> [GraphFuzzerOverrideProbe] {
		var probes = [GraphFuzzerOverrideProbe]()
		var ordinal: UInt64 = 0
		for rootTypeName in rootTypeNames {
			if let probe = overrideProbe(
				mockedTypeName: rootTypeName,
				candidates: overrideCandidatesByTypeName[rootTypeName] ?? [],
				mockFile: generatedFiles[rootTypeName + "+SafeDIMock.swift"],
				ordinal: ordinal,
				mockArguments: [],
				knownRightConstruction: "\(rootTypeName)()",
				knownRightValuePath: "",
			) {
				probes.append(probe)
			}
			ordinal += 1
		}
		// The sentinel's builder is nonisolated and cannot call a main-actor initializer.
		for mirror in mirrors where !mirror.isMainActorIsolated {
			if let probe = overrideProbe(
				mockedTypeName: mirror.mockedTypeName,
				candidates: overrideCandidates(of: mirror),
				mockFile: generatedFiles[mirror.mockedTypeName + "+SafeDIMock.swift"],
				ordinal: ordinal,
				mockArguments: mirror.mockArguments,
				knownRightConstruction: mirror.knownRightConstruction,
				knownRightValuePath: ".\(GraphFuzzerMockMirror.valueLabel)",
			) {
				probes.append(probe)
			}
			ordinal += 1
		}
		return probes
	}

	/// The dependencies `mirror` declares whose override the override oracle may pass the mirrored mock.
	private func overrideCandidates(of mirror: GraphFuzzerMockMirror) -> [GraphFuzzerOverrideCandidate] {
		mirror.declarations.compactMap { declaration -> GraphFuzzerOverrideCandidate? in
			guard declaration.alias == nil,
			      let builtTypeName = declaration.builtTypeName,
			      !declaration.attribute.contains("erasedToConcreteExistential: true"),
			      GraphFuzzerMirrorTypes.kindOrder(of: declaration.property.type) == 0,
			      !declaration.property.isOptional
			else { return nil }
			return GraphFuzzerOverrideCandidate(label: declaration.property.label, builtTypeName: builtTypeName, propertyTypeName: GraphFuzzerMockMirrorModel.unqualifiedName(of: declaration.property.type))
		}
	}

	/// The override probe of the mock of `mockedTypeName`, or `nil` when its mock has a field for none of `candidates`.
	/// - Parameters:
	///   - mockArguments: The samples the mock's pair hands its required parameters, which the probe hands them too.
	///   - knownRightConstruction: The production build the mock's pair compares with: the root, or the mirror, which a
	///     root of its own builds with the same samples when it forwards them.
	///   - knownRightValuePath: The path from that build to the mocked type's value: none for a root, the mirror's value
	///     for a mirror.
	private func overrideProbe(
		mockedTypeName: String,
		candidates: [GraphFuzzerOverrideCandidate],
		mockFile: String?,
		ordinal: UInt64,
		mockArguments: [String],
		knownRightConstruction: String,
		knownRightValuePath: String,
	) -> GraphFuzzerOverrideProbe? {
		guard let mockFile else { return nil }
		let fields = GraphFuzzerMockOverrides.overrideFields(mockFile)
		let matched = candidates.compactMap { candidate in
			matchedField(of: candidate, in: fields).map { (candidate: candidate, kind: $0) }
		}
		guard !matched.isEmpty else { return nil }
		let (candidate, kind) = matched[Int((fixture.seed &+ ordinal) % UInt64(matched.count))]
		let sentinel = GraphFuzzerOverrideSentinel.typeName(typeNamePrefix: fixture.typeNamePrefix)
		let argument = overrideArgument(of: candidate, kind: kind, recordingCall: "\(sentinel).recording(", recordedCall: "\(sentinel).recorded(", nestedArguments: [])
		return GraphFuzzerOverrideProbe(
			mockedTypeName: mockedTypeName,
			label: candidate.label,
			builtTypeName: candidate.builtTypeName,
			fieldKind: kind,
			pair: DifferentialValueProbePair(
				name: "\(mockedTypeName).mock(safeDIOverrides: .init(\(candidate.label): sentinel))",
				featureExpression: "{ \(sentinel).value = nil; let value = \(mockedTypeName).mock(\((mockArguments + ["safeDIOverrides: .init(\(candidate.label): \(argument))"]).joined(separator: ", "))); return (value, \(sentinel).value) }()",
				knownRightExpression: "{ let known = \(knownRightConstruction); return (known\(knownRightValuePath), known.\(candidate.label) as Any?) }()",
				ignoresWhetherInstancesWereRead: true,
			),
		)
	}

	/// The kind of the field of `fields`, a mock's overrides' or a configuration's, that the oracle can pass a sentinel
	/// for `candidate`, or `nil` when it can pass none.
	private func matchedField(of candidate: GraphFuzzerOverrideCandidate, in fields: [(label: String, type: String)]) -> GraphFuzzerOverrideFieldKind? {
		// A root's generated `convenience init()` would make a reference to the type's initializer ambiguous.
		// The sentinel's `@Sendable` builder cannot send the values it is handed on to an actor's initializer.
		guard !rootTypeNames.contains(candidate.builtTypeName),
		      !actorTypeNames.contains(candidate.builtTypeName),
		      let field = fields.first(where: { $0.label == candidate.label })
		else { return nil }
		// A field of another type than the one built – an erased or fulfilled-by-type protocol – takes a builder that
		// the built type's initializer is not.
		if field.type == "\(candidate.builtTypeName).SafeDIMockConfiguration" {
			return .configuration
		} else if field.type.hasPrefix("("), field.type.hasSuffix(" -> \(candidate.builtTypeName))?") {
			return .builder
		} else {
			return nil
		}
	}

	/// The argument that passes the field of `candidate` a sentinel: a builder that builds the type as production does
	/// and records what it built, alone for a builder field and after `nestedArguments`, the arguments of the
	/// configuration's own fields, for a configuration.
	/// - Parameters:
	///   - recordingCall: The opening of the sentinel's call that wraps a builder, up to its builder argument.
	///   - recordedCall: The opening of the sentinel's call that records a value, up to its value argument.
	private func overrideArgument(of candidate: GraphFuzzerOverrideCandidate, kind: GraphFuzzerOverrideFieldKind, recordingCall: String, recordedCall: String, nestedArguments: [String]) -> String {
		let builder = if let instantiateParameters = instantiateParametersByExtensionTypeName[candidate.builtTypeName] {
			"{ \(recordedCall)\(candidate.builtTypeName).instantiate(\(Self.builderArguments(ofInstantiateParameters: instantiateParameters).joined(separator: ", ")))) }"
		} else if kind == .configuration,
		          let handWrittenMock = handWrittenMocksReturningAdditionalTypes[candidate.builtTypeName],
		          handWrittenMock.returnTypeName == candidate.propertyTypeName
		{
			// The tool builds the property with the hand-written mock, which returns the property's type, so the
			// configuration's builder takes the mock's parameters, which the initializer need not take. The builder returns
			// the configured type, which the mock built and returns as the property's type.
			"{ \(recordedCall)\(candidate.builtTypeName).\(handWrittenMock.name)(\(Self.builderArguments(ofInstantiateParameters: handWrittenMock.parameters).joined(separator: ", "))) as! \(candidate.builtTypeName)) }"
		} else {
			"\(recordingCall)\(candidate.builtTypeName).init)"
		}
		return switch kind {
		case .builder:
			builder
		case .configuration:
			".init(\((nestedArguments + [builder]).joined(separator: ", ")))"
		}
	}

	// MARK: Every depth

	/// The every-depth override probes: for each compared pair – each root's, then each mirrored mock's – whose mock
	/// takes two or more fields the oracle can pass a sentinel, at any depth, one probe that passes them all.
	///
	/// With `leavingConfigurationsTheirBuilders`, the probes instead pass a sentinel only to the fields that hold no field
	/// the oracle sets, and leave every configuration above them its own builder: one probe per compared pair whose mock
	/// takes such a field beneath a configuration. Each configured type is then built by the mock's own construction, the
	/// branch a test that overrides one leaf runs, from children that are overridden, where the every-depth probe, which
	/// sets every builder, runs none of those constructions.
	func everyDepthOverrideProbes(generatedFiles: [String: String], leavingConfigurationsTheirBuilders: Bool = false) -> [GraphFuzzerEveryDepthOverrideProbe] {
		let configurationFields = GraphFuzzerMockOverrides.configurationFieldsByTypeName(in: generatedFiles)
		var probes = [GraphFuzzerEveryDepthOverrideProbe]()
		for rootTypeName in rootTypeNames {
			if let probe = everyDepthOverrideProbe(
				mockedTypeName: rootTypeName,
				candidates: everyDepthOverrideCandidatesByTypeName[rootTypeName] ?? [],
				mockFile: generatedFiles[rootTypeName + "+SafeDIMock.swift"],
				configurationFields: configurationFields,
				mockArguments: [],
				knownRightConstruction: "\(rootTypeName)()",
				knownRightValuePath: "",
				leavingConfigurationsTheirBuilders: leavingConfigurationsTheirBuilders,
			) {
				probes.append(probe)
			}
		}
		// The sentinel's builder is nonisolated and cannot call a main-actor initializer.
		for mirror in mirrors where !mirror.isMainActorIsolated {
			if let probe = everyDepthOverrideProbe(
				mockedTypeName: mirror.mockedTypeName,
				candidates: overrideCandidates(of: mirror) + (everyDepthOverrideCandidatesByTypeName[mirror.mockedTypeName] ?? []).filter(\.isBuiltByInstantiator),
				mockFile: generatedFiles[mirror.mockedTypeName + "+SafeDIMock.swift"],
				configurationFields: configurationFields,
				mockArguments: mirror.mockArguments,
				knownRightConstruction: mirror.knownRightConstruction,
				knownRightValuePath: ".\(GraphFuzzerMockMirror.valueLabel)",
				leavingConfigurationsTheirBuilders: leavingConfigurationsTheirBuilders,
			) {
				probes.append(probe)
			}
		}
		return probes
	}

	/// The every-depth override probe of the mock of `mockedTypeName`, or `nil` when the oracle can pass fewer than two
	/// of its fields a sentinel, which the override oracle's one field already judges.
	private func everyDepthOverrideProbe(
		mockedTypeName: String,
		candidates: [GraphFuzzerOverrideCandidate],
		mockFile: String?,
		configurationFields: [String: [(label: String, type: String)]],
		mockArguments: [String],
		knownRightConstruction: String,
		knownRightValuePath: String,
		leavingConfigurationsTheirBuilders: Bool,
	) -> GraphFuzzerEveryDepthOverrideProbe? {
		guard let mockFile else { return nil }
		// The mocked type's value holds what the type itself instantiates. A dependency the mock promotes is held by the
		// types that receive it, which need not include the mocked type, so no instantiator beneath one is called.
		let ownLabels = Set((everyDepthOverrideCandidatesByTypeName[mockedTypeName] ?? []).map(\.label))
		var walk = EveryDepthOverrideWalk()
		let arguments = everyDepthOverrideArguments(
			candidates: candidates,
			fields: GraphFuzzerMockOverrides.overrideFields(mockFile),
			configurationFields: configurationFields,
			// An actor's stored properties are isolated to it, so the expression reads none of an actor's.
			place: EveryDepthOverridePlace(path: [], knownAccess: "known", featureAccess: actorTypeNames.contains(mockedTypeName) ? nil : "value", typeNamesOnPath: [mockedTypeName], isInstantiated: false, isBuiltOnEveryLap: typeNamesBuiltAgainBeneathThemselves.contains(mockedTypeName)),
			labelsHeldByFeatureValue: ownLabels,
			leavingConfigurationsTheirBuilders: leavingConfigurationsTheirBuilders,
			walk: &walk,
		)
		// With no configuration left its builder, the probe would be the every-depth probe again.
		guard leavingConfigurationsTheirBuilders ? walk.leftConfigurationItsBuilder : walk.fields.count >= 2 else { return nil }
		let sentinel = GraphFuzzerOverrideSentinel.typeName(typeNamePrefix: fixture.typeNamePrefix)
		let sortedFields = walk.fields.sorted { $0.path < $1.path }
		// A field beneath an instantiator is judged inside the feature expression, by identity, and both expressions
		// return a word for it: returning the instances would have the describer walk, for each call the probe makes, a
		// tree as large as the mock's own, which a graph of screens that open one another cannot afford. A field built by
		// value is returned as built, unless a cycle builds it on every lap: then the instance the mock holds at its path
		// is returned where its builder built it, and nothing is compared where the mocked type's value does not hold it.
		var builtRecords = [String]()
		var knownRecords = [String]()
		for field in sortedFields {
			if field.isInstantiated, let featureAccess = field.featureAccess {
				builtRecords.append("(\"\(field.path)\", \(sentinel).placement(at: \"\(field.path)\", holding: \(featureAccess) as Any?, builtOnEveryLap: \(field.isBuiltOnEveryLap)) as Any?)")
				knownRecords.append("(\"\(field.path)\", \"held\" as Any?)")
			} else if !field.isBuiltOnEveryLap {
				builtRecords.append("(\"\(field.path)\", \(sentinel).built(at: \"\(field.path)\"))")
				knownRecords.append("(\"\(field.path)\", \(field.knownAccess) as Any?)")
			} else if let featureAccess = field.featureAccess {
				builtRecords.append("(\"\(field.path)\", \(sentinel).built(at: \"\(field.path)\", holding: \(featureAccess) as Any?))")
				knownRecords.append("(\"\(field.path)\", \(field.knownAccess) as Any?)")
			}
		}
		// Each instantiator on the way to a field is called once, by the feature expression, before it reads a record: the
		// describer calls instantiators only after the expression has returned.
		let featureCalls = walk.calls.map { "let \($0.name) = \($0.featureExpression); " }.joined()
		// The known-right expression makes the same calls and reads nothing they return: a call builds a tree, which
		// reads each lazily instantiated value that tree receives by value, and the describer then finds that wrapper
		// already instantiated, on both sides or on neither.
		let knownCalls = walk.calls.map { "let \($0.name) = \($0.knownExpression); _ = \($0.name); " }.joined()
		return GraphFuzzerEveryDepthOverrideProbe(
			mockedTypeName: mockedTypeName,
			paths: sortedFields.map(\.path),
			instantiatedPaths: sortedFields.filter(\.isInstantiated).map(\.path),
			everyLapPaths: sortedFields.filter(\.isBuiltOnEveryLap).map(\.path),
			pair: DifferentialValueProbePair(
				name: leavingConfigurationsTheirBuilders
					? "\(mockedTypeName).mock(safeDIOverrides: every leaf field, each configuration left its builder)"
					: "\(mockedTypeName).mock(safeDIOverrides: every field at every depth)",
				featureExpression: "{ \(sentinel).records = []; let value = \(mockedTypeName).mock(\((mockArguments + ["safeDIOverrides: .init(\(arguments.joined(separator: ", ")))"]).joined(separator: ", "))); \(featureCalls)return (value, [\(builtRecords.joined(separator: ", "))] as [(String, Any?)]) }()",
				knownRightExpression: "{ let known = \(knownRightConstruction); \(knownCalls)return (known\(knownRightValuePath), [\(knownRecords.joined(separator: ", "))] as [(String, Any?)]) }()",
				// Production's builders share one reading of a lazy value that is handed on, the mock's read the wrapper itself.
				ignoresWhetherInstancesWereRead: true,
			),
		)
	}

	/// Where the every-depth walk stands: the path of labels to the configuration whose fields it reads, the expression
	/// that reads the value production built there, the expression that reads the mock's, `nil` where the mocked type's
	/// value does not hold it, the types built on the way, and whether an instantiator the probe calls is on the way.
	/// The paths at which a pair enters one instantiator declaration.
	private static let pathsEnteredPerInstantiatorDeclaration = 2

	private struct EveryDepthOverridePlace {
		let path: [String]
		let knownAccess: String
		let featureAccess: String?
		let typeNamesOnPath: [String]
		let isInstantiated: Bool
		/// Whether a type on the way is built again beneath itself, so that a lazy cycle may call every builder from it
		/// down once per lap.
		let isBuiltOnEveryLap: Bool
	}

	/// What the every-depth walk collects: each field it sets, with the expression that reads production's instance at
	/// its path, and each instantiator call both expressions make, parents first.
	private struct EveryDepthOverrideWalk {
		var fields = [(path: String, knownAccess: String, featureAccess: String?, isInstantiated: Bool, isBuiltOnEveryLap: Bool)]()
		var calls = [(name: String, path: String, featureExpression: String, knownExpression: String)]()
		/// How often the walk has entered each instantiator declaration, as its owner's type and its label: a declaration
		/// is entered at the first two paths that reach it and at no third, so that the walk grows with a graph's
		/// declarations and not with the paths of screens that open one another, and a closure at one path that reads
		/// the configuration of the other differs at both.
		var entriesByInstantiatorDeclaration = [String: Int]()
		/// Whether the walk left a configuration that holds a field it set without a builder of its own.
		var leftConfigurationItsBuilder = false
	}

	/// The arguments, in the order of `fields`, that pass a sentinel to each field of `fields` the oracle can pass one,
	/// of `candidates`, and to each such field of the configurations nested in them, recording each in `walk`. A
	/// configuration's fields are read only where the property is declared with the type that is built, or is an
	/// instantiator of it, so that production's instance at the field's path is read through stored properties and the
	/// calls of `walk`, and only where that type is not already built on the way, as the comparator unrolls a cycle once.
	/// An instantiator's field is set only where the mock's value reaches the instantiator through stored properties.
	private func everyDepthOverrideArguments(
		candidates: [GraphFuzzerOverrideCandidate],
		fields: [(label: String, type: String)],
		configurationFields: [String: [(label: String, type: String)]],
		place: EveryDepthOverridePlace,
		labelsHeldByFeatureValue: Set<String>?,
		leavingConfigurationsTheirBuilders: Bool,
		walk: inout EveryDepthOverrideWalk,
	) -> [String] {
		let sentinel = GraphFuzzerOverrideSentinel.typeName(typeNamePrefix: fixture.typeNamePrefix)
		var arguments = [String]()
		for field in fields {
			guard let candidate = candidates.first(where: { $0.label == field.label }),
			      let kind = matchedField(of: candidate, in: fields)
			else { continue }
			let fieldPath = place.path + [candidate.label]
			let pathText = fieldPath.joined(separator: ".")
			var knownAccess = "\(place.knownAccess).\(candidate.label)"
			var featureAccess = place.featureAccess.flatMap { access in
				labelsHeldByFeatureValue?.contains(candidate.label) == false ? nil : "\(access).\(candidate.label)"
			}
			if candidate.isBuiltByInstantiator {
				guard let instantiatorAccess = featureAccess,
				      let ownerTypeName = place.typeNamesOnPath.last,
				      walk.entriesByInstantiatorDeclaration["\(ownerTypeName).\(candidate.label)", default: 0] < Self.pathsEnteredPerInstantiatorDeclaration
				else { continue }
				walk.entriesByInstantiatorDeclaration["\(ownerTypeName).\(candidate.label)", default: 0] += 1
				let name = "instantiated\(walk.calls.count)"
				walk.calls.append((name: name, path: pathText, featureExpression: "\(instantiatorAccess).instantiate(\(candidate.instantiateArgument))", knownExpression: "\(knownAccess).instantiate(\(candidate.instantiateArgument))"))
				knownAccess = name
				featureAccess = name
			}
			let isInstantiated = place.isInstantiated || candidate.isBuiltByInstantiator
			let isBuiltOnEveryLap = place.isBuiltOnEveryLap || typeNamesBuiltAgainBeneathThemselves.contains(candidate.builtTypeName)
			var nestedArguments = [String]()
			if kind == .configuration,
			   candidate.propertyTypeName == GraphFuzzerMockMirrorModel.unqualifiedName(of: candidate.builtTypeName),
			   !place.typeNamesOnPath.contains(candidate.builtTypeName)
			{
				nestedArguments = everyDepthOverrideArguments(
					candidates: everyDepthOverrideCandidatesByTypeName[candidate.builtTypeName] ?? [],
					fields: configurationFields[candidate.builtTypeName] ?? [],
					configurationFields: configurationFields,
					place: EveryDepthOverridePlace(path: fieldPath, knownAccess: knownAccess, featureAccess: featureAccess, typeNamesOnPath: place.typeNamesOnPath + [candidate.builtTypeName], isInstantiated: isInstantiated, isBuiltOnEveryLap: isBuiltOnEveryLap),
					labelsHeldByFeatureValue: nil,
					leavingConfigurationsTheirBuilders: leavingConfigurationsTheirBuilders,
					walk: &walk,
				)
			}
			guard !leavingConfigurationsTheirBuilders || nestedArguments.isEmpty else {
				walk.leftConfigurationItsBuilder = true
				arguments.append("\(candidate.label): .init(\(nestedArguments.joined(separator: ", ")))")
				continue
			}
			walk.fields.append((path: pathText, knownAccess: knownAccess, featureAccess: featureAccess, isInstantiated: isInstantiated, isBuiltOnEveryLap: isBuiltOnEveryLap))
			let pathLiteral = "\"\(pathText)\""
			arguments.append("\(candidate.label): " + overrideArgument(
				of: candidate,
				kind: kind,
				recordingCall: "\(sentinel).recording(at: \(pathLiteral), ",
				recordedCall: "\(sentinel).recorded(at: \(pathLiteral), ",
				nestedArguments: nestedArguments,
			))
		}
		return arguments
	}

	/// The arguments a builder closure passes an extension's `instantiate(…)`, one per parameter the builder takes, as
	/// `$0`, `$1`, …: each parameter but those a generated call leaves to their default, which have no configuration
	/// field: an unlabeled default-valued one, and a throwing `@autoclosure` whose default throws
	/// (`Initializer.Argument.isLeftToItsDefault`), which the extension draw spells `= try <function>()`.
	static func builderArguments(ofInstantiateParameters parameters: [String]) -> [String] {
		var arguments = [String]()
		for parameter in parameters.map({ $0.trimmingCharacters(in: .whitespaces) }) where !isLeftToItsDefault(parameter) {
			let argumentLabel = parameter.prefix { $0 != " " && $0 != ":" }
			arguments.append(argumentLabel == "_" ? "$\(arguments.count)" : "\(argumentLabel): $\(arguments.count)")
		}
		return arguments
	}

	/// Whether a generated call leaves the parameter declared as `parameter` to its default: an unlabeled default-valued
	/// one, or a throwing `@autoclosure` whose default begins with a plain `try`, neither `try?` nor `try!`.
	private static func isLeftToItsDefault(_ parameter: String) -> Bool {
		guard let defaultSeparator = parameter.range(of: " = ") else { return false }
		let declaration = parameter[..<defaultSeparator.lowerBound]
		let defaultValue = parameter[defaultSeparator.upperBound...]
		return parameter.hasPrefix("_ ")
			|| (declaration.contains("@autoclosure") && declaration.contains(" throws ") && defaultValue.hasPrefix("try "))
	}
}
