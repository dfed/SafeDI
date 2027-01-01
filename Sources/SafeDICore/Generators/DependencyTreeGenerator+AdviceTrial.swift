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

extension DependencyTreeGenerator {
	/// What a generator does that only tries the advice of an error (`namingPlacesLeftNilByAdvice(of:)`): it builds the trees and
	/// checks them, and writes no code.
	public enum AdviceTrial: Sendable {
		/// Leaves the places `nil` that a build leaves `nil` (`PlacesLeftNil`).
		case leavingPlacesNil
		/// Reports each fill that is an error wherever its place could stay `nil`.
		case reportingPlacesLeftNil
	}

	/// `error`, which also names every receive that library types need besides where a place would stay `nil` once the
	/// error’s advice is followed.
	///
	/// Some errors say to declare a receive on a library type. With that alone the app can build and lose an object without a
	/// word: where a fill reads a value that a library between doesn’t hand on, the place stays `nil`, as with SafeDI 2.4.6
	/// (`PlacesLeftNil`), in this module’s code or in that of a library beneath it, whose own run had no such place before. So
	/// the trees of the module and of the libraries beneath it are built once more with each such receive declared. Each module
	/// that then leaves a place `nil` says in an error what hands the value on, which is followed in turn, since a value handed
	/// on can be read by a place that was handed none before.
	///
	/// Where the trees have an error with the advice followed, nothing is added: that error is reported next, and is read in
	/// the same way then. Nor can a library’s run know which places an app that calls it fills.
	///
	/// All of it is on the failure path only. The first round builds each module’s trees once, as a build of all of them does,
	/// but writes no code, and a later one only those that a new receive reaches; there are at most `mostRoundsOfAdvice`. A run that read stored
	/// signatures tries nothing, since `generate` runs again without them before it reports an error.
	func namingPlacesLeftNilByAdvice(of error: DependencyTreeGeneratorError) async -> DependencyTreeGeneratorError {
		var receives = AdvisedReceives()
		var triedLibraries = [String: TriedModule]()
		guard !seams.readsStoredSignature else { return error }
		let receivesNamed = receives.add(error.receivesToDeclareOnLibraryTypes)
		guard !receivesNamed.isEmpty,
		      case let .leavingPlacesNil(placesLeftNil, firstErrors) = await outcomeOfTrial(of: receives, newReceives: receivesNamed, triedLibraries: &triedLibraries)
		else { return error }
		var receivesBesides = [AdvisedReceive]()
		var errorsLeft = firstErrors
		for _ in 0..<Self.mostRoundsOfAdvice {
			let newReceives = receives.add(errorsLeft.flatMap(\.receivesToDeclareOnLibraryTypes))
			guard !newReceives.isEmpty else { break }
			receivesBesides += newReceives
			errorsLeft = switch await outcomeOfTrial(of: receives, newReceives: newReceives, triedLibraries: &triedLibraries) {
			case .complete: []
			case let .leavingPlacesNil(_, errors): errors
			case let .failing(error): [error]
			}
		}
		let messagesLeft = errorsLeft.flatMap(\.errorMessages)
		let advice = [
			"With only \(error.errorMessages.count > 1 ? "the receives that these errors name" : "that receive"), \(placesLeftNil.joinedAsList) \(placesLeftNil.count > 1 ? "stay" : "stays") `nil`.",
			receivesBesides.isEmpty ? nil : "To fill \(placesLeftNil.count > 1 ? "them" : "it") too, declare " + inSourceOrder(receivesBesides).map { "`\($0.spelling)` on `\($0.libraryType.asSource)`" }.joinedAsList + ".",
			messagesLeft.isEmpty ? nil : "Then \(messagesLeft.count > 1 ? "these errors are" : "this error is") left: \(messagesLeft.joined(separator: " "))",
		].compactMap(\.self)
		return .errorsLeavingPlacesNil([error], advice: advice.joined(separator: " "))
	}

	/// `receives` in the order in which the library types stand in the sources, and each type’s by label.
	private func inSourceOrder(_ receives: [AdvisedReceive]) -> [AdvisedReceive] {
		receives.sorted { lhs, rhs in
			let lhsLocation = typeDescriptionToFulfillingInstantiableMap[lhs.libraryType]?.declarationLocation
			let rhsLocation = typeDescriptionToFulfillingInstantiableMap[rhs.libraryType]?.declarationLocation
			return lhsLocation == rhsLocation
				? (lhs.libraryType, lhs.receive.property.label) < (rhs.libraryType, rhs.receive.property.label)
				: Dependency.DeclarationLocation.precedesInSourceOrder(lhsLocation, rhsLocation)
		}
	}

	/// How often `namingPlacesLeftNilByAdvice(of:)` follows the advice it found and reads what stays `nil` then.
	private static let mostRoundsOfAdvice = 8

	/// What the trees of the module and of the libraries beneath it come to once receives are declared.
	private enum TrialOutcome {
		/// No place stays `nil` that a type would fill.
		case complete
		/// Places stay `nil`, whose names are listed once each, and filling them is `errors`.
		case leavingPlacesNil([String], errors: [DependencyTreeGeneratorError])
		case failing(DependencyTreeGeneratorError)
	}

	/// What the trees of one module come to with receives declared.
	private struct TriedModule {
		let storedSeamSignatures: [StoredSeamSignature]
		/// The names of the places that stay `nil` though a type would fill them.
		let placesLeftNil: [String]
		/// What filling those places is refused for, where any stays `nil`.
		let error: DependencyTreeGeneratorError?
	}

	/// What this module’s trees and those of the libraries beneath it come to with `receives` declared, each module once.
	/// - Parameters:
	///   - newReceives: Those of `receives` that the trial before this one didn’t declare.
	///   - triedLibraries: The libraries of the trial before by name, of which only those that read one of `newReceives` are
	///     tried again. This trial leaves its own there.
	private func outcomeOfTrial(of receives: AdvisedReceives, newReceives: [AdvisedReceive], triedLibraries: inout [String: TriedModule]) async -> TrialOutcome {
		let seams = seams.replacingDeclarations { receives.declared(on: $0) }
		let typesWithNewReceive = Set(newReceives.map(\.libraryType))
		var namesTriedAgain = Set<String>()
		var placesLeftNil = [String]()
		var errors = [DependencyTreeGeneratorError]()
		func read(_ module: TriedModule) {
			let newPlaces = module.placesLeftNil.filter { !placesLeftNil.contains($0) }
			if !newPlaces.isEmpty {
				placesLeftNil += newPlaces
				errors += [module.error].compactMap(\.self)
			}
		}
		do {
			// Each library’s signatures are worked out by its own trees and read by every module above it, as a build does.
			for library in seams.librariesInDependencyOrder() {
				let visible = try library.seam.visibleDeclarations()
				let librariesSeen = seams.foreignDeclarations(seenByModuleNamed: library.name).seams.values.lazy.compactMap(\.declaringModule.moduleName)
				if let triedLibrary = triedLibraries[library.name],
				   !visible.instantiables.values.contains(where: { typesWithNewReceive.contains($0.concreteInstantiable) }),
				   !librariesSeen.contains(where: namesTriedAgain.contains)
				{
					read(triedLibrary)
				} else {
					namesTriedAgain.insert(library.name)
					let triedLibrary = try await tried(library, receives: receives, seams: seams, signaturesByModuleName: triedLibraries.mapValues(\.storedSeamSignatures))
					triedLibraries[library.name] = triedLibrary
					read(triedLibrary)
				}
			}
			try await read(tried(nil, receives: receives, seams: seams, signaturesByModuleName: triedLibraries.mapValues(\.storedSeamSignatures)))
		} catch {
			return (error as? DependencyTreeGeneratorError).map(TrialOutcome.failing) ?? .complete
		}
		return placesLeftNil.isEmpty ? .complete : .leavingPlacesNil(placesLeftNil, errors: errors)
	}

	/// What the trees of `library`, or of this module where it is `nil`, come to with `receives` declared.
	private func tried(_ library: SeamResolution.Library?, receives: AdvisedReceives, seams: SeamResolution, signaturesByModuleName: [String: [StoredSeamSignature]]) async throws -> TriedModule {
		func trees(_ adviceTrial: AdviceTrial) async throws -> DependencyTrees {
			try await trial(adviceTrial, of: library, receives: receives, seams: seams, signaturesByModuleName: signaturesByModuleName).validatedTrees()
		}
		let treesLeavingPlacesNil = try await trees(.leavingPlacesNil)
		let placesLeftNil = treesLeavingPlacesNil.callsLeavingPlacesNil.flatMap { $0.namesOfPlacesLeftNil() }
		var error = treesLeavingPlacesNil.errorOfPlacesLeftNil
		if error == nil, !placesLeftNil.isEmpty {
			do {
				_ = try await trees(.reportingPlacesLeftNil)
			} catch let errorOfPlaces as DependencyTreeGeneratorError {
				error = errorOfPlaces
			}
		}
		return TriedModule(storedSeamSignatures: treesLeavingPlacesNil.storedSeamSignatures, placesLeftNil: placesLeftNil, error: error)
	}

	/// The module’s trees, checked as they are before their code is generated.
	private func validatedTrees() async throws -> DependencyTrees {
		let trees = try await dependencyTrees(unreadTypeComment: nil, ownAccessProof: ownAccessProof())
		try await validateBeforeGeneratingCode(of: trees.roots, fillFindingsFromFacts: trees.fillFindingsFromFacts)
		return trees
	}

	/// A generator of the trees of `library`, or of this module where it is `nil`, once `receives` are declared.
	/// - Parameters:
	///   - seams: This module’s view of the library types, with `receives` declared.
	///   - signaturesByModuleName: The signatures of the library types beneath it.
	private func trial(_ adviceTrial: AdviceTrial, of library: SeamResolution.Library?, receives: AdvisedReceives, seams: SeamResolution, signaturesByModuleName: [String: [StoredSeamSignature]]) throws -> DependencyTreeGenerator {
		if let library {
			let visible = try library.seam.visibleDeclarations()
			return DependencyTreeGenerator(
				importStatements: [],
				mockImportStatements: [],
				typeDescriptionToFulfillingInstantiableMap: visible.instantiables,
				compilesGeneratedMocks: compilesGeneratedMocks,
				seams: SeamResolution(
					currentModule: library.seam.declaringModule,
					currentModuleMockCondition: library.seam.declaringModuleMockCondition ?? seams.currentModuleMockCondition,
					generatedSeams: library.types,
					foreignSeams: seams.foreignDeclarations(seenByModuleNamed: library.name).seams.filter { $0.value.declaringModule.moduleName != library.name },
					foreignDeclarationsSeenByModule: seams.foreignDeclarationsSeenByModule,
					moduleNamesSeenByModule: seams.moduleNamesSeenByModule,
				),
				plainTypeDeclarations: visible.plainTypeDeclarations,
				adviceTrial: adviceTrial,
				storedSeamSignaturesByModuleName: signaturesByModuleName,
			)
		} else {
			return DependencyTreeGenerator(
				importStatements: [],
				mockImportStatements: [],
				typeDescriptionToFulfillingInstantiableMap: typeDescriptionToFulfillingInstantiableMap.mapValues { receives.declared(on: $0) },
				compilesGeneratedMocks: compilesGeneratedMocks,
				emittingModule: emittingModule,
				seams: seams,
				plainTypeDeclarations: plainTypeDeclarations,
				unreadImports: unreadImports,
				viewInstantiablesByModuleName: viewInstantiablesByModuleName,
				viewDeclaringModules: viewDeclaringModules,
				adviceTrial: adviceTrial,
				storedSeamSignaturesByModuleName: signaturesByModuleName,
				spellsNamesAsDeclared: hiddenNames == nil,
			)
		}
	}
}

extension SeamResolution {
	/// A module that declares library types this module sees, or that a module beneath it sees.
	fileprivate struct Library {
		let name: String
		/// One of its library types: all hold the same declarations.
		let seam: ForeignSeam
		var types: Set<TypeDescription>
	}

	/// Each library after those whose library types it sees, and otherwise by name.
	fileprivate func librariesInDependencyOrder() -> [Library] {
		var librariesByName = [String: Library]()
		for seams in [foreignSeams] + (foreignDeclarationsSeenByModule ?? [:]).values.map(\.seams) {
			for (type, seam) in seams {
				if let name = seam.declaringModule.moduleName {
					librariesByName[name, default: Library(name: name, seam: seam, types: [])].types.insert(type)
				}
			}
		}
		var names = librariesByName.keys.sorted(by: >)
		var namesVisited = Set<String>()
		var libraries = [Library]()
		while let name = names.last {
			if namesVisited.insert(name).inserted {
				names += Set(foreignDeclarations(seenByModuleNamed: name).seams.values.compactMap(\.declaringModule.moduleName)).subtracting(namesVisited).sorted(by: >)
			} else {
				names.removeLast()
				if let library = librariesByName.removeValue(forKey: name) {
					libraries.append(library)
				}
			}
		}
		return libraries
	}
}

/// A receive that an error says to declare on a library type.
struct AdvisedReceive {
	let libraryType: TypeDescription
	let receive: Dependency

	/// The receive as the type would declare it.
	var spelling: String {
		"@\(Dependency.Source.receivedRawValue)\(receive.source == .received(onlyIfAvailable: true) ? "(onlyIfAvailable: true)" : "") let \(receive.property.asSource)"
	}
}

/// The receives that errors say to declare, by the type and the label.
private struct AdvisedReceives {
	private var receivesByType = [TypeDescription: [String: Dependency]]()

	/// Adds `receives`, and returns those that are new. A required receive stands before one only if available.
	mutating func add(_ receives: [AdvisedReceive]) -> [AdvisedReceive] {
		receives.filter { advised in
			let label = advised.receive.property.label
			if let known = receivesByType[advised.libraryType]?[label], known.source == .received(onlyIfAvailable: false) || known == advised.receive {
				return false
			} else {
				receivesByType[advised.libraryType, default: [:]][label] = advised.receive
				return true
			}
		}
	}

	func declared(on instantiable: Instantiable) -> Instantiable {
		(receivesByType[instantiable.concreteInstantiable] ?? [:]).sorted { $0.key < $1.key }.reduce(instantiable) { $0.declaring($1.value) }
	}
}

extension DependencyTreeGenerator.DependencyTreeGeneratorError {
	fileprivate var errorMessages: [String] {
		sourceDiagnostics.filter { $0.severity == .error }.map(\.message)
	}

	/// The receives that this error’s advice declares on library types.
	fileprivate var receivesToDeclareOnLibraryTypes: [AdvisedReceive] {
		if case let .independentErrors(errors) = self {
			errors.flatMap(\.receivesToDeclareOnLibraryTypes)
		} else if case let .fillFindings(findings) = self {
			findings.flatMap(\.receivesToDeclareOnLibraryTypes)
		} else if case let .seam(seamError) = self, case let .parameters(.parametersShareLabel(label, _, remedy)) = seamError.kind {
			remedy.receiveToDeclare(label: label, on: seamError.seam.concreteInstantiable)
		} else {
			[]
		}
	}
}

extension DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding {
	/// The receives that the message says to declare on library types, so that they hand the value to the builder.
	fileprivate var receivesToDeclareOnLibraryTypes: [AdvisedReceive] {
		if case let .declarationBoundAfterSite(reader, declaration, _) = kind, case .boundByPassingUpSeam = declaration.reason {
			namedPlaces.filter { !$0.isBuiltBySendableBuilder }.map { place in
				AdvisedReceive(libraryType: place.seamType, receive: Dependency(
					property: reader.isOnlyIfAvailable && !reader.property.typeDescription.isOptional ? reader.property.asOptionalProperty : reader.property,
					source: .received(onlyIfAvailable: reader.isOnlyIfAvailable),
				))
			}
		} else if case let .parameterReceivedInAnotherForm(label, _, remedy, seamType, _) = kind {
			remedy.receiveToDeclare(label: label, on: seamType)
		} else {
			[]
		}
	}
}

extension DependencyTreeGenerator.DependencyTreeGeneratorError.SeamError.LabelCollisionRemedy {
	/// The receive of `label` that the message says to declare on `libraryType`, where it says so.
	fileprivate func receiveToDeclare(label: String, on libraryType: TypeDescription) -> [AdvisedReceive] {
		switch self {
		case let .declareProvidingForm(type), let .declareRequiredForm(type):
			[AdvisedReceive(libraryType: libraryType, receive: Dependency(property: Property(label: label, typeDescription: type), source: .received(onlyIfAvailable: false)))]
		case .rename, .receiveOneWrapperKind, .receiveTheSameWay:
			[]
		}
	}
}
