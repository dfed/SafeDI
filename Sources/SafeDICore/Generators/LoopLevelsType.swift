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

/// The private class a boxed loop's box is (`boxedLoops`), which the seam whose tree it is declares beside its
/// initializers: a local type cannot be declared in a generic context, which a seam's initializer can be, and a type
/// nested in the seam reaches the generic parameters of an enclosing generic type. Each binding is a stored property of
/// its own, so that a member's function reads its own in constant time; a tuple held behind a generic parameter was
/// copied whole on each read, and a walk of the loop grew with its square.
struct LoopLevelsType {
	/// The class that holds `bindings`, the payloads of a loop's members, in the order the body generates them.
	init(holding bindings: [SeamHoles.ValuesBinding]) {
		// Named after what it holds, so that two loops that hold the same bindings share one declaration, and no other loop
		// of the seam's tree, nor any tier, can declare another class of the name.
		var hash = SeamSignatureHash()
		for binding in bindings {
			hash.combine(binding.bindingName)
			hash.combine(binding.boundType.asSource)
		}
		name = "\(ReservedName.loopLevelsTypeName)_\(hash.hexadecimal)"
		let memberIndent = ScopeGenerator.standardIndent + ScopeGenerator.standardIndent
		var lines = [
			"\(ScopeGenerator.standardIndent)/// Holds the payloads of a loop of builders, so that each builder function of the loop captures one reference.",
			"\(ScopeGenerator.standardIndent)nonisolated private final class \(name) {",
			"\(memberIndent)init(",
		]
		lines.append(bindings.map { "\(memberIndent)\(ScopeGenerator.standardIndent)\($0.bindingName): \($0.boundType.asSource)" }.joined(separator: ",\n"))
		lines.append("\(memberIndent)) {")
		lines += bindings.map { "\(memberIndent)\(ScopeGenerator.standardIndent)self.\($0.bindingName) = \($0.bindingName)" }
		lines += ["\(memberIndent)}", ""]
		lines += bindings.map { "\(memberIndent)let \($0.bindingName): \($0.boundType.asSource)" }
		lines.append("\(ScopeGenerator.standardIndent)}")
		declaration = lines.joined(separator: "\n")
	}

	let name: String
	/// The class's declaration, indented as a member of the seam's extension.
	let declaration: String

	/// The place that unboxes `bindingName`, of `boundType`, from the box `loopLevelsName` (`ScopeGenerator.loopLevelsUnboxingPlaces(from:)`).
	static func unboxingPlace(of bindingName: String, boundType: TypeDescription, from loopLevelsName: String) -> GeneratedCode {
		let line = "let \(bindingName) = \(loopLevelsName).\(bindingName)"
		let record = AliasPlaceRecord(
			property: Property(label: bindingName, typeDescription: boundType),
			fulfillingProperty: nil,
			text: line,
			reads: [PlaceRead(argumentLabel: loopLevelsName, label: loopLevelsName, property: Property(label: loopLevelsName, typeDescription: .simple(name: loopLevelsName)), source: .binding(label: loopLevelsName))],
		)
		return .indented(.place(PlacePlan(code: .text("\(line)\n"), record: .alias(record))), by: ScopeGenerator.standardIndent)
	}

	/// The place that binds a boxed loop's box, `name`, an instance of `typeName` made of `arguments`, the payloads of the
	/// loop's members in the order the body generates them (see `ScopeGenerator.boxedLoops`), which reads what the arguments read, each
	/// once.
	static func place(named name: String, ofType typeName: String, arguments: [String], reads: [PlaceRead]) -> GeneratedCode {
		var lines = ["let \(name) = \(typeName)("]
		lines.append(arguments.map { "\(ScopeGenerator.standardIndent)\($0)" }.joined(separator: ",\n"))
		lines.append(")")
		let text = lines.joined(separator: "\n")
		var readsSeen = Set<PlaceRead>()
		var record = AliasPlaceRecord(
			property: Property(label: name, typeDescription: .simple(name: typeName)),
			fulfillingProperty: nil,
			text: text,
			reads: reads.filter { readsSeen.insert($0).inserted },
		)
		record.bindsLoopPayloads = true
		return .place(PlacePlan(code: .text("\(text)\n"), record: .alias(record)))
	}
}
