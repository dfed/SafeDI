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
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// Steps that a mock or a loop once took again for each pair of two parts of an app, at exact counts for three sizes: each
/// grows with what it reads, and no faster than its comment at `GenerationWork.Step` says.
struct SafeDIToolMockCountedStepTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(arguments: Shape.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_takesListedCountOfEachStep_whenAppDoubles(shape: Shape) async throws {
		let countedSteps = shape.countedSteps
		var counts = countedSteps.map { (step: $0.step, counts: [Int]()) }
		for size in shape.sizes {
			let workTotals = GenerationWorkTotals()
			var filesMade = [URL]()
			defer { filesToDelete += filesMade }
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: shape.modules(size: size), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
			}
			for (index, countedStep) in countedSteps.enumerated() {
				counts[index].counts.append(workTotals.recorded.reduce(0) { $1.step == countedStep.step ? $0 + $1.elementCount : $0 })
			}
		}
		#expect(counts.map { "\($0.step): \($0.counts)" } == countedSteps.map { "\($0.step): \($0.counts)" })
	}

	// MARK: Shapes

	enum Shape: CaseIterable {
		/// Public mocks on one loop, one of which leads to a type that receives a value.
		case publicMocksOnLoop
		/// Public mocks on one loop, one of which leads to a place that its callers fill. Each mock writes a function for each type
		/// of the loop, so what they read together grows with the square of the loop, as their code does.
		case publicMocksOnLoopAboveOpenPlace
		/// One public mock that builds each of many types, and a `Sendable` builder of it too.
		case typesBuiltPlainlyAndInSendableBuilders
		/// Internal mocks on one loop, whose functions an override arrives at or not.
		case mocksOnLoop
		/// Public mocks of one ring that each declare a value and a builder of their own, the last of which receives one value.
		case ringThatDeclaresLabelsNobodyReceives
		/// An actor above as many types that each hold one module’s `Token`, a name that as many other modules declare too.
		case actorAboveMentionsOfNameThatManyModulesDeclare
		/// One public mock on a loop above a chain of types, where one type receives `leaf` as a builder and another as a value.
		case mockThatReceivesLabelInTwoForms

		var sizes: [Int] {
			switch self {
			case .typesBuiltPlainlyAndInSendableBuilders:
				// The forms of a loop’s types were kept in words of 64 bits each, so the smallest size is above one word.
				[80, 160, 320]
			case .actorAboveMentionsOfNameThatManyModulesDeclare, .mocksOnLoop, .mockThatReceivesLabelInTwoForms, .publicMocksOnLoop, .publicMocksOnLoopAboveOpenPlace, .ringThatDeclaresLabelsNobodyReceives:
				[5, 10, 20]
			}
		}

		/// The steps that the shape is about, each with its work at each size.
		@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
		var countedSteps: [(step: GenerationWork.Step, counts: [Int])] {
			switch self {
			case .publicMocksOnLoopAboveOpenPlace:
				[
					(.bindingTypeBodies, [188, 568, 1_928]),
					(.listingTreesOfPublicMocks, [81, 261, 921]),
					(.numberingFormsOfPublicMocks, [81, 261, 921]),
				]
			case .publicMocksOnLoop:
				[(.bindingTypeBodies, [53, 98, 188])]
			case .mocksOnLoop:
				[(.findingFunctionsWithoutOverrides, [60, 220, 840])]
			case .typesBuiltPlainlyAndInSendableBuilders:
				[(.numberingFormsOfPublicMocks, [325, 645, 1_285])]
			case .ringThatDeclaresLabelsNobodyReceives:
				[(.mergingLabelsOfLoopBodies, [32, 117, 437])]
			case .actorAboveMentionsOfNameThatManyModulesDeclare:
				[(.readingMentionedDeclarations, [35, 120, 440])]
			case .mockThatReceivesLabelInTwoForms:
				[(.foldingReceivesBeneathOwnLabel, [50, 70, 110])]
			}
		}

		func modules(size: Int) -> [ModuleFixture] {
			let numbers = Array(0..<size)
			let window = "public protocol Window: Sendable {}"
			let engine = "public final class Engine { public init() {} }"
			switch self {
			case .publicMocksOnLoop, .publicMocksOnLoopAboveOpenPlace:
				return [Self.module("App", [engine] + numbers.map { number in
					let next = (number + 1) % size
					return Self.type("Page\(number)", ["@Instantiated let page\(next)Builder: Instantiator<Page\(next)>"] + (number == 0 ? ["@Instantiated let lamp: Lamp"] : []), attribute: "@Instantiable(generateMock: .public)")
				} + [Self.type("Lamp", [self == .publicMocksOnLoop ? "@Received let engine: Engine" : "@Instantiated let engine: Engine"])])]
			case .mocksOnLoop:
				return [Self.module("App", numbers.map { number in
					let next = (number + 1) % size
					return Self.type("Page\(number)", ["@Instantiated let page\(next)Builder: Instantiator<Page\(next)>"], attribute: "@Instantiable(generateMock: true)")
				})]
			case .typesBuiltPlainlyAndInSendableBuilders:
				return [Self.module("App", [engine, Self.type("Lamp", ["@Instantiated let engine: Engine"])] + numbers.map { Self.type("Item\($0)", [], conformances: ", @unchecked Sendable") } + [
					Self.type(
						"Top",
						["@Instantiated let lamp: Lamp"] + numbers.flatMap { ["@Instantiated let item\($0): Item\($0)", "@Instantiated let item\($0)Builder: SendableInstantiator<Item\($0)>"] },
						attribute: "@Instantiable(generateMock: .public)",
					),
				])]
			case .ringThatDeclaresLabelsNobodyReceives:
				return [Self.module("App", [engine, Self.type("Lamp", []), Self.type("Desk", ["@Instantiated let engine: Engine"])] + numbers.map { number in
					let next = (number + 1) % size
					return Self.type(
						"Ring\(number)",
						[number + 1 == size ? "@Received let lamp0: Lamp" : "@Instantiated let lamp\(number): Lamp", "@Instantiated let ring\(next)Builder: Instantiator<Ring\(next)>"] + (number == 0 ? ["@Instantiated let desk: Desk"] : []),
						attribute: "@Instantiable(generateMock: .public)",
					)
				})]
			case .actorAboveMentionsOfNameThatManyModulesDeclare:
				let others = numbers.map { number in
					Self.module("Other\(number)", ["package struct Token { package init() {} }", Self.type("Thing\(number)", [], conformances: ", @unchecked Sendable")])
				}
				let halls = numbers.map { number in
					Self.type(
						"Hall\(number)",
						["@Instantiated let token\(number): Token"] + (number + 1 < size
							? ["@Instantiated let hall\(number + 1): Hall\(number + 1)"]
							: ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?"] + numbers.map { "@Instantiated let thing\($0): Thing\($0)" }),
						conformances: ", @unchecked Sendable",
					)
				}
				let vault = Self.type("Vault", ["@Received let token: Token", "@Instantiated let hall0: Hall0"], kind: "actor")
				let house = Self.type("House", ["@Instantiated let token: Token", "@Instantiated let vault: Vault"], attribute: "@Instantiable(generateDependencyTree: true)")
				let otherNames = others.map(\.name)
				return [Self.module("Base", [Self.type("Token", [], conformances: ", @unchecked Sendable")])] + others + [
					Self.module("Houses", [window] + halls + [vault, house], importing: ["Base"] + otherNames),
					Self.module("App", [
						Self.type("Pane", ["@Received let token: Token"], attribute: "@Instantiable(fulfillingAdditionalTypes: [Window.self])", conformances: ", Window, @unchecked Sendable"),
						Self.type("Root", ["@Instantiated let token: Token", "@Instantiated let house: House"], attribute: "@Instantiable(isRoot: true)"),
					], importing: ["Base"] + otherNames + ["Houses"]),
				]
			case .mockThatReceivesLabelInTwoForms:
				let shelves = numbers.map { Self.type("Shelf\($0)", [$0 + 1 < size ? "@Instantiated let shelf\($0 + 1): Shelf\($0 + 1)" : "@Instantiated let engine: Engine"]) }
				return [Self.module("App", [engine] + shelves + [
					Self.type("Orchard", ["@Instantiated let boughBuilder: Instantiator<Bough>", "@Instantiated let pickerBuilder: Instantiator<Picker>", "@Instantiated let shelf0: Shelf0"], attribute: "@Instantiable(generateMock: .public)"),
					Self.type("Bough", ["@Instantiated let orchard: Orchard", "@Received(onlyIfAvailable: true) let leaf: Orchard?"]),
					Self.type("Picker", ["@Received let leaf: Instantiator<Orchard>"]),
				])]
			}
		}

		private static func type(_ name: String, _ declarations: [String], attribute: String = "@Instantiable", kind: String = "final class", conformances: String = "") -> String {
			let properties = declarations.map { $0.components(separatedBy: "let ")[1] }
			let labels = properties.map { $0.prefix { $0 != ":" } }
			return """
			\(attribute)
			public \(kind) \(name): Instantiable\(conformances) {
			    public init(\(properties.joined(separator: ", "))) { \(labels.map { "self.\($0) = \($0)" }.joined(separator: "; ")) }
			\(declarations.map { "    \($0)" }.joined(separator: "\n"))
			}
			"""
		}

		private static func module(_ name: String, _ sources: [String], importing dependencies: [String] = []) -> ModuleFixture {
			let imports = dependencies.map { "import \($0)\n\n" }.joined()
			return ModuleFixture(name: name, packageName: "Shop", swiftFileContent: sources.map { imports + $0 }, dependencies: dependencies)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
