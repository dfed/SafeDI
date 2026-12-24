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

// MARK: - Cross-module matrix: Closures

extension GraphFuzzerCrossModuleClosures {
	/// The properties the apps' classes declare, one a line (`attribute#label#type`, and `#` and the initializer's parameter
	/// type where it differs), numbered from 0.
	static let propertyTable = """
	@Instantiated#engine#Engine
	@Instantiated#t1#Instantiator<T1>
	@Instantiated#t2#Instantiator<T2>
	@Forwarded#tap0#Handler#@escaping Handler
	@Instantiated#t3#Instantiator<T3>
	@Instantiated#t0#Instantiator<T0>
	@Received#tap0#Handler#@escaping Handler
	@Instantiated#t4#Instantiator<T4>
	@Instantiated#t5#Instantiator<T5>
	@Forwarded#tap1#@Sendable () -> Void#@escaping @Sendable () -> Void
	@Received#tap1#@Sendable () -> Void#@escaping @Sendable () -> Void
	@Forwarded#tap0#@Sendable () -> Void#@escaping @Sendable () -> Void
	@Forwarded#tap1#() -> Void#@escaping () -> Void
	@Forwarded#tap#Types.Handler#@escaping Types.Handler
	@Instantiated#b#Instantiator<B>
	@Instantiated#c#Instantiator<C>
	@Received#tap#Types.Handler#@escaping Types.Handler
	@Instantiated#a#Instantiator<A>
	@Received#tap#@Sendable () -> Void#@escaping @Sendable () -> Void
	@Instantiated#b#SendableInstantiator<B>
	@Forwarded#tap#@Sendable () -> Void#@escaping @Sendable () -> Void
	@Instantiated#a#SendableInstantiator<A>
	@Instantiated#c#SendableInstantiator<C>
	@Received#tap1#() -> Void#@escaping () -> Void
	@Received#tap#Handler#@escaping Handler
	@Forwarded#tap#Handler#@escaping Handler
	@Instantiated#d#Instantiator<D>
	@Received#tap#() -> Void#@escaping () -> Void
	@Forwarded#tap#() -> Void#@escaping () -> Void
	@Forwarded#tap#Mark
	@Received#tap#Mark
	@Instantiated#d#SendableInstantiator<D>
	@Received#tap#Handler<Int>#@escaping Handler<Int>
	@Forwarded#tap#Handler<Int>#@escaping Handler<Int>
	@Received#tap0#() -> Void#@escaping () -> Void
	@Forwarded#tap0#() -> Void#@escaping () -> Void
	@Received#tap1#Handler#@escaping Handler
	@Forwarded#tap1#Handler#@escaping Handler
	@Received#tap#Handler
	@Forwarded#tap#Handler
	@Received(onlyIfAvailable: true)#tap#Handler?
	@Received#tap0#@Sendable () -> Void#@escaping @Sendable () -> Void
	@Forwarded#tap#Handler?
	@Received#tap#Handler?
	@Instantiated#other#Instantiator<Other>
	@Received#mark#Mark
	@Received#engine#Engine
	@Forwarded#mark#Mark
	@Received#mark#@Sendable () -> Void#@escaping @Sendable () -> Void
	@Forwarded#mark#@Sendable () -> Void#@escaping @Sendable () -> Void
	@Instantiated#s#S
	@Instantiated#mid1#Instantiator<Mid1>
	@Instantiated#mid2#Instantiator<Mid2>
	"""

	/// The declarations the apps hold, one a line, numbered from 0: `M~module~imports~sees`, which begins a module;
	/// `C~arguments~name~conformances~access~properties`, an `@Instantiable` final class whose properties are numbers of
	/// `propertyTable`; `S~text`, an `@Instantiable` final class in the matrix kit’s own form, as the test matrix wrote it; `R~text`, any other declaration as the test matrix wrote it, its line breaks spelled `^`.
	static let declarationTable = """
	M~App~~
	R~public final class Engine { public init(route: String) { self.route = route }^ public let route: String }^public typealias Handler = () -> Void
	C~~T0~Instantiable~public~0,1,2
	C~~T1~Instantiable~public~3,4,2,0
	C~~T2~Instantiable~public~4,3
	C~~T3~Instantiable~public~0,5,6
	C~generateMock: .public~Root~Instantiable~public~3,5,1,2,0
	C~~T0~Instantiable~public~0,1
	C~~T1~Instantiable~public~0,2
	C~~T2~Instantiable~public~4,0
	C~~T3~Instantiable~public~6,0,7
	C~~T4~Instantiable~public~8,6,0
	C~~T5~Instantiable~public~0,5
	C~generateMock: .public~Root~Instantiable~public~3,7,8,0
	C~~T0~Instantiable~public~0,4,1,9
	C~~T2~Instantiable~public~4
	C~~T3~Instantiable~public~5,10,11
	C~generateMock: .public~Root~Instantiable~public~11,9,1,2,4,0
	C~~T0~Instantiable~public~1,0,6
	C~~T2~Instantiable~public~0,5
	C~generateMock: .public~Root~Instantiable~public~3,5,1,0
	C~~T0~Instantiable~public~1,0,3
	C~~T2~Instantiable~public~6,4
	C~~T3~Instantiable~public~7,12,6
	C~~T4~Instantiable~public~0,8
	C~~T5~Instantiable~public~6,5
	C~generateMock: .public~Root~Instantiable~public~3,12,1,2,0
	R~public final class Engine { public init(route: String) { self.route = route }^ public let route: String }
	R~public enum Types { public typealias Handler = () -> Void }
	C~~A~Instantiable~public~13,14,0
	C~~B~Instantiable~public~15,0
	C~~C~Instantiable~public~16,17
	C~generateMock: .public~Root~Instantiable~public~13,14,15,0
	R~public final class Engine: Sendable { public init(route: String) { self.route = route }^ public let route: String }
	C~~A~Instantiable~public~18,19
	C~~B~Instantiable~public~20,21,22,0
	C~~C~Instantiable~public~21
	C~generateMock: .public~Root~Instantiable~public~20,21,22,0
	C~~T0~Instantiable~public~0,1,23
	C~~T1~Instantiable~public~23,2
	C~~T2~Instantiable~public~0,4,3,23
	C~~T3~Instantiable~public~0,23,5
	C~generateMock: .public~Root~Instantiable~public~3,12,1,2,4,0
	R~public typealias Handler = () -> Void
	C~~A~Instantiable~public~14
	C~~B~Instantiable~public~24,15
	C~~C~Instantiable~public~25,26,0
	C~~D~Instantiable~public~24,17
	C~generateMock: .public~Root~Instantiable~public~25,17,14,26,0
	C~~A~Instantiable~public~16,14,0
	C~~B~Instantiable~public~15
	C~~C~Instantiable~public~13,17,0
	C~generateMock: .public~Root~Instantiable~public~13,17,14,0
	R~public typealias Handler = @Sendable () -> Void
	C~~A~Instantiable~public~14,0
	C~~B~Instantiable~public~24,17,15,0
	C~~C~Instantiable~public~25,17,0
	C~generateMock: .public~Root~Instantiable~public~25,17,14,0
	C~~A~Instantiable~public~27,14,0
	C~~B~Instantiable~public~27,17,15
	C~~C~Instantiable~public~28,17,14,0
	C~generateMock: .public~Root~Instantiable~public~28,17,14,0
	C~~A~Instantiable~public~24,14,0
	R~public final class Engine { public init() {}^}
	R~public final class Mark { public init() {} }
	C~~A~Instantiable~public~14,15
	C~~B~Instantiable~public~29,17,15,0
	C~~C~Instantiable~public~30,17
	C~generateMock: .public~Root~Instantiable~public~29,17,15,0
	C~~A~Instantiable~public~25,19
	C~~B~Instantiable~public~24,22,0
	C~~C~Instantiable~public~24,31,0
	C~~D~Instantiable~public~24,21,0
	C~generateMock: .public~Root~Instantiable~public~25,22,31,0
	R~public typealias Handler<Value> = (Value) -> Void
	C~~A~Instantiable~public~32,14,26,0
	C~~B~Instantiable~public~15,26,0
	C~~C~Instantiable~public~33,14,26,0
	C~~D~Instantiable~public~32,17,14,0
	C~generateMock: .public~Root~Instantiable~public~33,17,14,0
	C~~T0~Instantiable~public~12,1,34,0
	C~~T1~Instantiable~public~0,5,34,2
	C~~T2~Instantiable~public~34,0,23,4
	C~~T3~Instantiable~public~0,23,7
	C~~T4~Instantiable~public~34,23,8,0
	C~~T5~Instantiable~public~5,23,0
	C~generateMock: .public~Root~Instantiable~public~35,12,5,8,0
	C~~B~Instantiable~public~17,15,0
	C~~C~Instantiable~public~26
	C~~D~Instantiable~public~25,17,0
	C~generateMock: .public~Root~Instantiable~public~25,14,15,0
	C~~A~Instantiable~public~29,14,26,0
	C~~B~Instantiable~public~30,15,0
	C~~C~Instantiable~public~26,0
	C~~D~Instantiable~public~30,17
	C~generateMock: .public~Root~Instantiable~public~29,14,26,0
	C~~T1~Instantiable~public~2,0
	C~~T2~Instantiable~public~12,4
	C~~T3~Instantiable~public~35,7,23
	C~~T4~Instantiable~public~35,5
	C~generateMock: .public~Root~Instantiable~public~35,12,2,4,7,0
	C~~T0~Instantiable~public~1,35,0
	C~~T1~Instantiable~public~2,34,0
	C~~T2~Instantiable~public~0,1,5
	C~generateMock: .public~Root~Instantiable~public~35,1,2,0
	C~~T0~Instantiable~public~0,35,1
	C~~T1~Instantiable~public~34,0,2
	C~~T2~Instantiable~public~34,1,10,5,0
	C~generateMock: .public~Root~Instantiable~public~35,9,5,1,2,0
	C~~T1~Instantiable~public~2,36
	C~~T2~Instantiable~public~4,0,6
	C~~T3~Instantiable~public~0,1,7,6
	C~~T4~Instantiable~public~8,5,0
	C~~T5~Instantiable~public~3,0,5
	C~generateMock: .public~Root~Instantiable~public~3,37,2,4,0
	C~~T0~Instantiable~public~6,1,9,0
	C~~T1~Instantiable~public~0,2,6,10
	C~~T2~Instantiable~public~5,10,0,1,6
	C~generateMock: .public~Root~Instantiable~public~3,9,1,2,0
	C~~A~Instantiable~public~25,14,26,0
	C~~B~Instantiable~public~24,15,0
	C~generateMock: .public~Root~Instantiable~public~25,14,26,0
	C~~B~Instantiable~public~25,17,15,0
	C~~C~Instantiable~public~24,17
	C~generateMock: .public~Root~Instantiable~public~25,17,15,0
	R~public typealias Handler = (() -> Void)?
	C~~A~Instantiable~public~38,14,0
	C~~C~Instantiable~public~39,17,0
	C~generateMock: .public~Root~Instantiable~public~39,17,14,0
	C~~A~Instantiable~public~30,14
	C~~C~Instantiable~public~29,17,14,0
	C~generateMock: .public~Root~Instantiable~public~29,17,14,0
	C~~A~Instantiable~public~25,14,15,0
	C~~C~Instantiable~public~24,26,0
	C~~D~Instantiable~public~17,0
	C~~B~Instantiable~public~40,17,15,26,0
	C~~C~Instantiable~public~14,26,0
	C~~A~Instantiable~public~39,14
	C~~B~Instantiable~public~38,15
	C~~C~Instantiable~public~17,0
	C~generateMock: .public~Root~Instantiable~public~39,14,15,0
	C~~A~Instantiable~public~39,14,0
	C~~C~Instantiable~public~38,17,14,0
	C~~B~Instantiable~public~27,17,15,0
	C~~C~Instantiable~public~28,17,0
	C~~T0~Instantiable~public~1,0
	C~~T1~Instantiable~public~5,0,2
	C~~T2~Instantiable~public~11,4,0
	C~~T3~Instantiable~public~41,5
	C~generateMock: .public~Root~Instantiable~public~11,1,2,4,0
	C~~A~Instantiable~public~28,14
	C~~B~Instantiable~public~27,15,0
	C~~C~Instantiable~public~27,26,0
	C~~D~Instantiable~public~27,17,0
	C~generateMock: .public~Root~Instantiable~public~28,15,26,0
	C~~A~Instantiable~public~42,14,26,0
	C~~B~Instantiable~public~43,15,0
	C~~D~Instantiable~public~43,17
	C~generateMock: .public~Root~Instantiable~public~42,14,26,0
	C~~C~Instantiable~public~25,17,14,0
	C~~C~Instantiable~public~25,17
	C~~C~Instantiable~public~40,26,0
	C~~A~Instantiable~public~40,14
	C~~T1~Instantiable~public~2,0,6
	C~~T2~Instantiable~public~4,6,0
	C~~T3~Instantiable~public~2,7
	C~~T4~Instantiable~public~8,3
	C~~T5~Instantiable~public~5,0
	C~generateMock: .public~Root~Instantiable~public~3,1,8,0
	C~~A~Instantiable~public~25,14,0
	C~~A~Instantiable~public~19,31
	C~~B~Instantiable~public~18,22
	C~~C~Instantiable~public~18,31,0
	C~~D~Instantiable~public~20,21,19
	C~generateMock: .public~Root~Instantiable~public~20,19,22,0
	C~~B~Instantiable~public~16,15
	C~~C~Instantiable~public~13,17
	C~~A~Instantiable~public~16,14,15
	C~~D~Instantiable~public~13,17,0
	C~generateMock: .public~Root~Instantiable~public~13,17,14,15,0
	C~~B~Instantiable~public~40,17,15,0
	C~~T0~Instantiable~public~1,7,0
	C~~T1~Instantiable~public~7,3,2,0
	C~~T3~Instantiable~public~0,6,7
	C~~T4~Instantiable~public~5,6,0
	C~generateMock: .public~Root~Instantiable~public~3,2,7,0
	C~~B~Instantiable~public~27,15
	C~~C~Instantiable~public~28,26,0
	C~~D~Instantiable~public~27,17
	C~generateMock: .public~Root~Instantiable~public~28,17,14,26,0
	R~public struct Handler: Sendable { public init() {} }
	C~~A~Instantiable~public~38,14,15
	C~~D~Instantiable~public~39,17,0
	S~@Instantiable^public final class Other: Instantiable {^    public typealias Handler = () -> Void^    public init(press: @escaping Handler) {^        self.press = press^    }^    @Forwarded public let press: Handler^}
	C~generateMock: .public~Root~Instantiable~public~44,39,17,14,15,0
	C~~B~Instantiable~public~40,15,0
	C~~C~Instantiable~public~16,17,14,0
	C~~T0~Instantiable~public~6,0,1
	C~~T1~Instantiable~public~0,6,4,2
	C~~T2~Instantiable~public~0,4,3
	C~~T3~Instantiable~public~6,7
	C~~T4~Instantiable~public~1,8
	R~public final class Mark: Sendable { public init() {} }
	C~~A~Instantiable~public~45,19,46
	C~~B~Instantiable~public~47,21,46
	C~generateMock: .public~Root~Instantiable~public~47,0,21,19
	C~~T1~Instantiable~public~2,0,41
	C~~T3~Instantiable~public~5,41
	C~generateMock: .public~Root~Instantiable~public~11,5,2,4,0
	C~~A~Instantiable~public~43,14,0
	C~~B~Instantiable~public~43,17,15,26,0
	C~~D~Instantiable~public~42,17,0
	C~generateMock: .public~Root~Instantiable~public~42,17,14,0
	C~~B~Instantiable~public~24,17,15,26,0
	C~~A~Instantiable~public~27,14,15
	C~~D~Instantiable~public~28,17,0
	C~generateMock: .public~Root~Instantiable~public~28,17,14,15,0
	C~~B~Instantiable~public~43,17,15,0
	C~~C~Instantiable~public~42,17,0
	C~~C~Instantiable~public~28,17
	C~~A~Instantiable~public~48,19,46
	C~~B~Instantiable~public~49,21,46
	C~generateMock: .public~Root~Instantiable~public~49,0,21,19
	C~~B~Instantiable~public~43,15
	C~~C~Instantiable~public~42,17
	C~~B~Instantiable~public~38,15,0
	C~~C~Instantiable~public~39,17,14,0
	C~generateMock: .public~Root~Instantiable~public~44,39,17,14,0
	C~generateMock: .public~Root~Instantiable~public~44,39,14,15,0
	C~~T0~Instantiable~public~0,1,6
	C~~T1~Instantiable~public~6,5,0,2
	C~~T3~Instantiable~public~5,2,0
	C~generateMock: .public~Root~Instantiable~public~3,5,4,0
	C~~B~Instantiable~public~39,17,15,0
	C~~C~Instantiable~public~38,17
	C~generateMock: .public~Root~Instantiable~public~44,39,17,15,0
	C~~T0~Instantiable~public~3,1,0
	C~~T1~Instantiable~public~6,2,0
	C~~T3~Instantiable~public~7,6
	C~~T4~Instantiable~public~8,0
	C~~T5~Instantiable~public~1,5,0
	C~~Mid1~Instantiable~public~25,50
	C~~Mid2~Instantiable~public~25,50
	C~~S~Instantiable~public~14
	C~generateMock: .public~Root~Instantiable~public~51,52
	C~~A~Instantiable~public~16,14
	C~~C~Instantiable~public~17,26
	C~~D~Instantiable~public~13,17,15,0
	C~~T0~Instantiable~public~3,0,1
	C~~T1~Instantiable~public~2,3
	C~~T2~Instantiable~public~0,4,3,5
	C~~T3~Instantiable~public~0,7
	C~~T4~Instantiable~public~0,5,6
	C~generateMock: .public~Root~Instantiable~public~3,1,2,0
	C~~A~Instantiable~public~29,14,0
	C~~C~Instantiable~public~30,17,14,0
	C~generateMock: .public~Root~Instantiable~public~29,14,15,0
	C~~B~Instantiable~public~16,17,15
	C~~C~Instantiable~public~13,17,14,0
	C~~B~Instantiable~public~42,17,15,0
	C~~C~Instantiable~public~43,17
	C~generateMock: .public~Root~Instantiable~public~42,17,15,0
	C~~B~Instantiable~public~27,17,15,26,0
	C~~A~Instantiable~public~24,14,26,0
	C~~C~Instantiable~public~25,14,26,0
	C~~D~Instantiable~public~24,17,14,0
	C~~C~Instantiable~public~24,17,14,0
	C~~T0~Instantiable~public~0,6,1
	C~~T1~Instantiable~public~2
	C~~T3~Instantiable~public~6,2,7,0
	C~~T5~Instantiable~public~5,6,0
	C~~T0~Instantiable~public~4,0,1
	C~~T1~Instantiable~public~5,0,2,11
	C~~T2~Instantiable~public~4,41
	C~~T3~Instantiable~public~0,41,7
	C~~T4~Instantiable~public~5,11
	C~generateMock: .public~Root~Instantiable~public~11,2,4,0
	C~~Mid1~Instantiable~public~28,50
	C~~Mid2~Instantiable~public~28,50
	C~~B~Instantiable~public~40,15
	C~~C~Instantiable~public~40,17,14,0
	R~public final class Handler { public init() {} }
	C~~Mid1~Instantiable~public~39,50
	C~~Mid2~Instantiable~public~39,50
	C~~S~Instantiable~public~17,14
	C~~B~Instantiable~public~40,17,15
	C~~T3~Instantiable~public~3,7
	C~~T4~Instantiable~public~5,6
	C~~A~Instantiable~public~38,14,26,0
	C~~C~Instantiable~public~39,14,26,0
	C~~D~Instantiable~public~38,17,14,0
	C~~A~Instantiable~public~38,14
	C~~C~Instantiable~public~17
	C~generateMock: .public~Root~Instantiable~public~39,17,15,0
	C~~T0~Instantiable~public~7,0,6,1
	C~~T1~Instantiable~public~2,6,0
	C~~T2~Instantiable~public~4,0,36,3
	C~~T3~Instantiable~public~1,7
	C~~T4~Instantiable~public~6,0,8
	C~~T5~Instantiable~public~6,0,36,5
	C~generateMock: .public~Root~Instantiable~public~3,37,1,2,8,0
	C~~B~Instantiable~public~13,17,15,0
	C~generateMock: .public~Root~Instantiable~public~13,17,15,0
	C~~B~Instantiable~public~24,22
	C~~C~Instantiable~public~21,0
	C~generateMock: .public~Root~Instantiable~public~25,19,22,0
	C~~A~Instantiable~public~28,14,0
	C~~C~Instantiable~public~27,17,14,0
	C~generateMock: .public~Root~Instantiable~public~28,14,15,0
	C~~D~Instantiable~public~40,17
	C~~C~Instantiable~public~42,17,14,0
	C~~T0~Instantiable~public~10,1,0,34
	C~~T2~Instantiable~public~35,5,0,10,1
	C~generateMock: .public~Root~Instantiable~public~35,9,5,1,0
	"""

	/// The apps, one a line: the numbers of their declarations in `declarationTable`, in order. A line's index is its seed.
	/// The first 97 hold every pair of values each of the matrix's kits gives its apps; the rest follow in the set's order. A
	/// new app goes at the end, so that the seeds of the others stay.
	static let list = """
	0 1 2 3 4 5 6
	0 1 7 8 9 10 11 12 13
	0 1 14 8 15 16 17
	0 1 18 8 19 20
	0 1 21 8 22 23 24 25 26
	0 27 28 29 30 31 32
	0 33 34 35 36 37
	0 1 38 39 40 41 42
	0 27 43 44 45 46 47 48
	0 27 28 49 50 51 52
	0 27 53 54 55 56 57
	0 27 58 59 60 61
	0 27 43 62 30 56 57
	0 63 64 65 66 67 68
	0 33 53 69 70 71 72 73
	0 27 74 75 76 77 78 79
	0 1 80 81 82 83 84 85 86
	0 27 43 62 87 88 89 90
	0 63 64 91 92 93 94 95
	0 1 7 96 97 98 99 100
	0 1 101 102 103 104
	0 1 105 106 107 108
	0 1 21 109 110 111 112 113 114
	0 1 115 116 117 118
	0 27 43 119 120 93 47 121
	0 27 53 65 122 123 124
	0 27 125 126 50 127 128
	0 63 64 129 30 130 131
	0 27 53 132 45 133 134 121
	0 27 43 62 135 136 89 57
	0 27 125 137 138 139 140
	0 27 125 141 50 142 140
	0 27 54 143 144 61
	0 27 43 54 55 56 57
	0 1 145 146 147 148 149
	0 27 150 151 152 153 154
	0 27 43 155 156 93 157 158
	0 27 53 54 120 159 57
	0 27 53 62 45 160 57
	0 27 43 132 45 161 134 121
	0 27 43 162 30 159 57
	0 1 7 163 164 165 166 167 168
	0 27 53 169 30 123 90
	0 33 170 171 172 173 174
	0 27 28 49 175 176 52
	0 27 28 177 50 93 178 179
	0 27 43 54 180 56 57
	0 27 43 65 122 123 124
	0 1 181 182 15 183 184 185
	0 27 44 186 187 188 189
	0 63 190 191 50 93 192 193 194
	0 27 43 54 195 159 57
	0 27 28 29 50 196 32
	0 1 197 198 199 200 201 25 13
	0 33 202 203 204 205
	0 1 145 206 15 207 208
	0 27 43 209 210 136 211 212
	0 27 43 62 213 136 89 57
	0 27 214 50 93 215 216
	0 27 43 54 217 218 212
	0 27 58 186 219 61
	0 33 220 221 222
	0 27 43 209 223 224 212
	0 63 190 54 225 226 193 227
	0 63 190 126 87 88 192 193 228
	0 1 229 230 9 231 232
	0 63 190 65 233 234 193 235
	0 1 236 237 22 238 239 240 168
	0 27 43 54 120 159 241 242 243 244
	0 27 28 245 30 246 247 32
	0 1 248 249 250 251 252 253
	0 63 64 254 50 255 256
	0 27 28 49 257 258 52
	0 27 43 65 259 260 261
	0 27 58 262 136 215 61
	0 27 53 263 76 264 265 57
	0 27 43 169 50 266 90
	0 1 267 268 9 269 239 270 253
	0 1 271 272 273 274 275 276
	0 27 54 151 60 277 278 243 244
	0 27 43 62 279 160 57
	0 27 43 169 50 280 90
	0 27 281 54 225 226 282 283 284 244
	0 27 43 62 285 159 57
	0 1 197 268 22 286 287 185
	0 27 125 288 76 289 290 128
	0 27 125 291 233 292 293
	0 27 281 54 225 226 282 283 243 244
	0 27 43 54 120 159 241 242 284 244
	0 1 294 295 296 297 298 299 300
	0 27 28 65 301 31 302
	0 33 53 69 303 304 305
	0 27 306 50 307 308
	0 27 43 44 45 46 309 48
	0 27 53 169 50 266 90
	0 27 43 54 156 310 212
	0 1 311 8 312 313
	"""
}
