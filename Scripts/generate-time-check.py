#!/usr/bin/env python3
"""Usage: generate-time-check.py [--runs N] [--large-memory-runs N] [--limit RATIO] [--memory-limit RATIO]
                                [--large-memory-limit RATIO] [--size-limit RATIO] [--shapes NAME,…]
                                [--growth NAME,…] [--growth-runs N] [--growth-limit RATIO] [--summary FILE]
                                [--same-sources] [--report-time] [--report-growth-time] [--report-measures]
                                [--report-only]
                                [--base-name NAME]
                                BASE_TOOL HEAD_TOOL DIRECTORY
       generate-time-check.py --growth-instructions [--growth NAME,…] [--growth-limit RATIO] [--summary FILE]
                                [--report-measures]
                                HEAD_TOOL DIRECTORY
       generate-time-check.py --self-test DIRECTORY

Compares how long two builds of `SafeDITool` take to `generate` synthetic dependency graphs, and exits 1 when
HEAD_TOOL takes RATIO (default 2) times as long as BASE_TOOL, or longer, on any of them, or needs MEMORY-LIMIT (default
1.3) times its peak memory, in the timed runs or in runs with one allocator arena, or, on the shapes whose peak is the
largest, LARGE-MEMORY-LIMIT (default 1.1) times its peak with one allocator arena.
"Check Generate Time on Linux"
in ci.yml runs it with main's tool as BASE_TOOL and the change's as HEAD_TOOL, so a change that makes generation several
times slower is seen before it lands, not when an adopter's build slows down.

With `--report-time`, a shape's wall time over its limit against the base is listed apart and printed as a warning,
and does not make the check exit 1: one tool's wall time differs between runners and between runs of one runner, so
such a finding is settled by reading the figures, never by running again. `--report-growth-time` does the same for a
growth row's wall time at more layers, which CI does not pass: a row's time is the one measure that sees work that
grows and writes nothing more. With `--report-measures`, which CI passes, every measure over its limit is reported so
and none fails: wall time, peak memory, `.safedi` size and a growth row's time, memory, size and code. A change that
moved one was answered by a commit that moved a limit and a run of every check again, which found no defect a reader
of the figures would not. A shape or a row the head tool cannot generate, or does not finish, fails under each of the
three. `--growth-instructions` counts the instructions HEAD_TOOL executes generating each growth row at its two
numbers of layers (callgrind, so `valgrind` and a C compiler must be installed), and finds a row over its limit when
the larger graph took the row's "instructions" limit times the smaller's, else its "time" limit, else
`--growth-limit`: one tool's count on one graph is the same on every run to within a thousandth, so a row's count shows
work that grows and writes nothing more where its wall time shows noise. Such a row exits 1, or is reported under
`--report-measures`; a row whose instructions could not be counted always exits 1. With
`--report-only` no finding fails, which is how CI compares the change's tool with the newest release's (`--base-name`
names that base in the report's first line). CI posts the reports as one comment on the pull request.

It also compares the size of each module's `.safedi` file, which every build system that runs `generate` per module
stores, uploads to its cache and reads back for each module above it, and exits 1 when a module's file from HEAD_TOOL
is RATIO (`--size-limit`, default 2) times the size of BASE_TOOL's, or larger, and also more than 4 KB larger, since a
few bytes more of a small file are not what the check is for. Storing seam signatures in the module info once made
E24-fill's `Feature.safedi` 400 times the size it had been, and no check saw it. A module listed with an accepted size
(`ACCEPTED_MODULE_INFO_BYTES`) passes while HEAD_TOOL's file is at most that many bytes, whatever the ratio.

A shape with a code ceiling (`CODE_CEILINGS`) reports, and fails nothing on, HEAD_TOOL writing more characters of
generated code, over all its modules, than the ceiling, whatever BASE_TOOL writes: a ratio against a release that writes
a copy of a mock for each path through its cycles cannot tell a change that removes those copies from one that keeps
them, so the figure is read beside each change that lays such a shape's roots out.

DIRECTORY, which must not exist, receives the shapes' sources and each run's output; keep it out of the system
temporary directory. Each shape is generated as Bazel and Tuist generate: `generate --combined-output
--module-info-output` once per module, in dependency order, each module reading the `.safedi` files of the modules
beneath it. A shape's time is the sum over its modules.

The shapes (every name invented; `--shapes` picks among them, default all):
  E16-seam, E24-seam   `Home` builds screens 0–3 through `Instantiator`s; screen i, in layer i / 4, builds its model
                       and the three screens of the next layer other than the one at its own position; the last
                       layer's models take `any Api`, which no type of their module fulfills. `Home` is a seam
                       (`generateDependencyTree: true`) in module `Feature`, and module `App` declares the root and
                       the type that fulfills `any Api`. The number is the count of screens, so E24 is six layers
                       deep and has 3^6 paths.
  E32-inline           the same graph, eight layers deep, with every type in the root's module and no seam.
  D20                  twenty screens with the same edges, each a seam in a module of its own, and a root with a
                       generated mock in module `App`: 22 modules.
  E24-public-mock      E24-seam with a public mock: `Home` is also `generateMock: .public`, every other type of
                       `Feature` but `Service` is `internal`, so `App` cannot build `Home`'s tree, and `App`'s root
                       generates a mock, which calls `Home`'s public mock and fills its hole with `LiveApi`.
  E24-fill             E24-seam with holes at every level: each screen also instantiates `any Store`, which only
                       `LiveStore` in `App` fulfills, so `App` fills two holes with places in every layer.
  E24-sendable-builder E24-seam built through `SendableInstantiator`s, with every type `Sendable`, so the hole's
                       places are inside `@Sendable` functions and `Home` takes, and `App` fills, `@Sendable`
                       builder structs.
  E24-lazy             E24-seam whose root holds `service` as a `LazilyInstantiated`, which the screens receive by
                       value and the models as the wrapper, and whose screens each hold their model as a
                       `LazilyInstantiated`.
  I800-seam            eight hundred seams that reach none of one another in module `Feature`, seam i
                       instantiating model i, both receiving `Service`, and a root in module `App` that instantiates
                       `Service` and every seam. Computing a module's seam signatures once took time that grew with
                       the square of its seams, which made this shape take 2.6 times as long on Linux.
  H1200-seam           twelve hundred seams in module `Feature`, seam i instantiating leaf i and `any Api`, which
                       only `DefaultApi` in module `App` fulfills, so each seam has a hole and the root in `App`,
                       which instantiates every seam, fills twelve hundred of them.
  SC400-seam-calls-with-fills
                       four hundred seams in module `Feature`, seam i instantiating leaf i and `any Api`; in module
                       `Mid`, `DefaultApi`, which fulfills `Api` and receives `Token`, and four hundred seams, seam i
                       instantiating `Token` and seam i of `Feature`, so each seam of `Mid` calls a seam of another
                       module from its own tree and fills its hole with a value that reads what the calling seam
                       declares; and a root in module `App` that instantiates every seam of `Mid`. No other shape
                       has a seam whose own tree calls a seam with a fill.
  M80x80-calling-mocks eighty protocols in module `Base`; `F` in module `Feat`, `generateMock: .public`, instantiating
                       one value of each, none of which its module fulfills; and in module `App` an implementation
                       of each protocol and eighty types with `generateMock: true` that each instantiate `F`, so
                       each of the eighty mocks calls the public mock of `F` and fills eighty hole types. At thirty
                       of each a run took 0.16 s, too near the 0.1 s a shape must lose before it can fail.
  R10x10-referenced-modules
                       ten layers of ten modules, each depending on every module of the layer beneath and declaring a
                       seam and twenty plain types, and module `App`, whose root builds the top layer's seams: 101
                       modules, run as the Bazel rule runs them (`--module-info-views-refer-to-modules`), so each
                       module reads every module beneath once per file it lists. Comparing each module's entry by
                       encoding it once per file that carried it took a seventh of this shape's time.

The four shapes below are the ones whose peak memory is the largest, each one module with no seam, as a project that
has not adopted seams writes its graph. They are also held to the tighter memory limit (see "Peak memory"):
  S12-mocks            twelve screens, each holding `Instantiator`s of three other screens drawn at random from a fixed
                       seed, some declaring, receiving or optionally receiving `Context`, and a root that builds
                       screen 0. Every type has `generateMock: true`, so each of the thirteen mocks holds a tree of
                       the whole graph beneath it.
  S16                  the same graph at sixteen screens from another seed, without mocks: the production tree of a
                       graph whose screens reach one another.
  E32-inline-mocks     E32-inline with `generateMock: true` on `Home` and on each of the thirty-two screens.
  C1500-mock-chain     a root with `generateMock: true` whose `Instantiator` builds feature 0, which builds feature
                       1, and so on for 1,500 features, each receiving `Service`: one tree 1,500 levels deep.
  A300-app             one module shaped as a large app's: a root that instantiates sixty values and holds an
                       `Instantiator` of feature 0; three hundred features in a tree, each instantiating three
                       values and holding `Instantiator`s of its three children and of about twenty of three
                       thousand leaves, drawn from a fixed seed, so most leaves are reached from several features;
                       each leaf instantiates a model of its own. 2.4.4's first gate head took 4.4 times 2.4.3's
                       time here, from work per function that grew with the declarations walked.
  CH1500-chain         C1500-mock-chain's chain under the module's root, without a mock.
  RG600-ring           a root above a ring of 600 screens, each receiving `Service` and holding an `Instantiator`
                       of the next, the last one's of the first.
  SH100-self-holding   a root above a chain of 100 screens, each built by value or, every other one, through an
                       `Instantiator` under its own label, receiving `Service`, holding an `Instantiator` of its own
                       type under another label and building the next: a type that re-enters itself as another
                       property, whose code 2.4.4 writes with a function for the inner property.
  ORD400-ordinary      an ordinary module: 400 screens in layers of four, each forwarding `id`, building its own view
                       model and repository, and opening two or three screens of the next layer, drawn from a fixed
                       seed, through `Instantiator`s; every third builds `avatar`, a constant with a child.
  RT20-roots-over-tree one module with no mock, seam or cycle: 1,000 types in a tree of three children each, every
                       type instantiating its children by value, and twenty roots, each instantiating the tree's
                       first type, so every root builds all of it. 2.4.4 kept each root's tree, records and layout
                       until the process ended, beside every root after it: 1.69 times 2.4.3's peak memory here
                       (159 MB against 94 MB on a four-core Linux machine).
  RT100-roots-over-tree
                       the same with a hundred roots: 2.4.4 took 2.16 times 2.4.3's peak (562 MB against 260 MB).
  APP100x800x3         a module shaped as an app is: a root holding 60 values above a tree of 100 features, three
                       to a feature, each holding three values, and 800 leaf screens with a child each, every one
                       opened by three features drawn from a fixed seed.
  APP300x3000x3        the same at 300 features, two to a feature, and 3,000 leaf screens.
  MR20x1000-many-roots one module with no seam or mock and twenty roots, as an app with extensions writes its graph:
                       1,000 screens in a binary tree of `Instantiator`s, each receiving `Service`, and twenty roots
                       that each instantiate `Service` and hold an `Instantiator` of the first screen. Every other
                       shape has one root, so a release that held each root's work until the module was done grew
                       this shape's peak memory 1.8 times and no shape saw it.
The ORD and APP shapes fail at 1.15 times the base's wall time or peak memory (`SHAPE_LIMITS`), MR20x1000-many-roots
at 1.15 times its peak memory, the others at the limits above. A memory limit of a shape's own is held on its runs
with one allocator arena alone, as E24-public-mock's is ("Peak memory" below says why the timed runs cannot carry it).

A head tool that is the base tool is not compared with it: when the two files hold the same bytes, or the caller
passes `--same-sources` because no file the tool is built from differs between the two commits, the table says so and
only the growth rows, which measure the head tool alone, run. Such a comparison can fail on nothing but the noise of
its own measurement.

How it measures: one untimed run of each tool per shape, then N (default 5) timed runs of each, alternating base and
head so that a busy moment on the machine falls on both. The figure compared is the median wall time. CPU time (user
plus system, of the tool's processes) is printed beside it, since a wall time alone cannot tell a slower tool from a
busier machine. A shape fails only when the head's median is also more than 0.1 s above the base's, because below
that the time is the processes starting, not the generator.

Peak memory is each `generate` process's maximum resident set size, which the operating system reports for a child
when it exits (`getrusage` through `os.wait4`). That figure starts at the resident size of the process the child was
started from, so the tool is started from a small launcher (`LAUNCHER`, a fresh Python of about 10 MB) that waits for
it and writes what it used, never from this process, whose own size would otherwise be every small run's peak. A
shape's figure is the largest of its modules', and the figure compared
is its median over the timed runs. Its limit is tighter than time's: a shape fails when the
head's median peak is MEMORY-LIMIT times the base's or more, and also more than 8 MB above it, because below that the
peak is the process's own start, not the generator's work.

The four large shapes are also held to LARGE-MEMORY-LIMIT, with the same 8 MB, on another figure: they are where a
build's memory is decided, and each once peaked at 1.5 to 4.5 times what it needs now, so a tenth more on one of
them is a tenth more on the largest module of a project shaped like it. The timed runs' peaks cannot carry a limit
of a tenth. glibc gives each thread that allocates an arena of its own when another thread holds the one it tried,
and how many arenas a run ends with, and what each keeps, differs from run to run of one tool on one graph: 264
runs of one build of C1500-mock-chain on a four-core Linux machine peaked at one of two levels, 225 to 240 MB or 260
to 272 MB, about two in five at the lower. Medians of eleven of those runs were 0.90 to 1.12 times one another, and
of the 552 pairs of the 24 sets of eleven, 26 were a tenth apart: the check failed a change that used no more memory
(1.12 times), and the lowest peak of eleven did little better, a tenth apart in 16 of the 552. Running the tool on
one thread, and with address space layout randomization off, left both levels. With one arena
(`MALLOC_ARENA_MAX=1`), 22 runs of that build peaked between 214.7 and 217.9 MB, and eleven runs of each other large
shape within 1.3% of one another.

So the large shapes take LARGE-MEMORY-RUNS (default 5) more runs of each tool, alternating, with `MALLOC_ARENA_MAX=1`
in the tool's environment, and the figure held to LARGE-MEMORY-LIMIT is the median peak of those. They are runs of
their own because one arena makes the tool's threads wait on one another (E32-inline-mocks took 2.4 s where it takes
1.3 s), so their times are not compared. Their peaks are printed, lowest first, beside the median of the timed
runs, which is held to MEMORY-LIMIT as every shape's is. What this figure cannot see: a change that allocates no
more but leaves more unused in the arenas, as by allocating from more threads at once, is seen only at MEMORY-LIMIT.
The variable is glibc's, so on macOS these runs measure what the timed runs do. Where a large shape peaks under 80 MB,
a tenth of it is under the 8 MB, which then decides the shape: S16 peaked at 67 MB with one arena on that machine and
failed from about 1.12 times, and at 146.7 MB in CI's container, where the tenth decides. Why the two machines differ
on that shape is not known.

Every other shape takes those runs with one arena too, and is held to MEMORY-LIMIT, or its own memory limit, on their
median as well as on its timed runs' (`ONE_ARENA_SHAPES`). Neither figure does the other's work. The timed runs' peak
sits at one of several levels for one tool on one graph: CH1500-chain read about 76 MB or about 100 MB with one tool,
and so 1.34 times a base that used as much; its figure with one arena says whether the tool allocated more. And one
arena reuses what a tool freed, so it hides what the timed runs show: a tool made to generate twice and hold the first
result read 1.02 times its base with one arena on CH1500-chain and 1.01 on APP300x3000x3, and 1.23 and 1.32 in the
timed runs; of six shapes only S12-mocks was over its limit with one arena (1.24 against 1.1). A tool that held a
second parse of the module was under every memory limit on both figures (1.02 to 1.11). One arena is not level
either: one tool's CH1500-chain median read 75.3 MB and, in another hour, 71.8 MB. So a reader of a row over its
limit on one figure reads the other beside it.

E24-public-mock is judged on the runs with one arena alone, at MEMORY-LIMIT. Its timed runs' peak moves by more than
the limit between runs of one tool on one machine: on one commit its base tool's median peak read 186.5 MB and, half
an hour later, 143.5 MB, and that difference failed a check of a change that had not touched memory, twice. Its timed
peak is still printed, and is not compared.

Growth: the comparison above holds a change to what main does, so it passes a shape that main already generates in
time that grows by a factor with each layer of the graph, and such a shape cannot be made large enough to matter
without taking minutes. The growth rows hold HEAD_TOOL alone to how its work grows. Each row is one shape built at a
number of layers and at two layers more, generated by HEAD_TOOL; the row fails when the larger graph takes
GROWTH-LIMIT (default 2) times the smaller one's wall time or more, or that many times its peak memory, its
`.safedi` bytes (summed over the modules) or its generated code's bytes, and is also over the measure's floor above
it (0.1 s, 8 MB, 4 KB). But for T, TS, TC, TW and DC, whose larger graph is two or three times the smaller one and whose
limits are that multiple's, the two graphs differ by a third of the smaller one's layers or less, so work that grows
with the graph stays far under 2, and work that grows by a factor of 1.5 or more per layer is over it: no base build
is needed, and a busy machine slows both graphs alike. Time is the median of GROWTH-RUNS (default 3) alternating
runs after one untimed run of each graph, and peak memory the median of as many more alternating runs with one
allocator arena (`MALLOC_ARENA_MAX=1`), whose times are not read. With the default arenas the smaller graph's peak
moves by a quarter between runs of one tool: on one commit TC read 101.0 MB at 2 layers in one CI run and 77.3 MB in
the next, against 165.3 MB and 165.5 MB at 4, so the row passed at 1.64 and failed at 2.14. A run still going after
300 s is stopped and fails its row.
`--growth` picks among the rows (default all; `none` runs none, as `--shapes none` runs no comparison):
  P-seam-hole-at-every-screen  module `Feature`: a seam over layers of six screens, each holding `Instantiator`s of
                               three screens of the next layer, instantiating `any Tracker`, which only `LiveTracker`
                               in module `App` fulfills, and receiving `service`. Every screen is a place of the hole.
  PD-seam-hole-at-every-screen-of-deep-library
                               the same at ten and twelve layers, each screen opening two of the next layer, so that
                               1,023 and 4,095 paths lead to a place: what each path costs once the paths are most of
                               the work, which six and eight layers don't show.
  L-label-declared-again       one module: layers of four screens, each holding `Instantiator`s of three screens of
                               the next layer and instantiating `model`, of a type of its own, and `viewModel`, which
                               receives it. Validation once kept one answer per path to a screen, since the label is
                               declared again beneath every screen with another type.
  K-mock-at-every-screen       one module: layers of four screens, each holding `Instantiator`s of three screens of
                               the next layer, every screen with `generateMock: true`.
  M-public-mock-layers         module `Feature`: layers of four screens, each holding `Instantiator`s of three screens
                               of the next layer and receiving `service`, the first a public mock
                               (`generateMock: .public`); module `App`: a root whose generated mock calls it.
  MH-public-mock-hole-at-every-screen
                               the same, with every screen also instantiating `any Tracker`, which only `LiveTracker`
                               in `App` fulfills, so every screen is a place of the mock's builder.
  PP-plans-of-public-mocks-over-shared-chain
                               module `Feature`: public mocks that each build the first of one chain of types; module
                               `App`: one mock that calls them all, generated as the SwiftPM plugin generates it.
  DP-public-mock-over-dense-loop
                               one module: a public mock over a loop of types that each instantiate an `Engine` nothing
                               fulfills and hold an `Instantiator` of every other type of the loop.
  RP-public-mock-over-ring     the same, where each type holds an `Instantiator` of the next two of a ring.
  RL-public-mock-over-ring-that-hands-label-on
                               the same ring, where every other type receives a label that the types between declare.
  SP-public-mocks-with-places-over-shared-chain
                               one module: public mocks that each build the first of one chain of types, the last of
                               which instantiates an `Engine` nothing fulfills.
  CP-chain-of-public-mocks-with-places
                               one module: a chain of public mocks, each of which builds the next and instantiates an
                               `Engine` nothing fulfills.
  LP-loop-of-public-mocks-with-places
                               one module: a loop of public mocks, each of which holds an `Instantiator` of the next and
                               instantiates an `Engine` nothing fulfills.
  Q-seam-own-module-paths      module `Feature`: layers of four screens, each receiving `service` and holding
                               `Instantiator`s of three screens of the next layer, every screen of the first layer a
                               seam, and no hole; module `App`: the root, which instantiates the first seam.
  B-cycles-through-instantiators
                               module `Feature`: layers of three screens, each holding `Instantiator`s of the three
                               screens of the next layer and of the screen at its own position in the layer before,
                               the last layer's of a first-layer screen instead, so the graph is cycles through
                               `Instantiator`s; module `App`: the root, which builds the tree.
  W-ring-of-screens-that-open-each-other
                               one module: two layers of screens, the row's number the screens per layer, each
                               first-layer screen holding `Instantiator`s of three second-layer screens and each
                               second-layer screen one of the next first-layer screen, so the screens form one ring
                               of cycles through `Instantiator`s that grows with the width, not the depth.
  WL-ring-of-screens-receiving-labels
                               one module: a root that instantiates 400 services, each under a label of its own, and
                               holds an `Instantiator` of the first of a ring of screens, fifty for each of the row's
                               number. Each screen receives two of the services, in turn, and holds an `Instantiator`
                               of the next screen, the last one's of the first, so every screen is a level deeper on
                               one cycle and looks its services up past every screen above it. Its larger graph is
                               twice its smaller one.
  BM-mocks-of-cycles-through-instantiators
                               the same graph with `generateMock: true` on every screen and on the root.
  F9-public-mock-seam-chain
                               a chain of modules, the row's number its length, each declaring three seams with
                               public mocks that instantiate `any Api`, which only module `App` fulfills, and every
                               seam of the next module both as itself and as an `Instantiator`; module `App`: the
                               mocked root, which builds the first seam.
  LB-chain-of-libraries-filling-previous-screen
                               a chain of libraries, the row's number its length above the first. The first one's
                               screen has a place. Each other library declares a screen that holds an `Instantiator`
                               of the screen before, and a type that fills the place the library before leaves open,
                               holds that `Instantiator` too and leaves a place of its own open, which module `App`
                               fills at the end. Each library's file stores the way to its places.
  H-seam-holes-in-cycles       module `Feature`: layers of two screens, each instantiating `any Tracker`, which only
                               module `App` fulfills, and holding `Instantiator`s of the next layer's screens and of
                               a screen of the layer before, the last layer's of a first-layer screen instead; every
                               first-layer screen is a seam, so the seams' own trees hold cycles.
  O-only-if-available-at-every-screen, R-received-instantiator-at-every-screen, N-rename-at-every-screen
                               one module (`shape_census`): layers of three screens, each holding `Instantiator`s of
                               every screen of the next layer and receiving `service`, with, at every screen, an
                               `@Instantiated(onlyIfAvailable: true)` that nothing fulfills (O), a receive of the
                               `Instantiator` declared two layers up (R), or a rename of `service` (N).
  V-renames-in-alternate-layers, VO-only-if-available-renames-in-alternate-layers
                               one module: layers of four screens, each holding `Instantiator`s of three screens of
                               the next layer and receiving `service`; every screen of an odd layer renames `service`
                               and every screen of an even layer below the first receives the rename (V: a required
                               rename read only if available; VO: an only-if-available rename that is required).
  PR-parents-router            one module: layers of three screens, each holding `Instantiator`s of every screen of
                               the next layer, instantiating a `Router` under its layer's label and receiving the
                               one its parents declare.
  PRS-seam-parents-router      the same screens under a seam `Home` of module `Feature`, whose tree its own module
                               lays out; module `App`: the root, which builds `Home`.
  T-leaves-reached-twice-at-depth
                               one module: a chain of screens, a hundred for each of the row's number, each holding
                               an `Instantiator` of the next screen and `Instantiator`s of ten leaves of its own and
                               of the ten of the screen before, so every leaf is reached twice, one screen apart.
                               Its larger graph is three times its smaller one, so its limits are that tripling's.
  CH-chain-of-instantiators    one module: the module's root above a chain of features, the row's number its
                               length, each receiving `service` and building the next through an `Instantiator`,
                               C1500-mock-chain without the mock. It compares 1,000 features with 2,000.
  RG-ring-of-instantiators     one module: the root instantiates `service` and holds an `Instantiator` of the first
                               of a ring of screens, the row's number its length, each receiving `service` and
                               holding an `Instantiator` of the next, the last one's of the first. It compares 1,000
                               screens with 2,000.
  RAC-ring-with-actors         one module: the root holds an `Instantiator` of every screen of a ring, the row's number
                               its length. Each screen builds an actor that receives the builder of the next screen,
                               which the actor's function makes itself. It compares 500 screens with 1,000.
  RNA-nested-loops-with-actors one module: a chain of pages, the row's number its length, each with a loop of its own and
                               an actor that receives the builder of the page's before it, so each page's functions
                               stand inside the function of the page before it. It compares 160 pages with 320.
  SS-seams-over-one-shared-tree
                               one module: a binary tree of 200 types, each receiving `service`, and the row's number
                               of seams, each receiving `service` and instantiating the tree's first type, so every
                               seam writes the whole tree. It compares 20 seams with 40.
  RA-app-roots-beside-each-other
                               one module: as many roots of an app as the row's number, each building a model and a
                               service of its own. What is asked of the whole module for each root grows with the roots
                               times the types. It compares 400 roots with 800.
  RL-library-types-beside-each-other
                               the shape I800-seam (`shape_i`): module `Feature` with as many seams as the row's number,
                               each building a model of its own, and a root in `App` that builds them all. It compares
                               400 seams with 800.
  DC-chain-of-declarations-at-depth
                               one module: a chain of screens, two thousand for each of the row's number, each
                               instantiating the next, so the last has every other one above it. Its larger graph is
                               twice its smaller one, so its limits are that doubling's.
  LC-chain-inside-lazy-cycle-function
                               one module: a root that instantiates `Cycle`, which instantiates the first of a chain of
                               features, 3,200 for each of the row's number, each instantiating the next, and holds an
                               `Instantiator` of `Reopener`, which instantiates `Cycle` again, so the chain is inside
                               the function a lazy cycle closes on. Its larger graph is twice its smaller one, so its
                               limits are that doubling's.
  DL-deep-lazy-cycle           one module: a root that instantiates `mark` and holds an `Instantiator` of the first of
                               a chain of features, the row's number its length, each instantiating the next; the
                               first receives `mark`, and the last declares `mark` again and holds an `Instantiator`
                               of the first, a lazy cycle through the chain. It compares 300 features with 600.
  LSH-seam-layered-screens-opening-screen-above-hole-at-leaves
                               module `Feature`: a seam over layers of two screens, each instantiating both screens of
                               the next layer and each below the first holding an `Instantiator` of the first screen
                               of the layer above; each last-layer screen's leaf instantiates `any Api`, which only
                               module `App` fulfills, so every leaf is a place of the seam's hole, reached again
                               beneath every link up.
  LST-layered-screens-opening-screen-above-over-twin-cycle
                               one module: LS's layers of two screens over a cycle whose member is declared twice,
                               lazily and by value, beneath every last-layer screen. It compares four layers with six.
  TS-leaves-reached-from-two-screens
                               one module: a root that instantiates `First`, `Even`, `Odd` and `Third`. `First` and
                               `Third` each instantiate every leaf, eight hundred for each of the row's number, and
                               `Even` and `Odd` every other one, so each leaf is reached three times and what `Third`
                               finds remembered of its leaves alternates between two screens. Its larger graph is
                               twice its smaller one, so its limits are that doubling's.
  TC-leaves-reached-three-times-down-chain
                               one module: a chain of screens, 250 for each of the row's number, each
                               holding `Instantiator`s of a leaf of its own and of the leaves of the two screens
                               before, and then one of the next screen, so every leaf is reached three times, one
                               screen apart, before the walk goes deeper. Its larger graph is twice its smaller one,
                               so its limits are that doubling's.
  TW-components-on-two-wide-screens
                               one module: a root that instantiates 400 values and holds an `Instantiator` of each of
                               40 screens. Each screen instantiates its own components, 25 for each of the row's
                               number, and those of the screen before it, so every component is on two screens; each
                               component receives one of the root's values and instantiates a model of its own. Its
                               larger graph is twice its smaller one, so its limits are that doubling's.
  BL-back-links-to-feature-entries
                               one module: a root that holds an `Instantiator` of each of six features' entries. Each
                               entry instantiates a state of its feature's own type under one label, which its
                               feature's nine screens in three layers receive, and holds `Instantiator`s of the entry
                               of the feature before it and of the feature three before it. In as many features as
                               the row's number, the last screen holds an `Instantiator` of its feature's entry: a
                               link back.
  BL4-back-links-to-most-feature-entries
                               the same at four and six links, where the time left is tree building's, whose limit
                               the row records.
  BLO-back-links-with-state-only-if-available
                               the same at one and three links, with each screen receiving its feature's state only
                               if available, which validation still walks once for each path through the links: the
                               row records that growth.
  BLS-back-links-with-feature-labels-over-shared-tree
                               one module: a root over sixty features, each an entry and three screens, the last of
                               which holds an `Instantiator` of its entry, a link back, and one of a tree of 1,000
                               types every feature opens. Each entry instantiates 5 values, and at the larger size
                               25, under labels every feature declares with types of its own, which its screens
                               receive.
  LPB-lifelike-chain-with-back-edges
                               LP's chain (`shape_lifelike_chain` with `back_edges`) in which a tenth of the screens
                               below a feature's first layer hold an `Instantiator` of a screen of a layer above,
                               and each feature's last screen opens itself: the navigation cycles of an app, which
                               most mock roots of the chain then enter.
  MB-calling-mocks-of-many-hole-types
                               `shape_m`: eighty mocks in module `App` that each call the public mock of `F` in
                               `Feat`, which takes a builder for each of the row's number of hole types, 40 and 80,
                               and fill them all. Its larger graph is twice its smaller one, so its limits are that
                               doubling's.
  AF-feature-module-mocks      `shape_feature_module_mocks`: module `Core` and an app's feature module of screens with
                               generated mocks, 60 and 120 of them in four layers, each opening two or three of the
                               next. Half the mocks spell `@MainActor`, and every view model holds a
                               `SendableInstantiator` of one of five shared workers: the two reasons an app's mocks
                               write their shared functions again. Each screen's tree receives 24 services, so its
                               mocks' overrides are as wide as an app's. Its larger graph is twice its smaller one, so
                               its limits are that doubling's.
  LP-lifelike-chain-under-the-plugin
                               `shape_lifelike_chain`: module `Core`, a chain of feature modules, the row's number its
                               length, and module `App`. Each feature is a seam with a public mock that opens thirty
                               screens with generated mocks, in four layers, and the seam of the feature before it.
                               The last feature alone is generated, as the SwiftPM plugin generates it, in a chain of
                               five features and in a chain of ten.

As the SwiftPM plugin generates: every other row is generated per module with `.safedi` files, as the comparison's
shapes are. A Swift package's modules write none: the SafeDIGenerator plugin hands each module's `generate` the sources
of every module beneath it. A module of a shape that is named for another one and `ADDED_DIRECTORY` is a directory the
other's configuration adds: the plugin lists its file among the inputs and no target of the graph has it. A row that
names a module is generated that way, the named module alone: the check writes
what the plugin writes (`InputSwiftFiles.csv`, which lists the module's file and the file of every module beneath it,
relative to the package, and the target graph beside it), runs the plugin's `scan`, which is not timed, and then times
the plugin's `generate` command, with `DEBUG` as the target's one condition (`createBuildCommands` in
`Plugins/SafeDIGenerator/SafeDIGenerateDependencyTree.swift` builds both commands). The row's `.safedi` bytes are 0,
and its code is every file of the module's output directory. Such a row names both its numbers of layers: one
module's `generate` is short, so two more layers of it differ by less than a busy machine does. This one's larger
chain has twice the features, so work that grows with the chain is at 2, and the row always carries limits: they are
not growth to remove, but what the feature on top may take when every feature beneath it is one more layer.

Any other row whose growth is known and not yet removed carries limits of its own (`GROWTH_ROWS`), each what it
measured with room for noise, which the change that removes the growth deletes. Add a row with each change that
removes growth of this kind, for the shape it fixed.

A shape the base tool cannot generate (a new attribute, say) is reported and not compared. A shape the head tool cannot
generate fails the check: the shapes are valid SafeDI, so either the change broke them or they need updating with it.

Exit status: 0 no shape, module or growth row at or over a limit; 1 one is, or the head tool failed on one; 2 usage,
or DIRECTORY exists.

--self-test DIRECTORY runs the comparison and the growth rows with stand-in tools (which sleep, hold memory and write
files that grow with the types a module declares) and checks each verdict above.
"""
import hashlib
import json
import os
import random
import signal
import statistics
import subprocess
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor

NOISE_FLOOR_SECONDS = 0.1
MEMORY_NOISE_FLOOR_BYTES = 8 * 1024 * 1024
# `ru_maxrss` is in kilobytes on Linux and in bytes on macOS.
MAXRSS_BYTES = 1 if sys.platform == "darwin" else 1024

# Starts the command after its first argument, waits for it, writes its user seconds, system seconds and maximum
# resident set size to the file its first argument names, and exits as the command did. It runs in a Python of its
# own, so the command's peak memory starts at this small process's, not at the check's.
LAUNCHER = """import os, sys
process = os.posix_spawn(sys.argv[2], sys.argv[2:], os.environ)
_, status, usage = os.wait4(process, 0)
with open(sys.argv[1], "w") as handle:
    handle.write(f"{usage.ru_utime} {usage.ru_stime} {usage.ru_maxrss}")
code = os.waitstatus_to_exitcode(status)
sys.exit(code if code >= 0 else 128 - code)
"""
SIZE_NOISE_FLOOR_BYTES = 4096
# Sizes accepted for one change, by shape and module: a listed module passes while the head's file is at most this many
# bytes, whatever its ratio to the base's. Above it, and for every other module, the ratio limit holds. An entry is
# for the one change that grows a file on purpose: once that change is on main, main's own tool is the base and
# writes files of that size, so the entry is removed. None is needed now.
ACCEPTED_MODULE_INFO_BYTES = {}
# Characters of generated code, over every module, that HEAD_TOOL is reported writing more than, for a shape: advisory,
# failing nothing. A ceiling is what the shape writes today and only falls: a change that writes less lowers it to its
# new figure, and none raises it.
CODE_CEILINGS = {
    # S12-mocks: the 2.4.5 release writes a copy of a mock for each path through its cycles of `Instantiator`s,
    # 26,541,019 characters for 13 mocks of 13 types. Node records lay out all 13 roots, with one function per type:
    # 246,444 characters.
    "S12-mocks": 246_444,
}


# MARK: Shapes


def declaration(attribute, name, properties, conformances="Instantiable", access="public ", initializer_access="public "):
    """One `@Instantiable` class whose initializer takes and stores `properties`: (macro, label, type) each."""
    parameters = ", ".join(f"{label}: {type_}" for _, label, type_ in properties)
    lines = [attribute, f"{access}final class {name}: {conformances} {{", f"\t{initializer_access}init({parameters}) {{"]
    lines += [f"\t\tself.{label} = {label}" for _, label, _ in properties]
    lines += ["\t}", ""]
    lines += [f"\t{macro} {initializer_access}let {label}: {type_}" for macro, label, type_ in properties]
    lines += ["}", ""]
    return "\n".join(lines) + "\n"


def builder(screen, wrapper="Instantiator"):
    return ("@Instantiated", f"screen{screen}Builder", f"{wrapper}<Screen{screen}>")


def next_layer(screen, count):
    """The screens `screen` builds: the next layer's, except the one at its own position; none from the last layer."""
    layer = screen // 4
    if layer == count // 4 - 1:
        return []
    else:
        return [(layer + 1) * 4 + position for position in range(4) if position != screen % 4]


def shape_e(count, seam, variant=None):
    """Returns the shape's modules, in build order: (name, the modules it depends on, its source).

    `variant` is None, or one of "public-mock", "fill", "sendable-builder", "lazy" and "mocks", as the module's
    docstring describes them."""
    sendable = variant == "sendable-builder"
    conformances = "Instantiable, Sendable" if sendable else "Instantiable"
    wrapper = "SendableInstantiator" if sendable else "Instantiator"
    # A type of `Feature` that `App` names stays public; under a public mock, the rest of the tree is internal.
    inner = {"access": "", "initializer_access": ""} if variant == "public-mock" else {}
    protocols = "public protocol Api: AnyObject, Sendable {}\n\n" if sendable else "public protocol Api: AnyObject {}\n\n"
    if variant == "fill":
        protocols += "public protocol Store: AnyObject {}\n\n"
    feature = "import SafeDI\n\n" + protocols
    if seam:
        feature += "#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)\n\n"
    feature += declaration("@Instantiable", "Service", [], conformances=conformances)
    home_attribute = "@Instantiable(generateDependencyTree: true, generateMock: .public)" if variant == "public-mock" else "@Instantiable(generateDependencyTree: true)" if seam else "@Instantiable(generateMock: true)" if variant == "mocks" else "@Instantiable"
    screen_attribute = "@Instantiable(generateMock: true)" if variant == "mocks" else "@Instantiable"
    feature += declaration(home_attribute, "Home", [builder(screen, wrapper) for screen in range(4)], conformances=conformances, initializer_access="" if variant == "public-mock" else "public ")
    service = ("@Received", "service", "Service")
    for screen in range(count):
        children = next_layer(screen, count)
        model = ("@Instantiated", f"model{screen}", f"LazilyInstantiated<Model{screen}>" if variant == "lazy" else f"Model{screen}")
        properties = [("@Forwarded", "id", "Int"), service, model] + [builder(child, wrapper) for child in children]
        if variant == "fill":
            properties.append(("@Instantiated", "store", "any Store"))
        feature += declaration(screen_attribute, f"Screen{screen}", properties, conformances=conformances, **inner)
        model_service = ("@Received", "service", "LazilyInstantiated<Service>") if variant == "lazy" else service
        received = [("@Received", "id", "Int"), model_service]
        feature += declaration("@Instantiable", f"Model{screen}", received + ([] if children else [("@Instantiated", "api", "any Api")]), conformances=conformances, **inner)
    received = [("@Received", "id", "Int"), ("@Received", "service", "Service")]
    app = declaration("@Instantiable(fulfillingAdditionalTypes: [(any Api).self])", "LiveApi", received, conformances=f"{conformances}, Api")
    if variant == "fill":
        app += declaration("@Instantiable(fulfillingAdditionalTypes: [(any Store).self])", "LiveStore", received, conformances="Instantiable, Store")
    root_service = ("@Instantiated", "service", "LazilyInstantiated<Service>" if variant == "lazy" else "Service")
    root_attribute = "@Instantiable(isRoot: true, generateMock: true)" if variant == "public-mock" else "@Instantiable(isRoot: true)"
    app += declaration(root_attribute, "Root", [root_service, ("@Instantiated", "home", "Home")])
    if seam:
        return [("Feature", [], feature), ("App", ["Feature"], "import Feature\nimport SafeDI\n\n" + app)]
    else:
        return [("App", [], feature + app)]


def shape_d(count):
    modules = [("Core", [], "import SafeDI\n\n" + declaration("@Instantiable", "Service", []))]
    for screen in reversed(range(count)):
        children = next_layer(screen, count)
        dependencies = ["Core"] + [f"M{child}" for child in children]
        properties = [("@Forwarded", "id", "Int"), ("@Received", "service", "Service"), ("@Instantiated", f"model{screen}", f"Model{screen}")]
        source = declaration("@Instantiable(generateDependencyTree: true)", f"Screen{screen}", properties + [builder(child) for child in children])
        source += declaration("@Instantiable", f"Model{screen}", [("@Received", "id", "Int"), ("@Received", "service", "Service")])
        modules.append((f"M{screen}", dependencies, source))
    root = declaration("@Instantiable(isRoot: true, generateMock: true)", "Root", [("@Instantiated", "service", "Service")] + [builder(screen) for screen in range(4)])
    modules.append(("App", [name for name, _, _ in modules], root))
    beneath = {}
    for name, dependencies, _ in modules:
        beneath[name] = sorted(set(dependencies).union(*(beneath[dependency] for dependency in dependencies)))
    return [(name, dependencies, (source if name == "Core" else "import SafeDI\n" + "".join(f"import {module}\n" for module in beneath[name]) + "\n" + source)) for name, dependencies, source in modules]


def shape_r(layers, width, types):
    """`layers` layers of `width` modules, each module depending on every module of the layer beneath and declaring a
    seam, which instantiates the seam of the module at its position beneath, and `types` plain types; module `App`: a
    root that instantiates every seam of the top layer. Run as Bazel runs it (`REFERRING_SHAPES`)."""
    modules = []
    for layer in range(layers):
        for position in range(width):
            name = f"L{layer}M{position}"
            dependencies = [f"L{layer - 1}M{below}" for below in range(width)] if layer else []
            properties = [("@Instantiated", f"type{index}", f"{name}Type{index}") for index in range(types)]
            if layer:
                properties.append(("@Instantiated", "below", f"L{layer - 1}M{position}Seam"))
            source = "import SafeDI\n" + "".join(f"import {module}\n" for module in dependencies) + "\n"
            source += declaration("@Instantiable(generateDependencyTree: true)", f"{name}Seam", properties)
            source += "".join(declaration("@Instantiable", f"{name}Type{index}", []) for index in range(types))
            modules.append((name, dependencies, source))
    top = [f"L{layers - 1}M{position}" for position in range(width)]
    root = declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", f"seam{position}", f"{module}Seam") for position, module in enumerate(top)])
    modules.append(("App", top, "import SafeDI\n" + "".join(f"import {module}\n" for module in top) + "\n" + root))
    return modules


def shape_i(count):
    feature = "import SafeDI\n\n#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)\n\n"
    feature += declaration("@Instantiable", "Service", [])
    received = ("@Received", "service", "Service")
    for seam in range(count):
        feature += declaration("@Instantiable(generateDependencyTree: true)", f"Seam{seam}", [received, ("@Instantiated", f"model{seam}", f"Model{seam}")])
        feature += declaration("@Instantiable", f"Model{seam}", [received])
    app = declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "service", "Service")] + [("@Instantiated", f"seam{seam}", f"Seam{seam}") for seam in range(count)])
    return [("Feature", [], feature), ("App", ["Feature"], "import Feature\nimport SafeDI\n\n" + app)]


def shape_app_roots(count):
    """One module: `count` roots of an app, each building a model and a service of its own, which the model receives."""
    app = "import SafeDI\n\n"
    for root in range(count):
        app += declaration("@Instantiable(isRoot: true)", f"Root{root}", [("@Instantiated", f"model{root}", f"Model{root}"), ("@Instantiated", f"service{root}", f"Service{root}")])
        app += declaration("@Instantiable", f"Model{root}", [("@Received", f"service{root}", f"Service{root}")])
        app += declaration("@Instantiable", f"Service{root}", [])
    return [("App", [], app)]


def shape_h(count):
    feature = "import SafeDI\n\npublic protocol Api {}\n\n"
    for seam in range(count):
        feature += declaration("@Instantiable", f"Leaf{seam}", [])
        feature += declaration("@Instantiable(generateDependencyTree: true)", f"Seam{seam}", [("@Instantiated", "leaf", f"Leaf{seam}"), ("@Instantiated", "api", "any Api")])
    app = declaration("@Instantiable(fulfillingAdditionalTypes: [Api.self])", "DefaultApi", [], conformances="Api, Instantiable")
    app += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", f"seam{seam}", f"Seam{seam}") for seam in range(count)])
    return [("Feature", [], feature), ("App", ["Feature"], "import Feature\nimport SafeDI\n\n" + app)]


def shape_seam_calls_with_fills(count):
    """Three modules: `count` seams in `Mid` that each call a seam of `Feature` whose hole `any Api` `Mid` fills, the fill
    reading a value the calling seam declares, and a root in `App` that builds every seam of `Mid`."""
    feature = "import SafeDI\n\npublic protocol Api {}\n\n" + declaration("@Instantiable", "Token", [])
    for seam in range(count):
        feature += declaration("@Instantiable", f"Leaf{seam}", [])
        feature += declaration("@Instantiable(generateDependencyTree: true)", f"FeatureSeam{seam}", [("@Instantiated", "leaf", f"Leaf{seam}"), ("@Instantiated", "api", "any Api")])
    middle = declaration("@Instantiable(fulfillingAdditionalTypes: [Api.self])", "DefaultApi", [("@Received", "token", "Token")], conformances="Api, Instantiable")
    for seam in range(count):
        middle += declaration("@Instantiable(generateDependencyTree: true)", f"MidSeam{seam}", [("@Instantiated", "token", "Token"), ("@Instantiated", "feature", f"FeatureSeam{seam}")])
    app = declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", f"midSeam{seam}", f"MidSeam{seam}") for seam in range(count)])
    return [("Feature", [], feature), ("Mid", ["Feature"], "import Feature\nimport SafeDI\n\n" + middle), ("App", ["Feature", "Mid"], "import Feature\nimport Mid\nimport SafeDI\n\n" + app)]


def shape_fill_layers_holding_two_seam_calls(layers):
    """Two modules. `Feature`: seams `L0` through `L<layers>`, each instantiating `any L<i>Service`, which only `App`
    fulfills. `App`: `DefaultL<i>Service`, the fill of each hole, and a root that holds an `Instantiator` of `L0`.
    `L0`'s fill holds one of `L1`; `L1`'s fill two of `L2` and a `SendableInstantiator` of `Mid`, which holds one of
    `L1` again, so `L1`'s fill is `@Sendable` by reference; each further fill holds two `Instantiator`s of the next
    seam, and the last fill none. So every layer is a fill holding two seam calls, beneath a fill made `@Sendable`."""
    sendable = "Instantiable, @unchecked Sendable"
    feature = "import SafeDI\n\n" + "".join(f"public protocol L{layer}Service: Sendable {{}}\n" for layer in range(layers + 1)) + "\n"
    for layer in range(layers + 1):
        feature += declaration("@Instantiable(generateDependencyTree: true)", f"L{layer}", [("@Instantiated", f"l{layer}Service", f"any L{layer}Service")], conformances=sendable)
    app = ""
    for layer in range(layers + 1):
        if layer == layers:
            properties = []
        elif layer == 0:
            properties = [("@Instantiated", "l1Builder", "Instantiator<L1>")]
        else:
            properties = [("@Instantiated", f"{side}L{layer + 1}Builder", f"Instantiator<L{layer + 1}>") for side in ("a", "b")]
            if layer == 1:
                properties.append(("@Instantiated", "midBuilder", "SendableInstantiator<Mid>"))
        app += declaration(f"@Instantiable(fulfillingAdditionalTypes: [L{layer}Service.self])", f"DefaultL{layer}Service", properties, conformances=f"{sendable}, L{layer}Service")
    app += declaration("@Instantiable", "Mid", [("@Instantiated", "innerL1Builder", "Instantiator<L1>")], conformances=sendable)
    app += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "l0Builder", "Instantiator<L0>")])
    return [("Feature", [], feature), ("App", ["Feature"], "import Feature\nimport SafeDI\n\n" + app)]


def shape_package_seam_fill_chain(seams, ports=16):
    """Two modules of one package. `Feature`: `seams` `package` seams, `Seam<i>` instantiating `analytics` and
    `Profile<i>`, which instantiates `ports` places `any Port<i>x<j>` and receives `analytics`. `App`: `Impl<i>x<j>`,
    which fulfills `Port<i>x<j>` and receives `analytics`, a `package` field of the seam it fills; `Impl<i>x0` also
    instantiates `Seam<i+1>`; and a root that instantiates `Seam0`. So each seam call is beneath a fill of the call
    above it, and each call's fills read a field below `public` from another module."""
    access = {"access": "package ", "initializer_access": "package "}
    feature = "import SafeDI\n\n" + declaration("@Instantiable", "Analytics", [], **access)
    for seam in range(seams):
        feature += "".join(f"public protocol Port{seam}x{port} {{}}\n" for port in range(ports)) + "\n"
        feature += declaration("@Instantiable", f"Profile{seam}", [("@Instantiated", f"port{port}", f"any Port{seam}x{port}") for port in range(ports)] + [("@Received", "analytics", "Analytics")], **access)
        feature += declaration("@Instantiable(generateDependencyTree: true)", f"Seam{seam}", [("@Instantiated", "analytics", "Analytics"), ("@Instantiated", "profile", f"Profile{seam}")], **access)
    app = ""
    for seam in range(seams):
        for port in range(ports):
            properties = [("@Received", "analytics", "Analytics")]
            if port == 0 and seam + 1 < seams:
                properties.append(("@Instantiated", "inner", f"Seam{seam + 1}"))
            app += declaration(f"@Instantiable(fulfillingAdditionalTypes: [(any Port{seam}x{port}).self])", f"Impl{seam}x{port}", properties, conformances=f"Port{seam}x{port}, Instantiable", **access)
    app += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "seam0", "Seam0")], **access)
    return [("Feature", [], feature), ("App", ["Feature"], "import Feature\nimport SafeDI\n\n" + app)]


def shape_stacked_features(screens, features, seed=7):
    """`Core`, then `features` feature modules `F0`... and `App`, as #1146's `moduletree.py` writes them (mt200f16 is
    200 screens in 16 features). `Core`: the services `Network`, `Database`, `Clock`, `Formatter`, and the protocols
    `Api`, `Store` and `AnalyticsClient`, which only `App` fulfills. Feature k: `screens / features` internal screens
    (the remainder to the first features) in 3 to 5 layers, each screen forwarding `id` (after the first layer),
    receiving `network` and the feature's state, instantiating its view model and opening two or three screens of the
    next layer; each view model instantiates a repository (holding `api: any Api` in the last layer, beside a lazy
    `Formatter`), and the view models of layer 1 and of the middle layer instantiate `any AnalyticsClient` and
    `any Store`. The public seam `Feature{k}Entry` opens every first-layer screen and the entries of features k - 1 and
    k - 3, a seam calling other modules' seams whose holes it passes up. `App`: the three fulfilling types and a root
    that instantiates the services and opens every entry."""
    draw = random.Random(seed)

    def declare(attribute, name, properties, access="", conformance="Instantiable", defaults=(), initializer_access=None):
        prefix = f"{access} " if access else ""
        initializer_prefix = prefix if initializer_access is None else (f"{initializer_access} " if initializer_access else "")
        parameters = ", ".join([f"{label}: {type_}" for _, label, type_ in properties] + [f"{label}: {type_} = {value}" for label, type_, value in defaults])
        body = "".join(f"        self.{label} = {label}\n" for _, label, _ in properties) + "".join(f"        _ = {label}\n" for label, _, _ in defaults)
        stored = "".join(f"    {macro} let {label}: {type_}\n" for macro, label, type_ in properties)
        return f"{attribute}\n{prefix}final class {name}: {conformance} {{\n    {initializer_prefix}init({parameters}) {{\n{body}    }}\n{chr(10) if properties else ''}{stored}}}\n\n"

    core = "import SafeDI\n\n" + "".join(declare("@Instantiable", service, [], access="public") for service in ["Network", "Database", "Clock", "Formatter"])
    core += "public protocol Api: AnyObject {\n    func load(_ id: Int) -> String\n}\n\n"
    core += "public protocol Store: AnyObject {\n    func save(_ value: String)\n}\n\n"
    core += "public protocol AnalyticsClient: AnyObject {\n    func track(_ event: String)\n}\n\n"
    modules = [("Core", [], core)]
    per = [screens // features + (1 if k < screens % features else 0) for k in range(features)]
    for k in range(features):
        count = per[k]
        layers = 3 if count <= 6 else 4 if count <= 12 else 5
        sizes = [count // layers] * layers
        for index in range(count % layers):
            sizes[layers - 1 - index] += 1
        sizes = [max(1, size) for size in sizes]
        while sum(sizes) > count:
            sizes[sizes.index(max(sizes))] -= 1
        names = [[f"Screen{k}_{layer}_{position}" for position in range(size)] for layer, size in enumerate(sizes)]
        middle = layers // 2
        opened = {}
        for layer in range(layers - 1):
            following = list(range(len(names[layer + 1])))
            for position in range(len(names[layer])):
                opened[(layer, position)] = sorted(draw.sample(following, min(len(following), draw.choice([2, 3]))))
            reached = {child for position in range(len(names[layer])) for child in opened[(layer, position)]}
            for child in following:
                if child not in reached:
                    position = draw.randrange(len(names[layer]))
                    opened[(layer, position)] = sorted(set(opened[(layer, position)]) | {child})
        beneath = [j for j in sorted({k - 1, k - 3}) if 0 <= j < k]
        source = "import SafeDI\nimport Core\n" + "".join(f"import F{j}\n" for j in beneath) + "\n"
        source += declare("@Instantiable", f"Feature{k}State", [("@Received", "clock", "Clock")])
        entry = [("@Received", "network", "Network"), ("@Received", "database", "Database"), ("@Instantiated", "clock", "Clock"), ("@Instantiated", "state", f"Feature{k}State")]
        entry += [("@Instantiated", f"screen0_{position}Builder", f"Instantiator<{names[0][position]}>") for position in range(len(names[0]))]
        entry += [("@Instantiated", f"feature{j}Builder", f"Instantiator<Feature{j}Entry>") for j in beneath]
        source += declare("@Instantiable(generateDependencyTree: true)", f"Feature{k}Entry", entry, access="public", initializer_access="")
        for layer in range(layers):
            for position, name in enumerate(names[layer]):
                suffix = f"{k}_{layer}_{position}"
                forwards = layer > 0
                view_model = [("@Received", "id", "Int")] if forwards else []
                view_model += [("@Received", "state", f"Feature{k}State"), ("@Instantiated", "repository", f"Repository{suffix}")]
                if layer == 1:
                    view_model.append(("@Instantiated", "analytics", "any AnalyticsClient"))
                if layer == middle:
                    view_model.append(("@Instantiated", "store", "any Store"))
                source += declare("@Instantiable", f"ViewModel{suffix}", view_model, defaults=[("pageSize", "Int", "20")] if position % 2 == 0 else [])
                repository = [("@Received", "network", "Network"), ("@Received", "database", "Database"), ("@Instantiated", "formatter", "LazilyInstantiated<Formatter>")]
                if layer == layers - 1:
                    repository.append(("@Instantiated", "api", "any Api"))
                source += declare("@Instantiable", f"Repository{suffix}", repository)
                properties = [("@Forwarded", "id", "Int")] if forwards else []
                properties += [("@Received", "network", "Network"), ("@Received", "state", f"Feature{k}State"), ("@Instantiated", "viewModel", f"ViewModel{suffix}")]
                properties += [("@Instantiated", f"screen{layer + 1}_{child}Builder", f"Instantiator<{names[layer + 1][child]}>") for child in opened.get((layer, position), [])]
                source += declare("@Instantiable", name, properties)
        modules.append((f"F{k}", ["Core"] + [f"F{j}" for j in beneath], source))
    app = "import SafeDI\nimport Core\n" + "".join(f"import F{j}\n" for j in range(features)) + "\n"
    app += declare("@Instantiable(fulfillingAdditionalTypes: [(any Api).self])", "LiveApi", [("@Received", "network", "Network")], conformance="Instantiable, Api").replace("\n}\n\n", "\n\n    func load(_ id: Int) -> String { \"\\(id)\" }\n}\n\n", 1)
    app += declare("@Instantiable(fulfillingAdditionalTypes: [(any Store).self])", "LiveStore", [("@Received", "database", "Database")], conformance="Instantiable, Store").replace("\n}\n\n", "\n\n    func save(_ value: String) {}\n}\n\n", 1)
    app += declare("@Instantiable(fulfillingAdditionalTypes: [(any AnalyticsClient).self])", "LiveAnalytics", [("@Received", "network", "Network"), ("@Received", "clock", "Clock")], conformance="Instantiable, AnalyticsClient").replace("\n}\n\n", "\n\n    func track(_ event: String) {}\n}\n\n", 1)
    root = [("@Instantiated", "network", "Network"), ("@Instantiated", "database", "Database")] + [("@Instantiated", f"feature{k}Builder", f"Instantiator<Feature{k}Entry>") for k in range(features)]
    app += declare("@Instantiable(isRoot: true)", "AppRoot", root)
    modules.append(("App", ["Core"] + [f"F{k}" for k in range(features)], app))
    return modules


def shape_m(hole_types, mocks):
    """`mocks` mocks in `App` that each call the public mock of `F` in `Feat` and fill its `hole_types` hole types."""
    base = "import SafeDI\n\n" + "".join(f"public protocol Api{hole}: Sendable {{ func value() -> Int }}\n" for hole in range(hole_types))
    properties = [(f"api{hole}", f"any Api{hole}") for hole in range(hole_types)]
    lines = ["@Instantiable(generateMock: .public)", "public struct F: Instantiable {", "\tinit(" + ", ".join(f"{label}: {type_}" for label, type_ in properties) + ") {"]
    lines += [f"\t\tself.{label} = {label}" for label, _ in properties]
    lines += ["\t}", ""]
    lines += [f"\t@Instantiated let {label}: {type_}" for label, type_ in properties]
    lines += ["", "\tpublic func total() -> Int { " + " + ".join(f"{label}.value()" for label, _ in properties) + " }", "}", ""]
    feat = "import Base\nimport SafeDI\n\n" + "\n".join(lines)
    lines = []
    for hole in range(hole_types):
        lines += [f"@Instantiable(fulfillingAdditionalTypes: [(any Api{hole}).self])", f"public struct Live{hole}: Api{hole}, Instantiable {{", "\tpublic init() {}", f"\tpublic func value() -> Int {{ {hole + 1} }}", "}", ""]
    for mock in range(mocks):
        lines += ["@Instantiable(generateMock: true)", f"public struct Root{mock}: Instantiable {{", "\tpublic init(f: F) { self.f = f }", "", "\t@Instantiated let f: F", "\tpublic func total() -> Int { f.total() }", "}", ""]
    app = "import Base\nimport Feat\nimport SafeDI\n\n" + "\n".join(lines)
    return [("Base", [], base), ("Feat", ["Base"], feat), ("App", ["Base", "Feat"], app)]


def shape_public_mock_places_and_received_values(count):
    """`count` places of thread-safe lazy values in one public mock that takes `count` values from its caller too."""
    base = "import SafeDI\n\n" + "".join(f"public protocol Api{index}: AnyObject, Sendable {{}}\n" + declaration("@Instantiable", f"Value{index}", [], conformances="Instantiable, @unchecked Sendable") for index in range(count))
    properties = [("@Received", f"value{index}", f"Value{index}") for index in range(count)] + [("@Instantiated", f"api{index}", f"SendableLazilyInstantiated<any Api{index}>") for index in range(count)]
    feature = "import Base\nimport SafeDI\n\n" + declaration("@Instantiable(generateMock: .public)", "Feature", properties)
    live = "".join(f"@Instantiable(fulfillingAdditionalTypes: [(any Api{index}).self])\npublic final class Live{index}: Api{index}, Instantiable, @unchecked Sendable {{\n\tpublic init() {{}}\n}}\n\n" for index in range(count))
    root = [("@Instantiated", f"value{index}", f"Value{index}") for index in range(count)] + [("@Instantiated", "feature", "Feature")]
    app = "import Base\nimport Feat\nimport SafeDI\n\n" + live + declaration("@Instantiable(isRoot: true, generateMock: true)", "Root", root)
    return [("Base", [], base), ("Feat", ["Base"], feature), ("App", ["Base", "Feat"], app)]


def shape_public_mock_with_places(mocked, protocols):
    """A module whose public mock `Feature` builds the types of `mocked`, and an app that fills its places with a type for each of `protocols`."""
    base = "import SafeDI\n\n" + "".join(f"public protocol {name}: AnyObject, Sendable {{}}\n" for name in protocols) + declaration("@Instantiable", "Value", [], conformances="Instantiable, @unchecked Sendable")
    live = "".join(f"@Instantiable(fulfillingAdditionalTypes: [(any {name}).self])\npublic final class Live{name}: {name}, Instantiable, @unchecked Sendable {{\n\tpublic init() {{}}\n}}\n\n" for name in protocols)
    app = "import Base\nimport Feat\nimport SafeDI\n\n" + live + declaration("@Instantiable(isRoot: true, generateMock: true)", "Root", [("@Instantiated", "feature", "Feature")])
    return [("Base", [], base), ("Feat", ["Base"], "import Base\nimport SafeDI\n\n" + mocked), ("App", ["Base", "Feat"], app)]


def shape_public_mock_chain_of_places(count):
    """A public mock over a chain of `count` types that each make a value and hold a place."""
    def link(index):
        properties = [("@Instantiated", f"value{index}", "Value"), ("@Instantiated", f"api{index}", f"any Api{index}")]
        return properties + ([("@Instantiated", "next", f"Link{index + 1}")] if index < count - 1 else [])
    mocked = declaration("@Instantiable(generateMock: .public)", "Feature", link(0)) + "".join(declaration("@Instantiable", f"Link{index}", link(index)) for index in range(1, count))
    return shape_public_mock_with_places(mocked, [f"Api{index}" for index in range(count)])


def shape_public_mock_place_beneath_one_label(count):
    """A public mock whose `count` types each make a value under one label above one shared place."""
    mocked = declaration("@Instantiable", "Panel", [("@Instantiated", "api", "any Api")])
    mocked += "".join(declaration("@Instantiable", f"Page{index}", [("@Instantiated", "value", "Value"), ("@Instantiated", "panel", "Panel")]) for index in range(count))
    mocked += declaration("@Instantiable(generateMock: .public)", "Feature", [("@Instantiated", f"page{index}", f"Page{index}") for index in range(count)])
    return shape_public_mock_with_places(mocked, ["Api"])


def shape_s(count, seed, mocks):
    """One module: `count` screens that hold builders of three other screens each, chosen by `seed`."""
    generator = random.Random(seed)
    attribute = "@Instantiable(generateMock: true)" if mocks else "@Instantiable"
    source = "import SafeDI\n\n"
    for screen in range(count):
        targets = generator.sample([other for other in range(count) if other != screen], 3)
        properties = [("@Forwarded", "id", "String"), ("@Received", "service", "Service")]
        role = generator.choice(["declares", "receives", "receivesIfAvailable", "none"])
        if role == "declares":
            properties.append(("@Instantiated", "context", "Context"))
        elif role == "receives":
            properties.append(("@Received", "context", "Context"))
        elif role == "receivesIfAvailable":
            properties.append(("@Received(onlyIfAvailable: true)", "context", "Context?"))
        source += declaration(attribute, f"Screen{screen}", properties + [builder(target) for target in sorted(targets)])
    root = [("@Instantiated", "service", "Service"), ("@Instantiated", "context", "Context"), builder(0)]
    source += declaration("@Instantiable(isRoot: true, generateMock: true)" if mocks else "@Instantiable(isRoot: true)", "Root", root)
    source += declaration(attribute, "Service", []) + declaration(attribute, "Context", [])
    return [("App", [], source)]


def shape_s_layers(layers, count=8, seed=5):
    """One module: `shape_s`'s graph of `count` screens `layers` times, each layer drawn with the same `seed`, and each
    screen of a layer but the last also holding a builder of its twin in the next layer, beneath a root with a
    generated mock. The types grow with the layers, and the paths through the cycles multiply with them."""
    attribute = "@Instantiable(generateMock: true)"
    source = "import SafeDI\n\n"
    for layer in range(layers):
        generator = random.Random(seed)
        for screen in range(count):
            targets = generator.sample([other for other in range(count) if other != screen], 3)
            properties = [("@Forwarded", "id", "String"), ("@Received", "service", "Service")]
            role = generator.choice(["declares", "receives", "receivesIfAvailable", "none"])
            if role == "declares":
                properties.append(("@Instantiated", "context", "Context"))
            elif role == "receives":
                properties.append(("@Received", "context", "Context"))
            elif role == "receivesIfAvailable":
                properties.append(("@Received(onlyIfAvailable: true)", "context", "Context?"))
            builders = [("@Instantiated", f"screen{layer}x{target}Builder", f"Instantiator<Screen{layer}x{target}>") for target in sorted(targets)]
            if layer + 1 < layers:
                builders.append(("@Instantiated", f"screen{layer + 1}x{screen}Builder", f"Instantiator<Screen{layer + 1}x{screen}>"))
            source += declaration(attribute, f"Screen{layer}x{screen}", properties + builders)
    root = [("@Instantiated", "service", "Service"), ("@Instantiated", "context", "Context"), ("@Instantiated", "screen0x0Builder", "Instantiator<Screen0x0>")]
    source += declaration("@Instantiable(isRoot: true, generateMock: true)", "Root", root)
    source += declaration(attribute, "Service", []) + declaration(attribute, "Context", [])
    return [("App", [], source)]


def shape_back_layers(layers, width=2):
    """One module: `layers` layers of `width` types, each building every type of the next layer and holding a builder of
    the first type of the layer above it, a link back as an app's navigation makes one; the first type of the first
    layer is the root. The last layer builds two roots of a small graph whose types build one another through builders
    and receive what the roots build. The types grow with the layers, and the paths back up through them multiply."""
    source = "import SafeDI\n\n"
    for layer in range(layers):
        last = layer + 1 == layers
        properties = [("@Instantiated", f"root{index}", f"Base{index}") for index in range(2)] if last else [("@Instantiated", f"next{index}", f"Layer{layer + 1}x{index}") for index in range(width)]
        if layer > 0:
            properties.append(("@Instantiated", "upBuilder", f"Instantiator<Layer{layer - 1}x0>"))
        for index in range(width):
            source += declaration("@Instantiable(isRoot: true)" if layer == 0 and index == 0 else "@Instantiable", f"Layer{layer}x{index}", properties)
    base = [("@Instantiated", "t2Builder", "Instantiator<BaseT2>"), ("@Instantiated", "t1Builder", "Instantiator<BaseT1>"), ("@Instantiated", "t1", "BaseT1"), ("@Instantiated", "service", "BaseService")]
    source += declaration("@Instantiable", "Base0", base) + declaration("@Instantiable", "Base1", base)
    source += "#if DEBUG\n@Instantiable(mockOnly: true, customMockName: \"preview\")\nextension BaseService {\n\tpublic static func preview() -> BaseService {\n\t\tBaseService()\n\t}\n}\n#endif\n\n"
    source += declaration("@Instantiable(generateMock: true)", "BaseService", [])
    source += declaration("@Instantiable", "BaseT0", [("@Received", "t2Builder", "Instantiator<BaseT2>"), ("@Received", "service", "BaseService")])
    source += declaration("@Instantiable", "BaseT1", [("@Instantiated", "t0Builder", "Instantiator<BaseT0>"), ("@Received", "service", "BaseService")])
    source += declaration("@Instantiable", "BaseT2", [("@Instantiated", "t2Builder", "Instantiator<BaseT2>")])
    return [("App", [], source)]


def shape_c(depth, mock=True):
    """One module: a root above a chain of `depth` features, each building the next through an `Instantiator`; the root
    has a generated mock where `mock` is true, and is the module's root otherwise."""
    service = ("@Received", "service", "Service")
    source = "import SafeDI\n\n" + declaration("@Instantiable", "Service", [])
    source += declaration("@Instantiable(generateMock: true)" if mock else "@Instantiable(isRoot: true)", "Root", [("@Instantiated", "service", "Service"), ("@Instantiated", "feature0", "Instantiator<Feature0>")])
    for feature in range(depth):
        following = [("@Instantiated", f"feature{feature + 1}", f"Instantiator<Feature{feature + 1}>")] if feature + 1 < depth else []
        source += declaration("@Instantiable", f"Feature{feature}", [service] + following)
    return [("App", [], source)]


def shape_seams_over_shared_tree(seams, types=200):
    """One module: `Service`, `types` types `T0`... in a binary tree, `T<i>` instantiating `T<2i+1>` and `T<2i+2>`, each
    receiving `service`, and `seams` seams, each receiving `service` and instantiating `T0`, so every seam's tree is the
    whole tree of types and each seam's initializer writes it all."""
    service = ("@Received", "service", "Service")
    source = "import SafeDI\n\n" + declaration("@Instantiable", "Service", [])
    for index in range(types):
        children = [("@Instantiated", f"t{child}", f"T{child}") for child in (2 * index + 1, 2 * index + 2) if child < types]
        source += declaration("@Instantiable", f"T{index}", [service] + children)
    for seam in range(seams):
        source += declaration("@Instantiable(generateDependencyTree: true)", f"Seam{seam}", [service, ("@Instantiated", "t0", "T0")])
    return [("Feature", [], source)]


def shape_p(layers, width=6, opened=3):
    """Module `Feature`: a seam over `layers` layers of `width` screens, each holding `Instantiator`s of `opened` screens
    of the next layer, instantiating `any Tracker`, which no type of the module fulfills, and receiving `service`.
    Module `App`: the root and the only `Tracker`. Every screen is a place of the hole, and
    opened^(layers - 1) paths reach the last layer."""
    feature = "import SafeDI\n\npublic protocol Tracker: AnyObject {}\n\n" + declaration("@Instantiable", "Service", [])
    for layer in range(layers):
        for position in range(width):
            children = [f"Screen{layer + 1}x{(position + offset) % width}" for offset in range(opened)] if layer + 1 < layers else []
            properties = [("@Instantiated", "tracker", "any Tracker"), ("@Received", "service", "Service")]
            properties += [("@Instantiated", f"screen{child[6:]}Builder", f"Instantiator<{child}>") for child in children]
            attribute = "@Instantiable(generateDependencyTree: true)" if (layer, position) == (0, 0) else "@Instantiable"
            feature += declaration(attribute, f"Screen{layer}x{position}", properties)
    app = declaration("@Instantiable(fulfillingAdditionalTypes: [(any Tracker).self])", "LiveTracker", [("@Received", "service", "Service")], conformances="Instantiable, Tracker")
    app += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "service", "Service"), ("@Instantiated", "home", "Screen0x0")])
    return [("Feature", [], feature), ("App", ["Feature"], "import Feature\nimport SafeDI\n\n" + app)]


def shape_l(layers, width=4):
    """One module: a root over `layers` layers of `width` screens, each holding `Instantiator`s of three screens of
    the next layer. Every screen instantiates `model`, of a type of its own, and `viewModel`, which receives it: one
    label, declared again beneath every screen with another type."""
    source = "import SafeDI\n\n"
    for layer in range(layers):
        for position in range(width):
            name = f"{layer}x{position}"
            children = [f"{layer + 1}x{(position + offset) % width}" for offset in range(3)] if layer + 1 < layers else []
            properties = [("@Instantiated", "model", f"Model{name}"), ("@Instantiated", "viewModel", f"ViewModel{name}")]
            properties += [("@Instantiated", f"screen{child}Builder", f"Instantiator<Screen{child}>") for child in children]
            source += declaration("@Instantiable", f"Screen{name}", properties)
            source += declaration("@Instantiable", f"Model{name}", [])
            source += declaration("@Instantiable", f"ViewModel{name}", [("@Received", "model", f"Model{name}")])
    source += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "home", "Screen0x0")])
    return [("App", [], source)]


def shape_k(layers, width=4):
    """One module: `layers` layers of `width` screens, each holding `Instantiator`s of three screens of the next
    layer, every screen with a generated internal mock. 3^(layers - 1) paths reach the last layer from a first-layer
    screen's mock, while the mock's laid-out body has a function per screen type."""
    source = "import SafeDI\n\n"
    for layer in range(layers):
        for position in range(width):
            children = [f"{layer + 1}x{(position + offset) % width}" for offset in range(3)] if layer + 1 < layers else []
            properties = [("@Instantiated", f"screen{child}Builder", f"Instantiator<Screen{child}>") for child in children]
            source += declaration("@Instantiable(generateMock: true)", f"Screen{layer}x{position}", properties)
    return [("Feature", [], source)]


def shape_public_mock_over_loop(members, links=None, hands_label_on=False):
    """One module: a public mock of the first of `members` types, each of which instantiates an `Engine` no type fulfills,
    so each is a place of the mock's builder, and holds an `Instantiator` of the next `links` of them, or of every other
    one: a loop whose routes grow by a factor with each type, where the mock's builder has one level per type. With
    `hands_label_on`, the first and every odd type also instantiates a `mark`, and each other one receives it, so the
    functions of the loop hand it on."""
    module = "import SafeDI\n\npublic final class Engine {\n    public init() {}\n}\n\n"
    if hands_label_on:
        module += declaration("@Instantiable", "Mark", [])
    for index in range(members):
        targets = [(index + offset) % members for offset in range(1, members if links is None else links + 1)]
        properties = [("@Instantiated", "engine", "Engine")]
        if hands_label_on:
            properties.append(("@Instantiated" if index == 0 or index % 2 else "@Received", "mark", "Mark"))
        properties += [("@Instantiated", f"member{target}Builder", f"Instantiator<Member{target}>") for target in targets]
        module += declaration("@Instantiable(generateMock: .public)" if index == 0 else "@Instantiable", f"Member{index}", properties)
    return [("App", [], module)]


def shape_public_mock_layers(layers, hole, width=4):
    """Module `Feature`: a public mock over `layers` layers of `width` screens, each holding `Instantiator`s of three
    screens of the next layer and receiving `service`; with `hole`, every screen also instantiates `any Tracker`, which
    only `LiveTracker` in module `App` fulfills, so every screen is a place of the mock's builder. Module `App`: the
    root, whose generated mock calls the public mock. 3^(layers - 1) paths reach the last layer."""
    feature = "import SafeDI\n\npublic protocol Tracker: AnyObject {}\n\n" + declaration("@Instantiable", "Service", [])
    for layer in range(layers):
        for position in range(width):
            children = [f"Screen{layer + 1}x{(position + offset) % width}" for offset in range(3)] if layer + 1 < layers else []
            properties = [("@Instantiated", "tracker", "any Tracker")] if hole else []
            properties += [("@Received", "service", "Service")]
            properties += [("@Instantiated", f"screen{child[6:]}Builder", f"Instantiator<{child}>") for child in children]
            attribute = "@Instantiable(generateMock: .public)" if (layer, position) == (0, 0) else "@Instantiable"
            feature += declaration(attribute, f"Screen{layer}x{position}", properties)
    app = ""
    if hole:
        app += declaration("@Instantiable(fulfillingAdditionalTypes: [(any Tracker).self])", "LiveTracker", [("@Received", "service", "Service")], conformances="Instantiable, Tracker")
    app += declaration("@Instantiable(isRoot: true, generateMock: true)", "Root", [("@Instantiated", "service", "Service"), ("@Instantiated", "home", "Screen0x0")])
    return [("Feature", [], feature), ("App", ["Feature"], "import Feature\nimport SafeDI\n\n" + app)]


def shape_public_mocks_over_shared_chain(mocks, chain=60):
    """Module `Feature`: `mocks` public mocks `Panel0`…, each building `Link0`, the first of a chain of `chain` types that
    are the same for all of them. Module `App`: `Home`, whose mock calls every one, since it can't call their internal
    initializers. As the SwiftPM plugin generates, `App` computes the plan of each."""
    feature = "import SafeDI\n\n"
    for link in range(chain):
        children = [("@Instantiated", f"link{link + 1}", f"Link{link + 1}")] if link + 1 < chain else []
        feature += declaration("@Instantiable", f"Link{link}", children, initializer_access="")
    for mock in range(mocks):
        feature += declaration("@Instantiable(generateMock: .public)", f"Panel{mock}", [("@Instantiated", "link0", "Link0")], initializer_access="")
    app = declaration("@Instantiable(generateMock: true)", "Home", [("@Instantiated", f"panel{mock}", f"Panel{mock}") for mock in range(mocks)])
    return [("Feature", [], feature), ("App", ["Feature"], "import Feature\nimport SafeDI\n\n" + app)]


def shape_public_mocks_beside_added_directory(mocks):
    """`App` with `mocks` public mocks over one chain of 60 types (`shape_public_mocks_with_places`) and a directory its
    configuration adds. No module lists that directory's type, so callers of the mocks can't see it, and `App` works out
    what they see of each mock."""
    (name, dependencies, module), = shape_public_mocks_with_places(mocks, shared=60)
    return [(name + ADDED_DIRECTORY, [], "import SafeDI\n\n" + declaration("@Instantiable", "Gizmo", [])), (name, dependencies, module)]


def shape_public_mocks_with_places(mocks, shared=0, closes=False):
    """One module: `mocks` public mocks whose builders have a place for every `Engine`, which nothing fulfills. With
    `shared`, each builds the first of one chain of that many types, whose last instantiates an `Engine`. Without it, each
    builds the next mocked type and instantiates an `Engine`; where `closes`, each holds an `Instantiator` of the next
    instead, the last one of the first."""
    module = "import SafeDI\n\npublic final class Engine {\n    public init() {}\n}\n\n"
    for link in range(shared):
        child = ("@Instantiated", f"link{link + 1}", f"Link{link + 1}") if link + 1 < shared else ("@Instantiated", "engine", "Engine")
        module += declaration("@Instantiable", f"Link{link}", [child])
    for mock in range(mocks):
        following = (mock + 1) % mocks
        if shared:
            properties = [("@Instantiated", "link0", "Link0")]
        elif closes:
            properties = [("@Instantiated", "engine", "Engine"), ("@Instantiated", f"panel{following}Builder", f"Instantiator<Panel{following}>")]
        else:
            properties = [("@Instantiated", "engine", "Engine")] + ([("@Instantiated", f"panel{following}", f"Panel{following}")] if following else [])
        module += declaration("@Instantiable(generateMock: .public)", f"Panel{mock}", properties)
    return [("App", [], module)]


def shape_nested_cycles(depth, receives_tag=False, mocks=None):
    """One module: a root that builds `X0` and `Tag` through `Instantiator`s above `depth` nested cycles. Level l's cycle
    is `Xl` and `Yl`, each building the other through an `Instantiator`; `Xl` also builds `X(l+1)` and `X(l-1)`, and `Yl`
    builds `Y(l+1)` through a `SendableInstantiator`, so each level's cycle is entered at two types from the level above.
    Where `receives_tag` is true, the deepest `X` receives the root's `Tag` builder, which a `@Sendable` function above
    it cannot capture: the graph is refused. `mocks` "root" gives the root a mock, and "every" gives every type one."""
    properties = {}
    for level in range(depth):
        inner = {"X": ("@Instantiated", f"x{level + 1}Builder", f"Instantiator<X{level + 1}>"), "Y": ("@Instantiated", f"y{level + 1}Builder", f"SendableInstantiator<Y{level + 1}>")} if level + 1 < depth else {}
        partner = {"X": ("@Instantiated", f"y{level}Builder", f"Instantiator<Y{level}>"), "Y": ("@Instantiated", f"x{level}Builder", f"Instantiator<X{level}>")}
        outer = ("@Instantiated", f"x{level - 1}Builder", f"Instantiator<X{level - 1}>") if level > 0 else None
        for name in "XY":
            declared = [partner[name]] + ([inner[name]] if name in inner else []) + ([outer] if name == "X" and outer else [])
            declared += [("@Received", "tagBuilder", "Instantiator<Tag>")] if receives_tag and name == "X" and level + 1 == depth else []
            properties[f"{name}{level}"] = declared
    source = "import SafeDI\n\n" + declaration("@Instantiable(isRoot: true, generateMock: true)" if mocks else "@Instantiable(isRoot: true)", "Root", [("@Instantiated", "x0Builder", "Instantiator<X0>"), ("@Instantiated", "tagBuilder", "Instantiator<Tag>")])
    source += declaration("@Instantiable", "Tag", [])
    for name, declared in properties.items():
        source += declaration("@Instantiable(generateMock: true)" if mocks == "every" else "@Instantiable", name, declared)
    return [("App", [], source)]


def shape_only_if_available_cycles_in_seam(cycles):
    """One module: the seam `CycleSeam` holds `cycles` cycles, each `CycleKA` building `CycleKB` through a
    `SendableInstantiator`, `CycleKB` building `CycleKReader`, `CycleKC` and `CycleKA` lazily, and `CycleKC` building
    `CycleTag` lazily and `CycleKB` again. `CycleKReader` receives `CycleTag?` only if available, so the calls of each
    cycle's members see the label's two declarations, `CycleTag?` from the seam's parameter and
    `SendableLazilyInstantiated<CycleTag>` from `CycleKC`, in other orders. The walk that answers reads only if available
    re-reads a member while what its calls see grows; a merge of those contexts that traded one declaration for another
    never settled, and the run never ended (value hunt seed 30005202), which the row's time limit catches."""
    source = "import SafeDI\n\n" + declaration("@Instantiable", "CycleTag", [], conformances="Instantiable, Sendable")
    source += declaration("@Instantiable(generateDependencyTree: true)", "CycleSeam", [("@Instantiated", f"a{cycle}", f"SendableLazilyInstantiated<Cycle{cycle}A>") for cycle in range(cycles)], conformances="Instantiable, Sendable")
    for cycle in range(cycles):
        source += declaration("@Instantiable", f"Cycle{cycle}A", [("@Instantiated", "bBuilder", f"SendableInstantiator<Cycle{cycle}B>")], conformances="Instantiable, Sendable")
        source += declaration("@Instantiable", f"Cycle{cycle}B", [("@Instantiated", "reader", f"Cycle{cycle}Reader"), ("@Instantiated", "c", f"SendableLazilyInstantiated<Cycle{cycle}C>"), ("@Instantiated", "a", f"SendableLazilyInstantiated<Cycle{cycle}A>")], conformances="Instantiable, Sendable")
        source += declaration("@Instantiable", f"Cycle{cycle}C", [("@Instantiated", "tag", "SendableLazilyInstantiated<CycleTag>"), ("@Instantiated", "bBuilder", f"SendableInstantiator<Cycle{cycle}B>")], conformances="Instantiable, Sendable")
        source += declaration("@Instantiable", f"Cycle{cycle}Reader", [("@Received(onlyIfAvailable: true)", "tag", "CycleTag?")], conformances="Instantiable, Sendable")
    return [("Feature", [], source)]


def shape_public_mock_calls_beneath_sendable_self_loop(calls):
    """Module `Feature`: `calls` public mocks `Badge0`…. Module `App`: `Panel`, a public mock that builds itself again
    through a `SendableInstantiator` and builds each badge through an `Instantiator`, so each badge's call is built inside
    the loop's `@Sendable` function and at the root."""
    feature = "import SafeDI\n\n"
    for call in range(calls):
        feature += declaration("@Instantiable(generateMock: .public)", f"Badge{call}", [], conformances="Instantiable, @unchecked Sendable")
    properties = [("@Instantiated", "panelBuilder", "SendableInstantiator<Panel>")] + [("@Instantiated", f"badge{call}Builder", f"Instantiator<Badge{call}>") for call in range(calls)]
    app = declaration("@Instantiable(generateMock: .public)", "Panel", properties, conformances="Instantiable, @unchecked Sendable")
    return [("Feature", [], feature), ("App", ["Feature"], "import Feature\nimport SafeDI\n\n" + app)]


def shape_public_mock_seam_chain(depth, fan=3):
    """Modules `M{depth-1}` up to `M0`, then `App`, each depending on every module beneath it. Each module declares
    `fan` seams with public mocks, `F{k}_{j}`, each receiving `service`, instantiating `any Api` (which only `LiveApi`
    in `App` fulfills) and, below the last module, every seam of the next module both as itself and as an
    `Instantiator`. `App`'s mocked root builds `F0_0`. Without the public mocks every module generates in time linear
    in the chain; with them each module up the chain multiplies its generate time, memory and `.safedi` by about
    seven (the red team's F9)."""
    modules = []
    names = [f"M{k}" for k in range(depth)]
    for k in reversed(range(depth)):
        dependencies = names[k + 1:]
        source = "import SafeDI\n" + "".join(f"import {dependency}\n" for dependency in dependencies) + "\n"
        if k == depth - 1:
            source += "public protocol Api: AnyObject {}\n\n" + declaration("@Instantiable", "Service", [])
        for j in range(fan):
            properties = [("@Received", "service", "Service"), ("@Instantiated", "api", "any Api")]
            if k + 1 < depth:
                for child in range(fan):
                    properties.append(("@Instantiated", f"f{k + 1}_{child}", f"F{k + 1}_{child}"))
                    properties.append(("@Instantiated", f"f{k + 1}_{child}Builder", f"Instantiator<F{k + 1}_{child}>"))
            source += declaration("@Instantiable(generateDependencyTree: true, generateMock: .public)", f"F{k}_{j}", properties)
        modules.append((names[k], dependencies, source))
    app = "import SafeDI\n" + "".join(f"import {name}\n" for name in names) + "\n"
    app += declaration("@Instantiable(fulfillingAdditionalTypes: [(any Api).self])", "LiveApi", [("@Received", "service", "Service")], conformances="Instantiable, Api")
    app += declaration("@Instantiable(isRoot: true, generateMock: true)", "Root", [("@Instantiated", "service", "Service"), ("@Instantiated", "f", "F0_0")])
    modules.append(("App", names, app))
    return modules


def shape_library_chain_filling_previous_screen(depth):
    """Modules `L0` up to `L{depth}`, then `App`, each depending on every module before it. `L0`'s screen `Page0` builds a
    `Sheet`, whose place `any Mark0` is open. Library `L{i}` declares `Tag{i}`, which fills `any Mark{i-1}`, leaves `any
    Mark{i}` open and holds an `Instantiator` of `Page{i-1}`, and the screen `Page{i}`, which holds that `Instantiator` too.
    `App` fills the last place with a type that receives a value of its root. A caller's fill takes over the first way that
    a library lists to its place: where that is the one that leads once more round through `Tag{i}`'s screen, each
    library holds the one before it twice, and its file doubles."""
    modules = []
    library = "@Instantiable(generateDependencyTree: true)"
    for i in range(depth + 1):
        dependencies = [f"L{k}" for k in range(i)]
        source = "import SafeDI\n" + "".join(f"import {name}\n" for name in dependencies) + f"\npublic protocol Mark{i} {{}}\n\n"
        place = ("@Instantiated(fulfilledByType: \"%s\")" % ("Pin" if i == depth else f"Tag{i + 1}"), "mark", f"any Mark{i}")
        if i == 0:
            source += declaration("@Instantiable", "Sheet", [place])
            source += declaration(library, "Page0", [("@Instantiated", "sheet", "Sheet")])
        else:
            opened = ("@Instantiated", "pageBuilder", f"Instantiator<Page{i - 1}>")
            source += declaration(f"@Instantiable(fulfillingAdditionalTypes: [(any Mark{i - 1}).self])", f"Tag{i}", [place, opened], conformances=f"Instantiable, Mark{i - 1}")
            source += declaration(library, f"Page{i}", [opened])
        modules.append((f"L{i}", dependencies, source))
    names = [name for name, _, _ in modules]
    app = "import SafeDI\n" + "".join(f"import {name}\n" for name in names) + "\n"
    app += declaration("@Instantiable", "Ledger", [])
    app += declaration(f"@Instantiable(fulfillingAdditionalTypes: [(any Mark{depth}).self])", "Pin", [("@Received", "ledger", "Ledger")], conformances=f"Instantiable, Mark{depth}")
    app += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "ledger", "Ledger"), ("@Instantiated", "page", f"Page{depth}")])
    modules.append(("App", names, app))
    return modules


# How often, in a hundred screens, a screen of `shape_lifelike_chain` has each trait.
LIFELIKE_TRAITS = {"forwarded": 33, "sendable-worker": 25, "lazy": 30, "default-valued": 30, "optional": 15, "erased": 10, "hand-written": 40}
# How often, in a hundred screens below the first layer, a screen of the chain with back edges opens a screen of a layer above.
LIFELIKE_BACK_EDGES = 10


def lifelike_declaration(attribute, name, properties, conformances="Instantiable", defaults=(), members=""):
    """One `public` class with internal properties: `properties` are (macro, label, type) each, `defaults` (label,
    type, default value) each, parameters of the initializer alone, and `members` is more source for its body."""
    parameters = [f"{label}: {type_}" for _, label, type_ in properties] + [f"{label}: {type_} = {value}" for label, type_, value in defaults]
    body = "\n".join(f"        self.{label} = {label}" for _, label, _ in properties) + "".join(f"\n        _ = {label}" for label, _, _ in defaults)
    stored = "\n".join(f"    {macro} let {label}: {type_}" for macro, label, type_ in properties)
    return f"{attribute}\npublic final class {name}: {conformances} {{\n    public init({', '.join(parameters)}) {{\n{body}\n    }}\n\n{stored}\n{members}}}\n\n"


def shape_lifelike_chain(features, screens=30, layers=4, seed=11, back_edges=False):
    """An app as its authors would write one: module `Core`, feature modules `F0` to `F{features-1}`, each depending
    on `Core` and on every feature before it, and `App`. A chain of fewer features is the same modules without the
    last ones, so `F4` is one module in a chain of five and in a chain of ten.

    `Core`: four `Sendable` services, `any AnalyticsClient`, which only a `mockOnly` type fulfills in a mock, a
    `Logger` with a hand-written mock, and a `Formatter`. Feature i: a seam with a public mock, `Entry{i}`, which
    receives four values of `Core`, opens every screen of its first layer and, above `F0`, the entry of the feature
    before it, each through an `Instantiator`; and `screens` screens in `layers` layers, each with a generated mock, a
    view model and a repository, opening two or three screens of the next layer. `seed` decides which screens a
    screen opens and which traits (`LIFELIKE_TRAITS`) it has: it forwards an `id`; its view model holds a
    `SendableInstantiator` of a worker, a `LazilyInstantiated` formatter, a parameter with a default value, or a
    `Session` received only if available; it opens a child through an `ErasedInstantiator`; its repository receives
    the logger and the analytics client. `App`: the type that fulfills `any AnalyticsClient` and a mocked root that
    opens every entry.

    With `back_edges`, screens also open screens above them, as an app's screens open the one they came from: in each
    feature a share of the screens below the first layer (`LIFELIKE_BACK_EDGES`) holds an `Instantiator` of a screen
    of an earlier layer, and the feature's last screen opens itself, so most mock roots enter a cycle. Those draws
    come from a stream of their own, so every other part of the graph is the chain's without them."""
    generator = random.Random(seed)
    back_edge_generator = random.Random(seed + 1)
    drawn = lambda trait: generator.randrange(100) < LIFELIKE_TRAITS[trait]
    core = "import SafeDI\n\n"
    for service in ("Network", "Database", "Session", "ImageCache"):
        core += lifelike_declaration("@Instantiable", service, [], conformances="Instantiable, Sendable")
    core += "public protocol AnalyticsClient: AnyObject, Sendable {}\n\n"
    core += "@Instantiable(fulfillingAdditionalTypes: [(any AnalyticsClient).self], mockOnly: true)\npublic final class FakeAnalytics: AnalyticsClient, Instantiable {\n    public init() {}\n    public static func mock() -> FakeAnalytics { FakeAnalytics() }\n}\n\n"
    core += lifelike_declaration("@Instantiable", "Logger", [("@Received", "network", "Network")], conformances="Instantiable, Sendable",
                                 members="\n    public static func mock(network: Network) -> Logger {\n        Logger(network: network)\n    }\n")
    core += lifelike_declaration("@Instantiable", "Formatter", [])
    core += "public protocol ScreenProtocol: AnyObject {}\n\n"
    modules = [("Core", [], core)]
    names = [f"F{feature}" for feature in range(features)]
    per_layer = max(1, screens // layers)
    layer_of = [min(screen // per_layer, layers - 1) for screen in range(screens)]
    for feature in range(features):
        source = "import SafeDI\nimport Core\n" + "".join(f"import {name}\n" for name in names[:feature]) + "\n#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)\n\n"
        # A screen of the first layer is opened by the entry, which passes no `id`.
        forwards = [drawn("forwarded") for _ in range(screens)]
        forwards = [forwarded and layer_of[screen] > 0 for screen, forwarded in enumerate(forwards)]
        for screen in range(screens):
            name = f"{feature}_{screen}"
            next_layer_screens = [other for other in range(screens) if layer_of[other] == layer_of[screen] + 1]
            opened = []
            if next_layer_screens:
                count = generator.choice([2, 3])
                opened = sorted(generator.sample(next_layer_screens, min(len(next_layer_screens), count)))
            view_model = [("@Received", "id", "Int")] if forwards[screen] else []
            view_model += [("@Received", "network", "Network"), ("@Instantiated", "repository", f"Repository{name}")]
            if drawn("sendable-worker"):
                view_model.append(("@Instantiated", "workerBuilder", f"SendableInstantiator<Worker{name}>"))
                source += lifelike_declaration("@Instantiable", f"Worker{name}", [("@Received", "database", "Database")], conformances="Instantiable, Sendable")
            if drawn("lazy"):
                view_model.append(("@Instantiated", "formatter", "LazilyInstantiated<Formatter>"))
            if drawn("optional"):
                view_model.append(("@Received(onlyIfAvailable: true)", "session", "Session?"))
            source += lifelike_declaration("@Instantiable", f"ViewModel{name}", view_model, defaults=[("pageSize", "Int", "20")] if drawn("default-valued") else [])
            repository = [("@Received", "database", "Database"), ("@Instantiated", "imageCache", "ImageCache")]
            if drawn("hand-written"):
                repository += [("@Received", "logger", "Logger"), ("@Received", "analytics", "any AnalyticsClient")]
            source += lifelike_declaration("@Instantiable", f"Repository{name}", repository)
            properties = [("@Forwarded", "id", "Int")] if forwards[screen] else []
            properties.append(("@Instantiated", "viewModel", f"ViewModel{name}"))
            for child in opened:
                # One draw per child that decides nothing: the graph is the one the row's limits were measured on, whose
                # generator spent a draw here on a trait no screen of it has.
                generator.randrange(100)
                if not forwards[child] and drawn("erased"):
                    properties.append((f'@Instantiated(fulfilledByType: "Screen{feature}_{child}")', f"screen{child}Builder", "ErasedInstantiator<(), any ScreenProtocol>"))
                else:
                    properties.append(("@Instantiated", f"screen{child}Builder", f"Instantiator<Screen{feature}_{child}>"))
            if back_edges:
                earlier = [other for other in range(screens) if layer_of[other] < layer_of[screen]]
                if earlier and back_edge_generator.randrange(100) < LIFELIKE_BACK_EDGES:
                    above = back_edge_generator.choice(earlier)
                    properties.append(("@Instantiated", f"screen{above}BackBuilder", f"Instantiator<Screen{feature}_{above}>"))
                if screen == screens - 1:
                    properties.append(("@Instantiated", "sameScreenBuilder", f"Instantiator<Screen{name}>"))
            source += lifelike_declaration("@Instantiable(generateMock: true)", f"Screen{name}", properties, conformances="Instantiable, ScreenProtocol")
        entry = [("@Received", "network", "Network"), ("@Received", "database", "Database"), ("@Received", "logger", "Logger"),
                 ("@Received", "analytics", "any AnalyticsClient"), ("@Instantiated", "session", "Session")]
        entry += [("@Instantiated", f"screen{screen}Builder", f"Instantiator<Screen{feature}_{screen}>") for screen in range(screens) if layer_of[screen] == 0]
        if feature > 0:
            entry.append(("@Instantiated", f"entry{feature - 1}Builder", f"Instantiator<Entry{feature - 1}>"))
        source += lifelike_declaration("@Instantiable(generateDependencyTree: true, generateMock: .public)", f"Entry{feature}", entry)
        modules.append((names[feature], ["Core"] + names[:feature], source))
    app = "import SafeDI\nimport Core\n" + "".join(f"import {name}\n" for name in names) + "\n"
    app += lifelike_declaration("@Instantiable(fulfillingAdditionalTypes: [(any AnalyticsClient).self])", "LiveAnalytics", [], conformances="Instantiable, AnalyticsClient")
    root = [("@Instantiated", "network", "Network"), ("@Instantiated", "database", "Database"), ("@Instantiated", "logger", "Logger"),
            ("@Instantiated", "analytics", "any AnalyticsClient")]
    root += [("@Instantiated", f"entry{feature}Builder", f"Instantiator<Entry{feature}>") for feature in range(features)]
    app += lifelike_declaration("@Instantiable(isRoot: true, generateMock: true)", "Root", root)
    modules.append(("App", ["Core"] + names, app))
    return modules


def shape_q(layers, width=4, received=True):
    """Module `Feature`: `layers` layers of `width` screens, each holding `Instantiator`s of three screens of the next
    layer; every screen of the first layer is a seam, and, with `received`, every screen receives `service`. No hole:
    every type the tree instantiates is declared in `Feature`. Module `App`: the root, which instantiates `service` and
    the first seam. 3^(layers - 1) paths reach the last layer from each seam (red-team finding F5)."""
    feature = "import SafeDI\n\n" + declaration("@Instantiable", "Service", [])
    for layer in range(layers):
        for position in range(width):
            children = [f"Screen{layer + 1}x{(position + offset) % width}" for offset in range(3)] if layer + 1 < layers else []
            properties = [("@Received", "service", "Service")] if received else []
            properties += [("@Instantiated", f"screen{child[6:]}Builder", f"Instantiator<{child}>") for child in children]
            attribute = "@Instantiable(generateDependencyTree: true)" if layer == 0 else "@Instantiable"
            feature += declaration(attribute, f"Screen{layer}x{position}", properties)
    root = [("@Instantiated", "service", "Service")] if received else []
    root += [("@Instantiated", "home", "Screen0x0")]
    app = declaration("@Instantiable(isRoot: true)", "Root", root)
    return [("Feature", [], feature), ("App", ["Feature"], "import Feature\nimport SafeDI\n\n" + app)]


def shape_b(layers, mocks, width=3):
    """Module `Feature`: `layers` layers of `width` screens, each holding `Instantiator`s of three screens of the next
    layer and, past the first layer, of the screen at its own position in the layer before; a screen of the last
    layer holds one of a first-layer screen instead, so the graph is cycles through `Instantiator`s. With `mocks`,
    every screen has `generateMock: true`. Module `App`: the root, which builds the tree, with a generated mock when
    `mocks`."""
    feature = "import SafeDI\n\n" + declaration("@Instantiable", "Service", [])
    for layer in range(layers):
        for position in range(width):
            children = [f"{layer + 1}x{(position + offset) % width}" for offset in range(3)] if layer + 1 < layers else []
            if layer > 0:
                children.append(f"0x{(position + 1) % width}" if layer == layers - 1 else f"{layer - 1}x{position}")
            properties = [("@Instantiated", f"screen{child}Builder", f"Instantiator<Screen{child}>") for child in dict.fromkeys(children)]
            feature += declaration("@Instantiable(generateMock: true)" if mocks else "@Instantiable", f"Screen{layer}x{position}", properties)
    root = declaration("@Instantiable(isRoot: true, generateMock: true)" if mocks else "@Instantiable(isRoot: true)", "Root", [("@Instantiated", "service", "Service"), ("@Instantiated", "home", "Screen0x0")])
    return [("Feature", [], feature), ("App", ["Feature"], "import Feature\nimport SafeDI\n\n" + root)]


def shape_seam_holes_in_cycles(layers, width=2):
    """Module `Feature`: `layers` layers of `width` screens, each instantiating `any Tracker`, which no type of the
    module fulfills, receiving `service`, and holding `Instantiator`s of three screens of the next layer (fewer where
    the layer has fewer) and, past the first layer, of the screen at its own position in the layer before; a screen of
    the last layer holds one of a first-layer screen instead. Every first-layer screen is a seam, so the seams reach
    one another and their own trees hold cycles. Module `App`: the root and the only `Tracker`."""
    feature = "import SafeDI\n\npublic protocol Tracker: AnyObject {}\n\n" + declaration("@Instantiable", "Service", [])
    for layer in range(layers):
        for position in range(width):
            children = [f"{layer + 1}x{(position + offset) % width}" for offset in range(3)] if layer + 1 < layers else []
            if layer > 0:
                children.append(f"0x{(position + 1) % width}" if layer == layers - 1 else f"{layer - 1}x{position}")
            properties = [("@Instantiated", "tracker", "any Tracker"), ("@Received", "service", "Service")]
            properties += [("@Instantiated", f"screen{child}Builder", f"Instantiator<Screen{child}>") for child in dict.fromkeys(children)]
            attribute = "@Instantiable(generateDependencyTree: true)" if layer == 0 else "@Instantiable"
            feature += declaration(attribute, f"Screen{layer}x{position}", properties)
    app = declaration("@Instantiable(fulfillingAdditionalTypes: [(any Tracker).self])", "LiveTracker", [("@Received", "service", "Service")], conformances="Instantiable, Tracker")
    app += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "service", "Service"), ("@Instantiated", "home", "Screen0x0")])
    return [("Feature", [], feature), ("App", ["Feature"], "import Feature\nimport SafeDI\n\n" + app)]


def shape_all_to_all_tangle(members):
    """Module `Feature`: the seam `Hub` holds an `Instantiator` of each of `members` types, each of which instantiates a
    `Mark` of its own and `any Api`, which no type of the module fulfills, and holds an `Instantiator` of every other
    member: a tangle of cycles no type always encloses, where the member a builder call closes on depends on the set of
    members on the path. Module `App`: the root and the only `Api`."""
    names = [f"M{index}" for index in range(members)]
    feature = "import SafeDI\n\npublic protocol Api: AnyObject {}\n\n"
    for name in names:
        feature += declaration("@Instantiable", f"Mark{name}", [])
        properties = [("@Instantiated", f"mark{name}", f"Mark{name}")]
        properties += [("@Instantiated", f"{other.lower()}Builder", f"Instantiator<{other}>") for other in names if other != name]
        properties.append(("@Instantiated", "api", "any Api"))
        feature += declaration("@Instantiable", name, properties)
    feature += declaration("@Instantiable(generateDependencyTree: true)", "Hub", [("@Instantiated", f"{name.lower()}Builder", f"Instantiator<{name}>") for name in names])
    app = declaration("@Instantiable(fulfillingAdditionalTypes: [(any Api).self])", "LiveApi", [], conformances="Instantiable, Api")
    app += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "hub", "Hub")])
    return [("Feature", [], feature), ("App", ["Feature"], "import Feature\nimport SafeDI\n\n" + app)]


def shape_census(layers, variant, width=3):
    """The growth census's graph: `layers` layers of `width` screens, each holding `Instantiator`s of every screen of
    the next layer and receiving `service`, which the root instantiates, so width^(layers - 1) paths reach the last
    layer. `variant` adds one thing to every screen: "only-if-available", `@Instantiated(onlyIfAvailable: true) let
    tracker: (any Tracker)?`, which nothing fulfills; "received-instantiator", below the second layer, the
    `Instantiator` of the screen at its position two layers up, which that screen's parent declared; "rename",
    `@Received(fulfilledByDependencyNamed: "service", ofType: Service.self) let vendor: ServiceVendor`; "cycle", below
    the first layer, an `Instantiator` of the screen at its position one layer up; "seam", nothing, but the screens are
    in module `Feature` behind the seam `Entry`, which receives `service` and opens the first layer, and App's root
    opens `Entry`."""
    source = "public protocol ServiceVendor {}\npublic protocol Tracker {}\n\n" + declaration("@Instantiable", "Service", [], conformances="ServiceVendor, Instantiable")
    for layer in range(layers):
        for position in range(width):
            properties = [("@Received", "service", "Service")]
            if variant == "only-if-available":
                properties.append(("@Instantiated(onlyIfAvailable: true)", "tracker", "(any Tracker)?"))
            if variant == "received-instantiator" and layer > 1:
                properties.append(("@Received", f"screen{layer - 1}x{position}Builder", f"Instantiator<Screen{layer - 1}x{position}>"))
            if variant == "rename":
                properties.append(('@Received(fulfilledByDependencyNamed: "service", ofType: Service.self)', "vendor", "ServiceVendor"))
            if variant == "cycle" and layer > 0:
                properties.append(("@Instantiated", f"back{layer}", f"Instantiator<Screen{layer - 1}x{position}>"))
            if layer + 1 < layers:
                properties += [("@Instantiated", f"screen{layer + 1}x{child}Builder", f"Instantiator<Screen{layer + 1}x{child}>") for child in range(width)]
            source += declaration("@Instantiable", f"Screen{layer}x{position}", properties)
    first = [("@Instantiated", f"screen0x{child}Builder", f"Instantiator<Screen0x{child}>") for child in range(width)]
    if variant == "seam":
        source += declaration("@Instantiable(generateDependencyTree: true)", "Entry", [("@Received", "service", "Service")] + first)
        app = declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "service", "Service"), ("@Instantiated", "entryBuilder", "Instantiator<Entry>")])
        return [("Feature", [], "import SafeDI\n\n" + source), ("App", ["Feature"], "import Feature\nimport SafeDI\n\n" + app)]
    source += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "service", "Service")] + first)
    return [("App", [], "import SafeDI\n\n" + source)]


def shape_alternating_renames(layers, only_if_available, width=4):
    """One module: a root over `layers` layers of `width` screens, each holding `Instantiator`s of three screens of the
    next layer and receiving `service`, which the root instantiates. Every screen of an odd layer renames `service` as
    `renamedService`; every screen of an even layer but the first receives `renamedService`. Without
    `only_if_available` the rename is required and the receive only if available; with it, the rename is only if
    available and the receive required. Validation once keyed a subtree by the whole path to the screen whose rename
    it reads."""
    if only_if_available:
        rename = ('@Received(fulfilledByDependencyNamed: "service", ofType: Service.self, onlyIfAvailable: true)', "renamedService", "Service?")
        read = ("@Received", "renamedService", "Service?")
    else:
        rename = ('@Received(fulfilledByDependencyNamed: "service", ofType: Service.self)', "renamedService", "Service")
        read = ("@Received(onlyIfAvailable: true)", "renamedService", "Service?")
    source = "import SafeDI\n\n" + declaration("@Instantiable", "Service", [])
    for layer in range(layers):
        for position in range(width):
            children = [f"{layer + 1}x{(position + offset) % width}" for offset in range(3)] if layer + 1 < layers else []
            properties = [("@Received", "service", "Service")]
            if layer % 2 == 1:
                properties.append(rename)
            elif layer > 0:
                properties.append(read)
            properties += [("@Instantiated", f"screen{child}Builder", f"Instantiator<Screen{child}>") for child in children]
            source += declaration("@Instantiable", f"Screen{layer}x{position}", properties)
    source += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "service", "Service"), ("@Instantiated", "home", "Screen0x0")])
    return [("App", [], source)]


def shape_parent_router(layers, width=3, seam=False):
    """One module: a root over `layers` layers of `width` screens, each holding `Instantiator`s of every screen of the
    next layer, instantiating a `Router` under its own layer's label and receiving the one the layer before declares,
    so each screen receives what every one of its parents declares. With `seam`, module `Feature` holds the screens
    under a seam `Home`, whose own module lays out its tree, and module `App` holds the root, which builds `Home`."""
    source = "import SafeDI\n\n" + declaration("@Instantiable", "Router", [])
    for layer in range(layers):
        for position in range(width):
            properties = [("@Instantiated", f"router{layer}", "Router")]
            if layer > 0:
                properties.append(("@Received", f"router{layer - 1}", "Router"))
            if layer + 1 < layers:
                properties += [("@Instantiated", f"screen{layer + 1}x{child}Builder", f"Instantiator<Screen{layer + 1}x{child}>") for child in range(width)]
            source += declaration("@Instantiable", f"Screen{layer}x{position}", properties)
    if seam:
        source += declaration("@Instantiable(generateDependencyTree: true)", "Home", [("@Instantiated", f"screen0x{child}Builder", f"Instantiator<Screen0x{child}>") for child in range(width)])
        return [("Feature", [], source), ("App", ["Feature"], "import Feature\nimport SafeDI\n\n" + declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "home", "Home")]))]
    source += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", f"screen0x{child}Builder", f"Instantiator<Screen0x{child}>") for child in range(width)])
    return [("App", [], source)]


def shape_leaves_reached_twice(depth, leaves=10, values=60):
    """One module: a root that instantiates `values` values and the first of a chain of `depth` screens, each
    instantiating three values, an `Instantiator` of the next screen, and `Instantiator`s of its own `leaves` leaves and
    of the leaves of the screen before. Each leaf instantiates a model of its own, so every leaf and model is reached
    exactly twice, one screen apart, beneath as many screens as the chain is long there."""
    source = "import SafeDI\n\n" + declaration("@Instantiable", "Value", [])
    for screen in range(depth):
        properties = [("@Instantiated", f"screen{screen}Value{index}", "Value") for index in range(3)]
        if screen + 1 < depth:
            properties.append(("@Instantiated", f"screen{screen + 1}Builder", f"Instantiator<Screen{screen + 1}>"))
        for owner in ([screen, screen - 1] if screen > 0 else [screen]):
            properties += [("@Instantiated", f"leaf{owner}x{leaf}Builder", f"Instantiator<Leaf{owner}x{leaf}>") for leaf in range(leaves)]
        source += declaration("@Instantiable", f"Screen{screen}", properties)
        for leaf in range(leaves):
            source += declaration("@Instantiable", f"Leaf{screen}x{leaf}", [("@Instantiated", "model", f"Model{screen}x{leaf}")])
            source += declaration("@Instantiable", f"Model{screen}x{leaf}", [])
    root = [("@Instantiated", f"rootValue{index}", "Value") for index in range(values)]
    source += declaration("@Instantiable(isRoot: true)", "Root", root + [("@Instantiated", "screen0Builder", "Instantiator<Screen0>")])
    return [("App", [], source)]


def shape_large_app(features, leaves, fan=3, values=3, leaves_per_feature=20, seed=3):
    """One module: a root that instantiates sixty values and holds an `Instantiator` of feature 0, `features` features
    in a tree of `fan` children each, each instantiating `values` values and holding `Instantiator`s of its children
    and of `leaves_per_feature` of `leaves` leaves drawn from `seed`, and each leaf instantiating a model of its own."""
    generator = random.Random(seed)
    source = "import SafeDI\n\n" + declaration("@Instantiable", "Value", [])
    root = [("@Instantiated", f"rootValue{index}", "Value") for index in range(60)]
    source += declaration("@Instantiable(isRoot: true)", "Root", root + [("@Instantiated", "feature0Builder", "Instantiator<Feature0>")])
    for feature in range(features):
        properties = [("@Instantiated", f"feature{feature}Value{index}", "Value") for index in range(values)]
        children = range(feature * fan + 1, min(feature * fan + fan + 1, features))
        properties += [("@Instantiated", f"feature{child}Builder", f"Instantiator<Feature{child}>") for child in children]
        properties += [("@Instantiated", f"leaf{leaf}Builder", f"Instantiator<Leaf{leaf}>") for leaf in sorted(generator.sample(range(leaves), leaves_per_feature))]
        source += declaration("@Instantiable", f"Feature{feature}", properties)
    for leaf in range(leaves):
        source += declaration("@Instantiable", f"Leaf{leaf}", [("@Instantiated", "model", f"Model{leaf}")])
        source += declaration("@Instantiable", f"Model{leaf}", [])
    return [("App", [], source)]


def shape_chain_of_declarations(depth):
    """One module: a root that instantiates the first of a chain of `depth` screens, each instantiating the next, so
    the last screen has every other one above it."""
    source = "import SafeDI\n\n"
    for screen in range(depth):
        properties = [("@Instantiated", f"screen{screen + 1}", f"Screen{screen + 1}")] if screen + 1 < depth else []
        source += declaration("@Instantiable", f"Screen{screen}", properties)
    source += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "screen0", "Screen0")])
    return [("App", [], source)]


def shape_chain_inside_lazy_cycle(depth):
    """One module: a root that instantiates `Cycle`, which instantiates the first of a chain of `depth` features, each
    instantiating the next, and holds an `Instantiator` of `Reopener`, which instantiates `Cycle` again, so every feature
    is built inside the builder function the lazy cycle closes on."""
    source = "import SafeDI\n\n"
    source += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "cycle", "Cycle")])
    source += declaration("@Instantiable", "Cycle", [("@Instantiated", "feature0", "Feature0"), ("@Instantiated", "reopenerBuilder", "Instantiator<Reopener>")])
    source += declaration("@Instantiable", "Reopener", [("@Instantiated", "cycle", "Cycle")])
    for feature in range(depth):
        properties = [("@Instantiated", f"feature{feature + 1}", f"Feature{feature + 1}")] if feature + 1 < depth else []
        source += declaration("@Instantiable", f"Feature{feature}", properties)
    return [("App", [], source)]


def shape_deep_lazy_cycle(depth):
    """One module: a root that instantiates `mark` and holds an `Instantiator` of `Feature0`, the first of a chain of
    `depth` features, each instantiating the next. `Feature0` receives `mark`, and the last feature declares `mark` again
    and holds an `Instantiator` of `Feature0`, which closes a lazy cycle through every feature."""
    source = "import SafeDI\n\n" + declaration("@Instantiable", "Mark", [])
    root = [("@Instantiated", "mark", "Mark"), ("@Instantiated", "feature0Builder", "Instantiator<Feature0>")]
    source += declaration("@Instantiable(isRoot: true)", "Root", root)
    source += declaration("@Instantiable", "Feature0", [("@Received", "mark", "Mark"), ("@Instantiated", "feature1", "Feature1")])
    for feature in range(1, depth - 1):
        source += declaration("@Instantiable", f"Feature{feature}", [("@Instantiated", f"feature{feature + 1}", f"Feature{feature + 1}")])
    source += declaration("@Instantiable", f"Feature{depth - 1}", root)
    return [("App", [], source)]


def shape_leaves_reached_from_two_screens(width):
    """One module: a root that instantiates `First`, `Even`, `Odd` and `Third`. `First` and `Third` each instantiate
    every one of `width` leaves, `Even` those at even positions and `Odd` the others, and each leaf instantiates a model
    of its own. Every leaf is reached three times: its second reach is beneath `Even` or `Odd`, in turn from one leaf
    to the next, so what `Third` finds remembered of its leaves alternates between two screens."""
    source = "import SafeDI\n\n"
    leaves = [("@Instantiated", f"leaf{leaf}", f"Leaf{leaf}") for leaf in range(width)]
    for leaf in range(width):
        source += declaration("@Instantiable", f"Leaf{leaf}", [("@Instantiated", "model", f"Model{leaf}")])
        source += declaration("@Instantiable", f"Model{leaf}", [])
    source += declaration("@Instantiable", "First", leaves)
    source += declaration("@Instantiable", "Even", leaves[0::2])
    source += declaration("@Instantiable", "Odd", leaves[1::2])
    source += declaration("@Instantiable", "Third", leaves)
    root = [("@Instantiated", label, type_) for label, type_ in [("first", "First"), ("even", "Even"), ("odd", "Odd"), ("third", "Third")]]
    source += declaration("@Instantiable(isRoot: true)", "Root", root)
    return [("App", [], source)]


def shape_leaves_reached_three_times_down_chain(depth):
    """One module: a root over a chain of `depth` screens, each instantiating three values, `Instantiator`s of a leaf of
    its own and of the leaves of the two screens before, and then an `Instantiator` of the next screen. Each leaf
    instantiates a model of its own, so every leaf is reached three times, one screen apart, each time before the walk
    goes a screen deeper, and every model twice."""
    source = "import SafeDI\n\n" + declaration("@Instantiable", "Value", [])
    for screen in range(depth):
        properties = [("@Instantiated", f"screen{screen}Value{index}", "Value") for index in range(3)]
        properties += [("@Instantiated", f"leaf{owner}Builder", f"Instantiator<Leaf{owner}>") for owner in range(screen, max(screen - 3, -1), -1)]
        if screen + 1 < depth:
            properties.append(("@Instantiated", f"screen{screen + 1}Builder", f"Instantiator<Screen{screen + 1}>"))
        source += declaration("@Instantiable", f"Screen{screen}", properties)
        source += declaration("@Instantiable", f"Leaf{screen}", [("@Instantiated", "model", f"Model{screen}")])
        source += declaration("@Instantiable", f"Model{screen}", [])
    source += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "screen0Builder", "Instantiator<Screen0>")])
    return [("App", [], source)]


def shape_components_on_two_wide_screens(components, screens=40, values=400):
    """One module: a root that instantiates `values` values and holds an `Instantiator` of each of `screens` screens.
    Each screen instantiates `components` components of its own and those of the screen before it, the first screen
    those of the last, so every component is on two screens; each component receives one of the root's values and
    instantiates a model of its own. Nothing is more than three scopes from the root: what the walk hands a component
    grows with the root's labels and with its screen's width, not with depth."""
    source = "import SafeDI\n\n" + declaration("@Instantiable", "Value", [])
    for screen in range(screens):
        properties = []
        for owner in (screen, (screen - 1) % screens):
            properties += [("@Instantiated", f"component{owner}x{index}", f"Component{owner}x{index}") for index in range(components)]
        source += declaration("@Instantiable", f"Screen{screen}", properties)
        for index in range(components):
            received = ("@Received", f"value{(screen * components + index) % values}", "Value")
            source += declaration("@Instantiable", f"Component{screen}x{index}", [received, ("@Instantiated", "model", f"Model{screen}x{index}")])
            source += declaration("@Instantiable", f"Model{screen}x{index}", [])
    root = [("@Instantiated", f"value{index}", "Value") for index in range(values)]
    root += [("@Instantiated", f"screen{screen}Builder", f"Instantiator<Screen{screen}>") for screen in range(screens)]
    source += declaration("@Instantiable(isRoot: true)", "Root", root)
    return [("App", [], source)]


def shape_back_links(links, features=6, layers=2, width=2, state_only_if_available=False):
    """One module: a root that holds an `Instantiator` of each of `features` features' entries. Each entry instantiates
    a state of its feature's own type under one label, `Instantiator`s of its first layer of `width` screens, and one
    of the entry of the feature before it and of the feature three before it. Each screen receives its feature's state
    and holds `Instantiator`s of two screens of the next layer, and in the first `links` features the last screen of
    the last layer holds one of its own feature's entry: a link back, as a tab that opens its flow's start again. A
    feature is reached beneath every set of features that open it, each of which declares the label with another
    type, and a link is inside the tree of every feature that reaches its own, so the paths through the links multiply
    with them, while each type's own tree is the same on every path. With `state_only_if_available`, each screen
    receives the state only if available."""
    source = "import SafeDI\n\n"
    for feature in range(features):
        source += declaration("@Instantiable", f"State{feature}", [])
        entry = [("@Instantiated", "state", f"State{feature}")]
        entry += [("@Instantiated", f"screen0x{position}Builder", f"Instantiator<Screen{feature}x0x{position}>") for position in range(width)]
        entry += [("@Instantiated", f"feature{opened}Builder", f"Instantiator<Entry{opened}>") for opened in (feature - 1, feature - 3) if opened >= 0]
        source += declaration("@Instantiable", f"Entry{feature}", entry)
        for layer in range(layers):
            for position in range(width):
                properties = [("@Received(onlyIfAvailable: true)", "state", f"State{feature}?") if state_only_if_available else ("@Received", "state", f"State{feature}")]
                if layer < layers - 1:
                    properties += [
                        ("@Instantiated", f"screen{layer + 1}x{child}Builder", f"Instantiator<Screen{feature}x{layer + 1}x{child}>")
                        for child in dict.fromkeys(((position + offset) % width for offset in range(2)))
                    ]
                elif position == width - 1 and feature < links:
                    properties.append(("@Instantiated", "entryBackBuilder", f"Instantiator<Entry{feature}>"))
                source += declaration("@Instantiable", f"Screen{feature}x{layer}x{position}", properties)
    source += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", f"feature{feature}Builder", f"Instantiator<Entry{feature}>") for feature in range(features)])
    return [("App", [], source)]


def shape_feature_labels_over_shared_tree(labels, features=60, shared=1000):
    """One module: a root that instantiates six services and holds an `Instantiator` of each of `features` features'
    entries. Each entry instantiates `labels` values, each under a label every feature declares with a type of its own,
    and holds an `Instantiator` of the first of its feature's three screens. Each screen receives its feature's values
    and holds an `Instantiator` of the next screen; the last holds one of its feature's entry, a link back, and one of
    the first of `shared` types, a tree every feature opens, each type of which receives the six services and
    instantiates two more. No feature's value can reach another feature's screens, and the shared tree reads none of
    them, so what validation asks of each label is settled by its own feature's four types."""
    source = "import SafeDI\n\n"
    services = [("service%d" % service, "Service%d" % service) for service in range(6)]
    for _, service in services:
        source += declaration("@Instantiable", service, [])
    for index in range(shared):
        properties = [("@Received", label, type_) for label, type_ in services]
        properties += [("@Instantiated", f"shared{child}", f"Shared{child}") for child in (2 * index + 1, 2 * index + 2) if child < shared]
        source += declaration("@Instantiable", f"Shared{index}", properties)
    for feature in range(features):
        for label in range(labels):
            source += declaration("@Instantiable", f"Value{feature}x{label}", [])
        entry = [("@Instantiated", f"value{label}", f"Value{feature}x{label}") for label in range(labels)]
        source += declaration("@Instantiable", f"Entry{feature}", entry + [("@Instantiated", "screen0Builder", f"Instantiator<Screen{feature}x0>")])
        for screen in range(3):
            properties = [("@Received", f"value{label}", f"Value{feature}x{label}") for label in range(labels)]
            if screen < 2:
                properties.append(("@Instantiated", f"screen{screen + 1}Builder", f"Instantiator<Screen{feature}x{screen + 1}>"))
            else:
                properties += [("@Instantiated", "entryBackBuilder", f"Instantiator<Entry{feature}>"), ("@Instantiated", "sharedBuilder", "Instantiator<Shared0>")]
            source += declaration("@Instantiable", f"Screen{feature}x{screen}", properties)
    root = [("@Instantiated", label, type_) for label, type_ in services]
    root += [("@Instantiated", f"feature{feature}Builder", f"Instantiator<Entry{feature}>") for feature in range(features)]
    source += declaration("@Instantiable(isRoot: true)", "Root", root)
    return [("App", [], source)]


def shape_screens_opening_screen_above(layers, width=2):
    """One module: a root over `layers` layers of `width` screens, each screen instantiating every screen of the next
    layer, and each screen below the first holding an `Instantiator` of the first screen of the layer above, as a screen
    that can open its parent's flow again. The last layer's screens each instantiate a leaf that holds a
    `SendableInstantiator` and an `Instantiator` of a value, so the module names a builder that is `Sendable` and a
    wrapper that is not, and every tree is walked for what its `@Sendable` functions capture. The links up make the
    root's tree build a screen's subtree again beneath the screens below it, sharing their generators, so a walk that
    enters a shared generator once for each path to it grows by a factor of five with each layer."""
    source = "import SafeDI\n\n"
    source += declaration("@Instantiable", "Value", [], conformances="Instantiable, Sendable")
    source += declaration("@Instantiable", "Leaf", [("@Instantiated", "valueBuilder", "SendableInstantiator<Value>"), ("@Instantiated", "otherValueBuilder", "Instantiator<Value>")])
    for layer in range(layers):
        for position in range(width):
            properties = [("@Instantiated", f"next{child}", f"Layer{layer + 1}Screen{child}") for child in range(width)] if layer < layers - 1 else [("@Instantiated", "leaf", "Leaf")]
            if layer > 0:
                properties.append(("@Instantiated", "parentFlowBuilder", f"Instantiator<Layer{layer - 1}Screen0>"))
            source += declaration("@Instantiable", f"Layer{layer}Screen{position}", properties)
    source += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", f"next{child}", f"Layer0Screen{child}") for child in range(width)])
    return [("App", [], source)]


def shape_screens_opening_screen_above_over_twin_cycle(layers, width=2):
    """One module: `shape_screens_opening_screen_above`'s layers of screens over a cycle whose member is declared twice,
    lazily and by value. Each last-layer screen instantiates `TwinFirst`, which instantiates `model` as a
    `LazilyInstantiated<Model>`; `Model` holds an `Instantiator<TwinSecond>`, and `TwinSecond` instantiates `model` by
    value, so the two declarations of `model` partition the cycle's variants apart."""
    source = "import SafeDI\n\n"
    source += declaration("@Instantiable", "TwinFirst", [("@Instantiated", "model", "LazilyInstantiated<Model>")])
    source += declaration("@Instantiable", "TwinSecond", [("@Instantiated", "model", "Model")])
    source += declaration("@Instantiable", "Model", [("@Instantiated", "secondBuilder", "Instantiator<TwinSecond>")])
    for layer in range(layers):
        for position in range(width):
            properties = [("@Instantiated", f"next{child}", f"Layer{layer + 1}Screen{child}") for child in range(width)] if layer < layers - 1 else [("@Instantiated", "first", "TwinFirst")]
            if layer > 0:
                properties.append(("@Instantiated", "parentFlowBuilder", f"Instantiator<Layer{layer - 1}Screen0>"))
            source += declaration("@Instantiable", f"Layer{layer}Screen{position}", properties)
    source += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", f"next{child}", f"Layer0Screen{child}") for child in range(width)])
    return [("App", [], source)]


def shape_seam_screens_opening_screen_above(layers, width=2):
    """Module `Feature`: `Home`, a seam, over `layers` layers of `width` screens, each screen instantiating every
    screen of the next layer, and each screen below the first holding an `Instantiator` of the first screen of the layer
    above, as `shape_screens_opening_screen_above` lays them out; each last-layer screen instantiates a leaf that
    instantiates `any Api`, which no type of the module fulfills, so every leaf is a place of the seam's hole, and the
    links up make every place reachable again beneath the screens below it. Module `App`: the root and the only `Api`."""
    feature = "import SafeDI\n\npublic protocol Api: AnyObject {}\n\n"
    feature += declaration("@Instantiable", "Leaf", [("@Instantiated", "api", "any Api")])
    for layer in range(layers):
        for position in range(width):
            properties = [("@Instantiated", f"next{child}", f"Layer{layer + 1}Screen{child}") for child in range(width)] if layer < layers - 1 else [("@Instantiated", "leaf", "Leaf")]
            if layer > 0:
                properties.append(("@Instantiated", "parentFlowBuilder", f"Instantiator<Layer{layer - 1}Screen0>"))
            feature += declaration("@Instantiable", f"Layer{layer}Screen{position}", properties)
    feature += declaration("@Instantiable(generateDependencyTree: true)", "Home", [("@Instantiated", f"next{child}", f"Layer0Screen{child}") for child in range(width)])
    app = declaration("@Instantiable(fulfillingAdditionalTypes: [(any Api).self])", "LiveApi", [], conformances="Instantiable, Api")
    app += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "home", "Home")])
    return [("Feature", [], feature), ("App", ["Feature"], "import Feature\nimport SafeDI\n\n" + app)]


def shape_loop_of_sendable_library_builders(types):
    """Module `Stages`: `types` seams in a loop, each holding a `SendableInstantiator` of the next; the first also holds an
    `ErasedInstantiator` of `any Prop`, which no type of the module fulfills. Module `Theaters`: `Theater`, a seam that
    instantiates the loop's second type lazily, and `Puppet`, which fills the place, holds a `SendableInstantiator` of the
    loop's first type and instantiates `any Glow` only if available, a place of `Theater`. Module `App`: the root and the
    only `Glow`."""
    sendable = "Instantiable, @unchecked Sendable"
    stages = "import SafeDI\n\npublic protocol Prop: AnyObject, Sendable {}\n\npublic protocol Glow: Sendable {}\n\n"
    for index in range(types):
        following = (index + 1) % types
        properties = [("@Instantiated", f"stage{following}Builder", f"SendableInstantiator<Stage{following}>")]
        if index == 0:
            properties.append(('@Instantiated(fulfilledByType: "Puppet")', "prop", "ErasedInstantiator<(), any Prop>"))
        stages += declaration("@Instantiable(generateDependencyTree: true)", f"Stage{index}", properties, conformances=sendable)
    theaters = declaration("@Instantiable(generateDependencyTree: true)", "Theater", [("@Instantiated", "stage1", "LazilyInstantiated<Stage1>")], conformances=sendable)
    theaters += declaration("@Instantiable", "Puppet", [("@Instantiated", "stage0Builder", "SendableInstantiator<Stage0>"), ("@Instantiated(onlyIfAvailable: true)", "glow", "(any Glow)?")], conformances="Instantiable, Prop, @unchecked Sendable")
    app = declaration("@Instantiable(fulfillingAdditionalTypes: [(any Glow).self])", "LiveGlow", [], conformances="Instantiable, Glow, @unchecked Sendable")
    app += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "theater", "Theater")], conformances=sendable)
    return [
        ("Stages", [], stages),
        ("Theaters", ["Stages"], "import SafeDI\nimport Stages\n\n" + theaters),
        ("App", ["Stages", "Theaters"], "import SafeDI\nimport Stages\nimport Theaters\n\n" + app),
    ]


def shape_loop_opened_at_every_type(types):
    """Module `Home`: a loop of `types` types, every second one behind an `Instantiator`, whose last builds a place, and `House`,
    a library type that builds each type of the loop itself. Module `App`: the root and the pane that fills the place."""
    public = "Instantiable, @unchecked Sendable"
    indices = range(types)
    home = "import SafeDI\n\npublic protocol Window: Sendable {}\n\n"
    held = [(f"room{index}", f"Room{index}" if index % 2 else f"Instantiator<Room{index}>") for index in indices]
    for index in indices:
        properties = [("@Instantiated", *held[(index + 1) % types])]
        if index == types - 1:
            properties.insert(0, ("@Instantiated", "window", "any Window"))
        home += declaration("@Instantiable", f"Room{index}", properties, conformances=public)
    home += declaration("@Instantiable(generateDependencyTree: true)", "House", [("@Instantiated", *room) for room in held], conformances=public)
    app = declaration("@Instantiable(fulfillingAdditionalTypes: [(any Window).self])", "Pane", [], conformances=f"{public}, Window")
    app += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "house", "House")], conformances=public)
    return [
        ("Home", [], home),
        ("App", ["Home"], "import SafeDI\nimport Home\n\n" + app),
    ]


def shape_library_fills_filled_themselves(fills):
    """Module `Services`: a protocol per fill and `Glow`. One module per library: `Library0`, and `Library1` through
    `Library<fills>`, each fulfilling the place of the one before it and holding a place of its own for the next; the last
    one's place, `any Glow` only if available, only `App` fulfills. Module `Shell`: `Caller`, a seam that instantiates
    `Library0` and so fills every place but the last. Module `App`: the root and the only `Glow`."""
    sendable = "Instantiable, @unchecked Sendable"
    services = "import SafeDI\n\npublic protocol Glow: Sendable {}\n\n" + "".join(f"public protocol Service{index}: Sendable {{}}\n" for index in range(fills))
    modules = [("Services", [], services)]
    for index in range(fills + 1):
        place = ("@Instantiated(onlyIfAvailable: true)", "glow", "(any Glow)?") if index == fills else ("@Instantiated", "service", f"any Service{index}")
        fulfilled = "" if index == 0 else f", fulfillingAdditionalTypes: [(any Service{index - 1}).self]"
        library = declaration(f"@Instantiable(generateDependencyTree: true{fulfilled})", f"Library{index}", [place], conformances=sendable + ("" if index == 0 else f", Service{index - 1}"))
        modules.append((f"Library{index}Module", ["Services"], "import SafeDI\nimport Services\n\n" + library))
    beneath = [name for name, _, _ in modules]
    caller = declaration("@Instantiable(generateDependencyTree: true)", "Caller", [("@Instantiated", "library", "Library0")], conformances=sendable)
    app = declaration("@Instantiable(fulfillingAdditionalTypes: [(any Glow).self])", "LiveGlow", [], conformances=f"{sendable}, Glow")
    app += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "caller", "Caller")], conformances=sendable)
    return modules + [
        ("Shell", beneath, "import SafeDI\n" + "".join(f"import {name}\n" for name in beneath) + "\n" + caller),
        ("App", beneath + ["Shell"], "import SafeDI\nimport Services\nimport Shell\n\n" + app),
    ]


def shape_library_places_left_nil(places):
    """Module `Plans`: a protocol per place, `Home`, `Den`, `Lamp`, and `Block`, a seam that builds the only `Home`. Module
    `Houses`: `House`, the seam that is that `Home`, which builds a `Lamp` and a `Den`. Module `Rooms`: `Room`, the seam that is
    that `Den` and holds `places` places only if available. Module `Streets`: `Street`, a seam that instantiates `Block` and
    fills it with the other two. Module `App`: `Root`, and one type that fulfills every place and reads the `Lamp`,
    which nothing hands it. One finding stands for all the places, and each is left `nil` with a comment that says why. `Root`
    is a library type of the app, since SafeDI stops an app whose own root leaves a place `nil` that a type fulfills."""
    public = "Instantiable, @unchecked Sendable"
    plans = "import SafeDI\n\npublic protocol Home: Sendable {}\n\npublic protocol Den: Sendable {}\n\n" + "".join(f"public protocol Window{index}: Sendable {{}}\n" for index in range(places)) + "\n"
    plans += declaration("@Instantiable", "Lamp", [], conformances=public)
    plans += declaration("@Instantiable(generateDependencyTree: true)", "Block", [('@Instantiated(fulfilledByType: "House")', "houseBuilder", "ErasedInstantiator<(), any Home>")], conformances=public)
    houses = declaration("@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Home).self])", "House", [("@Instantiated", "lamp", "Lamp"), ("@Instantiated", "den", "any Den")], conformances=f"{public}, Home")
    rooms = declaration("@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Den).self])", "Room", [("@Instantiated(onlyIfAvailable: true)", f"window{index}", f"(any Window{index})?") for index in range(places)], conformances=f"{public}, Den")
    streets = declaration("@Instantiable(generateDependencyTree: true)", "Street", [("@Instantiated", "block", "Block")], conformances=public)
    windows = [f"Window{index}" for index in range(places)]
    app = declaration(f"@Instantiable(fulfillingAdditionalTypes: [{', '.join(f'(any {window}).self' for window in windows)}])", "Pane", [("@Received", "lamp", "Lamp")], conformances=", ".join([public] + windows))
    app += declaration("@Instantiable(generateDependencyTree: true)", "Root", [("@Instantiated", "street", "Street")], conformances=public)
    return [
        ("Plans", [], plans),
        ("Houses", ["Plans"], "import SafeDI\nimport Plans\n\n" + houses),
        ("Rooms", ["Plans"], "import SafeDI\nimport Plans\n\n" + rooms),
        ("Streets", ["Plans", "Houses", "Rooms"], "import SafeDI\nimport Houses\nimport Plans\nimport Rooms\n\n" + streets),
        ("App", ["Plans", "Houses", "Rooms", "Streets"], "import SafeDI\nimport Houses\nimport Plans\nimport Rooms\nimport Streets\n\n" + app),
    ]


def shape_loop_through_libraries(libraries, places=1, wrappers=("Instantiator", "SendableInstantiator", None)):
    """Module `Yards`: `Shed`, a seam that builds `places` seams, `Latch0`, `Latch1` and so on, each of which holds a place of
    its own; and `libraries` more seams, `Gate0`, `Gate1` and so on, each of which builds a `Shed`. Module `Houses`: `Room`,
    which holds every `Gate`, each in the next of `wrappers`, or itself for `None`, and `any Window` only if available; a
    type for each place, which fills it and holds a builder of `Room`; and `House`, the seam that holds a builder of `Room`.
    Module `App`: the root and the only `Window`. The loop leads from `Room` through each `Gate` back to `Room`, so the seams
    can stand around each other in any order."""
    public = "Instantiable, @unchecked Sendable"
    library = "@Instantiable(generateDependencyTree: true)"
    yards = "import SafeDI\n\n" + "".join(f"public protocol Bolt{index}: Sendable {{}}\n\n" for index in range(places))
    for index in range(places):
        yards += declaration(library, f"Latch{index}", [("@Instantiated", "bolt", f"any Bolt{index}")], conformances=public)
    yards += declaration(library, "Shed", [("@Instantiated", f"latch{index}", f"Latch{index}") for index in range(places)], conformances=public)
    gates = []
    for index in range(libraries):
        yards += declaration(library, f"Gate{index}", [("@Instantiated", "shed", "Shed")], conformances=public)
        wrapper = wrappers[index % len(wrappers)]
        gates.append(("@Instantiated", f"gate{index}", f"{wrapper}<Gate{index}>" if wrapper else f"Gate{index}"))
    room = ("@Instantiated", "roomBuilder", "Instantiator<Room>")
    houses = "import SafeDI\nimport Yards\n\npublic protocol Window: Sendable {}\n\n"
    houses += declaration("@Instantiable", "Room", [("@Instantiated(onlyIfAvailable: true)", "window", "(any Window)?")] + gates, conformances=public)
    for index in range(places):
        houses += declaration(f"@Instantiable(fulfillingAdditionalTypes: [(any Bolt{index}).self])", f"Rod{index}", [room], conformances=f"{public}, Bolt{index}")
    houses += declaration(library, "House", [room], conformances=public)
    app = declaration("@Instantiable(fulfillingAdditionalTypes: [(any Window).self])", "Pane", [], conformances=f"{public}, Window")
    app += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "house", "House")], conformances=public)
    return [
        ("Yards", [], yards),
        ("Houses", ["Yards"], houses),
        ("App", ["Yards", "Houses"], "import SafeDI\nimport Houses\nimport Yards\n\n" + app),
    ]


def shape_rooms_leading_back_to_one_another(rooms):
    """Module `Porches`: `Shed`, a seam that builds a place, and a seam per room, `Gate0` and so on, each of which builds a
    `Shed`. Module `Houses`: the rooms, each of which holds a builder of its own gate and `any Window` only if available;
    `Pole`, which fills the place and holds a builder of every room; and `House`, the seam that holds a builder of every room
    too. Module `App`: the root and the only `Window`. So beneath each gate every room stands again, and as many ways as there
    are rooms lead to each room there."""
    public = "Instantiable, @unchecked Sendable"
    library = "@Instantiable(generateDependencyTree: true)"
    opened = [("@Instantiated", f"room{index}", f"Instantiator<Room{index}>") for index in range(rooms)]
    porches = "import SafeDI\n\npublic protocol Post: Sendable {}\n\n"
    porches += declaration(library, "Shed", [("@Instantiated", "post", "any Post")], conformances=public)
    porches += "".join(declaration(library, f"Gate{index}", [("@Instantiated", "shed", "Shed")], conformances=public) for index in range(rooms))
    houses = "import Porches\nimport SafeDI\n\npublic protocol Window: Sendable {}\n\n"
    houses += "".join(declaration("@Instantiable", f"Room{index}", [("@Instantiated(onlyIfAvailable: true)", "window", "(any Window)?"), ("@Instantiated", f"gate{index}", f"Instantiator<Gate{index}>")], conformances=public) for index in range(rooms))
    houses += declaration("@Instantiable(fulfillingAdditionalTypes: [(any Post).self])", "Pole", opened, conformances=f"{public}, Post")
    houses += declaration(library, "House", opened, conformances=public)
    app = declaration("@Instantiable(fulfillingAdditionalTypes: [(any Window).self])", "Pane", [], conformances=f"{public}, Window")
    app += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "house", "House")], conformances=public)
    return [
        ("Porches", [], porches),
        ("Houses", ["Porches"], houses),
        ("App", ["Porches", "Houses"], "import Houses\nimport Porches\nimport SafeDI\n\n" + app),
    ]


def shape_library_places_refused_in_turn(places, in_ring=False):
    """`shape_library_places_left_nil`'s modules with a `Street`, `Block`, `House` and `Room` per place. The library type `Town`
    in module `App` builds every street, and the pane that fills each place builds a `Town` again. Each pane but the last reads
    the lamp that the next one's place isn't handed, and the first its own place's too. So each fill is an error only while
    the one before it is made, and every second place is filled. `Root` is a library type here
    too. `in_ring`: each street stands in a library type of its own, `Town0` and so on, and the pane that fills its place
    builds the next one, the last the first."""
    public = "Instantiable, @unchecked Sendable"
    seam = "@Instantiable(generateDependencyTree: true"
    indices = range(places)
    plans = "import SafeDI\n\n" + "".join(f"public protocol {name}{index}: Sendable {{}}\n" for index in indices for name in ("Home", "Den", "Window")) + "\n"
    plans += "".join(declaration("@Instantiable", f"Lamp{index}", [], conformances=public) for index in indices)
    plans += "".join(declaration(f"{seam})", f"Block{index}", [(f'@Instantiated(fulfilledByType: "House{index}")', "houseBuilder", f"ErasedInstantiator<(), any Home{index}>")], conformances=public) for index in indices)
    houses = "".join(declaration(f"{seam}, fulfillingAdditionalTypes: [(any Home{index}).self])", f"House{index}", [("@Instantiated", f"lamp{index}", f"Lamp{index}"), ("@Instantiated", "den", f"any Den{index}")], conformances=f"{public}, Home{index}") for index in indices)
    rooms = "".join(declaration(f"{seam}, fulfillingAdditionalTypes: [(any Den{index}).self])", f"Room{index}", [("@Instantiated(onlyIfAvailable: true)", "window", f"(any Window{index})?")], conformances=f"{public}, Den{index}") for index in indices)
    streets = "".join(declaration(f"{seam})", f"Street{index}", [("@Instantiated", "block", f"Block{index}")], conformances=public) for index in indices)
    app = ""
    for index in indices:
        lamps = ([0] if index == 0 else []) + ([index + 1] if index + 1 < places else [])
        app += declaration(f"@Instantiable(fulfillingAdditionalTypes: [(any Window{index}).self])", f"Pane{index}", [("@Received", f"lamp{lamp}", f"Lamp{lamp}") for lamp in lamps] + [("@Instantiated", "townBuilder", f"Instantiator<Town{(index + 1) % places if in_ring else ''}>")], conformances=f"{public}, Window{index}")
    streets_by_town = [("Town" + (f"{index}" if in_ring else ""), [index] if in_ring else indices) for index in (indices if in_ring else [0])]
    app += "".join(declaration(f"{seam})", town, [("@Instantiated", f"street{index}", f"Street{index}") for index in built], conformances=public) for town, built in streets_by_town)
    app += declaration(f"{seam})", "Root", [("@Instantiated", f"lamp{index}", f"Lamp{index}") for index in indices] + [("@Instantiated", "town", streets_by_town[0][0])], conformances=public)
    return [
        ("Plans", [], plans),
        ("Houses", ["Plans"], "import SafeDI\nimport Plans\n\n" + houses),
        ("Rooms", ["Plans"], "import SafeDI\nimport Plans\n\n" + rooms),
        ("Streets", ["Plans", "Houses", "Rooms"], "import SafeDI\nimport Houses\nimport Plans\nimport Rooms\n\n" + streets),
        ("App", ["Plans", "Houses", "Rooms", "Streets"], "import SafeDI\nimport Houses\nimport Plans\nimport Rooms\nimport Streets\n\n" + app),
    ]


def shape_library_fills_reading_every_value(values, places=16):
    """Module `Rooms`: `values` types, `Room`, which holds `places` places, `House`, which builds each of the values and the
    `Room`, and `Street`, a seam that builds the `House`. Module `App`: the root, and a type for each place that fulfills it and
    receives every value, so each place is handed all of them and each fill reads them all."""
    rooms = "import SafeDI\n\n" + "".join(f"public protocol Window{index}: AnyObject {{}}\n" for index in range(places)) + "\n"
    rooms += "".join(declaration("@Instantiable", f"Lamp{index}", []) for index in range(values))
    rooms += declaration("@Instantiable", "Room", [("@Instantiated", f"window{index}", f"any Window{index}") for index in range(places)])
    rooms += declaration("@Instantiable", "House", [("@Instantiated", f"lamp{index}", f"Lamp{index}") for index in range(values)] + [("@Instantiated", "room", "Room")])
    rooms += declaration("@Instantiable(generateDependencyTree: true)", "Street", [("@Instantiated", "house", "House")])
    app = "".join(declaration(f"@Instantiable(fulfillingAdditionalTypes: [(any Window{place}).self])", f"Pane{place}", [("@Received", f"lamp{index}", f"Lamp{index}") for index in range(values)], conformances=f"Instantiable, Window{place}") for place in range(places))
    app += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "street", "Street")])
    return [
        ("Rooms", [], rooms),
        ("App", ["Rooms"], "import SafeDI\nimport Rooms\n\n" + app),
    ]


def shape_layers_building_both_of_the_next(layers):
    """Module `Library`: `Home`, a seam over `layers` layers of two types, each of which builds both types of the next layer,
    so the ways to the last layer double with each layer. Each type of the last layer holds the place, `any Glow` only if
    available, that only `App` fulfills. Module `App`: the root, which instantiates `Home`, and the only `Glow`."""
    both = lambda layer: [("@Instantiated", f"screen{layer}x{position}", f"Screen{layer}x{position}") for position in range(2)]
    library = "import SafeDI\n\npublic protocol Glow {}\n\n" + declaration("@Instantiable(generateDependencyTree: true)", "Home", both(0))
    for layer in range(layers):
        properties = both(layer + 1) if layer + 1 < layers else [("@Instantiated(onlyIfAvailable: true)", "glow", "(any Glow)?")]
        library += "".join(declaration("@Instantiable", f"Screen{layer}x{position}", properties) for position in range(2))
    app = declaration("@Instantiable(fulfillingAdditionalTypes: [(any Glow).self])", "LiveGlow", [], conformances="Instantiable, Glow")
    app += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "home", "Home")])
    return [("Library", [], library), ("App", ["Library"], "import SafeDI\nimport Library\n\n" + app)]


def shape_layers_beside_a_way_back(layers):
    """Module `Rooms`: `House`, a seam that opens a `Room`, whose `any Light` only `Shop`'s module fulfills. Module `Shops`:
    `Shop`, a seam that opens the `House` and fills that place with a `Lamp`, which opens a `Room` again through a
    `SendableInstantiator`, holds a place of its own that only `App` fulfills, and opens `layers` layers of two types. Each
    of them opens both types of the next layer, and the last both of the first again. No place lies beneath the layers."""
    sendable = "Instantiable, @unchecked Sendable"
    both = lambda layer: [("@Instantiated", f"screen{layer % layers}x{position}Builder", f"Instantiator<Screen{layer % layers}x{position}>") for position in range(2)]
    rooms = "import SafeDI\n\npublic protocol Light: Sendable {}\n\n"
    rooms += declaration("@Instantiable", "Room", [('@Instantiated(fulfilledByType: "Lamp")', "light", "LazilyInstantiated<any Light>")], conformances=sendable)
    rooms += declaration("@Instantiable(generateDependencyTree: true)", "House", [("@Instantiated", "roomBuilder", "Instantiator<Room>")], conformances=sendable)
    shops = "import SafeDI\nimport Rooms\n\npublic protocol Shading: Sendable {}\n\n"
    shops += declaration("@Instantiable", "Lamp", both(0) + [("@Instantiated", "roomBuilder", "SendableInstantiator<Room>"), ("@Instantiated", "shade", "any Shading")], conformances=f"{sendable}, Light")
    for layer in range(layers):
        shops += "".join(declaration("@Instantiable", f"Screen{layer}x{position}", both(layer + 1), conformances=sendable) for position in range(2))
    shops += declaration("@Instantiable(generateDependencyTree: true)", "Shop", [("@Instantiated", "houseBuilder", "Instantiator<House>")], conformances=sendable)
    app = declaration("@Instantiable(fulfillingAdditionalTypes: [(any Shading).self])", "Shade", [], conformances=f"{sendable}, Shading")
    app += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "shop", "Shop")], conformances=sendable)
    return [("Rooms", [], rooms), ("Shops", ["Rooms"], shops), ("App", ["Rooms", "Shops"], "import SafeDI\nimport Rooms\nimport Shops\n\n" + app)]


def shape_w(width):
    """One module: a root over two layers of `width` screens, each first-layer screen holding `Instantiator`s of three
    second-layer screens, from its own position on, and each second-layer screen one of the first-layer screen after
    its own position. The screens form one ring of cycles through `Instantiator`s, whose paths without a repeated
    screen grow by a factor per screen added while the generated code holds one function per screen."""
    source = "import SafeDI\n\n"
    for layer in range(2):
        for position in range(width):
            children = [f"1x{(position + offset) % width}" for offset in range(3)] if layer == 0 else [f"0x{(position + 1) % width}"]
            properties = [("@Instantiated", f"screen{child}Builder", f"Instantiator<Screen{child}>") for child in dict.fromkeys(children)]
            source += declaration("@Instantiable", f"Screen{layer}x{position}", properties)
    source += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "home", "Screen0x0")])
    return [("App", [], source)]


def shape_ordinary(screens, seed=7):
    """One ordinary module, with no seam, cycle or mock: `screens` screens in layers of four, each forwarding `id`,
    building its own view model, which builds its own repository, and opening two or three screens of the next layer,
    drawn from a fixed seed, through `Instantiator`s, so most screens are shared. Every third screen builds `avatar`, a
    constant with a child of its own, the one constant subtree several places build."""
    draw = random.Random(seed)
    source = "import SafeDI\n\n"
    for service in ("Network", "Database", "ImageCache"):
        source += declaration("@Instantiable", service, [])
    source += declaration("@Instantiable", "ImageLoader", [("@Received", "imageCache", "ImageCache")])
    source += declaration("@Instantiable", "Avatar", [("@Instantiated", "imageLoader", "ImageLoader")])
    layers = [list(range(first, min(first + 4, screens))) for first in range(0, screens, 4)]
    root = [("@Instantiated", "network", "Network"), ("@Instantiated", "database", "Database"), ("@Instantiated", "imageCache", "ImageCache")]
    source += declaration("@Instantiable(isRoot: true)", "Root", root + [builder(screen) for screen in layers[0]])
    for index, layer in enumerate(layers):
        for screen in layer:
            source += declaration("@Instantiable", f"Repository{screen}", [("@Received", "database", "Database"), ("@Received", "network", "Network")])
            source += declaration("@Instantiable", f"ViewModel{screen}", [("@Received", "id", "Int"), ("@Instantiated", "repository", f"Repository{screen}")])
            properties = [("@Forwarded", "id", "Int"), ("@Instantiated", "viewModel", f"ViewModel{screen}")]
            if screen % 3 == 0:
                properties.append(("@Instantiated", "avatar", "Avatar"))
            if index + 1 < len(layers):
                following = layers[index + 1]
                properties += [builder(child) for child in sorted(draw.sample(following, min(len(following), draw.choice((2, 3)))))]
            source += declaration("@Instantiable", f"Screen{screen}", properties)
    return [("App", [], source)]


def shape_app(features, leaves, reach, fan, values, root_values, seed=1):
    """One module shaped as an app is: a root holding `root_values` values and an `Instantiator` of feature 0 above a
    tree of `features` features, each opening its children, `fan` to a feature, through `Instantiator`s and holding
    `values` values of its own; and `leaves` leaf screens, each with a child of its own, every one opened by `reach`
    features drawn from a fixed seed, so a leaf is reached on as many paths."""
    draw = random.Random(seed)
    source = "import SafeDI\n\n" + declaration("@Instantiable", "V", [])
    source += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", f"rv{index}", "V") for index in range(root_values)] + [("@Instantiated", "f0", "Instantiator<F0>")])
    children = {feature: [] for feature in range(features)}
    for feature in range(1, features):
        children[(feature - 1) // fan].append(feature)
    opened = {feature: [] for feature in range(features)}
    for leaf in range(leaves):
        for feature in draw.sample(range(features), reach):
            opened[feature].append(leaf)
    for feature in range(features):
        properties = [("@Instantiated", f"v{feature}x{index}", "V") for index in range(values)]
        properties += [("@Instantiated", f"f{child}", f"Instantiator<F{child}>") for child in children[feature]]
        properties += [("@Instantiated", f"l{leaf}", f"Instantiator<L{leaf}>") for leaf in opened[feature]]
        source += declaration("@Instantiable", f"F{feature}", properties)
    for leaf in range(leaves):
        source += declaration("@Instantiable", f"L{leaf}", [("@Instantiated", "m", f"M{leaf}")])
        source += declaration("@Instantiable", f"M{leaf}", [])
    return [("App", [], source)]


def shape_roots_over_tree(roots, types=1000, fan=3):
    """One module with no mock, seam or cycle: `types` types in a tree of `fan` children each, every type instantiating
    its children by value, and `roots` roots, each instantiating the tree's first type, so every root builds all of
    it."""
    source = "import SafeDI\n\n"
    for node in range(types):
        children = [child for child in range(fan * node + 1, fan * node + fan + 1) if child < types]
        source += declaration("@Instantiable", f"Node{node}", [("@Instantiated", f"node{child}", f"Node{child}") for child in children])
    for root in range(roots):
        source += declaration("@Instantiable(isRoot: true)", f"Root{root}", [("@Instantiated", "node0", "Node0")])
    return [("App", [], source)]


def shape_ring(screens, mock=False):
    """One module: a root that instantiates `service` and holds an `Instantiator` of the first of `screens` screens on
    one cycle of `Instantiator`s. Each screen receives `service` and holds an `Instantiator` of the next screen, the
    last one's of the first. The root has a generated mock where `mock` is true, and is the module's root otherwise."""
    source = "import SafeDI\n\n" + declaration("@Instantiable", "Service", [])
    for screen in range(screens):
        source += declaration("@Instantiable", f"Screen{screen}", [("@Received", "service", "Service"), builder((screen + 1) % screens)])
    source += declaration("@Instantiable(generateMock: true)" if mock else "@Instantiable(isRoot: true)", "Root", [("@Instantiated", "service", "Service"), builder(0)])
    return [("App", [], source)]


def shape_ring_with_actors(screens):
    """One module: a root that holds an `Instantiator` of each of `screens` screens on one cycle. Each screen builds a cache,
    an `actor` that receives the `Instantiator` of the next screen, the last one's of the first, so the function that
    constructs each cache makes that builder itself."""
    source = "import SafeDI\n\n" + declaration("@Instantiable(isRoot: true)", "Root", [builder(screen) for screen in range(screens)])
    for screen in range(screens):
        _, label, type_ = builder((screen + 1) % screens)
        source += declaration("@Instantiable", f"Screen{screen}", [("@Instantiated", f"cache{screen}", f"Cache{screen}")])
        source += declaration("@Instantiable", f"Cache{screen}", [("@Received", label, type_)]).replace("final class", "actor")
    return [("App", [], source)]


def shape_nested_loops_with_actors(pages):
    """One module: a root that holds an `Instantiator` of the first of `pages` pages. Each page declares the `Instantiator`
    of its screen, which holds that `Instantiator` too and the next page's, and each page but the first builds a cache, an
    `actor` that receives the `Instantiator` of the screen before it. The function that constructs a cache makes that
    builder itself, so each page's functions are declared inside the function of the page before it."""
    def instantiator(name):
        return f"{name[0].lower()}{name[1:]}Builder", f"Instantiator<{name}>"
    source = "import SafeDI\n\n" + declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", *instantiator("Page0"))])
    for page in range(pages):
        cache = [("@Instantiated", f"cache{page}", f"Cache{page}")] if page else []
        source += declaration("@Instantiable", f"Page{page}", [("@Instantiated", *instantiator(f"Screen{page}"))] + cache)
        following = [("@Instantiated", *instantiator(f"Page{page + 1}"))] if page + 1 < pages else []
        source += declaration("@Instantiable", f"Screen{page}", following + [("@Received", *instantiator(f"Screen{page}"))])
        if page:
            source += declaration("@Instantiable", f"Cache{page}", [("@Received", *instantiator(f"Screen{page - 1}"))]).replace("final class", "actor")
    return [("App", [], source)]


def shape_self_holding(screens):
    """One module: a root that instantiates `service` and the first of `screens` screens. Screen i receives `service`,
    receives `tracker` only if available, which nothing instantiates, so the root keeps 2.4.3's path in 2.4.4, holds an
    `Instantiator` of its own type as `againBuilder`, and builds screen i + 1, by value where i + 1 is even
    and through an `Instantiator` where it is odd, so each screen re-enters itself under another property than the one
    it is built as."""
    def next_screen(screen):
        if screen % 2 == 0:
            return ("@Instantiated", f"screen{screen}", f"Screen{screen}")
        else:
            return builder(screen)
    source = "import SafeDI\n\n" + declaration("@Instantiable", "Service", []) + declaration("@Instantiable", "Tracker", [])
    for screen in range(screens):
        properties = [("@Received", "service", "Service"), ("@Received(onlyIfAvailable: true)", "tracker", "Tracker?"), ("@Instantiated", "againBuilder", f"Instantiator<Screen{screen}>")]
        if screen + 1 < screens:
            properties.append(next_screen(screen + 1))
        source += declaration("@Instantiable", f"Screen{screen}", properties)
    source += declaration("@Instantiable(isRoot: true)", "Root", [("@Instantiated", "service", "Service"), next_screen(0)])
    return [("App", [], source)]


def shape_ring_receiving_labels(screens, labels=400):
    """One module: a root that instantiates `labels` services and the first of `screens` screens on one cycle of
    `Instantiator`s. Screen i receives services 2i and 2i + 1, modulo `labels`, and holds an `Instantiator` of the next
    screen, so each screen's reads are looked up past every screen above it."""
    source = "import SafeDI\n\n"
    for service in range(labels):
        source += declaration("@Instantiable", f"Service{service}", [])
    for screen in range(screens):
        received = [("@Received", f"service{index % labels}", f"Service{index % labels}") for index in (2 * screen, 2 * screen + 1)]
        source += declaration("@Instantiable", f"Screen{screen}", received + [builder((screen + 1) % screens)])
    root = [("@Instantiated", f"service{service}", f"Service{service}") for service in range(labels)]
    source += declaration("@Instantiable(isRoot: true)", "Root", root + [builder(0)])
    return [("App", [], source)]


def shape_many_roots(roots, types):
    """One module with no seam or mock: `types` screens in a binary tree of `Instantiator`s, screen i opening screens
    2i + 1 and 2i + 2, each receiving `service`, and `roots` roots that each instantiate `service` and hold an
    `Instantiator` of screen 0, so each root's tree holds every screen."""
    source = "import SafeDI\n\n" + declaration("@Instantiable", "Service", [])
    for screen in range(types):
        children = [child for child in (2 * screen + 1, 2 * screen + 2) if child < types]
        source += declaration("@Instantiable", f"Screen{screen}", [("@Received", "service", "Service")] + [builder(child) for child in children])
    for root in range(roots):
        source += declaration("@Instantiable(isRoot: true)", f"Root{root}", [("@Instantiated", "service", "Service"), builder(0)])
    return [("App", [], source)]

def shape_feature_module_mocks(screens, layers=4, workers=5, dependencies=24, seed=5):
    """An app's feature module, shaped by the two reasons its mocks' shared functions are lost: module `Core`, three
    `Sendable` services and the value `User`, and module `Feature`, `workers` `Sendable` workers and `screens` screens
    with generated mocks in `layers` layers, each opening two or three screens of the next layer (drawn by `seed`)
    through an `Instantiator`. Each screen instantiates a view model, which receives `network` and `user` and
    instantiates a repository, which receives `database` and instantiates an image cache. The view model also receives
    the first half of `dependencies` services of `Core` and the repository the second half, which every mock's
    overrides then take: at 24, a mock's overrides are about as wide as an app's (some thirty fields).

    Every other screen's mock spells `mockAttributes: "@MainActor"`, so the module's mocks spell two sets of
    attributes and a function shared by mocks of both is written in every mock instead. Each view model also holds a
    `SendableInstantiator` of one of the workers, which every fifth view model shares: a shared function built in a
    `@Sendable` function of its own, which the mocks share no row of, so every mock that reaches one is built whole."""
    generator = random.Random(seed)
    core = "import SafeDI\n\npublic struct User: Sendable {}\n\n"
    for service in ("Network", "Database", "ImageCache") + tuple(f"Service{service}" for service in range(dependencies)):
        core += declaration("@Instantiable", service, [], conformances="Instantiable, Sendable")
    view_model_services = [("@Received", f"service{service}", f"Service{service}") for service in range(dependencies // 2)]
    repository_services = [("@Received", f"service{service}", f"Service{service}") for service in range(dependencies // 2, dependencies)]
    per_layer = max(1, screens // layers)
    layer_of = [min(screen // per_layer, layers - 1) for screen in range(screens)]
    source = "import Core\nimport SafeDI\n\n"
    for worker in range(workers):
        source += declaration("@Instantiable", f"Worker{worker}", [("@Received", "database", "Database")], conformances="Instantiable, Sendable")
    for screen in range(screens):
        next_layer_screens = [other for other in range(screens) if layer_of[other] == layer_of[screen] + 1]
        opened = sorted(generator.sample(next_layer_screens, min(len(next_layer_screens), generator.choice([2, 3])))) if next_layer_screens else []
        source += declaration("@Instantiable", f"ViewModel{screen}", [("@Received", "network", "Network"), ("@Received", "user", "User"), ("@Instantiated", "repository", f"Repository{screen}"),
                                                                      ("@Instantiated", "workerBuilder", f"SendableInstantiator<Worker{screen % workers}>")] + view_model_services)
        source += declaration("@Instantiable", f"Repository{screen}", [("@Received", "database", "Database"), ("@Instantiated", "imageCache", "ImageCache")] + repository_services)
        attribute = '@Instantiable(mockAttributes: "@MainActor", generateMock: true)' if screen % 2 == 0 else "@Instantiable(generateMock: true)"
        source += declaration(attribute, f"Screen{screen}", [("@Instantiated", "viewModel", f"ViewModel{screen}")] + [builder(child) for child in opened])
    return [("Core", [], core), ("Feature", ["Core"], source)]


SHAPES = {
    "E16-seam": lambda: shape_e(16, seam=True),
    "E24-seam": lambda: shape_e(24, seam=True),
    "E32-inline": lambda: shape_e(32, seam=False),
    "D20": lambda: shape_d(20),
    "E24-public-mock": lambda: shape_e(24, seam=True, variant="public-mock"),
    "E24-fill": lambda: shape_e(24, seam=True, variant="fill"),
    "E24-sendable-builder": lambda: shape_e(24, seam=True, variant="sendable-builder"),
    "E24-lazy": lambda: shape_e(24, seam=True, variant="lazy"),
    "I800-seam": lambda: shape_i(800),
    "H1200-seam": lambda: shape_h(1200),
    "SC400-seam-calls-with-fills": lambda: shape_seam_calls_with_fills(400),
    "M80x80-calling-mocks": lambda: shape_m(80, 80),
    "R10x10-referenced-modules": lambda: shape_r(10, 10, 20),
    "S12-mocks": lambda: shape_s(12, seed=5, mocks=True),
    "S16": lambda: shape_s(16, seed=1, mocks=False),
    "E32-inline-mocks": lambda: shape_e(32, seam=False, variant="mocks"),
    "C1500-mock-chain": lambda: shape_c(1500),
    "A300-app": lambda: shape_large_app(300, 3000),
    "CH1500-chain": lambda: shape_c(1500, mock=False),
    "RG600-ring": lambda: shape_ring(600),
    "SH100-self-holding": lambda: shape_self_holding(100),
    "ORD400-ordinary": lambda: shape_ordinary(400),
    "RT20-roots-over-tree": lambda: shape_roots_over_tree(20),
    "RT100-roots-over-tree": lambda: shape_roots_over_tree(100),
    "APP100x800x3": lambda: shape_app(features=100, leaves=800, reach=3, fan=3, values=3, root_values=60),
    "APP300x3000x3": lambda: shape_app(features=300, leaves=3000, reach=3, fan=2, values=3, root_values=60),
    "MR20x1000-many-roots": lambda: shape_many_roots(20, 1000),
}

# The shapes held to limits of their own, narrower than `--limit` and `--memory-limit`, by measure: "time" or "memory".
# An ordinary module and an app-shaped one are what most adopters generate, so a change that makes either slower or
# larger by more than noise fails.
SHAPE_LIMITS = {shape: {"time": 1.15, "memory": 1.15} for shape in ["ORD400-ordinary", "APP100x800x3", "APP300x3000x3"]}
# A module's memory must not grow with its roots: each root's work is released once its code is written.
SHAPE_LIMITS["MR20x1000-many-roots"] = {"memory": 1.15}

# The shapes run as SafeDI's Bazel rule runs `generate`, whose views refer to the modules they carry
# (`--module-info-views-refer-to-modules`) instead of copying their declarations.
REFERRING_SHAPES = frozenset(["R10x10-referenced-modules"])

# The shapes whose peak memory is held to `--large-memory-limit`.
LARGE_MEMORY_SHAPES = frozenset(["S12-mocks", "S16", "E32-inline-mocks", "C1500-mock-chain"])
# How many runs with one allocator arena those shapes take of each tool ("Peak memory" in the header says why).
LARGE_MEMORY_RUNS = 5
ONE_ARENA = {"MALLOC_ARENA_MAX": "1"}
# The shapes whose peak memory is judged only on the runs with one allocator arena, at `--memory-limit` or at the
# shape's own memory limit in `SHAPE_LIMITS` where it has one ("Peak memory" in the header says why). Every shape with
# a memory limit of its own is one: a limit of 1.15 cannot be held on the timed runs, where one binary compared with
# itself read 1.27 to 1.47 times its own peak on the ORD and APP shapes.
ONE_ARENA_ONLY_SHAPES = frozenset(["E24-public-mock", "ORD400-ordinary", "APP100x800x3", "APP300x3000x3", "MR20x1000-many-roots"])
# The shapes that take the runs with one allocator arena and are held on them to `--memory-limit`, or to a tighter
# limit above: every shape. One not named above is held to `--memory-limit` on its timed runs as well, since each
# figure shows a tool the other hides ("Peak memory" in the header).
ONE_ARENA_SHAPES = frozenset(SHAPES)

# The growth rows ("Growth" in the header): name -> (the shape at a number of layers, the smaller number of layers,
# the limits that differ from `--growth-limit`, by measure: "time", "memory", "size" or "code"). A row with limits of
# its own is a shape whose growth is known and not yet removed: each is what the shape measured, with room for noise,
# so that the row holds what has been gained until the change that removes the growth deletes the entry.
# A row generated as the SwiftPM plugin generates ("As the SwiftPM plugin generates" in the header) gives both numbers
# of layers in place of the smaller, and ends with the function that names the one module generated at a number.
#
# Measured on a four-core Linux machine with a release build of the tool, the smaller graph's figure first:
# P 0.376 s and 3.313 s (8.82), 50.7 MB and 213.5 MB (4.21), 341,899 and 3,966,895 bytes of `.safedi` (11.60);
# K 0.069 s and 0.290 s (4.18), 972,037 and 9,574,045 bytes of code (9.85);
# M 0.122 s and 0.388 s (3.17), 428,063 and 3,552,741 bytes of code (8.30); MH 0.304 s and 2.562 s (8.43), 47.5 MB and
# 170.1 MB (3.58), 267,591 and 3,068,049 bytes of `.safedi` (11.47), 751,871 and 6,212,036 bytes of code (8.26);
# B 0.086 s and 1.576 s (18.37), 34.5 MB and 92.6 MB (2.68); BM 0.079 s and 2.543 s
# (32.30), 33.7 MB and 179.7 MB (5.34), 108,891 and 28,647,642 bytes of code (263.09).
# The tool alone, on the smallest graph, peaks at about 33 MB. K (36.6 MB and 67.4 MB, 1.84) and W (52.4 MB and
# 94.9 MB, 1.74 to 1.82 in five runs) stay under the default limit without room to spare.
GROWTH_ROWS = {
    # Calls of other modules' public mocks beneath a public mock that builds itself again through a SendableInstantiator.
    "PSL-public-mock-calls-beneath-sendable-self-loop": (lambda calls: shape_public_mock_calls_beneath_sendable_self_loop(calls), (40, 80), {}),
    "P-seam-hole-at-every-screen": (lambda layers: shape_p(layers), 6, {"time": 13.0, "memory": 5.5, "size": 12.5}),
    # PD: P over a deeper library, each screen opening two of the next layer, so that 1,023 and 4,095 paths lead to the 60
    # and 72 places of the hole. A library's `.safedi` file publishes a place once for each path to it, so its bytes grow
    # 4.93 times where the code grows 1.29 times. The row holds that growth at what it measured, with room for noise, until
    # a place is published once per type, which removes it. Release builds, four-core Linux: 0.957 s and 3.448 s (3.60; 4.6
    # beside other work), 76.1 MB and 198.2 MB (2.61), 3,998,127,717 and 16,912,578,735 instructions (4.23). Where the
    # judge of the app's fills met a call's one fill once per place, with the keys of every place, it took 1.103 s and
    # 9.333 s (8.47) and 9.18 times the instructions, which P's six and eight layers don't show.
    "PD-seam-hole-at-every-screen-of-deep-library": (lambda layers: shape_p(layers, opened=2), (10, 12), {"time": 4.9, "memory": 2.9, "size": 5.0, "instructions": 4.4}),
    "L-label-declared-again": (lambda layers: shape_l(layers), 9, {}),
    "K-mock-at-every-screen": (lambda layers: shape_k(layers), 6, {"time": 6.5, "code": 10.5}),
    "M-public-mock-layers": (lambda layers: shape_public_mock_layers(layers, hole=False), 6, {"time": 5.0, "code": 9.0}),
    "MH-public-mock-hole-at-every-screen": (lambda layers: shape_public_mock_layers(layers, hole=True), 6, {"time": 12.5, "memory": 5.5, "size": 12.5, "code": 9.0}),
    # PP is generated as the SwiftPM plugin generates `App`, which then computes the plans of `Feature`'s 100 and 200 public
    # mocks, all over one chain of 60 types. Its limits are a doubling's, as CH's are: one more mock adds its call and its
    # own type. The chain is walked again for each mock only to find what `App` can't construct (`publicMockCalls`).
    "PP-plans-of-public-mocks-over-shared-chain": (lambda mocks: shape_public_mocks_over_shared_chain(mocks), (100, 200), {"time": 2.3, "memory": 2.3, "code": 2.3}, lambda mocks: "App"),
    # AP is SP's module as the SwiftPM plugin generates it, with a directory its configuration adds: what callers see of
    # each public mock is worked out beside what the module sees.
    "AP-public-mocks-beside-added-directory": (lambda mocks: shape_public_mocks_beside_added_directory(mocks), (100, 200), {"time": 2.4, "memory": 2.3, "code": 2.3}, lambda mocks: "App"),
    # SP, CP and LP hold what a module's public mocks with places cost together: one graph serves them all, a mock adds its
    # own calls and its own type, and what two mocks build alike is built once. SP 2.20 s and 4.65 s (2.11), 103 MB and
    # 166 MB (1.61), 477,730 and 947,932 bytes of `.safedi` (1.98), 7,902,658 and 15,725,358 bytes of code (1.99): each
    # mock writes the 60 types of the chain into its own `mock()`. In CP and LP a mock writes every type beneath it, so
    # code grows with the square of the mocks, and a `.safedi` file publishes a place once for each way to it, which adds
    # a power until a place is published once per type. CP 0.34 s and 1.44 s (4.24), 47 MB and 95 MB (2.02), 191,242 and
    # 1,869,682 bytes of `.safedi` (9.78), 607,457 and 2,303,982 bytes of code (3.79). LP 0.70 s and 4.83 s (6.90), 68 MB
    # and 288 MB (4.24), 699,787 and 7,367,821 bytes of `.safedi` (10.53), 1,353,745 and 5,236,595 bytes of code (3.87).
    # 2.4.6 grows 2.10, 5.08 and 6.20 times in time and takes 1.5 to 2.9 times as long at each size.
    "SP-public-mocks-with-places-over-shared-chain": (lambda mocks: shape_public_mocks_with_places(mocks, shared=60), (100, 200), {"time": 2.4, "memory": 2.3, "size": 2.3, "code": 2.3}),
    "CP-chain-of-public-mocks-with-places": (lambda mocks: shape_public_mocks_with_places(mocks), (25, 50), {"time": 5.5, "memory": 2.6, "size": 11.0, "code": 4.3}),
    "LP-loop-of-public-mocks-with-places": (lambda mocks: shape_public_mocks_with_places(mocks, closes=True), (25, 50), {"time": 8.5, "memory": 5.0, "size": 12.0, "code": 4.4}),
    # A public mock over a loop whose types declare and receive no label of one another. In RP the work grows with the calls of the
    # loop and with the places that each type's level holds: 0.12 s and 0.20 s (1.74), 0.313 and 0.955 billion instructions
    # (3.05), 67,304 and 134,480 bytes of code (2.00). A tool that follows every route through the loop to find which
    # receives the mock binds again grows 55 times in time and 18.7 times in memory. In DP every type opens every other, so
    # the calls grow with the square of the types: 0.160 and 0.390 billion instructions (2.44), 31,165 and 65,364 bytes of
    # code (2.10). `Documentation/Design/growth-debt.md` says what still grows with the routes.
    "DP-public-mock-over-dense-loop": (lambda members: shape_public_mock_over_loop(members), (4, 6), {"time": 2.7, "code": 2.3, "instructions": 2.6}),
    "RP-public-mock-over-ring": (lambda members: shape_public_mock_over_loop(members, links=2), (12, 24), {"time": 2.5, "code": 2.1, "instructions": 3.3}),
    # In RL a function takes the label at each list of types above that its body still meets, which grows with the square of
    # the ring: 0.07 s and 0.18 s (2.81), 0.438 and 1.642 billion instructions (3.75), 72,661 and 143,875 bytes of code
    # (1.98). A tool that tells the functions apart by every route above them takes 0.12 s and 33 s, 49 MB and 2.9 GB.
    "RL-public-mock-over-ring-that-hands-label-on": (lambda members: shape_public_mock_over_loop(members, links=2, hands_label_on=True), (12, 24), {"time": 3.5, "code": 2.1, "instructions": 4.1}),
    "Q-seam-own-module-paths": (lambda layers: shape_q(layers), 9, {}),
    # These two start at few layers because more take minutes today. Once a row's growth is removed, give it more
    # layers with its limits' removal: from two layers to four, work that grows with the graph doubles.
    "B-cycles-through-instantiators": (lambda layers: shape_b(layers, mocks=False), 3, {"time": 27.0, "memory": 3.6}),
    "W-ring-of-screens-that-open-each-other": (lambda width: shape_w(width), 10, {"time": 4.0}),
    # WL's graph is twice as large at the larger size, 100 and 200 screens: 0.64 s and 2.77 s (4.36), 65 MB and 130 MB
    # (1.98), 50,201 and 76,701 bytes of code (1.53). Its time grows with the depth of each look-up and with the key of
    # each subtree its validation remembers.
    "WL-ring-of-screens-receiving-labels": (lambda layers: shape_ring_receiving_labels(50 * layers), 2, {"time": 5.5, "memory": 2.4}),
    "BM-mocks-of-cycles-through-instantiators": (lambda layers: shape_b(layers, mocks=True), 2, {"time": 48.0, "memory": 6.5, "code": 275.0}),
    # Three and five modules, not four and six: at six this row alone takes 21 s and 1.2 GB on main today (30 times
    # four's time). 0.26 s and 3.17 s (12.4), 38 MB and 196 MB (5.1), 122,250 and 4,137,809 bytes of `.safedi` (33.8),
    # 282,609 and 4,967,332 bytes of code (17.6).
    "F9-public-mock-seam-chain": (lambda layers: shape_public_mock_seam_chain(layers), 3, {"time": 16.0, "memory": 6.0, "size": 36.0, "code": 19.0}),
    # LB, 8 and 10 libraries on a four-core Linux machine: 113,175 and 184,445 bytes of `.safedi` (1.63), 93,128 and
    # 138,781 bytes of code (1.49), 1.34 times the time and 1.01 times the peak memory; the 2.4.6 release 92,710 and
    # 149,371 bytes of `.safedi` (1.61). A tool that lists the way that leads once more round the loop before the
    # shortest one wrote 249,428 and 786,669 bytes (3.15).
    "LB-chain-of-libraries-filling-previous-screen": (lambda libraries: shape_library_chain_filling_previous_screen(libraries), 8, {}),
    # H 0.15 s and 2.1 s (13.7 and 14.5 in two runs), 35 MB and 74 MB (2.13), 25,811 and 1,406,899 bytes of `.safedi`
    # (54.5), 31,432 and 126,780 bytes of code (4.03). Starts at three layers: at six, Feature alone takes 9.8 s.
    "H-seam-holes-in-cycles": (lambda layers: shape_seam_holes_in_cycles(layers), 3, {"time": 22.0, "memory": 2.6, "size": 65.0, "code": 5.0}),
    # TA 0.150 s and 3.28 s (19.6 and 21.9 in two runs), 42 MB and 166 MB (3.93), 37,156 and 1,466,255 bytes of `.safedi`
    # (39.5), 79,777 and 5,541,268 bytes of code (69.5). The same graph with `Api` fulfilled in `Feature` and no seam stays
    # within the default limits (1.84 times the code from three members to five), so the growth is the seam's places:
    # where a builder call closes depends on the set of members above it.
    # The roadmap's row 4 (seams: one stored graph per seam, a passed-up place a reference) removes these limits.
    # Instructions: 27.25 times from four members to six where the wall time's limit is 27, and 28.18 with release
    # 2.4.5's tool, so the row has a limit of its own for them, the maintainer's, just above the release's.
    "TA-all-to-all-tangle": (lambda members: shape_all_to_all_tangle(members), 4, {"time": 27.0, "memory": 4.7, "size": 47.0, "code": 83.0, "instructions": 28.5}),
    # LS's screens are each built beneath every screen below them, so today's tree of its root grows with every path to
    # each screen (L8 took 15.0 s and 614 MB with 2.4.2); the root is laid out from one function per screen instead.
    "LS-layered-screens-opening-screen-above": (lambda layers: shape_screens_opening_screen_above(layers, width=4), 6, {}),
    # LST is LS's layers over a cycle whose member is declared twice, lazily and by value. SafeDI 2.4.6 built the root's
    # tree whole, with a place per path through the links up, and grew 7 times in time from four layers to six; each
    # screen's code is written once now.
    "LST-layered-screens-opening-screen-above-over-twin-cycle": (lambda layers: shape_screens_opening_screen_above_over_twin_cycle(layers), 4, {}),
    # LSH is LS inside a seam with a hole at every leaf. Its seam's own root still emits a function for each path
    # through the links up, so the code and the `.safedi` grow by a factor per layer. On a four-core Linux machine, one
    # run each, release builds, wall time, peak memory and `Feature`'s generated code at three, four, five and six
    # layers: the 2.4.3 release 0.14 s, 0.36 s, 2.8 s, 104 s; 41 MB, 58 MB, 181 MB, 1.07 GB; 103 KB, 801 KB, 7.8 MB,
    # 121 MB. A tool with each seam's places assembled from its facts 0.15 s, 0.49 s, 3.1 s, 18 s (130 s at seven);
    # 50 MB, 67 MB, 161 MB, 670 MB; 76 KB, 471 KB, 3.1 MB, 25 MB; `.safedi` 32,350 and 1,011,140 bytes at three and
    # five (31.3), all code 79,025 and 3,078,308 bytes (39.0). Each limit is that tool's with room; the change that lays
    # the seam's own root out from one function per screen deletes them and moves the row to more layers.
    "LSH-seam-layered-screens-opening-screen-above-hole-at-leaves": (lambda layers: shape_seam_screens_opening_screen_above(layers), 3, {"time": 26.0, "memory": 4.5, "size": 38.0, "code": 47.0}),
    "O-only-if-available-at-every-screen": (lambda layers: shape_census(layers, "only-if-available"), 6, {}),
    "R-received-instantiator-at-every-screen": (lambda layers: shape_census(layers, "received-instantiator"), 6, {}),
    "N-rename-at-every-screen": (lambda layers: shape_census(layers, "rename"), 8, {}),
    # V 1.32 and VO 1.18 times over two more layers, while a subtree's key holds only the entries of a rename's declaring
    # path its walk reads; 2.47 and 3.26 while it holds the whole path.
    "V-renames-in-alternate-layers": (lambda layers: shape_alternating_renames(layers, only_if_available=False), 10, {}),
    "VO-only-if-available-renames-in-alternate-layers": (lambda layers: shape_alternating_renames(layers, only_if_available=True), 10, {}),
    "PR-parents-router": (lambda layers: shape_parent_router(layers), 8, {}),
    "PRS-seam-parents-router": (lambda layers: shape_parent_router(layers, seam=True), 8, {}),
    # T's graph is three times as large at the larger size, a chain 100 and 300 screens long, and TS's and TC's twice,
    # so each limit is that multiple with room: T 0.78 s and 3.08 s (3.94), 108 MB and 189 MB (1.74), 321,956 and 997,756
    # bytes of `.safedi` (3.10), 419,959 and 1,288,909 bytes of code (3.07); TS 0.97 s and 2.02 s (2.08), 143 MB and
    # 248 MB (1.73), 510,636 and 1,035,436 bytes of `.safedi` (2.03), 565,355 and 1,150,955 bytes of code (2.04); TC
    # 1.06 s and 2.87 s (2.69), 104 MB and 175 MB (1.68), 317,424 and 653,424 bytes of `.safedi` (2.06), 455,533 and
    # 915,033 bytes of code (2.01). Only T's and TC's times are growth to remove, which the tool had before these rows:
    # they grow faster than the chain. TS's time grew faster than its screens' width, 2.40, until the type key's look-ups
    # read a body's positions by label rather than scanning its statements. What the rows hold: a walk remembered by
    # its whole context, with no key until its scope was reached again, took 146 MB and 662 MB on T (4.53) and 139 MB
    # and 337 MB on TC (2.42), and one whose context was computed again along its path where its scope was next reached
    # took 4.15 s and 15.91 s on TS (3.84).
    "T-leaves-reached-twice-at-depth": (lambda layers: shape_leaves_reached_twice(100 * layers), 1, {"time": 6.0, "memory": 3.8, "size": 3.5, "code": 3.5}),
    # DC's graph is twice as large at the larger size, a chain 4,000 and 8,000 screens long, so its limits are that
    # doubling's with room. Its every measure grows with the chain. A tool that asked each declaration for the facts
    # producers owe it by walking up its parents took 1.21 s and 3.16 s (2.61), its walks n² parents.
    # CH and RG: 1,000 features or screens against 2,000, so that a run takes long enough to measure. Five runs of
    # each with the 2.4.3 release on a four-core Linux machine: CH took 0.260 s and 0.481 s (1.85), 58.4 MB and
    # 78.6 MB (1.35), 107,663 and 219,478 bytes of `.safedi` and 207,492 and 423,492 bytes of code (2.04, as the
    # names grow by a digit); its limits are a doubling's, as DC's are.
    "CH-chain-of-instantiators": (lambda features: shape_c(features, mock=False), (1000, 2000), {"time": 2.3, "memory": 2.3, "size": 2.3, "code": 2.3}),
    # RG took 0.592 s and 1.973 s (3.33; at 400 and 800 screens 2.36), 63.3 MB and 87.5 MB (1.38), and 2.04 times the
    # `.safedi` and code, on the 2.4.3 release: the fold of what each node's subtree reads from above it
    # (`ReadsFromAbove`, which the node records' layout runs per world) took a pass over the whole ring per screen. Folded
    # from a worklist, a member again only when a member it builds gains a read, it took 0.535 s and 1.122 s (2.10)
    # against 0.744 s and 2.794 s (3.75) with main's tool in the same container, as CH grows; its limits are a
    # doubling's, as CH's are.
    "RG-ring-of-instantiators": (lambda screens: shape_ring(screens), (1000, 2000), {"time": 2.3, "memory": 2.3, "size": 2.3, "code": 2.3}),
    # RAC: RG's ring with an actor in each screen, whose function makes the builder of the next screen itself, 500 screens
    # against 1,000. On a four-core Linux machine, a release build: 0.283 s and 0.509 s (1.80), 58.0 MB and 75.4 MB (1.30),
    # 249,743 and 501,243 bytes of code (2.01), 1.20 G and 2.33 G instructions (1.93). Settling which loop's builder a
    # function makes by asking every caller again for each screen would show here. The root binds the loop, so no function
    # stands inside another; RNA has those.
    "RAC-ring-with-actors": (lambda screens: shape_ring_with_actors(screens), (500, 1000), {"time": 2.3, "memory": 2.3, "size": 2.3, "code": 2.3}),
    # RNA: a chain of loops, each with an actor that receives the builder of the loop before it, 160 pages against 320, so
    # that each page's functions stand inside the function of the page before it. On the same machine: 0.224 s and 0.361 s
    # (1.61), 50.9 MB and 64.4 MB (1.26), 901,820 and 3,343,100 bytes of code (3.71), 0.73 G and 1.46 G instructions
    # (2.01). The indentation of functions inside one another grows with the square of the depth, as in 2.4.6, which writes
    # 1,117,919 and 4,286,559 bytes (`generate_writesNoLongerText_whenLoopsInsideOneAnotherEachHoldAnActor` in
    # SafeDIToolTypeBodyWorkTests keeps the bytes at four depths); the work must not. Where each level indented the lines
    # inside it again, the instructions grew 3.84 times.
    "RNA-nested-loops-with-actors": (lambda pages: shape_nested_loops_with_actors(pages), (160, 320), {"time": 2.3, "memory": 2.3, "size": 2.3, "code": 3.9}),
    # SS: 20 seams against 40, each writing the whole tree of 200 types, under the default limits: the code doubles
    # (1.9995), and the fixed cost of the module's types leaves the time and instructions under it. Each seam's world
    # builds the facts, records and text of the same types again. On a four-core Linux machine, a release build of the
    # 2.4.8 line: 0.456 s and 0.785 s (1.72), 41.1 MB and 43.1 MB (1.05), 20,204 and 22,744 bytes of `.safedi` (1.13),
    # 433,607 and 866,987 bytes of code, 3.02 G and 5.66 G instructions (1.88). Facts and records shared per declaration
    # across the seams of a module would make the instructions grow slower than the code.
    "SS-seams-over-one-shared-tree": (lambda seams: shape_seams_over_shared_tree(seams), (20, 40), {}),
    # RA and RL: 400 roots or seams against 800, each with types of its own, so what a module holds and writes doubles. A
    # tool that read every type of the module again for each root, to learn whether one of them holds a plain builder,
    # executed 1.70 G and 4.50 G instructions for RA (2.65) and 2.60 G and 6.20 G for RL (2.38). Asked once per module it
    # takes 1.10 G and 2.11 G (1.92), and 2.01 G and 3.85 G (1.91); 2.4.6 took 1.32 G and 2.56 G, and 2.07 G and 3.98 G.
    "RA-app-roots-beside-each-other": (lambda roots: shape_app_roots(roots), (400, 800), {"time": 2.3, "memory": 2.3, "size": 2.3, "code": 2.3}),
    "RL-library-types-beside-each-other": (lambda seams: shape_i(seams), (400, 800), {"time": 2.3, "memory": 2.3, "size": 2.3, "code": 2.3}),
    "CHM-mocked-chain-of-instantiators": (lambda features: shape_c(features), (1000, 2000), {"time": 2.3, "memory": 2.3, "size": 2.3}),
    "RGM-mocked-ring-of-instantiators": (lambda screens: shape_ring(screens, mock=True), (1000, 2000), {"time": 2.3, "memory": 2.3, "size": 2.3}),
    "DC-chain-of-declarations-at-depth": (lambda layers: shape_chain_of_declarations(2000 * layers), 2, {"time": 2.3, "memory": 2.3, "size": 2.3, "code": 2.3}),
    # LC's graph is twice as large at the larger size, a chain 6,400 and 12,800 features long inside a lazy cycle's
    # function, so its limits are that doubling's with room. A tool that rebuilt a map of every label in the module to
    # order each cycle function's parameters took 8.3 s and 31.6 s (3.81), where 2.4.2's took 1.93 s and 5.77 s (2.99)
    # and 2.4.3's 2.21 s and 7.19 s (3.25). Listed debt, "generate on a chain inside a lazy cycle's function, 2.5 to 3x
    # per doubling, also in 2.4.2": the time limit is 3.2 until the growth every release has here is found and removed,
    # after 2.4.4, by the change that deletes this time limit.
    "LC-chain-inside-lazy-cycle-function": (lambda layers: shape_chain_inside_lazy_cycle(3200 * layers), 2, {"time": 3.2, "memory": 2.3, "size": 2.3, "code": 2.3}),
    # DL: a lazy cycle through a chain of 300 features against 600. Each place at depth d of the chain asks what a cycle
    # closes on once for each read its construction memo logged, and a tool that walked the stack for each answer took
    # 0.32 s and 1.26 s (3.94) in a four-core container, where one that looks the answer up took 0.16 s and 0.32 s (2.02),
    # 49.6 MB and 57.4 MB, and 2.00 times the `.safedi` and code; its limits are a doubling's, as CH's are. The same
    # chain with the root's mock writes 3.40 times the code at twice the features, since each feature's builder function
    # is nested in the one before it: the mock root's tree, listed debt.
    "DL-deep-lazy-cycle": (lambda features: shape_deep_lazy_cycle(features), (300, 600), {"time": 2.3, "memory": 2.3, "size": 2.3, "code": 2.3}),
    # PMH: one public mock, F in Feat, with 80 and 160 hole types, that one mock in App calls. F's own code grows with the
    # square of its holes, since each hole's builder lists the others (listed debt, a public mock's holes, 2.4.8). A tool
    # that searched a declaration's edges for each listed declaration of each of the seam's levels
    # (`SeamPlacesDrafts.assembledPlaces`) grew with their cube: on the 2.4.7 line dfb01c98c, 1,733 M and 5,361 M instructions (3.09) where the code grows
    # 3.17 and the `.safedi` 2.09; indexing each declaration's edges once, 1,629 M and 4,536 M (2.79). Its time is held to
    # 3.0, which the cube fails, its code to 3.3 and its `.safedi` to 2.3.
    "PMH-public-mock-holes": (lambda holes: shape_m(holes, 1), (80, 160), {"time": 3.0, "code": 3.3, "size": 2.3}),
    # PMV: a public mock with as many `SendableLazilyInstantiated` places as values it takes from its caller, so both double. Each
    # place lists the values it can read, so the `.safedi` file grows 3.15 times and the instructions 2.98 (release 2.4.6: the
    # file 3.76). Asking for each value of a place whether a field binds it took 37% longer than 2.4.6 at 320.
    "PMV-public-mock-places-and-received-values": (lambda count: shape_public_mock_places_and_received_values(count), (160, 320), {"time": 3.3, "instructions": 3.3, "memory": 2.9, "size": 3.4, "code": 2.3}),
    # PMC: a public mock over a chain of types that each make a value and hold a place. A place lists what the types above it make,
    # so what is stored is the square of the chain: the file grows 3.72 times and the code 3.62, the time 2.01 (release 2.4.6: the
    # file 5.66, the time 3.24).
    "PMC-public-mock-chain-of-places": (lambda count: shape_public_mock_chain_of_places(count), (40, 80), {"time": 2.6, "instructions": 3.1, "memory": 2.3, "size": 3.9, "code": 3.8}),
    # PML: a public mock whose types each make a value of one label above one shared place, so the place has as many ways, each with
    # another value. The time grows 2.22 times and the code 2.84 (release 2.4.6: the file 3.64 times, here 2.02).
    "PML-public-mock-place-beneath-one-label": (lambda count: shape_public_mock_place_beneath_one_label(count), (160, 320), {"time": 2.6, "instructions": 2.9, "memory": 2.3, "size": 2.3, "code": 3.1}),
    "TS-leaves-reached-from-two-screens": (lambda layers: shape_leaves_reached_from_two_screens(800 * layers), 2, {"time": 2.3, "memory": 2.8, "size": 2.3, "code": 2.3}),
    "TC-leaves-reached-three-times-down-chain": (lambda layers: shape_leaves_reached_three_times_down_chain(250 * layers), 2, {"time": 3.6, "memory": 2.1, "size": 2.3, "code": 2.3}),
    # TW's graph is twice as large at the larger size, 50 and 100 components to a screen, and nothing in it is more than
    # three scopes from the root: 1.58 s and 3.09 s (1.96), 167 MB and 243 MB to 292 MB (1.46 to 1.73 in two
    # runs), 687,827 and 1,366,396 bytes of `.safedi` (1.99), 790,823 and 1,558,723 bytes of code (1.97). Its memory is
    # held to 2.3: with one allocator arena, which the growth rows read peak memory with, the larger graph needs 1.62
    # times the smaller one's peak; with the default arenas, which they once read it with, a run on CI read up to 2.01. A walk remembered by its whole
    # context only near the root, which T and TC pass, took 209 MB and 537 MB here (2.57), since what a walk hands a
    # scope grows with the labels above it and with its parent's width, not with its depth.
    "TW-components-on-two-wide-screens": (lambda layers: shape_components_on_two_wide_screens(25 * layers), 2, {"time": 2.5, "memory": 2.3, "size": 2.3, "code": 2.3}),
    # BL, BL4 and BLO are one shape, six features that open one another. BL, at one and three links back to a feature's
    # entry: 0.077 s and 0.127 s (1.65), where a tool that walked a screen beneath each set of features above it, and its
    # tree again at each link, took 0.106 s and 0.586 s (5.54). BL4, at four and six: 0.187 s and 0.833 s (4.46), 47.4 MB
    # and 83.5 MB (1.76), where that tool took 1.463 s and 14.544 s (9.94). Validation walks the same scopes whatever the
    # links (105 to 109 from two links to six), so BL4's limits are tree building's, which still builds a first-pass
    # tree with a node for each path through the links. BLO, with the state received only if available: 0.101 s and
    # 0.329 s (3.25). Validation still walks it once for each path: such a receive makes the optional form receivable
    # beneath it, so a screen built again beneath its own feature's last screen has another key than its first build.
    "BL-back-links-to-feature-entries": (lambda layers: shape_back_links(layers, features=6, layers=3, width=3), 1, {}),
    "BL4-back-links-to-most-feature-entries": (lambda layers: shape_back_links(layers, features=6, layers=3, width=3), 4, {"time": 6.0, "memory": 2.4}),
    "BLO-back-links-with-state-only-if-available": (lambda layers: shape_back_links(layers, features=6, layers=3, width=3, state_only_if_available=True), 1, {"time": 8.0}),
    # BLS: sixty features with a link back each, over a shared tree of 1,000 types, at 5 and 25 labels that every
    # feature declares with types of its own. Whether a declaration of such a label can hide a read is asked of each
    # scope once, for every label together: 1.45 s and 2.11 s (1.46), each within a hundredth of a tool that never asks.
    # Asked once for each label and each scope that declares it, over every scope beneath that scope, the shared tree
    # included, it took 2.26 s and 5.94 s (2.63). Its memory is held to 2.3: with the default arenas, which the growth
    # rows once read peak memory with, a run on CI read 110.9 MB and 222.9 MB (2.01, run 45938379663).
    "BLS-back-links-with-feature-labels-over-shared-tree": (lambda layers: shape_feature_labels_over_shared_tree(10 * layers - 5), 1, {"memory": 2.3}),
    # `F4` of five features and `F9` of ten: twice the features beneath the module on top. Four runs of the row with
    # each of three tools that build the features beneath inline (the 2.4.0 release among them) measured 0.63 to
    # 0.68 s and 1.22 to 1.41 s, 1.79 to 2.17 times, and 3,540,750 and 6,776,238 bytes of code (1.91, and 1.97 with
    # another of the three); peak memory 64 to 69 MB and 89 to 103 MB (1.33 to 1.60). A tool whose mock of each
    # feature's seam instead calls the public mock of the feature before it measured 0.67 to 0.68 s and 1.67 to
    # 1.95 s, 2.47 to 2.92 times, in four runs: the features beneath then cost the module on top more each than they
    # cost built inline. In CI's container a tool that builds them inline measured 0.497 s and 1.013 s (2.04 times),
    # 66.1 MB and 101.1 MB, and 3,542,265 and 6,777,708 bytes of code (1.91), in three runs (run 45938379663). The
    # time limit is that reading plus 15% for noise: this row is the acceptance test of a mock that calls the public
    # mock of the feature beneath, since no feature's plan may be worked out again in the module above it.
    # MB's mocks each call one public mock that takes a builder for each of its hole types, 40 and 80 of them: the
    # dispatchers of such a call asked, for each enum and place case, for its family's root enum by scanning every builder.
    "MB-calling-mocks-of-many-hole-types": (lambda builders: shape_m(builders, 80), (40, 80), {"time": 2.2, "code": 2.2}),
    "LP-lifelike-chain-under-the-plugin": (lambda features: shape_lifelike_chain(features), (5, 10), {"time": 2.35, "code": 2.2}, lambda features: f"F{features - 1}"),
    # LPB: LP's chain whose screens also open screens above them, as an app's navigation does, so most mock roots
    # enter a cycle. `F4` of five features and `F9` of ten, in a four-core container, three runs: the 2.4.4 release
    # built from source measured 1.82 s and 3.45 s (1.90 times), 131 MB and 216 MB (1.65), and 15.7 MB and 26.4 MB of
    # code (1.68); a tool that lays mocks out from per-type facts 2.14 s and 4.11 s (1.92), 147 MB and 249 MB (1.70),
    # and 15.4 MB and 26.0 MB (1.68). LP's `F4` writes 3.4 MB: a tenth of the screens opening a screen above makes the
    # same module write nearly five times the code, the tree a mock root writes for each path into a cycle, listed
    # debt. Its time grows slightly faster than linear, about 2.1 times at the doubling in CI's container, as it has
    # since the 2.4.5 release: listed debt, so its limits are CH's, a doubling's with room.
    # SL: S12-mocks' kind of graph, screens holding builders of three others at random, some declaring and some
    # receiving `Context`, as one layer of eight screens and as two layers linked twin to twin (11 and 19 types). The
    # paths through its cycles multiply with the layers, so a mock written once for each path grows by a factor per
    # layer: the 2.4.5 release wrote 2.96 MB and 561 MB of code. Laid out from node records on the 2.4.7 line,
    # 133,543 and 361,217 bytes (2.70; the mocks' names and configurations grow with the screens above each), 1,806
    # and 3,500 bytes of `.safedi` (1.94), on a four-core Linux machine. Its code is held to 3.0 and its `.safedi`
    # to 2.3, so a change that lays these roots out by writing a copy for each path fails here. Its time is held to
    # 3.0, as its code is (the maintainer's yes, 2026-12-05): generate's instructions follow the code it writes, 2.68 to
    # 2.76 times from one layer to two on the 2.4.7 line. The aim is to bring both back toward 2.0 once a mock's names
    # and configuration stop growing with the screens above it.
    "SL-linked-layers-of-random-screens": (lambda layers: shape_s_layers(layers), (1, 2), {"time": 3.0, "code": 3.0, "size": 2.3}),
    # BK: the graph fuzzer's back-cycle draw 247 as a row, 4 and 8 layers of two types, each building the next layer and
    # holding a builder of the first type of the layer above, over a small graph of builders and receives (19 and 27
    # types). The 2.4.5 release took 0.051 s and 0.056 s (1.10), and its counted work is flat in the layers. A build of
    # the 2.4.8 line whose check of each cycle compared properties along the path to it took 0.067 s and 1.213 s (18.2),
    # 4.9 to 5.6 times the work per layer: work that grows with the paths back up, which no limit here admits.
    "BK-back-links-up-layers": (lambda layers: shape_back_layers(layers), (4, 8), {}),
    # PF: seams of one package that each fill sixteen places of the seam beneath a fill of the call above, the fills
    # reading the seam's `package` field (`shape_package_seam_fill_chain`), 20 and 40 seams, the App module that grew
    # six times slower on the 2.4.7 cuts. Three runs each, release builds, four-core Linux: the 2.4.6 release 0.62 s and
    # 1.55 s (2.51; 2.58 in one run) and line 7593caead 1.32 s and 5.05 s (3.82), where each seam root's world answered
    # the fill findings of the whole chain beneath it again; peak memory 1.31 and 1.28; 311,261 and 625,841 bytes of
    # `.safedi` (2.01); 736,030 and 1,478,990 bytes of code (2.01). Its time is 2.4.6's growth, which grows with each
    # seam's chain beneath it, with room for noise: listed debt of the release, and no more.
    "PF-package-seam-fill-chain": (lambda seams: shape_package_seam_fill_chain(seams), (20, 40), {"time": 2.9, "size": 2.3, "code": 2.3}),
    # NC: nested cycles 5 and 10 levels deep, each level's cycle entered at two types from the level above. Every walk
    # that folds a path's state through the cycles keeps only what a later call can still close on, so the work grows
    # with the levels; one that kept every member it passed grew by a factor at each level (25.8 s at 10 levels against
    # 0.03 s without that walk), so its limits are a doubling's, as CH's are.
    "NC-nested-cycles-entered-twice": (lambda levels: shape_nested_cycles(levels), (5, 10), {"time": 2.3, "memory": 2.3, "size": 2.3, "code": 2.3}),
    # NCR: NC with a mock of its root alone, one mock world over every level, so every measure is a doubling's, as NC's.
    "NCR-nested-cycles-entered-twice-with-a-mocked-root": (lambda levels: shape_nested_cycles(levels, mocks="root"), (5, 10), {"time": 2.3, "memory": 2.3, "size": 2.3, "code": 2.3}),
    # NCM: NC with a mock of every type. Every release so far grew by a factor per level here: 2.4.5 took 2.19 s and
    # 103 MB at 8 levels and 11.4 s and 484 MB at 10, 2.4.6 2.08 s and 9.80 s, and the 2.4.7 line before its walk of the
    # mock configurations entered each place once per state 0.50 s at 8, 1.28 s at 10, 5.40 s at 12 and 38.3 s and
    # 2.96 GB at 14. Each of the 2L + 2 mocks writes the configurations of every level of cycles beneath it, so the code
    # grows with the square of the levels: listed debt, "mock roots times types", which a mock configuration shared by
    # the module removes. So time, peak memory and instructions are judged per byte of the code written, at a doubling's
    # limit, which a walk that grows by a factor per level again is far over; the code and `.safedi` bytes are printed,
    # not judged. NC's refused form, where the deepest type receives what a `@Sendable` function above it cannot
    # capture, grew the same way in the refusal's search for its chain (29 to 30 s at 10 levels on 2.4.5, 2.4.6 and the
    # line); a refused `generate` fails a row here, so a counted test holds that form instead
    # (`run_findsCapturesInLinearWork_whenNestedLoopsBeneathTheWrapperDouble` in `SafeDIToolTypeBodyWorkTests`).
    "NCM-nested-cycles-entered-twice-with-mocks": (lambda levels: shape_nested_cycles(levels, mocks="every"), (5, 10), {"time": 2.3, "memory": 2.3, "instructions": 2.3, "per code": ("time", "memory", "instructions"), "listed": {"size": "listed debt: mock roots times types", "code": "listed debt: mock roots times types"}}),
    # MT: mt200f16's app (`shape_stacked_features`) at 100 screens in 8 features and 200 in 16, its `App` module
    # generated as the SwiftPM plugin generates it, three runs each, release builds, four-core Linux. The 2.4.6
    # release took 2.007 s and 7.746 s (3.86), 106.1 MB and 266.8 MB (2.51), 129,013 and 259,615 bytes of code (2.01);
    # line 7593caead 3.169 s and 14.405 s (4.55), where each seam world's fill findings rehashed every enclosing fill
    # key set (`fillReentryHidings`). Feature k's seam calls those of features k - 1 and k - 3, so what a module reads
    # beneath it grows faster than the features: listed debt of the release, so the limits are 2.4.6's growth with
    # room for noise, and no more.
    "MT-stacked-feature-seams": (lambda features: shape_stacked_features(25 * features // 2, features), (8, 16), {"time": 4.2, "memory": 2.8, "code": 2.3}, lambda features: "App"),
    # LSB: a loop of library types behind `Sendable` builders, and a fill that builds the first of them again. A level that
    # held itself once more in each round never let `Theaters` end; a run that does not end fails the row at the time limit.
    "LSB-loop-of-sendable-library-builders": (lambda types: shape_loop_of_sendable_library_builders(types), (8, 16), {}),
    # LFF: a chain of libraries, each filling the place of the one before it, whose last place only the app's module fills.
    # `Shell`, the caller that makes every fill, has a level for each: one member, whose type names the next level's.
    "LFF-library-fills-filled-themselves": (lambda fills: shape_library_fills_filled_themselves(fills), (8, 16), {}, lambda fills: "Shell"),
    # LBB: a library whose layers each build both types of the next, at 8 and 16 and at 12 and 20 layers. The walks that
    # shape the library's builders followed every way to a type, so their time doubled with each layer.
    "LBB-library-layers-building-both-of-the-next": (lambda layers: shape_layers_building_both_of_the_next(layers), (8, 16), {}),
    "LBD-library-layers-building-both-of-the-next-deeper": (lambda layers: shape_layers_building_both_of_the_next(layers), (12, 20), {}),
    # LWB: what fills a library's place opens that library's type again from a `@Sendable` function, beside 8 and 16 layers
    # that lead to no place. The search for the loops closed beneath the fill went through them once for each set of their
    # types above, 2.3 times as long with each layer; 17 layers took 84 s with a debug tool, and 0.3 s without that.
    "LWB-layers-beside-a-way-back-into-a-library": (lambda layers: shape_layers_beside_a_way_back(layers), (8, 16), {}),
    # LPN and LPO: one library type with 16, 32 and 64 places that a library type of the app leaves `nil`, each with a
    # comment that says why. A comment that named every place left `nil` made the code 168,482, 455,970 and 1,408,802 bytes
    # (2.71 and 3.09); naming its own place alone, it is 116,218, 225,050 and 442,714 (1.94 and 1.97). The size isn't judged:
    # each place a library passes up is stored with the values bound beside it, so `Streets`' file grows faster than
    # the places, as release 2.4.6's does where the library calls `Room` itself (755,769 bytes there and 751,146 here at 256
    # places).
    "LPN-library-places-left-nil": (lambda places: shape_library_places_left_nil(places), (16, 32), {"listed": {"size": "listed debt, the holes a seam passes up"}}),
    "LPO-library-places-left-nil-more": (lambda places: shape_library_places_left_nil(places), (32, 64), {"listed": {"size": "listed debt, the holes a seam passes up"}}),
    # LPT: a library type each of whose places is filled by a pane that builds it again, so each fill is an error only while the
    # one before it is made. Before `FillsRefusedInTurn` it was settled twice for every two of them: 1.8 and 6.8 s on a debug
    # build at 16 and 32 places, 0.7 and 1.5 s since.
    "LPT-library-places-refused-in-turn": (lambda places: shape_library_places_refused_in_turn(places), (16, 32), {}),
    # LPR: the same places, each in a library type of its own, and the pane that fills it builds the next of these types. Each
    # hands on what every other one asks for, so the code holds types times lamps. Finding the
    # receivers of one lamp read those of all lamps, the cube: 14.3 s of processor time at 256 places on Linux, 9.0 s since.
    "LPR-library-places-refused-in-turn-in-a-ring": (lambda places: shape_library_places_refused_in_turn(places, in_ring=True), (32, 64), {"time": 4.2, "instructions": 4.2, "listed": {"size": "listed debt, the holes a seam passes up", "code": "listed debt, a loop's values at each of its types"}}),
    # LRV: a library type that hands 16 places 512 and 1,024 values, and a type for each place that receives them all. A place's
    # values were looked through again for each value its fill reads, so that work grew with the square of the values:
    # release 2.4.6 takes 1.0 and 3.05 s there.
    "LRV-library-fills-reading-every-value": (lambda values: shape_library_fills_reading_every_value(values), (512, 1024), {}),
    # LRP: the same library type and app at 32 places with 256 values and at 64 with 512, so that both double. Each place's type
    # receives every value, so the app's own text grows four times as long, and the work may grow as much: 3.9 times the processor time. Release
    # 2.4.6 takes 5.3 times as long (0.73 and 3.89 s), the values read times the values handed.
    "LRP-library-fills-reading-every-value-and-more-places": (lambda values: shape_library_fills_reading_every_value(values, places=values // 8), (256, 512), {"time": 4.2, "instructions": 4.2, "memory": 3.2, "size": 4.0, "code": 4.0}),
    # LTG and LTP: a loop that leads through several library types of another module, whose seams can stand around each other in
    # any order. While each order was a parameter of the loop's functions, `Houses`' code was 226 KB, 1.79 MB and 15.7 MB at 4, 6
    # and 8 of them, and with two places in each of four, one as `Sendable`, `generate` didn't end. Each function is handed the
    # seam of its own library alone since: 28, 38 and 47 KB in all modules. Release build, four-core Linux: LTP 52, 71 and 90 KB
    # at 2, 3 and 4 places.
    "LTG-loop-through-libraries-held-in-every-way": (lambda libraries: shape_loop_through_libraries(libraries), (4, 8), {}),
    "LTP-loop-through-libraries-with-several-places": (lambda places: shape_loop_through_libraries(4, places=places), (2, 3), {}),
    # LRR: library screens that each open every screen again, at 20 and 25 screens: each way to a place leads through many
    # levels, and reading all of them for each way grew past the cube. Judged by instructions alone, which two runs agree
    # on: a quarter more screens may not double them, and did (2.10 times, 1.93 since each way's shared levels are read once).
    "LRR-rooms-leading-back-to-one-another": (lambda rooms: shape_rooms_leading_back_to_one_another(rooms), (20, 25), {"listed": {measure: "judged by instructions alone" for measure in ("time", "memory", "size", "code")}}),
    # LOE: a library type that builds each type of a loop itself, at 32 and 64 types: each is met from every other one, so twice as
    # many types make four times as many ways, and each way brings a form of every label above it. The published 2.4.6, which
    # read the whole route again for each way, took 0.27 and 1.24 s of processor time for `Home` (4.6 times); 0.10 and 0.33 s
    # since. A place is stored with the values bound on each way to it: 2.4.6's file is 35,944 and 134,101 bytes, this one's
    # 13,763 and 39,438.
    "LOE-loop-opened-at-every-type": (lambda types: shape_loop_opened_at_every_type(types), (32, 64), {"time": 4.2, "instructions": 4.2, "listed": {"size": "listed debt, the holes a seam passes up"}}, lambda types: "Home"),
    "LPB-lifelike-chain-with-back-edges": (lambda features: shape_lifelike_chain(features, back_edges=True), (5, 10), {"time": 2.3, "memory": 2.3, "size": 2.3, "code": 2.3}, lambda features: f"F{features - 1}"),
    "AF-feature-module-mocks": (lambda screens: shape_feature_module_mocks(screens), (60, 120), {"time": 2.3, "memory": 2.3, "size": 2.3, "code": 2.3}),
    # OIA: a seam holding many cycles whose members see a label only if available in two forms, in other orders. The
    # walk that answers reads only if available never ended here before its merge of a member's call contexts only grew;
    # a run that does not end fails the row at the time limit.
    "OIA-only-if-available-cycles-in-seam": (lambda cycles: shape_only_if_available_cycles_in_seam(cycles), (20, 40), {"time": 2.3, "memory": 2.3, "size": 2.3, "code": 2.3}),
    # FL: layers of seam fills, each holding two calls of the next seam, beneath a fill made `@Sendable` by reference
    # (`shape_fill_layers_holding_two_seam_calls`). A decision that kept a seam call's fills where the call is spelled
    # whenever a fill's own `@Sendable` function lay above it declared each fill once per spelling, so the code doubled
    # with each layer: App's 110, 190, 350, 670, 1,310 and 2,590 lines at three to eight layers, and at six and eight
    # 87,509 and 387,315 bytes of code (4.43). Declaring each fill once, it is 90 lines at three layers and 20 more
    # with each one, 19,445 and 25,635 bytes (1.32), so the default limit holds it to code that grows with the layers.
    "FL-fill-layers-holding-two-seam-calls": (lambda layers: shape_fill_layers_holding_two_seam_calls(layers), 6, {}),
}
GROWTH_STEP = 2
GROWTH_RUNS = 3
# The last arguments of the SwiftPM plugin's `generate` command (`buildSettingCompilationConditionArguments` in the
# plugin): references to build settings, which, as the comment there says, SwiftPM's own build system passes as they
# are written here, and the tool then uses the conditions the plugin reported.
UNEXPANDED_BUILD_SETTINGS = ["--build-setting-active-compilation-conditions=[${SWIFT_ACTIVE_COMPILATION_CONDITIONS}]", "--build-setting-other-swift-flags=[${OTHER_SWIFT_FLAGS}]"]
# A run of a row that is still going after this long is stopped and fails the row: growth by a factor per layer makes
# two layers more take many times as long, and the check must end.
GROWTH_TIME_LIMIT_SECONDS = 300


# MARK: Running a tool


class Failure(Exception):
    pass


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as handle:
        handle.write(text)


# What the name of a directory's module has after the name of the module whose configuration adds the directory.
ADDED_DIRECTORY = "+Added"


def plugin_command(tool, name, direct, beneath, sources, output, environment):
    """The `generate` command the SwiftPM plugin runs for module `name` ("As the SwiftPM plugin generates" in the
    header), after writing what the plugin writes and running its `scan`, which is not timed."""
    file = lambda module: f"{module}/Types.swift"
    target = lambda module: {"moduleName": module, "packageID": "generatetimecheck", "sourceFilePaths": [file(module)], "dependencyModuleNames": sorted(direct[module])}
    added = [module for module in direct if module == name + ADDED_DIRECTORY]
    inputs = f"{output}/{name}/InputSwiftFiles.csv"
    manifest = f"{output}/{name}/SafeDIManifest.json"
    write(inputs, ",".join(file(module) for module in [name] + added + beneath[name]))
    write(inputs + ".targets.json", json.dumps({"target": target(name), "dependencyTargets": [target(module) for module in beneath[name]]}))
    # The build system makes the directory of the outputs a command declares.
    os.makedirs(f"{output}/{name}/SafeDIOutput", exist_ok=True)
    with open(f"{output}/{name}.scan.log", "wb") as log:
        scan = subprocess.run([tool, "scan", "--input-sources-file", inputs, "--project-root", sources, "--output-directory", f"{output}/{name}/SafeDIOutput",
                               "--manifest-file", manifest, "--mock-scoped-files", f"{sources}/{file(name)}", "--active-compilation-conditions", "DEBUG"],
                              stdout=log, stderr=subprocess.STDOUT, env=environment, cwd=sources)
    if scan.returncode != 0:
        with open(f"{output}/{name}.scan.log", errors="replace") as log:
            raise Failure(f"`scan` of module {name} exited {scan.returncode}: {log.read().strip()[-1500:]}")
    return [tool, inputs, "--swift-manifest", manifest, "--active-compilation-conditions", "DEBUG"] + UNEXPANDED_BUILD_SETTINGS


def generate(tool, modules, sources, output, variables={}, time_limit=None, under_plugin=None, views_refer_to_modules=False, packages={}):
    """Runs `generate` for each module into `output`, with `variables` added to its environment; returns (wall
    seconds, CPU seconds, peak bytes): the times summed over the modules, the peak the largest of the modules'
    processes' maximum resident set sizes. A module's process still running after `time_limit` seconds is killed,
    which fails the run. With `under_plugin`, a module's name, runs `generate` for that module alone, as the SwiftPM
    plugin runs it. `packages` names the package of a module that is not in the one package the others share."""
    os.makedirs(output, exist_ok=True)
    environment = dict(os.environ, TMPDIR=output, **variables)
    direct = {name: dependencies for name, dependencies, _ in modules}
    beneath = {}
    wall = 0.0
    cpu = 0.0
    peak = 0
    for name, dependencies, _ in modules:
        beneath[name] = sorted(set(dependencies).union(*(beneath[dependency] for dependency in dependencies)))
        if under_plugin is None:
            write(f"{output}/{name}.csv", f"{sources}/{name}/Types.swift\n")
            command = [tool, "generate", f"{output}/{name}.csv", "--combined-output", f"{output}/{name}.generated.swift",
                       "--module-info-output", f"{output}/{name}.safedi", "--active-compilation-conditions", "DEBUG",
                       "--module-name", name, "--package-name", packages.get(name, "GenerateTimeCheck")]
            if dependencies:
                write(f"{output}/{name}.dependencies.csv", "".join(f"{output}/{dependency}.safedi\n" for dependency in dependencies))
                write(f"{output}/{name}.transitive.csv", "".join(f"{output}/{module}.safedi\n" for module in beneath[name]))
                command += ["--dependent-module-info-file-path", f"{output}/{name}.dependencies.csv",
                            "--transitive-module-info-file-path", f"{output}/{name}.transitive.csv"]
            if views_refer_to_modules:
                command.append("--module-info-views-refer-to-modules")
        elif name == under_plugin:
            command = plugin_command(tool, name, direct, beneath, sources, output, environment)
        else:
            continue
        with open(f"{output}/{name}.log", "wb") as log:
            started = time.monotonic()
            # A session of its own, so that stopping it stops the launcher and the tool together. The plugin's command
            # starts in the sources' directory, which the paths in the plugin's files are relative to.
            process = subprocess.Popen([sys.executable, "-I", "-S", "-c", LAUNCHER, f"{output}/{name}.usage"] + command,
                                       stdout=log, stderr=subprocess.STDOUT, env=environment, start_new_session=True, cwd=sources if under_plugin else None)
            stopped = threading.Event()

            def stop():
                stopped.set()
                os.killpg(process.pid, signal.SIGKILL)

            timer = threading.Timer(time_limit, stop) if time_limit else None
            if timer:
                timer.start()
            process.wait()
            wall += time.monotonic() - started
            if timer:
                timer.cancel()
            if stopped.is_set():
                raise Failure(f"`generate` of module {name} was still running after {time_limit:g} s and was stopped")
        if process.returncode != 0:
            with open(f"{output}/{name}.log", errors="replace") as log:
                raise Failure(f"`generate` of module {name} exited {process.returncode}: {log.read().strip()[-1500:]}")
        with open(f"{output}/{name}.usage") as handle:
            user, system, maximum_resident_set_size = handle.read().split()
        cpu += float(user) + float(system)
        peak = max(peak, int(maximum_resident_set_size) * MAXRSS_BYTES)
    return wall, cpu, peak


def module_info_sizes(modules, output, under_plugin=None):
    """Each module's `.safedi` bytes; none `under_plugin`, where no module writes one."""
    return [os.path.getsize(f"{output}/{name}.safedi") for name, _, _ in modules if under_plugin is None]


def generated_code(modules, output, under_plugin=None):
    """Each module's generated code as (its length, a digest of it), with the output directory's path removed: the
    one file it writes, or, of the module generated `under_plugin`, the files of its output directory in name order.
    Read a line at a time: a child process's peak memory starts at what this process holds when it starts the child,
    so a file held here whole would become the floor of every later measurement."""
    code = []
    for name, _, _ in modules:
        if under_plugin is None:
            files = [f"{output}/{name}.generated.swift"]
        elif name == under_plugin:
            files = [f"{output}/{name}/SafeDIOutput/{file}" for file in sorted(os.listdir(f"{output}/{name}/SafeDIOutput")) if file.endswith(".swift")]
        else:
            continue
        length = 0
        digest = hashlib.sha256()
        for file in files:
            with open(file) as handle:
                for line in handle:
                    line = line.replace(output, "")
                    length += len(line)
                    digest.update(line.encode())
        code.append((length, digest.hexdigest()))
    return code


# MARK: Comparing


class Measure(str):
    """A finding that a measured figure is over its limit: wall time, peak memory, `.safedi` size, or a growth row's
    time, memory, size or code. Listed with the failures, and under `--report-measures` reported without failing the
    check. A shape or a row the head tool cannot generate is no measure, and fails under every flag but
    `--report-only`."""


class Timing(Measure):
    """A finding about wall time alone, which differs between runners and between runs of one runner: listed with the
    failures, and under `--report-time` reported without failing the check."""


class GrowthTiming(Timing):
    """A growth row's wall time over its limit, which `--report-time` leaves a failure and `--report-growth-time`
    reports: wall time is the only measure that sees work which grows and writes nothing more, so a row's time stays
    a failure until another measure of that work, which is the same on every run, has a limit."""



def compare(base_tool, head_tool, directory, shapes, runs, limit, memory_limit, size_limit, large_memory_limit=1.1, large_memory_shapes=LARGE_MEMORY_SHAPES, large_memory_runs=LARGE_MEMORY_RUNS, accepted_sizes=ACCEPTED_MODULE_INFO_BYTES, one_arena_only_shapes=ONE_ARENA_ONLY_SHAPES, one_arena_shapes=ONE_ARENA_SHAPES, code_ceilings=CODE_CEILINGS):
    """Returns (the time and memory table's rows, the size table's rows, the failures)."""
    rows = []
    size_rows = []
    failures = []
    for shape in shapes:
        modules = SHAPES[shape]()
        one_arena_only = shape in one_arena_only_shapes
        one_arena_runs = large_memory_runs if shape in large_memory_shapes or one_arena_only or shape in one_arena_shapes else 0
        one_arena_limit = min(memory_limit, large_memory_limit) if shape in large_memory_shapes else min(memory_limit, SHAPE_LIMITS.get(shape, {}).get("memory", memory_limit))
        refers = {"views_refer_to_modules": shape in REFERRING_SHAPES}
        sources = f"{directory}/{shape}/sources"
        for name, _, source in modules:
            write(f"{sources}/{name}/Types.swift", source)
        tools = {"base": base_tool, "head": head_tool}
        samples = {"base": [], "head": []}
        code = {}
        sizes = {}
        try:
            for label in ("base", "head"):
                generate(tools[label], modules, sources, f"{directory}/{shape}/{label}-warm-up", **refers)
                code[label] = generated_code(modules, f"{directory}/{shape}/{label}-warm-up")
                sizes[label] = module_info_sizes(modules, f"{directory}/{shape}/{label}-warm-up")
        except Failure as failure:
            if label == "base":
                rows.append(f"| {shape} | | did not generate | | | | | | not compared |")
                print(f"{shape}: the base tool did not generate it, so it is not compared: {failure}", flush=True)
                try:
                    generate(head_tool, modules, sources, f"{directory}/{shape}/head-alone", **refers)
                except Failure as head_failure:
                    failures.append(f"{shape}: the head tool did not generate it: {head_failure}")
            else:
                rows.append(f"| {shape} | | | did not generate | | | | | **failed** |")
                failures.append(f"{shape}: the head tool did not generate it: {failure}")
            continue
        code_ceiling = code_ceilings.get(shape)
        head_code = sum(length for length, _ in code["head"])
        code_over = code_ceiling is not None and head_code > code_ceiling
        if code_over:
            print(f"::warning::{shape}: the head tool wrote {head_code} characters of generated code, over its ceiling of {code_ceiling} (reported, not failed)", flush=True)
        for (name, _, _), base_size, head_size in zip(modules, sizes["base"], sizes["head"]):
            size_ratio = head_size / base_size if base_size else float("inf") if head_size else 1.0
            accepted_size = accepted_sizes.get(shape, {}).get(name)
            size_accepted = accepted_size is not None and head_size <= accepted_size
            size_over = not size_accepted and size_ratio >= size_limit and head_size - base_size > SIZE_NOISE_FLOOR_BYTES
            if size_over:
                failures.append(Measure(f"{shape}: module {name}'s `.safedi` file is {size_ratio:.2f} times the base tool's ({head_size} bytes against {base_size}); the limit is {size_limit:g}"))
            size_rows.append(f"| {shape} | {name} | {base_size} | {head_size} | {size_ratio:.2f} | {'**over the limit**' if size_over else f'within the accepted {accepted_size} bytes' if size_accepted else 'within the limit'} |")
            print(f"{shape}: module {name}'s `.safedi` file, base {base_size} bytes, head {head_size} bytes, ratio {size_ratio:.2f}", flush=True)
        for run in range(runs):
            for label in ("base", "head"):
                samples[label].append(generate(tools[label], modules, sources, f"{directory}/{shape}/{label}-{run}", **refers))
        median = {label: tuple(statistics.median(sample[index] for sample in values) for index in range(3)) for label, values in samples.items()}
        shape_limit = min(limit, SHAPE_LIMITS.get(shape, {}).get("time", limit))
        shape_memory_limit = min(memory_limit, SHAPE_LIMITS.get(shape, {}).get("memory", memory_limit))
        ratio = median["head"][0] / median["base"][0]
        over = ratio >= shape_limit and median["head"][0] - median["base"][0] > NOISE_FLOOR_SECONDS
        if over:
            failures.append(Timing(f"{shape}: `generate` took {ratio:.2f} times as long as the base tool ({median['head'][0]:.3f} s against {median['base'][0]:.3f} s, median wall of {runs}); the limit is {shape_limit:g}"))
        memory_ratio = median["head"][2] / median["base"][2]
        memory_over = not one_arena_only and memory_ratio >= shape_memory_limit and median["head"][2] - median["base"][2] > MEMORY_NOISE_FLOOR_BYTES
        if memory_over:
            failures.append(Measure(f"{shape}: `generate` needed {memory_ratio:.2f} times the base tool's peak memory ({megabytes(median['head'][2])} against {megabytes(median['base'][2])}, median of {runs}); the limit is {shape_memory_limit:g}"))
        one_arena = ""
        if one_arena_runs:
            peaks = {"base": [], "head": []}
            for run in range(one_arena_runs):
                for label in ("base", "head"):
                    peaks[label].append(generate(tools[label], modules, sources, f"{directory}/{shape}/{label}-one-arena-{run}", ONE_ARENA, **refers)[2])
            base_peak, head_peak = statistics.median(peaks["base"]), statistics.median(peaks["head"])
            one_arena_ratio = head_peak / base_peak
            if one_arena_ratio >= one_arena_limit and head_peak - base_peak > MEMORY_NOISE_FLOOR_BYTES:
                memory_over = True
                failures.append(Measure(f"{shape}: `generate` needed {one_arena_ratio:.2f} times the base tool's peak memory with one allocator arena ({megabytes(head_peak)} against {megabytes(base_peak)}, median of {one_arena_runs}); the limit is {one_arena_limit:g}"))
            one_arena = f"; with one arena {megabytes(base_peak)} and {megabytes(head_peak)}, {one_arena_ratio:.2f}{', the figure compared' if one_arena_only else ''}"
            for label in ("base", "head"):
                print(f"{shape}: {label}'s peak memory of each run with one arena, lowest first, in MB: {' '.join(f'{peak / 1024 / 1024:.1f}' for peak in sorted(peaks[label]))}", flush=True)
        figure = lambda label: f"{median[label][0]:.3f} s / {median[label][1]:.3f} s"
        verdict = " and ".join(name for name, failed in (("time", over), ("memory", memory_over)) if failed)
        code_note = f"; {head_code} characters, {'over its' if code_over else 'within its'} ceiling of {code_ceiling}" if code_ceiling is not None else ""
        rows.append(f"| {shape} | {runs}{f', and {one_arena_runs} with one arena' if one_arena_runs else ''} | {figure('base')} | {figure('head')} | {ratio:.2f} | {megabytes(median['base'][2])} | {megabytes(median['head'][2])} | {memory_ratio:.2f}{one_arena} | {'identical' if code['base'] == code['head'] else 'differs'}{code_note} | {f'**{verdict} over the limit**' if verdict else 'within the limits'} |")
        print(f"{shape}: base {figure('base')}, head {figure('head')} (wall / CPU), ratio {ratio:.2f}; peak memory base {megabytes(median['base'][2])}, head {megabytes(median['head'][2])}, ratio {memory_ratio:.2f}{one_arena}", flush=True)
    return rows, size_rows, failures


def megabytes(size):
    return f"{size / 1024 / 1024:.1f} MB"


# MARK: Growth


def row_parts(row):
    """A growth row's (shape, the two numbers of layers it is built at, limits, the function that names the module
    generated as the SwiftPM plugin generates it at a number of layers, or None for a row generated per module)."""
    build, layers, row_limits, *under_plugin = row
    return build, layers if isinstance(layers, tuple) else (layers, layers + GROWTH_STEP), row_limits, under_plugin[0] if under_plugin else None


def per_code_ratio(fewer, more):
    """How many times the code of the larger graph is the smaller's, the measure a row's "per code" measures are divided by."""
    return more / fewer if fewer else float("inf") if more else 1.0


def judged_ratio(ratio, measure, row_limits, code_ratio):
    """The ratio a row's `measure` is judged by, and the words that say how: its own, or, for a measure the row lists
    under "per code", its ratio per byte of the code written, which holds a row whose code grows on purpose (listed debt)
    to work that grows with that code and no faster."""
    if measure in row_limits.get("per code", ()):
        judged = ratio / code_ratio
        return judged, f", {judged:.2f} per byte of code"
    return ratio, ""


def grow(head_tool, directory, growth_rows, runs, limit, time_limit=GROWTH_TIME_LIMIT_SECONDS):
    """Returns (the growth table's rows, the failures): each of `growth_rows` generated by `head_tool` at its two
    numbers of layers."""
    rows = []
    failures = []
    for name, row in growth_rows.items():
        build, depths, row_limits, timed_module = row_parts(row)
        under_plugin = {depth: timed_module(depth) if timed_module else None for depth in depths}
        modules = {depth: build(depth) for depth in depths}
        samples = {depth: [] for depth in depths}
        peaks = {depth: [] for depth in depths}
        sizes = {}
        code = {}
        try:
            for depth in depths:
                sources = f"{directory}/growth-{name}/{depth}/sources"
                for module, _, source in modules[depth]:
                    write(f"{sources}/{module}/Types.swift", source)
                generate(head_tool, modules[depth], sources, f"{directory}/growth-{name}/{depth}/warm-up", time_limit=time_limit, under_plugin=under_plugin[depth])
                sizes[depth] = sum(module_info_sizes(modules[depth], f"{directory}/growth-{name}/{depth}/warm-up", under_plugin[depth]))
                code[depth] = sum(length for length, _ in generated_code(modules[depth], f"{directory}/growth-{name}/{depth}/warm-up", under_plugin[depth]))
            for run in range(runs):
                for depth in depths:
                    samples[depth].append(generate(head_tool, modules[depth], f"{directory}/growth-{name}/{depth}/sources", f"{directory}/growth-{name}/{depth}/{run}", time_limit=time_limit, under_plugin=under_plugin[depth]))
            # Peak memory is read from runs of their own with one allocator arena ("Growth" above): with the default
            # arenas the smaller graph's peak moves by a quarter between runs of one tool.
            for run in range(runs):
                for depth in depths:
                    peaks[depth].append(generate(head_tool, modules[depth], f"{directory}/growth-{name}/{depth}/sources", f"{directory}/growth-{name}/{depth}/one-arena-{run}", ONE_ARENA, time_limit=time_limit, under_plugin=under_plugin[depth])[2])
        except Failure as failure:
            rows.append(f"| {name} | {depths[0]} and {depths[1]} | did not generate | | | | **failed** |")
            failures.append(f"{name}: the head tool did not generate it at {depth} layers: {failure}")
            continue
        median = {depth: tuple(statistics.median(sample[index] for sample in values) for index in range(3)) for depth, values in samples.items()}
        # Each measure: (what the failure calls it, the figure at each depth, how to print one, the least difference that counts).
        measures = [
            ("time", "took {ratio:.2f} times as long as at {fewer} layers", {depth: median[depth][0] for depth in depths}, lambda value: f"{value:.3f} s", NOISE_FLOOR_SECONDS),
            ("memory", "needed {ratio:.2f} times the peak memory it needed at {fewer} layers", {depth: statistics.median(peaks[depth]) for depth in depths}, megabytes, MEMORY_NOISE_FLOOR_BYTES),
            ("size", "wrote `.safedi` files {ratio:.2f} times the size of those at {fewer} layers", sizes, lambda value: f"{value} bytes", SIZE_NOISE_FLOOR_BYTES),
            ("code", "generated {ratio:.2f} times the code it generated at {fewer} layers", code, lambda value: f"{value} bytes", SIZE_NOISE_FLOOR_BYTES),
        ]
        cells = []
        over = []
        code_ratio = per_code_ratio(code[depths[0]], code[depths[1]])
        for measure, phrase, figures, printed, floor in measures:
            smaller, larger = figures[depths[0]], figures[depths[1]]
            ratio = larger / smaller if smaller else float("inf") if larger else 1.0
            if measure in row_limits.get("listed", {}):
                cells.append(f"{printed(smaller)}, {printed(larger)}, {ratio:.2f} (not judged: {row_limits['listed'][measure]})")
                continue
            judged, per_code = judged_ratio(ratio, measure, row_limits, code_ratio)
            measure_limit = row_limits.get(measure, limit)
            if judged >= measure_limit and larger - smaller > floor:
                over.append(measure)
                failure = f"{name}: at {depths[1]} layers `generate` {phrase.format(ratio=ratio, fewer=depths[0])} ({printed(larger)} against {printed(smaller)}){per_code}; the limit is {measure_limit:g}, and the graph has {depths[1] / depths[0]:.2f} times the layers"
                failures.append(GrowthTiming(failure) if measure == "time" else Measure(failure))
            cells.append(f"{printed(smaller)}, {printed(larger)}, {ratio:.2f}{per_code}" + (f" (limit {measure_limit:g})" if measure in row_limits else ""))
        rows.append(f"| {name} | {depths[0]} and {depths[1]} | {' | '.join(cells)} | {'**' + ' and '.join(over) + ' over the limit**' if over else 'within the limits'} |")
        print(f"{name}: at {depths[0]} and {depths[1]} layers, " + "; ".join(f"{measure} {cell}" for (measure, _, _, _, _), cell in zip(measures, cells)), flush=True)
    return rows, failures


# MARK: Counting instructions


INSTRUCTIONS_NOISE_FLOOR = 10_000_000
# A run under callgrind takes some fifty times as long as the run it counts.
INSTRUCTIONS_TIME_LIMIT_SECONDS = 3600
# libdispatch waits in `sigsuspend`, which stops valgrind; a tool that loads this before libc sleeps there instead. Its
# process then never ends by itself, which is why `COUNTER` stops it once callgrind has written its totals.
SHIM = """#include <signal.h>
#include <unistd.h>
int sigsuspend(const sigset_t *mask) { for (;;) sleep(100000); return -1; }
"""
# A stand-in for the tool that `generate` runs: `scan` goes to the tool as it is, since no row times it, and every
# other command runs under `command` (callgrind), which writes one file a run into `directory`.
COUNTER = """#!/usr/bin/env python3
import os, subprocess, sys, tempfile, time
tool, command, directory, shim = {tool!r}, {command!r}, {directory!r}, {shim!r}
arguments = sys.argv[1:]
if arguments and arguments[0] == "scan":
    os.execv(tool, [tool] + arguments)
os.makedirs(directory, exist_ok=True)
descriptor, counts = tempfile.mkstemp(prefix="counts.", suffix=".out", dir=directory)
os.close(descriptor)
environment = dict(os.environ, LD_PRELOAD=shim) if shim else dict(os.environ)
with open(counts + ".log", "wb") as log:
    process = subprocess.Popen(command + ["--callgrind-out-file=" + counts, tool] + arguments, stdout=log, stderr=subprocess.STDOUT, env=environment)
def counted():
    with open(counts, "rb") as handle:
        handle.seek(max(0, os.path.getsize(counts) - 65536))
        return any(line.startswith(b"totals:") for line in handle.read().splitlines())
while process.poll() is None and not counted():
    time.sleep(0.5)
process.kill()
process.wait()
if not counted():
    with open(counts + ".log", errors="replace") as log:
        sys.exit("no instruction count was written: " + log.read().strip()[-1500:])
"""


def build_shim(directory):
    """Compiles `SHIM` into `directory` and returns the library's path."""
    write(f"{directory}/sigsuspend-shim.c", SHIM)
    library = f"{directory}/sigsuspend-shim.so"
    for compiler in ("cc", "clang", "gcc"):
        try:
            if subprocess.run([compiler, "-shared", "-fPIC", "-o", library, f"{directory}/sigsuspend-shim.c"], capture_output=True).returncode == 0:
                return library
        except OSError:
            continue
    raise Failure("no C compiler (cc, clang or gcc) built the shim that lets valgrind run the tool")


def count_instructions(head_tool, directory, growth_rows, limit, command=("valgrind", "--tool=callgrind"), shim=None, jobs=None):
    """Returns (the instruction table's rows, the failures): the instructions `head_tool` executes generating each of
    `growth_rows` at its two numbers of layers, counted by callgrind, which gives one tool on one graph the same count
    on every run to within a thousandth, where its wall time moves by a tenth and more. A row's limit is its
    "instructions" limit, else its "time" limit, else `limit`. The runs are independent and counts do not depend on
    what else the machine does, so `jobs` of them (default one a core) run at once."""
    def count(name, depth):
        build, _, _, timed_module = row_parts(growth_rows[name])
        modules = build(depth)
        place = f"{directory}/instructions-{name}/{depth}"
        for module, _, source in modules:
            write(f"{place}/sources/{module}/Types.swift", source)
        counter = f"{place}/counter"
        write(counter, COUNTER.format(tool=head_tool, command=list(command), directory=f"{place}/counts", shim=shim))
        os.chmod(counter, 0o755)
        under_plugin = timed_module(depth) if timed_module else None
        generate(counter, modules, f"{place}/sources", f"{place}/output", time_limit=INSTRUCTIONS_TIME_LIMIT_SECONDS, under_plugin=under_plugin)
        code = sum(length for length, _ in generated_code(modules, f"{place}/output", under_plugin))
        total = 0
        for file in sorted(os.listdir(f"{place}/counts")):
            if file.endswith(".out"):
                with open(f"{place}/counts/{file}", "rb") as handle:
                    total += sum(int(line.split()[1]) for line in handle.read().splitlines() if line.startswith(b"totals:"))
        return total, code

    def counted(name, depth):
        try:
            return count(name, depth)
        except Failure as failure:
            return failure

    pairs = [(name, depth) for name, row in growth_rows.items() for depth in row_parts(row)[1]]
    with ThreadPoolExecutor(max_workers=jobs or os.cpu_count() or 1) as pool:
        counts = dict(zip(pairs, pool.map(lambda pair: counted(*pair), pairs)))
    rows = []
    failures = []
    for name, row in growth_rows.items():
        _, depths, row_limits, _ = row_parts(row)
        refused = [(depth, counts[(name, depth)]) for depth in depths if isinstance(counts[(name, depth)], Failure)]
        if refused:
            rows.append(f"| {name} | {depths[0]} and {depths[1]} | not counted | | | **failed** |")
            failures.append(f"{name}: the head tool's instructions were not counted at {refused[0][0]} layers: {refused[0][1]}")
            continue
        (smaller, fewer_code), (larger, more_code) = counts[(name, depths[0])], counts[(name, depths[1])]
        ratio = larger / smaller if smaller else float("inf") if larger else 1.0
        judged, per_code = judged_ratio(ratio, "instructions", row_limits, per_code_ratio(fewer_code, more_code))
        row_limit = row_limits.get("instructions", row_limits.get("time", limit))
        over = judged >= row_limit and larger - smaller > INSTRUCTIONS_NOISE_FLOOR
        if over:
            failures.append(Measure(f"{name}: at {depths[1]} layers `generate` executed {ratio:.3f} times the instructions it executed at {depths[0]} layers ({larger} against {smaller}){per_code}; the limit is {row_limit:g}, and the graph has {depths[1] / depths[0]:.2f} times the layers"))
        rows.append(f"| {name} | {depths[0]} and {depths[1]} | {smaller} | {larger} | {ratio:.3f}{per_code} (limit {row_limit:g}) | {'**over the limit**' if over else 'within the limit'} |")
        print(f"{name}: at {depths[0]} and {depths[1]} layers, instructions {smaller}, {larger}, {ratio:.3f}", flush=True)
    return rows, failures


def report_instructions(rows, failures, summary, reported=lambda failure: False):
    """Prints the instruction table and its findings, appends them to `summary`, and returns the findings that fail:
    those `reported` is false of. The others are listed apart, as `report` lists them."""
    listed = [failure for failure in failures if reported(failure)]
    failing = [failure for failure in failures if not reported(failure)]
    lines = [f"**`generate` growth by instructions, head tool: {len(failing)} failure(s){f', {len(listed)} row(s) over the limit reported' if listed else ''}.**", ""] + [f"- {failure}" for failure in failing]
    if listed:
        lines += ["", "Over the limit, reported and not failed:", ""] + [f"- {failure}" for failure in listed]
    lines += ["", "<details><summary>Every row</summary>", "", "The instructions the head tool executes generating each growth row at its two numbers of layers, counted by callgrind: the same on every run to within a thousandth, where a row's wall time moves by a tenth and more.", "",
              "| Row | Layers | Instructions: fewer layers | More layers | Ratio | Verdict |", "|---|---|---|---|---|---|"] + rows + ["", "</details>"]
    text = "\n".join(lines) + "\n"
    print(text)
    if summary:
        with open(summary, "a") as handle:
            handle.write(text)
    if os.environ.get("GITHUB_ACTIONS") == "true":
        for failure in failing:
            print(f"::error::{failure.splitlines()[0]}")
        for failure in listed:
            print(f"::warning::{failure.splitlines()[0]}")
    return failing


def report(rows, size_rows, failures, runs, limit, memory_limit, size_limit, summary, large_memory_limit=1.1, large_memory_runs=LARGE_MEMORY_RUNS, growth_rows=[], growth_runs=GROWTH_RUNS, growth_limit=2.0, reported=lambda failure: False, base="base"):
    """Prints the tables and the findings, appends them to `summary`, and returns the findings that fail the check:
    those `reported` is false of. The others are listed apart. `base` names the base tool in the headline."""
    listed = [failure for failure in failures if reported(failure)]
    failing = [failure for failure in failures if not reported(failure)]
    headline = f"**`generate`, head against {base}: {len(failing)} failure(s)" + (f", and {len(listed)} finding(s) reported and not failed" if listed else "") + ".**"
    # The findings first and the tables folded, so that a comment made of this report reads in a few lines.
    lines = [headline, ""] + [f"- {failure}" for failure in failing]
    if listed:
        lines += ["", "Reported and not failed:", ""] + [f"- {failure}" for failure in listed]
    lines += ["", "<details><summary>Every shape and row</summary>", "", f"`generate` time and peak memory, head against base: median of {runs} alternating runs; a shape fails at {limit:g} times the base's wall time or {memory_limit:g} times its peak memory, there or on the median peak of {large_memory_runs} more runs with one allocator arena, and {', '.join(sorted(LARGE_MEMORY_SHAPES))} at {min(memory_limit, large_memory_limit):g} times with one arena. {', '.join(sorted(ONE_ARENA_ONLY_SHAPES))} are compared on their runs with one arena alone, at {memory_limit:g} or at the shape's own memory limit.", "",
             "| Shape | Runs | Base wall / CPU | Head wall / CPU | Head / base (wall) | Base peak | Head peak | Head / base (peak) | Generated code | Verdict |",
             "|---|---|---|---|---|---|---|---|---|---|"] + rows
    lines += ["", f"`.safedi` size, head against base: a module fails at {size_limit:g} times the base's bytes.", "",
              "| Shape | Module | Base bytes | Head bytes | Head / base | Verdict |", "|---|---|---|---|---|---|"] + size_rows
    if growth_rows:
        lines += ["", f"Growth, the head tool alone: each row at its layers and at {GROWTH_STEP} more, or at the two numbers it names; median of {growth_runs} alternating runs for time, and of {growth_runs} more with one allocator arena for peak memory. A measure fails at {growth_limit:g} times the smaller graph's, or at the limit beside it.", "",
                  "| Row | Layers | Wall: fewer layers, more, ratio | Peak memory | `.safedi` bytes | Generated code | Verdict |", "|---|---|---|---|---|---|---|"] + growth_rows
    lines += ["", "</details>"]
    text = "\n".join(lines) + "\n"
    print(text)
    if summary:
        with open(summary, "a") as handle:
            handle.write(text)
    if os.environ.get("GITHUB_ACTIONS") == "true":
        for failure in failing:
            print(f"::error::{failure.splitlines()[0]}")
        for failure in listed:
            print(f"::warning::{failure.splitlines()[0]}")
    return failing


# MARK: Self-test


STAND_IN = """#!/usr/bin/env python3
import os, sys, time
arguments = sys.argv[1:]
option = lambda name: arguments[arguments.index(name) + 1]
# The SwiftPM plugin's commands: a `scan`, whose manifest here holds only the output directory, then a `generate`
# that names no subcommand and reads the manifest.
scans = arguments[0] == "scan"
under_plugin = "--swift-manifest" in arguments
if {refuses!r} and (scans or not under_plugin and option("--module-name") == "App"):
    sys.exit("stand-in: refused")
if scans:
    open(option("--manifest-file"), "w").write(option("--output-directory"))
    sys.exit(0)
# What a measure listed in `grows` is multiplied by: the number of types the module's input declares, to the listed
# power. The plugin's input lists the files of the modules beneath too, separated by commas.
types = sum(open(path).read().count("final class ") for path in open(arguments[0 if under_plugin else 1]).read().replace(",", " ").split())
factor = lambda measure: types ** {grows!r}.get(measure, 0)
# Touched page by page, so that the memory is resident.
held = bytearray(int({allocates!r} * factor("memory")) + (0 if os.environ.get("MALLOC_ARENA_MAX") == "1" else {allocates_without_one_arena!r} * factor("arenas")))
for index in range(0, len(held), 4096):
    held[index] = 1
time.sleep({sleep!r} * factor("time"))
if under_plugin:
    for file in ("One+SafeDI.swift", "Two+SafeDI.swift"):
        open(open(option("--swift-manifest")).read() + "/" + file, "w").write("// generated\\n" * factor("code"))
else:
    open(option("--combined-output"), "w").write("// generated\\n" * factor("code"))
    open(option("--module-info-output"), "w").write("x" * ({module_info_size!r} * factor("size")))
"""


# A stand-in for `valgrind --tool=callgrind`: runs the command after its own options, then writes a total.
STAND_IN_COUNTER = """#!/usr/bin/env python3
import subprocess, sys, time
arguments = sys.argv[1:]
counts = [argument for argument in arguments if argument.startswith("--callgrind-out-file=")][0].split("=", 1)[1]
refuses = "--refuse" in arguments
command = [argument for argument in arguments if not argument.startswith("--callgrind-out-file=") and argument != "--refuse"]
if refuses or subprocess.run(command).returncode != 0:
    sys.exit("stand-in counter: the tool failed")
under_plugin = "--swift-manifest" in command
types = sum(open(path).read().count("final class ") for path in open(command[1 if under_plugin else 2]).read().replace(",", " ").split())
if {writes!r}:
    open(counts, "w").write("events: Ir\\ntotals: " + str(1000000 * types ** {power!r}) + "\\n")
if {hangs!r}:
    time.sleep(600)
"""


def self_test(directory):
    failures = []

    def tool(name, sleep, refuses=False, allocates=0, module_info_size=10000, allocates_without_one_arena=0, grows={}):
        path = f"{directory}/tools/{name}"
        write(path, STAND_IN.format(sleep=sleep, refuses=refuses, allocates=allocates, module_info_size=module_info_size, allocates_without_one_arena=allocates_without_one_arena, grows=grows))
        os.chmod(path, 0o755)
        return path

    def expect(name, base, head, expected_failures, expected_row, expected_size_row=None, memory_limit=1.3, large_memory_shapes=frozenset(), large_memory_runs=3, accepted_sizes={}, one_arena_only_shapes=frozenset(), one_arena_shapes=frozenset(), code_ceilings={}):
        rows, size_rows, found = compare(base, head, f"{directory}/{name}", ["E16-seam"], 3, 2.0, memory_limit, 2.0, large_memory_shapes=large_memory_shapes, large_memory_runs=large_memory_runs, accepted_sizes=accepted_sizes, one_arena_only_shapes=one_arena_only_shapes, one_arena_shapes=one_arena_shapes, code_ceilings=code_ceilings)
        if len(found) != expected_failures or expected_row not in rows[0] or (expected_size_row and expected_size_row not in size_rows[0]):
            failures.append(f"{name}: expected {expected_failures} failure(s), a row with {expected_row!r} and a size row with {expected_size_row!r}, got {found}, {rows} and {size_rows}")

    fast = tool("fast", 0.0)
    expect("same", fast, fast, 0, "within the limits")
    # Each of the shape's two modules sleeps, so the head is 0.4 s behind: over twice the base and over the floor.
    expect("slower", fast, tool("slower", 0.2), 1, "**time over the limit**")
    # Twice a time below the floor is the processes starting, not a slower generator.
    expect("under-the-floor", fast, tool("slightly-slower", 0.03), 0, "within the limits")
    expect("faster", tool("slow", 0.2), fast, 0, "within the limits")
    # A stand-in's own peak is about 15 MB: another 64 MB is several times that, and far over the floor.
    expect("more-memory", fast, tool("more-memory", 0.0, allocates=64 * 1024 * 1024), 1, "**memory over the limit**")
    # Against a limit of 1.1: 24 MB more (a peak about 20 MB higher, measured) is over the floor of 8 MB, and 6 MB more
    # (about 3 MB higher) is not.
    expect("memory-over-the-floor", fast, tool("more-than-the-floor", 0.0, allocates=24 * 1024 * 1024), 1, "**memory over the limit**", memory_limit=1.1)
    expect("memory-under-the-floor", fast, tool("less-than-the-floor", 0.0, allocates=6 * 1024 * 1024), 0, "within the limits", memory_limit=1.1)
    expect("less-memory", tool("much-memory", 0.0, allocates=64 * 1024 * 1024), fast, 0, "within the limits")
    # 16 MB more than a base that holds 64 MB is about 1.2 times its peak: within 1.3, and over the 1.1 a large shape
    # is held to with one arena. The same stand-ins pass as an ordinary shape and fail as a large one.
    held = tool("holds-memory", 0.0, allocates=64 * 1024 * 1024)
    holds_more = tool("holds-a-fifth-more", 0.0, allocates=80 * 1024 * 1024)
    expect("a-fifth-more-memory", held, holds_more, 0, "within the limits")
    expect("a-fifth-more-memory-of-a-large-shape", held, holds_more, 1, "**memory over the limit**", large_memory_shapes=frozenset(["E16-seam"]))
    expect("same-memory-of-a-large-shape", held, held, 0, "within the limits", large_memory_shapes=frozenset(["E16-seam"]))
    # The tighter limit reads the runs with one arena only: a fifth more in the timed runs alone, as when the arenas
    # hold more, is within 1.3 there and the same with one arena, and a fifth more with one arena alone fails.
    expect("a-fifth-more-without-one-arena-of-a-large-shape", held, tool("holds-a-fifth-more-in-arenas", 0.0, allocates=64 * 1024 * 1024, allocates_without_one_arena=16 * 1024 * 1024), 0, "within the limits", large_memory_shapes=frozenset(["E16-seam"]))
    expect("a-fifth-more-with-one-arena-of-a-large-shape", tool("holds-a-fifth-more-in-arenas-too", 0.0, allocates=64 * 1024 * 1024, allocates_without_one_arena=16 * 1024 * 1024), holds_more, 1, "**memory over the limit**", large_memory_shapes=frozenset(["E16-seam"]))
    # A large shape's row gives both counts of runs and both figures; an ordinary shape's has neither.
    expect("runs-of-a-large-shape", held, held, 0, "| E16-seam | 3, and 5 with one arena |", large_memory_shapes=frozenset(["E16-seam"]), large_memory_runs=5)
    expect("figures-of-a-large-shape", held, held, 0, "; with one arena ", large_memory_shapes=frozenset(["E16-seam"]))
    # A shape judged with one arena alone: more in the timed runs alone passes, however much, and more with one arena
    # fails at the ordinary limit, not the tighter one.
    expect("twice-the-memory-without-one-arena-of-a-one-arena-shape", held, tool("holds-twice-in-arenas", 0.0, allocates=64 * 1024 * 1024, allocates_without_one_arena=64 * 1024 * 1024), 0, "within the limits", one_arena_only_shapes=frozenset(["E16-seam"]))
    expect("a-fifth-more-with-one-arena-of-a-one-arena-shape", held, holds_more, 0, ", the figure compared", one_arena_only_shapes=frozenset(["E16-seam"]))
    expect("half-more-with-one-arena-of-a-one-arena-shape", held, tool("holds-half-more", 0.0, allocates=96 * 1024 * 1024), 1, "**memory over the limit**", one_arena_only_shapes=frozenset(["E16-seam"]))
    # A shape with a memory limit of its own (`SHAPE_LIMITS`) is held to it on its runs with one arena, and what its
    # timed runs alone hold more of, which one binary shows against itself, fails nothing.
    SHAPE_LIMITS["E16-seam"] = {"memory": 1.15}
    expect("a-fifth-more-with-one-arena-of-a-one-arena-shape-with-a-limit-of-its-own", held, holds_more, 1, "**memory over the limit**", one_arena_only_shapes=frozenset(["E16-seam"]))
    expect("twice-the-memory-without-one-arena-of-a-one-arena-shape-with-a-limit-of-its-own", held, tool("holds-twice-in-arenas-under-a-limit", 0.0, allocates=64 * 1024 * 1024, allocates_without_one_arena=64 * 1024 * 1024), 0, "within the limits", one_arena_only_shapes=frozenset(["E16-seam"]))
    del SHAPE_LIMITS["E16-seam"]
    # A shape held on both figures: more in the timed runs alone is over the limit, more with one arena alone is
    # too, more on both is two findings, and a fifth more is none at the ordinary limit.
    expect("twice-the-memory-without-one-arena-of-a-shape-held-on-both", held, tool("holds-twice-in-arenas-on-both", 0.0, allocates=64 * 1024 * 1024, allocates_without_one_arena=64 * 1024 * 1024), 1, "**memory over the limit**", one_arena_shapes=frozenset(["E16-seam"]))
    expect("half-more-with-one-arena-alone-of-a-shape-held-on-both", tool("holds-half-more-in-arenas", 0.0, allocates=64 * 1024 * 1024, allocates_without_one_arena=32 * 1024 * 1024), tool("holds-half-more-on-both", 0.0, allocates=96 * 1024 * 1024), 1, "**memory over the limit**", one_arena_shapes=frozenset(["E16-seam"]))
    expect("half-more-of-a-shape-held-on-both", held, tool("holds-half-more-held-on-both", 0.0, allocates=96 * 1024 * 1024), 2, "**memory over the limit**", one_arena_shapes=frozenset(["E16-seam"]))
    expect("a-fifth-more-of-a-shape-held-on-both", held, holds_more, 0, "| E16-seam | 3, and 3 with one arena |", one_arena_shapes=frozenset(["E16-seam"]))
    if ONE_ARENA_SHAPES != frozenset(SHAPES):
        failures.append("a shape takes no runs with one arena")
    if not set(shape for shape, limits in SHAPE_LIMITS.items() if "memory" in limits) <= ONE_ARENA_ONLY_SHAPES:
        failures.append("a shape with a memory limit of its own is not judged on its runs with one arena alone")
    # A tool is the same file as itself and as its copy, and no other tool's.
    write(f"{directory}/copy-of-holds-memory", open(held).read())
    if not same_file(held, held) or not same_file(held, f"{directory}/copy-of-holds-memory") or same_file(held, holds_more):
        failures.append("same_file: a tool and its copy must be the same file, and two tools must not")
    expect("runs-of-an-ordinary-shape", held, held, 0, "| E16-seam | 3 |", large_memory_runs=5)
    # A stand-in writes 13 characters of code for each of the shape's two modules: 26 in all. A ceiling of 26 holds it,
    # and one of 25 is reported and fails nothing.
    expect("code-at-its-ceiling", fast, fast, 0, "; 26 characters, within its ceiling of 26 | within the limits", code_ceilings={"E16-seam": 26})
    expect("code-over-its-ceiling", fast, fast, 0, "; 26 characters, over its ceiling of 25 | within the limits", code_ceilings={"E16-seam": 25})
    expect("slower-and-more-memory", fast, tool("slower-and-more-memory", 0.2, allocates=64 * 1024 * 1024), 2, "**time and memory over the limit**")
    expect("head-refuses", fast, tool("head-refuses", 0.0, refuses=True), 1, "**failed**")
    expect("base-refuses", tool("base-refuses", 0.0, refuses=True), fast, 0, "not compared")
    expect("both-refuse", tool("refuses", 0.0, refuses=True), tool("refuses-too", 0.0, refuses=True), 1, "not compared")
    # Each of the shape's two modules writes a file twice the base's and 10 KB larger: both over the limit.
    expect("larger-module-info", fast, tool("larger-module-info", 0.0, module_info_size=20000), 2, "within the limit", "**over the limit**")
    expect("smaller-module-info", fast, tool("smaller-module-info", 0.0, module_info_size=100), 0, "within the limit", "within the limit")
    # Twice the size but only 3 KB larger is under the floor.
    expect("module-info-under-the-floor", tool("small-module-info", 0.0, module_info_size=3000), tool("small-module-info-doubled", 0.0, module_info_size=6000), 0, "within the limit", "within the limit")
    # Both modules write a file three times the base's. `Feature` is listed with an accepted size: at most that size
    # it passes whatever the ratio, and over it the ratio limit fails it. `App` is not listed, and fails either way.
    tripled = tool("tripled-module-info", 0.0, module_info_size=30000)
    expect("module-info-within-its-accepted-size", fast, tripled, 1, "within the limits", "within the accepted 30000 bytes", accepted_sizes={"E16-seam": {"Feature": 30000}})
    expect("module-info-over-its-accepted-size", fast, tripled, 2, "within the limits", "**over the limit**", accepted_sizes={"E16-seam": {"Feature": 29999}})

    def expect_growth(name, head, expected_failures, expected_row, row_limits={}, time_limit=GROWTH_TIME_LIMIT_SECONDS):
        rows, found = grow(head, f"{directory}/{name}", {"P": (shape_p, 4, row_limits)}, 3, 2.0, time_limit=time_limit)
        if len(found) != expected_failures or expected_row not in rows[0]:
            failures.append(f"{name}: expected {expected_failures} failure(s) and a growth row with {expected_row!r}, got {found} and {rows}")

    # The row's `Feature` declares 25 types at 4 layers and 37 at 6, 1.48 times as many, and its `App` two at both.
    # What grows with the types is within the limit of 2, and what grows with their cube, 3.24 times, is over it.
    expect_growth("growth-none", fast, 0, "within the limits")
    expect_growth("growth-of-time-with-the-types", tool("linear-time", 0.005, grows={"time": 1}), 0, "within the limits")
    expect_growth("growth-of-time-with-their-cube", tool("cubic-time", 0.00001, grows={"time": 3}), 1, "**time over the limit**")
    expect_growth("growth-of-memory-with-the-types", tool("linear-memory", 0.0, allocates=1024 * 1024, grows={"memory": 1}), 0, "within the limits")
    expect_growth("growth-of-memory-with-their-cube", tool("cubic-memory", 0.0, allocates=2048, grows={"memory": 3}), 1, "**memory over the limit**")
    # Peak memory is read with one arena: what only the default arenas hold, growing with the cube here, fails no row.
    expect_growth("growth-of-what-the-arenas-hold-with-their-cube", tool("cubic-arenas", 0.0, allocates_without_one_arena=2048, grows={"arenas": 3}), 0, "within the limits")
    # The defects TC and TW exist to catch read 2.42 and 2.57 times the smaller graph's peak, against limits of 2.1
    # and 2.3. The types grow 1.48 times, so a power of 2.254 holds 2.42 times as much and one of 2.408 holds 2.57
    # times; with the stand-in's own 11 MB the peaks are about 2.3 and 2.5 times apart. Both still fail with one arena.
    expect_growth("growth-of-memory-as-the-defect-tc-catches", tool("memory-grows-2.42-times", 0.0, allocates=128 * 1024, grows={"memory": 2.254}), 1, "**memory over the limit**", row_limits={"memory": 2.1, "time": 100.0})
    expect_growth("growth-of-memory-as-the-defect-tw-catches", tool("memory-grows-2.57-times", 0.0, allocates=64 * 1024, grows={"memory": 2.408}), 1, "**memory over the limit**", row_limits={"memory": 2.3, "time": 100.0})
    expect_growth("growth-of-size-with-the-types", tool("linear-size", 0.0, module_info_size=1000, grows={"size": 1}), 0, "within the limits")
    expect_growth("growth-of-size-with-their-cube", tool("cubic-size", 0.0, module_info_size=1, grows={"size": 3}), 1, "**size over the limit**")
    # Under the floor: files of 629 and 1,373 bytes are 2.18 times apart and 744 bytes apart, and the floor is 4 KB.
    expect_growth("growth-of-size-under-the-floor", tool("squared-size-under-the-floor", 0.0, module_info_size=1, grows={"size": 2}), 0, "629 bytes, 1373 bytes, 2.18")
    expect_growth("growth-of-code-with-the-types", tool("linear-code", 0.0, grows={"code": 1}), 0, "within the limits")
    expect_growth("growth-of-code-with-their-cube", tool("cubic-code", 0.0, grows={"code": 3}), 1, "**code over the limit**")
    expect_growth("growth-of-two-measures", tool("cubic-size-and-code", 0.0, module_info_size=1, grows={"size": 3, "code": 3}), 2, "**size and code over the limit**")
    # A row's own limit replaces the general one for its measure alone: 3.24 times passes under 4 and fails under 3,
    # and the other measure is still held to 2.
    expect_growth("growth-within-the-rows-limit", tool("cubic-size-known", 0.0, module_info_size=1, grows={"size": 3}), 0, "(limit 4)", row_limits={"size": 4.0})
    expect_growth("growth-over-the-rows-limit", tool("cubic-size-worse", 0.0, module_info_size=1, grows={"size": 3}), 1, "**size over the limit**", row_limits={"size": 3.0})
    expect_growth("growth-of-another-measure-than-the-rows-limit", tool("cubic-code-beside-a-size-limit", 0.0, grows={"code": 3}), 1, "**code over the limit**", row_limits={"size": 4.0})
    # A row whose code grows on purpose judges the measures it lists "per code" per byte of that code and prints the ones
    # it lists as "listed" unjudged: time that grows with the cube beside code that does passes, and the same time beside
    # code that does not grow is over 2.
    per_code = {"per code": ("time",), "listed": {"code": "listed debt"}}
    expect_growth("growth-per-code-with-the-code", tool("cubic-time-and-code-per-code", 0.00001, grows={"time": 3, "code": 3}), 0, "(not judged: listed debt)", row_limits=per_code)
    expect_growth("growth-per-code-faster-than-the-code", tool("cubic-time-constant-code-per-code", 0.00001, grows={"time": 3}), 1, "**time over the limit**", row_limits=per_code)
    expect_growth("growth-refused", tool("growth-refuses", 0.0, refuses=True), 1, "**failed**")
    expect_growth("growth-never-ends", tool("never-ends", 30.0), 1, "**failed**", time_limit=1)

    def expect_growth_under_plugin(name, head, expected_failures, expected_row, time_limit=GROWTH_TIME_LIMIT_SECONDS):
        rows, found = grow(head, f"{directory}/{name}", {"P": (shape_p, (4, 7), {}, lambda layers: "App")}, 3, 2.0, time_limit=time_limit)
        if len(found) != expected_failures or expected_row not in rows[0]:
            failures.append(f"{name}: expected {expected_failures} failure(s) and a growth row with {expected_row!r}, got {found} and {rows}")

    # As the SwiftPM plugin generates, `App` alone is generated, from its own two types and `Feature`'s, 27 at 4
    # layers and 45 at 7, 1.67 times as many: their cube is 4.63 times. A module writes no `.safedi` file, and its
    # code is every file of its output directory.
    expect_growth_under_plugin("growth-under-the-plugin-none", fast, 0, "| P | 4 and 7 |")
    expect_growth_under_plugin("growth-under-the-plugin-of-time-with-the-types", tool("linear-time-under-the-plugin", 0.005, grows={"time": 1}), 0, "within the limits")
    expect_growth_under_plugin("growth-under-the-plugin-of-time-with-their-cube", tool("cubic-time-under-the-plugin", 0.00001, grows={"time": 3}), 1, "**time over the limit**")
    expect_growth_under_plugin("growth-under-the-plugin-of-size", tool("cubic-size-under-the-plugin", 0.0, module_info_size=1, grows={"size": 3}), 0, "| 0 bytes, 0 bytes, 1.00 |")
    expect_growth_under_plugin("growth-under-the-plugin-of-code-with-the-types", tool("linear-code-under-the-plugin", 0.0, grows={"code": 1}), 0, "| 702 bytes, 1170 bytes, 1.67 |")
    expect_growth_under_plugin("growth-under-the-plugin-of-code-with-their-cube", tool("cubic-code-under-the-plugin", 0.0, grows={"code": 3}), 1, "**code over the limit**")
    expect_growth_under_plugin("growth-under-the-plugin-scan-refused", tool("scan-refuses", 0.0, refuses=True), 1, "**failed**")
    expect_growth_under_plugin("growth-under-the-plugin-never-ends", tool("never-ends-under-the-plugin", 30.0), 1, "**failed**", time_limit=1)
    # A wall time over its limit is a `Timing`, against the base and in a growth row alike, and nothing else is: a
    # report told to list those apart returns only the other findings, which still fail the check.
    _, _, found = compare(fast, tool("slower-and-more-memory", 0.2, allocates=64 * 1024 * 1024), f"{directory}/reported-against-the-base", ["E16-seam"], 3, 2.0, 1.3, 2.0, large_memory_shapes=frozenset(), one_arena_only_shapes=frozenset(), one_arena_shapes=frozenset())
    _, growth_found = grow(tool("cubic-time-and-code", 0.00001, grows={"time": 3, "code": 3}), f"{directory}/reported-growth", {"P": (shape_p, 4, {})}, 3, 2.0)
    kinds = [[isinstance(finding, Timing) for finding in findings] for findings in (found, growth_found)]
    refused = compare(fast, tool("refuses-and-is-no-measure", 0.01, refuses=True), f"{directory}/refused-is-no-measure", ["E16-seam"], 3, 2.0, 1.3, 2.0, large_memory_shapes=frozenset(), one_arena_only_shapes=frozenset(), one_arena_shapes=frozenset())[2]
    if not all(isinstance(finding, Measure) for finding in found + growth_found) or len(refused) != 1 or isinstance(refused[0], Measure):
        failures.append(f"every finding over a limit is a measure and a shape the head tool refuses is none, but {found}, {growth_found} and {refused} gave {[type(finding).__name__ for finding in found + growth_found + refused]}")
    if kinds != [[True, False], [True, False]] or isinstance(found[0], GrowthTiming) or not isinstance(growth_found[0], GrowthTiming):
        failures.append(f"a slower head that needs more memory, and a row whose time and code grow, gave {found} and {growth_found}, whose wall times are {kinds}")
    for name, reported, expected, lines in (("all-fail", lambda finding: False, 4, ["head against base: 4 failure(s).**"]),
                                            ("times-reported", lambda finding: isinstance(finding, Timing), 2, ["head against base: 2 failure(s), and 2 finding(s) reported and not failed.**", "Reported and not failed:"]),
                                            ("measures-reported", lambda finding: isinstance(finding, Measure), 0, ["head against base: 0 failure(s), and 4 finding(s) reported and not failed.**"]),
                                            ("all-reported", lambda finding: True, 0, ["head against base: 0 failure(s), and 4 finding(s) reported and not failed.**"])):
        failing = report([], [], found + growth_found, 3, 2.0, 1.3, 2.0, f"{directory}/summary-{name}.md", reported=reported)
        with open(f"{directory}/summary-{name}.md") as handle:
            text = handle.read()
        if len(failing) != expected or any(reported(finding) for finding in failing) or not all(line in text for line in lines):
            failures.append(f"report {name}: of two wall times and two other findings it returned {failing} and wrote {text!r}")
    # Instructions, counted by a stand-in for callgrind that runs the tool, writes the number of types its input
    # declares to a power as its total, and then, as the tool under the shim does, never ends: the count is read and
    # the stand-in stopped. A count that grows with the types passes, with their cube fails at the default limit and
    # passes a row's own, a row's "time" limit stands in for one, and a counter that writes no total fails the row.
    def counter(name, power, hangs=True, writes=True):
        path = f"{directory}/tools/{name}"
        write(path, STAND_IN_COUNTER.format(power=power, hangs=hangs, writes=writes))
        os.chmod(path, 0o755)
        return [path]

    def expect_instructions(name, command, expected_failures, expected_row, row_limits={}, under_plugin=False):
        row = (shape_p, (4, 7), row_limits, lambda layers: "App") if under_plugin else (shape_p, 4, row_limits)
        rows, found = count_instructions(fast, f"{directory}/{name}", {"P": row}, 2.0, command=command, jobs=2)
        if len(found) != expected_failures or expected_row not in rows[0]:
            failures.append(f"{name}: expected {expected_failures} failure(s) and a row with {expected_row!r}, got {found} and {rows}")

    linear, cubic = counter("counts-the-types", 1), counter("counts-their-cube", 3)
    expect_instructions("instructions-with-the-types", linear, 0, "within the limit")
    expect_instructions("instructions-with-their-cube", cubic, 1, "**over the limit**")
    expect_instructions("instructions-within-the-rows-limit", cubic, 0, "(limit 9)", row_limits={"instructions": 9.0, "time": 2.0})
    expect_instructions("instructions-within-the-rows-time-limit", cubic, 0, "(limit 9)", row_limits={"time": 9.0})
    expect_instructions("instructions-over-the-rows-limit", cubic, 1, "**over the limit**", row_limits={"instructions": 3.0, "time": 9.0})
    expect_instructions("instructions-of-a-counter-that-ends", counter("counts-and-ends", 3, hangs=False), 1, "**over the limit**")
    expect_instructions("instructions-not-counted", counter("counts-nothing", 1, hangs=False, writes=False), 1, "| not counted | | | **failed** |")
    expect_instructions("instructions-of-a-tool-that-refuses", linear + ["--refuse"], 1, "| not counted | | | **failed** |")
    expect_instructions("instructions-under-the-plugin", cubic, 1, "| P | 4 and 7 |", under_plugin=True)
    # Per byte of code: a cubic count beside code that grows with the cube passes, and beside constant code fails.
    def expect_instructions_per_code(name, head, expected_failures, expected_row):
        rows, found = count_instructions(head, f"{directory}/{name}", {"P": (shape_p, 4, {"per code": ("instructions",)})}, 2.0, command=cubic, jobs=2)
        if len(found) != expected_failures or expected_row not in rows[0]:
            failures.append(f"{name}: expected {expected_failures} failure(s) and a row with {expected_row!r}, got {found} and {rows}")

    expect_instructions_per_code("instructions-per-code-with-the-code", tool("cubic-code-counted", 0.0, grows={"code": 3}), 0, "1.00 per byte of code")
    expect_instructions_per_code("instructions-per-code-of-constant-code", fast, 1, "**over the limit**")
    # A row over its limit is a measure, which `--report-measures` lists apart and does not fail; a row that was not
    # counted is no measure and fails either way.
    for name, command, expected_measures in (("instruction-measure", cubic, 1), ("instruction-refusal", linear + ["--refuse"], 0)):
        rows, found = count_instructions(fast, f"{directory}/{name}", {"P": (shape_p, 4, {})}, 2.0, command=command, jobs=2)
        write(f"{directory}/{name}.md", "")
        failing = report_instructions(rows, found, f"{directory}/{name}.md", reported=lambda failure: isinstance(failure, Measure))
        with open(f"{directory}/{name}.md") as handle:
            text = handle.read()
        if sum(isinstance(finding, Measure) for finding in found) != expected_measures or len(failing) != 1 - expected_measures or ("reported and not failed" in text) != bool(expected_measures):
            failures.append(f"report {name}: of {found} it failed {failing} and wrote {text!r}")
    for row, parts in GROWTH_ROWS.items():
        build, (fewer, more), row_limits, timed_module = row_parts(parts)
        measure_names = {"time", "memory", "size", "code", "instructions"}
        if not set(row_limits) <= measure_names | {"per code", "listed"} or not set(row_limits.get("per code", ())) <= measure_names or not set(row_limits.get("listed", {})) <= measure_names:
            failures.append(f"growth row {row} limits {sorted(row_limits)}, which are not all measures")
        for module, dependencies, _ in build(fewer):
            if not all(dependency in [earlier for earlier, _, _ in build(fewer)] for dependency in dependencies):
                failures.append(f"growth row {row}: module {module} depends on a module the shape does not have")
        if sum(len(source) for _, _, source in build(more)) <= sum(len(source) for _, _, source in build(fewer)):
            failures.append(f"growth row {row}: the shape is no larger at {more} layers than at {fewer}")
        for layers in (fewer, more):
            if timed_module and timed_module(layers) not in [module for module, _, _ in build(layers)]:
                failures.append(f"growth row {row}: at {layers} layers the shape has no module {timed_module(layers)} to generate as the SwiftPM plugin does")
    # The lifelike chain's row times `F4` of five features and `F9` of ten as one chain's modules at two heights.
    if shape_lifelike_chain(10)[:6] != shape_lifelike_chain(5)[:6]:
        failures.append("the lifelike chain of ten features does not start with the modules of the chain of five")
    for shape, accepted in ACCEPTED_MODULE_INFO_BYTES.items():
        if shape not in SHAPES or not set(accepted) <= {name for name, _, _ in SHAPES[shape]()}:
            failures.append(f"the accepted sizes name {shape} {sorted(accepted)}, which are not a shape and its modules")
    if not set(CODE_CEILINGS) <= set(SHAPES):
        failures.append(f"the code ceilings name {sorted(set(CODE_CEILINGS) - set(SHAPES))}, which are not shapes")
    if not LARGE_MEMORY_SHAPES <= set(SHAPES):
        failures.append(f"the large shapes name {sorted(LARGE_MEMORY_SHAPES - set(SHAPES))}, which are not shapes")
    if not ONE_ARENA_ONLY_SHAPES <= set(SHAPES):
        failures.append(f"the shapes judged with one arena alone name {sorted(ONE_ARENA_ONLY_SHAPES - set(SHAPES))}, which are not shapes")
    if SHAPES["S12-mocks"]() != SHAPES["S12-mocks"]():
        failures.append("S12-mocks: two builds of the shape differ, so its seed does not decide it")
    for name, build in SHAPES.items():
        modules = build()
        seen = set()
        for module, dependencies, _ in modules:
            if not set(dependencies) <= seen:
                failures.append(f"{name}: module {module} is listed before a module it depends on")
            seen.add(module)
    # A measurement after a large generated file was read: the file must not have become this process's footprint,
    # which a child's peak memory starts at.
    footprint = f"{directory}/footprint"
    large = shape_e(4, seam=False)
    for name, _, _ in large:
        os.makedirs(f"{footprint}/output", exist_ok=True)
        with open(f"{footprint}/output/{name}.generated.swift", "w") as handle:
            for _ in range(4000):
                handle.write("// a line of generated code\n" * 1000)
    lengths = [length for length, _ in generated_code(large, f"{footprint}/output")]
    for name, _, source in large:
        write(f"{footprint}/sources/{name}/Types.swift", source)
    _, _, peak = generate(tool("footprint", sleep=0), large, f"{footprint}/sources", f"{footprint}/output")
    if lengths != [len("// a line of generated code\n") * 4_000_000] * len(large) or peak > 64 * 1024 * 1024:
        failures.append(f"reading {lengths} characters of generated code left a later run's peak at {megabytes(peak)}")
    # A child of a known size, measured while this process is several times larger: the peak is the child's own, a
    # stand-in that allocates 20 MB on top of its interpreter, not this process's size when it started the child.
    ballast = bytearray(b"x") * (256 * 1024 * 1024)
    _, _, peak = generate(tool("known-size", sleep=0, allocates=20 * 1024 * 1024), large, f"{footprint}/sources", f"{directory}/known-size")
    del ballast
    if not 20 * 1024 * 1024 <= peak <= 48 * 1024 * 1024:
        failures.append(f"a child that allocates 20 MB, started from a process holding 256 MB, measured {megabytes(peak)}")
    for failure in failures:
        print(f"self-test failed: {failure}")
    print("self-test " + ("failed" if failures else "passed"))
    return 1 if failures else 0


def same_file(first, second):
    """Whether two files hold the same bytes."""
    def digest(path):
        value = hashlib.sha256()
        with open(path, "rb") as handle:
            for chunk in iter(lambda: handle.read(1 << 20), b""):
                value.update(chunk)
        return value.digest()
    return os.path.getsize(first) == os.path.getsize(second) and digest(first) == digest(second)


SAME_TOOL_ROW = "| every shape | 0 | | | | | | | | not compared: the head tool is the base tool |"


def main(arguments):
    runs = 5
    limit = 2.0
    memory_limit = 1.3
    large_memory_limit = 1.1
    large_memory_runs = LARGE_MEMORY_RUNS
    size_limit = 2.0
    shapes = list(SHAPES)
    growth = list(GROWTH_ROWS)
    growth_runs = GROWTH_RUNS
    growth_limit = 2.0
    summary = None
    same_sources = False
    report_time = False
    report_growth_time = False
    report_measures = False
    report_only = False
    growth_instructions = False
    base_name = "base"
    positional = []
    self_testing = False
    while arguments:
        argument = arguments.pop(0)
        if argument == "--self-test":
            self_testing = True
        elif argument == "--same-sources":
            same_sources = True
        elif argument == "--report-time":
            report_time = True
        elif argument == "--report-growth-time":
            report_growth_time = True
        elif argument == "--report-measures":
            report_measures = True
        elif argument == "--report-only":
            report_only = True
        elif argument == "--growth-instructions":
            growth_instructions = True
        elif argument in ("--runs", "--large-memory-runs", "--limit", "--memory-limit", "--large-memory-limit", "--size-limit", "--shapes", "--growth", "--growth-runs", "--growth-limit", "--summary", "--base-name") and arguments:
            value = arguments.pop(0)
            if argument == "--runs":
                runs = int(value)
            elif argument == "--large-memory-runs":
                large_memory_runs = int(value)
            elif argument == "--limit":
                limit = float(value)
            elif argument == "--memory-limit":
                memory_limit = float(value)
            elif argument == "--large-memory-limit":
                large_memory_limit = float(value)
            elif argument == "--size-limit":
                size_limit = float(value)
            elif argument == "--shapes":
                shapes = [shape for shape in value.split(",") if shape != "none"]
            elif argument == "--growth":
                growth = [row for row in value.split(",") if row != "none"]
            elif argument == "--growth-runs":
                growth_runs = int(value)
            elif argument == "--growth-limit":
                growth_limit = float(value)
            elif argument == "--base-name":
                base_name = value
            else:
                summary = value
        else:
            positional.append(argument)
    unknown = [shape for shape in shapes if shape not in SHAPES]
    unknown_growth = [row for row in growth if row not in GROWTH_ROWS]
    if len(positional) != (1 if self_testing else 2 if growth_instructions else 3) or unknown or unknown_growth or runs < 1 or growth_runs < 1:
        print(__doc__.split("\n\n")[0] + (f"\nunknown shape(s): {', '.join(unknown)}; the shapes are {', '.join(SHAPES)}" if unknown else "") + (f"\nunknown growth row(s): {', '.join(unknown_growth)}; the rows are {', '.join(GROWTH_ROWS)}" if unknown_growth else ""), file=sys.stderr)
        return 2
    directory = os.path.abspath(positional[-1])
    if os.path.exists(directory):
        print(f"{directory} exists; the check writes a new directory", file=sys.stderr)
        return 2
    if self_testing:
        return self_test(directory)
    elif growth_instructions:
        try:
            shim = build_shim(directory)
        except Failure as failure:
            print(failure, file=sys.stderr)
            return 2
        instruction_rows, failures = count_instructions(os.path.abspath(positional[0]), directory, {row: GROWTH_ROWS[row] for row in growth}, growth_limit, shim=shim)
        return 1 if report_instructions(instruction_rows, failures, summary, reported=lambda failure: report_measures and isinstance(failure, Measure)) else 0
    else:
        # A head tool that is the base tool, byte for byte or by its sources (`--same-sources`, which the caller passes
        # when no file the tool is built from differs between the two commits), has nothing to compare with the base:
        # the two differ only by the noise of the measurement, which is all such a comparison can fail on.
        if same_sources or same_file(positional[0], positional[1]):
            print("The head tool is the base tool" + (" (the caller says their sources are the same)" if same_sources else ", byte for byte") + ": the comparison with the base is skipped. The growth rows, which measure the head tool alone, still run.", flush=True)
            rows, size_rows, failures = [SAME_TOOL_ROW], [], []
        else:
            rows, size_rows, failures = compare(os.path.abspath(positional[0]), os.path.abspath(positional[1]), directory, shapes, runs, limit, memory_limit, size_limit, large_memory_limit, large_memory_runs=large_memory_runs)
        growth_rows, growth_failures = grow(os.path.abspath(positional[1]), directory, {row: GROWTH_ROWS[row] for row in growth}, growth_runs, growth_limit)
        failures += growth_failures
        failing = report(rows, size_rows, failures, runs, limit, memory_limit, size_limit, summary, large_memory_limit, large_memory_runs, growth_rows, growth_runs, growth_limit,
                         reported=lambda failure: report_only or (report_measures and isinstance(failure, Measure)) or (report_growth_time if isinstance(failure, GrowthTiming) else report_time and isinstance(failure, Timing)), base=base_name)
        return 1 if failing else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
