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

extension SeamSignature.Places {
	/// A route from the seam's root to a case's owner level: the levels on it, root first.
	public struct Route: Hashable, Sendable {
		public init(levels: [Int]) {
			self.levels = levels
		}

		public let levels: [Int]

		/// Each level's position on the route, the last where the route comes to a level again, for a reader that asks for many.
		var lastPositionByLevel: [Int: Int] {
			Dictionary(zip(levels, levels.indices)) { $1 }
		}
	}

	/// What a seam's place graph says of one route to a case's owner level, and of the declarations a place of the case
	/// leaves uncarried (`RouteAnswers.uncarried`).
	public struct Query {
		public init(of places: SeamSignature.Places) {
			self.places = places
		}

		public let places: SeamSignature.Places

		/// The uncarried declaration `answer` is for a place, with the graph's declaration it is made from and the level that
		/// declares it. `answers` is what `answer` is one of.
		func uncarriedDeclarationAndGraphDeclaration(of answer: SeamSignature.Places.Answer, among answers: SeamSignature.Places.RouteAnswers) -> (uncarried: SeamSignature.Hole.UncarriedDeclaration, graphDeclaration: SeamSignature.Places.Declaration, level: Int) {
			uncarriedDeclarationAndGraphDeclaration(of: answer) { sendableFunction(at: $0, along: answers.route, levelOfFillOpened: answers.levelOfLastFillOpened) }
		}

		/// The same where `function` says which `@Sendable` function is opened at a level of the route.
		func uncarriedDeclarationAndGraphDeclaration(of answer: SeamSignature.Places.Answer, function sendableFunction: (Int) -> SeamSignature.Places.SendableFunctionOpened) -> (uncarried: SeamSignature.Hole.UncarriedDeclaration, graphDeclaration: SeamSignature.Places.Declaration, level: Int) {
			let reason: SeamSignature.Hole.UncarriedDeclaration.Reason
			let builtAfter: Property?
			let declaration: SeamSignature.Places.Declaration
			let declaringLevel: Int
			switch answer {
			case let .uncarried(level, index):
				declaration = places.declaration(level: level, declaration: index)
				declaringLevel = level
				reason = declaration.reason
				builtAfter = declaration.builtAfter
			case let .boundOutsideSendableFunction(level, index, functionLevel):
				// Bound before the next property, so all that is read of it here is the same before every next property.
				declaration = places.declarationsBeforeAnyNextProperty(ofLevel: level)[index]
				declaringLevel = level
				let function = sendableFunction(functionLevel)
				reason = .boundOutsideSendableFunction(functionProperty: function.property, function: function.function, isForwarded: declaration.isForwarded, cycleParameter: declaration.cycleParameterOrigin, alias: declaration.alias)
				builtAfter = nil
			}
			var uncarried = SeamSignature.Hole.UncarriedDeclaration(
				property: declaration.field.property,
				declaringType: declaration.field.declaringType,
				declarationLocation: declaration.field.declarationLocation,
				parameterTakingType: declaration.field.parameterTakingType,
				builtAfter: builtAfter,
				reason: reason,
				isBoundFromCallersArgument: answer.isBoundOutsideSendableFunction && declaration.isBoundFromCallersArgument,
			)
			if let buildability = declaration.buildability {
				uncarried.isBuildableAboveSeam = true
				uncarried.labelsHeldAboveSeam = buildability.labelsHeldAboveSeam
			}
			return (uncarried, declaration, declaringLevel)
		}

		/// The `@Sendable` function opened at `functionLevel` on `route`, by a closing call where the route enters a fill at
		/// `levelOfFillOpened` (`RouteAnswers.levelOfLastFillOpened`).
		private func sendableFunction(at functionLevel: Int, along route: Route, levelOfFillOpened: Int?) -> SeamSignature.Places.SendableFunctionOpened {
			if functionLevel != SeamSignature.Places.Answer.siteFunction, let opened = places.levels[functionLevel].opensSendableFunction {
				opened
			} else if functionLevel != SeamSignature.Places.Answer.siteFunction,
			          let builtType = places.levels[functionLevel].key.builtType,
			          let filledProperty = levelOfFillOpened.flatMap({ places.levels[$0].key.nextProperty })
			{
				// What a fill builds is built in a `@Sendable` function where a call closes a loop on it, which its level doesn't say.
				SeamSignature.Places.SendableFunctionOpened(property: filledProperty, function: DependencyTreeGenerator.sendableFunction(openedBy: filledProperty, building: builtType))
			} else {
				// A `Sendable` wrapper the seam builds around the builder is a function of its own, which binds nothing.
				SeamSignature.Places.SendableFunctionOpened(property: sitePropertyOrPlaceholder(along: route), function: .other)
			}
		}

		private func sitePropertyOrPlaceholder(along route: Route) -> Property {
			route.levels.last.flatMap { places.levels[$0].key.nextProperty } ?? Property(label: "", typeDescription: .void(.tuple))
		}

		// MARK: Routes

		/// The types from the seam, itself excluded, to the hole's owner along `route` (`Hole.typesToOwner`).
		public func typesToOwner(along route: Route) -> [SeamSignature.Hole.PathType] {
			route.levels.flatMap { places.levels[$0].pathTypes }
		}

		/// The properties the code declares from the root to the owner's level along `route`, each read on the edge it is
		/// declared on (`Hole.declaredSitePath` but the hole's own property).
		public func declaredPathToOwner(along route: Route) -> [SeamSignature.Hole.DeclaredProperty] {
			var path = [SeamSignature.Hole.DeclaredProperty]()
			for (parent, level) in zip(route.levels, route.levels.dropFirst()) {
				guard let parentPosition = places.levels[level].parents.firstIndex(of: parent) else { continue }
				path += places.levels[level].declaredSegmentByParent[parentPosition]
			}
			return path
		}

		/// The stack the owner of a place at the end of `route` is built with, innermost first (`Hole.fillPropertyStack` and
		/// `fillConcreteTypeStack`, zipped): each property on the way up to the seam's root or to the nearest fill, a lazily
		/// instantiated one preceded by its instance, then that fill's base stack.
		public func stack(along route: Route) -> [SeamSignature.Places.StackEntry] {
			var entries = [SeamSignature.Places.StackEntry]()
			for (parent, level) in zip(route.levels, route.levels.dropFirst()).reversed() {
				guard let builtType = places.levels[level].key.builtType else {
					return entries + places.levels[level].fillBaseStack
				}
				guard let property = places.levels[parent].key.nextProperty else { continue }
				entries += Self.entries(of: property, builtAs: builtType)
			}
			// A case's route starts at the seam's root, which builds the seam, so no fill's base stack ends it there.
			return entries
		}

		/// The entries `property`, built for `concreteType`, puts on the stack, innermost first: where it is lazily
		/// instantiated, its instance first and then the wrapper, as `Scope.createScopeGenerator` stacks them.
		static func entries(of property: Property, builtAs concreteType: TypeDescription) -> [SeamSignature.Places.StackEntry] {
			var entries = [SeamSignature.Places.StackEntry]()
			if let instance = property.asLazilyInstantiatedInstanceProperty {
				entries.append(SeamSignature.Places.StackEntry(property: instance, concreteType: concreteType))
			}
			entries.append(SeamSignature.Places.StackEntry(property: property, concreteType: concreteType))
			return entries
		}
	}
}

extension SeamSignature.Places.Answer {
	fileprivate var isBoundOutsideSendableFunction: Bool {
		if case .boundOutsideSendableFunction = self {
			true
		} else {
			false
		}
	}
}
