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

extension MockLowering.ConfigurationRecord.ChildFieldSource {
	/// The member of `mock()`'s `SafeDIOverrides` the field is at the root: its name, type and default, proven `Sendable`
	/// where it is a `@Sendable` closure or the configuration of a type whose configuration is `@Sendable`-typed.
	var overridesField: MockLowering.OverridesField {
		let field = childField
		let sendability: MockLowering.OverridesField.Sendability = switch self {
		case let .built(_, hasConfiguration, requiresSendable, concreteType, _, _):
			hasConfiguration ? .whenConfigurationIsTypedSendable(concreteType.asSource) : requiresSendable ? .always : .never
		case let .spelled(childField):
			childField.isSendable ? .always : childField.sendableForm?.configuredTypeName.map { .whenConfigurationIsTypedSendable($0) } ?? .never
		}
		return MockLowering.OverridesField(name: field.name, typeSource: field.typeSource, defaultValue: field.defaultValue, sendability: sendability)
	}
}
