#!/usr/bin/env python3
"""Self-test of node-records-mock-approved-differences.py: for each rewrite that restructures text (entries 4 where the walk states the type, 48's annotation of a child bound first from mock()'s value, 5 bound at another point of mock(), 11 with a function the walk names apart by the type it builds, 13, 16 with a
loop at two levels, with a member's call written on three lines, with a member only another member calls, with a member that takes the places a mock’s cycles entered, with its level’s argument named apart and with two loops at one level, 19, 20 in its four forms, with a loop member’s `_received` function, with two mocks in one file, with the places a combined file declares at its scope and with the places alone in a module's file, which the walk declares or not, 21, 23, 30 with a public mock call's guard line and with a loop of the level's functions, which the walk declares together, 36, 41 with each family's
function, with one family, and read per mock where two mocks each declare a function of one name, 48 with a hand-written mock's construction function, 49 with the walk taking the instance as optional, 50, 57, 13 where a cycle closes on the copy
that was handed nil, 63 with its nil argument and a parameter its binding hides, 65 with a fill body each of two places writes in place and with one that reads a builder `mock()` takes, 68 with a function whose block binds the label it takes, typed or built as the parameter's type, 23 read the other way (a local the records bind before a @Sendable function), 35 with a call that hands a wrapper made of its value, 70 with a name handed to an optional parameter as the walk hands it, 73 with a deferred read in a function handed a Sendable `__safeDI_Entered`, 8 where a flat parameter of the binding’s name and stated type comes first, 42 in a mock (a parameter or a block’s `let` handed on by its label), 20 where mock() declares its places after the functions that enter them, 71 with an override read from a configuration made afresh, 77 with a shared row handed to an erased instantiator, 11 into caller (a function entry 11 names like another moved into its one caller), and 1+2's reading of every call against the signature of the function it calls), one real pair the rewrite makes equal,
and hand edits of the records' text after each of which the pair
must differ, and pairs that must differ as they are (an override read in place, in a function handed to a wrapper, of a configuration that is not Sendable; read so in
a function the records build in Sendable places, it is approved: 23-sendable-places, the root both actor-on-cycle tests of SafeDIToolNodeRecordsMockActorTests lay out). Prints one line per case and exits 1 when a pair is not equal before an edit or still equal after one.

  node-records-mock-approved-differences-self-test.py
"""
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.path.join(HERE, 'node-records-mock-approved-differences.py')
FIXTURES = os.path.join(HERE, 'node-records-mock-approved-differences-fixtures')


def once(old, new):
    def edit(text):
        if text.count(old) < 1:
            raise SystemExit('the fixture no longer holds: ' + old)
        return text.replace(old, new, 1)
    return edit


def every(*pairs):
    """replaces every occurrence of each old text, each of which the fixture must hold"""
    def edit(text):
        for old, new in pairs:
            if text.count(old) < 1:
                raise SystemExit('the fixture no longer holds: ' + old)
            text = text.replace(old, new)
        return text
    return edit


def moved(line, after):
    """moves the one line `line` to just after the one line `after`"""
    def edit(text):
        if text.count(line) != 1 or text.count(after) != 1:
            raise SystemExit('the fixture no longer holds one of each: ' + line)
        text = text.replace(line, '', 1)
        return text.replace(after, after + line, 1)
    return edit


def swapped(first, second):
    def edit(text):
        if text.count(first) != 1 or text.count(second) != 1:
            raise SystemExit('the fixture no longer holds one of each: ' + first)
        return text.replace(first, '\0').replace(second, first).replace('\0', second)
    return edit


def last_two_swapped(first, second):
    """swaps the last occurrence of first with the last occurrence of second, which follows it"""
    def edit(text):
        a = text.rfind(first)
        b = text.rfind(second)
        if a < 0 or b != a + len(first):
            raise SystemExit('the fixture no longer holds the two in a row: ' + first)
        return text[:a] + second + first + text[b + len(second):]
    return edit


def last(old, new):
    """the last occurrence of one text replaced"""
    def edit(text):
        if old not in text:
            raise SystemExit('the fixture no longer holds: ' + old)
        position = text.rindex(old)
        return text[:position] + new + text[position + len(old):]
    return edit


def bound_again_in(function, line):
    """a line written first in the body of each function of one name"""
    import re
    def edit(text):
        pattern = re.compile(r'^( +)(func ' + re.escape(function) + r'\(.*\{)$', re.M)
        if not pattern.search(text):
            raise SystemExit('the fixture no longer holds: ' + function)
        return pattern.sub(lambda found: found.group(1) + found.group(2) + '\n' + found.group(1) + '    ' + line, text)
    return edit


def closure_parameter_rebinds(text):
    """fixture 35 with the type between binding its wrapper under another name and the closing call written in a
    closure whose parameter has the label; the walk's function captures the label (no parameter), so the two
    texts are the same once the records' argument is dropped as a capture, which is what must be refused"""
    def all_of(text, *pairs):
        for old, new in pairs:
            text = once(old, new)(text)
        return text
    if 'final class __safeDI_Place' in text:  # the records' text
        return all_of(text,
            ('            let session = LazilyInstantiated<Session> {\n                __safeDI_session(safeDIOverrides: __safeDI_entered.configuration.session)',
             '            let own = LazilyInstantiated<Session> {\n                __safeDI_session(safeDIOverrides: __safeDI_entered.configuration.session)'),
            ('            let t3Builder = Instantiator<T3> {\n                __safeDI_t3Builder(session: session, __safeDI_entered: __safeDI_entered.entering(0, T3.SafeDIMockConfiguration()))',
             '            let t3Builder = Instantiator<T3> { session in\n                __safeDI_t3Builder(session: session, __safeDI_entered: __safeDI_entered.entering(0, T3.SafeDIMockConfiguration()))'),
            ('{ safeDIBuilder(session, t3Builder) } else { T0(session: session, t3Builder: t3Builder) }', '{ safeDIBuilder(own, t3Builder) } else { T0(session: own, t3Builder: t3Builder) }'))
    return all_of(text,
        ('        func __safeDI_t3Builder(session: Session) -> T3 {', '        func __safeDI_t3Builder() -> T3 {'),
        ('                func __safeDI_session() -> Session {', '                func __safeDI_own() -> Session {'),
        ('                let session = LazilyInstantiated<Session>(__safeDI_session)', '                let own = LazilyInstantiated<Session>(__safeDI_own)'),
        ('                let t3Builder = Instantiator<T3> {\n                    __safeDI_t3Builder(session: session.instance)\n                }', '                let t3Builder = Instantiator<T3> { session in\n                    __safeDI_t3Builder()\n                }'),
        ('{ safeDIBuilder(session, t3Builder) } else { T0(session: session, t3Builder: t3Builder) }', '{ safeDIBuilder(own, t3Builder) } else { T0(session: own, t3Builder: t3Builder) }'),
        ('{ safeDIBuilder(session, t0Builder) } else { T3(session: session, t0Builder: t0Builder) }', '{ safeDIBuilder(session.instance, t0Builder) } else { T3(session: session.instance, t0Builder: t0Builder) }'),
        ('        let t3Builder = Instantiator<T3> {\n            __safeDI_t3Builder(session: session.instance)\n        }', '        let t3Builder = Instantiator<T3>(__safeDI_t3Builder)'))


def guard_line_of_first_mock(text):
    """the first guard line a mock()'s own level holds, with its line break"""
    import re
    found = re.search(r'^        _ = Screen\.__safeDI_Screen_mock_\w+\.self //.*\n', text, re.M)
    if not found:
        raise SystemExit('the fixture no longer holds a guard line at the level of mock()')
    return found.group(0)


def guard_left_behind(text):
    """fixture 30-guard with the function that calls the public mock declared at mock()'s level, as the records
    declare it, and its guard line where the walk writes it: in the function the walk nests the caller in"""
    guard = guard_line_of_first_mock(text)
    text = once(guard, '')(text)
    session = '            let session = if let safeDIBuilder = __safeDI_middleBuilder__overrides.session { safeDIBuilder() } else { Session() }\n'
    return once(session, session + '    ' + guard)(text)


def guard_moved_without_function(text):
    """fixture 30-guard with the guard line at mock()'s level, as the records write it, and the function that
    calls the public mock nested and plain, as the walk writes it"""
    guard = guard_line_of_first_mock(text)
    return once(
        guard
        + '        @Sendable nonisolated func __safeDI_screenBuilder(session: Session?) -> Screen {\n'
        + '            Screen.__safeDI_mock(session: session, safeDIOverrides: __safeDI_middleBuilder__overrides.screenBuilder?() ?? .init())\n'
        + '        }\n'
        + '        @Sendable nonisolated func __safeDI_middleBuilder() -> Middle {\n'
        + '            let session = if let safeDIBuilder = __safeDI_middleBuilder__overrides.session { safeDIBuilder() } else { Session() }\n'
        + '            let screenBuilder = Instantiator<Screen> {\n'
        + '                __safeDI_screenBuilder(session: session)\n'
        + '            }\n',
        guard
        + '        @Sendable nonisolated func __safeDI_middleBuilder() -> Middle {\n'
        + '            let session = if let safeDIBuilder = __safeDI_middleBuilder__overrides.session { safeDIBuilder() } else { Session() }\n'
        + '            func __safeDI_screenBuilder() -> Screen {\n'
        + '                Screen.__safeDI_mock(session: session, safeDIOverrides: __safeDI_middleBuilder__overrides.screenBuilder?() ?? .init())\n'
        + '            }\n'
        + '            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)\n')(text)


def value_not_constructed(text):
    """the value the mocked type's own re-entry builds its constant with, in either text, read through a static method"""
    for old, new in (('let service = LiveApi()', 'let service = LiveApi.make()'),
                     ('configuration.service { safeDIBuilder() } else { LiveApi() }', 'configuration.service { safeDIBuilder() } else { LiveApi.make() }')):
        if old in text:
            position = text.rindex(old)
            return text[:position] + new + text[position + len(old):]
    raise SystemExit('the fixture no longer holds the re-entry’s constant')


def last_of(old, new):
    """replaces the last occurrence of `old`"""
    def edit(text):
        if text.count(old) < 1:
            raise SystemExit('the fixture no longer holds: ' + old)
        head, _, tail = text.rpartition(old)
        return head + new + tail
    return edit


def everywhere(old, new):
    def edit(text):
        if text.count(old) < 1:
            raise SystemExit('the fixture no longer holds: ' + old)
        return text.replace(old, new)
    return edit


def each_everywhere(*pairs):
    """everywhere() for each pair, in order"""
    def edit(text):
        for old, new in pairs:
            text = everywhere(old, new)(text)
        return text
    return edit


def rebinds_overrides_local_in_reader(text):
    """entry 23 read the other way: the reader's function of the fixture binds `__safeDI_nestOuterBuilder__overrides`
    again before the statement that builds the reader, in the records' text and in the walk's"""
    for statement in ('if let safeDIBuilder = safeDIOverrides { safeDIBuilder(nestLabel) }',
                      'if let safeDIBuilder = __safeDI_nestOuterBuilder__overrides.nestReaderBuilder { safeDIBuilder(nestLabel) }'):
        at = text.find(statement)
        if at < 0:
            continue
        line_start = text.rfind('\n', 0, at) + 1
        indentation = text[line_start:at]
        return text[:line_start] + indentation + 'let __safeDI_nestOuterBuilder__overrides = S3225_NestOuter.SafeDIMockConfiguration()\n' + text[line_start:]
    raise SystemExit('the fixture no longer holds the reader’s statement')


CASES = [
    # entry 1+2 within a hoisted function: an override-taking function a hoisted function declares, written where the
    # walk nests it with the overrides its call hands
    ('1+2-nested', 'a function a hoisted function declares is handed another function’s override',
     last('__safeDI_x0(safeDIOverrides: __safeDI_x0__safeDIBuilder)', '__safeDI_x0(safeDIOverrides: __safeDI_r0__safeDIBuilder)')),
    # a copy 1+2 names for its binding never takes the name of another function it moves (corpus seed 47770, the
    # records' order that names the shared function after its first place): the line, scanned again, would read the
    # copy's call as a call of mock()'s own `@Sendable` `__safeDI_m0`
    ('1+2-copy-name', 'the function the copy is made of builds another value',
     once('        func __safeDI_m0Builder(safeDIOverrides: M0.SafeDIMockConfiguration) -> M0 {\n            let r1 = if let safeDIBuilder = safeDIOverrides.r1 { safeDIBuilder(x0) } else { R1(x0: x0) }\n            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(r1) } else { M0(r1: r1) }\n        }\n        func __safeDI_m1(',
          '        func __safeDI_m0Builder(safeDIOverrides: M0.SafeDIMockConfiguration) -> M0 {\n            let r1 = if let safeDIBuilder = safeDIOverrides.r1 { safeDIBuilder(x0) } else { R1(x0: nil) }\n            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(r1) } else { M0(r1: r1) }\n        }\n        func __safeDI_m1(')),
    ('1+2-copy-name', 'mock()’s own function of the name builds another value',
     once('            let r1 = if let safeDIBuilder = __safeDI_m0__overrides.r1 { safeDIBuilder(x0) } else { R1(x0: x0) }\n            return if let safeDIBuilder = __safeDI_m0__overrides.safeDIBuilder { safeDIBuilder(r1) } else { M0(r1: r1) }\n        }\n        let m0 = SendableLazilyInstantiated<M0>(__safeDI_m0)\n        return P2(',
          '            let r1 = if let safeDIBuilder = __safeDI_m0__overrides.r1 { safeDIBuilder(x0) } else { R1(x0: nil) }\n            return if let safeDIBuilder = __safeDI_m0__overrides.safeDIBuilder { safeDIBuilder(r1) } else { M0(r1: r1) }\n        }\n        let m0 = SendableLazilyInstantiated<M0>(__safeDI_m0)\n        return P2(')),
    ('1+2-copy-name', 'the copy is handed another override',
     once('let m0: M0 = __safeDI_m0Builder(safeDIOverrides: safeDIOverrides.m0)', 'let m0: M0 = __safeDI_m0Builder(safeDIOverrides: safeDIOverrides.r0Builder)')),
    # every function 1+2 moves: a name its body reads that a scope between binds again is another binding
    ('1+2-capture', 'a hoisted function no longer takes a value an enclosing copy binds again, and reads the root’s',
     lambda text: once('func __safeDI_t4Builder(session: Session?, __safeDI_entered:', 'func __safeDI_t4Builder(__safeDI_entered:')(
         once('__safeDI_t4Builder(session: session, __safeDI_entered:', '__safeDI_t4Builder(__safeDI_entered:')(text))),
    # entry 39 read without claims: a home declared in each mock that calls it, then placed by 1+2
    ('39-homes', 'a home builds another value than the walk’s function',
     last('S1(x0: x0)', 'S1(x0: X0())')),
    ('39-homes', 'a mock hands a home another value than the walk’s function captures',
     once('R1.__safeDI_mockBuilder(x0: x0, safeDIOverrides: safeDIOverrides.r1)', 'R1.__safeDI_mockBuilder(x0: X0(), safeDIOverrides: safeDIOverrides.r1)')),
    # a cycle's function whose parameter the walk declares optional and the records do not: every call keeps its value
    ('20-optional', 'the walk’s call that closes the cycle beneath the second parent hands nil',
     once('                        __safeDI_t3Builder(lazyT2: lazyT2)\n                    }\n                    let t2Alias', '                        __safeDI_t3Builder(lazyT2: nil)\n                    }\n                    let t2Alias'), 'walk'),
    ('20-optional', 'the records’ call beneath the second parent hands another value',
     once('__safeDI_t3Builder(lazyT2: lazyT2, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.t3Builder', '__safeDI_t3Builder(lazyT2: LazilyInstantiated<A4640_T2> { A4640_T2.customMock() }, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.t3Builder')),
    # (handing `__safeDI_entered` itself there is no difference: inside `__safeDI_t3Builder` the top place is always
    # slot 0's, so `entering(0, …)` returns that place and its configuration, which is `__safeDI_entered` again)
    ('20-optional', 'a call on the cycle enters a new place with a fresh configuration in place of its own',
     once('__safeDI_t3Builder(lazyT2: lazyT2, __safeDI_entered: __safeDI_entered.entering(0, Z4640_T3.SafeDIMockConfiguration(), nearestOfType: true))', '__safeDI_t3Builder(lazyT2: lazyT2, __safeDI_entered: __safeDI_entered.entering(3, Z4640_T3.SafeDIMockConfiguration()))')),
    # a function the records declare at mock()'s level, handed no places, called beneath a place: it runs beneath none
    ('20-placeless', 'a function handed no places enters its own place with a fresh configuration in place of its override',
     once('enteringNearest(safeDIOverrides.anyT4Builder)', 'enteringNearest(S327_T5.SafeDIMockConfiguration())')),
    ('20-placeless', 'the walk’s copy beneath the first place reads an override of another path',
     once('safeDIOverrides.t9Builder.anyT8Builder.anyT4Builder.safeDIBuilder { S327', 'safeDIOverrides.anyT8Builder.anyT4Builder.safeDIBuilder { S327'), 'walk'),
    # the home section a file ends with, which has no newline after its `#endif`
    ('39-homes-last', 'the last section’s home builds another value than the walk’s function',
     once('else { S1(x1: x1) }\n        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(s1) } else { R1(s1: s1) }\n    }\n}\n#endif', 'else { S1(x1: X1()) }\n        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(s1) } else { R1(s1: s1) }\n    }\n}\n#endif')),
    ('39-homes-last', 'a call of a home leaves out a parameter',
     last('R1.__safeDI_mockBuilder(x1: x1, safeDIOverrides: safeDIOverrides.r1)', 'R1.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.r1)')),
    ('39-homes-last', 'a mock’s call of its own type’s home leaves out a parameter',
     once('return R1.__safeDI_mockBuilder(x1: x1, safeDIOverrides: .init(s1: safeDIOverrides.s1))', 'return R1.__safeDI_mockBuilder(safeDIOverrides: .init(s1: safeDIOverrides.s1))')),
    ('39-homes-last', 'a home declares its value parameter of another type',
     once('static func __safeDI_mockBuilder(x1: X1, safeDIOverrides: R1.SafeDIMockConfiguration)', 'static func __safeDI_mockBuilder(x1: X0, safeDIOverrides: R1.SafeDIMockConfiguration)')),
    ('39-homes-last', 'a home declares its configuration parameter of another type',
     once('static func __safeDI_mockBuilder(x1: X1, safeDIOverrides: R1.SafeDIMockConfiguration)', 'static func __safeDI_mockBuilder(x1: X1, safeDIOverrides: M1.SafeDIMockConfiguration)')),
    ('39-own-home', 'a mock hands its own home another override for a field',
     once('r0: safeDIOverrides.r0, r1Builder', 'r0: safeDIOverrides.r1Builder, r1Builder')),
    ('39-own-home', 'a mock’s own home builds its type from another value',
     once('M1(r0: r0, r1Builder: r1Builder, m0Builder: m0Builder) }', 'M1(r0: R0(), r1Builder: r1Builder, m0Builder: m0Builder) }')),
    ('49-optional', 'the walk takes the instance in neither spelling the records’ wrapper names',
     once('func __safeDI_cycle8A(cycle3Tag: S209_CycleTag?)', 'func __safeDI_cycle8A(cycle3Tag: S209_CycleTag??)'), 'walk'),
    ('49-optional', 'the walk hands the cycle’s function no instance from the closing call',
     once('let cycle8A: S209_CycleA = __safeDI_cycle8A(cycle3Tag: cycle3Tag.instance)\n                return', 'let cycle8A: S209_CycleA = __safeDI_cycle8A(cycle3Tag: nil)\n                return'), 'walk'),
    ('20-received', 'the walk’s `_received` function calls the loop member with another value',
     once('        func __safeDI_screenBuilder_received() -> Screen {\n            __safeDI_screenBuilder(session: session)',
          '        func __safeDI_screenBuilder_received() -> Screen {\n            __safeDI_screenBuilder(session: Session())'), 'walk'),
    ('20-received', 'the walk’s `_received` function holds a statement beside its call',
     once('        func __safeDI_screenBuilder_received() -> Screen {\n',
          '        func __safeDI_screenBuilder_received() -> Screen {\n            _ = session\n'), 'walk'),
    ('20-received', 'both read the walk’s `_received` function again',
     once('        return Root(session: session, screenBuilder: screenBuilder)',
          '        return Root(session: session, screenBuilder: Instantiator<Screen>(__safeDI_screenBuilder_received))'), 'both'),
    ('20-received', 'the walk’s `_received` function returns another type than the builder builds',
     once('        func __safeDI_screenBuilder_received() -> Screen {', '        func __safeDI_screenBuilder_received() -> any Screen {'), 'walk'),
    ('65', 'one place’s body in place builds another value than the walk’s fill body',
     last_of('                    let api: any Api = Live()', '                    let api: any Api = Other.mock()')),
    ('65', 'the records write the fill body at one of the two places only',
     last_of('                    let api: any Api = Live()\n                    return api', '                    return Live()')),
    ('65', 'the fill body reads a name from around it, which in place reads another declaration',
     everywhere('let api: any Api = Live()', 'let api: any Api = Live(f: safeDIOverrides)'), 'both'),
    ('65', 'the walk calls the fill body from a function that writes more than the call',
     once('                    return __safeDI_fillBody_D559B1DD4A7F3625()\n', '                    _ = 0\n                    return __safeDI_fillBody_D559B1DD4A7F3625()\n'), 'walk'),
    ('65-builder', 'a function around the places declares the name of the builder `mock()` takes, which the body in place reads',
     once('        func __safeDI_panel() -> Panel {\n', '        func __safeDI_panel() -> Panel {\n            let gizmoBuilder: () -> any Gizmo = { OtherGizmo() }\n')),
    ('65-builder', 'the body reads a name `mock()` does not take',
     everywhere('gizmoBuilder()', 'gizmoMaker()'), 'both'),
    ('65-builder', 'the walk binds the builder’s name again before it declares the fill body',
     once('    ) -> Screen {\n', '    ) -> Screen {\n        let gizmoBuilder: () -> any Gizmo = { OtherGizmo() }\n'), 'walk'),
    ('5-placed', 'the binding moves past a read of its name',
     moved('        let tracker: (any Tracker)? = safeDIOverrides.tracker\n',
           after='        return Root(session: session, tracker: tracker, screen: screen)\n')),
    ('16-places', 'a member hands another member, which takes the places entered, another field of its level’s configuration',
     once('__safeDI_entered.entering(0, __safeDI_Root_loopConfiguration.aBuilder)',
          '__safeDI_entered.entering(0, __safeDI_Root_loopConfiguration.bBuilder)')),
    ('16-places', 'a member enters the other member’s place under another slot than the level does',
     once('__safeDI_entered.entering(0, __safeDI_Root_loopConfiguration.aBuilder)',
          '__safeDI_entered.entering(1, __safeDI_Root_loopConfiguration.aBuilder)')),
    ('16-places', 'the level hands a member that takes the places entered another level configuration',
     once('__safeDI_entered.entering(0, safeDIOverrides.aBuilder), __safeDI_Root_loopConfiguration: safeDIOverrides)',
          '__safeDI_entered.entering(0, safeDIOverrides.aBuilder), __safeDI_Root_loopConfiguration: SafeDIOverrides())')),
    ('16-named-apart', 'a member hands another member its own configuration under the wrong label, where the level’s argument is named apart',
     once('__safeDI_bBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration_.bBuilder,',
          '__safeDI_bBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration_.aBuilder,')),
    ('16-two-loops', 'a member of the plain loop hands another member the wrong field of its level’s configuration',
     once('__safeDI_dBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration.dBuilder,',
          '__safeDI_dBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration.cBuilder,')),
    ('16-two-loops', 'the walk declares both loops’ members before the first loop’s first member',
     moved('            let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)\n            let bBuilder = SendableInstantiator<B>(__safeDI_bBuilder)\n',
           after='                return if let safeDIBuilder = safeDIOverrides.holder.dBuilder { safeDIBuilder(cBuilder) } else { D(cBuilder: cBuilder) }\n            }\n'), 'walk'),
    ('48-annotation', 'the annotated binding also builds another value',
     once('else { Session.mock() }\n        let title', 'else { Session() }\n        let title')),
    ('48-annotation', 'the annotated binding reads another label first',
     once('let session: Session = if let session { session }', 'let session: Session = if let mainSession { mainSession }')),
    ('48-annotation', 'a binding not bound first from mock()’s value states its type',
     once('let title = Session.title', 'let title: String = Session.title')),
    ('48-annotation', 'the annotation goes on a binding whose value differs only in its optionality',
     once('let session: Session = if let session { session }', 'let session: Session? = if let session { session }')),
    ('48-annotation', 'the walk states another type than the records state',
     once('let session = if let session', 'let session: any SessionProtocol = if let session'), 'walk'),
    ('4-stated', 'a binding whose type the walk states leaves it out',
     once('let otherBuilder: Instantiator<A> = Instantiator<A> {', 'let otherBuilder = Instantiator<A> {')),
    ('16-unbound', 'a member’s function no longer takes the loop configuration that its body still reads (C1 11-30)',
     every(('func __safeDI_bBuilder(__safeDI_Root_loopConfiguration: SafeDIOverrides) -> B {', 'func __safeDI_bBuilder() -> B {'),
           ('__safeDI_bBuilder(__safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)', '__safeDI_bBuilder()'),
           ('__safeDI_bBuilder(__safeDI_Root_loopConfiguration: safeDIOverrides)', '__safeDI_bBuilder()'))),
    ('16', 'a member hands another member its own configuration under the wrong label',
     once('__safeDI_bBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration.bBuilder,',
          '__safeDI_bBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration.cBuilder,')),
    ('16', 'the level hands a member another level configuration',
     once('__safeDI_cBuilder(safeDIOverrides: safeDIOverrides.cBuilder, __safeDI_Holder_loopConfiguration: safeDIOverrides)',
          '__safeDI_cBuilder(safeDIOverrides: safeDIOverrides.cBuilder, __safeDI_Holder_loopConfiguration: safeDIOverrides.aBuilder)')),
    ('16', 'an override read of a configuration that is not fresh is dropped',
     once('return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(aBuilder) } else { C(aBuilder: aBuilder) }',
          'return C(aBuilder: aBuilder)')),
    ('16', 'two members’ bodies are swapped',
     swapped('return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(aBuilder, cBuilder) } else { B(aBuilder: aBuilder, cBuilder: cBuilder) }',
             'return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(aBuilder) } else { C(aBuilder: aBuilder) }')),
    ('20-two-mocks', 'the second mock of the file binds its places’ value twice',
     last('        let __safeDI_entered = __safeDI_Entered(configuration: ())',
          '        let __safeDI_entered = __safeDI_Entered(configuration: ())\n        let __safeDI_entered = __safeDI_Entered(configuration: ())')),
    ('20-combined', 'the places declared at the combined file’s scope are not the generator’s text',
     once('        let bit: UInt64 = 1 << UInt64(slot & 63)\n', '')),
    ('20-combined', 'the block the combined file’s places fill holds another line',
     once('#if DEBUG\nfinal class __safeDI_Made<Configuration> {', '#if DEBUG\nlet unrelated = 0\nfinal class __safeDI_Made<Configuration> {')),
    ('20-combined-last-block', 'the places declared at the end of the combined file’s last block are not the generator’s text',
     once('        let bit: UInt64 = 1 << UInt64(slot & 63)\n', '')),
    ('20-runtime-only', 'the places a module’s file declares in a block of their own are not the generator’s text',
     once('        let bit: UInt64 = 1 << UInt64(slot & 63)\n', '')),
    ('20-runtime-only', 'the block the places fill holds another line',
     once('#if DEBUG\nfinal class __safeDI_Made<Configuration> {', '#if DEBUG\nlet unrelated = 0\nfinal class __safeDI_Made<Configuration> {')),
    ('20-runtime-only-last-block', 'the places declared at the end of the file’s last block are not the generator’s text',
     once('        let bit: UInt64 = 1 << UInt64(slot & 63)\n', '')),
    ('20-runtime-both', 'the places the walk declares too are not the generator’s text in the records',
     once('        let bit: UInt64 = 1 << UInt64(slot & 63)\n', '')),
    ('20', 'a call hands another place’s configuration',
     once('__safeDI_roomBuilder(safeDIOverrides: safeDIOverrides.roomBuilder, __safeDI_entered: __safeDI_entered)',
          '__safeDI_roomBuilder(safeDIOverrides: safeDIOverrides.otherRoomBuilder, __safeDI_entered: __safeDI_entered)')),
    ('20', 'an override read of a configuration that is not fresh is dropped',
     once('return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(otherHomeBuilder) } else { Room(otherHomeBuilder: otherHomeBuilder) }',
          'return Room(otherHomeBuilder: otherHomeBuilder)')),
    ('20', 'a function no longer reads the nearest place of its type',
     once('.init(__safeDI_entered.__safeDI_nearest1?.configuration ?? safeDIOverrides, above: __safeDI_entered)',
          '.init(safeDIOverrides, above: __safeDI_entered)')),
    ('20', 'the nearest place is entered with another configuration',
     once('entering(__safeDI_nearest1: .init(safeDIOverrides, above: __safeDI_entered))',
          'entering(__safeDI_nearest1: .init(safeDIOverrides.roomBuilder, above: __safeDI_entered))')),
    ('20-places', 'a call that hands the places on hands another configuration',
     once('__safeDI_entered.passing(__safeDI_entered.configuration.porch)',
          '__safeDI_entered.passing(__safeDI_entered.configuration.roomBuilder)')),
    ('20-places', 'a call no longer asks for the nearest place of its type',
     once('__safeDI_entered.entering("otherHomeBuilder", Home.SafeDIMockConfiguration(), nearestOfType: true)',
          '__safeDI_entered.entering("otherHomeBuilder", Home.SafeDIMockConfiguration())')),
    ('20-places', 'the root’s call enters no nearest place',
     once('__safeDI_entered.enteringNearest(safeDIOverrides.homeBuilder)',
          '__safeDI_entered.passing(safeDIOverrides.homeBuilder)')),
    ('20-places', 'a call enters its place under another function’s slot',
     once('__safeDI_entered.entering("otherHomeBuilder", Home.SafeDIMockConfiguration(), nearestOfType: true)',
          '__safeDI_entered.entering("roomBuilder", Home.SafeDIMockConfiguration(), nearestOfType: true)')),
    ('20-places', 'a line of the places’ declaration is changed',
     once('if enteredSlot == slot { return .init(', 'if enteredSlot != slot { return .init(')),
    ('20-places', 'an override read of a configuration that is not fresh is dropped',
     once('return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(shedBuilder) } else { Porch(shedBuilder: shedBuilder) }',
          'return Porch(shedBuilder: shedBuilder)')),
    ('20-left-out', 'the call along the edge the configurations leave out no longer enters its place left out',
     once('__safeDI_entered.leavingOut.entering("alphaBuilder", Alpha.SafeDIMockConfiguration())',
          '__safeDI_entered.entering("alphaBuilder", Alpha.SafeDIMockConfiguration())')),
    ('20-left-out', 'a function left out hands the configuration it would hand where it is not',
     once('__safeDI_entered.passing(__safeDI_entered.isLeftOut ? Gamma.SafeDIMockConfiguration() : __safeDI_entered.configuration.gamma)',
          '__safeDI_entered.passing(__safeDI_entered.configuration.gamma)')),
    ('20-left-out', 'a line of the places’ declaration is changed',
     once('entered.isLeftOut ? handed : entered.configuration', 'entered.isLeftOut ? entered.configuration : handed')),
    ('20-parameter', 'the closing call hands another value',
     once('__safeDI_screenBuilder(session: session, __safeDI_entered: __safeDI_entered.entering("screenBuilder", Screen.SafeDIMockConfiguration()))',
          '__safeDI_screenBuilder(session: Session(), __safeDI_entered: __safeDI_entered.entering("screenBuilder", Screen.SafeDIMockConfiguration()))')),
    ('20-parameter', 'the function on the cycle reads the outer value where the walk’s is handed one',
     once('func __safeDI_screenBuilder(session: Session, __safeDI_entered:', 'func __safeDI_screenBuilder(__safeDI_entered:')),
    ('21', 'a call hands another place’s configuration',
     once('__safeDI_childBuilder_(safeDIOverrides: safeDIOverrides.childBuilder,',
          '__safeDI_childBuilder_(safeDIOverrides: safeDIOverrides.otherBuilder,')),
    ('21', 'an override read of a configuration that is not fresh is dropped',
     once('return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(childBuilder) } else { Grandchild(childBuilder: childBuilder) }',
          'return Grandchild(childBuilder: childBuilder)')),
    ('21', 'a call names the other type’s function of the same label',
     once('__safeDI_childBuilder_(safeDIOverrides: safeDIOverrides.childBuilder,',
          '__safeDI_childBuilder(safeDIOverrides: safeDIOverrides.childBuilder,')),
    ('21', 'the closing call names the other type’s function of the same label',
     once('__safeDI_childBuilder(safeDIOverrides: Child.SafeDIMockConfiguration(),',
          '__safeDI_childBuilder_(safeDIOverrides: Child.SafeDIMockConfiguration(),')),
    ('18', 'a call of the walk hands the parameter a value',
     once('__safeDI_t3Builder(session: session, logger: nil)',
          '__safeDI_t3Builder(session: session, logger: Logger(t3Builder: t3Builder))'), 'walk'),
    ('18', 'the walk’s function reads another name where the records write nil',
     once('T3(session: session, logger: logger, t0Builder: t0Builder, t4Builder: t4Builder)',
          'T3(session: session, logger: session, t0Builder: t0Builder, t4Builder: t4Builder)'), 'walk'),
    ('18', 'the walk binds the label in an if let, so its reads are not the parameter’s',
     once('return if let safeDIBuilder = safeDIOverrides.t3Builder.safeDIBuilder {',
          'return if let logger = Optional(Logger?.none), let safeDIBuilder = safeDIOverrides.t3Builder.safeDIBuilder {'), 'walk'),
    ('18', 'the records write a value where the parameter was read',
     once('T3(session: session, logger: nil, t0Builder: t0Builder, t4Builder: t4Builder)',
          'T3(session: session, logger: Logger(), t0Builder: t0Builder, t4Builder: t4Builder)')),
    ('21-scopes', 'a call in the second parent names the first parent’s function',
     once('__safeDI_aBuilder_(safeDIOverrides: safeDIOverrides.aBuilder)',
          '__safeDI_aBuilder(safeDIOverrides: safeDIOverrides.aBuilder)')),
    ('21-scopes', 'a parent hands the shared function another override',
     once('__safeDI_aBuilder_(safeDIOverrides: __safeDI_entered.configuration.aBuilder)',
          '__safeDI_aBuilder_(safeDIOverrides: __safeDI_entered.configuration.bBuilder)')),
    ('23-ancestor', 'the function built again reads another configuration’s override',
     once('return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(worker) } else { Store(worker: worker) }',
          'return if let safeDIBuilder = __safeDI_entered.configuration.worker.safeDIBuilder { safeDIBuilder(worker) } else { Store(worker: worker) }')),
    ('23-ancestor', 'the place built again no longer asks for the nearest of its type',
     once('__safeDI_entered.entering("storeBuilder", Store.SafeDIMockConfiguration(), nearestOfType: true)',
          '__safeDI_entered.entering("storeBuilder", Store.SafeDIMockConfiguration())')),
    ('23-ancestor', 'the configuration a function handed to a wrapper reads in place is not Sendable',
     once('        private final class __safeDI_Storage: Sendable {', '        private final class __safeDI_Storage {')),
    ('23-sendable-places', 'the functions an actor’s tree builds, whose deferred reads entry 23 moves, take places that are not Sendable',
     every(('(__safeDI_entered: __safeDI_SendableEntered<', '(__safeDI_entered: __safeDI_Entered<'),
           ('__safeDI_enteredSendable.enteringNearest(safeDIOverrides.store)', '__safeDI_entered.enteringNearest(safeDIOverrides.store)'))),
    ('23', 'a call hands another place’s override',
     once('let r0: R0 = __safeDI_r0(x0: x0, safeDIOverrides: safeDIOverrides.r0)',
          'let r0: R0 = __safeDI_r0(x0: x0, safeDIOverrides: safeDIOverrides.r1)')),
    ('23', 'the override read is dropped',
     once('return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(r0x0) } else { R0(r0x0: r0x0) }',
          'return R0(r0x0: r0x0)')),
    ('13', 'the place that hands nothing hands a value of that name',
     once('__safeDI_model(token: nil, safeDIOverrides: safeDIOverrides.model)',
          '__safeDI_model(token: token, safeDIOverrides: safeDIOverrides.model)')),
    ('13', 'the function declares the parameter’s name again and reads that',
     once('            let api: any Api = if let safeDIBuilder = safeDIOverrides.api { safeDIBuilder(token) }',
          '            let token: Token? = nil\n            let api: any Api = if let safeDIBuilder = safeDIOverrides.api { safeDIBuilder(token) }')),
    ('13', 'the function writes nil where it read its parameter',
     once('LiveApi(token: token)', 'LiveApi(token: nil)')),
    # entry 20: a fresh public configuration's override read where it was handed is `nil` (cycles' twins, 12-01)
    ('20-fresh-override', 'a cut child is handed a configuration the caller holds instead of a fresh one',
     once('__safeDI_entered.entering(0, __safeDI_FuzzFeature_Z10_TwinModel_MockConfiguration()))',
          '__safeDI_entered.entering(0, safeDIOverrides.twinFirstBuilder.twinModel))')),
    ('3-moved-out', 'a moved-out function reads another configuration’s field in place',
     once('safeDIOverrides.actorStore.actorWorker.actorHelper.actorChild {', 'safeDIOverrides.actorOther.actorHelper.actorChild {')),
    ('3-moved-out', 'a moved-out function reads the mock’s own overrides where the walk reads the local',
     once('safeDIOverrides.actorStore.actorWorker.actorToken {', 'safeDIOverrides.actorToken {')),
    ('3-moved-out', 'a function the walk does not read the local in reads the path',
     once('let actorOther = if let safeDIBuilder = safeDIOverrides.actorOther {', 'let actorOther = if let safeDIBuilder = safeDIOverrides.actorStore.actorWorker.actorOther {')),
    ('13-optional-chain', 'the place that hands nothing hands the wrapper',
     once('__safeDI_t5Builder(lazyT0: nil, safeDIOverrides: safeDIOverrides.t5Builder)',
          '__safeDI_t5Builder(lazyT0: lazyT0, safeDIOverrides: safeDIOverrides.t5Builder)')),
    ('13-optional-chain', 'the function hands its override nil where it read the wrapper’s instance',
     once('{ safeDIBuilder(lazyT0?.instance) }', '{ safeDIBuilder(nil) }')),
    ('13-optional-chain', 'the wrapper the calls hand is bound optional',
     once('let lazyT0 = LazilyInstantiated<S156_T9> {', 'let lazyT0: LazilyInstantiated<S156_T9>? = LazilyInstantiated<S156_T9> {')),
    ('16-named-apart', 'a member named apart from its level’s argument hands another member its own configuration under the wrong label',
     once('__safeDI_bBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration_.bBuilder,',
          '__safeDI_bBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration_.aBuilder,')),
    ('16-named-apart', 'the level hands a member the configuration of the property its argument is named apart from',
     once('__safeDI_aBuilder(safeDIOverrides: safeDIOverrides.aBuilder, __safeDI_Holder_loopConfiguration_: safeDIOverrides)',
          '__safeDI_aBuilder(safeDIOverrides: safeDIOverrides.aBuilder, __safeDI_Holder_loopConfiguration_: .init())')),
    ('16-two-levels', 'a level’s configuration of the loop leaves out a label a member reads',
     once('.init(aBuilder: safeDIOverrides.aBuilder, bBuilder: safeDIOverrides.bBuilder)', '.init(aBuilder: safeDIOverrides.aBuilder)')),
    ('16-two-levels', 'a level’s configuration of the loop hands one label another’s value',
     once('.init(aBuilder: safeDIOverrides.aBuilder, bBuilder: safeDIOverrides.bBuilder)', '.init(aBuilder: safeDIOverrides.bBuilder, bBuilder: safeDIOverrides.aBuilder)')),
    ('16-two-levels', 'the second level binds its members in the first level’s order',
     last_two_swapped('            let bBuilder = Instantiator<B> {\n                __safeDI_bBuilder(safeDIOverrides: safeDIOverrides.bBuilder, __safeDI_First_loopConfiguration: .init(aBuilder: safeDIOverrides.aBuilder, bBuilder: safeDIOverrides.bBuilder))\n            }\n',
                      '            let aBuilder = Instantiator<A> {\n                __safeDI_aBuilder(safeDIOverrides: safeDIOverrides.aBuilder, __safeDI_First_loopConfiguration: .init(aBuilder: safeDIOverrides.aBuilder, bBuilder: safeDIOverrides.bBuilder))\n            }\n')),
    ('19', 'the loop’s struct is built with one label’s local under another label',
     once('bBuilder: __safeDI_bBuilder__safeDIBuilder, cBuilder: __safeDI_cBuilder__safeDIBuilder)', 'bBuilder: __safeDI_cBuilder__safeDIBuilder, cBuilder: __safeDI_bBuilder__safeDIBuilder)')),
    ('19', 'a member hands another member its configuration under the wrong label',
     once('__safeDI_cBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration.cBuilder,', '__safeDI_cBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration.bBuilder,')),
    ('19', 'the loop’s struct leaves out a field it is built with',
     once('            let cBuilder: (@Sendable (SendableInstantiator<A>) -> C)?\n', '')),
    ('19', 'the level binds a member’s local from another label',
     once('let __safeDI_cBuilder__safeDIBuilder = safeDIOverrides.cBuilder', 'let __safeDI_cBuilder__safeDIBuilder = safeDIOverrides.bBuilder')),
    ('20-self', 'the call that hands a function’s places on unchanged names another function',
     once('{ __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered) }', '{ __safeDI_stepBuilder(__safeDI_entered: __safeDI_entered) }')),
    ('20-self', 'the call enters another place instead of handing its own on',
     once('{ __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered) }', '{ __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering("detail", __safeDI_entered.configuration)) }')),
    ('68', 'a call in the block that binds the label hands the function another value',
     once('__safeDI_screen3Builder(renamedService: renamedService, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.screen3Builder))',
          '__safeDI_screen3Builder(renamedService: nil, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.screen3Builder))')),
    ('68', 'the block binds the label in another type than the function takes',
     once('let renamedService: Service? = service // Declared as Screen2.renamedService',
          'let renamedService: Service = service // Declared as Screen2.renamedService')),
    ('68', 'the function takes the label in another type than the block binds',
     once('func __safeDI_screen3Builder(renamedService: Service?, ', 'func __safeDI_screen3Builder(renamedService: Service, ')),
    ('68', 'mock()’s function that builds Screen0 takes no rename, so it reads mock()’s own',
     each_everywhere(('func __safeDI_screen0Builder(renamedService: Service?, ', 'func __safeDI_screen0Builder('),
                ('__safeDI_screen0Builder(renamedService: renamedService, ', '__safeDI_screen0Builder('))),
    ('68', 'mock()’s function that builds the relay takes no rename, so it reads mock()’s own',
     each_everywhere(('func __safeDI_relay(renamedService: Service?, ', 'func __safeDI_relay('),
                ('__safeDI_relay(renamedService: renamedService, ', '__safeDI_relay('))),
    ('68', 'a call hands the label from another name',
     once('__safeDI_screen3Builder(renamedService: renamedService, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.screen3Builder))',
          '__safeDI_screen3Builder(renamedService: service, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.screen3Builder))')),
    ('26', 'a call of the walk hands the parameter another value',
     once('__safeDI_screenBuilder(mark: mark_Mark)', '__safeDI_screenBuilder(mark: mark)'), 'walk'),
    ('26', 'the records’ function binds another name',
     once('let mark: Mark = mark_Mark', 'let mark: Mark = other_Mark')),
    ('26', 'the root’s call enters the place with another configuration',
     once('__safeDI_entered.entering("screenBuilder", safeDIOverrides.screenBuilder)',
          '__safeDI_entered.entering("screenBuilder", safeDIOverrides.hubBuilder)')),
    ('24', 'the function that calls the marked one is no longer marked',
     once('@Sendable nonisolated func __safeDI_aBuilder(', 'func __safeDI_aBuilder(')),
    ('24', 'the moved function is marked @Sendable only',
     once('@Sendable nonisolated func __safeDI_bBuilder(', '@Sendable func __safeDI_bBuilder(')),
    ('24', 'the moved function is isolated to the main actor',
     once('@Sendable nonisolated func __safeDI_bBuilder(', '@MainActor func __safeDI_bBuilder(')),
    ('28', 'the one function is named for a later property of the level',
     lambda text: text.replace('__safeDI_t2()', '__safeDI_t0()')),
    ('28', 'a copy of the walk differs from the function by more than its name',
     once('            return Z1080_T0(lazyT2: lazyT2)\n        }\n        let t0', '            return Z1080_T0(lazyT2: lazyT2 )\n        }\n        let t0'), 'walk'),
    ('28', 'a declaration between the function and a later property is a name the function reads',
     once('        let t2: Z1080_T0 = __safeDI_t2()\n', '        let t2: Z1080_T0 = __safeDI_t2()\n        let lazyT2 = 0\n'), 'both'),
    ('28', 'a later property calls another function',
     once('        let t0: Z1080_T0 = __safeDI_t2()', '        let t0: Z1080_T0 = __safeDI_t7Builder()')),
    ('20-classes', 'a place is entered, and closed on, under a slot beyond the words the declaration holds',
     lambda text: text.replace('__safeDI_entered.entering(0, ', '__safeDI_entered.entering(64, ')),
    ('20-classes', 'a call no longer asks for the nearest place of its type',
     once('__safeDI_entered.entering(2, Home.SafeDIMockConfiguration(), nearestOfType: true)',
          '__safeDI_entered.entering(2, Home.SafeDIMockConfiguration())')),
    ('20-classes', 'a call enters its place under another function’s slot',
     once('__safeDI_entered.entering(2, Home.SafeDIMockConfiguration(), nearestOfType: true)',
          '__safeDI_entered.entering(1, Home.SafeDIMockConfiguration(), nearestOfType: true)')),
    ('24-named-apart', 'the @Sendable function that reads the moved function is plain in both texts',
     once('@Sendable nonisolated func __safeDI_t4Builder(', 'func __safeDI_t4Builder('), 'both'),
    ('24-named-apart', 'the moved function, named apart, is marked @Sendable only',
     once('@Sendable nonisolated func __safeDI_anyT5Builder_(', '@Sendable func __safeDI_anyT5Builder_(')),
    # entry 11 nested (corpus seed 3207): a function named apart at mock()'s level moved into its one caller, the
    # function of its stem, where the walk nests it
    ('11-nested', 'the moved function reads the override of the function it is moved into',
     once('if let safeDIBuilder = safeDIOverrides.t0Builder.t0Builder { safeDIBuilder() } else { S3207_T0() }',
          'if let safeDIBuilder = safeDIOverrides.t0Builder.safeDIBuilder { safeDIBuilder(Instantiator<S3207_T0>(S3207_T0.init)).t0Builder.instantiate() } else { S3207_T0() }')),
    ('11-nested', 'the function named apart is also used by another function',
     once('            let t0Builder = Instantiator<S3207_T0>(__safeDI_t0Builder)\n            return if let safeDIBuilder = safeDIOverrides.lazyT1.t2Builder.safeDIBuilder',
          '            let t0Builder = Instantiator<S3207_T0>(__safeDI_t0Builder_)\n            return if let safeDIBuilder = safeDIOverrides.lazyT1.t2Builder.safeDIBuilder')),
    ('11-nested', 'the moved function reads a name the function it is moved into binds, in both texts',
     every(('if let safeDIBuilder = safeDIOverrides.t0Builder.t0Builder { safeDIBuilder() } else { S3207_T0() }',
            'if let safeDIBuilder = safeDIOverrides.t0Builder.t0Builder { safeDIBuilder() } else { t0Builder.instantiate().t0Builder.instantiate() }')), 'both'),
    ('27', 'the function is reached only by calls that have no configuration',
     once('__safeDI_entered.entering(1, safeDIOverrides.childBuilder)', '__safeDI_entered.leavingOut.entering(1, safeDIOverrides.childBuilder)')),
    ('27', 'the call with no configuration hands one that is not fresh',
     once('__safeDI_entered.leavingOut.entering(1, Child.SafeDIMockConfiguration())', '__safeDI_entered.leavingOut.entering(1, Child.SafeDIMockConfiguration(state: nil))')),
    ('27', 'the argument reads a field of another name',
     once('Child(parentBuilder: parentBuilder, state: __safeDI_entered.configuration.state)', 'Child(parentBuilder: parentBuilder, state: __safeDI_entered.configuration.title)')),
    ('30', 'the function captures a name mock()’s body binds, in both texts',
     once('MyService.mock(database: database)', 'MyService.mock(database: second)'), 'both'),
    ('30', 'the function reads a configuration, in both texts',
     once('let database = Database()', 'let database = Database(safeDIOverrides.second)'), 'both'),
    ('30', 'the function’s text differs from the walk’s nested one',
     once('let database = Database()', 'let database = Database( )')),
    ('11-apart-by-type', 'the walk names the function apart by a type other than the one it returns',
     every(('__safeDI_t0Builder_T2', '__safeDI_t0Builder_T9')), 'walk'),
    ('11-apart-by-type', 'a use in the walk names the function the one named apart hides',
     once('Instantiator<T2>(__safeDI_t0Builder_T2)', 'Instantiator<T2>(__safeDI_t0Builder)'), 'walk'),
    ('16-through-member', 'the member another member calls is handed another level’s configuration',
     once('__safeDI_t0Builder(safeDIOverrides: __safeDI_T4_loopConfiguration.t0Builder, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration)',
          '__safeDI_t0Builder(safeDIOverrides: __safeDI_T4_loopConfiguration.t0Builder, __safeDI_T4_loopConfiguration: .init())')),
    ('16-through-member', 'the member another member calls is handed another configuration of its own',
     once('__safeDI_t0Builder(safeDIOverrides: __safeDI_T4_loopConfiguration.t0Builder,', '__safeDI_t0Builder(safeDIOverrides: __safeDI_T4_loopConfiguration.t2Builder,')),
    ('30-loop', 'the records declare the loop’s members in another order than the walk',
     lambda text: once('        @Sendable nonisolated func __safeDI_cBuilder() -> C {\n            let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)\n            return if let safeDIBuilder = __safeDI_cBuilder__safeDIBuilder { safeDIBuilder(aBuilder) } else { C(aBuilder: aBuilder) }\n        }\n', '')(text).replace('        @Sendable nonisolated func __safeDI_aBuilder() -> A {\n', '        @Sendable nonisolated func __safeDI_cBuilder() -> C {\n            let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)\n            return if let safeDIBuilder = __safeDI_cBuilder__safeDIBuilder { safeDIBuilder(aBuilder) } else { C(aBuilder: aBuilder) }\n        }\n        @Sendable nonisolated func __safeDI_aBuilder() -> A {\n', 1)),
    ('30-loop', 'a member reads another configuration than the walk’s',
     once('let __safeDI_cBuilder__safeDIBuilder = safeDIOverrides.cBuilder', 'let __safeDI_cBuilder__safeDIBuilder = safeDIOverrides.aBuilder')),
    ('18-wrapper', 'a call of the walk hands the parameter a value',
     once('__safeDI_aBuilder(renamed: nil)', '__safeDI_aBuilder(renamed: x)'), 'walk'),
    ('18-wrapper', 'the records’ function writes a name where the walk’s read its parameter',
     once('return A(renamed: nil, midBuilder: midBuilder)', 'return A(renamed: renamed, midBuilder: midBuilder)')),
    ('18-wrapper', 'the records’ wrapper is handed another function',
     once('__safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration()))',
          '__safeDI_midBuilder(__safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration()))')),
    ('25', 'the pinned place binds the promoted name to a value',
     once('let thing_Instantiator__Thing: Instantiator<Thing>? = nil', 'let thing_Instantiator__Thing: Instantiator<Thing>? = thing_Other')),
    ('25', 'the reader beneath the pinned place reads another promoted name',
     once('{ safeDIBuilder(thing_Instantiator__Thing) } else { Lower(thing: thing_Instantiator__Thing) }\n            return',
          '{ safeDIBuilder(thing_Thing) } else { Lower(thing: thing_Instantiator__Thing) }\n            return')),
    ('25', 'the walk’s reader of the place that is not pinned binds its label to another promoted name',
     once('let thing: Instantiator<Thing>? = thing_Instantiator__Thing', 'let thing: Instantiator<Thing>? = thing_Thing'), 'walk'),
    ('25', 'the walk’s reader of the pinned place hands a value',
     once('{ safeDIBuilder(nil) } else { Lower(thing: nil) }', '{ safeDIBuilder(nil) } else { Lower(thing: thing) }'), 'walk'),
    ('25-nested-rebinding', 'the walk’s function nested in the reader reads the label before it binds it again',
     once('func __safeDI_first() -> First {\n                let thing: Thing = thing_Thing\n                return if let safeDIBuilder = safeDIOverrides.third.first',
          'func __safeDI_first() -> First {\n                _ = thing\n                let thing: Thing = thing_Thing\n                return if let safeDIBuilder = safeDIOverrides.third.first'), 'walk'),
    ('25-nested-rebinding', 'the place beside no declaration hands the reader the promoted name',
     once('            let thing_Instantiator__Thing: Instantiator<Thing>? = nil\n', '')),
    ('30-bound', 'a function between mock()’s binding and the walk’s nested place binds the name again, in both texts',
     bound_again_in('__safeDI_bBuilder', 'let user_Draft: Draft? = nil'), 'both'),
    ('30-bound', 'the moved function reads another name mock()’s body binds',
     once('            let user: Draft? = user_Draft\n            return LiveApi(user: user)', '            let user: Draft? = user\n            return LiveApi(user: user)')),
    ('35', 'a call hands the function another wrapper than the walk’s',
     once('__safeDI_t3Builder(session: session, __safeDI_entered: __safeDI_entered.entering(0, T3.SafeDIMockConfiguration()))',
          '__safeDI_t3Builder(session: session_, __safeDI_entered: __safeDI_entered.entering(0, T3.SafeDIMockConfiguration()))')),
    ('35', 'the function reads the wrapper before the statement that builds the node',
     once('            let t0Builder = Instantiator<T0> { __safeDI_t0Builder(',
          '            _ = session.instance\n            let t0Builder = Instantiator<T0> { __safeDI_t0Builder(')),
    ('35', 'the function hands the wrapper itself to its initializer',
     once('T3(session: session.instance, t0Builder: t0Builder)', 'T3(session: session, t0Builder: t0Builder)')),
    ('35', 'the walk’s function captures the label, which the type between binds again before it closes on the function',
     lambda text: once('                let t3Builder = Instantiator<T3> {\n                    __safeDI_t3Builder(session: session.instance)\n                }', '                let t3Builder = Instantiator<T3>(__safeDI_t3Builder)')(
         once('        let t3Builder = Instantiator<T3> {\n            __safeDI_t3Builder(session: session.instance)\n        }', '        let t3Builder = Instantiator<T3>(__safeDI_t3Builder)')(
         once('{ safeDIBuilder(session, t0Builder) } else { T3(session: session, t0Builder: t0Builder) }', '{ safeDIBuilder(session.instance, t0Builder) } else { T3(session: session.instance, t0Builder: t0Builder) }')(
         once('        func __safeDI_t3Builder(session: Session) -> T3 {', '        func __safeDI_t3Builder() -> T3 {')(text)))), 'walk'),
    ('35', 'a closure’s parameter binds the label again before the call that closes on the function, in both texts',
     closure_parameter_rebinds, 'both'),
    # the pair is equal only because entry 35 leaves alone a function whose walk's form captures the wrapper
    # entry 23 read the other way: the records read a node's override closure into a local before its @Sendable
    # function, where the walk's function reads the path in place (seed 3225 of the everything-on base corpus)
    ('23-reverse', 'the local reads another override than the walk’s function',
     once('let __safeDI_nestReaderBuilder__safeDIBuilder = __safeDI_entered.configuration.nestReaderBuilder',
          'let __safeDI_nestReaderBuilder__safeDIBuilder = __safeDI_entered.configuration.nestInnerBuilder')),
    ('23-reverse', 'the function is handed no override',
     once('safeDIOverrides: __safeDI_nestReaderBuilder__safeDIBuilder)', 'safeDIOverrides: nil)')),
    ('23-reverse', 'the local is read again after the function',
     once('            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(nestInnerBuilder, nestReaderBuilder) }',
          '            _ = __safeDI_nestReaderBuilder__safeDIBuilder\n            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(nestInnerBuilder, nestReaderBuilder) }')),
    # with the path's head bound again inside the function in both texts, the walk's read is of the new binding, so
    # the records' local, read from the outer one, is another value
    ('23-reverse', 'the function binds the path’s head again before it reads the local, in both texts',
     rebinds_overrides_local_in_reader, 'both'),
    # entry 35 widened: a call that holds the value hands a wrapper made of it (seed 3224)
    ('35-fresh-wrapper', 'the wrapper made at the call builds a value of its own',
     once('LazilyInstantiated<S3224_TwinTheme> { twinTheme }', 'LazilyInstantiated<S3224_TwinTheme> { S3224_TwinTheme() }')),
    ('35-fresh-wrapper', 'the wrapper made at the call wraps another value',
     once('LazilyInstantiated<S3224_TwinTheme> { twinTheme }', 'LazilyInstantiated<S3224_TwinTheme> { twinTheme_ }')),
    ('35-fresh-wrapper', 'the call hands the value without a wrapper',
     once('__safeDI_twinModel(twinTheme: LazilyInstantiated<S3224_TwinTheme> { twinTheme },', '__safeDI_twinModel(twinTheme: twinTheme,')),
    ('35-captured', 'a call hands the function another wrapper than the one the walk’s function captures',
     once('__safeDI_r0Builder(x0: x0, safeDIOverrides: safeDIOverrides.r0Builder)',
          '__safeDI_r0Builder(x0: x0_, safeDIOverrides: safeDIOverrides.r0Builder)')),
    ('11-scopes', 'a body calls the function the records name for the other body',
     last('                __safeDI_r0_(x0: x0, safeDIOverrides: safeDIOverrides.r0)\n', '                __safeDI_r0__(x0: x0, safeDIOverrides: safeDIOverrides.r0)\n')),
    ('11-scopes', 'the walk’s second body uses a function of another name',
     last('                let r0 = SendableLazilyInstantiated<R0>(__safeDI_r0)\n', '                let r0 = SendableLazilyInstantiated<R0>(__safeDI_x0)\n'), 'walk'),
    ('30-captured', 'a call hands the moved function another value than the binding of its parameter’s name',
     last('                __safeDI_r1(x0: x0)\n', '                __safeDI_r1(x0: nil)\n')),
    ('30-bound-elsewhere', 'the function the moved one is nested in binds the name itself, in both texts',
     once('        @Sendable nonisolated func __safeDI_m1Builder() -> M1 {\n',
          '        @Sendable nonisolated func __safeDI_m1Builder() -> M1 {\n            let x0 = X0()\n'), 'both'),
    # entry 30 as extended (lead, 11-29 06:23Z): a public mock call's guard line travels with the function that makes
    # the call
    ('30-guard', 'the guard line is left behind, in the function the walk nests the caller in', guard_left_behind),
    ('30-guard', 'the guard line is moved to mock()’s level without the function that makes the call', guard_moved_without_function),
    ('30-hidden', 'the function at mock()’s level that a nested function of its name hides builds another value',
     last('{ safeDIBuilder() } else { X0() }\n        }\n        let x0 = SendableLazilyInstantiated<X0>(__safeDI_x0)',
          '{ safeDIBuilder() } else { X0( ) }\n        }\n        let x0 = SendableLazilyInstantiated<X0>(__safeDI_x0)')),
    ('20-self-nearest', 'the function’s call of itself enters a place with a new configuration',
     once('{ __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered) }',
          '{ __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.enteringNearest(Screen.SafeDIMockConfiguration())) }')),
    ('20-self-nearest', 'the function hands its own places to another function',
     once('{ __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered) }',
          '{ __safeDI_other(__safeDI_entered: __safeDI_entered) }')),
    ('36', 'the re-entry’s constant is annotated with another type than the walk states for its label',
     last('let service: any Api = if let safeDIBuilder = __safeDI_entered.configuration.service',
          'let service: any Store = if let safeDIBuilder = __safeDI_entered.configuration.service')),
    ('36', 'the walk’s copy builds the constant with another value',
     last('let service = LiveApi()', 'let service = OtherApi()'), 'walk'),
    ('36', 'the value is read through a static method, not a plain construction, in both texts',
     value_not_constructed, 'both'),
    # entry 41 (lead, 11-29 15:44Z): one function per family for a child of a @Sendable node with another parent
    ('41-two', 'a family’s function is called with another parent’s configuration',
     once('__safeDI_leafBuilder(safeDIOverrides: __safeDI_secondBuilder__overrides.leafBuilder)',
          '__safeDI_leafBuilder(safeDIOverrides: __safeDI_firstBuilder__overrides.leafBuilder)')),
    ('41', 'the plain family’s function is dropped',
     once('        func __safeDI_leafBuilder(safeDIOverrides: (() -> Leaf)?) -> Leaf {\n            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Leaf() }\n        }\n', '')),
    ('41', 'the @Sendable family’s function is dropped',
     once('        @Sendable nonisolated func __safeDI_leafBuilder_(safeDIOverrides: (() -> Leaf)?) -> Leaf {\n            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Leaf() }\n        }\n', '')),
    ('41', 'the @Sendable family’s function is called outside every @Sendable function',
     once('__safeDI_leafBuilder(safeDIOverrides: safeDIOverrides.leafBuilder)', '__safeDI_leafBuilder_(safeDIOverrides: safeDIOverrides.leafBuilder)')),
    ('41', 'the plain family’s function is called inside the @Sendable function',
     once('__safeDI_leafBuilder_(safeDIOverrides: __safeDI_rightBuilder__overrides.leafBuilder)', '__safeDI_leafBuilder(safeDIOverrides: __safeDI_rightBuilder__overrides.leafBuilder)')),
    # entry 41 read per mock: two mocks of one file declare a function of one name, one in each family
    ('41-mocks', 'the second mock’s @Sendable family’s function is called outside every @Sendable function',
     once('__safeDI_x0_(safeDIOverrides: safeDIOverrides.x0)', '__safeDI_x0(safeDIOverrides: safeDIOverrides.x0)')),
    ('41-mocks', 'the first mock’s plain family’s function is called inside the second mock’s @Sendable function',
     once('__safeDI_x0(safeDIOverrides: __safeDI_m0Builder__overrides.x0)', '__safeDI_x0_(safeDIOverrides: __safeDI_m0Builder__overrides.x0)')),
    ('20-self-nearest', 'the root’s call enters the place with another configuration',
     once('__safeDI_entered.enteringNearest(__safeDI_screenBuilder__overrides)',
          '__safeDI_entered.enteringNearest(__safeDI_anyScreenBuilder__overrides)')),
    # entry 61 (lead, 11-30 14:25Z): the one function a cycle's member keeps beneath a SendableInstantiator, which the
    # walk builds again under a name apart; entry 21 still rejects the shape where no SendableInstantiator encloses it
    ('61', 'no SendableInstantiator holds the functions that enclose the member’s copy, in both texts',
     lambda text: text.replace('SendableInstantiator<T1>', 'Instantiator<T1>').replace('SendableInstantiator<T2>', 'Instantiator<T2>'), 'both'),
    ('61', 'the member’s function hands its type two arguments swapped',
     once('T2(t0Builder: t0Builder, t1Builder: t1Builder)', 'T2(t0Builder: t1Builder, t1Builder: t0Builder)')),
    ('61', 'the copy’s call drops an argument of the place it enters',
     last('__safeDI_t2Builder(__safeDI_entered: __safeDI_entered.entering(4, __safeDI_entered.configuration.t2Builder, nearestOfType: true))',
          '__safeDI_t2Builder(__safeDI_entered: __safeDI_entered.entering(4, __safeDI_entered.configuration.t2Builder))')),
    ('61', 'the member’s function hands its type nil for an argument',
     once('T2(t0Builder: t0Builder, t1Builder: t1Builder)', 'T2(t0Builder: t0Builder, t1Builder: nil)')),
    # entry 63 (lead, 11-30 16:19Z): a cycle's function the records write in the mock root's body, where the walk nests
    # it and threads a parameter every call hands the same parameter of mock()
    ('63', 'the function the records write in the root’s body hands its type nil for the parameter of mock()',
     once('S2316_T7(t8Builder: t8Builder, t3: t3)', 'S2316_T7(t8Builder: t8Builder, t3: nil)')),
    ('63', 'one of the walk’s calls hands the nested function nil for the parameter of mock()',
     once('__safeDI_t9Builder(t3: t3_S2316_Unbuildable0)', '__safeDI_t9Builder(t3: nil)'), 'walk'),
    ('63', 'the records’ call drops the argument its function takes',
     once('__safeDI_t8Builder(t3: t3, ', '__safeDI_t8Builder(')),
    ('63', 'the walk’s parameter is of another type than the parameter of mock() every call hands it',
     once('func __safeDI_t9Builder(t3: S2316_Unbuildable0) -> S2316_T9 {', 'func __safeDI_t9Builder(t3: S2316_Unbuildable1) -> S2316_T9 {'), 'walk'),
    ('63', 'the records bind the parameter of mock() under its name as another type',
     once('let t3: S2316_Unbuildable0 = t3_S2316_Unbuildable0', 'let t3: S2316_Unbuildable1 = t3_S2316_Unbuildable0')),
    ('63-rebound', 'the walk’s parameter is of another type than the binding of its name that hides it',
     once('func __safeDI_t8Builder(t2: S1147_Unbuildable1?) -> S1147_T8 {', 'func __safeDI_t8Builder(t2: S1147_Unbuildable1) -> S1147_T8 {'), 'walk'),
    # a pair entry 63 is not used on: its nil-argument rule must leave the places a function is handed to entry 20
    ('63-entered', 'the call that closes the cycle hands nil for the places it enters',
     once('__safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration()))',
          '__safeDI_aBuilder(__safeDI_entered: nil)')),
    ('63-nil', 'the call that closes on the function hands nil where a copy of it is handed a value',
     once('__safeDI_t2Builder(t3: $0, anyT0Builder: anyT0Builder, __safeDI_entered: __safeDI_entered.entering(1, S3502_T2.SafeDIMockConfiguration()))',
          '__safeDI_t2Builder(t3: $0, anyT0Builder: nil, __safeDI_entered: __safeDI_entered.entering(1, S3502_T2.SafeDIMockConfiguration()))')),
    # entry 49 (lead, 11-30): a lazy instance a cycle of builders is handed, created at the builder call in the walk
    ('49', 'a call from outside the cycle hands another wrapper',
     once('__safeDI_t3Builder(lazyT5: lazyT5, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.t3Builder))',
          '__safeDI_t3Builder(lazyT5: lazyT5_, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.t3Builder))')),
    ('49', 'a call along the cycle hands the instance where the walk closes on it',
     once('__safeDI_t3Builder(lazyT5: lazyT5, __safeDI_entered: __safeDI_entered.entering(0, S16_T3.SafeDIMockConfiguration()))',
          '__safeDI_t3Builder(lazyT5: lazyT5.instance, __safeDI_entered: __safeDI_entered.entering(0, S16_T3.SafeDIMockConfiguration()))')),
    ('49', 'a function along the cycle hands the wrapper itself to its initializer',
     once('S16_T0(t3Builder: t3Builder, t4Builder: t4Builder, lazyT5: lazyT5.instance)', 'S16_T0(t3Builder: t3Builder, t4Builder: t4Builder, lazyT5: lazyT5)')),
    ('49', 'the walk’s function on the cycle takes the wrapper',
     once('func __safeDI_t3Builder(lazyT5: S16_T5) -> S16_T3 {', 'func __safeDI_t3Builder(lazyT5: LazilyInstantiated<S16_T5>) -> S16_T3 {'), 'walk'),
    ('49', 'a function along the cycle binds the label again, in both texts',
     bound_again_in('__safeDI_t2Builder', 'let lazyT5 = S16_T5()'), 'both'),
    # entry 48 (11-30): a public mock's configured nodes, each function handed its module-level configuration
    ('48', 'mock()’s body hands a node another configuration',
     once('__safeDI_child(safeDIOverrides: safeDIOverrides.child)', '__safeDI_child(safeDIOverrides: safeDIOverrides.leaf)')),
    ('48', 'a node’s function hands its child another configuration',
     once('__safeDI_grand(safeDIOverrides: safeDIOverrides.grand)', '__safeDI_grand(safeDIOverrides: safeDIOverrides.child)')),
    ('48', 'a function reads another field of its configuration',
     once('pageSize: safeDIOverrides.pageSize', 'pageSize: safeDIOverrides.limit')),
    ('48-hand-written-mock', 'the construction function is handed another field',
     once('size: safeDIOverrides.size', 'size: safeDIOverrides.grand')),
    ('48-hand-written-mock', 'the walk’s function reads another node’s configuration',
     once('safeDIBuilder: safeDIOverrides.child.safeDIBuilder', 'safeDIBuilder: safeDIOverrides.leaf.safeDIBuilder'), 'walk'),
    # entry 50 (proposed 11-30): the walk's function on a cycle declares a parameter its first line binds again
    ('50', 'the records’ function binds the name to another value',
     once('            let t6: S3_Unbuildable1? = t6_S3_Unbuildable1\n            let t1Builder', '            let t6: S3_Unbuildable1? = nil\n            let t1Builder')),
    ('50', 'a call in the walk hands the parameter another value',
     last('__safeDI_t2Builder(t6: t6_S3_Unbuildable1)', '__safeDI_t2Builder(t6: nil)'), 'walk'),
    ('50', 'the walk’s parameter is of another type than the binding of its name',
     once('func __safeDI_t2Builder(t6: S3_Unbuildable1?) -> S3_T2 {', 'func __safeDI_t2Builder(t6: S3_Unbuildable1) -> S3_T2 {'), 'walk'),
    # entry 57 (11-30): a function on a cycle that the walk declares with the parameter at the place where the call
    # that places it hands nil keeps it, so a later call hands the name its caller binds again
    ('57', 'the call that closes the cycle hands another value than the name bound again',
     once('__safeDI_aBuilder(renamed: renamed, __safeDI_entered', '__safeDI_aBuilder(renamed: source, __safeDI_entered')),
    ('57', 'the call that places the function hands a value where the walk hands nil',
     once('__safeDI_aBuilder(renamed: nil, __safeDI_entered', '__safeDI_aBuilder(renamed: renamed, __safeDI_entered')),
    ('57', 'the walk’s function at that place declares no parameter',
     once('func __safeDI_aBuilder(renamed: X?) -> A {', 'func __safeDI_aBuilder() -> A {'), 'walk'),
    # entry 13 where a cycle closes on the copy that was handed nil (seed 77)
    ('13-closing', 'the call that closes the cycle hands another value than nil',
     once('{ __safeDI_t0(t0: t0, __safeDI_entered: __safeDI_entered.entering(0, S77_T0.SafeDIMockConfiguration(), nearestOfType: true)) }',
          '{ __safeDI_t0(t0: t0Other, __safeDI_entered: __safeDI_entered.entering(0, S77_T0.SafeDIMockConfiguration(), nearestOfType: true)) }')),
    ('13-closing', 'the walk’s copy handed nil reads the value built before it',
     once('S77_T0.customMock(t1: t1, t0Builder: t0Builder, t0: nil, t1Builder: t1Builder, service: service) }\n            }',
          'S77_T0.customMock(t1: t1, t0Builder: t0Builder, t0: t0, t1Builder: t1Builder, service: service) }\n            }'), 'walk'),
    # entry 61 (lead, 11-30 14:25Z): the one function a cycle's member keeps beneath a SendableInstantiator, which the
    # walk builds again under a name apart; entry 21 still rejects the shape where no SendableInstantiator encloses it
    ('61', 'no SendableInstantiator holds the functions that enclose the member’s copy, in both texts',
     lambda text: text.replace('SendableInstantiator<T1>', 'Instantiator<T1>').replace('SendableInstantiator<T2>', 'Instantiator<T2>'), 'both'),
    ('61', 'the member’s function hands its type two arguments swapped',
     once('T2(t0Builder: t0Builder, t1Builder: t1Builder)', 'T2(t0Builder: t1Builder, t1Builder: t0Builder)')),
    ('61', 'the copy’s call drops an argument of the place it enters',
     last('__safeDI_t2Builder(__safeDI_entered: __safeDI_entered.entering(4, __safeDI_entered.configuration.t2Builder, nearestOfType: true))',
          '__safeDI_t2Builder(__safeDI_entered: __safeDI_entered.entering(4, __safeDI_entered.configuration.t2Builder))')),
    ('61', 'the member’s function hands its type nil for an argument',
     once('T2(t0Builder: t0Builder, t1Builder: t1Builder)', 'T2(t0Builder: t0Builder, t1Builder: nil)')),
    # entry 63 (lead, 11-30 16:19Z): a cycle's function the records write in the mock root's body, where the walk nests
    # it and threads a parameter every call hands the same parameter of mock()
    ('63', 'the function the records write in the root’s body hands its type nil for the parameter of mock()',
     once('S2316_T7(t8Builder: t8Builder, t3: t3)', 'S2316_T7(t8Builder: t8Builder, t3: nil)')),
    ('63', 'one of the walk’s calls hands the nested function nil for the parameter of mock()',
     once('__safeDI_t9Builder(t3: t3_S2316_Unbuildable0)', '__safeDI_t9Builder(t3: nil)'), 'walk'),
    ('63', 'the records’ call drops the argument its function takes',
     once('__safeDI_t8Builder(t3: t3, ', '__safeDI_t8Builder(')),
    ('11-scopes', 'a function is declared to take another configuration than its calls hand',
     once('func __safeDI_m0(x0: X0?, safeDIOverrides: M0.SafeDIMockConfiguration) -> M0 {',
          'func __safeDI_m0(x0: X0?, safeDIOverrides: M1.SafeDIMockConfiguration) -> M0 {')),
    ('11-scopes', 'a function is declared to take another type of override than its call hands',
     once('func __safeDI_r0_(x0: X0?, safeDIOverrides: ((X0?) -> R0)?) -> R0 {',
          'func __safeDI_r0_(x0: X0?, safeDIOverrides: ((X0?) -> M0)?) -> R0 {')),
    ('11-scopes', 'a parameter a call hands under its own name is declared another type than the name’s',
     once('func __safeDI_m0(x0: X0?, safeDIOverrides', 'func __safeDI_m0(x0: SendableLazilyInstantiated<X0>, safeDIOverrides')),
    ('18', 'a call leaves out the places it enters',
     once('__safeDI_t3Builder(session: session, __safeDI_entered: __safeDI_entered.entering("t3Builder", T3.SafeDIMockConfiguration()))',
          '__safeDI_t3Builder(session: session)')),
    ('20', 'a call leaves out the places it hands on',
     once('__safeDI_roomBuilder(safeDIOverrides: safeDIOverrides.roomBuilder, __safeDI_entered: __safeDI_entered)',
          '__safeDI_roomBuilder(safeDIOverrides: safeDIOverrides.roomBuilder)')),
    ('63', 'the walk’s parameter is of another type than the parameter of mock() every call hands it',
     once('func __safeDI_t9Builder(t3: S2316_Unbuildable0) -> S2316_T9 {', 'func __safeDI_t9Builder(t3: S2316_Unbuildable1) -> S2316_T9 {'), 'walk'),
    ('63', 'the records bind the parameter of mock() under its name as another type',
     once('let t3: S2316_Unbuildable0 = t3_S2316_Unbuildable0', 'let t3: S2316_Unbuildable1 = t3_S2316_Unbuildable0')),
    ('63-rebound', 'the walk’s parameter is of another type than the binding of its name that hides it',
     once('func __safeDI_t8Builder(t2: S1147_Unbuildable1?) -> S1147_T8 {', 'func __safeDI_t8Builder(t2: S1147_Unbuildable1) -> S1147_T8 {'), 'walk'),
    # a pair entry 63 is not used on: its nil-argument rule must leave the places a function is handed to entry 20
    ('63-entered', 'the call that closes the cycle hands nil for the places it enters',
     once('__safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration()))',
          '__safeDI_aBuilder(__safeDI_entered: nil)')),
    ('63-nil', 'the call that closes on the function hands nil where a copy of it is handed a value',
     once('__safeDI_t2Builder(t3: $0, anyT0Builder: anyT0Builder, __safeDI_entered: __safeDI_entered.entering(1, S3502_T2.SafeDIMockConfiguration()))',
          '__safeDI_t2Builder(t3: $0, anyT0Builder: nil, __safeDI_entered: __safeDI_entered.entering(1, S3502_T2.SafeDIMockConfiguration()))')),
    # entry 70 accepts a non-optional name handed to an optional parameter only where the walk's call of that function hands the same name
    ('70', 'the walk’s call hands nil where the records’ call hands the name',
     once('                            __safeDI_routerBuilder(filter: filter)', '                            __safeDI_routerBuilder(filter: nil)'), 'walk'),
    ('70', 'the walk’s call hands another name of the same type',
     every(('let filter: any FilterProtocol = if let', 'let otherFilter: any FilterProtocol = AppFilter()\n                        let filter: any FilterProtocol = if let'),
           ('                            __safeDI_routerBuilder(filter: filter)', '                            __safeDI_routerBuilder(filter: otherFilter)')), 'walk'),
    ('70', 'the name the records hand is declared another type than the parameter’s',
     once('let filter: any FilterProtocol = if let', 'let filter: AppFilter = if let'), 'both'),
    # entry 68 with a binding that states no type, built as the parameter's type
    ('68-untyped', 'the block binds the label built as another type than the function takes',
     once('let t4Builder = Instantiator<S2514_T4> {', 'let t4Builder = Instantiator<S2514_T5> {')),
    # entry 16 with entry 20: a wrapper whose call still hands arguments, on the walk's three lines
    ('16-three-lines', 'the call a member makes of another member hands it another value',
     once('{ __safeDI_t5Builder(t1: $0, ', '{ __safeDI_t5Builder(t1: t1, ')),
    ('11-into-caller', 'the caller builds its wrapper from the function named apart, not the one moved',
     once('            let t2Builder = Instantiator<S3345_T2>(__safeDI_t2Builder)', '            let t2Builder = Instantiator<S3345_T2>(__safeDI_t2Builder_)')),
    ('11-into-caller', 'a second function of the body calls the name, so the function has no one caller to move into',
     once('        func __safeDI_t1Builder(t1: S3345_T1?) -> S3345_T1 {', '        func __safeDI_t1Builder(t1: S3345_T1?) -> S3345_T1 {\n            _ = __safeDI_t2Builder()'), 'both'),
    ('73', 'the mock declares its places without Sendable, as the generator does for a configuration that is not, so the deferred read captures the configuration',
     every(('        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {', '        struct __safeDI_Configured<Configuration> {'),
           ('        nonisolated final class __safeDI_Place: Sendable {', '        final class __safeDI_Place {'),
           ('            let configured: any Sendable', '            let configured: Any'),
           ('configured: any Sendable, above:', 'configured: Any, above:'),
           ('        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {', '        struct __safeDI_Entered<Configuration> {'),
           ('func nearest<Handed: Sendable>(', 'func nearest<Handed>('),
           ('func entering<Handed: Sendable>(', 'func entering<Handed>('),
           ('func enteringNearest<Handed: Sendable>(', 'func enteringNearest<Handed>('))),
    ('73', 'the nested function enters a fresh configuration, not the nearest place of its type',
     once('entering(1, S114_T2.SafeDIMockConfiguration(), nearestOfType: true)', 'entering(1, S114_T2.SafeDIMockConfiguration())')),
    ('8-flat', 'the flat parameter the binding unwraps is declared another type than the one the binding states',
     last('        clock: S21_Clock? = nil,', '        clock: (any S21_ClockProtocol)? = nil,'), 'both'),
    ('8-flat', 'the binding unwraps a flat parameter of another name',
     once('if let clock { clock }', 'if let retries { retries }'), 'both'),
    ('8-flat', 'the binding is built by another type’s static method than the one it states',
     once('S21_Clock.instantiate()', 'S21_OtherClock.instantiate()'), 'both'),
    ('42-captured', 'a call hands another value than the parameter of the label',
     once('                __safeDI_t4Builder(t5: t5)', '                __safeDI_t4Builder(t5: t5_S45_T5 as! S45_T5)')),
    ('42-captured', 'the enclosing function binds the label again before the call',
     once('            let t5_S45_T5 = if let', '            let t5 = S45_T5.mock()\n            let t5_S45_T5 = if let')),
    ('42-let-in-block', 'the block binds the label with `var`',
     once('            let t4Builder = Instantiator<S2514_T4> {', '            var t4Builder = Instantiator<S2514_T4> {')),
    ('42-let-in-block', 'a call hands another value than the binding of the label',
     once('__safeDI_t0Builder(t4Builder: t4Builder,', '__safeDI_t0Builder(t4Builder: t4Builder.self,')),
    ('20-declared-after-calls', 'the root enters another override than its own',
     once('enteringNearest(safeDIOverrides.anyT1Builder)', 'enteringNearest(safeDIOverrides.t2)')),
    ('20-declared-after-calls', 'the root enters a fresh configuration, so its override reaches no lap',
     once('enteringNearest(safeDIOverrides.anyT1Builder)', 'entering(0, S4748_T1.SafeDIMockConfiguration())')),
    ('20-declared-after-calls', 'a lap does not enter the nearest place of its type, so the override is dropped on that lap',
     once('entering(0, S4748_T1.SafeDIMockConfiguration(), nearestOfType: true)', 'entering(0, S4748_T1.SafeDIMockConfiguration())')),
    ('20-declared-after-calls', 'a lap enters another slot fresh',
     once('entering(0, S4748_T1.SafeDIMockConfiguration(), nearestOfType: true)', 'entering(1, S4748_T1.SafeDIMockConfiguration())')),
    ('71-fresh-configuration', 'the nested function enters the mock’s own overrides, not a configuration made afresh',
     once('__safeDI_entered.entering(1, __safeDI_FuzzFeature_A551_TwinSecond_MockConfiguration())', '__safeDI_entered.entering(1, safeDIOverrides.twinSecondBuilder)')),
    ('77', 'the shared row states another type than its body builds',
     once('func __safeDI_erasedFirstScreenBuilder() -> S3_ErasedFirstScreen {', 'func __safeDI_erasedFirstScreenBuilder() -> S3_ErasedFirstPart {')),
    ('77', 'the row is handed to no erased instantiator, so nothing converts it',
     once('let erasedFirstScreenBuilder = ErasedInstantiator<(), any S3_ErasedFirstScreenApi>(__safeDI_erasedFirstScreenBuilder)', 'let erasedFirstScreenBuilder = Instantiator<S3_ErasedFirstScreen>(__safeDI_erasedFirstScreenBuilder)'), 'both'),
    ('73', 'the walk’s local reads another place’s override',
     once('let __safeDI_t3Builder__t2_safeDIBuilder = safeDIOverrides.t2.safeDIBuilder', 'let __safeDI_t3Builder__t2_safeDIBuilder = safeDIOverrides.t5Builder.safeDIBuilder'), 'walk'),
    # byte-identical texts read equal before any rewrite: 1+2 moves a fill body the mock hoists on the records' side only,
    # so rewriting such a pair made it differ (2.4.7 gen3 seeds 10, 13 and 60); an edit to either side still differs
    ('identical-fill-body', 'the fill body builds another value',
     once('let kitPart: any KitPartApi = KitPartImpl()', 'let kitPart: any KitPartApi = KitGadgetPartImpl()')),
    ('identical-fill-body', 'the walk’s fill body builds another value',
     once('let kitPart: any KitPartApi = KitPartImpl()', 'let kitPart: any KitPartApi = KitGadgetPartImpl()'), 'walk'),
]


# pairs that must differ as they are: the records' text of a public mock, whose configuration is not Sendable, reads
# an override in place in a function handed to an Instantiator, where the walk reads it into a local first; built so,
# the actor the mock builds is sent a value that captures the configuration, which does not compile (entries 48, 23)
MUST_DIFFER = [
    ('23-deferred', 'an actor mock’s argument hands a nested function to an Instantiator'),
    ('23-deferred-nested', 'an actor in a public mock’s tree hands a nested function to an Instantiator'),
    ('16-handed-local', 'a loop member only another member calls is handed that member’s parameter, which nothing at the level binds (lane 3’s entry 72 mutant)'),
]


def edited_walk(walk_path, edit):
    """a temporary copy of a fixture's walk text after an edit, for a case whose fact is read from the walk"""
    file = tempfile.NamedTemporaryFile('w', suffix='.walk', delete=False)
    file.write(edit(open(walk_path).read()))
    file.close()
    return file.name


def equal_after_rewrite(records, walk_path):
    with tempfile.NamedTemporaryFile('w', suffix='.records', delete=False) as file:
        file.write(records)
    try:
        return subprocess.run([sys.executable, SCRIPT, '--ignore-holds', file.name, walk_path], capture_output=True, timeout=60).returncode == 0
    except subprocess.TimeoutExpired:
        return False
    finally:
        os.unlink(file.name)


failures = 0
for entry in sorted(set(case[0] for case in CASES)):
    records = open(os.path.join(FIXTURES, entry + '.records')).read()
    walk_path = os.path.join(FIXTURES, entry + '.walk')
    if equal_after_rewrite(records, walk_path):
        print('entry %s: the pair is equal after rewrite' % entry)
    else:
        print('entry %s: FAILED, the pair differs before any edit' % entry)
        failures += 1
    for case in [case for case in CASES if case[0] == entry]:
        name, edit = case[1], case[2]
        if len(case) == 4:  # the edit is of the walk's text, or ('both') of both texts
            other_walk = edited_walk(walk_path, edit)
            still_equal = equal_after_rewrite(edit(records) if case[3] == 'both' else records, other_walk)
            os.unlink(other_walk)
        else:
            still_equal = equal_after_rewrite(edit(records), walk_path)
        if still_equal:
            print('entry %s: FAILED, still equal when %s' % (entry, name))
            failures += 1
        else:
            print('entry %s: differs when %s' % (entry, name))
for name, description in MUST_DIFFER:
    records = open(os.path.join(FIXTURES, name + '.records')).read()
    if equal_after_rewrite(records, os.path.join(FIXTURES, name + '.walk')):
        print('entry %s: FAILED, equal where %s' % (name, description))
        failures += 1
    else:
        print('entry %s: differs where %s' % (name, description))
sys.exit(1 if failures else 0)
