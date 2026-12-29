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

/// Where an argument generated code passes comes from, with one spelling for each.
enum ArgumentSource: Hashable, Sendable {
	/// The nearest declaration of `label`: a binding, or a parameter of the enclosing function.
	case binding(label: String)
	/// `nil`: the value is unavailable where the argument is passed.
	case `nil`
	/// A value a wrapper forwards, `spreadName`: the value itself where it is the only one, and otherwise its element named
	/// `label`.
	case forwardedSpread(label: String, isOnly: Bool, spreadName: String)

	var spelled: String {
		switch self {
		case let .binding(label):
			label
		case .nil:
			"nil"
		case let .forwardedSpread(label, isOnly, spreadName):
			isOnly ? spreadName : "\(spreadName).\(label)"
		}
	}
}

/// An argument of a call: its label, and where its value comes from.
struct CallArgument: Hashable, Sendable {
	/// The arguments a wrapper's closure hands a builder function of `forwardedProperties`, spread from what it is forwarded.
	static func spreadForwardedArguments(of forwardedProperties: [Property]) -> [String] {
		let isOnly = forwardedProperties.count == 1
		return forwardedProperties.map {
			CallArgument(label: $0.label, source: .forwardedSpread(label: $0.label, isOnly: isOnly, spreadName: "$0")).spelled
		}
	}

	let label: String
	let source: ArgumentSource

	/// `label: value`, with the label spelled as an argument label.
	var spelled: String {
		"\(label.spelledAsArgumentLabel): \(source.spelled)"
	}
}

extension Initializer {
	/// The arguments a construction with this initializer passes, given `dependencies`: `nil` for an unavailable
	/// property, and otherwise the argument's own label, each in the initializer's order. An argument with a default
	/// value that no dependency fulfills is left out.
	func createInitializerArgumentList(
		given dependencies: [Dependency],
		unavailableProperties: Set<Property>? = nil,
	) throws(GenerationError) -> String {
		try createInitializerArguments(given: dependencies, unavailableProperties: unavailableProperties)
			.map(\.argument.spelled)
			.joined(separator: ", ")
	}

	/// The arguments `createInitializerArgumentList` spells, each with the dependency it passes.
	func createInitializerArguments(
		given dependencies: [Dependency],
		unavailableProperties: Set<Property>? = nil,
		leavingOutArgumentsFulfilledByNone: Bool = false,
	) throws(GenerationError) -> [(argument: CallArgument, dependency: Dependency)] {
		try createDependencyAndArgumentBinding(given: dependencies, leavingOutArgumentsFulfilledByNone: leavingOutArgumentsFulfilledByNone).map {
			(
				argument: Self.argument($0.argument, passing: $0.dependency, unavailableProperties: unavailableProperties),
				dependency: $0.dependency,
			)
		}
	}

	/// The arguments a mock's construction with this function passes, in the function's order, each with the dependency it
	/// passes: the dependency its label names, whatever type it has, since a hand-written mock may take `shared: Shared? = nil`
	/// beside `@Received let shared: Shared`; and no dependency for an argument without a default value that no label names,
	/// which only a build that compiles no generated mock leaves to a mock, and which is passed the value of its own name.
	/// An argument left to its default value, or read from the
	/// type's configuration, is left out.
	func createMockArguments(given dependencies: [Dependency]) -> [(argument: CallArgument, dependency: Dependency?)] {
		let dependencyByLabel = Dictionary(dependencies.map { ($0.property.label, $0) }, uniquingKeysWith: { first, _ in first })
		return arguments.compactMap { argument in
			let dependency = dependencyByLabel[argument.innerLabel]
			return if dependency == nil, argument.hasDefaultValue {
				nil
			} else {
				(argument: CallArgument(label: argument.label, source: .binding(label: argument.innerLabel)), dependency: dependency)
			}
		}
	}

	/// `argument` of a generated call, passed `dependency`: `nil` where it is unavailable, and the property of
	/// its label otherwise. It reads the
	/// argument's labels alone, so a dependency is read alike whichever function's argument it is passed to: the
	/// initializer's, or a hand-written mock's.
	static func argument(
		_ argument: Argument,
		passing dependency: Dependency,
		unavailableProperties: Set<Property>?,
	) -> CallArgument {
		let source: ArgumentSource = if let unavailableProperties, unavailableProperties.contains(dependency.property) {
			fatalError("removed place reached: a property passed as nil")
		} else {
			.binding(label: argument.innerLabel)
		}
		return CallArgument(label: argument.label, source: source)
	}
}
