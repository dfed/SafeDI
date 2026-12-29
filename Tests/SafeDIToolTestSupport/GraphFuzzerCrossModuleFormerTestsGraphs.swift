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

// MARK: - Cross-module matrix: former tests

extension GraphFuzzerCrossModuleFormerTests {
	/// The properties the apps' classes declare, one a line (`attribute#label#type`, and `#` and the initializer's parameter
	/// type where it differs), numbered from 0.
	static let propertyTable = """
	@Instantiated(fulfilledByType: "Live")#api#ErasedInstantiator<Int, any Api>
	@Forwarded#id#Int
	@Instantiated#gBuilder#Instantiator<G>
	@Instantiated#f#F
	@Instantiated#g#G
	@Instantiated#part#Part
	@Instantiated#g0#G0
	@Instantiated#g1#G1
	@Instantiated#g2#G2
	@Instantiated#g3#G3
	@Instantiated#g4#G4
	@Instantiated#g5#G5
	@Instantiated#g6#G6
	@Instantiated#g7#G7
	@Instantiated#g8#G8
	@Instantiated#g9#G9
	@Received#token#Token
	@Instantiated#badge#Badge
	@Instantiated#detail#Detail
	@Instantiated#token#LazilyInstantiated<Token>
	@Instantiated#panelBuilder#Instantiator<Panel>
	@Received(onlyIfAvailable: true)#user#User?
	@Received(onlyIfAvailable: true)#user#Draft?
	@Instantiated#middle1#Middle1
	@Instantiated#middle2#Middle2
	@Instantiated#middle3#Middle3
	@Instantiated#middle4#Middle4
	@Instantiated#middle5#Middle5
	@Instantiated#middle6#Middle6
	@Instantiated#middle7#Middle7
	@Instantiated#child#Child
	@Instantiated#middle0#Middle0
	@Received#user#User
	@Received#promoted#Promoted
	@Instantiated#store#Store
	@Received(fulfilledByDependencyNamed: "detail", ofType: Detail.self)#otherDetail#Detail
	@Instantiated#repository#Repository
	@Instantiated#opened#Instantiator<Child>
	@Instantiated#api#any Api
	@Instantiated#parent0#Parent0
	@Instantiated#parent1#Parent1
	@Instantiated#chain1#Chain1
	@Instantiated#chain2#Chain2
	@Instantiated#chain3#Chain3
	@Received#log#Instantiator<Log>
	@Instantiated#ring1Builder#Instantiator<Ring1>
	@Instantiated#ring0Builder#Instantiator<Ring0>
	@Instantiated(fulfilledByType: "Ring0")#ringBuilder#ErasedInstantiator<Void, Ring>
	@Received#id#Int
	@Received#service#Service
	@Instantiated#service#Service
	@Instantiated#home#Home
	@Instantiated#logger#Logger
	@Instantiated#screen#Screen
	@Forwarded#serviceBuilder#String
	@Instantiated#holder#Root1Holder
	@Instantiated#section#Section
	@Instantiated#name#Name
	@Received(fulfilledByDependencyNamed: "name", ofType: Name.self, onlyIfAvailable: true)#label#Name?
	@Instantiated#clock#Clock
	@Instantiated#panel#Panel
	@Instantiated#page#Page
	@Instantiated#stage#Stage
	@Instantiated#hub#Hub
	@Instantiated#navigator#any Navigator
	@Instantiated#t4Builder#Instantiator<T4x1>
	@Instantiated#t3Builder#Instantiator<T3x1>
	@Instantiated#t8Builder#Instantiator<T8x1>
	@Instantiated#t2Builder#Instantiator<T2x1>
	@Received#t8Builder#Instantiator<T8x1>
	@Received#t2Builder#Instantiator<T2x1>
	@Received(onlyIfAvailable: true)#x#X?
	@Instantiated#bBuilder#Instantiator<B>
	@Instantiated#x#X
	@Instantiated#aBuilder#Instantiator<A>
	@Instantiated#f1#F1
	@Instantiated#f2#F2
	@Received(onlyIfAvailable: true)#aBuilder#Instantiator<A>?
	@Instantiated#entry#Entry
	@Instantiated#page3Builder#Instantiator<Page3>
	@Instantiated#model#Page2Model
	@Instantiated#store#Page2Store
	@Instantiated#cache#Cache
	@Instantiated#model#Page3Model
	@Instantiated#page2BackBuilder#Instantiator<Page2>
	@Instantiated#store#Page3Store
	@Instantiated#page2Builder#Instantiator<Page2>
	@Instantiated#parentBuilder#Instantiator<Parent>
	@Instantiated#settingsBuilder#Instantiator<Settings>
	@Instantiated#t0Builder#Instantiator<T0>
	@Instantiated#t0Builder#SendableInstantiator<T0>
	@Instantiated#t2Builder#Instantiator<T2>
	@Instantiated#leaf#Leaf
	@Instantiated#t1Builder#Instantiator<T1>
	@Instantiated#screenBuilder#SendableInstantiator<Screen>
	@Instantiated(fulfilledByType: "Screen", erasedToConcreteExistential: true)#anyScreenBuilder#SendableErasedInstantiator<(), AnyScreen>
	@Received#screenBuilder#SendableInstantiator<Screen>
	@Instantiated(fulfilledByType: "T1", erasedToConcreteExistential: true)#anyT1Builder#ErasedInstantiator<(), AnyT1>
	@Instantiated#t7Builder#Instantiator<T7>
	@Instantiated#t8Builder#Instantiator<T8>
	@Instantiated#t9Builder#Instantiator<T9>
	@Received#t2Builder#Instantiator<T2>
	@Received#t8Builder#Instantiator<T8>
	@Received#t7Builder#Instantiator<T7>
	@Instantiated#screenBuilder#Instantiator<Screen>
	@Received#openerBuilder#Instantiator<Opener>
	@Received#theme#Theme
	@Instantiated#openerBuilder#Instantiator<Opener>
	@Received(onlyIfAvailable: true)#anyDetailBuilder#ErasedInstantiator<(), AnyDetail>?
	@Instantiated#leafBuilder#Instantiator<Leaf>
	@Instantiated(fulfilledByType: "Detail", erasedToConcreteExistential: true)#anyDetailBuilder#ErasedInstantiator<(), AnyDetail>
	@Instantiated#detailBuilder#Instantiator<Detail>
	@Instantiated#theme#Theme
	@Instantiated#t7Builder#Instantiator<T2>
	@Instantiated#t8Builder#Instantiator<T1>
	@Received#bBuilder#SendableInstantiator<B>
	@Received#aBuilder#SendableInstantiator<A>
	@Instantiated#aBuilder#SendableInstantiator<A>
	@Instantiated#bBuilder#SendableInstantiator<B>
	@Instantiated#level#Level
	@Instantiated#extra#Extra
	@Instantiated#nodeBuilder#Instantiator<Node>
	@Received(onlyIfAvailable: true)#token#Token?
	@Received#token#Instantiator<Token>
	@Received#source#Source
	@Instantiated#reader#Reader
	@Instantiated#betaBuilder#Instantiator<Beta>
	@Instantiated#first#FirstValue
	@Received(onlyIfAvailable: true)#second#SecondValue?
	@Received#zeroth#FirstValue
	@Instantiated#gammaBuilder#Instantiator<Gamma>
	@Instantiated#second#SecondValue
	@Instantiated#alphaBuilder#Instantiator<Alpha>
	@Instantiated#zeroth#FirstValue
	@Received(onlyIfAvailable: true)#first#FirstValue?
	@Instantiated#flag#Flag
	@Instantiated#middle#Middle
	@Forwarded#service#Engine
	@Received(onlyIfAvailable: true)#service#Instantiator<Engine>?
	@Received#flag#Flag
	@Received(fulfilledByDependencyNamed: "service", ofType: Engine.self, onlyIfAvailable: true)#renamedService#Engine?
	@Instantiated#flag#LazilyInstantiated<Flag>
	@Instantiated#forwardingBuilder#Instantiator<Forwarding>
	@Instantiated#gauge#Gauge
	@Instantiated#plain#Plain
	@Received#t3Builder#Instantiator<T3>
	@Received#t1Builder#T1
	@Instantiated#t3Builder#Instantiator<T3>
	@Received#t1Builder#Instantiator<T1>
	@Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true)#tokenAlias#Token?
	@Received#other#Other
	@Instantiated#maker#Maker
	@Received(fulfilledByDependencyNamed: "service", ofType: Service.self, onlyIfAvailable: true)#maybeService#Service?
	@Instantiated#consumer#Consumer
	@Instantiated#x0#X0
	@Instantiated#m0Builder#SendableInstantiator<M0>
	@Instantiated#innerBuilder#SendableInstantiator<Middle>
	@Instantiated#outer#Middle
	@Instantiated#analytics#Analytics
	@Received#session#Session
	@Received#session#Token
	@Instantiated#hubBuilder#SendableInstantiator<Hub>
	@Received(onlyIfAvailable: true)#session#Session?
	@Instantiated#link#Link
	@Instantiated#pageBuilder#SendableInstantiator<Page>
	@Instantiated#modelBuilder#SendableInstantiator<Model>
	@Instantiated#widget#SendableLazilyInstantiated<Widget>
	@Instantiated#token#Token
	@Instantiated#widgetBuilder#Instantiator<Widget>
	@Instantiated#step#Step
	@Instantiated#left#Left
	@Instantiated#right#Right
	@Forwarded#token#Token
	@Instantiated#first#First
	@Instantiated#second#Second
	@Instantiated#firstBuilder#Instantiator<First>
	@Instantiated#api#Api
	@Instantiated#serviceHost#LazilyInstantiated<ServiceHost>
	@Instantiated#gadget#Gadget
	@Instantiated#x#Instantiator<X>
	@Instantiated#link2#Link2
	@Instantiated#a1#A1
	@Instantiated#b1#B1
	@Instantiated#link1#Link1
	@Instantiated#link3#Link3
	@Instantiated#link4#Link4
	@Instantiated#b2#B2
	@Instantiated#link5#Link5
	@Instantiated#link6#Link6
	@Instantiated#link7#Link7
	@Instantiated#link8#Link8
	@Instantiated#b3#B3
	@Instantiated#b4#B4
	@Instantiated#client#Client
	@Received(onlyIfAvailable: true)#theme#Theme?
	@Instantiated#gizmoBuilder#SendableInstantiator<Gizmo>
	@Instantiated#mark#Mark
	@Received(onlyIfAvailable: true)#bBuilder#Instantiator<B>?
	@Received#aBuilder#Instantiator<A>
	@Instantiated#flow#Flow
	@Instantiated#a#A
	@Received#mark#Mark
	@Received(onlyIfAvailable: true)#badge#S0Badge?
	@Instantiated#network#any S0Network
	@Instantiated#feedBuilder#SendableInstantiator<S0Feed>
	@Instantiated#badgeReader#S0BadgeReader
	@Instantiated#sheetBuilder#SendableInstantiator<S0Sheet>
	@Instantiated#home#SendableLazilyInstantiated<S0Home>
	@Instantiated#badge#SendableLazilyInstantiated<S0Badge>
	@Received(onlyIfAvailable: true)#badge#S1Badge?
	@Instantiated#network#any S1Network
	@Instantiated#feedBuilder#SendableInstantiator<S1Feed>
	@Instantiated#badgeReader#S1BadgeReader
	@Instantiated#sheetBuilder#SendableInstantiator<S1Sheet>
	@Instantiated#home#SendableLazilyInstantiated<S1Home>
	@Instantiated#badge#SendableLazilyInstantiated<S1Badge>
	@Received(onlyIfAvailable: true)#badge#S2Badge?
	@Instantiated#network#any S2Network
	@Instantiated#feedBuilder#SendableInstantiator<S2Feed>
	@Instantiated#badgeReader#S2BadgeReader
	@Instantiated#sheetBuilder#SendableInstantiator<S2Sheet>
	@Instantiated#home#SendableLazilyInstantiated<S2Home>
	@Instantiated#badge#SendableLazilyInstantiated<S2Badge>
	@Received(onlyIfAvailable: true)#badge#S3Badge?
	@Instantiated#network#any S3Network
	@Instantiated#feedBuilder#SendableInstantiator<S3Feed>
	@Instantiated#badgeReader#S3BadgeReader
	@Instantiated#sheetBuilder#SendableInstantiator<S3Sheet>
	@Instantiated#home#SendableLazilyInstantiated<S3Home>
	@Instantiated#badge#SendableLazilyInstantiated<S3Badge>
	@Instantiated#screenABuilder#Instantiator<ScreenA>
	@Instantiated#screenBBuilder#Instantiator<ScreenB>
	@Received#screenBBuilder#Instantiator<ScreenB>
	@Instantiated#tabXBuilder#Instantiator<TabX>
	@Instantiated#tabYBuilder#Instantiator<TabY>
	@Received#screenABuilder#Instantiator<ScreenA>
	@Received#tabYBuilder#Instantiator<TabY>
	@Received#tabXBuilder#Instantiator<TabX>
	@Instantiated#stepBuilder#Instantiator<Step>
	@Instantiated#screen#Screen0
	@Received#service#any Service
	@Instantiated#service#any Service
	@Instantiated#screen#Screen1
	@Instantiated#screen#Screen2
	@Instantiated#screen#Screen3
	@Instantiated#screen#Screen4
	@Instantiated#screen#Screen5
	@Instantiated#g10#G10
	@Instantiated#g11#G11
	@Instantiated#g12#G12
	@Instantiated#g13#G13
	@Instantiated#g14#G14
	@Instantiated#g15#G15
	@Instantiated#g16#G16
	@Instantiated#g17#G17
	@Instantiated#g18#G18
	@Instantiated#g19#G19
	@Instantiated#network#Network
	@Instantiated#screenA#ScreenA
	@Instantiated#viewModel#ViewModel
	@Received#network#Network
	@Instantiated#middle11#Middle11
	@Instantiated#middle12#Middle12
	@Instantiated#middle13#Middle13
	@Instantiated#middle14#Middle14
	@Instantiated#middle15#Middle15
	@Instantiated#middle8#Middle8
	@Instantiated#middle9#Middle9
	@Instantiated#middle10#Middle10
	@Instantiated#detailBuilder#SendableInstantiator<Detail>
	@Instantiated#chain11#Chain11
	@Instantiated#chain12#Chain12
	@Instantiated#chain13#Chain13
	@Instantiated#chain14#Chain14
	@Instantiated#chain15#Chain15
	@Instantiated#chain4#Chain4
	@Instantiated#chain5#Chain5
	@Instantiated#chain6#Chain6
	@Instantiated#chain7#Chain7
	@Instantiated#chain8#Chain8
	@Instantiated#chain9#Chain9
	@Instantiated#chain10#Chain10
	@Instantiated#chain0Builder#Instantiator<Chain0>
	@Instantiated#otherChain1#OtherChain1
	@Instantiated#otherChain2#OtherChain2
	@Instantiated#otherChain3#OtherChain3
	@Instantiated#otherChain11#OtherChain11
	@Instantiated#otherChain12#OtherChain12
	@Instantiated#otherChain13#OtherChain13
	@Instantiated#otherChain14#OtherChain14
	@Instantiated#otherChain15#OtherChain15
	@Instantiated#otherChain4#OtherChain4
	@Instantiated#otherChain5#OtherChain5
	@Instantiated#otherChain6#OtherChain6
	@Instantiated#otherChain7#OtherChain7
	@Instantiated#otherChain8#OtherChain8
	@Instantiated#otherChain9#OtherChain9
	@Instantiated#otherChain10#OtherChain10
	@Instantiated#ring2Builder#Instantiator<Ring2>
	@Instantiated#ring1Builder#SendableInstantiator<Ring1>
	@Instantiated#screen#Instantiator<Screen>
	@Instantiated#feedScreen#Screen
	@Instantiated#ticker#Ticker
	@Received#ticker#Ticker
	@Instantiated#t4Builder#Instantiator<T4x2>
	@Instantiated#t3Builder#Instantiator<T3x2>
	@Instantiated#t8Builder#Instantiator<T8x2>
	@Instantiated#t2Builder#Instantiator<T2x2>
	@Received#t8Builder#Instantiator<T8x2>
	@Received#t2Builder#Instantiator<T2x2>
	@Instantiated#t4Builder#Instantiator<T4x3>
	@Instantiated#t3Builder#Instantiator<T3x3>
	@Received#t8Builder#Instantiator<T8x3>
	@Received#t2Builder#Instantiator<T2x3>
	@Instantiated#t4Builder#Instantiator<T4x4>
	@Instantiated#t3Builder#Instantiator<T3x4>
	@Instantiated#t8Builder#Instantiator<T8x4>
	@Instantiated#t2Builder#Instantiator<T2x4>
	@Received#t8Builder#Instantiator<T8x4>
	@Received#t2Builder#Instantiator<T2x4>
	@Instantiated#homeBuilder#Instantiator<Home>
	@Instantiated#shed#Shed
	@Instantiated#lamp#Lamp
	@Instantiated#lampBuilder#Instantiator<Lamp>
	@Instantiated#childBuilder#Instantiator<Child>
	@Instantiated#cBuilder#SendableInstantiator<C>
	@Instantiated#child0#Child0
	@Instantiated#child1#Child1
	@Instantiated#child2#Child2
	@Instantiated#child3#Child3
	@Instantiated#child4#Child4
	@Instantiated#child5#Child5
	@Instantiated#child6#Child6
	@Instantiated#child7#Child7
	@Instantiated#child8#Child8
	@Instantiated#child9#Child9
	@Instantiated#child10#Child10
	@Instantiated#child11#Child11
	@Instantiated#child12#Child12
	@Instantiated#child13#Child13
	@Instantiated#child14#Child14
	@Instantiated#child15#Child15
	@Instantiated#child16#Child16
	@Instantiated#child17#Child17
	@Instantiated#child18#Child18
	@Instantiated#child19#Child19
	@Received#bBuilder#Instantiator<B>
	@Instantiated#holderBuilder#SendableInstantiator<Holder>
	@Instantiated#holder#Holder
	@Instantiated#innerABuilder#SendableInstantiator<A>
	@Received(onlyIfAvailable: true)#bBuilder#SendableInstantiator<B>?
	@Received(onlyIfAvailable: true)#aBuilder#SendableInstantiator<A>?
	@Instantiated#otherABuilder#SendableInstantiator<A>
	@Received(onlyIfAvailable: true)#service#Engine?
	@Received(fulfilledByDependencyNamed: "service", ofType: Engine.self, onlyIfAvailable: true)#other#Engine?
	@Instantiated#outer#Outer
	@Instantiated#innerBuilder#Instantiator<Inner>
	@Instantiated#outerBuilder#SendableInstantiator<Outer>
	@Instantiated#middleBuilder#Instantiator<Middle>
	@Instantiated#repeatingBuilder#Instantiator<Repeating>
	@Instantiated#middleBuilder#SendableInstantiator<Middle>
	@Instantiated#token#Unbuildable
	@Instantiated#leafBuilder#SendableInstantiator<Leaf>
	@Received#token#Unbuildable
	@Instantiated#loopBuilder#Instantiator<Loop>
	@Instantiated#rootBuilder#SendableInstantiator<Root>
	@Instantiated#loopBuilder#SendableInstantiator<Loop>
	@Instantiated#firstBuilder#SendableInstantiator<Middle>
	@Instantiated#secondBuilder#SendableInstantiator<Middle>
	@Received#nodeBuilder#Instantiator<Node>
	@Instantiated#node#Node
	@Received(onlyIfAvailable: true)#id#Int?
	@Instantiated#session#Session
	@Received#screen#Screen
	@Instantiated#kitPart#any KitPartApi
	@Instantiated#gadget#any GadgetApi
	@Instantiated#shared#Shared
	@Instantiated#leftBuilder#SendableInstantiator<Left>
	@Instantiated#rightBuilder#SendableInstantiator<Right>
	@Instantiated#loopA#LoopA
	@Instantiated#loopBBuilder#Instantiator<LoopB>
	@Instantiated#loopABuilder#Instantiator<LoopA>
	@Instantiated#partBuilder#Instantiator<Part>
	@Received#childBuilder#Instantiator<Child>
	@Instantiated#user#User
	@Received#apiBuilder#Gizmo
	@Instantiated#apiBuilder#Gizmo
	@Instantiated#helper#Helper
	@Forwarded#name#String
	@Instantiated(fulfilledByType: "LiveService")#serviceBuilder#ErasedInstantiator<Void, any Service>
	@Forwarded#session#LazilyInstantiated<Session>
	@Instantiated#row#Row
	@Instantiated(fulfilledByType: "NamedService")#namedBuilder#ErasedInstantiator<String, any Service>
	@Instantiated#engine#Engine
	@Instantiated#carBuilder#SendableInstantiator<Car>
	@Received(onlyIfAvailable: true)#items#LazilyInstantiated<Value>?
	@Instantiated#garage#Garage
	@Instantiated#serviceBuilder#Helper
	@Instantiated#inner#Inner
	@Instantiated#panel#Widget
	@Instantiated#card#Card
	@Instantiated#storeBuilder#Instantiator<Store>
	@Instantiated#anchor#Anchor
	@Received(onlyIfAvailable: true)#tag#Tag?
	@Received#anchor#Anchor
	@Instantiated#cBuilder#Instantiator<C>
	@Instantiated#tag#Tag
	@Instantiated#helper#DefaultHelper
	@Instantiated#a#LazilyInstantiated<A>
	@Instantiated#c#C
	@Instantiated#hostBuilder#Instantiator<Host>
	@Instantiated#workerBuilder#SendableInstantiator<Worker>
	@Instantiated#contentBuilder#SendableInstantiator<Content>
	@Instantiated#k#K
	@Received(fulfilledByDependencyNamed: "tag", ofType: Tag.self, onlyIfAvailable: true)#label#Tag?
	@Instantiated#e#E
	@Instantiated#eBuilder#Instantiator<E>
	@Instantiated#qBuilder#Instantiator<Q>
	@Instantiated#mBuilder#Instantiator<M>
	@Instantiated#tBuilder#Instantiator<T>
	@Instantiated#other#Other
	@Instantiated#mid#Mid
	@Instantiated#dBuilder#Instantiator<D>
	@Instantiated#sBuilder#Instantiator<S>
	@Instantiated#rBuilder#Instantiator<R>
	@Instantiated#xBuilder#Instantiator<X>
	@Received#token#LazilyInstantiated<TokenProtocol>
	@Received#token#TokenProtocol
	@Received(fulfilledByDependencyNamed: "token", ofType: Token.self)#token#TokenProtocol
	@Received#gauge#Gauge
	@Instantiated#helper#LazilyInstantiated<Helper>
	@Received(onlyIfAvailable: true)#helper#LazilyInstantiated<Helper>?
	@Instantiated#t4Builder#Instantiator<T4>
	@Received(onlyIfAvailable: true)#t3#T3?
	@Instantiated#link2Builder#Instantiator<Link2>
	@Instantiated#link3Builder#Instantiator<Link3>
	@Instantiated#link4Builder#Instantiator<Link4>
	@Instantiated#link5Builder#Instantiator<Link5>
	@Instantiated#link6Builder#Instantiator<Link6>
	@Instantiated#link7Builder#Instantiator<Link7>
	@Instantiated#link8Builder#Instantiator<Link8>
	@Instantiated#gamma#Gamma
	@Instantiated(fulfilledByType: "LoggedInFlow")#flow#Flow
	@Instantiated(fulfilledByType: "SettingsFlow")#flow#Flow
	@Instantiated#delta#Delta
	@Instantiated#alpha#Alpha
	@Instantiated#wing#Wing
	@Instantiated#annexHomeBuilder#Instantiator<Home>
	@Instantiated#aBuilder#Instantiator<Leaf>
	@Instantiated#aBuilder_Leaf#Instantiator<Leaf>
	@Instantiated#poller#Poller
	@Instantiated#t5Builder#SendableInstantiator<T5>
	@Instantiated#t1#T1
	@Instantiated#t0#T0
	@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true)#anyT3Builder#SendableErasedInstantiator<T3?, AnyT3>
	@Instantiated#t2#T2
	@Instantiated(fulfilledByType: "T5", erasedToConcreteExistential: true)#anyT5Builder#ErasedInstantiator<T2, AnyT5>
	@Received(onlyIfAvailable: true)#anyT3Builder#SendableErasedInstantiator<T3?, AnyT3>?
	@Received#t5Builder#SendableInstantiator<T5>
	@Forwarded#t1#T3?
	@Instantiated#t2Builder#SendableInstantiator<T2>
	@Forwarded#t2#T2
	@Instantiated#t1Builder#SendableInstantiator<T1>
	@Instantiated#secondBuilder#Instantiator<Second>
	@Instantiated#pageBuilder#Instantiator<Page>
	@Received(onlyIfAvailable: true)#value#Value?
	@Instantiated(fulfilledByType: "Node", erasedToConcreteExistential: true)#nodeBuilder#ErasedInstantiator<(), AnyNode>
	@Received(fulfilledByDependencyNamed: "nodeBuilder", ofType: ErasedInstantiator<(), AnyNode>.self, erasedToConcreteExistential: true)#childBuilder#AnyNodeFactory
	@Received(onlyIfAvailable: true)#leafAlias#Leaf?
	@Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self)#leafAlias#Leaf
	@Received(onlyIfAvailable: true)#tokenBuilder#Instantiator<Token>?
	@Received(onlyIfAvailable: true)#session#LazilyInstantiated<Session>?
	@Received#session#LazilyInstantiated<Session>
	@Instantiated#cardBuilder#Instantiator<Card>
	@Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true)#renamedLeaf#Leaf?
	@Received(onlyIfAvailable: true)#leaf#Unbuildable?
	@Received(fulfilledByDependencyNamed: "session", ofType: LazilyInstantiated<Session>.self)#lazySession#LazilyInstantiated<Session>
	@Received#garage#Garage
	@Received(fulfilledByDependencyNamed: "user", ofType: User.self)#account#User
	@Instantiated#profile#Profile
	@Instantiated#childBuilder#SendableInstantiator<Child>
	@Received#service#LazilyInstantiated<Service>
	@Instantiated#banner#Banner
	@Received#nodeBuilder#SendableInstantiator<Node>
	@Received#formSession#LazilyInstantiated<FormSession>
	@Received#formSession#FormMark
	@Received(fulfilledByDependencyNamed: "formSession", ofType: FormSession.self)#currentFormSession#FormSession
	@Instantiated#feed#Feed
	@Received(onlyIfAvailable: true)#t4Builder#Instantiator<T4>?
	@Received#other#LazilyInstantiated<Other>
	@Instantiated#seam#Seam
	@Forwarded#key#Key
	@Instantiated#vault#Vault
	@Received(onlyIfAvailable: true)#key#Key?
	@Instantiated#b#LazilyInstantiated<B>
	@Received#note#Note
	@Instantiated#note#Note
	@Instantiated#side#Side
	@Received#tag#Tag
	@Received(fulfilledByDependencyNamed: "analytics", ofType: Analytics.self, onlyIfAvailable: true)#analytics#EventTracker?
	@Instantiated#analytics#LazilyInstantiated<Analytics>
	@Received(fulfilledByDependencyNamed: "analytics", ofType: EventTracker.self, erasedToConcreteExistential: true)#analytics#AnyTracker
	@Received(fulfilledByDependencyNamed: "analytics", ofType: Analytics.self)#analytics#EventTracker
	@Instantiated#member0Builder#Instantiator<Member0>
	@Instantiated#member1Builder#Instantiator<Member1>
	@Instantiated#member2Builder#Instantiator<Member2>
	@Received(onlyIfAvailable: true)#label0#Label0?
	@Received(onlyIfAvailable: true)#label1#Label1?
	@Received(onlyIfAvailable: true)#label2#Label2?
	@Instantiated#label0#LazilyInstantiated<Label0>
	@Instantiated#hubBuilder#Instantiator<Hub>
	@Instantiated#label1#LazilyInstantiated<Label1>
	@Instantiated#label2#LazilyInstantiated<Label2>
	@Instantiated#bikeBuilder#Instantiator<Bike>
	@Instantiated#wheel#Wheel
	@Instantiated#van#LazilyInstantiated<Van>
	@Instantiated#leaf#LazilyInstantiated<Leaf>
	@Instantiated#looper#Looper
	@Received#loopBuilder#Instantiator<Loop>
	@Instantiated#kiwi#Shared
	@Instantiated#apple#Shared
	@Instantiated#zebra#Shared
	@Instantiated#mango#Shared
	@Instantiated#cedar#Shared
	@Instantiated#quail#Shared
	@Instantiated#birch#Shared
	@Instantiated#ostrich#Shared
	@Instantiated#yak#Shared
	@Instantiated#lemon#Shared
	@Instantiated#fig#Shared
	@Instantiated#walnut#Shared
	@Instantiated#heron#Shared
	@Instantiated#date#Shared
	@Instantiated#umbra#Shared
	@Instantiated#newt#Shared
	@Instantiated#panda#Shared
	@Instantiated#raven#Shared
	@Instantiated#grape#Shared
	@Instantiated#toucan#Shared
	@Instantiated#firstShared#SendableInstantiator<Shared>
	@Instantiated#secondShared#SendableLazilyInstantiated<Shared>
	@Instantiated#firstShared#SendableLazilyInstantiated<Shared>
	@Instantiated#secondShared#SendableInstantiator<Shared>
	@Instantiated#secondShared#Instantiator<Shared>
	@Instantiated#firstShared#Instantiator<Shared>
	@Received#screenBuilder#Instantiator<Screen>
	@Instantiated#screenBuilder_received#Instantiator<Other>
	@Instantiated#screenBuilder_received#Instantiator<Flow>
	@Instantiated#tail#Tail
	@Received(fulfilledByDependencyNamed: "session", ofType: Session.self)#screenBuilder_received#Session
	@Instantiated#midBuilder#Instantiator<Mid>
	@Instantiated#theme#LazilyInstantiated<Theme>
	@Instantiated#homeBuilder#Instantiator<Den>
	@Instantiated#roomBuilder#Instantiator<Room>
	@Instantiated#caveBuilder#Instantiator<Cave>
	@Instantiated#membertBuilder#Instantiator<Membert>
	@Instantiated#membersBuilder#Instantiator<Members>
	@Instantiated#memberrBuilder#Instantiator<Memberr>
	@Instantiated#memberqBuilder#Instantiator<Memberq>
	@Instantiated#memberpBuilder#Instantiator<Memberp>
	@Instantiated#memberoBuilder#Instantiator<Membero>
	@Instantiated#membernBuilder#Instantiator<Membern>
	@Instantiated#membermBuilder#Instantiator<Memberm>
	@Instantiated#memberlBuilder#Instantiator<Memberl>
	@Instantiated#memberkBuilder#Instantiator<Memberk>
	@Instantiated#memberjBuilder#Instantiator<Memberj>
	@Instantiated#memberiBuilder#Instantiator<Memberi>
	@Instantiated#memberhBuilder#Instantiator<Memberh>
	@Instantiated#membergBuilder#Instantiator<Memberg>
	@Instantiated#memberfBuilder#Instantiator<Memberf>
	@Instantiated#membereBuilder#Instantiator<Membere>
	@Instantiated#memberdBuilder#Instantiator<Memberd>
	@Instantiated#membercBuilder#Instantiator<Memberc>
	@Instantiated#memberbBuilder#Instantiator<Memberb>
	@Instantiated#memberaBuilder#Instantiator<Membera>
	@Forwarded#id#String
	@Received#id#String
	@Received(onlyIfAvailable: true)#id#String?
	@Instantiated#link0#Link0
	@Instantiated#link9#Link9
	@Instantiated#link10#Link10
	@Instantiated#link11#Link11
	@Instantiated#link12#Link12
	@Instantiated#link13#Link13
	@Instantiated#link14#Link14
	@Instantiated#link15#Link15
	@Instantiated#child#LazilyInstantiated<Child>
	@Forwarded#value#Zeta
	@Received#panel#ZetaPanel
	@Instantiated#workerBuilder#SendableInstantiator<ZetaWorker>
	@Received#value#LazilyInstantiated<Zeta>
	@Received#value#Zeta
	@Forwarded#value#Alpha
	@Received#panel#AlphaPanel
	@Instantiated#workerBuilder#SendableInstantiator<AlphaWorker>
	@Received#value#LazilyInstantiated<Alpha>
	@Received#value#Alpha
	@Received#token#SendableLazilyInstantiated<Token>
	@Received#token#LazilyInstantiated<Token>
	@Received#clock#Clock
	@Received#clock#LazilyInstantiated<Clock>
	@Received#clock#SendableLazilyInstantiated<Clock>
	@Instantiated(fulfilledByType: "ShareService", erasedToConcreteExistential: true)#anyShareApi#AnyShareApi
	@Instantiated#shareApi#ShareApi
	@Instantiated#shareTicker#ShareTicker
	@Instantiated#icon#Icon
	@Instantiated#viewModel#FirstChild
	@Instantiated#viewModel#SecondChild
	@Instantiated#repository#FirstRepository
	@Instantiated#repository#SecondRepository
	@Instantiated#holeBuilder#Instantiator<Hole>
	@Received#holeBuilder#Instantiator<Hole>.Builder#@escaping Instantiator<Hole>.Builder
	@Instantiated#member00Builder#Instantiator<Member00>
	@Instantiated#member01Builder#Instantiator<Member01>
	@Instantiated#member02Builder#Instantiator<Member02>
	@Instantiated#member03Builder#Instantiator<Member03>
	@Instantiated#member04Builder#Instantiator<Member04>
	@Instantiated#member05Builder#Instantiator<Member05>
	@Instantiated#member06Builder#Instantiator<Member06>
	@Instantiated#member07Builder#Instantiator<Member07>
	@Instantiated#member08Builder#Instantiator<Member08>
	@Instantiated#member09Builder#Instantiator<Member09>
	@Instantiated#member10Builder#Instantiator<Member10>
	@Instantiated#member11Builder#Instantiator<Member11>
	@Instantiated#member12Builder#Instantiator<Member12>
	@Instantiated#member13Builder#Instantiator<Member13>
	@Instantiated#member14Builder#Instantiator<Member14>
	@Instantiated#member15Builder#Instantiator<Member15>
	@Instantiated#member16Builder#Instantiator<Member16>
	@Instantiated#member17Builder#Instantiator<Member17>
	@Instantiated#member18Builder#Instantiator<Member18>
	@Instantiated#member19Builder#Instantiator<Member19>
	@Instantiated#member20Builder#Instantiator<Member20>
	@Instantiated#badgeBuilder#Instantiator<Badge>
	@Instantiated#shelfBuilder#SendableInstantiator<Shelf>
	@Instantiated#shelf#Shelf
	@Instantiated#session#SendableLazilyInstantiated<Session>
	@Instantiated#feedBuilder#Instantiator<Feed>
	@Instantiated#inbox#Inbox
	@Instantiated#outbox#Outbox
	@Instantiated#deskBuilder#SendableInstantiator<Desk>
	@Instantiated#shelfBuilder#Instantiator<Shelf>
	@Instantiated#desk#LazilyInstantiated<Desk>
	@Received(onlyIfAvailable: true)#session#SendableLazilyInstantiated<Session>?
	@Instantiated#reader#LazilyInstantiated<Reader>
	@Instantiated#listBuilder#Instantiator<List>
	@Received#helper#Helper
	@Received(fulfilledByDependencyNamed: "service", ofType: Service.self, onlyIfAvailable: true)#renamedService#Service?
	@Instantiated#relay#Relay
	@Received(fulfilledByDependencyNamed: "renamedService", ofType: Service?.self, onlyIfAvailable: true)#renamedAgain#Service?
	@Instantiated#store#LazilyInstantiated<Store>
	@Instantiated#avatar#SendableLazilyInstantiated<Avatar>
	@Forwarded#hub#Hub?
	@Received#lazyShelf#LazilyInstantiated<Shelf>
	@Received(onlyIfAvailable: true)#lazyShelf#LazilyInstantiated<Shelf>?
	@Received(onlyIfAvailable: true)#hub#Hub?
	@Received#pageBuilder#Instantiator<Page>
	@Received#hub#Hub
	@Instantiated#lazyShelf#LazilyInstantiated<Shelf>
	@Instantiated#host#Host
	@Instantiated#session#LazilyInstantiated<Session>
	@Received(onlyIfAvailable: true)#holder#Holder?
	@Instantiated#holderBuilder#Instantiator<Holder>
	@Received(onlyIfAvailable: true)#items#Instantiator<Value>?
	@Received#pageBuilderAlias#Instantiator<Page>?
	@Received#items#LazilyInstantiated<Value>
	@Received(onlyIfAvailable: true)#token#Badge?
	@Received#holder#Holder
	@Received(fulfilledByDependencyNamed: "session", ofType: LazilyInstantiated<Session>.self, onlyIfAvailable: true)#renamedSession#LazilyInstantiated<Session>?
	@Instantiated#rootBuilder#Instantiator<Root>
	@Received#peer#Peer
	@Instantiated(onlyIfAvailable: true)#token#Token?
	@Received#node#Other
	@Instantiated#service#ServiceProtocol
	@Instantiated(fulfilledByType: "ConcreteService")#serviceBuilder#ErasedInstantiator<(), ServiceProtocol>
	@Received(fulfilledByDependencyNamed: "tag", ofType: Tag.self, onlyIfAvailable: true)#renamedTag#Tag?
	@Instantiated#thirdBuilder#Instantiator<Third>
	@Received(onlyIfAvailable: true)#t3#T3x1?
	@Received(onlyIfAvailable: true)#t3#T3x2?
	@Instantiated#t2Builder#Instantiator<T2x3>
	@Instantiated#t8Builder#Instantiator<T8x3>
	@Received(onlyIfAvailable: true)#t3#T3x3?
	@Received(onlyIfAvailable: true)#t3#T3x4?
	@Instantiated#t3Builder#Instantiator<T3x5>
	@Instantiated#t4Builder#Instantiator<T4x5>
	@Instantiated#t2Builder#Instantiator<T2x5>
	@Instantiated#t8Builder#Instantiator<T8x5>
	@Received#t2Builder#Instantiator<T2x5>
	@Received(onlyIfAvailable: true)#t3#T3x5?
	@Received#t8Builder#Instantiator<T8x5>
	@Instantiated#t3Builder#Instantiator<T3x6>
	@Instantiated#t4Builder#Instantiator<T4x6>
	@Instantiated#t2Builder#Instantiator<T2x6>
	@Instantiated#t8Builder#Instantiator<T8x6>
	@Received#t2Builder#Instantiator<T2x6>
	@Received(onlyIfAvailable: true)#t3#T3x6?
	@Received#t8Builder#Instantiator<T8x6>
	@Instantiated#t3Builder#Instantiator<T3x7>
	@Instantiated#t4Builder#Instantiator<T4x7>
	@Instantiated#t2Builder#Instantiator<T2x7>
	@Instantiated#t8Builder#Instantiator<T8x7>
	@Received#t2Builder#Instantiator<T2x7>
	@Received(onlyIfAvailable: true)#t3#T3x7?
	@Received#t8Builder#Instantiator<T8x7>
	@Instantiated#t3Builder#Instantiator<T3x8>
	@Instantiated#t4Builder#Instantiator<T4x8>
	@Instantiated#t2Builder#Instantiator<T2x8>
	@Instantiated#t8Builder#Instantiator<T8x8>
	@Received#t2Builder#Instantiator<T2x8>
	@Received(onlyIfAvailable: true)#t3#T3x8?
	@Received#t8Builder#Instantiator<T8x8>
	@Received(fulfilledByDependencyNamed: "session", ofType: Session.self, onlyIfAvailable: true)#aliasedSession#Session?
	@Received(onlyIfAvailable: true)#logger#Logger?
	@Instantiated#t5#T5
	@Received(onlyIfAvailable: true)#t3Builder#Instantiator<T3>?
	@Instantiated#x#LazilyInstantiated<X>
	@Instantiated#entry0#Entry0
	@Instantiated#zeta#Zeta
	@Instantiated#early#Early
	@Received(onlyIfAvailable: true)#alpha#Alpha?
	@Received(onlyIfAvailable: true)#zeta#Zeta?
	@Instantiated#screen0Builder#Instantiator<Screen0>
	@Instantiated#screen1Builder#Instantiator<Screen1>
	@Instantiated#model#Model
	@Instantiated#screen2Builder#Instantiator<Screen2>
	@Instantiated#screen3Builder#Instantiator<Screen3>
	@Instantiated#pane2#Pane2
	@Received#model#Model
	@Instantiated#screen4Builder#Instantiator<Screen4>
	@Received(fulfilledByDependencyNamed: "zeta", ofType: Zeta.self)#renamedZeta#Zeta
	@Instantiated#third#Third
	@Instantiated#midA#MidA
	@Instantiated#midB#MidB
	@Instantiated#editor#Editor
	@Instantiated#previewBuilder#SendableInstantiator<Preview>
	@Instantiated#editor#SendableLazilyInstantiated<Editor>
	@Instantiated#status#Status
	@Received#editor#Editor
	@Instantiated#ringBuilder#Instantiator<Ring>
	@Instantiated#ballBuilder#Instantiator<Ball>
	@Instantiated#otherHomeBuilder#Instantiator<Home>
	@Instantiated#hall#Hall
	@Instantiated#t5Builder#Instantiator<T5>
	@Instantiated#t6Builder#Instantiator<T6>
	@Instantiated#t6Builder#SendableInstantiator<T6>
	@Instantiated#na1#A1
	@Instantiated#nb1#B1
	@Instantiated#sa1#Instantiator<A1>
	@Instantiated#na2#A2
	@Instantiated#nb2#B2
	@Instantiated#sb1#Instantiator<B1>
	@Instantiated#sa2#Instantiator<A2>
	@Instantiated#na3#A3
	@Instantiated#nb3#B3
	@Instantiated#sb2#Instantiator<B2>
	@Instantiated#sa3#Instantiator<A3>
	@Instantiated#na4#A4
	@Instantiated#nb4#B4
	@Instantiated#sb3#Instantiator<B3>
	@Instantiated#sa4#Instantiator<A4>
	@Instantiated#sb4#Instantiator<B4>
	@Instantiated#na5#A5
	@Instantiated#nb5#B5
	@Instantiated#sa5#Instantiator<A5>
	@Instantiated#sb5#Instantiator<B5>
	@Instantiated#service0#Service0
	@Instantiated#service1#Service1
	@Instantiated#service2#Service2
	@Instantiated#service3#Service3
	@Instantiated#service4#Service4
	@Instantiated#service5#Service5
	@Instantiated#service6#Service6
	@Instantiated#service7#Service7
	@Received#service0#Service0
	@Received#service1#Service1
	@Received#service2#Service2
	@Received#service3#Service3
	@Received#service4#Service4
	@Instantiated#screen5Builder#Instantiator<Screen5>
	@Received#service5#Service5
	@Instantiated#screen6Builder#Instantiator<Screen6>
	@Received#service6#Service6
	@Instantiated#screen7Builder#Instantiator<Screen7>
	@Received#service7#Service7
	@Instantiated#service8#Service8
	@Instantiated#service9#Service9
	@Instantiated#service10#Service10
	@Instantiated#service11#Service11
	@Instantiated#service12#Service12
	@Instantiated#service13#Service13
	@Instantiated#service14#Service14
	@Instantiated#service15#Service15
	@Instantiated#screen8Builder#Instantiator<Screen8>
	@Received#service8#Service8
	@Instantiated#screen9Builder#Instantiator<Screen9>
	@Received#service9#Service9
	@Instantiated#screen10Builder#Instantiator<Screen10>
	@Received#service10#Service10
	@Instantiated#screen11Builder#Instantiator<Screen11>
	@Received#service11#Service11
	@Instantiated#screen12Builder#Instantiator<Screen12>
	@Received#service12#Service12
	@Instantiated#screen13Builder#Instantiator<Screen13>
	@Received#service13#Service13
	@Instantiated#screen14Builder#Instantiator<Screen14>
	@Received#service14#Service14
	@Instantiated#screen15Builder#Instantiator<Screen15>
	@Received#service15#Service15
	@Instantiated#mockedStore#MockedStore
	@Instantiated#counter#Counter
	@Received(onlyIfAvailable: true)#panelBuilder#SendableInstantiator<Panel>?
	@Forwarded#card#SendableLazilyInstantiated<Card>
	@Instantiated(fulfilledByType: "Panel", erasedToConcreteExistential: true)#anyPanelBuilder#SendableErasedInstantiator<(), AnyPanel>
	@Instantiated#panelBuilder#SendableInstantiator<Panel>
	@Instantiated#cardBuilder#SendableInstantiator<Card>
	@Received(onlyIfAvailable: true)#card#Card?
	@Received#badgeBuilder#SendableInstantiator<Badge>
	@Instantiated#extra#SendableInstantiator<Hub>
	@Instantiated#badgeBuilder#SendableInstantiator<Badge>
	@Instantiated#c2#T2
	@Instantiated#c3Builder#Instantiator<T3>
	@Instantiated#c5#T5
	@Received#y#Y
	@Forwarded#y#X
	@Received(fulfilledByDependencyNamed: "y", ofType: X.self, onlyIfAvailable: true)#y2#X?
	@Received(fulfilledByDependencyNamed: "hidden", ofType: HiddenLeaf.self, onlyIfAvailable: true)#hiddenAlias#HiddenLeaf?
	@Received(onlyIfAvailable: true)#hidden#HiddenOther?
	@Instantiated#hiddenChild#HiddenChild
	@Instantiated#hidden#HiddenLeaf
	@Received#hiddenPromoted#HiddenPromoted
	@Instantiated#leaf#HiddenLeaf
	@Received#analytics#Analytics
	@Received#analytics#LazilyInstantiated<Analytics>
	@Instantiated(fulfilledByType: "Concrete", erasedToConcreteExistential: true)#service#AnyService
	@Instantiated(fulfilledByType: "Holder", erasedToConcreteExistential: true)#holder#AnyService
	@Instantiated(fulfilledByType: "Named", erasedToConcreteExistential: true)#serviceBuilder#ErasedInstantiator<String, AnyService>
	@Instantiated(fulfilledByType: "Holder", erasedToConcreteExistential: true)#holderBuilder#ErasedInstantiator<(), AnyService>
	@Instantiated(fulfilledByType: "Concrete")#plainBuilder#ErasedInstantiator<(), any Service>
	@Instantiated#b#B
	@Instantiated#userService#any UserService
	@Instantiated#profileBuilder#SendableInstantiator<SendableProfile>
	@Instantiated#userService#LazilyInstantiated<any UserService>
	@Instantiated#settings#Settings
	@Instantiated#workerBuilder#SendableInstantiator<SendableWorker>
	@Instantiated#gadgetBuilder#Instantiator<Gadget>
	@Instantiated#ledger#Ledger
	@Instantiated#account#Account
	@Instantiated#profileBuilder#Instantiator<Profile>
	@Instantiated#screenCBuilder#Instantiator<ScreenC>
	@Received#screenCBuilder#Instantiator<ScreenC>
	@Instantiated#flowA#Flow
	@Instantiated#flowB#Flow
	"""

	/// The declarations the apps hold, one a line, numbered from 0: `M~module~imports~sees`, which begins a module;
	/// `C~arguments~name~conformances~access~properties`, an `@Instantiable` final class whose properties are numbers of
	/// `propertyTable`; `S~text`, any other `@Instantiable` class whose properties
	/// the fuzzer reads from its text; `R~text`, any other declaration. A text is as the test wrote it, its line breaks spelled `^`.
	static let declarationTable = """
	M~Base~~
	R~public protocol Api0: Sendable {}
	R~public protocol Api1: Sendable {}
	R~public protocol Api2: Sendable {}
	M~Feat~Base~
	R~@Instantiable(generateMock: .public)^public struct F: Instantiable {^    init(api0: any Api0, api1: any Api1, api2: any Api2) {^        self.api0 = api0^        self.api1 = api1^        self.api2 = api2^    }^^    @Instantiated public let api0: any Api0^    @Instantiated public let api1: any Api1^    @Instantiated public let api2: any Api2^}
	M~App~Base Feat~
	R~@Instantiable(fulfillingAdditionalTypes: [(any Api0).self])^public struct Live0: Api0, Instantiable {^    public init() {}^}
	R~@Instantiable(fulfillingAdditionalTypes: [(any Api1).self])^public struct Live1: Api1, Instantiable {^    public init() {}^}
	R~@Instantiable(fulfillingAdditionalTypes: [(any Api2).self])^public struct Live2: Api2, Instantiable {^    public init() {}^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(f: F) {^        self.f = f^    }^^    @Instantiated public let f: F^}
	R~@Instantiable(generateMock: true)^public struct Root0: Instantiable {^    public init(f: F, api0: Live0, api0Builder: Live0, api1: Live1, api1Builder: Live1, api2: Live2, api2Builder: Live2) {^        self.f = f^        self.api0 = api0^        self.api0Builder = api0Builder^        self.api1 = api1^        self.api1Builder = api1Builder^        self.api2 = api2^        self.api2Builder = api2Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api0: Live0^    @Instantiated public let api0Builder: Live0^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^    @Instantiated public let api2: Live2^    @Instantiated public let api2Builder: Live2^}
	R~@Instantiable(generateMock: true)^public struct Root1: Instantiable {^    public init(f: F, api0: Live0, api2Builder: Live2, api2: Live2, api1Builder: Live1, api1: Live1, api0Builder: Live0) {^        self.f = f^        self.api0 = api0^        self.api2Builder = api2Builder^        self.api2 = api2^        self.api1Builder = api1Builder^        self.api1 = api1^        self.api0Builder = api0Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api0: Live0^    @Instantiated public let api2Builder: Live2^    @Instantiated public let api2: Live2^    @Instantiated public let api1Builder: Live1^    @Instantiated public let api1: Live1^    @Instantiated public let api0Builder: Live0^}
	R~@Instantiable(generateMock: true)^public struct Root2: Instantiable {^    public init(f: F, api1: Live1, api1Builder: Live1, api2: Live2, api2Builder: Live2, api0: Live0, api0Builder: Live0) {^        self.f = f^        self.api1 = api1^        self.api1Builder = api1Builder^        self.api2 = api2^        self.api2Builder = api2Builder^        self.api0 = api0^        self.api0Builder = api0Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^    @Instantiated public let api2: Live2^    @Instantiated public let api2Builder: Live2^    @Instantiated public let api0: Live0^    @Instantiated public let api0Builder: Live0^}
	R~@Instantiable(generateMock: true)^public struct Root3: Instantiable {^    public init(f: F, api1: Live1, api0Builder: Live0, api0: Live0, api2Builder: Live2, api2: Live2, api1Builder: Live1) {^        self.f = f^        self.api1 = api1^        self.api0Builder = api0Builder^        self.api0 = api0^        self.api2Builder = api2Builder^        self.api2 = api2^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api0Builder: Live0^    @Instantiated public let api0: Live0^    @Instantiated public let api2Builder: Live2^    @Instantiated public let api2: Live2^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root4: Instantiable {^    public init(f: F, api2: Live2, api2Builder: Live2, api0: Live0, api0Builder: Live0, api1: Live1, api1Builder: Live1) {^        self.f = f^        self.api2 = api2^        self.api2Builder = api2Builder^        self.api0 = api0^        self.api0Builder = api0Builder^        self.api1 = api1^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api2: Live2^    @Instantiated public let api2Builder: Live2^    @Instantiated public let api0: Live0^    @Instantiated public let api0Builder: Live0^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root5: Instantiable {^    public init(f: F, api2: Live2, api1Builder: Live1, api1: Live1, api0Builder: Live0, api0: Live0, api2Builder: Live2) {^        self.f = f^        self.api2 = api2^        self.api1Builder = api1Builder^        self.api1 = api1^        self.api0Builder = api0Builder^        self.api0 = api0^        self.api2Builder = api2Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api2: Live2^    @Instantiated public let api1Builder: Live1^    @Instantiated public let api1: Live1^    @Instantiated public let api0Builder: Live0^    @Instantiated public let api0: Live0^    @Instantiated public let api2Builder: Live2^}
	R~@Instantiable(generateMock: true)^public struct Root6: Instantiable {^    public init(f: F, api0: Live0, api0Builder: Live0, api1: Live1, api1Builder: Live1, api2: Live2, api2Builder: Live2) {^        self.f = f^        self.api0 = api0^        self.api0Builder = api0Builder^        self.api1 = api1^        self.api1Builder = api1Builder^        self.api2 = api2^        self.api2Builder = api2Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api0: Live0^    @Instantiated public let api0Builder: Live0^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^    @Instantiated public let api2: Live2^    @Instantiated public let api2Builder: Live2^}
	R~@Instantiable(generateMock: true)^public struct Root7: Instantiable {^    public init(f: F, api0: Live0, api2Builder: Live2, api2: Live2, api1Builder: Live1, api1: Live1, api0Builder: Live0) {^        self.f = f^        self.api0 = api0^        self.api2Builder = api2Builder^        self.api2 = api2^        self.api1Builder = api1Builder^        self.api1 = api1^        self.api0Builder = api0Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api0: Live0^    @Instantiated public let api2Builder: Live2^    @Instantiated public let api2: Live2^    @Instantiated public let api1Builder: Live1^    @Instantiated public let api1: Live1^    @Instantiated public let api0Builder: Live0^}
	R~@Instantiable(generateMock: true)^public struct Root8: Instantiable {^    public init(f: F, api1: Live1, api1Builder: Live1, api2: Live2, api2Builder: Live2, api0: Live0, api0Builder: Live0) {^        self.f = f^        self.api1 = api1^        self.api1Builder = api1Builder^        self.api2 = api2^        self.api2Builder = api2Builder^        self.api0 = api0^        self.api0Builder = api0Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^    @Instantiated public let api2: Live2^    @Instantiated public let api2Builder: Live2^    @Instantiated public let api0: Live0^    @Instantiated public let api0Builder: Live0^}
	R~@Instantiable(generateMock: true)^public struct Root9: Instantiable {^    public init(f: F, api1: Live1, api0Builder: Live0, api0: Live0, api2Builder: Live2, api2: Live2, api1Builder: Live1) {^        self.f = f^        self.api1 = api1^        self.api0Builder = api0Builder^        self.api0 = api0^        self.api2Builder = api2Builder^        self.api2 = api2^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api0Builder: Live0^    @Instantiated public let api0: Live0^    @Instantiated public let api2Builder: Live2^    @Instantiated public let api2: Live2^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root10: Instantiable {^    public init(f: F, api2: Live2, api2Builder: Live2, api0: Live0, api0Builder: Live0, api1: Live1, api1Builder: Live1) {^        self.f = f^        self.api2 = api2^        self.api2Builder = api2Builder^        self.api0 = api0^        self.api0Builder = api0Builder^        self.api1 = api1^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api2: Live2^    @Instantiated public let api2Builder: Live2^    @Instantiated public let api0: Live0^    @Instantiated public let api0Builder: Live0^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root11: Instantiable {^    public init(f: F, api2: Live2, api1Builder: Live1, api1: Live1, api0Builder: Live0, api0: Live0, api2Builder: Live2) {^        self.f = f^        self.api2 = api2^        self.api1Builder = api1Builder^        self.api1 = api1^        self.api0Builder = api0Builder^        self.api0 = api0^        self.api2Builder = api2Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api2: Live2^    @Instantiated public let api1Builder: Live1^    @Instantiated public let api1: Live1^    @Instantiated public let api0Builder: Live0^    @Instantiated public let api0: Live0^    @Instantiated public let api2Builder: Live2^}
	R~@Instantiable(generateMock: true)^public struct Root12: Instantiable {^    public init(f: F, api0: Live0, api0Builder: Live0, api1: Live1, api1Builder: Live1, api2: Live2, api2Builder: Live2) {^        self.f = f^        self.api0 = api0^        self.api0Builder = api0Builder^        self.api1 = api1^        self.api1Builder = api1Builder^        self.api2 = api2^        self.api2Builder = api2Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api0: Live0^    @Instantiated public let api0Builder: Live0^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^    @Instantiated public let api2: Live2^    @Instantiated public let api2Builder: Live2^}
	R~@Instantiable(generateMock: true)^public struct Root13: Instantiable {^    public init(f: F, api0: Live0, api2Builder: Live2, api2: Live2, api1Builder: Live1, api1: Live1, api0Builder: Live0) {^        self.f = f^        self.api0 = api0^        self.api2Builder = api2Builder^        self.api2 = api2^        self.api1Builder = api1Builder^        self.api1 = api1^        self.api0Builder = api0Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api0: Live0^    @Instantiated public let api2Builder: Live2^    @Instantiated public let api2: Live2^    @Instantiated public let api1Builder: Live1^    @Instantiated public let api1: Live1^    @Instantiated public let api0Builder: Live0^}
	R~@Instantiable(generateMock: true)^public struct Root14: Instantiable {^    public init(f: F, api1: Live1, api1Builder: Live1, api2: Live2, api2Builder: Live2, api0: Live0, api0Builder: Live0) {^        self.f = f^        self.api1 = api1^        self.api1Builder = api1Builder^        self.api2 = api2^        self.api2Builder = api2Builder^        self.api0 = api0^        self.api0Builder = api0Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^    @Instantiated public let api2: Live2^    @Instantiated public let api2Builder: Live2^    @Instantiated public let api0: Live0^    @Instantiated public let api0Builder: Live0^}
	R~@Instantiable(generateMock: true)^public struct Root15: Instantiable {^    public init(f: F, api1: Live1, api0Builder: Live0, api0: Live0, api2Builder: Live2, api2: Live2, api1Builder: Live1) {^        self.f = f^        self.api1 = api1^        self.api0Builder = api0Builder^        self.api0 = api0^        self.api2Builder = api2Builder^        self.api2 = api2^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api0Builder: Live0^    @Instantiated public let api0: Live0^    @Instantiated public let api2Builder: Live2^    @Instantiated public let api2: Live2^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root16: Instantiable {^    public init(f: F, api2: Live2, api2Builder: Live2, api0: Live0, api0Builder: Live0, api1: Live1, api1Builder: Live1) {^        self.f = f^        self.api2 = api2^        self.api2Builder = api2Builder^        self.api0 = api0^        self.api0Builder = api0Builder^        self.api1 = api1^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api2: Live2^    @Instantiated public let api2Builder: Live2^    @Instantiated public let api0: Live0^    @Instantiated public let api0Builder: Live0^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root17: Instantiable {^    public init(f: F, api2: Live2, api1Builder: Live1, api1: Live1, api0Builder: Live0, api0: Live0, api2Builder: Live2) {^        self.f = f^        self.api2 = api2^        self.api1Builder = api1Builder^        self.api1 = api1^        self.api0Builder = api0Builder^        self.api0 = api0^        self.api2Builder = api2Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api2: Live2^    @Instantiated public let api1Builder: Live1^    @Instantiated public let api1: Live1^    @Instantiated public let api0Builder: Live0^    @Instantiated public let api0: Live0^    @Instantiated public let api2Builder: Live2^}
	R~@Instantiable(generateMock: true)^public struct Root18: Instantiable {^    public init(f: F, api0: Live0, api0Builder: Live0, api1: Live1, api1Builder: Live1, api2: Live2, api2Builder: Live2) {^        self.f = f^        self.api0 = api0^        self.api0Builder = api0Builder^        self.api1 = api1^        self.api1Builder = api1Builder^        self.api2 = api2^        self.api2Builder = api2Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api0: Live0^    @Instantiated public let api0Builder: Live0^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^    @Instantiated public let api2: Live2^    @Instantiated public let api2Builder: Live2^}
	R~@Instantiable(generateMock: true)^public struct Root19: Instantiable {^    public init(f: F, api0: Live0, api2Builder: Live2, api2: Live2, api1Builder: Live1, api1: Live1, api0Builder: Live0) {^        self.f = f^        self.api0 = api0^        self.api2Builder = api2Builder^        self.api2 = api2^        self.api1Builder = api1Builder^        self.api1 = api1^        self.api0Builder = api0Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api0: Live0^    @Instantiated public let api2Builder: Live2^    @Instantiated public let api2: Live2^    @Instantiated public let api1Builder: Live1^    @Instantiated public let api1: Live1^    @Instantiated public let api0Builder: Live0^}
	M~Feat~~
	R~public protocol Api {}
	C~generateMock: .public~F~Instantiable~~0
	C~generateMock: .public~G~Instantiable~public~0
	M~App~Feat~
	C~~Live~Api, Instantiable~public~1,2
	R~public final class Fake: Api {^    public init(id: Int) { self.id = id }^    public let id: Int^}
	C~generateMock: true~Root~Instantiable~public~3,4
	R~@Instantiable(generateMock: .public)^public struct F: Instantiable {^    init(api: any Api) {^        self.api = api^    }^^    @Instantiated public let api: any Api^}
	R~@Instantiable(generateMock: .public)^public struct G: Instantiable {^    public init(service: any Api, leaf0: Leaf0, leaf1: Leaf1, leaf2: Leaf2, leaf3: Leaf3, leaf4: Leaf4) {^        self.service = service^        self.leaf0 = leaf0^        self.leaf1 = leaf1^        self.leaf2 = leaf2^        self.leaf3 = leaf3^        self.leaf4 = leaf4^    }^^    @Instantiated public let service: any Api^    @Instantiated public let leaf0: Leaf0^    @Instantiated public let leaf1: Leaf1^    @Instantiated public let leaf2: Leaf2^    @Instantiated public let leaf3: Leaf3^    @Instantiated public let leaf4: Leaf4^}
	R~@Instantiable^public struct Leaf0: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Leaf1: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Leaf2: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Leaf3: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Leaf4: Instantiable {^    public init() {}^}
	R~@Instantiable(fulfillingAdditionalTypes: [Api.self])^public struct Live: Api, Instantiable {^    public init() {}^}
	R~public struct Fake: Api {^    public init() {}^}
	R~public struct Other: Api {^    public init() {}^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(f: F, g: G) {^        self.f = f^        self.g = g^    }^^    @Instantiated public let f: F^    @Instantiated public let g: G^}
	C~generateMock: .public~G0~Instantiable~public~0
	C~generateMock: .public~G1~Instantiable~public~0
	C~generateMock: .public~G2~Instantiable~public~0
	C~generateMock: .public~G3~Instantiable~public~0
	C~generateMock: .public~G4~Instantiable~public~0
	C~~Live~Api, Instantiable, Sendable~public~1,5
	S~@Instantiable^public final class Part: Instantiable, Sendable {^    public init() {^        Part.made += 1^        serial = Part.made^    }^^    public let serial: Int^^    nonisolated(unsafe) public static var made = 0^}
	C~generateMock: true~Root~Instantiable~public~3,6,7,8,9,10
	C~generateMock: .public~G5~Instantiable~public~0
	C~generateMock: .public~G6~Instantiable~public~0
	C~generateMock: .public~G7~Instantiable~public~0
	C~generateMock: .public~G8~Instantiable~public~0
	C~generateMock: .public~G9~Instantiable~public~0
	C~generateMock: true~Root~Instantiable~public~3,6,7,8,9,10,11,12,13,14,15
	M~App~~
	R~@Instantiable^public struct Detail: Instantiable, Sendable {^    public init() {}^}
	R~@Instantiable^public struct Leaf: Instantiable, Sendable {^    public init(detail: Detail) {^        self.detail = detail^    }^^    @Instantiated public let detail: Detail^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(leafBuilder0: SendableInstantiator<Leaf>, leafBuilder1: SendableInstantiator<Leaf>, leafBuilder2: SendableInstantiator<Leaf>, leafBuilder3: SendableInstantiator<Leaf>, leafBuilder4: SendableInstantiator<Leaf>, leafBuilder5: SendableInstantiator<Leaf>, leafBuilder6: SendableInstantiator<Leaf>, leafBuilder7: SendableInstantiator<Leaf>, leafBuilder8: SendableInstantiator<Leaf>, leafBuilder9: SendableInstantiator<Leaf>, leafBuilder10: SendableInstantiator<Leaf>, leafBuilder11: SendableInstantiator<Leaf>, leafBuilder12: SendableInstantiator<Leaf>, leafBuilder13: SendableInstantiator<Leaf>, leafBuilder14: SendableInstantiator<Leaf>, leafBuilder15: SendableInstantiator<Leaf>, leafBuilder16: SendableInstantiator<Leaf>, leafBuilder17: SendableInstantiator<Leaf>, leafBuilder18: SendableInstantiator<Leaf>, leafBuilder19: SendableInstantiator<Leaf>, leafBuilder20: SendableInstantiator<Leaf>, leafBuilder21: SendableInstantiator<Leaf>, leafBuilder22: SendableInstantiator<Leaf>, leafBuilder23: SendableInstantiator<Leaf>, leafBuilder24: SendableInstantiator<Leaf>, leafBuilder25: SendableInstantiator<Leaf>, leafBuilder26: SendableInstantiator<Leaf>, leafBuilder27: SendableInstantiator<Leaf>, leafBuilder28: SendableInstantiator<Leaf>, leafBuilder29: SendableInstantiator<Leaf>, leafBuilder30: SendableInstantiator<Leaf>, leafBuilder31: SendableInstantiator<Leaf>, leafBuilder32: SendableInstantiator<Leaf>, leafBuilder33: SendableInstantiator<Leaf>, leafBuilder34: SendableInstantiator<Leaf>, leafBuilder35: SendableInstantiator<Leaf>, leafBuilder36: SendableInstantiator<Leaf>, leafBuilder37: SendableInstantiator<Leaf>, leafBuilder38: SendableInstantiator<Leaf>, leafBuilder39: SendableInstantiator<Leaf>, leafBuilder40: SendableInstantiator<Leaf>, leafBuilder41: SendableInstantiator<Leaf>, leafBuilder42: SendableInstantiator<Leaf>, leafBuilder43: SendableInstantiator<Leaf>, leafBuilder44: SendableInstantiator<Leaf>, leafBuilder45: SendableInstantiator<Leaf>, leafBuilder46: SendableInstantiator<Leaf>, leafBuilder47: SendableInstantiator<Leaf>, leafBuilder48: SendableInstantiator<Leaf>, leafBuilder49: SendableInstantiator<Leaf>, leafBuilder50: SendableInstantiator<Leaf>, leafBuilder51: SendableInstantiator<Leaf>, leafBuilder52: SendableInstantiator<Leaf>, leafBuilder53: SendableInstantiator<Leaf>, leafBuilder54: SendableInstantiator<Leaf>, leafBuilder55: SendableInstantiator<Leaf>, leafBuilder56: SendableInstantiator<Leaf>, leafBuilder57: SendableInstantiator<Leaf>, leafBuilder58: SendableInstantiator<Leaf>, leafBuilder59: SendableInstantiator<Leaf>, leafBuilder60: SendableInstantiator<Leaf>, leafBuilder61: SendableInstantiator<Leaf>, leafBuilder62: SendableInstantiator<Leaf>, leafBuilder63: SendableInstantiator<Leaf>, leafBuilder64: SendableInstantiator<Leaf>, leafBuilder65: SendableInstantiator<Leaf>, leafBuilder66: SendableInstantiator<Leaf>, leafBuilder67: SendableInstantiator<Leaf>, leafBuilder68: SendableInstantiator<Leaf>, leafBuilder69: SendableInstantiator<Leaf>, leafBuilder70: SendableInstantiator<Leaf>, leafBuilder71: SendableInstantiator<Leaf>, leafBuilder72: SendableInstantiator<Leaf>, leafBuilder73: SendableInstantiator<Leaf>, leafBuilder74: SendableInstantiator<Leaf>, leafBuilder75: SendableInstantiator<Leaf>, leafBuilder76: SendableInstantiator<Leaf>, leafBuilder77: SendableInstantiator<Leaf>, leafBuilder78: SendableInstantiator<Leaf>, leafBuilder79: SendableInstantiator<Leaf>, leafBuilder80: SendableInstantiator<Leaf>, leafBuilder81: SendableInstantiator<Leaf>, leafBuilder82: SendableInstantiator<Leaf>, leafBuilder83: SendableInstantiator<Leaf>, leafBuilder84: SendableInstantiator<Leaf>, leafBuilder85: SendableInstantiator<Leaf>, leafBuilder86: SendableInstantiator<Leaf>, leafBuilder87: SendableInstantiator<Leaf>, leafBuilder88: SendableInstantiator<Leaf>, leafBuilder89: SendableInstantiator<Leaf>, leafBuilder90: SendableInstantiator<Leaf>, leafBuilder91: SendableInstantiator<Leaf>, leafBuilder92: SendableInstantiator<Leaf>, leafBuilder93: SendableInstantiator<Leaf>, leafBuilder94: SendableInstantiator<Leaf>, leafBuilder95: SendableInstantiator<Leaf>, leafBuilder96: SendableInstantiator<Leaf>, leafBuilder97: SendableInstantiator<Leaf>, leafBuilder98: SendableInstantiator<Leaf>, leafBuilder99: SendableInstantiator<Leaf>) {^        self.leafBuilder0 = leafBuilder0^        self.leafBuilder1 = leafBuilder1^        self.leafBuilder2 = leafBuilder2^        self.leafBuilder3 = leafBuilder3^        self.leafBuilder4 = leafBuilder4^        self.leafBuilder5 = leafBuilder5^        self.leafBuilder6 = leafBuilder6^        self.leafBuilder7 = leafBuilder7^        self.leafBuilder8 = leafBuilder8^        self.leafBuilder9 = leafBuilder9^        self.leafBuilder10 = leafBuilder10^        self.leafBuilder11 = leafBuilder11^        self.leafBuilder12 = leafBuilder12^        self.leafBuilder13 = leafBuilder13^        self.leafBuilder14 = leafBuilder14^        self.leafBuilder15 = leafBuilder15^        self.leafBuilder16 = leafBuilder16^        self.leafBuilder17 = leafBuilder17^        self.leafBuilder18 = leafBuilder18^        self.leafBuilder19 = leafBuilder19^        self.leafBuilder20 = leafBuilder20^        self.leafBuilder21 = leafBuilder21^        self.leafBuilder22 = leafBuilder22^        self.leafBuilder23 = leafBuilder23^        self.leafBuilder24 = leafBuilder24^        self.leafBuilder25 = leafBuilder25^        self.leafBuilder26 = leafBuilder26^        self.leafBuilder27 = leafBuilder27^        self.leafBuilder28 = leafBuilder28^        self.leafBuilder29 = leafBuilder29^        self.leafBuilder30 = leafBuilder30^        self.leafBuilder31 = leafBuilder31^        self.leafBuilder32 = leafBuilder32^        self.leafBuilder33 = leafBuilder33^        self.leafBuilder34 = leafBuilder34^        self.leafBuilder35 = leafBuilder35^        self.leafBuilder36 = leafBuilder36^        self.leafBuilder37 = leafBuilder37^        self.leafBuilder38 = leafBuilder38^        self.leafBuilder39 = leafBuilder39^        self.leafBuilder40 = leafBuilder40^        self.leafBuilder41 = leafBuilder41^        self.leafBuilder42 = leafBuilder42^        self.leafBuilder43 = leafBuilder43^        self.leafBuilder44 = leafBuilder44^        self.leafBuilder45 = leafBuilder45^        self.leafBuilder46 = leafBuilder46^        self.leafBuilder47 = leafBuilder47^        self.leafBuilder48 = leafBuilder48^        self.leafBuilder49 = leafBuilder49^        self.leafBuilder50 = leafBuilder50^        self.leafBuilder51 = leafBuilder51^        self.leafBuilder52 = leafBuilder52^        self.leafBuilder53 = leafBuilder53^        self.leafBuilder54 = leafBuilder54^        self.leafBuilder55 = leafBuilder55^        self.leafBuilder56 = leafBuilder56^        self.leafBuilder57 = leafBuilder57^        self.leafBuilder58 = leafBuilder58^        self.leafBuilder59 = leafBuilder59^        self.leafBuilder60 = leafBuilder60^        self.leafBuilder61 = leafBuilder61^        self.leafBuilder62 = leafBuilder62^        self.leafBuilder63 = leafBuilder63^        self.leafBuilder64 = leafBuilder64^        self.leafBuilder65 = leafBuilder65^        self.leafBuilder66 = leafBuilder66^        self.leafBuilder67 = leafBuilder67^        self.leafBuilder68 = leafBuilder68^        self.leafBuilder69 = leafBuilder69^        self.leafBuilder70 = leafBuilder70^        self.leafBuilder71 = leafBuilder71^        self.leafBuilder72 = leafBuilder72^        self.leafBuilder73 = leafBuilder73^        self.leafBuilder74 = leafBuilder74^        self.leafBuilder75 = leafBuilder75^        self.leafBuilder76 = leafBuilder76^        self.leafBuilder77 = leafBuilder77^        self.leafBuilder78 = leafBuilder78^        self.leafBuilder79 = leafBuilder79^        self.leafBuilder80 = leafBuilder80^        self.leafBuilder81 = leafBuilder81^        self.leafBuilder82 = leafBuilder82^        self.leafBuilder83 = leafBuilder83^        self.leafBuilder84 = leafBuilder84^        self.leafBuilder85 = leafBuilder85^        self.leafBuilder86 = leafBuilder86^        self.leafBuilder87 = leafBuilder87^        self.leafBuilder88 = leafBuilder88^        self.leafBuilder89 = leafBuilder89^        self.leafBuilder90 = leafBuilder90^        self.leafBuilder91 = leafBuilder91^        self.leafBuilder92 = leafBuilder92^        self.leafBuilder93 = leafBuilder93^        self.leafBuilder94 = leafBuilder94^        self.leafBuilder95 = leafBuilder95^        self.leafBuilder96 = leafBuilder96^        self.leafBuilder97 = leafBuilder97^        self.leafBuilder98 = leafBuilder98^        self.leafBuilder99 = leafBuilder99^    }^^    @Instantiated public let leafBuilder0: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder1: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder2: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder3: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder4: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder5: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder6: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder7: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder8: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder9: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder10: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder11: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder12: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder13: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder14: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder15: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder16: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder17: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder18: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder19: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder20: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder21: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder22: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder23: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder24: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder25: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder26: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder27: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder28: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder29: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder30: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder31: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder32: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder33: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder34: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder35: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder36: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder37: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder38: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder39: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder40: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder41: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder42: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder43: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder44: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder45: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder46: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder47: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder48: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder49: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder50: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder51: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder52: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder53: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder54: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder55: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder56: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder57: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder58: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder59: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder60: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder61: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder62: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder63: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder64: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder65: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder66: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder67: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder68: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder69: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder70: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder71: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder72: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder73: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder74: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder75: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder76: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder77: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder78: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder79: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder80: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder81: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder82: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder83: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder84: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder85: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder86: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder87: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder88: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder89: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder90: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder91: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder92: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder93: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder94: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder95: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder96: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder97: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder98: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder99: SendableInstantiator<Leaf>^}
	R~@Instantiable^public struct Vault: Instantiable {^    public init() {}^}
	M~Feature~~
	R~@Instantiable(generateDependencyTree: true)^public struct Service: Instantiable {^    public init(store: Store) {^        self.store = store^    }^^    @Instantiated public let store: Store^}
	R~@Instantiable^public struct Store: Instantiable {^    public init() {}^}
	M~App~Feature~
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(service: Service) {^        self.service = service^    }^^    @Instantiated public let service: Service^}
	R~@Instantiable(generateMock: true)^public struct AlphaRoot: Instantiable {^    public init(token: Token, screen: Screen) {^        self.token = token^        self.screen = screen^    }^^    @Instantiated public let token: Token^    @Instantiated public let screen: Screen^}
	R~@Instantiable(generateMock: true)^public struct BetaRoot: Instantiable {^    public init(token: Token, screen: Screen) {^        self.token = token^        self.screen = screen^    }^^    @Instantiated public let token: Token^    @Instantiated public let screen: Screen^}
	R~@Instantiable(generateMock: true)^public struct Feature: Instantiable {^    public init(token: Token, panel: AnyPanel) {^        self.token = token^        self.panel = panel^    }^^    @Received public let token: Token^    @Instantiated(fulfilledByType: "Panel", erasedToConcreteExistential: true) public let panel: AnyPanel^}
	R~public protocol PanelProtocol {}
	R~public struct AnyPanel: PanelProtocol {^    public let panel: any PanelProtocol^^    public init(_ panel: any PanelProtocol) {^        self.panel = panel^    }^}
	R~@Instantiable(generateMock: true)^public struct Panel: Instantiable, PanelProtocol {^    public init(token: Token, leaf: Leaf) {^        self.token = token^        self.leaf = leaf^    }^^    @Received public let token: Token^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable^public struct Leaf: Instantiable, Sendable {^    public init() {}^}
	R~@Instantiable^public struct Screen: Instantiable {^    public init(feature: Feature) {^        self.feature = feature^    }^^    @Instantiated public let feature: Feature^}
	R~@Instantiable^public struct Token: Instantiable, Sendable {^    public init() {}^}
	R~@Instantiable(generateMock: true)^public struct Feature: Instantiable {^    public init(client: Client) {^        self.client = client^    }^^    @Instantiated public let client: Client^}
	R~@Instantiable^public struct Client: Instantiable {^    public init(leaf: Leaf, leafAlias: Leaf) {^        self.leaf = leaf^        self.leafAlias = leafAlias^    }^^    @Instantiated public let leaf: Leaf^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self) public let leafAlias: Leaf^^    #if DEBUG^    public static func mock(leaf: Leaf, leafAlias: Leaf) -> Client {^        Client(leaf: leaf, leafAlias: leafAlias)^    }^    #endif^}
	R~@Instantiable^extension Client: Instantiable {^    public static func instantiate(retryCount: Int = 3, pollInterval: @autoclosure @escaping @Sendable () -> Int = 3) -> Client {^        Client(retryCount: retryCount, pollInterval: pollInterval())^    }^}
	R~public struct Client {^    public init(retryCount: Int, pollInterval: Int) {^        self.retryCount = retryCount^        self.pollInterval = pollInterval^    }^^    public let retryCount: Int^    public let pollInterval: Int^}
	R~@Instantiable^public struct Screen: Instantiable {^    public init(featureBuilder: Instantiator<Feature>) {^        self.featureBuilder = featureBuilder^    }^^    @Instantiated public let featureBuilder: Instantiator<Feature>^}
	R~@Instantiable^public struct Feature: Instantiable {^    public init(token: Token, leaf: Leaf) {^        self.token = token^        self.leaf = leaf^    }^^    public static func mock(token: Token, leaf: Leaf) -> Feature {^        Feature(token: token, leaf: leaf)^    }^^    @Received public let token: Token^    @Instantiated public let leaf: Leaf^}
	R~public struct Feature {^    let token: Token^    let leaf: Leaf^    let name: String^}
	R~@Instantiable^extension Feature: Instantiable {^    public static func instantiate(token: Token, leaf: Leaf, name: String = "") -> Feature {^        Feature(token: token, leaf: leaf, name: name)^    }^}
	R~@Instantiable^public struct Feature: Instantiable {^    public init(token: Token, leaf: Leaf) {^        self.token = token^        self.leaf = leaf^    }^^    @Received public let token: Token^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable^public struct Feature<Value>: Instantiable {^    public init(token: Token, leaf: Leaf) {^        self.token = token^        self.leaf = leaf^    }^^    @Received public let token: Token^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable^public struct Screen: Instantiable {^    public init(feature: Feature<Leaf>) {^        self.feature = feature^    }^^    @Instantiated public let feature: Feature<Leaf>^}
	R~@Instantiable(generateMock: true)^public struct AlphaRoot: Instantiable {^    public init(screenBuilder: Instantiator<Screen>) {^        self.screenBuilder = screenBuilder^    }^^    @Instantiated public let screenBuilder: Instantiator<Screen>^}
	R~@Instantiable(generateMock: true)^public struct BetaRoot: Instantiable {^    public init(screenBuilder: Instantiator<Screen>) {^        self.screenBuilder = screenBuilder^    }^^    @Instantiated public let screenBuilder: Instantiator<Screen>^}
	R~@Instantiable(generateMock: true)^public struct Feature: Instantiable {^    public init(token: Token, leaf: Leaf) {^        self.token = token^        self.leaf = leaf^    }^^    @Received public let token: Token^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable^public struct Leaf: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Screen: Instantiable {^    public init(token: Token, feature: Feature) {^        self.token = token^        self.feature = feature^    }^^    @Forwarded public let token: Token^    @Instantiated public let feature: Feature^}
	R~public struct Token {}
	C~~Badge~Instantiable, Sendable~public~16
	C~generateMock: true~Detail~Instantiable, Sendable~public~16,17
	C~~Panel~Instantiable, Sendable~public~18
	C~generateMock: true~Screen~Instantiable~public~19,20
	C~~Token~Instantiable, Sendable~public~
	C~~Child~Instantiable~public~21
	C~~Middle0~Instantiable~public~22,23
	C~~Middle1~Instantiable~public~22,24
	C~~Middle2~Instantiable~public~22,25
	C~~Middle3~Instantiable~public~22,26
	C~~Middle4~Instantiable~public~22,27
	C~~Middle5~Instantiable~public~22,28
	C~~Middle6~Instantiable~public~22,29
	C~~Middle7~Instantiable~public~22,30
	C~~Promoted~Instantiable~public~31
	C~generateMock: true~Screen~Instantiable~public~32,33
	C~~User~Instantiable~public~
	R~public final class Draft {}
	C~generateMock: true~Detail~Instantiable~public~
	C~mockAttributes: "@MainActor", generateMock: true~Detail~Instantiable~public~
	S~@MainActor^@Instantiable(generateMock: true)^public final class Screen: Instantiable {^    public init(detail: Detail) {^        self.detail = detail^    }^^    @Instantiated public let detail: Detail^}
	S~@Instantiable(mockAttributes: "@available(macOS 13.0, iOS 16.0, *)", generateMock: true)^public final class Detail: MainActorBase, Instantiable {^    public override init() {^        super.init()^    }^}
	R~@MainActor^open class MainActorBase {^    public init() {}^}
	S~@Instantiable(mockAttributes: "@available(macOS 13.0, iOS 16.0, *)", generateMock: true)^public final class Screen: MainActorBase, Instantiable {^    public init(detail: Detail) {^        self.detail = detail^        super.init()^    }^^    @Instantiated public let detail: Detail^}
	C~generateMock: true~Screen~Instantiable~public~34
	R~@Instantiable(generateMock: true)^public actor Store: Instantiable {^    public init() {}^}
	C~~Child~Instantiable~public~35
	C~generateMock: true~Screen~Instantiable~public~18,30
	R~public protocol Api: AnyObject {}
	R~public final class CountedApi: Api {^    public init(count: Int) {^        self.count = count^    }^^    public let count: Int^}
	C~generateMock: true~Child~Instantiable~public~36
	C~generateMock: true~Parent0~Instantiable~public~37
	C~generateMock: true~Parent1~Instantiable~public~37
	C~~Repository~Instantiable~public~38
	C~generateMock: true~Top~Instantiable~public~39,40
	R~public final class Engine: Sendable {^    public init(route: String) {^        self.route = route^    }^^    public let route: String^}
	R~public typealias Handler = () -> Void
	R~@Instantiable^public struct T0: Instantiable {^    public init(tap0: @escaping Handler, tap1: @escaping Handler, tap2: @escaping Handler, tap3: @escaping Handler, t1: Instantiator<T1>, engine: Engine) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.tap2 = tap2^        self.tap3 = tap3^        self.t1 = t1^        self.engine = engine^    }^^    @Received public let tap0: Handler^    @Received public let tap1: Handler^    @Received public let tap2: Handler^    @Received public let tap3: Handler^    @Instantiated public let t1: Instantiator<T1>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct T1: Instantiable {^    public init(t2: Instantiator<T2>) {^        self.t2 = t2^    }^^    @Instantiated public let t2: Instantiator<T2>^}
	R~@Instantiable^public struct T2: Instantiable {^    public init(tap0: @escaping Handler, tap1: @escaping Handler, tap2: @escaping Handler, tap3: @escaping Handler, t3: Instantiator<T3>, engine: Engine) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.tap2 = tap2^        self.tap3 = tap3^        self.t3 = t3^        self.engine = engine^    }^^    @Forwarded public let tap0: Handler^    @Forwarded public let tap1: Handler^    @Forwarded public let tap2: Handler^    @Forwarded public let tap3: Handler^    @Instantiated public let t3: Instantiator<T3>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct T3: Instantiable {^    public init(tap0: @escaping Handler, tap1: @escaping Handler, tap2: @escaping Handler, tap3: @escaping Handler, t4: Instantiator<T4>, engine: Engine) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.tap2 = tap2^        self.tap3 = tap3^        self.t4 = t4^        self.engine = engine^    }^^    @Received public let tap0: Handler^    @Received public let tap1: Handler^    @Received public let tap2: Handler^    @Received public let tap3: Handler^    @Instantiated public let t4: Instantiator<T4>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct T4: Instantiable {^    public init(t5: Instantiator<T5>) {^        self.t5 = t5^    }^^    @Instantiated public let t5: Instantiator<T5>^}
	R~@Instantiable^public struct T5: Instantiable {^    public init(tap0: @escaping Handler, tap1: @escaping Handler, tap2: @escaping Handler, tap3: @escaping Handler, t6: Instantiator<T6>, engine: Engine) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.tap2 = tap2^        self.tap3 = tap3^        self.t6 = t6^        self.engine = engine^    }^^    @Forwarded public let tap0: Handler^    @Forwarded public let tap1: Handler^    @Forwarded public let tap2: Handler^    @Forwarded public let tap3: Handler^    @Instantiated public let t6: Instantiator<T6>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct T6: Instantiable {^    public init(tap0: @escaping Handler, tap1: @escaping Handler, tap2: @escaping Handler, tap3: @escaping Handler, t7: Instantiator<T7>, engine: Engine) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.tap2 = tap2^        self.tap3 = tap3^        self.t7 = t7^        self.engine = engine^    }^^    @Received public let tap0: Handler^    @Received public let tap1: Handler^    @Received public let tap2: Handler^    @Received public let tap3: Handler^    @Instantiated public let t7: Instantiator<T7>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct T7: Instantiable {^    public init(t8: Instantiator<T8>) {^        self.t8 = t8^    }^^    @Instantiated public let t8: Instantiator<T8>^}
	R~@Instantiable^public struct T8: Instantiable {^    public init(tap0: @escaping Handler, tap1: @escaping Handler, tap2: @escaping Handler, tap3: @escaping Handler, t9: Instantiator<T9>, engine: Engine) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.tap2 = tap2^        self.tap3 = tap3^        self.t9 = t9^        self.engine = engine^    }^^    @Forwarded public let tap0: Handler^    @Forwarded public let tap1: Handler^    @Forwarded public let tap2: Handler^    @Forwarded public let tap3: Handler^    @Instantiated public let t9: Instantiator<T9>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct T9: Instantiable {^    public init(tap0: @escaping Handler, tap1: @escaping Handler, tap2: @escaping Handler, tap3: @escaping Handler, t10: Instantiator<T10>, engine: Engine) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.tap2 = tap2^        self.tap3 = tap3^        self.t10 = t10^        self.engine = engine^    }^^    @Received public let tap0: Handler^    @Received public let tap1: Handler^    @Received public let tap2: Handler^    @Received public let tap3: Handler^    @Instantiated public let t10: Instantiator<T10>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct T10: Instantiable {^    public init(t11: Instantiator<T11>) {^        self.t11 = t11^    }^^    @Instantiated public let t11: Instantiator<T11>^}
	R~@Instantiable^public struct T11: Instantiable {^    public init(tap0: @escaping Handler, tap1: @escaping Handler, tap2: @escaping Handler, tap3: @escaping Handler, t0: Instantiator<T0>, engine: Engine) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.tap2 = tap2^        self.tap3 = tap3^        self.t0 = t0^        self.engine = engine^    }^^    @Forwarded public let tap0: Handler^    @Forwarded public let tap1: Handler^    @Forwarded public let tap2: Handler^    @Forwarded public let tap3: Handler^    @Instantiated public let t0: Instantiator<T0>^    @Instantiated public let engine: Engine^}
	R~@Instantiable(generateMock: .public)^public struct Root: Instantiable {^    public init(tap0: @escaping Handler, tap1: @escaping Handler, tap2: @escaping Handler, tap3: @escaping Handler, t0: Instantiator<T0>, t1: Instantiator<T1>, engine: Engine) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.tap2 = tap2^        self.tap3 = tap3^        self.t0 = t0^        self.t1 = t1^        self.engine = engine^    }^^    @Forwarded public let tap0: Handler^    @Forwarded public let tap1: Handler^    @Forwarded public let tap2: Handler^    @Forwarded public let tap3: Handler^    @Instantiated public let t0: Instantiator<T0>^    @Instantiated public let t1: Instantiator<T1>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct Mark: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct T0: Instantiable {^    public init(t1: Instantiator<T1>, engine: Engine, mark: Mark) {^        self.t1 = t1^        self.engine = engine^        self.mark = mark^    }^^    @Instantiated public let t1: Instantiator<T1>^    @Instantiated public let engine: Engine^    @Instantiated public let mark: Mark^}
	R~@Instantiable^public struct T1: Instantiable {^    public init(t2: Instantiator<T2>, engine: Engine, mark: Mark?) {^        self.t2 = t2^        self.engine = engine^        self.mark = mark^    }^^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let engine: Engine^    @Received(onlyIfAvailable: true) public let mark: Mark?^}
	R~@Instantiable^public struct T2: Instantiable {^    public init(t3: Instantiator<T3>, engine: Engine, mark: Mark) {^        self.t3 = t3^        self.engine = engine^        self.mark = mark^    }^^    @Instantiated public let t3: Instantiator<T3>^    @Instantiated public let engine: Engine^    @Instantiated public let mark: Mark^}
	R~@Instantiable^public struct T3: Instantiable {^    public init(t4: Instantiator<T4>, engine: Engine, mark: Mark?) {^        self.t4 = t4^        self.engine = engine^        self.mark = mark^    }^^    @Instantiated public let t4: Instantiator<T4>^    @Instantiated public let engine: Engine^    @Received(onlyIfAvailable: true) public let mark: Mark?^}
	R~@Instantiable^public struct T4: Instantiable {^    public init(t5: Instantiator<T5>, engine: Engine, mark: Mark) {^        self.t5 = t5^        self.engine = engine^        self.mark = mark^    }^^    @Instantiated public let t5: Instantiator<T5>^    @Instantiated public let engine: Engine^    @Instantiated public let mark: Mark^}
	R~@Instantiable^public struct T5: Instantiable {^    public init(t6: Instantiator<T6>, engine: Engine, mark: Mark?) {^        self.t6 = t6^        self.engine = engine^        self.mark = mark^    }^^    @Instantiated public let t6: Instantiator<T6>^    @Instantiated public let engine: Engine^    @Received(onlyIfAvailable: true) public let mark: Mark?^}
	R~@Instantiable^public struct T6: Instantiable {^    public init(t7: Instantiator<T7>, engine: Engine, mark: Mark) {^        self.t7 = t7^        self.engine = engine^        self.mark = mark^    }^^    @Instantiated public let t7: Instantiator<T7>^    @Instantiated public let engine: Engine^    @Instantiated public let mark: Mark^}
	R~@Instantiable^public struct T7: Instantiable {^    public init(t8: Instantiator<T8>, engine: Engine, mark: Mark?) {^        self.t8 = t8^        self.engine = engine^        self.mark = mark^    }^^    @Instantiated public let t8: Instantiator<T8>^    @Instantiated public let engine: Engine^    @Received(onlyIfAvailable: true) public let mark: Mark?^}
	R~@Instantiable^public struct T8: Instantiable {^    public init(t9: Instantiator<T9>, engine: Engine, mark: Mark) {^        self.t9 = t9^        self.engine = engine^        self.mark = mark^    }^^    @Instantiated public let t9: Instantiator<T9>^    @Instantiated public let engine: Engine^    @Instantiated public let mark: Mark^}
	R~@Instantiable^public struct T9: Instantiable {^    public init(t0: Instantiator<T0>, engine: Engine, mark: Mark?) {^        self.t0 = t0^        self.engine = engine^        self.mark = mark^    }^^    @Instantiated public let t0: Instantiator<T0>^    @Instantiated public let engine: Engine^    @Received(onlyIfAvailable: true) public let mark: Mark?^}
	R~@Instantiable(generateMock: .public)^public struct Root: Instantiable {^    public init(t0: Instantiator<T0>, t1: Instantiator<T1>) {^        self.t0 = t0^        self.t1 = t1^    }^^    @Instantiated public let t0: Instantiator<T0>^    @Instantiated public let t1: Instantiator<T1>^}
	C~~Chain0~Instantiable~public~41
	C~~Chain1~Instantiable~public~42
	C~~Chain2~Instantiable~public~43
	C~~Chain3~Instantiable~public~
	R~@Instantiable^public struct Own0x0: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Own0x1: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Own1x0: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Own1x1: Instantiable {^    public init() {}^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(shared: Shared, own0x0: Own0x0, own0x1: Own0x1) {^        self.shared = shared^        self.own0x0 = own0x0^        self.own0x1 = own0x1^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let own0x0: Own0x0^    @Instantiated public let own0x1: Own0x1^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(shared: Shared, own1x0: Own1x0, own1x1: Own1x1) {^        self.shared = shared^        self.own1x0 = own1x0^        self.own1x1 = own1x1^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let own1x0: Own1x0^    @Instantiated public let own1x1: Own1x1^}
	R~@Instantiable^public struct Shared: Instantiable {^    public init(chain0: Chain0) {^        self.chain0 = chain0^    }^^    @Instantiated public let chain0: Chain0^}
	C~~Chain1~Instantiable~public~42,44
	R~@Instantiable^public struct Log: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Own2x0: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Own2x1: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Own3x0: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Own3x1: Instantiable {^    public init() {}^}
	R~@Instantiable(generateMock: true)^public struct Screen2: Instantiable {^    public init(shared: Shared, own2x0: Own2x0, own2x1: Own2x1) {^        self.shared = shared^        self.own2x0 = own2x0^        self.own2x1 = own2x1^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let own2x0: Own2x0^    @Instantiated public let own2x1: Own2x1^}
	R~@Instantiable(generateMock: true)^public struct Screen3: Instantiable {^    public init(shared: Shared, own3x0: Own3x0, own3x1: Own3x1) {^        self.shared = shared^        self.own3x0 = own3x0^        self.own3x1 = own3x1^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let own3x0: Own3x0^    @Instantiated public let own3x1: Own3x1^}
	R~@Instantiable^public struct Shared: Instantiable {^    public init(chain0: Chain0, log: Log?) {^        self.chain0 = chain0^        self.log = log^    }^^    @Instantiated public let chain0: Chain0^    @Received(onlyIfAvailable: true) public let log: Log?^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~public struct Clock {}
	R~@Instantiable^public struct Dial: Instantiable {^    public init(tracer: Tracer) {^        self.tracer = tracer^    }^^    @Received public let tracer: Tracer^}
	R~@Instantiable(generateMock: true)^public struct GammaScreen: Instantiable {^    let count: Int^    public init(id: Int, clock: Clock, panel: Panel, meter: Meter, dial: Dial, count: Int = 3) {^        self.count = count^        self.id = id^        self.clock = clock^        self.panel = panel^        self.meter = meter^        self.dial = dial^    }^^    @Forwarded public let id: Int^    @Received public let clock: Clock^    @Instantiated public let panel: Panel^    @Instantiated public let meter: Meter^    @Instantiated public let dial: Dial^}
	R~@Instantiable^public struct Gauge: Instantiable {^    public init(logger: Instantiator<Logger>) {^        self.logger = logger^    }^^    @Received public let logger: Instantiator<Logger>^}
	R~@Instantiable^public struct Logger: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Meter: Instantiable {^    public init(tracer: Instantiator<Tracer>, probe: Probe) {^        self.tracer = tracer^        self.probe = probe^    }^^    @Received public let tracer: Instantiator<Tracer>^    @Instantiated public let probe: Probe^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(ticker: Ticker) {^        self.ticker = ticker^    }^^    @Instantiated public let ticker: Ticker^}
	R~@Instantiable^public struct Probe: Instantiable {^    public init(tracer: Tracer?) {^        self.tracer = tracer^    }^^    @Received(onlyIfAvailable: true) public let tracer: Tracer?^}
	R~@Instantiable^public struct Ticker: Instantiable {^    public init(logger: Logger?, gauge: Gauge) {^        self.logger = logger^        self.gauge = gauge^    }^^    @Received(onlyIfAvailable: true) public let logger: Logger?^    @Instantiated public let gauge: Gauge^}
	R~@Instantiable^public struct Tracer: Instantiable {^    public init() {}^}
	M~Core~~
	R~public protocol Working {}
	R~@Instantiable(fulfillingAdditionalTypes: [Working.self])^public struct CoreWorker: Working, Instantiable {^    public init() {}^}
	M~App~Core~
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(worker: any Working) {^        self.worker = worker^    }^^    @Instantiated(fulfilledByType: "CoreWorker") public let worker: any Working^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(section: Section) {^        self.section = section^    }^^    @Instantiated public let section: Section^}
	R~@Instantiable^public struct Section: Instantiable {^    public init(holder: Holder) {^        self.holder = holder^    }^^    @Instantiated public let holder: Holder^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(panelBuilder: SendableInstantiator<Panel>) {^        self.panelBuilder = panelBuilder^    }^^    @Instantiated public let panelBuilder: SendableInstantiator<Panel>^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(panelBuilder: SendableInstantiator<Panel>) {^        self.panelBuilder = panelBuilder^    }^^    @Instantiated public let panelBuilder: SendableInstantiator<Panel>^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(gauge: Gauge) {^        self.gauge = gauge^    }^^    @Instantiated public let gauge: Gauge^}
	R~@Instantiable^public struct Gauge: Instantiable {^    public init(scale: Int = 1) {^        self.scale = scale^    }^^    let scale: Int^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^}
	R~@Instantiable(generateMock: true)^public struct Screen2: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^}
	R~@Instantiable(generateMock: true)^public struct Screen3: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^}
	R~@Instantiable^public struct Shared: Instantiable {^    public init(first: First) {^        self.first = first^    }^^    @Instantiated public let first: First^}
	R~@Instantiable^public struct First: Instantiable {^    public init(second: Second) {^        self.second = second^    }^^    @Instantiated public let second: Second^}
	R~@Instantiable^public struct Second: Instantiable {^    public init(third: Third) {^        self.third = third^    }^^    @Instantiated public let third: Third^}
	R~@Instantiable^public struct Third: Instantiable {^    public init(gadget: Gadget) {^        self.gadget = gadget^    }^^    @Instantiated public let gadget: Gadget^}
	R~public struct Gadget {}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(store: Store) {^        self.store = store^    }^^    @Instantiated public let store: Store^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(store: Store) {^        self.store = store^    }^^    @Instantiated public let store: Store^}
	R~@Instantiable^public actor Store: Instantiable {^    public init(gaugeBuilder: SendableInstantiator<Gauge>) {^        self.gaugeBuilder = gaugeBuilder^    }^^    @Instantiated let gaugeBuilder: SendableInstantiator<Gauge>^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(ring0Builder: Instantiator<Ring0>) {^        self.ring0Builder = ring0Builder^    }^^    @Instantiated public let ring0Builder: Instantiator<Ring0>^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(ring0Builder: Instantiator<Ring0>) {^        self.ring0Builder = ring0Builder^    }^^    @Instantiated public let ring0Builder: Instantiator<Ring0>^}
	C~~Ring0~Instantiable~public~45
	R~@Instantiable^public actor Ring1: Instantiable {^    public init(ring2Builder: Instantiator<Ring2>, leaf: Leaf) {^        self.ring2Builder = ring2Builder^        self.leaf = leaf^    }^^    @Instantiated let ring2Builder: Instantiator<Ring2>^    @Instantiated let leaf: Leaf^}
	C~~Ring2~Instantiable~public~46
	C~~Leaf~Instantiable~public~
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(ringBuilder: SendableInstantiator<Ring0>) {^        self.ringBuilder = ringBuilder^    }^^    @Instantiated public let ringBuilder: SendableInstantiator<Ring0>^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(ringBuilder: SendableInstantiator<Ring0>) {^        self.ringBuilder = ringBuilder^    }^^    @Instantiated public let ringBuilder: SendableInstantiator<Ring0>^}
	R~@Instantiable^public actor Ring1: Instantiable {^    public init(ring2Builder: Instantiator<Ring2>) {^        self.ring2Builder = ring2Builder^    }^^    @Instantiated let ring2Builder: Instantiator<Ring2>^}
	R~public protocol Ring {}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(ringBuilder: ErasedInstantiator<Void, any Ring>) {^        self.ringBuilder = ringBuilder^    }^^    @Instantiated(fulfilledByType: "Ring0") public let ringBuilder: ErasedInstantiator<Void, any Ring>^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(ringBuilder: ErasedInstantiator<Void, any Ring>) {^        self.ringBuilder = ringBuilder^    }^^    @Instantiated(fulfilledByType: "Ring0") public let ringBuilder: ErasedInstantiator<Void, any Ring>^}
	C~~Ring0~Ring, Instantiable~public~45
	C~~Ring1~Instantiable~public~47
	R~public protocol Working1 {}
	R~@Instantiable(fulfillingAdditionalTypes: [Working1.self])^public struct CoreWorker1: Working1, Instantiable {^    public init() {}^}
	R~public protocol Working2 {}
	R~@Instantiable(fulfillingAdditionalTypes: [Working2.self])^public struct CoreWorker2: Working2, Instantiable {^    public init() {}^}
	R~public protocol Working3 {}
	R~@Instantiable(fulfillingAdditionalTypes: [Working3.self])^public struct CoreWorker3: Working3, Instantiable {^    public init() {}^}
	R~public protocol Working4 {}
	R~@Instantiable(fulfillingAdditionalTypes: [Working4.self])^public struct CoreWorker4: Working4, Instantiable {^    public init() {}^}
	R~public protocol Working5 {}
	R~@Instantiable(fulfillingAdditionalTypes: [Working5.self])^public struct CoreWorker5: Working5, Instantiable {^    public init() {}^}
	R~public protocol Working6 {}
	R~@Instantiable(fulfillingAdditionalTypes: [Working6.self])^public struct CoreWorker6: Working6, Instantiable {^    public init() {}^}
	R~public protocol Working7 {}
	R~@Instantiable(fulfillingAdditionalTypes: [Working7.self])^public struct CoreWorker7: Working7, Instantiable {^    public init() {}^}
	R~public protocol Working8 {}
	R~@Instantiable(fulfillingAdditionalTypes: [Working8.self])^public struct CoreWorker8: Working8, Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Level1: Instantiable {^    public init(worker: any Working1, next: Level2) {^        self.worker = worker^        self.next = next^    }^^    @Instantiated(fulfilledByType: "CoreWorker1") public let worker: any Working1^    @Instantiated public let next: Level2^}
	R~@Instantiable^public struct Level2: Instantiable {^    public init(worker: any Working2) {^        self.worker = worker^    }^^    @Instantiated(fulfilledByType: "CoreWorker2") public let worker: any Working2^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(level1: Level1) {^        self.level1 = level1^    }^^    @Instantiated public let level1: Level1^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(level1: Level1) {^        self.level1 = level1^    }^^    @Instantiated public let level1: Level1^}
	R~@Instantiable^public struct Level2: Instantiable {^    public init(worker: any Working2, next: Level3) {^        self.worker = worker^        self.next = next^    }^^    @Instantiated(fulfilledByType: "CoreWorker2") public let worker: any Working2^    @Instantiated public let next: Level3^}
	R~@Instantiable^public struct Level3: Instantiable {^    public init(worker: any Working3, next: Level4) {^        self.worker = worker^        self.next = next^    }^^    @Instantiated(fulfilledByType: "CoreWorker3") public let worker: any Working3^    @Instantiated public let next: Level4^}
	R~@Instantiable^public struct Level4: Instantiable {^    public init(worker: any Working4, next: Level5) {^        self.worker = worker^        self.next = next^    }^^    @Instantiated(fulfilledByType: "CoreWorker4") public let worker: any Working4^    @Instantiated public let next: Level5^}
	R~@Instantiable^public struct Level5: Instantiable {^    public init(worker: any Working5, next: Level6) {^        self.worker = worker^        self.next = next^    }^^    @Instantiated(fulfilledByType: "CoreWorker5") public let worker: any Working5^    @Instantiated public let next: Level6^}
	R~@Instantiable^public struct Level6: Instantiable {^    public init(worker: any Working6, next: Level7) {^        self.worker = worker^        self.next = next^    }^^    @Instantiated(fulfilledByType: "CoreWorker6") public let worker: any Working6^    @Instantiated public let next: Level7^}
	R~@Instantiable^public struct Level7: Instantiable {^    public init(worker: any Working7, next: Level8) {^        self.worker = worker^        self.next = next^    }^^    @Instantiated(fulfilledByType: "CoreWorker7") public let worker: any Working7^    @Instantiated public let next: Level8^}
	R~@Instantiable^public struct Level8: Instantiable {^    public init(worker: any Working8) {^        self.worker = worker^    }^^    @Instantiated(fulfilledByType: "CoreWorker8") public let worker: any Working8^}
	R~@Instantiable^public struct Clock: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(clockBuilder: Instantiator<Clock>) {^        self.clockBuilder = clockBuilder^    }^^    @Received public let clockBuilder: Instantiator<Clock>^}
	R~@Instantiable(generateMock: true)^public struct Screen: Instantiable {^    public init(clock: Clock) {^        self.clock = clock^    }^^    @Instantiated public let clock: Clock^}
	R~@Instantiable(generateMock: .public)^public struct Service: Instantiable {^    public init(clockBuilder: Instantiator<Clock>, panel: Panel, api: any Api) {^        self.clockBuilder = clockBuilder^        self.panel = panel^        self.api = api^    }^^    @Instantiated public let clockBuilder: Instantiator<Clock>^    @Instantiated public let panel: Panel^    @Instantiated public let api: any Api^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    let logger: Int^    public init(badge: Badge, panel: Panel, logger: Int = 0) {^        self.logger = logger^        self.badge = badge^        self.panel = panel^    }^^    @Instantiated public let badge: Badge^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct Badge: Instantiable {^    public init(logger: Logger) {^        self.logger = logger^    }^^    @Received public let logger: Logger^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    let logger: Int^    public init(badge: Badge, panel: Panel, logger: Int = 0) {^        self.logger = logger^        self.badge = badge^        self.panel = panel^    }^^    @Instantiated public let badge: Badge^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct Consumer: Instantiable {^    public init() {}^}
	R~public struct Name {}
	R~@Instantiable^public struct Section: Instantiable {^    public init(consumer: Consumer) {^        self.consumer = consumer^    }^^    @Instantiated public let consumer: Consumer^}
	R~@Instantiable(generateMock: true)^public struct GammaScreen: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct DeltaScreen: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct EpsilonScreen: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct ZetaScreen: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct Ticker: Instantiable {^    public init(logger: Logger?) {^        self.logger = logger^    }^^    @Received(onlyIfAvailable: true) public let logger: Logger?^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    @Instantiated public let x: X^    @Instantiated public let a: LazilyInstantiated<A>^    public init(x: X, a: LazilyInstantiated<A>) { self.x = x; self.a = a }^}
	C~~X~Instantiable~public~
	S~@Instantiable^public final class A: Instantiable {^    @Received public let x: X^    @Instantiated public let b: B^    @Instantiated public let mBuilder: Instantiator<M>^    public init(x: X, b: B, mBuilder: Instantiator<M>) { self.x = x; self.b = b; self.mBuilder = mBuilder }^}
	S~@Instantiable^public final class B: Instantiable {^    @Received(onlyIfAvailable: true) public let x: X?^    public init(x: X?) { self.x = x }^}
	S~@Instantiable^public final class M: Instantiable {^    @Instantiated public let x: X^    @Instantiated public let a: A^    public init(x: X, a: A) { self.x = x; self.a = a }^}
	M~App~Base~
	R~@Instantiable(generateMock: .public)^public struct Screen: Instantiable {^    init(api0: any Api0, api1: any Api1) {^        self.api0 = api0^        self.api1 = api1^    }^^    @Instantiated public let api0: any Api0^    @Instantiated public let api1: any Api1^}
	R~#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)
	C~~Service~Instantiable~public~
	R~@Instantiable(generateDependencyTree: true, generateMock: .public)^public final class Home: Instantiable {^    init(screenBuilder: Instantiator<Screen>) {^        self.screenBuilder = screenBuilder^    }^^    @Instantiated let screenBuilder: Instantiator<Screen>^}
	R~@Instantiable^final class Screen: Instantiable {^    init(id: Int, service: Service, api: any Api) {^        self.id = id^        self.service = service^        self.api = api^    }^^    @Forwarded let id: Int^    @Received let service: Service^    @Instantiated let api: any Api^}
	C~fulfillingAdditionalTypes: [(any Api).self]~LiveApi~Instantiable, Api~public~48,49
	C~isRoot: true, generateMock: true~Root~Instantiable~public~50,51
	M~Feed~~
	R~public protocol Service {}
	R~public protocol Logger {}
	C~generateMock: .public~Screen~Instantiable~~50,52
	M~App~Feed~
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~
	C~fulfillingAdditionalTypes: [Logger.self]~DefaultLogger~Logger, Instantiable~public~
	C~generateMock: true~Root0~Instantiable~public~53
	C~generateMock: true~Root1~Instantiable~public~54,53
	C~generateMock: true~Root1~Instantiable~public~53
	C~generateMock: true~Root2~Instantiable~public~53
	C~generateMock: true~Root3~Instantiable~public~53
	C~generateMock: true~Root4~Instantiable~public~53
	C~generateMock: true~Root5~Instantiable~public~53
	C~generateMock: true~Root6~Instantiable~public~53
	C~generateMock: true~Root7~Instantiable~public~53
	C~generateMock: true~Root8~Instantiable~public~53
	C~generateMock: true~Root9~Instantiable~public~53
	C~generateMock: true~Root10~Instantiable~public~53
	C~generateMock: true~Root11~Instantiable~public~53
	C~generateMock: true~Root12~Instantiable~public~53
	C~generateMock: true~Root13~Instantiable~public~53
	C~generateMock: true~Root14~Instantiable~public~53
	C~generateMock: true~Root15~Instantiable~public~53
	C~generateMock: true~Root16~Instantiable~public~53
	C~generateMock: true~Root17~Instantiable~public~53
	C~generateMock: true~Root18~Instantiable~public~53
	C~generateMock: true~Root19~Instantiable~public~53
	C~generateMock: true~Root1~Instantiable~public~55
	C~~Root1Holder~Instantiable~public~53
	R~@Instantiable(generateMock: .public)^public struct F: Instantiable {^    init(api: any Api) { self.api = api }^    @Instantiated public let api: any Api^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    @Instantiated public let f: F^    public init(f: F) {^        self.f = f^    }^}
	S~@Instantiable(fulfillingAdditionalTypes: [Api.self])^public final class A: Api, Instantiable {^    @Received public let x: X^    @Instantiated public let b: B^    @Instantiated public let sBuilder: Instantiator<S>^    public init(x: X, b: B, sBuilder: Instantiator<S>) { self.x = x; self.b = b; self.sBuilder = sBuilder }^}
	S~@Instantiable^public final class S: Instantiable {^    @Instantiated public let x: X^    @Instantiated public let aBuilder: Instantiator<A>^    public init(x: X, aBuilder: Instantiator<A>) { self.x = x; self.aBuilder = aBuilder }^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    @Instantiated public let x: X^    @Instantiated public let f: F^    public init(x: X, f: F) {^        self.x = x^        self.f = f^    }^}
	R~@Instantiable^public struct Chain0: Instantiable {^    public init(chain1: Chain1) {^        self.chain1 = chain1^    }^^    @Instantiated public let chain1: Chain1^}
	R~@Instantiable^public struct Chain1: Instantiable {^    public init(chain2: Chain2) {^        self.chain2 = chain2^    }^^    @Instantiated public let chain2: Chain2^}
	R~@Instantiable^public struct Chain2: Instantiable {^    public init() {}^}
	R~@Instantiable(generateMock: true)^public struct PlainScreen: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^}
	R~@Instantiable(generateMock: true)^public actor StoreScreen: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated let shared: Shared^}
	R~@Instantiable^public struct Chain1: Instantiable {^    public init(engine: EngineLog, chain2: Chain2) {^        self.engine = engine^        self.chain2 = chain2^    }^^    @Instantiated public let engine: EngineLog^    @Instantiated public let chain2: Chain2^}
	R~@Instantiable^public struct Chain2: Instantiable {^    public init(chain3Builder: SendableInstantiator<Chain3>) {^        self.chain3Builder = chain3Builder^    }^^    @Instantiated public let chain3Builder: SendableInstantiator<Chain3>^}
	R~@Instantiable^public struct Chain3: Instantiable {^    public init(chain4: Chain4) {^        self.chain4 = chain4^    }^^    @Instantiated public let chain4: Chain4^}
	R~@Instantiable^public struct Chain4: Instantiable {^    public init(tailBuilder: ErasedInstantiator<(), any Tail>) {^        self.tailBuilder = tailBuilder^    }^^    @Instantiated(fulfilledByType: "Chain5") public let tailBuilder: ErasedInstantiator<(), any Tail>^}
	R~@Instantiable^public struct Chain5: Instantiable, Tail {^    public init(engine: Engine) {^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^}
	R~public struct Engine {^    public init() {}^}
	R~@Instantiable^public struct EngineLog: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(spokeBuilder: Instantiator<Spoke>, shared: Shared) {^        self.spokeBuilder = spokeBuilder^        self.shared = shared^    }^^    @Instantiated public let spokeBuilder: Instantiator<Spoke>^    @Instantiated public let shared: Shared^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(hub: Hub) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(hub: Hub) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub^}
	R~@Instantiable^public struct Spoke: Instantiable {^    public init(hubBuilder: Instantiator<Hub>) {^        self.hubBuilder = hubBuilder^    }^^    @Instantiated public let hubBuilder: Instantiator<Hub>^}
	R~public protocol Tail {}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(sharedBuilder: SendableInstantiator<Shared>) {^        self.sharedBuilder = sharedBuilder^    }^^    @Instantiated public let sharedBuilder: SendableInstantiator<Shared>^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(sharedBuilder: SendableInstantiator<Shared>) {^        self.sharedBuilder = sharedBuilder^    }^^    @Instantiated public let sharedBuilder: SendableInstantiator<Shared>^}
	R~@Instantiable^public struct Chain1: Instantiable {^    public init(plugin: Plugin?) {^        self.plugin = plugin^    }^^    @Instantiated(onlyIfAvailable: true) public let plugin: Plugin?^}
	R~@Instantiable^public struct First0: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct First1: Instantiable {^    public init() {}^}
	R~public struct Plugin {}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(shared: Shared, first: First0, second: Second0) {^        self.shared = shared^        self.first = first^        self.second = second^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let first: First0^    @Instantiated public let second: Second0^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(shared: Shared, first: First1, second: Second1) {^        self.shared = shared^        self.first = first^        self.second = second^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let first: First1^    @Instantiated public let second: Second1^}
	R~@Instantiable^public struct Second0: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Second1: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Chain0: Instantiable {^    public init(clock: Clock, timer: Clock, token: Token?, plugin: Plugin?, chain1: LazilyInstantiated<Chain1>) {^        self.clock = clock^        self.timer = timer^        self.token = token^        self.plugin = plugin^        self.chain1 = chain1^    }^^    @Instantiated public let clock: Clock^    @Received(fulfilledByDependencyNamed: "clock", ofType: Clock.self) public let timer: Clock^    @Received(onlyIfAvailable: true) public let token: Token?^    @Instantiated(onlyIfAvailable: true) public let plugin: Plugin?^    @Instantiated public let chain1: LazilyInstantiated<Chain1>^}
	R~@Instantiable^public struct Chain1: Instantiable {^    public init(engine: Engine) {^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^}
	R~@Instantiable(generateMock: true)^public struct Feature: Instantiable {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable(generateMock: true)^public struct Root0: Instantiable {^    public init(screen: Screen) {^        self.screen = screen^    }^^    @Instantiated public let screen: Screen^}
	R~@Instantiable(generateMock: true)^public struct Root1: Instantiable {^    public init(screen: Screen) {^        self.screen = screen^    }^^    @Instantiated public let screen: Screen^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(shell: Shell) {^        self.shell = shell^    }^^    @Instantiated public let shell: Shell^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(ticket: String, shell: Shell) {^        self.ticket = ticket^        self.shell = shell^    }^^    @Forwarded public let ticket: String^    @Instantiated public let shell: Shell^}
	R~@Instantiable^public struct Card: Instantiable {^    public init(ticket: Ticket?) {^        self.ticket = ticket^    }^^    @Instantiated(onlyIfAvailable: true) public let ticket: Ticket?^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(card: Card) {^        self.card = card^    }^^    @Instantiated public let card: Card^}
	R~@Instantiable^public struct Shell: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~public struct Ticket {}
	R~@Instantiable(generateMock: true)^public struct Feature: Instantiable, Sendable {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable(generateMock: true)^public struct Alpha: Instantiable {^    public init(cog: Cog) {^        self.cog = cog^    }^^    @Instantiated public let cog: Cog^}
	R~@Instantiable^public struct Cog: Instantiable {^    public init(xylo: Xylo) {^        self.xylo = xylo^    }^^    @Instantiated public let xylo: Xylo^}
	R~@Instantiable^public struct Page: Instantiable {^    public init(yarn: Yarn, alpha: Alpha) {^        self.yarn = yarn^        self.alpha = alpha^    }^^    @Instantiated public let yarn: Yarn^    @Instantiated public let alpha: Alpha^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(page: Page) {^        self.page = page^    }^^    @Instantiated public let page: Page^}
	R~@Instantiable^public struct Xylo: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Yarn: Instantiable {^    public init() {}^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(left: Left, rightBuilder: Instantiator<Right>) {^        self.left = left^        self.rightBuilder = rightBuilder^    }^^    @Instantiated public let left: Left^    @Instantiated public let rightBuilder: Instantiator<Right>^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(left: Left, rightBuilder: Instantiator<Right>) {^        self.left = left^        self.rightBuilder = rightBuilder^    }^^    @Instantiated public let left: Left^    @Instantiated public let rightBuilder: Instantiator<Right>^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(ticker: Ticker) {^        self.ticker = ticker^    }^^    @Instantiated public let ticker: Ticker^}
	R~@Instantiable^public struct Left: Instantiable {^    public init(logger: Logger, hub: Hub) {^        self.logger = logger^        self.hub = hub^    }^^    @Instantiated public let logger: Logger^    @Instantiated public let hub: Hub^}
	R~@Instantiable^public struct Logger: Instantiable, Logging {^    public init() {}^}
	R~public protocol Logging {}
	R~public struct AnyLogger: Logging {^    public init(_ logger: some Logging) {^        self.logger = logger^    }^^    public let logger: any Logging^}
	R~@Instantiable^public struct Right: Instantiable {^    public init(logger: Logger?, hub: Hub) {^        self.logger = logger^        self.hub = hub^    }^^    @Forwarded public let logger: Logger?^    @Instantiated public let hub: Hub^}
	R~@Instantiable^public struct Ticker: Instantiable {^    public init(tickerLogger: AnyLogger?) {^        self.tickerLogger = tickerLogger^    }^^    @Received(fulfilledByDependencyNamed: "logger", ofType: Logger.self, erasedToConcreteExistential: true, onlyIfAvailable: true) public let tickerLogger: AnyLogger?^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(worker: Worker) {^        self.worker = worker^    }^^    @Instantiated public let worker: Worker^}
	R~@Instantiable^public struct Leaf: LeafProtocol, Instantiable, Sendable {^    public init() {}^}
	R~public protocol LeafProtocol: Sendable {}
	R~public struct AnyLeaf: LeafProtocol {^    public init(_ leaf: some LeafProtocol) {^        self.leaf = leaf^    }^^    public let leaf: any LeafProtocol^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(leafBuilder: LazilyInstantiated<Leaf>) {^        self.leafBuilder = leafBuilder^    }^^    @Instantiated public let leafBuilder: LazilyInstantiated<Leaf>^}
	R~@Instantiable^public actor Worker: Instantiable {^    public init(leafBuilder: LazilyInstantiated<Leaf>) {^        self.leafBuilder = leafBuilder^    }^^    @Instantiated let leafBuilder: LazilyInstantiated<Leaf>^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(leafBuilder: ErasedInstantiator<(), AnyLeaf>) {^        self.leafBuilder = leafBuilder^    }^^    @Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true) public let leafBuilder: ErasedInstantiator<(), AnyLeaf>^}
	R~@Instantiable^public actor Worker: Instantiable {^    public init(leafBuilder: ErasedInstantiator<(), AnyLeaf>) {^        self.leafBuilder = leafBuilder^    }^^    @Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true) let leafBuilder: ErasedInstantiator<(), AnyLeaf>^}
	R~@Instantiable^public struct Leaf: Instantiable {^    public init(level: Int = 1) {^        self.level = level^    }^^    let level: Int^}
	R~public struct Logger {}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(store: SessionStore) {^        self.store = store^    }^^    @Instantiated public let store: SessionStore^}
	R~@Instantiable^public struct Session: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct SessionStore: Instantiable {^    public init(session: LazilyInstantiated<Session>, tileBuilder: SendableInstantiator<Tile>, leaf: Leaf, ticker: Ticker) {^        self.session = session^        self.tileBuilder = tileBuilder^        self.leaf = leaf^        self.ticker = ticker^    }^^    @Instantiated public let session: LazilyInstantiated<Session>^    @Instantiated public let tileBuilder: SendableInstantiator<Tile>^    @Instantiated public let leaf: Leaf^    @Instantiated public let ticker: Ticker^}
	R~@Instantiable^public struct Tile: Instantiable, Sendable {^    public init() {}^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(courier: Courier) {^        self.courier = courier^    }^^    @Instantiated public let courier: Courier^}
	R~@Instantiable^public actor Courier: Instantiable {^    public init(leafBuilder: Instantiator<Leaf>) {^        self.leafBuilder = leafBuilder^    }^^    @Instantiated let leafBuilder: Instantiator<Leaf>^}
	R~@Instantiable^public actor Worker: Instantiable {^    public init(leafBuilder: Instantiator<Leaf>) {^        self.leafBuilder = leafBuilder^    }^^    @Instantiated let leafBuilder: Instantiator<Leaf>^}
	R~@Instantiable^public actor Courier: Instantiable {^    public init(leafBuilder: ErasedInstantiator<(), AnyLeaf>) {^        self.leafBuilder = leafBuilder^    }^^    @Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true) let leafBuilder: ErasedInstantiator<(), AnyLeaf>^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct Screen2: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct Screen3: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct Screen4: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct Screen5: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct Screen6: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct Screen7: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct SessionStore: Instantiable {^    public init(clock: Clock, session: LazilyInstantiated<Session>) {^        self.clock = clock^        self.session = session^    }^^    @Instantiated public let clock: Clock^    @Instantiated public let session: LazilyInstantiated<Session>^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(logger: Logger, panel: Panel) {^        self.logger = logger^        self.panel = panel^    }^^    @Instantiated public let logger: Logger^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct Screen2: Instantiable {^    public init(logger: Logger, panel: Panel) {^        self.logger = logger^        self.panel = panel^    }^^    @Instantiated public let logger: Logger^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct Screen4: Instantiable {^    public init(logger: Logger, panel: Panel) {^        self.logger = logger^        self.panel = panel^    }^^    @Instantiated public let logger: Logger^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct Screen6: Instantiable {^    public init(logger: Logger, panel: Panel) {^        self.logger = logger^        self.panel = panel^    }^^    @Instantiated public let logger: Logger^    @Instantiated public let panel: Panel^}
	C~~Name~Instantiable~public~56
	C~~Panel~Instantiable~public~57
	C~~Section~Instantiable~public~58
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(hub: Hub) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(dock: Dock) {^        self.dock = dock^    }^^    @Instantiated public let dock: Dock^}
	R~@Instantiable^public struct Dock: Instantiable {^    public init(logger: Logger, ticker: Ticker) {^        self.logger = logger^        self.ticker = ticker^    }^^    @Instantiated public let logger: Logger^    @Instantiated public let ticker: Ticker^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(left: Left, rightBuilder: Instantiator<Right>) {^        self.left = left^        self.rightBuilder = rightBuilder^    }^^    @Instantiated public let left: Left^    @Instantiated public let rightBuilder: Instantiator<Right>^}
	R~@Instantiable^public struct Left: Instantiable {^    public init(logger: Logger, ticker: Ticker) {^        self.logger = logger^        self.ticker = ticker^    }^^    @Instantiated public let logger: Logger^    @Instantiated public let ticker: Ticker^}
	C~~Logger~Instantiable~public~
	R~@Instantiable^public struct Right: Instantiable {^    public init(logger: Logger?, ticker: Ticker) {^        self.logger = logger^        self.ticker = ticker^    }^^    @Forwarded public let logger: Logger?^    @Instantiated public let ticker: Ticker^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(name: any NameProviding, panel: Panel) {^        self.name = name^        self.panel = panel^    }^^    @Instantiated(fulfilledByType: "DefaultName") public let name: any NameProviding^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct Consumer: Instantiable {^    public init(name: any NameProviding) {^        self.name = name^    }^^    @Received public let name: any NameProviding^}
	R~public protocol NameProviding {}
	R~@Instantiable^public struct DefaultName: Instantiable, NameProviding {^    public init() {}^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(link0: Link0) {^        self.link0 = link0^    }^^    @Instantiated public let link0: Link0^}
	R~@Instantiable^public struct Link0: Instantiable {^    public init(link1: Link1) {^        self.link1 = link1^    }^^    @Instantiated public let link1: Link1^}
	R~@Instantiable^public struct Link1: Instantiable {^    public init(link2: Link2) {^        self.link2 = link2^    }^^    @Instantiated public let link2: Link2^}
	R~@Instantiable^public struct Link2: Instantiable {^    public init(link3: Link3) {^        self.link3 = link3^    }^^    @Instantiated public let link3: Link3^}
	R~@Instantiable^public struct Link3: Instantiable {^    public init(ticker: Ticker) {^        self.ticker = ticker^    }^^    @Instantiated public let ticker: Ticker^}
	R~@Instantiable(generateMock: true)^public struct Screen2: Instantiable {^    public init(hub: Hub) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub^}
	R~@Instantiable(generateMock: true)^public struct Screen3: Instantiable {^    public init(hub: Hub) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(holder: Holder, leaf: Leaf) {^        self.holder = holder^        self.leaf = leaf^    }^^    @Instantiated public let holder: Holder^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(box: Box) {^        self.box = box^    }^^    @Instantiated public let box: Box^}
	R~@Instantiable^public struct Box: Instantiable {^    public init(page: Page) {^        self.page = page^    }^^    @Instantiated public let page: Page^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(page: Page) {^        self.page = page^    }^^    @Instantiated public let page: Page^}
	R~@Instantiable^public struct Page: Instantiable {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(store: Store, panelBuilder: Instantiator<Panel>, anyRowBuilder: ErasedInstantiator<(), AnyRow>) {^        self.store = store^        self.panelBuilder = panelBuilder^        self.anyRowBuilder = anyRowBuilder^    }^^    @Instantiated public let store: Store^    @Instantiated public let panelBuilder: Instantiator<Panel>^    @Instantiated(fulfilledByType: "Row", erasedToConcreteExistential: true) public let anyRowBuilder: ErasedInstantiator<(), AnyRow>^}
	R~@Instantiable(generateMock: true)^public struct Panel: Instantiable {^    public init(lazyTab: LazilyInstantiated<Tab>, rowBuilder: Instantiator<Row>, store: Store) {^        self.lazyTab = lazyTab^        self.rowBuilder = rowBuilder^        self.store = store^    }^^    @Instantiated public let lazyTab: LazilyInstantiated<Tab>^    @Instantiated public let rowBuilder: Instantiator<Row>^    @Received public let store: Store^}
	R~@Instantiable^public struct Row: Instantiable {^    public init() {}^}
	R~public struct AnyRow {^    public init(_ row: Row) {^        self.row = row^    }^^    public let row: Row^}
	R~@Instantiable^public struct Tab: Instantiable {^    public init(rowBuilderAlias: Instantiator<Row>) {^        self.rowBuilderAlias = rowBuilderAlias^    }^^    @Received(fulfilledByDependencyNamed: "rowBuilder", ofType: Instantiator<Row>.self) public let rowBuilderAlias: Instantiator<Row>^}
	R~@Instantiable^public struct Badge: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Banner: Instantiable {^    public init(icon: Icon) {^        self.icon = icon^    }^^    @Instantiated public let icon: Icon^}
	R~@Instantiable^public struct Chart: Instantiable {^    public init(legend: Legend) {^        self.legend = legend^    }^^    @Instantiated public let legend: Legend^}
	R~@Instantiable(generateMock: true)^public struct Dashboard: Instantiable {^    public init(holder: Holder, banner: Banner) {^        self.holder = holder^        self.banner = banner^    }^^    @Instantiated public let holder: Holder^    @Instantiated public let banner: Banner^}
	R~@Instantiable^public struct Editor: Instantiable {^    public init(previewBuilder: Instantiator<Preview>, chart: Chart) {^        self.previewBuilder = previewBuilder^        self.chart = chart^    }^^    @Instantiated public let previewBuilder: Instantiator<Preview>^    @Instantiated public let chart: Chart^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(editor: Editor) {^        self.editor = editor^    }^^    @Instantiated public let editor: Editor^}
	R~@Instantiable^public struct Icon: Instantiable {^    public init(badge: Badge) {^        self.badge = badge^    }^^    @Instantiated public let badge: Badge^}
	R~@Instantiable^public struct Legend: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Preview: Instantiable {^    public init(editor: Editor) {^        self.editor = editor^    }^^    @Instantiated public let editor: Editor^}
	C~generateMock: .public~Panel~Instantiable~~38
	C~fulfillingAdditionalTypes: [Api.self]~LiveApi~Api, Instantiable~public~59
	C~~Clock~Instantiable~public~
	C~~Page~Instantiable~public~60
	C~generateMock: true~Root~Instantiable~public~61
	R~@Instantiable(generateMock: true)^public struct GammaScreen: Instantiable {^    public init(panelBuilder: SendableInstantiator<Panel>) {^        self.panelBuilder = panelBuilder^    }^^    @Instantiated public let panelBuilder: SendableInstantiator<Panel>^}
	R~@Instantiable^public struct SessionStore: Instantiable {^    public init(clock: Clock) {^        self.clock = clock^    }^^    @Instantiated public let clock: Clock^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(theme: Theme, page: Page) {^        self.theme = theme^        self.page = page^    }^^    @Instantiated public let theme: Theme^    @Instantiated public let page: Page^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(page: Page) {^        self.page = page^    }^^    @Instantiated public let page: Page^}
	R~@Instantiable^public struct Page: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^}
	R~@Instantiable^public struct Shared: Instantiable {^    public init(theme: Theme?, style: Theme?, first: First) {^        self.theme = theme^        self.style = style^        self.first = first^    }^^    @Received(onlyIfAvailable: true) public let theme: Theme?^    @Received(fulfilledByDependencyNamed: "theme", ofType: Theme.self, onlyIfAvailable: true) public let style: Theme?^    @Instantiated public let first: First^}
	R~@Instantiable^public struct First: Instantiable {^    public init(theme: Theme?) {^        self.theme = theme^    }^^    @Received(onlyIfAvailable: true) public let theme: Theme?^}
	R~@Instantiable^public struct Theme: Instantiable {^    public init() {}^}
	C~~Analytics~Instantiable~public~
	R~@Instantiable^public struct Profile: Instantiable {^    package init(userService: any UserService, analytics: Analytics) {^        self.userService = userService^        self.analytics = analytics^    }^^    @Instantiated public let userService: any UserService^    @Received public let analytics: Analytics^}
	R~@Instantiable(generateDependencyTree: true)^package struct Service: Instantiable {^    package init(analytics: Analytics, profile: Profile) {^        self.analytics = analytics^        self.profile = profile^    }^^    @Instantiated let analytics: Analytics^    @Instantiated let profile: Profile^}
	R~public protocol UserService {}
	R~@Instantiable(fulfillingAdditionalTypes: [UserService.self])^public struct DefaultUserService: Instantiable, UserService {^    public init(analytics: Analytics) {^        self.analytics = analytics^    }^^    @Received public let analytics: Analytics^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    package init(service: Service) {^        self.service = service^    }^^    @Instantiated let service: Service^}
	C~~Stage~Instantiable~public~
	C~generateMock: .public~Panel~Instantiable~~62,63
	R~public protocol Navigator: AnyObject {}
	C~~Hub~Instantiable~~64
	R~@Instantiable^final class Dial: Instantiable {^    init(meterBuilder: Instantiator<Meter>) { self.meterBuilder = meterBuilder }^    @Instantiated let meterBuilder: Instantiator<Meter>^}
	R~@Instantiable^final class Meter: Instantiable {^    init(meterBuilder: Instantiator<Meter>) { self.meterBuilder = meterBuilder }^    @Received let meterBuilder: Instantiator<Meter>^}
	R~@Instantiable(fulfillingAdditionalTypes: [(any Navigator).self])^final class LiveNavigator: Navigator, Instantiable {^    init(dial: Dial) { self.dial = dial }^    @Instantiated let dial: Dial^}
	R~@Instantiable^final class Router: Instantiable {^    init(panel: Panel) { self.panel = panel }^    @Instantiated let panel: Panel^}
	R~@Instantiable(generateMock: true)^final class Root: Instantiable {^    init(router: Router, dial: Dial) { self.router = router; self.dial = dial }^    @Instantiated let router: Router^    @Instantiated let dial: Dial^}
	C~~T2x1~Instantiable~public~65,66
	C~generateMock: true~T3x1~Instantiable~public~67,68
	C~~T8x1~Instantiable~public~66,65
	C~~T4x1~Instantiable~public~69,70
	S~@Instantiable^public final class Child: Instantiable, Marked {^    public init(parentBuilder: Instantiator<Parent>) {^        self.parentBuilder = parentBuilder^    }^^    @Instantiated public let parentBuilder: Instantiator<Parent>^    public var marker = ""^}
	R~public final class AnyChild {^    public init(_ child: Child) {^        self.child = child^    }^^    public let child: Child^}
	R~public protocol Marked: AnyObject {^    var marker: String { get set }^}
	R~func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {^    value.marker = marker^    return value^}
	S~@Instantiable(generateMock: true)^public final class Parent: Instantiable, Marked {^    public init(anyChildBuilder: ErasedInstantiator<(), AnyChild>) {^        self.anyChildBuilder = anyChildBuilder^    }^^    @Instantiated(fulfilledByType: "Child", erasedToConcreteExistential: true) public let anyChildBuilder: ErasedInstantiator<(), AnyChild>^    public var marker = ""^}
	C~~A~Instantiable~public~71,72
	C~~B~Instantiable~public~73,74
	C~~F1~Instantiable~public~73,74
	C~~F2~Instantiable~public~74,73
	C~generateMock: true~Root~Instantiable~public~75,76
	C~~X~Instantiable~public~77
	C~~Cache~Instantiable~public~78
	S~@Instantiable^public final class Entry: Instantiable, Marked {^    public init() {}^^    public var marker = ""^}
	C~~Page1~Instantiable~public~79
	C~~Page2~Instantiable~public~80,79
	C~~Page2Model~Instantiable~public~81
	C~~Page2Store~Instantiable~public~82
	C~~Page3~Instantiable~public~83,84
	C~~Page3Model~Instantiable~public~85
	C~~Page3Store~Instantiable~public~82
	C~generateMock: true~Page4~Instantiable~public~86
	S~@Instantiable^public final class Parent: Instantiable, Marked {^    public init(childBuilder: Instantiator<Child>) {^        self.childBuilder = childBuilder^    }^^    @Instantiated public let childBuilder: Instantiator<Child>^    public var marker = ""^}
	R~public final class State {^    public init() {}^}
	C~generateMock: true~Root~Instantiable~public~87,88
	S~@Instantiable^public final class Settings: Instantiable, Marked {^    public init(state: State = State()) {^        self.state = state^    }^^    let state: State^    public var marker = ""^}
	C~generateMock: true~AlphaScreen~Instantiable~public~89,78,60
	C~generateMock: true~BetaScreen~Instantiable~public~90,78,60
	C~~Entry~Instantiable~public~91
	C~~Panel~Instantiable~public~92
	C~~T0~Instantiable~public~93
	C~~T1~Instantiable~public~91
	C~~T2~Instantiable~public~89
	C~isRoot: true~Root~Instantiable~public~94
	C~generateMock: true~Screen~Instantiable, Sendable~public~95,96
	R~public final class AnyScreen: Sendable {^    public init(_ value: Screen) {^        self.value = value^    }^^    public let value: Screen^}
	S~@Instantiable^public final class A: Instantiable, Marked {^    public init(token: Token, midBuilder: Instantiator<Mid>) {^        self.token = token^        self.midBuilder = midBuilder^    }^    @Received public let token: Token^    @Instantiated public let midBuilder: Instantiator<Mid>^    public var marker = ""^}
	R~public func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {^    value.marker = marker^    return value^}
	S~@Instantiable^public final class Mid: Instantiable, Marked {^    public init(token: Token, aBuilder: ErasedInstantiator<(), AnyA>) {^        self.token = token^        self.aBuilder = aBuilder^    }^    @Instantiated public let token: Token^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let aBuilder: ErasedInstantiator<(), AnyA>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, Marked {^    public init(token: Token, aBuilder: ErasedInstantiator<(), AnyA>) {^        self.token = token^        self.aBuilder = aBuilder^    }^    @Instantiated public let token: Token^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let aBuilder: ErasedInstantiator<(), AnyA>^    public var marker = ""^}
	R~public final class AnyA {^    public init(_ a: A) { self.a = a }^    public let a: A^}
	S~@Instantiable^public final class Token: Instantiable, Marked {^    public init() {}^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Home: Instantiable, Marked {^    public init(session: Session, logger: Logger, t3Builder: Instantiator<T3>) {^        self.session = session^        self.logger = logger^        self.t3Builder = t3Builder^    }^    @Instantiated public let session: Session^    @Instantiated public let logger: Logger^    @Instantiated public let t3Builder: Instantiator<T3>^    public var marker = ""^}
	S~@Instantiable^public final class Logger: Instantiable, Marked {^    public init(t3Builder: Instantiator<T3>?) { self.t3Builder = t3Builder }^    @Received(onlyIfAvailable: true) public let t3Builder: Instantiator<T3>?^    public var marker = ""^}
	S~@Instantiable^public final class Session: Instantiable, Marked {^    public init() {}^    public var marker = ""^}
	S~@Instantiable^public final class T0: Instantiable, Marked {^    public init(session: Session, logger: Logger, t3Builder: Instantiator<T3>) {^        self.session = session^        self.logger = logger^        self.t3Builder = t3Builder^    }^    @Instantiated public let session: Session^    @Instantiated public let logger: Logger^    @Instantiated public let t3Builder: Instantiator<T3>^    public var marker = ""^}
	S~@Instantiable^public final class T3: Instantiable, Marked {^    public init(session: Session?, logger: Logger?, t0Builder: Instantiator<T0>, t4Builder: Instantiator<T4>) {^        self.session = session^        self.logger = logger^        self.t0Builder = t0Builder^        self.t4Builder = t4Builder^    }^    @Received(onlyIfAvailable: true) public let session: Session?^    @Received(onlyIfAvailable: true) public let logger: Logger?^    @Instantiated public let t0Builder: Instantiator<T0>^    @Instantiated public let t4Builder: Instantiator<T4>^    public var marker = ""^}
	S~@Instantiable^public final class T4: Instantiable, Marked {^    public init(t3Builder: Instantiator<T3>) { self.t3Builder = t3Builder }^    @Instantiated public let t3Builder: Instantiator<T3>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, Marked {^    public init(session: LazilyInstantiated<Session>, t3Builder: Instantiator<T3>) {^        self.session = session^        self.t3Builder = t3Builder^    }^    @Instantiated public let session: LazilyInstantiated<Session>^    @Instantiated public let t3Builder: Instantiator<T3>^    public var marker = ""^}
	R~nonisolated(unsafe) public var sessionsBuilt = 0
	S~@Instantiable^public final class Session: Instantiable, Marked {^    public init() {^        sessionsBuilt += 1^        serial = sessionsBuilt^    }^^    public let serial: Int^    public var marker = ""^}
	S~@Instantiable^public final class T0: Instantiable, Marked {^    public init(session: LazilyInstantiated<Session>, t3Builder: Instantiator<T3>) {^        self.session = session^        self.t3Builder = t3Builder^    }^    @Instantiated public let session: LazilyInstantiated<Session>^    @Instantiated public let t3Builder: Instantiator<T3>^    public var marker = ""^}
	S~@Instantiable^public final class T3: Instantiable, Marked {^    public init(session: Session, t0Builder: Instantiator<T0>) {^        self.session = session^        self.t0Builder = t0Builder^    }^    @Received public let session: Session^    @Instantiated public let t0Builder: Instantiator<T0>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class ShareHolder: Instantiable, Marked {^    public init(anyShareApi: AnyShareApi) {^        self.anyShareApi = anyShareApi^    }^    @Instantiated(fulfilledByType: "ShareService", erasedToConcreteExistential: true) public let anyShareApi: AnyShareApi^    public var marker = ""^}
	R~public protocol ShareApi {}
	S~@Instantiable(fulfillingAdditionalTypes: [ShareApi.self])^public final class ShareService: Instantiable, ShareApi, Marked {^    public init(shareTickerBuilder: Instantiator<ShareTicker>, shareName: String = "share") {^        self.shareTickerBuilder = shareTickerBuilder^        self.shareName = shareName^    }^    @Instantiated public let shareTickerBuilder: Instantiator<ShareTicker>^    let shareName: String^    public var marker = ""^}
	R~@Instantiable(fulfillingAdditionalTypes: [ShareApi.self], mockOnly: true)^extension ShareService {^    public static func mock(shareName: String = "share", shareMood: String? = "calm") -> ShareApi {^        ShareStub(shareName: shareName, shareMood: shareMood)^    }^}
	R~public struct ShareStub: ShareApi {^    let shareName: String^    let shareMood: String?^}
	R~public struct AnyShareApi: ShareApi {^    public init(_ value: any ShareApi) {^        self.value = value^    }^    public let value: any ShareApi^}
	S~@Instantiable^public final class ShareTicker: Instantiable, Marked {^    public init(shareApi: ShareApi) {^        self.shareApi = shareApi^    }^    @Instantiated public let shareApi: ShareApi^    public var marker = ""^}
	S~@Instantiable^public final class Editor: Instantiable, Marked {^    public init(previewBuilder: Instantiator<Preview>, toolbar: Toolbar) {^        self.previewBuilder = previewBuilder^        self.toolbar = toolbar^    }^    @Instantiated public let previewBuilder: Instantiator<Preview>^    @Instantiated public let toolbar: Toolbar^    public var marker = ""^}
	S~@Instantiable^public final class Preview: Instantiable, Marked {^    public init(theme: Theme, editor: LazilyInstantiated<Editor>) {^        self.theme = theme^        self.editor = editor^    }^    @Instantiated public let theme: Theme^    @Instantiated public let editor: LazilyInstantiated<Editor>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, Marked {^    public init(editor: Editor) { self.editor = editor }^    @Instantiated public let editor: Editor^    public var marker = ""^}
	S~@Instantiable^public final class Theme: Instantiable, Marked {^    public init() {}^    public var marker = ""^}
	S~@Instantiable^public final class Toolbar: Instantiable, Marked {^    public init(theme: Theme?) { self.theme = theme }^    @Received(onlyIfAvailable: true) public let theme: Theme?^    public var marker = ""^}
	S~@Instantiable^public final class A: Instantiable, Marked {^    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }^    @Instantiated public let bBuilder: Instantiator<B>^    public var marker = ""^}
	S~@Instantiable^public final class B: Instantiable, Marked {^    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }^    @Instantiated public let aBuilder: Instantiator<A>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, Marked {^    public init(first: SendableInstantiator<A>) { self.first = first }^    @Instantiated public let first: SendableInstantiator<A>^    public var marker = ""^}
	S~@Instantiable^public final class A: Instantiable, Marked, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, leafBuilder: Instantiator<Leaf>) {^        self.aBuilder = aBuilder^        self.leafBuilder = leafBuilder^    }^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let leafBuilder: Instantiator<Leaf>^    public var marker = ""^}
	S~@Instantiable^public final class Leaf: Instantiable, Marked, @unchecked Sendable {^    public init(leafBuilder: SendableInstantiator<Leaf>) { self.leafBuilder = leafBuilder }^    @Instantiated public let leafBuilder: SendableInstantiator<Leaf>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, Marked {^    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }^    @Instantiated public let aBuilder: Instantiator<A>^    public var marker = ""^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(holder: Holder) {^        self.holder = holder^    }^^    @Instantiated public let holder: Holder^}
	R~public protocol Marked {^    var marker: String { get set }^}
	R~func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {^    var value = value^    value.marker = marker^    return value^}
	R~@Instantiable^public struct Holder: Instantiable, Marked {^    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^^    public var marker = "built"^}
	R~@Instantiable^public struct A: Instantiable, Marked {^    public init(bBuilder: SendableInstantiator<B>, leaf: Leaf) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received public let bBuilder: SendableInstantiator<B>^    @Instantiated public let leaf: Leaf^^    public var marker = "built"^}
	R~@Instantiable^public struct B: Instantiable, Marked {^    public init(aBuilder: SendableInstantiator<A>, cBuilder: SendableInstantiator<C>) {^        self.aBuilder = aBuilder^        self.cBuilder = cBuilder^    }^^    @Received public let aBuilder: SendableInstantiator<A>^    @Received public let cBuilder: SendableInstantiator<C>^^    public var marker = "built"^}
	R~@Instantiable^public struct C: Instantiable, Marked {^    public init(aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^    }^^    @Received public let aBuilder: SendableInstantiator<A>^^    public var marker = "built"^}
	R~@Instantiable^public struct Leaf: Instantiable, Marked {^    public init() {}^^    public var marker = "built"^}
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, Marked, Sendable {^    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^^    public var marker = "built"^}
	R~@Instantiable^public struct B: Instantiable, Marked, Sendable {^    public init(bBuilder: SendableInstantiator<B>?) {^        self.bBuilder = bBuilder^    }^^    @Received(onlyIfAvailable: true) public let bBuilder: SendableInstantiator<B>?^^    public var marker = "built"^}
	C~generateMock: true~Root~Instantiable~public~91,97,98,99,100
	C~~T1~Instantiable~public~97,101
	R~public final class AnyT1 {^    public init(_ value: T1) {^        self.value = value^    }^    public let value: T1^}
	C~~T2~Instantiable~public~101
	C~~T7~Instantiable~public~102,100
	C~~T8~Instantiable~public~103
	C~~T9~Instantiable~public~98,99
	R~public final class AnyDetail {^    public init(_ value: Detail) {^        self.value = value^    }^    public let value: Detail^}
	C~~Detail~Instantiable~public~104,105,106
	C~~Leaf~Instantiable~public~107,108
	C~~Opener~Instantiable~public~109
	C~generateMock: true~Screen~Instantiable~public~110,111,105,112
	C~~Theme~Instantiable~public~
	R~public enum DefaultCount {^    nonisolated(unsafe) public static var value = 0^}
	R~public final class Stamp: Sendable {^    public init() {^        DefaultCount.value += 1^        serial = DefaultCount.value^    }^^    public let serial: Int^}
	C~isRoot: true~Root~Instantiable~public~113,114
	S~@Instantiable^public final class T0: Instantiable {^    public init(t7Builder: Instantiator<T2>, t8Builder: Instantiator<T1>, stamp: Stamp = Stamp()) {^        self.t7Builder = t7Builder^        self.t8Builder = t8Builder^        self.stamp = stamp^    }^    @Instantiated public let t7Builder: Instantiator<T2>^    @Instantiated public let t8Builder: Instantiator<T1>^    let stamp: Stamp^}
	S~@Instantiable^public final class T1: Instantiable {^    public init(t7Builder: Instantiator<T2>, stamp: Stamp = Stamp()) {^        self.t7Builder = t7Builder^        self.stamp = stamp^    }^    @Received public let t7Builder: Instantiator<T2>^    let stamp: Stamp^}
	S~@Instantiable(generateMock: true)^public final class T2: Instantiable {^    public init(t8Builder: Instantiator<T1>?, t9Builder: Instantiator<T0>, stamp: Stamp = Stamp()) {^        self.t8Builder = t8Builder^        self.t9Builder = t9Builder^        self.stamp = stamp^    }^    @Received(onlyIfAvailable: true) public let t8Builder: Instantiator<T1>?^    @Instantiated public let t9Builder: Instantiator<T0>^    let stamp: Stamp^}
	C~~A~Instantiable, Sendable~public~115
	C~~B~Instantiable, Sendable~public~116
	R~public final class Stamp {^    public init() {^        DefaultCount.value += 1^        serial = DefaultCount.value^    }^^    public let serial: Int^}
	S~@Instantiable^public final class Extra: Instantiable {^    public init(stamp: Stamp = Stamp()) {^        self.stamp = stamp^    }^    let stamp: Stamp^}
	C~~Level~Instantiable~public~117,118
	C~generateMock: true~Root~Instantiable~public~117,118,119,120
	S~@Instantiable(generateMock: .public)^public final class Node: Instantiable {^    public init(part: Part, stamp: Stamp = Stamp()) {^        self.part = part^        self.stamp = stamp^    }^^    @Instantiated public let part: Part^    public let stamp: Stamp^}
	S~@Instantiable^public final class Part: Instantiable {^    public init(nodeBuilder: Instantiator<Node>, stamp: Stamp = Stamp()) {^        self.nodeBuilder = nodeBuilder^        self.stamp = stamp^    }^^    @Received public let nodeBuilder: Instantiator<Node>^    public let stamp: Stamp^}
	C~isRoot: true~Root~Instantiable~public~121
	C~~Leaf~Instantiable~public~122
	C~~Reader~Instantiable~public~16
	C~generateMock: true~Screen~Instantiable~public~123,92,124
	C~~Source~Instantiable~public~125,92
	C~~Token~Instantiable~public~
	R~public final class FirstValue {}
	R~public final class SecondValue {}
	C~generateMock: true~Alpha~Instantiable~public~126,127,128,129
	C~generateMock: true~Beta~Instantiable~public~130,131
	C~generateMock: true~Gamma~Instantiable~public~132,133,134
	C~~Engine~Instantiable~public~
	C~~Flag~Instantiable~public~
	C~~Forwarding~Instantiable~public~135,136,137
	C~~Gauge~Instantiable~public~138
	C~~Middle~Instantiable~public~139,140
	C~~Plain~Instantiable~public~141,136
	C~generateMock: true~Root~Instantiable~public~142,143,144
	C~generateMock: true~Feature~Instantiable~public~145,146
	R~public final class Recorder {^    public init() {}^    public private(set) var log = [String]()^    public func record(_ entry: String) { log.append(entry) }^}
	C~isRoot: true, generateMock: true~Root~Instantiable~public~93,147
	C~~T0~Instantiable~public~93,147
	C~~T1~Instantiable~public~
	C~~T3~Instantiable~public~89,148
	C~~Leaf~Instantiable~public~149
	C~~Maker~Instantiable~public~109
	C~~Other~Instantiable~public~92,125
	C~generateMock: true~Screen~Instantiable~public~124,150
	C~~Source~Instantiable~public~123,151
	C~~Consumer~Instantiable~public~49
	C~generateMock: true~Root~Instantiable~public~152,153
	S~@Instantiable^public final class Leaf: Instantiable, Marked {^    public init(name: String, timer: Timer) {^        self.name = name^        self.timer = timer^    }^^    @Received public let name: String^    @Received public let timer: Timer^    public var marker = "built"^}
	R~public protocol Clock: AnyObject {}
	R~public protocol Timer: AnyObject {}
	R~public final class Ticker: Clock, Timer, Marked {^    public init() {}^^    public var marker = "built"^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public init(name: String, clock: Clock?, leaf: Leaf, level: Int = 1) {^        self.name = name^        self.clock = clock^        self.leaf = leaf^        self.level = level^    }^^    @Forwarded public let name: String^    @Received(onlyIfAvailable: true) public let clock: Clock?^    @Instantiated public let leaf: Leaf^    let level: Int^}
	S~@Instantiable^public final class X0: Instantiable, @unchecked Sendable {^    public init() {}^    public var marker = ""^}
	S~@Instantiable^public final class R0: Instantiable, @unchecked Sendable {^    public init(r0x0: X0) {^        self.r0x0 = r0x0^    }^^    @Received(fulfilledByDependencyNamed: "x0", ofType: X0.self) public let r0x0: X0^    public var marker = ""^}
	S~@Instantiable^public final class M0: Instantiable, @unchecked Sendable {^    public init(r0: LazilyInstantiated<R0>) {^        self.r0 = r0^    }^^    @Instantiated public let r0: LazilyInstantiated<R0>^    public var marker = ""^}
	C~generateMock: true~P0~Instantiable, Sendable~public~154,155
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(parentBuilder: SendableInstantiator<Parent>) {^        self.parentBuilder = parentBuilder^    }^^    @Instantiated public let parentBuilder: SendableInstantiator<Parent>^}
	R~@Instantiable^public struct Parent: Instantiable, Sendable {^    public init(child: Child) {^        self.child = child^    }^^    @Instantiated public let child: Child^    public var marker = ""^}
	R~@Instantiable^public struct Child: Instantiable, Sendable {^    public init(helper: SendableLazilyInstantiated<Helper>) {^        self.helper = helper^    }^^    @Instantiated public let helper: SendableLazilyInstantiated<Helper>^    public var marker = ""^}
	R~@Instantiable^public struct Helper: Instantiable, Sendable {^    public init(gauge: Gauge) {^        self.gauge = gauge^    }^^    @Instantiated public let gauge: Gauge^    public var marker = ""^}
	R~@Instantiable^public struct Gauge: Instantiable, Sendable {^    public init() {}^    public var marker = ""^}
	C~isRoot: true, generateMock: true~Root~Instantiable~public~156,157
	R~@Instantiable^public struct Middle: Instantiable {^    public init(holder: Holder, leafBuilder: SendableInstantiator<Leaf>) {^        self.holder = holder^        self.leafBuilder = leafBuilder^    }^^    @Instantiated public let holder: Holder^    @Instantiated public let leafBuilder: SendableInstantiator<Leaf>^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(leafBuilder: SendableInstantiator<Leaf>?) {^        self.leafBuilder = leafBuilder^    }^^    @Received(onlyIfAvailable: true) public let leafBuilder: SendableInstantiator<Leaf>?^    public var marker = ""^}
	R~@Instantiable^public struct Leaf: Instantiable {^    public init(holder: Holder) {^        self.holder = holder^    }^^    @Instantiated public let holder: Holder^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(childBuilder: SendableInstantiator<Child>, leaf: Leaf) {^        self.childBuilder = childBuilder^        self.leaf = leaf^    }^^    @Instantiated public let childBuilder: SendableInstantiator<Child>^    @Instantiated public let leaf: Leaf^    public var child: Child { childBuilder.instantiate() }^}
	R~@Instantiable(generateMock: true)^public struct Other: Instantiable {^    public init(leafBuilder: SendableInstantiator<Leaf>) {^        self.leafBuilder = leafBuilder^    }^^    @Instantiated public let leafBuilder: SendableInstantiator<Leaf>^}
	R~@Instantiable^public struct Child: Instantiable, Sendable {^    public init(flag: Bool = false) {^        self.flag = flag^    }^^    let flag: Bool^}
	R~@Instantiable^public struct Leaf: Instantiable, Sendable {^    public init(level: Int = 1) {^        self.level = level^    }^^    let level: Int^}
	C~generateMock: .public~Screen~Instantiable~~158
	S~@Instantiable(generateMock: true)^public final class Alpha: Instantiable, Marked {^    public init(bravoBuilder: Instantiator<Bravo>) {^        self.bravoBuilder = bravoBuilder^    }^^    @Instantiated public let bravoBuilder: Instantiator<Bravo>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Bravo: Instantiable, Marked {^    public init(screen: Screen, charlieBuilder: Instantiator<Charlie>) {^        self.screen = screen^        self.charlieBuilder = charlieBuilder^    }^^    @Instantiated public let screen: Screen^    @Instantiated public let charlieBuilder: Instantiator<Charlie>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Charlie: Instantiable, Marked {^    public init(alphaBuilder: Instantiator<Alpha>) {^        self.alphaBuilder = alphaBuilder^    }^^    @Instantiated public let alphaBuilder: Instantiator<Alpha>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Alpha: Instantiable, Marked {^    public init(screen: Screen, bravoBuilder: Instantiator<Bravo>) {^        self.screen = screen^        self.bravoBuilder = bravoBuilder^    }^^    @Instantiated public let screen: Screen^    @Instantiated public let bravoBuilder: Instantiator<Bravo>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Bravo: Instantiable, Marked {^    public init(alphaBuilder: Instantiator<Alpha>) {^        self.alphaBuilder = alphaBuilder^    }^^    @Instantiated public let alphaBuilder: Instantiator<Alpha>^    public var marker = ""^}
	C~~Session~Instantiable~public~
	C~generateMock: .public~Screen~Instantiable~~159,158,50
	C~generateMock: true~Root~Instantiable~public~144,17,53
	C~~Plain~Instantiable~public~159
	C~~Badge~Instantiable~public~160
	C~generateMock: .public~Screen~Instantiable~~50
	C~generateMock: .public~Badge~Instantiable~public~
	C~generateMock: .public~Root~Instantiable~public~53
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~17
	R~public protocol Api: Marked, Sendable {}
	R~public final class Made: Api, @unchecked Sendable {^    public init() {}^^    public var marker = "made"^}
	S~@Instantiable(generateMock: .public)^public final class F: Instantiable, Marked, @unchecked Sendable {^    init(api: any Api) {^        self.api = api^    }^^    @Instantiated public let api: any Api^    public var marker = "built"^}
	S~@Instantiable(fulfillingAdditionalTypes: [Api.self])^public final class Live: Api, Instantiable, @unchecked Sendable {^    public init() {}^^    public var marker = "built"^}
	C~~Hub~Instantiable, @unchecked Sendable~public~3
	C~generateMock: true~First~Instantiable~public~63
	C~generateMock: true~Second~Instantiable~public~161
	C~generateMock: true~Third~Instantiable~public~63,161
	C~~Middle~Instantiable, @unchecked Sendable~public~63
	C~~Screen~Instantiable, @unchecked Sendable~public~136,94
	C~generateMock: true~Root~Instantiable~public~53
	C~generateMock: true~SendableRoot~Instantiable~public~94
	R~public final class Session {^    public init() {}^}
	C~generateMock: .public~Screen~Instantiable~~162,158
	R~public final class Token {^    public init() {}^}
	C~generateMock: true~Root~Instantiable~public~160,53
	S~@Instantiable^public final class Link: Instantiable, @unchecked Sendable {^    public init(nodeBuilder: SendableInstantiator<Node>, timeout: Int = 30) {^        self.nodeBuilder = nodeBuilder^        self.timeout = timeout^    }^^    @Received public let nodeBuilder: SendableInstantiator<Node>^    let timeout: Int^}
	C~generateMock: .public~Node~Instantiable, @unchecked Sendable~public~163
	R~public final class LiveApi: Api {^    public init() {}^}
	C~generateMock: .public~Hub~Instantiable, @unchecked Sendable~public~164,165
	S~@Instantiable^public final class Model: Instantiable, @unchecked Sendable {^    public init(api: any Api, timeout: Int = 30) {^        self.api = api^        self.timeout = timeout^    }^^    @Instantiated public let api: any Api^    let timeout: Int^}
	S~@Instantiable^public final class Page: Instantiable, @unchecked Sendable {^    public init(modelBuilder: Instantiator<Model>, timeout: Int = 30) {^        self.modelBuilder = modelBuilder^        self.timeout = timeout^    }^^    @Instantiated public let modelBuilder: Instantiator<Model>^    let timeout: Int^}
	C~~Part~Instantiable, @unchecked Sendable~public~122
	C~generateMock: .public~Shelf~Instantiable, @unchecked Sendable~~166,167
	C~~Step~Instantiable, @unchecked Sendable~public~168
	C~~Token~Instantiable, @unchecked Sendable~public~
	C~generateMock: .public~Widget~Instantiable, @unchecked Sendable~~5,169
	R~@Instantiable(generateDependencyTree: true)^public struct Screen: Instantiable {^    public init(api: any Api) {^        self.api = api^    }^^    @Instantiated public let api: any Api^}
	R~@Instantiable(generateDependencyTree: true)^public struct Home: Instantiable {^    public init(left: Left, right: Right) {^        self.left = left^        self.right = right^    }^^    @Instantiated public let left: Left^    @Instantiated public let right: Right^}
	R~@Instantiable^public struct Left: Instantiable {^    public init(mid: Mid) {^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^}
	R~@Instantiable^public struct Right: Instantiable {^    public init(mid: Mid) {^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^}
	R~@Instantiable^public struct Mid: Instantiable {^    public init(screen: Screen) {^        self.screen = screen^    }^^    @Instantiated public let screen: Screen^}
	R~@Instantiable(generateDependencyTree: true)^public struct Home: Instantiable {^    public init(wBuilder: Instantiator<W>) {^        self.wBuilder = wBuilder^    }^^    @Instantiated public let wBuilder: Instantiator<W>^}
	R~@Instantiable^public struct W: Instantiable {^    public init(screen: Screen, pBuilder: Instantiator<P>) {^        self.screen = screen^        self.pBuilder = pBuilder^    }^^    @Instantiated public let screen: Screen^    @Instantiated public let pBuilder: Instantiator<P>^}
	R~@Instantiable^public struct P: Instantiable {^    public init(wBuilder: Instantiator<W>) {^        self.wBuilder = wBuilder^    }^^    @Instantiated public let wBuilder: Instantiator<W>^}
	C~~First~Instantiable~public~170,171
	C~generateDependencyTree: true~Home~Instantiable~public~172,173,174
	C~~Left~Instantiable~public~92,175
	C~~Right~Instantiable~public~92,175
	C~~Second~Instantiable~public~170,171
	R~@Instantiable^public struct Detail: Instantiable {^    public init(user: User) {^        self.user = user^    }^^    @Received public let user: User^}
	R~@Instantiable^public struct Header: Instantiable {^    public init(user: User) {^        self.user = user^    }^^    @Received public let user: User^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(user: LazilyInstantiated<User>, screen: Screen) {^        self.user = user^        self.screen = screen^    }^^    @Instantiated public let user: LazilyInstantiated<User>^    @Instantiated public let screen: Screen^}
	R~@Instantiable(generateDependencyTree: true)^public struct Screen: Instantiable {^    public init(detailBuilder: Instantiator<Detail>, header: Header) {^        self.detailBuilder = detailBuilder^        self.header = header^    }^^    @Instantiated public let detailBuilder: Instantiator<Detail>^    @Instantiated public let header: Header^}
	C~~User~Instantiable, Sendable~public~
	R~public protocol Store {}
	C~generateMock: .public~Detail~Instantiable~~34,176
	C~generateMock: .public~Root~Instantiable~public~18
	C~fulfillingAdditionalTypes: [Store.self]~LiveStore~Store, Instantiable~public~
	R~public protocol Clock {}
	C~generateMock: .public~Root~Instantiable~public~53,59
	R~public protocol Gadget {}
	C~~ServiceHost~Instantiable~public~50
	C~generateMock: .public~Screen~Instantiable~~177
	C~~Panel~Instantiable~public~178
	C~generateMock: true~Home~Instantiable~public~60
	C~fulfillingAdditionalTypes: [Gadget.self]~LiveGadget~Gadget, Instantiable~public~
	R~@Instantiable^public actor A1: Instantiable {^    public init(x: X) { self.x = x }^    @Instantiated let x: X^}
	C~~B1~Instantiable~public~179
	C~~Link1~Instantiable, Sendable~public~180
	C~~Link2~Instantiable, Sendable~public~
	C~generateMock: .public~Root~Instantiable~public~181,182
	C~~X~Instantiable, Sendable~public~183
	C~~B2~Instantiable~public~179
	C~~Link2~Instantiable, Sendable~public~184
	C~~Link3~Instantiable, Sendable~public~185
	C~~Link4~Instantiable, Sendable~public~
	C~generateMock: .public~Root~Instantiable~public~181,182,186
	C~~B3~Instantiable~public~179
	C~~B4~Instantiable~public~179
	C~~Link4~Instantiable, Sendable~public~187
	C~~Link5~Instantiable, Sendable~public~188
	C~~Link6~Instantiable, Sendable~public~189
	C~~Link7~Instantiable, Sendable~public~190
	C~~Link8~Instantiable, Sendable~public~
	C~generateMock: .public~Root~Instantiable~public~181,182,186,191,192
	C~~Link3~Instantiable, Sendable~public~
	M~Clients~~
	C~generateMock: .public~Client~Instantiable~~
	M~Services~Clients~
	C~generateMock: .public~Service~Instantiable~~193,38
	M~App~Clients Services~
	C~fulfillingAdditionalTypes: [(any Api).self]~LiveApi~Api, Instantiable~public~
	C~generateMock: true~Root~Instantiable~public~50
	R~public final class Theme {}
	C~generateMock: .public~Client~Instantiable~~194
	C~~Gizmo~Instantiable~public~
	C~generateMock: .public~Service~Instantiable~~193,195
	M~Services~~
	C~~A~Instantiable~public~118
	C~~B~Instantiable~public~74
	C~generateMock: .public~Service~Instantiable~~74
	M~App~Services~
	C~~Mark~Instantiable~public~
	C~~A~Instantiable~public~196,197,38
	C~~B~Instantiable~public~198
	C~~Flow~Instantiable~public~74,72
	C~generateMock: .public~Service~Instantiable~~199,200
	C~fulfillingAdditionalTypes: [(any Api).self]~LiveApi~Api, Instantiable~public~197,201
	R~public protocol Gizmo {}
	R~@Instantiable(generateDependencyTree: true)^public struct Mid: Instantiable {^    public init(gizmo: any Gizmo) {^        self.gizmo = gizmo^    }^^    @Instantiated public let gizmo: any Gizmo^}
	R~public protocol Place0 {}
	R~public protocol Place1 {}
	R~@Instantiable(generateDependencyTree: true)^public struct Sub0: Instantiable {^    public init(place0: any Place0) {^        self.place0 = place0^    }^^    @Instantiated public let place0: any Place0^}
	R~@Instantiable(generateDependencyTree: true)^public struct Sub1: Instantiable {^    public init(place1: any Place1) {^        self.place1 = place1^    }^^    @Instantiated public let place1: any Place1^}
	R~@Instantiable(generateDependencyTree: true)^public struct Top: Instantiable {^    public init(sub0: Sub0, sub1: Sub1, twin: Twin) {^        self.sub0 = sub0^        self.sub1 = sub1^        self.twin = twin^    }^^    @Instantiated public let sub0: Sub0^    @Instantiated public let sub1: Sub1^    @Instantiated public let twin: Twin^}
	R~@Instantiable(generateDependencyTree: true)^public struct Twin: Instantiable {^    public init(place0: any Place0) {^        self.place0 = place0^    }^^    @Instantiated public let place0: any Place0^}
	R~@Instantiable(fulfillingAdditionalTypes: [Place0.self])^public struct DefaultPlace0: Instantiable, Place0 {^    public init(sub1: Sub1) {^        self.sub1 = sub1^    }^^    @Instantiated public let sub1: Sub1^}
	R~@Instantiable(fulfillingAdditionalTypes: [Place1.self])^public struct DefaultPlace1: Instantiable, Place1 {^    public init(gadget: any Gadget) {^        self.gadget = gadget^    }^^    @Instantiated public let gadget: any Gadget^}
	R~@Instantiable(generateDependencyTree: true)^public struct Host: Instantiable {^    public init(top: Top) {^        self.top = top^    }^^    @Instantiated public let top: Top^}
	R~@Instantiable(generateDependencyTree: true)^public struct Top: Instantiable {^    public init(sub0: Sub0) {^        self.sub0 = sub0^    }^^    @Instantiated public let sub0: Sub0^}
	R~@Instantiable(fulfillingAdditionalTypes: [Place0.self])^public struct DefaultPlace0: Instantiable, Place0 {^    public init(gadget: any Gadget) {^        self.gadget = gadget^    }^^    @Instantiated public let gadget: any Gadget^}
	R~@Instantiable(generateDependencyTree: true)^public struct Top: Instantiable {^    public init(sub0: Sub0, sub1: Sub1) {^        self.sub0 = sub0^        self.sub1 = sub1^    }^^    @Instantiated public let sub0: Sub0^    @Instantiated public let sub1: Sub1^}
	R~@Instantiable(fulfillingAdditionalTypes: [Place0.self])^public struct DefaultPlace0: Instantiable, Place0 {^    public init(mid: Mid) {^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^}
	R~@Instantiable(fulfillingAdditionalTypes: [Place1.self])^public struct DefaultPlace1: Instantiable, Place1 {^    public init() {}^}
	R~public protocol Place2 {}
	R~@Instantiable(generateDependencyTree: true)^public struct Sub2: Instantiable {^    public init(place2: any Place2) {^        self.place2 = place2^    }^^    @Instantiated public let place2: any Place2^}
	R~@Instantiable(generateDependencyTree: true)^public struct Top: Instantiable {^    public init(sub0: Sub0, sub1: Sub1, sub2: Sub2) {^        self.sub0 = sub0^        self.sub1 = sub1^        self.sub2 = sub2^    }^^    @Instantiated public let sub0: Sub0^    @Instantiated public let sub1: Sub1^    @Instantiated public let sub2: Sub2^}
	R~@Instantiable(fulfillingAdditionalTypes: [Place1.self])^public struct DefaultPlace1: Instantiable, Place1 {^    public init(sub2: Sub2) {^        self.sub2 = sub2^    }^^    @Instantiated public let sub2: Sub2^}
	R~@Instantiable(fulfillingAdditionalTypes: [Place2.self])^public struct DefaultPlace2: Instantiable, Place2 {^    public init(gadget: any Gadget) {^        self.gadget = gadget^    }^^    @Instantiated public let gadget: any Gadget^}
	R~public protocol S0Network: Sendable {}
	C~~S0Badge~Instantiable, Sendable~public~
	C~~S0BadgeReader~Instantiable, Sendable~public~202
	C~~S0Home~Instantiable, Sendable~public~203,204
	C~~S0Feed~Instantiable, Sendable~public~205,206,207
	C~~S0Sheet~Instantiable, Sendable~public~208,204
	C~generateDependencyTree: true, generateMock: true~S0FeatureSeam~Instantiable, Sendable~public~208,207
	R~public protocol S1Network: Sendable {}
	C~~S1Badge~Instantiable, Sendable~public~
	C~~S1BadgeReader~Instantiable, Sendable~public~209
	C~~S1Home~Instantiable, Sendable~public~210,211
	C~~S1Feed~Instantiable, Sendable~public~212,213,214
	C~~S1Sheet~Instantiable, Sendable~public~215,211
	C~generateDependencyTree: true, generateMock: true~S1FeatureSeam~Instantiable, Sendable~public~215,214
	R~public protocol S2Network: Sendable {}
	C~~S2Badge~Instantiable, Sendable~public~
	C~~S2BadgeReader~Instantiable, Sendable~public~216
	C~~S2Home~Instantiable, Sendable~public~217,218
	C~~S2Feed~Instantiable, Sendable~public~219,220,221
	C~~S2Sheet~Instantiable, Sendable~public~222,218
	C~generateDependencyTree: true, generateMock: true~S2FeatureSeam~Instantiable, Sendable~public~222,221
	R~public protocol S3Network: Sendable {}
	C~~S3Badge~Instantiable, Sendable~public~
	C~~S3BadgeReader~Instantiable, Sendable~public~223
	C~~S3Home~Instantiable, Sendable~public~224,225
	C~~S3Feed~Instantiable, Sendable~public~226,227,228
	C~~S3Sheet~Instantiable, Sendable~public~229,225
	C~generateDependencyTree: true, generateMock: true~S3FeatureSeam~Instantiable, Sendable~public~229,228
	R~public protocol Analytics {}
	R~@Instantiable^public struct Detail: Instantiable {^    public init(analytics: (any Analytics)?) {^        self.analytics = analytics^    }^^    @Instantiated(onlyIfAvailable: true) public let analytics: (any Analytics)?^}
	R~@Instantiable^public struct Gauge: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Home: Instantiable {^    public init(detailBuilder: Instantiator<Detail>) {^        self.detailBuilder = detailBuilder^    }^^    @Instantiated public let detailBuilder: Instantiator<Detail>^}
	R~@Instantiable(generateDependencyTree: true)^public struct Panel: Instantiable {^    public init(gauge: Gauge) {^        self.gauge = gauge^    }^^    @Instantiated public let gauge: Gauge^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(home: Home, search: Search) {^        self.home = home^        self.search = search^    }^^    @Instantiated public let home: Home^    @Instantiated public let search: Search^}
	R~@Instantiable^public struct Search: Instantiable {^    public init(detailBuilder: Instantiator<Detail>) {^        self.detailBuilder = detailBuilder^    }^^    @Instantiated public let detailBuilder: Instantiator<Detail>^}
	R~@Instantiable^public struct Child: Instantiable {^    public init(grandBuilder: Instantiator<Grand>) {^        self.grandBuilder = grandBuilder^    }^^    @Instantiated public let grandBuilder: Instantiator<Grand>^}
	R~@Instantiable^public struct CycleHead: Instantiable {^    public init(panel: Panel, tailBuilder: Instantiator<CycleTail>) {^        self.panel = panel^        self.tailBuilder = tailBuilder^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let tailBuilder: Instantiator<CycleTail>^}
	R~@Instantiable^public struct CycleTail: Instantiable {^    public init(headBuilder: Instantiator<CycleHead>) {^        self.headBuilder = headBuilder^    }^^    @Instantiated public let headBuilder: Instantiator<CycleHead>^}
	R~@Instantiable^public struct Cycling: Instantiable {^    public init(childBuilder: Instantiator<Child>) {^        self.childBuilder = childBuilder^    }^^    @Instantiated public let childBuilder: Instantiator<Child>^}
	R~@Instantiable^public struct EntryA: Instantiable {^    public init(stepBuilder: Instantiator<LoopStep>) {^        self.stepBuilder = stepBuilder^    }^^    @Instantiated public let stepBuilder: Instantiator<LoopStep>^}
	R~@Instantiable^public struct EntryB: Instantiable {^    public init(stepBuilder: Instantiator<LoopStep>) {^        self.stepBuilder = stepBuilder^    }^^    @Instantiated public let stepBuilder: Instantiator<LoopStep>^}
	R~@Instantiable^public struct ErasedPanelHolder: Instantiable {^    public init(panelBuilder: ErasedInstantiator<(), any PanelScreen>) {^        self.panelBuilder = panelBuilder^    }^^    @Instantiated(fulfilledByType: "ScreenPanel") public let panelBuilder: ErasedInstantiator<(), any PanelScreen>^}
	R~@Instantiable^public struct First: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct Grand: Instantiable {^    public init(childBuilder: Instantiator<Child>) {^        self.childBuilder = childBuilder^    }^^    @Instantiated public let childBuilder: Instantiator<Child>^}
	R~@Instantiable^public struct LazyPanel: Instantiable {^    public init(api: LazilyInstantiated<any Api>) {^        self.api = api^    }^^    @Instantiated public let api: LazilyInstantiated<any Api>^}
	R~@Instantiable^public struct LazySecond: Instantiable {^    public init(panel: LazilyInstantiated<Panel>) {^        self.panel = panel^    }^^    @Instantiated public let panel: LazilyInstantiated<Panel>^}
	R~@Instantiable^public struct Left: Instantiable {^    public init(window: Window) {^        self.window = window^    }^^    @Instantiated public let window: Window^}
	R~@Instantiable^public struct LoopBack: Instantiable {^    public init(stepBuilder: Instantiator<LoopStep>) {^        self.stepBuilder = stepBuilder^    }^^    @Instantiated public let stepBuilder: Instantiator<LoopStep>^}
	R~@Instantiable^public struct LoopStep: Instantiable {^    public init(panel: Panel, backBuilder: Instantiator<LoopBack>) {^        self.panel = panel^        self.backBuilder = backBuilder^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let backBuilder: Instantiator<LoopBack>^}
	R~@Instantiable^public struct Looping: Instantiable {^    public init(api: any Api, childBuilder: Instantiator<Child>) {^        self.api = api^        self.childBuilder = childBuilder^    }^^    @Instantiated public let api: any Api^    @Instantiated public let childBuilder: Instantiator<Child>^}
	R~@Instantiable^public struct Middle: Instantiable {^    public init(left: Left, right: Right) {^        self.left = left^        self.right = right^    }^^    @Instantiated public let left: Left^    @Instantiated public let right: Right^}
	R~@Instantiable(generateDependencyTree: true)^public struct Office: Instantiable {^    public init(head: CycleHead) {^        self.head = head^    }^^    @Instantiated public let head: CycleHead^}
	R~@Instantiable^public struct Other: Instantiable {^    public init(api: any Api) {^        self.api = api^    }^^    @Instantiated public let api: any Api^}
	R~@Instantiable^public struct OtherOuter: Instantiable {^    public init(middle: Middle) {^        self.middle = middle^    }^^    @Instantiated public let middle: Middle^}
	R~@Instantiable^public struct Outer: Instantiable {^    public init(middle: Middle) {^        self.middle = middle^    }^^    @Instantiated public let middle: Middle^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(api: any Api) {^        self.api = api^    }^^    @Instantiated public let api: any Api^}
	R~public protocol PanelScreen {}
	R~@Instantiable^public struct PanelTail: Instantiable {^    public init(panel: Panel, headBuilder: Instantiator<TailHead>) {^        self.panel = panel^        self.headBuilder = headBuilder^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let headBuilder: Instantiator<TailHead>^}
	R~@Instantiable^public struct PlainPanelHolder: Instantiable {^    public init(panel: ScreenPanel) {^        self.panel = panel^    }^^    @Instantiated public let panel: ScreenPanel^}
	R~@Instantiable^public struct Renamer: Instantiable {^    public init(renamedPanel: Panel, api: any Api) {^        self.renamedPanel = renamedPanel^        self.api = api^    }^^    @Received(fulfilledByDependencyNamed: "panel", ofType: Panel.self) public let renamedPanel: Panel^    @Instantiated public let api: any Api^}
	R~@Instantiable^public struct Right: Instantiable {^    public init(window: Window) {^        self.window = window^    }^^    @Instantiated public let window: Window^}
	R~@Instantiable^public struct RingChild: Instantiable {^    public init(api: any Api, grandBuilder: Instantiator<RingGrand>) {^        self.api = api^        self.grandBuilder = grandBuilder^    }^^    @Instantiated public let api: any Api^    @Instantiated public let grandBuilder: Instantiator<RingGrand>^}
	R~@Instantiable^public struct RingGrand: Instantiable {^    public init(childBuilder: Instantiator<RingChild>) {^        self.childBuilder = childBuilder^    }^^    @Instantiated public let childBuilder: Instantiator<RingChild>^}
	R~@Instantiable^public struct ScreenPanel: Instantiable, PanelScreen {^    public init(api: any Api) {^        self.api = api^    }^^    @Instantiated public let api: any Api^}
	R~@Instantiable^public struct Second: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct SendableHolder: Instantiable, Sendable {^    public init(panelBuilder: SendableInstantiator<Panel>) {^        self.panelBuilder = panelBuilder^    }^^    @Instantiated public let panelBuilder: SendableInstantiator<Panel>^}
	R~@Instantiable^public struct Service: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct TailHead: Instantiable {^    public init(tailBuilder: Instantiator<PanelTail>) {^        self.tailBuilder = tailBuilder^    }^^    @Instantiated public let tailBuilder: Instantiator<PanelTail>^}
	R~@Instantiable^public struct Watcher: Instantiable {^    public init(panel: Panel?, api: any Api) {^        self.panel = panel^        self.api = api^    }^^    @Received(onlyIfAvailable: true) public let panel: Panel?^    @Instantiated public let api: any Api^}
	R~@Instantiable^public struct Window: Instantiable {^    public init(service: Service, api: any Api) {^        self.service = service^        self.api = api^    }^^    @Instantiated public let service: Service^    @Instantiated public let api: any Api^}
	R~@Instantiable(fulfillingAdditionalTypes: [Api.self])^public struct DefaultApi: Instantiable, Api {^    public init() {}^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(office: Office) {^        self.office = office^    }^^    @Instantiated public let office: Office^}
	R~@Instantiable^public struct Head: Instantiable, Sendable {^    public init(note: Note, reader: Reader, tailBuilder: SendableInstantiator<Tail>) {^        self.note = note^        self.reader = reader^        self.tailBuilder = tailBuilder^    }^^    @Received public let note: Note^    @Instantiated public let reader: Reader^    @Instantiated public let tailBuilder: SendableInstantiator<Tail>^}
	R~@Instantiable^public struct Note: Instantiable, Sendable {^    public init() {}^}
	R~@Instantiable(generateDependencyTree: true)^public struct Office: Instantiable, Sendable {^    public init(head: Head) {^        self.head = head^    }^^    @Instantiated public let head: Head^}
	R~@Instantiable^public struct Reader: Instantiable, Sendable {^    public init(service: any Service) {^        self.service = service^    }^^    @Instantiated public let service: any Service^}
	R~public protocol Service: Sendable {}
	R~@Instantiable^public struct Tail: Instantiable, Sendable {^    public init(note: Note, head: Head) {^        self.note = note^        self.head = head^    }^^    @Instantiated public let note: Note^    @Instantiated public let head: Head^}
	R~@Instantiable(fulfillingAdditionalTypes: [Service.self])^public struct DefaultService: Instantiable, Service {^    public init() {}^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(note: Note, office: Office) {^        self.note = note^        self.office = office^    }^^    @Instantiated public let note: Note^    @Instantiated public let office: Office^}
	C~generateDependencyTree: true~Home~Instantiable~public~230,231
	C~~ScreenA~Instantiable~public~38,232,233,234
	C~~ScreenB~Instantiable~public~38,235
	C~~TabX~Instantiable~public~38,236
	C~~TabY~Instantiable~public~38,237
	C~fulfillingAdditionalTypes: [Api.self]~DefaultApi~Instantiable, Api~public~
	C~isRoot: true~Root~Instantiable~public~51
	R~@Instantiable^public struct Detail: Instantiable {^    public init(screenBuilder: Instantiator<Screen>) {^        self.screenBuilder = screenBuilder^    }^^    @Received public let screenBuilder: Instantiator<Screen>^}
	R~@Instantiable(generateDependencyTree: true)^public struct Flow: Instantiable {^    public init(session: Session, screenBuilder: Instantiator<Screen>, other: Other) {^        self.session = session^        self.screenBuilder = screenBuilder^        self.other = other^    }^^    @Instantiated public let session: Session^    @Instantiated public let screenBuilder: Instantiator<Screen>^    @Instantiated public let other: Other^}
	R~@Instantiable^public struct Other: Instantiable {^    public init(screenBuilder_received: Thing) {^        self.screenBuilder_received = screenBuilder_received^    }^^    @Received public let screenBuilder_received: Thing^}
	C~~Screen~Instantiable~public~159,238,18
	R~@Instantiable^public struct Step: Instantiable {^    public init(session: Session, screenBuilder: Instantiator<Screen>) {^        self.session = session^        self.screenBuilder = screenBuilder^    }^^    @Instantiated public let session: Session^    @Instantiated public let screenBuilder: Instantiator<Screen>^}
	R~@Instantiable^public struct Thing: Instantiable {^    public init() {}^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(screenBuilder_received: Thing, flow: Flow) {^        self.screenBuilder_received = screenBuilder_received^        self.flow = flow^    }^^    @Instantiated public let screenBuilder_received: Thing^    @Instantiated public let flow: Flow^}
	C~fulfillingAdditionalTypes: [(any Service).self]~LiveService~Service, Instantiable~public~
	C~generateMock: true~Panel~Instantiable~public~56
	C~isRoot: true, generateMock: true~Root0~Instantiable~public~50,239
	C~generateMock: true~Screen0~Instantiable~public~49,60
	C~generateMock: true~Section~Instantiable~public~240
	C~isRoot: true, generateMock: true~Root1~Instantiable~public~241,242
	C~isRoot: true, generateMock: true~Root2~Instantiable~public~50,243
	C~isRoot: true, generateMock: true~Root3~Instantiable~public~241,244
	C~isRoot: true, generateMock: true~Root4~Instantiable~public~50,245
	C~isRoot: true, generateMock: true~Root5~Instantiable~public~241,246
	C~generateMock: true~Screen1~Instantiable~public~240,60
	C~generateMock: true~Screen2~Instantiable~public~49,60
	C~generateMock: true~Screen3~Instantiable~public~240,60
	C~generateMock: true~Screen4~Instantiable~public~49,60
	C~generateMock: true~Screen5~Instantiable~public~240,60
	R~@Instantiable(generateMock: .public)^public struct G: Instantiable {^    public init(api: any Api) {^        self.api = api^    }^^    @Instantiated public let api: any Api^}
	C~generateMock: .public~G10~Instantiable~public~0
	C~generateMock: .public~G11~Instantiable~public~0
	C~generateMock: .public~G12~Instantiable~public~0
	C~generateMock: .public~G13~Instantiable~public~0
	C~generateMock: .public~G14~Instantiable~public~0
	C~generateMock: .public~G15~Instantiable~public~0
	C~generateMock: .public~G16~Instantiable~public~0
	C~generateMock: .public~G17~Instantiable~public~0
	C~generateMock: .public~G18~Instantiable~public~0
	C~generateMock: .public~G19~Instantiable~public~0
	C~generateMock: true~Root~Instantiable~public~3,6,7,8,9,10,11,12,13,14,15,247,248,249,250,251,252,253,254,255,256
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(leafBuilder0: SendableInstantiator<Leaf>, leafBuilder1: SendableInstantiator<Leaf>, leafBuilder2: SendableInstantiator<Leaf>, leafBuilder3: SendableInstantiator<Leaf>, leafBuilder4: SendableInstantiator<Leaf>, leafBuilder5: SendableInstantiator<Leaf>, leafBuilder6: SendableInstantiator<Leaf>, leafBuilder7: SendableInstantiator<Leaf>, leafBuilder8: SendableInstantiator<Leaf>, leafBuilder9: SendableInstantiator<Leaf>, leafBuilder10: SendableInstantiator<Leaf>, leafBuilder11: SendableInstantiator<Leaf>, leafBuilder12: SendableInstantiator<Leaf>, leafBuilder13: SendableInstantiator<Leaf>, leafBuilder14: SendableInstantiator<Leaf>, leafBuilder15: SendableInstantiator<Leaf>, leafBuilder16: SendableInstantiator<Leaf>, leafBuilder17: SendableInstantiator<Leaf>, leafBuilder18: SendableInstantiator<Leaf>, leafBuilder19: SendableInstantiator<Leaf>, leafBuilder20: SendableInstantiator<Leaf>, leafBuilder21: SendableInstantiator<Leaf>, leafBuilder22: SendableInstantiator<Leaf>, leafBuilder23: SendableInstantiator<Leaf>, leafBuilder24: SendableInstantiator<Leaf>, leafBuilder25: SendableInstantiator<Leaf>, leafBuilder26: SendableInstantiator<Leaf>, leafBuilder27: SendableInstantiator<Leaf>, leafBuilder28: SendableInstantiator<Leaf>, leafBuilder29: SendableInstantiator<Leaf>, leafBuilder30: SendableInstantiator<Leaf>, leafBuilder31: SendableInstantiator<Leaf>, leafBuilder32: SendableInstantiator<Leaf>, leafBuilder33: SendableInstantiator<Leaf>, leafBuilder34: SendableInstantiator<Leaf>, leafBuilder35: SendableInstantiator<Leaf>, leafBuilder36: SendableInstantiator<Leaf>, leafBuilder37: SendableInstantiator<Leaf>, leafBuilder38: SendableInstantiator<Leaf>, leafBuilder39: SendableInstantiator<Leaf>, leafBuilder40: SendableInstantiator<Leaf>, leafBuilder41: SendableInstantiator<Leaf>, leafBuilder42: SendableInstantiator<Leaf>, leafBuilder43: SendableInstantiator<Leaf>, leafBuilder44: SendableInstantiator<Leaf>, leafBuilder45: SendableInstantiator<Leaf>, leafBuilder46: SendableInstantiator<Leaf>, leafBuilder47: SendableInstantiator<Leaf>, leafBuilder48: SendableInstantiator<Leaf>, leafBuilder49: SendableInstantiator<Leaf>, leafBuilder50: SendableInstantiator<Leaf>, leafBuilder51: SendableInstantiator<Leaf>, leafBuilder52: SendableInstantiator<Leaf>, leafBuilder53: SendableInstantiator<Leaf>, leafBuilder54: SendableInstantiator<Leaf>, leafBuilder55: SendableInstantiator<Leaf>, leafBuilder56: SendableInstantiator<Leaf>, leafBuilder57: SendableInstantiator<Leaf>, leafBuilder58: SendableInstantiator<Leaf>, leafBuilder59: SendableInstantiator<Leaf>, leafBuilder60: SendableInstantiator<Leaf>, leafBuilder61: SendableInstantiator<Leaf>, leafBuilder62: SendableInstantiator<Leaf>, leafBuilder63: SendableInstantiator<Leaf>, leafBuilder64: SendableInstantiator<Leaf>, leafBuilder65: SendableInstantiator<Leaf>, leafBuilder66: SendableInstantiator<Leaf>, leafBuilder67: SendableInstantiator<Leaf>, leafBuilder68: SendableInstantiator<Leaf>, leafBuilder69: SendableInstantiator<Leaf>, leafBuilder70: SendableInstantiator<Leaf>, leafBuilder71: SendableInstantiator<Leaf>, leafBuilder72: SendableInstantiator<Leaf>, leafBuilder73: SendableInstantiator<Leaf>, leafBuilder74: SendableInstantiator<Leaf>, leafBuilder75: SendableInstantiator<Leaf>, leafBuilder76: SendableInstantiator<Leaf>, leafBuilder77: SendableInstantiator<Leaf>, leafBuilder78: SendableInstantiator<Leaf>, leafBuilder79: SendableInstantiator<Leaf>, leafBuilder80: SendableInstantiator<Leaf>, leafBuilder81: SendableInstantiator<Leaf>, leafBuilder82: SendableInstantiator<Leaf>, leafBuilder83: SendableInstantiator<Leaf>, leafBuilder84: SendableInstantiator<Leaf>, leafBuilder85: SendableInstantiator<Leaf>, leafBuilder86: SendableInstantiator<Leaf>, leafBuilder87: SendableInstantiator<Leaf>, leafBuilder88: SendableInstantiator<Leaf>, leafBuilder89: SendableInstantiator<Leaf>, leafBuilder90: SendableInstantiator<Leaf>, leafBuilder91: SendableInstantiator<Leaf>, leafBuilder92: SendableInstantiator<Leaf>, leafBuilder93: SendableInstantiator<Leaf>, leafBuilder94: SendableInstantiator<Leaf>, leafBuilder95: SendableInstantiator<Leaf>, leafBuilder96: SendableInstantiator<Leaf>, leafBuilder97: SendableInstantiator<Leaf>, leafBuilder98: SendableInstantiator<Leaf>, leafBuilder99: SendableInstantiator<Leaf>, leafBuilder100: SendableInstantiator<Leaf>, leafBuilder101: SendableInstantiator<Leaf>, leafBuilder102: SendableInstantiator<Leaf>, leafBuilder103: SendableInstantiator<Leaf>, leafBuilder104: SendableInstantiator<Leaf>, leafBuilder105: SendableInstantiator<Leaf>, leafBuilder106: SendableInstantiator<Leaf>, leafBuilder107: SendableInstantiator<Leaf>, leafBuilder108: SendableInstantiator<Leaf>, leafBuilder109: SendableInstantiator<Leaf>, leafBuilder110: SendableInstantiator<Leaf>, leafBuilder111: SendableInstantiator<Leaf>, leafBuilder112: SendableInstantiator<Leaf>, leafBuilder113: SendableInstantiator<Leaf>, leafBuilder114: SendableInstantiator<Leaf>, leafBuilder115: SendableInstantiator<Leaf>, leafBuilder116: SendableInstantiator<Leaf>, leafBuilder117: SendableInstantiator<Leaf>, leafBuilder118: SendableInstantiator<Leaf>, leafBuilder119: SendableInstantiator<Leaf>, leafBuilder120: SendableInstantiator<Leaf>, leafBuilder121: SendableInstantiator<Leaf>, leafBuilder122: SendableInstantiator<Leaf>, leafBuilder123: SendableInstantiator<Leaf>, leafBuilder124: SendableInstantiator<Leaf>, leafBuilder125: SendableInstantiator<Leaf>, leafBuilder126: SendableInstantiator<Leaf>, leafBuilder127: SendableInstantiator<Leaf>, leafBuilder128: SendableInstantiator<Leaf>, leafBuilder129: SendableInstantiator<Leaf>, leafBuilder130: SendableInstantiator<Leaf>, leafBuilder131: SendableInstantiator<Leaf>, leafBuilder132: SendableInstantiator<Leaf>, leafBuilder133: SendableInstantiator<Leaf>, leafBuilder134: SendableInstantiator<Leaf>, leafBuilder135: SendableInstantiator<Leaf>, leafBuilder136: SendableInstantiator<Leaf>, leafBuilder137: SendableInstantiator<Leaf>, leafBuilder138: SendableInstantiator<Leaf>, leafBuilder139: SendableInstantiator<Leaf>, leafBuilder140: SendableInstantiator<Leaf>, leafBuilder141: SendableInstantiator<Leaf>, leafBuilder142: SendableInstantiator<Leaf>, leafBuilder143: SendableInstantiator<Leaf>, leafBuilder144: SendableInstantiator<Leaf>, leafBuilder145: SendableInstantiator<Leaf>, leafBuilder146: SendableInstantiator<Leaf>, leafBuilder147: SendableInstantiator<Leaf>, leafBuilder148: SendableInstantiator<Leaf>, leafBuilder149: SendableInstantiator<Leaf>, leafBuilder150: SendableInstantiator<Leaf>, leafBuilder151: SendableInstantiator<Leaf>, leafBuilder152: SendableInstantiator<Leaf>, leafBuilder153: SendableInstantiator<Leaf>, leafBuilder154: SendableInstantiator<Leaf>, leafBuilder155: SendableInstantiator<Leaf>, leafBuilder156: SendableInstantiator<Leaf>, leafBuilder157: SendableInstantiator<Leaf>, leafBuilder158: SendableInstantiator<Leaf>, leafBuilder159: SendableInstantiator<Leaf>, leafBuilder160: SendableInstantiator<Leaf>, leafBuilder161: SendableInstantiator<Leaf>, leafBuilder162: SendableInstantiator<Leaf>, leafBuilder163: SendableInstantiator<Leaf>, leafBuilder164: SendableInstantiator<Leaf>, leafBuilder165: SendableInstantiator<Leaf>, leafBuilder166: SendableInstantiator<Leaf>, leafBuilder167: SendableInstantiator<Leaf>, leafBuilder168: SendableInstantiator<Leaf>, leafBuilder169: SendableInstantiator<Leaf>, leafBuilder170: SendableInstantiator<Leaf>, leafBuilder171: SendableInstantiator<Leaf>, leafBuilder172: SendableInstantiator<Leaf>, leafBuilder173: SendableInstantiator<Leaf>, leafBuilder174: SendableInstantiator<Leaf>, leafBuilder175: SendableInstantiator<Leaf>, leafBuilder176: SendableInstantiator<Leaf>, leafBuilder177: SendableInstantiator<Leaf>, leafBuilder178: SendableInstantiator<Leaf>, leafBuilder179: SendableInstantiator<Leaf>, leafBuilder180: SendableInstantiator<Leaf>, leafBuilder181: SendableInstantiator<Leaf>, leafBuilder182: SendableInstantiator<Leaf>, leafBuilder183: SendableInstantiator<Leaf>, leafBuilder184: SendableInstantiator<Leaf>, leafBuilder185: SendableInstantiator<Leaf>, leafBuilder186: SendableInstantiator<Leaf>, leafBuilder187: SendableInstantiator<Leaf>, leafBuilder188: SendableInstantiator<Leaf>, leafBuilder189: SendableInstantiator<Leaf>, leafBuilder190: SendableInstantiator<Leaf>, leafBuilder191: SendableInstantiator<Leaf>, leafBuilder192: SendableInstantiator<Leaf>, leafBuilder193: SendableInstantiator<Leaf>, leafBuilder194: SendableInstantiator<Leaf>, leafBuilder195: SendableInstantiator<Leaf>, leafBuilder196: SendableInstantiator<Leaf>, leafBuilder197: SendableInstantiator<Leaf>, leafBuilder198: SendableInstantiator<Leaf>, leafBuilder199: SendableInstantiator<Leaf>) {^        self.leafBuilder0 = leafBuilder0^        self.leafBuilder1 = leafBuilder1^        self.leafBuilder2 = leafBuilder2^        self.leafBuilder3 = leafBuilder3^        self.leafBuilder4 = leafBuilder4^        self.leafBuilder5 = leafBuilder5^        self.leafBuilder6 = leafBuilder6^        self.leafBuilder7 = leafBuilder7^        self.leafBuilder8 = leafBuilder8^        self.leafBuilder9 = leafBuilder9^        self.leafBuilder10 = leafBuilder10^        self.leafBuilder11 = leafBuilder11^        self.leafBuilder12 = leafBuilder12^        self.leafBuilder13 = leafBuilder13^        self.leafBuilder14 = leafBuilder14^        self.leafBuilder15 = leafBuilder15^        self.leafBuilder16 = leafBuilder16^        self.leafBuilder17 = leafBuilder17^        self.leafBuilder18 = leafBuilder18^        self.leafBuilder19 = leafBuilder19^        self.leafBuilder20 = leafBuilder20^        self.leafBuilder21 = leafBuilder21^        self.leafBuilder22 = leafBuilder22^        self.leafBuilder23 = leafBuilder23^        self.leafBuilder24 = leafBuilder24^        self.leafBuilder25 = leafBuilder25^        self.leafBuilder26 = leafBuilder26^        self.leafBuilder27 = leafBuilder27^        self.leafBuilder28 = leafBuilder28^        self.leafBuilder29 = leafBuilder29^        self.leafBuilder30 = leafBuilder30^        self.leafBuilder31 = leafBuilder31^        self.leafBuilder32 = leafBuilder32^        self.leafBuilder33 = leafBuilder33^        self.leafBuilder34 = leafBuilder34^        self.leafBuilder35 = leafBuilder35^        self.leafBuilder36 = leafBuilder36^        self.leafBuilder37 = leafBuilder37^        self.leafBuilder38 = leafBuilder38^        self.leafBuilder39 = leafBuilder39^        self.leafBuilder40 = leafBuilder40^        self.leafBuilder41 = leafBuilder41^        self.leafBuilder42 = leafBuilder42^        self.leafBuilder43 = leafBuilder43^        self.leafBuilder44 = leafBuilder44^        self.leafBuilder45 = leafBuilder45^        self.leafBuilder46 = leafBuilder46^        self.leafBuilder47 = leafBuilder47^        self.leafBuilder48 = leafBuilder48^        self.leafBuilder49 = leafBuilder49^        self.leafBuilder50 = leafBuilder50^        self.leafBuilder51 = leafBuilder51^        self.leafBuilder52 = leafBuilder52^        self.leafBuilder53 = leafBuilder53^        self.leafBuilder54 = leafBuilder54^        self.leafBuilder55 = leafBuilder55^        self.leafBuilder56 = leafBuilder56^        self.leafBuilder57 = leafBuilder57^        self.leafBuilder58 = leafBuilder58^        self.leafBuilder59 = leafBuilder59^        self.leafBuilder60 = leafBuilder60^        self.leafBuilder61 = leafBuilder61^        self.leafBuilder62 = leafBuilder62^        self.leafBuilder63 = leafBuilder63^        self.leafBuilder64 = leafBuilder64^        self.leafBuilder65 = leafBuilder65^        self.leafBuilder66 = leafBuilder66^        self.leafBuilder67 = leafBuilder67^        self.leafBuilder68 = leafBuilder68^        self.leafBuilder69 = leafBuilder69^        self.leafBuilder70 = leafBuilder70^        self.leafBuilder71 = leafBuilder71^        self.leafBuilder72 = leafBuilder72^        self.leafBuilder73 = leafBuilder73^        self.leafBuilder74 = leafBuilder74^        self.leafBuilder75 = leafBuilder75^        self.leafBuilder76 = leafBuilder76^        self.leafBuilder77 = leafBuilder77^        self.leafBuilder78 = leafBuilder78^        self.leafBuilder79 = leafBuilder79^        self.leafBuilder80 = leafBuilder80^        self.leafBuilder81 = leafBuilder81^        self.leafBuilder82 = leafBuilder82^        self.leafBuilder83 = leafBuilder83^        self.leafBuilder84 = leafBuilder84^        self.leafBuilder85 = leafBuilder85^        self.leafBuilder86 = leafBuilder86^        self.leafBuilder87 = leafBuilder87^        self.leafBuilder88 = leafBuilder88^        self.leafBuilder89 = leafBuilder89^        self.leafBuilder90 = leafBuilder90^        self.leafBuilder91 = leafBuilder91^        self.leafBuilder92 = leafBuilder92^        self.leafBuilder93 = leafBuilder93^        self.leafBuilder94 = leafBuilder94^        self.leafBuilder95 = leafBuilder95^        self.leafBuilder96 = leafBuilder96^        self.leafBuilder97 = leafBuilder97^        self.leafBuilder98 = leafBuilder98^        self.leafBuilder99 = leafBuilder99^        self.leafBuilder100 = leafBuilder100^        self.leafBuilder101 = leafBuilder101^        self.leafBuilder102 = leafBuilder102^        self.leafBuilder103 = leafBuilder103^        self.leafBuilder104 = leafBuilder104^        self.leafBuilder105 = leafBuilder105^        self.leafBuilder106 = leafBuilder106^        self.leafBuilder107 = leafBuilder107^        self.leafBuilder108 = leafBuilder108^        self.leafBuilder109 = leafBuilder109^        self.leafBuilder110 = leafBuilder110^        self.leafBuilder111 = leafBuilder111^        self.leafBuilder112 = leafBuilder112^        self.leafBuilder113 = leafBuilder113^        self.leafBuilder114 = leafBuilder114^        self.leafBuilder115 = leafBuilder115^        self.leafBuilder116 = leafBuilder116^        self.leafBuilder117 = leafBuilder117^        self.leafBuilder118 = leafBuilder118^        self.leafBuilder119 = leafBuilder119^        self.leafBuilder120 = leafBuilder120^        self.leafBuilder121 = leafBuilder121^        self.leafBuilder122 = leafBuilder122^        self.leafBuilder123 = leafBuilder123^        self.leafBuilder124 = leafBuilder124^        self.leafBuilder125 = leafBuilder125^        self.leafBuilder126 = leafBuilder126^        self.leafBuilder127 = leafBuilder127^        self.leafBuilder128 = leafBuilder128^        self.leafBuilder129 = leafBuilder129^        self.leafBuilder130 = leafBuilder130^        self.leafBuilder131 = leafBuilder131^        self.leafBuilder132 = leafBuilder132^        self.leafBuilder133 = leafBuilder133^        self.leafBuilder134 = leafBuilder134^        self.leafBuilder135 = leafBuilder135^        self.leafBuilder136 = leafBuilder136^        self.leafBuilder137 = leafBuilder137^        self.leafBuilder138 = leafBuilder138^        self.leafBuilder139 = leafBuilder139^        self.leafBuilder140 = leafBuilder140^        self.leafBuilder141 = leafBuilder141^        self.leafBuilder142 = leafBuilder142^        self.leafBuilder143 = leafBuilder143^        self.leafBuilder144 = leafBuilder144^        self.leafBuilder145 = leafBuilder145^        self.leafBuilder146 = leafBuilder146^        self.leafBuilder147 = leafBuilder147^        self.leafBuilder148 = leafBuilder148^        self.leafBuilder149 = leafBuilder149^        self.leafBuilder150 = leafBuilder150^        self.leafBuilder151 = leafBuilder151^        self.leafBuilder152 = leafBuilder152^        self.leafBuilder153 = leafBuilder153^        self.leafBuilder154 = leafBuilder154^        self.leafBuilder155 = leafBuilder155^        self.leafBuilder156 = leafBuilder156^        self.leafBuilder157 = leafBuilder157^        self.leafBuilder158 = leafBuilder158^        self.leafBuilder159 = leafBuilder159^        self.leafBuilder160 = leafBuilder160^        self.leafBuilder161 = leafBuilder161^        self.leafBuilder162 = leafBuilder162^        self.leafBuilder163 = leafBuilder163^        self.leafBuilder164 = leafBuilder164^        self.leafBuilder165 = leafBuilder165^        self.leafBuilder166 = leafBuilder166^        self.leafBuilder167 = leafBuilder167^        self.leafBuilder168 = leafBuilder168^        self.leafBuilder169 = leafBuilder169^        self.leafBuilder170 = leafBuilder170^        self.leafBuilder171 = leafBuilder171^        self.leafBuilder172 = leafBuilder172^        self.leafBuilder173 = leafBuilder173^        self.leafBuilder174 = leafBuilder174^        self.leafBuilder175 = leafBuilder175^        self.leafBuilder176 = leafBuilder176^        self.leafBuilder177 = leafBuilder177^        self.leafBuilder178 = leafBuilder178^        self.leafBuilder179 = leafBuilder179^        self.leafBuilder180 = leafBuilder180^        self.leafBuilder181 = leafBuilder181^        self.leafBuilder182 = leafBuilder182^        self.leafBuilder183 = leafBuilder183^        self.leafBuilder184 = leafBuilder184^        self.leafBuilder185 = leafBuilder185^        self.leafBuilder186 = leafBuilder186^        self.leafBuilder187 = leafBuilder187^        self.leafBuilder188 = leafBuilder188^        self.leafBuilder189 = leafBuilder189^        self.leafBuilder190 = leafBuilder190^        self.leafBuilder191 = leafBuilder191^        self.leafBuilder192 = leafBuilder192^        self.leafBuilder193 = leafBuilder193^        self.leafBuilder194 = leafBuilder194^        self.leafBuilder195 = leafBuilder195^        self.leafBuilder196 = leafBuilder196^        self.leafBuilder197 = leafBuilder197^        self.leafBuilder198 = leafBuilder198^        self.leafBuilder199 = leafBuilder199^    }^^    @Instantiated public let leafBuilder0: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder1: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder2: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder3: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder4: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder5: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder6: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder7: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder8: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder9: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder10: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder11: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder12: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder13: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder14: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder15: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder16: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder17: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder18: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder19: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder20: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder21: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder22: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder23: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder24: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder25: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder26: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder27: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder28: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder29: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder30: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder31: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder32: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder33: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder34: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder35: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder36: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder37: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder38: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder39: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder40: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder41: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder42: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder43: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder44: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder45: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder46: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder47: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder48: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder49: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder50: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder51: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder52: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder53: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder54: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder55: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder56: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder57: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder58: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder59: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder60: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder61: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder62: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder63: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder64: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder65: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder66: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder67: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder68: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder69: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder70: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder71: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder72: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder73: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder74: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder75: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder76: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder77: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder78: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder79: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder80: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder81: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder82: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder83: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder84: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder85: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder86: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder87: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder88: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder89: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder90: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder91: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder92: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder93: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder94: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder95: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder96: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder97: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder98: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder99: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder100: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder101: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder102: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder103: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder104: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder105: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder106: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder107: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder108: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder109: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder110: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder111: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder112: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder113: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder114: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder115: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder116: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder117: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder118: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder119: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder120: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder121: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder122: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder123: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder124: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder125: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder126: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder127: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder128: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder129: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder130: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder131: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder132: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder133: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder134: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder135: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder136: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder137: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder138: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder139: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder140: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder141: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder142: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder143: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder144: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder145: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder146: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder147: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder148: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder149: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder150: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder151: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder152: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder153: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder154: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder155: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder156: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder157: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder158: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder159: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder160: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder161: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder162: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder163: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder164: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder165: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder166: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder167: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder168: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder169: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder170: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder171: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder172: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder173: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder174: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder175: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder176: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder177: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder178: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder179: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder180: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder181: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder182: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder183: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder184: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder185: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder186: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder187: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder188: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder189: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder190: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder191: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder192: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder193: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder194: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder195: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder196: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder197: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder198: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder199: SendableInstantiator<Leaf>^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(leafBuilder0: SendableInstantiator<Leaf>, leafBuilder1: SendableInstantiator<Leaf>, leafBuilder2: SendableInstantiator<Leaf>, leafBuilder3: SendableInstantiator<Leaf>, leafBuilder4: SendableInstantiator<Leaf>, leafBuilder5: SendableInstantiator<Leaf>, leafBuilder6: SendableInstantiator<Leaf>, leafBuilder7: SendableInstantiator<Leaf>, leafBuilder8: SendableInstantiator<Leaf>, leafBuilder9: SendableInstantiator<Leaf>, leafBuilder10: SendableInstantiator<Leaf>, leafBuilder11: SendableInstantiator<Leaf>, leafBuilder12: SendableInstantiator<Leaf>, leafBuilder13: SendableInstantiator<Leaf>, leafBuilder14: SendableInstantiator<Leaf>, leafBuilder15: SendableInstantiator<Leaf>, leafBuilder16: SendableInstantiator<Leaf>, leafBuilder17: SendableInstantiator<Leaf>, leafBuilder18: SendableInstantiator<Leaf>, leafBuilder19: SendableInstantiator<Leaf>, leafBuilder20: SendableInstantiator<Leaf>, leafBuilder21: SendableInstantiator<Leaf>, leafBuilder22: SendableInstantiator<Leaf>, leafBuilder23: SendableInstantiator<Leaf>, leafBuilder24: SendableInstantiator<Leaf>, leafBuilder25: SendableInstantiator<Leaf>, leafBuilder26: SendableInstantiator<Leaf>, leafBuilder27: SendableInstantiator<Leaf>, leafBuilder28: SendableInstantiator<Leaf>, leafBuilder29: SendableInstantiator<Leaf>, leafBuilder30: SendableInstantiator<Leaf>, leafBuilder31: SendableInstantiator<Leaf>, leafBuilder32: SendableInstantiator<Leaf>, leafBuilder33: SendableInstantiator<Leaf>, leafBuilder34: SendableInstantiator<Leaf>, leafBuilder35: SendableInstantiator<Leaf>, leafBuilder36: SendableInstantiator<Leaf>, leafBuilder37: SendableInstantiator<Leaf>, leafBuilder38: SendableInstantiator<Leaf>, leafBuilder39: SendableInstantiator<Leaf>, leafBuilder40: SendableInstantiator<Leaf>, leafBuilder41: SendableInstantiator<Leaf>, leafBuilder42: SendableInstantiator<Leaf>, leafBuilder43: SendableInstantiator<Leaf>, leafBuilder44: SendableInstantiator<Leaf>, leafBuilder45: SendableInstantiator<Leaf>, leafBuilder46: SendableInstantiator<Leaf>, leafBuilder47: SendableInstantiator<Leaf>, leafBuilder48: SendableInstantiator<Leaf>, leafBuilder49: SendableInstantiator<Leaf>, leafBuilder50: SendableInstantiator<Leaf>, leafBuilder51: SendableInstantiator<Leaf>, leafBuilder52: SendableInstantiator<Leaf>, leafBuilder53: SendableInstantiator<Leaf>, leafBuilder54: SendableInstantiator<Leaf>, leafBuilder55: SendableInstantiator<Leaf>, leafBuilder56: SendableInstantiator<Leaf>, leafBuilder57: SendableInstantiator<Leaf>, leafBuilder58: SendableInstantiator<Leaf>, leafBuilder59: SendableInstantiator<Leaf>, leafBuilder60: SendableInstantiator<Leaf>, leafBuilder61: SendableInstantiator<Leaf>, leafBuilder62: SendableInstantiator<Leaf>, leafBuilder63: SendableInstantiator<Leaf>, leafBuilder64: SendableInstantiator<Leaf>, leafBuilder65: SendableInstantiator<Leaf>, leafBuilder66: SendableInstantiator<Leaf>, leafBuilder67: SendableInstantiator<Leaf>, leafBuilder68: SendableInstantiator<Leaf>, leafBuilder69: SendableInstantiator<Leaf>, leafBuilder70: SendableInstantiator<Leaf>, leafBuilder71: SendableInstantiator<Leaf>, leafBuilder72: SendableInstantiator<Leaf>, leafBuilder73: SendableInstantiator<Leaf>, leafBuilder74: SendableInstantiator<Leaf>, leafBuilder75: SendableInstantiator<Leaf>, leafBuilder76: SendableInstantiator<Leaf>, leafBuilder77: SendableInstantiator<Leaf>, leafBuilder78: SendableInstantiator<Leaf>, leafBuilder79: SendableInstantiator<Leaf>, leafBuilder80: SendableInstantiator<Leaf>, leafBuilder81: SendableInstantiator<Leaf>, leafBuilder82: SendableInstantiator<Leaf>, leafBuilder83: SendableInstantiator<Leaf>, leafBuilder84: SendableInstantiator<Leaf>, leafBuilder85: SendableInstantiator<Leaf>, leafBuilder86: SendableInstantiator<Leaf>, leafBuilder87: SendableInstantiator<Leaf>, leafBuilder88: SendableInstantiator<Leaf>, leafBuilder89: SendableInstantiator<Leaf>, leafBuilder90: SendableInstantiator<Leaf>, leafBuilder91: SendableInstantiator<Leaf>, leafBuilder92: SendableInstantiator<Leaf>, leafBuilder93: SendableInstantiator<Leaf>, leafBuilder94: SendableInstantiator<Leaf>, leafBuilder95: SendableInstantiator<Leaf>, leafBuilder96: SendableInstantiator<Leaf>, leafBuilder97: SendableInstantiator<Leaf>, leafBuilder98: SendableInstantiator<Leaf>, leafBuilder99: SendableInstantiator<Leaf>, leafBuilder100: SendableInstantiator<Leaf>, leafBuilder101: SendableInstantiator<Leaf>, leafBuilder102: SendableInstantiator<Leaf>, leafBuilder103: SendableInstantiator<Leaf>, leafBuilder104: SendableInstantiator<Leaf>, leafBuilder105: SendableInstantiator<Leaf>, leafBuilder106: SendableInstantiator<Leaf>, leafBuilder107: SendableInstantiator<Leaf>, leafBuilder108: SendableInstantiator<Leaf>, leafBuilder109: SendableInstantiator<Leaf>, leafBuilder110: SendableInstantiator<Leaf>, leafBuilder111: SendableInstantiator<Leaf>, leafBuilder112: SendableInstantiator<Leaf>, leafBuilder113: SendableInstantiator<Leaf>, leafBuilder114: SendableInstantiator<Leaf>, leafBuilder115: SendableInstantiator<Leaf>, leafBuilder116: SendableInstantiator<Leaf>, leafBuilder117: SendableInstantiator<Leaf>, leafBuilder118: SendableInstantiator<Leaf>, leafBuilder119: SendableInstantiator<Leaf>, leafBuilder120: SendableInstantiator<Leaf>, leafBuilder121: SendableInstantiator<Leaf>, leafBuilder122: SendableInstantiator<Leaf>, leafBuilder123: SendableInstantiator<Leaf>, leafBuilder124: SendableInstantiator<Leaf>, leafBuilder125: SendableInstantiator<Leaf>, leafBuilder126: SendableInstantiator<Leaf>, leafBuilder127: SendableInstantiator<Leaf>, leafBuilder128: SendableInstantiator<Leaf>, leafBuilder129: SendableInstantiator<Leaf>, leafBuilder130: SendableInstantiator<Leaf>, leafBuilder131: SendableInstantiator<Leaf>, leafBuilder132: SendableInstantiator<Leaf>, leafBuilder133: SendableInstantiator<Leaf>, leafBuilder134: SendableInstantiator<Leaf>, leafBuilder135: SendableInstantiator<Leaf>, leafBuilder136: SendableInstantiator<Leaf>, leafBuilder137: SendableInstantiator<Leaf>, leafBuilder138: SendableInstantiator<Leaf>, leafBuilder139: SendableInstantiator<Leaf>, leafBuilder140: SendableInstantiator<Leaf>, leafBuilder141: SendableInstantiator<Leaf>, leafBuilder142: SendableInstantiator<Leaf>, leafBuilder143: SendableInstantiator<Leaf>, leafBuilder144: SendableInstantiator<Leaf>, leafBuilder145: SendableInstantiator<Leaf>, leafBuilder146: SendableInstantiator<Leaf>, leafBuilder147: SendableInstantiator<Leaf>, leafBuilder148: SendableInstantiator<Leaf>, leafBuilder149: SendableInstantiator<Leaf>, leafBuilder150: SendableInstantiator<Leaf>, leafBuilder151: SendableInstantiator<Leaf>, leafBuilder152: SendableInstantiator<Leaf>, leafBuilder153: SendableInstantiator<Leaf>, leafBuilder154: SendableInstantiator<Leaf>, leafBuilder155: SendableInstantiator<Leaf>, leafBuilder156: SendableInstantiator<Leaf>, leafBuilder157: SendableInstantiator<Leaf>, leafBuilder158: SendableInstantiator<Leaf>, leafBuilder159: SendableInstantiator<Leaf>, leafBuilder160: SendableInstantiator<Leaf>, leafBuilder161: SendableInstantiator<Leaf>, leafBuilder162: SendableInstantiator<Leaf>, leafBuilder163: SendableInstantiator<Leaf>, leafBuilder164: SendableInstantiator<Leaf>, leafBuilder165: SendableInstantiator<Leaf>, leafBuilder166: SendableInstantiator<Leaf>, leafBuilder167: SendableInstantiator<Leaf>, leafBuilder168: SendableInstantiator<Leaf>, leafBuilder169: SendableInstantiator<Leaf>, leafBuilder170: SendableInstantiator<Leaf>, leafBuilder171: SendableInstantiator<Leaf>, leafBuilder172: SendableInstantiator<Leaf>, leafBuilder173: SendableInstantiator<Leaf>, leafBuilder174: SendableInstantiator<Leaf>, leafBuilder175: SendableInstantiator<Leaf>, leafBuilder176: SendableInstantiator<Leaf>, leafBuilder177: SendableInstantiator<Leaf>, leafBuilder178: SendableInstantiator<Leaf>, leafBuilder179: SendableInstantiator<Leaf>, leafBuilder180: SendableInstantiator<Leaf>, leafBuilder181: SendableInstantiator<Leaf>, leafBuilder182: SendableInstantiator<Leaf>, leafBuilder183: SendableInstantiator<Leaf>, leafBuilder184: SendableInstantiator<Leaf>, leafBuilder185: SendableInstantiator<Leaf>, leafBuilder186: SendableInstantiator<Leaf>, leafBuilder187: SendableInstantiator<Leaf>, leafBuilder188: SendableInstantiator<Leaf>, leafBuilder189: SendableInstantiator<Leaf>, leafBuilder190: SendableInstantiator<Leaf>, leafBuilder191: SendableInstantiator<Leaf>, leafBuilder192: SendableInstantiator<Leaf>, leafBuilder193: SendableInstantiator<Leaf>, leafBuilder194: SendableInstantiator<Leaf>, leafBuilder195: SendableInstantiator<Leaf>, leafBuilder196: SendableInstantiator<Leaf>, leafBuilder197: SendableInstantiator<Leaf>, leafBuilder198: SendableInstantiator<Leaf>, leafBuilder199: SendableInstantiator<Leaf>, leafBuilder200: SendableInstantiator<Leaf>, leafBuilder201: SendableInstantiator<Leaf>, leafBuilder202: SendableInstantiator<Leaf>, leafBuilder203: SendableInstantiator<Leaf>, leafBuilder204: SendableInstantiator<Leaf>, leafBuilder205: SendableInstantiator<Leaf>, leafBuilder206: SendableInstantiator<Leaf>, leafBuilder207: SendableInstantiator<Leaf>, leafBuilder208: SendableInstantiator<Leaf>, leafBuilder209: SendableInstantiator<Leaf>, leafBuilder210: SendableInstantiator<Leaf>, leafBuilder211: SendableInstantiator<Leaf>, leafBuilder212: SendableInstantiator<Leaf>, leafBuilder213: SendableInstantiator<Leaf>, leafBuilder214: SendableInstantiator<Leaf>, leafBuilder215: SendableInstantiator<Leaf>, leafBuilder216: SendableInstantiator<Leaf>, leafBuilder217: SendableInstantiator<Leaf>, leafBuilder218: SendableInstantiator<Leaf>, leafBuilder219: SendableInstantiator<Leaf>, leafBuilder220: SendableInstantiator<Leaf>, leafBuilder221: SendableInstantiator<Leaf>, leafBuilder222: SendableInstantiator<Leaf>, leafBuilder223: SendableInstantiator<Leaf>, leafBuilder224: SendableInstantiator<Leaf>, leafBuilder225: SendableInstantiator<Leaf>, leafBuilder226: SendableInstantiator<Leaf>, leafBuilder227: SendableInstantiator<Leaf>, leafBuilder228: SendableInstantiator<Leaf>, leafBuilder229: SendableInstantiator<Leaf>, leafBuilder230: SendableInstantiator<Leaf>, leafBuilder231: SendableInstantiator<Leaf>, leafBuilder232: SendableInstantiator<Leaf>, leafBuilder233: SendableInstantiator<Leaf>, leafBuilder234: SendableInstantiator<Leaf>, leafBuilder235: SendableInstantiator<Leaf>, leafBuilder236: SendableInstantiator<Leaf>, leafBuilder237: SendableInstantiator<Leaf>, leafBuilder238: SendableInstantiator<Leaf>, leafBuilder239: SendableInstantiator<Leaf>, leafBuilder240: SendableInstantiator<Leaf>, leafBuilder241: SendableInstantiator<Leaf>, leafBuilder242: SendableInstantiator<Leaf>, leafBuilder243: SendableInstantiator<Leaf>, leafBuilder244: SendableInstantiator<Leaf>, leafBuilder245: SendableInstantiator<Leaf>, leafBuilder246: SendableInstantiator<Leaf>, leafBuilder247: SendableInstantiator<Leaf>, leafBuilder248: SendableInstantiator<Leaf>, leafBuilder249: SendableInstantiator<Leaf>, leafBuilder250: SendableInstantiator<Leaf>, leafBuilder251: SendableInstantiator<Leaf>, leafBuilder252: SendableInstantiator<Leaf>, leafBuilder253: SendableInstantiator<Leaf>, leafBuilder254: SendableInstantiator<Leaf>, leafBuilder255: SendableInstantiator<Leaf>, leafBuilder256: SendableInstantiator<Leaf>, leafBuilder257: SendableInstantiator<Leaf>, leafBuilder258: SendableInstantiator<Leaf>, leafBuilder259: SendableInstantiator<Leaf>, leafBuilder260: SendableInstantiator<Leaf>, leafBuilder261: SendableInstantiator<Leaf>, leafBuilder262: SendableInstantiator<Leaf>, leafBuilder263: SendableInstantiator<Leaf>, leafBuilder264: SendableInstantiator<Leaf>, leafBuilder265: SendableInstantiator<Leaf>, leafBuilder266: SendableInstantiator<Leaf>, leafBuilder267: SendableInstantiator<Leaf>, leafBuilder268: SendableInstantiator<Leaf>, leafBuilder269: SendableInstantiator<Leaf>, leafBuilder270: SendableInstantiator<Leaf>, leafBuilder271: SendableInstantiator<Leaf>, leafBuilder272: SendableInstantiator<Leaf>, leafBuilder273: SendableInstantiator<Leaf>, leafBuilder274: SendableInstantiator<Leaf>, leafBuilder275: SendableInstantiator<Leaf>, leafBuilder276: SendableInstantiator<Leaf>, leafBuilder277: SendableInstantiator<Leaf>, leafBuilder278: SendableInstantiator<Leaf>, leafBuilder279: SendableInstantiator<Leaf>, leafBuilder280: SendableInstantiator<Leaf>, leafBuilder281: SendableInstantiator<Leaf>, leafBuilder282: SendableInstantiator<Leaf>, leafBuilder283: SendableInstantiator<Leaf>, leafBuilder284: SendableInstantiator<Leaf>, leafBuilder285: SendableInstantiator<Leaf>, leafBuilder286: SendableInstantiator<Leaf>, leafBuilder287: SendableInstantiator<Leaf>, leafBuilder288: SendableInstantiator<Leaf>, leafBuilder289: SendableInstantiator<Leaf>, leafBuilder290: SendableInstantiator<Leaf>, leafBuilder291: SendableInstantiator<Leaf>, leafBuilder292: SendableInstantiator<Leaf>, leafBuilder293: SendableInstantiator<Leaf>, leafBuilder294: SendableInstantiator<Leaf>, leafBuilder295: SendableInstantiator<Leaf>, leafBuilder296: SendableInstantiator<Leaf>, leafBuilder297: SendableInstantiator<Leaf>, leafBuilder298: SendableInstantiator<Leaf>, leafBuilder299: SendableInstantiator<Leaf>, leafBuilder300: SendableInstantiator<Leaf>, leafBuilder301: SendableInstantiator<Leaf>, leafBuilder302: SendableInstantiator<Leaf>, leafBuilder303: SendableInstantiator<Leaf>, leafBuilder304: SendableInstantiator<Leaf>, leafBuilder305: SendableInstantiator<Leaf>, leafBuilder306: SendableInstantiator<Leaf>, leafBuilder307: SendableInstantiator<Leaf>, leafBuilder308: SendableInstantiator<Leaf>, leafBuilder309: SendableInstantiator<Leaf>, leafBuilder310: SendableInstantiator<Leaf>, leafBuilder311: SendableInstantiator<Leaf>, leafBuilder312: SendableInstantiator<Leaf>, leafBuilder313: SendableInstantiator<Leaf>, leafBuilder314: SendableInstantiator<Leaf>, leafBuilder315: SendableInstantiator<Leaf>, leafBuilder316: SendableInstantiator<Leaf>, leafBuilder317: SendableInstantiator<Leaf>, leafBuilder318: SendableInstantiator<Leaf>, leafBuilder319: SendableInstantiator<Leaf>, leafBuilder320: SendableInstantiator<Leaf>, leafBuilder321: SendableInstantiator<Leaf>, leafBuilder322: SendableInstantiator<Leaf>, leafBuilder323: SendableInstantiator<Leaf>, leafBuilder324: SendableInstantiator<Leaf>, leafBuilder325: SendableInstantiator<Leaf>, leafBuilder326: SendableInstantiator<Leaf>, leafBuilder327: SendableInstantiator<Leaf>, leafBuilder328: SendableInstantiator<Leaf>, leafBuilder329: SendableInstantiator<Leaf>, leafBuilder330: SendableInstantiator<Leaf>, leafBuilder331: SendableInstantiator<Leaf>, leafBuilder332: SendableInstantiator<Leaf>, leafBuilder333: SendableInstantiator<Leaf>, leafBuilder334: SendableInstantiator<Leaf>, leafBuilder335: SendableInstantiator<Leaf>, leafBuilder336: SendableInstantiator<Leaf>, leafBuilder337: SendableInstantiator<Leaf>, leafBuilder338: SendableInstantiator<Leaf>, leafBuilder339: SendableInstantiator<Leaf>, leafBuilder340: SendableInstantiator<Leaf>, leafBuilder341: SendableInstantiator<Leaf>, leafBuilder342: SendableInstantiator<Leaf>, leafBuilder343: SendableInstantiator<Leaf>, leafBuilder344: SendableInstantiator<Leaf>, leafBuilder345: SendableInstantiator<Leaf>, leafBuilder346: SendableInstantiator<Leaf>, leafBuilder347: SendableInstantiator<Leaf>, leafBuilder348: SendableInstantiator<Leaf>, leafBuilder349: SendableInstantiator<Leaf>, leafBuilder350: SendableInstantiator<Leaf>, leafBuilder351: SendableInstantiator<Leaf>, leafBuilder352: SendableInstantiator<Leaf>, leafBuilder353: SendableInstantiator<Leaf>, leafBuilder354: SendableInstantiator<Leaf>, leafBuilder355: SendableInstantiator<Leaf>, leafBuilder356: SendableInstantiator<Leaf>, leafBuilder357: SendableInstantiator<Leaf>, leafBuilder358: SendableInstantiator<Leaf>, leafBuilder359: SendableInstantiator<Leaf>, leafBuilder360: SendableInstantiator<Leaf>, leafBuilder361: SendableInstantiator<Leaf>, leafBuilder362: SendableInstantiator<Leaf>, leafBuilder363: SendableInstantiator<Leaf>, leafBuilder364: SendableInstantiator<Leaf>, leafBuilder365: SendableInstantiator<Leaf>, leafBuilder366: SendableInstantiator<Leaf>, leafBuilder367: SendableInstantiator<Leaf>, leafBuilder368: SendableInstantiator<Leaf>, leafBuilder369: SendableInstantiator<Leaf>, leafBuilder370: SendableInstantiator<Leaf>, leafBuilder371: SendableInstantiator<Leaf>, leafBuilder372: SendableInstantiator<Leaf>, leafBuilder373: SendableInstantiator<Leaf>, leafBuilder374: SendableInstantiator<Leaf>, leafBuilder375: SendableInstantiator<Leaf>, leafBuilder376: SendableInstantiator<Leaf>, leafBuilder377: SendableInstantiator<Leaf>, leafBuilder378: SendableInstantiator<Leaf>, leafBuilder379: SendableInstantiator<Leaf>, leafBuilder380: SendableInstantiator<Leaf>, leafBuilder381: SendableInstantiator<Leaf>, leafBuilder382: SendableInstantiator<Leaf>, leafBuilder383: SendableInstantiator<Leaf>, leafBuilder384: SendableInstantiator<Leaf>, leafBuilder385: SendableInstantiator<Leaf>, leafBuilder386: SendableInstantiator<Leaf>, leafBuilder387: SendableInstantiator<Leaf>, leafBuilder388: SendableInstantiator<Leaf>, leafBuilder389: SendableInstantiator<Leaf>, leafBuilder390: SendableInstantiator<Leaf>, leafBuilder391: SendableInstantiator<Leaf>, leafBuilder392: SendableInstantiator<Leaf>, leafBuilder393: SendableInstantiator<Leaf>, leafBuilder394: SendableInstantiator<Leaf>, leafBuilder395: SendableInstantiator<Leaf>, leafBuilder396: SendableInstantiator<Leaf>, leafBuilder397: SendableInstantiator<Leaf>, leafBuilder398: SendableInstantiator<Leaf>, leafBuilder399: SendableInstantiator<Leaf>) {^        self.leafBuilder0 = leafBuilder0^        self.leafBuilder1 = leafBuilder1^        self.leafBuilder2 = leafBuilder2^        self.leafBuilder3 = leafBuilder3^        self.leafBuilder4 = leafBuilder4^        self.leafBuilder5 = leafBuilder5^        self.leafBuilder6 = leafBuilder6^        self.leafBuilder7 = leafBuilder7^        self.leafBuilder8 = leafBuilder8^        self.leafBuilder9 = leafBuilder9^        self.leafBuilder10 = leafBuilder10^        self.leafBuilder11 = leafBuilder11^        self.leafBuilder12 = leafBuilder12^        self.leafBuilder13 = leafBuilder13^        self.leafBuilder14 = leafBuilder14^        self.leafBuilder15 = leafBuilder15^        self.leafBuilder16 = leafBuilder16^        self.leafBuilder17 = leafBuilder17^        self.leafBuilder18 = leafBuilder18^        self.leafBuilder19 = leafBuilder19^        self.leafBuilder20 = leafBuilder20^        self.leafBuilder21 = leafBuilder21^        self.leafBuilder22 = leafBuilder22^        self.leafBuilder23 = leafBuilder23^        self.leafBuilder24 = leafBuilder24^        self.leafBuilder25 = leafBuilder25^        self.leafBuilder26 = leafBuilder26^        self.leafBuilder27 = leafBuilder27^        self.leafBuilder28 = leafBuilder28^        self.leafBuilder29 = leafBuilder29^        self.leafBuilder30 = leafBuilder30^        self.leafBuilder31 = leafBuilder31^        self.leafBuilder32 = leafBuilder32^        self.leafBuilder33 = leafBuilder33^        self.leafBuilder34 = leafBuilder34^        self.leafBuilder35 = leafBuilder35^        self.leafBuilder36 = leafBuilder36^        self.leafBuilder37 = leafBuilder37^        self.leafBuilder38 = leafBuilder38^        self.leafBuilder39 = leafBuilder39^        self.leafBuilder40 = leafBuilder40^        self.leafBuilder41 = leafBuilder41^        self.leafBuilder42 = leafBuilder42^        self.leafBuilder43 = leafBuilder43^        self.leafBuilder44 = leafBuilder44^        self.leafBuilder45 = leafBuilder45^        self.leafBuilder46 = leafBuilder46^        self.leafBuilder47 = leafBuilder47^        self.leafBuilder48 = leafBuilder48^        self.leafBuilder49 = leafBuilder49^        self.leafBuilder50 = leafBuilder50^        self.leafBuilder51 = leafBuilder51^        self.leafBuilder52 = leafBuilder52^        self.leafBuilder53 = leafBuilder53^        self.leafBuilder54 = leafBuilder54^        self.leafBuilder55 = leafBuilder55^        self.leafBuilder56 = leafBuilder56^        self.leafBuilder57 = leafBuilder57^        self.leafBuilder58 = leafBuilder58^        self.leafBuilder59 = leafBuilder59^        self.leafBuilder60 = leafBuilder60^        self.leafBuilder61 = leafBuilder61^        self.leafBuilder62 = leafBuilder62^        self.leafBuilder63 = leafBuilder63^        self.leafBuilder64 = leafBuilder64^        self.leafBuilder65 = leafBuilder65^        self.leafBuilder66 = leafBuilder66^        self.leafBuilder67 = leafBuilder67^        self.leafBuilder68 = leafBuilder68^        self.leafBuilder69 = leafBuilder69^        self.leafBuilder70 = leafBuilder70^        self.leafBuilder71 = leafBuilder71^        self.leafBuilder72 = leafBuilder72^        self.leafBuilder73 = leafBuilder73^        self.leafBuilder74 = leafBuilder74^        self.leafBuilder75 = leafBuilder75^        self.leafBuilder76 = leafBuilder76^        self.leafBuilder77 = leafBuilder77^        self.leafBuilder78 = leafBuilder78^        self.leafBuilder79 = leafBuilder79^        self.leafBuilder80 = leafBuilder80^        self.leafBuilder81 = leafBuilder81^        self.leafBuilder82 = leafBuilder82^        self.leafBuilder83 = leafBuilder83^        self.leafBuilder84 = leafBuilder84^        self.leafBuilder85 = leafBuilder85^        self.leafBuilder86 = leafBuilder86^        self.leafBuilder87 = leafBuilder87^        self.leafBuilder88 = leafBuilder88^        self.leafBuilder89 = leafBuilder89^        self.leafBuilder90 = leafBuilder90^        self.leafBuilder91 = leafBuilder91^        self.leafBuilder92 = leafBuilder92^        self.leafBuilder93 = leafBuilder93^        self.leafBuilder94 = leafBuilder94^        self.leafBuilder95 = leafBuilder95^        self.leafBuilder96 = leafBuilder96^        self.leafBuilder97 = leafBuilder97^        self.leafBuilder98 = leafBuilder98^        self.leafBuilder99 = leafBuilder99^        self.leafBuilder100 = leafBuilder100^        self.leafBuilder101 = leafBuilder101^        self.leafBuilder102 = leafBuilder102^        self.leafBuilder103 = leafBuilder103^        self.leafBuilder104 = leafBuilder104^        self.leafBuilder105 = leafBuilder105^        self.leafBuilder106 = leafBuilder106^        self.leafBuilder107 = leafBuilder107^        self.leafBuilder108 = leafBuilder108^        self.leafBuilder109 = leafBuilder109^        self.leafBuilder110 = leafBuilder110^        self.leafBuilder111 = leafBuilder111^        self.leafBuilder112 = leafBuilder112^        self.leafBuilder113 = leafBuilder113^        self.leafBuilder114 = leafBuilder114^        self.leafBuilder115 = leafBuilder115^        self.leafBuilder116 = leafBuilder116^        self.leafBuilder117 = leafBuilder117^        self.leafBuilder118 = leafBuilder118^        self.leafBuilder119 = leafBuilder119^        self.leafBuilder120 = leafBuilder120^        self.leafBuilder121 = leafBuilder121^        self.leafBuilder122 = leafBuilder122^        self.leafBuilder123 = leafBuilder123^        self.leafBuilder124 = leafBuilder124^        self.leafBuilder125 = leafBuilder125^        self.leafBuilder126 = leafBuilder126^        self.leafBuilder127 = leafBuilder127^        self.leafBuilder128 = leafBuilder128^        self.leafBuilder129 = leafBuilder129^        self.leafBuilder130 = leafBuilder130^        self.leafBuilder131 = leafBuilder131^        self.leafBuilder132 = leafBuilder132^        self.leafBuilder133 = leafBuilder133^        self.leafBuilder134 = leafBuilder134^        self.leafBuilder135 = leafBuilder135^        self.leafBuilder136 = leafBuilder136^        self.leafBuilder137 = leafBuilder137^        self.leafBuilder138 = leafBuilder138^        self.leafBuilder139 = leafBuilder139^        self.leafBuilder140 = leafBuilder140^        self.leafBuilder141 = leafBuilder141^        self.leafBuilder142 = leafBuilder142^        self.leafBuilder143 = leafBuilder143^        self.leafBuilder144 = leafBuilder144^        self.leafBuilder145 = leafBuilder145^        self.leafBuilder146 = leafBuilder146^        self.leafBuilder147 = leafBuilder147^        self.leafBuilder148 = leafBuilder148^        self.leafBuilder149 = leafBuilder149^        self.leafBuilder150 = leafBuilder150^        self.leafBuilder151 = leafBuilder151^        self.leafBuilder152 = leafBuilder152^        self.leafBuilder153 = leafBuilder153^        self.leafBuilder154 = leafBuilder154^        self.leafBuilder155 = leafBuilder155^        self.leafBuilder156 = leafBuilder156^        self.leafBuilder157 = leafBuilder157^        self.leafBuilder158 = leafBuilder158^        self.leafBuilder159 = leafBuilder159^        self.leafBuilder160 = leafBuilder160^        self.leafBuilder161 = leafBuilder161^        self.leafBuilder162 = leafBuilder162^        self.leafBuilder163 = leafBuilder163^        self.leafBuilder164 = leafBuilder164^        self.leafBuilder165 = leafBuilder165^        self.leafBuilder166 = leafBuilder166^        self.leafBuilder167 = leafBuilder167^        self.leafBuilder168 = leafBuilder168^        self.leafBuilder169 = leafBuilder169^        self.leafBuilder170 = leafBuilder170^        self.leafBuilder171 = leafBuilder171^        self.leafBuilder172 = leafBuilder172^        self.leafBuilder173 = leafBuilder173^        self.leafBuilder174 = leafBuilder174^        self.leafBuilder175 = leafBuilder175^        self.leafBuilder176 = leafBuilder176^        self.leafBuilder177 = leafBuilder177^        self.leafBuilder178 = leafBuilder178^        self.leafBuilder179 = leafBuilder179^        self.leafBuilder180 = leafBuilder180^        self.leafBuilder181 = leafBuilder181^        self.leafBuilder182 = leafBuilder182^        self.leafBuilder183 = leafBuilder183^        self.leafBuilder184 = leafBuilder184^        self.leafBuilder185 = leafBuilder185^        self.leafBuilder186 = leafBuilder186^        self.leafBuilder187 = leafBuilder187^        self.leafBuilder188 = leafBuilder188^        self.leafBuilder189 = leafBuilder189^        self.leafBuilder190 = leafBuilder190^        self.leafBuilder191 = leafBuilder191^        self.leafBuilder192 = leafBuilder192^        self.leafBuilder193 = leafBuilder193^        self.leafBuilder194 = leafBuilder194^        self.leafBuilder195 = leafBuilder195^        self.leafBuilder196 = leafBuilder196^        self.leafBuilder197 = leafBuilder197^        self.leafBuilder198 = leafBuilder198^        self.leafBuilder199 = leafBuilder199^        self.leafBuilder200 = leafBuilder200^        self.leafBuilder201 = leafBuilder201^        self.leafBuilder202 = leafBuilder202^        self.leafBuilder203 = leafBuilder203^        self.leafBuilder204 = leafBuilder204^        self.leafBuilder205 = leafBuilder205^        self.leafBuilder206 = leafBuilder206^        self.leafBuilder207 = leafBuilder207^        self.leafBuilder208 = leafBuilder208^        self.leafBuilder209 = leafBuilder209^        self.leafBuilder210 = leafBuilder210^        self.leafBuilder211 = leafBuilder211^        self.leafBuilder212 = leafBuilder212^        self.leafBuilder213 = leafBuilder213^        self.leafBuilder214 = leafBuilder214^        self.leafBuilder215 = leafBuilder215^        self.leafBuilder216 = leafBuilder216^        self.leafBuilder217 = leafBuilder217^        self.leafBuilder218 = leafBuilder218^        self.leafBuilder219 = leafBuilder219^        self.leafBuilder220 = leafBuilder220^        self.leafBuilder221 = leafBuilder221^        self.leafBuilder222 = leafBuilder222^        self.leafBuilder223 = leafBuilder223^        self.leafBuilder224 = leafBuilder224^        self.leafBuilder225 = leafBuilder225^        self.leafBuilder226 = leafBuilder226^        self.leafBuilder227 = leafBuilder227^        self.leafBuilder228 = leafBuilder228^        self.leafBuilder229 = leafBuilder229^        self.leafBuilder230 = leafBuilder230^        self.leafBuilder231 = leafBuilder231^        self.leafBuilder232 = leafBuilder232^        self.leafBuilder233 = leafBuilder233^        self.leafBuilder234 = leafBuilder234^        self.leafBuilder235 = leafBuilder235^        self.leafBuilder236 = leafBuilder236^        self.leafBuilder237 = leafBuilder237^        self.leafBuilder238 = leafBuilder238^        self.leafBuilder239 = leafBuilder239^        self.leafBuilder240 = leafBuilder240^        self.leafBuilder241 = leafBuilder241^        self.leafBuilder242 = leafBuilder242^        self.leafBuilder243 = leafBuilder243^        self.leafBuilder244 = leafBuilder244^        self.leafBuilder245 = leafBuilder245^        self.leafBuilder246 = leafBuilder246^        self.leafBuilder247 = leafBuilder247^        self.leafBuilder248 = leafBuilder248^        self.leafBuilder249 = leafBuilder249^        self.leafBuilder250 = leafBuilder250^        self.leafBuilder251 = leafBuilder251^        self.leafBuilder252 = leafBuilder252^        self.leafBuilder253 = leafBuilder253^        self.leafBuilder254 = leafBuilder254^        self.leafBuilder255 = leafBuilder255^        self.leafBuilder256 = leafBuilder256^        self.leafBuilder257 = leafBuilder257^        self.leafBuilder258 = leafBuilder258^        self.leafBuilder259 = leafBuilder259^        self.leafBuilder260 = leafBuilder260^        self.leafBuilder261 = leafBuilder261^        self.leafBuilder262 = leafBuilder262^        self.leafBuilder263 = leafBuilder263^        self.leafBuilder264 = leafBuilder264^        self.leafBuilder265 = leafBuilder265^        self.leafBuilder266 = leafBuilder266^        self.leafBuilder267 = leafBuilder267^        self.leafBuilder268 = leafBuilder268^        self.leafBuilder269 = leafBuilder269^        self.leafBuilder270 = leafBuilder270^        self.leafBuilder271 = leafBuilder271^        self.leafBuilder272 = leafBuilder272^        self.leafBuilder273 = leafBuilder273^        self.leafBuilder274 = leafBuilder274^        self.leafBuilder275 = leafBuilder275^        self.leafBuilder276 = leafBuilder276^        self.leafBuilder277 = leafBuilder277^        self.leafBuilder278 = leafBuilder278^        self.leafBuilder279 = leafBuilder279^        self.leafBuilder280 = leafBuilder280^        self.leafBuilder281 = leafBuilder281^        self.leafBuilder282 = leafBuilder282^        self.leafBuilder283 = leafBuilder283^        self.leafBuilder284 = leafBuilder284^        self.leafBuilder285 = leafBuilder285^        self.leafBuilder286 = leafBuilder286^        self.leafBuilder287 = leafBuilder287^        self.leafBuilder288 = leafBuilder288^        self.leafBuilder289 = leafBuilder289^        self.leafBuilder290 = leafBuilder290^        self.leafBuilder291 = leafBuilder291^        self.leafBuilder292 = leafBuilder292^        self.leafBuilder293 = leafBuilder293^        self.leafBuilder294 = leafBuilder294^        self.leafBuilder295 = leafBuilder295^        self.leafBuilder296 = leafBuilder296^        self.leafBuilder297 = leafBuilder297^        self.leafBuilder298 = leafBuilder298^        self.leafBuilder299 = leafBuilder299^        self.leafBuilder300 = leafBuilder300^        self.leafBuilder301 = leafBuilder301^        self.leafBuilder302 = leafBuilder302^        self.leafBuilder303 = leafBuilder303^        self.leafBuilder304 = leafBuilder304^        self.leafBuilder305 = leafBuilder305^        self.leafBuilder306 = leafBuilder306^        self.leafBuilder307 = leafBuilder307^        self.leafBuilder308 = leafBuilder308^        self.leafBuilder309 = leafBuilder309^        self.leafBuilder310 = leafBuilder310^        self.leafBuilder311 = leafBuilder311^        self.leafBuilder312 = leafBuilder312^        self.leafBuilder313 = leafBuilder313^        self.leafBuilder314 = leafBuilder314^        self.leafBuilder315 = leafBuilder315^        self.leafBuilder316 = leafBuilder316^        self.leafBuilder317 = leafBuilder317^        self.leafBuilder318 = leafBuilder318^        self.leafBuilder319 = leafBuilder319^        self.leafBuilder320 = leafBuilder320^        self.leafBuilder321 = leafBuilder321^        self.leafBuilder322 = leafBuilder322^        self.leafBuilder323 = leafBuilder323^        self.leafBuilder324 = leafBuilder324^        self.leafBuilder325 = leafBuilder325^        self.leafBuilder326 = leafBuilder326^        self.leafBuilder327 = leafBuilder327^        self.leafBuilder328 = leafBuilder328^        self.leafBuilder329 = leafBuilder329^        self.leafBuilder330 = leafBuilder330^        self.leafBuilder331 = leafBuilder331^        self.leafBuilder332 = leafBuilder332^        self.leafBuilder333 = leafBuilder333^        self.leafBuilder334 = leafBuilder334^        self.leafBuilder335 = leafBuilder335^        self.leafBuilder336 = leafBuilder336^        self.leafBuilder337 = leafBuilder337^        self.leafBuilder338 = leafBuilder338^        self.leafBuilder339 = leafBuilder339^        self.leafBuilder340 = leafBuilder340^        self.leafBuilder341 = leafBuilder341^        self.leafBuilder342 = leafBuilder342^        self.leafBuilder343 = leafBuilder343^        self.leafBuilder344 = leafBuilder344^        self.leafBuilder345 = leafBuilder345^        self.leafBuilder346 = leafBuilder346^        self.leafBuilder347 = leafBuilder347^        self.leafBuilder348 = leafBuilder348^        self.leafBuilder349 = leafBuilder349^        self.leafBuilder350 = leafBuilder350^        self.leafBuilder351 = leafBuilder351^        self.leafBuilder352 = leafBuilder352^        self.leafBuilder353 = leafBuilder353^        self.leafBuilder354 = leafBuilder354^        self.leafBuilder355 = leafBuilder355^        self.leafBuilder356 = leafBuilder356^        self.leafBuilder357 = leafBuilder357^        self.leafBuilder358 = leafBuilder358^        self.leafBuilder359 = leafBuilder359^        self.leafBuilder360 = leafBuilder360^        self.leafBuilder361 = leafBuilder361^        self.leafBuilder362 = leafBuilder362^        self.leafBuilder363 = leafBuilder363^        self.leafBuilder364 = leafBuilder364^        self.leafBuilder365 = leafBuilder365^        self.leafBuilder366 = leafBuilder366^        self.leafBuilder367 = leafBuilder367^        self.leafBuilder368 = leafBuilder368^        self.leafBuilder369 = leafBuilder369^        self.leafBuilder370 = leafBuilder370^        self.leafBuilder371 = leafBuilder371^        self.leafBuilder372 = leafBuilder372^        self.leafBuilder373 = leafBuilder373^        self.leafBuilder374 = leafBuilder374^        self.leafBuilder375 = leafBuilder375^        self.leafBuilder376 = leafBuilder376^        self.leafBuilder377 = leafBuilder377^        self.leafBuilder378 = leafBuilder378^        self.leafBuilder379 = leafBuilder379^        self.leafBuilder380 = leafBuilder380^        self.leafBuilder381 = leafBuilder381^        self.leafBuilder382 = leafBuilder382^        self.leafBuilder383 = leafBuilder383^        self.leafBuilder384 = leafBuilder384^        self.leafBuilder385 = leafBuilder385^        self.leafBuilder386 = leafBuilder386^        self.leafBuilder387 = leafBuilder387^        self.leafBuilder388 = leafBuilder388^        self.leafBuilder389 = leafBuilder389^        self.leafBuilder390 = leafBuilder390^        self.leafBuilder391 = leafBuilder391^        self.leafBuilder392 = leafBuilder392^        self.leafBuilder393 = leafBuilder393^        self.leafBuilder394 = leafBuilder394^        self.leafBuilder395 = leafBuilder395^        self.leafBuilder396 = leafBuilder396^        self.leafBuilder397 = leafBuilder397^        self.leafBuilder398 = leafBuilder398^        self.leafBuilder399 = leafBuilder399^    }^^    @Instantiated public let leafBuilder0: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder1: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder2: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder3: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder4: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder5: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder6: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder7: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder8: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder9: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder10: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder11: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder12: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder13: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder14: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder15: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder16: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder17: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder18: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder19: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder20: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder21: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder22: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder23: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder24: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder25: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder26: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder27: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder28: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder29: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder30: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder31: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder32: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder33: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder34: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder35: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder36: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder37: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder38: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder39: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder40: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder41: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder42: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder43: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder44: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder45: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder46: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder47: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder48: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder49: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder50: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder51: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder52: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder53: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder54: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder55: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder56: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder57: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder58: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder59: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder60: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder61: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder62: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder63: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder64: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder65: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder66: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder67: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder68: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder69: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder70: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder71: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder72: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder73: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder74: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder75: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder76: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder77: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder78: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder79: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder80: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder81: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder82: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder83: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder84: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder85: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder86: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder87: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder88: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder89: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder90: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder91: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder92: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder93: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder94: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder95: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder96: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder97: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder98: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder99: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder100: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder101: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder102: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder103: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder104: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder105: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder106: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder107: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder108: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder109: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder110: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder111: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder112: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder113: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder114: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder115: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder116: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder117: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder118: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder119: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder120: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder121: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder122: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder123: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder124: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder125: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder126: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder127: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder128: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder129: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder130: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder131: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder132: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder133: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder134: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder135: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder136: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder137: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder138: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder139: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder140: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder141: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder142: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder143: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder144: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder145: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder146: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder147: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder148: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder149: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder150: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder151: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder152: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder153: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder154: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder155: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder156: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder157: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder158: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder159: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder160: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder161: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder162: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder163: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder164: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder165: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder166: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder167: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder168: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder169: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder170: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder171: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder172: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder173: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder174: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder175: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder176: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder177: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder178: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder179: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder180: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder181: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder182: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder183: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder184: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder185: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder186: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder187: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder188: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder189: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder190: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder191: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder192: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder193: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder194: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder195: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder196: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder197: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder198: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder199: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder200: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder201: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder202: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder203: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder204: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder205: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder206: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder207: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder208: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder209: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder210: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder211: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder212: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder213: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder214: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder215: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder216: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder217: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder218: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder219: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder220: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder221: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder222: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder223: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder224: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder225: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder226: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder227: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder228: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder229: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder230: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder231: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder232: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder233: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder234: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder235: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder236: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder237: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder238: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder239: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder240: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder241: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder242: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder243: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder244: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder245: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder246: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder247: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder248: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder249: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder250: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder251: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder252: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder253: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder254: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder255: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder256: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder257: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder258: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder259: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder260: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder261: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder262: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder263: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder264: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder265: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder266: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder267: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder268: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder269: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder270: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder271: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder272: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder273: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder274: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder275: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder276: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder277: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder278: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder279: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder280: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder281: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder282: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder283: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder284: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder285: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder286: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder287: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder288: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder289: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder290: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder291: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder292: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder293: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder294: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder295: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder296: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder297: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder298: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder299: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder300: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder301: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder302: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder303: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder304: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder305: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder306: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder307: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder308: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder309: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder310: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder311: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder312: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder313: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder314: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder315: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder316: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder317: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder318: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder319: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder320: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder321: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder322: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder323: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder324: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder325: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder326: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder327: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder328: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder329: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder330: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder331: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder332: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder333: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder334: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder335: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder336: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder337: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder338: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder339: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder340: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder341: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder342: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder343: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder344: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder345: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder346: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder347: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder348: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder349: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder350: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder351: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder352: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder353: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder354: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder355: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder356: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder357: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder358: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder359: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder360: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder361: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder362: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder363: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder364: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder365: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder366: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder367: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder368: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder369: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder370: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder371: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder372: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder373: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder374: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder375: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder376: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder377: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder378: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder379: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder380: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder381: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder382: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder383: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder384: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder385: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder386: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder387: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder388: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder389: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder390: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder391: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder392: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder393: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder394: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder395: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder396: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder397: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder398: SendableInstantiator<Leaf>^    @Instantiated public let leafBuilder399: SendableInstantiator<Leaf>^}
	R~@Instantiable(generateMock: true)^public struct Feature: Instantiable {^    public init(token: Token, link0: Link0) {^        self.token = token^        self.link0 = link0^    }^^    @Received public let token: Token^    @Instantiated public let link0: Link0^}
	R~@Instantiable^public struct Link1: Instantiable {^    public init(token: Token) {^        self.token = token^    }^^    @Received public let token: Token^}
	R~@Instantiable(generateMock: true)^public struct Root0: Instantiable {^    public init(token: Token, screen: Screen) {^        self.token = token^        self.screen = screen^    }^^    @Instantiated public let token: Token^    @Instantiated public let screen: Screen^}
	R~@Instantiable(generateMock: true)^public struct Root1: Instantiable {^    public init(token: Token, screen: Screen) {^        self.token = token^        self.screen = screen^    }^^    @Instantiated public let token: Token^    @Instantiated public let screen: Screen^}
	R~@Instantiable(generateMock: true)^public struct Root2: Instantiable {^    public init(token: Token, screen: Screen) {^        self.token = token^        self.screen = screen^    }^^    @Instantiated public let token: Token^    @Instantiated public let screen: Screen^}
	R~@Instantiable(generateMock: true)^public struct Root3: Instantiable {^    public init(token: Token, screen: Screen) {^        self.token = token^        self.screen = screen^    }^^    @Instantiated public let token: Token^    @Instantiated public let screen: Screen^}
	R~@Instantiable^public struct Link3: Instantiable {^    public init(token: Token) {^        self.token = token^    }^^    @Received public let token: Token^}
	R~@Instantiable(generateMock: true)^public struct Feature: Instantiable {^    public init(token: Token, panel: Panel) {^        self.token = token^        self.panel = panel^    }^^    @Received public let token: Token^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct Panel: Instantiable {^    public init(token: Token, leaf: Leaf) {^        self.token = token^        self.leaf = leaf^    }^^    @Received public let token: Token^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable(generateMock: true)^public struct AlphaRoot: Instantiable {^    public init(screen: Screen) {^        self.screen = screen^    }^^    @Instantiated public let screen: Screen^}
	R~@Instantiable(generateMock: true)^public struct BetaRoot: Instantiable {^    public init(screen: Screen) {^        self.screen = screen^    }^^    @Instantiated public let screen: Screen^}
	R~@Instantiable(generateMock: true)^public struct Feature: Instantiable, Sendable {^    public init(token: Token, leaf: Leaf) {^        self.token = token^        self.leaf = leaf^    }^^    @Received public let token: Token^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable^public struct Screen: Instantiable {^    public init(featureBuilder: SendableInstantiator<Feature>) {^        self.featureBuilder = featureBuilder^    }^^    @Instantiated public let featureBuilder: SendableInstantiator<Feature>^}
	R~@Instantiable(generateMock: true)^public struct Feature: Instantiable {^    nonisolated public init(token: Token, leaf: Leaf) {^        self.token = token^        self.leaf = leaf^    }^^    @Received public let token: Token^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable(generateMock: true)^public struct Feature: Instantiable {^    public init() {}^}
	R~@Instantiable(generateMock: .public)^public struct Feature: Instantiable {^    public init(token: Token, leaf: Leaf) {^        self.token = token^        self.leaf = leaf^    }^^    @Received public let token: Token^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable^public struct Feature: Instantiable {^    public init(token: Token, panel: AnyPanel) {^        self.token = token^        self.panel = panel^    }^^    @Received public let token: Token^    @Instantiated(fulfilledByType: "Panel", erasedToConcreteExistential: true) public let panel: AnyPanel^}
	R~@Instantiable^public struct Panel: Instantiable, PanelProtocol {^    public init(token: Token, leaf: Leaf) {^        self.token = token^        self.leaf = leaf^    }^^    @Received public let token: Token^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable(generateMock: true)^public struct Feature: Instantiable {^    public init(name: String, token: Token, leaf: Leaf) {^        self.name = name^        self.token = token^        self.leaf = leaf^    }^^    @Forwarded public let name: String^    @Received public let token: Token^    @Instantiated public let leaf: Leaf^}
	S~@Instantiable^public final class Mark: Instantiable {^    public init() {^        id = 0^    }^^    private init(id: Int) {^        self.id = id^    }^^    static func tagged(_ id: Int) -> Mark {^        Mark(id: id)^    }^^    let id: Int^}
	S~@Instantiable^public final class Network: Instantiable {^    public init() {^        id = 0^    }^^    private init(id: Int) {^        self.id = id^    }^^    static func tagged(_ id: Int) -> Network {^        Network(id: id)^    }^^    let id: Int^}
	C~generateMock: true~RootScreen~Instantiable~public~257,258
	C~generateMock: true~ScreenA~Instantiable~public~231
	C~generateMock: true~ScreenB~Instantiable~public~259
	C~~ViewModel~Instantiable~public~260,196
	R~@Instantiable(generateMock: true)^public struct Feature: Instantiable {^    public init(token: Token, mark: Mark) {^        self.token = token^        self.mark = mark^    }^^    @Received public let token: Token^    @Instantiated public let mark: Mark^}
	R~@Instantiable^public struct Token: Instantiable {^    public init() {}^}
	C~~Middle10~Instantiable~public~22,261
	C~~Middle11~Instantiable~public~22,262
	C~~Middle12~Instantiable~public~22,263
	C~~Middle13~Instantiable~public~22,264
	C~~Middle14~Instantiable~public~22,265
	C~~Middle15~Instantiable~public~22,30
	C~~Middle7~Instantiable~public~22,266
	C~~Middle8~Instantiable~public~22,267
	C~~Middle9~Instantiable~public~22,268
	C~generateMock: true~Detail~Instantiable, Sendable~public~
	C~generateMock: true~Screen~Instantiable~public~18,269
	S~@MainActor^@Instantiable(generateMock: true)^public final class Detail: Instantiable {^    nonisolated public init() {}^}
	C~generateMock: true~Screen~Instantiable~public~18
	C~mockAttributes: "@MainActor", generateMock: true~Screen~Instantiable~public~18
	C~generateMock: true~Detail~MainActorScreen, Instantiable~public~
	R~@MainActor^public protocol MainActorScreen {}
	C~generateMock: true~Screen~MainActorScreen, Instantiable~public~18
	S~@Instantiable(generateMock: true)^public final class Detail: MainActorBase, Instantiable {^    public override init() {^        super.init()^    }^}
	S~@Instantiable(generateMock: true)^public final class Screen: MainActorBase, Instantiable {^    public init(detail: Detail) {^        self.detail = detail^        super.init()^    }^^    @Instantiated public let detail: Detail^}
	R~@Instantiable^public struct T0: Instantiable {^    public init(tap0: @escaping Handler, tap1: @escaping Handler, tap2: @escaping Handler, tap3: @escaping Handler, tap4: @escaping Handler, tap5: @escaping Handler, tap6: @escaping Handler, tap7: @escaping Handler, tap8: @escaping Handler, tap9: @escaping Handler, tap10: @escaping Handler, tap11: @escaping Handler, tap12: @escaping Handler, tap13: @escaping Handler, tap14: @escaping Handler, tap15: @escaping Handler, tap16: @escaping Handler, tap17: @escaping Handler, tap18: @escaping Handler, tap19: @escaping Handler, tap20: @escaping Handler, tap21: @escaping Handler, tap22: @escaping Handler, tap23: @escaping Handler, tap24: @escaping Handler, tap25: @escaping Handler, tap26: @escaping Handler, tap27: @escaping Handler, tap28: @escaping Handler, tap29: @escaping Handler, tap30: @escaping Handler, tap31: @escaping Handler, tap32: @escaping Handler, tap33: @escaping Handler, tap34: @escaping Handler, tap35: @escaping Handler, tap36: @escaping Handler, tap37: @escaping Handler, tap38: @escaping Handler, tap39: @escaping Handler, tap40: @escaping Handler, tap41: @escaping Handler, tap42: @escaping Handler, tap43: @escaping Handler, tap44: @escaping Handler, tap45: @escaping Handler, tap46: @escaping Handler, tap47: @escaping Handler, tap48: @escaping Handler, tap49: @escaping Handler, tap50: @escaping Handler, tap51: @escaping Handler, tap52: @escaping Handler, tap53: @escaping Handler, tap54: @escaping Handler, tap55: @escaping Handler, tap56: @escaping Handler, tap57: @escaping Handler, tap58: @escaping Handler, tap59: @escaping Handler, tap60: @escaping Handler, tap61: @escaping Handler, tap62: @escaping Handler, tap63: @escaping Handler, t1: Instantiator<T1>, engine: Engine) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.tap2 = tap2^        self.tap3 = tap3^        self.tap4 = tap4^        self.tap5 = tap5^        self.tap6 = tap6^        self.tap7 = tap7^        self.tap8 = tap8^        self.tap9 = tap9^        self.tap10 = tap10^        self.tap11 = tap11^        self.tap12 = tap12^        self.tap13 = tap13^        self.tap14 = tap14^        self.tap15 = tap15^        self.tap16 = tap16^        self.tap17 = tap17^        self.tap18 = tap18^        self.tap19 = tap19^        self.tap20 = tap20^        self.tap21 = tap21^        self.tap22 = tap22^        self.tap23 = tap23^        self.tap24 = tap24^        self.tap25 = tap25^        self.tap26 = tap26^        self.tap27 = tap27^        self.tap28 = tap28^        self.tap29 = tap29^        self.tap30 = tap30^        self.tap31 = tap31^        self.tap32 = tap32^        self.tap33 = tap33^        self.tap34 = tap34^        self.tap35 = tap35^        self.tap36 = tap36^        self.tap37 = tap37^        self.tap38 = tap38^        self.tap39 = tap39^        self.tap40 = tap40^        self.tap41 = tap41^        self.tap42 = tap42^        self.tap43 = tap43^        self.tap44 = tap44^        self.tap45 = tap45^        self.tap46 = tap46^        self.tap47 = tap47^        self.tap48 = tap48^        self.tap49 = tap49^        self.tap50 = tap50^        self.tap51 = tap51^        self.tap52 = tap52^        self.tap53 = tap53^        self.tap54 = tap54^        self.tap55 = tap55^        self.tap56 = tap56^        self.tap57 = tap57^        self.tap58 = tap58^        self.tap59 = tap59^        self.tap60 = tap60^        self.tap61 = tap61^        self.tap62 = tap62^        self.tap63 = tap63^        self.t1 = t1^        self.engine = engine^    }^^    @Received public let tap0: Handler^    @Received public let tap1: Handler^    @Received public let tap2: Handler^    @Received public let tap3: Handler^    @Received public let tap4: Handler^    @Received public let tap5: Handler^    @Received public let tap6: Handler^    @Received public let tap7: Handler^    @Received public let tap8: Handler^    @Received public let tap9: Handler^    @Received public let tap10: Handler^    @Received public let tap11: Handler^    @Received public let tap12: Handler^    @Received public let tap13: Handler^    @Received public let tap14: Handler^    @Received public let tap15: Handler^    @Received public let tap16: Handler^    @Received public let tap17: Handler^    @Received public let tap18: Handler^    @Received public let tap19: Handler^    @Received public let tap20: Handler^    @Received public let tap21: Handler^    @Received public let tap22: Handler^    @Received public let tap23: Handler^    @Received public let tap24: Handler^    @Received public let tap25: Handler^    @Received public let tap26: Handler^    @Received public let tap27: Handler^    @Received public let tap28: Handler^    @Received public let tap29: Handler^    @Received public let tap30: Handler^    @Received public let tap31: Handler^    @Received public let tap32: Handler^    @Received public let tap33: Handler^    @Received public let tap34: Handler^    @Received public let tap35: Handler^    @Received public let tap36: Handler^    @Received public let tap37: Handler^    @Received public let tap38: Handler^    @Received public let tap39: Handler^    @Received public let tap40: Handler^    @Received public let tap41: Handler^    @Received public let tap42: Handler^    @Received public let tap43: Handler^    @Received public let tap44: Handler^    @Received public let tap45: Handler^    @Received public let tap46: Handler^    @Received public let tap47: Handler^    @Received public let tap48: Handler^    @Received public let tap49: Handler^    @Received public let tap50: Handler^    @Received public let tap51: Handler^    @Received public let tap52: Handler^    @Received public let tap53: Handler^    @Received public let tap54: Handler^    @Received public let tap55: Handler^    @Received public let tap56: Handler^    @Received public let tap57: Handler^    @Received public let tap58: Handler^    @Received public let tap59: Handler^    @Received public let tap60: Handler^    @Received public let tap61: Handler^    @Received public let tap62: Handler^    @Received public let tap63: Handler^    @Instantiated public let t1: Instantiator<T1>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct T2: Instantiable {^    public init(tap0: @escaping Handler, tap1: @escaping Handler, tap2: @escaping Handler, tap3: @escaping Handler, tap4: @escaping Handler, tap5: @escaping Handler, tap6: @escaping Handler, tap7: @escaping Handler, tap8: @escaping Handler, tap9: @escaping Handler, tap10: @escaping Handler, tap11: @escaping Handler, tap12: @escaping Handler, tap13: @escaping Handler, tap14: @escaping Handler, tap15: @escaping Handler, tap16: @escaping Handler, tap17: @escaping Handler, tap18: @escaping Handler, tap19: @escaping Handler, tap20: @escaping Handler, tap21: @escaping Handler, tap22: @escaping Handler, tap23: @escaping Handler, tap24: @escaping Handler, tap25: @escaping Handler, tap26: @escaping Handler, tap27: @escaping Handler, tap28: @escaping Handler, tap29: @escaping Handler, tap30: @escaping Handler, tap31: @escaping Handler, tap32: @escaping Handler, tap33: @escaping Handler, tap34: @escaping Handler, tap35: @escaping Handler, tap36: @escaping Handler, tap37: @escaping Handler, tap38: @escaping Handler, tap39: @escaping Handler, tap40: @escaping Handler, tap41: @escaping Handler, tap42: @escaping Handler, tap43: @escaping Handler, tap44: @escaping Handler, tap45: @escaping Handler, tap46: @escaping Handler, tap47: @escaping Handler, tap48: @escaping Handler, tap49: @escaping Handler, tap50: @escaping Handler, tap51: @escaping Handler, tap52: @escaping Handler, tap53: @escaping Handler, tap54: @escaping Handler, tap55: @escaping Handler, tap56: @escaping Handler, tap57: @escaping Handler, tap58: @escaping Handler, tap59: @escaping Handler, tap60: @escaping Handler, tap61: @escaping Handler, tap62: @escaping Handler, tap63: @escaping Handler, t3: Instantiator<T3>, engine: Engine) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.tap2 = tap2^        self.tap3 = tap3^        self.tap4 = tap4^        self.tap5 = tap5^        self.tap6 = tap6^        self.tap7 = tap7^        self.tap8 = tap8^        self.tap9 = tap9^        self.tap10 = tap10^        self.tap11 = tap11^        self.tap12 = tap12^        self.tap13 = tap13^        self.tap14 = tap14^        self.tap15 = tap15^        self.tap16 = tap16^        self.tap17 = tap17^        self.tap18 = tap18^        self.tap19 = tap19^        self.tap20 = tap20^        self.tap21 = tap21^        self.tap22 = tap22^        self.tap23 = tap23^        self.tap24 = tap24^        self.tap25 = tap25^        self.tap26 = tap26^        self.tap27 = tap27^        self.tap28 = tap28^        self.tap29 = tap29^        self.tap30 = tap30^        self.tap31 = tap31^        self.tap32 = tap32^        self.tap33 = tap33^        self.tap34 = tap34^        self.tap35 = tap35^        self.tap36 = tap36^        self.tap37 = tap37^        self.tap38 = tap38^        self.tap39 = tap39^        self.tap40 = tap40^        self.tap41 = tap41^        self.tap42 = tap42^        self.tap43 = tap43^        self.tap44 = tap44^        self.tap45 = tap45^        self.tap46 = tap46^        self.tap47 = tap47^        self.tap48 = tap48^        self.tap49 = tap49^        self.tap50 = tap50^        self.tap51 = tap51^        self.tap52 = tap52^        self.tap53 = tap53^        self.tap54 = tap54^        self.tap55 = tap55^        self.tap56 = tap56^        self.tap57 = tap57^        self.tap58 = tap58^        self.tap59 = tap59^        self.tap60 = tap60^        self.tap61 = tap61^        self.tap62 = tap62^        self.tap63 = tap63^        self.t3 = t3^        self.engine = engine^    }^^    @Forwarded public let tap0: Handler^    @Forwarded public let tap1: Handler^    @Forwarded public let tap2: Handler^    @Forwarded public let tap3: Handler^    @Forwarded public let tap4: Handler^    @Forwarded public let tap5: Handler^    @Forwarded public let tap6: Handler^    @Forwarded public let tap7: Handler^    @Forwarded public let tap8: Handler^    @Forwarded public let tap9: Handler^    @Forwarded public let tap10: Handler^    @Forwarded public let tap11: Handler^    @Forwarded public let tap12: Handler^    @Forwarded public let tap13: Handler^    @Forwarded public let tap14: Handler^    @Forwarded public let tap15: Handler^    @Forwarded public let tap16: Handler^    @Forwarded public let tap17: Handler^    @Forwarded public let tap18: Handler^    @Forwarded public let tap19: Handler^    @Forwarded public let tap20: Handler^    @Forwarded public let tap21: Handler^    @Forwarded public let tap22: Handler^    @Forwarded public let tap23: Handler^    @Forwarded public let tap24: Handler^    @Forwarded public let tap25: Handler^    @Forwarded public let tap26: Handler^    @Forwarded public let tap27: Handler^    @Forwarded public let tap28: Handler^    @Forwarded public let tap29: Handler^    @Forwarded public let tap30: Handler^    @Forwarded public let tap31: Handler^    @Forwarded public let tap32: Handler^    @Forwarded public let tap33: Handler^    @Forwarded public let tap34: Handler^    @Forwarded public let tap35: Handler^    @Forwarded public let tap36: Handler^    @Forwarded public let tap37: Handler^    @Forwarded public let tap38: Handler^    @Forwarded public let tap39: Handler^    @Forwarded public let tap40: Handler^    @Forwarded public let tap41: Handler^    @Forwarded public let tap42: Handler^    @Forwarded public let tap43: Handler^    @Forwarded public let tap44: Handler^    @Forwarded public let tap45: Handler^    @Forwarded public let tap46: Handler^    @Forwarded public let tap47: Handler^    @Forwarded public let tap48: Handler^    @Forwarded public let tap49: Handler^    @Forwarded public let tap50: Handler^    @Forwarded public let tap51: Handler^    @Forwarded public let tap52: Handler^    @Forwarded public let tap53: Handler^    @Forwarded public let tap54: Handler^    @Forwarded public let tap55: Handler^    @Forwarded public let tap56: Handler^    @Forwarded public let tap57: Handler^    @Forwarded public let tap58: Handler^    @Forwarded public let tap59: Handler^    @Forwarded public let tap60: Handler^    @Forwarded public let tap61: Handler^    @Forwarded public let tap62: Handler^    @Forwarded public let tap63: Handler^    @Instantiated public let t3: Instantiator<T3>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct T3: Instantiable {^    public init(tap0: @escaping Handler, tap1: @escaping Handler, tap2: @escaping Handler, tap3: @escaping Handler, tap4: @escaping Handler, tap5: @escaping Handler, tap6: @escaping Handler, tap7: @escaping Handler, tap8: @escaping Handler, tap9: @escaping Handler, tap10: @escaping Handler, tap11: @escaping Handler, tap12: @escaping Handler, tap13: @escaping Handler, tap14: @escaping Handler, tap15: @escaping Handler, tap16: @escaping Handler, tap17: @escaping Handler, tap18: @escaping Handler, tap19: @escaping Handler, tap20: @escaping Handler, tap21: @escaping Handler, tap22: @escaping Handler, tap23: @escaping Handler, tap24: @escaping Handler, tap25: @escaping Handler, tap26: @escaping Handler, tap27: @escaping Handler, tap28: @escaping Handler, tap29: @escaping Handler, tap30: @escaping Handler, tap31: @escaping Handler, tap32: @escaping Handler, tap33: @escaping Handler, tap34: @escaping Handler, tap35: @escaping Handler, tap36: @escaping Handler, tap37: @escaping Handler, tap38: @escaping Handler, tap39: @escaping Handler, tap40: @escaping Handler, tap41: @escaping Handler, tap42: @escaping Handler, tap43: @escaping Handler, tap44: @escaping Handler, tap45: @escaping Handler, tap46: @escaping Handler, tap47: @escaping Handler, tap48: @escaping Handler, tap49: @escaping Handler, tap50: @escaping Handler, tap51: @escaping Handler, tap52: @escaping Handler, tap53: @escaping Handler, tap54: @escaping Handler, tap55: @escaping Handler, tap56: @escaping Handler, tap57: @escaping Handler, tap58: @escaping Handler, tap59: @escaping Handler, tap60: @escaping Handler, tap61: @escaping Handler, tap62: @escaping Handler, tap63: @escaping Handler, t4: Instantiator<T4>, engine: Engine) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.tap2 = tap2^        self.tap3 = tap3^        self.tap4 = tap4^        self.tap5 = tap5^        self.tap6 = tap6^        self.tap7 = tap7^        self.tap8 = tap8^        self.tap9 = tap9^        self.tap10 = tap10^        self.tap11 = tap11^        self.tap12 = tap12^        self.tap13 = tap13^        self.tap14 = tap14^        self.tap15 = tap15^        self.tap16 = tap16^        self.tap17 = tap17^        self.tap18 = tap18^        self.tap19 = tap19^        self.tap20 = tap20^        self.tap21 = tap21^        self.tap22 = tap22^        self.tap23 = tap23^        self.tap24 = tap24^        self.tap25 = tap25^        self.tap26 = tap26^        self.tap27 = tap27^        self.tap28 = tap28^        self.tap29 = tap29^        self.tap30 = tap30^        self.tap31 = tap31^        self.tap32 = tap32^        self.tap33 = tap33^        self.tap34 = tap34^        self.tap35 = tap35^        self.tap36 = tap36^        self.tap37 = tap37^        self.tap38 = tap38^        self.tap39 = tap39^        self.tap40 = tap40^        self.tap41 = tap41^        self.tap42 = tap42^        self.tap43 = tap43^        self.tap44 = tap44^        self.tap45 = tap45^        self.tap46 = tap46^        self.tap47 = tap47^        self.tap48 = tap48^        self.tap49 = tap49^        self.tap50 = tap50^        self.tap51 = tap51^        self.tap52 = tap52^        self.tap53 = tap53^        self.tap54 = tap54^        self.tap55 = tap55^        self.tap56 = tap56^        self.tap57 = tap57^        self.tap58 = tap58^        self.tap59 = tap59^        self.tap60 = tap60^        self.tap61 = tap61^        self.tap62 = tap62^        self.tap63 = tap63^        self.t4 = t4^        self.engine = engine^    }^^    @Received public let tap0: Handler^    @Received public let tap1: Handler^    @Received public let tap2: Handler^    @Received public let tap3: Handler^    @Received public let tap4: Handler^    @Received public let tap5: Handler^    @Received public let tap6: Handler^    @Received public let tap7: Handler^    @Received public let tap8: Handler^    @Received public let tap9: Handler^    @Received public let tap10: Handler^    @Received public let tap11: Handler^    @Received public let tap12: Handler^    @Received public let tap13: Handler^    @Received public let tap14: Handler^    @Received public let tap15: Handler^    @Received public let tap16: Handler^    @Received public let tap17: Handler^    @Received public let tap18: Handler^    @Received public let tap19: Handler^    @Received public let tap20: Handler^    @Received public let tap21: Handler^    @Received public let tap22: Handler^    @Received public let tap23: Handler^    @Received public let tap24: Handler^    @Received public let tap25: Handler^    @Received public let tap26: Handler^    @Received public let tap27: Handler^    @Received public let tap28: Handler^    @Received public let tap29: Handler^    @Received public let tap30: Handler^    @Received public let tap31: Handler^    @Received public let tap32: Handler^    @Received public let tap33: Handler^    @Received public let tap34: Handler^    @Received public let tap35: Handler^    @Received public let tap36: Handler^    @Received public let tap37: Handler^    @Received public let tap38: Handler^    @Received public let tap39: Handler^    @Received public let tap40: Handler^    @Received public let tap41: Handler^    @Received public let tap42: Handler^    @Received public let tap43: Handler^    @Received public let tap44: Handler^    @Received public let tap45: Handler^    @Received public let tap46: Handler^    @Received public let tap47: Handler^    @Received public let tap48: Handler^    @Received public let tap49: Handler^    @Received public let tap50: Handler^    @Received public let tap51: Handler^    @Received public let tap52: Handler^    @Received public let tap53: Handler^    @Received public let tap54: Handler^    @Received public let tap55: Handler^    @Received public let tap56: Handler^    @Received public let tap57: Handler^    @Received public let tap58: Handler^    @Received public let tap59: Handler^    @Received public let tap60: Handler^    @Received public let tap61: Handler^    @Received public let tap62: Handler^    @Received public let tap63: Handler^    @Instantiated public let t4: Instantiator<T4>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct T5: Instantiable {^    public init(tap0: @escaping Handler, tap1: @escaping Handler, tap2: @escaping Handler, tap3: @escaping Handler, tap4: @escaping Handler, tap5: @escaping Handler, tap6: @escaping Handler, tap7: @escaping Handler, tap8: @escaping Handler, tap9: @escaping Handler, tap10: @escaping Handler, tap11: @escaping Handler, tap12: @escaping Handler, tap13: @escaping Handler, tap14: @escaping Handler, tap15: @escaping Handler, tap16: @escaping Handler, tap17: @escaping Handler, tap18: @escaping Handler, tap19: @escaping Handler, tap20: @escaping Handler, tap21: @escaping Handler, tap22: @escaping Handler, tap23: @escaping Handler, tap24: @escaping Handler, tap25: @escaping Handler, tap26: @escaping Handler, tap27: @escaping Handler, tap28: @escaping Handler, tap29: @escaping Handler, tap30: @escaping Handler, tap31: @escaping Handler, tap32: @escaping Handler, tap33: @escaping Handler, tap34: @escaping Handler, tap35: @escaping Handler, tap36: @escaping Handler, tap37: @escaping Handler, tap38: @escaping Handler, tap39: @escaping Handler, tap40: @escaping Handler, tap41: @escaping Handler, tap42: @escaping Handler, tap43: @escaping Handler, tap44: @escaping Handler, tap45: @escaping Handler, tap46: @escaping Handler, tap47: @escaping Handler, tap48: @escaping Handler, tap49: @escaping Handler, tap50: @escaping Handler, tap51: @escaping Handler, tap52: @escaping Handler, tap53: @escaping Handler, tap54: @escaping Handler, tap55: @escaping Handler, tap56: @escaping Handler, tap57: @escaping Handler, tap58: @escaping Handler, tap59: @escaping Handler, tap60: @escaping Handler, tap61: @escaping Handler, tap62: @escaping Handler, tap63: @escaping Handler, t6: Instantiator<T6>, engine: Engine) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.tap2 = tap2^        self.tap3 = tap3^        self.tap4 = tap4^        self.tap5 = tap5^        self.tap6 = tap6^        self.tap7 = tap7^        self.tap8 = tap8^        self.tap9 = tap9^        self.tap10 = tap10^        self.tap11 = tap11^        self.tap12 = tap12^        self.tap13 = tap13^        self.tap14 = tap14^        self.tap15 = tap15^        self.tap16 = tap16^        self.tap17 = tap17^        self.tap18 = tap18^        self.tap19 = tap19^        self.tap20 = tap20^        self.tap21 = tap21^        self.tap22 = tap22^        self.tap23 = tap23^        self.tap24 = tap24^        self.tap25 = tap25^        self.tap26 = tap26^        self.tap27 = tap27^        self.tap28 = tap28^        self.tap29 = tap29^        self.tap30 = tap30^        self.tap31 = tap31^        self.tap32 = tap32^        self.tap33 = tap33^        self.tap34 = tap34^        self.tap35 = tap35^        self.tap36 = tap36^        self.tap37 = tap37^        self.tap38 = tap38^        self.tap39 = tap39^        self.tap40 = tap40^        self.tap41 = tap41^        self.tap42 = tap42^        self.tap43 = tap43^        self.tap44 = tap44^        self.tap45 = tap45^        self.tap46 = tap46^        self.tap47 = tap47^        self.tap48 = tap48^        self.tap49 = tap49^        self.tap50 = tap50^        self.tap51 = tap51^        self.tap52 = tap52^        self.tap53 = tap53^        self.tap54 = tap54^        self.tap55 = tap55^        self.tap56 = tap56^        self.tap57 = tap57^        self.tap58 = tap58^        self.tap59 = tap59^        self.tap60 = tap60^        self.tap61 = tap61^        self.tap62 = tap62^        self.tap63 = tap63^        self.t6 = t6^        self.engine = engine^    }^^    @Forwarded public let tap0: Handler^    @Forwarded public let tap1: Handler^    @Forwarded public let tap2: Handler^    @Forwarded public let tap3: Handler^    @Forwarded public let tap4: Handler^    @Forwarded public let tap5: Handler^    @Forwarded public let tap6: Handler^    @Forwarded public let tap7: Handler^    @Forwarded public let tap8: Handler^    @Forwarded public let tap9: Handler^    @Forwarded public let tap10: Handler^    @Forwarded public let tap11: Handler^    @Forwarded public let tap12: Handler^    @Forwarded public let tap13: Handler^    @Forwarded public let tap14: Handler^    @Forwarded public let tap15: Handler^    @Forwarded public let tap16: Handler^    @Forwarded public let tap17: Handler^    @Forwarded public let tap18: Handler^    @Forwarded public let tap19: Handler^    @Forwarded public let tap20: Handler^    @Forwarded public let tap21: Handler^    @Forwarded public let tap22: Handler^    @Forwarded public let tap23: Handler^    @Forwarded public let tap24: Handler^    @Forwarded public let tap25: Handler^    @Forwarded public let tap26: Handler^    @Forwarded public let tap27: Handler^    @Forwarded public let tap28: Handler^    @Forwarded public let tap29: Handler^    @Forwarded public let tap30: Handler^    @Forwarded public let tap31: Handler^    @Forwarded public let tap32: Handler^    @Forwarded public let tap33: Handler^    @Forwarded public let tap34: Handler^    @Forwarded public let tap35: Handler^    @Forwarded public let tap36: Handler^    @Forwarded public let tap37: Handler^    @Forwarded public let tap38: Handler^    @Forwarded public let tap39: Handler^    @Forwarded public let tap40: Handler^    @Forwarded public let tap41: Handler^    @Forwarded public let tap42: Handler^    @Forwarded public let tap43: Handler^    @Forwarded public let tap44: Handler^    @Forwarded public let tap45: Handler^    @Forwarded public let tap46: Handler^    @Forwarded public let tap47: Handler^    @Forwarded public let tap48: Handler^    @Forwarded public let tap49: Handler^    @Forwarded public let tap50: Handler^    @Forwarded public let tap51: Handler^    @Forwarded public let tap52: Handler^    @Forwarded public let tap53: Handler^    @Forwarded public let tap54: Handler^    @Forwarded public let tap55: Handler^    @Forwarded public let tap56: Handler^    @Forwarded public let tap57: Handler^    @Forwarded public let tap58: Handler^    @Forwarded public let tap59: Handler^    @Forwarded public let tap60: Handler^    @Forwarded public let tap61: Handler^    @Forwarded public let tap62: Handler^    @Forwarded public let tap63: Handler^    @Instantiated public let t6: Instantiator<T6>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct T6: Instantiable {^    public init(tap0: @escaping Handler, tap1: @escaping Handler, tap2: @escaping Handler, tap3: @escaping Handler, tap4: @escaping Handler, tap5: @escaping Handler, tap6: @escaping Handler, tap7: @escaping Handler, tap8: @escaping Handler, tap9: @escaping Handler, tap10: @escaping Handler, tap11: @escaping Handler, tap12: @escaping Handler, tap13: @escaping Handler, tap14: @escaping Handler, tap15: @escaping Handler, tap16: @escaping Handler, tap17: @escaping Handler, tap18: @escaping Handler, tap19: @escaping Handler, tap20: @escaping Handler, tap21: @escaping Handler, tap22: @escaping Handler, tap23: @escaping Handler, tap24: @escaping Handler, tap25: @escaping Handler, tap26: @escaping Handler, tap27: @escaping Handler, tap28: @escaping Handler, tap29: @escaping Handler, tap30: @escaping Handler, tap31: @escaping Handler, tap32: @escaping Handler, tap33: @escaping Handler, tap34: @escaping Handler, tap35: @escaping Handler, tap36: @escaping Handler, tap37: @escaping Handler, tap38: @escaping Handler, tap39: @escaping Handler, tap40: @escaping Handler, tap41: @escaping Handler, tap42: @escaping Handler, tap43: @escaping Handler, tap44: @escaping Handler, tap45: @escaping Handler, tap46: @escaping Handler, tap47: @escaping Handler, tap48: @escaping Handler, tap49: @escaping Handler, tap50: @escaping Handler, tap51: @escaping Handler, tap52: @escaping Handler, tap53: @escaping Handler, tap54: @escaping Handler, tap55: @escaping Handler, tap56: @escaping Handler, tap57: @escaping Handler, tap58: @escaping Handler, tap59: @escaping Handler, tap60: @escaping Handler, tap61: @escaping Handler, tap62: @escaping Handler, tap63: @escaping Handler, t7: Instantiator<T7>, engine: Engine) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.tap2 = tap2^        self.tap3 = tap3^        self.tap4 = tap4^        self.tap5 = tap5^        self.tap6 = tap6^        self.tap7 = tap7^        self.tap8 = tap8^        self.tap9 = tap9^        self.tap10 = tap10^        self.tap11 = tap11^        self.tap12 = tap12^        self.tap13 = tap13^        self.tap14 = tap14^        self.tap15 = tap15^        self.tap16 = tap16^        self.tap17 = tap17^        self.tap18 = tap18^        self.tap19 = tap19^        self.tap20 = tap20^        self.tap21 = tap21^        self.tap22 = tap22^        self.tap23 = tap23^        self.tap24 = tap24^        self.tap25 = tap25^        self.tap26 = tap26^        self.tap27 = tap27^        self.tap28 = tap28^        self.tap29 = tap29^        self.tap30 = tap30^        self.tap31 = tap31^        self.tap32 = tap32^        self.tap33 = tap33^        self.tap34 = tap34^        self.tap35 = tap35^        self.tap36 = tap36^        self.tap37 = tap37^        self.tap38 = tap38^        self.tap39 = tap39^        self.tap40 = tap40^        self.tap41 = tap41^        self.tap42 = tap42^        self.tap43 = tap43^        self.tap44 = tap44^        self.tap45 = tap45^        self.tap46 = tap46^        self.tap47 = tap47^        self.tap48 = tap48^        self.tap49 = tap49^        self.tap50 = tap50^        self.tap51 = tap51^        self.tap52 = tap52^        self.tap53 = tap53^        self.tap54 = tap54^        self.tap55 = tap55^        self.tap56 = tap56^        self.tap57 = tap57^        self.tap58 = tap58^        self.tap59 = tap59^        self.tap60 = tap60^        self.tap61 = tap61^        self.tap62 = tap62^        self.tap63 = tap63^        self.t7 = t7^        self.engine = engine^    }^^    @Received public let tap0: Handler^    @Received public let tap1: Handler^    @Received public let tap2: Handler^    @Received public let tap3: Handler^    @Received public let tap4: Handler^    @Received public let tap5: Handler^    @Received public let tap6: Handler^    @Received public let tap7: Handler^    @Received public let tap8: Handler^    @Received public let tap9: Handler^    @Received public let tap10: Handler^    @Received public let tap11: Handler^    @Received public let tap12: Handler^    @Received public let tap13: Handler^    @Received public let tap14: Handler^    @Received public let tap15: Handler^    @Received public let tap16: Handler^    @Received public let tap17: Handler^    @Received public let tap18: Handler^    @Received public let tap19: Handler^    @Received public let tap20: Handler^    @Received public let tap21: Handler^    @Received public let tap22: Handler^    @Received public let tap23: Handler^    @Received public let tap24: Handler^    @Received public let tap25: Handler^    @Received public let tap26: Handler^    @Received public let tap27: Handler^    @Received public let tap28: Handler^    @Received public let tap29: Handler^    @Received public let tap30: Handler^    @Received public let tap31: Handler^    @Received public let tap32: Handler^    @Received public let tap33: Handler^    @Received public let tap34: Handler^    @Received public let tap35: Handler^    @Received public let tap36: Handler^    @Received public let tap37: Handler^    @Received public let tap38: Handler^    @Received public let tap39: Handler^    @Received public let tap40: Handler^    @Received public let tap41: Handler^    @Received public let tap42: Handler^    @Received public let tap43: Handler^    @Received public let tap44: Handler^    @Received public let tap45: Handler^    @Received public let tap46: Handler^    @Received public let tap47: Handler^    @Received public let tap48: Handler^    @Received public let tap49: Handler^    @Received public let tap50: Handler^    @Received public let tap51: Handler^    @Received public let tap52: Handler^    @Received public let tap53: Handler^    @Received public let tap54: Handler^    @Received public let tap55: Handler^    @Received public let tap56: Handler^    @Received public let tap57: Handler^    @Received public let tap58: Handler^    @Received public let tap59: Handler^    @Received public let tap60: Handler^    @Received public let tap61: Handler^    @Received public let tap62: Handler^    @Received public let tap63: Handler^    @Instantiated public let t7: Instantiator<T7>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct T8: Instantiable {^    public init(tap0: @escaping Handler, tap1: @escaping Handler, tap2: @escaping Handler, tap3: @escaping Handler, tap4: @escaping Handler, tap5: @escaping Handler, tap6: @escaping Handler, tap7: @escaping Handler, tap8: @escaping Handler, tap9: @escaping Handler, tap10: @escaping Handler, tap11: @escaping Handler, tap12: @escaping Handler, tap13: @escaping Handler, tap14: @escaping Handler, tap15: @escaping Handler, tap16: @escaping Handler, tap17: @escaping Handler, tap18: @escaping Handler, tap19: @escaping Handler, tap20: @escaping Handler, tap21: @escaping Handler, tap22: @escaping Handler, tap23: @escaping Handler, tap24: @escaping Handler, tap25: @escaping Handler, tap26: @escaping Handler, tap27: @escaping Handler, tap28: @escaping Handler, tap29: @escaping Handler, tap30: @escaping Handler, tap31: @escaping Handler, tap32: @escaping Handler, tap33: @escaping Handler, tap34: @escaping Handler, tap35: @escaping Handler, tap36: @escaping Handler, tap37: @escaping Handler, tap38: @escaping Handler, tap39: @escaping Handler, tap40: @escaping Handler, tap41: @escaping Handler, tap42: @escaping Handler, tap43: @escaping Handler, tap44: @escaping Handler, tap45: @escaping Handler, tap46: @escaping Handler, tap47: @escaping Handler, tap48: @escaping Handler, tap49: @escaping Handler, tap50: @escaping Handler, tap51: @escaping Handler, tap52: @escaping Handler, tap53: @escaping Handler, tap54: @escaping Handler, tap55: @escaping Handler, tap56: @escaping Handler, tap57: @escaping Handler, tap58: @escaping Handler, tap59: @escaping Handler, tap60: @escaping Handler, tap61: @escaping Handler, tap62: @escaping Handler, tap63: @escaping Handler, t9: Instantiator<T9>, engine: Engine) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.tap2 = tap2^        self.tap3 = tap3^        self.tap4 = tap4^        self.tap5 = tap5^        self.tap6 = tap6^        self.tap7 = tap7^        self.tap8 = tap8^        self.tap9 = tap9^        self.tap10 = tap10^        self.tap11 = tap11^        self.tap12 = tap12^        self.tap13 = tap13^        self.tap14 = tap14^        self.tap15 = tap15^        self.tap16 = tap16^        self.tap17 = tap17^        self.tap18 = tap18^        self.tap19 = tap19^        self.tap20 = tap20^        self.tap21 = tap21^        self.tap22 = tap22^        self.tap23 = tap23^        self.tap24 = tap24^        self.tap25 = tap25^        self.tap26 = tap26^        self.tap27 = tap27^        self.tap28 = tap28^        self.tap29 = tap29^        self.tap30 = tap30^        self.tap31 = tap31^        self.tap32 = tap32^        self.tap33 = tap33^        self.tap34 = tap34^        self.tap35 = tap35^        self.tap36 = tap36^        self.tap37 = tap37^        self.tap38 = tap38^        self.tap39 = tap39^        self.tap40 = tap40^        self.tap41 = tap41^        self.tap42 = tap42^        self.tap43 = tap43^        self.tap44 = tap44^        self.tap45 = tap45^        self.tap46 = tap46^        self.tap47 = tap47^        self.tap48 = tap48^        self.tap49 = tap49^        self.tap50 = tap50^        self.tap51 = tap51^        self.tap52 = tap52^        self.tap53 = tap53^        self.tap54 = tap54^        self.tap55 = tap55^        self.tap56 = tap56^        self.tap57 = tap57^        self.tap58 = tap58^        self.tap59 = tap59^        self.tap60 = tap60^        self.tap61 = tap61^        self.tap62 = tap62^        self.tap63 = tap63^        self.t9 = t9^        self.engine = engine^    }^^    @Forwarded public let tap0: Handler^    @Forwarded public let tap1: Handler^    @Forwarded public let tap2: Handler^    @Forwarded public let tap3: Handler^    @Forwarded public let tap4: Handler^    @Forwarded public let tap5: Handler^    @Forwarded public let tap6: Handler^    @Forwarded public let tap7: Handler^    @Forwarded public let tap8: Handler^    @Forwarded public let tap9: Handler^    @Forwarded public let tap10: Handler^    @Forwarded public let tap11: Handler^    @Forwarded public let tap12: Handler^    @Forwarded public let tap13: Handler^    @Forwarded public let tap14: Handler^    @Forwarded public let tap15: Handler^    @Forwarded public let tap16: Handler^    @Forwarded public let tap17: Handler^    @Forwarded public let tap18: Handler^    @Forwarded public let tap19: Handler^    @Forwarded public let tap20: Handler^    @Forwarded public let tap21: Handler^    @Forwarded public let tap22: Handler^    @Forwarded public let tap23: Handler^    @Forwarded public let tap24: Handler^    @Forwarded public let tap25: Handler^    @Forwarded public let tap26: Handler^    @Forwarded public let tap27: Handler^    @Forwarded public let tap28: Handler^    @Forwarded public let tap29: Handler^    @Forwarded public let tap30: Handler^    @Forwarded public let tap31: Handler^    @Forwarded public let tap32: Handler^    @Forwarded public let tap33: Handler^    @Forwarded public let tap34: Handler^    @Forwarded public let tap35: Handler^    @Forwarded public let tap36: Handler^    @Forwarded public let tap37: Handler^    @Forwarded public let tap38: Handler^    @Forwarded public let tap39: Handler^    @Forwarded public let tap40: Handler^    @Forwarded public let tap41: Handler^    @Forwarded public let tap42: Handler^    @Forwarded public let tap43: Handler^    @Forwarded public let tap44: Handler^    @Forwarded public let tap45: Handler^    @Forwarded public let tap46: Handler^    @Forwarded public let tap47: Handler^    @Forwarded public let tap48: Handler^    @Forwarded public let tap49: Handler^    @Forwarded public let tap50: Handler^    @Forwarded public let tap51: Handler^    @Forwarded public let tap52: Handler^    @Forwarded public let tap53: Handler^    @Forwarded public let tap54: Handler^    @Forwarded public let tap55: Handler^    @Forwarded public let tap56: Handler^    @Forwarded public let tap57: Handler^    @Forwarded public let tap58: Handler^    @Forwarded public let tap59: Handler^    @Forwarded public let tap60: Handler^    @Forwarded public let tap61: Handler^    @Forwarded public let tap62: Handler^    @Forwarded public let tap63: Handler^    @Instantiated public let t9: Instantiator<T9>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct T9: Instantiable {^    public init(tap0: @escaping Handler, tap1: @escaping Handler, tap2: @escaping Handler, tap3: @escaping Handler, tap4: @escaping Handler, tap5: @escaping Handler, tap6: @escaping Handler, tap7: @escaping Handler, tap8: @escaping Handler, tap9: @escaping Handler, tap10: @escaping Handler, tap11: @escaping Handler, tap12: @escaping Handler, tap13: @escaping Handler, tap14: @escaping Handler, tap15: @escaping Handler, tap16: @escaping Handler, tap17: @escaping Handler, tap18: @escaping Handler, tap19: @escaping Handler, tap20: @escaping Handler, tap21: @escaping Handler, tap22: @escaping Handler, tap23: @escaping Handler, tap24: @escaping Handler, tap25: @escaping Handler, tap26: @escaping Handler, tap27: @escaping Handler, tap28: @escaping Handler, tap29: @escaping Handler, tap30: @escaping Handler, tap31: @escaping Handler, tap32: @escaping Handler, tap33: @escaping Handler, tap34: @escaping Handler, tap35: @escaping Handler, tap36: @escaping Handler, tap37: @escaping Handler, tap38: @escaping Handler, tap39: @escaping Handler, tap40: @escaping Handler, tap41: @escaping Handler, tap42: @escaping Handler, tap43: @escaping Handler, tap44: @escaping Handler, tap45: @escaping Handler, tap46: @escaping Handler, tap47: @escaping Handler, tap48: @escaping Handler, tap49: @escaping Handler, tap50: @escaping Handler, tap51: @escaping Handler, tap52: @escaping Handler, tap53: @escaping Handler, tap54: @escaping Handler, tap55: @escaping Handler, tap56: @escaping Handler, tap57: @escaping Handler, tap58: @escaping Handler, tap59: @escaping Handler, tap60: @escaping Handler, tap61: @escaping Handler, tap62: @escaping Handler, tap63: @escaping Handler, t10: Instantiator<T10>, engine: Engine) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.tap2 = tap2^        self.tap3 = tap3^        self.tap4 = tap4^        self.tap5 = tap5^        self.tap6 = tap6^        self.tap7 = tap7^        self.tap8 = tap8^        self.tap9 = tap9^        self.tap10 = tap10^        self.tap11 = tap11^        self.tap12 = tap12^        self.tap13 = tap13^        self.tap14 = tap14^        self.tap15 = tap15^        self.tap16 = tap16^        self.tap17 = tap17^        self.tap18 = tap18^        self.tap19 = tap19^        self.tap20 = tap20^        self.tap21 = tap21^        self.tap22 = tap22^        self.tap23 = tap23^        self.tap24 = tap24^        self.tap25 = tap25^        self.tap26 = tap26^        self.tap27 = tap27^        self.tap28 = tap28^        self.tap29 = tap29^        self.tap30 = tap30^        self.tap31 = tap31^        self.tap32 = tap32^        self.tap33 = tap33^        self.tap34 = tap34^        self.tap35 = tap35^        self.tap36 = tap36^        self.tap37 = tap37^        self.tap38 = tap38^        self.tap39 = tap39^        self.tap40 = tap40^        self.tap41 = tap41^        self.tap42 = tap42^        self.tap43 = tap43^        self.tap44 = tap44^        self.tap45 = tap45^        self.tap46 = tap46^        self.tap47 = tap47^        self.tap48 = tap48^        self.tap49 = tap49^        self.tap50 = tap50^        self.tap51 = tap51^        self.tap52 = tap52^        self.tap53 = tap53^        self.tap54 = tap54^        self.tap55 = tap55^        self.tap56 = tap56^        self.tap57 = tap57^        self.tap58 = tap58^        self.tap59 = tap59^        self.tap60 = tap60^        self.tap61 = tap61^        self.tap62 = tap62^        self.tap63 = tap63^        self.t10 = t10^        self.engine = engine^    }^^    @Received public let tap0: Handler^    @Received public let tap1: Handler^    @Received public let tap2: Handler^    @Received public let tap3: Handler^    @Received public let tap4: Handler^    @Received public let tap5: Handler^    @Received public let tap6: Handler^    @Received public let tap7: Handler^    @Received public let tap8: Handler^    @Received public let tap9: Handler^    @Received public let tap10: Handler^    @Received public let tap11: Handler^    @Received public let tap12: Handler^    @Received public let tap13: Handler^    @Received public let tap14: Handler^    @Received public let tap15: Handler^    @Received public let tap16: Handler^    @Received public let tap17: Handler^    @Received public let tap18: Handler^    @Received public let tap19: Handler^    @Received public let tap20: Handler^    @Received public let tap21: Handler^    @Received public let tap22: Handler^    @Received public let tap23: Handler^    @Received public let tap24: Handler^    @Received public let tap25: Handler^    @Received public let tap26: Handler^    @Received public let tap27: Handler^    @Received public let tap28: Handler^    @Received public let tap29: Handler^    @Received public let tap30: Handler^    @Received public let tap31: Handler^    @Received public let tap32: Handler^    @Received public let tap33: Handler^    @Received public let tap34: Handler^    @Received public let tap35: Handler^    @Received public let tap36: Handler^    @Received public let tap37: Handler^    @Received public let tap38: Handler^    @Received public let tap39: Handler^    @Received public let tap40: Handler^    @Received public let tap41: Handler^    @Received public let tap42: Handler^    @Received public let tap43: Handler^    @Received public let tap44: Handler^    @Received public let tap45: Handler^    @Received public let tap46: Handler^    @Received public let tap47: Handler^    @Received public let tap48: Handler^    @Received public let tap49: Handler^    @Received public let tap50: Handler^    @Received public let tap51: Handler^    @Received public let tap52: Handler^    @Received public let tap53: Handler^    @Received public let tap54: Handler^    @Received public let tap55: Handler^    @Received public let tap56: Handler^    @Received public let tap57: Handler^    @Received public let tap58: Handler^    @Received public let tap59: Handler^    @Received public let tap60: Handler^    @Received public let tap61: Handler^    @Received public let tap62: Handler^    @Received public let tap63: Handler^    @Instantiated public let t10: Instantiator<T10>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct T11: Instantiable {^    public init(tap0: @escaping Handler, tap1: @escaping Handler, tap2: @escaping Handler, tap3: @escaping Handler, tap4: @escaping Handler, tap5: @escaping Handler, tap6: @escaping Handler, tap7: @escaping Handler, tap8: @escaping Handler, tap9: @escaping Handler, tap10: @escaping Handler, tap11: @escaping Handler, tap12: @escaping Handler, tap13: @escaping Handler, tap14: @escaping Handler, tap15: @escaping Handler, tap16: @escaping Handler, tap17: @escaping Handler, tap18: @escaping Handler, tap19: @escaping Handler, tap20: @escaping Handler, tap21: @escaping Handler, tap22: @escaping Handler, tap23: @escaping Handler, tap24: @escaping Handler, tap25: @escaping Handler, tap26: @escaping Handler, tap27: @escaping Handler, tap28: @escaping Handler, tap29: @escaping Handler, tap30: @escaping Handler, tap31: @escaping Handler, tap32: @escaping Handler, tap33: @escaping Handler, tap34: @escaping Handler, tap35: @escaping Handler, tap36: @escaping Handler, tap37: @escaping Handler, tap38: @escaping Handler, tap39: @escaping Handler, tap40: @escaping Handler, tap41: @escaping Handler, tap42: @escaping Handler, tap43: @escaping Handler, tap44: @escaping Handler, tap45: @escaping Handler, tap46: @escaping Handler, tap47: @escaping Handler, tap48: @escaping Handler, tap49: @escaping Handler, tap50: @escaping Handler, tap51: @escaping Handler, tap52: @escaping Handler, tap53: @escaping Handler, tap54: @escaping Handler, tap55: @escaping Handler, tap56: @escaping Handler, tap57: @escaping Handler, tap58: @escaping Handler, tap59: @escaping Handler, tap60: @escaping Handler, tap61: @escaping Handler, tap62: @escaping Handler, tap63: @escaping Handler, t0: Instantiator<T0>, engine: Engine) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.tap2 = tap2^        self.tap3 = tap3^        self.tap4 = tap4^        self.tap5 = tap5^        self.tap6 = tap6^        self.tap7 = tap7^        self.tap8 = tap8^        self.tap9 = tap9^        self.tap10 = tap10^        self.tap11 = tap11^        self.tap12 = tap12^        self.tap13 = tap13^        self.tap14 = tap14^        self.tap15 = tap15^        self.tap16 = tap16^        self.tap17 = tap17^        self.tap18 = tap18^        self.tap19 = tap19^        self.tap20 = tap20^        self.tap21 = tap21^        self.tap22 = tap22^        self.tap23 = tap23^        self.tap24 = tap24^        self.tap25 = tap25^        self.tap26 = tap26^        self.tap27 = tap27^        self.tap28 = tap28^        self.tap29 = tap29^        self.tap30 = tap30^        self.tap31 = tap31^        self.tap32 = tap32^        self.tap33 = tap33^        self.tap34 = tap34^        self.tap35 = tap35^        self.tap36 = tap36^        self.tap37 = tap37^        self.tap38 = tap38^        self.tap39 = tap39^        self.tap40 = tap40^        self.tap41 = tap41^        self.tap42 = tap42^        self.tap43 = tap43^        self.tap44 = tap44^        self.tap45 = tap45^        self.tap46 = tap46^        self.tap47 = tap47^        self.tap48 = tap48^        self.tap49 = tap49^        self.tap50 = tap50^        self.tap51 = tap51^        self.tap52 = tap52^        self.tap53 = tap53^        self.tap54 = tap54^        self.tap55 = tap55^        self.tap56 = tap56^        self.tap57 = tap57^        self.tap58 = tap58^        self.tap59 = tap59^        self.tap60 = tap60^        self.tap61 = tap61^        self.tap62 = tap62^        self.tap63 = tap63^        self.t0 = t0^        self.engine = engine^    }^^    @Forwarded public let tap0: Handler^    @Forwarded public let tap1: Handler^    @Forwarded public let tap2: Handler^    @Forwarded public let tap3: Handler^    @Forwarded public let tap4: Handler^    @Forwarded public let tap5: Handler^    @Forwarded public let tap6: Handler^    @Forwarded public let tap7: Handler^    @Forwarded public let tap8: Handler^    @Forwarded public let tap9: Handler^    @Forwarded public let tap10: Handler^    @Forwarded public let tap11: Handler^    @Forwarded public let tap12: Handler^    @Forwarded public let tap13: Handler^    @Forwarded public let tap14: Handler^    @Forwarded public let tap15: Handler^    @Forwarded public let tap16: Handler^    @Forwarded public let tap17: Handler^    @Forwarded public let tap18: Handler^    @Forwarded public let tap19: Handler^    @Forwarded public let tap20: Handler^    @Forwarded public let tap21: Handler^    @Forwarded public let tap22: Handler^    @Forwarded public let tap23: Handler^    @Forwarded public let tap24: Handler^    @Forwarded public let tap25: Handler^    @Forwarded public let tap26: Handler^    @Forwarded public let tap27: Handler^    @Forwarded public let tap28: Handler^    @Forwarded public let tap29: Handler^    @Forwarded public let tap30: Handler^    @Forwarded public let tap31: Handler^    @Forwarded public let tap32: Handler^    @Forwarded public let tap33: Handler^    @Forwarded public let tap34: Handler^    @Forwarded public let tap35: Handler^    @Forwarded public let tap36: Handler^    @Forwarded public let tap37: Handler^    @Forwarded public let tap38: Handler^    @Forwarded public let tap39: Handler^    @Forwarded public let tap40: Handler^    @Forwarded public let tap41: Handler^    @Forwarded public let tap42: Handler^    @Forwarded public let tap43: Handler^    @Forwarded public let tap44: Handler^    @Forwarded public let tap45: Handler^    @Forwarded public let tap46: Handler^    @Forwarded public let tap47: Handler^    @Forwarded public let tap48: Handler^    @Forwarded public let tap49: Handler^    @Forwarded public let tap50: Handler^    @Forwarded public let tap51: Handler^    @Forwarded public let tap52: Handler^    @Forwarded public let tap53: Handler^    @Forwarded public let tap54: Handler^    @Forwarded public let tap55: Handler^    @Forwarded public let tap56: Handler^    @Forwarded public let tap57: Handler^    @Forwarded public let tap58: Handler^    @Forwarded public let tap59: Handler^    @Forwarded public let tap60: Handler^    @Forwarded public let tap61: Handler^    @Forwarded public let tap62: Handler^    @Forwarded public let tap63: Handler^    @Instantiated public let t0: Instantiator<T0>^    @Instantiated public let engine: Engine^}
	R~@Instantiable(generateMock: .public)^public struct Root: Instantiable {^    public init(tap0: @escaping Handler, tap1: @escaping Handler, tap2: @escaping Handler, tap3: @escaping Handler, tap4: @escaping Handler, tap5: @escaping Handler, tap6: @escaping Handler, tap7: @escaping Handler, tap8: @escaping Handler, tap9: @escaping Handler, tap10: @escaping Handler, tap11: @escaping Handler, tap12: @escaping Handler, tap13: @escaping Handler, tap14: @escaping Handler, tap15: @escaping Handler, tap16: @escaping Handler, tap17: @escaping Handler, tap18: @escaping Handler, tap19: @escaping Handler, tap20: @escaping Handler, tap21: @escaping Handler, tap22: @escaping Handler, tap23: @escaping Handler, tap24: @escaping Handler, tap25: @escaping Handler, tap26: @escaping Handler, tap27: @escaping Handler, tap28: @escaping Handler, tap29: @escaping Handler, tap30: @escaping Handler, tap31: @escaping Handler, tap32: @escaping Handler, tap33: @escaping Handler, tap34: @escaping Handler, tap35: @escaping Handler, tap36: @escaping Handler, tap37: @escaping Handler, tap38: @escaping Handler, tap39: @escaping Handler, tap40: @escaping Handler, tap41: @escaping Handler, tap42: @escaping Handler, tap43: @escaping Handler, tap44: @escaping Handler, tap45: @escaping Handler, tap46: @escaping Handler, tap47: @escaping Handler, tap48: @escaping Handler, tap49: @escaping Handler, tap50: @escaping Handler, tap51: @escaping Handler, tap52: @escaping Handler, tap53: @escaping Handler, tap54: @escaping Handler, tap55: @escaping Handler, tap56: @escaping Handler, tap57: @escaping Handler, tap58: @escaping Handler, tap59: @escaping Handler, tap60: @escaping Handler, tap61: @escaping Handler, tap62: @escaping Handler, tap63: @escaping Handler, t0: Instantiator<T0>, t1: Instantiator<T1>, engine: Engine) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.tap2 = tap2^        self.tap3 = tap3^        self.tap4 = tap4^        self.tap5 = tap5^        self.tap6 = tap6^        self.tap7 = tap7^        self.tap8 = tap8^        self.tap9 = tap9^        self.tap10 = tap10^        self.tap11 = tap11^        self.tap12 = tap12^        self.tap13 = tap13^        self.tap14 = tap14^        self.tap15 = tap15^        self.tap16 = tap16^        self.tap17 = tap17^        self.tap18 = tap18^        self.tap19 = tap19^        self.tap20 = tap20^        self.tap21 = tap21^        self.tap22 = tap22^        self.tap23 = tap23^        self.tap24 = tap24^        self.tap25 = tap25^        self.tap26 = tap26^        self.tap27 = tap27^        self.tap28 = tap28^        self.tap29 = tap29^        self.tap30 = tap30^        self.tap31 = tap31^        self.tap32 = tap32^        self.tap33 = tap33^        self.tap34 = tap34^        self.tap35 = tap35^        self.tap36 = tap36^        self.tap37 = tap37^        self.tap38 = tap38^        self.tap39 = tap39^        self.tap40 = tap40^        self.tap41 = tap41^        self.tap42 = tap42^        self.tap43 = tap43^        self.tap44 = tap44^        self.tap45 = tap45^        self.tap46 = tap46^        self.tap47 = tap47^        self.tap48 = tap48^        self.tap49 = tap49^        self.tap50 = tap50^        self.tap51 = tap51^        self.tap52 = tap52^        self.tap53 = tap53^        self.tap54 = tap54^        self.tap55 = tap55^        self.tap56 = tap56^        self.tap57 = tap57^        self.tap58 = tap58^        self.tap59 = tap59^        self.tap60 = tap60^        self.tap61 = tap61^        self.tap62 = tap62^        self.tap63 = tap63^        self.t0 = t0^        self.t1 = t1^        self.engine = engine^    }^^    @Forwarded public let tap0: Handler^    @Forwarded public let tap1: Handler^    @Forwarded public let tap2: Handler^    @Forwarded public let tap3: Handler^    @Forwarded public let tap4: Handler^    @Forwarded public let tap5: Handler^    @Forwarded public let tap6: Handler^    @Forwarded public let tap7: Handler^    @Forwarded public let tap8: Handler^    @Forwarded public let tap9: Handler^    @Forwarded public let tap10: Handler^    @Forwarded public let tap11: Handler^    @Forwarded public let tap12: Handler^    @Forwarded public let tap13: Handler^    @Forwarded public let tap14: Handler^    @Forwarded public let tap15: Handler^    @Forwarded public let tap16: Handler^    @Forwarded public let tap17: Handler^    @Forwarded public let tap18: Handler^    @Forwarded public let tap19: Handler^    @Forwarded public let tap20: Handler^    @Forwarded public let tap21: Handler^    @Forwarded public let tap22: Handler^    @Forwarded public let tap23: Handler^    @Forwarded public let tap24: Handler^    @Forwarded public let tap25: Handler^    @Forwarded public let tap26: Handler^    @Forwarded public let tap27: Handler^    @Forwarded public let tap28: Handler^    @Forwarded public let tap29: Handler^    @Forwarded public let tap30: Handler^    @Forwarded public let tap31: Handler^    @Forwarded public let tap32: Handler^    @Forwarded public let tap33: Handler^    @Forwarded public let tap34: Handler^    @Forwarded public let tap35: Handler^    @Forwarded public let tap36: Handler^    @Forwarded public let tap37: Handler^    @Forwarded public let tap38: Handler^    @Forwarded public let tap39: Handler^    @Forwarded public let tap40: Handler^    @Forwarded public let tap41: Handler^    @Forwarded public let tap42: Handler^    @Forwarded public let tap43: Handler^    @Forwarded public let tap44: Handler^    @Forwarded public let tap45: Handler^    @Forwarded public let tap46: Handler^    @Forwarded public let tap47: Handler^    @Forwarded public let tap48: Handler^    @Forwarded public let tap49: Handler^    @Forwarded public let tap50: Handler^    @Forwarded public let tap51: Handler^    @Forwarded public let tap52: Handler^    @Forwarded public let tap53: Handler^    @Forwarded public let tap54: Handler^    @Forwarded public let tap55: Handler^    @Forwarded public let tap56: Handler^    @Forwarded public let tap57: Handler^    @Forwarded public let tap58: Handler^    @Forwarded public let tap59: Handler^    @Forwarded public let tap60: Handler^    @Forwarded public let tap61: Handler^    @Forwarded public let tap62: Handler^    @Forwarded public let tap63: Handler^    @Instantiated public let t0: Instantiator<T0>^    @Instantiated public let t1: Instantiator<T1>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(t0: Instantiator<T0>, t1: Instantiator<T1>, t2: Instantiator<T2>, t3: Instantiator<T3>, t4: Instantiator<T4>, t5: Instantiator<T5>, t6: Instantiator<T6>, t7: Instantiator<T7>, t8: Instantiator<T8>, t9: Instantiator<T9>) {^        self.t0 = t0^        self.t1 = t1^        self.t2 = t2^        self.t3 = t3^        self.t4 = t4^        self.t5 = t5^        self.t6 = t6^        self.t7 = t7^        self.t8 = t8^        self.t9 = t9^    }^^    @Instantiated public let t0: Instantiator<T0>^    @Instantiated public let t1: Instantiator<T1>^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let t3: Instantiator<T3>^    @Instantiated public let t4: Instantiator<T4>^    @Instantiated public let t5: Instantiator<T5>^    @Instantiated public let t6: Instantiator<T6>^    @Instantiated public let t7: Instantiator<T7>^    @Instantiated public let t8: Instantiator<T8>^    @Instantiated public let t9: Instantiator<T9>^}
	R~@Instantiable^public struct T0: Instantiable {^    public init(hub: Instantiator<Hub>, engine: Engine) {^        self.hub = hub^        self.engine = engine^    }^^    @Instantiated public let hub: Instantiator<Hub>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct T1: Instantiable {^    public init(hub: Instantiator<Hub>, engine: Engine) {^        self.hub = hub^        self.engine = engine^    }^^    @Instantiated public let hub: Instantiator<Hub>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct T2: Instantiable {^    public init(hub: Instantiator<Hub>, engine: Engine) {^        self.hub = hub^        self.engine = engine^    }^^    @Instantiated public let hub: Instantiator<Hub>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct T3: Instantiable {^    public init(hub: Instantiator<Hub>, engine: Engine) {^        self.hub = hub^        self.engine = engine^    }^^    @Instantiated public let hub: Instantiator<Hub>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct T4: Instantiable {^    public init(hub: Instantiator<Hub>, engine: Engine) {^        self.hub = hub^        self.engine = engine^    }^^    @Instantiated public let hub: Instantiator<Hub>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct T5: Instantiable {^    public init(hub: Instantiator<Hub>, engine: Engine) {^        self.hub = hub^        self.engine = engine^    }^^    @Instantiated public let hub: Instantiator<Hub>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct T6: Instantiable {^    public init(hub: Instantiator<Hub>, engine: Engine) {^        self.hub = hub^        self.engine = engine^    }^^    @Instantiated public let hub: Instantiator<Hub>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct T7: Instantiable {^    public init(hub: Instantiator<Hub>, engine: Engine) {^        self.hub = hub^        self.engine = engine^    }^^    @Instantiated public let hub: Instantiator<Hub>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct T8: Instantiable {^    public init(hub: Instantiator<Hub>, engine: Engine) {^        self.hub = hub^        self.engine = engine^    }^^    @Instantiated public let hub: Instantiator<Hub>^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct T9: Instantiable {^    public init(hub: Instantiator<Hub>, engine: Engine) {^        self.hub = hub^        self.engine = engine^    }^^    @Instantiated public let hub: Instantiator<Hub>^    @Instantiated public let engine: Engine^}
	R~@Instantiable(generateMock: .public)^public struct Root: Instantiable {^    public init(hub: Instantiator<Hub>, t0: Instantiator<T0>, t1: Instantiator<T1>, t2: Instantiator<T2>, t3: Instantiator<T3>, t4: Instantiator<T4>, t5: Instantiator<T5>, t6: Instantiator<T6>, t7: Instantiator<T7>, t8: Instantiator<T8>, t9: Instantiator<T9>) {^        self.hub = hub^        self.t0 = t0^        self.t1 = t1^        self.t2 = t2^        self.t3 = t3^        self.t4 = t4^        self.t5 = t5^        self.t6 = t6^        self.t7 = t7^        self.t8 = t8^        self.t9 = t9^    }^^    @Instantiated public let hub: Instantiator<Hub>^    @Instantiated public let t0: Instantiator<T0>^    @Instantiated public let t1: Instantiator<T1>^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let t3: Instantiator<T3>^    @Instantiated public let t4: Instantiator<T4>^    @Instantiated public let t5: Instantiator<T5>^    @Instantiated public let t6: Instantiator<T6>^    @Instantiated public let t7: Instantiator<T7>^    @Instantiated public let t8: Instantiator<T8>^    @Instantiated public let t9: Instantiator<T9>^}
	C~~Chain10~Instantiable~public~270
	C~~Chain11~Instantiable~public~271
	C~~Chain12~Instantiable~public~272
	C~~Chain13~Instantiable~public~273
	C~~Chain14~Instantiable~public~274
	C~~Chain15~Instantiable~public~
	C~~Chain3~Instantiable~public~275
	C~~Chain4~Instantiable~public~276
	C~~Chain5~Instantiable~public~277
	C~~Chain6~Instantiable~public~278
	C~~Chain7~Instantiable~public~279
	C~~Chain8~Instantiable~public~280
	C~~Chain9~Instantiable~public~281
	R~@Instantiable^public struct Own4x0: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Own4x1: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Own5x0: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Own5x1: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Own6x0: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Own6x1: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Own7x0: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Own7x1: Instantiable {^    public init() {}^}
	R~@Instantiable(generateMock: true)^public struct Screen4: Instantiable {^    public init(shared: Shared, own4x0: Own4x0, own4x1: Own4x1) {^        self.shared = shared^        self.own4x0 = own4x0^        self.own4x1 = own4x1^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let own4x0: Own4x0^    @Instantiated public let own4x1: Own4x1^}
	R~@Instantiable(generateMock: true)^public struct Screen5: Instantiable {^    public init(shared: Shared, own5x0: Own5x0, own5x1: Own5x1) {^        self.shared = shared^        self.own5x0 = own5x0^        self.own5x1 = own5x1^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let own5x0: Own5x0^    @Instantiated public let own5x1: Own5x1^}
	R~@Instantiable(generateMock: true)^public struct Screen6: Instantiable {^    public init(shared: Shared, own6x0: Own6x0, own6x1: Own6x1) {^        self.shared = shared^        self.own6x0 = own6x0^        self.own6x1 = own6x1^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let own6x0: Own6x0^    @Instantiated public let own6x1: Own6x1^}
	R~@Instantiable(generateMock: true)^public struct Screen7: Instantiable {^    public init(shared: Shared, own7x0: Own7x0, own7x1: Own7x1) {^        self.shared = shared^        self.own7x0 = own7x0^        self.own7x1 = own7x1^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let own7x0: Own7x0^    @Instantiated public let own7x1: Own7x1^}
	R~@Instantiable^public struct Own8x0: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Own8x1: Instantiable {^    public init() {}^}
	R~@Instantiable(generateMock: true)^public struct Screen8: Instantiable {^    public init(shared: Shared, own8x0: Own8x0, own8x1: Own8x1) {^        self.shared = shared^        self.own8x0 = own8x0^        self.own8x1 = own8x1^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let own8x0: Own8x0^    @Instantiated public let own8x1: Own8x1^}
	C~~Chain0~Instantiable~public~41,106
	C~~Chain1~Instantiable~public~42,106
	C~~Chain10~Instantiable~public~270,106
	C~~Chain11~Instantiable~public~271,106
	C~~Chain12~Instantiable~public~272,106
	C~~Chain13~Instantiable~public~273,106
	C~~Chain14~Instantiable~public~274,106
	C~~Chain15~Instantiable~public~106
	C~~Chain2~Instantiable~public~43,106
	C~~Chain3~Instantiable~public~275,106
	C~~Chain4~Instantiable~public~276,106
	C~~Chain5~Instantiable~public~277,106
	C~~Chain6~Instantiable~public~278,106
	C~~Chain7~Instantiable~public~279,106
	C~~Chain8~Instantiable~public~280,106
	C~~Chain9~Instantiable~public~281,106
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(shared: Shared, theme: Theme, own0x0: Own0x0, own0x1: Own0x1) {^        self.shared = shared^        self.theme = theme^        self.own0x0 = own0x0^        self.own0x1 = own0x1^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let theme: Theme^    @Instantiated public let own0x0: Own0x0^    @Instantiated public let own0x1: Own0x1^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(shared: Shared, theme: Theme, own1x0: Own1x0, own1x1: Own1x1) {^        self.shared = shared^        self.theme = theme^        self.own1x0 = own1x0^        self.own1x1 = own1x1^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let theme: Theme^    @Instantiated public let own1x0: Own1x0^    @Instantiated public let own1x1: Own1x1^}
	R~@Instantiable^public struct ThemeReader: Instantiable {^    public init(theme: Theme?) {^        self.theme = theme^    }^^    @Received(onlyIfAvailable: true) public let theme: Theme?^}
	R~@Instantiable(generateMock: true)^public struct Screen2: Instantiable {^    public init(shared: Shared, theme: Theme, own2x0: Own2x0, own2x1: Own2x1) {^        self.shared = shared^        self.theme = theme^        self.own2x0 = own2x0^        self.own2x1 = own2x1^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let theme: Theme^    @Instantiated public let own2x0: Own2x0^    @Instantiated public let own2x1: Own2x1^}
	R~@Instantiable(generateMock: true)^public struct Screen3: Instantiable {^    public init(shared: Shared, theme: Theme, own3x0: Own3x0, own3x1: Own3x1) {^        self.shared = shared^        self.theme = theme^        self.own3x0 = own3x0^        self.own3x1 = own3x1^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let theme: Theme^    @Instantiated public let own3x0: Own3x0^    @Instantiated public let own3x1: Own3x1^}
	R~@Instantiable(generateMock: true)^public struct Screen4: Instantiable {^    public init(shared: Shared, theme: Theme, own4x0: Own4x0, own4x1: Own4x1) {^        self.shared = shared^        self.theme = theme^        self.own4x0 = own4x0^        self.own4x1 = own4x1^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let theme: Theme^    @Instantiated public let own4x0: Own4x0^    @Instantiated public let own4x1: Own4x1^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(wrapper0: Wrapper0, theme: Theme, own0x0: Own0x0, own0x1: Own0x1) {^        self.wrapper0 = wrapper0^        self.theme = theme^        self.own0x0 = own0x0^        self.own0x1 = own0x1^    }^^    @Received public let wrapper0: Wrapper0^    @Instantiated public let theme: Theme^    @Instantiated public let own0x0: Own0x0^    @Instantiated public let own0x1: Own0x1^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(wrapper1: Wrapper1, theme: Theme, own1x0: Own1x0, own1x1: Own1x1) {^        self.wrapper1 = wrapper1^        self.theme = theme^        self.own1x0 = own1x0^        self.own1x1 = own1x1^    }^^    @Received public let wrapper1: Wrapper1^    @Instantiated public let theme: Theme^    @Instantiated public let own1x0: Own1x0^    @Instantiated public let own1x1: Own1x1^}
	R~@Instantiable^public struct Wrapper0: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^}
	R~@Instantiable^public struct Wrapper1: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^}
	R~@Instantiable(generateMock: true)^public struct Screen2: Instantiable {^    public init(wrapper2: Wrapper2, theme: Theme, own2x0: Own2x0, own2x1: Own2x1) {^        self.wrapper2 = wrapper2^        self.theme = theme^        self.own2x0 = own2x0^        self.own2x1 = own2x1^    }^^    @Received public let wrapper2: Wrapper2^    @Instantiated public let theme: Theme^    @Instantiated public let own2x0: Own2x0^    @Instantiated public let own2x1: Own2x1^}
	R~@Instantiable^public struct Wrapper2: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^}
	C~~Chain15~Instantiable~public~282,106
	R~@Instantiable^public struct Other: Instantiable {^    public init(otherChain0: OtherChain0) {^        self.otherChain0 = otherChain0^    }^^    @Instantiated public let otherChain0: OtherChain0^}
	C~~OtherChain0~Instantiable~public~283
	C~~OtherChain1~Instantiable~public~284
	C~~OtherChain2~Instantiable~public~285
	C~~OtherChain3~Instantiable~public~
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(shared: Shared, other: Other, own0x0: Own0x0, own0x1: Own0x1) {^        self.shared = shared^        self.other = other^        self.own0x0 = own0x0^        self.own0x1 = own0x1^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let other: Other^    @Instantiated public let own0x0: Own0x0^    @Instantiated public let own0x1: Own0x1^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(shared: Shared, other: Other, own1x0: Own1x0, own1x1: Own1x1) {^        self.shared = shared^        self.other = other^        self.own1x0 = own1x0^        self.own1x1 = own1x1^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let other: Other^    @Instantiated public let own1x0: Own1x0^    @Instantiated public let own1x1: Own1x1^}
	C~~OtherChain10~Instantiable~public~286
	C~~OtherChain11~Instantiable~public~287
	C~~OtherChain12~Instantiable~public~288
	C~~OtherChain13~Instantiable~public~289
	C~~OtherChain14~Instantiable~public~290
	C~~OtherChain15~Instantiable~public~
	C~~OtherChain3~Instantiable~public~291
	C~~OtherChain4~Instantiable~public~292
	C~~OtherChain5~Instantiable~public~293
	C~~OtherChain6~Instantiable~public~294
	C~~OtherChain7~Instantiable~public~295
	C~~OtherChain8~Instantiable~public~296
	C~~OtherChain9~Instantiable~public~297
	R~@Instantiable(generateMock: true)^public struct Screen2: Instantiable {^    public init(shared: Shared, other: Other, own2x0: Own2x0, own2x1: Own2x1) {^        self.shared = shared^        self.other = other^        self.own2x0 = own2x0^        self.own2x1 = own2x1^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let other: Other^    @Instantiated public let own2x0: Own2x0^    @Instantiated public let own2x1: Own2x1^}
	R~@Instantiable(generateMock: true)^public struct Screen3: Instantiable {^    public init(shared: Shared, other: Other, own3x0: Own3x0, own3x1: Own3x1) {^        self.shared = shared^        self.other = other^        self.own3x0 = own3x0^        self.own3x1 = own3x1^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let other: Other^    @Instantiated public let own3x0: Own3x0^    @Instantiated public let own3x1: Own3x1^}
	R~@Instantiable(generateMock: true)^public struct Screen4: Instantiable {^    public init(shared: Shared, other: Other, own4x0: Own4x0, own4x1: Own4x1) {^        self.shared = shared^        self.other = other^        self.own4x0 = own4x0^        self.own4x1 = own4x1^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let other: Other^    @Instantiated public let own4x0: Own4x0^    @Instantiated public let own4x1: Own4x1^}
	R~@Instantiable^public struct Shared: Instantiable {^    public init(link1: Link1) {^        self.link1 = link1^    }^^    @Instantiated public let link1: Link1^}
	R~@Instantiable^public struct Link3: Instantiable {^    public init(link4: Link4) {^        self.link4 = link4^    }^^    @Instantiated public let link4: Link4^}
	R~@Instantiable^public struct Link4: Instantiable {^    public init() {^    }^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(logger: Logger, panel: Panel) {^        self.logger = logger^        self.panel = panel^    }^^    @Instantiated public let logger: Logger^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: .public)^public struct DeltaScreen: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct GammaScreen: Instantiable {^    public init(clock: Clock, panel: Panel) {^        self.clock = clock^        self.panel = panel^    }^^    @Received public let clock: Clock^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct Dial: Instantiable {^    public init(gadget: Gadget) {^        self.gadget = gadget^    }^^    @Instantiated public let gadget: Gadget^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(meter: Meter, dial: Dial) {^        self.meter = meter^        self.dial = dial^    }^^    @Instantiated public let meter: Meter^    @Instantiated public let dial: Dial^}
	R~@Instantiable^public struct Meter: Instantiable {^    public init(gadget: Gadget, tracker: Tracker?) {^        self.gadget = gadget^        self.tracker = tracker^    }^^    @Instantiated public let gadget: Gadget^    @Instantiated(onlyIfAvailable: true) public let tracker: Tracker?^}
	R~public struct Tracker {}
	R~@Instantiable^public struct Widget: Instantiable {^    public init() {}^}
	R~@Instantiable(generateMock: true)^public struct Screen4: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^}
	R~@Instantiable(generateMock: true)^public struct Screen5: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^}
	R~@Instantiable(generateMock: true)^public struct Screen6: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^}
	R~@Instantiable(generateMock: true)^public struct Screen7: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(store: Store) {^        self.store = store^    }^^    @Instantiated public let store: Store^}
	R~@Instantiable^public actor Store: Instantiable {^    public init(gauge: Gauge) {^        self.gauge = gauge^    }^^    @Instantiated let gauge: Gauge^}
	R~@Instantiable(generateMock: true)^public actor AlphaScreen: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated let panel: Panel^}
	R~@Instantiable^public struct Section: Instantiable {^    public init(gauge: Gauge) {^        self.gauge = gauge^    }^^    @Instantiated public let gauge: Gauge^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(store: Store, gaugeBuilder: SendableInstantiator<Gauge>) {^        self.store = store^        self.gaugeBuilder = gaugeBuilder^    }^^    @Instantiated public let store: Store^    @Instantiated public let gaugeBuilder: SendableInstantiator<Gauge>^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(store: Store, gaugeBuilder: SendableInstantiator<Gauge>) {^        self.store = store^        self.gaugeBuilder = gaugeBuilder^    }^^    @Instantiated public let store: Store^    @Instantiated public let gaugeBuilder: SendableInstantiator<Gauge>^}
	R~@Instantiable^public actor Store: Instantiable {^    public init() {^    }
	R~}
	R~@Instantiable^public struct Link3: Instantiable {^    public init() {^    }^}
	C~~Ring1~Instantiable~public~298
	C~~Ring0~Instantiable~public~299
	C~~Ring2~Instantiable~public~46,92
	R~@Instantiable^public struct Holder: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Link1: Instantiable {^    public init(link2: Link2, gadget1: Gadget1) {^        self.link2 = link2^        self.gadget1 = gadget1^    }^^    @Instantiated public let link2: Link2^^    @Instantiated public let gadget1: Gadget1^}
	R~@Instantiable^public struct Link2: Instantiable {^    public init(gadget2: Gadget2) {^        self.gadget2 = gadget2^    }^^    @Instantiated public let gadget2: Gadget2^}
	R~public struct Gadget1 {}
	R~public struct Gadget2 {}
	R~@Instantiable^public struct Link2: Instantiable {^    public init(gadgetA: GadgetA, gadgetB: GadgetB) {^        self.gadgetA = gadgetA^        self.gadgetB = gadgetB^    }^^    @Instantiated public let gadgetA: GadgetA^^    @Instantiated public let gadgetB: GadgetB^}
	R~public struct GadgetA {}
	R~public struct GadgetB {}
	R~@Instantiable^public struct Link4: Instantiable {^    public init(gadgetA: GadgetA, gadgetB: GadgetB) {^        self.gadgetA = gadgetA^        self.gadgetB = gadgetB^    }^^    @Instantiated public let gadgetA: GadgetA^^    @Instantiated public let gadgetB: GadgetB^}
	R~@Instantiable^public struct Link2: Instantiable {^    public init(link3: Link3, gadget2: Gadget2) {^        self.link3 = link3^        self.gadget2 = gadget2^    }^^    @Instantiated public let link3: Link3^^    @Instantiated public let gadget2: Gadget2^}
	R~@Instantiable^public struct Link3: Instantiable {^    public init(link4: Link4, gadget3: Gadget3) {^        self.link4 = link4^        self.gadget3 = gadget3^    }^^    @Instantiated public let link4: Link4^^    @Instantiated public let gadget3: Gadget3^}
	R~@Instantiable^public struct Link4: Instantiable {^    public init(gadget4: Gadget4) {^        self.gadget4 = gadget4^    }^^    @Instantiated public let gadget4: Gadget4^}
	R~public struct Gadget3 {}
	R~public struct Gadget4 {}
	R~@Instantiable^public struct Link4: Instantiable {^    public init(link5: Link5) {^        self.link5 = link5^    }^^    @Instantiated public let link5: Link5^}
	R~@Instantiable^public struct Link5: Instantiable {^    public init(link6: Link6) {^        self.link6 = link6^    }^^    @Instantiated public let link6: Link6^}
	R~@Instantiable^public struct Link6: Instantiable {^    public init(link7: Link7) {^        self.link7 = link7^    }^^    @Instantiated public let link7: Link7^}
	R~@Instantiable^public struct Link7: Instantiable {^    public init(link8: Link8) {^        self.link8 = link8^    }^^    @Instantiated public let link8: Link8^}
	R~@Instantiable^public struct Link8: Instantiable {^    public init(gadgetA: GadgetA, gadgetB: GadgetB) {^        self.gadgetA = gadgetA^        self.gadgetB = gadgetB^    }^^    @Instantiated public let gadgetA: GadgetA^^    @Instantiated public let gadgetB: GadgetB^}
	R~@Instantiable^public struct Link4: Instantiable {^    public init(link5: Link5, gadget4: Gadget4) {^        self.link5 = link5^        self.gadget4 = gadget4^    }^^    @Instantiated public let link5: Link5^^    @Instantiated public let gadget4: Gadget4^}
	R~@Instantiable^public struct Link5: Instantiable {^    public init(link6: Link6, gadget5: Gadget5) {^        self.link6 = link6^        self.gadget5 = gadget5^    }^^    @Instantiated public let link6: Link6^^    @Instantiated public let gadget5: Gadget5^}
	R~@Instantiable^public struct Link6: Instantiable {^    public init(link7: Link7, gadget6: Gadget6) {^        self.link7 = link7^        self.gadget6 = gadget6^    }^^    @Instantiated public let link7: Link7^^    @Instantiated public let gadget6: Gadget6^}
	R~@Instantiable^public struct Link7: Instantiable {^    public init(link8: Link8, gadget7: Gadget7) {^        self.link8 = link8^        self.gadget7 = gadget7^    }^^    @Instantiated public let link8: Link8^^    @Instantiated public let gadget7: Gadget7^}
	R~@Instantiable^public struct Link8: Instantiable {^    public init(gadget8: Gadget8) {^        self.gadget8 = gadget8^    }^^    @Instantiated public let gadget8: Gadget8^}
	R~public struct Gadget5 {}
	R~public struct Gadget6 {}
	R~public struct Gadget7 {}
	R~public struct Gadget8 {}
	R~@Instantiable^public struct Level4: Instantiable {^    public init(worker: any Working4) {^        self.worker = worker^    }^^    @Instantiated(fulfilledByType: "CoreWorker4") public let worker: any Working4^}
	R~@Instantiable^public struct Link8: Instantiable {^    public init() {^    }^}
	R~@Instantiable^public struct Link2: Instantiable {^    public init() {^    }^}
	R~@Instantiable^public struct Meter: Instantiable {^    public init(gadget: Gadget) {^        self.gadget = gadget^    }^^    @Instantiated public let gadget: Gadget^}
	R~@Instantiable^public struct Page: Instantiable {^    public init(sectionBuilder: Instantiator<Section>, meter: Meter) {^        self.sectionBuilder = sectionBuilder^        self.meter = meter^    }^^    @Instantiated public let sectionBuilder: Instantiator<Section>^    @Instantiated public let meter: Meter^}
	R~@Instantiable^public struct Section: Instantiable {^    public init(pageBuilder: Instantiator<Page>, gadget: Widget) {^        self.pageBuilder = pageBuilder^        self.gadget = gadget^    }^^    @Instantiated public let pageBuilder: Instantiator<Page>^    @Instantiated public let gadget: Widget^}
	R~@Instantiable(generateMock: true)^public struct Dashboard: Instantiable {^    public init(detailBuilder: Instantiator<Detail>) {^        self.detailBuilder = detailBuilder^    }^^    @Instantiated public let detailBuilder: Instantiator<Detail>^}
	R~@Instantiable^public struct Detail: Instantiable {^    public init(dashboardBuilder: Instantiator<Dashboard>) {^        self.dashboardBuilder = dashboardBuilder^    }^^    @Instantiated public let dashboardBuilder: Instantiator<Dashboard>^}
	R~@Instantiable^public struct Icon: Instantiable {^    public init() {}^}
	R~@Instantiable(generateMock: true)^public struct Sidebar: Instantiable {^    public init(icon: Icon) {^        self.icon = icon^    }^^    @Instantiated public let icon: Icon^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    let logger: Int^    public init(panel: Panel, logger: Int = 0) {^        self.logger = logger^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    let logger: Int^    public init(panel: Panel, logger: Int = 0) {^        self.logger = logger^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct Consumer: Instantiable {^    public init(logger: Logger) {^        self.logger = logger^    }^^    @Received public let logger: Logger^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(service: Service, section: Section) {^        self.service = service^        self.section = section^    }^^    @Received public let service: Service^    @Instantiated public let section: Section^}
	R~@Instantiable^public struct Section: Instantiable {^    public init(service: any Service) {^        self.service = service^    }^^    @Received public let service: any Service^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(x: LazilyInstantiated<Clock>) {^        self.x = x^    }^^    @Instantiated public let x: LazilyInstantiated<Clock>^}
	R~@Instantiable^public struct Section: Instantiable {^    public init(x: Clock, holder: Holder) {^        self.x = x^        self.holder = holder^    }^^    @Instantiated public let x: Clock^    @Instantiated public let holder: Holder^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(gadget: Widget, meter: Meter, dial: Dial) {^        self.gadget = gadget^        self.meter = meter^        self.dial = dial^    }^^    @Instantiated public let gadget: Widget^    @Instantiated public let meter: Meter^    @Instantiated public let dial: Dial^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(gadget_Gadget: Widget, meter: Meter, dial: Dial) {^        self.gadget_Gadget = gadget_Gadget^        self.meter = meter^        self.dial = dial^    }^^    @Instantiated public let gadget_Gadget: Widget^    @Instantiated public let meter: Meter^    @Instantiated public let dial: Dial^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(gadget: Widget, section: Section) {^        self.gadget = gadget^        self.section = section^    }^^    @Instantiated public let gadget: Widget^    @Instantiated public let section: Section^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(store: SessionStore) {^        self.store = store^    }^^    @Instantiated public let store: SessionStore^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(store: SessionStore) {^        self.store = store^    }^^    @Instantiated public let store: SessionStore^}
	R~public protocol Missing {}
	R~@Instantiable^public struct Child: Instantiable {^    public init(missing: Missing?) {^        self.missing = missing^    }^^    @Instantiated(onlyIfAvailable: true) public let missing: Missing?^}
	R~public protocol Absent {}
	R~@Instantiable^public struct OtherChild: Instantiable {^    public init(missing: Absent?) {^        self.missing = missing^    }^^    @Instantiated(onlyIfAvailable: true) public let missing: Absent?^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(child: Child, other: OtherChild) {^        self.child = child^        self.other = other^    }^^    @Instantiated public let child: Child^    @Instantiated public let other: OtherChild^}
	R~@Instantiable(generateMock: true)^public struct Screen: Instantiable {^    public init(root: Root) {^        self.root = root^    }^^    @Instantiated public let root: Root^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(child: Child) {^        self.child = child^    }^^    @Instantiated public let child: Child^}
	R~@Instantiable^public struct Badge: Instantiable {^    public init(session: LazilyInstantiated<Session>?) {^        self.session = session^    }^^    @Received(onlyIfAvailable: true) public let session: LazilyInstantiated<Session>?^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(session: LazilyInstantiated<Session>, badge: Badge) {^        self.session = session^        self.badge = badge^    }^^    @Instantiated public let session: LazilyInstantiated<Session>^    @Instantiated public let badge: Badge^}
	R~@Instantiable^public struct Consumer: Instantiable {^    public init(name: Name?) {^        self.name = name^    }^^    @Received(onlyIfAvailable: true) public let name: Name?^}
	R~@Instantiable^public struct Consumer: Instantiable {^    public init(source: Service) {^        self.source = source^    }^^    @Received(fulfilledByDependencyNamed: "service", ofType: Service.self) public let source: Service^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(service: Service, consumer: Consumer) {^        self.service = service^        self.consumer = consumer^    }^^    @Instantiated public let service: Service^    @Instantiated public let consumer: Consumer^}
	R~@Instantiable^public struct Consumer: Instantiable {^    public init(name: Name) {^        self.name = name^    }^^    @Received public let name: Name^}
	R~@Instantiable^public struct Third: Instantiable {^    public init() {}^}
	C~generateMock: true~Root1~Instantiable~public~300
	C~generateMock: true~Root1~Instantiable~public~301
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~34
	C~~Store~Instantiable~public~82
	C~generateMock: true~Cache~Instantiable~public~
	R~@Instantiable^public struct Hub: Instantiable {^    public init(spokeBuilder: Instantiator<Spoke>) {^        self.spokeBuilder = spokeBuilder^    }^^    @Instantiated public let spokeBuilder: Instantiator<Spoke>^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(hub: Hub, shared: Shared) {^        self.hub = hub^        self.shared = shared^    }^^    @Instantiated public let hub: Hub^    @Instantiated public let shared: Shared^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(hub: Hub, shared: Shared) {^        self.hub = hub^        self.shared = shared^    }^^    @Instantiated public let hub: Hub^    @Instantiated public let shared: Shared^}
	R~@Instantiable^public struct Spoke: Instantiable {^    public init(hubBuilder: Instantiator<Hub>, spokeLink: Chain3) {^        self.hubBuilder = hubBuilder^        self.spokeLink = spokeLink^    }^^    @Instantiated public let hubBuilder: Instantiator<Hub>^    @Instantiated public let spokeLink: Chain3^}
	R~@Instantiable^public struct Chain0: Instantiable {^    public init(left: Left, right: Right) {^        self.left = left^        self.right = right^    }^^    @Instantiated public let left: Left^    @Instantiated public let right: Right^}
	R~@Instantiable^public struct Left: Instantiable {^    public init(engine: Engine) {^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct Right: Instantiable {^    public init(engine: Engine) {^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^}
	R~@Instantiable^public struct Shared: Instantiable {^    public init(engine: EngineLog, chain0: Chain0) {^        self.engine = engine^        self.chain0 = chain0^    }^^    @Instantiated public let engine: EngineLog^    @Instantiated public let chain0: Chain0^}
	R~@Instantiable(generateMock: true)^public struct Root2: Instantiable {^    public init(screen: Screen) {^        self.screen = screen^    }^^    @Instantiated public let screen: Screen^}
	R~@Instantiable(generateMock: true)^public struct Root3: Instantiable {^    public init(screen: Screen) {^        self.screen = screen^    }^^    @Instantiated public let screen: Screen^}
	R~@Instantiable(generateMock: true)^public struct Root4: Instantiable {^    public init(screen: Screen) {^        self.screen = screen^    }^^    @Instantiated public let screen: Screen^}
	R~@Instantiable(generateMock: true)^public struct Root5: Instantiable {^    public init(screen: Screen) {^        self.screen = screen^    }^^    @Instantiated public let screen: Screen^}
	R~@Instantiable(generateMock: true)^public struct Root6: Instantiable {^    public init(screen: Screen) {^        self.screen = screen^    }^^    @Instantiated public let screen: Screen^}
	R~@Instantiable(generateMock: true)^public struct Root7: Instantiable {^    public init(screen: Screen) {^        self.screen = screen^    }^^    @Instantiated public let screen: Screen^}
	R~@Instantiable(generateMock: true)^public struct Link0: Instantiable {^    public init(link1: Link1) {^        self.link1 = link1^    }^^    @Instantiated public let link1: Link1^}
	R~@Instantiable(generateMock: true)^public struct Link1: Instantiable {^    public init(link2: Link2) {^        self.link2 = link2^    }^^    @Instantiated public let link2: Link2^}
	R~@Instantiable(generateMock: true)^public struct Link2: Instantiable {^    public init(link3: Link3) {^        self.link3 = link3^    }^^    @Instantiated public let link3: Link3^}
	R~@Instantiable(generateMock: true)^public struct Link3: Instantiable {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(screen: Screen) {^        self.screen = screen^    }^^    @Instantiated public let screen: Screen^}
	R~@Instantiable^public struct Screen: Instantiable {^    public init(link0: Link0) {^        self.link0 = link0^    }^^    @Instantiated public let link0: Link0^}
	R~@Instantiable(generateMock: true)^public struct Link3: Instantiable {^    public init(link4: Link4) {^        self.link4 = link4^    }^^    @Instantiated public let link4: Link4^}
	R~@Instantiable(generateMock: true)^public struct Link4: Instantiable {^    public init(link5: Link5) {^        self.link5 = link5^    }^^    @Instantiated public let link5: Link5^}
	R~@Instantiable(generateMock: true)^public struct Link5: Instantiable {^    public init(link6: Link6) {^        self.link6 = link6^    }^^    @Instantiated public let link6: Link6^}
	R~@Instantiable(generateMock: true)^public struct Link6: Instantiable {^    public init(link7: Link7) {^        self.link7 = link7^    }^^    @Instantiated public let link7: Link7^}
	R~@Instantiable(generateMock: true)^public struct Link7: Instantiable {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable(generateMock: true)^public struct Link10: Instantiable {^    public init(link11: Link11) {^        self.link11 = link11^    }^^    @Instantiated public let link11: Link11^}
	R~@Instantiable(generateMock: true)^public struct Link11: Instantiable {^    public init(link12: Link12) {^        self.link12 = link12^    }^^    @Instantiated public let link12: Link12^}
	R~@Instantiable(generateMock: true)^public struct Link12: Instantiable {^    public init(link13: Link13) {^        self.link13 = link13^    }^^    @Instantiated public let link13: Link13^}
	R~@Instantiable(generateMock: true)^public struct Link13: Instantiable {^    public init(link14: Link14) {^        self.link14 = link14^    }^^    @Instantiated public let link14: Link14^}
	R~@Instantiable(generateMock: true)^public struct Link14: Instantiable {^    public init(link15: Link15) {^        self.link15 = link15^    }^^    @Instantiated public let link15: Link15^}
	R~@Instantiable(generateMock: true)^public struct Link15: Instantiable {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable(generateMock: true)^public struct Link7: Instantiable {^    public init(link8: Link8) {^        self.link8 = link8^    }^^    @Instantiated public let link8: Link8^}
	R~@Instantiable(generateMock: true)^public struct Link8: Instantiable {^    public init(link9: Link9) {^        self.link9 = link9^    }^^    @Instantiated public let link9: Link9^}
	R~@Instantiable(generateMock: true)^public struct Link9: Instantiable {^    public init(link10: Link10) {^        self.link10 = link10^    }^^    @Instantiated public let link10: Link10^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(screen1: Screen1, leaf0: Leaf0) {^        self.screen1 = screen1^        self.leaf0 = leaf0^    }^^    @Instantiated public let screen1: Screen1^    @Instantiated public let leaf0: Leaf0^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(screen2: Screen2, leaf1: Leaf1) {^        self.screen2 = screen2^        self.leaf1 = leaf1^    }^^    @Instantiated public let screen2: Screen2^    @Instantiated public let leaf1: Leaf1^}
	R~@Instantiable(generateMock: true)^public struct Screen2: Instantiable {^    public init(screen3: Screen3, leaf2: Leaf2) {^        self.screen3 = screen3^        self.leaf2 = leaf2^    }^^    @Instantiated public let screen3: Screen3^    @Instantiated public let leaf2: Leaf2^}
	R~@Instantiable(generateMock: true)^public struct Screen3: Instantiable {^    public init(leaf3: Leaf3) {^        self.leaf3 = leaf3^    }^^    @Instantiated public let leaf3: Leaf3^}
	R~@Instantiable^public struct Leaf5: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Leaf6: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Leaf7: Instantiable {^    public init() {}^}
	R~@Instantiable(generateMock: true)^public struct Screen3: Instantiable {^    public init(screen4: Screen4, leaf3: Leaf3) {^        self.screen4 = screen4^        self.leaf3 = leaf3^    }^^    @Instantiated public let screen4: Screen4^    @Instantiated public let leaf3: Leaf3^}
	R~@Instantiable(generateMock: true)^public struct Screen4: Instantiable {^    public init(screen5: Screen5, leaf4: Leaf4) {^        self.screen5 = screen5^        self.leaf4 = leaf4^    }^^    @Instantiated public let screen5: Screen5^    @Instantiated public let leaf4: Leaf4^}
	R~@Instantiable(generateMock: true)^public struct Screen5: Instantiable {^    public init(screen6: Screen6, leaf5: Leaf5) {^        self.screen6 = screen6^        self.leaf5 = leaf5^    }^^    @Instantiated public let screen6: Screen6^    @Instantiated public let leaf5: Leaf5^}
	R~@Instantiable(generateMock: true)^public struct Screen6: Instantiable {^    public init(screen7: Screen7, leaf6: Leaf6) {^        self.screen7 = screen7^        self.leaf6 = leaf6^    }^^    @Instantiated public let screen7: Screen7^    @Instantiated public let leaf6: Leaf6^}
	R~@Instantiable(generateMock: true)^public struct Screen7: Instantiable {^    public init(leaf7: Leaf7) {^        self.leaf7 = leaf7^    }^^    @Instantiated public let leaf7: Leaf7^}
	R~@Instantiable^public struct Leaf10: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Leaf11: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Leaf12: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Leaf13: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Leaf14: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Leaf15: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Leaf8: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Leaf9: Instantiable {^    public init() {}^}
	R~@Instantiable(generateMock: true)^public struct Screen10: Instantiable {^    public init(screen11: Screen11, leaf10: Leaf10) {^        self.screen11 = screen11^        self.leaf10 = leaf10^    }^^    @Instantiated public let screen11: Screen11^    @Instantiated public let leaf10: Leaf10^}
	R~@Instantiable(generateMock: true)^public struct Screen11: Instantiable {^    public init(screen12: Screen12, leaf11: Leaf11) {^        self.screen12 = screen12^        self.leaf11 = leaf11^    }^^    @Instantiated public let screen12: Screen12^    @Instantiated public let leaf11: Leaf11^}
	R~@Instantiable(generateMock: true)^public struct Screen12: Instantiable {^    public init(screen13: Screen13, leaf12: Leaf12) {^        self.screen13 = screen13^        self.leaf12 = leaf12^    }^^    @Instantiated public let screen13: Screen13^    @Instantiated public let leaf12: Leaf12^}
	R~@Instantiable(generateMock: true)^public struct Screen13: Instantiable {^    public init(screen14: Screen14, leaf13: Leaf13) {^        self.screen14 = screen14^        self.leaf13 = leaf13^    }^^    @Instantiated public let screen14: Screen14^    @Instantiated public let leaf13: Leaf13^}
	R~@Instantiable(generateMock: true)^public struct Screen14: Instantiable {^    public init(screen15: Screen15, leaf14: Leaf14) {^        self.screen15 = screen15^        self.leaf14 = leaf14^    }^^    @Instantiated public let screen15: Screen15^    @Instantiated public let leaf14: Leaf14^}
	R~@Instantiable(generateMock: true)^public struct Screen15: Instantiable {^    public init(leaf15: Leaf15) {^        self.leaf15 = leaf15^    }^^    @Instantiated public let leaf15: Leaf15^}
	R~@Instantiable(generateMock: true)^public struct Screen7: Instantiable {^    public init(screen8: Screen8, leaf7: Leaf7) {^        self.screen8 = screen8^        self.leaf7 = leaf7^    }^^    @Instantiated public let screen8: Screen8^    @Instantiated public let leaf7: Leaf7^}
	R~@Instantiable(generateMock: true)^public struct Screen8: Instantiable {^    public init(screen9: Screen9, leaf8: Leaf8) {^        self.screen9 = screen9^        self.leaf8 = leaf8^    }^^    @Instantiated public let screen9: Screen9^    @Instantiated public let leaf8: Leaf8^}
	R~@Instantiable(generateMock: true)^public struct Screen9: Instantiable {^    public init(screen10: Screen10, leaf9: Leaf9) {^        self.screen10 = screen10^        self.leaf9 = leaf9^    }^^    @Instantiated public let screen10: Screen10^    @Instantiated public let leaf9: Leaf9^}
	R~@Instantiable^public struct Link4: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Link8: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Link10: Instantiable {^    public init(link11: Link11) {^        self.link11 = link11^    }^^    @Instantiated public let link11: Link11^}
	R~@Instantiable^public struct Link11: Instantiable {^    public init(link12: Link12) {^        self.link12 = link12^    }^^    @Instantiated public let link12: Link12^}
	R~@Instantiable^public struct Link12: Instantiable {^    public init(link13: Link13) {^        self.link13 = link13^    }^^    @Instantiated public let link13: Link13^}
	R~@Instantiable^public struct Link13: Instantiable {^    public init(link14: Link14) {^        self.link14 = link14^    }^^    @Instantiated public let link14: Link14^}
	R~@Instantiable^public struct Link14: Instantiable {^    public init(link15: Link15) {^        self.link15 = link15^    }^^    @Instantiated public let link15: Link15^}
	R~@Instantiable^public struct Link15: Instantiable {^    public init(link16: Link16) {^        self.link16 = link16^    }^^    @Instantiated public let link16: Link16^}
	R~@Instantiable^public struct Link16: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Link8: Instantiable {^    public init(link9: Link9) {^        self.link9 = link9^    }^^    @Instantiated public let link9: Link9^}
	R~@Instantiable^public struct Link9: Instantiable {^    public init(link10: Link10) {^        self.link10 = link10^    }^^    @Instantiated public let link10: Link10^}
	R~@Instantiable(generateMock: true)^public struct Screen10: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^}
	R~@Instantiable(generateMock: true)^public struct Screen11: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^}
	R~@Instantiable(generateMock: true)^public struct Screen12: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^}
	R~@Instantiable(generateMock: true)^public struct Screen13: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^}
	R~@Instantiable(generateMock: true)^public struct Screen14: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^}
	R~@Instantiable(generateMock: true)^public struct Screen15: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^}
	R~@Instantiable(generateMock: true)^public struct Screen8: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^}
	R~@Instantiable(generateMock: true)^public struct Screen9: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^}
	R~@Instantiable^public struct Hub0: Instantiable {^    public init(link: Link0) {^        self.link = link^    }^^    @Instantiated public let link: Link0^}
	R~@Instantiable^public struct Hub1: Instantiable {^    public init(link: Link1) {^        self.link = link^    }^^    @Instantiated public let link: Link1^}
	R~@Instantiable^public struct Link0: Instantiable {^    public init(tail: Tail0) {^        self.tail = tail^    }^^    @Instantiated public let tail: Tail0^}
	R~@Instantiable^public struct Link1: Instantiable {^    public init(tail: Tail1) {^        self.tail = tail^    }^^    @Instantiated public let tail: Tail1^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(hub: Hub0) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub0^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(hub: Hub0) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub0^}
	R~@Instantiable(generateMock: true)^public struct Screen2: Instantiable {^    public init(hub: Hub1) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub1^}
	R~@Instantiable(generateMock: true)^public struct Screen3: Instantiable {^    public init(hub: Hub1) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub1^}
	R~@Instantiable^public struct Tail0: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Tail1: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Hub2: Instantiable {^    public init(link: Link2) {^        self.link = link^    }^^    @Instantiated public let link: Link2^}
	R~@Instantiable^public struct Hub3: Instantiable {^    public init(link: Link3) {^        self.link = link^    }^^    @Instantiated public let link: Link3^}
	R~@Instantiable^public struct Link2: Instantiable {^    public init(tail: Tail2) {^        self.tail = tail^    }^^    @Instantiated public let tail: Tail2^}
	R~@Instantiable^public struct Link3: Instantiable {^    public init(tail: Tail3) {^        self.tail = tail^    }^^    @Instantiated public let tail: Tail3^}
	R~@Instantiable(generateMock: true)^public struct Screen4: Instantiable {^    public init(hub: Hub2) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub2^}
	R~@Instantiable(generateMock: true)^public struct Screen5: Instantiable {^    public init(hub: Hub2) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub2^}
	R~@Instantiable(generateMock: true)^public struct Screen6: Instantiable {^    public init(hub: Hub3) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub3^}
	R~@Instantiable(generateMock: true)^public struct Screen7: Instantiable {^    public init(hub: Hub3) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub3^}
	R~@Instantiable^public struct Tail2: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Tail3: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Hub4: Instantiable {^    public init(link: Link4) {^        self.link = link^    }^^    @Instantiated public let link: Link4^}
	R~@Instantiable^public struct Hub5: Instantiable {^    public init(link: Link5) {^        self.link = link^    }^^    @Instantiated public let link: Link5^}
	R~@Instantiable^public struct Hub6: Instantiable {^    public init(link: Link6) {^        self.link = link^    }^^    @Instantiated public let link: Link6^}
	R~@Instantiable^public struct Hub7: Instantiable {^    public init(link: Link7) {^        self.link = link^    }^^    @Instantiated public let link: Link7^}
	R~@Instantiable^public struct Link4: Instantiable {^    public init(tail: Tail4) {^        self.tail = tail^    }^^    @Instantiated public let tail: Tail4^}
	R~@Instantiable^public struct Link5: Instantiable {^    public init(tail: Tail5) {^        self.tail = tail^    }^^    @Instantiated public let tail: Tail5^}
	R~@Instantiable^public struct Link6: Instantiable {^    public init(tail: Tail6) {^        self.tail = tail^    }^^    @Instantiated public let tail: Tail6^}
	R~@Instantiable^public struct Link7: Instantiable {^    public init(tail: Tail7) {^        self.tail = tail^    }^^    @Instantiated public let tail: Tail7^}
	R~@Instantiable(generateMock: true)^public struct Screen10: Instantiable {^    public init(hub: Hub5) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub5^}
	R~@Instantiable(generateMock: true)^public struct Screen11: Instantiable {^    public init(hub: Hub5) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub5^}
	R~@Instantiable(generateMock: true)^public struct Screen12: Instantiable {^    public init(hub: Hub6) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub6^}
	R~@Instantiable(generateMock: true)^public struct Screen13: Instantiable {^    public init(hub: Hub6) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub6^}
	R~@Instantiable(generateMock: true)^public struct Screen14: Instantiable {^    public init(hub: Hub7) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub7^}
	R~@Instantiable(generateMock: true)^public struct Screen15: Instantiable {^    public init(hub: Hub7) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub7^}
	R~@Instantiable(generateMock: true)^public struct Screen8: Instantiable {^    public init(hub: Hub4) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub4^}
	R~@Instantiable(generateMock: true)^public struct Screen9: Instantiable {^    public init(hub: Hub4) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub4^}
	R~@Instantiable^public struct Tail4: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Tail5: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Tail6: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Tail7: Instantiable {^    public init() {}^}
	R~@Instantiable(generateMock: true)^public struct Alpha: Instantiable {^    public init(third: Gamma) {^        self.third = third^    }^^    @Instantiated public let third: Gamma^}
	R~@Instantiable(generateMock: true)^public struct Beta: Instantiable {^    public init(token: Token, fourth: Delta) {^        self.token = token^        self.fourth = fourth^    }^^    @Received public let token: Token^    @Instantiated public let fourth: Delta^}
	R~@Instantiable(generateMock: true)^public struct Delta: Instantiable {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable(generateMock: true)^public struct Gamma: Instantiable {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(first: Alpha, second: Beta) {^        self.first = first^        self.second = second^    }^^    @Instantiated public let first: Alpha^    @Instantiated public let second: Beta^}
	R~@Instantiable(generateMock: true)^public struct RootOne: Instantiable {^    public init(token: Token, hub: Hub) {^        self.token = token^        self.hub = hub^    }^^    @Instantiated public let token: Token^    @Instantiated public let hub: Hub^}
	R~@Instantiable(generateMock: true)^public struct RootTwo: Instantiable {^    public init(token: Token, hub: Hub) {^        self.token = token^        self.hub = hub^    }^^    @Instantiated public let token: Token^    @Instantiated public let hub: Hub^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(first: Qb, second: Qd) {^        self.first = first^        self.second = second^    }^^    @Instantiated public let first: Qb^    @Instantiated public let second: Qd^}
	R~@Instantiable(generateMock: true)^public struct Qa: Instantiable {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable(generateMock: true)^public struct Qb: Instantiable {^    public init(third: Qc) {^        self.third = third^    }^^    @Instantiated public let third: Qc^}
	R~@Instantiable(generateMock: true)^public struct Qc: Instantiable {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable(generateMock: true)^public struct Qd: Instantiable {^    public init(token: Token, fourth: Qa) {^        self.token = token^        self.fourth = fourth^    }^^    @Received public let token: Token^    @Instantiated public let fourth: Qa^}
	R~@Instantiable(generateMock: true)^public struct Qe: Instantiable {^    public init(token: Token, hub: Hub) {^        self.token = token^        self.hub = hub^    }^^    @Instantiated public let token: Token^    @Instantiated public let hub: Hub^}
	R~@Instantiable(generateMock: true)^public struct Qf: Instantiable {^    public init(token: Token, hub: Hub) {^        self.token = token^        self.hub = hub^    }^^    @Instantiated public let token: Token^    @Instantiated public let hub: Hub^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(first: Qe, second: Qb) {^        self.first = first^        self.second = second^    }^^    @Instantiated public let first: Qe^    @Instantiated public let second: Qb^}
	R~@Instantiable(generateMock: true)^public struct Qa: Instantiable {^    public init(token: Token, hub: Hub) {^        self.token = token^        self.hub = hub^    }^^    @Instantiated public let token: Token^    @Instantiated public let hub: Hub^}
	R~@Instantiable(generateMock: true)^public struct Qb: Instantiable {^    public init(token: Token, fourth: Qd) {^        self.token = token^        self.fourth = fourth^    }^^    @Received public let token: Token^    @Instantiated public let fourth: Qd^}
	R~@Instantiable(generateMock: true)^public struct Qc: Instantiable {^    public init(token: Token, hub: Hub) {^        self.token = token^        self.hub = hub^    }^^    @Instantiated public let token: Token^    @Instantiated public let hub: Hub^}
	R~@Instantiable(generateMock: true)^public struct Qd: Instantiable {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable(generateMock: true)^public struct Qe: Instantiable {^    public init(third: Qf) {^        self.third = third^    }^^    @Instantiated public let third: Qf^}
	R~@Instantiable(generateMock: true)^public struct Qf: Instantiable {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable(generateMock: true)^public struct Qb: Instantiable {^    public init(token: Token, fourth: Qf) {^        self.token = token^        self.fourth = fourth^    }^^    @Received public let token: Token^    @Instantiated public let fourth: Qf^}
	R~@Instantiable(generateMock: true)^public struct Qd: Instantiable {^    public init(token: Token, hub: Hub) {^        self.token = token^        self.hub = hub^    }^^    @Instantiated public let token: Token^    @Instantiated public let hub: Hub^}
	R~@Instantiable(generateMock: true)^public struct Qe: Instantiable {^    public init(third: Qc) {^        self.third = third^    }^^    @Instantiated public let third: Qc^}
	R~@Instantiable(generateMock: true)^public struct Qb: Instantiable {^    public init(third: Qe) {^        self.third = third^    }^^    @Instantiated public let third: Qe^}
	R~@Instantiable(generateMock: true)^public struct Qe: Instantiable {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(first: Qd, second: Qf) {^        self.first = first^        self.second = second^    }^^    @Instantiated public let first: Qd^    @Instantiated public let second: Qf^}
	R~@Instantiable(generateMock: true)^public struct Qb: Instantiable {^    public init(token: Token, hub: Hub) {^        self.token = token^        self.hub = hub^    }^^    @Instantiated public let token: Token^    @Instantiated public let hub: Hub^}
	R~@Instantiable(generateMock: true)^public struct Qd: Instantiable {^    public init(third: Qa) {^        self.third = third^    }^^    @Instantiated public let third: Qa^}
	R~@Instantiable(generateMock: true)^public struct Qf: Instantiable {^    public init(token: Token, fourth: Qe) {^        self.token = token^        self.fourth = fourth^    }^^    @Received public let token: Token^    @Instantiated public let fourth: Qe^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(first: Qb, second: Qa) {^        self.first = first^        self.second = second^    }^^    @Instantiated public let first: Qb^    @Instantiated public let second: Qa^}
	R~@Instantiable(generateMock: true)^public struct Qa: Instantiable {^    public init(token: Token, fourth: Qf) {^        self.token = token^        self.fourth = fourth^    }^^    @Received public let token: Token^    @Instantiated public let fourth: Qf^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(first: Qd, second: Qc) {^        self.first = first^        self.second = second^    }^^    @Instantiated public let first: Qd^    @Instantiated public let second: Qc^}
	R~@Instantiable(generateMock: true)^public struct Qc: Instantiable {^    public init(token: Token, fourth: Qe) {^        self.token = token^        self.fourth = fourth^    }^^    @Received public let token: Token^    @Instantiated public let fourth: Qe^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(first: Qc, second: Qd) {^        self.first = first^        self.second = second^    }^^    @Instantiated public let first: Qc^    @Instantiated public let second: Qd^}
	R~@Instantiable(generateMock: true)^public struct Qb: Instantiable {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable(generateMock: true)^public struct Qc: Instantiable {^    public init(third: Qb) {^        self.third = third^    }^^    @Instantiated public let third: Qb^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(first: Qa, second: Qf) {^        self.first = first^        self.second = second^    }^^    @Instantiated public let first: Qa^    @Instantiated public let second: Qf^}
	R~@Instantiable(generateMock: true)^public struct Qa: Instantiable {^    public init(third: Qd) {^        self.third = third^    }^^    @Instantiated public let third: Qd^}
	R~@Instantiable(generateMock: true)^public struct Qf: Instantiable {^    public init(token: Token, fourth: Qc) {^        self.token = token^        self.fourth = fourth^    }^^    @Received public let token: Token^    @Instantiated public let fourth: Qc^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(first: Qd, second: Qb) {^        self.first = first^        self.second = second^    }^^    @Instantiated public let first: Qd^    @Instantiated public let second: Qb^}
	R~@Instantiable(generateMock: true)^public struct Qb: Instantiable {^    public init(token: Token, fourth: Qa) {^        self.token = token^        self.fourth = fourth^    }^^    @Received public let token: Token^    @Instantiated public let fourth: Qa^}
	R~@Instantiable(generateMock: true)^public struct Qd: Instantiable {^    public init(third: Qe) {^        self.third = third^    }^^    @Instantiated public let third: Qe^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(first: Qc, second: Qe) {^        self.first = first^        self.second = second^    }^^    @Instantiated public let first: Qc^    @Instantiated public let second: Qe^}
	R~@Instantiable(generateMock: true)^public struct Qe: Instantiable {^    public init(token: Token, fourth: Qf) {^        self.token = token^        self.fourth = fourth^    }^^    @Received public let token: Token^    @Instantiated public let fourth: Qf^}
	R~@Instantiable(generateMock: true)^public struct Qc: Instantiable {^    public init(third: Qf) {^        self.third = third^    }^^    @Instantiated public let third: Qf^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(first: Qd, second: Qa) {^        self.first = first^        self.second = second^    }^^    @Instantiated public let first: Qd^    @Instantiated public let second: Qa^}
	R~@Instantiable(generateMock: true)^public struct Qa: Instantiable {^    public init(token: Token, fourth: Qb) {^        self.token = token^        self.fourth = fourth^    }^^    @Received public let token: Token^    @Instantiated public let fourth: Qb^}
	R~@Instantiable(generateMock: true)^public struct Qd: Instantiable {^    public init(third: Qf) {^        self.third = third^    }^^    @Instantiated public let third: Qf^}
	R~@Instantiable(generateMock: true)^public struct Qa: Instantiable {^    public init(token: Token, fourth: Qe) {^        self.token = token^        self.fourth = fourth^    }^^    @Received public let token: Token^    @Instantiated public let fourth: Qe^}
	R~@Instantiable(generateMock: true)^public struct Qd: Instantiable {^    public init(third: Qc) {^        self.third = third^    }^^    @Instantiated public let third: Qc^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(first: Qb, second: Qf) {^        self.first = first^        self.second = second^    }^^    @Instantiated public let first: Qb^    @Instantiated public let second: Qf^}
	R~@Instantiable(generateMock: true)^public struct Qb: Instantiable {^    public init(third: Qd) {^        self.third = third^    }^^    @Instantiated public let third: Qd^}
	R~@Instantiable(generateMock: true)^public struct Qf: Instantiable {^    public init(token: Token, fourth: Qa) {^        self.token = token^        self.fourth = fourth^    }^^    @Received public let token: Token^    @Instantiated public let fourth: Qa^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(first: Qd, second: Qe) {^        self.first = first^        self.second = second^    }^^    @Instantiated public let first: Qd^    @Instantiated public let second: Qe^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(first: Qf, second: Qe) {^        self.first = first^        self.second = second^    }^^    @Instantiated public let first: Qf^    @Instantiated public let second: Qe^}
	R~@Instantiable(generateMock: true)^public struct Qe: Instantiable {^    public init(token: Token, fourth: Qc) {^        self.token = token^        self.fourth = fourth^    }^^    @Received public let token: Token^    @Instantiated public let fourth: Qc^}
	R~@Instantiable(generateMock: true)^public struct Qf: Instantiable {^    public init(third: Qb) {^        self.third = third^    }^^    @Instantiated public let third: Qb^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(first: Qc, second: Qb) {^        self.first = first^        self.second = second^    }^^    @Instantiated public let first: Qc^    @Instantiated public let second: Qb^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(first: Qe, second: Qc) {^        self.first = first^        self.second = second^    }^^    @Instantiated public let first: Qe^    @Instantiated public let second: Qc^}
	R~@Instantiable(generateMock: true)^public struct Qc: Instantiable {^    public init(token: Token, fourth: Qb) {^        self.token = token^        self.fourth = fourth^    }^^    @Received public let token: Token^    @Instantiated public let fourth: Qb^}
	R~@Instantiable(generateMock: true)^public struct Qe: Instantiable {^    public init(third: Qa) {^        self.third = third^    }^^    @Instantiated public let third: Qa^}
	R~@Instantiable(generateMock: true)^public struct Qa: Instantiable {^    public init(token: Token, fourth: Qc) {^        self.token = token^        self.fourth = fourth^    }^^    @Received public let token: Token^    @Instantiated public let fourth: Qc^}
	R~@Instantiable(generateMock: true)^public struct Qd: Instantiable {^    public init(third: Qb) {^        self.third = third^    }^^    @Instantiated public let third: Qb^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(panel: Panel, dock: Dock) {^        self.panel = panel^        self.dock = dock^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let dock: Dock^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(panel: Panel, dock: Dock) {^        self.panel = panel^        self.dock = dock^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let dock: Dock^}
	R~@Instantiable^public struct Dock: Instantiable {^    public init(ticker: Ticker) {^        self.ticker = ticker^    }^^    @Instantiated public let ticker: Ticker^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(logger: Logger, ticker: Ticker) {^        self.logger = logger^        self.ticker = ticker^    }^^    @Instantiated public let logger: Logger^    @Instantiated public let ticker: Ticker^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(deck: Deck) {^        self.deck = deck^    }^^    @Instantiated public let deck: Deck^}
	R~@Instantiable^public struct Deck: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct GammaScreen: Instantiable {^    public init(gauge: Gauge, deck: Deck) {^        self.gauge = gauge^        self.deck = deck^    }^^    @Instantiated public let gauge: Gauge^    @Instantiated public let deck: Deck^}
	R~@Instantiable^public struct Gauge: Instantiable {^    public init(ticker: Ticker) {^        self.ticker = ticker^    }^^    @Instantiated public let ticker: Ticker^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(gauge: Gauge) {^        self.gauge = gauge^    }^^    @Instantiated public let gauge: Gauge^}
	R~@Instantiable^public struct Ticker: Instantiable {^    public init(logger: Logger, tickerLogger: Logger?) {^        self.logger = logger^        self.tickerLogger = tickerLogger^    }^^    @Instantiated public let logger: Logger^    @Received(fulfilledByDependencyNamed: "logger", ofType: Logger.self, onlyIfAvailable: true) public let tickerLogger: Logger?^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(network: Network, imageCache: ImageCache, panel: Panel) {^        self.network = network^        self.imageCache = imageCache^        self.panel = panel^    }^^    @Instantiated public let network: Network^    @Instantiated public let imageCache: ImageCache^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(imageCache: ImageCache, network: Network, panel: Panel) {^        self.imageCache = imageCache^        self.network = network^        self.panel = panel^    }^^    @Instantiated public let imageCache: ImageCache^    @Instantiated public let network: Network^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct Feed: Instantiable {^    public init(network: Network, imageCache: ImageCache) {^        self.network = network^        self.imageCache = imageCache^    }^^    @Received public let network: Network^    @Received public let imageCache: ImageCache^}
	R~@Instantiable^public struct ImageCache: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Network: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(feed: Feed) {^        self.feed = feed^    }^^    @Instantiated public let feed: Feed^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(logger: Logger) {^        self.logger = logger^    }^^    @Instantiated public let logger: Logger^}
	C~~Logger~Instantiable~public~302
	R~@Instantiable^public struct Ticker: Instantiable {^    public init(tickerLogger: Logger?) {^        self.tickerLogger = tickerLogger^    }^^    @Received(fulfilledByDependencyNamed: "logger", ofType: Logger.self, onlyIfAvailable: true) public let tickerLogger: Logger?^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(leafBuilder: Instantiator<Leaf>) {^        self.leafBuilder = leafBuilder^    }^^    @Instantiated public let leafBuilder: Instantiator<Leaf>^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(panel: Panel, badge: Badge) {^        self.panel = panel^        self.badge = badge^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let badge: Badge^}
	R~@Instantiable^public struct Badge: Instantiable, Sendable {^    public init() {}^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(tileBuilder: SendableInstantiator<Tile>) {^        self.tileBuilder = tileBuilder^    }^^    @Instantiated public let tileBuilder: SendableInstantiator<Tile>^}
	R~@Instantiable^public struct Tile: Instantiable, Sendable {^    public init(badge: Badge) {^        self.badge = badge^    }^^    @Instantiated public let badge: Badge^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(logger: Logger, panel: Panel) {^        self.logger = logger^        self.panel = panel^    }^^    @Forwarded public let logger: Logger^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(session: LazilyInstantiated<Session>, tileBuilder: SendableInstantiator<Tile>, leaf: Leaf) {^        self.session = session^        self.tileBuilder = tileBuilder^        self.leaf = leaf^    }^^    @Instantiated public let session: LazilyInstantiated<Session>^    @Instantiated public let tileBuilder: SendableInstantiator<Tile>^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(logger: Logger, panel: Panel) {^        self.logger = logger^        self.panel = panel^    }^^    @Instantiated public let logger: Logger^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(logger: Logger, panel: Panel) {^        self.logger = logger^        self.panel = panel^    }^^    @Received public let logger: Logger^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(logger: Logger, panel: Panel) {^        self.logger = logger^        self.panel = panel^    }^^    @Instantiated public let logger: Logger^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public actor Courier: Instantiable {^    public init(leafBuilder: LazilyInstantiated<Leaf>) {^        self.leafBuilder = leafBuilder^    }^^    @Instantiated let leafBuilder: LazilyInstantiated<Leaf>^}
	R~@Instantiable^public struct Deck: Instantiable {^    public init(gauge: Gauge) {^        self.gauge = gauge^    }^^    @Instantiated public let gauge: Gauge^}
	R~@Instantiable(generateMock: true)^public struct GammaScreen: Instantiable {^    public init(hub: Hub, service: ServiceB) {^        self.hub = hub^        self.service = service^    }^^    @Instantiated public let hub: Hub^    @Instantiated public let service: ServiceB^}
	R~@Instantiable^public struct Gauge: Instantiable {^    public init(service: ServiceA) {^        self.service = service^    }^^    @Instantiated public let service: ServiceA^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(gauge: Gauge, deck: Deck) {^        self.gauge = gauge^        self.deck = deck^    }^^    @Instantiated public let gauge: Gauge^    @Instantiated public let deck: Deck^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(deck: Deck) {^        self.deck = deck^    }^^    @Instantiated public let deck: Deck^}
	R~public struct ServiceA {}
	R~public struct ServiceB {}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(tileBuilder: SendableInstantiator<Tile>) {^        self.tileBuilder = tileBuilder^    }^^    @Instantiated public let tileBuilder: SendableInstantiator<Tile>^}
	R~@Instantiable^public struct Tile: Instantiable {^    public init(leafBuilder: Instantiator<Leaf>) {^        self.leafBuilder = leafBuilder^    }^^    @Instantiated public let leafBuilder: Instantiator<Leaf>^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(name: NameProviding, panel: Panel) {^        self.name = name^        self.panel = panel^    }^^    @Received public let name: NameProviding^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(panel: Panel, service: ServiceB) {^        self.panel = panel^        self.service = service^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let service: ServiceB^}
	C~~Logger~Instantiable~public~303
	R~@Instantiable^public struct Panel: Instantiable {^    public init(ticker: Ticker, logger: Logger) {^        self.ticker = ticker^        self.logger = logger^    }^^    @Instantiated public let ticker: Ticker^    @Instantiated public let logger: Logger^}
	R~@Instantiable^public struct SessionStore: Instantiable {^    public init(ticker: Ticker) {^        self.ticker = ticker^    }^^    @Instantiated public let ticker: Ticker^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(name: Name, panel: Panel) {^        self.name = name^        self.panel = panel^    }^^    @Forwarded public let name: Name^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct Link1: Instantiable {^    public init(ticker: Ticker) {^        self.ticker = ticker^    }^^    @Instantiated public let ticker: Ticker^}
	R~@Instantiable(generateMock: true)^public struct Screen4: Instantiable {^    public init(hub: Hub) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub^}
	R~@Instantiable(generateMock: true)^public struct Screen5: Instantiable {^    public init(hub: Hub) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub^}
	R~@Instantiable(generateMock: true)^public struct Screen6: Instantiable {^    public init(hub: Hub) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub^}
	R~@Instantiable(generateMock: true)^public struct Screen7: Instantiable {^    public init(hub: Hub) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub^}
	R~@Instantiable^public struct Link7: Instantiable {^    public init(ticker: Ticker) {^        self.ticker = ticker^    }^^    @Instantiated public let ticker: Ticker^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(worker: Worker) {^        self.worker = worker^    }^^    @Instantiated public let worker: Worker^}
	R~@Instantiable^public actor Worker: Instantiable {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated let leaf: Leaf^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(holder: Holder) {^        self.holder = holder^    }^^    @Instantiated public let holder: Holder^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(theme: Theme, panel: Panel, holder: Holder) {^        self.theme = theme^        self.panel = panel^        self.holder = holder^    }^^    @Instantiated public let theme: Theme^    @Instantiated public let panel: Panel^    @Instantiated public let holder: Holder^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(theme: Theme, panel: Panel) {^        self.theme = theme^        self.panel = panel^    }^^    @Instantiated public let theme: Theme^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(theme: Theme, box: Box) {^        self.theme = theme^        self.box = box^    }^^    @Instantiated public let theme: Theme^    @Instantiated public let box: Box^}
	R~@Instantiable^public struct Box: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^}
	R~@Instantiable^public struct Shared: Instantiable {^    public init(theme: Theme) {^        self.theme = theme^    }^^    @Received public let theme: Theme^}
	R~@Instantiable(generateMock: true)^public struct Screen00: Instantiable {^    public init(storePage: StorePage) {^        self.storePage = storePage^    }^^    @Instantiated public let storePage: StorePage^}
	R~@Instantiable(generateMock: true)^public struct Screen01: Instantiable {^    public init(feedPage: FeedPage) {^        self.feedPage = feedPage^    }^^    @Instantiated public let feedPage: FeedPage^}
	R~@Instantiable(generateMock: true)^public struct Screen02: Instantiable {^    public init(storePage: StorePage) {^        self.storePage = storePage^    }^^    @Instantiated public let storePage: StorePage^}
	R~@Instantiable(generateMock: true)^public struct Screen03: Instantiable {^    public init(feedPage: FeedPage) {^        self.feedPage = feedPage^    }^^    @Instantiated public let feedPage: FeedPage^}
	R~@Instantiable(generateMock: true)^public struct Screen04: Instantiable {^    public init(storePage: StorePage) {^        self.storePage = storePage^    }^^    @Instantiated public let storePage: StorePage^}
	R~@Instantiable(generateMock: true)^public struct Screen05: Instantiable {^    public init(feedPage: FeedPage) {^        self.feedPage = feedPage^    }^^    @Instantiated public let feedPage: FeedPage^}
	R~@Instantiable(generateMock: true)^public struct Screen06: Instantiable {^    public init(storePage: StorePage) {^        self.storePage = storePage^    }^^    @Instantiated public let storePage: StorePage^}
	R~@Instantiable(generateMock: true)^public struct Screen07: Instantiable {^    public init(feedPage: FeedPage) {^        self.feedPage = feedPage^    }^^    @Instantiated public let feedPage: FeedPage^}
	R~@Instantiable(generateMock: true)^public struct Screen08: Instantiable {^    public init(storePage: StorePage) {^        self.storePage = storePage^    }^^    @Instantiated public let storePage: StorePage^}
	R~@Instantiable(generateMock: true)^public struct Screen09: Instantiable {^    public init(feedPage: FeedPage) {^        self.feedPage = feedPage^    }^^    @Instantiated public let feedPage: FeedPage^}
	R~@Instantiable(generateMock: true)^public struct Screen10: Instantiable {^    public init(storePage: StorePage) {^        self.storePage = storePage^    }^^    @Instantiated public let storePage: StorePage^}
	R~@Instantiable(generateMock: true)^public struct Screen11: Instantiable {^    public init(feedPage: FeedPage) {^        self.feedPage = feedPage^    }^^    @Instantiated public let feedPage: FeedPage^}
	R~@Instantiable(generateMock: true)^public struct Screen12: Instantiable {^    public init(storePage: StorePage) {^        self.storePage = storePage^    }^^    @Instantiated public let storePage: StorePage^}
	R~@Instantiable(generateMock: true)^public struct Screen13: Instantiable {^    public init(feedPage: FeedPage) {^        self.feedPage = feedPage^    }^^    @Instantiated public let feedPage: FeedPage^}
	R~@Instantiable(generateMock: true)^public struct Screen14: Instantiable {^    public init(storePage: StorePage) {^        self.storePage = storePage^    }^^    @Instantiated public let storePage: StorePage^}
	R~@Instantiable(generateMock: true)^public struct Screen15: Instantiable {^    public init(feedPage: FeedPage) {^        self.feedPage = feedPage^    }^^    @Instantiated public let feedPage: FeedPage^}
	R~@Instantiable(generateMock: true)^public struct Screen16: Instantiable {^    public init(storePage: StorePage) {^        self.storePage = storePage^    }^^    @Instantiated public let storePage: StorePage^}
	R~@Instantiable(generateMock: true)^public struct Screen17: Instantiable {^    public init(feedPage: FeedPage) {^        self.feedPage = feedPage^    }^^    @Instantiated public let feedPage: FeedPage^}
	R~@Instantiable(generateMock: true)^public struct Screen18: Instantiable {^    public init(storePage: StorePage) {^        self.storePage = storePage^    }^^    @Instantiated public let storePage: StorePage^}
	R~@Instantiable(generateMock: true)^public struct Screen19: Instantiable {^    public init(feedPage: FeedPage) {^        self.feedPage = feedPage^    }^^    @Instantiated public let feedPage: FeedPage^}
	R~@Instantiable(generateMock: true)^public struct Screen20: Instantiable {^    public init(storePage: StorePage) {^        self.storePage = storePage^    }^^    @Instantiated public let storePage: StorePage^}
	R~@Instantiable(generateMock: true)^public struct Screen21: Instantiable {^    public init(feedPage: FeedPage) {^        self.feedPage = feedPage^    }^^    @Instantiated public let feedPage: FeedPage^}
	R~@Instantiable^public struct StorePage: Instantiable {^    public init(store: Store) {^        self.store = store^    }^^    @Instantiated public let store: Store^}
	R~@Instantiable^public struct FeedPage: Instantiable {^    public init(feed: Feed) {^        self.feed = feed^    }^^    @Instantiated public let feed: Feed^}
	R~@Instantiable^public struct Store: Instantiable {^    public init(clock: Clock) {^        self.clock = clock^    }^^    @Instantiated public let clock: Clock^}
	R~@Instantiable^public struct Feed: Instantiable {^    public init(clock: Clock) {^        self.clock = clock^    }^^    @Instantiated public let clock: Clock^}
	R~@Instantiable(generateMock: true)^public struct Screen: Instantiable {^    public init(store: Store, panelBuilder: Instantiator<Panel>, anyRowBuilder: ErasedInstantiator<(), AnyRow>) {^        self.store = store^        self.panelBuilder = panelBuilder^        self.anyRowBuilder = anyRowBuilder^    }^^    @Instantiated public let store: Store^    @Instantiated public let panelBuilder: Instantiator<Panel>^    @Instantiated(fulfilledByType: "Row", erasedToConcreteExistential: true) public let anyRowBuilder: ErasedInstantiator<(), AnyRow>^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(theme: Theme, page: Page) {^        self.theme = theme^        self.page = page^    }^^    @Instantiated public let theme: Theme^    @Instantiated public let page: Page^}
	R~@Instantiable(generateMock: true)^public struct Screen2: Instantiable {^    public init(theme: Theme, page: Page) {^        self.theme = theme^        self.page = page^    }^^    @Instantiated public let theme: Theme^    @Instantiated public let page: Page^}
	R~@Instantiable(generateMock: true)^public struct Screen3: Instantiable {^    public init(theme: Theme, page: Page) {^        self.theme = theme^        self.page = page^    }^^    @Instantiated public let theme: Theme^    @Instantiated public let page: Page^}
	R~@Instantiable^public struct Third: Instantiable {^    public init(theme: Theme) {^        self.theme = theme^    }^^    @Received public let theme: Theme^}
	R~@Instantiable(generateMock: true)^public struct Screen4: Instantiable {^    public init(theme: Theme, page: Page) {^        self.theme = theme^        self.page = page^    }^^    @Instantiated public let theme: Theme^    @Instantiated public let page: Page^}
	R~@Instantiable(generateMock: true)^public struct Screen5: Instantiable {^    public init(theme: Theme, page: Page) {^        self.theme = theme^        self.page = page^    }^^    @Instantiated public let theme: Theme^    @Instantiated public let page: Page^}
	R~@Instantiable(generateMock: true)^public struct Screen6: Instantiable {^    public init(theme: Theme, page: Page) {^        self.theme = theme^        self.page = page^    }^^    @Instantiated public let theme: Theme^    @Instantiated public let page: Page^}
	R~@Instantiable(generateMock: true)^public struct Screen7: Instantiable {^    public init(theme: Theme, page: Page) {^        self.theme = theme^        self.page = page^    }^^    @Instantiated public let theme: Theme^    @Instantiated public let page: Page^}
	R~@Instantiable^public struct Alpha: Instantiable {^    public init(helper: Helper, betaBuilder: Instantiator<Beta>) {^        self.helper = helper^        self.betaBuilder = betaBuilder^    }^^    @Instantiated public let helper: Helper^    @Received public let betaBuilder: Instantiator<Beta>^}
	R~@Instantiable^public struct Beta: Instantiable {^    public init(alphaBuilder: Instantiator<Alpha>) {^        self.alphaBuilder = alphaBuilder^    }^^    @Received public let alphaBuilder: Instantiator<Alpha>^}
	R~@Instantiable^public struct Helper: Instantiable {^    public init(clock: Clock) {^        self.clock = clock^    }^^    @Instantiated public let clock: Clock^}
	R~@Instantiable(generateMock: true)^public struct Other: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(helper: Helper) {^        self.helper = helper^    }^^    @Instantiated public let helper: Helper^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(alphaBuilder: Instantiator<Alpha>, betaBuilder: Instantiator<Beta>) {^        self.alphaBuilder = alphaBuilder^        self.betaBuilder = betaBuilder^    }^^    @Instantiated public let alphaBuilder: Instantiator<Alpha>^    @Instantiated public let betaBuilder: Instantiator<Beta>^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(theme: Theme, shared: Shared) {^        self.theme = theme^        self.shared = shared^    }^^    @Instantiated public let theme: Theme^    @Instantiated public let shared: Shared^}
	R~@Instantiable^public struct Feed: Instantiable {^    public init(session: Session) {^        self.session = session^    }^^    @Received public let session: Session^}
	R~@Instantiable^public struct Page: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(session: Session, widget: Widget, feed: Feed) {^        self.session = session^        self.widget = widget^        self.feed = feed^    }^^    @Instantiated public let session: Session^    @Instantiated public let widget: Widget^    @Instantiated public let feed: Feed^}
	R~@Instantiable(generateMock: true)^public struct Screen: Instantiable {^    public init(page: Page) {^        self.page = page^    }^^    @Instantiated public let page: Page^}
	R~@Instantiable^public struct Widget: Instantiable {^    public init(session: Session?) {^        self.session = session^    }^^    @Received(onlyIfAvailable: true) public let session: Session?^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(x: Clock, panel: Panel) {^        self.x = x^        self.panel = panel^    }^^    @Instantiated public let x: Clock^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(x: Clock, panel: Panel) {^        self.x = x^        self.panel = panel^    }^^    @Instantiated public let x: Clock^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(gadget: Gadget) {^        self.gadget = gadget^    }^^    @Instantiated public let gadget: Gadget^}
	R~@Instantiable(generateMock: .public)^public struct Screen: Instantiable {^    public init(panel: Panel, banner: Banner) {^        self.panel = panel^        self.banner = banner^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let banner: Banner^}
	R~@Instantiable^public struct Page: Instantiable {^    public init(sharedBuilder: SendableInstantiator<Shared>) {^        self.sharedBuilder = sharedBuilder^    }^^    @Instantiated public let sharedBuilder: SendableInstantiator<Shared>^}
	R~@Instantiable^public struct Shared: Instantiable {^    public init(first: First, theme: Theme) {^        self.first = first^        self.theme = theme^    }^^    @Instantiated public let first: First^    @Received public let theme: Theme^}
	R~@Instantiable^public struct First: Instantiable {^    public init(theme: Theme) {^        self.theme = theme^    }^^    @Received public let theme: Theme^}
	R~@Instantiable^public struct Theme: Instantiable, Sendable {^    public init() {}^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(y: LazilyInstantiated<Clock>) {^        self.y = y^    }^^    @Instantiated public let y: LazilyInstantiated<Clock>^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(theme: Theme, panel: Panel) {^        self.theme = theme^        self.panel = panel^    }^^    @Instantiated public let theme: Theme^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(theme: LazilyInstantiated<Theme>, panel: Panel) {^        self.theme = theme^        self.panel = panel^    }^^    @Instantiated public let theme: LazilyInstantiated<Theme>^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct GammaScreen: Instantiable {^    public init(theme: Theme, panel: Panel) {^        self.theme = theme^        self.panel = panel^    }^^    @Instantiated public let theme: Theme^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct Store: Instantiable {^    public init(theme: Theme) {^        self.theme = theme^    }^^    @Received public let theme: Theme^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(value0: Value0, holder0: Holder0) {^        self.value0 = value0^        self.holder0 = holder0^    }^^    @Instantiated public let value0: Value0^    @Instantiated public let holder0: Holder0^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(value1: Value1, holder1: Holder1) {^        self.value1 = value1^        self.holder1 = holder1^    }^^    @Instantiated public let value1: Value1^    @Instantiated public let holder1: Holder1^}
	R~@Instantiable^public struct Holder0: Instantiable {^    public init(value1: Value1, page: Page) {^        self.value1 = value1^        self.page = page^    }^^    @Instantiated public let value1: Value1^    @Instantiated public let page: Page^}
	R~@Instantiable^public struct Holder1: Instantiable {^    public init(value0: Value0, page: Page) {^        self.value0 = value0^        self.page = page^    }^^    @Instantiated public let value0: Value0^    @Instantiated public let page: Page^}
	R~@Instantiable^public struct Shared: Instantiable {^    public init(reader0: Reader0, reader1: Reader1) {^        self.reader0 = reader0^        self.reader1 = reader1^    }^^    @Instantiated public let reader0: Reader0^    @Instantiated public let reader1: Reader1^}
	R~@Instantiable^public struct Reader0: Instantiable {^    public init(value0: Value0) {^        self.value0 = value0^    }^^    @Received public let value0: Value0^}
	R~@Instantiable^public struct Value0: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Reader1: Instantiable {^    public init(value1: Value1) {^        self.value1 = value1^    }^^    @Received public let value1: Value1^}
	R~@Instantiable^public struct Value1: Instantiable {^    public init() {}^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(value0: Value0, value2: Value2, holder0: Holder0) {^        self.value0 = value0^        self.value2 = value2^        self.holder0 = holder0^    }^^    @Instantiated public let value0: Value0^    @Instantiated public let value2: Value2^    @Instantiated public let holder0: Holder0^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(value1: Value1, value3: Value3, holder1: Holder1) {^        self.value1 = value1^        self.value3 = value3^        self.holder1 = holder1^    }^^    @Instantiated public let value1: Value1^    @Instantiated public let value3: Value3^    @Instantiated public let holder1: Holder1^}
	R~@Instantiable^public struct Holder0: Instantiable {^    public init(value1: Value1, value3: Value3, page: Page) {^        self.value1 = value1^        self.value3 = value3^        self.page = page^    }^^    @Instantiated public let value1: Value1^    @Instantiated public let value3: Value3^    @Instantiated public let page: Page^}
	R~@Instantiable^public struct Holder1: Instantiable {^    public init(value0: Value0, value2: Value2, page: Page) {^        self.value0 = value0^        self.value2 = value2^        self.page = page^    }^^    @Instantiated public let value0: Value0^    @Instantiated public let value2: Value2^    @Instantiated public let page: Page^}
	R~@Instantiable^public struct Shared: Instantiable {^    public init(reader0: Reader0, reader1: Reader1, reader2: Reader2, reader3: Reader3) {^        self.reader0 = reader0^        self.reader1 = reader1^        self.reader2 = reader2^        self.reader3 = reader3^    }^^    @Instantiated public let reader0: Reader0^    @Instantiated public let reader1: Reader1^    @Instantiated public let reader2: Reader2^    @Instantiated public let reader3: Reader3^}
	R~@Instantiable^public struct Reader2: Instantiable {^    public init(value2: Value2) {^        self.value2 = value2^    }^^    @Received public let value2: Value2^}
	R~@Instantiable^public struct Value2: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Reader3: Instantiable {^    public init(value3: Value3) {^        self.value3 = value3^    }^^    @Received public let value3: Value3^}
	R~@Instantiable^public struct Value3: Instantiable {^    public init() {}^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(value0: Value0, value2: Value2, value4: Value4, value6: Value6, holder0: Holder0) {^        self.value0 = value0^        self.value2 = value2^        self.value4 = value4^        self.value6 = value6^        self.holder0 = holder0^    }^^    @Instantiated public let value0: Value0^    @Instantiated public let value2: Value2^    @Instantiated public let value4: Value4^    @Instantiated public let value6: Value6^    @Instantiated public let holder0: Holder0^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(value1: Value1, value3: Value3, value5: Value5, value7: Value7, holder1: Holder1) {^        self.value1 = value1^        self.value3 = value3^        self.value5 = value5^        self.value7 = value7^        self.holder1 = holder1^    }^^    @Instantiated public let value1: Value1^    @Instantiated public let value3: Value3^    @Instantiated public let value5: Value5^    @Instantiated public let value7: Value7^    @Instantiated public let holder1: Holder1^}
	R~@Instantiable^public struct Holder0: Instantiable {^    public init(value1: Value1, value3: Value3, value5: Value5, value7: Value7, page: Page) {^        self.value1 = value1^        self.value3 = value3^        self.value5 = value5^        self.value7 = value7^        self.page = page^    }^^    @Instantiated public let value1: Value1^    @Instantiated public let value3: Value3^    @Instantiated public let value5: Value5^    @Instantiated public let value7: Value7^    @Instantiated public let page: Page^}
	R~@Instantiable^public struct Holder1: Instantiable {^    public init(value0: Value0, value2: Value2, value4: Value4, value6: Value6, page: Page) {^        self.value0 = value0^        self.value2 = value2^        self.value4 = value4^        self.value6 = value6^        self.page = page^    }^^    @Instantiated public let value0: Value0^    @Instantiated public let value2: Value2^    @Instantiated public let value4: Value4^    @Instantiated public let value6: Value6^    @Instantiated public let page: Page^}
	R~@Instantiable^public struct Shared: Instantiable {^    public init(reader0: Reader0, reader1: Reader1, reader2: Reader2, reader3: Reader3, reader4: Reader4, reader5: Reader5, reader6: Reader6, reader7: Reader7) {^        self.reader0 = reader0^        self.reader1 = reader1^        self.reader2 = reader2^        self.reader3 = reader3^        self.reader4 = reader4^        self.reader5 = reader5^        self.reader6 = reader6^        self.reader7 = reader7^    }^^    @Instantiated public let reader0: Reader0^    @Instantiated public let reader1: Reader1^    @Instantiated public let reader2: Reader2^    @Instantiated public let reader3: Reader3^    @Instantiated public let reader4: Reader4^    @Instantiated public let reader5: Reader5^    @Instantiated public let reader6: Reader6^    @Instantiated public let reader7: Reader7^}
	R~@Instantiable^public struct Reader4: Instantiable {^    public init(value4: Value4) {^        self.value4 = value4^    }^^    @Received public let value4: Value4^}
	R~@Instantiable^public struct Value4: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Reader5: Instantiable {^    public init(value5: Value5) {^        self.value5 = value5^    }^^    @Received public let value5: Value5^}
	R~@Instantiable^public struct Value5: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Reader6: Instantiable {^    public init(value6: Value6) {^        self.value6 = value6^    }^^    @Received public let value6: Value6^}
	R~@Instantiable^public struct Value6: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Reader7: Instantiable {^    public init(value7: Value7) {^        self.value7 = value7^    }^^    @Received public let value7: Value7^}
	R~@Instantiable^public struct Value7: Instantiable {^    public init() {}^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(page: Page) {^        self.page = page^    }^^    @Instantiated public let page: Page^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(theme: Theme, page: Page) {^        self.theme = theme^        self.page = page^    }^^    @Instantiated public let theme: Theme^    @Instantiated public let page: Page^}
	R~@Instantiable^public struct Shared: Instantiable {^    public init(theme: Theme?) {^        self.theme = theme^    }^^    @Received(onlyIfAvailable: true) public let theme: Theme?^}
	R~@Instantiable^final class Dial: Instantiable {^    init(meter: Meter) { self.meter = meter }^    @Instantiated let meter: Meter^}
	R~@Instantiable^final class Meter: Instantiable {^    init() {  }
	R~@Instantiable^final class Knob: Instantiable {^    init(dial: Dial) { self.dial = dial }^    @Instantiated let dial: Dial^}
	R~@Instantiable(fulfillingAdditionalTypes: [(any Navigator).self])^final class LiveNavigator: Navigator, Instantiable {^    init(dial: Dial, knob: Knob) { self.dial = dial; self.knob = knob }^    @Instantiated let dial: Dial^    @Instantiated let knob: Knob^}
	R~@Instantiable^final class Meter: Instantiable {^    init(stage: Stage) { self.stage = stage }^    @Received let stage: Stage^}
	R~@Instantiable(generateMock: true)^final class Root: Instantiable {^    init(stage: Stage, router: Router, dial: Dial) { self.stage = stage; self.router = router; self.dial = dial }^    @Instantiated let stage: Stage^    @Instantiated let router: Router^    @Instantiated let dial: Dial^}
	R~@Instantiable^final class Meter: Instantiable {^    init(stage: Stage?) { self.stage = stage }^    @Received(onlyIfAvailable: true) let stage: Stage?^}
	S~@Instantiable(generateMock: true)^public final class T3x1: Instantiable {^    public init(t8Builder: Instantiator<T8x1>, t2Builder: Instantiator<T2x1>, nextBuilder: Instantiator<T3x2>) { self.t8Builder = t8Builder; self.t2Builder = t2Builder; self.nextBuilder = nextBuilder }^    @Instantiated public let nextBuilder: Instantiator<T3x2>^    @Instantiated public let t8Builder: Instantiator<T8x1>^    @Instantiated public let t2Builder: Instantiator<T2x1>^}
	C~~T2x2~Instantiable~public~304,305
	C~~T3x2~Instantiable~public~306,307
	C~~T8x2~Instantiable~public~305,304
	C~~T4x2~Instantiable~public~308,309
	S~@Instantiable^public final class T3x2: Instantiable {^    public init(t8Builder: Instantiator<T8x2>, t2Builder: Instantiator<T2x2>, nextBuilder: Instantiator<T3x3>) { self.t8Builder = t8Builder; self.t2Builder = t2Builder; self.nextBuilder = nextBuilder }^    @Instantiated public let nextBuilder: Instantiator<T3x3>^    @Instantiated public let t8Builder: Instantiator<T8x2>^    @Instantiated public let t2Builder: Instantiator<T2x2>^}
	C~~T2x3~Instantiable~public~310,311
	S~@Instantiable^public final class T3x3: Instantiable {^    public init(t8Builder: Instantiator<T8x3>, t2Builder: Instantiator<T2x3>, nextBuilder: Instantiator<T3x4>) { self.t8Builder = t8Builder; self.t2Builder = t2Builder; self.nextBuilder = nextBuilder }^    @Instantiated public let nextBuilder: Instantiator<T3x4>^    @Instantiated public let t8Builder: Instantiator<T8x3>^    @Instantiated public let t2Builder: Instantiator<T2x3>^}
	C~~T8x3~Instantiable~public~311,310
	C~~T4x3~Instantiable~public~312,313
	C~~T2x4~Instantiable~public~314,315
	C~~T3x4~Instantiable~public~316,317
	C~~T8x4~Instantiable~public~315,314
	C~~T4x4~Instantiable~public~318,319
	C~generateMock: true~T4x1~Instantiable~public~69,70
	S~@Instantiable(generateMock: true)^public final class T3x2: Instantiable {^    public init(t8Builder: Instantiator<T8x2>, t2Builder: Instantiator<T2x2>, nextBuilder: Instantiator<T3x3>) { self.t8Builder = t8Builder; self.t2Builder = t2Builder; self.nextBuilder = nextBuilder }^    @Instantiated public let nextBuilder: Instantiator<T3x3>^    @Instantiated public let t8Builder: Instantiator<T8x2>^    @Instantiated public let t2Builder: Instantiator<T2x2>^}
	C~generateMock: true~T4x2~Instantiable~public~308,309
	S~@Instantiable(generateMock: true)^public final class T3x3: Instantiable {^    public init(t8Builder: Instantiator<T8x3>, t2Builder: Instantiator<T2x3>, nextBuilder: Instantiator<T3x4>) { self.t8Builder = t8Builder; self.t2Builder = t2Builder; self.nextBuilder = nextBuilder }^    @Instantiated public let nextBuilder: Instantiator<T3x4>^    @Instantiated public let t8Builder: Instantiator<T8x3>^    @Instantiated public let t2Builder: Instantiator<T2x3>^}
	C~generateMock: true~T4x3~Instantiable~public~312,313
	C~generateMock: true~T3x4~Instantiable~public~316,317
	C~generateMock: true~T4x4~Instantiable~public~318,319
	S~@Instantiable^public final class T3x1: Instantiable {^    public init(t8Builder: Instantiator<T8x1>, t2Builder: Instantiator<T2x1>, nextBuilder: Instantiator<T3x2>) { self.t8Builder = t8Builder; self.t2Builder = t2Builder; self.nextBuilder = nextBuilder }^    @Instantiated public let nextBuilder: Instantiator<T3x2>^    @Instantiated public let t8Builder: Instantiator<T8x1>^    @Instantiated public let t2Builder: Instantiator<T2x1>^}
	S~@Instantiable^public final class Cache: Instantiable, Marked {^    public init() {}^^    public var marker = ""^}
	S~@Instantiable^public final class Home: Instantiable, Marked {^    public init(roomBuilder: Instantiator<Room>, lamp: Lamp, lampBuilder: Instantiator<Lamp>) {^        self.roomBuilder = roomBuilder^        self.lamp = lamp^        self.lampBuilder = lampBuilder^    }^^    @Instantiated public let roomBuilder: Instantiator<Room>^    @Instantiated public let lamp: Lamp^    @Instantiated public let lampBuilder: Instantiator<Lamp>^    public var marker = ""^}
	S~@Instantiable^public final class Lamp: Instantiable, Marked {^    public init() {}^    public var marker = ""^}
	S~@Instantiable^public final class Room: Instantiable, Marked {^    public init(otherHomeBuilder: Instantiator<Home>) {^        self.otherHomeBuilder = otherHomeBuilder^    }^^    @Instantiated public let otherHomeBuilder: Instantiator<Home>^    public var marker = ""^}
	C~generateMock: true~Root~Instantiable~public~320,321
	C~~Shed~Instantiable~public~322,323
	S~@Instantiable^public final class A: Instantiable, Marked {^    public init(bBuilder: SendableInstantiator<B>) { self.bBuilder = bBuilder }^    @Instantiated public let bBuilder: SendableInstantiator<B>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, Marked {^    public init(aBuilder: Instantiator<A>, xBuilder: Instantiator<X>) {^        self.aBuilder = aBuilder^        self.xBuilder = xBuilder^    }^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let xBuilder: Instantiator<X>^    public var marker = ""^}
	S~@Instantiable^public final class X: Instantiable, Marked {^    public init(yBuilder: Instantiator<Y>) { self.yBuilder = yBuilder }^    @Instantiated public let yBuilder: Instantiator<Y>^    public var marker = ""^}
	S~@Instantiable^public final class Y: Instantiable, Marked {^    public init(xBuilder: Instantiator<X>) { self.xBuilder = xBuilder }^    @Instantiated public let xBuilder: Instantiator<X>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Host: Instantiable, Marked {^    public init(node: Node, peer: Peer) {^        self.node = node^        self.peer = peer^    }^    @Instantiated public let node: Node^    @Received public let peer: Peer^    public var marker = ""^}
	S~@Instantiable^public final class Loop: Instantiable, Marked {^    public init(node: Node) {^        self.node = node^    }^    @Instantiated public let node: Node^    public var marker = ""^}
	S~@Instantiable^public final class Node: Instantiable, Marked {^    public init(loopBuilder: Instantiator<Loop>, token: Token?) {^        self.loopBuilder = loopBuilder^        self.token = token^    }^    @Instantiated public let loopBuilder: Instantiator<Loop>^    @Instantiated(onlyIfAvailable: true) public let token: Token?^    public var marker = ""^}
	S~@Instantiable^public final class Other: Instantiable, Marked {^    public init() {}^    public var marker = ""^}
	R~public final class Token: Marked {^    public init() {}^    public var marker = ""^}
	S~@Instantiable^public final class Peer: Instantiable, Marked {^    public init(node: Other) {^        self.node = node^    }^    @Received public let node: Other^    public var marker = ""^}
	S~@Instantiable^public final class Bridge: Instantiable, Marked {^    public init(childBuilder: Instantiator<Child>) {^        self.childBuilder = childBuilder^    }^^    @Instantiated public let childBuilder: Instantiator<Child>^    public var marker = ""^}
	S~@Instantiable^public final class Child: Instantiable, Marked {^    public init(parentBuilder: Instantiator<Parent>, bridgeBuilder: Instantiator<Bridge>, state: State = State()) {^        self.parentBuilder = parentBuilder^        self.bridgeBuilder = bridgeBuilder^        self.state = state^    }^^    @Instantiated public let parentBuilder: Instantiator<Parent>^    @Instantiated public let bridgeBuilder: Instantiator<Bridge>^    let state: State^    public var marker = ""^}
	C~generateMock: true~Root~Instantiable~public~87
	S~@Instantiable^public final class A: Instantiable, Marked {^    public init(b: LazilyInstantiated<B>) { self.b = b }^    @Instantiated public let b: LazilyInstantiated<B>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, Marked {^    public init(b: B) { self.b = b }^    @Instantiated public let b: B^    public var marker = ""^}
	S~@Instantiable^public final class A: Instantiable, Marked {^    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>) {^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^    }^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let cBuilder: Instantiator<C>^    public var marker = ""^}
	S~@Instantiable^public final class B: Instantiable, Marked {^    public init(cBuilder: Instantiator<C>) { self.cBuilder = cBuilder }^    @Instantiated public let cBuilder: Instantiator<C>^    public var marker = ""^}
	S~@Instantiable^public final class C: Instantiable, Marked {^    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^    }^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^    public var marker = ""^}
	S~@Instantiable^public final class B: Instantiable, Marked {^    public init(session: Session?, aBuilder: Instantiator<A>) {^        self.session = session^        self.aBuilder = aBuilder^    }^    @Received(onlyIfAvailable: true) public let session: Session?^    @Instantiated public let aBuilder: Instantiator<A>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, Marked {^    public init(session: Session, aBuilder: Instantiator<A>) {^        self.session = session^        self.aBuilder = aBuilder^    }^    @Instantiated public let session: Session^    @Instantiated public let aBuilder: Instantiator<A>^    public var marker = ""^}
	S~@Instantiable^public final class A: Instantiable, Marked {^    public init(session: Session, bBuilder: Instantiator<B>) {^        self.session = session^        self.bBuilder = bBuilder^    }^    @Instantiated public let session: Session^    @Instantiated public let bBuilder: Instantiator<B>^    public var marker = ""^}
	S~@Instantiable^public final class B: Instantiable, Marked {^    public init(session: Session?, cBuilder: Instantiator<C>) {^        self.session = session^        self.cBuilder = cBuilder^    }^    @Received(onlyIfAvailable: true) public let session: Session?^    @Instantiated public let cBuilder: Instantiator<C>^    public var marker = ""^}
	S~@Instantiable^public final class C: Instantiable, Marked {^    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }^    @Instantiated public let bBuilder: Instantiator<B>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, Marked {^    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^    }^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^    public var marker = ""^}
	S~@Instantiable^public final class Hub: Instantiable, Marked {^    public init(session: Session, screenBuilder: Instantiator<Screen>) {^        self.session = session^        self.screenBuilder = screenBuilder^    }^    @Instantiated public let session: Session^    @Instantiated public let screenBuilder: Instantiator<Screen>^    public var marker = ""^}
	S~@Instantiable^public final class Mid: Instantiable, Marked {^    public init(session: Session, stepBuilder: Instantiator<Step>) {^        self.session = session^        self.stepBuilder = stepBuilder^    }^    @Received public let session: Session^    @Instantiated public let stepBuilder: Instantiator<Step>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, Marked {^    public init(session: Session, screenBuilder: Instantiator<Screen>, hubBuilder: Instantiator<Hub>) {^        self.session = session^        self.screenBuilder = screenBuilder^        self.hubBuilder = hubBuilder^    }^    @Instantiated public let session: Session^    @Instantiated public let screenBuilder: Instantiator<Screen>^    @Instantiated public let hubBuilder: Instantiator<Hub>^    public var marker = ""^}
	S~@Instantiable^public final class Screen: Instantiable, Marked {^    public init(session: Session, midBuilder: Instantiator<Mid>) {^        self.session = session^        self.midBuilder = midBuilder^    }^    @Received public let session: Session^    @Instantiated public let midBuilder: Instantiator<Mid>^    public var marker = ""^}
	S~@Instantiable^public final class Step: Instantiable, Marked {^    public init(session: Session, screenBuilder: Instantiator<Screen>) {^        self.session = session^        self.screenBuilder = screenBuilder^    }^    @Instantiated public let session: Session^    @Instantiated public let screenBuilder: Instantiator<Screen>^    public var marker = ""^}
	S~@Instantiable^public final class B: Instantiable, Marked {^    public init(aBuilder: SendableInstantiator<A>) { self.aBuilder = aBuilder }^    @Instantiated public let aBuilder: SendableInstantiator<A>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, Marked {^    public init(aBuilder: SendableInstantiator<A>) { self.aBuilder = aBuilder }^    @Instantiated public let aBuilder: SendableInstantiator<A>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, Marked {^    public init(t1: LazilyInstantiated<T1>, t0Builder: Instantiator<T2>) { self.t1 = t1; self.t0Builder = t0Builder }^    @Instantiated public let t1: LazilyInstantiated<T1>^    @Instantiated public let t0Builder: Instantiator<T2>^    public var marker = ""^}
	S~@Instantiable^public final class T0: Instantiable, Marked {^    public init() {}^    public var marker = ""^}
	S~@Instantiable^public final class T1: Instantiable, Marked {^    public init(t2Builder: Instantiator<T2>) { self.t2Builder = t2Builder }^    @Instantiated public let t2Builder: Instantiator<T2>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class T2: Instantiable, Marked {^    public init(t0Builder: Instantiator<T0>) { self.t0Builder = t0Builder }^    @Instantiated public let t0Builder: Instantiator<T0>^    public var marker = ""^}
	S~@Instantiable^public final class P: Instantiable, Marked {^    public init(aBuilder: SendableInstantiator<A>) { self.aBuilder = aBuilder }^    @Instantiated public let aBuilder: SendableInstantiator<A>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, Marked {^    public init(p: P) { self.p = p }^    @Instantiated public let p: P^    public var marker = ""^}
	S~@Instantiable^public final class A: Instantiable, Marked {^    public init(bBuilder: SendableInstantiator<B>, leafBuilder: Instantiator<Leaf>, mid: Mid) {^        self.bBuilder = bBuilder^        self.leafBuilder = leafBuilder^        self.mid = mid^    }^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let leafBuilder: Instantiator<Leaf>^    @Instantiated public let mid: Mid^    public var marker = ""^}
	S~@Instantiable^public final class B: Instantiable, Marked {^    public init(aBuilder: Instantiator<A>, midBuilder: Instantiator<Mid>, leaf: Leaf) {^        self.aBuilder = aBuilder^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: Leaf^    public var marker = ""^}
	S~@Instantiable^public final class Leaf: Instantiable, Marked {^    public init() {}^    public var marker = ""^}
	S~@Instantiable^public final class Mid: Instantiable, Marked {^    public init(leaf: Leaf) { self.leaf = leaf }^    @Instantiated public let leaf: Leaf^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, Marked {^    public init(theme: Theme, editor: Editor) {^        self.theme = theme^        self.editor = editor^    }^    @Instantiated public let theme: Theme^    @Instantiated public let editor: Editor^    public var marker = ""^}
	S~@Instantiable^public final class Toolbar: Instantiable, Marked {^    public init(theme: Theme) { self.theme = theme }^    @Received public let theme: Theme^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Hub: Instantiable, Marked {^    public init(spokeBuilder: Instantiator<Spoke>) { self.spokeBuilder = spokeBuilder }^    @Instantiated public let spokeBuilder: Instantiator<Spoke>^    public var marker = ""^}
	R~public final class Mark {}
	R~public final class Token {}
	S~@Instantiable(generateMock: true)^public final class Rim: Instantiable, Marked {^    public init(hubBuilder: Instantiator<Hub>, mark: Mark, token: Token) {^        self.hubBuilder = hubBuilder^        self.mark = mark^        self.token = token^    }^    @Instantiated public let hubBuilder: Instantiator<Hub>^    @Instantiated public let mark: Mark^    @Received public let token: Token^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Spoke: Instantiable, Marked {^    public init(rimBuilder: Instantiator<Rim>, mark: Mark) {^        self.rimBuilder = rimBuilder^        self.mark = mark^    }^    @Instantiated public let rimBuilder: Instantiator<Rim>^    @Received public let mark: Mark^    public var marker = ""^}
	S~@Instantiable^public final class First: Instantiable, Marked {^    public init(token: LazilyInstantiated<Token>, readerBuilder: Instantiator<Reader>) {^        self.token = token^        self.readerBuilder = readerBuilder^    }^    @Instantiated public let token: LazilyInstantiated<Token>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public var marker = ""^}
	S~@Instantiable^public final class Reader: Instantiable, Marked {^    public init(token: Token) { self.token = token }^    @Received public let token: Token^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, Marked {^    public init(first: First, second: Second) {^        self.first = first^        self.second = second^    }^    @Instantiated public let first: First^    @Instantiated public let second: Second^    public var marker = ""^}
	S~@Instantiable^public final class Second: Instantiable, Marked {^    public init(token: Token, readerBuilder: Instantiator<Reader>) {^        self.token = token^        self.readerBuilder = readerBuilder^    }^    @Instantiated public let token: Token^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public var marker = ""^}
	S~@Instantiable^public final class Child: Instantiable, Marked {^    public init(parentBuilder: Instantiator<Parent>, state: State = State()) {^        self.parentBuilder = parentBuilder^        self.state = state^    }^^    @Instantiated public let parentBuilder: Instantiator<Parent>^    let state: State^    public var marker = ""^}
	C~generateMock: true~Root~Instantiable~public~324
	S~@Instantiable^public final class Child: Instantiable, Marked {^    public init(parentBuilder: Instantiator<Parent>) { self.parentBuilder = parentBuilder }^    @Instantiated public let parentBuilder: Instantiator<Parent>^    public var marker = ""^}
	S~@Instantiable^public final class Parent: Instantiable, Marked {^    public init(childBuilder: Instantiator<Child>) { self.childBuilder = childBuilder }^    @Instantiated public let childBuilder: Instantiator<Child>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, Marked {^    public init(parentBuilder: Instantiator<Parent>, childBuilder: Instantiator<Child>) {^        self.parentBuilder = parentBuilder^        self.childBuilder = childBuilder^    }^    @Instantiated public let parentBuilder: Instantiator<Parent>^    @Instantiated public let childBuilder: Instantiator<Child>^    public var marker = ""^}
	S~@Instantiable^public final class Entry: Instantiable, Marked {^    public init(t2Builder: Instantiator<T2>) { self.t2Builder = t2Builder }^    @Instantiated public let t2Builder: Instantiator<T2>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, Marked {^    public init(t0Builder: Instantiator<T0>, entry: Entry) {^        self.t0Builder = t0Builder^        self.entry = entry^    }^    @Instantiated public let t0Builder: Instantiator<T0>^    @Instantiated public let entry: Entry^    public var marker = ""^}
	S~@Instantiable^public final class T0: Instantiable, Marked {^    public init(t1Builder: Instantiator<T1>, t2Builder: Instantiator<T2>) {^        self.t1Builder = t1Builder^        self.t2Builder = t2Builder^    }^    @Instantiated public let t1Builder: Instantiator<T1>^    @Instantiated public let t2Builder: Instantiator<T2>^    public var marker = ""^}
	S~@Instantiable^public final class T1: Instantiable, Marked {^    public init(t2Builder: Instantiator<T2>, t0Builder: Instantiator<T0>) {^        self.t2Builder = t2Builder^        self.t0Builder = t0Builder^    }^    @Instantiated public let t2Builder: Instantiator<T2>^    @Instantiated public let t0Builder: Instantiator<T0>^    public var marker = ""^}
	S~@Instantiable^public final class T2: Instantiable, Marked {^    public init(t0Builder: Instantiator<T0>, t1Builder: Instantiator<T1>) {^        self.t0Builder = t0Builder^        self.t1Builder = t1Builder^    }^    @Instantiated public let t0Builder: Instantiator<T0>^    @Instantiated public let t1Builder: Instantiator<T1>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, Marked {^    public init(aBuilder: SendableInstantiator<A>, thing: Thing?) {^        self.aBuilder = aBuilder^        self.thing = thing^    }^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Received(onlyIfAvailable: true) public let thing: Thing?^    public var marker = ""^}
	R~public final class Thing {^    public init() {}^    public var count = 0^}
	S~@Instantiable^public final class A: Instantiable, Marked {^    public init(bBuilder: Instantiator<B>, mid: Mid) {^        self.bBuilder = bBuilder^        self.mid = mid^    }^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let mid: Mid^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, Marked {^    public init(sBuilder: SendableInstantiator<S>) { self.sBuilder = sBuilder }^    @Instantiated public let sBuilder: SendableInstantiator<S>^    public var marker = ""^}
	S~@Instantiable^public final class S: Instantiable, Marked {^    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }^    @Instantiated public let aBuilder: Instantiator<A>^    public var marker = ""^}
	S~@Instantiable^public final class A: Instantiable, Marked {^    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<Leaf>) {^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^    }^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<Leaf>^    public var marker = ""^}
	S~@Instantiable^public final class Other: Instantiable, Marked {^    public init(aBuilder: Instantiator<Leaf>) { self.aBuilder = aBuilder }^    @Instantiated public let aBuilder: Instantiator<Leaf>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, Marked {^    public init(other: Other, aBuilder: Instantiator<A>) {^        self.other = other^        self.aBuilder = aBuilder^    }^    @Instantiated public let other: Other^    @Instantiated public let aBuilder: Instantiator<A>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, Marked {^    public init(aBuilder: Instantiator<A>, other: Other) {^        self.aBuilder = aBuilder^        self.other = other^    }^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let other: Other^    public var marker = ""^}
	S~@Instantiable^public final class A: Instantiable, Marked {^    public init(bBuilder: Instantiator<B>, other: Other, aBuilder: Instantiator<Leaf>) {^        self.bBuilder = bBuilder^        self.other = other^        self.aBuilder = aBuilder^    }^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let other: Other^    @Instantiated public let aBuilder: Instantiator<Leaf>^    public var marker = ""^}
	S~@Instantiable^public final class C: Instantiable, Marked {^    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }^    @Instantiated public let aBuilder: Instantiator<A>^    public var marker = ""^}
	S~@Instantiable^public final class Other: Instantiable, Marked {^    public init(cBuilder: Instantiator<C>, aBuilder: Instantiator<Leaf>, aBuilder_Leaf: Instantiator<Leaf>) {^        self.cBuilder = cBuilder^        self.aBuilder = aBuilder^        self.aBuilder_Leaf = aBuilder_Leaf^    }^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let aBuilder: Instantiator<Leaf>^    @Instantiated public let aBuilder_Leaf: Instantiator<Leaf>^    public var marker = ""^}
	S~@Instantiable^public final class Child: Instantiable, Marked {^    public init(parentBuilder: Instantiator<Parent>, spareBuilder: Instantiator<Parent>) {^        self.parentBuilder = parentBuilder^        self.spareBuilder = spareBuilder^    }^^    @Instantiated public let parentBuilder: Instantiator<Parent>^    @Instantiated public let spareBuilder: Instantiator<Parent>^    public var marker = ""^}
	S~@Instantiable^public final class Parent: Instantiable, Marked {^    public init(childBuilder: Instantiator<Child>, state: State = State()) {^        self.childBuilder = childBuilder^        self.state = state^    }^^    @Instantiated public let childBuilder: Instantiator<Child>^    let state: State^    public var marker = ""^}
	S~@Instantiable^public final class Child: Instantiable, Marked {^    public init(parentBuilder: Instantiator<Parent>, ring: Ring) {^        self.parentBuilder = parentBuilder^        self.ring = ring^    }^^    @Instantiated public let parentBuilder: Instantiator<Parent>^    @Instantiated public let ring: Ring^    public var marker = ""^}
	S~@Instantiable^public final class Ring: Instantiable, Marked {^    public init(linkBuilder: Instantiator<Link>, state: State = State()) {^        self.linkBuilder = linkBuilder^        self.state = state^    }^^    @Instantiated public let linkBuilder: Instantiator<Link>^    let state: State^    public var marker = ""^}
	S~@Instantiable^public final class Link: Instantiable, Marked {^    public init(ringBuilder: Instantiator<Ring>) {^        self.ringBuilder = ringBuilder^    }^^    @Instantiated public let ringBuilder: Instantiator<Ring>^    public var marker = ""^}
	S~@Instantiable^public final class Child: Instantiable, Marked {^    public init(parentBuilder: Instantiator<Parent>, holder: Holder) {^        self.parentBuilder = parentBuilder^        self.holder = holder^    }^^    @Instantiated public let parentBuilder: Instantiator<Parent>^    @Instantiated public let holder: Holder^    public var marker = ""^}
	S~@Instantiable^public final class Holder: Instantiable, Marked {^    public init(parent: Parent) {^        self.parent = parent^    }^^    @Instantiated public let parent: Parent^    public var marker = ""^}
	S~@Instantiable^public final class Twig: Instantiable, Marked {^    public init(state: State = State()) {^        self.state = state^    }^^    let state: State^    public var marker = ""^}
	S~@Instantiable^public final class Parent: Instantiable, Marked {^    public init(childBuilder: Instantiator<Child>, twigBuilder: Instantiator<Twig>) {^        self.childBuilder = childBuilder^        self.twigBuilder = twigBuilder^    }^^    @Instantiated public let childBuilder: Instantiator<Child>^    @Instantiated public let twigBuilder: Instantiator<Twig>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, Marked {^    public init(session: Session, screenBuilder: Instantiator<Screen>) {^        self.session = session^        self.screenBuilder = screenBuilder^    }^    @Instantiated public let session: Session^    @Instantiated public let screenBuilder: Instantiator<Screen>^    public var marker = ""^}
	S~@Instantiable^public final class Screen: Instantiable, Marked {^    public init(session: Session, stepBuilder: Instantiator<Step>) {^        self.session = session^        self.stepBuilder = stepBuilder^    }^    @Received public let session: Session^    @Instantiated public let stepBuilder: Instantiator<Step>^    public var marker = ""^}
	C~generateMock: true~Root~Instantiable~public~87,324
	S~@Instantiable^public final class Child: Instantiable, Marked {^    public init(parentBuilder: Instantiator<Parent>, leafBuilder: Instantiator<Leaf>, twig: Twig) {^        self.parentBuilder = parentBuilder^        self.leafBuilder = leafBuilder^        self.twig = twig^    }^^    @Instantiated public let parentBuilder: Instantiator<Parent>^    @Instantiated public let leafBuilder: Instantiator<Leaf>^    @Instantiated public let twig: Twig^    public var marker = ""^}
	S~@Instantiable^public final class Leaf: Instantiable, Marked {^    public init(budBuilder: Instantiator<Bud>, state: State = State()) {^        self.budBuilder = budBuilder^        self.state = state^    }^^    @Instantiated public let budBuilder: Instantiator<Bud>^    let state: State^    public var marker = ""^}
	S~@Instantiable^public final class Bud: Instantiable, Marked {^    public init(state: State = State()) {^        self.state = state^    }^^    let state: State^    public var marker = ""^}
	S~@Instantiable^public final class Other: Instantiable, Marked {^    public init(aBuilder: Instantiator<Leaf>, aBuilder_Leaf: Instantiator<Twig>) {^        self.aBuilder = aBuilder^        self.aBuilder_Leaf = aBuilder_Leaf^    }^    @Instantiated public let aBuilder: Instantiator<Leaf>^    @Instantiated public let aBuilder_Leaf: Instantiator<Twig>^    public var marker = ""^}
	S~@Instantiable^public final class Twig: Instantiable, Marked {^    public init() {}^    public var marker = ""^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(holder: Holder, aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {^        self.holder = holder^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let holder: Holder^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^}
	R~@Instantiable^public struct A: Instantiable, Marked {^    public init(bBuilder: Instantiator<B>, leaf: Leaf) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received public let bBuilder: Instantiator<B>^    @Instantiated public let leaf: Leaf^^    public var marker = "built"^}
	R~@Instantiable^public struct B: Instantiable, Marked {^    public init(aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^    }^^    @Received public let aBuilder: Instantiator<A>^^    public var marker = "built"^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(screenBuilder: Instantiator<Screen>) {^        self.screenBuilder = screenBuilder^    }^^    @Instantiated public let screenBuilder: Instantiator<Screen>^}
	R~@Instantiable^public struct Screen: Instantiable, Marked {^    public init(stepBuilder: Instantiator<Step>, detail: Detail) {^        self.stepBuilder = stepBuilder^        self.detail = detail^    }^^    @Instantiated public let stepBuilder: Instantiator<Step>^    @Instantiated public let detail: Detail^^    public var marker = "built"^}
	R~@Instantiable^public struct Detail: Instantiable, Marked {^    public init(screenBuilder: Instantiator<Screen>) {^        self.screenBuilder = screenBuilder^    }^^    @Received public let screenBuilder: Instantiator<Screen>^^    public var marker = "built"^}
	R~@Instantiable^public struct Step: Instantiable, Marked {^    public init(screenBuilder: Instantiator<Screen>) {^        self.screenBuilder = screenBuilder^    }^^    @Instantiated public let screenBuilder: Instantiator<Screen>^^    public var marker = "built"^}
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, Marked {^    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>?) {^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Received(onlyIfAvailable: true) public let cBuilder: Instantiator<C>?^^    public var marker = "built"^}
	R~@Instantiable^public struct B: Instantiable, Marked {^    public init(cBuilder: Instantiator<C>) {^        self.cBuilder = cBuilder^    }^^    @Instantiated public let cBuilder: Instantiator<C>^^    public var marker = "built"^}
	R~@Instantiable^public struct C: Instantiable, Marked {^    public init(aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^^    public var marker = "built"^}
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, Marked {^    public init(holderBuilder: Instantiator<Holder>, bBuilder: Instantiator<B>?) {^        self.holderBuilder = holderBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let holderBuilder: Instantiator<Holder>^    @Received(onlyIfAvailable: true) public let bBuilder: Instantiator<B>?^^    public var marker = "built"^}
	R~@Instantiable^public struct Holder: Instantiable, Marked {^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^^    public var marker = "built"^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(first: First, second: Second) {^        self.first = first^        self.second = second^    }^^    @Instantiated public let first: First^    @Instantiated public let second: Second^}
	R~@Instantiable^public struct First: Instantiable {^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^}
	R~@Instantiable^public struct Second: Instantiable {^    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^}
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, Marked {^    public init(bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^    }^^    @Received public let bBuilder: Instantiator<B>^^    public var marker = "built"^}
	R~@Instantiable^public struct B: Instantiable, Marked {^    public init(aBuilder: Instantiator<A>?, cBuilder: Instantiator<C>) {^        self.aBuilder = aBuilder^        self.cBuilder = cBuilder^    }^^    @Received(onlyIfAvailable: true) public let aBuilder: Instantiator<A>?^    @Instantiated public let cBuilder: Instantiator<C>^^    public var marker = "built"^}
	R~@Instantiable^public struct C: Instantiable, Marked {^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^^    public var marker = "built"^}
	R~@Instantiable^public struct C: Instantiable, Marked {^    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^^    public var marker = "built"^}
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, Marked {^    public init(bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^    }^^    @Received public let bBuilder: SendableInstantiator<B>^^    public var marker = "built"^}
	R~@Instantiable^public struct B: Instantiable, Marked {^    public init(aBuilder: SendableInstantiator<A>?, cBuilder: SendableInstantiator<C>) {^        self.aBuilder = aBuilder^        self.cBuilder = cBuilder^    }^^    @Received(onlyIfAvailable: true) public let aBuilder: SendableInstantiator<A>?^    @Instantiated public let cBuilder: SendableInstantiator<C>^^    public var marker = "built"^}
	R~@Instantiable^public struct C: Instantiable, Marked {^    public init(bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^^    public var marker = "built"^}
	R~@Instantiable^public struct A: Instantiable, Marked {^    public init(bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^    }^^    @Received public let bBuilder: SendableInstantiator<B>^^    public var marker = "built"^}
	R~@Instantiable(generateMock: true)^public struct R: Instantiable, Marked {^    public init(aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^^    public var marker = "built"^}
	R~@Instantiable(generateMock: true)^public struct R: Instantiable, Marked {^    public init(bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^^    public var marker = "built"^}
	R~@Instantiable^public struct L: Instantiable, Marked, Sendable {^    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^^    public var marker = "built"^}
	R~@Instantiable(generateMock: true)^public struct R: Instantiable, Marked {^    public init(level: L, aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {^        self.level = level^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let level: L^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^^    public var marker = "built"^}
	R~@Instantiable^public struct A: Instantiable, Marked, Sendable {^    public init(bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^    }^^    @Received public let bBuilder: SendableInstantiator<B>^^    public var marker = "built"^}
	R~@Instantiable^public struct B: Instantiable, Marked, Sendable {^    public init(aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^    }^^    @Received public let aBuilder: SendableInstantiator<A>^^    public var marker = "built"^}
	R~@Instantiable^public struct Holder: Instantiable, Marked {^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, cBuilder: Instantiator<C>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let cBuilder: Instantiator<C>^^    public var marker = "built"^}
	R~@Instantiable^public struct B: Instantiable, Marked {^    public init(aBuilder: Instantiator<A>, cBuilder: Instantiator<C>) {^        self.aBuilder = aBuilder^        self.cBuilder = cBuilder^    }^^    @Received public let aBuilder: Instantiator<A>^    @Received public let cBuilder: Instantiator<C>^^    public var marker = "built"^}
	R~@Instantiable^public struct C: Instantiable, Marked {^    public init(aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^    }^^    @Received public let aBuilder: Instantiator<A>^^    public var marker = "built"^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^}
	C~generateMock: true~A~Instantiable, Sendable~public~115,325
	S~@Instantiable^public final class B: Instantiable, Sendable {^    public init(aBuilder: SendableInstantiator<A>?) {^        self.aBuilder = aBuilder^        marker = "built"^    }^    public init(aBuilder: SendableInstantiator<A>?, marker: String) {^        self.aBuilder = aBuilder^        self.marker = marker^    }^    @Received(onlyIfAvailable: true) public let aBuilder: SendableInstantiator<A>?^    public let marker: String^}
	C~~C~Instantiable, Sendable~public~117,118
	C~~Child0~Instantiable~public~
	C~~Child1~Instantiable~public~
	C~~Child10~Instantiable~public~
	C~~Child11~Instantiable~public~
	C~~Child12~Instantiable~public~
	C~~Child13~Instantiable~public~
	C~~Child14~Instantiable~public~
	C~~Child15~Instantiable~public~
	C~~Child16~Instantiable~public~
	C~~Child17~Instantiable~public~
	C~~Child18~Instantiable~public~
	C~~Child19~Instantiable~public~
	C~~Child2~Instantiable~public~
	C~~Child3~Instantiable~public~
	C~~Child4~Instantiable~public~
	C~~Child5~Instantiable~public~
	C~~Child6~Instantiable~public~
	C~~Child7~Instantiable~public~
	C~~Child8~Instantiable~public~
	C~~Child9~Instantiable~public~
	C~generateMock: true~Root~Instantiable~public~326,327,328,329,330,331,332,333,334,335,336,337,338,339,340,341,342,343,344,345
	C~~A~Instantiable~public~346
	C~generateMock: true~LoopRoot~Instantiable~public~74,72
	S~@Instantiable^public final class A: Instantiable {^    public init(rootBuilder: Instantiator<Root>?, bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.rootBuilder = rootBuilder^        self.bBuilder = bBuilder^        self.stamp = stamp^    }^    @Received(onlyIfAvailable: true) public let rootBuilder: Instantiator<Root>?^    @Instantiated public let bBuilder: Instantiator<B>^    let stamp: Stamp^}
	S~@Instantiable^public final class B: Instantiable {^    public init(aBuilder: Instantiator<A>, rootBuilder: Instantiator<Root>, stamp: Stamp = Stamp()) {^        self.aBuilder = aBuilder^        self.rootBuilder = rootBuilder^        self.stamp = stamp^    }^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let rootBuilder: Instantiator<Root>^    let stamp: Stamp^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.aBuilder = aBuilder^        self.stamp = stamp^    }^    @Received public let aBuilder: Instantiator<A>^    let stamp: Stamp^}
	C~generateMock: true~Root~Instantiable~public~91,97,98,99
	C~~Holder~Instantiable, @unchecked Sendable~public~74,72
	C~generateMock: true~Root~Instantiable~public~347
	C~~Level~Instantiable~public~74,72
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, level: Level, stamp: Stamp = Stamp()) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.level = level^        self.stamp = stamp^    }^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let level: Level^    let stamp: Stamp^}
	C~generateMock: true~Root~Instantiable~public~74,72,119,120
	S~@Instantiable^public final class A: Instantiable {^    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.aBuilder = aBuilder^        self.stamp = stamp^    }^    @Received public let aBuilder: Instantiator<A>^    let stamp: Stamp^}
	C~~Holder~Instantiable~public~74
	C~generateMock: true~Root~Instantiable~public~74,348
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(rootBuilder: SendableInstantiator<Root>?, bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {^        self.rootBuilder = rootBuilder^        self.bBuilder = bBuilder^        self.stamp = stamp^    }^    @Received(onlyIfAvailable: true) public let rootBuilder: SendableInstantiator<Root>?^    @Instantiated public let bBuilder: SendableInstantiator<B>^    let stamp: Stamp^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, rootBuilder: SendableInstantiator<Root>, stamp: Stamp = Stamp()) {^        self.aBuilder = aBuilder^        self.rootBuilder = rootBuilder^        self.stamp = stamp^    }^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let rootBuilder: SendableInstantiator<Root>^    let stamp: Stamp^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {^        self.aBuilder = aBuilder^        self.stamp = stamp^    }^    @Received public let aBuilder: SendableInstantiator<A>^    let stamp: Stamp^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(rootBuilder: SendableInstantiator<Root>?, bBuilder: SendableInstantiator<B>, title: String = "default", count: Int = -1, ratio: Double = 0.5) {^        self.rootBuilder = rootBuilder^        self.bBuilder = bBuilder^        self.title = title^        self.count = count^        self.ratio = ratio^    }^    @Received(onlyIfAvailable: true) public let rootBuilder: SendableInstantiator<Root>?^    @Instantiated public let bBuilder: SendableInstantiator<B>^    let title: String^    let count: Int^    let ratio: Double^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, rootBuilder: SendableInstantiator<Root>, isEnabled: Bool = true, scale: Float = -2, pollInterval: @autoclosure @escaping () -> Int = 3) {^        self.aBuilder = aBuilder^        self.rootBuilder = rootBuilder^        self.isEnabled = isEnabled^        self.scale = scale^        self.pollInterval = pollInterval()^    }^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let rootBuilder: SendableInstantiator<Root>^    let isEnabled: Bool^    let scale: Float^    let pollInterval: Int^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, isEnabled: Bool = false, note: String? = nil) {^        self.aBuilder = aBuilder^        self.isEnabled = isEnabled^        self.note = note^    }^    @Received public let aBuilder: SendableInstantiator<A>^    let isEnabled: Bool^    let note: String?^}
	C~~A~Instantiable~public~72,198
	C~~B~Instantiable~public~200
	C~generateMock: true~Root~Instantiable~public~200
	C~~A~Instantiable, Sendable~public~115,325
	C~~C~Instantiable, Sendable~public~349
	C~generateMock: true~Root~Instantiable~public~117,118
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>?, cBuilder: SendableInstantiator<C>, stamp: Stamp = Stamp()) {^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.stamp = stamp^    }^    @Received(onlyIfAvailable: true) public let bBuilder: SendableInstantiator<B>?^    @Instantiated public let cBuilder: SendableInstantiator<C>^    let stamp: Stamp^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {^        self.aBuilder = aBuilder^        self.stamp = stamp^    }^    @Received public let aBuilder: SendableInstantiator<A>^    let stamp: Stamp^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.stamp = stamp^    }^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    let stamp: Stamp^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.stamp = stamp^    }^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    let stamp: Stamp^}
	C~~A~Instantiable, Sendable~public~117,350
	C~~B~Instantiable, Sendable~public~351
	C~generateMock: true~Root~Instantiable, Sendable~public~117,118,352
	S~@Instantiable^public final class A: Instantiable {^    let stamp: Stamp^    public init(rootBuilder: Instantiator<Root>, bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.rootBuilder = rootBuilder^        self.bBuilder = bBuilder^        self.stamp = stamp^    }^    @Received public let rootBuilder: Instantiator<Root>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable {^    let stamp: Stamp^    public init(aBuilder: Instantiator<A>, rootBuilder: Instantiator<Root>, stamp: Stamp = Stamp()) {^        self.aBuilder = aBuilder^        self.rootBuilder = rootBuilder^        self.stamp = stamp^    }^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let rootBuilder: Instantiator<Root>^}
	C~~Leaf0~Instantiable~public~
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    let stamp: Stamp^    public init(aBuilder: Instantiator<A>, childLeaf0: Leaf0, stamp: Stamp = Stamp()) {^        self.aBuilder = aBuilder^        self.childLeaf0 = childLeaf0^        self.stamp = stamp^    }^    @Received public let aBuilder: Instantiator<A>^    @Instantiated public let childLeaf0: Leaf0^}
	R~public final class Stamp {^    public init() {}^}
	C~~Leaf1~Instantiable~public~
	C~~Leaf2~Instantiable~public~
	C~~Leaf3~Instantiable~public~
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    let stamp: Stamp^    public init(aBuilder: Instantiator<A>, childLeaf0: Leaf0, childLeaf1: Leaf1, childLeaf2: Leaf2, childLeaf3: Leaf3, stamp: Stamp = Stamp()) {^        self.aBuilder = aBuilder^        self.childLeaf0 = childLeaf0^        self.childLeaf1 = childLeaf1^        self.childLeaf2 = childLeaf2^        self.childLeaf3 = childLeaf3^        self.stamp = stamp^    }^    @Received public let aBuilder: Instantiator<A>^    @Instantiated public let childLeaf0: Leaf0^    @Instantiated public let childLeaf1: Leaf1^    @Instantiated public let childLeaf2: Leaf2^    @Instantiated public let childLeaf3: Leaf3^}
	C~~Leaf10~Instantiable~public~
	C~~Leaf11~Instantiable~public~
	C~~Leaf12~Instantiable~public~
	C~~Leaf13~Instantiable~public~
	C~~Leaf14~Instantiable~public~
	C~~Leaf15~Instantiable~public~
	C~~Leaf4~Instantiable~public~
	C~~Leaf5~Instantiable~public~
	C~~Leaf6~Instantiable~public~
	C~~Leaf7~Instantiable~public~
	C~~Leaf8~Instantiable~public~
	C~~Leaf9~Instantiable~public~
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    let stamp: Stamp^    public init(aBuilder: Instantiator<A>, childLeaf0: Leaf0, childLeaf1: Leaf1, childLeaf2: Leaf2, childLeaf3: Leaf3, childLeaf4: Leaf4, childLeaf5: Leaf5, childLeaf6: Leaf6, childLeaf7: Leaf7, childLeaf8: Leaf8, childLeaf9: Leaf9, childLeaf10: Leaf10, childLeaf11: Leaf11, childLeaf12: Leaf12, childLeaf13: Leaf13, childLeaf14: Leaf14, childLeaf15: Leaf15, stamp: Stamp = Stamp()) {^        self.aBuilder = aBuilder^        self.childLeaf0 = childLeaf0^        self.childLeaf1 = childLeaf1^        self.childLeaf2 = childLeaf2^        self.childLeaf3 = childLeaf3^        self.childLeaf4 = childLeaf4^        self.childLeaf5 = childLeaf5^        self.childLeaf6 = childLeaf6^        self.childLeaf7 = childLeaf7^        self.childLeaf8 = childLeaf8^        self.childLeaf9 = childLeaf9^        self.childLeaf10 = childLeaf10^        self.childLeaf11 = childLeaf11^        self.childLeaf12 = childLeaf12^        self.childLeaf13 = childLeaf13^        self.childLeaf14 = childLeaf14^        self.childLeaf15 = childLeaf15^        self.stamp = stamp^    }^    @Received public let aBuilder: Instantiator<A>^    @Instantiated public let childLeaf0: Leaf0^    @Instantiated public let childLeaf1: Leaf1^    @Instantiated public let childLeaf2: Leaf2^    @Instantiated public let childLeaf3: Leaf3^    @Instantiated public let childLeaf4: Leaf4^    @Instantiated public let childLeaf5: Leaf5^    @Instantiated public let childLeaf6: Leaf6^    @Instantiated public let childLeaf7: Leaf7^    @Instantiated public let childLeaf8: Leaf8^    @Instantiated public let childLeaf9: Leaf9^    @Instantiated public let childLeaf10: Leaf10^    @Instantiated public let childLeaf11: Leaf11^    @Instantiated public let childLeaf12: Leaf12^    @Instantiated public let childLeaf13: Leaf13^    @Instantiated public let childLeaf14: Leaf14^    @Instantiated public let childLeaf15: Leaf15^}
	C~~Detail~Instantiable~public~
	C~~Holder~Instantiable~public~92
	C~~Leaf~Instantiable~public~122,18
	C~generateMock: true~Screen~Instantiable~public~123,124,348
	C~generateMock: true~Screen~Instantiable~public~123,348,124
	C~~Forwarding~Instantiable~public~136,137
	C~~Leaf~Instantiable~public~353
	C~~Middle~Instantiable~public~92
	C~~Plain~Instantiable~public~136
	C~generateMock: true~Root~Instantiable~public~144,143,142
	C~~Leaf~Instantiable~public~354
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~355,348,356
	C~~Holder~Instantiable, @unchecked Sendable~public~357
	C~~Outer~Instantiable, @unchecked Sendable~public~358
	C~~Middle~Instantiable, @unchecked Sendable~public~356
	S~@Instantiable^public final class Inner: Instantiable, @unchecked Sendable {^    public init() {}^    public var marker = ""^}
	R~@Instantiable^public struct Parent: Instantiable {^    public init(childBuilder: Instantiator<Child>) {^        self.childBuilder = childBuilder^    }^^    @Instantiated public let childBuilder: Instantiator<Child>^    public var marker = ""^}
	R~@Instantiable^public struct Child: Instantiable {^    public init(helper: Helper, helperBuilder: Instantiator<Helper>) {^        self.helper = helper^        self.helperBuilder = helperBuilder^    }^^    @Instantiated public let helper: Helper^    @Instantiated public let helperBuilder: Instantiator<Helper>^    public var marker = ""^}
	R~@Instantiable^public struct Helper: Instantiable {^    public init() {}^    public var marker = ""^}
	R~@Instantiable^public struct Parent: Instantiable, Sendable {^    public init(childBuilder: SendableInstantiator<Child>, gauge: Gauge) {^        self.childBuilder = childBuilder^        self.gauge = gauge^    }^^    @Instantiated public let childBuilder: SendableInstantiator<Child>^    @Instantiated public let gauge: Gauge^    public var marker = ""^}
	R~@Instantiable^public struct Child: Instantiable, Sendable {^    public init(helper: Helper) {^        self.helper = helper^    }^^    @Instantiated public let helper: Helper^    public var marker = ""^}
	R~@Instantiable^public struct Helper: Instantiable, Sendable {^    public init() {}^    public var marker = ""^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~357
	C~~Outer~Instantiable, @unchecked Sendable~public~359
	C~~Repeating~Instantiable, @unchecked Sendable~public~359,109
	S~@Instantiable^public final class Leaf: Instantiable, @unchecked Sendable {^    public init() {}^    public var marker = ""^}
	C~generateMock: true~Root~Instantiable, Sendable~public~360,167
	R~public final class Unbuildable: Sendable {^    public init(marker: String) {^        self.marker = marker^    }^^    public let marker: String^}
	C~~Middle~Instantiable, Sendable~public~361,362
	C~~Leaf~Instantiable, Sendable~public~363
	R~@Instantiable^public struct Parent: Instantiable {^    public init(child: Child) {^        self.child = child^    }^^    @Instantiated public let child: Child^    public var marker = ""^}
	R~@Instantiable^public struct Child: Instantiable {^    public init(helperBuilder: Instantiator<Helper>) {^        self.helperBuilder = helperBuilder^    }^^    @Instantiated public let helperBuilder: Instantiator<Helper>^    public var marker = ""^}
	R~@Instantiable^public struct Helper: Instantiable {^    public init(leaf: Leaf, leafBuilder: Instantiator<Leaf>) {^        self.leaf = leaf^        self.leafBuilder = leafBuilder^    }^^    @Instantiated public let leaf: Leaf^    @Instantiated public let leafBuilder: Instantiator<Leaf>^    public var marker = ""^}
	R~@Instantiable^public struct Leaf: Instantiable {^    public init() {}^    public var marker = ""^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(firstBuilder: SendableInstantiator<First>, second: Second) {^        self.firstBuilder = firstBuilder^        self.second = second^    }^^    @Instantiated public let firstBuilder: SendableInstantiator<First>^    @Instantiated public let second: Second^}
	R~@Instantiable^public struct First: Instantiable, Sendable {^    public init(middle: Middle) {^        self.middle = middle^    }^^    @Instantiated public let middle: Middle^    public var marker = ""^}
	R~@Instantiable^public struct Middle: Instantiable, Sendable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^    public var marker = ""^}
	R~@Instantiable^public struct Second: Instantiable {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Instantiated public let shared: Shared^    public var marker = ""^}
	R~@Instantiable^public struct Shared: Instantiable, Sendable {^    public init(helper: Helper) {^        self.helper = helper^    }^^    @Instantiated public let helper: Helper^    public var marker = ""^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(firstBuilder: SendableInstantiator<First>, second: Second, loopBuilder: Instantiator<Loop>) {^        self.firstBuilder = firstBuilder^        self.second = second^        self.loopBuilder = loopBuilder^    }^^    @Instantiated public let firstBuilder: SendableInstantiator<First>^    @Instantiated public let second: Second^    @Instantiated public let loopBuilder: Instantiator<Loop>^}
	C~~Loop~Instantiable~public~364
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public init(rootBuilder: Instantiator<Root>, middleBuilder: Instantiator<Middle>) {^        self.rootBuilder = rootBuilder^        self.middleBuilder = middleBuilder^    }^^    @Instantiated public let rootBuilder: Instantiator<Root>^    @Instantiated public let middleBuilder: Instantiator<Middle>^    public var marker = ""^}
	C~~Middle~Instantiable~public~362
	S~@Instantiable^public final class Leaf: Instantiable, @unchecked Sendable {^    public init(leafBuilder: Instantiator<Leaf>) {^        self.leafBuilder = leafBuilder^    }^^    @Instantiated public let leafBuilder: Instantiator<Leaf>^    public var marker = ""^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~365,366
	S~@Instantiable^public final class Loop: Instantiable, @unchecked Sendable {^    public init(loopBuilder: SendableInstantiator<Loop>?) {^        self.loopBuilder = loopBuilder^    }^^    @Received(onlyIfAvailable: true) public let loopBuilder: SendableInstantiator<Loop>?^    public var marker = ""^}
	R~@Instantiable^public struct First: Instantiable, Sendable {^    public init(childBuilder: SendableInstantiator<Child>) {^        self.childBuilder = childBuilder^    }^^    @Instantiated public let childBuilder: SendableInstantiator<Child>^    public var marker = ""^}
	R~@Instantiable^public struct Second: Instantiable {^    public init(childBuilder: SendableInstantiator<Child>) {^        self.childBuilder = childBuilder^    }^^    @Instantiated public let childBuilder: SendableInstantiator<Child>^    public var marker = ""^}
	R~@Instantiable^public struct First: Instantiable {^    public init(childBuilder: SendableInstantiator<Child>) {^        self.childBuilder = childBuilder^    }^^    @Instantiated public let childBuilder: SendableInstantiator<Child>^    public var marker = ""^}
	R~@Instantiable^public struct Gauge: Instantiable, Sendable {^    public init(pin: Pin) {^        self.pin = pin^    }^^    @Instantiated public let pin: Pin^    public var marker = ""^}
	R~@Instantiable^public struct Pin: Instantiable, Sendable {^    public init() {}^    public var marker = ""^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(firstBuilder: SendableInstantiator<Middle>, secondBuilder: SendableInstantiator<Middle>) {^        self.firstBuilder = firstBuilder^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let firstBuilder: SendableInstantiator<Middle>^    @Instantiated public let secondBuilder: SendableInstantiator<Middle>^}
	R~@Instantiable^public struct Middle: Instantiable {^    public init(leafBuilder: SendableInstantiator<Leaf>) {^        self.leafBuilder = leafBuilder^    }^^    @Instantiated public let leafBuilder: SendableInstantiator<Leaf>^}
	C~generateMock: true~Root~Instantiable, Sendable~public~367,368,167
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~355,348
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(firstBuilder: SendableInstantiator<Middle>, secondBuilder: SendableInstantiator<Middle>, ping: Ping) {^        self.firstBuilder = firstBuilder^        self.secondBuilder = secondBuilder^        self.ping = ping^    }^^    @Instantiated public let firstBuilder: SendableInstantiator<Middle>^    @Instantiated public let secondBuilder: SendableInstantiator<Middle>^    @Instantiated public let ping: Ping^}
	R~@Instantiable^public struct Middle: Instantiable {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable^public struct Ping: Instantiable {^    public init(pongBuilder: Instantiator<Pong>) {^        self.pongBuilder = pongBuilder^    }^^    @Instantiated public let pongBuilder: Instantiator<Pong>^}
	R~@Instantiable^public struct Pong: Instantiable {^    public init(pingBuilder: Instantiator<Ping>) {^        self.pingBuilder = pingBuilder^    }^^    @Instantiated public let pingBuilder: Instantiator<Ping>^}
	R~@Instantiable^public struct User: Instantiable {^    public init() {}^}
	R~@Instantiable(generateMock: .public)^public struct F: Instantiable {^    init(user: User, api: any Api) {^        self.user = user^        self.api = api^    }^^    @Received public let user: User^    @Instantiated public let api: any Api^}
	R~@Instantiable^public struct Draft: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct G: Instantiable {^    public init(user: Draft) {^        self.user = user^    }^^    @Received public let user: Draft^}
	C~generateMock: .public~Badge~Instantiable~public~178
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public init(session: Session, screen: Screen, secondScreen: Screen) {^        self.secondScreen = secondScreen^        self.session = session^        self.screen = screen^    }^^    @Instantiated public let session: Session^    @Instantiated public let screen: Screen^    @Instantiated public let secondScreen: Screen^}
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~59
	C~generateMock: .public~Screen~Instantiable~~158,50
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~162
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~82
	C~~Cache~Instantiable~public~162
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~159
	C~generateMock: .public~Node~Instantiable~~38,169
	C~~Step~Instantiable~public~369
	C~generateMock: true~Root~Instantiable~public~370
	C~fulfillingAdditionalTypes: [Api.self]~Live~Instantiable, Api~public~
	S~@Instantiable(fulfillingAdditionalTypes: [Service.self])^public final class DefaultService: Service, Instantiable {^    let count: Int^    public init(gadget: Gadget, count: Int = 0) {^        self.count = count^        self.gadget = gadget^    }^^    @Instantiated public let gadget: Gadget^}
	R~public protocol ServiceSendable {}
	R~@Instantiable(generateMock: .public)^public struct Screen: Instantiable {^    init(markReader: MarkReader, mark: Mark, service: any Service, serviceSendable: any ServiceSendable) {^        self.markReader = markReader^        self.mark = mark^        self.service = service^        self.serviceSendable = serviceSendable^    }^^    @Instantiated public let markReader: MarkReader^    @Instantiated public let mark: Mark^    @Instantiated public let service: any Service^    @Instantiated public let serviceSendable: any ServiceSendable^}
	C~~MarkReader~Instantiable~public~201
	R~@Instantiable(fulfillingAdditionalTypes: [Service.self])^public struct LiveService: Service, Instantiable {^    public init() {}^}
	C~generateMock: .public~Root~Instantiable~public~348
	C~~Holder~Instantiable~public~53
	C~generateMock: .public~Screen~Instantiable~~50,111
	C~~Detail~Instantiable~~1,50
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~371
	C~generateMock: .public~Screen~Instantiable~~159,158
	C~generateMock: .public~Root~Instantiable~public~372,373
	R~public protocol GadgetApi {}
	R~public protocol KitPartApi {}
	C~fulfillingAdditionalTypes: [GadgetApi.self], generateMock: .public~KitGadget~Instantiable, GadgetApi~~374
	C~fulfillingAdditionalTypes: [KitPartApi.self]~KitPartImpl~Instantiable, KitPartApi~public~
	C~~Widget~Instantiable~public~375
	C~generateMock: true~Root~Instantiable~public~168
	C~~Left~Instantiable, @unchecked Sendable~public~376
	C~~Right~Instantiable, @unchecked Sendable~public~376
	C~generateMock: .public~Screen~Instantiable~public~377,378
	S~@Instantiable^public final class Shared: Instantiable, @unchecked Sendable {^    public init(timeout: Int = 30) {^        self.timeout = timeout^    }^^    let timeout: Int^}
	R~@Instantiable^public struct Left: Instantiable {^    public init(screen: Screen) {^        self.screen = screen^    }^^    @Instantiated public let screen: Screen^}
	R~@Instantiable^public struct Right: Instantiable {^    public init(screen: Screen) {^        self.screen = screen^    }^^    @Instantiated public let screen: Screen^}
	R~@Instantiable(generateDependencyTree: true)^public struct Home: Instantiable {^    public init(left: Left) {^        self.left = left^    }^^    @Instantiated public let left: Left^}
	R~@Instantiable^public struct A: Instantiable {^    public init(c: C, service: Service) {^        self.c = c^        self.service = service^    }^^    @Instantiated public let c: C^    @Instantiated public let service: Service^}
	R~@Instantiable^public struct C: Instantiable {^    public init(p1Builder: Instantiator<P1>) {^        self.p1Builder = p1Builder^    }^^    @Instantiated public let p1Builder: Instantiator<P1>^}
	R~@Instantiable^public struct P1: Instantiable {^    public init(a: A) {^        self.a = a^    }^^    @Instantiated public let a: A^}
	R~@Instantiable(generateDependencyTree: true)^public struct Service: Instantiable {^    public init(userService: any UserService) {^        self.userService = userService^    }^^    @Instantiated public let userService: any UserService^}
	R~@Instantiable(fulfillingAdditionalTypes: [UserService.self])^public struct DefaultUserService: Instantiable, UserService {^    public init(c: C) {^        self.c = c^    }^^    @Instantiated public let c: C^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(p1Builder: Instantiator<P1>) {^        self.p1Builder = p1Builder^    }^^    @Instantiated public let p1Builder: Instantiator<P1>^}
	C~generateMock: .public~Service~Instantiable~~193
	C~generateMock: .public~Service~Instantiable~~379,38
	C~~LoopA~Instantiable~public~380
	C~~LoopB~Instantiable~public~193,381
	C~generateMock: .public~Client~Instantiable~~38
	S~@Instantiable^public final class B: Instantiable {^    let makeIdentifierText: String?^    public init(aBuilder: Instantiator<A>, cBuilder: Instantiator<C>, makeIdentifier: (() -> String)?) {^        self.aBuilder = aBuilder^        self.cBuilder = cBuilder^        self.makeIdentifier = makeIdentifier^        self.makeIdentifierText = makeIdentifier?()^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated(onlyIfAvailable: true) public let makeIdentifier: (() -> String)?^}
	C~~C~Instantiable~public~72
	C~~Part~Instantiable~public~238,38
	C~~Step~Instantiable~public~382
	C~generateMock: .public~Service~Instantiable~~5
	C~generateMock: .public~Service~Instantiable~~16,38
	C~fulfillingAdditionalTypes: [(any Api).self]~LiveApi~Api, Instantiable~public~16
	C~generateMock: true~Root~Instantiable~public~167,50
	C~~A~Instantiable~public~72
	C~generateMock: .public~Service~Instantiable~~200,38
	C~~Child~Instantiable~public~
	C~~User~Instantiable~public~383
	C~generateMock: .public~Service~Instantiable~~324,384,38
	C~~Child~Instantiable~public~38
	C~generateMock: .public~Service~Instantiable~~30
	C~generateMock: .public~Service~Instantiable~~385,38
	C~generateMock: true~Root~Instantiable~public~386,50
	R~@Instantiable(fulfillingAdditionalTypes: [Place0.self])^public struct DefaultPlace0: Instantiable, Place0 {^    public init() {}^}
	R~@Instantiable(generateDependencyTree: true)^public struct Office: Instantiable {^    public init(first: First, second: Second) {^        self.first = first^        self.second = second^    }^^    @Instantiated public let first: First^    @Instantiated public let second: Second^}
	R~@Instantiable(generateDependencyTree: true)^public struct Office: Instantiable {^    public init(first: First, second: Second, cycling: Cycling) {^        self.first = first^        self.second = second^        self.cycling = cycling^    }^^    @Instantiated public let first: First^    @Instantiated public let second: Second^    @Instantiated public let cycling: Cycling^}
	R~@Instantiable(generateDependencyTree: true)^public struct Office: Instantiable {^    public init(first: First, second: LazySecond) {^        self.first = first^        self.second = second^    }^^    @Instantiated public let first: First^    @Instantiated public let second: LazySecond^}
	R~@Instantiable(generateDependencyTree: true)^public struct Office: Instantiable {^    public init(plain: PlainPanelHolder, erased: ErasedPanelHolder) {^        self.plain = plain^        self.erased = erased^    }^^    @Instantiated public let plain: PlainPanelHolder^    @Instantiated public let erased: ErasedPanelHolder^}
	R~@Instantiable(generateDependencyTree: true)^public struct Office: Instantiable {^    public init(first: Outer, second: OtherOuter) {^        self.first = first^        self.second = second^    }^^    @Instantiated public let first: Outer^    @Instantiated public let second: OtherOuter^}
	R~@Instantiable(generateDependencyTree: true)^public struct Office: Instantiable {^    public init(ring: RingChild) {^        self.ring = ring^    }^^    @Instantiated public let ring: RingChild^}
	R~@Instantiable(generateDependencyTree: true)^public struct Office: Instantiable {^    public init(looping: Looping) {^        self.looping = looping^    }^^    @Instantiated public let looping: Looping^}
	R~@Instantiable(generateDependencyTree: true)^public struct Office: Instantiable {^    public init(childBuilder: Instantiator<RingChild>, grandBuilder: Instantiator<RingGrand>) {^        self.childBuilder = childBuilder^        self.grandBuilder = grandBuilder^    }^^    @Instantiated public let childBuilder: Instantiator<RingChild>^    @Instantiated public let grandBuilder: Instantiator<RingGrand>^}
	R~@Instantiable(generateDependencyTree: true)^public struct Office: Instantiable {^    public init(head: TailHead) {^        self.head = head^    }^^    @Instantiated public let head: TailHead^}
	R~@Instantiable(generateDependencyTree: true)^public struct Office: Instantiable {^    public init(entryA: EntryA, entryB: EntryB) {^        self.entryA = entryA^        self.entryB = entryB^    }^^    @Instantiated public let entryA: EntryA^    @Instantiated public let entryB: EntryB^}
	R~@Instantiable(generateMock: .public)^public struct F: Instantiable {^    init(api0: any Api0, api1: any Api1) {^        self.api0 = api0^        self.api1 = api1^    }^^    @Instantiated public let api0: any Api0^    @Instantiated public let api1: any Api1^}
	R~@Instantiable(generateMock: true)^public struct Root0: Instantiable {^    public init(f: F, api1: Live1, api1Builder: Live1) {^        self.f = f^        self.api1 = api1^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root1: Instantiable {^    public init(f: F, api1: Live1, api1Builder: Live1) {^        self.f = f^        self.api1 = api1^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root2: Instantiable {^    public init(f: F, api1: Live1, api1Builder: Live1) {^        self.f = f^        self.api1 = api1^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root3: Instantiable {^    public init(f: F, api1: Live1, api1Builder: Live1) {^        self.f = f^        self.api1 = api1^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root4: Instantiable {^    public init(f: F, api1: Live1, api1Builder: Live1) {^        self.f = f^        self.api1 = api1^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root5: Instantiable {^    public init(f: F, api1: Live1, api1Builder: Live1) {^        self.f = f^        self.api1 = api1^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root6: Instantiable {^    public init(f: F, api1: Live1, api1Builder: Live1) {^        self.f = f^        self.api1 = api1^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root7: Instantiable {^    public init(f: F, api1: Live1, api1Builder: Live1) {^        self.f = f^        self.api1 = api1^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root8: Instantiable {^    public init(f: F, api1: Live1, api1Builder: Live1) {^        self.f = f^        self.api1 = api1^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root9: Instantiable {^    public init(f: F, api1: Live1, api1Builder: Live1) {^        self.f = f^        self.api1 = api1^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root10: Instantiable {^    public init(f: F, api1: Live1, api1Builder: Live1) {^        self.f = f^        self.api1 = api1^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root11: Instantiable {^    public init(f: F, api1: Live1, api1Builder: Live1) {^        self.f = f^        self.api1 = api1^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root12: Instantiable {^    public init(f: F, api1: Live1, api1Builder: Live1) {^        self.f = f^        self.api1 = api1^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root13: Instantiable {^    public init(f: F, api1: Live1, api1Builder: Live1) {^        self.f = f^        self.api1 = api1^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root14: Instantiable {^    public init(f: F, api1: Live1, api1Builder: Live1) {^        self.f = f^        self.api1 = api1^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root15: Instantiable {^    public init(f: F, api1: Live1, api1Builder: Live1) {^        self.f = f^        self.api1 = api1^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root16: Instantiable {^    public init(f: F, api1: Live1, api1Builder: Live1) {^        self.f = f^        self.api1 = api1^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root17: Instantiable {^    public init(f: F, api1: Live1, api1Builder: Live1) {^        self.f = f^        self.api1 = api1^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root18: Instantiable {^    public init(f: F, api1: Live1, api1Builder: Live1) {^        self.f = f^        self.api1 = api1^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^}
	R~@Instantiable(generateMock: true)^public struct Root19: Instantiable {^    public init(f: F, api1: Live1, api1Builder: Live1) {^        self.f = f^        self.api1 = api1^        self.api1Builder = api1Builder^    }^^    @Instantiated public let f: F^    @Instantiated public let api1: Live1^    @Instantiated public let api1Builder: Live1^}
	R~public protocol Helper {}
	C~generateMock: .public~Panel~Instantiable~~387
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~60
	C~fulfillingAdditionalTypes: [Helper.self]~DefaultHelper~Helper, Instantiable~public~
	C~~NamedService~Service, Instantiable~public~388
	C~generateMock: true~Screen0~Instantiable~public~376
	C~generateMock: true~Screen1~Instantiable~public~376
	C~~Shared~Instantiable~public~389
	C~generateMock: .public~Panel~Instantiable~public~53
	C~generateMock: .public~Screen~Instantiable~~162
	C~generateMock: true~Root~Instantiable~public~94
	C~~Row~Instantiable~public~159
	C~generateMock: true~Screen~Instantiable~public~390,391
	R~public final class Session {}
	C~generateMock: true~Screen~Instantiable~public~389,392
	C~~Store~Instantiable~public~
	C~generateMock: .public~Screen~Instantiable~~50,176
	C~generateMock: true~Twin~Instantiable~public~53
	C~~Part~Instantiable~public~50
	C~generateMock: .public~Node~Instantiable~~5,121
	C~~Car~Instantiable, Sendable~public~393
	C~generateMock: true~Dashboard~Instantiable~public~393,394
	R~public final class Engine: Sendable {}
	C~generateMock: true~Screen~Instantiable~public~395
	C~~Value~Instantiable~public~
	C~generateMock: true~Root2~Instantiable~public~53,60
	C~generateMock: true~Root~Instantiable~public~73
	C~~X~Instantiable~public~198
	C~generateMock: true~Dashboard~Instantiable~public~396,394
	C~~Garage~Instantiable~public~393
	C~generateMock: true~Shelf~Instantiable~public~17
	C~generateMock: true~Root~Instantiable~public~53,397
	C~~Helper~Instantiable~public~
	C~generateMock: .public~Screen~Instantiable~~60
	C~~Panel~Instantiable~public~50,167
	C~generateMock: .public~Card~Instantiable~~398
	C~~Inner~Instantiable~public~167,387
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~399
	C~~Widget~Instantiable~public~400
	C~fulfillingAdditionalTypes: [Helper.self]~DefaultHelper~Helper, Instantiable~public~16
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~397
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~401
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    @Instantiated public let x: X^    @Instantiated public let aBuilder: Instantiator<A>^    public init(x: X, aBuilder: Instantiator<A>) { self.x = x; self.aBuilder = aBuilder }^}
	S~@Instantiable^public final class A: Instantiable {^    @Received public let x: X^    @Instantiated public let b: B^    @Instantiated public let sBuilder: Instantiator<S>^    public init(x: X, b: B, sBuilder: Instantiator<S>) { self.x = x; self.b = b; self.sBuilder = sBuilder }^}
	C~~Tag~Instantiable~public~
	C~~Anchor~Instantiable~public~
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~402,200,72,403
	C~~A~Instantiable~public~404,72,405,104
	C~~B~Instantiable~public~404,200,406
	C~~C~Instantiable~public~404,406,200
	C~~Panel~Instantiable~public~50
	C~generateMock: .public~Card~Instantiable~~387
	C~generateMock: true~Other~Instantiable~public~407
	C~~B~Instantiable~public~408,393
	R~public final class Engine {}
	C~generateMock: true~Root~Instantiable~public~200,409
	C~generateMock: true~Root~Instantiable~public~53,167,410
	C~~Token~Instantiable~public~410
	C~~Host~Instantiable~public~410,19
	C~generateMock: true~Root~Instantiable~public~53,410
	C~~Host~Instantiable~public~410
	C~generateMock: true~Root~Instantiable~public~53,411
	C~~Worker~Instantiable, Sendable~public~
	C~~Content~Instantiable~~50
	C~generateMock: .public~Screen~Instantiable~~412
	C~generateMock: .public~Badge~Instantiable~public~34
	C~fulfillingAdditionalTypes: [Store.self]~DefaultStore~Instantiable, Store~public~
	C~generateDependencyTree: true, generateMock: true~Shell~Instantiable~public~17,178
	C~~Badge~Instantiable~public~122
	C~~Panel~Instantiable~public~16
	C~generateMock: true~Screen~Instantiable~public~167,60,17
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~200,72,403
	C~~A~Instantiable~public~413,72,405,104
	C~~B~Instantiable~public~200,406
	C~~C~Instantiable~public~406,200
	C~~K~Instantiable~public~414
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~415,403
	C~~E~Instantiable~public~406,72,405
	C~~B~Instantiable~public~73,406
	C~~C~Instantiable~public~73,406
	C~~X~Instantiable~public~416,104
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~104,200,72
	C~~A~Instantiable~public~72,405,104
	C~~C~Instantiable~public~200
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~417,403
	C~~Q~Instantiable~public~406,418,419
	C~~T~Instantiable~public~417,406,418
	C~~M~Instantiable~public~419,104
	R~public protocol Other {}
	C~generateMock: .public~Screen~Instantiable~~50,420
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~104
	C~fulfillingAdditionalTypes: [Other.self]~DefaultOther~Other, Instantiable~public~200,72
	C~~A~Instantiable~public~72,405
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~200,72
	C~~C~Instantiable~public~200,104
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~421,403
	C~~Mid~Instantiable~public~72
	C~~E~Instantiable~public~72,405
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~200
	C~~B~Instantiable~public~409
	C~~A~Instantiable~public~72,405,422
	C~~D~Instantiable~public~200
	C~~Mid~Instantiable~public~406,72
	C~generateMock: true~Aux0~Instantiable~public~399
	C~generateMock: true~Aux1~Instantiable~public~399
	C~~C~Instantiable~public~200,406
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~200,403
	C~~A~Instantiable~public~405,104
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~417,423,421,403
	C~~Q~Instantiable~public~424,406
	C~~R~Instantiable~public~423,104
	C~~S~Instantiable~public~417
	C~~Q~Instantiable~public~406,424
	C~generateMock: .public~Panel~Instantiable~~50
	C~generateMock: true~Root0~Instantiable~public~53,60
	C~generateMock: true~Root1~Instantiable~public~53,60
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~415,425,403
	C~~B~Instantiable~public~406,73
	C~~C~Instantiable~public~406,73
	C~~Gauge~Instantiable~public~426
	C~~Leaf~Instantiable, Sendable~public~427
	C~~Middle~Instantiable, Sendable~public~428,92
	C~generateMock: true~Screen~Instantiable~public~429,360
	R~public protocol TokenProtocol: Sendable {}
	C~fulfillingAdditionalTypes: [TokenProtocol.self]~Token~Instantiable, TokenProtocol~public~
	C~~Helper~Instantiable~public~411
	C~generateMock: true~Screen~Instantiable~public~430
	C~~Worker~Instantiable~public~431
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    @Instantiated public let seam: Seam^    public init(seam: Seam) {^        self.seam = seam^    }^}
	S~@Instantiable(generateDependencyTree: true)^public final class Seam: Instantiable {^    @Instantiated public let secondBuilder: Instantiator<Second>^    @Instantiated public let firstBuilder: Instantiator<First>^    public init(secondBuilder: Instantiator<Second>, firstBuilder: Instantiator<First>) {^        self.secondBuilder = secondBuilder^        self.firstBuilder = firstBuilder^    }^}
	S~@Instantiable^public final class First: Instantiable {^    @Instantiated public let theme: Theme^    @Instantiated public let model: LazilyInstantiated<Model>^    public init(theme: Theme, model: LazilyInstantiated<Model>) {^        self.theme = theme^        self.model = model^    }^}
	S~@Instantiable^public final class Second: Instantiable {^    @Instantiated public let theme: Theme^    @Instantiated public let model: Model^    public init(theme: Theme, model: Model) {^        self.theme = theme^        self.model = model^    }^}
	S~@Instantiable^public final class Model: Instantiable {^    @Received public let theme: Theme^    @Instantiated public let secondBuilder: Instantiator<Second>^    public init(theme: Theme, secondBuilder: Instantiator<Second>) {^        self.theme = theme^        self.secondBuilder = secondBuilder^    }^}
	R~@Instantiable^public struct Desk: Instantiable {^    public init(token: Token, part: any Gadget) {^        self.token = token^        self.part = part^    }^^    @Instantiated public let token: Token^    @Instantiated public let part: any Gadget^}
	R~public protocol Gadget: Sendable {}
	R~@Instantiable(generateDependencyTree: true)^public struct Host: Instantiable {^    public init(owner: Owner, desk: Desk) {^        self.owner = owner^        self.desk = desk^    }^^    @Instantiated public let owner: Owner^    @Instantiated public let desk: Desk^}
	R~@Instantiable^public struct Owner: Instantiable {^    public init(part: any Gadget) {^        self.part = part^    }^^    @Instantiated public let part: any Gadget^}
	R~@Instantiable(fulfillingAdditionalTypes: [Gadget.self])^public struct DefaultGadget: Instantiable, Gadget {^    public init(kid: Kid) {^        self.kid = kid^    }^^    @Instantiated public let kid: Kid^}
	R~@Instantiable^public struct Kid: Instantiable, @unchecked Sendable {^    public init(token: Token?) {^        self.token = token^    }^^    @Received(onlyIfAvailable: true) public let token: Token?^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(host: Host) {^        self.host = host^    }^^    @Instantiated public let host: Host^}
	R~@Instantiable^public struct Desk: Instantiable {^    public init(token: LazilyInstantiated<Token>, model: Model) {^        self.token = token^        self.model = model^    }^^    @Instantiated public let token: LazilyInstantiated<Token>^    @Instantiated public let model: Model^}
	R~@Instantiable^public struct Model: Instantiable {^    public init(userService: any UserService) {^        self.userService = userService^    }^^    @Instantiated public let userService: any UserService^}
	R~@Instantiable(generateDependencyTree: true)^public struct Office: Instantiable {^    public init(desk: Desk, model: Model) {^        self.desk = desk^        self.model = model^    }^^    @Instantiated public let desk: Desk^    @Instantiated public let model: Model^}
	R~@Instantiable(fulfillingAdditionalTypes: [UserService.self])^public struct DefaultUserService: Instantiable, UserService {^    public init(token: Token?) {^        self.token = token^    }^^    @Received(onlyIfAvailable: true) public let token: Token?^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(token: Token, office: Office) {^        self.token = token^        self.office = office^    }^^    @Instantiated public let token: Token^    @Instantiated public let office: Office^}
	R~@Instantiable(generateDependencyTree: true)^public struct Host: Instantiable {^    public init(part: LazilyInstantiated<any Gadget>) {^        self.part = part^    }^^    @Instantiated public let part: LazilyInstantiated<any Gadget>^}
	R~@Instantiable^public struct Kid: Instantiable, @unchecked Sendable {^    public init(part: (any Gadget)?) {^        self.part = part^    }^^    @Received(onlyIfAvailable: true) public let part: (any Gadget)?^}
	R~@Instantiable(generateDependencyTree: true)^public struct Host: Instantiable {^    public init(part: any Gadget) {^        self.part = part^    }^^    @Instantiated public let part: any Gadget^}
	R~@Instantiable^public struct Kid: Instantiable, @unchecked Sendable {^    public init(part: LazilyInstantiated<any Gadget>?) {^        self.part = part^    }^^    @Received(onlyIfAvailable: true) public let part: LazilyInstantiated<any Gadget>?^}
	R~@Instantiable^public struct Kid: Instantiable, @unchecked Sendable {^    public init(renamed: (any Gadget)?) {^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "part", ofType: (any Gadget).self, onlyIfAvailable: true) public let renamed: (any Gadget)?^}
	R~@Instantiable(generateDependencyTree: true)^public struct Host: Instantiable {^    public init(token: Token, part: any Gadget) {^        self.token = token^        self.part = part^    }^^    @Instantiated public let token: Token^    @Instantiated public let part: any Gadget^}
	R~@Instantiable(generateDependencyTree: true)^public struct Host: Instantiable, HostProtocol {^    public init(value: Int, part: any Gadget) {^        self.value = value^        self.part = part^    }^^    @Forwarded public let value: Int^    @Instantiated public let part: any Gadget^}
	R~public protocol HostProtocol {}
	R~public struct AnyHost: HostProtocol {^    public let host: any HostProtocol^^    public init(_ host: any HostProtocol) {^        self.host = host^    }^}
	R~@Instantiable^public struct Service: Instantiable, Sendable {^    public init() {}^}
	R~@Instantiable^public struct Kid: Instantiable {^    public init(service: Service) {^        self.service = service^    }^^    @Received public let service: Service^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(service: Service, hostBuilder: Instantiator<Host>) {^        self.service = service^        self.hostBuilder = hostBuilder^    }^^    @Instantiated public let service: Service^    @Instantiated public let hostBuilder: Instantiator<Host>^}
	R~@Instantiable(generateDependencyTree: true)^public struct Host: Instantiable, HostProtocol {^    public init(part: any Gadget) {^        self.part = part^    }^^    @Instantiated public let part: any Gadget^}
	R~@Instantiable^public struct Kid: Instantiable {^    public init(value: Int) {^        self.value = value^    }^^    @Received public let value: Int^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(service: Service, hostBuilder: SendableInstantiator<Host>) {^        self.service = service^        self.hostBuilder = hostBuilder^    }^^    @Instantiated public let service: Service^    @Instantiated public let hostBuilder: SendableInstantiator<Host>^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(service: Service, hostBuilder: ErasedInstantiator<Int, AnyHost>) {^        self.service = service^        self.hostBuilder = hostBuilder^    }^^    @Instantiated public let service: Service^    @Instantiated(fulfilledByType: "Host", erasedToConcreteExistential: true) public let hostBuilder: ErasedInstantiator<Int, AnyHost>^}
	R~@Instantiable(fulfillingAdditionalTypes: [Gadget.self])^public struct DefaultGadget: Instantiable, Gadget {^    public init(tool: Service, kid: Kid) {^        self.tool = tool^        self.kid = kid^    }^^    @Received(fulfilledByDependencyNamed: "service", ofType: Service.self) public let tool: Service^    @Instantiated public let kid: Kid^}
	R~@Instantiable^public struct Kid: Instantiable {^    public init() {}^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(service: Service, host: Host) {^        self.service = service^        self.host = host^    }^^    @Instantiated public let service: Service^    @Instantiated public let host: Host^}
	R~@Instantiable^public struct Desk: Instantiable {^    public init(token: SendableLazilyInstantiated<Token>, model: Model) {^        self.token = token^        self.model = model^    }^^    @Instantiated public let token: SendableLazilyInstantiated<Token>^    @Instantiated public let model: Model^}
	R~@Instantiable^public struct Model: Instantiable {^    public init(service: any Service) {^        self.service = service^    }^^    @Instantiated public let service: any Service^}
	R~@Instantiable(generateDependencyTree: true)^public struct Panel: Instantiable {^    public init(gadget: any Gadget) {^        self.gadget = gadget^    }^^    @Instantiated public let gadget: any Gadget^}
	R~@Instantiable(generateDependencyTree: true)^public struct Screen: Instantiable {^    public init(desk: Desk, model: Model) {^        self.desk = desk^        self.model = model^    }^^    @Instantiated public let desk: Desk^    @Instantiated public let model: Model^}
	R~@Instantiable(fulfillingAdditionalTypes: [Gadget.self])^public struct DefaultGadget: Instantiable, Gadget {^    public init(token: Token) {^        self.token = token^    }^^    @Received public let token: Token^}
	R~@Instantiable(fulfillingAdditionalTypes: [Service.self])^public struct DefaultService: Instantiable, Service {^    public init(token: Token, panel: Panel) {^        self.token = token^        self.panel = panel^    }^^    @Received public let token: Token^    @Instantiated public let panel: Panel^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(token: Token, screen: Screen) {^        self.token = token^        self.screen = screen^    }^^    @Instantiated public let token: Token^    @Instantiated public let screen: Screen^}
	R~@Instantiable(generateDependencyTree: true)^public struct Screen: Instantiable {^    public init(model: Model, desk: Desk) {^        self.model = model^        self.desk = desk^    }^^    @Instantiated public let model: Model^    @Instantiated public let desk: Desk^}
	R~@Instantiable(generateDependencyTree: true)^public struct Service: Instantiable {^    public init(part: any Gadget) {^        self.part = part^    }^^    @Instantiated public let part: any Gadget^}
	M~Mid~Feature~
	R~@Instantiable(generateDependencyTree: true)^public struct Shell: Instantiable {^    public init(name: String, service: Service) {^        self.name = name^        self.service = service^    }^^    @Forwarded public let name: String^    @Instantiated public let service: Service^}
	M~App~Feature Mid~
	R~@Instantiable(fulfillingAdditionalTypes: [Gadget.self])^public struct DefaultGadget: Instantiable, Gadget {^    public init(name: String) {^        self.name = name^    }^^    @Received public let name: String^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(shellBuilder: Instantiator<Shell>) {^        self.shellBuilder = shellBuilder^    }^^    @Instantiated public let shellBuilder: Instantiator<Shell>^}
	R~@Instantiable^public struct Mid: Instantiable {^    public init(token: Token, panel: Panel) {^        self.token = token^        self.panel = panel^    }^^    @Received public let token: Token^    @Instantiated public let panel: Panel^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(token: LazilyInstantiated<Token>, mid: Mid) {^        self.token = token^        self.mid = mid^    }^^    @Instantiated public let token: LazilyInstantiated<Token>^    @Instantiated public let mid: Mid^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(token: SendableLazilyInstantiated<Token>, mid: Mid) {^        self.token = token^        self.mid = mid^    }^^    @Instantiated public let token: SendableLazilyInstantiated<Token>^    @Instantiated public let mid: Mid^}
	R~@Instantiable(fulfillingAdditionalTypes: [Gadget.self])^public struct DefaultGadget: Instantiable, Gadget {^    public init(service: Service?) {^        self.service = service^    }^^    @Received(onlyIfAvailable: true) public let service: Service?^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(host: Host, service: Service) {^        self.host = host^        self.service = service^    }^^    @Instantiated public let host: Host^    @Instantiated public let service: Service^}
	R~@Instantiable(generateDependencyTree: true)^public struct Host: Instantiable {^    public init(service: Service?, part: any Gadget) {^        self.service = service^        self.part = part^    }^^    @Received(onlyIfAvailable: true) public let service: Service?^    @Instantiated public let part: any Gadget^}
	R~@Instantiable(fulfillingAdditionalTypes: [Gadget.self])^public struct DefaultGadget: Instantiable, Gadget {^    public init() {}^}
	R~@Instantiable(generateDependencyTree: true)^public struct Host: Instantiable {^    public init(value: Int, part: any Gadget) {^        self.value = value^        self.part = part^    }^^    @Forwarded public let value: Int^    @Instantiated public let part: any Gadget^}
	R~@Instantiable^public struct Other: Instantiable {^    public init() {}^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(service: Service, hostBuilder: Instantiator<Host>, session: Session, screenBuilder: Instantiator<Screen>) {^        self.service = service^        self.hostBuilder = hostBuilder^        self.session = session^        self.screenBuilder = screenBuilder^    }^^    @Instantiated public let service: Service^    @Instantiated public let hostBuilder: Instantiator<Host>^    @Instantiated public let session: Session^    @Instantiated public let screenBuilder: Instantiator<Screen>^}
	R~@Instantiable^public struct Screen: Instantiable {^    public init(session: Session, stepBuilder: Instantiator<Step>, detail: Detail) {^        self.session = session^        self.stepBuilder = stepBuilder^        self.detail = detail^    }^^    @Received public let session: Session^    @Instantiated public let stepBuilder: Instantiator<Step>^    @Instantiated public let detail: Detail^}
	R~@Instantiable^public struct Step: Instantiable {^    public init(session: Session, screenBuilder: Instantiator<Screen>, screenBuilder_received: Instantiator<Other>) {^        self.session = session^        self.screenBuilder = screenBuilder^        self.screenBuilder_received = screenBuilder_received^    }^^    @Instantiated public let session: Session^    @Instantiated public let screenBuilder: Instantiator<Screen>^    @Instantiated public let screenBuilder_received: Instantiator<Other>^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(service: Service, hostBuilder: Instantiator<Host>, session: Session, screenBuilder: Instantiator<Screen>, screenBuilder_received: Instantiator<Other>) {^        self.service = service^        self.hostBuilder = hostBuilder^        self.session = session^        self.screenBuilder = screenBuilder^        self.screenBuilder_received = screenBuilder_received^    }^^    @Instantiated public let service: Service^    @Instantiated public let hostBuilder: Instantiator<Host>^    @Instantiated public let session: Session^    @Instantiated public let screenBuilder: Instantiator<Screen>^    @Instantiated public let screenBuilder_received: Instantiator<Other>^}
	R~@Instantiable(generateDependencyTree: true)^public struct Host: Instantiable {^    public init(gadget: any Gadget) {^        self.gadget = gadget^    }^^    @Instantiated public let gadget: any Gadget^}
	R~@Instantiable(generateDependencyTree: true)^public struct Panel: Instantiable {^    public init(token: Token, widget: any Widget) {^        self.token = token^        self.widget = widget^    }^^    @Received public let token: Token^    @Instantiated public let widget: any Widget^}
	R~public protocol Widget {}
	R~@Instantiable(fulfillingAdditionalTypes: [Gadget.self])^public struct DefaultGadget: Instantiable, Gadget {^    public init(token: LazilyInstantiated<Token>, innerScreen: Screen) {^        self.token = token^        self.innerScreen = innerScreen^    }^^    @Instantiated public let token: LazilyInstantiated<Token>^    @Instantiated public let innerScreen: Screen^}
	R~@Instantiable(fulfillingAdditionalTypes: [Widget.self])^public struct DefaultWidget: Instantiable, Widget {^    public init() {}^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(token: Token, screen: Screen) {^        self.token = token^        self.screen = screen^    }^^    @Instantiated public let token: Token^    @Instantiated public let screen: Screen^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(host: Host, holder: Holder) {^        self.host = host^        self.holder = holder^    }^^    @Instantiated public let host: Host^    @Instantiated public let holder: Holder^}
	R~@Instantiable^public struct Screen: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateDependencyTree: true)^public struct Host: Instantiable {^    public init(token: Token, gadget: any Gadget) {^        self.token = token^        self.gadget = gadget^    }^^    @Received public let token: Token^    @Instantiated public let gadget: any Gadget^}
	R~@Instantiable^public struct First: Instantiable {^    public init(token: Token, screen: Screen) {^        self.token = token^        self.screen = screen^    }^^    @Instantiated public let token: Token^    @Instantiated public let screen: Screen^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(first: First, second: Second) {^        self.first = first^        self.second = second^    }^^    @Instantiated public let first: First^    @Instantiated public let second: Second^}
	R~@Instantiable^public struct Screen: Instantiable {^    public init(host: SendableInstantiator<Host>) {^        self.host = host^    }^^    @Instantiated public let host: SendableInstantiator<Host>^}
	R~@Instantiable^public struct Second: Instantiable {^    public init(token: SendableLazilyInstantiated<Token>, screen: Screen) {^        self.token = token^        self.screen = screen^    }^^    @Instantiated public let token: SendableLazilyInstantiated<Token>^    @Instantiated public let screen: Screen^}
	R~@Instantiable^public struct Screen: Instantiable {^    public init(host: Host) {^        self.host = host^    }^^    @Instantiated public let host: Host^}
	R~@Instantiable^public struct Second: Instantiable {^    public init(token: LazilyInstantiated<Token>, screen: Screen) {^        self.token = token^        self.screen = screen^    }^^    @Instantiated public let token: LazilyInstantiated<Token>^    @Instantiated public let screen: Screen^}
	C~generateMock: true~Link1~Instantiable~public~147
	C~~T2~Instantiable~public~147,432
	C~generateMock: true~T3~Instantiable~public~91,99
	C~~T8~Instantiable~public~432,147
	C~generateMock: true~T4~Instantiable~public~101,433,102
	C~generateMock: true~Link1~Instantiable~public~434
	C~generateMock: true~Link2~Instantiable~public~147
	C~generateMock: true~Link2~Instantiable~public~435
	C~generateMock: true~Link3~Instantiable~public~436
	C~generateMock: true~Link4~Instantiable~public~147
	C~generateMock: true~Link4~Instantiable~public~437
	C~generateMock: true~Link5~Instantiable~public~438
	C~generateMock: true~Link6~Instantiable~public~439
	C~generateMock: true~Link7~Instantiable~public~440
	C~generateMock: true~Link8~Instantiable~public~147
	R~@Instantiable(generateMock: true)^public actor Store: Instantiable {^    public init(worker: Worker) {^        self.worker = worker^    }^^    @Instantiated let worker: Worker^}
	C~~Worker~Instantiable~public~401
	S~@Instantiable^public final class Home: Instantiable, Marked {^    public init(roomBuilder: Instantiator<Room>) {^        self.roomBuilder = roomBuilder^    }^^    @Instantiated public let roomBuilder: Instantiator<Room>^    public var marker = ""^}
	C~generateMock: true~Root~Instantiable~public~320
	C~~Alpha~Instantiable~public~132,441
	S~@Instantiable^public final class Delta: Instantiable, Marked {^    public init(epsilon: Epsilon) {^        self.epsilon = epsilon^    }^^    @Instantiated public let epsilon: Epsilon^    public var marker = ""^}
	C~~Epsilon~Instantiable~public~
	R~public protocol Flow: AnyObject {}
	C~~Aardvark~Instantiable~public~442
	C~~LoggedInFlow~Instantiable, Flow~public~88
	C~~Settings~Instantiable~public~443
	C~~SettingsFlow~Instantiable, Flow~public~442
	C~~Gamma~Instantiable~public~444,443
	C~generateMock: true~Root~Instantiable~public~445
	S~@Instantiable^public final class Ring0: Ring, Instantiable, Marked {^    public init(ring1Builder: Instantiator<Ring1>) {^        self.ring1Builder = ring1Builder^    }^^    @Instantiated public let ring1Builder: Instantiator<Ring1>^    public var marker = ""^}
	S~@Instantiable^public final class Ring1: Instantiable, Marked {^    public init(ringBuilder: ErasedInstantiator<Void, Ring>) {^        self.ringBuilder = ringBuilder^    }^^    @Instantiated(fulfilledByType: "Ring0") public let ringBuilder: ErasedInstantiator<Void, Ring>^    public var marker = ""^}
	C~generateMock: true~Root~Instantiable~public~320,446
	C~~Wing~Instantiable~public~447
	C~~A~Instantiable~public~72,420,448
	C~~C~Instantiable~public~74
	C~~Leaf~Instantiable~public~448
	C~~Other~Instantiable~public~405,448,449
	C~generateMock: true~Root~Instantiable~public~74
	R~public final class Poller: Sendable {^    public init(pollInterval: Int) {^        self.pollInterval = pollInterval^    }^^    public let pollInterval: Int^}
	R~@Instantiable^extension Poller: Instantiable {^    public static func instantiate(pollInterval: @autoclosure @escaping @Sendable () -> Int = 3) -> Poller {^        Poller(pollInterval: pollInterval())^    }^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~95
	C~generateMock: true~Screen~Instantiable, @unchecked Sendable~public~450
	C~generateMock: true~Root~Instantiable~public~451,452,453,454,50
	C~~Service~Instantiable, Sendable~public~
	C~~T0~Instantiable, @unchecked Sendable~public~455
	C~~T1~Instantiable, @unchecked Sendable~public~456,457
	C~~T2~Instantiable, @unchecked Sendable~public~147,458
	C~~T3~Instantiable, @unchecked Sendable~public~459,460,458
	R~public final class AnyT3: Sendable {^    public init(_ value: T3) { self.value = value }^    public let value: T3^}
	C~~T5~Instantiable, @unchecked Sendable~public~461,462,49
	R~public final class AnyT5: Sendable {^    public init(_ value: T5) { self.value = value }^    public let value: T5^}
	C~generateMock: true~Root~Instantiable~public~175,463
	C~~First~Instantiable~public~464
	C~~Second~Instantiable~public~61
	C~~Page~Instantiable~public~464,465
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(first: First, second: Second) { self.first = first; self.second = second }^    @Instantiated public let first: First^    @Instantiated public let second: Second^}
	R~@Instantiable^public struct First: Instantiable {^    public init(value: Value, pageBuilder: Instantiator<Page>) { self.value = value; self.pageBuilder = pageBuilder }^    @Instantiated public let value: Value^    @Instantiated public let pageBuilder: Instantiator<Page>^}
	R~@Instantiable^public struct Second: Instantiable {^    public init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }^    @Instantiated public let pageBuilder: Instantiator<Page>^}
	R~@Instantiable^public struct Page: Instantiable {^    public init(value: Value?, detailBuilder: Instantiator<Detail>) { self.value = value; self.detailBuilder = detailBuilder }^    @Received(onlyIfAvailable: true) public let value: Value?^    @Instantiated public let detailBuilder: Instantiator<Detail>^}
	R~@Instantiable^public struct Detail: Instantiable {^    public init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }^    @Instantiated public let pageBuilder: Instantiator<Page>^}
	R~@Instantiable^public struct Value: Instantiable {^    public init() {}^}
	C~generateMock: true~A~Instantiable~public~346
	R~public final class AnyNode {^    public init(_ node: Node) { self.node = node }^    let node: Node^}
	R~public struct AnyNodeFactory {^    public init(_ builder: ErasedInstantiator<(), AnyNode>) { self.builder = builder }^    let builder: ErasedInstantiator<(), AnyNode>^}
	C~~Holder~Instantiable~public~466
	C~generateMock: true~Node~Instantiable~public~467
	C~~Promoted~Instantiable~public~468
	C~generateMock: true~Screen~Instantiable~public~92,469,33
	C~generateMock: true~Screen~Instantiable~public~470
	C~~Card~Instantiable~public~471
	C~~Panel~Instantiable~public~472
	C~generateMock: true~Screen~Instantiable~public~473,60
	C~~Child~Instantiable~public~474
	C~~Promoted~Instantiable~public~475,30
	C~generateMock: true~Screen~Instantiable~public~92,33
	R~public final class Unbuildable {}
	C~~Garage~Instantiable~public~472,476
	C~generateMock: true~Root~Instantiable~public~372,477
	R~public final class Clock {}
	C~~Profile~Instantiable~public~478,59
	C~generateMock: true~Root~Instantiable~public~384,479
	R~public protocol Draft {}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(editor: Editor, viewer: Viewer) {^        self.editor = editor^        self.viewer = viewer^    }^^    @Instantiated public let editor: Editor^    @Instantiated public let viewer: Viewer^}
	R~@Instantiable^public struct Editor: Instantiable {^    public init(user: Draft) {^        self.user = user^    }^^    @Received public let user: Draft^}
	R~@Instantiable^public struct Viewer: Instantiable {^    public init(user: User) {^        self.user = user^    }^^    @Received public let user: User^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(user: Draft?, viewer: Viewer) {^        self.user = user^        self.viewer = viewer^    }^^    @Received(onlyIfAvailable: true) public let user: Draft?^    @Instantiated public let viewer: Viewer^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(leaf: Leaf, level: Int = 1) {^        self.leaf = leaf^        self.level = level^    }^^    @Instantiated public let leaf: Leaf^    let level: Int^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable^public struct Leaf: Instantiable {^    public init(clock: Clock) {^        self.clock = clock^    }^^    @Received public let clock: Clock^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(name: String, leaf: Leaf) {^        self.name = name^        self.leaf = leaf^    }^^    @Forwarded public let name: String^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable^public struct Leaf: Instantiable {^    public init(name: String) {^        self.name = name^    }^^    @Received public let name: String^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(clock: Clock?, leaf: Leaf) {^        self.clock = clock^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let clock: Clock?^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable^public struct Leaf: Instantiable {^    public init(clock: Clock?) {^        self.clock = clock^    }^^    @Received(onlyIfAvailable: true) public let clock: Clock?^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(leaf: Leaf, reader: Reader) {^        self.leaf = leaf^        self.reader = reader^    }^^    @Instantiated public let leaf: Leaf^    @Instantiated public let reader: Reader^}
	R~@Instantiable^public struct Reader: Instantiable {^    public init(clock: Clock?) {^        self.clock = clock^    }^^    @Received(onlyIfAvailable: true) public let clock: Clock?^}
	R~public protocol FilterProtocol {}
	R~@Instantiable(generateMock: .public)^public struct Cache: Instantiable {^    public init(tokenCache: TokenCache, pageBuilder: Instantiator<Page>) {^        self.tokenCache = tokenCache^        self.pageBuilder = pageBuilder^    }^^    @Instantiated public let tokenCache: TokenCache^    @Instantiated public let pageBuilder: Instantiator<Page>^}
	R~@Instantiable^public struct TokenCache: Instantiable {^    public init(filter: (any FilterProtocol)?) {^        self.filter = filter^    }^^    @Received(onlyIfAvailable: true) public let filter: (any FilterProtocol)?^}
	R~@Instantiable^public struct Page: Instantiable {^    public init(detailBuilder: Instantiator<Detail>) {^        self.detailBuilder = detailBuilder^    }^^    @Instantiated public let detailBuilder: Instantiator<Detail>^}
	R~@Instantiable^public struct Detail: Instantiable {^    public init(pageBuilder: Instantiator<Page>) {^        self.pageBuilder = pageBuilder^    }^^    @Instantiated public let pageBuilder: Instantiator<Page>^}
	R~@Instantiable^public struct TokenCache: Instantiable {^    public init() {}^}
	S~@Instantiable^public final class Leaf: Instantiable, Sendable {^    let tagText: String^    public init(tag: @autoclosure @escaping @Sendable () -> String = "tag") {^        self.tag = tag^        self.tagText = tag()^    }^^    let tag: @Sendable () -> String^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(leaf: LazilyInstantiated<Leaf>) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(leaf: Instantiator<Leaf>) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Instantiator<Leaf>^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(leaf: ErasedInstantiator<(), Leaf>) {^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "Leaf") public let leaf: ErasedInstantiator<(), Leaf>^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(middleBuilder: SendableInstantiator<Middle>, middleBuilder__overrides: Leaf) {^        self.middleBuilder = middleBuilder^        self.middleBuilder__overrides = middleBuilder__overrides^    }^^    @Instantiated public let middleBuilder: SendableInstantiator<Middle>^    @Instantiated public let middleBuilder__overrides: Leaf^}
	R~public protocol Missing: Sendable {}
	C~generateMock: true~Root~Instantiable~public~480
	R~@Instantiable^public struct Child: Instantiable {^    public init(missing: Missing?, leaf: Leaf) {^        self.missing = missing^        self.leaf = leaf^    }^^    @Instantiated(onlyIfAvailable: true) public let missing: Missing?^    @Instantiated public let leaf: Leaf^}
	C~~Banner~Instantiable~public~481
	C~generateMock: true~Root~Instantiable~public~49,482
	R~public final class Service {}
	C~generateMock: true~Root~Instantiable~public~372,53
	C~generateMock: .public~Clock~Instantiable~public~
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public init(session: Session, screen: Screen, clock: Clock) {^        self.clock = clock^        self.session = session^        self.screen = screen^    }^^    @Instantiated public let session: Session^    @Instantiated public let screen: Screen^    @Instantiated public let clock: Clock^}
	R~@Instantiable(generateMock: .public)^public struct Panel: Instantiable {^    public init(shared: Shared, renamed: Shared) {^        self.shared = shared^        self.renamed = renamed^    }^^    @Instantiated public let shared: Shared^    @Received(fulfilledByDependencyNamed: "shared", ofType: Shared.self) public let renamed: Shared^}
	R~@Instantiable^public struct Shared: Instantiable {^    public init() {}^}
	R~@Instantiable(generateMock: .public)^public struct Panel: Instantiable {^    public init(serviceBuilder: ErasedInstantiator<(), any Service>) {^        self.serviceBuilder = serviceBuilder^    }^^    @Instantiated(fulfilledByType: "LiveService") public let serviceBuilder: ErasedInstantiator<(), any Service>^}
	R~@Instantiable(generateMock: .public)^public struct Panel: Instantiable {^    public init(row: Row) {^        self.row = row^    }^^    @Instantiated public let row: Row^}
	R~@Instantiable^public struct Row: Instantiable {^    public init(token: LazilyInstantiated<Token>, service: any Service) {^        self.token = token^        self.service = service^    }^^    @Instantiated public let token: LazilyInstantiated<Token>^    @Instantiated public let service: any Service^}
	C~~Link~Instantiable, @unchecked Sendable~public~483
	C~generateMock: .public~Node~Instantiable, @unchecked Sendable~public~167,163
	C~~Feed~Instantiable~public~484
	C~~FormMark~Instantiable~public~
	C~~FormSession~Instantiable~public~
	C~~Mark~Instantiable~public~485
	C~~Reader~Instantiable~public~486
	C~generateMock: .public~Screen~Instantiable~public~487,196,125
	C~~Inner~Instantiable~public~488
	C~isRoot: true~Root~Instantiable~public~432
	C~~T4~Instantiable~public~356
	C~generateMock: .public~D~Instantiable~~92
	C~~Leaf~Instantiable~public~489
	C~~Other~Instantiable~~38
	S~@Instantiable(fulfillingAdditionalTypes: [Api.self])^public final class LiveApi: Api, Instantiable {^    public init() {^        Self.created += 1^        serial = Self.created^    }^^    public let serial: Int^^    nonisolated(unsafe) static var created = 0^}
	R~@Instantiable(generateMock: true)^public struct Panel: Instantiable {^    public init(screenD: D) {^        self.screenD = screenD^    }^^    @Instantiated public let screenD: D^}
	R~@Instantiable(generateMock: true)^public struct Screen: Instantiable {^    public init(screenD: D) {^        self.screenD = screenD^    }^^    @Instantiated public let screenD: D^}
	C~generateMock: .public~Cache~Instantiable~~159,78
	C~~Entry~Instantiable~public~471
	C~~Feed~Instantiable~public~471
	C~~Page~Instantiable~public~162
	C~generateMock: true~Root~Instantiable~public~16,82,487,464
	R~@Instantiable^public struct C0: Instantiable {^    public init(t0: T0) {^        self.t0 = t0^    }^^    @Instantiated public let t0: T0^}
	R~public protocol InnerHole {}
	R~@Instantiable(generateDependencyTree: true)^public struct S0: Instantiable {^    public init(renamedS0: X0, c0: Instantiator<C0>) {^        self.renamedS0 = renamedS0^        self.c0 = c0^    }^^    @Received(fulfilledByDependencyNamed: "x0", ofType: X0.self) public let renamedS0: X0^    @Instantiated public let c0: Instantiator<C0>^}
	R~@Instantiable(generateDependencyTree: true)^public struct T0: Instantiable {^    public init(renamedT00: X0?, innerHole: any InnerHole) {^        self.renamedT00 = renamedT00^        self.innerHole = innerHole^    }^^    @Received(fulfilledByDependencyNamed: "x0", ofType: X0.self, onlyIfAvailable: true) public let renamedT00: X0?^    @Instantiated public let innerHole: any InnerHole^}
	C~~X0~Instantiable~public~
	R~@Instantiable(fulfillingAdditionalTypes: [InnerHole.self])^public struct InnerHoleImpl: Instantiable, InnerHole {^    public init(x0: X0?) {^        self.x0 = x0^    }^^    @Received(onlyIfAvailable: true) public let x0: X0?^}
	R~@Instantiable^public struct P0: Instantiable {^    public init(x0: X0, s0: LazilyInstantiated<S0>) {^        self.x0 = x0^        self.s0 = s0^    }^^    @Instantiated public let x0: X0^    @Instantiated public let s0: LazilyInstantiated<S0>^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(p0: Instantiator<P0>) {^        self.p0 = p0^    }^^    @Instantiated public let p0: Instantiator<P0>^}
	C~~Holder~Instantiable~public~490
	C~~Host~Instantiable~public~491,348
	C~isRoot: true~Root~Instantiable~public~410
	C~generateDependencyTree: true~Seam~Instantiable~public~492
	C~~Vault~Instantiable~public~493
	R~public final class Key {^    public init() {}^}
	C~~A~Instantiable~public~72,16
	C~isRoot: true~Root~Instantiable~public~167,490
	C~generateDependencyTree: true~Seam~Instantiable~public~200,16
	C~~A~Instantiable~public~494,16
	C~~A~Instantiable~public~125,494
	C~~B~Instantiable~public~241,74,406
	C~fulfillingAdditionalTypes: [Service.self]~Impl~Instantiable, Service~public~403,495
	C~~Note~Instantiable~public~
	C~~Reader~Instantiable~public~403
	C~isRoot: true~Root~Instantiable~public~406,496,490
	C~generateDependencyTree: true~Seam~Instantiable~public~74
	C~~A~Instantiable, Sendable~public~125,497,118
	C~~B~Instantiable, Sendable~public~241,406,117
	C~~Note~Instantiable, Sendable~public~
	C~~Reader~Instantiable, Sendable~public~498
	C~generateDependencyTree: true~Seam~Instantiable, Sendable~public~406,117
	C~~Side~Instantiable, Sendable~public~403,495
	C~~Tag~Instantiable, Sendable~public~
	C~fulfillingAdditionalTypes: [Service.self]~Impl~Instantiable, Service~public~498
	C~isRoot: true~Root~Instantiable, Sendable~public~496,490
	R~public protocol First {}
	R~public protocol Second {}
	R~@Instantiable(generateDependencyTree: true)^public struct SubA: Instantiable {^    public init(first: any First) {^        self.first = first^    }^^    @Instantiated public let first: any First^}
	R~@Instantiable(generateDependencyTree: true)^public struct SubB: Instantiable {^    public init(second: any Second) {^        self.second = second^    }^^    @Instantiated public let second: any Second^}
	R~@Instantiable(generateDependencyTree: true)^public struct Top: Instantiable {^    public init(subA: SubA, subB: SubB) {^        self.subA = subA^        self.subB = subB^    }^^    @Instantiated public let subA: SubA^    @Instantiated public let subB: SubB^}
	R~@Instantiable(fulfillingAdditionalTypes: [First.self])^public struct DefaultFirst: Instantiable, First {^    public init(subB: SubB, loop: Loop) {^        self.subB = subB^        self.loop = loop^    }^^    @Instantiated public let subB: SubB^    @Instantiated public let loop: Loop^}
	R~@Instantiable(fulfillingAdditionalTypes: [Second.self])^public struct DefaultSecond: Instantiable, Second {^    public init(gadget: any Gadget) {^        self.gadget = gadget^    }^^    @Instantiated public let gadget: any Gadget^}
	R~@Instantiable^public struct Loop: Instantiable {^    public init(loopBuilder: Instantiator<Loop>) {^        self.loopBuilder = loopBuilder^    }^^    @Instantiated public let loopBuilder: Instantiator<Loop>^}
	C~isRoot: true~Root~Instantiable~public~451,452,453,454
	C~~T5~Instantiable, @unchecked Sendable~public~461,462
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    @Instantiated public let home: S0^    public init(home: S0) { self.home = home }^}
	S~@Instantiable^public final class S0: Instantiable {^    @Instantiated public let s1Builder: Instantiator<S1>^    @Instantiated public let s2Builder: Instantiator<S2>^    public init(s1Builder: Instantiator<S1>, s2Builder: Instantiator<S2>) { self.s1Builder = s1Builder; self.s2Builder = s2Builder }^}
	S~@Instantiable^public final class S1: Instantiable {^    @Instantiated public let s2Builder: Instantiator<S2>^    public init(s2Builder: Instantiator<S2>) { self.s2Builder = s2Builder }^}
	S~@Instantiable^public final class S2: Instantiable {^    @Instantiated public let s1Builder: Instantiator<S1>^    public init(s1Builder: Instantiator<S1>) { self.s1Builder = s1Builder }^}
	C~~Leaf~Instantiable, Sendable~public~
	S~@Instantiable(isRoot: true)^public final class Layer0_0: Instantiable {^    @Instantiated public let next0: Layer1_0^    @Instantiated public let next1: Layer1_1^    public init(next0: Layer1_0, next1: Layer1_1) {^        self.next0 = next0^        self.next1 = next1^    }^}
	S~@Instantiable^public final class Layer0_1: Instantiable {^    @Instantiated public let next0: Layer1_0^    @Instantiated public let next1: Layer1_1^    public init(next0: Layer1_0, next1: Layer1_1) {^        self.next0 = next0^        self.next1 = next1^    }^}
	S~@Instantiable^public final class Layer1_0: Instantiable {^    @Instantiated public let next0: Layer2_0^    @Instantiated public let next1: Layer2_1^    @Instantiated public let upBuilder: Instantiator<Layer0_0>^    public init(next0: Layer2_0, next1: Layer2_1, upBuilder: Instantiator<Layer0_0>) {^        self.next0 = next0^        self.next1 = next1^        self.upBuilder = upBuilder^    }^}
	S~@Instantiable^public final class Layer1_1: Instantiable {^    @Instantiated public let next0: Layer2_0^    @Instantiated public let next1: Layer2_1^    @Instantiated public let upBuilder: Instantiator<Layer0_0>^    public init(next0: Layer2_0, next1: Layer2_1, upBuilder: Instantiator<Layer0_0>) {^        self.next0 = next0^        self.next1 = next1^        self.upBuilder = upBuilder^    }^}
	S~@Instantiable^public final class Layer2_0: Instantiable {^    @Instantiated public let leafBuilder: SendableInstantiator<Leaf>^    @Instantiated public let upBuilder: Instantiator<Layer1_0>^    public init(leafBuilder: SendableInstantiator<Leaf>, upBuilder: Instantiator<Layer1_0>) {^        self.leafBuilder = leafBuilder^        self.upBuilder = upBuilder^    }^}
	S~@Instantiable^public final class Layer2_1: Instantiable {^    @Instantiated public let leafBuilder: SendableInstantiator<Leaf>^    @Instantiated public let upBuilder: Instantiator<Layer1_0>^    public init(leafBuilder: SendableInstantiator<Leaf>, upBuilder: Instantiator<Layer1_0>) {^        self.leafBuilder = leafBuilder^        self.upBuilder = upBuilder^    }^}
	M~Library~~
	R~@Instantiable^public struct Badge: Instantiable {^    init(token: Token?) {^        self.token = token^    }^^    @Received(onlyIfAvailable: true) let token: Token?^}
	R~@Instantiable(generateDependencyTree: true)^public struct Panel: Instantiable {^    public init(badge: Badge) {^        self.badge = badge^    }^^    @Instantiated public let badge: Badge^}
	R~@Instantiable^struct Token: Instantiable {^    init() {}^}
	M~App~Library~
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(token: Panel) {^        self.token = token^    }^^    @Instantiated public let token: Panel^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	S~@Instantiable^public final class S0: Instantiable {^    @Instantiated public let s1Builder: Instantiator<S1>^    @Instantiated public let s2Builder: SendableInstantiator<S2>^    public init(s1Builder: Instantiator<S1>, s2Builder: SendableInstantiator<S2>) { self.s1Builder = s1Builder; self.s2Builder = s2Builder }^}
	S~@Instantiable^public final class S2: Instantiable, Sendable {^    @Instantiated public let s1Builder: SendableInstantiator<S1>^    public init(s1Builder: SendableInstantiator<S1>) { self.s1Builder = s1Builder }^}
	R~public protocol EventTracker {}
	C~~Analytics~EventTracker, Instantiable~public~
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(analytics: Analytics, settingsBuilder: Instantiator<Settings>) {^        self.analytics = analytics^        self.settingsBuilder = settingsBuilder^    }^^    @Instantiated public let settingsBuilder: Instantiator<Settings>^    @Instantiated public let analytics: Analytics^}
	C~~Settings~Instantiable~public~499
	C~isRoot: true~Root~Instantiable~public~500,88
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(analytics: LazilyInstantiated<Analytics>, settingsBuilder: Instantiator<Settings>) {^        self.analytics = analytics^        self.settingsBuilder = settingsBuilder^    }^^    @Instantiated public let settingsBuilder: Instantiator<Settings>^    @Instantiated public let analytics: LazilyInstantiated<Analytics>^}
	C~isRoot: true~Root~Instantiable~public~158,88
	R~public struct AnyTracker: EventTracker {^    public let tracker: any EventTracker^^    public init(_ tracker: any EventTracker) {^        self.tracker = tracker^    }^}
	C~~Detail~Instantiable~public~501
	C~~Settings~Instantiable~public~502,18
	R~@Instantiable^public struct Holder: Instantiable {^    public init(reader: Reader) {^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^}
	R~@Instantiable^public struct LazyParent: Instantiable {^    public init(readerBuilder: Instantiator<Reader>, x: LazilyInstantiated<X>) {^        self.readerBuilder = readerBuilder^        self.x = x^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let x: LazilyInstantiated<X>^}
	R~@Instantiable^public struct Reader: Instantiable {^    public init(renamed: X) {^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "x", ofType: X.self) public let renamed: X^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(valueParent: ValueParent, lazyParent: LazyParent) {^        self.valueParent = valueParent^        self.lazyParent = lazyParent^    }^^    @Instantiated public let valueParent: ValueParent^    @Instantiated public let lazyParent: LazyParent^}
	R~@Instantiable^public struct ValueParent: Instantiable {^    public init(x: X, holder: Holder) {^        self.x = x^        self.holder = holder^    }^^    @Instantiated public let x: X^    @Instantiated public let holder: Holder^}
	R~@Instantiable^public struct X: Instantiable {^    public init() {}^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(lazyParent: LazyParent, valueParent: ValueParent) {^        self.lazyParent = lazyParent^        self.valueParent = valueParent^    }^^    @Instantiated public let lazyParent: LazyParent^    @Instantiated public let valueParent: ValueParent^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    @Instantiated public let top: Top^    public init(top: Top) { self.top = top }^}
	S~@Instantiable^public final class Top: Instantiable, @unchecked Sendable {^    @Instantiated public let middle: Middle^    @Instantiated public let loopBuilder: Instantiator<Loop>^    public init(middle: Middle, loopBuilder: Instantiator<Loop>) { self.middle = middle; self.loopBuilder = loopBuilder }^}
	S~@Instantiable^public final class Middle: Instantiable, @unchecked Sendable {^    @Instantiated public let loopBuilder: SendableInstantiator<Loop>^    public init(loopBuilder: SendableInstantiator<Loop>) { self.loopBuilder = loopBuilder }^}
	S~@Instantiable^public final class Loop: Instantiable, @unchecked Sendable {^    @Instantiated public let topBuilder: Instantiator<Top>^    public init(topBuilder: Instantiator<Top>) { self.topBuilder = topBuilder }^}
	C~~Hub~Instantiable~public~503,504,505,92
	C~~Label0~Instantiable~public~
	C~~Label1~Instantiable~public~
	C~~Label2~Instantiable~public~
	C~~Leaf~Instantiable~public~506,507,508
	C~~Member0~Instantiable~public~509,510
	C~~Member1~Instantiable~public~511,510
	C~~Member2~Instantiable~public~512,510
	C~isRoot: true~Root~Instantiable~public~510
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(van: SendableLazilyInstantiated<Van>) {^        self.van = van^    }^^    @Instantiated public let van: SendableLazilyInstantiated<Van>^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(van: SendableLazilyInstantiated<Van>) {^        self.van = van^    }^^    @Instantiated public let van: SendableLazilyInstantiated<Van>^}
	C~~Van~Instantiable, @unchecked Sendable~public~513,514
	C~~Bike~Instantiable, @unchecked Sendable~public~515
	S~@Instantiable^public final class Wheel: Instantiable, Sendable {^    public init(size: Int = 3) {^        self.size = size^    }^^    public let size: Int^}
	M~App~SafeDI~
	C~~Shared~Instantiable~public~516
	C~~Loop~Instantiable~public~517
	C~~Looper~Instantiable~public~518
	C~isRoot: true~Root~Instantiable~public~519,520,521,522,523,524,525,526,527,528,529,530,531,532,533,534,535,536,537,538,364
	C~isRoot: true~Root~Instantiable~public~538,537,536,535,534,533,532,531,530,529,528,527,526,525,524,523,522,521,520,519,364
	C~isRoot: true~Root~Instantiable~public~539,540,364
	C~~Shared~Instantiable, Sendable~public~92
	C~isRoot: true~Root~Instantiable~public~541,542,364
	C~isRoot: true~Root~Instantiable~public~539,543,364
	C~isRoot: true~Root~Instantiable~public~544,542,364
	C~~Other~Instantiable~public~
	C~~Detail~Instantiable~public~545
	C~~Step~Instantiable~public~372,104
	C~isRoot: true~Root~Instantiable~public~372,104,546
	C~~Tail~Instantiable~public~547
	C~~Flow~Instantiable~public~372,104,548
	C~isRoot: true~Shell~Instantiable~public~547
	C~~Screen~Instantiable~public~159,549,238,18
	C~isRoot: true~Root~Instantiable~public~372,104
	C~~Flow~Instantiable~public~372,104,547
	M~Middle~Feature~
	R~@Instantiable(isRoot: true)^public struct Looping: Instantiable {^    public init(stepBuilder: Instantiator<Step>) {^        self.stepBuilder = stepBuilder^    }^^    @Instantiated public let stepBuilder: Instantiator<Step>^}
	R~@Instantiable(isRoot: true)^public struct Plain: Instantiable {^    public init(service: Service) {^        self.service = service^    }^^    @Instantiated public let service: Service^}
	R~@Instantiable^public struct Step: Instantiable {^    public init(tag: LazilyInstantiated<Tag>, innerBuilder: Instantiator<Inner>) {^        self.tag = tag^        self.innerBuilder = innerBuilder^    }^^    @Instantiated public let tag: LazilyInstantiated<Tag>^    @Instantiated public let innerBuilder: Instantiator<Inner>^}
	R~@Instantiable^public struct Inner: Instantiable {^    public init(stepBuilder: Instantiator<Step>, detail: Detail, badge: Badge) {^        self.stepBuilder = stepBuilder^        self.detail = detail^        self.badge = badge^    }^^    @Instantiated public let stepBuilder: Instantiator<Step>^    @Instantiated public let detail: Detail^    @Instantiated public let badge: Badge^}
	R~@Instantiable^public struct Detail: Instantiable {^    public init(tag: LazilyInstantiated<Tag>) {^        self.tag = tag^    }^^    @Received public let tag: LazilyInstantiated<Tag>^}
	R~@Instantiable^public struct Badge: Instantiable {^    public init(tag: Tag) {^        self.tag = tag^    }^^    @Received public let tag: Tag^}
	R~@Instantiable^public struct Tag: Instantiable {^    public init() {}^}
	R~public protocol Api: Sendable {}
	R~@Instantiable(generateMock: .public)^public struct Holder: Instantiable {^    init(api: any Api) {^        self.api = api^    }^^    @Instantiated public let api: any Api^}
	R~@Instantiable(generateMock: true)^public struct Plain: Instantiable {^    public init(service: Service) {^        self.service = service^    }^^    @Instantiated public let service: Service^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(screen: Screen) {^        self.screen = screen^    }^^    @Instantiated public let screen: Screen^}
	R~@Instantiable(generateDependencyTree: true)^public struct Screen: Instantiable {^    public init(service: Service) {^        self.service = service^    }^^    @Instantiated public let service: Service^}
	R~@Instantiable(generateDependencyTree: true)^public struct Screen: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateDependencyTree: true)^public struct Panel: Instantiable {^    public init(service: Service) {^        self.service = service^    }^^    @Instantiated public let service: Service^}
	C~generateDependencyTree: true~Home~Instantiable~public~173,174
	R~@Instantiable(generateDependencyTree: true)^public struct Home: Instantiable {^    public init(screen: Screen) {^        self.screen = screen^    }^^    @Instantiated public let screen: Screen^}
	R~@Instantiable^public struct Screen: Instantiable {^    public init(api: any Api) {^        self.api = api^    }^^    @Instantiated public let api: any Api^}
	R~@Instantiable(generateDependencyTree: true)^public struct Home: Instantiable {^    public init(first: First) {^        self.first = first^    }^^    @Instantiated public let first: First^}
	R~@Instantiable^public struct First: Instantiable {^    public init(secondBuilder: Instantiator<Second>) {^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let secondBuilder: Instantiator<Second>^}
	R~@Instantiable^public struct Second: Instantiable {^    public init(firstBuilder: Instantiator<First>) {^        self.firstBuilder = firstBuilder^    }^^    @Instantiated public let firstBuilder: Instantiator<First>^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(home: Home) {^        self.home = home^    }^^    @Instantiated public let home: Home^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(screen: Screen, stepBuilder: Instantiator<Step>) {^        self.screen = screen^        self.stepBuilder = stepBuilder^    }^^    @Instantiated public let screen: Screen^    @Instantiated public let stepBuilder: Instantiator<Step>^}
	R~@Instantiable^public struct Step: Instantiable {^    public init(detailBuilder: Instantiator<Detail>) {^        self.detailBuilder = detailBuilder^    }^^    @Instantiated public let detailBuilder: Instantiator<Detail>^}
	R~@Instantiable^public struct Detail: Instantiable {^    public init(stepBuilder: Instantiator<Step>) {^        self.stepBuilder = stepBuilder^    }^^    @Instantiated public let stepBuilder: Instantiator<Step>^}
	C~isRoot: true~Root~Instantiable~public~
	M~Feature~Library~
	R~@Instantiable(generateDependencyTree: true)^public struct Panel: Instantiable {^    public init(service: any Service) {^        self.service = service^    }^^    @Instantiated public let service: any Service^}
	R~@Instantiable(fulfillingAdditionalTypes: [(any Service).self])^public struct DefaultService: Instantiable, Service {^    public init() {}^}
	C~generateMock: true~Root~Instantiable~public~112,74
	C~~A~Instantiable~public~550
	C~~Mid~Instantiable~public~551
	C~~Theme~Instantiable~public~74
	C~generateMock: true~Root~Instantiable~public~173,174
	C~~First~Instantiable~public~320
	C~~Second~Instantiable~public~552
	C~~Home~Instantiable~public~553
	C~~Room~Instantiable~public~320
	C~~Den~Instantiable~public~554
	C~~Cave~Instantiable~public~552
	C~generateMock: true~Root~Instantiable~public~555
	C~~Membert~Instantiable~public~556
	C~~Members~Instantiable~public~557
	C~~Memberr~Instantiable~public~558
	C~~Memberq~Instantiable~public~559
	C~~Memberp~Instantiable~public~560
	C~~Membero~Instantiable~public~561
	C~~Membern~Instantiable~public~562
	C~~Memberm~Instantiable~public~563
	C~~Memberl~Instantiable~public~564
	C~~Memberk~Instantiable~public~565
	C~~Memberj~Instantiable~public~566
	C~~Memberi~Instantiable~public~567
	C~~Memberh~Instantiable~public~568
	C~~Memberg~Instantiable~public~569
	C~~Memberf~Instantiable~public~570
	C~~Membere~Instantiable~public~571
	C~~Memberd~Instantiable~public~572
	C~~Memberc~Instantiable~public~573
	C~~Memberb~Instantiable~public~574
	C~~Membera~Instantiable~public~555
	R~@globalActor^public actor BackgroundActor {^    public static let shared = BackgroundActor()^}
	C~mockAttributes: "@BackgroundActor", generateMock: true~Detail~Instantiable~public~
	C~mockAttributes: "@BackgroundActor", generateMock: true~Screen~Instantiable~public~18
	C~mockAttributes: "@MainActor", generateMock: true~Detail~Instantiable~public~17
	S~@MainActor^@Instantiable^public final class Badge: Instantiable {^    public init() {}^}
	M~Core~SafeDI~
	M~Feature~Core SafeDI~
	C~generateMock: true~Screen~Instantiable~public~575,391
	C~~Row~Instantiable~public~576
	C~~Row~Instantiable~public~577
	C~generateMock: .public~Panel~Instantiable~public~30
	M~Feed~SafeDI~
	M~App~Feed SafeDI~
	C~generateMock: true~Root0~Instantiable~public~53,411
	C~generateMock: true~Root1~Instantiable~public~53,411
	C~generateMock: true~Root2~Instantiable~public~53,411
	C~generateMock: true~Root3~Instantiable~public~53,411
	C~generateMock: true~Root4~Instantiable~public~53,411
	C~generateMock: true~Root5~Instantiable~public~53,411
	C~generateMock: true~Root6~Instantiable~public~53,411
	C~generateMock: true~Root7~Instantiable~public~53,411
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~578
	C~~Link0~Instantiable~public~183
	C~~Link1~Instantiable~public~180
	C~~Link2~Instantiable~public~184
	C~~Link3~Instantiable~public~185
	C~~Link4~Instantiable~public~187
	C~~Link5~Instantiable~public~188
	C~~Link6~Instantiable~public~189
	C~~Link7~Instantiable~public~190
	C~~Link8~Instantiable~public~579
	C~~Link9~Instantiable~public~580
	C~~Link10~Instantiable~public~581
	C~~Link11~Instantiable~public~582
	C~~Link12~Instantiable~public~583
	C~~Link13~Instantiable~public~584
	C~~Link14~Instantiable~public~585
	R~@Instantiable^public final class Link15: Instantiable {^    public init() {^    }
	R~@Instantiable^public final class Link7: Instantiable {^    public init() {^    }
	R~@Instantiable(generateMock: true)^public actor Screen: Instantiable {^    public init(detail: Detail, detailBuilder: SendableInstantiator<Detail>) {^        self.detail = detail^        self.detailBuilder = detailBuilder^    }^^    @Instantiated let detail: Detail^    @Instantiated let detailBuilder: SendableInstantiator<Detail>^}
	S~@Instantiable^public final class Detail: Instantiable, Sendable {^    public init(title: String = "Detail") {^        self.title = title^    }^^    let title: String^}
	C~generateMock: true~Screen~Instantiable~public~122,30
	C~generateMock: true~Screen~Instantiable~public~586
	C~generateMock: true~ZetaRoot~Instantiable~public~587,588,589
	C~~ZetaPanel~Instantiable~public~590
	C~~ZetaWorker~Instantiable, Sendable~public~591
	C~~Zeta~Instantiable, Sendable~public~
	C~generateMock: true~AlphaRoot~Instantiable~public~592,593,594
	C~~AlphaPanel~Instantiable~public~595
	C~~AlphaWorker~Instantiable, Sendable~public~596
	C~~Alpha~Instantiable, Sendable~public~
	C~generateMock: true~Screen~Instantiable~public~60,143,411,200,409
	C~~Gauge~Instantiable~public~597
	C~~Panel~Instantiable~public~393,598
	C~~Worker~Instantiable, Sendable~public~16
	C~~Filter~Instantiable~public~
	R~@Instantiable^package struct TokenCache: Instantiable {^    package init(filter: Instantiator<Filter>?) {^        self.filter = filter^    }^^    @Received(onlyIfAvailable: true) let filter: Instantiator<Filter>?^}
	R~@Instantiable(generateMock: .public)^public struct Cache: Instantiable {^    package init(tokenCache: TokenCache) {^        self.tokenCache = tokenCache^    }^^    @Instantiated let tokenCache: TokenCache^}
	M~App~Core SafeDI~
	R~@Instantiable^public struct Wrapper: Instantiable {^    public init(cache: Cache) {^        self.cache = cache^    }^^    @Instantiated public let cache: Cache^}
	R~@Instantiable(generateMock: true)^public struct Screen: Instantiable {^    public init(wrapperBuilder: SendableInstantiator<Wrapper>) {^        self.wrapperBuilder = wrapperBuilder^    }^^    @Instantiated public let wrapperBuilder: SendableInstantiator<Wrapper>^}
	C~~B~Instantiable~public~408
	C~generateMock: true~Screen~Instantiable~public~59,411
	C~~Worker~Instantiable~public~599
	C~~Clock~Instantiable, Sendable~public~
	C~generateMock: true~Screen~Instantiable~public~125,411
	C~~Reader~Instantiable~public~600
	C~~Worker~Instantiable~public~601
	C~generateMock: true~A~Instantiable~public~72
	R~@Instantiable(generateMock: true)^public struct Screen2: Instantiable {^    public init(shared: Shared, first: First2, second: Second2) {^        self.shared = shared^        self.first = first^        self.second = second^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let first: First2^    @Instantiated public let second: Second2^}
	R~@Instantiable(generateMock: true)^public struct Screen3: Instantiable {^    public init(shared: Shared, first: First3, second: Second3) {^        self.shared = shared^        self.first = first^        self.second = second^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let first: First3^    @Instantiated public let second: Second3^}
	R~@Instantiable^public struct First2: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Second2: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct First3: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Second3: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Chain2: Instantiable {^    public init(chain3: Chain3) {^        self.chain3 = chain3^    }^^    @Instantiated public let chain3: Chain3^}
	R~@Instantiable^public struct Chain4: Instantiable {^    public init(chain5: Chain5) {^        self.chain5 = chain5^    }^^    @Instantiated public let chain5: Chain5^}
	R~@Instantiable^public struct Chain5: Instantiable {^    public init(chain6: Chain6) {^        self.chain6 = chain6^    }^^    @Instantiated public let chain6: Chain6^}
	R~@Instantiable^public struct Chain6: Instantiable {^    public init(chain7: Chain7) {^        self.chain7 = chain7^    }^^    @Instantiated public let chain7: Chain7^}
	R~@Instantiable^public struct Chain7: Instantiable {^    public init(chain8: Chain8) {^        self.chain8 = chain8^    }^^    @Instantiated public let chain8: Chain8^}
	R~@Instantiable^public struct Chain8: Instantiable {^    public init(chain9: Chain9) {^        self.chain9 = chain9^    }^^    @Instantiated public let chain9: Chain9^}
	R~@Instantiable^public struct Chain9: Instantiable {^    public init(chain10: Chain10) {^        self.chain10 = chain10^    }^^    @Instantiated public let chain10: Chain10^}
	R~@Instantiable^public struct Chain10: Instantiable {^    public init(chain11: Chain11) {^        self.chain11 = chain11^    }^^    @Instantiated public let chain11: Chain11^}
	R~@Instantiable^public struct Chain11: Instantiable {^    public init(chain12: Chain12) {^        self.chain12 = chain12^    }^^    @Instantiated public let chain12: Chain12^}
	R~@Instantiable^public struct Chain12: Instantiable {^    public init(chain13: Chain13) {^        self.chain13 = chain13^    }^^    @Instantiated public let chain13: Chain13^}
	R~@Instantiable^public struct Chain13: Instantiable {^    public init(chain14: Chain14) {^        self.chain14 = chain14^    }^^    @Instantiated public let chain14: Chain14^}
	R~@Instantiable^public struct Chain14: Instantiable {^    public init(chain15: Chain15) {^        self.chain15 = chain15^    }^^    @Instantiated public let chain15: Chain15^}
	R~@Instantiable^public struct Chain15: Instantiable {^    public init() {}^}
	R~@Instantiable(generateMock: true)^public struct Screen4: Instantiable {^    public init(shared: Shared, first: First4, second: Second4) {^        self.shared = shared^        self.first = first^        self.second = second^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let first: First4^    @Instantiated public let second: Second4^}
	R~@Instantiable(generateMock: true)^public struct Screen5: Instantiable {^    public init(shared: Shared, first: First5, second: Second5) {^        self.shared = shared^        self.first = first^        self.second = second^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let first: First5^    @Instantiated public let second: Second5^}
	R~@Instantiable(generateMock: true)^public struct Screen6: Instantiable {^    public init(shared: Shared, first: First6, second: Second6) {^        self.shared = shared^        self.first = first^        self.second = second^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let first: First6^    @Instantiated public let second: Second6^}
	R~@Instantiable(generateMock: true)^public struct Screen7: Instantiable {^    public init(shared: Shared, first: First7, second: Second7) {^        self.shared = shared^        self.first = first^        self.second = second^    }^^    @Instantiated public let shared: Shared^    @Instantiated public let first: First7^    @Instantiated public let second: Second7^}
	R~@Instantiable^public struct First4: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Second4: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct First5: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Second5: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct First6: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Second6: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct First7: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Second7: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Chain3: Instantiable {^    public init() {}^}
	M~Contracts~~
	R~public protocol Thing {}
	R~public struct AnyThing: Thing {^    public init(_ thing: some Thing) {^        self.thing = thing^    }^^    let thing: any Thing^}
	M~Impl~Contracts~
	R~@Instantiable^public struct DefaultThing: Instantiable, Thing {^    public init() {}^}
	M~App~Contracts~
	R~@Instantiable^public struct Chain0: Instantiable {^    public init(thing: AnyThing) {^        self.thing = thing^    }^^    @Instantiated(fulfilledByType: "DefaultThing", erasedToConcreteExistential: true) public let thing: AnyThing^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(id: Int, theme: Theme?, session: LazilyInstantiated<Session>, store: SessionStore) {^        self.id = id^        self.theme = theme^        self.session = session^        self.store = store^    }^^    @Forwarded public let id: Int^    @Received(onlyIfAvailable: true) public let theme: Theme?^    @Received public let session: LazilyInstantiated<Session>^    @Instantiated public let store: SessionStore^}
	R~@Instantiable^public struct Session: Instantiable {^    public init(token: String) {^        self.token = token^    }^^    @Forwarded public let token: String^}
	R~public struct Theme {}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(session: LazilyInstantiated<Session>) {^        self.session = session^    }^^    @Instantiated public let session: LazilyInstantiated<Session>^}
	C~~Panel~Instantiable~public~411
	C~generateMock: true~Screen~Instantiable~public~60
	C~generateMock: true~Home~Instantiable~public~53
	R~@Instantiable^public struct Panel: Instantiable {^    public init(footer: Footer, badge: Badge) {^        self.footer = footer^        self.badge = badge^    }^^    @Instantiated public let footer: Footer^    @Instantiated public let badge: Badge^}
	R~@Instantiable^public struct Footer: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Badge: Instantiable {^    public init(footer: Footer?) {^        self.footer = footer^    }^^    @Received(onlyIfAvailable: true) public let footer: Footer?^}
	C~~Logger~Instantiable, Sendable~public~302
	R~@Instantiable^public struct Ticker: Instantiable, Sendable {^    public init(logger: Logger?) {^        self.logger = logger^    }^^    @Received(onlyIfAvailable: true) public let logger: Logger?^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(log: Log?, store: Store) {^        self.log = log^        self.store = store^    }^^    @Received(onlyIfAvailable: true) public let log: Log?^    @Instantiated public let store: Store^}
	R~@Instantiable^public struct Clock: Instantiable {^    public init(log: Instantiator<Log>) {^        self.log = log^    }^^    @Received public let log: Instantiator<Log>^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(leaf: AnyLeaf) {^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true) public let leaf: AnyLeaf^}
	R~public struct AnyLeaf {^    public init(_ leaf: Leaf) {^        self.leaf = leaf^    }^^    let leaf: Leaf^}
	C~generateMock: true~ShareHolderA~Instantiable~public~602
	C~generateMock: true~ShareHolderB~Instantiable~public~602
	S~@Instantiable(fulfillingAdditionalTypes: [ShareApi.self])^public final class ShareService: Instantiable, ShareApi {^    public init(shareTickerBuilder: Instantiator<ShareTicker>, shareName: String = "share") {^        self.shareTickerBuilder = shareTickerBuilder^        self.shareName = shareName^    }^^    @Instantiated public let shareTickerBuilder: Instantiator<ShareTicker>^    let shareName: String^}
	R~public struct AnyShareApi: ShareApi {^    public init(_ value: any ShareApi) {^        self.value = value^    }^^    public let value: any ShareApi^}
	C~~ShareTicker~Instantiable~public~603
	C~generateMock: true~TickerHolder~Instantiable~public~604
	R~@Instantiable^public struct Panel: Instantiable {^    public init(sign: Sign) {^        self.sign = sign^    }^^    @Instantiated public let sign: Sign^}
	R~@Instantiable^public struct Sign: Instantiable {^    public init() {^        depth = 0^    }^^    init(depth: Int) {^        self.depth = depth^    }^^    public static func mock(depth: Int = 3) -> Sign {^        Sign(depth: depth)^    }^^    let depth: Int^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(worker: Worker) {^        self.worker = worker^    }^^    @Instantiated public let worker: Worker^}
	R~@Instantiable^public actor Worker: Instantiable {^    public init(clock: Clock) {^        self.clock = clock^    }^^    @Instantiated let clock: Clock^}
	R~@Instantiable^public struct Clock: Instantiable, Sendable {^    public init() {}^}
	R~@Instantiable^public struct Panel: Instantiable, Sendable {^    public init(gauge: Gauge, label: Label) {^        self.gauge = gauge^        self.label = label^    }^^    @Instantiated public let gauge: Gauge^    @Instantiated public let label: Label^}
	R~@Instantiable^public struct Gauge: Instantiable, Sendable {^    public init(dial: Dial) {^        self.dial = dial^    }^^    @Instantiated public let dial: Dial^}
	R~@Instantiable^public struct Dial: Instantiable, Sendable {^    public init(size: Int = 1) {^        self.size = size^    }^^    let size: Int^}
	R~@Instantiable^public struct Label: Instantiable, Sendable {^    public init(text: String = "") {^        self.text = text^    }^^    let text: String^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(panel: Panel, badge: Badge) {^        self.panel = panel^        self.badge = badge^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let badge: Badge^}
	R~@Instantiable^public struct Gauge: Instantiable {^    public init(service: ServiceA) {^        self.service = service^    }^^    @Received public let service: ServiceA^}
	R~@Instantiable^public struct Badge: Instantiable {^    public init(service: ServiceB) {^        self.service = service^    }^^    @Received public let service: ServiceB^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(ticker: Ticker, panel: Panel) {^        self.ticker = ticker^        self.panel = panel^    }^^    @Instantiated public let ticker: Ticker^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(ticker: Ticker, panel: Panel) {^        self.ticker = ticker^        self.panel = panel^    }^^    @Instantiated public let ticker: Ticker^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct Section: Instantiable {^    public init(ticker: Ticker) {^        self.ticker = ticker^    }^^    @Instantiated public let ticker: Ticker^}
	R~@Instantiable^public struct Ticker: Instantiable {^    public init() {}^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(panel: Panel, extra: Extra0) {^        self.panel = panel^        self.extra = extra^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let extra: Extra0^}
	R~@Instantiable^public struct Extra0: Instantiable {^    public init(gadget: Gadget0) {^        self.gadget = gadget^    }^^    @Instantiated public let gadget: Gadget0^}
	R~public struct Gadget0 {}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(panel: Panel, extra: Extra1) {^        self.panel = panel^        self.extra = extra^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let extra: Extra1^}
	R~@Instantiable^public struct Extra1: Instantiable {^    public init(gadget: Gadget1) {^        self.gadget = gadget^    }^^    @Instantiated public let gadget: Gadget1^}
	R~@Instantiable(generateMock: true)^public struct Screen2: Instantiable {^    public init(panel: Panel, extra: Extra2) {^        self.panel = panel^        self.extra = extra^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let extra: Extra2^}
	R~@Instantiable^public struct Extra2: Instantiable {^    public init(gadget: Gadget2) {^        self.gadget = gadget^    }^^    @Instantiated public let gadget: Gadget2^}
	R~@Instantiable(generateMock: true)^public struct Screen3: Instantiable {^    public init(panel: Panel, extra: Extra3) {^        self.panel = panel^        self.extra = extra^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let extra: Extra3^}
	R~@Instantiable^public struct Extra3: Instantiable {^    public init(gadget: Gadget3) {^        self.gadget = gadget^    }^^    @Instantiated public let gadget: Gadget3^}
	R~@Instantiable^public struct Gauge: Instantiable {^    public init(gadget: Gadget) {^        self.gadget = gadget^    }^^    @Instantiated public let gadget: Gadget^}
	R~@Instantiable(generateMock: true)^public struct Screen4: Instantiable {^    public init(panel: Panel, extra: Extra4) {^        self.panel = panel^        self.extra = extra^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let extra: Extra4^}
	R~@Instantiable^public struct Extra4: Instantiable {^    public init(gadget: Gadget4) {^        self.gadget = gadget^    }^^    @Instantiated public let gadget: Gadget4^}
	R~@Instantiable(generateMock: true)^public struct Screen5: Instantiable {^    public init(panel: Panel, extra: Extra5) {^        self.panel = panel^        self.extra = extra^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let extra: Extra5^}
	R~@Instantiable^public struct Extra5: Instantiable {^    public init(gadget: Gadget5) {^        self.gadget = gadget^    }^^    @Instantiated public let gadget: Gadget5^}
	R~@Instantiable(generateMock: true)^public struct Screen6: Instantiable {^    public init(panel: Panel, extra: Extra6) {^        self.panel = panel^        self.extra = extra^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let extra: Extra6^}
	R~@Instantiable^public struct Extra6: Instantiable {^    public init(gadget: Gadget6) {^        self.gadget = gadget^    }^^    @Instantiated public let gadget: Gadget6^}
	R~@Instantiable(generateMock: true)^public struct Screen7: Instantiable {^    public init(panel: Panel, extra: Extra7) {^        self.panel = panel^        self.extra = extra^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let extra: Extra7^}
	R~@Instantiable^public struct Extra7: Instantiable {^    public init(gadget: Gadget7) {^        self.gadget = gadget^    }^^    @Instantiated public let gadget: Gadget7^}
	R~@Instantiable(generateMock: true)^public struct NorthShell: Instantiable {^    public init(pane: Pane) {^        self.pane = pane^    }^^    @Instantiated public let pane: Pane^}
	R~@Instantiable(generateMock: true)^public struct SouthShell: Instantiable {^    public init(pane: Pane) {^        self.pane = pane^    }^^    @Instantiated public let pane: Pane^}
	R~@Instantiable^public struct Alpha: Instantiable {^    public init(betaBuilder: Instantiator<Beta>, clock: Clock) {^        self.betaBuilder = betaBuilder^        self.clock = clock^    }^^    @Received public let betaBuilder: Instantiator<Beta>^    @Instantiated public let clock: Clock^}
	R~@Instantiable^public struct Beta: Instantiable {^    public init(alphaBuilder: Instantiator<Alpha>, ticker: Ticker) {^        self.alphaBuilder = alphaBuilder^        self.ticker = ticker^    }^^    @Received public let alphaBuilder: Instantiator<Alpha>^    @Instantiated public let ticker: Ticker^}
	R~@Instantiable^public struct Ticker: Instantiable {^    public init(alphaBuilder: Instantiator<Alpha>) {^        self.alphaBuilder = alphaBuilder^    }^^    @Received public let alphaBuilder: Instantiator<Alpha>^}
	R~@Instantiable^public struct Pane: Instantiable {^    public init(alphaBuilder: Instantiator<Alpha>, betaBuilder: Instantiator<Beta>) {^        self.alphaBuilder = alphaBuilder^        self.betaBuilder = betaBuilder^    }^^    @Instantiated public let alphaBuilder: Instantiator<Alpha>^    @Instantiated public let betaBuilder: Instantiator<Beta>^}
	R~@Instantiable(generateMock: true)^public struct Other: Instantiable {^    public init(helper: Helper) {^        self.helper = helper^    }^^    @Instantiated public let helper: Helper^}
	R~@Instantiable(generateMock: true)^public struct Dashboard: Instantiable {^    public init(detailBuilder: Instantiator<Detail>, banner: Banner) {^        self.detailBuilder = detailBuilder^        self.banner = banner^    }^^    @Instantiated public let detailBuilder: Instantiator<Detail>^    @Instantiated public let banner: Banner^}
	R~@Instantiable(generateMock: true)^public struct Sidebar: Instantiable {^    public init(banner: Banner) {^        self.banner = banner^    }^^    @Instantiated public let banner: Banner^}
	R~@Instantiable(generateMock: .public)^public struct Screen: Instantiable {^    public init(panel: Panel, badge: Badge) {^        self.panel = panel^        self.badge = badge^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let badge: Badge^}
	R~@Instantiable(generateMock: true)^public struct Sidebar: Instantiable {^    public init(badge: Badge) {^        self.badge = badge^    }^^    @Instantiated public let badge: Badge^}
	C~generateMock: true~Sidebar~Instantiable~public~60
	C~~Panel~Instantiable~public~16,59
	C~generateMock: true~Root~Instantiable~public~53,482
	C~generateMock: true~Sidebar~Instantiable~public~482
	C~~Banner~Instantiable~public~605
	C~~Icon~Instantiable~public~
	R~@Instantiable^public struct Panel: Instantiable {^    public init(clock: Clock) {^        self.clock = clock^    }^^    @Instantiated public let clock: Clock^}
	R~@Instantiable(generateMock: .public)^public struct Entry: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(clock: LazilyInstantiated<Clock>) {^        self.clock = clock^    }^^    @Instantiated public let clock: LazilyInstantiated<Clock>^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(panel: Panel, holder: Holder) {^        self.panel = panel^        self.holder = holder^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let holder: Holder^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(clock: LazilyInstantiated<Clock>) {^        self.clock = clock^    }^^    @Instantiated public let clock: LazilyInstantiated<Clock>^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(clock: SendableLazilyInstantiated<Clock>) {^        self.clock = clock^    }^^    @Instantiated public let clock: SendableLazilyInstantiated<Clock>^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(timer: LazilyInstantiated<Clock>) {^        self.timer = timer^    }^^    @Instantiated public let timer: LazilyInstantiated<Clock>^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(panel: Panel, badge: TopBadge) {^        self.panel = panel^        self.badge = badge^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let badge: TopBadge^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(panel: Panel, badge: TopBadge) {^        self.panel = panel^        self.badge = badge^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let badge: TopBadge^}
	R~@Instantiable^public struct Section: Instantiable {^    public init(badge: Badge) {^        self.badge = badge^    }^^    @Instantiated public let badge: Badge^}
	R~@Instantiable^public struct Badge: Instantiable {^    public init(dot: Dot) {^        self.dot = dot^    }^^    @Instantiated public let dot: Dot^}
	R~@Instantiable^public struct Dot: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct TopBadge: Instantiable {^    public init(mark: Mark) {^        self.mark = mark^    }^^    @Instantiated public let mark: Mark^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(service: Service, panel: Panel) {^        self.service = service^        self.panel = panel^    }^^    @Instantiated public let service: Service^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(service: Service, panel: Panel) {^        self.service = service^        self.panel = panel^    }^^    @Instantiated public let service: Service^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(first: First, second: Second) {^        self.first = first^        self.second = second^    }^^    @Instantiated public let first: First^    @Instantiated public let second: Second^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(first: First, second: Second) {^        self.first = first^        self.second = second^    }^^    @Instantiated public let first: First^    @Instantiated public let second: Second^}
	R~@Instantiable^public struct First: Instantiable {^    public init(leafBuilder: Instantiator<Leaf>) {^        self.leafBuilder = leafBuilder^    }^^    @Instantiated public let leafBuilder: Instantiator<Leaf>^}
	R~@Instantiable^public struct Leaf: Instantiable {^    public init(mark: Mark) {^        self.mark = mark^    }^^    @Instantiated public let mark: Mark^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(mainSection: Section, panel: Panel) {^        self.mainSection = mainSection^        self.panel = panel^    }^^    @Instantiated public let mainSection: Section^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(mainSection: Section, panel: Panel) {^        self.mainSection = mainSection^        self.panel = panel^    }^^    @Instantiated public let mainSection: Section^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(service: Service, panel: Panel, other: Other) {^        self.service = service^        self.panel = panel^        self.other = other^    }^^    @Instantiated public let service: Service^    @Instantiated public let panel: Panel^    @Instantiated public let other: Other^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(service: Service, panel: Panel, other: Other) {^        self.service = service^        self.panel = panel^        self.other = other^    }^^    @Instantiated public let service: Service^    @Instantiated public let panel: Panel^    @Instantiated public let other: Other^}
	R~@Instantiable^public struct Consumer: Instantiable {^    public init(extra: Extra, source: Service) {^        self.extra = extra^        self.source = source^    }^^    @Instantiated public let extra: Extra^    @Received(fulfilledByDependencyNamed: "service", ofType: Service.self) public let source: Service^}
	R~@Instantiable^public struct Extra: Instantiable {^    public init(dot: Dot) {^        self.dot = dot^    }^^    @Instantiated public let dot: Dot^}
	R~@Instantiable^public struct Other: Instantiable {^    public init(hub: Hub) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(extra: Extra) {^        self.extra = extra^    }^^    @Instantiated public let extra: Extra^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(a: A, b: B) {^        self.a = a^        self.b = b^    }^^    @Instantiated public let a: A^    @Instantiated public let b: B^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(a: A, b: B) {^        self.a = a^        self.b = b^    }^^    @Instantiated public let a: A^    @Instantiated public let b: B^}
	R~@Instantiable^public struct A: Instantiable {^    public init(token: any TokenProtocol, panel: Panel) {^        self.token = token^        self.panel = panel^    }^^    @Instantiated(fulfilledByType: "TokenImpl") public let token: any TokenProtocol^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct B: Instantiable {^    public init(token: TokenProtocol, panel: Panel) {^        self.token = token^        self.panel = panel^    }^^    @Instantiated(fulfilledByType: "TokenImpl") public let token: TokenProtocol^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(section: Section, token: any TokenProtocol) {^        self.section = section^        self.token = token^    }^^    @Instantiated public let section: Section^    @Received public let token: any TokenProtocol^}
	R~@Instantiable^public struct Section: Instantiable {^    public init() {}^}
	R~public protocol TokenProtocol {}
	R~@Instantiable^public struct TokenImpl: Instantiable, TokenProtocol {^    public init() {}^}
	R~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(feature0Builder: Instantiator<Feature0>) {^        self.feature0Builder = feature0Builder^    }^^    @Instantiated private let feature0Builder: Instantiator<Feature0>^}
	R~@Instantiable(generateMock: true)^public final class Feature0: Instantiable {^    public init(feature1Builder: Instantiator<Feature1>, leaf0Builder: Instantiator<Leaf0>, leaf1Builder: Instantiator<Leaf1>) {^        self.feature1Builder = feature1Builder^        self.leaf0Builder = leaf0Builder^        self.leaf1Builder = leaf1Builder^    }^^    @Instantiated private let feature1Builder: Instantiator<Feature1>^    @Instantiated private let leaf0Builder: Instantiator<Leaf0>^    @Instantiated private let leaf1Builder: Instantiator<Leaf1>^}
	R~@Instantiable(generateMock: true)^public final class Feature1: Instantiable {^    public init(feature2Builder: Instantiator<Feature2>, leaf0Builder: Instantiator<Leaf0>, leaf1Builder: Instantiator<Leaf1>) {^        self.feature2Builder = feature2Builder^        self.leaf0Builder = leaf0Builder^        self.leaf1Builder = leaf1Builder^    }^^    @Instantiated private let feature2Builder: Instantiator<Feature2>^    @Instantiated private let leaf0Builder: Instantiator<Leaf0>^    @Instantiated private let leaf1Builder: Instantiator<Leaf1>^}
	R~@Instantiable(generateMock: true)^public final class Feature2: Instantiable {^    public init(leaf0Builder: Instantiator<Leaf0>, leaf1Builder: Instantiator<Leaf1>) {^        self.leaf0Builder = leaf0Builder^        self.leaf1Builder = leaf1Builder^    }^^    @Instantiated private let leaf0Builder: Instantiator<Leaf0>^    @Instantiated private let leaf1Builder: Instantiator<Leaf1>^}
	R~@Instantiable^public final class Leaf0: Instantiable {^    public init(mark: Mark0) {^        self.mark = mark^    }^^    @Instantiated private let mark: Mark0^}
	C~~Mark0~Instantiable~public~
	R~@Instantiable^public final class Leaf1: Instantiable {^    public init(mark: Mark1) {^        self.mark = mark^    }^^    @Instantiated private let mark: Mark1^}
	C~~Mark1~Instantiable~public~
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(name: LazilyInstantiated<Name>, panel: Panel) {^        self.name = name^        self.panel = panel^    }^^    @Instantiated public let name: LazilyInstantiated<Name>^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct Name: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Level3: Instantiable {^    public init(worker: any Working3) {^        self.worker = worker^    }^^    @Instantiated(fulfilledByType: "CoreWorker3") public let worker: any Working3^}
	R~@Instantiable(generateMock: true)^public struct Screen2: Instantiable {^    public init(level1: Level1) {^        self.level1 = level1^    }^^    @Instantiated public let level1: Level1^}
	R~@Instantiable(generateMock: true)^public struct Screen3: Instantiable {^    public init(level1: Level1) {^        self.level1 = level1^    }^^    @Instantiated public let level1: Level1^}
	R~@Instantiable(generateMock: true)^public struct Screen4: Instantiable {^    public init(level1: Level1) {^        self.level1 = level1^    }^^    @Instantiated public let level1: Level1^}
	R~@Instantiable(generateMock: true)^public struct Screen5: Instantiable {^    public init(level1: Level1) {^        self.level1 = level1^    }^^    @Instantiated public let level1: Level1^}
	R~@Instantiable(generateMock: true)^public struct Screen6: Instantiable {^    public init(level1: Level1) {^        self.level1 = level1^    }^^    @Instantiated public let level1: Level1^}
	R~@Instantiable(generateMock: true)^public struct Screen7: Instantiable {^    public init(level1: Level1) {^        self.level1 = level1^    }^^    @Instantiated public let level1: Level1^}
	R~@Instantiable(generateMock: true)^public struct GammaScreen: Instantiable {^    public init(gaugeBuilder: SendableInstantiator<Gauge>, deck: Deck) {^        self.gaugeBuilder = gaugeBuilder^        self.deck = deck^    }^^    @Instantiated public let gaugeBuilder: SendableInstantiator<Gauge>^    @Instantiated public let deck: Deck^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(gaugeBuilder: SendableInstantiator<Gauge>) {^        self.gaugeBuilder = gaugeBuilder^    }^^    @Instantiated public let gaugeBuilder: SendableInstantiator<Gauge>^}
	R~@Instantiable^public struct Gauge: Instantiable {^    public init(meter: Meter) {^        self.meter = meter^    }^^    @Instantiated public let meter: Meter^}
	R~@Instantiable^public struct Meter: Instantiable {^    public init() {}^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(panel: Panel, shown: Panel) {^        self.panel = panel^        self.shown = shown^    }^^    @Instantiated public let panel: Panel^    @Received(fulfilledByDependencyNamed: "panel", ofType: Panel.self) public let shown: Panel^}
	C~generateMock: true~Root~Instantiable~public~482
	C~~Icon~Instantiable~public~53
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(hub: Hub) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub^}
	R~@Instantiable^public struct Hub: Instantiable {^    public init(panel: Panel, dock: Dock) {^        self.panel = panel^        self.dock = dock^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let dock: Dock^}
	C~~Session~Instantiable, Sendable~public~
	C~generateMock: true~Home~Instantiable~public~159,53
	C~generateMock: true~Screen~Instantiable~public~173,174
	C~~First~Instantiable~public~606
	C~~FirstChild~Instantiable~public~
	C~~Second~Instantiable~public~607
	C~~SecondChild~Instantiable~public~162
	C~~FirstChild~Instantiable~public~608
	C~~FirstRepository~Instantiable~public~
	C~~SecondChild~Instantiable~public~162,609
	C~~SecondRepository~Instantiable~public~
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(workerBuilder: SendableInstantiator<Worker>, panel: Panel) {^        self.workerBuilder = workerBuilder^        self.panel = panel^    }^^    @Instantiated public let workerBuilder: SendableInstantiator<Worker>^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(workerBuilder: SendableInstantiator<Worker>, panel: Panel) {^        self.workerBuilder = workerBuilder^        self.panel = panel^    }^^    @Instantiated public let workerBuilder: SendableInstantiator<Worker>^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct Worker: Instantiable, Sendable {^    public init(tile: Tile) {^        self.tile = tile^    }^^    @Instantiated public let tile: Tile^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(frame: Frame) {^        self.frame = frame^    }^^    @Instantiated public let frame: Frame^}
	R~@Instantiable^public struct Frame: Instantiable {^    public init(tile: Tile) {^        self.tile = tile^    }^^    @Instantiated public let tile: Tile^}
	R~@Instantiable^public struct Worker: Instantiable, Sendable {^    public init() {}^}
	R~@Instantiable^public struct Frame: Instantiable {^    public init(workerBuilder: SendableInstantiator<Worker>) {^        self.workerBuilder = workerBuilder^    }^^    @Instantiated public let workerBuilder: SendableInstantiator<Worker>^}
	R~@Instantiable^public struct Screen: Instantiable {^    public init(feature: SendableInstantiator<Feature>) {^        self.feature = feature^    }^^    @Instantiated public let feature: SendableInstantiator<Feature>^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(token: Token, screen: Screen) {^        self.token = token^        self.screen = screen^    }^^    @Instantiated public let token: Token^    @Instantiated public let screen: Screen^}
	R~@Instantiable^public struct Screen: Instantiable {^    public init(feature: Feature, panel: Panel) {^        self.feature = feature^        self.panel = panel^    }^^    @Instantiated public let feature: Feature^    @Instantiated public let panel: Panel^}
	R~@Instantiable(generateMock: true)^public struct Feature: Instantiable, Sendable {^    public init(mark: Mark) {^        self.mark = mark^    }^^    @Instantiated public let mark: Mark^}
	R~@Instantiable(generateMock: true)^public struct Panel: Instantiable {^    public init(token: Token, holder: Holder) {^        self.token = token^        self.holder = holder^    }^^    @Received public let token: Token^    @Instantiated public let holder: Holder^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(feature: SendableInstantiator<Feature>) {^        self.feature = feature^    }^^    @Instantiated public let feature: SendableInstantiator<Feature>^}
	R~@Instantiable^public struct Mark: Instantiable, Sendable {^    public init() {}^}
	R~@Instantiable^public struct Screen: Instantiable {^    public init(featureBuilder: Instantiator<Feature>, mark: Mark) {^        self.featureBuilder = featureBuilder^        self.mark = mark^    }^^    @Instantiated public let featureBuilder: Instantiator<Feature>^    @Instantiated public let mark: Mark^}
	R~@Instantiable(generateMock: true)^public struct Feature: Instantiable {^    public init(name: String, mark: Mark) {^        self.name = name^        self.mark = mark^    }^^    @Forwarded public let name: String^    @Instantiated public let mark: Mark^}
	R~@Instantiable^public struct Screen: Instantiable {^    public init(feature: Feature, mark: Mark) {^        self.feature = feature^        self.mark = mark^    }^^    @Instantiated public let feature: Feature^    @Instantiated public let mark: Mark^}
	R~@Instantiable(generateMock: true)^public struct Feature: Instantiable {^    public init(mark: Mark, count: Int = 1) {^        self.mark = mark^        self.count = count^    }^^    @Instantiated public let mark: Mark^    let count: Int^}
	R~@Instantiable(generateMock: true)^public struct Feature: Instantiable {^    public init(mark: Mark, clock: (any Clock)?) {^        self.mark = mark^        self.clock = clock^    }^^    @Instantiated public let mark: Mark^    @Instantiated(onlyIfAvailable: true) public let clock: (any Clock)?^}
	R~@Instantiable(generateMock: true)^public struct Feature: Instantiable {^    public init(panel: Panel) {^        self.panel = panel^    }^^    @Instantiated public let panel: Panel^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(gear: Gear) {^        self.gear = gear^    }^^    @Instantiated public let gear: Gear^}
	R~@Instantiable^public struct Gear: Instantiable {^    public init(clock: (any Clock)?) {^        self.clock = clock^    }^^    @Instantiated(onlyIfAvailable: true) public let clock: (any Clock)?^}
	R~@Instantiable(generateMock: true)^public struct Feature: Instantiable {^    public init(childBuilder: Instantiator<Child>) {^        self.childBuilder = childBuilder^    }^^    @Instantiated public let childBuilder: Instantiator<Child>^}
	R~@Instantiable^public struct Child: Instantiable {^    public init(featureBuilder: Instantiator<Feature>) {^        self.featureBuilder = featureBuilder^    }^^    @Instantiated public let featureBuilder: Instantiator<Feature>^}
	R~@Instantiable^public struct Screen: Instantiable {^    public init(feature: any FeatureProtocol, mark: Mark) {^        self.feature = feature^        self.mark = mark^    }^^    @Instantiated public let feature: any FeatureProtocol^    @Instantiated public let mark: Mark^}
	R~@Instantiable(fulfillingAdditionalTypes: [FeatureProtocol.self], generateMock: true)^public struct Feature: Instantiable, FeatureProtocol {^    public init(mark: Mark) {^        self.mark = mark^    }^^    @Instantiated public let mark: Mark^}
	R~public protocol FeatureProtocol {}
	R~@Instantiable(fulfillingAdditionalTypes: [FeatureProtocol.self], mockOnly: true, customMockName: "fake")^extension Feature {^    public static func fake() -> any FeatureProtocol {^        Feature(mark: Mark())^    }^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(session: LazilyInstantiated<Session>, widget: Widget) {^        self.session = session^        self.widget = widget^    }^^    @Instantiated public let session: LazilyInstantiated<Session>^    @Instantiated public let widget: Widget^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(value0: Value0, value1: Value1, page: Page) {^        self.value0 = value0^        self.value1 = value1^        self.page = page^    }^^    @Instantiated public let value0: Value0^    @Instantiated public let value1: Value1^    @Instantiated public let page: Page^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(value0: Value0, value1: Value1, page: Page) {^        self.value0 = value0^        self.value1 = value1^        self.page = page^    }^^    @Instantiated public let value0: Value0^    @Instantiated public let value1: Value1^    @Instantiated public let page: Page^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(value0: Value0, value1: Value1, value2: Value2, value3: Value3, value4: Value4, value5: Value5, value6: Value6, value7: Value7, page: Page) {^        self.value0 = value0^        self.value1 = value1^        self.value2 = value2^        self.value3 = value3^        self.value4 = value4^        self.value5 = value5^        self.value6 = value6^        self.value7 = value7^        self.page = page^    }^^    @Instantiated public let value0: Value0^    @Instantiated public let value1: Value1^    @Instantiated public let value2: Value2^    @Instantiated public let value3: Value3^    @Instantiated public let value4: Value4^    @Instantiated public let value5: Value5^    @Instantiated public let value6: Value6^    @Instantiated public let value7: Value7^    @Instantiated public let page: Page^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(value0: Value0, value1: Value1, value2: Value2, value3: Value3, value4: Value4, value5: Value5, value6: Value6, value7: Value7, page: Page) {^        self.value0 = value0^        self.value1 = value1^        self.value2 = value2^        self.value3 = value3^        self.value4 = value4^        self.value5 = value5^        self.value6 = value6^        self.value7 = value7^        self.page = page^    }^^    @Instantiated public let value0: Value0^    @Instantiated public let value1: Value1^    @Instantiated public let value2: Value2^    @Instantiated public let value3: Value3^    @Instantiated public let value4: Value4^    @Instantiated public let value5: Value5^    @Instantiated public let value6: Value6^    @Instantiated public let value7: Value7^    @Instantiated public let page: Page^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(value0: Value0, value1: Value1, value2: Value2, value3: Value3, page: Page) {^        self.value0 = value0^        self.value1 = value1^        self.value2 = value2^        self.value3 = value3^        self.page = page^    }^^    @Instantiated public let value0: Value0^    @Instantiated public let value1: Value1^    @Instantiated public let value2: Value2^    @Instantiated public let value3: Value3^    @Instantiated public let page: Page^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(value0: Value0, value1: Value1, value2: Value2, value3: Value3, page: Page) {^        self.value0 = value0^        self.value1 = value1^        self.value2 = value2^        self.value3 = value3^        self.page = page^    }^^    @Instantiated public let value0: Value0^    @Instantiated public let value1: Value1^    @Instantiated public let value2: Value2^    @Instantiated public let value3: Value3^    @Instantiated public let page: Page^}
	R~@Instantiable(generateMock: true)^public struct Screen: Instantiable {^    public init(page: Page, session: LazilyInstantiated<Session>, clock: Clock) {^        self.page = page^        self.session = session^        self.clock = clock^    }^^    @Instantiated public let page: Page^    @Instantiated public let session: LazilyInstantiated<Session>^    @Instantiated public let clock: Clock^}
	R~@Instantiable^public struct Page: Instantiable {^    public init(clock: Clock, session: Session?) {^        self.clock = clock^        self.session = session^    }^^    @Instantiated public let clock: Clock^    @Received(onlyIfAvailable: true) public let session: Session?^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(theme: Theme, pageBuilder: SendableInstantiator<Page>) {^        self.theme = theme^        self.pageBuilder = pageBuilder^    }^^    @Instantiated public let theme: Theme^    @Instantiated public let pageBuilder: SendableInstantiator<Page>^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(theme: Theme, pageBuilder: SendableInstantiator<Page>) {^        self.theme = theme^        self.pageBuilder = pageBuilder^    }^^    @Instantiated public let theme: Theme^    @Instantiated public let pageBuilder: SendableInstantiator<Page>^}
	R~@Instantiable(generateMock: true)^public struct BetaScreen: Instantiable {^    public init(storeBuilder: SendableInstantiator<SessionStore>) {^        self.storeBuilder = storeBuilder^    }^^    @Instantiated public let storeBuilder: SendableInstantiator<SessionStore>^}
	R~@Instantiable^public struct Panel: Instantiable {^    public init(storeBuilder: SendableInstantiator<SessionStore>) {^        self.storeBuilder = storeBuilder^    }^^    @Instantiated public let storeBuilder: SendableInstantiator<SessionStore>^}
	R~@Instantiable(generateMock: true)^public struct GammaScreen: Instantiable {^    public init(storeBuilder: SendableInstantiator<SessionStore>) {^        self.storeBuilder = storeBuilder^    }^^    @Instantiated public let storeBuilder: SendableInstantiator<SessionStore>^}
	R~@Instantiable(generateMock: true)^public struct AlphaScreen: Instantiable {^    public init(storeBuilder: SendableInstantiator<SessionStore>) {^        self.storeBuilder = storeBuilder^    }^^    @Instantiated public let storeBuilder: SendableInstantiator<SessionStore>^}
	R~@Instantiable(generateMock: true)^public struct Screen1: Instantiable {^    public init(page: Page, box: Box) {^        self.page = page^        self.box = box^    }^^    @Instantiated public let page: Page^    @Instantiated public let box: Box^}
	R~@Instantiable^public struct Box: Instantiable {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable^public struct Holder: Instantiable {^    public init(leaf: Leaf, page: Page) {^        self.leaf = leaf^        self.page = page^    }^^    @Instantiated public let leaf: Leaf^    @Instantiated public let page: Page^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(holderBuilder: SendableInstantiator<Holder>, plain: Plain) {^        self.holderBuilder = holderBuilder^        self.plain = plain^    }^^    @Instantiated public let holderBuilder: SendableInstantiator<Holder>^    @Instantiated public let plain: Plain^}
	R~@Instantiable(generateMock: true)^public struct Screen: Instantiable {^    public init(panel: Panel, gauge: Gauge) {^        self.panel = panel^        self.gauge = gauge^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let gauge: Gauge^}
	R~@Instantiable^public struct Holder: Instantiable, Sendable {^    public init(panel: Panel, gauge: Gauge) {^        self.panel = panel^        self.gauge = gauge^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let gauge: Gauge^}
	R~@Instantiable^public struct Plain: Instantiable {^    public init(panel: Panel, gauge: Gauge) {^        self.panel = panel^        self.gauge = gauge^    }^^    @Instantiated public let panel: Panel^    @Instantiated public let gauge: Gauge^}
	R~@Instantiable^public struct Panel: Instantiable, Sendable {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable^public struct Gauge: Instantiable, Sendable {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable(generateMock: true)^public struct Screen0: Instantiable {^    public init(holder: Holder, leaf: Leaf, sendableHolderBuilder: SendableInstantiator<SendableHolder>) {^        self.holder = holder^        self.leaf = leaf^        self.sendableHolderBuilder = sendableHolderBuilder^    }^^    @Instantiated public let holder: Holder^    @Instantiated public let leaf: Leaf^    @Instantiated public let sendableHolderBuilder: SendableInstantiator<SendableHolder>^}
	R~@Instantiable^public struct SendableHolder: Instantiable, Sendable {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^}
	C~~Analytics~Instantiable, Sendable~public~
	C~generateMock: .public~Screen~Instantiable, Sendable~~159,158
	C~generateMock: .public~Root~Instantiable, Sendable~public~360,420
	C~~Middle~Instantiable, Sendable~public~372,53
	C~~Other~Instantiable, Sendable~public~372,53
	R~@Instantiable(fulfillingAdditionalTypes: [Api.self])^public struct Live: Api, Instantiable {^    public init(apiBuilder: Gadget) {^        self.apiBuilder = apiBuilder^    }^^    @Instantiated public let apiBuilder: Gadget^}
	R~@Instantiable^public struct Gadget: Instantiable {^    public init() {}^}
	R~public final class Hole: Instantiable, Sendable {^    public init() {}^}
	C~generateMock: .public~Panel~Instantiable, @unchecked Sendable~~610
	C~generateMock: true~Root~Instantiable~public~94,611
	C~~Screen~Instantiable, @unchecked Sendable~public~60
	C~generateMock: true~Root~Instantiable~public~89,78
	C~~T0~Instantiable~public~93,91,147
	C~~T1~Instantiable~public~91,147,432
	C~~T2~Instantiable~public~147,432,89
	C~~T3~Instantiable~public~432,89,93
	C~~T4~Instantiable~public~89,93,91
	S~@Instantiable(generateMock: true)^public final class Parent: Instantiable, Marked {^    public init(childBuilder: Instantiator<Child>) {^        self.childBuilder = childBuilder^    }^^    @Instantiated public let childBuilder: Instantiator<Child>^    public var marker = ""^}
	R~public struct Unused {}
	S~@Instantiable^public final class Parent: Instantiable, Marked {^    public init(child: LazilyInstantiated<Child>) {^        self.child = child^    }^^    @Instantiated public let child: LazilyInstantiated<Child>^    public var marker = ""^}
	C~generateMock: true~Root00~Instantiable~public~612
	C~~Member00~Instantiable~public~613
	C~generateMock: true~Root01~Instantiable~public~613
	C~~Member01~Instantiable~public~614
	C~generateMock: true~Root02~Instantiable~public~614
	C~~Member02~Instantiable~public~615
	C~generateMock: true~Root03~Instantiable~public~615
	C~~Member03~Instantiable~public~616
	C~generateMock: true~Root04~Instantiable~public~616
	C~~Member04~Instantiable~public~617
	C~generateMock: true~Root05~Instantiable~public~617
	C~~Member05~Instantiable~public~618
	C~generateMock: true~Root06~Instantiable~public~618
	C~~Member06~Instantiable~public~619
	C~generateMock: true~Root07~Instantiable~public~619
	C~~Member07~Instantiable~public~620
	C~generateMock: true~Root08~Instantiable~public~620
	C~~Member08~Instantiable~public~621
	C~generateMock: true~Root09~Instantiable~public~621
	C~~Member09~Instantiable~public~622
	C~generateMock: true~Root10~Instantiable~public~622
	C~~Member10~Instantiable~public~623
	C~generateMock: true~Root11~Instantiable~public~623
	C~~Member11~Instantiable~public~624
	C~generateMock: true~Root12~Instantiable~public~624
	C~~Member12~Instantiable~public~625
	C~generateMock: true~Root13~Instantiable~public~625
	C~~Member13~Instantiable~public~626
	C~generateMock: true~Root14~Instantiable~public~626
	C~~Member14~Instantiable~public~627
	C~generateMock: true~Root15~Instantiable~public~627
	C~~Member15~Instantiable~public~628
	C~generateMock: true~Root16~Instantiable~public~628
	C~~Member16~Instantiable~public~629
	C~generateMock: true~Root17~Instantiable~public~629
	C~~Member17~Instantiable~public~630
	C~generateMock: true~Root18~Instantiable~public~630
	C~~Member18~Instantiable~public~631
	C~generateMock: true~Root19~Instantiable~public~631
	C~~Member19~Instantiable~public~632
	C~generateMock: true~Root20~Instantiable~public~632
	C~~Member20~Instantiable~public~612
	C~~Badge~Instantiable, Sendable~public~
	C~~Desk~Instantiable, @unchecked Sendable~public~633,125,634
	C~~Feed~Instantiable, @unchecked Sendable~public~401,635,636
	C~~Hub~Instantiable, @unchecked Sendable~public~637,638,479,639
	C~~Inbox~Instantiable, Sendable~public~640,636
	C~~Outbox~Instantiable, @unchecked Sendable~public~636,641
	C~generateMock: true~Profile~Instantiable, @unchecked Sendable~public~642,34,635
	C~~Reader~Instantiable, Sendable~public~643
	C~~Shelf~Instantiable, @unchecked Sendable~public~644
	C~~Store~Instantiable, @unchecked Sendable~public~636,17,644
	C~~Detail~Instantiable~public~645,122
	C~~Helper~Instantiable~public~597
	C~~List~Instantiable~public~104
	C~generateMock: true~Screen~Instantiable~public~111,19,646
	R~public final class Token: Sendable {^    public init() {}^}
	C~~Holder~Instantiable~public~647,648
	C~~Relay~Instantiable~public~649
	C~generateMock: true~Screen~Instantiable~public~50,348,648
	C~~Avatar~Instantiable, Sendable~public~
	C~~Feed~Instantiable, Sendable~public~34
	C~generateMock: true~Hub~Instantiable, Sendable~public~487,638,479
	C~~Inbox~Instantiable, @unchecked Sendable~public~636,401
	C~~Profile~Instantiable, @unchecked Sendable~public~650,636
	C~~Store~Instantiable, Sendable~public~651,17,125
	C~~Card~Instantiable~public~652,464,653
	C~~Host~Instantiable~public~60
	C~~Hub~Instantiable~public~473,654
	C~~Page~Instantiable~public~635,655
	C~generateMock: true~Panel~Instantiable~public~656,657
	C~isRoot: true~Root~Instantiable~public~658,63,464,659
	C~~Shelf~Instantiable~public~464
	C~~Detail~Instantiable~public~16
	C~~Helper~Instantiable~public~598
	C~generateMock: true~Screen~Instantiable~public~104,111,167,646
	C~~Feed~Instantiable~public~125
	C~generateMock: true~Hub~Instantiable~public~487,479
	C~~Profile~Instantiable~public~125,660
	C~~Reader~Instantiable~public~471
	C~generateMock: true~Screen~Instantiable~public~648,50,348
	C~~Badge~Instantiable~public~661
	C~~First~Instantiable~public~662
	C~~Holder~Instantiable~public~633
	C~generateMock: true~Panel~Instantiable~public~174,173
	C~~Second~Instantiable~public~348
	C~~Detail~Instantiable~public~645,167
	C~generateMock: true~Screen~Instantiable~public~111,122
	C~generateMock: true~Host~Instantiable~public~104
	C~~List~Instantiable~public~410
	C~~Screen~Instantiable~public~111,19,646
	C~generateMock: true~Page~Instantiable~public~109,663
	C~generateMock: true~Panel~Instantiable~public~464,664,665
	R~public final class Value: Instantiable {}
	C~~Badge~Instantiable~public~
	C~~Holder~Instantiable~public~666,125
	C~~Reader~Instantiable~public~149
	C~generateMock: true~Screen~Instantiable~public~16,667
	C~~Gauge~Instantiable~public~
	C~~Reader~Instantiable~public~143,668
	C~generateMock: true~Screen~Instantiable~public~666,125
	C~~Leaf~Instantiable~public~149,17
	C~generateMock: true~Screen~Instantiable~public~125,92,124
	C~~Source~Instantiable~public~123,92
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~669,480
	S~@Instantiable^public final class Child: Instantiable, @unchecked Sendable {^    public init() {}^    public var marker = ""^}
	C~generateMock: true~Host~Instantiable~public~370,670
	C~~Node~Instantiable~public~364,671
	C~~Loop~Instantiable~public~370
	C~~Peer~Instantiable~public~672
	R~public protocol ServiceProtocol {}
	C~fulfillingAdditionalTypes: [ServiceProtocol.self]~ConcreteService~ServiceProtocol, Instantiable~public~
	R~@Instantiable(fulfillingAdditionalTypes: [ServiceProtocol.self], mockOnly: true)^extension ConcreteService {^    public static func mock(name: String = "mock") -> ServiceProtocol {^        ConcreteService()^    }^}
	C~generateMock: .public~Screen~Instantiable~public~673,674
	R~@Instantiable(generateMock: .public)^public struct Panel: Instantiable {^    public init(service: any Service) {^        self.service = service^    }^^    @Instantiated public let service: any Service^}
	R~@Instantiable^public struct Row: Instantiable {^    public init(service: any Service) {^        self.service = service^    }^^    @Instantiated public let service: any Service^}
	R~@Instantiable^public struct Row: Instantiable {^    let size: Int^    public init(service: any Service, size: Int = 2) {^        self.size = size^        self.service = service^    }^^    @Instantiated public let service: any Service^}
	R~@Instantiable(generateMock: .public)^public struct Holder: Instantiable {^    public init(childBuilder: SendableInstantiator<Child>) {^        self.childBuilder = childBuilder^    }^^    @Instantiated public let childBuilder: SendableInstantiator<Child>^}
	R~@Instantiable^public struct Child: Instantiable, Sendable {^    public init(grand: Grand) {^        self.grand = grand^    }^^    @Instantiated public let grand: Grand^}
	R~@Instantiable^public struct Grand: Instantiable, Sendable {^    public init() {}^}
	C~generateMock: true~Root~Instantiable~public~406,53
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~173,463,675
	C~~First~Instantiable~public~676,463,104
	C~~Second~Instantiable~public~173,406
	C~~Third~Instantiable~public~173,406
	C~generateMock: true~Root20~Instantiable~public~53
	C~generateMock: true~RootForwarding~Instantiable~public~54,53
	C~~T2x1~Instantiable~public~66,65
	C~generateMock: true~T3x1~Instantiable~public~68,67
	C~~T8x1~Instantiable~public~65,66
	C~generateMock: true~T4x1~Instantiable~public~70,677,69
	C~~T2x2~Instantiable~public~305,304
	C~generateMock: true~T3x2~Instantiable~public~307,306
	C~~T8x2~Instantiable~public~304,305
	C~generateMock: true~T4x2~Instantiable~public~309,678,308
	C~~T2x3~Instantiable~public~311,310
	C~generateMock: true~T3x3~Instantiable~public~679,680
	C~~T8x3~Instantiable~public~310,311
	C~generateMock: true~T4x3~Instantiable~public~313,681,312
	C~~T2x4~Instantiable~public~315,314
	C~generateMock: true~T3x4~Instantiable~public~317,316
	C~~T8x4~Instantiable~public~314,315
	C~generateMock: true~T4x4~Instantiable~public~319,682,318
	C~~T2x5~Instantiable~public~683,684
	C~generateMock: true~T3x5~Instantiable~public~685,686
	C~~T8x5~Instantiable~public~684,683
	C~generateMock: true~T4x5~Instantiable~public~687,688,689
	C~~T2x6~Instantiable~public~690,691
	C~generateMock: true~T3x6~Instantiable~public~692,693
	C~~T8x6~Instantiable~public~691,690
	C~generateMock: true~T4x6~Instantiable~public~694,695,696
	C~~T2x7~Instantiable~public~697,698
	C~generateMock: true~T3x7~Instantiable~public~699,700
	C~~T8x7~Instantiable~public~698,697
	C~generateMock: true~T4x7~Instantiable~public~701,702,703
	C~~T2x8~Instantiable~public~704,705
	C~generateMock: true~T3x8~Instantiable~public~706,707
	C~~T8x8~Instantiable~public~705,704
	C~generateMock: true~T4x8~Instantiable~public~708,709,710
	C~generateMock: true~T8~Instantiable~public~432,147
	C~~T3~Instantiable~public~91,99
	C~~T4~Instantiable~public~101,433,102
	C~isRoot: true~Root~Instantiable~public~372,52,147
	C~~T3~Instantiable~public~162,711,712,89,432
	C~~T0~Instantiable~public~372,52,147
	C~~T4~Instantiable~public~713
	C~~T5~Instantiable~public~147
	C~~Logger~Instantiable~public~714
	C~isRoot: true~Root~Instantiable~public~173,174
	C~~First~Instantiable~public~715,30
	C~~Second~Instantiable~public~30
	C~~Child~Instantiable~public~71
	C~isRoot: true~Root~Instantiable~public~716
	C~~Entry0~Instantiable~public~445,717,718,46
	C~~Early~Instantiable~public~719
	C~~Ring0~Instantiable~public~720,92,45
	C~~Leaf~Instantiable~public~719
	C~~Ring1~Instantiable~public~46
	C~~Alpha~Instantiable~public~
	C~~Zeta~Instantiable~public~
	C~isRoot: true~Root~Instantiable~public~50,721
	C~~Screen0~Instantiable~public~722,723
	C~~Screen1~Instantiable~public~724
	C~~Pane2~Instantiable~public~722
	C~~Screen2~Instantiable~public~725,722,726
	C~~Screen3~Instantiable~public~727,49,728
	C~~Screen4~Instantiable~public~49,727,721
	C~~Model~Instantiable~public~
	C~~Ring0~Instantiable~public~729,92,45
	C~isRoot: true~Root~Instantiable~public~174,730
	C~~Second~Instantiable~public~551,731
	C~~Third~Instantiable~public~732
	C~~MidA~Instantiable~public~109
	C~~MidB~Instantiable~public~109
	C~~Leaf~Instantiable~public~194
	C~isRoot: true~Root~Instantiable~public~733
	C~~Editor~Instantiable, Sendable~public~734
	C~~Preview~Instantiable, Sendable~public~735,736
	C~~Status~Instantiable, Sendable~public~737
	C~~Preview~Instantiable, Sendable~public~733,736
	C~generateMock: true~Root~Instantiable~public~738,92
	C~~Ring~Instantiable~public~92,739
	C~~Ball~Instantiable~public~738
	C~~A~Instantiable~public~669
	C~~Room~Instantiable~public~320,740
	C~~Room~Instantiable~public~740
	C~generateMock: true~Root~Instantiable~public~320,92
	C~~Home~Instantiable~public~741,92
	C~~Hall~Instantiable~public~553
	C~generateMock: true~Root~Instantiable~public~320,553
	C~generateMock: true~Hub~Instantiable~public~575,89
	C~~T2~Instantiable~public~147,432,742
	C~~T3~Instantiable~public~432,742,743
	C~~T4~Instantiable~public~451,744,90
	C~~T5~Instantiable~public~743,89,93
	C~~T6~Instantiable~public~89,93,91
	R~public protocol Api0 {}
	R~public protocol Api1 {}
	R~public protocol Api2 {}
	R~public protocol Api3 {}
	R~public protocol Api4 {}
	R~public protocol Api5 {}
	R~public protocol Api6 {}
	R~public protocol Api7 {}
	R~@Instantiable(generateMock: .public)^public struct Panel: Instantiable {^    public init(api0: any Api0, api1: any Api1, api2: any Api2, api3: any Api3, api4: any Api4, api5: any Api5, api6: any Api6, api7: any Api7) {^        self.api0 = api0^        self.api1 = api1^        self.api2 = api2^        self.api3 = api3^        self.api4 = api4^        self.api5 = api5^        self.api6 = api6^        self.api7 = api7^    }^^    @Instantiated public let api0: any Api0^    @Instantiated public let api1: any Api1^    @Instantiated public let api2: any Api2^    @Instantiated public let api3: any Api3^    @Instantiated public let api4: any Api4^    @Instantiated public let api5: any Api5^    @Instantiated public let api6: any Api6^    @Instantiated public let api7: any Api7^}
	R~public protocol Api8 {}
	R~public protocol Api9 {}
	R~public protocol Api10 {}
	R~public protocol Api11 {}
	R~public protocol Api12 {}
	R~public protocol Api13 {}
	R~public protocol Api14 {}
	R~public protocol Api15 {}
	R~@Instantiable(generateMock: .public)^public struct Panel: Instantiable {^    public init(api0: any Api0, api1: any Api1, api2: any Api2, api3: any Api3, api4: any Api4, api5: any Api5, api6: any Api6, api7: any Api7, api8: any Api8, api9: any Api9, api10: any Api10, api11: any Api11, api12: any Api12, api13: any Api13, api14: any Api14, api15: any Api15) {^        self.api0 = api0^        self.api1 = api1^        self.api2 = api2^        self.api3 = api3^        self.api4 = api4^        self.api5 = api5^        self.api6 = api6^        self.api7 = api7^        self.api8 = api8^        self.api9 = api9^        self.api10 = api10^        self.api11 = api11^        self.api12 = api12^        self.api13 = api13^        self.api14 = api14^        self.api15 = api15^    }^^    @Instantiated public let api0: any Api0^    @Instantiated public let api1: any Api1^    @Instantiated public let api2: any Api2^    @Instantiated public let api3: any Api3^    @Instantiated public let api4: any Api4^    @Instantiated public let api5: any Api5^    @Instantiated public let api6: any Api6^    @Instantiated public let api7: any Api7^    @Instantiated public let api8: any Api8^    @Instantiated public let api9: any Api9^    @Instantiated public let api10: any Api10^    @Instantiated public let api11: any Api11^    @Instantiated public let api12: any Api12^    @Instantiated public let api13: any Api13^    @Instantiated public let api14: any Api14^    @Instantiated public let api15: any Api15^}
	C~~Cache~Instantiable~public~
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~453,403
	C~~T0~Instantiable~public~406,745,746
	C~~X~Instantiable~public~104
	C~~A1~Instantiable~public~747,748,749
	C~~B1~Instantiable~public~750,748,749
	C~~A2~Instantiable~public~751,752,753
	C~~B2~Instantiable~public~754,752,753
	C~~A3~Instantiable~public~755,756,757
	C~~B3~Instantiable~public~758,756,757
	C~~A4~Instantiable~public~759,73
	C~~B4~Instantiable~public~760,73
	C~~A3~Instantiable~public~755,73
	C~~B3~Instantiable~public~758,73
	C~~A4~Instantiable~public~759,761,762
	C~~B4~Instantiable~public~760,761,762
	C~~A5~Instantiable~public~763,73
	C~~B5~Instantiable~public~764,73
	M~Feat~SafeDI~
	R~public enum OverrideStamp {^    nonisolated(unsafe) private static var lastStamp = 0^^    public static func next() -> Int {^        lastStamp += 1^        return lastStamp^    }^}
	R~public final class Session: Instantiable {^    public init() {}^}
	R~public protocol Service: AnyObject {}
	S~@Instantiable(generateMock: .public)^public final class Screen: Instantiable {^    init(session: Session, serviceBuilder: ErasedInstantiator<(), any Service>) {^        self.session = session^        self.serviceBuilder = serviceBuilder^        service = serviceBuilder.instantiate()^    }^^    @Received public let session: Session^    @Instantiated(fulfilledByType: "DefaultService") public let serviceBuilder: ErasedInstantiator<(), any Service>^    public let service: any Service^}
	M~App~Feat SafeDI~
	R~@Instantiable(conformsElsewhere: true)^extension Session {^    public static func instantiate() -> Session {^        Session()^    }^}
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Instantiable, Service~public~
	R~public final class PassedService: Service {^    public init() {}^}
	R~public enum TokenStamp {^    nonisolated(unsafe) private static var lastStamp = 0^^    public static func next() -> Int {^        lastStamp += 1^        return lastStamp^    }^}
	C~generateMock: .public~F~Instantiable~~38
	C~fulfillingAdditionalTypes: [Api.self]~Live~Instantiable, Api~public~16
	C~generateMock: true~Root0~Instantiable~public~167,3
	S~@Instantiable(generateMock: true)^public final class Root1: Instantiable {^    public init(token: LazilyInstantiated<Token>, f: F) {^        self.token = token^        self.f = f^        tokenInstance = token.instance^    }^^    @Instantiated public let token: LazilyInstantiated<Token>^    @Instantiated public let f: F^    let tokenInstance: Token^}
	C~generateMock: true~Root~Instantiable~public~578
	C~generateMock: true~Other~Instantiable~public~578
	S~@Instantiable^public final class Link15: Instantiable {^    public init() {^    }^^    ^}
	S~@Instantiable^public final class Link7: Instantiable {^    public init() {^    }^^    ^}
	S~@Instantiable^public final class Link3: Instantiable {^    public init() {^    }^^    ^}
	C~generateMock: true~Root~Instantiable~public~765,766,767,768,769,770,771,772,721
	C~~Screen0~Instantiable~public~773,722
	C~~Service0~Instantiable~public~
	C~~Screen1~Instantiable~public~774,724
	C~~Service1~Instantiable~public~
	C~~Screen2~Instantiable~public~775,725
	C~~Service2~Instantiable~public~
	C~~Screen3~Instantiable~public~776,728
	C~~Service3~Instantiable~public~
	C~~Screen4~Instantiable~public~777,778
	C~~Service4~Instantiable~public~
	C~~Screen5~Instantiable~public~779,780
	C~~Service5~Instantiable~public~
	C~~Screen6~Instantiable~public~781,782
	C~~Service6~Instantiable~public~
	C~~Screen7~Instantiable~public~783,721
	C~~Service7~Instantiable~public~
	C~generateMock: true~Root~Instantiable~public~765,766,767,768,769,770,771,772,784,785,786,787,788,789,790,791,721
	C~~Screen7~Instantiable~public~783,792
	C~~Screen8~Instantiable~public~793,794
	C~~Service8~Instantiable~public~
	C~~Screen9~Instantiable~public~795,796
	C~~Service9~Instantiable~public~
	C~~Screen10~Instantiable~public~797,798
	C~~Service10~Instantiable~public~
	C~~Screen11~Instantiable~public~799,800
	C~~Service11~Instantiable~public~
	C~~Screen12~Instantiable~public~801,802
	C~~Service12~Instantiable~public~
	C~~Screen13~Instantiable~public~803,804
	C~~Service13~Instantiable~public~
	C~~Screen14~Instantiable~public~805,806
	C~~Service14~Instantiable~public~
	C~~Screen15~Instantiable~public~807,721
	C~~Service15~Instantiable~public~
	R~@Instantiable^public struct Shared: Instantiable {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^}
	S~@Instantiable^public final class Leaf: Instantiable, Marked {^    public init() {}^^    public var marker = "built"^}
	R~@Instantiable^public actor MockedStore: Instantiable {^    public init(leafBuilder: Instantiator<Leaf>) {^        self.leafBuilder = leafBuilder^        marker = "built"^    }^^    public static func mock(leafBuilder: Instantiator<Leaf>) -> MockedStore {^        MockedStore(marker: leafBuilder.instantiate().marker)^    }^^    private init(marker: String) {^        leafBuilder = Instantiator { Leaf() }^        self.marker = marker^    }^^    @Instantiated public let leafBuilder: Instantiator<Leaf>^    public nonisolated let marker: String^}
	C~generateMock: true~Root~Instantiable~public~34,808
	R~public final class AnyService: Service {^    public init(_ service: some Service) {^        self.service = service^    }^^    public let service: any Service^}
	S~@Instantiable(fulfillingAdditionalTypes: [Service.self])^public final class DefaultService: Service, Instantiable, Marked {^    public init() {}^^    public var marker = "built"^}
	R~@Instantiable(generateMock: true)^public actor Store: Instantiable {^    public init(workerBuilder: Instantiator<Worker>, lazyLeaf: LazilyInstantiated<Leaf>, serviceBuilder: ErasedInstantiator<(), AnyService>) {^        self.workerBuilder = workerBuilder^        self.lazyLeaf = lazyLeaf^        self.serviceBuilder = serviceBuilder^    }^^    @Instantiated public let workerBuilder: Instantiator<Worker>^    @Instantiated public let lazyLeaf: LazilyInstantiated<Leaf>^    @Instantiated(fulfilledByType: "DefaultService", erasedToConcreteExistential: true) public let serviceBuilder: ErasedInstantiator<(), AnyService>^}
	S~@Instantiable^public final class Worker: Instantiable, Marked {^    public init(leaf: Leaf) {^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^    public var marker = "built"^}
	R~@Instantiable^public actor Counter: Instantiable {^    public init() {^        marker = "built"^    }^^    public init(marker: String) {^        self.marker = marker^    }^^    public nonisolated let marker: String^}
	C~generateMock: true~Root~Instantiable~public~34,809,401
	R~@Instantiable(generateMock: true)^public actor Store: Instantiable {^    public init(worker: Worker, leaf: Leaf, counter: Counter) {^        self.worker = worker^        self.leaf = leaf^        self.counter = counter^    }^^    @Instantiated let worker: Worker^    @Instantiated let leaf: Leaf^    @Received let counter: Counter^}
	C~generateMock: true~Root~Instantiable~public~74,72
	C~~A~Instantiable~public~115
	C~~B~Instantiable~public~116
	C~~Badge~Instantiable, Sendable~public~810
	C~~Card~Instantiable, Sendable~public~811,812
	C~generateMock: true~Hub~Instantiable, Sendable~public~813,814,815
	C~~Panel~Instantiable, Sendable~public~161,816
	R~public final class AnyPanel: Sendable {^    public init(_ value: Panel) {^        self.value = value^    }^    public let value: Panel^}
	C~generateMock: true~App~Instantiable, Sendable~public~817,161
	C~generateMock: true~Hub~Instantiable, Sendable~public~813,818
	C~fulfillingAdditionalTypes: [P.self], generateMock: true~X~Instantiable, P, @unchecked Sendable~public~
	C~generateMock: true~Y~Instantiable, @unchecked Sendable~public~
	R~public protocol P {}
	R~public protocol Q {}
	C~generateMock: true~T1~Instantiable, @unchecked Sendable~public~819,820
	C~generateMock: true~T2~Instantiable, @unchecked Sendable~public~821,822
	C~generateMock: true~T3~Instantiable, @unchecked Sendable~public~823,821
	C~generateMock: true~T5~Instantiable, @unchecked Sendable~public~824
	R~public final class HiddenOther: Sendable {^    public init() {}^}
	C~~HiddenLeaf~Instantiable, Sendable~public~
	C~~HiddenChild~Instantiable, Sendable~public~825
	C~~HiddenPromoted~Instantiable, Sendable~public~826,827
	C~generateMock: true~HiddenScreen~Instantiable, Sendable~public~828,829
	C~generateMock: true~OtherScreen~Instantiable, Sendable~public~830
	S~@Instantiable^public final class Leaf: Instantiable, Sendable {^    let tagText: String^    public init(link0: Link0, tag: @autoclosure @escaping @Sendable () -> String = "tag") {^        self.link0 = link0^        self.tag = tag^        self.tagText = tag()^    }^^    @Instantiated public let link0: Link0^    let tag: @Sendable () -> String^}
	S~@Instantiable^public final class Link0: Instantiable, Sendable {^    public init(link1: Link1, count: Int = 1) {^        self.link1 = link1^        self.count = count^    }^^    @Instantiated public let link1: Link1^    let count: Int^}
	S~@Instantiable^public final class Link1: Instantiable, Sendable {^    public init(link2: Link2, count: Int = 1) {^        self.link2 = link2^        self.count = count^    }^^    @Instantiated public let link2: Link2^    let count: Int^}
	S~@Instantiable^public final class Link2: Instantiable, Sendable {^    public init(link3: Link3, count: Int = 1) {^        self.link3 = link3^        self.count = count^    }^^    @Instantiated public let link3: Link3^    let count: Int^}
	S~@Instantiable^public final class Link3: Instantiable, Sendable {^    public init(link4: Link4, count: Int = 1) {^        self.link4 = link4^        self.count = count^    }^^    @Instantiated public let link4: Link4^    let count: Int^}
	S~@Instantiable^public final class Link4: Instantiable, Sendable {^    public init(link5: Link5, count: Int = 1) {^        self.link5 = link5^        self.count = count^    }^^    @Instantiated public let link5: Link5^    let count: Int^}
	S~@Instantiable^public final class Link5: Instantiable, Sendable {^    public init(link6: Link6, count: Int = 1) {^        self.link6 = link6^        self.count = count^    }^^    @Instantiated public let link6: Link6^    let count: Int^}
	S~@Instantiable^public final class Link6: Instantiable, Sendable {^    public init(link7: Link7, count: Int = 1) {^        self.link7 = link7^        self.count = count^    }^^    @Instantiated public let link7: Link7^    let count: Int^}
	S~@Instantiable^public final class Link7: Instantiable, Sendable {^    public init(link8: Link8, count: Int = 1) {^        self.link8 = link8^        self.count = count^    }^^    @Instantiated public let link8: Link8^    let count: Int^}
	S~@Instantiable^public final class Link8: Instantiable, Sendable {^    public init(link9: Link9, count: Int = 1) {^        self.link9 = link9^        self.count = count^    }^^    @Instantiated public let link9: Link9^    let count: Int^}
	S~@Instantiable^public final class Link9: Instantiable, Sendable {^    public init(link10: Link10, count: Int = 1) {^        self.link10 = link10^        self.count = count^    }^^    @Instantiated public let link10: Link10^    let count: Int^}
	S~@Instantiable^public final class Link10: Instantiable, Sendable {^    public init(link11: Link11, count: Int = 1) {^        self.link11 = link11^        self.count = count^    }^^    @Instantiated public let link11: Link11^    let count: Int^}
	S~@Instantiable^public final class Link11: Instantiable, Sendable {^    public init(link12: Link12, count: Int = 1) {^        self.link12 = link12^        self.count = count^    }^^    @Instantiated public let link12: Link12^    let count: Int^}
	S~@Instantiable^public final class Link12: Instantiable, Sendable {^    public init(link13: Link13, count: Int = 1) {^        self.link13 = link13^        self.count = count^    }^^    @Instantiated public let link13: Link13^    let count: Int^}
	S~@Instantiable^public final class Link13: Instantiable, Sendable {^    public init(link14: Link14, count: Int = 1) {^        self.link14 = link14^        self.count = count^    }^^    @Instantiated public let link14: Link14^    let count: Int^}
	S~@Instantiable^public final class Link14: Instantiable, Sendable {^    public init(link15: Link15, count: Int = 1) {^        self.link15 = link15^        self.count = count^    }^^    @Instantiated public let link15: Link15^    let count: Int^}
	S~@Instantiable^public final class Link15: Instantiable, Sendable {^    public init(count: Int = 1) {^        self.count = count^    }^^    let count: Int^}
	C~generateMock: true~Screen~Instantiable~public~831,51
	C~~Home~Instantiable~public~832
	S~@Instantiable^public final class Concrete: Instantiable, Service, Marked {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Received public let shared: Shared^    public var marker = "built"^}
	S~@Instantiable^public final class Holder: Instantiable, Service, Marked {^    public init(leaf: Leaf, innerService: AnyService) {^        self.leaf = leaf^        self.innerService = innerService^    }^^    @Instantiated public let leaf: Leaf^    @Instantiated(fulfilledByType: "Concrete", erasedToConcreteExistential: true) public let innerService: AnyService^    public var marker = "built"^}
	S~@Instantiable^public final class Leaf: Instantiable, Marked {^    public init(shared: Shared) {^        self.shared = shared^    }^^    @Received public let shared: Shared^    public var marker = "built"^}
	R~public final class AnyService: Marked {^    public init(_ base: any Service) {^        self.base = base^    }^^    public let base: any Service^    public var marker = "erased"^}
	S~@Instantiable^public final class Named: Instantiable, Service, Marked {^    public init(name: String, shared: Shared) {^        self.name = name^        self.shared = shared^    }^^    @Forwarded public let name: String^    @Received public let shared: Shared^    public var marker = "built"^}
	C~generateMock: true~Root~Instantiable~public~376,833,834,835,836,837
	S~@Instantiable^public final class Shared: Instantiable, Marked {^    public init() {}^^    public var marker = "built"^}
	R~@Instantiable(generateMock: true)^public struct FeedRoot: Instantiable {^    public init(feedChild: FeedChild) {^        self.feedChild = feedChild^    }^    @Instantiated public let feedChild: FeedChild^}
	R~@Instantiable^public struct FeedChild: Instantiable {^    public init() {}^}
	R~@Instantiable(generateMock: true)^public struct Parent: Instantiable {^    public init(service: ServiceProtocol, concreteService: MyService) {^        self.service = service^        self.concreteService = concreteService^    }^    @Instantiated public let service: ServiceProtocol^    @Instantiated public let concreteService: MyService^}
	R~@Instantiable(fulfillingAdditionalTypes: [ServiceProtocol.self])^public struct MyService: ServiceProtocol, Instantiable {^    public init(feedChild: FeedChild, logger: Logger) {^        self.feedChild = feedChild^        self.logger = logger^    }^    @Instantiated public let feedChild: FeedChild^    @Instantiated public let logger: Logger^}
	R~@Instantiable(fulfillingAdditionalTypes: [ServiceProtocol.self], mockOnly: true)^extension MyService {^    public static func mock(feedChild: FeedChild = FeedChild()) -> ServiceProtocol { MyService(feedChild: feedChild, logger: Logger()) }^}
	S~@Instantiable(generateMock: true)^public final class Ring0: Instantiable, Marked {^    public init(ring1Builder: Instantiator<Ring1>) {^        self.ring1Builder = ring1Builder^    }^^    @Instantiated public let ring1Builder: Instantiator<Ring1>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring1: Instantiable, Marked {^    public init(ring2Builder: Instantiator<Ring2>) {^        self.ring2Builder = ring2Builder^    }^^    @Instantiated public let ring2Builder: Instantiator<Ring2>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring2: Instantiable, Marked {^    public init(ring3Builder: Instantiator<Ring3>) {^        self.ring3Builder = ring3Builder^    }^^    @Instantiated public let ring3Builder: Instantiator<Ring3>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring3: Instantiable, Marked {^    public init(ring4Builder: Instantiator<Ring4>) {^        self.ring4Builder = ring4Builder^    }^^    @Instantiated public let ring4Builder: Instantiator<Ring4>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring4: Instantiable, Marked {^    public init(ring5Builder: Instantiator<Ring5>) {^        self.ring5Builder = ring5Builder^    }^^    @Instantiated public let ring5Builder: Instantiator<Ring5>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring5: Instantiable, Marked {^    public init(ring6Builder: Instantiator<Ring6>) {^        self.ring6Builder = ring6Builder^    }^^    @Instantiated public let ring6Builder: Instantiator<Ring6>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring6: Instantiable, Marked {^    public init(ring7Builder: Instantiator<Ring7>) {^        self.ring7Builder = ring7Builder^    }^^    @Instantiated public let ring7Builder: Instantiator<Ring7>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring7: Instantiable, Marked {^    public init(ring8Builder: Instantiator<Ring8>) {^        self.ring8Builder = ring8Builder^    }^^    @Instantiated public let ring8Builder: Instantiator<Ring8>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring8: Instantiable, Marked {^    public init(ring9Builder: Instantiator<Ring9>) {^        self.ring9Builder = ring9Builder^    }^^    @Instantiated public let ring9Builder: Instantiator<Ring9>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring9: Instantiable, Marked {^    public init(ring0Builder: Instantiator<Ring0>) {^        self.ring0Builder = ring0Builder^    }^^    @Instantiated public let ring0Builder: Instantiator<Ring0>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring10: Instantiable, Marked {^    public init(ring11Builder: Instantiator<Ring11>) {^        self.ring11Builder = ring11Builder^    }^^    @Instantiated public let ring11Builder: Instantiator<Ring11>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring11: Instantiable, Marked {^    public init(ring12Builder: Instantiator<Ring12>) {^        self.ring12Builder = ring12Builder^    }^^    @Instantiated public let ring12Builder: Instantiator<Ring12>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring12: Instantiable, Marked {^    public init(ring13Builder: Instantiator<Ring13>) {^        self.ring13Builder = ring13Builder^    }^^    @Instantiated public let ring13Builder: Instantiator<Ring13>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring13: Instantiable, Marked {^    public init(ring14Builder: Instantiator<Ring14>) {^        self.ring14Builder = ring14Builder^    }^^    @Instantiated public let ring14Builder: Instantiator<Ring14>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring14: Instantiable, Marked {^    public init(ring15Builder: Instantiator<Ring15>) {^        self.ring15Builder = ring15Builder^    }^^    @Instantiated public let ring15Builder: Instantiator<Ring15>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring15: Instantiable, Marked {^    public init(ring16Builder: Instantiator<Ring16>) {^        self.ring16Builder = ring16Builder^    }^^    @Instantiated public let ring16Builder: Instantiator<Ring16>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring16: Instantiable, Marked {^    public init(ring17Builder: Instantiator<Ring17>) {^        self.ring17Builder = ring17Builder^    }^^    @Instantiated public let ring17Builder: Instantiator<Ring17>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring17: Instantiable, Marked {^    public init(ring18Builder: Instantiator<Ring18>) {^        self.ring18Builder = ring18Builder^    }^^    @Instantiated public let ring18Builder: Instantiator<Ring18>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring18: Instantiable, Marked {^    public init(ring19Builder: Instantiator<Ring19>) {^        self.ring19Builder = ring19Builder^    }^^    @Instantiated public let ring19Builder: Instantiator<Ring19>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring19: Instantiable, Marked {^    public init(ring20Builder: Instantiator<Ring20>) {^        self.ring20Builder = ring20Builder^    }^^    @Instantiated public let ring20Builder: Instantiator<Ring20>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring20: Instantiable, Marked {^    public init(ring21Builder: Instantiator<Ring21>) {^        self.ring21Builder = ring21Builder^    }^^    @Instantiated public let ring21Builder: Instantiator<Ring21>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring21: Instantiable, Marked {^    public init(ring22Builder: Instantiator<Ring22>) {^        self.ring22Builder = ring22Builder^    }^^    @Instantiated public let ring22Builder: Instantiator<Ring22>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring22: Instantiable, Marked {^    public init(ring23Builder: Instantiator<Ring23>) {^        self.ring23Builder = ring23Builder^    }^^    @Instantiated public let ring23Builder: Instantiator<Ring23>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring23: Instantiable, Marked {^    public init(ring24Builder: Instantiator<Ring24>) {^        self.ring24Builder = ring24Builder^    }^^    @Instantiated public let ring24Builder: Instantiator<Ring24>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring24: Instantiable, Marked {^    public init(ring25Builder: Instantiator<Ring25>) {^        self.ring25Builder = ring25Builder^    }^^    @Instantiated public let ring25Builder: Instantiator<Ring25>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring25: Instantiable, Marked {^    public init(ring26Builder: Instantiator<Ring26>) {^        self.ring26Builder = ring26Builder^    }^^    @Instantiated public let ring26Builder: Instantiator<Ring26>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring26: Instantiable, Marked {^    public init(ring27Builder: Instantiator<Ring27>) {^        self.ring27Builder = ring27Builder^    }^^    @Instantiated public let ring27Builder: Instantiator<Ring27>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring27: Instantiable, Marked {^    public init(ring28Builder: Instantiator<Ring28>) {^        self.ring28Builder = ring28Builder^    }^^    @Instantiated public let ring28Builder: Instantiator<Ring28>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring28: Instantiable, Marked {^    public init(ring29Builder: Instantiator<Ring29>) {^        self.ring29Builder = ring29Builder^    }^^    @Instantiated public let ring29Builder: Instantiator<Ring29>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring29: Instantiable, Marked {^    public init(ring0Builder: Instantiator<Ring0>) {^        self.ring0Builder = ring0Builder^    }^^    @Instantiated public let ring0Builder: Instantiator<Ring0>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring9: Instantiable, Marked {^    public init(ring10Builder: Instantiator<Ring10>) {^        self.ring10Builder = ring10Builder^    }^^    @Instantiated public let ring10Builder: Instantiator<Ring10>^    public var marker = ""^}
	S~@Instantiable(generateMock: true)^public final class Ring19: Instantiable, Marked {^    public init(ring0Builder: Instantiator<Ring0>) {^        self.ring0Builder = ring0Builder^    }^^    @Instantiated public let ring0Builder: Instantiator<Ring0>^    public var marker = ""^}
	C~generateMock: .public~Screen~Instantiable~public~487
	C~~Feed~Instantiable~public~472
	C~~A~Instantiable~public~92,838
	C~~B~Instantiable~public~123,74
	M~Feature~SafeDI~
	R~public protocol UserService: AnyObject {}
	R~public protocol OtherService: AnyObject {}
	R~public final class LiveUserService: UserService, Marked, @unchecked Sendable {^    public init() {}^^    public var marker = "built"^}
	R~public final class LiveOtherService: OtherService, Marked {^    public init() {}^^    public var marker = "built"^}
	S~@Instantiable^public final class Analytics: Instantiable, Marked {^    public init() {}^^    public var marker = "built"^}
	S~@Instantiable^public final class Profile: Instantiable, Marked {^    public init(userService: any UserService) {^        self.userService = userService^    }^^    @Instantiated public let userService: any UserService^    public var marker = "built"^}
	C~~SendableProfile~Instantiable, @unchecked Sendable~public~839
	C~~SendableWorker~Instantiable, @unchecked Sendable~public~
	R~/// An instantiable type no declaration SafeDI reads fulfills, which a seam therefore holds as a place.^public final class Gadget: Instantiable, Marked {^    public init() {}^^    public var marker = "built"^}
	S~@Instantiable^public final class Settings: Instantiable, Marked {^    public init(service: any UserService) {^        self.service = service^    }^^    @Instantiated public let service: any UserService^    public var marker = "built"^}
	S~@Instantiable^public final class Account: Instantiable, Marked {^    public init(service: any UserService) {^        self.service = service^    }^^    @Instantiated public let service: any UserService^    public var marker = "built"^}
	S~@Instantiable^public final class Ledger: Instantiable, Marked {^    public init(service: any OtherService) {^        self.service = service^    }^^    @Instantiated public let service: any OtherService^    public var marker = "built"^}
	S~@Instantiable^public final class Reader: Instantiable, Marked {^    public init(userService: any UserService) {^        self.userService = userService^    }^^    @Received public let userService: any UserService^    public var marker = "built"^}
	S~@Instantiable^public final class Badge: Instantiable, Marked {^    public init(userService: any UserService, userServiceBuilder: Instantiator<Analytics>) {^        self.userService = userService^        self.userServiceBuilder = userServiceBuilder^    }^^    @Instantiated public let userService: any UserService^    @Instantiated public let userServiceBuilder: Instantiator<Analytics>^    public var marker = "built"^}
	C~generateDependencyTree: true, generateMock: true~Service~Instantiable~public~840
	C~generateDependencyTree: true, generateMock: true~Service~Instantiable~public~841,842
	C~generateDependencyTree: true, generateMock: true~Service~Instantiable~public~479,843
	C~generateDependencyTree: true, generateMock: true~Service~Instantiable~public~839,125
	C~generateDependencyTree: true, generateMock: true~Service~Instantiable~public~17
	C~generateDependencyTree: true, generateMock: true~Service~Instantiable~public~844,842
	C~generateDependencyTree: true, generateMock: true~Service~Instantiable~public~842,845
	C~generateDependencyTree: true, generateMock: true~Service~Instantiable~public~841
	C~generateDependencyTree: true, generateMock: true~Service~Instantiable~public~841,125
	C~generateDependencyTree: true, generateMock: true~Service~Instantiable~public~839,842,846
	C~generateDependencyTree: true, generateMock: true~Service~Instantiable~public~847
	R~public struct AnyGadget: Gadget {^    public init(_ base: any Gadget) {^        self.base = base^    }^^    let base: any Gadget^}
	R~open class Panel: Instantiable, @unchecked Sendable {^    public typealias ForwardedProperties = String^^    public init(title: String) {^        self.title = title^    }^^    public let title: String^}
	R~open class PairPanel: Instantiable, @unchecked Sendable {^    public typealias ForwardedProperties = (count: Int, name: String)^^    public init() {}^}
	R~open class EmptyPanel: Instantiable, @unchecked Sendable {^    public init() {}^}
	R~@Instantiable(generateDependencyTree: true)^public struct Host: Instantiable {^    public init(analytics: Analytics, part: SendableLazilyInstantiated<any Gadget>) {^        self.analytics = analytics^        self.part = part^    }^^    @Received public let analytics: Analytics^    @Instantiated public let part: SendableLazilyInstantiated<any Gadget>^}
	R~@Instantiable(fulfillingAdditionalTypes: [Gadget.self])^public struct DefaultGadget: Instantiable, Gadget {^    public init(analytics: Analytics) {^        self.analytics = analytics^    }^^    @Received public let analytics: Analytics^}
	R~@Instantiable^public struct NamedGadget: Instantiable, Gadget {^    public init(name: String, analytics: Analytics) {^        self.name = name^        self.analytics = analytics^    }^^    @Forwarded public let name: String^    @Received public let analytics: Analytics^}
	S~@Instantiable(fulfillingAdditionalTypes: [Panel.self], conformsElsewhere: true)^public final class DefaultPanel: Panel, @unchecked Sendable {^    public init(name: String, analytics: Analytics) {^        self.name = name^        self.analytics = analytics^        super.init(title: name)^    }^^    @Forwarded public let name: String^    @Received public let analytics: Analytics^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(analytics: Analytics, host: Host) {^        self.analytics = analytics^        self.host = host^    }^^    @Instantiated public let analytics: Analytics^    @Instantiated public let host: Host^}
	R~@Instantiable(generateDependencyTree: true)^public struct Host: Instantiable {^    public init(analytics: Analytics, part: Instantiator<Panel>) {^        self.analytics = analytics^        self.part = part^    }^^    @Received public let analytics: Analytics^    @Instantiated public let part: Instantiator<Panel>^}
	R~@Instantiable(generateDependencyTree: true)^public struct Host: Instantiable {^    public init(analytics: Analytics, part: ErasedInstantiator<String, AnyGadget>) {^        self.analytics = analytics^        self.part = part^    }^^    @Received public let analytics: Analytics^    @Instantiated(fulfilledByType: "NamedGadget", erasedToConcreteExistential: true) public let part: ErasedInstantiator<String, AnyGadget>^}
	R~@Instantiable(generateDependencyTree: true)^public struct Host: Instantiable {^    public init(analytics: Analytics, part: LazilyInstantiated<any Gadget>) {^        self.analytics = analytics^        self.part = part^    }^^    @Received public let analytics: Analytics^    @Instantiated public let part: LazilyInstantiated<any Gadget>^}
	R~@Instantiable(generateDependencyTree: true)^public struct Host: Instantiable {^    public init(analytics: Analytics, part: SendableErasedInstantiator<String, AnyGadget>) {^        self.analytics = analytics^        self.part = part^    }^^    @Received public let analytics: Analytics^    @Instantiated(fulfilledByType: "NamedGadget", erasedToConcreteExistential: true) public let part: SendableErasedInstantiator<String, AnyGadget>^}
	R~@Instantiable(generateDependencyTree: true)^public struct Host: Instantiable {^    public init(analytics: Analytics, part: SendableInstantiator<Panel>) {^        self.analytics = analytics^        self.part = part^    }^^    @Received public let analytics: Analytics^    @Instantiated public let part: SendableInstantiator<Panel>^}
	C~generateDependencyTree: true~Home~Instantiable~public~230,231,848
	C~~ScreenA~Instantiable~public~1,38,232
	C~~ScreenB~Instantiable~public~1,38,849
	C~~ScreenC~Instantiable~public~1,38,235
	C~generateDependencyTree: true~Home~Instantiable~public~850,851
	C~~A~Instantiable~public~38,346
	C~~B~Instantiable~public~38,198
	C~generateDependencyTree: true~Home~Instantiable~public~199,170,171
	C~~Flow~Instantiable~public~230,231
	C~~ScreenB~Instantiable~public~1,38,235
	C~~Left~Instantiable~public~635
	C~~Right~Instantiable~public~635
	C~~Shelf~Instantiable~public~38
	R~@Instantiable(generateMock: .public)^public struct Seam: Instantiable {^    init(api: any Api) {^        self.api = api^    }^^    @Instantiated public let api: any Api^}
	R~@Instantiable(fulfillingAdditionalTypes: [Api.self])^public struct LiveApi: Instantiable, Api {^    public init() {}^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(seam0: Seam, seam1: Seam, seam2: Seam, seam3: Seam, seam4: Seam, seam5: Seam, seam6: Seam, seam7: Seam) {^        self.seam0 = seam0^        self.seam1 = seam1^        self.seam2 = seam2^        self.seam3 = seam3^        self.seam4 = seam4^        self.seam5 = seam5^        self.seam6 = seam6^        self.seam7 = seam7^    }^^    @Instantiated public let seam0: Seam^    @Instantiated public let seam1: Seam^    @Instantiated public let seam2: Seam^    @Instantiated public let seam3: Seam^    @Instantiated public let seam4: Seam^    @Instantiated public let seam5: Seam^    @Instantiated public let seam6: Seam^    @Instantiated public let seam7: Seam^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(seam0: Seam, seam1: Seam, seam2: Seam, seam3: Seam) {^        self.seam0 = seam0^        self.seam1 = seam1^        self.seam2 = seam2^        self.seam3 = seam3^    }^^    @Instantiated public let seam0: Seam^    @Instantiated public let seam1: Seam^    @Instantiated public let seam2: Seam^    @Instantiated public let seam3: Seam^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(seam0: Seam, seam1: Seam, seam2: Seam, seam3: Seam, seam4: Seam, seam5: Seam, seam6: Seam, seam7: Seam, seam8: Seam, seam9: Seam, seam10: Seam, seam11: Seam, seam12: Seam, seam13: Seam, seam14: Seam, seam15: Seam) {^        self.seam0 = seam0^        self.seam1 = seam1^        self.seam2 = seam2^        self.seam3 = seam3^        self.seam4 = seam4^        self.seam5 = seam5^        self.seam6 = seam6^        self.seam7 = seam7^        self.seam8 = seam8^        self.seam9 = seam9^        self.seam10 = seam10^        self.seam11 = seam11^        self.seam12 = seam12^        self.seam13 = seam13^        self.seam14 = seam14^        self.seam15 = seam15^    }^^    @Instantiated public let seam0: Seam^    @Instantiated public let seam1: Seam^    @Instantiated public let seam2: Seam^    @Instantiated public let seam3: Seam^    @Instantiated public let seam4: Seam^    @Instantiated public let seam5: Seam^    @Instantiated public let seam6: Seam^    @Instantiated public let seam7: Seam^    @Instantiated public let seam8: Seam^    @Instantiated public let seam9: Seam^    @Instantiated public let seam10: Seam^    @Instantiated public let seam11: Seam^    @Instantiated public let seam12: Seam^    @Instantiated public let seam13: Seam^    @Instantiated public let seam14: Seam^    @Instantiated public let seam15: Seam^}
	R~@Instantiable(fulfillingAdditionalTypes: [Api.self])^public struct LiveApi: Instantiable, Api {^    public init(session: Session) {^        self.session = session^    }^^    @Received public let session: Session^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(session: Session, seam0: Seam, seam1: Seam, seam2: Seam, seam3: Seam, seam4: Seam, seam5: Seam, seam6: Seam, seam7: Seam, seam8: Seam, seam9: Seam, seam10: Seam, seam11: Seam, seam12: Seam, seam13: Seam, seam14: Seam, seam15: Seam) {^        self.session = session^        self.seam0 = seam0^        self.seam1 = seam1^        self.seam2 = seam2^        self.seam3 = seam3^        self.seam4 = seam4^        self.seam5 = seam5^        self.seam6 = seam6^        self.seam7 = seam7^        self.seam8 = seam8^        self.seam9 = seam9^        self.seam10 = seam10^        self.seam11 = seam11^        self.seam12 = seam12^        self.seam13 = seam13^        self.seam14 = seam14^        self.seam15 = seam15^    }^^    @Instantiated public let session: Session^    @Instantiated public let seam0: Seam^    @Instantiated public let seam1: Seam^    @Instantiated public let seam2: Seam^    @Instantiated public let seam3: Seam^    @Instantiated public let seam4: Seam^    @Instantiated public let seam5: Seam^    @Instantiated public let seam6: Seam^    @Instantiated public let seam7: Seam^    @Instantiated public let seam8: Seam^    @Instantiated public let seam9: Seam^    @Instantiated public let seam10: Seam^    @Instantiated public let seam11: Seam^    @Instantiated public let seam12: Seam^    @Instantiated public let seam13: Seam^    @Instantiated public let seam14: Seam^    @Instantiated public let seam15: Seam^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(session: Session, seam0: Seam, seam1: Seam, seam2: Seam, seam3: Seam) {^        self.session = session^        self.seam0 = seam0^        self.seam1 = seam1^        self.seam2 = seam2^        self.seam3 = seam3^    }^^    @Instantiated public let session: Session^    @Instantiated public let seam0: Seam^    @Instantiated public let seam1: Seam^    @Instantiated public let seam2: Seam^    @Instantiated public let seam3: Seam^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(session: Session, seam0: Seam, seam1: Seam, seam2: Seam, seam3: Seam, seam4: Seam, seam5: Seam, seam6: Seam, seam7: Seam) {^        self.session = session^        self.seam0 = seam0^        self.seam1 = seam1^        self.seam2 = seam2^        self.seam3 = seam3^        self.seam4 = seam4^        self.seam5 = seam5^        self.seam6 = seam6^        self.seam7 = seam7^    }^^    @Instantiated public let session: Session^    @Instantiated public let seam0: Seam^    @Instantiated public let seam1: Seam^    @Instantiated public let seam2: Seam^    @Instantiated public let seam3: Seam^    @Instantiated public let seam4: Seam^    @Instantiated public let seam5: Seam^    @Instantiated public let seam6: Seam^    @Instantiated public let seam7: Seam^}
	R~public protocol Held0 {}
	R~@Instantiable(generateMock: .public)^public struct Home0: Instantiable {^    init(held0: any Held0) {^        self.held0 = held0^    }^^    @Instantiated public let held0: any Held0^}
	R~public protocol Held1 {}
	R~@Instantiable(generateMock: .public)^public struct Home1: Instantiable {^    init(held1: any Held1) {^        self.held1 = held1^    }^^    @Instantiated public let held1: any Held1^}
	R~public protocol Held2 {}
	R~@Instantiable(generateMock: .public)^public struct Home2: Instantiable {^    init(held2: any Held2) {^        self.held2 = held2^    }^^    @Instantiated public let held2: any Held2^}
	R~public protocol Held3 {}
	R~@Instantiable(generateMock: .public)^public struct Home3: Instantiable {^    init(held3: any Held3) {^        self.held3 = held3^    }^^    @Instantiated public let held3: any Held3^}
	R~@Instantiable(generateMock: true)^public struct Root: Instantiable {^    public init(home0: Home0) {^        self.home0 = home0^    }^^    @Instantiated public let home0: Home0^}
	R~@Instantiable(fulfillingAdditionalTypes: [Held0.self])^public struct Fill0: Instantiable, Held0 {^    public init(home1: Home1) {^        self.home1 = home1^    }^^    @Instantiated public let home1: Home1^}
	R~@Instantiable(fulfillingAdditionalTypes: [Held1.self])^public struct Fill1: Instantiable, Held1 {^    public init(home2: Home2) {^        self.home2 = home2^    }^^    @Instantiated public let home2: Home2^}
	R~@Instantiable(fulfillingAdditionalTypes: [Held2.self])^public struct Fill2: Instantiable, Held2 {^    public init(home3: Home3) {^        self.home3 = home3^    }^^    @Instantiated public let home3: Home3^}
	R~@Instantiable(fulfillingAdditionalTypes: [Held3.self])^public struct Fill3: Instantiable, Held3 {^    public init() {}^}
	R~public protocol Held4 {}
	R~@Instantiable(generateMock: .public)^public struct Home4: Instantiable {^    init(held4: any Held4) {^        self.held4 = held4^    }^^    @Instantiated public let held4: any Held4^}
	R~public protocol Held5 {}
	R~@Instantiable(generateMock: .public)^public struct Home5: Instantiable {^    init(held5: any Held5) {^        self.held5 = held5^    }^^    @Instantiated public let held5: any Held5^}
	R~public protocol Held6 {}
	R~@Instantiable(generateMock: .public)^public struct Home6: Instantiable {^    init(held6: any Held6) {^        self.held6 = held6^    }^^    @Instantiated public let held6: any Held6^}
	R~public protocol Held7 {}
	R~@Instantiable(generateMock: .public)^public struct Home7: Instantiable {^    init(held7: any Held7) {^        self.held7 = held7^    }^^    @Instantiated public let held7: any Held7^}
	R~@Instantiable(fulfillingAdditionalTypes: [Held3.self])^public struct Fill3: Instantiable, Held3 {^    public init(home4: Home4) {^        self.home4 = home4^    }^^    @Instantiated public let home4: Home4^}
	R~@Instantiable(fulfillingAdditionalTypes: [Held4.self])^public struct Fill4: Instantiable, Held4 {^    public init(home5: Home5) {^        self.home5 = home5^    }^^    @Instantiated public let home5: Home5^}
	R~@Instantiable(fulfillingAdditionalTypes: [Held5.self])^public struct Fill5: Instantiable, Held5 {^    public init(home6: Home6) {^        self.home6 = home6^    }^^    @Instantiated public let home6: Home6^}
	R~@Instantiable(fulfillingAdditionalTypes: [Held6.self])^public struct Fill6: Instantiable, Held6 {^    public init(home7: Home7) {^        self.home7 = home7^    }^^    @Instantiated public let home7: Home7^}
	R~@Instantiable(fulfillingAdditionalTypes: [Held7.self])^public struct Fill7: Instantiable, Held7 {^    public init() {}^}
	R~public protocol Held8 {}
	R~@Instantiable(generateMock: .public)^public struct Home8: Instantiable {^    init(held8: any Held8) {^        self.held8 = held8^    }^^    @Instantiated public let held8: any Held8^}
	R~public protocol Held9 {}
	R~@Instantiable(generateMock: .public)^public struct Home9: Instantiable {^    init(held9: any Held9) {^        self.held9 = held9^    }^^    @Instantiated public let held9: any Held9^}
	R~public protocol Held10 {}
	R~@Instantiable(generateMock: .public)^public struct Home10: Instantiable {^    init(held10: any Held10) {^        self.held10 = held10^    }^^    @Instantiated public let held10: any Held10^}
	R~public protocol Held11 {}
	R~@Instantiable(generateMock: .public)^public struct Home11: Instantiable {^    init(held11: any Held11) {^        self.held11 = held11^    }^^    @Instantiated public let held11: any Held11^}
	R~public protocol Held12 {}
	R~@Instantiable(generateMock: .public)^public struct Home12: Instantiable {^    init(held12: any Held12) {^        self.held12 = held12^    }^^    @Instantiated public let held12: any Held12^}
	R~public protocol Held13 {}
	R~@Instantiable(generateMock: .public)^public struct Home13: Instantiable {^    init(held13: any Held13) {^        self.held13 = held13^    }^^    @Instantiated public let held13: any Held13^}
	R~public protocol Held14 {}
	R~@Instantiable(generateMock: .public)^public struct Home14: Instantiable {^    init(held14: any Held14) {^        self.held14 = held14^    }^^    @Instantiated public let held14: any Held14^}
	R~public protocol Held15 {}
	R~@Instantiable(generateMock: .public)^public struct Home15: Instantiable {^    init(held15: any Held15) {^        self.held15 = held15^    }^^    @Instantiated public let held15: any Held15^}
	R~@Instantiable(fulfillingAdditionalTypes: [Held7.self])^public struct Fill7: Instantiable, Held7 {^    public init(home8: Home8) {^        self.home8 = home8^    }^^    @Instantiated public let home8: Home8^}
	R~@Instantiable(fulfillingAdditionalTypes: [Held8.self])^public struct Fill8: Instantiable, Held8 {^    public init(home9: Home9) {^        self.home9 = home9^    }^^    @Instantiated public let home9: Home9^}
	R~@Instantiable(fulfillingAdditionalTypes: [Held9.self])^public struct Fill9: Instantiable, Held9 {^    public init(home10: Home10) {^        self.home10 = home10^    }^^    @Instantiated public let home10: Home10^}
	R~@Instantiable(fulfillingAdditionalTypes: [Held10.self])^public struct Fill10: Instantiable, Held10 {^    public init(home11: Home11) {^        self.home11 = home11^    }^^    @Instantiated public let home11: Home11^}
	R~@Instantiable(fulfillingAdditionalTypes: [Held11.self])^public struct Fill11: Instantiable, Held11 {^    public init(home12: Home12) {^        self.home12 = home12^    }^^    @Instantiated public let home12: Home12^}
	R~@Instantiable(fulfillingAdditionalTypes: [Held12.self])^public struct Fill12: Instantiable, Held12 {^    public init(home13: Home13) {^        self.home13 = home13^    }^^    @Instantiated public let home13: Home13^}
	R~@Instantiable(fulfillingAdditionalTypes: [Held13.self])^public struct Fill13: Instantiable, Held13 {^    public init(home14: Home14) {^        self.home14 = home14^    }^^    @Instantiated public let home14: Home14^}
	R~@Instantiable(fulfillingAdditionalTypes: [Held14.self])^public struct Fill14: Instantiable, Held14 {^    public init(home15: Home15) {^        self.home15 = home15^    }^^    @Instantiated public let home15: Home15^}
	R~@Instantiable(fulfillingAdditionalTypes: [Held15.self])^public struct Fill15: Instantiable, Held15 {^    public init() {}^}
	R~@Instantiable^public struct Layer0: Instantiable {^    public init(api: any Api, first: Layer1, second: Layer1, third: Layer1) {^        self.api = api^        self.first = first^        self.second = second^        self.third = third^    }^^    @Instantiated public let api: any Api^    @Instantiated public let first: Layer1^    @Instantiated public let second: Layer1^    @Instantiated public let third: Layer1^}
	R~@Instantiable^public struct Layer1: Instantiable {^    public init(api: any Api, first: Layer2, second: Layer2, third: Layer2) {^        self.api = api^        self.first = first^        self.second = second^        self.third = third^    }^^    @Instantiated public let api: any Api^    @Instantiated public let first: Layer2^    @Instantiated public let second: Layer2^    @Instantiated public let third: Layer2^}
	R~@Instantiable^public struct Layer2: Instantiable {^    public init(api: any Api) {^        self.api = api^    }^^    @Instantiated public let api: any Api^}
	R~@Instantiable(generateDependencyTree: true, generateMock: .public)^public struct Office: Instantiable {^    public init(layer0: Layer0) {^        self.layer0 = layer0^    }^^    @Instantiated public let layer0: Layer0^}
	R~@Instantiable^public struct Layer2: Instantiable {^    public init(api: any Api, first: Layer3, second: Layer3, third: Layer3) {^        self.api = api^        self.first = first^        self.second = second^        self.third = third^    }^^    @Instantiated public let api: any Api^    @Instantiated public let first: Layer3^    @Instantiated public let second: Layer3^    @Instantiated public let third: Layer3^}
	R~@Instantiable^public struct Layer3: Instantiable {^    public init(api: any Api, first: Layer4, second: Layer4, third: Layer4) {^        self.api = api^        self.first = first^        self.second = second^        self.third = third^    }^^    @Instantiated public let api: any Api^    @Instantiated public let first: Layer4^    @Instantiated public let second: Layer4^    @Instantiated public let third: Layer4^}
	R~@Instantiable^public struct Layer4: Instantiable {^    public init(api: any Api, first: Layer5, second: Layer5, third: Layer5) {^        self.api = api^        self.first = first^        self.second = second^        self.third = third^    }^^    @Instantiated public let api: any Api^    @Instantiated public let first: Layer5^    @Instantiated public let second: Layer5^    @Instantiated public let third: Layer5^}
	R~@Instantiable^public struct Layer5: Instantiable {^    public init(api: any Api) {^        self.api = api^    }^^    @Instantiated public let api: any Api^}
	R~@Instantiable^public struct Layer3: Instantiable {^    public init(api: any Api) {^        self.api = api^    }^^    @Instantiated public let api: any Api^}
	R~@Instantiable^public struct Tag: Instantiable, Sendable {^    public init() {}^}
	R~@Instantiable^public struct Entry0: Instantiable, Sendable {^    public init(page0Builder: SendableInstantiator<Page0>) {^        self.page0Builder = page0Builder^    }^^    @Instantiated public let page0Builder: SendableInstantiator<Page0>^}
	R~@Instantiable^public struct Page0: Instantiable, Sendable {^    public init(reader0: Reader0, owner0: SendableLazilyInstantiated<Owner0>, entry0: SendableLazilyInstantiated<Entry0>) {^        self.reader0 = reader0^        self.owner0 = owner0^        self.entry0 = entry0^    }^^    @Instantiated public let reader0: Reader0^    @Instantiated public let owner0: SendableLazilyInstantiated<Owner0>^    @Instantiated public let entry0: SendableLazilyInstantiated<Entry0>^}
	R~@Instantiable^public struct Owner0: Instantiable, Sendable {^    public init(tag: SendableLazilyInstantiated<Tag>, page0Builder: SendableInstantiator<Page0>) {^        self.tag = tag^        self.page0Builder = page0Builder^    }^^    @Instantiated public let tag: SendableLazilyInstantiated<Tag>^    @Instantiated public let page0Builder: SendableInstantiator<Page0>^}
	R~@Instantiable^public struct Reader0: Instantiable, Sendable {^    public init(tag: Tag?) {^        self.tag = tag^    }^^    @Received(onlyIfAvailable: true) public let tag: Tag?^}
	R~@Instantiable^public struct Entry1: Instantiable, Sendable {^    public init(page1Builder: SendableInstantiator<Page1>) {^        self.page1Builder = page1Builder^    }^^    @Instantiated public let page1Builder: SendableInstantiator<Page1>^}
	R~@Instantiable^public struct Page1: Instantiable, Sendable {^    public init(reader1: Reader1, owner1: SendableLazilyInstantiated<Owner1>, entry1: SendableLazilyInstantiated<Entry1>) {^        self.reader1 = reader1^        self.owner1 = owner1^        self.entry1 = entry1^    }^^    @Instantiated public let reader1: Reader1^    @Instantiated public let owner1: SendableLazilyInstantiated<Owner1>^    @Instantiated public let entry1: SendableLazilyInstantiated<Entry1>^}
	R~@Instantiable^public struct Owner1: Instantiable, Sendable {^    public init(tag: SendableLazilyInstantiated<Tag>, page1Builder: SendableInstantiator<Page1>) {^        self.tag = tag^        self.page1Builder = page1Builder^    }^^    @Instantiated public let tag: SendableLazilyInstantiated<Tag>^    @Instantiated public let page1Builder: SendableInstantiator<Page1>^}
	R~@Instantiable^public struct Reader1: Instantiable, Sendable {^    public init(tag: Tag?) {^        self.tag = tag^    }^^    @Received(onlyIfAvailable: true) public let tag: Tag?^}
	R~@Instantiable^public struct Entry2: Instantiable, Sendable {^    public init(page2Builder: SendableInstantiator<Page2>) {^        self.page2Builder = page2Builder^    }^^    @Instantiated public let page2Builder: SendableInstantiator<Page2>^}
	R~@Instantiable^public struct Page2: Instantiable, Sendable {^    public init(reader2: Reader2, owner2: SendableLazilyInstantiated<Owner2>, entry2: SendableLazilyInstantiated<Entry2>) {^        self.reader2 = reader2^        self.owner2 = owner2^        self.entry2 = entry2^    }^^    @Instantiated public let reader2: Reader2^    @Instantiated public let owner2: SendableLazilyInstantiated<Owner2>^    @Instantiated public let entry2: SendableLazilyInstantiated<Entry2>^}
	R~@Instantiable^public struct Owner2: Instantiable, Sendable {^    public init(tag: SendableLazilyInstantiated<Tag>, page2Builder: SendableInstantiator<Page2>) {^        self.tag = tag^        self.page2Builder = page2Builder^    }^^    @Instantiated public let tag: SendableLazilyInstantiated<Tag>^    @Instantiated public let page2Builder: SendableInstantiator<Page2>^}
	R~@Instantiable^public struct Reader2: Instantiable, Sendable {^    public init(tag: Tag?) {^        self.tag = tag^    }^^    @Received(onlyIfAvailable: true) public let tag: Tag?^}
	R~@Instantiable^public struct Entry3: Instantiable, Sendable {^    public init(page3Builder: SendableInstantiator<Page3>) {^        self.page3Builder = page3Builder^    }^^    @Instantiated public let page3Builder: SendableInstantiator<Page3>^}
	R~@Instantiable^public struct Page3: Instantiable, Sendable {^    public init(reader3: Reader3, owner3: SendableLazilyInstantiated<Owner3>, entry3: SendableLazilyInstantiated<Entry3>) {^        self.reader3 = reader3^        self.owner3 = owner3^        self.entry3 = entry3^    }^^    @Instantiated public let reader3: Reader3^    @Instantiated public let owner3: SendableLazilyInstantiated<Owner3>^    @Instantiated public let entry3: SendableLazilyInstantiated<Entry3>^}
	R~@Instantiable^public struct Owner3: Instantiable, Sendable {^    public init(tag: SendableLazilyInstantiated<Tag>, page3Builder: SendableInstantiator<Page3>) {^        self.tag = tag^        self.page3Builder = page3Builder^    }^^    @Instantiated public let tag: SendableLazilyInstantiated<Tag>^    @Instantiated public let page3Builder: SendableInstantiator<Page3>^}
	R~@Instantiable^public struct Reader3: Instantiable, Sendable {^    public init(tag: Tag?) {^        self.tag = tag^    }^^    @Received(onlyIfAvailable: true) public let tag: Tag?^}
	R~@Instantiable(generateMock: .public)^public struct Hub: Instantiable, Sendable {^    init(entry0: SendableLazilyInstantiated<Entry0>, entry1: SendableLazilyInstantiated<Entry1>, entry2: SendableLazilyInstantiated<Entry2>, entry3: SendableLazilyInstantiated<Entry3>) {^        self.entry0 = entry0^        self.entry1 = entry1^        self.entry2 = entry2^        self.entry3 = entry3^    }^^    @Instantiated public let entry0: SendableLazilyInstantiated<Entry0>^    @Instantiated public let entry1: SendableLazilyInstantiated<Entry1>^    @Instantiated public let entry2: SendableLazilyInstantiated<Entry2>^    @Instantiated public let entry3: SendableLazilyInstantiated<Entry3>^}
	R~@Instantiable^public struct Entry4: Instantiable, Sendable {^    public init(page4Builder: SendableInstantiator<Page4>) {^        self.page4Builder = page4Builder^    }^^    @Instantiated public let page4Builder: SendableInstantiator<Page4>^}
	R~@Instantiable^public struct Page4: Instantiable, Sendable {^    public init(reader4: Reader4, owner4: SendableLazilyInstantiated<Owner4>, entry4: SendableLazilyInstantiated<Entry4>) {^        self.reader4 = reader4^        self.owner4 = owner4^        self.entry4 = entry4^    }^^    @Instantiated public let reader4: Reader4^    @Instantiated public let owner4: SendableLazilyInstantiated<Owner4>^    @Instantiated public let entry4: SendableLazilyInstantiated<Entry4>^}
	R~@Instantiable^public struct Owner4: Instantiable, Sendable {^    public init(tag: SendableLazilyInstantiated<Tag>, page4Builder: SendableInstantiator<Page4>) {^        self.tag = tag^        self.page4Builder = page4Builder^    }^^    @Instantiated public let tag: SendableLazilyInstantiated<Tag>^    @Instantiated public let page4Builder: SendableInstantiator<Page4>^}
	R~@Instantiable^public struct Reader4: Instantiable, Sendable {^    public init(tag: Tag?) {^        self.tag = tag^    }^^    @Received(onlyIfAvailable: true) public let tag: Tag?^}
	R~@Instantiable^public struct Entry5: Instantiable, Sendable {^    public init(page5Builder: SendableInstantiator<Page5>) {^        self.page5Builder = page5Builder^    }^^    @Instantiated public let page5Builder: SendableInstantiator<Page5>^}
	R~@Instantiable^public struct Page5: Instantiable, Sendable {^    public init(reader5: Reader5, owner5: SendableLazilyInstantiated<Owner5>, entry5: SendableLazilyInstantiated<Entry5>) {^        self.reader5 = reader5^        self.owner5 = owner5^        self.entry5 = entry5^    }^^    @Instantiated public let reader5: Reader5^    @Instantiated public let owner5: SendableLazilyInstantiated<Owner5>^    @Instantiated public let entry5: SendableLazilyInstantiated<Entry5>^}
	R~@Instantiable^public struct Owner5: Instantiable, Sendable {^    public init(tag: SendableLazilyInstantiated<Tag>, page5Builder: SendableInstantiator<Page5>) {^        self.tag = tag^        self.page5Builder = page5Builder^    }^^    @Instantiated public let tag: SendableLazilyInstantiated<Tag>^    @Instantiated public let page5Builder: SendableInstantiator<Page5>^}
	R~@Instantiable^public struct Reader5: Instantiable, Sendable {^    public init(tag: Tag?) {^        self.tag = tag^    }^^    @Received(onlyIfAvailable: true) public let tag: Tag?^}
	R~@Instantiable^public struct Entry6: Instantiable, Sendable {^    public init(page6Builder: SendableInstantiator<Page6>) {^        self.page6Builder = page6Builder^    }^^    @Instantiated public let page6Builder: SendableInstantiator<Page6>^}
	R~@Instantiable^public struct Page6: Instantiable, Sendable {^    public init(reader6: Reader6, owner6: SendableLazilyInstantiated<Owner6>, entry6: SendableLazilyInstantiated<Entry6>) {^        self.reader6 = reader6^        self.owner6 = owner6^        self.entry6 = entry6^    }^^    @Instantiated public let reader6: Reader6^    @Instantiated public let owner6: SendableLazilyInstantiated<Owner6>^    @Instantiated public let entry6: SendableLazilyInstantiated<Entry6>^}
	R~@Instantiable^public struct Owner6: Instantiable, Sendable {^    public init(tag: SendableLazilyInstantiated<Tag>, page6Builder: SendableInstantiator<Page6>) {^        self.tag = tag^        self.page6Builder = page6Builder^    }^^    @Instantiated public let tag: SendableLazilyInstantiated<Tag>^    @Instantiated public let page6Builder: SendableInstantiator<Page6>^}
	R~@Instantiable^public struct Reader6: Instantiable, Sendable {^    public init(tag: Tag?) {^        self.tag = tag^    }^^    @Received(onlyIfAvailable: true) public let tag: Tag?^}
	R~@Instantiable^public struct Entry7: Instantiable, Sendable {^    public init(page7Builder: SendableInstantiator<Page7>) {^        self.page7Builder = page7Builder^    }^^    @Instantiated public let page7Builder: SendableInstantiator<Page7>^}
	R~@Instantiable^public struct Page7: Instantiable, Sendable {^    public init(reader7: Reader7, owner7: SendableLazilyInstantiated<Owner7>, entry7: SendableLazilyInstantiated<Entry7>) {^        self.reader7 = reader7^        self.owner7 = owner7^        self.entry7 = entry7^    }^^    @Instantiated public let reader7: Reader7^    @Instantiated public let owner7: SendableLazilyInstantiated<Owner7>^    @Instantiated public let entry7: SendableLazilyInstantiated<Entry7>^}
	R~@Instantiable^public struct Owner7: Instantiable, Sendable {^    public init(tag: SendableLazilyInstantiated<Tag>, page7Builder: SendableInstantiator<Page7>) {^        self.tag = tag^        self.page7Builder = page7Builder^    }^^    @Instantiated public let tag: SendableLazilyInstantiated<Tag>^    @Instantiated public let page7Builder: SendableInstantiator<Page7>^}
	R~@Instantiable^public struct Reader7: Instantiable, Sendable {^    public init(tag: Tag?) {^        self.tag = tag^    }^^    @Received(onlyIfAvailable: true) public let tag: Tag?^}
	R~@Instantiable(generateMock: .public)^public struct Hub: Instantiable, Sendable {^    init(entry0: SendableLazilyInstantiated<Entry0>, entry1: SendableLazilyInstantiated<Entry1>, entry2: SendableLazilyInstantiated<Entry2>, entry3: SendableLazilyInstantiated<Entry3>, entry4: SendableLazilyInstantiated<Entry4>, entry5: SendableLazilyInstantiated<Entry5>, entry6: SendableLazilyInstantiated<Entry6>, entry7: SendableLazilyInstantiated<Entry7>) {^        self.entry0 = entry0^        self.entry1 = entry1^        self.entry2 = entry2^        self.entry3 = entry3^        self.entry4 = entry4^        self.entry5 = entry5^        self.entry6 = entry6^        self.entry7 = entry7^    }^^    @Instantiated public let entry0: SendableLazilyInstantiated<Entry0>^    @Instantiated public let entry1: SendableLazilyInstantiated<Entry1>^    @Instantiated public let entry2: SendableLazilyInstantiated<Entry2>^    @Instantiated public let entry3: SendableLazilyInstantiated<Entry3>^    @Instantiated public let entry4: SendableLazilyInstantiated<Entry4>^    @Instantiated public let entry5: SendableLazilyInstantiated<Entry5>^    @Instantiated public let entry6: SendableLazilyInstantiated<Entry6>^    @Instantiated public let entry7: SendableLazilyInstantiated<Entry7>^}
	R~@Instantiable^public struct A: Instantiable {^    public init(mark: Mark, bBuilder: Instantiator<B>) {^        self.mark = mark^        self.bBuilder = bBuilder^    }^^    @Instantiated public let mark: Mark^    @Received public let bBuilder: Instantiator<B>^}
	R~@Instantiable^public struct B: Instantiable {^    public init(mark: Mark, aBuilder: Instantiator<A>, widget: any Widget) {^        self.mark = mark^        self.aBuilder = aBuilder^        self.widget = widget^    }^^    @Instantiated public let mark: Mark^    @Received public let aBuilder: Instantiator<A>^    @Instantiated public let widget: any Widget^}
	R~@Instantiable(generateDependencyTree: true)^public struct Flow: Instantiable {^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^}
	R~@Instantiable(fulfillingAdditionalTypes: [Widget.self])^public struct DefaultWidget: Instantiable, Widget {^    public init(mark: Mark) {^        self.mark = mark^    }^^    @Received public let mark: Mark^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(flow: Flow) {^        self.flow = flow^    }^^    @Instantiated public let flow: Flow^}
	R~@Instantiable^public struct A: Instantiable {^    public init(mark: Mark, bBuilder: Instantiator<B>?, widget: any Widget) {^        self.mark = mark^        self.bBuilder = bBuilder^        self.widget = widget^    }^^    @Instantiated public let mark: Mark^    @Received(onlyIfAvailable: true) public let bBuilder: Instantiator<B>?^    @Instantiated public let widget: any Widget^}
	R~@Instantiable^public struct B: Instantiable {^    public init(aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^    }^^    @Received public let aBuilder: Instantiator<A>^}
	R~@Instantiable^public struct Flow: Instantiable {^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^}
	R~@Instantiable(generateDependencyTree: true)^public struct Hub: Instantiable {^    public init(flow: Flow, a: A) {^        self.flow = flow^        self.a = a^    }^^    @Instantiated public let flow: Flow^    @Instantiated public let a: A^}
	R~@Instantiable(fulfillingAdditionalTypes: [Widget.self])^public struct DefaultWidget: Instantiable, Widget {^    public init(bBuilder: Instantiator<B>?, mark: Mark) {^        self.bBuilder = bBuilder^        self.mark = mark^    }^^    @Received(onlyIfAvailable: true) public let bBuilder: Instantiator<B>?^    @Received public let mark: Mark^}
	R~@Instantiable(isRoot: true)^public struct Root: Instantiable {^    public init(hub: Hub) {^        self.hub = hub^    }^^    @Instantiated public let hub: Hub^}
	R~@Instantiable^public struct Leaf: Instantiable {^    public init(cBuilder: Instantiator<C>, widget: any Widget) {^        self.cBuilder = cBuilder^        self.widget = widget^    }^^    @Received public let cBuilder: Instantiator<C>^    @Instantiated public let widget: any Widget^}
	R~@Instantiable^public struct A: Instantiable {^    public init(mark: Mark, leaf: Leaf, widget: any Widget) {^        self.mark = mark^        self.leaf = leaf^        self.widget = widget^    }^^    @Instantiated public let mark: Mark^    @Instantiated public let leaf: Leaf^    @Instantiated public let widget: any Widget^}
	R~@Instantiable^public struct B: Instantiable {^    public init(aBuilder: Instantiator<A>, leaf: Leaf) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received public let aBuilder: Instantiator<A>^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable^public struct C: Instantiable {^    public init(bBuilder: Instantiator<B>, id: Int) {^        self.bBuilder = bBuilder^        self.id = id^    }^^    @Received public let bBuilder: Instantiator<B>^    @Forwarded public let id: Int^}
	R~@Instantiable(generateDependencyTree: true)^public struct Flow: Instantiable {^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, leaf: Leaf) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.leaf = leaf^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable(fulfillingAdditionalTypes: [Widget.self])^public struct DefaultWidget: Instantiable, Widget {^    public init(cBuilder: Instantiator<C>?, mark: Mark?) {^        self.cBuilder = cBuilder^        self.mark = mark^    }^^    @Received(onlyIfAvailable: true) public let cBuilder: Instantiator<C>?^    @Received(onlyIfAvailable: true) public let mark: Mark?^}
	"""

	/// The apps, one a line: the numbers of their declarations in `declarationTable`, in order. A line's index is its seed.
	/// The first 150 hold every feature the apps have, and then the most pairs of features these many apps hold; the rest follow
	/// in the recording's order. `Scripts/former-tests-apps.tsv` names the tests each seed comes from, and
	/// `Scripts/write-former-tests-apps.py` wrote both. A new app goes at the end, so that the seeds of the others stay.
	static let list = """
	0 1 2 3 4 5 6 7 8 9 10
	0 1 2 3 4 5 6 7 8 9 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30
	31 32 33 34 35 36 37 38
	0 32 4 39 40 41 42 43 44 45 6 46 47 48 49
	31 32 33 50 51 52 53 54 35 55 56 57
	31 32 33 50 51 52 53 54 58 59 60 61 62 35 55 56 63
	64 65 66 67
	64 68
	69 70 71 72 73
	64 74 75 76 77 78 79 80 81 82
	64 74 75 83 84 80 81 82
	64 74 75 83 85 86 80 87 82
	64 74 75 88 80 81 82
	64 74 75 89 90 80 81 82
	64 91 80 82
	64 74 75 92 80 93 82
	64 94 95 96 97 98 99
	64 100 101 102 103 104
	64 105 106 107 108 109 110 111 112 113 114 115 116 117
	64 118
	64 119 120
	64 121 122 123
	64 124 125
	64 126 118 127
	64 128 129 130 131 132 133 134
	64 135 136 137 138 139 140 141 142 143 144 145 146 147 148 149
	64 135 150 151 152 153 154 155 156 157 158 159 160 161
	64 162 163 164 165 166 167 168 169 170 171 172
	64 162 173 164 165 174 166 167 168 169 175 176 177 178 170 171 179 180 181
	64 182 183 184 185 186 187 188 189 190 191 192
	193 194 195 196 197 182 198 199 200
	64 201 202 199 200 203 204
	64 205 206 207 208 209 210 211 212 213
	64 214 215 216 204
	64 217 218 219 220 221 222
	64 223 224 219 225 221
	64 226 227 228 229 230
	193 231 232 233 234 235 236 237 238 239 240 241 242 243 244 245 246 196 247 248 249 250
	193 231 232 233 234 235 236 237 238 239 240 241 242 243 244 245 246 196 247 251 252 253 254 255 256 257 249 250
	64 32 258 259 260 261
	64 262 263 264 265 187 266 199 267
	64 197 182 268 269 270 271 189 272 187
	64 273 274 275 276 277
	0 1 2 278 279
	31 128 280 281 282 283 35 284 285
	286 287 288 289 290 291 292 293 294
	286 287 288 289 290 291 292 293 295 296 297 298 299 300 301 302 303 304 305 306 307 308 309 310 311 312 313
	286 287 288 289 290 291 292 293 314 315
	0 32 4 316 6 46 317
	0 32 4 316 6 274 318 276 319 320
	64 321 322 323 324 172 325
	64 321 326 327 328 329 330 331 332 333 334 335 172 336 337
	64 321 326 327 328 329 330 331 332 338 339 172 337
	64 321 340 341 342 343 344 345 346 347 172
	64 348 349 258 331 341 342 343 344 345 346 347 172 99
	64 350 97 351 352 81
	64 353 354 355 356 357 358
	64 359 80 351 352 81
	64 360 361 362 363 364 365
	64 366 367 368 369 370 371 372 373 374
	64 375 182 376 377 378 379 380
	64 375 182 376 377 378 381 382
	64 197 182 383 384 385 386 387 272 388
	64 375 389 390 376 377 378 391
	64 375 389 392 376 377 378 382
	64 258 385 393 394 395 396 397 398 399 400 386 401
	64 187 189 402 394 403 396 404 398 405 400 272
	64 197 182 406 407 408
	64 409 410 411 412 413 414 415 272
	64 197 416 417 418 419 199 267
	64 420 421 422 423 424 384 334 335 425 426 272
	64 427 428 429 430 431 97
	64 432 433 434 435 71 436
	64 437 438 439 440 441 442 443 444 445
	69 128 446 72 447 448 449 450
	64 197 182 258 451 385 452
	64 453 454 455 456 457 458
	69 459 460 461 462 72 463 464
	286 465 466 467 468 290 469 470 471 472 473
	64 474 475 476 477
	64 478 479 480 481 482
	64 483 484 485 486 487 488
	64 489 490 480 481 491 492 493 494 495 496 497 498
	64 478 480 481 499 500 501 502
	64 503 504 505 222 506 507 508 509
	64 510 511 512
	64 513 480 514 515 516 517 518
	64 519 520 480 514 521 522 523 524
	64 480 514 525 526 527 528 529
	64 480 514 530 531 532 533 534 535 536
	64 537 480 514 538 539 540 541
	64 542 543 480 514 544
	64 545 546 480 514 547
	64 548 549 550 551 552 553 554 555
	64 556 549 550 557
	64 558 559 560 561 562 563 564
	64 565 566 567 568 569 570
	64 571 572 573 574 575 576
	64 577 578 571 579 580 581 582
	64 571 579 583 584 585
	64 586 587 588 589 590
	64 591 592 593 594 595
	64 596 597 598 599 600 601 602
	64 603 604 605 606 607 608
	64 609 610 611 587 612 613 590
	64 614 615 281
	64 616 480 481 617 618 619 620
	64 621 622 623 624
	64 625 626 627 628 629
	64 630 631 632 633
	64 634 635 636 637
	286 459 638 290 639 640 641 480 481
	286 459 638 290 642 643 480 481
	286 644 459 287 645 290 646 647 648 590 291
	286 287 649 650 290 651 652
	286 480 514 653 654 655 290 656 657 658 659 660
	286 480 514 653 654 655 290 656 657 661 662 663 664
	286 665 459 666 290 667 668
	64 669 670
	64 128 671 672 673 674
	64 675 676 677 678 679
	69 32 680 72 681 682 683 684
	69 32 680 72 685 686 687
	64 688 689 586 690 691 692 99
	64 693 694 695 696 697
	286 698 32 699 290 700 701
	286 287 288 289 290 702 703 291 292
	286 287 704 705 706 707 290 651 708 709
	64 710 711 712 713 714 715
	64 710 711 716 712 717 718 719 720 715
	64 710 711 716 721 722 712 717 718 723 724 725 726 727 728 715
	64 710 711 712 717 729 714 715
	730 731 732 32 733 734 735 736
	730 737 738 732 739 740 734 736
	741 742 743 744 745 736
	741 32 746 747 748 749 750 745 751 736
	69 752 753 754 755 756 757 758 759 72 760 761 704 762
	69 752 753 754 756 763 72 764 704 762
	69 752 753 754 755 756 757 765 72 766 767 704 762
	69 752 753 754 755 768 756 757 769 770 72 760 771 772 704 762
	64 773 774 775 776 777 778 779
	64 773 774 775 776 777 778 779 780 781 782 783 784 785 786
	64 773 774 775 776 777 778 779 780 781 782 783 784 785 786 787 788 789 790 791 792 793 794 795 796 797 798 799 800
	64 801 802 803 804 805 806 807
	69 32 808 809 810 811 812 813 814 815 816 817 818 819 820 821 822 823 824 825 826 827 828 829 830 831 832 833 834 835 836 837 838 839 840 841 842 72 843 844
	69 845 846 847 848 849 850 72 851 852
	69 32 853 854 855 856 857 72 858 859
	69 860 861 862 863 386 864 865 72 866
	64 867 868 869 870 871 287
	64 867 868 869 872 873 874 875 876 870 877 878 879 880 881 871 287
	0 32 4 39 882 6 47 48 49
	31 32 33 50 51 52 53 54 58 59 60 61 62 883 884 885 886 887 888 889 890 891 892 35 55 56 893
	64 65 66 894
	64 65 66 895
	64 896 421 897 898 899 81 82
	64 896 421 897 898 899 900 901 81 82
	64 896 421 422 423 902 898 899 81 82
	64 896 421 422 423 902 898 899 900 901 81 82
	64 74 75 903 80 904 81 82
	64 74 75 91 80 81 82
	286 350 97 290 905 906 81
	64 74 75 907 80 908 82
	64 74 75 909 80 81 82
	64 74 75 910 80 87 82
	64 74 75 911 80 81 82
	64 74 75 912 77 78 913 80 81 82
	64 74 75 96 80 81 82
	64 74 75 914 80 87 82
	64 915 916 917 918 919 920
	64 74 921 150 81 922
	64 105 106 107 923 924 925 926 927 928 108 109 110 111 112 929 930 931 114 115 116 117
	64 932 933
	64 934 935
	64 119 936
	64 937 938 939
	64 940 122 941
	64 135 136 942 138 943 944 141 945 946 144 947 948 147 949 950
	64 135 951 952 953 954 955 956 957 958 959 960 961 962
	64 162 163 963 964 965 966 967 968 164 969 970 971 972 973 974 975 166 167 168 169 170 171 172
	64 162 163 164 165 166 167 168 169 175 176 177 178 170 171 179 180 172
	64 162 163 963 964 965 966 967 968 164 969 970 971 972 973 974 975 166 167 168 169 175 176 177 178 170 171 179 180 172
	64 162 163 164 165 166 167 168 169 175 176 177 178 976 977 978 979 980 981 982 983 170 171 179 180 984 985 986 987 172
	64 162 163 963 964 965 966 967 968 164 969 970 971 972 973 974 975 166 167 168 169 175 176 177 178 976 977 978 979 980 981 982 983 170 171 179 180 984 985 986 987 172
	64 162 163 164 165 166 167 168 169 175 176 170 171 179 172
	64 162 163 963 964 965 966 967 968 164 969 970 971 972 973 974 975 166 167 168 169 175 176 170 171 179 172
	64 162 163 164 165 166 167 168 169 175 176 177 178 976 977 170 171 179 180 984 172
	64 162 163 963 964 965 966 967 968 164 969 970 971 972 973 974 975 166 167 168 169 175 176 177 178 976 977 170 171 179 180 984 172
	64 162 163 164 165 166 167 168 169 175 176 177 178 976 977 978 979 980 981 982 983 988 989 170 171 179 180 984 985 986 987 990 172
	64 162 163 963 964 965 966 967 968 164 969 970 971 972 973 974 975 166 167 168 169 175 176 177 178 976 977 978 979 980 981 982 983 988 989 170 171 179 180 984 985 986 987 990 172
	64 162 173 963 964 965 966 967 968 164 969 970 971 972 973 974 975 174 166 167 168 169 175 176 177 178 170 171 179 180 181
	64 162 173 963 964 965 966 967 968 164 969 970 971 972 973 974 975 174 166 167 168 169 170 171 181
	64 162 173 164 165 174 166 167 168 169 170 171 181
	64 162 173 164 165 174 166 167 168 169 175 176 177 178 976 977 978 979 980 981 982 983 170 171 179 180 984 985 986 987 181
	64 162 173 963 964 965 966 967 968 164 969 970 971 972 973 974 975 174 166 167 168 169 175 176 177 178 976 977 978 979 980 981 982 983 170 171 179 180 984 985 986 987 181
	64 162 173 164 165 174 166 167 168 169 175 176 170 171 179 181
	64 162 173 164 165 174 166 167 168 169 175 176 177 178 976 977 170 171 179 180 984 181
	64 162 173 963 964 965 966 967 968 164 969 970 971 972 973 974 975 174 166 167 168 169 175 176 170 171 179 181
	64 162 173 963 964 965 966 967 968 164 969 970 971 972 973 974 975 174 166 167 168 169 175 176 177 178 976 977 170 171 179 180 984 181
	64 162 173 164 165 174 166 167 168 169 175 176 177 178 976 977 978 979 980 981 982 983 988 989 170 171 179 180 984 985 986 987 990 181
	64 162 173 963 964 965 966 967 968 164 969 970 971 972 973 974 975 174 166 167 168 169 175 176 177 178 976 977 978 979 980 981 982 983 988 989 170 171 179 180 984 985 986 987 990 181
	64 991 992 993 994 995 996 997 998 999 1000 1001 1002 1003 1004 1005 1006 166 167 168 169 1007 1008 172 458 1009
	64 991 992 993 994 995 996 997 998 999 1000 1001 1002 1003 1004 1005 1006 166 167 168 169 175 176 177 178 1007 1008 1010 1011 172 458 1009
	64 991 992 993 994 995 996 997 998 999 1000 1001 1002 1003 1004 1005 1006 166 167 168 169 175 176 1007 1008 1010 172 458 1009
	64 991 992 993 994 995 996 997 998 999 1000 1001 1002 1003 1004 1005 1006 166 167 168 169 175 176 177 178 976 977 1007 1008 1010 1011 1012 172 458 1009
	64 991 992 993 994 995 996 997 998 999 1000 1001 1002 1003 1004 1005 1006 166 167 168 169 1007 1008 172 458
	64 991 992 993 994 995 996 997 998 999 1000 1001 1002 1003 1004 1005 1006 166 167 168 169 1013 1014 172 458 1015 1016
	64 991 992 993 994 995 996 997 998 999 1000 1001 1002 1003 1004 1005 1006 166 167 168 169 175 176 1013 1014 1017 172 458 1015 1016 1018
	64 991 992 993 994 995 996 997 1019 999 1000 1001 1002 1003 1004 1005 1006 166 167 168 169 1013 1014 172 458 1015 1016
	64 991 992 993 994 995 996 997 1019 999 1000 1001 1002 1003 1004 1005 1006 166 167 168 169 175 176 1013 1014 1017 172 458 1015 1016 1018
	64 162 163 164 165 1020 1021 1022 1023 1024 166 167 168 169 1025 1026 172
	64 162 163 963 964 965 966 967 968 164 969 970 971 972 973 974 975 1020 1021 1022 1027 1028 1029 1030 1031 1032 1023 1033 1034 1035 1036 1037 1038 1039 166 167 168 169 1025 1026 172
	64 162 163 963 964 965 966 967 968 164 969 970 971 972 973 974 975 1020 1021 1022 1027 1028 1029 1030 1031 1032 1023 1033 1034 1035 1036 1037 1038 1039 166 167 168 169 175 176 177 178 1025 1026 1040 1041 172
	64 162 163 164 165 1020 1021 1022 1023 1024 166 167 168 169 175 176 177 178 1025 1026 1040 1041 172
	64 162 163 164 165 1020 1021 1022 1023 1024 166 167 168 169 175 176 1025 1026 1040 172
	64 162 163 963 964 965 966 967 968 164 969 970 971 972 973 974 975 1020 1021 1022 1027 1028 1029 1030 1031 1032 1023 1033 1034 1035 1036 1037 1038 1039 166 167 168 169 175 176 1025 1026 1040 172
	64 162 163 963 964 965 966 967 968 164 969 970 971 972 973 974 975 1020 1021 1022 1027 1028 1029 1030 1031 1032 1023 1033 1034 1035 1036 1037 1038 1039 166 167 168 169 175 176 177 178 976 977 1025 1026 1040 1041 1042 172
	64 162 163 164 165 1020 1021 1022 1023 1024 166 167 168 169 175 176 177 178 976 977 1025 1026 1040 1041 1042 172
	64 991 992 993 994 995 996 997 998 999 1000 1001 1002 1003 1004 1005 1006 166 167 168 169 175 176 177 178 1007 1008 1010 1011 172 458
	64 991 992 993 994 995 996 997 998 999 1000 1001 1002 1003 1004 1005 1006 166 167 168 169 175 176 1007 1008 1010 172 458
	64 991 992 993 994 995 996 997 998 999 1000 1001 1002 1003 1004 1005 1006 166 167 168 169 175 176 177 178 976 977 1007 1008 1010 1011 1012 172 458
	64 991 992 993 994 995 996 997 1019 999 1000 1001 1002 1003 1004 1005 1006 166 167 168 169 175 176 177 178 1007 1008 1010 1011 172 458
	64 991 992 993 994 995 996 997 1019 999 1000 1001 1002 1003 1004 1005 1006 166 167 168 169 1007 1008 172 458
	64 991 992 993 994 995 996 997 1019 999 1000 1001 1002 1003 1004 1005 1006 166 167 168 169 175 176 1007 1008 1010 172 458
	64 991 992 993 994 995 996 997 1019 999 1000 1001 1002 1003 1004 1005 1006 166 167 168 169 175 176 177 178 976 977 1007 1008 1010 1011 1012 172 458
	64 205 206 1043 422 423 1044 1045
	64 1046 182 183 1047 1048 187 189 272
	64 197 182 1049 213 1050 1051 199 200 1052 1053
	64 205 206 207 208 1054 1055 1056 1057 209 210 211 212 213
	64 205 206 209 210 211 212 213
	64 197 182 1058 1059 204
	64 1060 182 199 1061 204
	64 1062 1063 1064 1065 204
	64 205 206 207 208 1054 1055 1056 1057 1043 422 423 1066
	64 205 206 1043 422 423 1066
	64 205 206 207 208 1043 422 423 1066
	64 223 224 219 1067 221
	64 217 218 219 1067 221
	64 217 218 1068 1067 1069 222
	64 1060 182 199 200 1070
	64 205 206 1043 1071 1072 1073 1074
	64 205 206 1043 422 1075 1076 1077
	64 205 206 1043 422 423 1044 1078 1076 1077
	64 205 206 1043 1071 1079 1080 1081 1073 1074 1082 1083
	64 205 206 1043 422 423 1044 1084 1085 1086 1087 1088 1076 1077
	64 205 206 1043 1071 1079 1080 1089 1090 1091 1092 1093 1073 1074 1082 1083 1094 1095 1096 1097
	193 231 232 233 234 235 236 237 238 239 240 241 242 243 244 245 246 196 247 251 252 1098 249 250
	64 205 206 207 208 1043 422 423 1044 1045
	64 205 206 207 208 1054 1055 1056 1057 1043 422 423 1044 1084 1085 1086 1087 1099
	64 205 206 1043 422 1100
	64 197 182 213 1101 1102 199 1103 1053
	64 217 218 219 225 221
	64 1104 1105 1106 1107
	64 1108 1109 1110 187 266 199 267
	64 197 182 1111 1112 287
	64 197 182 199 1112 287
	64 197 182 258 1113 199 1114
	64 197 182 1049 213 1115 1051 199 200 1052 1053
	64 197 182 1049 213 1116 1051 1117 200 1052 1053
	64 197 182 1049 213 1050 1051 1117 200 1052 1053
	64 1046 182 187 189 272
	64 1118 1119 258 452
	64 1120 1121 1122 1123 1124 1125
	64 1120 1121 1126 1125
	64 197 1127 182 1128 386
	64 197 182 1129 266 199 267
	64 197 182 1130 1131 839
	64 197 182 1132 266 199 267
	64 205 206 209 210 211 1133
	64 205 206 207 208 209 210 211 1133
	64 205 206 207 208 1054 1055 1056 1057 209 210 211 1133
	64 189 272 187 271 270 269 268 182 197
	286 287 288 289 290 291 292 293 1134
	286 287 288 289 290 291 292 293 1135
	286 287 649 290 293 295 296 297 298 299 300 301 302 303 304 305 306 307 308 309 310 311 312 313 1136 1137 1138
	64 321 326 327 328 329 330 331 332 1139 1140 1141 172 1142 337
	64 321 326 327 328 329 330 331 332 341 342 344 345 346 347 172 337
	64 1143 331 341 342 1144 1145 344 345 346 347 172
	64 321 349 331 332 341 342 344 345 346 347 1146
	64 350 97 351 352 1147 1148 81
	64 350 97 351 352 1147 1148 1149 1150 1151 1152 81
	64 97 1153 1154 1155 1156 1157 1158
	64 97 1153 1154 1155 1159 1160 1161 1162 1163 1157 1158
	64 97 1153 1154 1164 1165 1166 1167 1168 1169 1155 1159 1160 1161 1162 1170 1171 1172 1157 1158
	64 41 42 43 44 1173 1174 1175 1176
	64 41 42 43 44 45 1177 1178 1179 1173 1174 1175 1180 1181 1182 1183 1184
	64 41 42 1185 1186 1187 1188 1189 1190 43 44 45 1177 1178 1179 1191 1192 1173 1174 1193 1194 1195 1196 1197 1198 1175 1180 1181 1182 1183 1199 1200 1201
	64 422 423 1044 1202 205 206 207 208 1043
	64 422 423 1044 1084 1085 1086 1087 1203 205 206 207 208 1054 1055 1056 1057 1043
	64 422 1204 1205 1206 1207 1208 1209 1210 423 1044 1084 1085 1086 1087 1211 1212 205 206 1213 1214 1215 1216 1217 1218 207 208 1054 1055 1056 1057 1219 1220 1043
	64 1221 1222 1223 1224 1225 1226 1227 1228 1229 1230
	64 1221 1222 1231 1232 1223 1224 1233 1234 1225 1226 1227 1228 1235 1236 1237 1238 1229 1230 1239 1240
	64 1221 1222 1231 1232 1241 1242 1243 1244 1223 1224 1233 1234 1245 1246 1247 1248 1225 1226 1249 1250 1251 1252 1253 1254 1227 1228 1235 1236 1237 1238 1255 1256 1229 1230 1239 1240 1257 1258 1259 1260
	64 359 80 351 352 1147 1148 81
	64 359 80 351 352 1147 1148 1149 1150 1151 1152 81
	64 1261 1262 1263 1264 1265 97 1266 1267 82
	64 1268 97 1269 1270 1271 1272 1273 1274 82
	64 1275 97 1276 1277 1278 1279 1280 1281 82
	64 1275 97 1276 1282 1271 1283 1284 1281 82
	64 1268 97 1269 1285 1278 1272 1286 1274 82
	64 1287 97 1269 1288 1278 1289 1286 1290 82
	64 1291 97 1292 1270 1271 1283 1273 1281 82
	64 1293 97 1269 1288 1294 1289 1286 1274 82
	64 1295 97 1269 1296 1297 1272 1273 1274 82
	64 1298 97 1299 1288 1271 1279 1273 1300 82
	64 1301 97 1269 1302 1278 1303 1286 1274 82
	64 1304 97 1276 1296 1297 1283 1305 1281 82
	64 1295 97 1269 1288 1306 1272 1273 1281 82
	64 1307 97 1308 1296 1278 1309 1273 1281 82
	64 1307 97 1310 1288 1271 1311 1286 1274 82
	64 1312 97 1269 1313 1278 1279 1273 1314 82
	64 1315 97 1269 1288 1278 1289 1305 1281 82
	64 1316 97 1276 1296 1271 1283 1317 1318 82
	64 1319 97 1276 1277 1306 1279 1273 1281 82
	64 1320 97 1269 1296 1321 1283 1322 1274 82
	64 1307 97 1323 1296 1271 1324 1273 1274 82
	64 1325 1326 1327 187 1328 272
	64 1329 1330 1331 1332 187 1333 272
	64 197 182 187 189 1334
	64 1335 1336 1337 1338 1339 1340
	64 197 182 384 1328 272
	64 1341 182 1342 189 272
	64 1046 182 187 189 1343
	64 375 182 376 377 378 1344 391
	64 1345 1346 182 1347 1348
	64 1349 182 187 189 272
	64 197 182 383 1350 386 388
	64 409 410 1327 1351 1342 1328 272
	64 1352 182 187 189 272
	64 1046 1353 187 189 272
	64 197 182 187 189 272
	64 375 389 1354 376 377 378 380
	64 197 1355 1356 1357 1358 1359 1360 1361
	64 1362 182 376 377 378 1344 1363
	64 1364 182 417 418 199 267
	64 258 385 393 394 395 396 386 401
	64 258 385 393 394 386 401
	64 197 1365 1357 1333 1360 1361
	64 187 189 402 394 272
	64 187 189 402 394 403 396 272
	64 197 182 1366 1367 272
	64 197 182 384 385 1368 272
	64 197 1369 1132 266 199 267
	64 420 421 1370 384 334 335 425 426 272
	64 420 421 422 423 424 384 334 335 272
	64 420 421 1370 384 334 335 425 426 1371 1372 1373 1374 272
	64 420 421 1370 384 334 335 272
	64 420 421 422 423 424 384 334 335 425 426 1371 1372 1373 1374 272
	64 420 421 422 423 1044 1084 1085 1086 1375 384 334 335 272
	64 420 421 422 423 1044 1084 1085 1086 1375 384 334 335 425 426 1371 1372 1373 1374 272
	64 420 421 422 423 1044 1084 1085 1086 1375 384 334 335 425 426 272
	64 1376 1377 1378 1379 1380 97
	64 1381 1382 1383 1384 1385 1386 458
	64 197 182 258 268 385 452
	64 1387 1388 1389 1390 1391 1392 1393 1394 1395 1396 1397 1398 1399 1400 1401 1402 1403 1404 1405 1406 1407 1408 1409 1410 1411 1412 258
	64 258 1412 1411 1410 1409 1408 1407 1406 1405 1404 1403 1402 1401 1400 1399 1398 1397 1396 1395 1394 1393 1392 1391 1390 1389 1388 1387
	64 433 434 435 1413 71 436
	64 453 1414 1415 1416 455 209 210 211 1417 458
	64 453 1414 1415 1416 1418 1419 1420 1421 455 209 210 211 1417 458
	64 453 1414 455 209 210 211 1417 458
	64 1422 1423 258 1424 1425 1426 1427
	64 1381 1382 1428 1385 1386 458
	64 1429 1430 1431 1432 386 1433
	64 1434 1435 258 1113 199 200
	64 438 213 1106 1436 1437
	64 453 1414 1438 1439 1440 1441
	64 197 182 258 1442 199 1114
	64 1443 1444 1445 1058 1446 458
	64 1447 1448 1449 1450 455 1451 1452 1453 1454 1455
	64 1456 1457 1458 1459 455 1460 1452 1453 1454 1455 1461 1462 1463 1464
	64 1465 1466 1467 1468 455 1469 1452 1453 1454 1455 1461 1462 1463 1464 1470 1471 1472 1473 1474 1475 1476 1477
	64 1478 1378 1479 455 1480 458
	286 465 466 467 468 290 1481 1482 1065 1483 1484 472 473
	286 465 466 467 468 290 1481 1485 471 472 1486
	286 465 466 467 468 290 1481 1487 471 472 473
	64 474 1488 476 477 1489 1490 1491 1492
	64 474 1488 476 477 1489 1493 1491 1492 1494 1495 1496 1497 1498 1499 1500 1501
	64 474 1488 476 1502 1489 1503 1491 1504 1494 1505 1496 1506 1498 1507 1500 1508
	64 474 1509 476 1502 1489 1493 1491 1492 1494 1495 1496 1497 1498 1499 1500 1501
	64 474 1509 476 477 1489 1503 1491 1492 1494 1495 1496 1497 1498 1499 1500 1501
	64 474 1509 476 477 1489 1493 1491 1504 1494 1495 1496 1497 1498 1499 1500 1501
	64 474 1509 476 477 1489 1493 1491 1492 1494 1505 1496 1497 1498 1499 1500 1501
	64 474 1509 476 477 1489 1493 1491 1492 1494 1495 1496 1506 1498 1499 1500 1501
	64 474 1509 476 477 1489 1493 1491 1492 1494 1495 1496 1497 1498 1507 1500 1501
	64 474 1509 476 477 1489 1493 1491 1492 1494 1495 1496 1497 1498 1499 1500 1508
	64 1510 480 481 491 492 493 494 495 496 497 498
	64 1511 1512 480 481 1513 1514 1515
	64 1516 543 480 514 1517 1518 1519
	64 1520 1521 480 514 1522 1523 1524 1525
	64 1526 1527 480 514 499 500 1528
	64 1529 543 480 514 1530
	64 1531 1532 1533 480 514 547
	64 542 1534 480 514 1535 521
	64 1536 1537 1538 480 514 1539 521
	64 1540 480 514 1541 1542 1543 521 1544
	64 1516 1545 480 514 1546
	64 480 514 1547 1548 1549 1550
	64 542 1545 480 514 1551 1552
	64 1553 1554 1555 480 514 1556 547
	64 537 480 514 538 1557 540 1558
	64 1559 1560 1561 480 514 1562 1563
	64 1564 480 514 1565 1566 1567 518
	64 1568 480 514 499 500 1569
	64 1570 480 514 1571 1572
	64 1573 480 514 1574 1575 1576 1577
	64 542 1545 480 514 1578 1579
	64 1580 543 1555 480 514 1556 1581 1582
	64 1583 543 1555 480 514 1584 1585
	64 1583 543 1555 480 514 1584 1586
	64 1587 543 1588 1555 480 514 1589 547
	64 1590 480 514 1591 500 1528
	64 1592 480 514 499 1593 1594 500 1528
	64 1595 1596 1597 480 514 1598 500 1528
	64 480 514 1599 1600 521 1544
	64 1568 480 514 499 500 1601
	64 1568 480 514 499 500 1528
	64 1602 1603 1604 1597 480 514 499 500 1528
	64 1583 543 1555 480 514 1605 1586 1606
	64 1607 549 550 1608 1609 1610 555
	64 1611 549 550 1612 1613 1614
	64 1615 549 550 1616 1617
	64 1618 549 550 1610 1619
	64 1620 549 550 1621 1622 1609 1610 555
	64 1623 549 550 1624 1625
	64 1623 549 550 1624 1626
	64 1627 549 550 1628 1629
	64 1630 1631 549 550 1628 1629
	64 1630 1632 549 550 1628 1629
	64 1633 1634 549 550 1635 1636
	64 548 549 550 1637 1609 1638 1639 555
	64 1640 549 550 1609 1610 555
	64 1641 1642 1643
	64 1644 1645 1646 1647 1648 1649 1650 1651 1652 1653 1654 1655 1656 1657 1658 1659 1660 1661 1662 1663 1664
	64 1665 748 1666
	64 1667 1668 571 579 1669
	64 1670 559 560 561 562 563 564
	64 1665 748 1671 1672
	64 1665 748 571 579 1673 1674
	64 1665 748 571 579 580 1673 1675
	64 1676 571 579 1677 1678
	64 1679 1680 571 572 1681
	64 1682 1683 1684
	64 1685 1686 1687
	64 1688 578 1689 1690
	64 1691 1692 1693 571 572 1694
	64 1695 1696 1697
	64 1698 1699 1700 1701 1702
	64 1698 1699 1700 1703 1704 1705 1706 1702
	64 1698 1699 1700 1703 1707 1708 1709 1710 1711 1712 1704 1705 1713 1714 1715 1716 1717 1718 1719 1702
	64 1720 1721 1722 587 1723 589 590
	64 1720 1721 1722 587 1724 589 590
	64 1720 1722 587 588 589 590
	64 596 1725 599 1726 1727 1728 602
	64 596 1725 599 1726 1727 1728 1729
	64 596 1725 599 1730 1727 1728 602
	64 596 1725 599 1730 1727 1728 1729
	64 1731 1732 1733 1734 1735
	64 625 1736 1737 1738
	64 625 1739 1740 1741 629
	64 1742 1743 1744 1745
	64 1746 104 1747 1748 1749
	64 625 1750 1751 1752 1753
	64 1754 1755 1756 1757 1758 1741
	64 1759 1760 1755 1756 1757 1758 1741
	64 1761 1762 1763
	64 1764 1765
	64 1754 1766 1767 1740 1741
	64 1620 1768 1767 1740 1741
	64 1620 1768 1767 1740 628 1769 1770
	64 1771 1772 1753
	64 1773 104 1747 1748 1749
	64 1774 1732 1733 1734 1735
	64 1775 1776 1753 1777 1778
	286 32 1779 1780 290 46 1781 1782 49
	286 287 649 650 290 663 652
	286 287 704 649 1783 290 663 652
	286 644 459 287 645 290 1784 448 1785
	286 644 459 287 1786 290 663 1787
	286 644 459 287 1786 290 663 1788 1789
	286 644 459 287 1786 290 663 1790
	286 644 459 287 645 290 1784 291
	286 32 1791 1792 290 1793 1794
	286 287 649 290 704 651 1795
	286 287 1796 1797 746 1798 290 1799 1157
	286 287 649 290 1800 1801 291
	286 287 649 290 651 291
	286 287 1802 1803 290 663 1804
	286 644 459 1805 290 1806
	286 1807 1808 1809 290 1810 1811 1812
	286 1807 1808 1809 290 1811 1812
	64 1813 1814 1815 1816
	69 32 680 72 681 1817 1818
	69 32 680 72 1819 1817
	69 1820 1821 1822 1823 462 72 1824 1825
	64 710 711 712 717 718 719 714 715
	730 731 732 1826 734 736
	730 731 732 32 1827 1828 1829 734 735 736
	730 32 1830 732 735 1826 734 736
	730 32 1830 732 1826 734 735 736
	741 742 1831 1832 744 745 736
	741 32 1833 1834 1835 745 735 736
	741 32 590 1836 745 1837 1838
	741 32 1839 743 1840 745 735 736
	741 32 1841 1842 1843 745 735 736
	741 32 1844 1845 745 735 736
	741 32 739 1846 745 735 1847
	730 737 738 732 1826 734 736
	69 752 753 754 755 756 757 765 72 1848 761 704 762
	69 32 808 809 810 811 812 813 814 815 816 817 818 819 820 821 822 823 1849 825 826 827 828 829 830 831 832 833 834 835 836 837 838 839 840 841 842 72 843 844
	69 32 808 809 810 811 812 813 814 815 816 817 818 819 820 821 822 823 1850 825 826 827 828 829 830 831 832 833 834 835 836 837 838 839 840 841 842 72 843 844
	69 32 808 809 810 811 812 813 814 815 816 817 818 819 820 821 822 823 1851 825 826 827 828 829 830 831 832 833 834 835 836 837 838 839 840 841 842 72 843 844
	69 32 808 809 810 811 812 813 814 815 816 817 818 819 820 821 822 823 1852 825 826 827 828 829 830 831 832 833 834 835 836 837 838 839 840 841 842 72 843 844
	69 32 808 809 810 811 812 813 814 815 816 817 818 819 820 821 822 823 1853 825 826 827 828 829 830 831 832 833 834 835 836 837 838 839 840 841 842 72 843 844
	69 32 808 809 810 811 812 813 814 815 816 817 818 819 820 821 822 823 1854 825 826 827 828 829 830 831 832 833 834 835 836 837 838 839 840 841 842 72 843 844
	69 32 808 809 810 811 812 813 814 815 816 817 818 819 820 821 822 823 1855 825 826 827 828 829 830 831 832 833 834 835 836 837 838 839 840 841 842 72 843 844
	69 32 808 809 810 811 812 813 814 815 816 817 818 819 820 821 822 823 1856 825 826 827 828 829 830 831 832 833 834 835 836 837 838 839 840 841 842 72 843 844
	69 32 808 809 810 811 812 813 814 815 816 817 818 819 820 821 822 823 1857 825 826 827 828 829 830 831 832 833 834 835 836 837 838 839 840 841 842 72 843 844
	69 32 808 809 810 811 812 813 814 815 816 817 818 819 820 821 822 823 1858 825 826 827 828 829 830 831 832 833 834 835 836 837 838 839 840 841 842 72 843 844
	64 867 868 872 877 871 287
	64 867 868 873 878 871 287
	64 867 868 874 879 871 287
	64 867 868 875 880 871 287
	64 867 868 876 881 871 287
	0 1 2 4 1859 6 8 1860 1861 1862 1863 1864 1865 1866 1867 1868 1869 1870 1871 1872 1873 1874 1875 1876 1877 1878 1879
	286 287 1880 649 1881 290 293 295 1882 1883
	64 867 1884 1885 1886 287 1887
	286 459 638 290 1888
	286 665 1889 290 663
	286 665 1889 290 1890
	64 1891 1892 1893
	64 867 1884 1894 287
	286 287 649 290 663 1136 1895
	286 287 32 1896 290 663 291
	286 287 32 1896 290 663 291 1897
	286 287 649 290 663 1897
	286 287 649 290 663
	286 287 1898 1899 290 1793
	64 1900 1901 1902
	64 1903 1904
	286 287 1880 649 1881 290 293 295 1905 291 1883
	64 1665 748 1906 1907
	64 1900 1908 1902 1909
	286 650 290 1910
	286 287 649 290 1911 1912 291
	286 287 649 290 1911 1912 291 1897
	286 287 1880 1913 1914 590 1915 1916 290 293 1917 1918 1919
	286 287 649 290 663 1912 1920 1897
	286 287 649 290 663 1912 1920
	286 287 649 290 663 1921 1895
	286 287 649 290 663 1893 1787
	286 287 649 290 663 1893 1787 1897
	286 287 649 290 663 1893 1790
	286 287 649 290 663 1893 1790 1897
	64 1922 274 1923 276 319
	286 287 649 290 293 1924 1925 1926 1927 1928 1929
	286 287 1880 1913 1930 1931 290 293 1932 1917 1918 1883
	64 1839 1933 1832 1934 1935
	286 287 649 290 1936 1937 1938 291 1897
	286 287 649 290 1936 1937 1938 291
	286 287 649 290 1939 1940 291 1897
	286 287 649 290 1939 1940 291
	286 287 649 290 1941 1942 291 1897
	286 287 649 290 1941 1942 291
	286 287 1943 1944 290 663 291
	286 287 1943 1944 290 663 291 1897
	286 698 1945 290 704 1946 1947
	64 1948 1949 1950 590
	64 1839 1933 1934 1687
	286 287 649 290 293 1924 1951 1952 1953 1954 1955
	286 287 649 290 663 1893 1788 1789
	286 287 649 290 663 1893 1788 1789 1897
	286 287 649 290 293 295 1956 1957 1958 1959 1960 1924
	286 287 649 290 293 295 1961 1962 1686 1963
	286 287 649 290 293 295 1924 1964 1965 1966 1967
	286 287 1968 1969 290 293 295 1970 1971 1972 1686 1963
	286 287 649 290 293 295 1973 1972 1686 1974
	286 287 649 290 293 295 1975 1976 1977 1958 1959 1960 1924
	286 287 649 290 293 295 1961 1972 1686 1963
	286 287 649 290 293 295 1978 1972 1979 1974
	286 287 649 290 293 295 1978 1980 1686 1974 1981
	286 287 649 290 293 295 1978 1972 1686 1974
	286 287 649 290 293 295 1970
	286 287 649 290 293 295 1975 1982 1977 1958 1959 1960 1924
	286 287 1880 1913 1930 1931 290 293 295 1983 1984 1917 1918 1883
	286 287 649 290 293 295 1951 1962 1953 1985 1924
	286 287 649 290 293 295 1951 1962 1953 1954 1924
	286 287 1880 1913 1930 1931 290 293 295 1917 1918 1883
	286 287 649 290 293 295 1986 1987 1954 1924
	286 287 649 290 293 295 1988 1976 1977 1958 1959 1960 1924 1989 1990 1991
	286 287 649 290 293 295 1988 1976 1977 1958 1959 1960 1924 1992 1990 1991
	286 287 649 1993 290 1994 1995 291
	286 287 649 290 293 295 1996 1977 1958 1959 1960 1924
	286 287 649 290 293 295 1996 1977 1997 1998 1960 1924
	64 1999 2000 2001 2002 2003 2004
	64 2005 2006 2007
	64 2008 2009 2010 2011 2012 570
	69 2013 2014 2015 2016 82 72 2017 2018 2019
	69 2020 2021 2022 104 462 72 2023 844
	69 2020 2021 2022 104 462 72 2023 2024
	69 2014 2025 72 2017 2026 2019
	69 2014 2027 72 2017 2026 2019
	69 2014 2025 72 2017 2028 2019
	69 2014 2025 72 2017 2029 2019
	69 2014 2027 72 2017 2029 2019
	69 2014 2030 82 72 2017 2018 2019
	69 704 2031 2032 2033 2034 72 2017 2035 2036
	69 704 2037 2032 2033 2034 72 2017 2035 2036
	69 704 2031 2032 2033 2034 72 2017 2038 2036
	69 704 2031 2032 2033 2034 72 2017 2035 2039
	69 704 2037 2032 2033 2034 72 2017 2035 2039
	69 704 2031 2032 2033 2034 72 2017 2038 2040
	69 704 2027 2034 72 2041 2042 2043
	69 2044 704 2045 2046 2047 287 82 72 2048 2049 2050
	69 2044 704 2045 2046 2051 287 82 72 2048 2049 2050
	69 704 2052 2053 2054 2055 2056 2057
	69 704 2046 82 72 2048 2058 2059
	69 704 2046 82 72 2048 2058 2060
	69 704 2027 2034 72 2061 2019
	69 704 2027 2034 72 2061 2043
	69 704 2027 2034 72 2061 2062
	69 704 2063 2034 72 2064 2043
	69 704 2063 2034 72 2064 2019
	69 704 2065 2034 72 2017 860 2035 2066 2067 2068 386 2069
	69 704 2065 2034 72 2017 860 2035 2066 2070 2068 386 864
	69 704 2071 2072 922 2073 72 2074 2075 2076 2077 2078
	69 704 2079 82 72 2064 2080 2081 2082 2083
	69 704 2079 922 72 2064 2080 2081 2084 2085
	64 2086 2087 2088 2089 2090
	64 2091 2092 2087 2088 2089 2090
	64 2091 2093 2094 2095 2087 2088 2089 2090
	64 2091 2093 2094 2096 2097 2098 2099 2100 2087 2088 2089 2090
	64 2101 2102
	64 2103 480 481 1513 2104
	64 2105 2106 2107 2108 2109 2110 2111 2112 2113 480 481 2114
	64 480 481 226 227 228 2115 2116
	64 2103 480 481 1513 2117 2118
	64 2119 743 2120 2121 2122 2123
	64 2124 2125 2126 2127 512
	64 2128 2129 2130 2131 2132 2133 2134 2135 2136
	64 2137 2138 2139 2140 1904
	64 2141 2142 2143 2144 2145 2146
	64 2147 748
	64 2148 2149 2150 2151
	64 222 2152 2153
	64 2154 590
	64 2155 2156 2157 644
	64 2158 222 2159 2160 2161
	64 2162 2163 1893
	64 2164 2165 2166 116
	64 2167 2168 2169 2170 1779
	64 2167 2171 2170 1779
	64 2172 97
	64 702 2173 2174
	64 2175 2176
	64 702 2177 97
	64 702 2173 2178
	64 702 2179 2174 2180
	64 2181 2182 2183 2184 2185
	64 2181 2182 2186 2184 2185
	64 2187 2188
	64 2187 2189
	64 2187 2190
	64 2191 1776 97
	64 2192 2193 2194 97
	64 2195 2196 2197
	286 644 459 1805 290 646 647 648 590
	286 644 459 287 645 290 2198 2199 1785
	286 644 459 287 645 290 2200 448 1785
	64 2201 2202
	64 2203 287
	64 2204 2205 287 104
	64 2206 2207 678
	64 2208 2209 2210 2211 2212 2213
	64 2214 2215 2216
	31 32 2217 2218 2219 35 2220 2221 2222
	69 32 665 667 2223 2224 72 2225 2226 2227
	69 2228 2229 2230 2231 2232 72 2233 2234 2235
	64 2236 2237 2238 2239 2240 2241
	64 2242 743 2243 2244 590
	64 2245 743 2243 2244 590
	64 2242 1686 2243 2244 590
	64 2246 2247 2248 2249 2250 2251 2252 287 1924
	69 2253 2254 2255 2256 2257 849 2258 2259 72 2260 2261
	69 2262 2263 2264 2265 2266 72 2267 2268 704 762 2269
	64 2270 2131 2132 2133 2271 2134 2136 2130
	64 2272 2273 2274 2275
	64 2276 2277 2278 2279 2280 2281 2282
	2283 2284 2285 2286 2287 2288
	2283 2284 2285 2286 2287 2289
	64 2272 2290 2274 2291
	64 2292 2293 2294 2295
	64 2292 2293 2296 2295
	64 2292 2293 2297 2295
	64 2292 2293 2298 2295
	64 2292 2293 2299 2300 2296 2301
	64 2302 2303 2304 2305 2306 2307
	64 2302 2303 2304 2308 2306 2307
	64 2309 2310 2311 2312
	64 2313 2314 2315 2316 2317 2318 2319 2320 2321
	64 2322 2323 2324 2325 2326
	2327 2328 222 2329 2330 2331
	2327 2328 222 2329 2330 2332
	2327 2333 2334 2276 2329 2330
	2327 2335 2334 2276 2329 2330
	2327 2336 2334 2276 2329 2330
	2327 2337 2334 2276 2329 2330
	64 644 2338 863 2339 2340 2341
	64 644 863 2339 2340 2342 2343 2344
	64 644 2345 2339 2340 2346
	64 644 863 2339 2340 2347 2344
	69 32 680 2348 681 1817 1818
	69 32 680 2348 1819 1817
	69 32 680 2348 681 682 683 684
	69 32 680 2348 685 686 687
	64 2349 2350 2351 2352 2353 2354 2355 839
	64 2356 2357 2358 839
	64 2359 2360 839
	64 2359 2361 2362 839
	64 99 2363 688 692 690 691 222
	64 32 2364 2365
	64 2366 2367 2368
	69 32 2364 2365 72 858 2369
	64 2370 2360 839 2371 2372
	64 2370 2360 839 2351 2352 2353 2354 2355
	64 2373
	2283 2285 2284 2286 2374 2289
	2283 2285 2284 2286 2374 2288
	2283 2375 287 2374 2289 2376
	64 2377 2378 2379 2380
	64 2381 2382 2383 2384 2385 2386 2387
	64 2388 2389 2390 2391 2392 2393 2394 2395 2396 2397 2398 2399 2400 2401 2402 2403 2404 2405 2406 2407 2408
	64 2409 936 2410
	64 2409 2411 2410
	64 935 1720
	64 936 2412 2413
	2414 231 232 233 234 2415 247 248 249 250
	2414 231 232 233 234 235 236 237 238 2415 247 251 252 1098 249 250
	2414 231 232 233 234 235 236 237 238 239 240 241 242 243 244 245 246 2415 247 251 252 253 254 255 256 257 249 250
	64 2416 2417
	64 2416 2418
	64 2419 1841
	2420 287 649 2421 663 291
	2420 287 649 2421 291 293 295 296 297 298 299 300 301 302 303 304 305 306 307 308 309 310 311 312 313
	2420 287 649 2421 2422 2423 2424 2425 2426 2427 2428 2429 1942 2430 2431 2432 2433 2434 2435 2436 2437 2438 2439 2440 2441 2442 2443 2444 2445 2446 1065
	2420 287 649 2421 2422 2423 2424 2425 1942 2430 2431 2432 2433 2434 2435 2436 2437 2438 2439 2440 2441 2442 2443 2444 2445 2446 1065
	2420 287 649 2421 2422 2423 2424 2425 2426 2427 2428 2429 1942 2430 2431 2432 2433 2434 2435 2436 2437 2447 1065
	64 2448 2449
	64 2450 590 1841
	64 2451 1841
	64 2452 2453 2454 2455 2456 2457 2458 2459
	64 2460 1934 1839 1933 1832 2461 2462 2463 104
	2414 2464 2465 2466 2467 2468 2469
	64 1687 1839 2470
	64 2471 2472 2473
	64 2474 2475 2476 2473
	64 2477 743
	64 344 345 2478 2479 341 346 342 347 2480 2481 2482 2483 172 321 322 2484 328 2485 2486 2487 2488 2489 2490 2491 2492 2493 2494 2495 2496
	64 344 345 341 346 342 347 172 321 322 2484 328 2485 2486 2487 2488 2489 2490 2491 2492 2493 2494 2495 2496
	64 344 345 2478 2479 2497 2498 2499 2500 341 346 342 347 2480 2481 2482 2483 2501 2502 2503 2504 2505 2506 2507 2508 172 321 322 2484 2509
	64 344 345 2478 2479 341 346 342 347 2480 2481 2482 2483 172 321 322 2484 2509
	64 344 345 2478 2479 2497 2498 2499 2500 341 346 342 347 2480 2481 2482 2483 2501 2502 2503 2504 2505 2506 2507 2508 172 321 322 2484 328 2485 2486 2487 2488 2489 2490 2491 2492 2493 2494 2495 2496
	64 344 345 341 346 342 347 172 321 322 2484 2509
	2510 2511 2512 2513 2514 2515 344 345 341 346 342 347 172 2516
	64 2517 1119 452 258 2518 2519
	64 205 206 181 162 173 164 165 174
	64 197 182 2520 386
	64 197 182 1347 388
	64 1942 2521 2522 2523
	64 197 182 1380 383
	64 197 182 2524 2525 2526
	64 1341 182 2527 189 2528
	64 197 182 2529 1411 2530 174
	64 197 182 2531 97 2532
	64 2533 2534 531 2535 533 534 2536 2537
	64 2533 2538 531 2535 533 534 2536 2537
	64 197 182 2539 2540
	64 197 182 2541 2542 2543
	64 201 182 2544 2545 2546 2547
	64 1060 182 2544 2545 2546 2547
	64 197 2548 1333 2549 2550 1360 1361
	64 393 394 199 267 1132 266
	64 2551 2552 199 2553 2554
	64 2555 2556 2557 2558 2559 1073 2560 2561 1074 2562 2563 1082 1333 2564 213
	64 2555 2556 2557 2558 2559 1073 1333 2564 213
	64 2555 2556 2557 2558 2559 1073 2560 2561 1074 2562 2563 1082 2565 2566 1083 2567 2568 1094 2569 2570 1095 2571 2572 1096 1333 2564 213
	64 2573 2574 2575 2576 2577 258 2578
	64 1427 2575 1423 2579 1424 258
	64 2580 1105 2581 438 1106
	64 2582 1436 213 437 2583
	64 1950 2584 2585 1948 590 448
	2420 459 638 2421 2586 2587 2588 2589
	64 197 2590 2543 182 2591
	64 197 2592 2543 182 2591
	64 197 2590 2543 2593 2594
	64 197 2590 2543 2593 2595
	64 197 2592 2543 2593 2595
	64 197 2590 2543 2593 2596
	64 2597 2598 199 2599 2600 2601 2602 150
	64 2603 2604 199 267 1130 839
	64 2605 2606 2607 837 1344 2608 150
	64 2609 2610 199 2599 437
	64 2611 2612 199 267 2613 2614 2601 2615 2616 839
	64 2617 2618 2619 2620 2621 2622 2623 2624
	64 2625 2626 2627 2628 2629 2630 2631 2632
	64 197 2633 199 267 1132 2634
	2414 231 232 233 234 235 236 2415 247 251 2635 249 250
	2414 231 232 233 234 235 236 2415 247 251 2635 249 250 2636 2637
	2414 231 232 233 234 235 236 2415 247 251 2635 249 250 2636 2637 2638 2639 2640 2641
	64 1329 2642 1330 2643 2644 2645
	64 409 182 2646 1333 803
	2420 459 638 2421 2647 2587 2588 2648
	64 409 2649 2650 1328 1327 272 187
	64 2651 2652 2653 2654 2655 2656 2657
	64 2651 2652 2653 2654 2658 2659 2656 2660 2661
	64 2662 2663 2664 2665 2666 388
	64 2662 2663 2667 2665 2668
	64 351 352 1147 1148 2669 359 80
	64 2670 2671 2672 2673 2674 2675 82
	64 1157 2676 2677 150
	64 1157 2678 2679 150
	64 1157 2678 2680 150 702
	64 1157 2678 2681 150 2682 2683 702
	64 1157 2678 910 150
	64 1157 2678 2684 150 2685
	64 1157 2686 2687 150 2688 2689
	64 393 394 395 396 397 398 399 400 199 267 1132 266
	64 393 394 395 396 199 267 1132 266
	64 197 1119 385 452 258
	64 1432 1430 2690 1433 386
	64 2691 1378 2692 455 1451 1452 1453 1454 1455
	64 2693 1378 2694 455 1469 1452 1453 1454 1455 1461 1462 1463 1464 1470 1471 1472 1473 1474 1475 1476 1477
	64 2695 1378 2696 455 1460 1452 1453 1454 1455 1461 1462 1463 1464
	64 2697 2698 386 258
	64 2699 2700 455 1386 1441
	64 197 2701 268 2702 452 258
	64 197 182 2703 2702 452 258
	64 2704 182 268 2702 452 258
	64 1478 2705 2706 431 97
	64 1478 1378 2707 431 97
	64 2708 2709 2710 2711 2712 2713 80
	64 2714 428 429 430 2715 431 80
	2420 2651 2716 2717 2421 2718 2719 2720
	2420 32 39 2421 2721 2722 10
	2420 32 39 882 2421 46 49
	2414 2723 2724 2467 2725 2726
	64 505 2727 2728 2729 2730 2731 2732
	64 478 480 481 2733 2734
	64 478 480 481 2735 1528
	64 2736 2737 2738 2739 2740 2741 2742 2743 2744 2745 2746 2747 2748 2749 2750 2751 2752 2753 2754 2755 2756 2757 2758 2759 2760 2761 2762 2763 2764 2765 2766 2767 2768 2769 2770 2771 2772 2773 2774 2775 2776 2777
	64 2778 2779 2780 2781 2782 2783 2784 2785 2651 2786 2787
	64 2788 2789 2790 2791 2792
	64 2793 2794 2795 281
	64 2796 2778 2797 2798 2799 2800 2785 2651 2801
	64 2802 2803 2804 2805 2806 2807 2808
	64 2809 2810 2811 2792
	64 2812 2813 2814 2815 644
	64 2793 2794 2816 281
	64 2817 2818 2819 2820 2821
	64 2822 2790 2823 667
	64 2788 2789 2824 2825 2826 2792
	64 222 2827 2828 2829
	64 2830 2831 2832 2833 590
	64 2812 2834 2813 2814 2835 644
	64 2830 2832 2836 590
	64 2830 2837 587 2838 2839 590
	64 609 587 2838 2839 590
	64 2840 2841
	64 2842 2843 2844 2845 2338 1561
	2420 32 1791 1792 2421 1793
	64 2846 2847 2848 2849
	64 287 2850
	64 287 2204 2851
	64 287 2204 2852
	64 2853 2854 2855
	286 287 649 290 2856 1924 2857 2858 2859 2860
	2420 287 288 289 2421 291 292 293 295 296 297 298 299 300 301 302 303 304 305 306 307 308 309 310 311 312 313 2861
	2420 287 288 289 2421 291 292 293 295 296 297 298 299 300 301 302 303 304 305 306 307 308 309 310 311 312 313 2862
	64 2863 2864 2865 2866 2867 2868 2869 2870 2871 2872 2873 2874 2875 2876 2877 2878
	64 2863 2864 2865 2866 2867 2868 2869 2870 2871 2872 2873 2874 2875 2876 2877 2878 2879 2880 2881 2882 2883 2884 2885 2886 2887 2888 2889 2890 2891 2892 2893 2894
	64 2863 2864 2865 2866 2867 2868 2869 2870
	64 2863 2864 2865 2866
	64 2087 2088 2895 2090
	64 2087 2896 2089 2090
	64 2087 2088 2089 2090
	64 2087 2088 2089 2897
	64 2898 2899 2900 2901 2902 644 2903
	64 2904 2905 2906 2907 274
	64 2908 2909 2910 2911 2912 2913 2914 2915
	64 2916 2917 2918 2919 2920 2921 2922 281 2923
	64 2908 2909 2910 2924 2912 2913 2914 2915
	64 2925 2926 2927 2928 2929 2930 570
	64 2931 2932 2933 2934
	64 2931 2932 2935 2934
	64 2936 2937 2938 222
	64 1687 2939
	64 2104 2384 2940
	64 2104 2384 2941
	64 2942 2943 2944 2941 222
	64 2945 2384 2941
	2327 2946 2728 2729 2947 2948 2949 2950 2951
	64 2952 2953 2954 2955 2956 2957 2958 2959 2960
	64 2952 2953 2954 2955 2956 2957 2958 2959 2961 2962 2963 2964 2965 2966 2967 2968 2969
	2420 287 649 2421 293 295 296 297 298 299 300 1136 1137 2970
	2420 287 649 2421 293 295 296 297 298 299 1136 1137 2970
	2420 287 649 2421 293 1924 2971 2972 2973 2974 2975 2976 2977 2978 2979 2980 2981
	2420 287 649 2421 293 1924 2971 2972 2973 2974 2975 2976 2977 2982 2983
	2420 287 649 2421 293 1924 2971 2972 2973 2974 2975 2976 2977 2978 2979 2984 2985 2986 2987
	2420 287 649 2421 2422 2423 2424 2425 1942 2430 2431 2432 2433 2434 2435 2436 2437 2447 1065
	2988 2989 2990 2991 2992 2993 2994 2995 2996 2198
	2988 2997 128 2998 2993 590 2999 3000 3001
	64 3002 3003 2431 2432 2433 2434 2435 2436 2437 2438 2439 2440 2441 2442 2443 2444 2445 3004
	64 3002 3003 2431 2432 2433 2434 2435 2436 2437 3005
	64 3002 3003 2431 2432 2433 3006
	64 3007 3008 3009 3010 3011 3012 3013 3014 3015 3016 3017 3018 3019 3020 3021 3022 3023
	64 3024 3008 3009 3010 3011 3012 3013 3014 3015 3016 3017 3018 3019 3020 3021 3025 3023 3026 3027 3028 3029 3030 3031 3032 3033 3034 3035 3036 3037 3038 3039 3040 3041
	64 205 206 207 208 1054 1055 1056 1057 1219 1220 1213 1214 1215 1216 1217 1218 3042 97
	64 205 3042 97
	64 3043 480 514 3044 3045 287 3046 3047 3048 3049
	64 3050 3043 480 514 3051 3052 3049
	64 478 480 481 499 1528
	64 505 2727 507 508 509
	64 3053 1665 748
	64 1690 3054 3055
	64 3056 3057 3058 3059 3060
	64 3061 3056 3062 3059
	64 3063 3064 3065 3066 3067 3068 3069 3070
	64 3071 3072 3073 3074 3075 3076
	64 2173 3077 3078 3079 3080 3081 3082 3083 3084 3085 3086 3087 3088 3089 3090 3091 3092 3093
	64 3094 3095 459
	64 3096 3097 3098 480 481 2991 3099 3100 3101 3102
	286 3103 3104 64 3105 2846 187 3106 3107
	64 639 643 480 481
	64 480 481 3108 3109 3110 3111 3112 3113 3114 3115 3116 3117
	64 480 481 3108 3109 3118 3119 3120 3121 3122 3123 3124 3125 3126 3127 3110 3128 3129 3130 3131 3132 3133 3134 3135 3136 3137 3111 3112 3113 3114 3115 3116 3138
	64 480 481 3108 3109 3118 3119 3120 3121 3122 3123 3124 3125 3126 3139 3110 3111 3112 3113 3114 3115 3116 3138
	64 3140 3141 644
	64 3142 3143 586 2123 590
	3144 480 481 3145 3146 3147 3148 3149 3150 3151 3152 3153 3154 3155 3156 3157 3158 3159
	3144 480 481 3145 3146 3147 3148 3149 3150 3151 3152 3153 3154 3155 3156 3157 3158 3160
	3144 480 481 3145 3146 3147 3148 3149 3150 3151 3152 3153 3154 3155 3156 3157 3158 3161
	3144 480 481 3145 3146 3147 3148 3149 3150 3151 3152 3153 3154 3155 3156 3157 3158 3162
	3144 480 481 3145 3146 3147 3148 3149 3150 3151 3152 3153 3154 3155 3156 3157 3158 3163
	3144 480 481 3145 3146 3147 3148 3149 3150 3151 3152 3153 3154 3155 3156 3157 3158 3164
	3144 480 481 3145 3146 3147 3148 3149 3150 3151 3152 3153 3154 3155 3156 3157 3158 3165
	3144 480 481 3145 3146 3147 3148 3149 3150 3151 3152 3153 3154 3155 3156 3157 3158 3166
	3144 480 481 3145 3146 3147 3148 3149 3150 3151 3152 3153 3154 3155 3156 3157 3158 3167
	3144 480 481 3145 3146 3147 3148 3149 3150 3151 3152 3153 3154 3155 3156 3157 3158 3168
	3144 480 481 3145 3146 3147 3148 3149 3150 3151 3152 3153 3154 3155 3156 3157 3158 3169
	69 2014 3170 3171 3172 3173 2716 3174 72 3175 3176 3177 3178
	69 2014 3170 3171 3172 3173 2716 3179 72 3175 3176 3177 3178
	69 2014 3170 3171 3172 3173 2716 3180 72 3175 3176 3177 3178
	69 2014 3170 3171 3172 3173 2716 3181 72 3175 3176 3177 3178
	69 2014 3170 3171 3172 3173 2716 3182 72 3175 3176 3177 3178
	69 2014 3170 3171 3172 3173 2716 3183 72 3175 3176 3177 3178
	69 32 3184 3185 3186 3187 72 858 859
	69 32 3188 749 3189 3190 72 858 859
	69 32 3191 3192 3185 3193 3194 3195 3196 72 858 859
	69 32 3197 72 3198 3199
	69 32 3197 72 3198 3200
	69 32 3197 72 3198 3201
	69 32 3197 72 386 3202 3203
	69 32 3197 72 386 3202 3204
	69 32 3197 72 386 3202 3205
	69 3206 3207 3208 3209 3210 3211 3212 3213 72 3214 3215 3216 3217 3218
	69 3206 3207 3208 3209 3210 3211 3212 3213 3219 3220 3221 3222 3223 3224 3225 3226 72 3214 3215 3216 3217 3227 3228 3229 3230 3231
	69 32 3257 3258 3259 3260
	69 32 3257 3258 3259 3260
	69 32 3257 3258 3261 3262 3263 3264 3260
	69 32 3257 3258 3261 3265 3260
	69 3266 3267 3268 3269 3270 3271 3272 3273 3274 3275 3276 3277 3278 3279 3280 3281 3282 3283
	69 3266 3267 3268 3269 3270 3271 3272 3273 3274 3275 3276 3277 3278 3279 3280 3281 3282 3284 3285 3286 3287 3288 3289 3290 3291 3292 3293 3294 3295 3296 3297 3298 3299 3300
	69 2073 746 3301 3302 3303 72 3304 3305
	69 2073 746 3306 3307 3308 3309 72 3310 3311
	69 2073 746 3312 3313 3314 3315 3316 72 3317 3305
	"""
}
