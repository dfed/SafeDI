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
import Testing

/// The source of a public final `@Instantiable(attribute)` class named `name`, with `declarations` and an initializer taking
/// each, conforming to `Instantiable` and to the `conformances` that follow it, in a file that imports `module`.
func releasedValueType(importing module: String? = nil, named name: String, attribute: String = "", conformances: String = "", declarations: [String] = []) -> String {
	let type = seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: conformances)
	return (module.map { "import \($0)\n\n" } ?? "") + (attribute.isEmpty ? "" : "@Instantiable(\(attribute))") + type.dropFirst(attribute.isEmpty ? 0 : "@Instantiable".count)
}

/// Compiles `types` with the code SafeDI generates for them and `program`, runs it, and expects it to print `expected`:
/// what the same program printed with the code published SafeDI 2.4.6 generated for the same types.
///
/// `program` walks a value with `walk.show(title, value)`, which prints a line per object met, with what each of its
/// properties holds: `nil`, `builder`, or an object by type and number (`Theme#1`), so that one object held at two places
/// has one name there. The walk calls every builder that takes nothing, up to `laps` times for each property on the way
/// to an object, and prints what each call built. It reads a lazy wrapper (`lazy#1`) last, so that reading it here builds
/// nothing its readers would have built. `walk.passed(object)` names an object the program hands in itself. With
/// `optimized`, all code is compiled as a release build compiles it, which releases an object as early as it can.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
func expectReleasedValues(
	of types: [String],
	laps: Int = 2,
	optimized: Bool = false,
	showing program: String,
	printed expected: String,
	filesToDelete: inout [URL],
	sourceLocation: SourceLocation = #_sourceLocation,
) async throws {
	let fixtureFiles = Dictionary(uniqueKeysWithValues: types.enumerated().map { ("Type\($0.offset).swift", $0.element) })
	let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
	try await expectReleasedPrint(
		of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles, sourceLocation: sourceLocation)),
		laps: laps,
		optimized: optimized,
		showing: program,
		printed: expected,
		filesToDelete: &filesToDelete,
		sourceLocation: sourceLocation,
	)
}

/// As `expectReleasedValues(of:laps:optimized:showing:printed:filesToDelete:sourceLocation:)`, for `modules`, each listed after those
/// it depends on. The program compiles with the generated code whatever `compileVerification` is; pass `.skipped` where Swift
/// warns about that code.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
func expectReleasedValues(
	of modules: [ModuleFixture],
	laps: Int = 2,
	showing program: String,
	printed expected: String,
	compileVerification: MultiModuleCompileVerification = .recordingIssues,
	filesToDelete: inout [URL],
	sourceLocation: SourceLocation = #_sourceLocation,
) async throws {
	let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: compileVerification, filesToDelete: &filesToDelete)
	try await expectReleasedPrint(
		of: DifferentialValuePath(modules: modules.map { module in
			try DifferentialValueModule(
				name: module.name,
				packageName: module.packageName,
				dependencyModuleNames: module.dependencies,
				fixtureFiles: Dictionary(uniqueKeysWithValues: (module.swiftFileContent + module.swiftFileContentByFilePath.sorted { $0.key < $1.key }.map(\.value)).enumerated().map { ("Type\($0.offset).swift", $0.element) }),
				generatedFiles: #require(output.modules[module.name]?.generatedFiles, sourceLocation: sourceLocation),
				swiftLanguageMode: module.compilerSettings.swiftLanguageMode,
			)
		}),
		laps: laps,
		optimized: false,
		showing: program,
		printed: expected,
		filesToDelete: &filesToDelete,
		sourceLocation: sourceLocation,
	)
}

@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
private func expectReleasedPrint(
	of path: DifferentialValuePath,
	laps: Int,
	optimized: Bool,
	showing program: String,
	printed expected: String,
	filesToDelete: inout [URL],
	sourceLocation: SourceLocation,
) async throws {
	let printed = try await DifferentialValueOracle.output(of: path, running: "\(walkSource)\nlet walk = Walk(laps: \(laps))\n\(program)\n", optimized: optimized, filesToDelete: &filesToDelete)
	// Nothing is printed where compile verification is off.
	guard let printed else { return }
	#expect(printed == expected + "\n", sourceLocation: sourceLocation)
}

/// The declarations a program of `expectReleasedValues` walks its values with.
private let walkSource = #"""
protocol WalkedBuilder {
	func buildWithNothing() -> Any?
}

func built<ForwardedProperties>(by instantiate: (ForwardedProperties) -> Any) -> Any? {
	(() as? ForwardedProperties).map(instantiate)
}

extension Instantiator: WalkedBuilder {
	func buildWithNothing() -> Any? { built { (properties: T.ForwardedProperties) in instantiate(properties) } }
}

extension SendableInstantiator: WalkedBuilder {
	func buildWithNothing() -> Any? { built { (properties: T.ForwardedProperties) in instantiate(properties) } }
}

protocol WalkedLazyWrapper {
	var walkedInstance: Any { get }
}

extension LazilyInstantiated: WalkedLazyWrapper {
	var walkedInstance: Any { instance }
}

extension SendableLazilyInstantiated: WalkedLazyWrapper {
	var walkedInstance: Any { instance }
}

final class Walk {
	init(laps: Int) {
		self.laps = laps
	}

	/// Marks `object`, which the program hands to generated code itself.
	func passed<Object: AnyObject>(_ object: Object) -> Object {
		names[ObjectIdentifier(object)] = "\(type(of: object)) passed"
		objects.append(object)
		return object
	}

	func show(_ title: String, _ value: Any) {
		print("\(title) = \(name(of: value))")
		walk(value, calls: [])
		while !unreadWrappers.isEmpty {
			let (name, wrapper, calls) = unreadWrappers.removeFirst()
			let instance = wrapper.walkedInstance
			print("\(name).instance = \(self.name(of: instance))")
			walk(instance, calls: calls)
		}
	}

	private let laps: Int
	private var names = [ObjectIdentifier: String]()
	private var counts = [String: Int]()
	/// Every object met, kept alive so that no later one takes its identifier.
	private var objects = [AnyObject]()
	private var walked = Set<ObjectIdentifier>()
	private var unreadWrappers = [(name: String, wrapper: any WalkedLazyWrapper, calls: [String])]()

	private func unwrapped(_ value: Any) -> Any? {
		let mirror = Mirror(reflecting: value)
		return mirror.displayStyle == .optional ? mirror.children.first.flatMap { unwrapped($0.value) } : value
	}

	private func name(of value: Any) -> String {
		guard let value = unwrapped(value) else { return "nil" }
		guard !(value is any WalkedBuilder) else { return "builder" }
		guard Mirror(reflecting: value).displayStyle == .class else { return "\(value)" }
		let object = value as AnyObject
		if let name = names[ObjectIdentifier(object)] {
			return name
		} else {
			let typeName = value is any WalkedLazyWrapper ? "lazy" : "\(type(of: value))"
			counts[typeName, default: 0] += 1
			let name = "\(typeName)#\(counts[typeName, default: 0])"
			names[ObjectIdentifier(object)] = name
			objects.append(object)
			return name
		}
	}

	private func walk(_ value: Any, calls: [String]) {
		guard let value = unwrapped(value), !(value is any WalkedBuilder) else { return }
		let mirror = Mirror(reflecting: value)
		guard mirror.displayStyle == .class, walked.insert(ObjectIdentifier(value as AnyObject)).inserted else { return }
		let name = name(of: value)
		if let wrapper = value as? any WalkedLazyWrapper {
			unreadWrappers.append((name, wrapper, calls))
		} else {
			walkProperties(of: value, named: name, mirror: mirror, calls: calls)
		}
	}

	private func walkProperties(of value: Any, named name: String, mirror: Mirror, calls: [String]) {
		let properties = mirror.children.map { (label: $0.label ?? "", value: $0.value) }
		guard !properties.isEmpty else { return }
		print("\(name): " + properties.map { "\($0.label)=\(self.name(of: $0.value))" }.joined(separator: " "))
		for (label, property) in properties {
			guard let builder = unwrapped(property) as? any WalkedBuilder else {
				walk(property, calls: calls)
				continue
			}
			let call = "\(type(of: value)).\(label)"
			guard calls.count(where: { $0 == call }) < laps, let product = builder.buildWithNothing() else { continue }
			print("\(name).\(label)() = \(self.name(of: product))")
			walk(product, calls: calls + [call])
		}
	}
}
"""#
