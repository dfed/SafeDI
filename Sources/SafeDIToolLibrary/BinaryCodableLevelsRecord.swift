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
import SafeDICore

// What a module info file says of the builders each of its libraries takes (`LevelsRecord`), each type written field by
// field in the order it stores them.

extension LevelsRecord: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("builders", \.builders),
				BinaryLayoutField("levels", \.levels),
				BinaryLayoutField("declarationsNotHanded", \.declarationsNotHanded),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(builders: reader.read(), levels: reader.read(), declarationsNotHanded: reader.read())
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(builders)
		writer.write(levels)
		writer.write(declarationsNotHanded)
	}
}

extension LevelsRecord.DeclarationNotHanded: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("property", \.property),
				BinaryLayoutField("declaringType", \.declaringType),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(property: reader.read(), declaringType: reader.read())
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(property)
		writer.write(declaringType)
	}
}

extension LevelsRecord.Level: BinarySchemaMember {
	static let writesFieldFlags = true

	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("key", \.key),
				BinaryLayoutField("moduleName", \.moduleName),
				BinaryLayoutField("moduleNameOfSeamTypeAlias", \.moduleNameOfSeamTypeAlias),
				BinaryLayoutField("typeName", \.typeName),
				BinaryLayoutField("rootTypeName", \.rootTypeName),
				BinaryLayoutField("builderLabel", \.builderLabel),
				BinaryLayoutField("describesActor", \.describesActor),
				BinaryLayoutField("takesValuesPositionally", \.takesValuesPositionally),
				BinaryLayoutField("labelsWithheld", \.labelsWithheld),
				BinaryLayoutField("members", \.members),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		var fieldFlags = try reader.readFieldFlags()
		try self.init(
			key: reader.read(),
			moduleName: reader.readOptional(flaggedIn: &fieldFlags) as String?,
			moduleNameOfSeamTypeAlias: reader.readOptional(flaggedIn: &fieldFlags) as String?,
			typeName: reader.read(),
			rootTypeName: reader.readOptional(flaggedIn: &fieldFlags) as String?,
			builderLabel: reader.read(),
			describesActor: fieldFlags.next(),
			takesValuesPositionally: fieldFlags.next(),
			labelsWithheld: reader.readDifference(in: .labelsBoundLater),
			members: reader.read(),
		)
		try fieldFlags.finish()
	}

	func write(to writer: inout BinaryWriter) {
		var fieldFlags = BinaryFieldFlags()
		let fieldsStart = writer.startFields()
		writer.write(key)
		writer.writeOptional(moduleName, flaggedIn: &fieldFlags)
		writer.writeOptional(moduleNameOfSeamTypeAlias, flaggedIn: &fieldFlags)
		writer.write(typeName)
		writer.writeOptional(rootTypeName, flaggedIn: &fieldFlags)
		writer.write(builderLabel)
		fieldFlags.append(describesActor)
		fieldFlags.append(takesValuesPositionally)
		writer.writeDifference(of: labelsWithheld, in: .labelsBoundLater)
		writer.write(members)
		writer.finishFields(fieldFlags, startingAt: fieldsStart)
	}
}

extension LevelsRecord.Member: BinarySchemaMember {
	static let writesFieldFlags = true

	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("name", \.name),
				BinaryLayoutField("property", \.property),
				BinaryLayoutField("kind", \.kind),
				BinaryLayoutField("values", \.values),
				BinaryLayoutField("memberValuesTypeName", \.memberValuesTypeName),
				BinaryLayoutField("fillsPlaceNeverAskedForBefore", \.fillsPlaceNeverAskedForBefore),
				BinaryLayoutField("isLevelSentToActor", \.isLevelSentToActor),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		var fieldFlags = try reader.readFieldFlags()
		try self.init(
			name: reader.read(),
			property: reader.read(),
			kind: reader.read(),
			values: reader.readOptional(flaggedIn: &fieldFlags) as SeamSignature.ScopeEnum.Values?,
			memberValuesTypeName: reader.readOptional(flaggedIn: &fieldFlags) as String?,
			fillsPlaceNeverAskedForBefore: fieldFlags.next(),
			isLevelSentToActor: fieldFlags.next(),
		)
		try fieldFlags.finish()
	}

	func write(to writer: inout BinaryWriter) {
		var fieldFlags = BinaryFieldFlags()
		let fieldsStart = writer.startFields()
		writer.write(name)
		writer.write(property)
		writer.write(kind)
		writer.writeOptional(values, flaggedIn: &fieldFlags)
		writer.writeOptional(memberValuesTypeName, flaggedIn: &fieldFlags)
		fieldFlags.append(fillsPlaceNeverAskedForBefore)
		fieldFlags.append(isLevelSentToActor)
		writer.finishFields(fieldFlags, startingAt: fieldsStart)
	}
}

extension LevelsRecord.Kind: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.enumeration(writtenAs: Tag.self) { tag in
			switch tag {
			case .place: [.init(nil, LevelsRecord.Place?.self)]
			case .nested: [.init("level", SeamSignature.ScopeEnum.Key.self), .init("levelType", TypeDescription.self), .init("isIndirect", Bool.self)]
			case .inner: [.init("level", SeamSignature.ScopeEnum.Key.self), .init("levelType", TypeDescription.self), .init("isIndirect", Bool.self)]
			case .fill: [.init("innerLevel", SeamSignature.ScopeEnum.Key.self), .init("innerLevelType", TypeDescription?.self), .init("level", SeamSignature.ScopeEnum.Key.self), .init("levelType", TypeDescription.self), .init("isIndirect", Bool.self)]
			}
		}
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		self = switch try reader.readTag() as Tag {
		case .place:
			try .place(reader.read() as LevelsRecord.Place?)
		case .nested:
			try .nested(level: reader.read(), levelType: reader.read(), isIndirect: reader.read())
		case .inner:
			try .inner(level: reader.read(), levelType: reader.read(), isIndirect: reader.read())
		case .fill:
			try .fill(innerLevel: reader.read(), innerLevelType: reader.read() as TypeDescription?, level: reader.read(), levelType: reader.read(), isIndirect: reader.read())
		}
	}

	func write(to writer: inout BinaryWriter) {
		switch self {
		case let .place(place):
			writer.writeTag(Tag.place)
			writer.write(place)
		case let .nested(level, levelType, isIndirect):
			writer.writeTag(Tag.nested)
			writer.write(level)
			writer.write(levelType)
			writer.write(isIndirect)
		case let .inner(level, levelType, isIndirect):
			writer.writeTag(Tag.inner)
			writer.write(level)
			writer.write(levelType)
			writer.write(isIndirect)
		case let .fill(innerLevel, innerLevelType, level, levelType, isIndirect):
			writer.writeTag(Tag.fill)
			writer.write(innerLevel)
			writer.write(innerLevelType)
			writer.write(level)
			writer.write(levelType)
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

extension LevelsRecord.Place: BinarySchemaMember {
	static let writesFieldFlags = true

	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("ownerType", \.ownerType),
				BinaryLayoutField("property", \.property),
				BinaryLayoutField("instantiatedType", \.instantiatedType),
				BinaryLayoutField("declarationLocation", \.declarationLocation),
				BinaryLayoutField("erasedToConcreteExistential", \.erasedToConcreteExistential),
				BinaryLayoutField("declaringModuleNames", \.declaringModuleNames),
				BinaryLayoutField("libraryModule", \.libraryModule),
				BinaryLayoutField("tierAccess", \.tierAccess),
				BinaryLayoutField("accessCause", \.accessCause),
				BinaryLayoutField("notHandedByPlainBuilder", \.notHandedByPlainBuilder),
				BinaryLayoutField("notHandedBySendableBuilder", \.notHandedBySendableBuilder),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		var fieldFlags = try reader.readFieldFlags()
		try self.init(
			ownerType: reader.read(),
			property: reader.read(),
			instantiatedType: reader.read(),
			declarationLocation: reader.readOptional(flaggedIn: &fieldFlags) as Dependency.DeclarationLocation?,
			erasedToConcreteExistential: fieldFlags.next(),
			declaringModuleNames: reader.read(),
			libraryModule: reader.read(),
			tierAccess: reader.read(),
			accessCause: reader.readOptional(flaggedIn: &fieldFlags) as TypeAccessProof.Cause?,
			notHandedByPlainBuilder: reader.read(),
			notHandedBySendableBuilder: reader.read(),
		)
		try fieldFlags.finish()
	}

	func write(to writer: inout BinaryWriter) {
		var fieldFlags = BinaryFieldFlags()
		let fieldsStart = writer.startFields()
		writer.write(ownerType)
		writer.write(property)
		writer.write(instantiatedType)
		writer.writeOptional(declarationLocation, flaggedIn: &fieldFlags)
		fieldFlags.append(erasedToConcreteExistential)
		writer.write(declaringModuleNames)
		writer.write(libraryModule)
		writer.write(tierAccess)
		writer.writeOptional(accessCause, flaggedIn: &fieldFlags)
		writer.write(notHandedByPlainBuilder)
		writer.write(notHandedBySendableBuilder)
		writer.finishFields(fieldFlags, startingAt: fieldsStart)
	}
}

extension LevelsRecord.Place.NotHanded: BinarySchemaMember {
	static let writesFieldFlags = true

	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("labelsWithheld", \.labelsWithheld),
				BinaryLayoutField("labelsReplaced", \.labelsReplaced),
				BinaryLayoutField("labelsBoundAbove", \.labelsBoundAbove),
				BinaryLayoutField("wrappersHiddenByFields", absentWhenEmpty: \.wrappersHiddenByFields),
				BinaryLayoutField("boundFromCallersArgument", absentWhenEmpty: \.boundFromCallersArgument),
				BinaryLayoutField("bindsWhatItsWayDeclares", \.bindsWhatItsWayDeclares),
				BinaryLayoutField("typesOffItsWay", absentWhenEmpty: \.typesOffItsWay),
				BinaryLayoutField("indicesBound", absentWhenEmpty: \.indicesBound),
				BinaryLayoutField("indicesNotBound", absentWhenEmpty: \.indicesNotBound),
				BinaryLayoutField("labelsNotOnWay", absentWhenEmpty: \.labelsNotOnWay),
				BinaryLayoutField("indicesNotWithheld", absentWhenEmpty: \.indicesNotWithheld),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		var fieldFlags = try reader.readFieldFlags()
		try self.init(
			labelsWithheld: reader.readDifference(in: .labelsBoundLater),
			labelsReplaced: reader.readDifference(in: .labelsBoundLater),
			labelsBoundAbove: reader.readDifference(in: .labelsBoundLater),
			wrappersHiddenByFields: reader.readAbsentWhenEmpty(flaggedIn: &fieldFlags),
			boundFromCallersArgument: reader.readAbsentWhenEmpty(flaggedIn: &fieldFlags),
			bindsWhatItsWayDeclares: fieldFlags.next(),
			typesOffItsWay: reader.readAbsentWhenEmpty(flaggedIn: &fieldFlags),
			indicesBound: reader.readAbsentWhenEmpty(flaggedIn: &fieldFlags),
			indicesNotBound: reader.readAbsentWhenEmpty(flaggedIn: &fieldFlags),
			labelsNotOnWay: reader.readAbsentWhenEmpty(flaggedIn: &fieldFlags),
			indicesNotWithheld: reader.readAbsentWhenEmpty(flaggedIn: &fieldFlags),
		)
		try fieldFlags.finish()
	}

	func write(to writer: inout BinaryWriter) {
		var fieldFlags = BinaryFieldFlags()
		let fieldsStart = writer.startFields()
		writer.writeDifference(of: labelsWithheld, in: .labelsBoundLater)
		writer.writeDifference(of: labelsReplaced, in: .labelsBoundLater)
		writer.writeDifference(of: labelsBoundAbove, in: .labelsBoundLater)
		// Whole at each place, not as a difference: each lists the few wrappers that this place’s own fields hide.
		writer.writeAbsentWhenEmpty(wrappersHiddenByFields, flaggedIn: &fieldFlags)
		writer.writeAbsentWhenEmpty(boundFromCallersArgument, flaggedIn: &fieldFlags)
		fieldFlags.append(bindsWhatItsWayDeclares)
		writer.writeAbsentWhenEmpty(typesOffItsWay, flaggedIn: &fieldFlags)
		writer.writeAbsentWhenEmpty(indicesBound, flaggedIn: &fieldFlags)
		writer.writeAbsentWhenEmpty(indicesNotBound, flaggedIn: &fieldFlags)
		writer.writeAbsentWhenEmpty(labelsNotOnWay, flaggedIn: &fieldFlags)
		writer.writeAbsentWhenEmpty(indicesNotWithheld, flaggedIn: &fieldFlags)
		writer.finishFields(fieldFlags, startingAt: fieldsStart)
	}
}

extension LevelsRecordAdditions: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("builders", \.builders),
				BinaryLayoutField("called", \.called),
				BinaryLayoutField("levels", \.levels),
				BinaryLayoutField("declarations", \.declarations),
				BinaryLayoutField("addedCount", \.addedCount),
				BinaryLayoutField("declarationsLeftOut", \.declarationsLeftOut),
				BinaryLayoutField("beneath", \.beneath),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(builders: reader.read(), called: reader.read(), levels: reader.read(), declarations: reader.read(), addedCount: reader.read(), declarationsLeftOut: reader.read(), beneath: reader.read())
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(builders)
		writer.write(called)
		writer.write(levels)
		writer.write(declarations)
		writer.write(addedCount)
		writer.write(declarationsLeftOut)
		writer.write(beneath)
	}
}

extension LevelsRecordAdditions.Called: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("moduleName", \.moduleName),
				BinaryLayoutField("mockedType", \.mockedType),
				BinaryLayoutField("checksum", \.checksum),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(moduleName: reader.read(), mockedType: reader.read(), checksum: reader.read())
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(moduleName)
		writer.write(mockedType)
		writer.write(checksum)
	}
}

extension LevelsRecordAdditions.Beneath: BinarySchemaMember {
	static var binaryLayout: BinaryLayout<Self> {
		.structure(
			fields: [
				BinaryLayoutField("declarationsNotBound", \.declarationsNotBound),
				BinaryLayoutField("labelsWithheld", \.labelsWithheld),
				BinaryLayoutField("labelsReplaced", \.labelsReplaced),
				BinaryLayoutField("labelsBoundAbove", \.labelsBoundAbove),
				BinaryLayoutField("labelsNotOnWay", \.labelsNotOnWay),
				BinaryLayoutField("declarationsNotWithheld", \.declarationsNotWithheld),
			],
			unwrittenProperties: [],
		)
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		try self.init(declarationsNotBound: reader.read(), labelsWithheld: reader.read(), labelsReplaced: reader.read(), labelsBoundAbove: reader.read(), labelsNotOnWay: reader.read(), declarationsNotWithheld: reader.read())
	}

	func write(to writer: inout BinaryWriter) {
		writer.write(declarationsNotBound)
		writer.write(labelsWithheld)
		writer.write(labelsReplaced)
		writer.write(labelsBoundAbove)
		writer.write(labelsNotOnWay)
		writer.write(declarationsNotWithheld)
	}
}
