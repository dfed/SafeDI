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

import SafeDICore

// The signatures a module info file carries of the seams its module declares (`StoredSeamSignature`), each type
// written as `BinaryCodableModels.swift` writes the declarations: every field it stores, in the order its initializer
// takes them.

extension StoredSeamSignature {
	/// The bytes a module info file writes of this signature, each value it repeats written once
	/// (``BinaryWriter/writeSharingSignatureValues(_:)``): two signatures are alike where these are, and a test compares
	/// them in work that follows the signature's distinct values, not its spelled-out form, whose repeats are written out
	/// in full at every place.
	public var moduleInfoBytes: [UInt8] {
		var writer = BinaryWriter()
		writer.writeSharingSignatureValues { $0.write(self) }
		return writer.encoded
	}
}

extension StoredSeamSignature: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("seamType", \.seamType),
				BinaryLayoutField("signature", \.signature),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			seamType: reader.read(),
			signature: reader.read() as SeamSignature?,
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(seamType)
		writer.write(signature)
	}
}

extension SeamSignature: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("seamType", \.seamType),
				BinaryLayoutField("parameters", \.parameters),
				BinaryLayoutField("tiers", \.tiers),
				BinaryLayoutField("noTierParameters", \.noTierParameters),
				BinaryLayoutField("holes", \.holes),
				BinaryLayoutField("builders", \.builders),
				BinaryLayoutField("scopeEnums", \.scopeEnums),
				BinaryLayoutField("typesDeclaredEscaping", \.typesDeclaredEscaping),
				BinaryLayoutField("isOfModuleWithRequiredPlaceBeneathFulfillersLevel", \.isOfModuleWithRequiredPlaceBeneathFulfillersLevel),
				BinaryLayoutField("holeTypesEmptyInLaterRounds", \.holeTypesEmptyInLaterRounds),
				BinaryLayoutField("holeTypesRefusedWhereFilled", \.holeTypesRefusedWhereFilled),
			],
			unwrittenProperties: ["callShapeOfAllButHoles", "guardTypeName"],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			seamType: reader.read(),
			parameters: reader.read(),
			tiers: reader.read(),
			noTierParameters: reader.read(),
			holes: reader.read(),
			builders: reader.read(),
			scopeEnums: reader.read(),
			typesDeclaredEscaping: reader.read(),
			isOfModuleWithRequiredPlaceBeneathFulfillersLevel: reader.read(),
			holeTypesEmptyInLaterRounds: reader.read() as [HoleType]?,
			holeTypesRefusedWhereFilled: reader.read() as [HoleType]?,
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(seamType)
		writer.write(parameters)
		writer.write(tiers)
		writer.write(noTierParameters)
		writer.write(holes)
		writer.write(builders)
		writer.write(scopeEnums)
		writer.write(typesDeclaredEscaping)
		writer.write(isOfModuleWithRequiredPlaceBeneathFulfillersLevel)
		writer.write(holeTypesEmptyInLaterRounds)
		writer.write(holeTypesRefusedWhereFilled)
	}
}

extension SeamSignature.Receiver: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("property", \.property),
				BinaryLayoutField("declaringType", \.declaringType),
				BinaryLayoutField("declarationLocation", \.declarationLocation),
				BinaryLayoutField("access", \.access),
				BinaryLayoutField("aliasProperty", \.aliasProperty),
				BinaryLayoutField("isInstantiateMethodParameter", \.isInstantiateMethodParameter),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			property: reader.read(),
			declaringType: reader.read(),
			declarationLocation: reader.read() as Dependency.DeclarationLocation?,
			access: reader.read(),
			aliasProperty: reader.read() as Property?,
			isInstantiateMethodParameter: reader.read(),
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(property)
		writer.write(declaringType)
		writer.write(declarationLocation)
		writer.write(access)
		writer.write(aliasProperty)
		writer.write(isInstantiateMethodParameter)
	}
}

extension SeamSignature.NestedSeamCall: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("seamType", \.seamType),
				BinaryLayoutField("seamModuleName", \.seamModuleName),
				BinaryLayoutField("tier", \.tier),
				BinaryLayoutField("requirement", \.requirement),
				BinaryLayoutField("callerModuleName", \.callerModuleName),
				BinaryLayoutField("parameterTierAccess", \.parameterTierAccess),
				BinaryLayoutField("receivingTypes", \.receivingTypes),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			seamType: reader.read(),
			seamModuleName: reader.read() as String?,
			tier: reader.read(),
			requirement: reader.read(),
			callerModuleName: reader.read() as String?,
			parameterTierAccess: reader.read() as AccessLevel?,
			receivingTypes: reader.read(),
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(seamType)
		writer.write(seamModuleName)
		writer.write(tier)
		writer.write(requirement)
		writer.write(callerModuleName)
		writer.write(parameterTierAccess)
		writer.write(receivingTypes)
	}
}

extension SeamSignature.Parameter: BinarySchemaMember {
	static let writesFieldFlags = true

	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("property", \.property),
				BinaryLayoutField("isPassThrough", \.isPassThrough),
				BinaryLayoutField("access", \.access),
				BinaryLayoutField("accessCause", \.accessCause),
				BinaryLayoutField("tierAccess", \.tierAccess),
				BinaryLayoutField("isOnlyIfAvailable", \.isOnlyIfAvailable),
				BinaryLayoutField("requiredThroughAlias", \.requiredThroughAlias),
				BinaryLayoutField("receivers", \.receivers),
				BinaryLayoutField("nestedSeamCall", \.nestedSeamCall),
				BinaryLayoutField("deferral", \.deferral),
				BinaryLayoutField("internalName", \.internalName),
				BinaryLayoutField("otherInitializerArgumentsAccess", \.otherInitializerArgumentsAccess),
				BinaryLayoutField("isSameInLaterRounds", \.isSameInLaterRounds),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		var fieldFlags = try reader.readFieldFlags()
		try self.init(
			storing: reader.read(),
			isPassThrough: fieldFlags.next(),
			access: reader.read(),
			accessCause: reader.readOptional(flaggedIn: &fieldFlags) as TypeAccessProof.Cause?,
			tierAccess: reader.read(),
			isOnlyIfAvailable: fieldFlags.next(),
			requiredThroughAlias: fieldFlags.next(),
			receivers: reader.read(),
			nestedSeamCall: reader.readOptional(flaggedIn: &fieldFlags) as SeamSignature.NestedSeamCall?,
			deferral: reader.read(),
			internalName: reader.read(),
			otherInitializerArgumentsAccess: reader.read(),
			isSameInLaterRounds: fieldFlags.next(),
		)
		try fieldFlags.finish()
	}

	func write(to writer: inout BinaryWriter) {
		var fieldFlags = BinaryFieldFlags()
		let fieldsStart = writer.startFields()
		writer.write(property)
		fieldFlags.append(isPassThrough)
		writer.write(access)
		writer.writeOptional(accessCause, flaggedIn: &fieldFlags)
		writer.write(tierAccess)
		fieldFlags.append(isOnlyIfAvailable)
		fieldFlags.append(requiredThroughAlias)
		writer.write(receivers)
		writer.writeOptional(nestedSeamCall, flaggedIn: &fieldFlags)
		writer.write(deferral)
		writer.write(internalName)
		writer.write(otherInitializerArgumentsAccess)
		fieldFlags.append(isSameInLaterRounds)
		writer.finishFields(fieldFlags, startingAt: fieldsStart)
	}
}

extension SeamSignature.Hole.Field: BinarySchemaMember {
	static let writesFieldFlags = true

	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("property", \.property),
				BinaryLayoutField("access", \.access),
				BinaryLayoutField("accessCause", \.accessCause),
				BinaryLayoutField("declaringType", \.declaringType),
				BinaryLayoutField("declarationLocation", \.declarationLocation),
				BinaryLayoutField("isReceivedOnlyIfAvailable", \.isReceivedOnlyIfAvailable),
				BinaryLayoutField("parameterTakingType", \.parameterTakingType),
				BinaryLayoutField("deferral", \.deferral),
				BinaryLayoutField("bindsMemo", \.bindsMemo),
				BinaryLayoutField("isSeamParameter", \.isSeamParameter),
				BinaryLayoutField("isBoundByPublicMockRoot", \.isBoundByPublicMockRoot),
				BinaryLayoutField("seamParameterOrigin", \.seamParameterOrigin),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		if reader.sharesSignatureValues {
			self = try reader.readSharedByBytes { reader throws(BinaryDecodingError) in try Self(readingUnsharedFrom: &reader) }
		} else {
			try self.init(readingUnsharedFrom: &reader)
		}
	}

	func write(to writer: inout BinaryWriter) {
		if writer.sharesSignatureValues {
			writer.writeSharedByBytes { writeUnshared(to: &$0) }
		} else {
			writeUnshared(to: &writer)
		}
	}

	private init(readingUnsharedFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		var fieldFlags = try reader.readFieldFlags()
		try self.init(
			property: reader.read(),
			access: reader.read(),
			accessCause: reader.readOptional(flaggedIn: &fieldFlags) as TypeAccessProof.Cause?,
			declaringType: reader.read(),
			declarationLocation: reader.readOptional(flaggedIn: &fieldFlags) as Dependency.DeclarationLocation?,
			isReceivedOnlyIfAvailable: fieldFlags.next(),
			parameterTakingType: reader.readOptional(flaggedIn: &fieldFlags) as TypeDescription?,
			deferral: reader.read(),
			bindsMemo: fieldFlags.next(),
			isSeamParameter: fieldFlags.next(),
			isBoundByPublicMockRoot: fieldFlags.next(),
			seamParameterOrigin: reader.readOptional(flaggedIn: &fieldFlags) as SeamSignature.Hole.Field.SeamParameterOrigin?,
		)
		try fieldFlags.finish()
	}

	private func writeUnshared(to writer: inout BinaryWriter) {
		var fieldFlags = BinaryFieldFlags()
		let fieldsStart = writer.startFields()
		writer.write(property)
		writer.write(access)
		writer.writeOptional(accessCause, flaggedIn: &fieldFlags)
		writer.write(declaringType)
		writer.writeOptional(declarationLocation, flaggedIn: &fieldFlags)
		fieldFlags.append(isReceivedOnlyIfAvailable)
		writer.writeOptional(parameterTakingType, flaggedIn: &fieldFlags)
		writer.write(deferral)
		fieldFlags.append(bindsMemo)
		fieldFlags.append(isSeamParameter)
		fieldFlags.append(isBoundByPublicMockRoot)
		writer.writeOptional(seamParameterOrigin, flaggedIn: &fieldFlags)
		writer.finishFields(fieldFlags, startingAt: fieldsStart)
	}
}

extension SeamSignature.Hole.Field.SeamParameterOrigin: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("seamType", \.seamType),
				BinaryLayoutField("seamDeclarationLocation", \.seamDeclarationLocation),
				BinaryLayoutField("isPassThrough", \.isPassThrough),
				BinaryLayoutField("receivers", \.receivers),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			seamType: reader.read(),
			seamDeclarationLocation: reader.read() as Dependency.DeclarationLocation?,
			isPassThrough: reader.read(),
			receivers: reader.read(),
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(seamType)
		writer.write(seamDeclarationLocation)
		writer.write(isPassThrough)
		writer.write(receivers)
	}
}

extension SeamSignature.Hole.UncarriedDeclaration: BinarySchemaMember {
	static let writesFieldFlags = true

	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("property", \.property),
				BinaryLayoutField("declaringType", \.declaringType),
				BinaryLayoutField("declarationLocation", \.declarationLocation),
				BinaryLayoutField("parameterTakingType", \.parameterTakingType),
				BinaryLayoutField("builtAfter", \.builtAfter),
				BinaryLayoutField("reason", \.reason),
				BinaryLayoutField("isBoundFromCallersArgument", \.isBoundFromCallersArgument),
				BinaryLayoutField("isBuildableAboveSeam", \.isBuildableAboveSeam),
				BinaryLayoutField("labelsHeldAboveSeam", \.labelsHeldAboveSeam),
				// Every declaration beside one tree lists the same places, as many as the tree's paths.
				BinaryLayoutField("placesInTree", \.sharedPlacesInTree),
				BinaryLayoutField("holdsPlaceFilledElsewhere", \.holdsPlaceFilledElsewhere),
				BinaryLayoutField("isHandedOn", \.isHandedOn),
			],
			// Only a finding's declaration holds `labelsOnlySeamHolds`: the run that reports it works them out from its own fills.
			unwrittenProperties: ["isReadFromRecord", "labelsOnlySeamHolds"],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(readingFrom: &reader, readsBuiltAfter: true)
	}

	/// Reads a declaration, which holds no `builtAfter` unless `readsBuiltAfter`: a list written as a difference holds
	/// each declaration without it (``listReadAsDifference(from:)``).
	fileprivate init(readingFrom reader: inout BinaryReader, readsBuiltAfter: Bool) throws(BinaryDecodingError) {
		var fieldFlags = try reader.readFieldFlags()
		try self.init(
			storing: reader.read(),
			declaringType: reader.read(),
			declarationLocation: reader.readOptional(flaggedIn: &fieldFlags) as Dependency.DeclarationLocation?,
			parameterTakingType: reader.readOptional(flaggedIn: &fieldFlags) as TypeDescription?,
			builtAfter: readsBuiltAfter ? reader.readOptional(flaggedIn: &fieldFlags) as Property? : nil,
			reason: reader.read(),
			isBoundFromCallersArgument: fieldFlags.next(),
			isBuildableAboveSeam: fieldFlags.next(),
			labelsHeldAboveSeam: reader.read(),
			placesInTree: (reader.read() as BinarySharedList<SeamSignature.Hole.Site>).value,
			holdsPlaceFilledElsewhere: fieldFlags.next(),
			isHandedOn: fieldFlags.next(),
		)
		try fieldFlags.finish()
	}

	func write(to writer: inout BinaryWriter) {
		write(to: &writer, writesBuiltAfter: true)
	}

	/// Writes the declaration, without `builtAfter` unless `writesBuiltAfter`.
	fileprivate func write(to writer: inout BinaryWriter, writesBuiltAfter: Bool) {
		var fieldFlags = BinaryFieldFlags()
		let fieldsStart = writer.startFields()
		writer.write(property)
		writer.write(declaringType)
		writer.writeOptional(declarationLocation, flaggedIn: &fieldFlags)
		writer.writeOptional(parameterTakingType, flaggedIn: &fieldFlags)
		if writesBuiltAfter {
			writer.writeOptional(builtAfter, flaggedIn: &fieldFlags)
		}
		writer.write(reason)
		fieldFlags.append(isBoundFromCallersArgument)
		fieldFlags.append(isBuildableAboveSeam)
		writer.write(labelsHeldAboveSeam)
		writer.write(sharedPlacesInTree)
		fieldFlags.append(holdsPlaceFilledElsewhere)
		fieldFlags.append(isHandedOn)
		writer.finishFields(fieldFlags, startingAt: fieldsStart)
	}

	private var sharedPlacesInTree: BinarySharedList<SeamSignature.Hole.Site> {
		BinarySharedList(placesInTree)
	}
}

// A place's list of the declarations bound after it is a sibling place's list less the declarations between the two,
// but for `builtAfter`, which names the place itself: so the declarations are written without it, as a difference from
// another place's (`BinaryWriter.writeDifference(of:in:)`), and `builtAfter` after them as runs of equal values: none
// for the place itself, and the place for every declaration after it.
extension SeamSignature.Hole.UncarriedDeclaration {
	/// The declaration built after `builtAfter`.
	private func with(builtAfter: Property?) -> Self {
		Self(
			storing: property,
			declaringType: declaringType,
			declarationLocation: declarationLocation,
			parameterTakingType: parameterTakingType,
			builtAfter: builtAfter,
			reason: reason,
			isBoundFromCallersArgument: isBoundFromCallersArgument,
			isBuildableAboveSeam: isBuildableAboveSeam,
			labelsHeldAboveSeam: labelsHeldAboveSeam,
			placesInTree: placesInTree,
			holdsPlaceFilledElsewhere: holdsPlaceFilledElsewhere,
			isHandedOn: isHandedOn,
		)
	}

	/// Writes `declarations` as ``listReadAsDifference(from:)`` reads them.
	static func writeAsDifference(_ declarations: [Self], to writer: inout BinaryWriter) {
		guard writer.sharesSignatureValues else {
			writer.write(declarations)
			return
		}
		writer.writeDifference(of: declarations, in: .uncarriedDeclarations) { declaration, writer in
			declaration.write(to: &writer, writesBuiltAfter: false)
		}
		writeBuiltAfter(of: declarations, to: &writer)
	}

	/// Writes `builtAfter` of `declarations` as runs, as ``runsOfBuiltAfter(count:from:)`` reads them.
	fileprivate static func writeBuiltAfter(of declarations: [Self], to writer: inout BinaryWriter) {
		// Two values are the same when they are written as the same bytes: a property's `==` ignores `any`.
		var runs = [(length: UInt64, encoding: [UInt8], builtAfter: Property?)]()
		for declaration in declarations {
			var valueWriter = BinaryWriter.writingStringsInline()
			valueWriter.write(declaration.builtAfter)
			if let last = runs.last, last.encoding == valueWriter.bytes {
				runs[runs.count - 1].length += 1
			} else {
				runs.append((1, valueWriter.bytes, declaration.builtAfter))
			}
		}
		// The declarations after the last run written hold none, as every declaration of a seam with one place.
		if let last = runs.last, last.builtAfter == nil {
			runs.removeLast()
		}
		writer.writeUnsigned(UInt64(runs.count))
		for run in runs {
			writer.writeUnsigned(run.length)
			writer.write(run.builtAfter)
		}
	}

	/// Reads a place's declarations: the declarations without `builtAfter`, as a difference from another place's
	/// (``BinaryWriter/writeDifference(of:in:)``), and then `builtAfter` as runs, each a count of declarations and the
	/// value they hold, the declarations after the last run holding none. Outside a signature's shared values, the
	/// declarations as any list.
	static func listReadAsDifference(from reader: inout BinaryReader) throws(BinaryDecodingError) -> [Self] {
		guard reader.sharesSignatureValues else {
			return try reader.read()
		}
		return try reader.readDifference(in: .uncarriedDeclarations) { reader throws(BinaryDecodingError) in
			try Self(readingFrom: &reader, readsBuiltAfter: false)
		} readingSuffix: { reader, declarations throws(BinaryDecodingError) in
			try runsOfBuiltAfter(count: declarations.count, from: &reader)
		} applying: { runs, declarations in
			var runs = runs
			setBuiltAfter(in: &declarations, from: &runs)
		}
	}

	/// What the declarations of a list, or of several one after another, are built after: runs of equal values, the first of
	/// them next. The declarations after the last run hold none.
	fileprivate struct RunsOfBuiltAfter {
		var runs: ArraySlice<(length: Int, builtAfter: Property?)>

		mutating func next() -> Property? {
			while let run = runs.first, run.length == 0 {
				runs.removeFirst()
			}
			guard let run = runs.first else { return nil }
			runs[runs.startIndex].length -= 1
			return run.builtAfter
		}
	}

	/// Reads the runs of `count` declarations, which ``writeBuiltAfter(of:to:)`` wrote.
	fileprivate static func runsOfBuiltAfter(count: Int, from reader: inout BinaryReader) throws(BinaryDecodingError) -> RunsOfBuiltAfter {
		var runs = [(length: Int, builtAfter: Property?)]()
		var declarationsInRuns = 0
		for _ in try 0..<reader.readCount() {
			let lengthOffset = reader.offset
			let length = try reader.readUnsigned()
			let builtAfter = try reader.read() as Property?
			guard length <= UInt64(count - declarationsInRuns) else {
				throw .countExceedsRemainingBytes(count: length, offset: lengthOffset)
			}
			runs.append((Int(length), builtAfter))
			declarationsInRuns += Int(length)
		}
		return RunsOfBuiltAfter(runs: runs[...])
	}

	/// Sets `builtAfter` of every declaration, since each came from another place's list, but of one that holds none and is
	/// to hold none: a list none of whose declarations is built after a place stays the storage it was read as.
	fileprivate static func setBuiltAfter(in declarations: inout [Self], from runs: inout RunsOfBuiltAfter) {
		for index in declarations.indices {
			let builtAfter = runs.next()
			if builtAfter != nil || declarations[index].builtAfter != nil {
				declarations[index] = declarations[index].with(builtAfter: builtAfter)
			}
		}
	}
}

extension SeamSignature.Hole.UncarriedDeclaration.AliasOrigin: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("fulfillingProperty", \.fulfillingProperty),
				BinaryLayoutField("isSeams", \.isSeams),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			fulfillingProperty: reader.read(),
			isSeams: reader.read(),
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(fulfillingProperty)
		writer.write(isSeams)
	}
}

extension SeamSignature.Hole.UncarriedDeclaration.CycleParameterOrigin: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("takingType", \.takingType),
				BinaryLayoutField("property", \.property),
				BinaryLayoutField("declaringType", \.declaringType),
				BinaryLayoutField("declarationLocation", \.declarationLocation),
				BinaryLayoutField("isForwarded", \.isForwarded),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			takingType: reader.read(),
			property: reader.read(),
			declaringType: reader.read(),
			declarationLocation: reader.read() as Dependency.DeclarationLocation?,
			isForwarded: reader.read(),
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(takingType)
		writer.write(property)
		writer.write(declaringType)
		writer.write(declarationLocation)
		writer.write(isForwarded)
	}
}

extension SeamSignature.Hole.UncarriedDeclaration.PresentedPlace: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("seamType", \.seamType),
				BinaryLayoutField("ownerType", \.ownerType),
				BinaryLayoutField("property", \.property),
				BinaryLayoutField("instantiatedType", \.instantiatedType),
				BinaryLayoutField("builderLabel", \.builderLabel),
				BinaryLayoutField("caseName", \.caseName),
				BinaryLayoutField("isBuiltBySendableBuilder", \.isBuiltBySendableBuilder),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			storing: reader.read(),
			ownerType: reader.read(),
			property: reader.read(),
			instantiatedType: reader.read(),
			builderLabel: reader.read(),
			caseName: reader.read() as String?,
			isBuiltBySendableBuilder: reader.read(),
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(seamType)
		writer.write(ownerType)
		writer.write(property)
		writer.write(instantiatedType)
		writer.write(builderLabel)
		writer.write(caseName)
		writer.write(isBuiltBySendableBuilder)
	}
}

extension SeamSignature.Hole.CycleReentryDeclaration: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("property", \.property),
				BinaryLayoutField("declaringType", \.declaringType),
				BinaryLayoutField("declarationLocation", \.declarationLocation),
				BinaryLayoutField("parameterTakingType", \.parameterTakingType),
				BinaryLayoutField("closedOnProperty", \.closedOnProperty),
				BinaryLayoutField("closedOnBuiltType", \.closedOnBuiltType),
				BinaryLayoutField("closedOnDeclaringType", \.closedOnDeclaringType),
				BinaryLayoutField("reenteringType", \.reenteringType),
				BinaryLayoutField("calledSeamType", \.calledSeamType),
				BinaryLayoutField("placeIsInFurtherSendableFunction", \.placeIsInFurtherSendableFunction),
				BinaryLayoutField("isHandedToOptionalReads", \.isHandedToOptionalReads),
			],
			unwrittenProperties: ["isToldByCalledType"],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			property: reader.read(),
			declaringType: reader.read(),
			declarationLocation: reader.read() as Dependency.DeclarationLocation?,
			parameterTakingType: reader.read() as TypeDescription?,
			closedOnProperty: reader.read(),
			closedOnBuiltType: reader.read(),
			closedOnDeclaringType: reader.read(),
			reenteringType: reader.read(),
			calledSeamType: reader.read() as TypeDescription?,
			placeIsInFurtherSendableFunction: reader.read(),
			isHandedToOptionalReads: reader.read(),
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(property)
		writer.write(declaringType)
		writer.write(declarationLocation)
		writer.write(parameterTakingType)
		writer.write(closedOnProperty)
		writer.write(closedOnBuiltType)
		writer.write(closedOnDeclaringType)
		writer.write(reenteringType)
		writer.write(calledSeamType)
		writer.write(placeIsInFurtherSendableFunction)
		writer.write(isHandedToOptionalReads)
	}
}

extension SeamSignature.Hole.ReenteringCallDeclaration: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("property", \.property),
				BinaryLayoutField("declaringType", \.declaringType),
				BinaryLayoutField("declarationLocation", \.declarationLocation),
				BinaryLayoutField("pathPlace", \.pathPlace),
				BinaryLayoutField("callingType", \.callingType),
				BinaryLayoutField("callProperty", \.callProperty),
				BinaryLayoutField("canBeDeclaredBeforeCall", \.canBeDeclaredBeforeCall),
				BinaryLayoutField("calledSeam", \.calledSeam),
				BinaryLayoutField("reenteredPlace", \.reenteredPlace),
				BinaryLayoutField("reenteredSeamModule", \.reenteredSeamModule),
				BinaryLayoutField("fillingModule", \.fillingModule),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			property: reader.read(),
			declaringType: reader.read(),
			declarationLocation: reader.read() as Dependency.DeclarationLocation?,
			pathPlace: reader.read(),
			callingType: reader.read(),
			callProperty: reader.read(),
			canBeDeclaredBeforeCall: reader.read(),
			calledSeam: reader.read(),
			reenteredPlace: reader.read(),
			reenteredSeamModule: reader.read(),
			fillingModule: reader.read(),
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(property)
		writer.write(declaringType)
		writer.write(declarationLocation)
		writer.write(pathPlace)
		writer.write(callingType)
		writer.write(callProperty)
		writer.write(canBeDeclaredBeforeCall)
		writer.write(calledSeam)
		writer.write(reenteredPlace)
		writer.write(reenteredSeamModule)
		writer.write(fillingModule)
	}
}

extension SeamSignature.Hole.FieldOfReenteringPlace: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("field", \.field),
				BinaryLayoutField("reenteringPlace", \.reenteringPlace),
				BinaryLayoutField("callProperty", \.callProperty),
				BinaryLayoutField("calledSeam", \.calledSeam),
				BinaryLayoutField("isBehindSendableFunction", \.isBehindSendableFunction),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			field: reader.read(),
			reenteringPlace: reader.read(),
			callProperty: reader.read(),
			calledSeam: reader.read(),
			isBehindSendableFunction: reader.read(),
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(field)
		writer.write(reenteringPlace)
		writer.write(callProperty)
		writer.write(calledSeam)
		writer.write(isBehindSendableFunction)
	}
}

extension SeamSignature.Hole.ReenteringPlaceField: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("carried", \.carried),
				BinaryLayoutField("reenteredPlace", \.reenteredPlace),
				BinaryLayoutField("reenteredSeamModule", \.reenteredSeamModule),
				BinaryLayoutField("fillingModule", \.fillingModule),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			carried: reader.read(),
			reenteredPlace: reader.read(),
			reenteredSeamModule: reader.read(),
			fillingModule: reader.read(),
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(carried)
		writer.write(reenteredPlace)
		writer.write(reenteredSeamModule)
		writer.write(fillingModule)
	}
}

extension SeamSignature.Hole.DeclarationHiddenByField: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("property", \.property),
				BinaryLayoutField("declaringType", \.declaringType),
				BinaryLayoutField("declarationLocation", \.declarationLocation),
				BinaryLayoutField("calledSeam", \.calledSeam),
				BinaryLayoutField("receivingSeam", \.receivingSeam),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			property: reader.read(),
			declaringType: reader.read(),
			declarationLocation: reader.read() as Dependency.DeclarationLocation?,
			calledSeam: reader.read(),
			receivingSeam: reader.read(),
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(property)
		writer.write(declaringType)
		writer.write(declarationLocation)
		writer.write(calledSeam)
		writer.write(receivingSeam)
	}
}

extension SeamSignature.Hole.FactsOfOtherWay: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("label", \.label),
				BinaryLayoutField("fields", \.fields),
				BinaryLayoutField("uncarriedDeclarations", \.uncarriedDeclarations),
				BinaryLayoutField("cycleReentryDeclarations", \.cycleReentryDeclarations),
				BinaryLayoutField("reenteringCallDeclarations", \.reenteringCallDeclarations),
				BinaryLayoutField("reenteringPlaceFields", \.reenteringPlaceFields),
				BinaryLayoutField("declarationsHiddenByFields", \.declarationsHiddenByFields),
				BinaryLayoutField("typesTakingParameters", \.typesTakingParameters),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(readingFrom: &reader, uncarriedDeclarations: { reader throws(BinaryDecodingError) in try reader.read() })
	}

	/// Reads the facts, their uncarried declarations as `uncarriedDeclarations` reads them.
	private init(readingFrom reader: inout BinaryReader, uncarriedDeclarations: (inout BinaryReader) throws(BinaryDecodingError) -> [SeamSignature.Hole.UncarriedDeclaration]) throws(BinaryDecodingError) {
		try self.init(
			label: reader.read(),
			fields: reader.read(),
			uncarriedDeclarations: uncarriedDeclarations(&reader),
			cycleReentryDeclarations: reader.read(),
			reenteringCallDeclarations: reader.read(),
			reenteringPlaceFields: reader.read(),
			declarationsHiddenByFields: reader.read(),
			typesTakingParameters: reader.read(),
		)
	}

	func write(to writer: inout BinaryWriter) {
		write(to: &writer, writesBuiltAfter: true)
	}

	/// Writes the facts, their uncarried declarations without `builtAfter` unless `writesBuiltAfter`.
	private func write(to writer: inout BinaryWriter, writesBuiltAfter: Bool) {
		writer.write(label)
		writer.write(fields)
		writer.writeUnsigned(UInt64(uncarriedDeclarations.count))
		for declaration in uncarriedDeclarations {
			declaration.write(to: &writer, writesBuiltAfter: writesBuiltAfter)
		}
		writer.write(cycleReentryDeclarations)
		writer.write(reenteringCallDeclarations)
		writer.write(reenteringPlaceFields)
		writer.write(declarationsHiddenByFields)
		writer.write(typesTakingParameters)
	}
}

// The other ways to the places of one type tell nearly the same facts, as the places' own lists do: so they are written as
// a difference from another place's, and `builtAfter`, which names the place itself, after them.
extension SeamSignature.Hole.FactsOfOtherWay {
	/// Writes `facts`, a place's, as ``listReadAsDifference(from:)`` reads them.
	static func writeAsDifference(_ facts: [Self], to writer: inout BinaryWriter) {
		guard writer.sharesSignatureValues else {
			writer.write(facts)
			return
		}
		writer.writeDifference(of: facts, in: .factsOfOtherWays) { facts, writer in
			facts.write(to: &writer, writesBuiltAfter: false)
		}
		SeamSignature.Hole.UncarriedDeclaration.writeBuiltAfter(of: facts.flatMap(\.uncarriedDeclarations), to: &writer)
	}

	/// Reads the facts of a place's other ways, each without `builtAfter`, as a difference from another place's
	/// (``BinaryWriter/writeDifference(of:in:)``), and then `builtAfter` of all their uncarried declarations as runs. Outside
	/// a signature's shared values, the facts as any list.
	static func listReadAsDifference(from reader: inout BinaryReader) throws(BinaryDecodingError) -> [Self] {
		guard reader.sharesSignatureValues else {
			return try reader.read()
		}
		return try reader.readDifference(in: .factsOfOtherWays) { reader throws(BinaryDecodingError) in
			try Self(readingFrom: &reader) { reader throws(BinaryDecodingError) in
				var declarations = [SeamSignature.Hole.UncarriedDeclaration]()
				for _ in try 0..<reader.readCount() {
					try declarations.append(SeamSignature.Hole.UncarriedDeclaration(readingFrom: &reader, readsBuiltAfter: false))
				}
				return declarations
			}
		} readingSuffix: { reader, facts throws(BinaryDecodingError) in
			try SeamSignature.Hole.UncarriedDeclaration.runsOfBuiltAfter(count: facts.reduce(0) { $0 + $1.uncarriedDeclarations.count }, from: &reader)
		} applying: { runs, facts in
			var runs = runs
			for index in facts.indices where !facts[index].uncarriedDeclarations.isEmpty {
				SeamSignature.Hole.UncarriedDeclaration.setBuiltAfter(in: &facts[index].uncarriedDeclarations, from: &runs)
			}
		}
	}
}

extension SeamSignature.Hole.PathType: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("type", \.type),
				BinaryLayoutField("moduleName", \.moduleName),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			type: reader.read(),
			moduleName: reader.read() as String?,
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(type)
		writer.write(moduleName)
	}
}

extension SeamSignature.Hole: BinarySchemaMember {
	static let writesFieldFlags = true

	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("ownerType", \.ownerType),
				BinaryLayoutField("declaringModuleNames", \.declaringModuleNames),
				BinaryLayoutField("property", \.property),
				BinaryLayoutField("instantiatedType", \.instantiatedType),
				BinaryLayoutField("declarationLocation", \.declarationLocation),
				BinaryLayoutField("erasedToConcreteExistential", \.erasedToConcreteExistential),
				BinaryLayoutField("sitePath", \.sitePath),
				BinaryLayoutField("declaredSitePath", \.declaredSitePath),
				BinaryLayoutField("fillPropertyStack", \.fillPropertyStack),
				BinaryLayoutField("fillConcreteTypeStack", \.fillConcreteTypeStack),
				BinaryLayoutField("builderLabel", \.builderLabel),
				BinaryLayoutField("narrowerTierBuilderLabels", \.narrowerTierBuilderLabels),
				BinaryLayoutField("internalName", \.internalName),
				BinaryLayoutField("scopeSeamType", \.scopeSeamType),
				BinaryLayoutField("scopeSeamModule", \.scopeSeamModule),
				BinaryLayoutField("typesToOwner", \.typesToOwner),
				BinaryLayoutField("scopeTypeName", \.scopeTypeName),
				BinaryLayoutField("enumPlace", \.enumPlace),
				BinaryLayoutField("wrapperFunctionName", \.wrapperFunctionName),
				BinaryLayoutField("fields", \.fields),
				BinaryLayoutField("tierAccess", \.tierAccess),
				BinaryLayoutField("accessCause", \.accessCause),
				BinaryLayoutField("uncarriedDeclarations", \.uncarriedDeclarations),
				BinaryLayoutField("cycleReentryDeclarations", absentWhenEmpty: \.cycleReentryDeclarations),
				BinaryLayoutField("reenteringCallDeclarations", absentWhenEmpty: \.reenteringCallDeclarations),
				BinaryLayoutField("reenteringPlaceFields", absentWhenEmpty: \.reenteringPlaceFields),
				BinaryLayoutField("declarationsHiddenByFields", absentWhenEmpty: \.declarationsHiddenByFields),
				BinaryLayoutField("factsOfOtherWays", absentWhenEmpty: \.factsOfOtherWays),
				BinaryLayoutField("hidesWayWithoutValue", \.hidesWayWithoutValue),
				BinaryLayoutField("innerSeamType", \.innerSeamType),
				BinaryLayoutField("passedUpRoute", absentWhenEmpty: \.passedUpRoute),
				BinaryLayoutField("isSendable", \.isSendable),
			],
			unwrittenProperties: ["typesTakingParametersOnThisWay", "waysFromOtherRoot", "sitesOfOtherPlaces", "declarationsOnOtherWays"],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		var fieldFlags = try reader.readFieldFlags()
		try self.init(
			storing: reader.read(),
			declaringModuleNames: reader.read(),
			property: reader.read(),
			instantiatedType: reader.read(),
			declarationLocation: reader.readOptional(flaggedIn: &fieldFlags) as Dependency.DeclarationLocation?,
			erasedToConcreteExistential: fieldFlags.next(),
			sitePath: reader.read(),
			declaredSitePath: reader.read(),
			fillPropertyStack: reader.read(),
			fillConcreteTypeStack: reader.read(),
			builderLabel: reader.read(),
			narrowerTierBuilderLabels: reader.read(),
			internalName: reader.read(),
			scopeSeamType: reader.read(),
			scopeSeamModule: reader.read(),
			typesToOwner: reader.read(),
			scopeTypeName: reader.read(),
			enumPlace: reader.readOptional(flaggedIn: &fieldFlags) as SeamSignature.Hole.EnumPlace?,
			wrapperFunctionName: reader.readOptional(flaggedIn: &fieldFlags) as String?,
			fields: reader.readDifference(in: .fields),
			tierAccess: reader.read(),
			accessCause: reader.readOptional(flaggedIn: &fieldFlags) as TypeAccessProof.Cause?,
			uncarriedDeclarations: SeamSignature.Hole.UncarriedDeclaration.listReadAsDifference(from: &reader),
			cycleReentryDeclarations: reader.readAbsentWhenEmpty(flaggedIn: &fieldFlags),
			reenteringCallDeclarations: reader.readAbsentWhenEmpty(flaggedIn: &fieldFlags),
			reenteringPlaceFields: reader.readAbsentWhenEmpty(flaggedIn: &fieldFlags),
			declarationsHiddenByFields: reader.readAbsentWhenEmpty(flaggedIn: &fieldFlags),
			factsOfOtherWays: fieldFlags.next() ? SeamSignature.Hole.FactsOfOtherWay.listReadAsDifference(from: &reader) : [],
			hidesWayWithoutValue: fieldFlags.next(),
			innerSeamType: reader.readOptional(flaggedIn: &fieldFlags) as TypeDescription?,
			passedUpRoute: reader.readAbsentWhenEmpty(flaggedIn: &fieldFlags),
			isSendable: fieldFlags.next(),
		)
		try fieldFlags.finish()
	}

	func write(to writer: inout BinaryWriter) {
		var fieldFlags = BinaryFieldFlags()
		let fieldsStart = writer.startFields()
		writer.write(ownerType)
		writer.write(declaringModuleNames)
		writer.write(property)
		writer.write(instantiatedType)
		writer.writeOptional(declarationLocation, flaggedIn: &fieldFlags)
		fieldFlags.append(erasedToConcreteExistential)
		writer.write(sitePath)
		writer.write(declaredSitePath)
		writer.write(fillPropertyStack)
		writer.write(fillConcreteTypeStack)
		writer.write(builderLabel)
		writer.write(narrowerTierBuilderLabels)
		writer.write(internalName)
		writer.write(scopeSeamType)
		writer.write(scopeSeamModule)
		writer.write(typesToOwner)
		writer.write(scopeTypeName)
		writer.writeOptional(enumPlace, flaggedIn: &fieldFlags)
		writer.writeOptional(wrapperFunctionName, flaggedIn: &fieldFlags)
		writer.writeDifference(of: fields, in: .fields)
		writer.write(tierAccess)
		writer.writeOptional(accessCause, flaggedIn: &fieldFlags)
		SeamSignature.Hole.UncarriedDeclaration.writeAsDifference(uncarriedDeclarations, to: &writer)
		writer.writeAbsentWhenEmpty(cycleReentryDeclarations, flaggedIn: &fieldFlags)
		writer.writeAbsentWhenEmpty(reenteringCallDeclarations, flaggedIn: &fieldFlags)
		writer.writeAbsentWhenEmpty(reenteringPlaceFields, flaggedIn: &fieldFlags)
		writer.writeAbsentWhenEmpty(declarationsHiddenByFields, flaggedIn: &fieldFlags)
		fieldFlags.append(!factsOfOtherWays.isEmpty)
		if !factsOfOtherWays.isEmpty {
			SeamSignature.Hole.FactsOfOtherWay.writeAsDifference(factsOfOtherWays, to: &writer)
		}
		fieldFlags.append(hidesWayWithoutValue)
		writer.writeOptional(innerSeamType, flaggedIn: &fieldFlags)
		writer.writeAbsentWhenEmpty(passedUpRoute, flaggedIn: &fieldFlags)
		fieldFlags.append(isSendable)
		writer.finishFields(fieldFlags, startingAt: fieldsStart)
	}
}

extension SeamSignature.Hole.EnumPlace: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("enumTypeName", \.enumTypeName),
				BinaryLayoutField("levelKey", \.levelKey),
				BinaryLayoutField("rootEnumTypeName", \.rootEnumTypeName),
				BinaryLayoutField("caseName", \.caseName),
				BinaryLayoutField("valuesTypeName", \.valuesTypeName),
				BinaryLayoutField("memberValuesTypeName", \.memberValuesTypeName),
				BinaryLayoutField("isBuiltBySendableBuilder", \.isBuiltBySendableBuilder),
				BinaryLayoutField("route", \.route),
				BinaryLayoutField("values", \.values),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			nestedByTypeIn: reader.read(),
			levelKey: reader.read(),
			rootEnumTypeName: reader.read() as String?,
			caseName: reader.read(),
			valuesTypeName: reader.read() as String?,
			memberValuesTypeName: reader.read() as String?,
			isBuiltBySendableBuilder: reader.read(),
			route: reader.read(),
			values: reader.readDifference(in: .fields),
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(enumTypeName)
		writer.write(levelKey)
		writer.write(rootEnumTypeName)
		writer.write(caseName)
		writer.write(valuesTypeName)
		writer.write(memberValuesTypeName)
		writer.write(isBuiltBySendableBuilder)
		writer.write(route)
		writer.writeDifference(of: values, in: .fields)
	}
}

extension SeamSignature.Hole.RouteStep: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("caseName", \.caseName),
				BinaryLayoutField("values", \.values),
				BinaryLayoutField("innerScope", \.innerScope),
				BinaryLayoutField("leadsIntoFill", \.leadsIntoFill),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			caseName: reader.read(),
			values: reader.read() as SeamSignature.Hole.RouteStep.Values?,
			innerScope: reader.read() as SeamSignature.Hole.RouteStep.InnerScope?,
			leadsIntoFill: reader.read(),
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(caseName)
		writer.write(values)
		writer.write(innerScope)
		writer.write(leadsIntoFill)
	}
}

extension SeamSignature.Hole.RouteStep.Values: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("bindingName", \.bindingName),
				BinaryLayoutField("type", \.type),
				BinaryLayoutField("fields", \.fields),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			bindingName: reader.read(),
			type: reader.read(),
			fields: reader.read(),
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(bindingName)
		writer.write(type)
		writer.write(fields)
	}
}

extension SeamSignature.Hole.RouteStep.InnerScope: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("callPathLength", \.callPathLength),
				BinaryLayoutField("innerKey", \.innerKey),
				BinaryLayoutField("enumType", \.enumType),
				BinaryLayoutField("builderLabel", \.builderLabel),
				BinaryLayoutField("name", \.name),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			callPathLength: reader.read(),
			innerKey: reader.read(),
			enumType: reader.read(),
			builderLabel: reader.read(),
			name: reader.read(),
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(callPathLength)
		writer.write(innerKey)
		writer.write(enumType)
		writer.write(builderLabel)
		writer.write(name)
	}
}

extension SeamSignature.Hole.DeclaredProperty: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("property", \.property),
				BinaryLayoutField("declaringType", \.declaringType),
				BinaryLayoutField("declarationLocation", \.declarationLocation),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			property: reader.read(),
			declaringType: reader.read() as TypeDescription?,
			declarationLocation: reader.read() as Dependency.DeclarationLocation?,
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(property)
		writer.write(declaringType)
		writer.write(declarationLocation)
	}
}

extension SeamSignature.Hole.Site: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("seamType", \.seamType),
				BinaryLayoutField("path", \.sharedPath),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			seamType: reader.read(),
			path: (reader.read() as BinaryShared<[Property]>).value,
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(seamType)
		writer.write(sharedPath)
	}

	/// The lists of the places beneath the types of a chain name one place each in full, so its path is written once.
	private var sharedPath: BinaryShared<[Property]> {
		BinaryShared(path)
	}
}

extension SeamSignature.HoleType: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("instantiatedType", \.instantiatedType),
				BinaryLayoutField("builtType", \.builtType),
			],
			unwrittenProperties: ["hashOfTypes"],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			instantiatedType: reader.read(),
			builtType: reader.read(),
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(instantiatedType)
		writer.write(builtType)
	}
}

extension SeamSignature.ScopeEnum: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("key", \.key),
				BinaryLayoutField("moduleNameOfSeamTypeAlias", \.moduleNameOfSeamTypeAlias),
				BinaryLayoutField("typeName", \.typeName),
				BinaryLayoutField("rootTypeName", \.rootTypeName),
				BinaryLayoutField("builderLabel", \.builderLabel),
				BinaryLayoutField("cases", \.cases),
				BinaryLayoutField("describesActor", \.describesActor),
				BinaryLayoutField("takesValuesPositionally", \.takesValuesPositionally),
			],
			unwrittenProperties: ["seamTypeAliasName", "labelsWithheld"],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			key: reader.read(),
			moduleNameOfSeamTypeAlias: reader.read() as String?,
			typeName: reader.read(),
			rootTypeName: reader.read() as String?,
			builderLabel: reader.read(),
			cases: reader.read(),
			describesActor: reader.read(),
			takesValuesPositionally: reader.read(),
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(key)
		writer.write(moduleNameOfSeamTypeAlias)
		writer.write(typeName)
		writer.write(rootTypeName)
		writer.write(builderLabel)
		writer.write(cases)
		writer.write(describesActor)
		writer.write(takesValuesPositionally)
	}
}

extension SeamSignature.ScopeEnum.Key: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("seamType", \.seamType),
				BinaryLayoutField("holeType", \.holeType),
				BinaryLayoutField("isSendable", \.isSendable),
				BinaryLayoutField("describedType", \.describedType),
			],
			unwrittenProperties: ["storage"],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			seamType: reader.read(),
			holeType: reader.read(),
			isSendable: reader.read(),
			describedType: reader.read() as TypeDescription?,
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(seamType)
		writer.write(holeType)
		writer.write(isSendable)
		writer.write(describedType)
	}
}

extension SeamSignature.ScopeEnum.Values: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("typeName", \.typeName),
				BinaryLayoutField("fields", \.fields),
				BinaryLayoutField("labelsBoundLater", \.labelsBoundLater),
				BinaryLayoutField("runs", \.runs),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			typeName: reader.read(),
			fields: reader.readDifference(in: .fields),
			labelsBoundLater: Set(reader.readDifference(in: .labelsBoundLater) as [String]),
			runs: reader.readDifference(in: .runsOfValues),
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(typeName)
		writer.writeDifference(of: fields, in: .fields)
		writer.writeDifference(of: labelsBoundLater.sorted(), in: .labelsBoundLater)
		writer.writeDifference(of: runs, in: .runsOfValues)
	}
}

extension SeamSignature.ScopeEnum.ValuesRun: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("end", \.end),
				BinaryLayoutField("typeName", \.typeName),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			end: reader.read(),
			typeName: reader.read(),
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(end)
		writer.write(typeName)
	}
}

extension SeamSignature.ScopeEnum.Case: BinarySchemaMember {
	static let writesFieldFlags = true

	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("name", \.name),
				BinaryLayoutField("kind", \.kind),
				BinaryLayoutField("values", \.values),
				BinaryLayoutField("memberValuesTypeName", \.memberValuesTypeName),
				BinaryLayoutField("fillsPlaceNeverAskedForBefore", \.fillsPlaceNeverAskedForBefore),
				BinaryLayoutField("isLevelSentToActor", \.isLevelSentToActor),
				BinaryLayoutField("isLevelInPlaceTakenByActor", \.isLevelInPlaceTakenByActor),
				BinaryLayoutField("labelBeingMade", \.labelBeingMade),
				BinaryLayoutField("labelsOfSharedLazyValues", absentWhenEmpty: \.labelsOfSharedLazyValues),
			],
			unwrittenProperties: ["isLevelOfLoopTakenByActor", "property"],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		var fieldFlags = try reader.readFieldFlags()
		try self.init(
			storing: reader.read(),
			kind: reader.read(),
			values: reader.readOptional(flaggedIn: &fieldFlags) as SeamSignature.ScopeEnum.Values?,
			memberValuesTypeName: reader.readOptional(flaggedIn: &fieldFlags) as String?,
			fillsPlaceNeverAskedForBefore: fieldFlags.next(),
		)
		isLevelSentToActor = try fieldFlags.next()
		isLevelInPlaceTakenByActor = try fieldFlags.next()
		labelBeingMade = try reader.readOptional(flaggedIn: &fieldFlags) as String?
		labelsOfSharedLazyValues = try reader.readAbsentWhenEmpty(flaggedIn: &fieldFlags)
		try fieldFlags.finish()
	}

	func write(to writer: inout BinaryWriter) {
		var fieldFlags = BinaryFieldFlags()
		let fieldsStart = writer.startFields()
		writer.write(name)
		writer.write(kind)
		writer.writeOptional(values, flaggedIn: &fieldFlags)
		writer.writeOptional(memberValuesTypeName, flaggedIn: &fieldFlags)
		fieldFlags.append(fillsPlaceNeverAskedForBefore)
		fieldFlags.append(isLevelSentToActor)
		fieldFlags.append(isLevelInPlaceTakenByActor)
		writer.writeOptional(labelBeingMade, flaggedIn: &fieldFlags)
		writer.writeAbsentWhenEmpty(labelsOfSharedLazyValues, flaggedIn: &fieldFlags)
		writer.finishFields(fieldFlags, startingAt: fieldsStart)
	}
}

extension SeamSignature.Builder: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("enumKey", \.enumKey),
				BinaryLayoutField("label", \.label),
				BinaryLayoutField("internalName", \.internalName),
				BinaryLayoutField("parameterType", \.parameterType),
				BinaryLayoutField("readableParameterType", \.readableParameterType),
				BinaryLayoutField("takesBuilderStruct", \.takesBuilderStruct),
				BinaryLayoutField("tierAccess", \.tierAccess),
				BinaryLayoutField("accessCause", \.accessCause),
				BinaryLayoutField("narrowingInnerSeam", \.narrowingInnerSeam),
				BinaryLayoutField("narrowerTierLabels", \.narrowerTierLabels),
				BinaryLayoutField("leadsOnlyThroughFulfillersLevels", \.leadsOnlyThroughFulfillersLevels),
			],
			// The initializer derives it from `parameterType`.
			unwrittenProperties: ["parameterTypeWithoutAny"],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			enumKey: reader.read(),
			label: reader.read(),
			internalName: reader.read(),
			parameterType: reader.read(),
			readableParameterType: reader.read(),
			takesBuilderStruct: reader.read(),
			tierAccess: reader.read(),
			accessCause: reader.read() as TypeAccessProof.Cause?,
			narrowingInnerSeam: reader.read() as TypeDescription?,
			narrowerTierLabels: reader.read(),
			leadsOnlyThroughFulfillersLevels: reader.read(),
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(enumKey)
		writer.write(label)
		writer.write(internalName)
		writer.write(parameterType)
		writer.write(readableParameterType)
		writer.write(takesBuilderStruct)
		writer.write(tierAccess)
		writer.write(accessCause)
		writer.write(narrowingInnerSeam)
		writer.write(narrowerTierLabels)
		writer.write(leadsOnlyThroughFulfillersLevels)
	}
}

extension TypeAccessProof.Prover: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("carrier", \.carrier),
				BinaryLayoutField("member", \.member),
				BinaryLayoutField("argumentLabels", \.argumentLabels),
				BinaryLayoutField("level", \.level),
				BinaryLayoutField("location", \.location),
				BinaryLayoutField("cap", \.cap),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			carrier: reader.read(),
			member: reader.read(),
			argumentLabels: reader.read(),
			level: reader.read(),
			location: reader.read() as Dependency.DeclarationLocation?,
			cap: reader.read() as TypeAccessProof.Cause?,
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(carrier)
		writer.write(member)
		writer.write(argumentLabels)
		writer.write(level)
		writer.write(location)
		writer.write(cap)
	}
}

extension ModuleIdentity: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("moduleName", \.moduleName),
				BinaryLayoutField("packageName", \.packageName),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(
			moduleName: reader.read() as String?,
			packageName: reader.read() as String?,
		)
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(moduleName)
		writer.write(packageName)
	}
}

extension SeamSignature.Parameter.Deferral: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.enumeration(writtenAs: Tag.self) { tag in
			switch tag {
			case .none: []
			case .deferred: [.init("isSendable", Bool.self)]
			}
		}
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		self = switch try reader.readTag() as Tag {
		case .none:
			.none
		case .deferred:
			try .deferred(isSendable: reader.read())
		}
	}

	func write(to writer: inout BinaryWriter) {
		switch self {
		case .none:
			writer.writeTag(Tag.none)
		case let .deferred(isSendable):
			writer.writeTag(Tag.deferred)
			writer.write(isSendable)
		}
	}

	enum Tag: UInt8, BinaryTag {
		case none
		case deferred
	}
}

extension SeamSignature.Hole.UncarriedDeclaration.Reason: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.enumeration(writtenAs: Tag.self) { tag in
			switch tag {
			case .receivesPathScopeOnlyIfAvailable: [.init("type", TypeDescription.self)]
			case .requiresOtherCarrier: [.init("type", TypeDescription.self), .init("carrier", Property.self)]
			case .instantiatorBuildingSite: []
			case .other: []
			case .boundByPassingUpSeam: [.init("seam", TypeDescription.self), .init("module", ModuleIdentity.self), .init("place", SeamSignature.Hole.UncarriedDeclaration.PresentedPlace.self)]
			case .boundOutsideSendableFunction: [.init("functionProperty", Property.self), .init("function", SeamSignature.Hole.UncarriedDeclaration.SendableFunction.self), .init("isForwarded", Bool.self), .init("cycleParameter", SeamSignature.Hole.UncarriedDeclaration.CycleParameterOrigin?.self), .init("alias", SeamSignature.Hole.UncarriedDeclaration.AliasOrigin?.self)]
			case .handedByLevelsAlone: [.init("seam", TypeDescription.self), .init("place", SeamSignature.Hole.UncarriedDeclaration.PresentedPlace.self)]
			}
		}
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		if reader.sharesSignatureValues {
			self = try reader.readSharedByBytes { reader throws(BinaryDecodingError) in try Self(readingUnsharedFrom: &reader) }
		} else {
			try self.init(readingUnsharedFrom: &reader)
		}
	}

	func write(to writer: inout BinaryWriter) {
		if writer.sharesSignatureValues {
			writer.writeSharedByBytes { writeUnshared(to: &$0) }
		} else {
			writeUnshared(to: &writer)
		}
	}

	private init(readingUnsharedFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		self = switch try reader.readTag() as Tag {
		case .receivesPathScopeOnlyIfAvailable:
			try .receivesPathScopeOnlyIfAvailable(type: reader.read())
		case .requiresOtherCarrier:
			try .requiresOtherCarrier(type: reader.read(), carrier: reader.read())
		case .instantiatorBuildingSite:
			.instantiatorBuildingSite
		case .other:
			.other
		case .boundByPassingUpSeam:
			try .boundByPassingUpSeam(seam: reader.read(), module: reader.read(), place: reader.read())
		case .boundOutsideSendableFunction:
			try .boundOutsideSendableFunction(functionProperty: reader.read(), function: reader.read(), isForwarded: reader.read(), cycleParameter: reader.read() as SeamSignature.Hole.UncarriedDeclaration.CycleParameterOrigin?, alias: reader.read() as SeamSignature.Hole.UncarriedDeclaration.AliasOrigin?)
		case .handedByLevelsAlone:
			try .handedByLevelsAlone(seam: reader.read(), place: reader.read())
		}
	}

	private func writeUnshared(to writer: inout BinaryWriter) {
		switch self {
		case let .receivesPathScopeOnlyIfAvailable(type):
			writer.writeTag(Tag.receivesPathScopeOnlyIfAvailable)
			writer.write(type)
		case let .requiresOtherCarrier(type, carrier):
			writer.writeTag(Tag.requiresOtherCarrier)
			writer.write(type)
			writer.write(carrier)
		case .instantiatorBuildingSite:
			writer.writeTag(Tag.instantiatorBuildingSite)
		case .other:
			writer.writeTag(Tag.other)
		case let .boundByPassingUpSeam(seam, module, place):
			writer.writeTag(Tag.boundByPassingUpSeam)
			writer.write(seam)
			writer.write(module)
			writer.write(place)
		case let .boundOutsideSendableFunction(functionProperty, function, isForwarded, cycleParameter, alias):
			writer.writeTag(Tag.boundOutsideSendableFunction)
			writer.write(functionProperty)
			writer.write(function)
			writer.write(isForwarded)
			writer.write(cycleParameter)
			writer.write(alias)
		case let .handedByLevelsAlone(seam, place):
			writer.writeTag(Tag.handedByLevelsAlone)
			writer.write(seam)
			writer.write(place)
		}
	}

	enum Tag: UInt8, BinaryTag {
		case receivesPathScopeOnlyIfAvailable
		case requiresOtherCarrier
		case instantiatorBuildingSite
		case other
		case boundByPassingUpSeam
		case boundOutsideSendableFunction
		case handedByLevelsAlone
	}
}

extension SeamSignature.Hole.UncarriedDeclaration.SendableFunction: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.enumeration(writtenAs: Tag.self) { tag in
			switch tag {
			case .instantiator: [.init("builtType", TypeDescription.self)]
			case .sendableLazyWrapper: [.init("builtType", TypeDescription.self)]
			case .other: []
			}
		}
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		self = switch try reader.readTag() as Tag {
		case .instantiator:
			try .instantiator(builtType: reader.read())
		case .sendableLazyWrapper:
			try .sendableLazyWrapper(builtType: reader.read())
		case .other:
			.other
		}
	}

	func write(to writer: inout BinaryWriter) {
		switch self {
		case let .instantiator(builtType):
			writer.writeTag(Tag.instantiator)
			writer.write(builtType)
		case let .sendableLazyWrapper(builtType):
			writer.writeTag(Tag.sendableLazyWrapper)
			writer.write(builtType)
		case .other:
			writer.writeTag(Tag.other)
		}
	}

	enum Tag: UInt8, BinaryTag {
		case instantiator
		case sendableLazyWrapper
		case other
	}
}

extension SeamSignature.ScopeEnum.Case.Kind: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.enumeration(writtenAs: Tag.self) { tag in
			switch tag {
			case .place: [.init("sites", [SeamSignature.Hole.Site].self)]
			case .nested: [.init("enumKey", SeamSignature.ScopeEnum.Key.self), .init("enumType", TypeDescription.self), .init("isIndirect", Bool.self)]
			case .inner: [.init("enumKey", SeamSignature.ScopeEnum.Key.self), .init("enumType", TypeDescription.self), .init("isIndirect", Bool.self)]
			case .fill: [.init("innerKey", SeamSignature.ScopeEnum.Key.self), .init("innerEnumType", TypeDescription?.self), .init("enumKey", SeamSignature.ScopeEnum.Key.self), .init("enumType", TypeDescription.self), .init("isIndirect", Bool.self)]
			}
		}
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		self = switch try reader.readTag() as Tag {
		case .place:
			try .place(sites: reader.read())
		case .nested:
			try .nested(enumKey: reader.read(), enumType: reader.read(), isIndirect: reader.read())
		case .inner:
			try .inner(enumKey: reader.read(), enumType: reader.read(), isIndirect: reader.read())
		case .fill:
			try .fill(innerKey: reader.read(), innerEnumType: reader.read() as TypeDescription?, enumKey: reader.read(), enumType: reader.read(), isIndirect: reader.read())
		}
	}

	func write(to writer: inout BinaryWriter) {
		switch self {
		case let .place(sites):
			writer.writeTag(Tag.place)
			writer.write(sites)
		case let .nested(enumKey, enumType, isIndirect):
			writer.writeTag(Tag.nested)
			writer.write(enumKey)
			writer.write(enumType)
			writer.write(isIndirect)
		case let .inner(enumKey, enumType, isIndirect):
			writer.writeTag(Tag.inner)
			writer.write(enumKey)
			writer.write(enumType)
			writer.write(isIndirect)
		case let .fill(innerKey, innerEnumType, enumKey, enumType, isIndirect):
			writer.writeTag(Tag.fill)
			writer.write(innerKey)
			writer.write(innerEnumType)
			writer.write(enumKey)
			writer.write(enumType)
			writer.write(isIndirect)
		}
	}

	enum Tag: UInt8, BinaryTag {
		case place
		case nested
		case inner
		case fill
	}
}

extension TypeAccessProof.Cause: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.enumeration(writtenAs: Tag.self) { tag in
			switch tag {
			case .ownDeclaration: [.init("type", TypeDescription.self), .init("level", AccessLevel.self)]
			case .plainDeclaration: [.init("type", TypeDescription.self), .init("level", AccessLevel.self), .init("declarations", [PlainTypeDeclaration].self), .init("namesModules", Bool.self)]
			case .declarationInExtensionOfRecordedType: [.init("type", TypeDescription.self), .init("ownLevel", AccessLevel.self), .init("extendedType", TypeDescription.self), .init("extendedTypeLevel", AccessLevel.self), .init("spellsOwnLevel", Bool.self), .init("extendedTypeIsPlain", Bool.self), .init("extendedTypeDeclarations", [PlainTypeDeclaration].self), .init("extendedTypeEnclosingType", TypeDescription?.self)]
			case .declarationInExtension: [.init("type", TypeDescription.self), .init("level", AccessLevel.self), .init("extendedType", TypeDescription?.self), .init("extensionLevel", AccessLevel?.self), .init("isExtensionBased", Bool.self), .init("enclosingTypeLevel", AccessLevel?.self), .init("raisingProvers", [TypeAccessProof.Prover].self), .init("isMockOnly", Bool.self)]
			case .signatures: [.init("type", TypeDescription.self), .init("level", AccessLevel.self), .init("provers", [TypeAccessProof.Prover].self), .init("mentioningModuleName", String?.self)]
			case .unproven: [.init("type", TypeDescription.self)]
			case .enclosedBy: [.init("type", TypeDescription.self), .init("enclosingType", TypeDescription.self), .init("cause", TypeAccessProof.Cause.self)]
			}
		}
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		self = switch try reader.readTag() as Tag {
		case .ownDeclaration:
			try .ownDeclaration(type: reader.read(), level: reader.read())
		case .plainDeclaration:
			try .plainDeclaration(type: reader.read(), level: reader.read(), declarations: reader.read(), namesModules: reader.read())
		case .declarationInExtensionOfRecordedType:
			try .declarationInExtensionOfRecordedType(type: reader.read(), ownLevel: reader.read(), extendedType: reader.read(), extendedTypeLevel: reader.read(), spellsOwnLevel: reader.read(), extendedTypeIsPlain: reader.read(), extendedTypeDeclarations: reader.read(), extendedTypeEnclosingType: reader.read() as TypeDescription?)
		case .declarationInExtension:
			try .declarationInExtension(type: reader.read(), level: reader.read(), extendedType: reader.read() as TypeDescription?, extensionLevel: reader.read() as AccessLevel?, isExtensionBased: reader.read(), enclosingTypeLevel: reader.read() as AccessLevel?, raisingProvers: reader.read(), isMockOnly: reader.read())
		case .signatures:
			try .signatures(type: reader.read(), level: reader.read(), provers: reader.read(), mentioningModuleName: reader.read() as String?)
		case .unproven:
			try .unproven(type: reader.read())
		case .enclosedBy:
			try .enclosedBy(type: reader.read(), enclosingType: reader.read(), cause: reader.read())
		}
	}

	func write(to writer: inout BinaryWriter) {
		switch self {
		case let .ownDeclaration(type, level):
			writer.writeTag(Tag.ownDeclaration)
			writer.write(type)
			writer.write(level)
		case let .plainDeclaration(type, level, declarations, namesModules):
			writer.writeTag(Tag.plainDeclaration)
			writer.write(type)
			writer.write(level)
			writer.write(declarations)
			writer.write(namesModules)
		case let .declarationInExtensionOfRecordedType(type, ownLevel, extendedType, extendedTypeLevel, spellsOwnLevel, extendedTypeIsPlain, extendedTypeDeclarations, extendedTypeEnclosingType):
			writer.writeTag(Tag.declarationInExtensionOfRecordedType)
			writer.write(type)
			writer.write(ownLevel)
			writer.write(extendedType)
			writer.write(extendedTypeLevel)
			writer.write(spellsOwnLevel)
			writer.write(extendedTypeIsPlain)
			writer.write(extendedTypeDeclarations)
			writer.write(extendedTypeEnclosingType)
		case let .declarationInExtension(type, level, extendedType, extensionLevel, isExtensionBased, enclosingTypeLevel, raisingProvers, isMockOnly):
			writer.writeTag(Tag.declarationInExtension)
			writer.write(type)
			writer.write(level)
			writer.write(extendedType)
			writer.write(extensionLevel)
			writer.write(isExtensionBased)
			writer.write(enclosingTypeLevel)
			writer.write(raisingProvers)
			writer.write(isMockOnly)
		case let .signatures(type, level, provers, mentioningModuleName):
			writer.writeTag(Tag.signatures)
			writer.write(type)
			writer.write(level)
			writer.write(provers)
			writer.write(mentioningModuleName)
		case let .unproven(type):
			writer.writeTag(Tag.unproven)
			writer.write(type)
		case let .enclosedBy(type, enclosingType, cause):
			writer.writeTag(Tag.enclosedBy)
			writer.write(type)
			writer.write(enclosingType)
			writer.write(cause)
		}
	}

	enum Tag: UInt8, BinaryTag {
		case ownDeclaration
		case plainDeclaration
		case declarationInExtensionOfRecordedType
		case declarationInExtension
		case signatures
		case unproven
		case enclosedBy
	}
}

extension TypeAccessProof.MemberKind: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.enumeration(writtenAs: Tag.self) { tag in
			switch tag {
			case .initializer: []
			case .instantiateMethod: []
			case .mockMethod: [.init("name", String.self)]
			}
		}
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		self = switch try reader.readTag() as Tag {
		case .initializer:
			.initializer
		case .instantiateMethod:
			.instantiateMethod
		case .mockMethod:
			try .mockMethod(name: reader.read())
		}
	}

	func write(to writer: inout BinaryWriter) {
		switch self {
		case .initializer:
			writer.writeTag(Tag.initializer)
		case .instantiateMethod:
			writer.writeTag(Tag.instantiateMethod)
		case let .mockMethod(name):
			writer.writeTag(Tag.mockMethod)
			writer.write(name)
		}
	}

	enum Tag: UInt8, BinaryTag {
		case initializer
		case instantiateMethod
		case mockMethod
	}
}

extension AccessRequirement: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.enumeration(writtenAs: Tag.self) { tag in
			switch tag {
			case .internal: []
			case .package: []
			case .public: []
			case .packageUnverified: []
			}
		}
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		self = switch try reader.readTag() as Tag {
		case .internal:
			.internal
		case .package:
			.package
		case .public:
			.public
		case .packageUnverified:
			.packageUnverified
		}
	}

	func write(to writer: inout BinaryWriter) {
		switch self {
		case .internal:
			writer.writeTag(Tag.internal)
		case .package:
			writer.writeTag(Tag.package)
		case .public:
			writer.writeTag(Tag.public)
		case .packageUnverified:
			writer.writeTag(Tag.packageUnverified)
		}
	}

	enum Tag: UInt8, BinaryTag {
		case `internal`
		case package
		case `public`
		case packageUnverified
	}
}
