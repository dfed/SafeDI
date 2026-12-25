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
	@Instantiated#cBuilder#Instantiator<C>
	@Instantiated(onlyIfAvailable: true)#makeIdentifier#(() -> String)?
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
	@Received#leafAlias#Leaf?
	@Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self)#leafAlias#Leaf
	@Received#tokenBuilder#Instantiator<Token>?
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
	S~@Instantiable^public final class Part: Instantiable, Sendable {^    public init() {^        Part.made += 1^    }^^    nonisolated(unsafe) public static var made = 0^}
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
	R~public struct AnyPanel: PanelProtocol {^    public init(_ panel: some PanelProtocol) {}^}
	R~@Instantiable(generateMock: true)^public struct Panel: Instantiable, PanelProtocol {^    public init(token: Token, leaf: Leaf) {^        self.token = token^        self.leaf = leaf^    }^^    @Received public let token: Token^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable^public struct Leaf: Instantiable, Sendable {^    public init() {}^}
	R~@Instantiable^public struct Screen: Instantiable {^    public init(feature: Feature) {^        self.feature = feature^    }^^    @Instantiated public let feature: Feature^}
	R~@Instantiable^public struct Token: Instantiable, Sendable {^    public init() {}^}
	R~@Instantiable(generateMock: true)^public struct Feature: Instantiable {^    public init(client: Client) {^        self.client = client^    }^^    @Instantiated public let client: Client^}
	R~@Instantiable^public struct Client: Instantiable {^    public init(leaf: Leaf, leafAlias: Leaf) {^        self.leaf = leaf^        self.leafAlias = leafAlias^    }^^    @Instantiated public let leaf: Leaf^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self) public let leafAlias: Leaf^^    #if DEBUG^    public static func mock(leaf: Leaf, leafAlias: Leaf) -> Client {^        Client(leaf: leaf, leafAlias: leafAlias)^    }^    #endif^}
	R~@Instantiable^extension Client: Instantiable {^    public static func instantiate(retryCount: Int = 3, pollInterval: @autoclosure @escaping @Sendable () -> Int = 3) -> Client {^        Client()^    }^}
	R~public struct Client {^    public init() {}^}
	R~@Instantiable^public struct Screen: Instantiable {^    public init(featureBuilder: Instantiator<Feature>) {^        self.featureBuilder = featureBuilder^    }^^    @Instantiated public let featureBuilder: Instantiator<Feature>^}
	R~@Instantiable^public struct Feature: Instantiable {^    public init(token: Token, leaf: Leaf) {^        self.token = token^        self.leaf = leaf^    }^^    public static func mock(token: Token, leaf: Leaf) -> Feature {^        Feature(token: token, leaf: leaf)^    }^^    @Received public let token: Token^    @Instantiated public let leaf: Leaf^}
	R~public struct Feature {^    let token: Token^    let leaf: Leaf^}
	R~@Instantiable^extension Feature: Instantiable {^    public static func instantiate(token: Token, leaf: Leaf, name: String = "") -> Feature {^        Feature(token: token, leaf: leaf)^    }^}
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
	S~@Instantiable^public final class Session: Instantiable, Marked {^    public init() { sessionsBuilt += 1 }^    public var marker = ""^}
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
	R~public final class Stamp: Sendable {^    public init() {^        DefaultCount.value += 1^    }^}
	C~isRoot: true~Root~Instantiable~public~113,114
	S~@Instantiable^public final class T0: Instantiable {^    public init(t7Builder: Instantiator<T2>, t8Builder: Instantiator<T1>, stamp: Stamp = Stamp()) {^        self.t7Builder = t7Builder^        self.t8Builder = t8Builder^        self.stamp = stamp^    }^    @Instantiated public let t7Builder: Instantiator<T2>^    @Instantiated public let t8Builder: Instantiator<T1>^    let stamp: Stamp^}
	S~@Instantiable^public final class T1: Instantiable {^    public init(t7Builder: Instantiator<T2>, stamp: Stamp = Stamp()) {^        self.t7Builder = t7Builder^        self.stamp = stamp^    }^    @Received public let t7Builder: Instantiator<T2>^    let stamp: Stamp^}
	S~@Instantiable(generateMock: true)^public final class T2: Instantiable {^    public init(t8Builder: Instantiator<T1>?, t9Builder: Instantiator<T0>, stamp: Stamp = Stamp()) {^        self.t8Builder = t8Builder^        self.t9Builder = t9Builder^        self.stamp = stamp^    }^    @Received(onlyIfAvailable: true) public let t8Builder: Instantiator<T1>?^    @Instantiated public let t9Builder: Instantiator<T0>^    let stamp: Stamp^}
	C~~A~Instantiable, Sendable~public~115
	C~~B~Instantiable, Sendable~public~116
	R~public final class Stamp {^    public init() {^        DefaultCount.value += 1^    }^}
	S~@Instantiable^public final class Extra: Instantiable {^    public init(stamp: Stamp = Stamp()) {^        self.stamp = stamp^    }^    let stamp: Stamp^}
	C~~Level~Instantiable~public~117,118
	C~generateMock: true~Root~Instantiable~public~117,118,119,120
	R~public final class Stamp {^    public init() {^        DefaultCount.value += 1^        serial = DefaultCount.value^    }^^    public let serial: Int^}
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
	C~~B~Instantiable~public~74,382,383
	C~~C~Instantiable~public~72
	C~~Part~Instantiable~public~238,38
	C~~Step~Instantiable~public~384
	C~generateMock: .public~Service~Instantiable~~5
	C~generateMock: .public~Service~Instantiable~~16,38
	C~fulfillingAdditionalTypes: [(any Api).self]~LiveApi~Api, Instantiable~public~16
	C~generateMock: true~Root~Instantiable~public~167,50
	C~~A~Instantiable~public~72
	C~generateMock: .public~Service~Instantiable~~200,38
	C~~Child~Instantiable~public~
	C~~User~Instantiable~public~385
	C~generateMock: .public~Service~Instantiable~~324,386,38
	C~~Child~Instantiable~public~38
	C~generateMock: .public~Service~Instantiable~~30
	C~generateMock: .public~Service~Instantiable~~387,38
	C~generateMock: true~Root~Instantiable~public~388,50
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
	C~generateMock: .public~Panel~Instantiable~~389
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~60
	C~fulfillingAdditionalTypes: [Helper.self]~DefaultHelper~Helper, Instantiable~public~
	C~~NamedService~Service, Instantiable~public~390
	C~generateMock: true~Screen0~Instantiable~public~376
	C~generateMock: true~Screen1~Instantiable~public~376
	C~~Shared~Instantiable~public~391
	C~generateMock: .public~Panel~Instantiable~public~53
	C~generateMock: .public~Screen~Instantiable~~162
	C~generateMock: true~Root~Instantiable~public~94
	C~~Row~Instantiable~public~159
	C~generateMock: true~Screen~Instantiable~public~392,393
	R~public final class Session {}
	C~generateMock: true~Screen~Instantiable~public~391,394
	C~~Store~Instantiable~public~
	C~generateMock: .public~Screen~Instantiable~~50,176
	C~generateMock: true~Twin~Instantiable~public~53
	C~~Part~Instantiable~public~50
	C~generateMock: .public~Node~Instantiable~~5,121
	C~~Car~Instantiable, Sendable~public~395
	C~generateMock: true~Dashboard~Instantiable~public~395,396
	R~public final class Engine: Sendable {}
	C~generateMock: true~Screen~Instantiable~public~397
	C~~Value~Instantiable~public~
	C~generateMock: true~Root2~Instantiable~public~53,60
	C~generateMock: true~Root~Instantiable~public~73
	C~~X~Instantiable~public~198
	C~generateMock: true~Dashboard~Instantiable~public~398,396
	C~~Garage~Instantiable~public~395
	C~generateMock: true~Shelf~Instantiable~public~17
	C~generateMock: true~Root~Instantiable~public~53,399
	C~~Helper~Instantiable~public~
	C~generateMock: .public~Screen~Instantiable~~60
	C~~Panel~Instantiable~public~50,167
	C~generateMock: .public~Card~Instantiable~~400
	C~~Inner~Instantiable~public~167,389
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~401
	C~~Widget~Instantiable~public~402
	C~fulfillingAdditionalTypes: [Helper.self]~DefaultHelper~Helper, Instantiable~public~16
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~399
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~403
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    @Instantiated public let x: X^    @Instantiated public let aBuilder: Instantiator<A>^    public init(x: X, aBuilder: Instantiator<A>) { self.x = x; self.aBuilder = aBuilder }^}
	S~@Instantiable^public final class A: Instantiable {^    @Received public let x: X^    @Instantiated public let b: B^    @Instantiated public let sBuilder: Instantiator<S>^    public init(x: X, b: B, sBuilder: Instantiator<S>) { self.x = x; self.b = b; self.sBuilder = sBuilder }^}
	C~~Tag~Instantiable~public~
	C~~Anchor~Instantiable~public~
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~404,200,72,405
	C~~A~Instantiable~public~406,72,382,104
	C~~B~Instantiable~public~406,200,407
	C~~C~Instantiable~public~406,407,200
	C~~Panel~Instantiable~public~50
	C~generateMock: .public~Card~Instantiable~~389
	C~generateMock: true~Other~Instantiable~public~408
	C~~B~Instantiable~public~409,395
	R~public final class Engine {}
	C~generateMock: true~Root~Instantiable~public~200,410
	C~generateMock: true~Root~Instantiable~public~53,167,411
	C~~Token~Instantiable~public~411
	C~~Host~Instantiable~public~411,19
	C~generateMock: true~Root~Instantiable~public~53,411
	C~~Host~Instantiable~public~411
	C~generateMock: true~Root~Instantiable~public~53,412
	C~~Worker~Instantiable, Sendable~public~
	C~~Content~Instantiable~~50
	C~generateMock: .public~Screen~Instantiable~~413
	C~generateMock: .public~Badge~Instantiable~public~34
	C~fulfillingAdditionalTypes: [Store.self]~DefaultStore~Instantiable, Store~public~
	C~generateDependencyTree: true, generateMock: true~Shell~Instantiable~public~17,178
	C~~Badge~Instantiable~public~122
	C~~Panel~Instantiable~public~16
	C~generateMock: true~Screen~Instantiable~public~167,60,17
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~200,72,405
	C~~A~Instantiable~public~414,72,382,104
	C~~B~Instantiable~public~200,407
	C~~C~Instantiable~public~407,200
	C~~K~Instantiable~public~415
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~416,405
	C~~E~Instantiable~public~407,72,382
	C~~B~Instantiable~public~73,407
	C~~C~Instantiable~public~73,407
	C~~X~Instantiable~public~417,104
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~104,200,72
	C~~A~Instantiable~public~72,382,104
	C~~C~Instantiable~public~200
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~418,405
	C~~Q~Instantiable~public~407,419,420
	C~~T~Instantiable~public~418,407,419
	C~~M~Instantiable~public~420,104
	R~public protocol Other {}
	C~generateMock: .public~Screen~Instantiable~~50,421
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~104
	C~fulfillingAdditionalTypes: [Other.self]~DefaultOther~Other, Instantiable~public~200,72
	C~~A~Instantiable~public~72,382
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~200,72
	C~~C~Instantiable~public~200,104
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~422,405
	C~~Mid~Instantiable~public~72
	C~~E~Instantiable~public~72,382
	R~            @Instantiable(generateMock: true)^            public final class Root0: Instantiable {^                public init(screen: Screen) {^                    self.screen = screen^                }^^                @Instantiated let screen: Screen^            }^^            @Instantiable(generateMock: true)^            public final class Root1: Instantiable {^                public init(screen: Screen) {^                    self.screen = screen^                }^^                @Instantiated let screen: Screen^            }^^            @Instantiable(fulfillingAdditionalTypes: [Service.self])^            public final class DefaultService: Service, Instantiable {^                public init(screenBuilder: Instantiator<Screen>, a: A, bBuilder: Instantiator<B>) {^                    self.screenBuilder = screenBuilder^                    self.a = a^                    self.bBuilder = bBuilder^                }^^                @Instantiated let screenBuilder: Instantiator<Screen>^                @Instantiated let a: A^                @Instantiated let bBuilder: Instantiator<B>^            }
	R~@Instantiable^            public final class A: Instantiable {^                public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>) {^                    self.bBuilder = bBuilder^                    self.cBuilder = cBuilder^                }^^                @Instantiated let bBuilder: Instantiator<B>^                @Instantiated let cBuilder: Instantiator<C>^            }
	R~@Instantiable^            public final class B: Instantiable {^                public init(a: A) {^                    self.a = a^                }^^                @Instantiated let a: A^            }
	R~@Instantiable^            public final class C: Instantiable {^                public init(a: A) {^                    self.a = a^                }^^                @Instantiated let a: A^            }
	R~            @Instantiable(generateMock: true)^            public final class Root0: Instantiable {^                public init(screen: Screen) {^                    self.screen = screen^                }^^                @Instantiated let screen: Screen^            }^^            @Instantiable(generateMock: true)^            public final class Root1: Instantiable {^                public init(screen: Screen) {^                    self.screen = screen^                }^^                @Instantiated let screen: Screen^            }^^            @Instantiable(fulfillingAdditionalTypes: [Service.self])^            public final class DefaultService: Service, Instantiable {^                public init(a: A) {^                    self.a = a^                }^^                @Instantiated let a: A^            }
	R~@Instantiable^            public final class B: Instantiable {^                public init(c: C) {^                    self.c = c^                }^^                @Instantiated let c: C^            }
	R~@Instantiable^            public final class C: Instantiable {^                public init(a: A, screenBuilder: Instantiator<Screen>) {^                    self.a = a^                    self.screenBuilder = screenBuilder^                }^^                @Instantiated let a: A^                @Instantiated let screenBuilder: Instantiator<Screen>^            }
	R~@Instantiable^            public final class A: Instantiable {^                public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, dBuilder: Instantiator<D>) {^                    self.bBuilder = bBuilder^                    self.cBuilder = cBuilder^                    self.dBuilder = dBuilder^                }^^                @Instantiated let bBuilder: Instantiator<B>^                @Instantiated let cBuilder: Instantiator<C>^                @Instantiated let dBuilder: Instantiator<D>^            }
	R~@Instantiable^            public final class D: Instantiable {^                public init(a: A) {^                    self.a = a^                }^^                @Instantiated let a: A^            }
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~200
	C~~Mid~Instantiable~public~407,72
	C~generateMock: true~Aux0~Instantiable~public~401
	C~generateMock: true~Aux1~Instantiable~public~401
	C~~C~Instantiable~public~200,407
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~200,405
	C~~A~Instantiable~public~382,104
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~418,423,422,405
	C~~Q~Instantiable~public~424,407
	C~~R~Instantiable~public~423,104
	C~~S~Instantiable~public~418
	C~~Q~Instantiable~public~407,424
	C~generateMock: .public~Panel~Instantiable~~50
	C~generateMock: true~Root0~Instantiable~public~53,60
	C~generateMock: true~Root1~Instantiable~public~53,60
	C~fulfillingAdditionalTypes: [Service.self]~DefaultService~Service, Instantiable~public~416,425,405
	C~~B~Instantiable~public~407,73
	C~~C~Instantiable~public~407,73
	C~~Gauge~Instantiable~public~426
	C~~Leaf~Instantiable, Sendable~public~427
	C~~Middle~Instantiable, Sendable~public~428,92
	C~generateMock: true~Screen~Instantiable~public~429,360
	R~public protocol TokenProtocol: Sendable {}
	C~fulfillingAdditionalTypes: [TokenProtocol.self]~Token~Instantiable, TokenProtocol~public~
	C~~Helper~Instantiable~public~412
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
	R~public struct AnyHost: HostProtocol {^    public init(_ host: some HostProtocol) {}^}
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
	C~~Worker~Instantiable~public~403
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
	C~~A~Instantiable~public~72,421,448
	C~~C~Instantiable~public~74
	C~~Leaf~Instantiable~public~448
	C~~Other~Instantiable~public~382,448,449
	C~generateMock: true~Root~Instantiable~public~74
	R~public final class Poller: Sendable {^    public init() {}^}
	R~@Instantiable^extension Poller: Instantiable {^    public static func instantiate(pollInterval: @autoclosure @escaping @Sendable () -> Int = 3) -> Poller {^        Poller()^    }^}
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
	C~generateMock: true~Root~Instantiable~public~386,479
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
	S~@Instantiable^public final class Leaf: Instantiable, Sendable {^    public init(tag: @autoclosure @escaping @Sendable () -> String = "tag") {^        self.tag = tag^    }^^    let tag: @Sendable () -> String^}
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
	S~@Instantiable(fulfillingAdditionalTypes: [Api.self])^public final class LiveApi: Api, Instantiable {^    public init() {^        Self.created += 1^    }^^    nonisolated(unsafe) static var created = 0^}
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
	C~isRoot: true~Root~Instantiable~public~411
	C~generateDependencyTree: true~Seam~Instantiable~public~492
	C~~Vault~Instantiable~public~493
	R~public final class Key {^    public init() {}^}
	C~~A~Instantiable~public~72,16
	C~isRoot: true~Root~Instantiable~public~167,490
	C~generateDependencyTree: true~Seam~Instantiable~public~200,16
	C~~A~Instantiable~public~494,16
	C~~A~Instantiable~public~125,494
	C~~B~Instantiable~public~241,74,407
	C~fulfillingAdditionalTypes: [Service.self]~Impl~Instantiable, Service~public~405,495
	C~~Note~Instantiable~public~
	C~~Reader~Instantiable~public~405
	C~isRoot: true~Root~Instantiable~public~407,496,490
	C~generateDependencyTree: true~Seam~Instantiable~public~74
	C~~A~Instantiable, Sendable~public~125,497,118
	C~~B~Instantiable, Sendable~public~241,407,117
	C~~Note~Instantiable, Sendable~public~
	C~~Reader~Instantiable, Sendable~public~498
	C~generateDependencyTree: true~Seam~Instantiable, Sendable~public~407,117
	C~~Side~Instantiable, Sendable~public~405,495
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
	R~public struct AnyTracker: EventTracker {^    public init(_ tracker: EventTracker) {}^}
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
	64 571 583 584 585 586
	64 587 588 589 590 591
	64 592 593 594 595 596
	64 597 598 599 600 601 602 603
	64 604 605 606 607 608 609
	64 610 611 612 588 613 614 591
	64 615 616 281
	64 617 480 481 618 619 620 621
	64 622 623 624 625
	64 626 627 628 629 630
	64 631 632 633 634
	64 635 636 637 638
	286 459 639 290 640 641 642 480 481
	286 459 639 290 643 644 480 481
	286 645 459 287 646 290 647 648 649 591 291
	286 287 650 651 290 652 653
	286 480 514 654 655 656 290 657 658 659 660 661
	286 480 514 654 655 656 290 657 658 662 663 664 665
	286 666 459 667 290 668 669
	64 670 671
	64 128 672 673 674 675
	64 676 677 678 679 680
	69 32 681 72 682 683 684 685
	69 32 681 72 686 687 688
	64 689 690 587 691 692 693 99
	64 694 695 696 697 698
	286 699 32 700 290 701 702
	286 287 288 289 290 703 704 291 292
	286 287 705 706 707 708 290 652 709 710
	64 711 712 713 714 715 716
	64 711 712 717 713 718 719 720 721 716
	64 711 712 717 722 723 713 718 719 724 725 726 727 728 729 716
	64 711 712 713 718 730 715 716
	731 732 733 32 734 735 736 737
	731 738 739 733 740 741 735 737
	742 743 744 745 746 737
	742 32 747 748 749 750 751 746 752 737
	69 753 754 755 756 757 758 759 760 72 761 762 705 763
	69 753 754 755 757 764 72 765 705 763
	69 753 754 755 756 757 758 766 72 767 768 705 763
	69 753 754 755 756 769 757 758 770 771 72 761 772 773 705 763
	64 774 775 776 777 778 779 780
	64 774 775 776 777 778 779 780 781 782 783 784 785 786 787
	64 774 775 776 777 778 779 780 781 782 783 784 785 786 787 788 789 790 791 792 793 794 795 796 797 798 799 800 801
	64 802 803 804 805 806 807 808
	69 32 809 810 811 812 813 814 815 816 817 818 819 820 821 822 823 824 825 826 827 828 829 830 831 832 833 834 835 836 837 838 839 840 841 842 843 72 844 845
	69 846 847 848 849 850 851 72 852 853
	69 32 854 855 856 857 858 72 859 860
	69 861 862 863 864 386 865 866 72 867
	64 868 869 870 871 872 287
	64 868 869 870 873 874 875 876 877 871 878 879 880 881 882 872 287
	0 32 4 39 883 6 47 48 49
	31 32 33 50 51 52 53 54 58 59 60 61 62 884 885 886 887 888 889 890 891 892 893 35 55 56 894
	64 65 66 895
	64 65 66 896
	64 897 421 898 899 900 81 82
	64 897 421 898 899 900 901 902 81 82
	64 897 421 422 423 903 899 900 81 82
	64 897 421 422 423 903 899 900 901 902 81 82
	64 74 75 904 80 905 81 82
	64 74 75 91 80 81 82
	286 350 97 290 906 907 81
	64 74 75 908 80 909 82
	64 74 75 910 80 81 82
	64 74 75 911 80 87 82
	64 74 75 912 80 81 82
	64 74 75 913 77 78 914 80 81 82
	64 74 75 96 80 81 82
	64 74 75 915 80 87 82
	64 916 917 918 919 920 921
	64 74 922 150 81 923
	64 105 106 107 924 925 926 927 928 929 108 109 110 111 112 930 931 932 114 115 116 117
	64 933 934
	64 935 936
	64 119 937
	64 938 939 940
	64 941 122 942
	64 135 136 943 138 944 945 141 946 947 144 948 949 147 950 951
	64 135 952 953 954 955 956 957 958 959 960 961 962 963
	64 162 163 964 965 966 967 968 969 164 970 971 972 973 974 975 976 166 167 168 169 170 171 172
	64 162 163 164 165 166 167 168 169 175 176 177 178 170 171 179 180 172
	64 162 163 964 965 966 967 968 969 164 970 971 972 973 974 975 976 166 167 168 169 175 176 177 178 170 171 179 180 172
	64 162 163 164 165 166 167 168 169 175 176 177 178 977 978 979 980 981 982 983 984 170 171 179 180 985 986 987 988 172
	64 162 163 964 965 966 967 968 969 164 970 971 972 973 974 975 976 166 167 168 169 175 176 177 178 977 978 979 980 981 982 983 984 170 171 179 180 985 986 987 988 172
	64 162 163 164 165 166 167 168 169 175 176 170 171 179 172
	64 162 163 964 965 966 967 968 969 164 970 971 972 973 974 975 976 166 167 168 169 175 176 170 171 179 172
	64 162 163 164 165 166 167 168 169 175 176 177 178 977 978 170 171 179 180 985 172
	64 162 163 964 965 966 967 968 969 164 970 971 972 973 974 975 976 166 167 168 169 175 176 177 178 977 978 170 171 179 180 985 172
	64 162 163 164 165 166 167 168 169 175 176 177 178 977 978 979 980 981 982 983 984 989 990 170 171 179 180 985 986 987 988 991 172
	64 162 163 964 965 966 967 968 969 164 970 971 972 973 974 975 976 166 167 168 169 175 176 177 178 977 978 979 980 981 982 983 984 989 990 170 171 179 180 985 986 987 988 991 172
	64 162 173 964 965 966 967 968 969 164 970 971 972 973 974 975 976 174 166 167 168 169 175 176 177 178 170 171 179 180 181
	64 162 173 964 965 966 967 968 969 164 970 971 972 973 974 975 976 174 166 167 168 169 170 171 181
	64 162 173 164 165 174 166 167 168 169 170 171 181
	64 162 173 164 165 174 166 167 168 169 175 176 177 178 977 978 979 980 981 982 983 984 170 171 179 180 985 986 987 988 181
	64 162 173 964 965 966 967 968 969 164 970 971 972 973 974 975 976 174 166 167 168 169 175 176 177 178 977 978 979 980 981 982 983 984 170 171 179 180 985 986 987 988 181
	64 162 173 164 165 174 166 167 168 169 175 176 170 171 179 181
	64 162 173 164 165 174 166 167 168 169 175 176 177 178 977 978 170 171 179 180 985 181
	64 162 173 964 965 966 967 968 969 164 970 971 972 973 974 975 976 174 166 167 168 169 175 176 170 171 179 181
	64 162 173 964 965 966 967 968 969 164 970 971 972 973 974 975 976 174 166 167 168 169 175 176 177 178 977 978 170 171 179 180 985 181
	64 162 173 164 165 174 166 167 168 169 175 176 177 178 977 978 979 980 981 982 983 984 989 990 170 171 179 180 985 986 987 988 991 181
	64 162 173 964 965 966 967 968 969 164 970 971 972 973 974 975 976 174 166 167 168 169 175 176 177 178 977 978 979 980 981 982 983 984 989 990 170 171 179 180 985 986 987 988 991 181
	64 992 993 994 995 996 997 998 999 1000 1001 1002 1003 1004 1005 1006 1007 166 167 168 169 1008 1009 172 458 1010
	64 992 993 994 995 996 997 998 999 1000 1001 1002 1003 1004 1005 1006 1007 166 167 168 169 175 176 177 178 1008 1009 1011 1012 172 458 1010
	64 992 993 994 995 996 997 998 999 1000 1001 1002 1003 1004 1005 1006 1007 166 167 168 169 175 176 1008 1009 1011 172 458 1010
	64 992 993 994 995 996 997 998 999 1000 1001 1002 1003 1004 1005 1006 1007 166 167 168 169 175 176 177 178 977 978 1008 1009 1011 1012 1013 172 458 1010
	64 992 993 994 995 996 997 998 999 1000 1001 1002 1003 1004 1005 1006 1007 166 167 168 169 1008 1009 172 458
	64 992 993 994 995 996 997 998 999 1000 1001 1002 1003 1004 1005 1006 1007 166 167 168 169 1014 1015 172 458 1016 1017
	64 992 993 994 995 996 997 998 999 1000 1001 1002 1003 1004 1005 1006 1007 166 167 168 169 175 176 1014 1015 1018 172 458 1016 1017 1019
	64 992 993 994 995 996 997 998 1020 1000 1001 1002 1003 1004 1005 1006 1007 166 167 168 169 1014 1015 172 458 1016 1017
	64 992 993 994 995 996 997 998 1020 1000 1001 1002 1003 1004 1005 1006 1007 166 167 168 169 175 176 1014 1015 1018 172 458 1016 1017 1019
	64 162 163 164 165 1021 1022 1023 1024 1025 166 167 168 169 1026 1027 172
	64 162 163 964 965 966 967 968 969 164 970 971 972 973 974 975 976 1021 1022 1023 1028 1029 1030 1031 1032 1033 1024 1034 1035 1036 1037 1038 1039 1040 166 167 168 169 1026 1027 172
	64 162 163 964 965 966 967 968 969 164 970 971 972 973 974 975 976 1021 1022 1023 1028 1029 1030 1031 1032 1033 1024 1034 1035 1036 1037 1038 1039 1040 166 167 168 169 175 176 177 178 1026 1027 1041 1042 172
	64 162 163 164 165 1021 1022 1023 1024 1025 166 167 168 169 175 176 177 178 1026 1027 1041 1042 172
	64 162 163 164 165 1021 1022 1023 1024 1025 166 167 168 169 175 176 1026 1027 1041 172
	64 162 163 964 965 966 967 968 969 164 970 971 972 973 974 975 976 1021 1022 1023 1028 1029 1030 1031 1032 1033 1024 1034 1035 1036 1037 1038 1039 1040 166 167 168 169 175 176 1026 1027 1041 172
	64 162 163 964 965 966 967 968 969 164 970 971 972 973 974 975 976 1021 1022 1023 1028 1029 1030 1031 1032 1033 1024 1034 1035 1036 1037 1038 1039 1040 166 167 168 169 175 176 177 178 977 978 1026 1027 1041 1042 1043 172
	64 162 163 164 165 1021 1022 1023 1024 1025 166 167 168 169 175 176 177 178 977 978 1026 1027 1041 1042 1043 172
	64 992 993 994 995 996 997 998 999 1000 1001 1002 1003 1004 1005 1006 1007 166 167 168 169 175 176 177 178 1008 1009 1011 1012 172 458
	64 992 993 994 995 996 997 998 999 1000 1001 1002 1003 1004 1005 1006 1007 166 167 168 169 175 176 1008 1009 1011 172 458
	64 992 993 994 995 996 997 998 999 1000 1001 1002 1003 1004 1005 1006 1007 166 167 168 169 175 176 177 178 977 978 1008 1009 1011 1012 1013 172 458
	64 992 993 994 995 996 997 998 1020 1000 1001 1002 1003 1004 1005 1006 1007 166 167 168 169 175 176 177 178 1008 1009 1011 1012 172 458
	64 992 993 994 995 996 997 998 1020 1000 1001 1002 1003 1004 1005 1006 1007 166 167 168 169 1008 1009 172 458
	64 992 993 994 995 996 997 998 1020 1000 1001 1002 1003 1004 1005 1006 1007 166 167 168 169 175 176 1008 1009 1011 172 458
	64 992 993 994 995 996 997 998 1020 1000 1001 1002 1003 1004 1005 1006 1007 166 167 168 169 175 176 177 178 977 978 1008 1009 1011 1012 1013 172 458
	64 205 206 1044 422 423 1045 1046
	64 1047 182 183 1048 1049 187 189 272
	64 197 182 1050 213 1051 1052 199 200 1053 1054
	64 205 206 207 208 1055 1056 1057 1058 209 210 211 212 213
	64 205 206 209 210 211 212 213
	64 197 182 1059 1060 204
	64 1061 182 199 1062 204
	64 1063 1064 1065 1066 204
	64 205 206 207 208 1055 1056 1057 1058 1044 422 423 1067
	64 205 206 1044 422 423 1067
	64 205 206 207 208 1044 422 423 1067
	64 223 224 219 1068 221
	64 217 218 219 1068 221
	64 217 218 1069 1068 1070 222
	64 1061 182 199 200 1071
	64 205 206 1044 1072 1073 1074 1075
	64 205 206 1044 422 1076 1077 1078
	64 205 206 1044 422 423 1045 1079 1077 1078
	64 205 206 1044 1072 1080 1081 1082 1074 1075 1083 1084
	64 205 206 1044 422 423 1045 1085 1086 1087 1088 1089 1077 1078
	64 205 206 1044 1072 1080 1081 1090 1091 1092 1093 1094 1074 1075 1083 1084 1095 1096 1097 1098
	193 231 232 233 234 235 236 237 238 239 240 241 242 243 244 245 246 196 247 251 252 1099 249 250
	64 205 206 207 208 1044 422 423 1045 1046
	64 205 206 207 208 1055 1056 1057 1058 1044 422 423 1045 1085 1086 1087 1088 1100
	64 205 206 1044 422 1101
	64 197 182 213 1102 1103 199 1104 1054
	64 217 218 219 225 221
	64 1105 1106 1107 1108
	64 1109 1110 1111 187 266 199 267
	64 197 182 1112 1113 287
	64 197 182 199 1113 287
	64 197 182 258 1114 199 1115
	64 197 182 1050 213 1116 1052 199 200 1053 1054
	64 197 182 1050 213 1117 1052 1118 200 1053 1054
	64 197 182 1050 213 1051 1052 1118 200 1053 1054
	64 1047 182 187 189 272
	64 1119 1120 258 452
	64 1121 1122 1123 1124 1125 1126
	64 1121 1122 1127 1126
	64 197 1128 182 1129 386
	64 197 182 1130 266 199 267
	64 197 182 1131 1132 840
	64 197 182 1133 266 199 267
	64 205 206 209 210 211 1134
	64 205 206 207 208 209 210 211 1134
	64 205 206 207 208 1055 1056 1057 1058 209 210 211 1134
	64 189 272 187 271 270 269 268 182 197
	286 287 288 289 290 291 292 293 1135
	286 287 288 289 290 291 292 293 1136
	286 287 650 290 293 295 296 297 298 299 300 301 302 303 304 305 306 307 308 309 310 311 312 313 1137 1138 1139
	64 321 326 327 328 329 330 331 332 1140 1141 1142 172 1143 337
	64 321 326 327 328 329 330 331 332 341 342 344 345 346 347 172 337
	64 1144 331 341 342 1145 1146 344 345 346 347 172
	64 321 349 331 332 341 342 344 345 346 347 1147
	64 350 97 351 352 1148 1149 81
	64 350 97 351 352 1148 1149 1150 1151 1152 1153 81
	64 97 1154 1155 1156 1157 1158 1159
	64 97 1154 1155 1156 1160 1161 1162 1163 1164 1158 1159
	64 97 1154 1155 1165 1166 1167 1168 1169 1170 1156 1160 1161 1162 1163 1171 1172 1173 1158 1159
	64 41 42 43 44 1174 1175 1176 1177
	64 41 42 43 44 45 1178 1179 1180 1174 1175 1176 1181 1182 1183 1184 1185
	64 41 42 1186 1187 1188 1189 1190 1191 43 44 45 1178 1179 1180 1192 1193 1174 1175 1194 1195 1196 1197 1198 1199 1176 1181 1182 1183 1184 1200 1201 1202
	64 422 423 1045 1203 205 206 207 208 1044
	64 422 423 1045 1085 1086 1087 1088 1204 205 206 207 208 1055 1056 1057 1058 1044
	64 422 1205 1206 1207 1208 1209 1210 1211 423 1045 1085 1086 1087 1088 1212 1213 205 206 1214 1215 1216 1217 1218 1219 207 208 1055 1056 1057 1058 1220 1221 1044
	64 1222 1223 1224 1225 1226 1227 1228 1229 1230 1231
	64 1222 1223 1232 1233 1224 1225 1234 1235 1226 1227 1228 1229 1236 1237 1238 1239 1230 1231 1240 1241
	64 1222 1223 1232 1233 1242 1243 1244 1245 1224 1225 1234 1235 1246 1247 1248 1249 1226 1227 1250 1251 1252 1253 1254 1255 1228 1229 1236 1237 1238 1239 1256 1257 1230 1231 1240 1241 1258 1259 1260 1261
	64 359 80 351 352 1148 1149 81
	64 359 80 351 352 1148 1149 1150 1151 1152 1153 81
	64 1262 1263 1264 1265 1266 97 1267 1268 82
	64 1269 97 1270 1271 1272 1273 1274 1275 82
	64 1276 97 1277 1278 1279 1280 1281 1282 82
	64 1276 97 1277 1283 1272 1284 1285 1282 82
	64 1269 97 1270 1286 1279 1273 1287 1275 82
	64 1288 97 1270 1289 1279 1290 1287 1291 82
	64 1292 97 1293 1271 1272 1284 1274 1282 82
	64 1294 97 1270 1289 1295 1290 1287 1275 82
	64 1296 97 1270 1297 1298 1273 1274 1275 82
	64 1299 97 1300 1289 1272 1280 1274 1301 82
	64 1302 97 1270 1303 1279 1304 1287 1275 82
	64 1305 97 1277 1297 1298 1284 1306 1282 82
	64 1296 97 1270 1289 1307 1273 1274 1282 82
	64 1308 97 1309 1297 1279 1310 1274 1282 82
	64 1308 97 1311 1289 1272 1312 1287 1275 82
	64 1313 97 1270 1314 1279 1280 1274 1315 82
	64 1316 97 1270 1289 1279 1290 1306 1282 82
	64 1317 97 1277 1297 1272 1284 1318 1319 82
	64 1320 97 1277 1278 1307 1280 1274 1282 82
	64 1321 97 1270 1297 1322 1284 1323 1275 82
	64 1308 97 1324 1297 1272 1325 1274 1275 82
	64 1326 1327 1328 187 1329 272
	64 1330 1331 1332 1333 187 1334 272
	64 197 182 187 189 1335
	64 1336 1337 1338 1339 1340 1341
	64 197 182 384 1329 272
	64 1342 182 1343 189 272
	64 1047 182 187 189 1344
	64 375 182 376 377 378 1345 391
	64 1346 1347 182 1348 1349
	64 1350 182 187 189 272
	64 197 182 383 1351 386 388
	64 409 410 1328 1352 1343 1329 272
	64 1353 182 187 189 272
	64 1047 1354 187 189 272
	64 197 182 187 189 272
	64 375 389 1355 376 377 378 380
	64 197 1356 1357 1358 1359 1360 1361 1362
	64 1363 182 376 377 378 1345 1364
	64 1365 182 417 418 199 267
	64 258 385 393 394 395 396 386 401
	64 258 385 393 394 386 401
	64 197 1366 1358 1334 1361 1362
	64 187 189 402 394 272
	64 187 189 402 394 403 396 272
	64 197 182 1367 1368 272
	64 197 182 384 385 1369 272
	64 197 1370 1133 266 199 267
	64 420 421 1371 384 334 335 425 426 272
	64 420 421 422 423 424 384 334 335 272
	64 420 421 1371 384 334 335 425 426 1372 1373 1374 1375 272
	64 420 421 1371 384 334 335 272
	64 420 421 422 423 424 384 334 335 425 426 1372 1373 1374 1375 272
	64 420 421 422 423 1045 1085 1086 1087 1376 384 334 335 272
	64 420 421 422 423 1045 1085 1086 1087 1376 384 334 335 425 426 1372 1373 1374 1375 272
	64 420 421 422 423 1045 1085 1086 1087 1376 384 334 335 425 426 272
	64 1377 1378 1379 1380 1381 97
	64 1382 1383 1384 1385 1386 1387 458
	64 197 182 258 268 385 452
	64 1388 1389 1390 1391 1392 1393 1394 1395 1396 1397 1398 1399 1400 1401 1402 1403 1404 1405 1406 1407 1408 1409 1410 1411 1412 1413 258
	64 258 1413 1412 1411 1410 1409 1408 1407 1406 1405 1404 1403 1402 1401 1400 1399 1398 1397 1396 1395 1394 1393 1392 1391 1390 1389 1388
	64 433 434 435 1414 71 436
	64 453 1415 1416 1417 455 209 210 211 1418 458
	64 453 1415 1416 1417 1419 1420 1421 1422 455 209 210 211 1418 458
	64 453 1415 455 209 210 211 1418 458
	64 1423 1424 258 1425 1426 1427 1428
	64 1382 1383 1429 1386 1387 458
	64 1430 1431 1432 1433 386 1434
	64 1435 1436 258 1114 199 200
	64 438 213 1107 1437 1438
	64 453 1415 1439 1440 1441 1442
	64 197 182 258 1443 199 1115
	64 1444 1445 1446 1059 1447 458
	64 1448 1449 1450 1451 455 1452 1453 1454 1455 1456
	64 1457 1458 1459 1460 455 1461 1453 1454 1455 1456 1462 1463 1464 1465
	64 1466 1467 1468 1469 455 1470 1453 1454 1455 1456 1462 1463 1464 1465 1471 1472 1473 1474 1475 1476 1477 1478
	64 1479 1379 1480 455 1481 458
	286 465 466 467 468 290 1482 1483 1066 1484 1485 472 473
	286 465 466 467 468 290 1482 1486 471 472 1487
	286 465 466 467 468 290 1482 1488 471 472 473
	64 474 1489 476 477 1490 1491 1492 1493
	64 474 1489 476 477 1490 1494 1492 1493 1495 1496 1497 1498 1499 1500 1501 1502
	64 474 1489 476 1503 1490 1504 1492 1505 1495 1506 1497 1507 1499 1508 1501 1509
	64 474 1510 476 1503 1490 1494 1492 1493 1495 1496 1497 1498 1499 1500 1501 1502
	64 474 1510 476 477 1490 1504 1492 1493 1495 1496 1497 1498 1499 1500 1501 1502
	64 474 1510 476 477 1490 1494 1492 1505 1495 1496 1497 1498 1499 1500 1501 1502
	64 474 1510 476 477 1490 1494 1492 1493 1495 1506 1497 1498 1499 1500 1501 1502
	64 474 1510 476 477 1490 1494 1492 1493 1495 1496 1497 1507 1499 1500 1501 1502
	64 474 1510 476 477 1490 1494 1492 1493 1495 1496 1497 1498 1499 1508 1501 1502
	64 474 1510 476 477 1490 1494 1492 1493 1495 1496 1497 1498 1499 1500 1501 1509
	64 1511 480 481 491 492 493 494 495 496 497 498
	64 1512 1513 480 481 1514 1515 1516
	64 1517 543 480 514 1518 1519 1520
	64 1521 1522 480 514 1523 1524 1525 1526
	64 1527 1528 480 514 499 500 1529
	64 1530 543 480 514 1531
	64 1532 1533 1534 480 514 547
	64 542 1535 480 514 1536 521
	64 1537 1538 1539 480 514 1540 521
	64 1541 480 514 1542 1543 1544 521 1545
	64 1517 1546 480 514 1547
	64 480 514 1548 1549 1550 1551
	64 542 1546 480 514 1552 1553
	64 1554 1555 1556 480 514 1557 547
	64 537 480 514 538 1558 540 1559
	64 1560 1561 1562 480 514 1563 1564
	64 1565 480 514 1566 1567 1568 518
	64 1569 480 514 499 500 1570
	64 1571 480 514 1572 1573
	64 1574 480 514 1575 1576 1577 1578
	64 542 1546 480 514 1579 1580
	64 1581 543 1556 480 514 1557 1582 1583
	64 1584 543 1556 480 514 1585 1586
	64 1584 543 1556 480 514 1585 1587
	64 1588 543 1589 1556 480 514 1590 547
	64 1591 480 514 1592 500 1529
	64 1593 480 514 499 1594 1595 500 1529
	64 1596 1597 1598 480 514 1599 500 1529
	64 480 514 1600 1601 521 1545
	64 1569 480 514 499 500 1602
	64 1569 480 514 499 500 1529
	64 1603 1604 1605 1598 480 514 499 500 1529
	64 1584 543 1556 480 514 1606 1587 1607
	64 1608 549 550 1609 1610 1611 555
	64 1612 549 550 1613 1614 1615
	64 1616 549 550 1617 1618
	64 1619 549 550 1611 1620
	64 1621 549 550 1622 1623 1610 1611 555
	64 1624 549 550 1625 1626
	64 1624 549 550 1625 1627
	64 1628 549 550 1629 1630
	64 1631 1632 549 550 1629 1630
	64 1631 1633 549 550 1629 1630
	64 1634 1635 549 550 1636 1637
	64 548 549 550 1638 1610 1639 1640 555
	64 1641 549 550 1610 1611 555
	64 1642 1643 1644
	64 1645 1646 1647 1648 1649 1650 1651 1652 1653 1654 1655 1656 1657 1658 1659 1660 1661 1662 1663 1664 1665
	64 1666 749 1667
	64 1668 1669 571 579 1670
	64 1671 559 560 561 562 563 564
	64 1666 749 1672 1673
	64 1666 749 571 579 1674 1675
	64 1666 749 571 579 580 1674 1676
	64 1677 571 579 1678 1679
	64 1680 1681 571 572 1682
	64 1683 1684 1685
	64 1686 1687 1688
	64 1689 578 1690 1691
	64 1692 1693 1694 571 572 1695
	64 1696 1697 1698
	64 1699 1700 1701 1702 1703
	64 1699 1700 1701 1704 1705 1706 1707 1703
	64 1699 1700 1701 1704 1708 1709 1710 1711 1712 1713 1705 1706 1714 1715 1716 1717 1718 1719 1720 1703
	64 1721 1722 1723 588 1724 590 591
	64 1721 1722 1723 588 1725 590 591
	64 1721 1723 588 589 590 591
	64 597 1726 600 1727 1728 1729 603
	64 597 1726 600 1727 1728 1729 1730
	64 597 1726 600 1731 1728 1729 603
	64 597 1726 600 1731 1728 1729 1730
	64 1732 1733 1734 1735 1736
	64 626 1737 1738 1739
	64 626 1740 1741 1742 630
	64 1743 1744 1745 1746
	64 1747 104 1748 1749 1750
	64 626 1751 1752 1753 1754
	64 1755 1756 1757 1758 1759 1742
	64 1760 1761 1756 1757 1758 1759 1742
	64 1762 1763 1764
	64 1765 1766
	64 1755 1767 1768 1741 1742
	64 1621 1769 1768 1741 1742
	64 1621 1769 1768 1741 629 1770 1771
	64 1772 1773 1754
	64 1774 104 1748 1749 1750
	64 1775 1733 1734 1735 1736
	64 1776 1777 1754 1778 1779
	286 32 1780 1781 290 46 1782 1783 49
	286 287 650 651 290 664 653
	286 287 705 650 1784 290 664 653
	286 645 459 287 646 290 1785 448 1786
	286 645 459 287 1787 290 664 1788
	286 645 459 287 1787 290 664 1789 1790
	286 645 459 287 1787 290 664 1791
	286 645 459 287 646 290 1785 291
	286 32 1792 1793 290 1794 1795
	286 287 650 290 705 652 1796
	286 287 1797 1798 747 1799 290 1800 1158
	286 287 650 290 1801 1802 291
	286 287 650 290 652 291
	286 287 1803 1804 290 664 1805
	286 645 459 1806 290 1807
	286 1808 1809 1810 290 1811 1812 1813
	286 1808 1809 1810 290 1812 1813
	64 1814 1815 1816 1817
	69 32 681 72 682 1818 1819
	69 32 681 72 1820 1818
	69 1821 1822 1823 1824 462 72 1825 1826
	64 711 712 713 718 719 720 715 716
	731 732 733 1827 735 737
	731 732 733 32 1828 1829 1830 735 736 737
	731 32 1831 733 736 1827 735 737
	731 32 1831 733 1827 735 736 737
	742 743 1832 1833 745 746 737
	742 32 1834 1835 1836 746 736 737
	742 32 591 1837 746 1838 1839
	742 32 1840 744 1841 746 736 737
	742 32 1842 1843 1844 746 736 737
	742 32 1845 1846 746 736 737
	742 32 740 1847 746 736 1848
	731 738 739 733 1827 735 737
	69 753 754 755 756 757 758 766 72 1849 762 705 763
	69 32 809 810 811 812 813 814 815 816 817 818 819 820 821 822 823 824 1850 826 827 828 829 830 831 832 833 834 835 836 837 838 839 840 841 842 843 72 844 845
	69 32 809 810 811 812 813 814 815 816 817 818 819 820 821 822 823 824 1851 826 827 828 829 830 831 832 833 834 835 836 837 838 839 840 841 842 843 72 844 845
	69 32 809 810 811 812 813 814 815 816 817 818 819 820 821 822 823 824 1852 826 827 828 829 830 831 832 833 834 835 836 837 838 839 840 841 842 843 72 844 845
	69 32 809 810 811 812 813 814 815 816 817 818 819 820 821 822 823 824 1853 826 827 828 829 830 831 832 833 834 835 836 837 838 839 840 841 842 843 72 844 845
	69 32 809 810 811 812 813 814 815 816 817 818 819 820 821 822 823 824 1854 826 827 828 829 830 831 832 833 834 835 836 837 838 839 840 841 842 843 72 844 845
	69 32 809 810 811 812 813 814 815 816 817 818 819 820 821 822 823 824 1855 826 827 828 829 830 831 832 833 834 835 836 837 838 839 840 841 842 843 72 844 845
	69 32 809 810 811 812 813 814 815 816 817 818 819 820 821 822 823 824 1856 826 827 828 829 830 831 832 833 834 835 836 837 838 839 840 841 842 843 72 844 845
	69 32 809 810 811 812 813 814 815 816 817 818 819 820 821 822 823 824 1857 826 827 828 829 830 831 832 833 834 835 836 837 838 839 840 841 842 843 72 844 845
	69 32 809 810 811 812 813 814 815 816 817 818 819 820 821 822 823 824 1858 826 827 828 829 830 831 832 833 834 835 836 837 838 839 840 841 842 843 72 844 845
	69 32 809 810 811 812 813 814 815 816 817 818 819 820 821 822 823 824 1859 826 827 828 829 830 831 832 833 834 835 836 837 838 839 840 841 842 843 72 844 845
	64 868 869 873 878 872 287
	64 868 869 874 879 872 287
	64 868 869 875 880 872 287
	64 868 869 876 881 872 287
	64 868 869 877 882 872 287
	0 1 2 4 1860 6 8 1861 1862 1863 1864 1865 1866 1867 1868 1869 1870 1871 1872 1873 1874 1875 1876 1877 1878 1879 1880
	286 287 1881 650 1882 290 293 295 1883 1884
	64 868 1885 1886 1887 287 1888
	286 459 639 290 1889
	286 666 1890 290 664
	286 666 1890 290 1891
	64 1892 1893 1894
	64 868 1885 1895 287
	286 287 650 290 664 1137 1896
	286 287 32 1897 290 664 291
	286 287 32 1897 290 664 291 1898
	286 287 650 290 664 1898
	286 287 650 290 664
	286 287 1899 1900 290 1794
	64 1901 1902 1903
	64 1904 1905
	286 287 1881 650 1882 290 293 295 1906 291 1884
	64 1666 749 1907 1908
	64 1901 1909 1903 1910
	286 651 290 1911
	286 287 650 290 1912 1913 291
	286 287 650 290 1912 1913 291 1898
	286 287 1881 1914 1915 591 1916 1917 290 293 1918 1919 1920
	286 287 650 290 664 1913 1921 1898
	286 287 650 290 664 1913 1921
	286 287 650 290 664 1922 1896
	286 287 650 290 664 1894 1788
	286 287 650 290 664 1894 1788 1898
	286 287 650 290 664 1894 1791
	286 287 650 290 664 1894 1791 1898
	64 1923 274 1924 276 319
	286 287 650 290 293 1925 1926 1927 1928 1929 1930
	286 287 1881 1914 1931 1932 290 293 1933 1918 1919 1884
	64 1840 1934 1833 1935 1936
	286 287 650 290 1937 1938 1939 291 1898
	286 287 650 290 1937 1938 1939 291
	286 287 650 290 1940 1941 291 1898
	286 287 650 290 1940 1941 291
	286 287 650 290 1942 1943 291 1898
	286 287 650 290 1942 1943 291
	286 287 1944 1945 290 664 291
	286 287 1944 1945 290 664 291 1898
	286 699 1946 290 705 1947 1948
	64 1949 1950 1951 591
	64 1840 1934 1935 1688
	286 287 650 290 293 1925 1952 1953 1954 1955 1956
	286 287 650 290 664 1894 1789 1790
	286 287 650 290 664 1894 1789 1790 1898
	286 287 650 290 293 295 1957 1958 1959 1960 1961 1925
	286 287 650 290 293 295 1962 1963 1687 1964
	286 287 650 290 293 295 1925 1965 1966 1967 1968
	286 287 1969 1970 290 293 295 1971 1972 1973 1687 1964
	286 287 650 290 293 295 1974 1973 1687 1975
	286 287 650 290 293 295 1976 1977 1978 1959 1960 1961 1925
	286 287 650 290 1979 1980 1981 1982
	286 287 650 290 1983 1980 1984 1985
	286 287 650 290 1983 1986 1981 1985 1987
	286 287 650 290 293 295 1988 1973 1687 1975
	286 287 650 290 293 295 1971
	286 287 650 290 293 295 1976 1989 1978 1959 1960 1961 1925
	286 287 1881 1914 1931 1932 290 293 295 1990 1991 1918 1919 1884
	286 287 650 290 293 295 1952 1963 1954 1992 1925
	286 287 650 290 293 295 1952 1963 1954 1955 1925
	286 287 1881 1914 1931 1932 290 293 295 1918 1919 1884
	286 287 650 290 293 295 1993 1994 1955 1925
	286 287 650 290 293 295 1995 1977 1978 1959 1960 1961 1925 1996 1997 1998
	286 287 650 290 293 295 1995 1977 1978 1959 1960 1961 1925 1999 1997 1998
	286 287 650 2000 290 2001 2002 291
	286 287 650 290 293 295 2003 1978 1959 1960 1961 1925
	286 287 650 290 293 295 2003 1978 2004 2005 1961 1925
	64 2006 2007 2008 2009 2010 2011
	64 2012 2013 2014
	64 2015 2016 2017 2018 2019 570
	69 2020 2021 2022 2023 82 72 2024 2025 2026
	69 2027 2028 2029 104 462 72 2030 845
	69 2027 2028 2029 104 462 72 2030 2031
	69 2021 2032 72 2024 2033 2026
	69 2021 2034 72 2024 2033 2026
	69 2021 2032 72 2024 2035 2026
	69 2021 2032 72 2024 2036 2026
	69 2021 2034 72 2024 2036 2026
	69 2021 2037 82 72 2024 2025 2026
	69 705 2038 2039 2040 2041 72 2024 2042 2043
	69 705 2044 2039 2040 2041 72 2024 2042 2043
	69 705 2038 2039 2040 2041 72 2024 2045 2043
	69 705 2038 2039 2040 2041 72 2024 2042 2046
	69 705 2044 2039 2040 2041 72 2024 2042 2046
	69 705 2038 2039 2040 2041 72 2024 2045 2047
	69 705 2034 2041 72 2048 2049 2050
	69 2051 705 2052 2053 2054 287 82 72 2055 2056 2057
	69 2051 705 2052 2053 2058 287 82 72 2055 2056 2057
	69 705 2059 2060 2061 2062 2063 2064
	69 705 2053 82 72 2055 2065 2066
	69 705 2053 82 72 2055 2065 2067
	69 705 2034 2041 72 2068 2026
	69 705 2034 2041 72 2068 2050
	69 705 2034 2041 72 2068 2069
	69 705 2070 2041 72 2071 2050
	69 705 2070 2041 72 2071 2026
	69 705 2072 2041 72 2024 861 2042 2073 2074 2075 386 2076
	69 705 2072 2041 72 2024 861 2042 2073 2077 2075 386 865
	69 705 2078 2079 923 2080 72 2081 2082 2083 2084 2085
	69 705 2086 82 72 2071 2087 2088 2089 2090
	69 705 2086 923 72 2071 2087 2088 2091 2092
	64 2093 2094 2095 2096 2097
	64 2098 2099 2094 2095 2096 2097
	64 2098 2100 2101 2102 2094 2095 2096 2097
	64 2098 2100 2101 2103 2104 2105 2106 2107 2094 2095 2096 2097
	64 2108 2109
	64 2110 480 481 1514 2111
	64 2112 2113 2114 2115 2116 2117 2118 2119 2120 480 481 2121
	64 480 481 226 227 228 2122 2123
	64 2110 480 481 1514 2124 2125
	64 2126 744 2127 2128 2129 2130
	64 2131 2132 2133 2134 512
	64 2135 2136 2137 2138 2139 2140 2141 2142 2143
	64 2144 2145 2146 2147 1905
	64 2148 2149 2150 2151 2152 2153
	64 2154 749
	64 2155 2156 2157 2158
	64 222 2159 2160
	64 2161 591
	64 2162 2163 2164 645
	64 2165 222 2166 2167 2168
	64 2169 2170 1894
	64 2171 2172 2173 116
	64 2174 2175 2176 2177 1780
	64 2174 2178 2177 1780
	64 2179 97
	64 703 2180 2181
	64 2182 2183
	64 703 2184 97
	64 703 2180 2185
	64 703 2186 2181 2187
	64 2188 2189 2190 2191 2192
	64 2188 2189 2193 2191 2192
	64 2194 2195
	64 2194 2196
	64 2194 2197
	64 2198 1777 97
	64 2199 2200 2201 97
	64 2202 2203 2204
	286 645 459 1806 290 647 648 649 591
	286 645 459 287 646 290 2205 2206 1786
	286 645 459 287 646 290 2207 448 1786
	64 2208 2209
	64 2210 287
	64 2211 2212 287 104
	64 2213 2214 679
	64 2215 2216 2217 2218 2219 2220
	64 2221 2222 2223
	31 32 2224 2225 2226 35 2227 2228 2229
	69 32 666 668 2230 2231 72 2232 2233 2234
	69 2235 2236 2237 2238 2239 72 2240 2241 2242
	64 2243 2244 2245 2246 2247 2248
	64 2249 744 2250 2251 591
	64 2252 744 2250 2251 591
	64 2249 1687 2250 2251 591
	64 2253 2254 2255 2256 2257 2258 2259 287 1925
	69 2260 2261 2262 2263 2264 850 2265 2266 72 2267 2268
	69 2269 2270 2271 2272 2273 72 2274 2275 705 763 2276
	64 2277 2138 2139 2140 2278 2141 2143 2137
	64 2279 2280 2281 2282
	64 2283 2284 2285 2286 2287 2288 2289
	2290 2291 2292 2293 2294 2295
	2290 2291 2292 2293 2294 2296
	64 2279 2297 2281 2298
	64 2299 2300 2301 2302
	64 2299 2300 2303 2302
	64 2299 2300 2304 2302
	64 2299 2300 2305 2302
	64 2299 2300 2306 2307 2303 2308
	64 2309 2310 2311 2312 2313 2314
	64 2309 2310 2311 2315 2313 2314
	64 2316 2317 2318 2319
	64 2320 2321 2322 2323 2324 2325 2326 2327 2328
	64 2329 2330 2331 2332 2333
	"""
}
