#!/usr/bin/env python3
"""Compares a mock's text written from node records with the walk's text of the same mock, after the
approved mock differences (the list in the mock writer's emission review) are rewritten out of the records' text.

  node-records-mock-approved-differences.py RECORDS_FILE WALK_FILE
      prints "equal after rewrite (entries: …)" and exits 0, or the first differing line and exits 1.
  node-records-mock-approved-differences.py --pairs LIST
      LIST holds one "RECORDS_FILE<tab>WALK_FILE" per line; prints how many pairs each entry was used on,
      each pair that still differs, and exits 1 when any does.

Each rewrite is one named entry and changes the records' text only. A text that still differs after every
rewrite that applies fails; no rewrite ignores a root. Entries: 1+2 (a function handed its overrides, declared
once in the root's body: instantiated again at each call, nested, reading safeDIOverrides directly; so is one a
hoisted function declares in its own body, and a moved function never reads a name a scope between its declaration
and its place binds again), 39 homes (a type's home, read without the tests' claims: declared in each mock that
calls it for 1+2 to place, or written in place where a mock returns its own type's home), 4 (a
wrapper's binding states its type), 6 (an unlabeled argument written "_: value"), 8 (a constant's binding
states its type), 9 (a keyword member in backticks), 10 (a public mock’s guard line once in the root’s body:
written again before each nested copy of the function it stands before), 48 (1+2 in a public mock's generated-only
`__safeDI_mock`, whose functions are handed their module-level configuration), 68 (proposed: a function every call
hands, under its own name, the label its block binds takes nothing and captures it, as the walk's copy does), 73
(entry 23's local read before a function the records hand a `__safeDI_Entered` their mock declares Sendable, where
the function's read is deferred: it captures that value, never the mock's configuration).
3 (an actor's override local, placed where the walk's text declares it) and 11 (a function named apart with a
trailing underscore) read one fact from the walk's text, as does 36 (a constant built in place, in a
function that builds the mocked type again in its own mock, states its type where the walk's copy there does not),
and 49 (a lazy instance a cycle of builders is handed: the walk's function takes the instance and the records'
the wrapper) read one fact from the walk's text, as does 50 (proposed: a parameter the walk's function on a cycle
declares and binds again in its first line, which the records' function does not declare), and 57 (a function on a
cycle the walk declares with an optional parameter at a place whose call hands nil keeps it, so a later call hands
the name its caller binds again). Entry 13's channel (one function
with an optional parameter serving a place that hands nil) also covers a call that closes a cycle on the copy handed
nil, where that call hands nil too. 5 as ruled 17:35Z (a dependency nothing fulfills, bound once by mock() in the records and first in each
function that declares it in the walk; both binding it in mock()'s body at points with no read of it between, as
ruled 11-29 18:30Z) and 17 (a local only the records read) read one too. Not rewritten, so
such a pair fails: 12. 16 (a member of a loop of builders takes its level's configuration): the level's
configuration is written out, a call of another member the level declares is a reference to it, and the
members of each loop are declared one after another, before that loop's first member. 20 (cycle kind, form c) removes the places list's declaration and the calls that
hand it on; a call of a function the caller is nested in closes on that function, and a fresh configuration
holds no override; a function reading the nearest place of its type takes the configuration that place was
entered with. 21 gives a nested cycle function the type suffix the walk declares it with.
30 (a function handed nothing, declared in mock()'s body and nested where the walk declares it): one that calls a
public mock is moved only together with that mock's guard line, which stands just before it.
63 (a cycle's function the records write in the mock root's body, where the walk nests it and threads a parameter
every call hands the same parameter of mock()) is read last, on both texts, only where they still differ: a
binding of a parameter of mock() under another name is read as that parameter, a function's parameter every
call hands one parameter of mock() is dropped with its arguments and read as it (each only where it is declared of
that parameter's type or its optional, and a binding that hides a parameter of its function only where both are of
one type; never a label SafeDI generates, such as `__safeDI_entered`), a `label: nil` is dropped from a
call inside a copy of its function that takes no such parameter and has no name of that label in scope, and a wrapper of a closure that only calls a function is made of the function.
41 (one function per family for a child of a @Sendable node with another parent, each handed the child's
configuration) changes no text: 1+2, 24 and 11 write the copies out. It names the pair, and refuses it where the
@Sendable function is called outside every @Sendable function or its plain twin inside one.
54 (a mock's place on a cycle whose function one body names apart, `__safeDI_<label>_<Type>`, where another body
that holds the place already declares a function of that name: the records declare the one function in the root's
body under one name no body of the world gives a function or refers to, `_` appended until it is free, where the
walk names it apart in one body and under its label in the other) has no rewrite: the values are the walk's
(SafeDIToolNodeRecordsMockCycleWalkTests), and a pair that holds it fails until one is written.
65 (a fill body the walk declares once in the mock's body as `__safeDI_fillBody_<hash>()`, called as the whole
body of each function that fills the hole, the records write in place in each of those functions) reads the walk's
declaration, only where the body reads no name it does not declare but a parameter of the mock's `mock()` that no
other declaration of either text names (a builder an internal mock takes for a place inside the fill, which each place
reads as the mock's body does).
70 (a call that hands a name spelled `T` to a parameter its function declares `T?`) is accepted where every call of
that function in the walk hands the label the same name, never `nil`, another name or another spelling of `T` beyond
`any`; the name must still resolve where the call is (entry 24).
"""
import collections
import os
import re
import sys
import threading
import traceback
MEMBERS='\x00members'
WALK_PARAMETERS={}
WALK_PLAIN=set()
# the functions, by depth and stem, whose marker entry 24 dropped (`resolve_ambiguous_plain`)
DROPPED_24=set()
HANDED='\x01'
HANDS=[]
# entry 24 in a mock (lead, 11-28 08:00Z): only where the enclosing function is nonisolated; a function marked
# @Sendable @MainActor is not one
NONISOLATED_MARKS=('@Sendable nonisolated func ','@Sendable func ')
NEAREST='\x00nearest'
CONFIG='\x00configuration'
# A fresh configuration and every member path of one hold nil, by the configurations' defaulted initializers.
# A then-branch that holds an else of its own is not folded.
FOLD=re.compile(r'if let safeDIBuilder = (?:\w+\.)*\w+\.SafeDIMockConfiguration\(\)(?:\.\w+)* \{ (?:(?! else ).)*? \} else \{ (.*) \}$')
def fold_empty(line):
    return FOLD.sub(lambda m:m.group(1),line)
GUARD=re.compile(r'^\s*_ = (?:\w+\.)*\w+\.__safeDI_\w+_mock_\w+\.self //')
# the mocked type a guard line names, and the mocked type of each call of a public mock's generated function
GUARD_OF=re.compile(r'^\s*_ = ((?:\w+\.)*\w+)\.__safeDI_\w+_mock_\w+\.self //')
PUBLIC_MOCK_CALL=re.compile(r'(?<![\w.])((?:\w+\.)*\w+)\.__safeDI_mock\(')
ALSO_USED=[]
FUNC=re.compile(r'^(\s*)((?:@Sendable nonisolated )?func )(__safeDI_[^\s(`]+|`__safeDI_[^`]+`)\((.*)\)((?: async| throws)* -> .+) \{$')
# entry 16: the mark of a call written only to place a loop's member that the level calls only through another member
PLACED_ONLY=' // placed only'
TOKEN=re.compile(r'(?<![\w.])safeDIOverrides(?![\w:])')
def block_end(lines,i):
    ind=len(lines[i])-len(lines[i].lstrip())
    close=' '*ind+'}'
    j=i+1
    while j<len(lines) and lines[j]!=close: j+=1
    return j
# a level's argument named apart from a property's builder takes trailing underscores (entry 11)
LOOP_ARGUMENT=re.compile(r'^__safeDI_\w+_loopConfiguration_*: ')
LOOP_PARAMETER=re.compile(r'(^|, )(__safeDI_\w+_loopConfiguration_*): [^,]*$')
def find_call_arg(line,name):
    """returns (start,end,expr) of ', safeDIOverrides: EXPR' in a call of name"""
    for m in re.finditer(r'(?<![\w.])'+re.escape(name)+r'\(',line):
        depth=0;k=m.end()-1
        for k in range(m.end()-1,len(line)):
            c=line[k]
            if c in '([': depth+=1
            elif c in ')]':
                depth-=1
                if depth==0: break
        args=line[m.end():k]
        parts=split_top(args)
        # entry 16: a member of a loop of builders is handed its level's configuration after its own
        loop=None;taken=0
        if parts and LOOP_ARGUMENT.match(parts[-1]):
            loop=parts[-1].split(': ',1)[1];taken=1
        expr=None
        if len(parts)>taken and parts[-1-taken].startswith('safeDIOverrides: '):
            expr=parts[-1-taken][len('safeDIOverrides: '):];taken+=1
        if taken:
            a=args.rfind(parts[-taken])
            sep=2 if len(parts)>taken else 0
            return m.end()+a-sep,k,expr,loop
    return None
def statement_start(lines,i,base_indent):
    """index of the first line of the statement at base indentation containing line i"""
    while len(lines[i])-len(lines[i].lstrip())>base_indent or lines[i].strip() in ('}',')'): i-=1
    return i
def stem(n):
    return n.rstrip('_') if not n.endswith('__safeDI_') else n
def split_top(t):
    parts=[];d=0;cur=''
    for i,c in enumerate(t):
        if c in '([<': d+=1
        elif c in ')]' or (c=='>' and not cur.endswith('-')): d-=1
        if c==',' and d==0: parts.append(cur.strip()); cur=''
        else: cur+=c
    if cur.strip(): parts.append(cur.strip())
    return parts
# a parameter whose type is written optional, either way Swift spells it
OPTIONAL_PARAMETER=re.compile(r': (?:.*\?|(?:Swift\.)?Optional<.*>)\s*$')
def declares_again(body,label):
    """whether a function's body declares its parameter's name again: a binding, a closure's parameter, or a
    nested function's parameter of that name"""
    name=re.escape(label.strip('`'))
    again=re.compile(r'\b(?:let|var) `?'+name+r'`?\b|\{ *(?:[\w`, ]*, *)?`?'+name+r'`?(?: *,[\w`, ]*)? in\b|\bfunc [^(]+\((?:.*, )?(?:\w+ )?`?'+name+r'`?: ')
    return any(again.search(line) for line in body)
def loop_member_key(name,expr,loop,entered):
    """entry 16 with entry 20: a member of a loop of builders, called with its configuration and the level's.
    Where no place is entered above the call, the places it hands are mock()'s own, which hold none, so two calls
    that hand them on alike, with one configuration, are one call wherever they are: the number that keeps how
    each call hands them apart is read through. Below an entered place a call hands that place's list, and keeps
    its own key."""
    if expr is not None and expr.startswith(HANDED) and not any(isinstance(k,tuple) and k[0]=='slot' for k in entered):
        number,rest=expr[1:].split(HANDED,1)
        return (name,HANDS[int(number)],rest,loop)
    return (name,expr,loop)
def local_hoisted(lines,indent):
    """the functions declared at `indent` in `lines` that are handed their overrides (or a loop's configuration), taken
    out as mock()'s own are (`unhoist`): each its declaration, its body at no indentation, and the guard line before it"""
    rest=[];local={};k=0
    while k<len(lines):
        m=FUNC.match(lines[k])
        if m and len(m.group(1))==indent and re.search(r'(^|, )(?:safeDIOverrides|__safeDI_\w+_loopConfiguration_*): ',m.group(4)):
            e=block_end(lines,k)
            guard=rest.pop() if rest and GUARD.match(rest[-1]) else None
            if m.group(3) in local: raise SystemExit('a body declares two functions of one name')
            local[m.group(3)]=(' '*8+lines[k].lstrip(),[b[indent+4:] if b else b for b in lines[k+1:e]],guard)
            k=e+1
        else:
            rest.append(lines[k]);k+=1
    return rest,local
def expand(lines,hoisted,base_indent,entered={},nearest={},visible=frozenset(),referenced=None):
    """lines: body of one function (or root) at base_indent. returns new lines."""
    out=[]
    i=0
    declared=set()
    nearest=dict(nearest)
    if referenced is None: referenced=set()
    # entry 16: the members of a loop of builders this level calls, which the walk declares together at the level
    level=set();level_calls=[]
    for line in lines:
        if not re.search(r'_loopConfiguration_*: ',line): continue
        for name in hoisted:
            if name in line:
                r=find_call_arg(line,name)
                # two equal keys are one value only because every configuration in these lines was written out
                # in terms of the enclosing scope before the level's calls are collected here
                if r and r[3] is not None:
                    level.add(loop_member_key(name,r[2],r[3],entered))
                    level_calls.append((name,r[2],r[3]))
    # entry 16, a member reached only through another (loops, 12-01 19:20Z): a function of the loop that no line of
    # the level calls, only a member's body, handing on the level's configuration unchanged, is a member of the same
    # loop, which the walk declares with the others at the level. Each is placed here by a call written after the
    # level's own lines, which is then dropped: its copy joins the loop's members, and the members' bodies refer to it.
    extra=[]
    queue=[call for call in level_calls if loop_member_key(call[0],call[1],call[2],entered) not in visible]
    # a call of a function the loop already holds (a member that calls itself, or one the level calls) adds no member
    known=set(key[0] for key in level)|set(key[0] for key in visible if isinstance(key,tuple))
    while queue:
        name,expr,loop=queue.pop(0)
        signature,body,_=hoisted[name]
        parameter=LOOP_PARAMETER.search(FUNC.match(signature).group(4))
        if not parameter: continue
        handed_on=re.compile(r'(?<![\w.])'+re.escape(parameter.group(2))+r'(?![\w:])')
        for line in body:
            line=handed_on.sub(lambda _:loop,fold_empty(TOKEN.sub(lambda _:expr,line)) if expr is not None else line)
            for callee in hoisted:
                r=find_call_arg(line,callee) if callee in line else None
                if not r or r[3]!=loop: continue
                if callee in known: continue
                # the call hands nothing but its places, its configuration and the wrapper's own arguments: a value the
                # calling member binds (its parameter, a local) is no value at the level, so such a member stays nested
                call=re.search(r'(?<![\w.])'+re.escape(callee)+r'\((.*)',line[:r[0]])
                if call and any(not re.fullmatch(r'`?\w+`?: \$\d+',argument) for argument in split_top(call.group(1))): continue
                known.add(callee);level.add(loop_member_key(callee,r[2],r[3],entered));queue.append((callee,r[2],r[3]))
                start=re.search(r'(?<![\w.])'+re.escape(callee)+r'\(',line).start()
                extra.append(' '*base_indent+line[start:r[1]+1]+PLACED_ONLY)
    lines=list(lines)+extra
    members=[];seen_nothing_handed=set()
    # a function the records declare inside a function hides a function of its name that mock()'s own level
    # declares: a use of the name there, and in what is nested there, is a use of the nearer one
    shadowed=entered.get(('shadowed',),frozenset())
    if base_indent>8:
        shadowed=shadowed|frozenset(f.group(3) for f in (FUNC.match(x) for x in lines) if f and len(f.group(1))==base_indent)
    entered_at_level=entered
    while i<len(lines):
        # a call below may drop the places for the function it instantiates; the next line has them again
        entered=entered_at_level
        line=lines[i]
        own=FUNC.match(line)
        # a function whose closing brace this level does not hold (its block ends beyond the lines handed here) is read
        # line by line, as any other line, rather than as a scope of its own
        if own and len(own.group(1))==base_indent and block_end(lines,i)<len(lines) and any(name in body_line for body_line in lines[i+1:block_end(lines,i)] for name in hoisted):
            # a function declared here that is handed no configuration (only this level calls it, entry 1's
            # exception) is a scope of its own: the functions its body calls are declared inside it, as the
            # walk nests them, and not before it
            end=block_end(lines,i)
            scope=dict(entered)
            scope[('sendable above',)]=entered.get(('sendable above',),False) or own.group(2) in NONISOLATED_MARKS
            scope[('shadowed',)]=shadowed
            # what this function binds for itself, which a function 1+2 moves into it may not read as a capture
            scope[('scopes',)]=entered.get(('scopes',),())+((frozenset(),frozenset(names_bound(line))|frozenset(b for x in lines[i+1:end] for b in names_bound(x))),)
            out.append(line)
            out+=expand(lines[i+1:end],hoisted,base_indent+4,scope,nearest,visible|level,referenced)
            out.append(lines[end])
            i=end+1; continue
        if line.strip().startswith(NEAREST):
            # entry 20: the configuration the nearest place of a type was entered with, for the functions below
            _,key,value=line.strip().split(' ',2)
            nearest[key]=value
            i+=1; continue
        hit=None
        for name in hoisted:
            if name in line and name not in shadowed:
                r=find_call_arg(line,name)
                if r: hit=(name,)+r; break
                # entry 30: a function handed nothing is called with nothing, or handed on as a value
                if name in NOTHING_HANDED and (i,name) not in seen_nothing_handed and re.search(r'(?<![\w.`])'+re.escape(name)+r'(?=\(|\))',line):
                    seen_nothing_handed.add((i,name))
                    hit=(name,0,0,None,None); break
        if not hit:
            out.append(line); i+=1; continue
        name,s,e,expr,loop=hit
        newline=line[:s]+line[e:]
        # entry 20, the places enum: how the call hands its configuration on, which the rewrite kept beside it
        key=loop_member_key(name,expr,loop,entered)
        how=None
        if expr is not None and expr.startswith(HANDED):
            number,expr=expr[1:].split(HANDED,1)
            how=HANDS[int(number)]
        closes=('slot',how[1]) if how and how[0]=='entering' else name if not how else None
        # entry 20, places entered left out: a value made of one that is left out is left out too
        left_out=bool(how) and (entered.get(('left out',),False) or how[3])
        if how and how[0]=='entering' and closes in entered and entered.get(('left',closes)):
            # a place entered left out keeps the configuration each call hands, never the one it was entered
            # with. The call is written as a call of the enclosing function only where it hands the very
            # configuration that function was entered with; any other is refused
            if expr!=entered.get(('expr',closes)): raise SystemExit('a call closes on a place left out with another configuration')
        if how and how[0]=='same':
            # entry 20: the function nested here calls itself at its own place; any other callee fails closed
            current=entered.get(('current',))
            if not current or current[0]!=name: raise SystemExit('a call hands its own places to another function')
            closes=current[1]
        if closes in entered:
            # entry 20: a call of a function this one is nested in closes the cycle on that function. The records
            # declare one function per place of the list, so the function's name stands for its place.
            # a call that closes on a function this one is nested in hands, under its own name, what was a
            # capture of that function: one binding only if nothing from that function down to here binds the
            # name again. Where something does, the call hands another value than the function captured.
            chain=entered.get(('scopes',),())
            since=next((n for n,(keys,_) in enumerate(chain) if closes in keys),0)
            rebound=frozenset().union(*[labels for _,labels in chain[since:]]) if chain else frozenset()
            # entry 13's channel: a copy that no longer declares an optional parameter, because the call that
            # placed it handed nil, is called again with nil where the cycle closes on it; any other value differs
            for label in entered.get(('nil',closes),()):
                newline=drop_nil_argument(newline,name,label)
            newline=reference(newline,name,hoisted,entered.get(('kept',closes),()),rebound)
            newline=re.sub(r'(?<![\w.])'+re.escape(name)+r'(?=\()',entered[closes],newline)
            if how:
                newline=ONE_LINE_WRAPPER.sub(r'\1(\2)',newline)
                taking=ONE_LINE_CLOSURE.match(newline)
                if taking:
                    lines[i:i+1]=three_lines(taking)
                    continue
            lines[i]=newline
            mm=re.match(r'^\s*(__safeDI_\w+)\(\)$',newline)
            if mm and out and out[-1].rstrip().endswith('> {') and i+1<len(lines) and lines[i+1].strip()=='}':
                out[-1]=out[-1][:-2].rstrip()+'('+mm.group(1)+')'
                i+=2
            continue
        if key in visible:
            # entry 16: a member of the loop calls another member, which the level it is nested in declares
            referenced.add(key)
            ALSO_USED.append('16')
            newline=reference(newline,name,hoisted)
            if how:
                # with entry 20, a wrapper whose closure only calls a function that takes nothing is handed the
                # function, and one whose call still hands arguments is written on the walk's three lines
                newline=ONE_LINE_WRAPPER.sub(r'\1(\2)',newline)
                taking=ONE_LINE_CLOSURE.match(newline)
                if taking:
                    lines[i:i+1]=three_lines(taking)
                    continue
            lines[i]=newline
            mm=re.match(r'^\s*(__safeDI_\w+)\(\)$',newline)
            if mm and out and out[-1].rstrip().endswith('> {') and i+1<len(lines) and lines[i+1].strip()=='}':
                out[-1]=out[-1][:-2].rstrip()+'('+mm.group(1)+')'
                i+=2
            continue
        # instantiate
        sig,body,guard=hoisted[name]
        below=nearest
        if body and body[0].startswith(CONFIG):
            # entry 20: a function that takes the nearest place's configuration where one was entered above
            _,key,own=body[0].split(' ',2)
            expr=nearest.get(key) or (TOKEN.sub(lambda _:expr,own) if expr is not None else own)
            below=dict(nearest,**{key:expr})
            body=body[1:]
        m=FUNC.match(sig)
        if not how and PLACES_SEEN[0] and any(HANDED in x or '__safeDI_entered' in x for x in body) and (
                any(isinstance(k,tuple) and k[0]=='slot' for k in entered) or any(isinstance(k,tuple) and k[0]=='type' for k in nearest)):
            # a function handed no places reads mock()'s own, which holds none, while its copy, nested in a
            # function that entered a place, would be placed by that function's places. So it is written here as
            # it runs, beneath no place: the places entered above are dropped for it, and what it then builds is
            # compared with the walk's copy, whose override paths say what that copy reads
            def place_key(k):
                return isinstance(k,tuple) and len(k)>0 and (k[0] in ('slot','self','type') or (len(k)==2 and isinstance(k[1],tuple) and len(k[1])>0 and k[1][0] in ('slot','self','type')))
            entered={k:v for k,v in entered.items() if not place_key(k)}
            below={}
        if how:
            # entry 20, the places enum: a place is entered with the configuration handed, or, where the call
            # asks for the nearest of its type, with the configuration the nearest place of that type above
            # was entered with. The type is the one the function declares its configuration with.
            # The type is compared as text. Every function handed places is declared in mock()'s own body, one
            # scope, so one spelling there names one type; one type spelled two ways is missed, and the pair
            # then stays different. At run time the cast is to the struct that boxes the configuration
            # (required line for line above), so an optional configuration finds no nil of another type.
            # A slot entered anywhere above is looked up first, as the declaration's loop returns it first.
            kind,slot,asks_nearest,_=how
            configuration=re.search(r'(?:^|, )safeDIOverrides: (.*)$',LOOP_PARAMETER.sub('',m.group(4)))
            if not configuration: raise SystemExit('a call hands places to a function that takes none')
            of_type=('type',configuration.group(1))
            # the nearest place of the type answers only where it is not left out; the place entered with its
            # configuration is then not left out either. A nearest place that is left out answers nothing
            # (the declaration does not look past it), and the place takes what the call hands.
            if kind=='entering' and asks_nearest and of_type in nearest and not nearest.get(('left',of_type)):
                expr=nearest[of_type];left_out=False
            # which places answer a later call that asks for the nearest of their type: every place in the
            # enum's text, and in the classes' text those entered as the nearest of their type
            if kind=='enteringNearest' or (kind=='entering' and (PLACES_FORM[0]=='enum' or asks_nearest)):
                below=dict(below);below[of_type]=expr;below[('left',of_type)]=left_out
        loop_parameter=LOOP_PARAMETER.search(m.group(4))
        params=LOOP_PARAMETER.sub('',m.group(4))
        params=re.sub(r'(^|, )safeDIOverrides: .*$','',params)
        handed=None;kept_labels=[];nil_labels=[]
        if loop_parameter and loop is not None:
            handed=re.compile(r'(?<![\w.])'+re.escape(loop_parameter.group(2))+r'(?![\w:])')
        # a parameter every call hands the value of its own name was a capture
        plist=split_top(params)
        callm=re.search(r'(?<![\w.])'+re.escape(name)+r'\((.*)\)',newline)
        if callm:
            alist=split_top(callm.group(1))
            keep_p=[];keep_a=[];kept_labels=[];nil_labels=[]
            for pp in plist:
                lab=pp.split(':')[0]
                ident=lab+': '+lab
                bare=lab.strip('`')+': '+lab
                absent=lab.strip('`')+': nil'
                if how and (ident in alist or bare in alist) and pp in WALK_PARAMETERS.get((base_indent,name),()):
                    # entry 20, the places enum: a function on a cycle that the walk hands this value as a
                    # parameter keeps the parameter the records declare, and every call keeps its argument, so
                    # each argument stays in the byte comparison
                    keep_p.append(pp);kept_labels.append(lab)
                elif how and (ident in alist or bare in alist) and pp+'?' in WALK_PARAMETERS.get((base_indent,name),()) and not pp.endswith(('?','!')):
                    # entry 20, as above, where the walk declares the parameter optional (another of its places hands
                    # nil) and the records do not: every call hands the same value, and the copy is written with the
                    # walk's spelling of the parameter
                    keep_p.append(pp+'?');kept_labels.append(lab)
                    ALSO_USED.append('20 optional')
                elif ident in alist or bare in alist:
                    alist.remove(ident if ident in alist else bare)
                    if pp.endswith('?') and OPTIONAL_PARAMETER.search(pp):
                        # entry 13's channel, the call that hands the value: one function with an optional parameter
                        # also serves a call that hands nil, and reads it through an optional chain; the walk's copy
                        # for this call captures the name and reads it without one. The walk's copy reads the same
                        # binding, which its compared lines declare, so a chain dropped where that binding is
                        # optional leaves the texts different, never equal
                        chain=re.compile(r'(?<![\w.`])'+re.escape(lab)+r'\?\.')
                        if any(chain.search(x) for x in body):
                            body=[chain.sub(lab+'.',x) for x in body]
                            ALSO_USED.append('13 value')
                elif how and absent in alist and pp in WALK_PARAMETERS.get((base_indent,name),()):
                    # entry 57: a function on a cycle that the walk declares at this place with the parameter, as
                    # the records do, though this call hands it nil, keeps it: the walk's copy serves this call and
                    # a later one that hands the name the records' caller binds again, each its own argument
                    keep_p.append(pp);kept_labels.append(lab)
                    ALSO_USED.append('57')
                elif absent in alist and OPTIONAL_PARAMETER.search(pp) and not declares_again(body,lab):
                    # entry 13's channel in a mock: one function with an optional parameter serves a place that
                    # hands a value and a place that hands nothing; the walk's copy for the place that hands
                    # nothing has no parameter and writes nil where the parameter was read. The nil is the
                    # literal argument of the call; a body that declares the name again is not rewritten; a read
                    # handed on to a nested call is that call's "label: nil", which goes through this rule there
                    alist.remove(absent)
                    # an optional chain on the read (`label?.instance`) is nil too, as the walk writes it
                    read=re.compile(r'(?<![\w.`])'+re.escape(lab)+r'(?:\?\.\w+)*(?![\w:`?.])')
                    body=[read.sub('nil',x) for x in body]
                    nil_labels.append(lab)
                    ALSO_USED.append('13')
                else:
                    # a parameter the function keeps because this call hands another value than its own name
                    # (entry 49's `.instance`) is kept at every call, a call that closes on the function too
                    keep_p.append(pp);kept_labels.append(lab)
            if keep_p!=plist:
                params=', '.join(keep_p)
                newline=newline[:callm.start(1)]+', '.join(alist)+newline[callm.end(1):]
        # the walk names a function after the binding it builds
        newname=name
        ind=' '*base_indent
        # where to insert: before the statement containing this line, within out
        k0=i
        cur0=len(line)-len(line.lstrip())
        stmt=line if cur0==base_indent else next((o for o in reversed(out) if len(o)-len(o.lstrip())==base_indent),line)
        bm=re.match(r'\s*let `?([^`:= ]+(?: [^`:= ]+)*)`?(?::| =)',stmt)
        if bm and re.match(r'^\w+$',bm.group(1)) and '__safeDI_'+bm.group(1)!=name and stem(name)!='__safeDI_'+bm.group(1):
            newname='__safeDI_'+bm.group(1)
            # a copy named for its binding must not take the name of a function it is nested in, whose calls
            # inside it would then read as its own: it is named apart as the records name a function apart,
            # with trailing underscores, and entry 21 gives it the walk's name only as that entry allows
            enclosing=set(value for value in entered.values() if isinstance(value,str))
            # nor the name of another function this rewrite moves, which the same line, scanned again for more calls,
            # would then read as a call of that function and instantiate a second time (corpus seed 47770: a copy
            # named `__safeDI_m0` for its binding beside mock()'s own `@Sendable` `__safeDI_m0`, which entry 30 moves)
            while newname in enclosing or (newname!=name and newname in hoisted): newname+='_'
            newline=re.sub(r'(?<![\w.])'+re.escape(name)+(r'(?=[()])' if name in NOTHING_HANDED else r'(?=\()'),newname,newline)
        if guard and base_indent>8: ALSO_USED.append('10')
        if name in NOTHING_HANDED and base_indent>8: ALSO_USED.append('30')
        marker=m.group(2)
        if marker=='@Sendable nonisolated func ' and entered.get(('sendable above',)) and ((base_indent,newname) in WALK_PLAIN or (base_indent,stem(newname)) in WALK_PLAIN):
            # entry 24's rule in a mock: a function the records declare in mock()'s body, out of a @Sendable
            # function that calls it, is marked @Sendable nonisolated; nested in that function, where the
            # walk declares it, it is plain. Dropped only inside a function that is marked, and only where the
            # walk's function of this name at this depth is plain.
            # A function the records name apart with a trailing underscore (entry 11) is looked up under the
            # name entry 11 gives it too (lead, 11-28 10:43Z: both entries apply to one function).
            # Where the walk declares a function of this name at this depth plain at one place and @Sendable at
            # another, as a cycle's member built again beneath a @Sendable function is, the walk's line at this place
            # decides (`resolve_ambiguous_plain`).
            marker='func ';ALSO_USED.append('24');DROPPED_24.add((base_indent,stem(newname)))
        inst=([ind+guard.strip()] if guard else [])+[ind+marker+newname+'('+params+')'+m.group(5)+' {']
        # entry 1+2 within a hoisted function: a function the records declare in this copy's body, handed its own
        # overrides, is instantiated where this body calls it, as mock()'s own are (the walk nests it there too).
        # Taken out before this copy's overrides are written into its body: its body reads its own.
        body,local=local_hoisted(body,0)
        if local:
            ALSO_USED.append('1+2 nested')
        # a function the records declare out of the place the walk nests it reads, of what it does not bind or take
        # itself, the binding of the body the records declare it in. Nested here, it reads the nearest binding of
        # the name instead, so a name that a scope between that body and this place binds again (a copy's
        # parameter, a let, a closure's parameter) would be read from another binding: refused, as a capture
        # handed on is (entry 30's rule, held for every function 1+2 moves)
        own_names=set(p.split(':')[0].split()[-1].strip('`') for p in plist if p.split(':')[0].split())
        own_names|=set(b for x in body for b in names_bound(x))
        since=entered.get(('declared at',name),0)
        rebound=frozenset().union(*[labels for _,labels in entered.get(('scopes',),())[since:]]) - own_names
        for label in sorted(rebound):
            if any(re.search(r'(?<![\w.$`])`?'+re.escape(label)+r'`?(?![\w`:])',x) for x in body):
                raise SystemExit('%s reads %s, which a scope between its declaration and this place binds again' % (name,label))
        sub=[ (ind+'    '+b if b else b) for b in (fold_empty(TOKEN.sub(lambda _:expr,x)) if expr is not None else x for x in body)]
        if handed: sub=[handed.sub(lambda _:loop,x) for x in sub]
        # a fresh configuration holds no override: its `safeDIBuilder` read where it was handed is `nil`, as the walk
        # writes (an override closure defaults to `nil`; a nested configuration's field to `.init()`, never read so)
        sub=[FRESH_OVERRIDE_READ.sub('nil',x) for x in sub]
        if how: sub=[choose_left_out(x,left_out) for x in sub]
        if how:
            # a copy has no configuration where its place is left out, or where what it is handed is a fresh
            # configuration (the text before places were entered left out, and a call that states none)
            has_none=expr is not None and bool(FRESH_CONFIGURATION.match(expr))
            SERVED.setdefault(name,set()).add(has_none)
            if has_none and name in SERVES_BOTH:
                sub=[drop_fresh_fields(x,expr) for x in sub]
        if base_indent>8000: raise RecursionError('functions nest without end')
        inside=dict(entered)
        # a function placed under no slot (entered as the nearest of its type, or handed its places on) that
        # calls itself with its places unchanged calls itself where it is, as one placed under a slot does
        inside[('current',)]=(name,('slot',how[1]) if how and how[0]=='entering' else name if not how else ('self',name))
        if how and how[0] in ('enteringNearest','passing'):
            inside[('self',name)]=newname
            inside[('kept',('self',name))]=kept_labels
            inside[('nil',('self',name))]=nil_labels
        if not how: inside[name]=newname
        elif how[0]=='entering':
            inside[('slot',how[1])]=newname
            inside[('kept',('slot',how[1]))]=kept_labels
            inside[('nil',('slot',how[1]))]=nil_labels
            inside[('left',('slot',how[1]))]=left_out
            inside[('expr',('slot',how[1]))]=expr
        inside[('left out',)]=left_out
        inside[('sendable above',)]=entered.get(('sendable above',),False) or marker in NONISOLATED_MARKS
        inside[('shadowed',)]=shadowed
        # the names this copy binds for itself (its body's lets, closure parameters and the parameters it keeps),
        # with the keys a call beneath closes on it by: what a closing call may not hand as a capture
        inside[('scopes',)]=entered.get(('scopes',),())+((frozenset(k for k in inside if k not in entered),
            frozenset(label.strip('`') for label in kept_labels)|frozenset(b for x in body for b in names_bound(x))),)
        # entry 1+2 within a hoisted function: a function the records declare in this copy's body, handed its own
        # overrides, is instantiated where this body calls it, as mock()'s own are (the walk nests it there too)
        for local_name in local:
            # a function this copy declares reads this copy's own bindings: only scopes below it bind again
            inside[('declared at',local_name)]=len(inside[('scopes',)])
        sub=expand(sub,dict(hoisted,**local),base_indent+4,inside,below,visible|level,referenced)
        inst+=sub+[ind+'}']
        # find statement start in out
        k=len(out)
        cur_ind=len(line)-len(line.lstrip())
        if cur_ind>base_indent:
            k=len(out)-1
            while len(out[k])-len(out[k].lstrip())>base_indent: k-=1
        if key not in declared:
            if key in level:
                # entry 16: the walk declares a loop's members one after another, in the order this level
                # binds them (its own declaration order, which a second level of the loop may not share with
                # the first), before the first is bound. A level that builds two loops declares each loop's
                # members before that loop's first: a member joins the loop of a member its body calls or that
                # calls it.
                text_of=lambda body:'\n'.join(body)
                calls=lambda body,called:re.search(r'(?<![\w`])'+re.escape(called)+r'(?![\w`])',text_of(body))
                group=next((g for g in members if any(calls(inst,other) for other in g['names']) or any(calls(body,name) for _,body in g['members'])),None)
                if group is None:
                    group={'marker':MEMBERS+str(len(members)),'names':set(),'members':[]}
                    out.insert(k,group['marker'])
                    members.append(group)
                group['names'].add(name)
                group['members'].append((list(hoisted).index(name),inst))
            else:
                out[k:k]=inst
            declared.add(key)
        if how:
            newline=ONE_LINE_WRAPPER.sub(r'\1(\2)',newline)
            taking=ONE_LINE_CLOSURE.match(newline)
            if taking:
                lines[i:i+1]=three_lines(taking)
                continue
        lines[i]=newline
        # collapse 3-line wrapper closure
        mm=re.match(r'^\s*((?:try |await )*)(__safeDI_\w+)\(\)$',newline)
        if mm and out and out[-1].rstrip().endswith('> {') and i+1<len(lines) and lines[i+1].strip()=='}' and not mm.group(1):
            out[-1]=out[-1][:-2].rstrip()+'('+mm.group(2)+')'
            i+=2; continue
        # re-scan same line for more calls
        continue
    for group in members:
        at=out.index(group['marker'])
        out[at:at+1]=[line for _,inst in group['members'] for line in inst]
    return [line for line in out if not line.endswith(PLACED_ONLY)]
# entry 20, the places enum: the records write a wrapper's closure on one line where the function is handed the
# places; once the call hands nothing, the walk hands the wrapper the function itself
LEFT_OUT_CHOICE='__safeDI_entered.isLeftOut ? '
# entry 27 (lead, 11-28 08:00Z): one function serves a call that has a configuration and a call that has none.
# The records' function hands a default-valued parameter its configuration's field, so its copy for the call
# with none hands the field of a fresh configuration; the walk's copy there omits the argument. The argument is
# dropped only in a copy handed a fresh configuration, of a function another copy of which is handed one that is not
# (a function reached only left out was the defect half, and stays different), only where the value is the
# field, of the argument's own label, of the fresh configuration the copy was handed, and only where the walk's
# mock holds the line without the argument (one fact read from the walk).
SERVED={}
# entry 30: the functions of this mock that are handed nothing and read no configuration
NOTHING_HANDED=set()
def reads_no_configuration(body):
    # the label of a public mock call's argument, "safeDIOverrides:", is no read of a configuration
    return not any(re.search(r'safeDIOverrides(?!:)',x) or '__safeDI_entered' in x or HANDED in x for x in body)
WALK_LINES=set()
SERVES_BOTH=set()
# a fresh configuration, or the configuration it holds for a place beneath (as fresh as it is)
FRESH_CONFIGURATION=re.compile(r'^[\w.]+\.SafeDIMockConfiguration\(\)(?:\.\w+)*$')
FRESH_OVERRIDE_READ=re.compile(r'(?<![\w.])(?:[\w.]+\.SafeDIMockConfiguration|__safeDI_\w+_MockConfiguration)\(\)\.safeDIBuilder(?![\w(])')
def drop_fresh_fields(line,fresh):
    argument=re.compile(r'(, )?(?<![\w.`])(\w+): '+re.escape(fresh)+r'\.(\w+)(?![\w.(\[?!])(, )?')
    position=0
    while True:
        found=argument.search(line,position)
        if not found: return line
        before=line[:found.start()]
        if found.group(2)!=found.group(3) or not (found.group(1) or before.endswith('(')):
            position=found.end(2); continue
        dropped=before+(', ' if found.group(1) and found.group(4) else '')+line[found.end():]
        # the walk omits the argument of an initializer's default and hands that of a hand-written mock's, so
        # which this is is read from the walk: dropped only where the walk's mock holds the line without the
        # argument and does not hold the line with it
        if dropped.strip() not in WALK_LINES or line.strip() in WALK_LINES:
            position=found.end(2); continue
        ALSO_USED.append('27')
        line=dropped
        position=len(before)
def choose_left_out(line,left_out):
    """entry 20, places entered left out: `__safeDI_entered.isLeftOut ? A : B` in a function's copy is A where the
    copy's place is left out and B where it is not, which the copy's place decides once"""
    while LEFT_OUT_CHOICE in line:
        start=line.index(LEFT_OUT_CHOICE);k=start+len(LEFT_OUT_CHOICE);depth=0;colon=None
        while k<len(line):
            c=line[k]
            if c in '([{': depth+=1
            elif c in ')]}':
                if depth==0: break
                depth-=1
            elif depth==0 and c==',': break
            elif depth==0 and colon is None and line.startswith(' : ',k): colon=k
            k+=1
        if colon is None: raise SystemExit('a choice by whether a place is left out has no second value')
        values=line[start+len(LEFT_OUT_CHOICE):k]
        # the split at the first " : " is the choice's own only where no value holds a choice or a string
        if ' ? ' in values or '"' in values: raise SystemExit('a choice by whether a place is left out holds a choice or a string')
        line=line[:start]+(line[start+len(LEFT_OUT_CHOICE):colon] if left_out else line[colon+3:k])+line[k:]
    return line
def three_lines(taking):
    """entry 20, the places enum: a wrapper's closure whose call still hands arguments, on the walk's three lines"""
    return [taking.group(1)+taking.group(2)+' {',taking.group(1)+'    '+taking.group(3),taking.group(1)+'}']
ONE_LINE_CLOSURE=re.compile(r'^( *)(let .*>) \{ ((?:try |await )*__safeDI_\w+\(.+\)) \}$')
ONE_LINE_WRAPPER=re.compile(r'(>) \{ (__safeDI_\w+)\(\) \}$')
def names_bound(line):
    """every name a line may bind, taken widely (a name too many only refuses): a let, var or for, alone, in a
    tuple or in a pattern; a closure's parameters; a nested function's parameters"""
    found=set(re.findall(r'\b(?:let|var|for)\s+`?(\w+)`?',line))
    for group in re.findall(r'\b(?:let|var|for)\s*\(([^)]*)\)',line)+re.findall(r'\bcase\b[^:=]*?\(([^)]*)\)',line):
        found.update(re.findall(r'`?(\w+)`?',group))
    for group in re.findall(r'\{\s*\(([^)]*)\)\s*(?:async\s*)?(?:throws\s*)?(?:->[^{}]*?)?\bin\b',line):
        found.update(part.split(':')[0].split()[-1].strip('`') for part in split_top(group) if part.split(':')[0].split())
    for group in re.findall(r'\{\s*([\w`, ]+?)\s+in\b',line):
        found.update(re.findall(r'`?(\w+)`?',group))
    for group in re.findall(r'\bfunc [^(]+\((.*)\)(?: async| throws)* ->',line):
        found.update(part.split(':')[0].split()[-1].strip('`') for part in split_top(group) if part.split(':')[0].split())
    return found
def drop_nil_argument(newline,name,label):
    """the argument `label: nil` of a call of name dropped, where the call hands it"""
    call=re.search(r'(?<![\w.])'+re.escape(name)+r'\((.*)\)',newline)
    if not call: return newline
    arguments=split_top(call.group(1))
    absent=label.strip('`')+': nil'
    if absent not in arguments: return newline
    arguments.remove(absent)
    ALSO_USED.append('13')
    return newline[:call.start(1)]+', '.join(arguments)+newline[call.end(1):]
def reference(newline,name,hoisted,kept=(),rebound=frozenset()):
    """a call of a function declared above: an argument handed under its own name was a capture there"""
    call=re.search(r'(?<![\w.])'+re.escape(name)+r'\((.*)\)',newline)
    if not call: return newline
    labels=[part.split(':')[0] for part in split_top(FUNC.match(hoisted[name][0]).group(4))]
    labels=[label for label in labels if label not in kept]
    for a in split_top(call.group(1)):
        for label in labels:
            if a in (label+': '+label,label.strip('`')+': '+label) and label.strip('`') in rebound:
                raise SystemExit('a call that closes on a function hands it a name bound again since that function')
    kept=[a for a in split_top(call.group(1)) if not any(a in (label+': '+label,label.strip('`')+': '+label) for label in labels)]
    return newline[:call.start(1)]+', '.join(kept)+newline[call.end(1):]
def unhoist(text,walk=None,mock=None):
    mock=mock or MOCK
    lines=text.split('\n')
    res=[];i=0
    walk_mocks=mock_bodies(walk,mock)[1:] if walk is not None else []
    if len(walk_mocks)!=len(mock_bodies(text,mock))-1: walk_mocks=[]
    number=-1
    while i<len(lines):
        if mock.match(lines[i]):
            number+=1
            # entry 20, the places enum: the parameters the walk's functions declare in this mock, by indentation
            # and name, which decide only whether a parameter the records declare too is left declared
            WALK_PARAMETERS.clear();WALK_PLAIN.clear();WALK_LINES.clear()
            for walk_line in (walk_mocks[number].split('\n') if number<len(walk_mocks) else []):
                WALK_LINES.add(walk_line.strip())
                declared=FUNC.match(walk_line)
                if declared:
                    WALK_PARAMETERS.setdefault((len(declared.group(1)),declared.group(3)),set()).update(split_top(declared.group(4)))
                    if declared.group(2)=='func ': WALK_PLAIN.add((len(declared.group(1)),declared.group(3)))
            j=i
            while not lines[j].endswith('{'): j+=1
            end=j+1
            while lines[end]!='    }': end+=1
            body=lines[j+1:end]
            hoisted={};rest=[];k=0;nothing_handed={}
            while k<len(body):
                m=FUNC.match(body[k])
                if m and len(m.group(1))==8 and re.search(r'(^|, )(?:safeDIOverrides|__safeDI_\w+_loopConfiguration_*): ',m.group(4)):
                    e=block_end(body,k)
                    # entry 10: a public mock's guard line stands before the function that calls the mock
                    guard=rest.pop() if rest and GUARD.match(rest[-1]) else None
                    hoisted[m.group(3)]=(body[k],[b[12:] if b else b for b in body[k+1:e]],guard)
                    k=e+1
                elif m and len(m.group(1))==8 and reads_no_configuration(body[k+1:block_end(body,k)]) and all(re.match(r'^`?\w+`?: ',p) for p in split_top(m.group(4))):
                    # entry 30 (lead, 11-28 10:55Z): a function handed nothing that reads no configuration
                    e=block_end(body,k)
                    nothing_handed[m.group(3)]=(k,e)
                    rest.append(body[k]);k+=1
                else:
                    rest.append(body[k]);k+=1
            # entry 30: such a function is moved only where it captures nothing but mock()'s own parameters or,
            # as extended 17:25Z, a name mock()'s own body binds, where the function is declared after that
            # binding and nothing between the binding and the walk's nested place binds the name again, so that
            # both read one binding. That nothing between binds it is checked as more than asked: the mock's
            # whole body binds the name once (no second let or var, no parameter, no closure parameter).
            bound_by_mock={}
            for position,x in enumerate(body):
                b=re.match(r'        let `?(\w+)`?(?::| =)',x)
                if b: bound_by_mock.setdefault(b.group(1),position)
            # the functions mock()'s own level declares, each with the lines of its block
            level_functions=[]
            for position,x in enumerate(body):
                f=FUNC.match(x)
                if f and len(f.group(1))==8: level_functions.append((f.group(3),position,block_end(body,position)))
            # entry 30's exception (loops, 12-01 19:10Z): a function handed nothing that is a member of a loop of the
            # level's functions, whose body names the function itself through functions of the level, stays where
            # the records declare it, beside the loop's other members, as the walk declares a loop's members together
            # at the level (entry 16). Only the level's functions are followed: a function that names itself only
            # through a function declared elsewhere is no member of a loop of the level, and is moved as before.
            def names_in(start,stop,name):
                return any(re.search(r'(?<![\w.`])'+re.escape(name)+r'(?![\w`])',x) for x in body[start+1:stop])
            for nothing_name,(k,e) in list(nothing_handed.items()):
                called={nothing_name};frontier=[(k,e)];looped=False
                while frontier and not looped:
                    start,stop=frontier.pop()
                    for name,opens,closes in level_functions:
                        if not names_in(start,stop,name): continue
                        if name==nothing_name: looped=True;break
                        if name not in called:
                            called.add(name);frontier.append((opens,closes))
                if looped: del nothing_handed[nothing_name]
            for nothing_name,(k,e) in list(nothing_handed.items()):
                text_of=body[k+1:e]
                own=set(b.group(1) for b in (re.match(r'\s*let `?(\w+)`?(?::| =)',x) for x in text_of) if b)
                own|=set(p.split(':')[0].strip('`') for p in split_top(FUNC.match(body[k]).group(4)))
                # every function of mock()'s level that the moved function could come to be nested in: one that
                # names it, and one that names such a one
                reaching={nothing_name};grew=True
                while grew:
                    grew=False
                    for name,start,stop in level_functions:
                        if name in reaching: continue
                        if any(re.search(r'(?<![\w.`])'+re.escape(r)+r'(?![\w`])',x) for x in body[start+1:stop] for r in reaching):
                            reaching.add(name);grew=True
                for n,position in bound_by_mock.items():
                    if n in own or not any(re.search(r'(?<![\w.`])'+re.escape(n)+r'(?![\w`:])',x) for x in text_of): continue
                    binds=re.compile(r'\b(?:let|var|for) `?'+re.escape(n)+r'`?\b|\b(?:let|var|for)\s*\([^)]*\b'+re.escape(n)+r'\b|\{ *(?:[\w`, ]*, *)?`?'+re.escape(n)+r'`?(?: *,[\w`, ]*)? in\b|\bfunc [^(]+\((?:.*, )?(?:\w+ )?`?'+re.escape(n)+r'`?: ')
                    # mock() itself binds the name once (no parameter of mock() has it, since its body may not
                    # declare a parameter again), before the function; and no function the moved function could
                    # be nested in binds it, in its parameters or anywhere in its block. A function it cannot be
                    # nested in may bind the name for itself: that binding is never between the two reads.
                    at_level=sum(1 for x in body if re.match(r'        (?:let|var) `?'+re.escape(n)+r'`?\b',x))
                    inside=any(binds.search(x) for name,start,stop in level_functions if name in reaching and name!=nothing_name for x in body[start:stop])
                    if position>k or at_level!=1 or inside:
                        del nothing_handed[nothing_name]; break
            if nothing_handed:
                kept=[];k=0
                while k<len(rest):
                    m=FUNC.match(rest[k])
                    if m and len(m.group(1))==8 and m.group(3) in nothing_handed:
                        e=block_end(rest,k)
                        # entry 30 as extended (lead, 11-29 06:23Z): a public mock call's guard line travels with
                        # the function that makes the call. Such a function is moved only with the guard line of
                        # the one mock it calls standing just before it; with no guard line there (left behind), a
                        # guard line of another mock, or calls of two mocks, it is not moved, so the pair differs.
                        # A guard line before a function that calls no public mock is not that function's and stays.
                        called=set(c for x in rest[k+1:e] for c in PUBLIC_MOCK_CALL.findall(x))
                        guard=None
                        if called:
                            before=GUARD_OF.match(kept[-1]) if kept else None
                            if len(called)!=1 or not before or before.group(1) not in called:
                                del nothing_handed[m.group(3)]
                                kept.append(rest[k]);k+=1
                                continue
                            guard=kept.pop()
                        hoisted[m.group(3)]=(rest[k],[b[12:] if b else b for b in rest[k+1:e]],guard)
                        k=e+1
                    else:
                        kept.append(rest[k]);k+=1
                rest=kept
            NOTHING_HANDED.clear();NOTHING_HANDED.update(nothing_handed)
            SERVED.clear();SERVES_BOTH.clear()
            expanded=expand([choose_left_out(x,False) for x in rest],hoisted,8)
            both=set(served for served,ways in SERVED.items() if len(ways)==2)
            if both:
                # entry 27 needs every copy's placing, known only once the body is written out: written again
                SERVES_BOTH.update(both)
                expanded=expand([choose_left_out(x,False) for x in rest],hoisted,8)
            res+=lines[i:j+1]+expanded
            i=end
        else:
            res.append(lines[i]);i+=1
    return '\n'.join(res)
# entry 48 (public-mock lane, confirmed 11-30 00:47Z): a public mock's body is in its generated-only function, whose
# configured nodes the records build in functions handed their module-level configuration and declared once in that
# body, as 1+2's are in an internal mock's; the walk nests them and reads each field by its whole path. The same
# rewrite as 1+2, over the bodies of `__safeDI_mock`, whose signature takes `safeDIOverrides:` and no `safeDIBuilder:`
# (a configured type's construction function, in its own extension, takes the builder and is no mock's body).
PUBLIC_MOCK_BODY=re.compile(r'^    public (?:@\w+ )*static func __safeDI_mock\($')
def e48(text,walk=None):
    return unhoist(text,walk,PUBLIC_MOCK_BODY)
def e8_parameter_of_type(text,position,name,stated):
    # the parameter the flat form unwraps is declared `name: stated? = nil` in the signature of the function the binding
    # opens, so the binding's stated type is the declared type of every value it binds (lead, 12-01 18:24Z)
    lines=text[:position].split('\n')
    for k in range(len(lines)-1,-1,-1):
        if re.match(r'^\s*\) (?:(?:async |throws |rethrows )*)-> ',lines[k]) and k>0:
            continue
        if lines[k].rstrip().endswith('(') and re.search(r'\bfunc \w+\($',lines[k]):
            signature=[]
            for line in text[sum(len(l)+1 for l in lines[:k+1]):].split('\n'):
                if re.match(r'^\s*\)',line): break
                signature.append(line.strip())
            return name+': '+stated+'? = nil,' in signature or name+': '+stated+'? = nil' in signature
    return False
def e8(text,walk=None):
    # a binding whose value is built by a static method of the stated type; also where a flat parameter of the
    # binding's name comes first (`let x: T = if let x { x } else if let safeDIBuilder = …`), whose unwrapped value is
    # of that type too (a public mock's flat parameter, ship-set public mock corpus, 12-01)
    def f(m):
        if m.group(4).startswith('if let '+m.group(2)+' ') and not e8_parameter_of_type(m.string,m.start(),m.group(2),m.group(3)):
            return m.group(0)
        return m.group(1)+' = '+m.group(4) if re.search(r'else \{ (?:try |await )*'+re.escape(m.group(3))+r'\.[a-z_]\w*\(',m.group(0)+m.string[m.end():m.string.find('\n',m.end())]) else m.group(0)
    return re.sub(r'^(\s*let (\w+)): (.+?) = ((?:if let \2 \{ \2 \} else )?if let safeDIBuilder = )',f,text,flags=re.M)
# entry 48, as widened (lead, 12-01; G1): a child the public mock promotes, bound first from the value mock() takes
# (`let x: T = if let x { x } else …`), states its type where the walk's binding leaves it out. Rewritten only where
# the walk holds the same line without the annotation, so no other change on the line, and no other form of binding,
# is rewritten.
# An optional annotation changes the binding's type (not approved), so it is never rewritten. A binding whose else
# branch reads a builder (`else if let safeDIBuilder = …`) is entry 8's, which proves the type from the flat
# parameter's declaration, and is left to it.
E48_ANNOTATION=re.compile(r'^(\s*let (\w+)): ((?!Optional<)[^=]+?(?<![?!])) = (if let \2 \{ \2 \} else (?!if let safeDIBuilder = ).*)$')
def e48_annotation(text,walk=None):
    if walk is None: return text
    walk_lines=set(walk.split('\n'))
    out=[]
    for line in text.split('\n'):
        annotated=E48_ANNOTATION.match(line)
        if annotated and line not in walk_lines and annotated.group(1)+' = '+annotated.group(4) in walk_lines:
            line=annotated.group(1)+' = '+annotated.group(4)
        out.append(line)
    return '\n'.join(out)
def e9(text,walk=None):
    # entry 9: only a member of a path that starts at safeDIOverrides, so nothing else in the text is touched
    return re.sub(r'(safeDIOverrides(?:\.\w+)*)\.`(Type|Protocol)`',r'\1.\2',text)
def e6(text,walk=None):
    # entry 6: only an argument of a call the records wrote, of a type's initializer or static method or of
    # an override: `Type(_: value)`, `Type.mock(_: value)`, `safeDIBuilder(_: value)`
    out=[]
    for line in text.split('\n'):
        position=0
        while True:
            call=E6_CALL.search(line,position)
            if not call: break
            depth=0;end=None
            for k in range(call.end()-1,len(line)):
                if line[k] in '([': depth+=1
                elif line[k] in ')]':
                    depth-=1
                    if depth==0: end=k; break
            if end is None: break
            arguments=split_top(line[call.end():end])
            renamed=', '.join(a[3:] if a.startswith('_: ') else a for a in arguments)
            if arguments and renamed!=line[call.end():end]:
                line=line[:call.end()]+renamed+line[end:]
            position=call.end()
        out.append(line)
    return '\n'.join(out)
E6_CALL=re.compile(r'(?<![\w.`])(?:(?:[A-Z]\w*\.)*[A-Z]\w*(?:\.\w+)?|safeDIBuilder)\(')
E4=re.compile(r'^(\s*let \w+): ((?:Sendable)?(?:Erased)?Instantiator<.*>|(?:Sendable)?LazilyInstantiated<.*>) = \2')
def e4(text,walk=None):
    # a binding the walk writes with its type too, as a member of a loop of builders binds a builder under a rename,
    # is no difference and keeps its type
    stated=set(line.strip() for line in walk.split('\n')) if walk is not None else set()
    return '\n'.join(line if line.strip() in stated else E4.sub(r'\1 = \2',line) for line in text.split('\n'))
def e20(text,walk=None):
    # entry 20, cycle kind form c: the places list's declaration and the calls that hand it on are removed.
    # What a function then reads of its configuration, and every other line, stays in the byte comparison.
    PLACES_SEEN[0]=False
    # a module's file that declares the places' classes at file scope and binds no value (its configuration file,
    # where mocks are on) is read as a combined file's declaration, where the walk's file declares none
    if 'let __safeDI_entered = __safeDI_Entered(configuration: ())' in text or FILE_SCOPE_PLACES.search(text) and not (walk is not None and FILE_SCOPE_PLACES.search(walk)): return e20_places(text,walk)
    if 'struct __safeDI_EnteredPlaces {' not in text: return text
    lines=text.split('\n');out=[];i=0
    while i<len(lines):
        line=lines[i]
        if line.strip()=='struct __safeDI_EnteredPlaces {':
            i=block_end(lines,i)+1; continue
        if line.strip()=='let __safeDI_entered = __safeDI_EnteredPlaces()' or PLACE_LINE.match(line):
            i+=1; continue
        marked=NEAREST_LINE.match(line)
        if marked:
            out.append(marked.group(1)+NEAREST+' '+marked.group(2)+' '+marked.group(3)); i+=1; continue
        marked=NEAREST_PLACE_LINE.match(line)
        if marked:
            out.append(marked.group(1)+CONFIG+' '+marked.group(2)+' '+marked.group(3)); i+=1; continue
        line=re.sub(r'(, )?__safeDI_entered: __safeDI_EnteredPlaces(, )?',lambda m:', ' if m.group(1) and m.group(2) else '',line)
        line=re.sub(r'(, )?__safeDI_entered: __safeDI_entered(, )?',lambda m:', ' if m.group(1) and m.group(2) else '',line)
        out.append(line);i+=1
    return '\n'.join(out)
def places_declaration(sendable,enters_nearest,passes,leaves_out=False):
    """the lines a mock root declares its places with in the enum's text, as the generator writes them for its
    four arguments (MockEnteredSlot.mockEnteredPlacesDeclaration on claude/mock-kinds-integration 9ab71f445)"""
    handed='<Handed: Sendable>' if sendable else '<Handed>'
    carried=', isLeftOut: isLeftOut' if leaves_out else ''
    lines=[
        'nonisolated indirect enum __safeDI_Places: Sendable {' if sendable else 'indirect enum __safeDI_Places {',
        '    case none',
        '    case entered(slot: String?, entered: '+('any Sendable' if sendable else 'Any')+', above: __safeDI_Places)',
        '}',
        'nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {' if sendable else 'struct __safeDI_Entered<Configuration> {',
        '    let configuration: Configuration',
        '    var places = __safeDI_Places.none',
    ]
    if leaves_out:
        lines+=['    var isLeftOut = false',
                '    var leavingOut: __safeDI_Entered<Configuration> { .init(configuration: configuration, places: places, isLeftOut: true) }']
    lines+=[
        '    func entering'+handed+'(_ slot: String, _ handed: Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {',
        '        var nearest: __safeDI_Entered<Handed>?',
        '        var above = places',
        '        while case let .entered(enteredSlot, entered, next) = above {',
        '            if enteredSlot == slot || nearestOfType && nearest == nil, let entered = entered as? __safeDI_Entered<Handed> {',
        ('                if enteredSlot == slot { return .init(configuration: entered.isLeftOut ? handed : entered.configuration, places: above, isLeftOut: entered.isLeftOut) }' if leaves_out
         else '                if enteredSlot == slot { return .init(configuration: entered.configuration, places: above) }'),
        '                nearest = entered',
        '            }',
        '            above = next',
        '        }',
        ('        let entered = if let nearest, !nearest.isLeftOut { nearest } else { __safeDI_Entered<Handed>(configuration: handed'+carried+') }' if leaves_out
         else '        let entered = __safeDI_Entered<Handed>(configuration: nearest?.configuration ?? handed)'),
        ('        return .init(configuration: entered.configuration, places: .entered(slot: slot, entered: entered, above: places), isLeftOut: entered.isLeftOut)' if leaves_out
         else '        return .init(configuration: entered.configuration, places: .entered(slot: slot, entered: entered, above: places))'),
        '    }',
    ]
    if enters_nearest:
        lines+=['    func enteringNearest'+handed+'(_ handed: Handed) -> __safeDI_Entered<Handed> {',
                '        .init(configuration: handed, places: .entered(slot: nil, entered: __safeDI_Entered<Handed>(configuration: handed'+carried+'), above: places)'+carried+')',
                '    }']
    if passes:
        lines+=['    func passing'+handed+'(_ handed: Handed) -> __safeDI_Entered<Handed> {',
                '        .init(configuration: handed, places: places'+carried+')',
                '    }']
    return lines+['}','let __safeDI_entered = __safeDI_Entered(configuration: ())']
def places_declaration_classes(sendable, enters_nearest, passes, leaves_out, slot_count):
    """the lines a mock root declares its places with in the classes' text (the builder-loop lane's copy of
    MockEnteredSlot.mockEnteredPlacesDeclaration on claude/project-thread-wagbyr-nearest-of-type-lookup 9db2c5480,
    which its own self-test compares with the four texts SafeDIToolMockEnteredDeclarationTests pins)"""
    i = '    '
    place, configured, entered = '__safeDI_Place', '__safeDI_Configured', '__safeDI_Entered'
    handed = '<Handed: Sendable>' if sendable else '<Handed>'
    carried = ', isLeftOut: isLeftOut' if leaves_out else ''
    any_value = 'any Sendable' if sendable else 'Any'
    words = range(max(1, (slot_count + 63) // 64))
    # the plain form holds each configuration behind a reference made lazily, from what the call hands by autoclosure,
    # so a configuration nothing reads is never made (row 48); the Sendable form holds the configuration itself
    made = '__safeDI_Made'
    if sendable:
        lines = [
            'nonisolated struct %s<Configuration: Sendable>: Sendable {' % configured,
            i + 'let configuration: Configuration',
            '}',
        ]
    else:
        lines = [
            'final class %s<Configuration> {' % made,
            i + 'init(_ make: @escaping () -> Configuration) {',
            i * 2 + 'self.make = make',
            i + '}',
            i + 'lazy var configuration: Configuration = make()',
            i + 'let make: () -> Configuration',
            '}',
            'struct %s<Configuration> {' % configured,
            i + 'let made: %s<Configuration>' % made,
            '}',
        ]
    lines += [
        'nonisolated final class %s: Sendable {' % place if sendable else 'final class %s {' % place,
        i + 'let slot: Int?',
        i + 'let isNearestOfType: Bool',
        i + 'let configured: ' + any_value,
        i + 'let above: %s?' % place,
        i + 'let jump: %s?' % place,
        i + 'let nearestOfTypeAbove: %s?' % place,
        i + 'let configuredType: ObjectIdentifier',
        i + 'let nearestOfEachTypeAbove: [ObjectIdentifier: %s]' % place,
        i + 'let depth: Int',
    ]
    if leaves_out:
        lines.append(i + 'let isLeftOut: Bool')
    lines += [i + 'let entered%d: UInt64' % w for w in words]
    lines += [
        i + 'init(slot: Int?, isNearestOfType: Bool, configured: %s%s, above: %s?) {' % (any_value, ', isLeftOut: Bool' if leaves_out else '', place),
        i * 2 + 'self.slot = slot',
        i * 2 + 'self.isNearestOfType = isNearestOfType',
        i * 2 + 'self.configured = configured',
        i * 2 + 'self.above = above',
    ]
    if leaves_out:
        lines.append(i * 2 + 'self.isLeftOut = isLeftOut')
    lines += [
        i * 2 + 'let depthAbove = above?.depth ?? 0',
        i * 2 + 'let near = above?.jump',
        i * 2 + 'let nearDepth = near?.depth ?? 0',
        i * 2 + 'depth = depthAbove + 1',
        i * 2 + 'jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above',
        i * 2 + 'let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }',
        i * 2 + 'nearestOfTypeAbove = nearestAbove',
        i * 2 + 'configuredType = ObjectIdentifier(type(of: configured))',
        i * 2 + 'if isNearestOfType, let nearestAbove {',
        i * 3 + 'var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove',
        i * 3 + 'nearestOfEachType[nearestAbove.configuredType] = nearestAbove',
        i * 3 + 'nearestOfEachTypeAbove = nearestOfEachType',
        i * 2 + '} else {',
        i * 3 + 'nearestOfEachTypeAbove = [:]',
        i * 2 + '}',
        i * 2 + 'let word = slot.map { $0 >> 6 } ?? -1',
        i * 2 + 'let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0',
    ]
    lines += [i * 2 + 'entered%d = (above?.entered%d ?? 0) | (word == %d ? bit : 0)' % (w, w, w) for w in words]
    lines += [i + '}', i + 'func has(_ slot: Int) -> Bool {', i * 2 + 'let bit: UInt64 = 1 << UInt64(slot & 63)', i * 2 + 'switch slot >> 6 {']
    lines += [i * 2 + 'case %d: return entered%d & bit != 0' % (w, w) for w in words]
    lines += [i * 2 + 'default: return false', i * 2 + '}', i + '}', '}']
    if not sendable:
        return lines + places_entered_plain(enters_nearest, passes, leaves_out)
    lines += ['nonisolated struct %s<Configuration: Sendable>: Sendable {' % entered,
              i + 'let configuration: Configuration',
              i + 'var top: %s?' % place]
    if leaves_out:
        lines.append(i + 'var isLeftOut = false')
        lines.append(i + 'var leavingOut: %s<Configuration> { .init(configuration: configuration, top: top, isLeftOut: true) }' % entered)
    lines += [
        i + 'func nearest%s(_: Handed.Type) -> Handed? {' % handed,
        i * 2 + 'let type = ObjectIdentifier(%s<Handed>.self)' % configured,
        i * 2 + 'var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }',
        i * 2 + 'if let candidate = place, candidate.configuredType != type {',
        i * 3 + 'place = candidate.nearestOfEachTypeAbove[type]',
        i * 2 + '}',
        i * 2 + ('guard let place, let found = place.configured as? %s<Handed>, !place.isLeftOut else { return nil }' % configured if leaves_out
                 else 'guard let place, let found = place.configured as? %s<Handed> else { return nil }' % configured),
        i * 2 + 'return found.configuration',
        i + '}',
        i + 'func entering%s(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> %s<Handed> {' % (handed, entered),
        i * 2 + 'if var place = top, place.has(slot) {',
        i * 3 + 'while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {',
        i * 4 + 'place = next',
        i * 3 + '}',
        i * 3 + 'if let found = place.configured as? %s<Handed> {' % configured,
        i * 4 + ('return .init(configuration: place.isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)' if leaves_out
                 else 'return .init(configuration: found.configuration, top: place)'),
        i * 3 + '}',
        i * 2 + '}',
        i * 2 + 'if nearestOfType, let nearest = nearest(Handed.self) {',
        i * 3 + 'return .init(configuration: nearest, top: %s(slot: slot, isNearestOfType: true, configured: %s(configuration: nearest)%s, above: top))' % (place, configured, ', isLeftOut: false' if leaves_out else ''),
        i * 2 + '}',
        i * 2 + 'let configuration = handed()',
        i * 2 + 'return .init(configuration: configuration, top: %s(slot: slot, isNearestOfType: nearestOfType, configured: %s(configuration: configuration)%s, above: top)%s)' % (place, configured, carried, carried),
        i + '}',
    ]
    if enters_nearest:
        lines += [i + 'func enteringNearest%s(_ handed: Handed) -> %s<Handed> {' % (handed, entered),
                  i * 2 + '.init(configuration: handed, top: %s(slot: nil, isNearestOfType: true, configured: %s(configuration: handed)%s, above: top)%s)' % (place, configured, carried, carried),
                  i + '}']
    if passes:
        lines += [i + 'func passing%s(_ handed: Handed) -> %s<Handed> {' % (handed, entered),
                  i * 2 + '.init(configuration: handed, top: top%s)' % carried,
                  i + '}']
    return lines + ['}', 'let __safeDI_entered = %s(configuration: ())' % entered]
def places_entered_plain(enters_nearest, passes, leaves_out):
    """the plain form's `__safeDI_Entered` and the value mock() binds, after the places' class: the generator's text
    (MockEnteredSlot.mockEnteredPlacesDeclaration since row 48), as MockProgramEnteredPlaces.lines() holds it"""
    i = '    '
    place, configured, entered, made = '__safeDI_Place', '__safeDI_Configured', '__safeDI_Entered', '__safeDI_Made'
    left_out_parameter = ', isLeftOut: Bool = false' if leaves_out else ''
    carried = ', isLeftOut: isLeftOut' if leaves_out else ''
    lines = [
        'struct %s<Configuration> {' % entered,
        i + 'init(configuration: @autoclosure @escaping () -> Configuration, top: %s? = nil%s) {' % (place, left_out_parameter),
        i * 2 + 'self.init(made: %s(configuration), top: top%s)' % (made, carried),
        i + '}',
        i + 'init(made: %s<Configuration>, top: %s?%s) {' % (made, place, left_out_parameter),
        i * 2 + 'self.made = made',
        i * 2 + 'self.top = top',
    ]
    if leaves_out:
        lines.append(i * 2 + 'self.isLeftOut = isLeftOut')
    lines += [
        i + '}',
        i + 'let made: %s<Configuration>' % made,
        i + 'var configuration: Configuration { made.configuration }',
        i + 'let top: %s?' % place,
    ]
    if leaves_out:
        lines += [i + 'let isLeftOut: Bool',
                  i + 'var leavingOut: %s<Configuration> { .init(made: made, top: top, isLeftOut: true) }' % entered]
    lines += [
        i + 'func nearest<Handed>(_: Handed.Type) -> %s<Handed>? {' % made,
        i * 2 + 'let type = ObjectIdentifier(%s<Handed>.self)' % configured,
        i * 2 + 'var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }',
        i * 2 + 'if let candidate = place, candidate.configuredType != type {',
        i * 3 + 'place = candidate.nearestOfEachTypeAbove[type]',
        i * 2 + '}',
        i * 2 + ('guard let place, let found = place.configured as? %s<Handed>, !place.isLeftOut else { return nil }' % configured if leaves_out
                 else 'guard let place, let found = place.configured as? %s<Handed> else { return nil }' % configured),
        i * 2 + 'return found.made',
        i + '}',
        i + 'func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> %s<Handed> {' % entered,
        i * 2 + 'if var place = top, place.has(slot) {',
        i * 3 + 'while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {',
        i * 4 + 'place = next',
        i * 3 + '}',
        i * 3 + 'if let found = place.configured as? %s<Handed> {' % configured,
        i * 4 + ('return .init(made: place.isLeftOut ? %s(handed) : found.made, top: place, isLeftOut: place.isLeftOut)' % made if leaves_out
                 else 'return .init(made: found.made, top: place)'),
        i * 3 + '}',
        i * 2 + '}',
        i * 2 + 'if nearestOfType, let nearest = nearest(Handed.self) {',
        i * 3 + 'return .init(made: nearest, top: %s(slot: slot, isNearestOfType: true, configured: %s(made: nearest)%s, above: top))' % (place, configured, ', isLeftOut: false' if leaves_out else ''),
        i * 2 + '}',
        i * 2 + 'let made = %s(handed)' % made,
        i * 2 + 'return .init(made: made, top: %s(slot: slot, isNearestOfType: nearestOfType, configured: %s(made: made)%s, above: top)%s)' % (place, configured, carried, carried),
        i + '}',
    ]
    if enters_nearest:
        lines += [i + 'func enteringNearest<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> %s<Handed> {' % entered,
                  i * 2 + 'let made = %s(handed)' % made,
                  i * 2 + 'return .init(made: made, top: %s(slot: nil, isNearestOfType: true, configured: %s(made: made)%s, above: top)%s)' % (place, configured, carried, carried),
                  i + '}']
    if passes:
        lines += [i + 'func passing<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> %s<Handed> {' % entered,
                  i * 2 + '.init(made: %s(handed), top: top%s)' % (made, carried),
                  i + '}']
    return lines + ['}', 'let __safeDI_entered = %s(configuration: ())' % entered]
# entry 16 with entry 20: a loop member's level argument follows its places, as it follows its overrides
ENTERED_PARAMETER=re.compile(r'(^|, )__safeDI_entered: __safeDI_Entered<(.*)>((?:, __safeDI_\w+_loopConfiguration_*: [^,<>]*)?)$')
HANDS_ON=re.compile(r'__safeDI_entered: __safeDI_entered\.(leavingOut\.)?(entering|enteringNearest|passing)\(')
# a slot is a string in the enum's text and a number in the classes'
SLOT=re.compile(r'^(?:"((?:[^"\\])*)"|(\d+))$')
PLACES_FORM=['enum']
# the classes' declaration answers has() for slots below 64 per word it declares; a slot beyond is never found again
PLACES_SLOT_LIMIT=[0]
PLACES_SEEN=[False]
PLACES_FIRST_LINES={
    'indirect enum __safeDI_Places {':'enum',
    'nonisolated indirect enum __safeDI_Places: Sendable {':'enum',
    'struct __safeDI_Configured<Configuration> {':'classes',
    'final class __safeDI_Made<Configuration> {':'classes',
    'nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {':'classes',
}
FILE_SCOPE_PLACES=re.compile(r'^(?:struct __safeDI_Configured<Configuration>|final class __safeDI_Made<Configuration>) \{$',re.M)
def e20_places_declared_later(lines,walk):
    """entry 20 where mock() declares its places after the functions that enter them (the classes' text, written in
    mock()'s body just before `let __safeDI_entered`, below the functions the records lay out first): the form and
    slot limit the calls are read by are taken from that declaration, matched line for line as `e20_places` matches
    it, before the calls are read. Sets nothing where no declaration in the text is the generator's."""
    if PLACES_SEEN[0]: return
    for i,line in enumerate(lines):
        if line.strip() not in PLACES_FIRST_LINES: continue
        indent=line[:len(line)-len(line.lstrip())]
        sendable=line.strip().startswith('nonisolated')
        form=PLACES_FIRST_LINES[line.strip()]
        found=None
        for enters_nearest in (False,True):
            for passes in (False,True):
                for leaves_out in (False,True):
                    for words in ((1,) if form=='enum' else range(1,33)):
                        if form=='enum': candidate=places_declaration(sendable,enters_nearest,passes,leaves_out)
                        else: candidate=places_declaration_classes(sendable,enters_nearest,passes,leaves_out,64*words)
                        candidate=[indent+d if d else d for d in candidate]
                        if lines[i:i+len(candidate)]==candidate: found=64*words
        if found is None: return
        PLACES_FORM[0]=form
        PLACES_SLOT_LIMIT[0]=found
        PLACES_SEEN[0]=True
        return
def e20_places(text,walk=None):
    # entry 20, cycle kind form c with the places in an enum: the declaration is removed only where it is,
    # line for line, the text the generator writes; a function handed its configuration with the places takes
    # the configuration alone; a call that enters a place, or hands the places on, hands the configuration
    # alone, and how it handed it stays beside the argument for the function's copy to be placed by: a place
    # entered again under its slot is the enclosing function's, and a place that asks for the nearest of its
    # type takes that place's configuration. Every other line stays in the byte comparison.
    # the older text (a struct of places, read through marker lines that know no left-out place) never meets this one
    if 'struct __safeDI_EnteredPlaces {' in text: return text
    # beside the module's plain places, mock() declares the Sendable places its Sendable group is handed under names
    # of their own (MockEnteredPlacesDeclarationForm.sendableBesidePlain), which the walk, declaring no places, never
    # spells: read under the plain names, each declaration is the generator's text, and each call enters a place alike
    if '__safeDI_SendableConfigured<' in text:
        for named_apart,plain in (('__safeDI_SendablePlace','__safeDI_Place'),('__safeDI_SendableConfigured','__safeDI_Configured'),('__safeDI_SendableEntered','__safeDI_Entered'),('__safeDI_enteredSendable','__safeDI_entered')):
            text=re.sub(r'(?<![\w])'+named_apart+r'(?![\w])',plain,text)
    lines=text.split('\n');out=[];i=0;inside=None
    e20_places_declared_later(lines,walk)
    # whether the mock() being read has bound its places' value yet: a file of several mocks binds it once in each
    bound=False
    # whether a declaration removed with the #if DEBUG block it alone fills ended the file
    ends_file=False
    while i<len(lines):
        line=lines[i]
        if MOCK.match(line): bound=False
        if line.strip()=='let __safeDI_entered = __safeDI_Entered(configuration: ())' and not bound:
            # the module declares the plain places' types once, in the classes' text, at file scope, and mock() binds
            # only the value with none entered: its slots are the module's, of a count this text does not show
            if PLACES_SEEN[0] and PLACES_FORM[0]!='classes': return text
            if not PLACES_SEEN[0]:
                PLACES_FORM[0]='classes'
                PLACES_SLOT_LIMIT[0]=float('inf')
                PLACES_SEEN[0]=True
            bound=True
            i+=1; continue
        if line.strip() in PLACES_FIRST_LINES:
            indent=line[:len(line)-len(line.lstrip())]
            sendable=line.strip().startswith('nonisolated')
            form=PLACES_FIRST_LINES[line.strip()]
            found=None;combined=False
            for enters_nearest in (False,True):
                for passes in (False,True):
                    for leaves_out in (False,True):
                        # the classes' text grows by one line group per 64 slots; the enum's has no slot count
                        for words in ((1,) if form=='enum' else range(1,33)):
                            if form=='enum': candidate=places_declaration(sendable,enters_nearest,passes,leaves_out)
                            else: candidate=places_declaration_classes(sendable,enters_nearest,passes,leaves_out,64*words)
                            candidate=[indent+d if d else d for d in candidate]
                            if lines[i:i+len(candidate)]==candidate: found=candidate;limit=64*words
                            # a file that holds several modules' mocks (Bazel's and Tuist's combined output) declares
                            # the classes once at file scope, after its mocks, and each mock() binds the value itself
                            elif not indent and form=='classes' and not (walk is not None and FILE_SCOPE_PLACES.search(walk)) and candidate[-1]=='let __safeDI_entered = __safeDI_Entered(configuration: ())' and lines[i:i+len(candidate)-1]==candidate[:-1]:
                                found=candidate[:-1];limit=64*words;combined=True
            if found is None: return text
            PLACES_FORM[0]=form
            PLACES_SLOT_LIMIT[0]=max(limit,PLACES_SLOT_LIMIT[0]) if PLACES_SEEN[0] else limit
            PLACES_SEEN[0]=True
            i+=len(found)
            if combined:
                if out and out[-1]=='#if DEBUG' and i<len(lines) and lines[i]=='#endif':
                    # the declaration goes with the #if DEBUG block it alone fills
                    out.pop();i+=1
                    ends_file=lines[i:] in ([],[''])
                else:
                    # inside another block, it goes with the blank line before it
                    while out and not out[-1]: out.pop()
            continue
        f=FUNC.match(line)
        if f:
            parameter=ENTERED_PARAMETER.search(f.group(4))
            if parameter:
                inside=(len(f.group(1)),block_end(lines,i))
                line=f.group(1)+f.group(2)+f.group(3)+'('+f.group(4)[:parameter.start()]+parameter.group(1)+'safeDIOverrides: '+parameter.group(2)+parameter.group(3)+')'+f.group(5)+' {'
        if inside and i>inside[1]: inside=None
        while True:
            call=HANDS_ON.search(line)
            if not call: break
            depth=0
            for k in range(call.end()-1,len(line)):
                if line[k] in '([': depth+=1
                elif line[k] in ')]':
                    depth-=1
                    if depth==0: break
            else: return text
            parts=split_top(line[call.end():k])
            kind=call.group(2);leaving=bool(call.group(1))
            if kind=='entering':
                slot=SLOT.match(parts[0]) if parts else None
                asks=len(parts)==3 and parts[2]=='nearestOfType: true'
                if not slot or not (len(parts)==2 or asks): return text
                # a slot is a string in the enum's text, and in the classes' a number the declaration's words hold
                if not PLACES_SEEN[0] or (slot.group(2) is None)!=(PLACES_FORM[0]=='enum'): return text
                if slot.group(2) is not None and int(slot.group(2))>=PLACES_SLOT_LIMIT[0]: return text
                how=(kind,slot.group(1) if slot.group(1) is not None else slot.group(2),asks,leaving);handed=parts[1]
            else:
                if len(parts)!=1: return text
                how=(kind,None,False,leaving);handed=parts[0]
            HANDS.append(how)
            line=line[:call.start()]+'safeDIOverrides: '+HANDED+str(len(HANDS)-1)+HANDED+handed+line[k+1:]
        # a call inside a function that hands that function's places on unchanged calls the function at its own
        # place: the cycle closes on the place the function is (kept beside the argument as 'same')
        if inside:
            same=SAME_PLACE.search(line)
            if same:
                HANDS.append(('same',None,False,False))
                line=line[:same.start(1)]+'safeDIOverrides: '+HANDED+str(len(HANDS)-1)+HANDED+'__safeDI_entered.configuration'+line[same.end(1):]
        if inside: line=line.replace('__safeDI_entered.configuration','safeDIOverrides')
        out.append(line);i+=1
    if ends_file and walk is not None:
        # the block that ended the file leaves the blank lines around it, which the walk's file, holding no such
        # block, ends with as many of as it does: only blank lines at the end are read from the walk
        while out and not out[-1]: out.pop()
        walk_lines=walk.split('\n')
        out+=['']*(len(walk_lines)-len('\n'.join(walk_lines).rstrip('\n').split('\n')))
    return '\n'.join(out)
SAME_PLACE=re.compile(r'\b__safeDI_\w+\((?:[^()]*, )?(__safeDI_entered: __safeDI_entered)\)')
NEAREST_LINE=re.compile(r'^( +)let __safeDI_entered = __safeDI_entered\.entering\((__safeDI_nearest\w+): \.init\((.+), above: __safeDI_entered\)\)$')
NEAREST_PLACE_LINE=re.compile(r'^( +)let __safeDI_place = __safeDI_entered\.\w+ \?\? \.init\(__safeDI_entered\.(__safeDI_nearest\w+)\?\.configuration \?\? (.+), above: __safeDI_entered\)$')
PLACE_LINE=re.compile(r'^ +let (?:__safeDI_place = __safeDI_entered\.\w+ \?\? \.init\(safeDIOverrides, above: __safeDI_entered\)|safeDIOverrides = __safeDI_place\.configuration|__safeDI_entered = __safeDI_place\.enteredAbove\.entering\(\w+: __safeDI_place\))$')
def mock_bodies(text,mock=None):
    """the text cut before each mock function, so that a fact is read from the walk's text of the same mock"""
    mock=mock or MOCK
    parts=[[]]
    for line in text.split('\n'):
        if mock.match(line): parts.append([])
        parts[-1].append(line)
    return ['\n'.join(part) for part in parts]
def per_mock(rewrite):
    def whole(text,walk):
        ours=mock_bodies(text);theirs=mock_bodies(walk)
        if len(ours)!=len(theirs): return text
        return '\n'.join(rewrite(a,b) for a,b in zip(ours,theirs))
    return whole
MOCK=re.compile(r'^    (?:public )?(?:@\w+ )*static func mock\(')
LOCAL=re.compile(r'^( *)let (__safeDI_(\w+?)__(?:overrides|(?:\w+_)?safeDIBuilder)) = (safeDIOverrides(?:\.\w+)+)$')
NESTED_FUNCTION=re.compile(r'^( *)(?:@Sendable )?(?:nonisolated )?func (\w+|`[^`]+`)\(.*\{$')
CLOSURE_OPEN=re.compile(r'(?:[>(=,:]|\bin|^)\s*\{')
def e23_closure_spans(line):
    # the spans of a line inside a closure literal it opens: a brace after a generic argument list, an opening
    # parenthesis, an assignment, a comma, a colon or nothing, never a statement's brace (if, else, func)
    spans=[]
    for opening in CLOSURE_OPEN.finditer(line):
        start=opening.end()-1
        depth=0
        for k in range(start,len(line)):
            if line[k]=='{': depth+=1
            elif line[k]=='}':
                depth-=1
                if not depth: break
        spans.append((start,k+1 if depth==0 else len(line)))
    return spans
E23_BEFORE=[]
# the functions of the mock being rewritten that the records' own text hands its configuration in Sendable places
E23_SENDABLE_PLACES=set()
SENDABLE_PLACE_FUNCTION=re.compile(r'^ *(?:@Sendable )?(?:nonisolated )?func (__safeDI_\w+)\(__safeDI_entered: __safeDI_SendableEntered<')
# entry 73 (checks lead, 12-01, seed 114 of the seam and public mock corpora): the functions of the mock being
# rewritten that the records' own text hands an `__safeDI_Entered` the same text declares Sendable
E73_SENDABLE_ENTERED=set()
SENDABLE_ENTERED_DECLARATION=re.compile(r'^ *nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable \{$')
ENTERED_FUNCTION=re.compile(r'^ *(?:@Sendable )?(?:nonisolated )?func (__safeDI_\w+)\((?:[^()]*, )?__safeDI_entered: __safeDI_Entered<')
def e73_sendable_entered(original):
    # the functions of one mock's records' text that take a Sendable `__safeDI_Entered`, where that text declares it
    lines=original.split('\n')
    if not any(SENDABLE_ENTERED_DECLARATION.match(line) for line in lines): return set()
    return set(m.group(1) for m in map(ENTERED_FUNCTION.match,lines) if m)
def e23_captures_sendable_place(function):
    # whether the records' own text of this mock builds the function in Sendable places: a read deferred inside it
    # then captures the function's __safeDI_SendableEntered, whose configuration the generator proved Sendable, not the
    # mock's configuration that the rewritten text spells (the actor tests' shapes, 23-sendable-places)
    if function in E23_SENDABLE_PLACES: return True
    # entry 73: a function handed an `__safeDI_Entered` its mock declares Sendable captures that value, which reads the
    # place's configuration (entry 20 spells it as a path of the mock's configuration), and never the configuration
    # itself; the walk reads the place's override into a local before its function, which is the same value, since
    # the configuration is a constant of the mock
    if function in E73_SENDABLE_ENTERED:
        ALSO_USED.append('73')
        return True
    return False
def e23_overrides_sendable(lines,before):
    # whether the configuration of the mock whose body holds lines[before] is Sendable: its struct, the nearest
    # SafeDIOverrides declared before, states Sendable, or is not public and stores its fields in a Sendable class
    lines=E23_BEFORE+lines[:before+1]
    for k in range(len(lines)-1,-1,-1):
        declaration=re.match(r'^ *((?:\w+ )*)struct SafeDIOverrides\b(.*)\{$',lines[k])
        if not declaration: continue
        if 'Sendable' in declaration.group(2): return True
        if 'public' in declaration.group(1).split(): return False
        storage=next((l for l in lines[k+1:] if re.match(r'^ *(?:private )?final class __safeDI_Storage\b',l)),'')
        return bool(re.search(r':\s*Sendable\s*\{$',storage))
    return False
def e23_defers_read(lines,start,end,reads):
    # whether a read of the override in lines[start:end] runs later than the function's own body: inside a
    # nested function that the body names as a value (handed to a wrapper) rather than calls, or inside a
    # closure literal, on one line or opened at the end of one
    deferred=set()
    for k in range(start,end):
        nested=NESTED_FUNCTION.match(lines[k])
        opened=WRAPPED_CALL_OPEN.match(lines[k]) or (lines[k].rstrip().endswith('{') and any(b==len(lines[k].rstrip()) for _,b in e23_closure_spans(lines[k].rstrip())))
        if nested:
            name=re.compile(r'(?<![\w.])'+re.escape(nested.group(2))+r'(?![\w(])')
            closing=block_end(lines,k)
            if any(name.search(b) for b in lines[start:k]+lines[closing+1:end]): deferred.update(range(k+1,closing))
        elif opened:
            deferred.update(range(k+1,block_end(lines,k)))
    for k in range(start,end):
        for read in reads.finditer(lines[k]):
            if k in deferred: return True
            if any(a<read.start()<b for a,b in e23_closure_spans(lines[k])): return True
    return False
def e3(text,walk):
    # entry 3: the walk reads an actor's overrides into a local before the actor's function, and the records
    # read a local wherever a function is handed its overrides in a closure. Which places the walk gives a
    # local is a fact read from the walk's text of the same mock; each local must find its function here.
    lines=text.split('\n')
    walk_lines=walk.split('\n')
    walk_locals=set(l.strip() for l in walk_lines if LOCAL.match(l))
    # entry 17: a local only the records declare is written out as its path only where the walk declares a
    # local of the same name in this mock, which is where an actor's function builds the same node
    walk_local_names=set(LOCAL.match(l).group(2) for l in walk_lines if LOCAL.match(l))
    i=0
    while i<len(lines):
        local=LOCAL.match(lines[i])
        if local and lines[i].strip() not in walk_locals and local.group(2) in walk_local_names:
            ALSO_USED.append('17')
            indent=len(local.group(1))
            name=re.compile(r'(?<![\w.])'+re.escape(local.group(2))+r'(?!\w)')
            del lines[i]
            k=i
            while k<len(lines) and (not lines[k].strip() or len(lines[k])-len(lines[k].lstrip())>=indent):
                again=LOCAL.match(lines[k])
                if again and again.group(2)==local.group(2):
                    # a function nested here declares the name again: its lines read its own local
                    hidden=len(again.group(1));k+=1
                    while k<len(lines) and (not lines[k].strip() or len(lines[k])-len(lines[k].lstrip())>=hidden): k+=1
                    continue
                lines[k]=name.sub(local.group(4),lines[k]);k+=1
        else: i+=1
    records_names=set(LOCAL.match(l).group(2) for l in lines if LOCAL.match(l))
    for line in walk_lines:
        local=LOCAL.match(line)
        if not local: continue
        indent,_,label,path=local.groups()
        if not local.group(2).endswith('__overrides'):
            # entry 23: in a mock whose root is an actor the walk reads a plain node's override into a local
            # before the node's function, and the records' function reads the field. That the walk does so is
            # a fact read from the walk's text; the local must find its function here, and the name must be
            # declared nowhere in the records' text of this mock.
            if local.group(2) in records_names: continue
            for i,candidate in enumerate(lines):
                f=FUNC.match(candidate)
                if not (f and f.group(1)==indent and f.group(3)=='__safeDI_'+label): continue
                if i and lines[i-1]==line: continue
                e=block_end(lines,i)
                reads=re.compile(re.escape(path)+r'(?![\w.])')
                if not any(reads.search(b) for b in lines[i+1:e]): continue
                # a read the records make later, in a function handed on as a value or in a closure, captures the
                # mock's configuration, which the walk's read into a local first does not: where that configuration
                # is not Sendable, what is built with the capture cannot be sent to an actor, and the texts differ
                if not e23_overrides_sendable(lines,i) and e23_defers_read(lines,i+1,e,reads) and not e23_captures_sendable_place(f.group(3)): continue
                lines[i+1:e]=[reads.sub(local.group(2),b) for b in lines[i+1:e]]
                lines.insert(i,line)
                ALSO_USED.append('23')
                break
            continue
        for i,candidate in enumerate(lines):
            f=FUNC.match(candidate)
            if not (f and f.group(1)==indent and f.group(3)=='__safeDI_'+label): continue
            if i and lines[i-1]==line: continue
            e=block_end(lines,i)
            reads=re.compile(re.escape(path)+r'(?=\.)')
            if not any(reads.search(b) for b in lines[i+1:e]): continue
            lines[i+1:e]=[reads.sub('__safeDI_'+label+'__overrides',b) for b in lines[i+1:e]]
            lines.insert(i,line)
            ALSO_USED.append('3')
            break
        else:
            lines=e3_moved_out(lines,walk_lines,line,local)
    return '\n'.join(lines)
def e11_nested(text,walk):
    """entry 11 widened by scope (lead, 12-01 08:21Z; corpus seed 3207): a type built under the label its own child is built
    under too (`Root` builds `T2` as `t0Builder`, `T2` builds `T0` as `t0Builder`). The records declare the child's
    function at mock()'s level named apart, `__safeDI_t0Builder_`, beside the parent's `__safeDI_t0Builder`; the walk
    nests it, named `__safeDI_t0Builder`, in the parent's function that calls it. The function named apart is moved into
    that function, first among its nested functions in the order the comparable text sorts them, under the parent's
    name, and its uses there follow. Only where it takes no parameter; where every use of it is in the one function of
    mock()'s level named as its stem, the parent's; where that function reads its own name nowhere, which the moved
    function would then hide; and where the moved function reads no name the parent's body or parameters bind, which
    it would then read in their place. Where the walk does not nest such a function, the texts still differ."""
    lines=text.split('\n')
    changed=True
    while changed:
        changed=False
        top=[]
        for i,line in enumerate(lines):
            f=FUNC.match(line)
            if f and len(f.group(1))==8: top.append((i,block_end(lines,i),f))
        for start,end,f in top:
            name=f.group(3)
            if not name.endswith('_') or name.endswith('__') or f.group(4): continue
            stem=name[:-1]
            parents=[(s0,e0,g) for s0,e0,g in top if g.group(3)==stem]
            if len(parents)!=1: continue
            p_start,p_end,parent=parents[0]
            use=re.compile(r'(?<![\w.`])'+re.escape(name)+r'(?![\w`])')
            uses=[k for k,x in enumerate(lines) if use.search(x) and k!=start]
            if not uses or any(not (p_start<k<p_end) for k in uses): continue
            own=re.compile(r'(?<![\w.`])'+re.escape(stem)+r'(?![\w`])')
            if any(own.search(lines[k]) for k in range(p_start+1,p_end)): continue
            body=lines[start+1:end]
            bound=set(part.split(':')[0].split()[-1].strip('`') for part in split_top(parent.group(4)) if part.split(':')[0].split())
            for k in range(p_start+1,p_end): bound|=names_bound(lines[k])
            # a name the moved function binds itself is its own there too (`if let safeDIBuilder`)
            for x in body: bound-=names_bound(x)
            if any(re.search(r'(?<![\w.$`])`?'+re.escape(label)+r'`?(?![\w`:])',x) for label in bound for x in body): continue
            moved=[' '*12+lines[start].lstrip().replace(name+'(',stem+'(',1)]+[('    '+x if x else x) for x in body]+[' '*12+'}']
            inner=[use.sub(stem,x) for x in lines[p_start+1:p_end]]
            # the parent's nested functions in the comparable text's order, before its statements
            functions=[moved];k=0
            while k<len(inner) and FUNC.match(inner[k]) and len(FUNC.match(inner[k]).group(1))==12:
                e=block_end(inner,k);functions.append(inner[k:e+1]);k=e+1
            inner=[x for fn in sorted(functions,key='\n'.join) for x in fn]+inner[k:]
            parent_block=[lines[p_start]]+inner+[lines[p_end]]
            rest=[]
            for k,x in enumerate(lines):
                if start<=k<=end: continue
                if k==p_start: rest+=parent_block
                elif p_start<k<=p_end: continue
                else: rest.append(x)
            lines=rest;changed=True
            break
    return '\n'.join(lines)
def e3_moved_out(lines,walk_lines,line,local):
    """entry 3 where the texts are laid out for comparing: the walk's local stays in the function that declares it,
    and the functions that read it are moved out of that function, so none follows the local at its indent. The
    records' function of the same header as the walk's declaring one declares the local where the walk's does, and
    each records' function of the same header as a walk's function that reads the local reads it in place of its
    path. The local is a `let` of a path of the mock's overrides, so a read of the path is the same value wherever no
    function between takes overrides of its own; a records' text whose functions take them, or that reads the path
    anywhere else, is left as it is."""
    indent,name,_,path=local.groups()
    if any(name in x for x in lines): return lines
    if any(FUNC.match(x) and 'safeDIOverrides: ' in x for x in lines): return lines
    at=walk_lines.index(line)
    header=next((k for k in range(at-1,-1,-1) if FUNC.match(walk_lines[k]) and FUNC.match(walk_lines[k]).group(1)==indent[:-4]),None)
    if header is None: return lines
    reading=[k for k,x in enumerate(walk_lines) if FUNC.match(x) and any(re.search(r'(?<![\w.])'+re.escape(name)+r'\.',b) for b in walk_lines[k+1:block_end(walk_lines,k)])]
    if not reading: return lines
    def only(header_line):
        found=[k for k,x in enumerate(lines) if x==header_line]
        return found[0] if len(found)==1 else None
    declaring=only(walk_lines[header])
    if declaring is None: return lines
    reads=re.compile(re.escape(path)+r'(?=\.)')
    replaced=set()
    result=list(lines)
    for k in reading:
        r=only(walk_lines[k])
        if r is None: return lines
        end=block_end(result,r)
        for b in range(r+1,end):
            if reads.search(result[b]):
                result[b]=reads.sub(name,result[b]);replaced.add(b)
    # every read of the path the records make is one the walk makes through the local
    if any(reads.search(x) for b,x in enumerate(result) if b not in replaced): return lines
    if not replaced: return lines
    result.insert(declaring+(at-header),line)
    ALSO_USED.append('3')
    return result
E11_BEFORE=[]
def e11(text,walk):
    # entry 11: a function the records name apart with a trailing underscore, where the walk's nested
    # function of the same name hides the outer one. Whether the walk names it apart too is a fact read
    # from the walk's text of the same mock.
    for name in sorted(set(re.findall(r'func (__safeDI_\w+?_)\(',text))):
        # a name the walk tells apart by a type suffix stays apart here, for entry 21 to rename as one name
        if re.search(r'func '+re.escape(name.rstrip('_'))+r'_\w+\(',walk): continue
        if not re.search(r'(?<!\w)'+re.escape(name)+r'\(',walk):
            E11_BEFORE.append((name[:-1],text))
            text=re.sub(r'(?<![\w.])'+re.escape(name)+r'(?=[(),\n])',name[:-1],text)
    return text
def e11_into_caller(text):
    """entry 11 into caller (checks lead, 12-01, 3345_Root0 of the base corpus with every switch on): where entry 11 gives a
    function named apart the name of another function of mock()'s body, the walk declares that other function first
    in the one function of the body that calls it, so that its name hides the outer one. Read from the records' text
    before entry 11 renamed: the body's function of that name, called only inside one other function of the body
    (a function nested anywhere that declares the name again reads its own), is moved there, first. Its text is
    unchanged, and the records called it under a name nothing else declared, so the move changes which function no
    call reaches."""
    for name,before in E11_BEFORE:
        lines=before.split('\n')
        declared=[i for i,l in enumerate(lines) if l.startswith('        func '+name+'(') or l.startswith('        @Sendable nonisolated func '+name+'(')]
        if len(declared)!=1: continue
        start=declared[0];end=block_end(lines,start)
        header=lines[start]
        call=re.compile(r'(?<![\w.])'+re.escape(name)+r'(?![\w])')
        # the spans of functions, nested anywhere, that declare the name again: their uses are their own
        hidden=set()
        for i,l in enumerate(lines):
            if i!=start and re.match(r'^ +(?:@Sendable nonisolated )?func '+re.escape(name)+r'\(',l) and not l.startswith('        f') and not l.startswith('        @'):
                indent=len(l)-len(l.lstrip())
                k=i-1
                while k>=0 and not (FUNC.match(lines[k]) and len(FUNC.match(lines[k]).group(1))<indent): k-=1
                if k>=0: hidden.update(range(k,block_end(lines,k)+1))
        callers=set()
        for i,l in enumerate(lines):
            if start<=i<=end or i in hidden or not call.search(l): continue
            k=i
            while k>=0 and not (FUNC.match(lines[k]) and len(FUNC.match(lines[k]).group(1))==8): k-=1
            callers.add(FUNC.match(lines[k]).group(3) if k>=0 and block_end(lines,k)>=i else None)
        if len(callers)!=1 or None in callers: continue
        caller=callers.pop()
        if caller==name: continue
        out=text.split('\n')
        at=[i for i,l in enumerate(out) if l==header]
        callers_at=[i for i,l in enumerate(out) if FUNC.match(l) and len(FUNC.match(l).group(1))==8 and FUNC.match(l).group(3)==caller]
        if len(at)!=1 or len(callers_at)!=1: continue
        f_start=at[0];f_end=block_end(out,f_start)
        moved=['    '+l if l else l for l in out[f_start:f_end+1]]
        c=callers_at[0]
        rest=out[:f_start]+out[f_end+1:]
        c=c if c<f_start else c-(f_end+1-f_start)
        text='\n'.join(rest[:c+1]+moved+rest[c+1:])
        ALSO_USED.append('11 into caller')
    return text
def takes_overrides(lines,i):
    """whether the function at line i, or a function it is nested in, has a parameter named safeDIOverrides:
    there the walk's line would read that function's configuration, not mock()'s, so the pair stays different"""
    indent=len(lines[i])-len(lines[i].lstrip())
    for k in range(i,-1,-1):
        f=FUNC.match(lines[k])
        if f and len(f.group(1))<=indent:
            if len(f.group(1))<indent or k==i:
                if re.search(r'(^|, )safeDIOverrides: ',f.group(4)): return True
                indent=len(f.group(1))
        if MOCK.match(lines[k]): break
    return False
def e5(text,walk):
    # entry 5 as ruled 17:35Z: a dependency nothing fulfills is an ordinary read, which the records bind once in
    # mock() before its nodes and the walk binds first in each function of a type that declares it. Which
    # functions those are is a fact read from the walk's text of the same mock.
    lines=text.split('\n')
    walk_lines=walk.split('\n')
    walk_at_root=set(l for l in walk_lines if UNAVAILABLE.match(l) and l.startswith('        l'))
    lines=placed_as_the_walk_places(lines,walk_lines,walk_at_root)
    bound=set()
    for i in range(len(lines)-1,-1,-1):
        binding=UNAVAILABLE.match(lines[i])
        if not (binding and lines[i].startswith('        l')): continue
        bound.add(lines[i].strip())
        if lines[i] in walk_at_root: continue
        del lines[i]
        if binding.group(1)!=binding.group(3): continue
        # a binding named apart: the function that declares the label reads it under the label
        for k in range(len(lines)):
            renamed=re.match(r'^( +let \w+: '+re.escape(binding.group(2))+' = )'+re.escape(binding.group(1))+'$',lines[k])
            if renamed:
                lines[k]=renamed.group(1)+'safeDIOverrides.'+binding.group(1)
                bound.add(lines[k].strip())
    if not bound: return text
    for k in range(1,len(walk_lines)):
        if not (UNAVAILABLE.match(walk_lines[k]) and walk_lines[k].strip() in bound): continue
        # the walk binds it where the type declares it: first in the function, or after the line before it there
        indent=len(walk_lines[k])-len(walk_lines[k].lstrip())
        head=k-1
        while head>=0 and not (FUNC.match(walk_lines[head]) and len(FUNC.match(walk_lines[head]).group(1))==indent-4):
            if walk_lines[head].strip() and len(walk_lines[head])-len(walk_lines[head].lstrip())<indent: head=-1
            else: head-=1
        if head<0: continue
        i=0
        while i<len(lines):
            if lines[i]==walk_lines[head] and not takes_overrides(lines,i):
                end=block_end(lines,i)
                if head==k-1:
                    if i+1<len(lines) and lines[i+1]!=walk_lines[k]:
                        if end==i+2:
                            # the function's one expression becomes its last statement
                            only=lines[i+1]
                            lines[i+1]=only[:len(only)-len(only.lstrip())]+'return '+only.lstrip()
                        lines.insert(i+1,walk_lines[k])
                else:
                    for at in range(i+1,end):
                        if lines[at]==walk_lines[k-1] and lines[at+1]!=walk_lines[k]:
                            lines.insert(at+1,walk_lines[k]); break
            i+=1
    return '\n'.join(lines)
UNAVAILABLE=re.compile(r'^ +let (\w+): (.+\?) = safeDIOverrides\.(\w+)$')
def placed_as_the_walk_places(lines,walk_lines,walk_at_root):
    """entry 5 as ruled 11-29 18:30Z: a dependency nothing fulfills that both texts bind in mock()'s body may be bound
    at another point there, where no line between the two points reads its name: the records' binding moves to
    just after the line the walk binds it after. A binding the walk does not hold once, a line before it that the
    records do not hold once, or a read of the name between the two points leaves the texts as they are."""
    for line in sorted(walk_at_root):
        name=UNAVAILABLE.match(line).group(1)
        if lines.count(line)!=1 or walk_lines.count(line)!=1: continue
        k=walk_lines.index(line)
        old=lines.index(line)
        rest=lines[:old]+lines[old+1:]
        if rest.count(walk_lines[k-1])!=1: continue
        new=rest.index(walk_lines[k-1])+1
        if new==old: continue
        between=rest[min(old,new):max(old,new)]
        read=re.compile(r'(?<![\w.])'+re.escape(name)+r'(?!\w)')
        if any(read.search(l) for l in between): continue
        lines=rest[:new]+[line]+rest[new:]
    return lines
TWO_VARIANTS_APPROVED=True
def e21(text,walk):
    # entry 21: the walk names a nested function apart by its type (__safeDI_x_Type) where the records'
    # function is __safeDI_x or __safeDI_x_, and, where the walk's function is nested out of sight of the one
    # it would hide, keeps the plain name (__safeDI_x) where the records' is __safeDI_x_. Line by line, a name
    # of the records is given the walk's name only where the walk declares a function of that name, and the
    # mock's texts must otherwise have the same lines. As ruled 2026-11-28 04:02Z the name is mapped per
    # enclosing function: every use of one declaration of the records becomes one name of the walk, so a call
    # that names another function than the walk's call does leaves the texts different. Two declarations
    # given one name must not be confused: where one is declared inside the other's block, no use of the
    # outer one may stand inside the inner one's block, and two in one block are refused.
    lines=text.split('\n');walk_lines=walk.split('\n')
    if len(lines)!=len(walk_lines): return text
    declared=set(FUNC.match(l).group(3) for l in walk_lines if FUNC.match(l))
    name=re.compile(r'(?<![\w.])__safeDI_\w+')
    def indent(i): return len(lines[i])-len(lines[i].lstrip()) if lines[i].strip() else 10**6
    def block(d):
        """the first and last line of the block a declaration at line d stands in"""
        n=indent(d);first=d;last=d
        while first>0 and indent(first-1)>=n: first-=1
        while last+1<len(lines) and indent(last+1)>=n: last+=1
        return first,last
    declarations={}
    for i,line in enumerate(lines):
        f=FUNC.match(line)
        if f: declarations.setdefault(f.group(3),[]).append((i,)+block(i))
    def declaration(x,i):
        """the declaration of x a use at line i names: the innermost block that holds both"""
        holding=[d for d in declarations.get(x,()) if d[1]<=i<=d[2]]
        return max(holding,key=lambda d:d[1]) if holding else None
    renamed={};uses={};names_by_key={}
    returns={}
    walk_declarations={}
    for i,line in enumerate(walk_lines):
        f=FUNC.match(line)
        if f: walk_declarations.setdefault(f.group(3),[]).append(i)
    for line in lines:
        f=FUNC.match(line)
        if f: returns.setdefault(f.group(3),set()).add(f.group(5))
    for i,(ours,theirs) in enumerate(zip(lines,walk_lines)):
        a=name.findall(ours);b=name.findall(theirs)
        if len(a)!=len(b): return text
        for x,y in zip(a,b):
            apart=y.startswith(x.rstrip('_')+'_') and len(y)>len(x)
            plain=x.endswith('_') and not x.endswith('__safeDI_') and y==x[:-1]
            # two variants of one node (the records' two functions of one label return one type): the design
            # thread, which keeps the list, reads the lead's 04:02Z ruling as covering them (04:14Z); set the
            # switch off to hold such pairs different again
            if plain and not TWO_VARIANTS_APPROVED and returns.get(x,set())&returns.get(x.rstrip('_'),set()): return text
            if not (x==y or ((apart or plain) and y in declared)): return text
            key=(x,declaration(x,i))
            names_by_key.setdefault(key,[]).append((i,y))
            uses.setdefault(y,{}).setdefault(key,[]).append(i)
    # every use of one declaration of the records is given one name of the walk, but for entry 61's
    reused={};shared_lines=set()
    for key,named in names_by_key.items():
        names=set(y for _,y in named)
        if len(names)==1:
            renamed[key]=named[0][1]
            continue
        found=e61_reuses(key,named,lines,walk_lines,declarations,walk_declarations)
        if found is None: return text
        renamed[key],reused[key]=found
        shared_lines.add(key[1][0])
        if '61' not in ALSO_USED: ALSO_USED.append('61')
    for y,by_declaration in uses.items():
        keys=list(by_declaration)
        for inner in keys:
            for outer in keys:
                if inner==outer: continue
                if inner[1] is None or outer[1] is None:
                    if inner[1] is None and outer[1] is None: return text
                    continue
                if inner[1][1:]==outer[1][1:]: return text
                if outer[1][1]<=inner[1][1] and inner[1][2]<=outer[1][2]:
                    if any(inner[1][1]<=i<=inner[1][2] for i in by_declaration[outer]): return text
    # what the 04:02Z and 04:25Z rulings added, counted apart: one name of the records given two names of the
    # walk, or given the plain name
    given={}
    for (x,_),y in renamed.items(): given.setdefault(x,set()).add(y)
    if any(len(names)>1 or (x.endswith('_') and x[:-1] in names) for x,names in given.items()):
        ALSO_USED.append('21 per function')
    # two variants of one node: the records' function named apart returns the type the plain one returns
    if any(x.endswith('_') and x[:-1] in names and returns.get(x,set())&returns.get(x.rstrip('_'),set()) for x,names in given.items()):
        ALSO_USED.append('21 two variants')
    out=[]
    for i,line in enumerate(lines):
        def walk_name(found,i=i):
            key=(found.group(0),declaration(found.group(0),i))
            return found.group(0) if i in reused.get(key,()) else renamed[key]
        line=name.sub(walk_name,line)
        # entry 61's one function serves both families, so the records declare `@Sendable nonisolated` the copy the
        # walk declares plain beneath an `Instantiator`
        if i in shared_lines and FUNC.match(walk_lines[i]) and FUNC.match(walk_lines[i]).group(2)=='func ':
            line=line.replace('@Sendable nonisolated func ','func ',1)
        out.append(line)
    return '\n'.join(out)


def e61_reuses(key,named,lines,walk_lines,declarations,walk_declarations):
    """entry 61 (lead, 11-30 14:25Z), in a mock only: a member met again on a path that lacks the cycle's place it
    closed on, beneath a `SendableInstantiator`, where the walk builds the member again in a function it names apart
    (`__safeDI_t1Builder_T1`) and closes the copy's own cycle on the enclosing function of the member's plain name,
    while the records' copy calls itself, the one function of the member's variant. The records' declaration then
    stands for two of the walk's names: its declaration line, and every use the walk names apart, take the walk's name
    apart; every other use keeps the plain name, and must be one the walk resolves to the function of that name that
    encloses the records' declaration, which the records declare at the same line, so a use that names any other
    function still differs. The records' function is `@Sendable nonisolated`, so one function serves the calls of
    both families. Returns (the name apart, the lines of the uses that keep the plain name), or None."""
    x,declared=key
    if declared is None: return None
    first=declared[0]
    names=set(y for _,y in named)
    if len(names)!=2 or x not in names: return None
    apart=next(y for y in names if y!=x)
    if not (apart.startswith(x.rstrip('_')+'_') and len(apart)>len(x)): return None
    # the records' declaration is the walk's declaration named apart, at the same line
    if (first,apart) not in named: return None
    ours=FUNC.match(lines[first]);theirs=FUNC.match(walk_lines[first])
    if not ours or not theirs or theirs.group(3)!=apart: return None
    # the records declare it `@Sendable nonisolated`, or did before entry 24 dropped the marker where the walk's copy is plain
    if ours.group(2)!='@Sendable nonisolated func ' and (len(ours.group(1)),stem(x)) not in DROPPED_24: return None
    # beneath a SendableInstantiator: the function the records' declaration is nested in is the builder function of a
    # place the walk holds in one
    if not beneath_sendable_instantiator(walk_lines,first): return None
    # the records' declarations of the plain name that enclose this one, by the line each is declared at
    enclosing=set(d[0] for d in declarations.get(x,()) if d!=declared and d[1]<=first<=d[2] and d[0]<first)
    kept=[]
    for i,y in named:
        if y!=x: continue
        # the walk's function of the plain name this use resolves to, the nearest declaration above it whose block
        # holds it, is declared where the records declare one that encloses this one: the same function in both
        holding=[j for j in walk_declarations.get(x,()) if j<=i and walk_block_holds(walk_lines,j,i)]
        if not holding or max(holding) not in enclosing: return None
        kept.append(i)
    return apart,set(kept)


def walk_block_holds(walk_lines,declaration_line,i):
    """whether the block of the function declared at `declaration_line` of the walk, or the block it stands in, holds
    line `i`, as Swift's lookup of a local function's name sees it"""
    def indent(k): return len(walk_lines[k])-len(walk_lines[k].lstrip()) if walk_lines[k].strip() else 10**6
    n=indent(declaration_line);first=declaration_line;last=declaration_line
    while first>0 and indent(first-1)>=n: first-=1
    while last+1<len(walk_lines) and indent(last+1)>=n: last+=1
    return first<=i<=last


def beneath_sendable_instantiator(walk_lines,line):
    """whether some function enclosing `line` of the walk is handed to a `SendableInstantiator` in the block that
    declares it"""
    def indent(k): return len(walk_lines[k])-len(walk_lines[k].lstrip()) if walk_lines[k].strip() else 10**6
    depth=indent(line)
    for k in range(line-1,-1,-1):
        if indent(k)>=depth: continue
        depth=indent(k)
        f=FUNC.match(walk_lines[k])
        if not f: continue
        handed=re.compile(r'= SendableInstantiator<.*>\('+re.escape(f.group(3))+r'\)$')
        last=k
        while last+1<len(walk_lines) and indent(last+1)>=depth: last+=1
        if any(handed.search(walk_lines[j].strip()) for j in range(k,last+1) if indent(j)==depth): return True
    return False
def e18(text,walk):
    # entry 18 in a mock (lead, 2026-11-28 04:02Z): a parameter that is nil at every call is dropped. The walk's
    # function declares an optional parameter; the records' function declares none and writes nil where it
    # was read. That every call hands nil is read from the walk's text of the same mock: each call of a
    # function of that name hands the label a literal nil, or hands on the parameter itself from inside the
    # function, where nothing has declared the name again. A call that hands anything else keeps the
    # parameter, and the texts stay different. The parameter is then dropped from a copy of the walk's text
    # (signature, arguments, and nil where it was read), and only if that copy is the records' text, byte for
    # byte, is the pair equal: nothing else is forgiven.
    if text==walk: return text
    lines=walk.split('\n')
    def indent(i): return len(lines[i])-len(lines[i].lstrip())
    candidates=[]
    for line in lines:
        f=FUNC.match(line)
        if not f: continue
        for parameter in split_top(f.group(4)):
            if OPTIONAL_PARAMETER.search(parameter) and (f.group(3),parameter) not in candidates:
                candidates.append((f.group(3),parameter))
    records_declared=set()
    for line in text.split('\n'):
        f=FUNC.match(line)
        if f: records_declared.update((f.group(3),parameter) for parameter in split_top(f.group(4)))
    dropped_any=False
    for name,parameter in candidates:
        if (name,parameter) in records_declared: continue
        label=parameter.split(':')[0]
        if not re.match(r'^\w+$',label): continue
        result=drop_nil_parameter(lines,name,parameter,label)
        if result is not None:
            lines=wrapper_of_function_taking_nothing(result,name);dropped_any=True
    if dropped_any and '\n'.join(lines)==text: return walk
    return text
def wrapper_of_function_taking_nothing(lines,name):
    """entry 25's extension (lead, 11-28 10:58Z; alias pair 364): once its one parameter is dropped the function
    takes nothing, and a wrapper whose closure only calls it is written as the walk writes a wrapper of a
    function that takes nothing, handed the function itself"""
    out=[];i=0
    while i<len(lines):
        if i+2<len(lines) and lines[i].rstrip().endswith('> {') and lines[i+1].strip()==name+'()' and lines[i+2].strip()=='}' \
                and len(lines[i+2])-len(lines[i+2].lstrip())==len(lines[i])-len(lines[i].lstrip()):
            out.append(lines[i].rstrip()[:-2]+'('+name+')'); i+=3
        else:
            out.append(lines[i]); i+=1
    return out
def drop_nil_parameter(lines,name,parameter,label):
    """the walk's lines without one parameter of every function of one name, or None where some call hands it a
    value, some function of the name does not declare it, or its name's scope cannot be followed"""
    lines=list(lines)
    read=re.compile(r'(?<![\w.`])'+re.escape(label)+r'(?![\w:`(])')
    binds=re.compile(r'^\s*(?:let|var) `?'+re.escape(label)+r'`?\b(.*)$')
    hides=re.compile(r'\{ *(?:[\w`, ]*, *)?`?'+re.escape(label)+r'`?(?: *,[\w`, ]*)? in\b|\bfunc (?!'+re.escape(name)+r'\()[^(]+\((?:.*, )?(?:\w+ )?`?'+re.escape(label)+r'`?: ')
    call=re.compile(r'(?<![\w.])'+re.escape(name)+r'\(')
    # a binding of the label that does not lead its statement (if let, guard let, case let, for, a tuple) is
    # not followed, and the function used as a value could be handed anything: both refuse
    elsewhere=re.compile(r'\S.*\b(?:let|var|for)\s+`?'+re.escape(label)+r'`?\b|\b(?:let|var|for)\s*\([^)]*\b'+re.escape(label)+r'\b')
    as_value=re.compile(r'(?<![\w.])'+re.escape(name)+r'(?![\w(])')
    if any(as_value.search(line) for line in lines): return None
    is_parameter=[False]*len(lines)
    declarations=[]
    for i,line in enumerate(lines):
        f=FUNC.match(line)
        if not (f and f.group(3)==name): continue
        if parameter not in split_top(f.group(4)): return None
        declarations.append(i)
        end=block_end(lines,i)
        hidden_from=None
        for k in range(i+1,end):
            if not lines[k].strip(): continue
            depth=len(lines[k])-len(lines[k].lstrip())
            if hidden_from is not None and depth<hidden_from: hidden_from=None
            if hides.search(lines[k]) or elsewhere.search(lines[k]): return None
            # a let or var of the label hides the parameter from its own line to the end of the block it
            # stands in, nested blocks included; lines before it in that block still read the parameter
            bound=binds.match(lines[k])
            if bound:
                if read.search(bound.group(1)): return None
                if hidden_from is None or depth<hidden_from: hidden_from=depth
                is_parameter[k]=False
                continue
            again=FUNC.match(lines[k])
            if again and again.group(3)==name: return None
            is_parameter[k]=hidden_from is None and not lines[k].lstrip().startswith('#sourceLocation')
    if not declarations: return None
    for i,line in enumerate(lines):
        position=0
        while True:
            found=call.search(lines[i],position)
            if not found: break
            if FUNC.match(lines[i]) and i in declarations: break
            depth=0
            for k in range(found.end()-1,len(lines[i])):
                if lines[i][k] in '([': depth+=1
                elif lines[i][k] in ')]':
                    depth-=1
                    if depth==0: break
            else: return None
            arguments=split_top(lines[i][found.end():k])
            kept=[a for a in arguments if not (a==label+': nil' or (a==label+': '+label and is_parameter[i]))]
            if len(kept)!=len(arguments)-1: return None
            replaced=lines[i][:found.end()]+', '.join(kept)
            lines[i]=replaced+lines[i][k:]
            position=len(replaced)
    for i in declarations:
        f=FUNC.match(lines[i])
        parameters=[p for p in split_top(f.group(4)) if p!=parameter]
        lines[i]=f.group(1)+f.group(2)+f.group(3)+'('+', '.join(parameters)+')'+f.group(5)+' {'
    for i in range(len(lines)):
        if is_parameter[i]: lines[i]=read.sub('nil',lines[i])
    return lines
e18=per_mock(e18)
def e26(text,walk):
    # entry 26 (lead, 2026-11-28 04:02Z): a value mock() takes under a name apart from its label is bound in
    # the function that reads it, where the walk passes it as a parameter. Read from the walk's text of the
    # same mock: every function of one name declares the parameter, and every call of that name hands the
    # label one and the same name, which is a parameter of mock() that nothing in the mock declares again, so
    # the value is one value however often it is read. In a copy of the walk's text the parameter is then
    # bound first in the function's body instead (`let label: Type = name`), and each call hands nothing; only
    # if that copy is the records' text, byte for byte, is the pair equal.
    if text==walk: return text
    lines=walk.split('\n')
    taken=set()
    for i,line in enumerate(lines):
        if MOCK.match(line):
            k=i+1
            while k<len(lines) and not lines[k].lstrip().startswith(')'):
                parameter=re.match(r'^\s*`?(\w+)`?: ',lines[k])
                if parameter: taken.add(parameter.group(1))
                k+=1
    candidates=[]
    for line in lines:
        f=FUNC.match(line)
        if not f: continue
        for parameter in split_top(f.group(4)):
            if (f.group(3),parameter) not in candidates: candidates.append((f.group(3),parameter))
    changed=False
    for name,parameter in candidates:
        label=parameter.split(':')[0]
        if not re.match(r'^\w+$',label): continue
        result=bind_handed_parameter(lines,name,parameter,label,taken)
        if result is not None:
            lines=result;changed=True
    if changed and '\n'.join(lines)==text: return walk
    return text
def declared_again(name):
    """matches a line that declares a name: a let, var or for (a tuple too), a closure's parameter, or a
    function's parameter"""
    # a function's parameter is matched only on the func line: the generator writes a nested function's
    # parameters there; mock()'s own, one per line, are not matched
    name=re.escape(name)
    return re.compile(r'\b(?:let|var|for)\s+\(?(?:[\w`, ]*,\s*)?`?'+name+r'`?\b|\{ *(?:[\w`, ]*, *)?`?'+name+r'`?(?: *,[\w`, ]*)? in\b|\bfunc [^(]+\((?:.*, )?(?:\w+ )?`?'+name+r'`?: ')
def bind_handed_parameter(lines,name,parameter,label,taken):
    """the walk's lines with one parameter of every function of one name bound in the function's body to the
    one name every call hands it, or None where the calls do not all hand one parameter of mock()"""
    lines=list(lines)
    call=re.compile(r'(?<![\w.])'+re.escape(name)+r'\(')
    declarations=[i for i,line in enumerate(lines) if FUNC.match(line) and FUNC.match(line).group(3)==name]
    if not declarations: return None
    if any(re.search(r'(?<![\w.])'+re.escape(name)+r'(?![\w(])',line) for line in lines): return None
    for i in declarations:
        if parameter not in split_top(FUNC.match(lines[i]).group(4)): return None
    handed=set()
    for i in range(len(lines)):
        if i in declarations: continue
        position=0
        while True:
            found=call.search(lines[i],position)
            if not found: break
            depth=0
            for k in range(found.end()-1,len(lines[i])):
                if lines[i][k] in '([': depth+=1
                elif lines[i][k] in ')]':
                    depth-=1
                    if depth==0: break
            else: return None
            arguments=split_top(lines[i][found.end():k])
            ours=[a for a in arguments if a.startswith(label+': ')]
            if len(ours)!=1: return None
            handed.add(ours[0][len(label)+2:])
            replaced=lines[i][:found.end()]+', '.join(a for a in arguments if a is not ours[0])
            lines[i]=replaced+lines[i][k:]
            position=len(replaced)
    if len(handed)!=1: return None
    value=handed.pop()
    if value not in taken or value==label: return None
    if any(declared_again(value).search(line) for line in lines): return None
    for i in sorted(declarations,reverse=True):
        f=FUNC.match(lines[i])
        parameters=[p for p in split_top(f.group(4)) if p!=parameter]
        lines[i]=f.group(1)+f.group(2)+f.group(3)+'('+', '.join(parameters)+')'+f.group(5)+' {'
        lines.insert(i+1,f.group(1)+'    let '+parameter+' = '+value)
    # a wrapper's closure whose call now hands nothing is the wrapper handed the function
    out=[];i=0
    while i<len(lines):
        alone=re.match(r'^\s*('+re.escape(name)+r')\(\)$',lines[i])
        if alone and out and out[-1].rstrip().endswith('> {') and i+1<len(lines) and lines[i+1].strip()=='}':
            out[-1]=out[-1][:-2].rstrip()+'('+name+')';i+=2
        else:
            out.append(lines[i]);i+=1
    return out
e26=per_mock(e26)

e21=per_mock(e21)
E23_RECORDS=['']
def e3_per_mock(rewrite):
    # per_mock, with the text before each mock kept, since the mock's SafeDIOverrides is declared there, and the
    # functions the records' own text of each mock builds in Sendable places (entry 23)
    def whole(text,walk):
        ours=mock_bodies(text);theirs=mock_bodies(walk);original=mock_bodies(E23_RECORDS[0])
        if len(ours)!=len(theirs): return text
        out=[]
        for number,(a,b) in enumerate(zip(ours,theirs)):
            E23_BEFORE[:]=('\n'.join(ours[:number])).split('\n') if number else []
            E23_SENDABLE_PLACES.clear()
            E73_SENDABLE_ENTERED.clear()
            if len(original)==len(ours):
                E23_SENDABLE_PLACES.update(m.group(1) for m in map(SENDABLE_PLACE_FUNCTION.match,original[number].split('\n')) if m)
                E73_SENDABLE_ENTERED.update(e73_sendable_entered(original[number]))
            out.append(rewrite(a,b))
        E23_BEFORE[:]=[]
        E23_SENDABLE_PLACES.clear()
        E73_SENDABLE_ENTERED.clear()
        return '\n'.join(out)
    return whole
e3=e3_per_mock(e3)
e5=per_mock(e5)
e11=per_mock(e11)
# the records' text as compare() reads it, before any rewrite, which entry 68 reads for the names a function captures
E68_RECORDS=[]
def e68_reads_moved_capture(original,label):
    """whether a function declared in a mock()'s body of the records' text as written reads `label` before it binds it,
    without taking it as a parameter: it reads mock()'s binding of the label, which entry 1+2's copy of it, nested
    beneath another function, would read from that function instead, so entry 68 cannot tell which binding a call's
    argument names"""
    lines=original.split('\n')
    read=re.compile(r'(?<![\w.`])`?'+re.escape(label)+r'`?(?![\w`:])')
    bind=re.compile(r'^\s*(?:let|var) `?'+re.escape(label)+r'`?\b')
    for i,line in enumerate(lines):
        f=FUNC.match(line)
        if not f or len(f.group(1))!=8: continue
        if any(p.partition(': ')[0].strip('`')==label for p in split_top(f.group(4))): continue
        for body in lines[i+1:block_end(lines,i)]:
            if bind.match(body) and len(body)-len(body.lstrip())==12: break
            if read.search(body): return True
    return False
def e68(text,walk=None):
    """entry 68 (proposed, lane 3, 12-01): a function of a mock's body takes a label as a parameter that every call of
    it hands under that label's own name, where the block that declares the function binds that label first, with
    `let` and of the parameter's type, so that every call hands that one binding's value (a call in the function's own
    body hands its parameter, which is that value too). The walk's copy of the function takes nothing and
    reads the binding it captures. In the records' text the parameter is dropped from such a function, the
    argument from each of its calls, and a wrapper whose closure then only calls it is written as the walk writes
    a wrapper handed a function that takes nothing. Refused, so left as it is: a function whose block declares the
    label again, or another function of its name, anywhere between that binding and the block's end, beyond the
    parameter itself; a call there that hands the label anything else, or hands it twice; the function read as a
    value; a call of it in that block before the binding; and any such label where a function of mock()'s body, as
    the records write it, reads mock()'s own binding of the label (`e68_reads_moved_capture`), since entry 1+2's
    nested copy of that function reads another binding there, so no call's argument can be followed to the one the
    block binds."""
    lines=text.split('\n');changed=True;used=False
    original=E68_RECORDS[0] if E68_RECORDS else text
    while changed:
        changed=False
        for i,line in enumerate(lines):
            f=FUNC.match(line)
            if not f: continue
            name=f.group(3);indent=len(f.group(1))
            for parameter in split_top(f.group(4)):
                label,_,spelled=parameter.partition(': ')
                if not re.match(r'^\w+$',label) or not spelled: continue
                if e68_reads_moved_capture(original,label): continue
                # typed as the parameter, or untyped and built as it (`let x = Instantiator<T>(…)`, seed 2514)
                binding=re.compile(r'^'+' '*indent+r'let `?'+re.escape(label)+r'`?(?:: '+re.escape(spelled)+r' = | = '+re.escape(spelled)+r'[({ ])')
                start=None;bound=None
                for k in range(i-1,-1,-1):
                    if not lines[k].strip(): continue
                    depth=len(lines[k])-len(lines[k].lstrip())
                    if depth<indent: start=k+1;break
                    if depth==indent and bound is None and binding.match(lines[k]): bound=k
                if start is None or bound is None: continue
                end=len(lines)
                for k in range(i+1,len(lines)):
                    if lines[k].strip() and len(lines[k])-len(lines[k].lstrip())<indent: end=k;break
                call=re.compile(r'(?<![\w.`])'+re.escape(name)+r'\(')
                as_value=re.compile(r'(?<![\w.`])'+re.escape(name)+r'(?![\w`(])')
                again=declared_again(label)
                if any(call.search(x) for x in lines[start:bound]): continue
                region=lines[bound+1:end]
                if any(as_value.search(x) for x in region): continue
                if any(k!=i and (again.search(lines[k]) or (FUNC.match(lines[k]) and FUNC.match(lines[k]).group(3)==name)) for k in range(bound+1,end)): continue
                edited=list(lines);refused=False
                for k in range(bound+1,end):
                    if k==i: continue
                    position=0
                    while True:
                        found=call.search(edited[k],position)
                        if not found: break
                        depth=0
                        for close in range(found.end()-1,len(edited[k])):
                            if edited[k][close] in '([': depth+=1
                            elif edited[k][close] in ')]':
                                depth-=1
                                if depth==0: break
                        else: refused=True;break
                        arguments=split_top(edited[k][found.end():close])
                        ours=[a for a in arguments if a.partition(': ')[0].strip('`')==label]
                        if ours!=[label+': '+label]: refused=True;break
                        replaced=edited[k][:found.end()]+', '.join(a for a in arguments if a is not ours[0])
                        edited[k]=replaced+edited[k][close:]
                        position=len(replaced)
                    if refused: break
                if refused: continue
                parameters=[x for x in split_top(f.group(4)) if x!=parameter]
                edited[i]=f.group(1)+f.group(2)+name+'('+', '.join(parameters)+')'+f.group(5)+' {'
                region=wrapper_of_function_taking_nothing(edited[bound+1:end],name)
                lines=edited[:bound+1]+region+edited[end:]
                changed=True;used=True
                break
            if changed: break
    return '\n'.join(lines) if used else text
LOOP_INIT=re.compile(r'(__safeDI_\w+_loopConfiguration_*): \.init\(')
def e16_init(text,walk=None):
    """entry 16, a loop built at two levels (11-28 03:45Z): a level hands a member the first level's configuration
    as `.init(<label>: P.<label>, …)` of its own configuration P. Each member reads only those labels of it
    (checked: a read of another label leaves the text as it is, so the pair fails), so it is written as P."""
    out=[];i=0
    while True:
        m=LOOP_INIT.search(text,i)
        if not m: out.append(text[i:]); break
        depth=0;k=m.end()-1
        for k in range(m.end()-1,len(text)):
            c=text[k]
            if c in '([': depth+=1
            elif c in ')]':
                depth-=1
                if depth==0: break
        parts=split_top(text[m.end():k])
        prefixes=set();labels=set();ok=bool(parts)
        for part in parts:
            pm=re.fullmatch(r'(\w+): (.+)\.(\w+)',part)
            if not pm or pm.group(1)!=pm.group(3): ok=False; break
            labels.add(pm.group(1)); prefixes.add(pm.group(2))
        name=m.group(1)
        read=set(re.findall(r'(?<![\w.])'+re.escape(name)+r'\.(\w+)',text))
        if ok and len(prefixes)==1 and read<=labels:
            out.append(text[i:m.start()]+name+': '+prefixes.pop()); i=k+1
        else:
            out.append(text[i:m.end()]); i=m.end()
    return ''.join(out)
LOOP_STRUCT=re.compile(r'^( *)nonisolated struct (__safeDI_(\w+)_LoopOverrides): Sendable \{$')
LOOP_FIELD=re.compile(r'^ *let (\w+): (.+)$')
SENDABLE_LOOPS={}
def e19(text,walk=None):
    """entry 19, a loop of @Sendable members (11-28): the level gathers the loop's configuration into a Sendable
    struct of the labels the members read, built from the locals the level binds of its own configuration
    (`let x = safeDIOverrides.<label>`). Written in entry 16's form: the struct is removed, the level hands its
    members a stand-in P whose `P.<label>` is the local the struct was built from, and the level's calls hand
    `P.<label>` for that local. After entries 1+2 and 16 nest the members, `P.<label>` is written back as the
    local (e19_reads). Fails closed: a struct whose fields are not the built labels in order, a built value
    that is not such a local, or another use of the struct's name leaves the text as it is."""
    lines=text.split('\n');i=0
    SENDABLE_LOOPS.clear()
    while i<len(lines):
        found=LOOP_STRUCT.match(lines[i])
        if not found: i+=1; continue
        end=block_end(lines,i)
        fields=[LOOP_FIELD.match(line) for line in lines[i+1:end]]
        if not all(fields): return text
        fields=[field.group(1) for field in fields]
        struct=found.group(2);level=found.group(3)
        # the struct's name, named apart from the level's configuration with trailing underscores where the level
        # also hands its configuration to a loop of plain members (entry 11)
        built=[k for k,line in enumerate(lines) if re.match(r'^ *let __safeDI_'+re.escape(level)+r'_loopConfiguration_* = '+re.escape(struct)+r'\(',line)]
        if len(built)!=1: return text
        configuration=re.match(r'^ *let (\w+) = ',lines[built[0]]).group(1)
        b=built[0]
        call=re.match(r'^( *)let '+configuration+' = '+struct+r'\((.*)\)$',lines[b])
        if not call: return text
        parts=split_top(call.group(2))
        if [part.split(': ',1)[0] for part in parts]!=fields: return text
        locals_={part.split(': ',1)[0]:part.split(': ',1)[1] for part in parts}
        indent=call.group(1)
        # the level function the struct is built in, and the locals it binds of its own configuration
        f=b
        while f>=0 and not (FUNC.match(lines[f]) and len(FUNC.match(lines[f]).group(1))==len(indent)-4): f-=1
        if f<0: return text
        fend=block_end(lines,f)
        for label,local in locals_.items():
            if not any(line==indent+'let '+local+' = safeDIOverrides.'+label for line in lines[f+1:b]): return text
        if len(set(locals_.values()))!=len(locals_): return text
        # a local declared a second time in the level function (a binding, a closure's or a nested function's
        # parameter) could be another value where a member reads it after nesting: refused
        if any(sum(1 for line in lines[f+1:fend] if declared_again(local).search(line))!=1 for local in locals_.values()): return text
        stand_in='__safeDI_entry19_'+level
        SENDABLE_LOOPS[stand_in]=locals_
        by_local={local:label for label,local in locals_.items()}
        for k in range(b+1,fend):
            line=lines[k]
            if configuration+': '+configuration not in line: continue
            line=line.replace(configuration+': '+configuration,configuration+': '+stand_in)
            line=re.sub(r'safeDIOverrides: (\w+)(?=, '+configuration+': )',lambda m:'safeDIOverrides: '+stand_in+'.'+by_local[m.group(1)] if m.group(1) in by_local else m.group(0),line)
            lines[k]=line
        del lines[b]
        del lines[i:end+1]
        rest='\n'.join(lines)
        if struct in rest.replace(configuration+': '+struct,''): return text
        i=0
    return '\n'.join(lines)
def e19_reads(text,walk=None):
    """entry 19: the stand-in's reads written back as the locals the level bound (any other read fails closed)"""
    for stand_in,locals_ in SENDABLE_LOOPS.items():
        def read(m):
            if m.group(1) not in locals_: raise SystemExit('a member reads a label the loop struct does not hold')
            return locals_[m.group(1)]
        text=re.sub(r'(?<![\w.])'+re.escape(stand_in)+r'\.(\w+)',read,text)
        if re.search(r'(?<![\w.])'+re.escape(stand_in)+r'(?!\w)',text): raise SystemExit('the loop stand-in is left in the text')
    return text
def e28(text,walk=None):
    """entry 28 (lead, 11-28 08:00Z): one builder function for several properties of one type. The records declare
    the function once, before the first property that reads it and under that property's name, and the later
    properties of the level call it; the walk declares a copy before each, under that property's name. A copy
    of the function, renamed, is written before each later property that calls it, only where the walk declares
    a function of that property's name at that depth, only where the first statement that calls the function
    is the one it is named for, and only where no declaration of the level between the function and the copy
    is a name the function's text holds (the copy would read that declaration where the one function reads
    what was declared above). The copies then stand in the byte comparison, so a walk whose copies differ by
    more than their name stays different."""
    if walk is None: return text
    declared_by_walk=set()
    for line in walk.split('\n'):
        f=FUNC.match(line)
        if f: declared_by_walk.add((len(f.group(1)),f.group(3)))
    lines=text.split('\n');i=0
    declared_by_records=set((len(g.group(1)),g.group(3)) for g in (FUNC.match(x) for x in lines) if g)
    # a copy is written only under a name the walk declares at a depth where the records do not
    wanted_depths=set(depth for depth,_ in declared_by_walk-declared_by_records)
    if not wanted_depths: return text
    while i<len(lines):
        f=FUNC.match(lines[i])
        if not f or len(f.group(1)) not in wanted_depths: i+=1; continue
        indent=len(f.group(1));name=f.group(3);end=block_end(lines,i)
        block=lines[i:end+1]
        calls=re.compile(r'(?<![\w.`])'+re.escape(name)+r'(?![\w`])')
        here=set(g.group(3) for g in (FUNC.match(x) for x in lines) if g and len(g.group(1))==indent)
        between=[];first=True;j=end+1
        while j<len(lines):
            line=lines[j]
            if line.strip() and len(line)-len(line.lstrip())<indent: break
            if len(line)-len(line.lstrip())!=indent or line.strip().startswith('}'): j+=1; continue
            k=j+1
            while k<len(lines) and (not lines[k].strip() or len(lines[k])-len(lines[k].lstrip())>indent or (len(lines[k])-len(lines[k].lstrip())==indent and lines[k].strip().startswith('}'))): k+=1
            statement=lines[j:k]
            bound=re.match(r'\s*let `?(\w+)`?(?::| =)',line)
            other=FUNC.match(line)
            if bound and any(calls.search(x) for x in statement):
                copy_name='__safeDI_'+bound.group(1)
                if first:
                    first=False
                    # the kept name is the first property's; a function named for another is not this entry's
                    if copy_name!=name: break
                elif copy_name!=name and (indent,copy_name) in declared_by_walk and copy_name not in here:
                    if any(re.search(r'(?<![\w.`])'+re.escape(n)+r'(?![\w`])',x) for n in between for x in block):
                        raise SystemExit('a declaration between a shared function and a property that calls it is a name the function holds')
                    copy=[calls.sub(copy_name,x) for x in block]
                    statement=[calls.sub(copy_name,x) for x in statement]
                    lines[j:k]=copy+statement
                    here.add(copy_name)
                    k=j+len(copy)+len(statement)
                    between.append(copy_name)
            if bound: between.append(bound.group(1))
            if other: between.append(other.group(3))
            j=k
        i+=1
    return '\n'.join(lines)
PIN_TO_NIL=re.compile(r'^( +)let (\w+): (.+\?) = nil$')
PIN_READ=re.compile(r'^( +)let (\w+): (.+\?) = (\w+)$')
def bound_by_mock(lines):
    """the names mock()'s own body binds (eight spaces deep), which a promoted dependency's name is one of"""
    return set(b.group(1) for b in (re.match(r'        let `?(\w+)`?(?::| =)',x) for x in lines) if b)
def block_after(lines,i):
    """the last line of the block line i stands in"""
    indent=len(lines[i])-len(lines[i].lstrip());j=i
    while j+1<len(lines) and (not lines[j+1].strip() or len(lines[j+1])-len(lines[j+1].lstrip())>=indent): j+=1
    return j
def e25(text,walk):
    """entry 25 as approved 04:30Z, in its one-function pin form (lead, 11-28 10:58Z): one variant of a reader
    serves the places a label is pinned in and those it is not, reading the promoted dependency by its own
    name, and a place that pins the label binds that name to nil above the reader. The walk's reader of a
    pinned place writes nil; its reader of a place that is not pinned binds the label to the promoted
    dependency on a line of its own and reads the label, which makes it a function where the records' is one
    expression. Both texts are brought to one form and compared byte for byte: in the records' text a name
    mock()'s body binds, bound again to nil, is written nil where it is read beneath that binding; in a copy
    of the walk's text the line that binds an optional label to a name mock()'s body binds is folded into the
    reads of the label (but not into a function nested in the reader whose first statement binds the label
    again, which reads its own binding), and a function left with only its return, called once on the line after it, is the
    expression it returns. Nothing else is forgiven: the pair is equal only if the two results are."""
    if text==walk: return text
    ours=text.split('\n');promoted=bound_by_mock(ours);changed=False;i=0
    while i<len(ours):
        pin=PIN_TO_NIL.match(ours[i])
        if not pin or pin.group(2) not in promoted or len(pin.group(1))<=8: i+=1; continue
        name=pin.group(2);last=block_after(ours,i)
        read=re.compile(r'(?<![\w.`])'+re.escape(name)+r'(?![\w`:])')
        again=re.compile(r'\b(?:let|var) `?'+re.escape(name)+r'`?(?! *:[^=]*\? = nil$)\b')
        if any(again.search(x) and not PIN_TO_NIL.match(x) for x in ours[i+1:last+1]): return text
        ours[i+1:last+1]=[x if PIN_TO_NIL.match(x) and PIN_TO_NIL.match(x).group(2)==name else read.sub('nil',x) for x in ours[i+1:last+1]]
        del ours[i];changed=True
    theirs=walk.split('\n');promoted_by_walk=bound_by_mock(theirs);i=0
    while i<len(theirs):
        f=FUNC.match(theirs[i])
        if not f: i+=1; continue
        indent=len(f.group(1));folded=False
        while i+1<len(theirs):
            bind=PIN_READ.match(theirs[i+1])
            if not bind or len(bind.group(1))!=indent+4 or bind.group(4) not in promoted_by_walk or bind.group(2)==bind.group(4): break
            label=bind.group(2);end=block_end(theirs,i)
            # a function nested in the reader whose first statement binds the label again reads its own binding
            # throughout, so the fold leaves that function as it is; a binding anywhere else refuses the fold
            rebinds=re.compile(r'\b(?:let|var) `?'+re.escape(label)+r'`?\b|\{ *(?:[\w`, ]*, *)?`?'+re.escape(label)+r'`?(?: *,[\w`, ]*)? in\b|\bfunc [^(]+\((?:.*, )?(?:\w+ )?`?'+re.escape(label)+r'`?: ')
            shadowed=set();k=i+2
            while k<end:
                nested=FUNC.match(theirs[k])
                if nested and k+1<end and re.match(r'^ +(?:let|var) `?'+re.escape(label)+r'`?\b',theirs[k+1]) and len(theirs[k+1])-len(theirs[k+1].lstrip())==len(nested.group(1))+4 and not rebinds.search(nested.group(4)):
                    shadowed.update(range(k+1,block_end(theirs,k)));k=block_end(theirs,k)+1;continue
                k+=1
            if any(rebinds.search(theirs[k]) for k in range(i+2,end) if k not in shadowed): return text
            read=re.compile(r'(?<![\w.`])'+re.escape(label)+r'(?![\w`:])')
            theirs[i+2:end]=[x if i+2+n in shadowed else read.sub(bind.group(4),x) for n,x in enumerate(theirs[i+2:end])]
            del theirs[i+1];folded=True;changed=True
        if folded:
            end=block_end(theirs,i)
            call=re.match(r'^( +)let (\w+): .+ = '+re.escape(f.group(3))+r'\(\)$',theirs[end+1]) if end+1<len(theirs) else None
            body=theirs[i+1:end]
            if f.group(4)=='' and call and len(call.group(1))==indent and len(body)==1 and body[0].startswith(' '*(indent+4)+'return '):
                first=i
                while first>0 and (not theirs[first-1].strip() or len(theirs[first-1])-len(theirs[first-1].lstrip())>=indent): first-=1
                uses=sum(len(re.findall(r'(?<![\w.`])'+re.escape(f.group(3))+r'(?![\w`])',x)) for x in theirs[first:block_after(theirs,i)+1])
                if uses==2:
                    theirs[i:end+2]=[' '*indent+'let '+call.group(2)+' = '+body[0].strip()[len('return '):]]
        i+=1
    if changed and ours==theirs: return walk
    return text
LAZY_PARAMETER=re.compile(r'^(`?\w+`?): (?:SafeDI\.)?(?:Sendable)?LazilyInstantiated<(.+)>$')
BUILDS_NODE=re.compile(r'^\s*(?:return |let `?\w+`?(?:: [^=]+)? = )?(?:if let safeDIBuilder = [\w.`]+ \{ safeDIBuilder\((.*)\) \} else \{ [\w.<>, ]+\((.*)\) \}|[\w.<>, ]+\((.*)\))$')
def of_wrapper(parameter):
    # the wrapper type a parameter declares: `label: LazilyInstantiated<T>` gives `LazilyInstantiated<T>`
    return parameter.split(': ',1)[1]
def e35(text,walk):
    # entry 35 (lead, 2026-11-29 00:08Z): a value received from a wrapper above is handed as the wrapper, and
    # `.instance` is read inside, as production writes it. The records' function declares `label:
    # LazilyInstantiated<T>` (or the Sendable wrapper), each call hands a wrapper, and the function reads
    # `label.instance`; the walk's declares `label: T`, each call hands `wrapper.instance`, and the function
    # reads `label`. Only where every read of the label in the function is `label.instance` in a statement of
    # the function's own level that builds the node (its builder's call and its initializer's, one statement),
    # never before it and never inside a closure or a function nested there; any other read keeps the texts
    # different. That the walk hands the instance is read from the walk's text of the same mock: some function
    # there declares the parameter `label: T`. The rewrite then writes the walk's form: the parameter's type,
    # `.instance` at each call's argument, and the plain label where it was read. Each argument stays in the
    # byte comparison, so a call that hands another wrapper than the walk's still differs.
    if text==walk: return text
    # per function name: the parameters each of the walk's functions of that name declares. A function the walk
    # declares with no such parameter captures the wrapper and reads `.instance` itself, as the records do, so
    # there the capture rule compares the two and this entry has nothing to rewrite
    walk_parameters={}
    for line in walk.split('\n'):
        f=FUNC.match(line)
        if f: walk_parameters.setdefault(f.group(3).rstrip('_'),[]).append(set(split_top(f.group(4))))
    lines=text.split('\n')
    for i in range(len(lines)):
        f=FUNC.match(lines[i])
        if not f: continue
        name=f.group(3);end=block_end(lines,i);depth=len(f.group(1))+4
        for parameter in split_top(f.group(4)):
            lazy=LAZY_PARAMETER.match(parameter)
            if not lazy: continue
            label,of=lazy.group(1),lazy.group(2)
            bare=label.strip('`')
            theirs=walk_parameters.get(name.rstrip('_'),[])
            if not theirs or not all(label+': '+of in declared and parameter not in declared for declared in theirs): continue
            read=re.compile(r'(?<![\w.`])`?'+re.escape(bare)+r'`?(?![\w`:])')
            instance=re.compile(r'(?<![\w.`])`?'+re.escape(bare)+r'`?\.instance(?![\w`(])')
            reads=[k for k in range(i+1,end) if read.search(lines[k])]
            fits=bool(reads)
            for k in reads:
                at_level=len(lines[k])-len(lines[k].lstrip())==depth
                builds=BUILDS_NODE.match(lines[k])
                only_instance=len(read.findall(lines[k]))==len(instance.findall(lines[k]))
                # no closure on the line: its braces are the builder's if and else only
                braces=lines[k].count('{')==(2 if ' else { ' in lines[k] else 0)
                if not (at_level and builds and only_instance and braces): fits=False
            # the statement that builds the node is the last of the function, and the only one that reads the label
            if fits and reads!=[end-1]: fits=False
            if not fits: continue
            calls=[]
            handed=re.compile(r'(?<![\w.])'+re.escape(name)+r'\((?:.*, )?'+re.escape(label)+r': (`?\w+`?)(?=[,)])')
            # entry 35 widened (proposed 12-01, seeds 3224 and 735): a call that holds the value, not a wrapper, hands a wrapper made of
            # it, `LazilyInstantiated<T> { value }`, whose `.instance` is that value; the walk hands the value
            fresh=re.compile(r'(?<![\w.])'+re.escape(name)+r'\((?:.*, )?'+re.escape(label)+r': ('+re.escape(of_wrapper(parameter))+r' \{ (`?\w+`?) \})(?=[,)])')
            for k in range(len(lines)):
                if k==i: continue
                if re.search(r'(?<![\w.])'+re.escape(name)+r'(?![\w(])',lines[k]): fits=False
                for m in re.finditer(r'(?<![\w.])'+re.escape(name)+r'\(',lines[k]):
                    found=handed.match(lines[k],m.start())
                    wrapped=None if found else fresh.match(lines[k],m.start())
                    if found: calls.append((k,found.end(1),None))
                    elif wrapped: calls.append((k,wrapped.start(1),wrapped))
                    else: fits=False
            if not fits or not calls: continue
            for k,position,wrapped in sorted(calls,key=lambda c:(c[0],c[1]),reverse=True):
                if wrapped:
                    ALSO_USED.append('35 fresh wrapper')
                    lines[k]=lines[k][:wrapped.start(1)]+wrapped.group(2)+lines[k][wrapped.end(1):]
                else:
                    lines[k]=lines[k][:position]+'.instance'+lines[k][position:]
            for k in reads: lines[k]=instance.sub(label,lines[k])
            f=FUNC.match(lines[i])
            parameters=[label+': '+of if p==parameter else p for p in split_top(f.group(4))]
            lines[i]=f.group(1)+f.group(2)+f.group(3)+'('+', '.join(parameters)+')'+f.group(5)+' {'
    return '\n'.join(lines)
e35=per_mock(e35)
def e49(text,walk):
    # entry 49 (lead, 2026-11-30): a mock forces a lazy instance in a cycle of builders where production does. The
    # walk's function on the cycle takes the instance (`label: T`), each call from outside the cycle hands
    # `wrapper.instance`, so the instance is created at the builder call, and the functions nested in it close on
    # the instance. The records hand the wrapper (`label: LazilyInstantiated<T>`) along the cycle and read
    # `label.instance` where the value is read. The rewrite writes the walk's form: the parameter's type in each
    # function that is handed the wrapper along the cycle, the plain label where `.instance` was read, and
    # `.instance` at each call from outside the cycle. Only where some function the walk declares with the name
    # declares `label: T`, or every one declares `label: T?` (a node beneath receives the label only if available,
    # and the rewrite then writes that spelling), and none declares the wrapper; a function joins only where every call of it hands the
    # label under its own name from inside a function that already joined, and every read of the label in a
    # function that joined is `label.instance` or that argument of a call of a function that joined. Anything else,
    # and a function that joined binding the label again, leaves the texts different.
    if text==walk: return text
    walk_parameters={}
    for line in walk.split('\n'):
        f=FUNC.match(line)
        if f: walk_parameters.setdefault(f.group(3),[]).append(set(split_top(f.group(4))))
    lines=text.split('\n')
    declarations={}
    for i,line in enumerate(lines):
        f=FUNC.match(line)
        if f: declarations.setdefault(f.group(3),[]).append(i)
    # the innermost function each line is in
    within=[None]*len(lines)
    for name,found in declarations.items():
        for i in found:
            for k in range(i+1,block_end(lines,i)):
                if within[k] is None or within[k][1]<i: within[k]=(name,i)
    def lazy_parameters(i):
        found={}
        for parameter in split_top(FUNC.match(lines[i]).group(4)):
            lazy=LAZY_PARAMETER.match(parameter)
            if lazy and not parameter.split(': ',1)[1].startswith(('Sendable','SafeDI.Sendable')): found[lazy.group(1)]=(parameter,lazy.group(2))
        return found
    def calls_of(name):
        return [(k,m) for k in range(len(lines)) for m in re.finditer(r'(?<![\w.])'+re.escape(name)+r'\(',lines[k]) if not FUNC.match(lines[k])]
    for name,found in sorted(declarations.items()):
        if len(found)!=1: continue
        for label,(parameter,of) in lazy_parameters(found[0]).items():
            theirs=walk_parameters.get(name,[])
            # the walk takes the instance as declared, or optional where a node it builds receives the label only if
            # available: one spelling in every function the walk declares with the name
            spellings=[spelling for spelling in (of,of+'?') if theirs and all(label+': '+spelling in declared and parameter not in declared for declared in theirs)]
            if len(spellings)!=1: continue
            walk_of=spellings[0]
            joined={name:found[0]}
            grew=True
            while grew:
                grew=False
                for other,places in sorted(declarations.items()):
                    if other in joined or len(places)!=1 or lazy_parameters(places[0]).get(label)!=(parameter,of): continue
                    calls=calls_of(other)
                    if calls and all(within[k] and within[k][0] in joined and lines[k][m.end():].startswith(label+': '+label+',') or lines[k][m.end():].startswith(label+': '+label+')') and within[k] and within[k][0] in joined for k,m in calls):
                        joined[other]=places[0];grew=True
            read=re.compile(r'(?<![\w.`])'+re.escape(label)+r'(?![\w`])')
            instance=re.compile(r'(?<![\w.`])'+re.escape(label)+r'\.instance(?![\w`(])')
            handed=re.compile(r'(?<![\w.])('+'|'.join(re.escape(n) for n in joined)+r')\((?:[^()]*, )?'+re.escape(label)+r': '+re.escape(label)+r'(?=[,)])')
            fits=True
            for other,i in joined.items():
                for k in range(i+1,block_end(lines,i)):
                    if label.strip('`') in names_bound(lines[k]): fits=False
                    rest=handed.sub('',instance.sub('',lines[k]))
                    if read.search(rest.replace(label+':','')): fits=False
            outside=[]
            for k,m in calls_of(name):
                tail=lines[k][m.end():]
                if not (tail.startswith(label+': '+label+',') or tail.startswith(label+': '+label+')')): fits=False
                elif not (within[k] and within[k][0] in joined): outside.append((k,m.end()+len(label+': '+label)))
            if not fits or not outside: continue
            for k,position in sorted(outside,reverse=True):
                lines[k]=lines[k][:position]+'.instance'+lines[k][position:]
            for other,i in joined.items():
                for k in range(i+1,block_end(lines,i)): lines[k]=instance.sub(label,lines[k])
                f=FUNC.match(lines[i])
                parameters=[label+': '+walk_of if p==parameter else p for p in split_top(f.group(4))]
                lines[i]=f.group(1)+f.group(2)+f.group(3)+'('+', '.join(parameters)+')'+f.group(5)+' {'
    return '\n'.join(lines)
e49=per_mock(e49)
APART_REFERENCE=re.compile(r'(?<![\w.`])(__safeDI_\w*?[A-Za-z0-9])(_*)(?=[(),]|$)')
def e11_scopes(text,walk):
    # entry 11 with entry 29's extension to the inner function (lead, 11-28 15:20Z), one scope at a time. The
    # records name every function of mock()'s own level apart from every other, so two functions the rewrites
    # above nest in two bodies, neither inside the other, keep two names (`__safeDI_r0_`, `__safeDI_r0__`)
    # where the walk names both `__safeDI_r0`. Only names may differ, and every reference must follow: the two
    # texts have the same lines once trailing underscores are taken off function names, and each use of a
    # function's name resolves, in each text by that text's own names and scopes, to the declaration on the
    # same line. Nothing else is forgiven, and the walk's text is returned only then.
    if text==walk: return text
    ours=text.split('\n');theirs=walk.split('\n')
    if len(ours)!=len(theirs): return text
    strip=lambda line: APART_REFERENCE.sub(lambda m:m.group(1),line)
    # extended (lead, 12-01 19:02Z): the walk names a builder function apart from one a cycle-closing call beneath
    # refers to as `<name>_<type>`, the type it builds (`builderFunctionNames`), where the records add underscores.
    # A local function's name is no part of the program while each use resolves to the declaration on the same line,
    # so the walk's function so named is read under its name without the type, only where the type is the one its
    # declaration returns.
    apart_by_type={}
    for line in theirs:
        f=FUNC.match(line)
        named=re.fullmatch(r'(__safeDI_\w*?[A-Za-z0-9])_([A-Za-z]\w*)',f.group(3)) if f else None
        if named and re.fullmatch(r' -> '+re.escape(named.group(2))+r'\??',f.group(5)):
            apart_by_type[f.group(3)]=named.group(1)
    strip_theirs=lambda line: APART_REFERENCE.sub(lambda m:apart_by_type.get(m.group(1),m.group(1)),line)
    if any(a!=b and strip(a)!=strip_theirs(b) for a,b in zip(ours,theirs)): return text
    if any(strip(a)!=strip(b) for a,b in zip(ours,theirs)): ALSO_USED.append('11 apart by type')
    def indent(line): return len(line)-len(line.lstrip()) if line.strip() else 10**6
    def declarations(lines):
        found=[]
        for j,line in enumerate(lines):
            f=FUNC.match(line)
            if not f: continue
            depth=len(f.group(1))
            start=j
            while start>0 and indent(lines[start-1])>=depth: start-=1
            stop=j
            while stop+1<len(lines) and indent(lines[stop+1])>=depth: stop+=1
            found.append((f.group(3),j,depth,start,stop))
        return found
    def resolved(lines):
        found=declarations(lines);names=set(d[0] for d in found)
        keys=[(d[0],d[2],d[3]) for d in found]
        if len(keys)!=len(set(keys)): return None  # one scope declares one name twice: not followed
        out=[]
        for i,line in enumerate(lines):
            for m in APART_REFERENCE.finditer(line):
                name=m.group(1)+m.group(2)
                if name not in names: continue
                visible=[d for d in found if d[0]==name and d[3]<=i<=d[4]]
                nearest=max(visible,key=lambda d:d[2]) if visible else None
                # a use that stands before the nearest declaration while a declaration further out is in reach
                # is not followed: which of the two it names is not decided here
                if nearest and nearest[1]>i and len(visible)>1: return None
                out.append((i,nearest[1] if nearest else None))
        return out
    mine=resolved(ours);walks=resolved(theirs)
    if mine is None or walks is None or mine!=walks or any(target is None for _,target in mine): return text
    return walk
e11_scopes=per_mock(e11_scopes)
MOCK_RETURN=re.compile(r'^    (?:(?:public )?(?:@\w+ )*static func mock\(.*)?\) -> ((?:\w+\.)*\w+) \{$')
ANNOTATED_CONSTANT=re.compile(r'^( *)let (`?\w+`?): (.+?) = ((?:\w+\.)*[A-Z]\w*\((?:[^{}()]|\([^{}()]*\))*\))$')
def e36(text,walk):
    # entry 36 (lead, 2026-11-29 10:34Z; 37 in the lead's log): a constant built in place in a function that builds
    # the mocked type again in the type's own mock, on a cycle, states its type, as the walk's binding rule
    # (`BindingDeclaration`) states it everywhere else, where the walk's copy there writes `let label = V`. Only a
    # constant whose value V is a plain construction, `Type(…)` with no closure; only in a function nested in the
    # mock's body whose return type is the mocked type; only where the walk's line at the same place is
    # `let label = V`, with the same V; and only where the walk itself states the label's type as the same type
    # elsewhere in the same mock, so an annotation of another type still differs. The value and the construction
    # call are the same in both, and the annotation changes only the local's static type.
    if text==walk: return text
    lines=text.split('\n');theirs=walk.split('\n')
    if len(lines)!=len(theirs): return text
    mocked=next((m.group(1) for m in map(MOCK_RETURN.match,lines) if m),None)
    if mocked is None: return text
    for i in range(len(lines)):
        f=FUNC.match(lines[i])
        if not f or not re.search(r'-> '+re.escape(mocked)+r'$',f.group(5)): continue
        depth=len(f.group(1))+4
        for k in range(i+1,block_end(lines,i)):
            constant=ANNOTATED_CONSTANT.match(lines[k])
            if not constant or len(constant.group(1))!=depth: continue
            indent,label,annotation,value=constant.groups()
            if theirs[k]!=indent+'let '+label+' = '+value: continue
            states=re.compile(r'^ *let '+re.escape(label)+r': '+re.escape(annotation)+r' = ')
            if not any(states.match(line) for line in theirs): continue
            lines[k]=theirs[k]
    return '\n'.join(lines)
e36=per_mock(e36)
HANDED_LOCAL_FIELD=re.compile(r'^__safeDI_\w+__overrides(?:\.\w+)+$')
def enclosing_marks(lines,i):
    """the declaration lines of the functions line i is nested in, innermost first"""
    marks=[];indent=len(lines[i])-len(lines[i].lstrip())
    for j in range(i-1,-1,-1):
        line=lines[j]
        if not line.strip(): continue
        own=len(line)-len(line.lstrip())
        if own<indent:
            indent=own
            if FUNC.match(line) or MOCK.match(line): marks.append(line)
    return marks
def e41(text,walk=None):
    """entry 41 (lead, 11-29 15:44Z): a child of a @Sendable node with another parent is built by one function per
    family, each handed the child's configuration: the @Sendable nonisolated one, called inside a @Sendable function,
    and the plain one, named without the trailing underscore, called elsewhere. The walk nests a copy of the function
    in each parent's, reading that parent's overrides. Entries 1+2, 24 and 11 write the copies out; this entry changes
    no text. It names the pair where a @Sendable family function at mock()'s level is handed a field of a @Sendable
    function's local, and refuses the pair when such a function is called outside a @Sendable function, or its plain
    twin inside one."""
    lines=text.split('\n')
    families={}
    for i,line in enumerate(lines):
        m=FUNC.match(line)
        if m and len(m.group(1))==8 and re.search(r'(^|, )safeDIOverrides: ',m.group(4)): families[m.group(3)]=m.group(2)
    calls=collections.defaultdict(list)
    for i,line in enumerate(lines):
        declared=FUNC.match(line)
        for name in families:
            if declared and declared.group(3)==name: continue
            r=find_call_arg(line,name)
            if r and r[2] is not None: calls[name].append((i,r[2]))
    def inside_sendable_function(i):
        return any(FUNC.match(x).group(2) in NONISOLATED_MARKS for x in enclosing_marks(lines,i) if FUNC.match(x))
    for name,mark in families.items():
        if mark=='func ':
            # a function handed its configuration that is not @Sendable is the plain family's, called elsewhere
            if any(inside_sendable_function(i) for i,_ in calls[name]):
                raise SystemExit('entry 41: a function handed its configuration that is not @Sendable is called inside a @Sendable function')
            continue
        if mark!='@Sendable nonisolated func ' or not any(HANDED_LOCAL_FIELD.match(expr) for _,expr in calls[name]): continue
        if not all(inside_sendable_function(i) for i,_ in calls[name]):
            raise SystemExit('entry 41: the @Sendable function of a family is called outside every @Sendable function')
        ALSO_USED.append('41')
    return text
# one mock's family is read from that mock alone: two mocks in one file may each declare a function of one name in
# another family, and pooling their declarations and calls refused pairs whose every mock keeps its families apart
e41=per_mock(e41)

def e50(text,walk):
    # entry 50 (proposed 2026-11-30, the lead numbers it): the walk's function on a cycle declares a parameter whose
    # name its body's first line binds again, of the same type (`func f(x: T?) -> R {` then `let x: T? = v`), so the
    # parameter is never read, and each call hands it `x: v`; the records' function declares no such parameter and
    # its calls hand nothing. The rewrite adds the parameter, at the place the walk's declaration has it, and the
    # argument `x: v` to each call. Only where the walk's function at the same indentation, of the same name,
    # declares the records' parameters and that one, both bodies open with the same binding, and v is a plain name;
    # each call keeps its place in the byte comparison, so a call that hands anything else still differs.
    if text==walk: return text
    lines=text.split('\n');theirs=walk.split('\n')
    walk_declarations={}
    for k,line in enumerate(theirs):
        f=FUNC.match(line)
        if f and k+1<len(theirs): walk_declarations.setdefault((len(f.group(1)),f.group(3)),[]).append((split_top(f.group(4)),theirs[k+1]))
    for i in range(len(lines)):
        f=FUNC.match(lines[i])
        if not f or i+1>=len(lines): continue
        indent,name=len(f.group(1)),f.group(3)
        found=walk_declarations.get((indent,name),[])
        if len(found)!=1: continue
        walk_parameters,first=found[0]
        if first!=lines[i+1]: continue
        binding=re.match(r'^ *let (`?\w+`?): (.+?) = (`?\w+`?)$',first)
        if not binding: continue
        label,of,value=binding.groups()
        parameter=label+': '+of
        ours=split_top(f.group(4))
        if parameter in ours or [p for p in walk_parameters if p!=parameter]!=ours or parameter not in walk_parameters: continue
        position=walk_parameters.index(parameter)
        lines[i]=f.group(1)+f.group(2)+name+'('+', '.join(walk_parameters)+')'+f.group(5)+' {'
        argument=label.strip('`')+': '+value
        k=0
        while k<len(lines):
            if k==i: k+=1; continue
            wrapper=re.match(r'^( *)(let .*>)\('+re.escape(name)+r'\)$',lines[k])
            if wrapper:
                lines[k:k+1]=[wrapper.group(1)+wrapper.group(2)+' {',wrapper.group(1)+'    '+name+'('+argument+')',wrapper.group(1)+'}']
                k+=3;continue
            for m in reversed(list(re.finditer(r'(?<![\w.])'+re.escape(name)+r'\(',lines[k]))):
                depth=0
                for end in range(m.end()-1,len(lines[k])):
                    if lines[k][end] in '([': depth+=1
                    elif lines[k][end] in ')]':
                        depth-=1
                        if depth==0: break
                arguments=split_top(lines[k][m.end():end])
                arguments.insert(position,argument)
                lines[k]=lines[k][:m.end()]+', '.join(arguments)+lines[k][end:]
            k+=1
    return '\n'.join(lines)
e50=per_mock(e50)
FILL_BODY=re.compile(r'^( *)((?:@Sendable nonisolated )?func )(__safeDI_fillBody_\w+)\(\)( -> .+) \{$')
FILL_BODY_KEYWORDS=frozenset(('let','var','return','func','if','else','guard','try','await','any','some','self','nil',
    'true','false','in','as','is','switch','case','for','while','do','catch','throw'))
def e65_mock_parameters(lines):
    """the names of `mock()`'s parameters, as its body reads them, where `lines` are one mock's lines"""
    names=set()
    for i,line in enumerate(lines):
        if not MOCK.match(line): continue
        for parameter in lines[i+1:]:
            if parameter.startswith('    )'): break
            declared=re.match(r'^ +(?:\w+ )?(\w+):',parameter)
            if declared: names.add(declared.group(1))
        break
    return names
def e65_declares_elsewhere(name,lines):
    """whether a line of one mock's `lines` other than `mock()`'s signature declares `name`: a binding, a function, a
    closure's parameter, or a parameter of a function the mock's body declares"""
    for line in lines:
        if re.search(r'\b(?:let|var|func) %s\b' % re.escape(name),line) or re.search(r'\b%s in\b' % re.escape(name),line): return True
        if NESTED_FUNCTION.match(line) and re.search(r'[(,] *(?:\w+ )?%s:' % re.escape(name),line): return True
    return False
def e65_reads_only_its_own(body,ours=(),theirs=()):
    """whether every name the body reads, beside a type's name, is one the body itself declares, or a parameter of
    `mock()` that no other line of either mock, `ours` or `theirs`, declares: a body that reads another name from around
    it would read another value written in place than in the mock's body, where the walk declares it"""
    declared=set()
    for line in body:
        declared.update(re.findall(r'\b(?:let|var|func) (\w+)',line))
        declared.update(re.findall(r'(\w+) in\b',line))
    parameters=e65_mock_parameters(theirs)&e65_mock_parameters(ours)
    for line in body:
        line=re.sub(r'"(?:[^"\\]|\\.)*"','""',line)
        for name in re.findall(r'(?<![\w.$`])([a-z_]\w*)\b(?!\s*:(?!:))',line):
            if name in FILL_BODY_KEYWORDS or name in declared: continue
            if name in parameters and not e65_declares_elsewhere(name,ours) and not e65_declares_elsewhere(name,theirs): continue
            return False
    return True
def e65(text,walk):
    # entry 65 (lead, 2026-11-30): a fill body the walk declares once in the mock's body as a function that takes
    # nothing, `__safeDI_fillBody_<hash>()`, and calls as the whole body of each function that fills the hole, the
    # records write in place, as the body of each of those functions. The rewrite reads the walk's declaration: each
    # function of the records whose declaration is the line of a function the walk's call is the whole body of, and
    # whose body is the walk's fill body at its depth, is given the call, and the declaration goes between the two
    # lines the walk declares it between. Only where the body reads no name it does not declare, so the value is the
    # one the body builds wherever it stands, and only where every call the walk makes is accounted for.
    if '__safeDI_fillBody_' not in walk or '__safeDI_fillBody_' in text: return text
    theirs=walk.split('\n');lines=text.split('\n')
    for i,line in enumerate(theirs):
        declared=FILL_BODY.match(line)
        if not declared: continue
        indent,_,name,_=declared.groups()
        end=block_end(theirs,i)
        if end>=len(theirs) or any(body_line and not body_line.startswith(indent+'    ') for body_line in theirs[i+1:end]): return text
        body=[body_line[len(indent)+4:] for body_line in theirs[i+1:end]]
        if not body or not e65_reads_only_its_own(body,lines,theirs): return text
        call=re.compile(r'^( *)return %s\(\)$' % re.escape(name))
        callers=set()
        for k in range(len(theirs)):
            if not call.match(theirs[k]): continue
            caller=FUNC.match(theirs[k-1])
            if not caller or theirs[k+1]!=caller.group(1)+'}' or len(call.match(theirs[k]).group(1))!=len(caller.group(1))+4: return text
            callers.add(theirs[k-1])
        if not callers or sum(1 for walk_line in theirs if re.search(r'\b%s\b' % re.escape(name),walk_line))!=1+sum(1 for walk_line in theirs if call.match(walk_line)): return text
        replaced=0;k=0
        while k<len(lines):
            if lines[k] in callers:
                depth=len(lines[k])-len(lines[k].lstrip())+4
                close=block_end(lines,k)
                if lines[k+1:close]==[(' '*depth+body_line) if body_line else body_line for body_line in body]:
                    lines[k+1:close]=[' '*depth+'return '+name+'()']
                    replaced+=1
            k+=1
        if replaced!=sum(1 for walk_line in theirs if call.match(walk_line)): return text
        before,after=theirs[i-1],theirs[end+1]
        anchors=[j for j in range(len(lines)-1) if lines[j]==before and lines[j+1]==after]
        if len(anchors)!=1: return text
        lines[anchors[0]+1:anchors[0]+1]=theirs[i:end+1]
    return '\n'.join(lines)
e65=per_mock(e65)
HOME_EXTENSION=re.compile(r'^extension ((?:\w+\.)*\w+) \{\n    static func __safeDI_mockBuilder\((.*)\) -> \1 \{\n((?:(?:        .*)?\n)*?)    \}\n\}\n',re.M)
# a file's last section may end without a newline
HOME_SECTION=re.compile(r'^#if DEBUG\n((?:.*\n)*?)#endif(\n\n?|\Z)',re.M)
OWN_HOME_RETURN=re.compile(r'^        return ((?:\w+\.)*\w+)\.__safeDI_mockBuilder\((.*)\)$')
def e39_homes(text,walk=None):
    """entry 39 (one builder per mocked type), read without the claims the tests record: each type's home, the
    extension that declares its `__safeDI_mockBuilder`, which the walk writes nowhere, is taken out (with its
    `#if DEBUG` section where the section holds only homes), and each mock that calls a home, directly or through
    another home, declares it as a function of its own body handed its overrides, which 1+2 then writes where the
    walk nests it and names for its binding. A mock whose whole body returns its own type's home, handed a fresh
    configuration of its own overrides' fields, is written as that home's body with each field read as the value
    handed for it; a field not handed is nil, so its override's `if let` takes its `else`."""
    homes={}
    def take(match):
        if match.group(1) in homes: raise SystemExit('two homes of one type')
        homes[match.group(1)]=(match.group(2),match.group(3).rstrip('\n').split('\n'))
        return ''
    def section(match):
        inner=HOME_EXTENSION.sub(take,match.group(1))
        if inner==match.group(1): return match.group(0)
        if not inner.strip(): return ''
        return '#if DEBUG\n'+re.sub(r'\n\n+','\n\n',inner).lstrip('\n')+'#endif'+match.group(2)
    ends_with_newline=text.endswith('\n')
    text=HOME_SECTION.sub(section,text)
    # a home section the file ended with leaves the blank line before it
    if not ends_with_newline: text=text.rstrip('\n')
    if not homes: return text
    call=lambda t:re.compile(r'(?<![\w.])'+re.escape(t)+r'\.__safeDI_mockBuilder\(')
    function_name=lambda t:'__safeDI_home_'+re.sub(r'\W','_',t)
    def declared_homes(inline):
        lines=text.split('\n');out=[];i=0
        while i<len(lines):
            if not MOCK.match(lines[i]):
                out.append(lines[i]);i+=1;continue
            j=i
            while not lines[j].endswith('{'): j+=1
            end=j+1
            while lines[end]!='    }': end+=1
            body=lines[j+1:end]
            own=OWN_HOME_RETURN.match(body[-1]) if body else None
            if inline and own and own.group(1) in homes and MOCK_RETURN.match(lines[j]) and MOCK_RETURN.match(lines[j]).group(1)==own.group(1):
                # the lines before the call (a value mock() binds and hands on) stay, before the home's body
                body=body[:-1]+own_home_inlined(own,homes[own.group(1)])
            # every home the body reaches, directly or through a home it calls, in the order first reached
            called=[];pending=[body]
            while pending:
                reached=pending.pop(0)
                for t in homes:
                    if t not in called and any(call(t).search(x) for x in reached):
                        called.append(t);pending.append(homes[t][1])
            declared=[]
            for t in called:
                parameters,home_body=homes[t]
                declared+=['        func %s(%s) -> %s {'%(function_name(t),parameters,t)]+['    '+x if x else x for x in home_body]+['        }']
            body=declared+body
            for t in called:
                body=[call(t).sub(function_name(t)+'(',x) for x in body]
            out+=lines[i:j+1]+body
            i=end
        return '\n'.join(out)
    # each home is now a function of every mock that calls it: each call hands it each parameter by its label, of the
    # type it declares, as any function's call must (1+2 drops an argument handed under its own name as a capture).
    # A mock that returns its own type's home is checked with the call in place, before it is inlined
    check_signatures(declared_homes(False))
    result=declared_homes(True)
    return result
def own_home_inlined(own,home):
    parameters,home_body=home
    arguments=split_top(own.group(2))
    fields={}
    for argument in arguments:
        label,value=argument.split(': ',1)
        if label!='safeDIOverrides':
            if value!=label: raise SystemExit('a mock hands its own home another value than its parameter')
            continue
        handed=re.fullmatch(r'\.init\((.*)\)',value)
        if not handed: raise SystemExit('a mock hands its own home a configuration that is not fresh')
        for field in split_top(handed.group(1)):
            key,field_value=field.split(': ',1)
            fields[key.strip()]=field_value
    unhanded=re.compile(r'^( *)(return |let \w+(?:: [^=]+)? = )if let safeDIBuilder = safeDIOverrides\.(\w+) \{ .* \} else \{ (.*) \}$')
    result=[]
    # a function the home declares reads its own overrides, handed to it: only the home's own lines read the fields
    inside=set()
    for index,line in enumerate(home_body):
        declared=FUNC.match(line)
        if declared and len(declared.group(1))==8:
            inside.update(range(index+1,block_end(home_body,index)))
    for index,line in enumerate(home_body):
        if index in inside:
            result.append(line);continue
        none=unhanded.match(line)
        if none and none.group(3) not in fields:
            line=none.group(1)+none.group(2)+none.group(4)
        def read(match):
            if match.group(1) not in fields: raise SystemExit('an own home reads a field its mock does not hand: '+match.group(1)+' in '+line.strip())
            return fields[match.group(1)]
        result.append(re.sub(r'(?<![\w.])safeDIOverrides\.(\w+)',read,line))
    return result
E23_REVERSE_LOCAL=re.compile(r'^( *)let (__safeDI_(\w+?)__safeDIBuilder) = ((?:safeDIOverrides|__safeDI_\w+__overrides)(?:\.\w+)+)$')
def e23_reverse(text,walk):
    # entry 23 read the other way (proposed 12-01, seed 3225 and family B of the everything-on base corpus): the records read a node's override closure into a local bound
    # just before the node's @Sendable function, which the function's body reads, where the walk's function reads
    # the same path in its body and declares no such local. The path's head is a `let` (mock()'s overrides or a
    # node's overrides local), so reading it before the function or inside it reads one value.
    lines=text.split('\n')
    walk_local_lines=set(l.strip() for l in walk.split('\n') if E23_REVERSE_LOCAL.match(l))
    i=0
    while i<len(lines)-1:
        local=E23_REVERSE_LOCAL.match(lines[i])
        f=FUNC.match(lines[i+1]) if local else None
        if not (local and f and f.group(1)==local.group(1) and f.group(3).rstrip('_')=='__safeDI_'+local.group(3)):
            i+=1;continue
        name=re.compile(r'(?<![\w.])'+re.escape(local.group(2))+r'(?!\w)')
        # the walk declares no such local here: its line is none of the walk's lines
        if lines[i].strip() in walk_local_lines: i+=1;continue
        e=block_end(lines,i+1)
        # the path's head must be the one the local read: a function whose parameters, or a statement in its body,
        # declare that name again would read another value at the path inside it
        head=local.group(4).split('.')[0]
        declares_head=re.compile(r'(?:^|[(,]\s*)'+re.escape(head)+r':|\blet '+re.escape(head)+r'\b')
        if declares_head.search(f.group(4)) or any(declares_head.search(b) for b in lines[i+2:e]): i+=1;continue
        # the local is visible only after it, in the block that declares it
        indent=len(local.group(1))
        k=e+1
        while k<len(lines) and (not lines[k].strip() or len(lines[k])-len(lines[k].lstrip())>=indent): k+=1
        outside=lines[e+1:k]
        if any(name.search(b) for b in outside) or not any(name.search(b) for b in lines[i+2:e]): i+=1;continue
        lines[i+2:e]=[name.sub(local.group(4),b) for b in lines[i+2:e]]
        del lines[i]
    return '\n'.join(lines)


# An override read from a module-level configuration made afresh (`__safeDI_<Module>_<Type>_MockConfiguration()`, a
# member path of it) is nil too: every override field of a configuration defaults to nil, and every configuration it
# nests to one made afresh. Entry 48 writes such a read where a body that has no configuration hands the function a
# new one (`NodeRecords.mockArgumentsHanded(to:labeled:by:in:slots:)`, seeds 551 555 749 818 887 899 956 of the
# public mock corpus).
NIL_OVERRIDE=re.compile(r'^(\s*(?:return |let `?\w+`?(?:: [^=]+)? = )?)if let safeDIBuilder = (?:nil|__safeDI_\w+_MockConfiguration\(\)(?:\.`?\w+`?)+) \{ .*? \} else \{ (.*) \}$')
def e71(text,walk=None):
    """entry 71 (proposed 12-01, the lead's rule "a shared function takes the override if any caller hands one, and a
    caller without one passes nil"): a node's one function, which a body with a configuration hands its override,
    is handed nil by a body that has none, where the walk's own function there reads no override. Written out at
    such a body's copy, its construction reads the override nil, which is the walk's construction alone."""
    text='\n'.join(NIL_OVERRIDE.sub(lambda match: match.group(1)+match.group(2),line) for line in text.split('\n'))
    # The override a construction function is handed, read from a configuration made afresh, is nil as well.
    return FRESH_OVERRIDE_ARGUMENT.sub('safeDIBuilder: nil',text)
FRESH_OVERRIDE_ARGUMENT=re.compile(r'(?<![\w.])safeDIBuilder: __safeDI_\w+_MockConfiguration\(\)(?:\.`?\w+`?)*\.safeDIBuilder(?=[,)])')
E42_CLOSURE_PARAMETER=re.compile(r'\{ *(?:[\w`, ]*, *)?`?(\w+)`?(?: *,[\w`, ]*)? in\b')
def e42_source(lines,k,label):
    """the declaration a read of `label` at line k resolves to, walking out through the blocks around it: ('parameter',
    line, spelled) for a parameter of the function a block belongs to, ('let', line, spelled or the wrapper the
    initializer constructs) for a let at the start of a statement of a block around it, ('top',) where none does
    before mock()'s body ends, or None where the name is bound some other way (a var, a for, a closure's parameter, a
    let whose type the line does not spell)"""
    read=re.compile(r'^\s*let `?'+re.escape(label)+r'`?(?:: (.+?))? = (.*)$')
    other=re.compile(r'^\s*(?:var|for)\b.*\b'+re.escape(label)+r'\b|^\s*(?:let|var) \(')
    current=len(lines[k])-len(lines[k].lstrip())
    for j in range(k-1,-1,-1):
        if not lines[j].strip(): continue
        indent=len(lines[j])-len(lines[j].lstrip())
        if indent>current: continue
        if indent<current:
            current=indent
            if MOCK.match(lines[j]): return ('top',)
            f=FUNC.match(lines[j])
            if f:
                for p in split_top(f.group(4)):
                    name,_,spelled=p.partition(': ')
                    if name.strip('`')==label: return ('parameter',j,spelled)
                continue
            closure=E42_CLOSURE_PARAMETER.search(lines[j])
            if closure and re.search(r'(?<![\w`])`?'+re.escape(label)+r'`?(?![\w`])',lines[j][closure.start():closure.end()]): return None
            continue
        bound=read.match(lines[j])
        if bound:
            if bound.group(1): return ('let',j,bound.group(1))
            made=re.match(r'^((?:\w+\.)*\w+<.+?>)(?:\(| \{)',bound.group(2))
            return ('let',j,made.group(1)) if made else None
        if other.search(lines[j]): return None
    return ('top',)
def ours_seen_total(lines,name):
    return sum(1 for x in lines if FUNC.match(x) and FUNC.match(x).group(3)==name)
def e42(text,walk=None):
    """entry 42 in a mock (lead, 12-01 18:53Z, widening the production reader's entry 42, the functions of a
    cycle's members side by side): the records declare a member's function where its value is not in scope, or
    take it as a parameter where it is, and hand it, as a parameter, a value the walk's nested copy captures. In the
    records' text a parameter `label: T` is dropped from a function, with its argument from each call, where every
    call hands it `label: label` and the name `label` at the call resolves (`e42_source`) to a parameter of a
    function around the call, or to a `let` at the start of a statement of a block around it, that is spelled `T`
    (a parameter or a let that states its type, or a wrapper the let's initializer constructs, `let x = W<…>(…)` or
    `let x = W<…> { … }`), or spelled `U` where `T` is `U?`, which the call wraps as the walk's copy does where it
    reads the value; and where the name `label` at the function's own declaration resolves to that same declaration
    for every call, or to none (`top`: the records declare the function in mock()'s body, where the walk's copy,
    laid out for comparing, is moved out too), in which case every call's must be a parameter. A wrapper whose
    closure then only calls the function is written as the walk writes a wrapper handed a function that takes
    nothing. The value handed is a binding already made, of the type taken, so passing it creates nothing a
    capture would not: no lazy wrapper's instance is made earlier by being passed, as the ruling requires (a call
    that hands `x.instance` hands no `label: label`). Refused, so left as it is: a function whose name the walk's text of the
    same mock declares another number of times, or whose copy there in the same order takes the label; a function declared again in the block
    it is declared in, read there as a value, or never called there; a label SafeDI generates (`__safeDI_`); a call that hands the
    label anything else or twice; a name bound by a var, a for, a tuple, a closure's parameter or a let whose type
    neither it nor its initializer spells; a call outside every function and block that binds it."""
    # every name is resolved in the records' text as written, whose lines this rewrite never moves until its end, so
    # a call inside a function whose parameter it has already dropped still reads that parameter, which the walk's
    # copy captures in turn
    original=text.split('\n');lines=list(original);dropped=[]
    # the walk's declarations of each name in the same mock, in order: a parameter is dropped only from the n-th
    # declaration of a name where the walk's n-th declaration of it does not take it
    theirs_by_name={};ours_seen={}
    for x in (walk or '').split('\n'):
        g=FUNC.match(x)
        if g: theirs_by_name.setdefault(g.group(3),[]).append(split_top(g.group(4)))
    for i,line in enumerate(original):
        f=FUNC.match(line)
        if not f: continue
        name=f.group(3);indent=len(f.group(1))
        ordinal=ours_seen.get(name,0);ours_seen[name]=ordinal+1
        # the block the function is declared in: a call of its name there, outside a block that declares the name
        # again, calls it
        start=0;end=len(original)
        for k in range(i-1,-1,-1):
            if original[k].strip() and len(original[k])-len(original[k].lstrip())<indent: start=k+1;break
        for k in range(i+1,len(original)):
            if original[k].strip() and len(original[k])-len(original[k].lstrip())<indent: end=k;break
        if any(FUNC.match(original[k]) and FUNC.match(original[k]).group(3)==name for k in range(start,end) if k!=i): continue
        as_value=re.compile(r'(?<![\w.`])'+re.escape(name)+r'(?![\w`(])')
        if any(as_value.search(x) for x in original[start:end]): continue
        call=re.compile(r'(?<![\w.`])'+re.escape(name)+r'\(')
        for parameter in split_top(f.group(4)):
            label,_,spelled=parameter.partition(': ')
            if not re.match(r'^\w+$',label) or label.startswith('__safeDI_') or not spelled: continue
            theirs=theirs_by_name.get(name,[])
            if len(theirs)!=ours_seen_total(original,name) or label in [p.partition(': ')[0].strip('`') for p in theirs[ordinal]]: continue
            at_declaration=e42_source(original,i,label)
            if at_declaration is None: continue
            edited=list(lines);refused=False;calls=0
            for k in range(start,end):
                if k==i: continue
                position=0
                while not refused:
                    found=call.search(edited[k],position)
                    if not found: break
                    source=e42_source(original,k,label)
                    if source is None or source[0]=='top' or not (source[2]==spelled or source[2]+'?'==spelled): refused=True;break
                    if at_declaration[0]=='top' and source[0]!='parameter': refused=True;break
                    if at_declaration[0]!='top' and source[:2]!=at_declaration[:2]: refused=True;break
                    depth=0
                    for close in range(found.end()-1,len(edited[k])):
                        if edited[k][close] in '([': depth+=1
                        elif edited[k][close] in ')]':
                            depth-=1
                            if depth==0: break
                    else: refused=True;break
                    arguments=split_top(edited[k][found.end():close])
                    ours=[a for a in arguments if a.partition(': ')[0].strip('`')==label]
                    if ours!=[label+': '+label]: refused=True;break
                    replaced=edited[k][:found.end()]+', '.join(a for a in arguments if a is not ours[0])
                    edited[k]=replaced+edited[k][close:]
                    position=len(replaced);calls+=1
                if refused: break
            if refused or not calls: continue
            g=FUNC.match(edited[i])
            parameters=[x for x in split_top(g.group(4)) if x!=parameter]
            edited[i]=g.group(1)+g.group(2)+name+'('+', '.join(parameters)+')'+g.group(5)+' {'
            lines=edited
            if name not in dropped: dropped.append(name)
    if not dropped: return text
    for name in dropped: lines=wrapper_of_function_taking_nothing(lines,name)
    return '\n'.join(lines)
e42=per_mock(e42)
E77_FUNCTION=re.compile(r'^( *(?:@\w+ )*(?:nonisolated )?func (__safeDI_\w+)\([^)]*\) -> )(.+) \{$')
def e77(text,walk=None):
    """entry 77 (the lead's ruling of 12-01 18:45Z and 19:24Z, "a home returns the concrete type it's declared in, and
    each erased place converts where it hands the value on"): a shared row returns the type it builds where the walk's
    function at an erased instantiator returns the existential the instantiator hands on. The records hand the
    function to that instantiator, which converts its result; written back as the walk's return type, nothing else
    on the line differs. A function the walk also declares with the records' return type is left alone."""
    walk_returns={}
    for line in walk.split('\n'):
        match=E77_FUNCTION.match(line)
        if match: walk_returns.setdefault(match.group(1),set()).add(match.group(3))
    lines=text.split('\n')
    for i,line in enumerate(lines):
        match=E77_FUNCTION.match(line)
        if not match: continue
        returns=walk_returns.get(match.group(1),set())
        if len(returns)!=1 or match.group(3) in returns: continue
        existential=next(iter(returns))
        # handed to an ErasedInstantiator or SendableErasedInstantiator whose last type argument is the existential
        handed_after_arguments=', %s>(%s)' % (existential,match.group(2))
        handed_alone='<%s>(%s)' % (existential,match.group(2))
        # and the function returns what its body builds: its last line constructs the type it states (Checks, 12-01)
        returned=lines[block_end(lines,i)-1] if block_end(lines,i)-1>i else ''
        if not re.search(r'(?<![\w.])'+re.escape(match.group(3))+r'[(.]',returned): continue
        if any('ErasedInstantiator<' in other and (other.endswith(handed_after_arguments) or other.endswith(handed_alone)) for other in lines):
            lines[i]=match.group(1)+existential+' {'
    return '\n'.join(lines)
REWRITES=[('39 homes',e39_homes),('41',e41),('49',e49),('35',e35),('20',e20),('19',e19),('16',e16_init),('1+2',unhoist),('48',e48),('71',e71),('65',e65),('50',e50),('19 reads',e19_reads),('28',e28),('11 nested',e11_nested),('11',e11),('5',e5),('3',e3),('8',e8),('48 annotation',e48_annotation),('9',e9),('6',e6),('4',e4),('23 reverse',e23_reverse),('21',e21),('18',e18),('26',e26),('42',e42),('68',e68),('25',e25),('36',e36),('11 per scope',e11_scopes),('77',e77)]

MOCK_PARAMETER=re.compile(r'^        (\w+): (.+?),?$')
ROOT_CONSTANT_BINDING=re.compile(r'^( *)let (\w+)(?:: ([^=]+))? = (\w+)$')
RECEIVED_FUNCTION=re.compile(r'^( *)func (__safeDI_\w+)\(\) -> (.+) \{$')
RECEIVED_FUNCTION_HANDED=re.compile(r'^( *)(let \w+ = (?:\w+\.)*\w+<(?:[^{]*, )?(.+)>)\((__safeDI_\w+)\)$')
def e20_received(text):
    """entry 20 with a loop member's `_received` function: where the walk binds a function that only calls a member
    of a loop of builders, with the arguments it captures, and hands it by reference once, the records, whose call
    hands the places their cycles entered, call the member in a closure. The function of one call, read nowhere but
    where it is handed, is that closure: both read the captured names when the builder is called. Each such function
    of `text` is written as the closure; a function read anywhere else, or of more than one line, is kept."""
    lines=text.split('\n');out=[];index=0
    while index<len(lines):
        declared=RECEIVED_FUNCTION.match(lines[index])
        handed=RECEIVED_FUNCTION_HANDED.match(lines[index+3]) if declared and index+3<len(lines) else None
        if (handed and handed.group(1)==declared.group(1) and handed.group(4)==declared.group(2) and handed.group(3)==declared.group(3)
                and lines[index+2]==declared.group(1)+'}' and lines[index+1].startswith(declared.group(1)+'    ')
                and not lines[index+1].startswith(declared.group(1)+'     ')
                and len(e63_reads(declared.group(2)).findall(text))==2):
            out+=[declared.group(1)+handed.group(2)+' {',lines[index+1],declared.group(1)+'}']
            index+=4;continue
        out.append(lines[index]);index+=1
    return '\n'.join(out)
def e63_fits(declared,constant_type):
    """a parameter or binding declared of the type of mock()'s parameter, or of its optional form"""
    declared=declared.strip()
    return declared in (constant_type,constant_type+'?')
FUNCTION_DECLARATION=re.compile(r'^( *)(?:@Sendable )?(?:nonisolated )?func (__safeDI_\w+)\((.*)\)( -> .+ \{)$')
WRAPPED_CALL_OPEN=re.compile(r'^( *)(.*= (?:\w+\.)*\w+<[^{]*>) \{$')
def e63_reads(name):
    # a read of the name: not a member, not a label, not a longer identifier
    return re.compile(r'(?<![\w.$])%s(?![\w:])' % re.escape(name))
def e63_declares(line,name):
    # a binding, a closure's parameter, or a parameter of a function declared there
    if re.search(r'\b(?:let|var) %s\b|\b%s in\b' % ((re.escape(name),)*2),line): return True
    match=FUNCTION_DECLARATION.match(line)
    return bool(match) and any(parameter.split(':')[0].strip()==name for parameter in e63_arguments(match.group(3)))
def e63_substitute(lines,start,end,name,constant):
    """reads of name in lines[start:end] become constant; None where a line there declares name again"""
    for line in lines[start:end]:
        if e63_declares(line,name): return None
    reads=e63_reads(name)
    return [reads.sub(constant,line) for line in lines[start:end]]
def e63_arguments(text):
    # the top-level `label: value` arguments of a call's argument text
    parts=[];depth=0;current=''
    for character in text:
        if character in '([{<': depth+=1
        elif character in ')]}>': depth-=1
        if character==',' and depth==0: parts.append(current.strip());current=''
        else: current+=character
    if current.strip(): parts.append(current.strip())
    return parts
def e63_calls(lines,name):
    """each call of name: (line index, start of its arguments, end of its arguments), or None for a bare reference"""
    calls=[];pattern=re.compile(r'(?<![\w.])%s\b(\(?)' % re.escape(name))
    for index,line in enumerate(lines):
        if FUNCTION_DECLARATION.match(line) and FUNCTION_DECLARATION.match(line).group(2)==name: continue
        for match in pattern.finditer(line):
            if not match.group(1): calls.append(None);continue
            depth=0
            for position in range(match.end()-1,len(line)):
                if line[position]=='(': depth+=1
                elif line[position]==')':
                    depth-=1
                    if depth==0: break
            calls.append((index,match.end(),position))
    return calls
def e63_enclosing(lines,index):
    """the indices of the lines that open the blocks enclosing lines[index], innermost first"""
    enclosing=[];indent=len(lines[index])-len(lines[index].lstrip())
    for above in range(index-1,-1,-1):
        line=lines[above]
        if not line.strip(): continue
        own=len(line)-len(line.lstrip())
        if own<indent and line.rstrip().endswith('{'): enclosing.append(above);indent=own
    return enclosing
def e63_bound_in_scope(lines,index,label):
    """a binding or parameter of label that lines[index] can read: one in a block that encloses it, before it"""
    enclosing=e63_enclosing(lines,index)
    for opener in enclosing:
        if e63_declares(lines[opener],label): return True
    blocks=[index]+enclosing
    for inner,opener in zip(blocks,blocks[1:]):
        indent=len(lines[opener])-len(lines[opener].lstrip())
        for line in lines[opener+1:inner]:
            own=len(line)-len(line.lstrip())
            if own==indent+4 and re.match(r'^ *(?:let|var) %s\b' % re.escape(label),line): return True
    return False
def e63_closes_on_copy_handed_nil(lines,index,name,label):
    """a call inside a copy of the function it calls, which takes no parameter of label, where no name of label is
    in scope: that copy was handed nil for label, so the call hands what the copy was handed"""
    for opener in e63_enclosing(lines,index):
        match=FUNCTION_DECLARATION.match(lines[opener])
        if match and match.group(2)==name:
            takes=any(parameter.split(':')[0].strip()==label for parameter in e63_arguments(match.group(3)))
            return not takes and not e63_bound_in_scope(lines,index,label)
    return False
def e63_rebinds_parameter_of_its_type(lines,index,name,bound_type):
    """a binding that hides a parameter of its name of the function it is in hides one of the type it is bound as"""
    enclosing=e63_enclosing(lines,index)
    match=FUNCTION_DECLARATION.match(lines[enclosing[0]]) if enclosing else None
    if not match: return True
    return all(parameter.split(':',1)[1].strip()==bound_type.strip() for parameter in e63_arguments(match.group(3))
               if parameter.split(':')[0].strip()==name)
def e63_one_mock(text):
    """entry 63 (lead, 11-30 16:19Z), in a mock only: a cycle's function the walk nests takes a parameter every call
    hands the same parameter of mock(), which the records' function, written in the mock root's body, reads directly.
    In both texts, a binding `let p = c` of a parameter c of mock(), untyped or typed as c or its optional, is dropped and its reads below it read c; then a
    function parameter of c's type or its optional that every call of the function hands c is dropped, with its
    arguments, and its reads read c; and a call's `label: nil` is dropped where the call is inside a copy of its function
    that takes no parameter of that label and has no name of it in scope, which that copy was handed nil for. A call that hands any other value keeps its argument, so the texts then still differ."""
    lines=text.split('\n')
    constants={};start=None
    for index,line in enumerate(lines):
        if MOCK.match(line): start=index;continue
        if start is not None:
            if line.startswith('    )'): break
            match=MOCK_PARAMETER.match(line)
            if match and match.group(1)!='safeDIOverrides': constants[match.group(1)]=match.group(2).split(' = ')[0].strip()
    if not constants and start is None: return text
    # bindings of a parameter of mock()
    index=0
    while index<len(lines):
        match=ROOT_CONSTANT_BINDING.match(lines[index])
        if (match and match.group(4) in constants and match.group(2)!=match.group(4)
                and (match.group(3) is None or e63_fits(match.group(3),constants[match.group(4)]))
                and e63_rebinds_parameter_of_its_type(lines,index,match.group(2),match.group(3) or constants[match.group(4)])):
            indent=len(match.group(1));end=index+1
            while end<len(lines) and (not lines[end].strip() or len(lines[end])-len(lines[end].lstrip())>=indent): end+=1
            substituted=e63_substitute(lines,index+1,end,match.group(2),match.group(4))
            if substituted is not None:
                lines[index+1:end]=substituted;del lines[index];continue
        index+=1
    # parameters every call hands one parameter of mock()
    names=sorted(set(FUNCTION_DECLARATION.match(line).group(2) for line in lines if FUNCTION_DECLARATION.match(line)))
    for name in names:
        declarations=[index for index,line in enumerate(lines) if FUNCTION_DECLARATION.match(line) and FUNCTION_DECLARATION.match(line).group(2)==name]
        labels=[]
        for index in declarations:
            for parameter in e63_arguments(FUNCTION_DECLARATION.match(lines[index]).group(3)):
                label=parameter.split(':')[0].strip()
                if label not in labels: labels.append(label)
        # a label SafeDI generates (`__safeDI_entered`) is no dependency a cycle threads: other entries read it
        for label in [label for label in labels if not label.startswith('__safeDI_')]:
            calls=e63_calls(lines,name)
            if not calls or None in calls: continue
            handed=set()
            for index,begin,finish in calls:
                arguments=dict((argument.split(': ',1)+[''])[:2] for argument in e63_arguments(lines[index][begin:finish]))
                handed.add(arguments.get(label))
            if len(handed)!=1: continue
            constant=handed.pop()
            if constant not in constants: continue
            changed=list(lines);ok=True
            for index in declarations:
                match=FUNCTION_DECLARATION.match(changed[index])
                parameters=e63_arguments(match.group(3))
                kept=[parameter for parameter in parameters if parameter.split(':')[0].strip()!=label]
                if len(kept)==len(parameters): continue
                # the parameter keeps its type: one of another type than mock()'s parameter is no copy of it
                if not all(e63_fits(parameter.split(':',1)[1],constants[constant]) for parameter in parameters if parameter.split(':')[0].strip()==label):
                    ok=False;break
                end=block_end(changed,index)
                substituted=e63_substitute(changed,index+1,end,label,constant)
                if substituted is None: ok=False;break
                changed[index+1:end]=substituted
                changed[index]='%sfunc %s(%s)%s' % (changed[index][:changed[index].index('func ')],name,', '.join(kept),match.group(4))
            if not ok: continue
            for index,begin,finish in reversed(e63_calls(changed,name)):
                kept=[argument for argument in e63_arguments(changed[index][begin:finish]) if not argument.startswith(label+': ')]
                changed[index]=changed[index][:begin]+', '.join(kept)+changed[index][finish:]
            lines=changed
    # a call's nil argument for a parameter its function does not take, where no name of that label is in scope
    for name in names:
        for index,begin,finish in reversed([call for call in e63_calls(lines,name) if call]):
            kept=[argument for argument in e63_arguments(lines[index][begin:finish])
                  if not (argument.endswith(': nil') and not argument.startswith('__safeDI_')
                          and e63_closes_on_copy_handed_nil(lines,index,name,argument.split(':')[0]))]
            lines[index]=lines[index][:begin]+', '.join(kept)+lines[index][finish:]
    # a wrapper made of a closure that calls a function with no arguments is made of the function
    index=0
    while index+2<len(lines):
        match=WRAPPED_CALL_OPEN.match(lines[index])
        call=re.match(r'^ *(__safeDI_\w+)\(\)$',lines[index+1])
        if match and call and lines[index+2]==match.group(1)+'}':
            lines[index:index+3]=['%s%s(%s)' % (match.group(1),match.group(2),call.group(1))]
        index+=1
    return '\n'.join(lines)
def e63(text,walk):
    """both texts normalized by entry 63, mock by mock"""
    ours=mock_bodies(text);theirs=mock_bodies(walk)
    if len(ours)!=len(theirs): return text,walk
    return '\n'.join(e63_one_mock(part) for part in ours),'\n'.join(e63_one_mock(part) for part in theirs)


# Entry 1+2's rewrite instantiates each call of a function a mock's body declares, and erases the function's
# configuration parameters and the parameters it is handed under their own names: the walk's nested copy declares
# none of them. What the erased parameters declared is then compared nowhere, so a function declared to take one
# type and handed a value of another, or a call that leaves out an argument the function takes, read as equal
# (lead, 11-30 17:57Z). Before any rewrite, every call of a function a mock's body declares is read against the
# function it calls (the nearest declaration of the name in scope): the call hands the labels the function
# declares, in order, and where the type of what a call hands can be read from the text (a parameter's or a
# binding's declared type, a type's initializer, a stored property of a struct the text declares, a place entered
# with a configuration), it is the parameter's type, or the parameter's type is that type made optional.
# A value whose type the text does not state is not compared; its label still is.
SIGNATURE_STRUCT=re.compile(r'^( *)(?:\w+ )*struct (\w+)\b[^{]*\{$')
SIGNATURE_EXTENSION=re.compile(r'^extension ([\w.]+)\b[^{]*\{$')
SIGNATURE_MEMBER=re.compile(r'^ *(?:(?:private|fileprivate|public|internal|nonisolated) )*(?:var|let) `?(\w+)`?: (.+?)(?: \{.*\}| \{)?$')
SIGNATURE_BINDING=re.compile(r'^ *(?:let|var) `?(\w+)`?(?:: (.+?))? = (.+)$')
SIGNATURE_PLACE=re.compile(r'^__safeDI_entered\.(?:leavingOut\.)?(entering|enteringNearest|passing)\((.*)\)$')
def signature_type(extension,spelled):
    """a type as the extension it is spelled in names it: a mock's own structs are named by the type they extend"""
    spelled=re.sub(r'\s+',' ',spelled.strip())
    return re.sub(r'(?<![\w.])(SafeDIOverrides|SafeDIMockConfiguration)\b',lambda m:extension+'.'+m.group(1),spelled) if extension else spelled
def signature_structs(lines):
    """the stored and computed properties of each struct the text declares, by the struct's qualified name"""
    structs={};extension=None;stack=[]
    for line in lines:
        e=SIGNATURE_EXTENSION.match(line)
        if e: extension=e.group(1);stack=[];continue
        while stack and len(line)-len(line.lstrip())<=stack[-1][0] and line.strip():
            if line.strip()=='}' and len(line)-len(line.lstrip())==stack[-1][0]: stack.pop();break
            stack.pop()
        s=SIGNATURE_STRUCT.match(line)
        if s:
            name=(extension+'.'+s.group(2)) if extension and len(s.group(1))==4 else s.group(2)
            structs.setdefault(name,{})
            stack.append((len(s.group(1)),name));continue
        if stack:
            m=SIGNATURE_MEMBER.match(line)
            if m and len(line)-len(line.lstrip())==stack[-1][0]+4 and not m.group(1).startswith('__safeDI_storage'):
                structs[stack[-1][1]].setdefault(m.group(1),signature_type(extension,m.group(2)))
    return structs
def signature_optional(spelled):
    o=re.fullmatch(r'(?:Swift\.)?Optional<(.+)>',spelled)
    if o: return o.group(1)
    if spelled.endswith('?'):
        inner=spelled[:-1]
        return inner[1:-1] if inner.startswith('(') and inner.endswith(')') and len(split_top(inner[1:-1]))==1 and '->' in inner else inner
    return None
def signature_matches(declared,handed):
    if handed is None: return True
    if handed=='nil': return signature_optional(declared) is not None
    # a @Sendable function is handed where a function of the same type is taken
    return any(declared==value or signature_optional(declared)==value for value in (handed,handed.replace('@Sendable ','')))
# Entry 70 (checks lead, 12-01): a call hands `label: x`, a binding of `T`, to a parameter the function declares `T?`
# (Swift makes the argument optional), where every call of that function in the walk's text that hands the label
# hands it the same name `x`, and at least one does. Not where the walk hands `nil` or another name, nor where `x` is
# declared with another type than the parameter's, beyond `any`: those build other values. The name resolves to a
# binding at the call, as every argument the check reads does (`expression_type`). Value cells: fills' three
# lazy-cycle-in-fill tests (`AWAITING_CELLS['70']`).
SIGNATURE_ENTRIES=[]
def promoted_as_the_walk_hands(name,label,value,spelled,value_type,walk):
    if walk is None or value_type is None or not re.fullmatch(r'[A-Za-z_]\w*',value.strip()): return False
    def bare(t): return re.sub(r'\bany ','',t).replace('(','').replace(')','').replace(' ','')
    wrapped=signature_optional(spelled)
    if wrapped is None or bare(wrapped)!=bare(value_type): return False
    handed_by_walk=[]
    for call in re.finditer(r'(?<![\w.`])(?<!func )`?'+re.escape(name)+r'`?\(',walk):
        depth=0
        for close in range(call.end()-1,len(walk)):
            if walk[close] in '([': depth+=1
            elif walk[close] in ')]':
                depth-=1
                if depth==0: break
        for argument in split_top(walk[call.end():close]):
            walk_label,_,walk_value=argument.partition(': ')
            if walk_label.strip('`')==label: handed_by_walk.append(walk_value.strip())
    return bool(handed_by_walk) and all(v==value.strip() for v in handed_by_walk)
def check_signatures(text,walk=None):
    lines=text.split('\n')
    structs=signature_structs(lines)
    extension=None
    i=0
    while i<len(lines):
        e=SIGNATURE_EXTENSION.match(lines[i])
        if e: extension=e.group(1)
        if not MOCK.match(lines[i]): i+=1; continue
        start=i
        while not lines[i].endswith('{'): i+=1
        header=' '.join(x.strip() for x in lines[start:i+1])
        end=i+1
        while lines[end]!='    }': end+=1
        check_mock_signatures(lines[i+1:end],header,extension,structs,walk)
        i=end+1
def check_mock_signatures(body,header,extension,structs,walk=None):
    # the scopes: each block of the body, by the line that opens it, with the functions and bindings it declares
    parameters=[(p.split(':')[0].split(' ')[-1].strip('`'),signature_type(extension,p.split(':',1)[1].split(' = ')[0])) for p in split_top(re.search(r'mock\((.*)\)',header).group(1)) if ':' in p]
    opened=[None]*len(body)  # the index of the line that opens the block each line is directly in, -1 for the body
    stack=[(4,-1)]
    for k,line in enumerate(body):
        indentation=len(line)-len(line.lstrip())
        if line.strip():
            while stack[-1][0]>=indentation and len(stack)>1: stack.pop()
        opened[k]=stack[-1][1]
        if line.rstrip().endswith('{') and line.strip():
            stack.append((indentation,k))
    functions={}
    for k,line in enumerate(body):
        f=FUNC.match(line)
        if f: functions.setdefault((opened[k],f.group(3).strip('`')),k)
    def enclosing(k):
        chain=[];block=opened[k]
        while block is not None and block!=-1:
            chain.append(block);block=opened[block]
        return chain+[-1]
    def function_named(name,k):
        for block in enclosing(k):
            if (block,name) in functions: return functions[(block,name)]
        return None
    def declared_parameters(k):
        return [(p.split(':')[0].split(' ')[-1].strip('`'),p.split(':',1)[1].split(' = ')[0].strip(),' = ' in p) for p in split_top(FUNC.match(body[k]).group(4))]
    def name_type(name,k,seen):
        # the nearest binding of the name before line k, in the blocks that enclose it, innermost first
        for block in enclosing(k):
            first=block+1 if block!=-1 else 0
            for position in range(k-1,first-1,-1):
                if opened[position]!=block: continue
                b=SIGNATURE_BINDING.match(body[position])
                if b and b.group(1)==name:
                    if b.group(2): return signature_type(extension,b.group(2))
                    return expression_type(b.group(3),position,seen)
            if block!=-1:
                opener=body[block]
                if FUNC.match(opener):
                    for label,spelled,_ in declared_parameters(block):
                        if label==name: return signature_type(extension,spelled)
                    continue
                if re.search(r'\{ *[\w`, ]+ in$',opener) and re.search(r'(?<![\w`])'+re.escape(name)+r'(?![\w`])',opener.rsplit('{',1)[1]):
                    return None  # a closure's parameter: not spelled
        for label,spelled in parameters:
            if label==name: return spelled
        return None
    def expression_type(expression,k,seen):
        expression=expression.strip()
        if (expression,k) in seen: return None
        seen=seen|{(expression,k)}
        if expression=='nil': return 'nil'
        place=SIGNATURE_PLACE.match(expression)
        if place:
            arguments=split_top(place.group(2))
            arguments=[a for a in arguments if not a.startswith('nearestOfType:')]
            configuration=expression_type(arguments[-1],k,seen) if arguments else None
            # a place entered is of the receiver's kind of places (`__safeDI_Entered`, or `__safeDI_SendableEntered`
            # beneath a @Sendable function), which only the receiver's declared type tells
            receiver=re.fullmatch(r'(__safeDI_\w*Entered)<.+>',name_type('__safeDI_entered',k,seen) or '')
            return '%s<%s>'%(receiver.group(1),configuration) if configuration and receiver else None
        call=re.fullmatch(r'([A-Z][\w.]*(?:<.+>)?)(?:\((.*)\)| \{.*)',expression)
        # a static function of a type (`mock`, a `customMockName`'s) is no initializer, and is not read here
        if call and not re.search(r'\.(?:mock|__safeDI_mock)\b|\.[a-z_]\w*$',call.group(1)) and not call.group(1).endswith(('.init',)):
            return signature_type(extension,call.group(1))
        chosen=re.fullmatch(r'if let safeDIBuilder = .* \{ (?:try |await )*safeDIBuilder\(.*\) \} else \{ (?:try |await )*([A-Z][\w.]*(?:<.+>)?)\(.*\) \}',expression)
        if chosen and not re.search(r'\.(?:mock|__safeDI_mock)\b|\.[a-z_]\w*$',chosen.group(1)): return signature_type(extension,chosen.group(1))
        path=re.fullmatch(r'`?(\w+)`?((?:\.\w+)*)',expression)
        if not path: return None
        base=name_type(path.group(1),k,seen) if path.group(1)[0].islower() or path.group(1).startswith('_') else None
        for member in [m for m in path.group(2).split('.') if m]:
            if base is None: return None
            entered=re.fullmatch(r'__safeDI_\w*Entered<(.+)>',base)
            if entered and member=='configuration': base=entered.group(1); continue
            fields=structs.get(base)
            if fields is None or member not in fields: return None
            base=fields[member]
        return base
    # what a function's configuration parameters declare, where the struct of a field handed to them is declared in
    # another file: a configuration is the one of the type the function builds (its return type, or the type its body
    # builds where no override is set), as a type's configuration or as an optional override that returns that type;
    # a level's configuration of a loop is the configuration of the type its name holds
    for k,line in enumerate(body):
        f=FUNC.match(line)
        if not f: continue
        returned=re.sub(r'^(?:async |throws )*-> ','',f.group(5).strip())
        block=body[k+1:block_end(body,k)] if line.rstrip().endswith('{') else []
        # an erased type's function builds the type it erases inside the eraser's initializer
        built=set(m.group(1) for x in block for e in re.finditer(r'\} else \{ (.*)$',x) for m in re.finditer(r'(?<![\w.])([A-Z][\w.]*?)(?:\.\w+)?\(',e.group(1)))
        for label,spelled,_ in declared_parameters(k):
            builds={returned}|built
            if label=='safeDIOverrides':
                configuration=re.fullmatch(r'([\w.]+)\.(?:SafeDIMockConfiguration|SafeDIOverrides)',spelled)
                closure=signature_optional(spelled)
                returns=re.fullmatch(r'(?:@Sendable )?\(.*\) (?:async |throws )*-> (.+)',closure) if closure else None
                if configuration and configuration.group(1) not in builds or not configuration and not (returns and returns.group(1) in builds):
                    raise SystemExit('%s takes a configuration %s, and builds %s'%(f.group(3),spelled,' or '.join(sorted(builds))))
            loop=re.fullmatch(r'__safeDI_(\w+?)_loopConfiguration_*',label)
            # the name spells a nested type's dots as underscores; the loop's level is a mock root's own overrides there
            if loop and signature_type(extension,spelled).replace('.','_') not in (loop.group(1)+'_SafeDIMockConfiguration',loop.group(1)+'_SafeDIOverrides','__safeDI_%s_LoopOverrides'%loop.group(1)):
                raise SystemExit('%s takes the loop configuration of %s as %s'%(f.group(3),loop.group(1),spelled))
    for k,line in enumerate(body):
        for call in re.finditer(r'(?<![\w.`])(`?__safeDI_\w+`?)\(',line):
            name=call.group(1).strip('`')
            callee=function_named(name,k)
            if callee is None or callee==k: continue
            depth=0
            for close in range(call.end()-1,len(line)):
                if line[close] in '([': depth+=1
                elif line[close] in ')]':
                    depth-=1
                    if depth==0: break
            arguments=split_top(line[call.end():close])
            declared=declared_parameters(callee)
            # a function with an unlabeled parameter is called by position, which no generated function is
            if any(p.startswith('_ ') for p in split_top(FUNC.match(body[callee]).group(4))): continue
            handed={}
            for argument in arguments:
                label,_,value=argument.partition(': ')
                handed[label.strip('`')]=value
            labels=[a.partition(': ')[0].strip('`') for a in arguments]
            required=[label for label,_,defaulted in declared if not defaulted]
            if [label for label in labels if label not in [d[0] for d in declared]] or any(label not in labels for label in required) or labels!=[d[0] for d in declared if d[0] in labels]:
                raise SystemExit('a call of %s hands the labels (%s), and the function declares (%s), at: %s'%(name,', '.join(labels),', '.join(d[0] for d in declared),line.strip()))
            for label,spelled,_ in declared:
                if label not in handed: continue
                spelled=signature_type(extension,spelled)
                value_type=expression_type(handed[label],k,frozenset())
                if not signature_matches(spelled,value_type):
                    if promoted_as_the_walk_hands(name,label,handed[label],spelled,value_type,walk):
                        SIGNATURE_ENTRIES.append('70')
                        continue
                    raise SystemExit('a call of %s hands %s a %s, and the function declares %s'%(name,label,value_type,spelled))

MOCK_PARAMETER=re.compile(r'^        (\w+): (.+?),?$')
ROOT_CONSTANT_BINDING=re.compile(r'^( *)let (\w+)(?:: ([^=]+))? = (\w+)$')
def e63_fits(declared,constant_type):
    """a parameter or binding declared of the type of mock()'s parameter, or of its optional form"""
    declared=declared.strip()
    return declared in (constant_type,constant_type+'?')
FUNCTION_DECLARATION=re.compile(r'^( *)(?:@Sendable )?(?:nonisolated )?func (__safeDI_\w+)\((.*)\)( -> .+ \{)$')
WRAPPED_CALL_OPEN=re.compile(r'^( *)(.*= (?:\w+\.)*\w+<[^{]*>) \{$')
def e63_reads(name):
    # a read of the name: not a member, not a label, not a longer identifier
    return re.compile(r'(?<![\w.$])%s(?![\w:])' % re.escape(name))
def e63_declares(line,name):
    # a binding, a closure's parameter, or a parameter of a function declared there
    if re.search(r'\b(?:let|var) %s\b|\b%s in\b' % ((re.escape(name),)*2),line): return True
    match=FUNCTION_DECLARATION.match(line)
    return bool(match) and any(parameter.split(':')[0].strip()==name for parameter in e63_arguments(match.group(3)))
def e63_substitute(lines,start,end,name,constant):
    """reads of name in lines[start:end] become constant; None where a line there declares name again"""
    for line in lines[start:end]:
        if e63_declares(line,name): return None
    reads=e63_reads(name)
    return [reads.sub(constant,line) for line in lines[start:end]]
def e63_arguments(text):
    # the top-level `label: value` arguments of a call's argument text
    parts=[];depth=0;current=''
    for character in text:
        if character in '([{<': depth+=1
        elif character in ')]}>': depth-=1
        if character==',' and depth==0: parts.append(current.strip());current=''
        else: current+=character
    if current.strip(): parts.append(current.strip())
    return parts
def e63_calls(lines,name):
    """each call of name: (line index, start of its arguments, end of its arguments), or None for a bare reference"""
    calls=[];pattern=re.compile(r'(?<![\w.])%s\b(\(?)' % re.escape(name))
    for index,line in enumerate(lines):
        if FUNCTION_DECLARATION.match(line) and FUNCTION_DECLARATION.match(line).group(2)==name: continue
        for match in pattern.finditer(line):
            if not match.group(1): calls.append(None);continue
            depth=0
            for position in range(match.end()-1,len(line)):
                if line[position]=='(': depth+=1
                elif line[position]==')':
                    depth-=1
                    if depth==0: break
            calls.append((index,match.end(),position))
    return calls
def e63_enclosing(lines,index):
    """the indices of the lines that open the blocks enclosing lines[index], innermost first"""
    enclosing=[];indent=len(lines[index])-len(lines[index].lstrip())
    for above in range(index-1,-1,-1):
        line=lines[above]
        if not line.strip(): continue
        own=len(line)-len(line.lstrip())
        if own<indent and line.rstrip().endswith('{'): enclosing.append(above);indent=own
    return enclosing
def e63_bound_in_scope(lines,index,label):
    """a binding or parameter of label that lines[index] can read: one in a block that encloses it, before it"""
    enclosing=e63_enclosing(lines,index)
    for opener in enclosing:
        if e63_declares(lines[opener],label): return True
    blocks=[index]+enclosing
    for inner,opener in zip(blocks,blocks[1:]):
        indent=len(lines[opener])-len(lines[opener].lstrip())
        for line in lines[opener+1:inner]:
            own=len(line)-len(line.lstrip())
            if own==indent+4 and re.match(r'^ *(?:let|var) %s\b' % re.escape(label),line): return True
    return False
def e63_closes_on_copy_handed_nil(lines,index,name,label):
    """a call inside a copy of the function it calls, which takes no parameter of label, where no name of label is
    in scope: that copy was handed nil for label, so the call hands what the copy was handed"""
    for opener in e63_enclosing(lines,index):
        match=FUNCTION_DECLARATION.match(lines[opener])
        if match and match.group(2)==name:
            takes=any(parameter.split(':')[0].strip()==label for parameter in e63_arguments(match.group(3)))
            return not takes and not e63_bound_in_scope(lines,index,label)
    return False
def e63_rebinds_parameter_of_its_type(lines,index,name,bound_type):
    """a binding that hides a parameter of its name of the function it is in hides one of the type it is bound as"""
    enclosing=e63_enclosing(lines,index)
    match=FUNCTION_DECLARATION.match(lines[enclosing[0]]) if enclosing else None
    if not match: return True
    return all(parameter.split(':',1)[1].strip()==bound_type.strip() for parameter in e63_arguments(match.group(3))
               if parameter.split(':')[0].strip()==name)
def e63_one_mock(text):
    """entry 63 (lead, 11-30 16:19Z), in a mock only: a cycle's function the walk nests takes a parameter every call
    hands the same parameter of mock(), which the records' function, written in the mock root's body, reads directly.
    In both texts, a binding `let p = c` of a parameter c of mock(), untyped or typed as c or its optional, is dropped and its reads below it read c; then a
    function parameter of c's type or its optional that every call of the function hands c is dropped, with its
    arguments, and its reads read c; and a call's `label: nil` is dropped where the call is inside a copy of its function
    that takes no parameter of that label and has no name of it in scope, which that copy was handed nil for. A call that hands any other value keeps its argument, so the texts then still differ."""
    lines=text.split('\n')
    constants={};start=None
    for index,line in enumerate(lines):
        if MOCK.match(line): start=index;continue
        if start is not None:
            if line.startswith('    )'): break
            match=MOCK_PARAMETER.match(line)
            if match and match.group(1)!='safeDIOverrides': constants[match.group(1)]=match.group(2).split(' = ')[0].strip()
    if not constants and start is None: return text
    # bindings of a parameter of mock()
    index=0
    while index<len(lines):
        match=ROOT_CONSTANT_BINDING.match(lines[index])
        if (match and match.group(4) in constants and match.group(2)!=match.group(4)
                and (match.group(3) is None or e63_fits(match.group(3),constants[match.group(4)]))
                and e63_rebinds_parameter_of_its_type(lines,index,match.group(2),match.group(3) or constants[match.group(4)])):
            indent=len(match.group(1));end=index+1
            while end<len(lines) and (not lines[end].strip() or len(lines[end])-len(lines[end].lstrip())>=indent): end+=1
            substituted=e63_substitute(lines,index+1,end,match.group(2),match.group(4))
            if substituted is not None:
                lines[index+1:end]=substituted;del lines[index];continue
        index+=1
    # parameters every call hands one parameter of mock()
    names=sorted(set(FUNCTION_DECLARATION.match(line).group(2) for line in lines if FUNCTION_DECLARATION.match(line)))
    for name in names:
        declarations=[index for index,line in enumerate(lines) if FUNCTION_DECLARATION.match(line) and FUNCTION_DECLARATION.match(line).group(2)==name]
        labels=[]
        for index in declarations:
            for parameter in e63_arguments(FUNCTION_DECLARATION.match(lines[index]).group(3)):
                label=parameter.split(':')[0].strip()
                if label not in labels: labels.append(label)
        # a label SafeDI generates (`__safeDI_entered`) is no dependency a cycle threads: other entries read it
        for label in [label for label in labels if not label.startswith('__safeDI_')]:
            calls=e63_calls(lines,name)
            if not calls or None in calls: continue
            handed=set()
            for index,begin,finish in calls:
                arguments=dict((argument.split(': ',1)+[''])[:2] for argument in e63_arguments(lines[index][begin:finish]))
                handed.add(arguments.get(label))
            if len(handed)!=1: continue
            constant=handed.pop()
            if constant not in constants: continue
            changed=list(lines);ok=True
            for index in declarations:
                match=FUNCTION_DECLARATION.match(changed[index])
                parameters=e63_arguments(match.group(3))
                kept=[parameter for parameter in parameters if parameter.split(':')[0].strip()!=label]
                if len(kept)==len(parameters): continue
                # the parameter keeps its type: one of another type than mock()'s parameter is no copy of it
                if not all(e63_fits(parameter.split(':',1)[1],constants[constant]) for parameter in parameters if parameter.split(':')[0].strip()==label):
                    ok=False;break
                end=block_end(changed,index)
                substituted=e63_substitute(changed,index+1,end,label,constant)
                if substituted is None: ok=False;break
                changed[index+1:end]=substituted
                changed[index]='%sfunc %s(%s)%s' % (changed[index][:changed[index].index('func ')],name,', '.join(kept),match.group(4))
            if not ok: continue
            for index,begin,finish in reversed(e63_calls(changed,name)):
                kept=[argument for argument in e63_arguments(changed[index][begin:finish]) if not argument.startswith(label+': ')]
                changed[index]=changed[index][:begin]+', '.join(kept)+changed[index][finish:]
            lines=changed
    # a call's nil argument for a parameter its function does not take, where no name of that label is in scope
    for name in names:
        for index,begin,finish in reversed([call for call in e63_calls(lines,name) if call]):
            kept=[argument for argument in e63_arguments(lines[index][begin:finish])
                  if not (argument.endswith(': nil') and not argument.startswith('__safeDI_')
                          and e63_closes_on_copy_handed_nil(lines,index,name,argument.split(':')[0]))]
            lines[index]=lines[index][:begin]+', '.join(kept)+lines[index][finish:]
    # a wrapper made of a closure that calls a function with no arguments is made of the function
    index=0
    while index+2<len(lines):
        match=WRAPPED_CALL_OPEN.match(lines[index])
        call=re.match(r'^ *(__safeDI_\w+)\(\)$',lines[index+1])
        if match and call and lines[index+2]==match.group(1)+'}':
            lines[index:index+3]=['%s%s(%s)' % (match.group(1),match.group(2),call.group(1))]
        index+=1
    return '\n'.join(lines)
def e63(text,walk):
    """both texts normalized by entry 63, mock by mock"""
    ours=mock_bodies(text);theirs=mock_bodies(walk)
    if len(ours)!=len(theirs): return text,walk
    return '\n'.join(e63_one_mock(part) for part in ours),'\n'.join(e63_one_mock(part) for part in theirs)



def function_name(line, indentation):
    """`NodeRecordsChecks.functionName`: the local function `line` declares at `indentation`, or None"""
    if not line.startswith(' ' * indentation): return None
    m = re.match(r'func ([^(]+)\(', line[indentation:].replace('@Sendable nonisolated ', ''))
    return m.group(1) if m else None


def hoisted_parts(lines, indentation, names_declared_above=frozenset()):
    """`NodeRecordsChecks.hoisted`: `lines` as its parts in order, each line that is no local function at
    `indentation`, and each local function there, with the functions declared inside it before it, all at
    `indentation`"""
    indent = ' ' * indentation
    parts = []
    # a function moved out beside another of its name, or beneath one, would be taken for it, so it stays inside the
    # function around it
    declared_names = set(names_declared_above) | set(n for n in (function_name(x, indentation) for x in lines) if n)
    moved_out = {}
    index = 0
    while index < len(lines):
        line = lines[index]
        declaration = line[indentation:].replace('@Sendable nonisolated ', '')
        end = next((k for k in range(index + 1, len(lines)) if lines[k] == indent + '}'), None) if line.startswith(indent) and declaration.startswith('func ') and line.endswith('{') else None
        if end is None:
            parts.append([line])
            index += 1
            continue
        takes_overrides = 'safeDIOverrides: ' in line
        inner = hoisted_parts(lines[index + 1:end], indentation + 4, frozenset(declared_names))
        # a function that calls a function that stays inside stays too: moved out, it would no longer see it
        staying = set()
        while True:
            moved_here = dict(moved_out)
            moves = []
            for part in inner:
                reads_enclosing = 'safeDIOverrides: ' not in part[0] and any(re.search(r'(?<![\w.])safeDIOverrides(?![\w:])', x) for x in part[1:])
                moved = [x[4:] for x in part]
                name = function_name(moved[0], indentation)
                calls_staying = any(re.search(r'(?<![\w.])' + re.escape(n) + r'(?!\w)', x) for n in staying for x in part[1:])
                ok = len(part) > 1 and not (takes_overrides and reads_enclosing) and name and name not in declared_names and moved_here.get(name, moved) == moved and not calls_staying
                if ok: moved_here[name] = moved
                moves.append(ok)
            staying_now = set(n for part, ok in zip(inner, moves) if not ok for n in [function_name(part[0], indentation + 4)] if n)
            if staying_now == staying: break
            staying = staying_now
        body = []
        for part, ok in zip(inner, moves):
            if ok:
                moved = [x[4:] for x in part]
                moved_out[function_name(moved[0], indentation)] = moved
                parts.append(moved)
            else:
                body += part
        parts.append([line] + body + [lines[end]])
        index = end + 1
    return parts


def unbound_reads(text):
    """The generated value names (`__safeDI_…`, no function's) a local function reads that neither it, nor a function
    around it, takes as a parameter, nor its body or a body around it binds with `let` or `var` (a local function may
    read a name its scope binds after it): text that reads a name its scope does not bind, which no rewrite may read as
    some other binding (C1 11-30, a parameter dropped from a function and its calls while its body still reads it).
    `mock()`'s own body is the outermost scope; an argument's label is no read."""
    lines = text.split('\n')
    functions = set(m.group(3).strip('`') for m in (FUNC.match(x) for x in lines) if m)
    binding = re.compile(r'^( *)(?:let|var) (__safeDI_\w+)\b')
    # each scope: (first line, last line, indent of its body, names it binds); the outermost is each mock()'s body
    scopes = []
    for k, line in enumerate(lines):
        f = FUNC.match(line)
        if f:
            end = block_end(lines, k)
            names = set(re.findall(r'(?:^|, )(?:\w+ )?(\w+): ', f.group(4)))
            depth = len(f.group(1)) + 4
            names |= set(m.group(2) for m in (binding.match(x) for x in lines[k + 1:end]) if m and len(m.group(1)) == depth)
            scopes.append((k, end, names))
    root = set(m.group(2) for m in (binding.match(x) for x in lines) if m and len(m.group(1)) == 8)
    # the names a local function takes or a scope binds; a member a helper type declares is none
    values = set().union(root, *(names for _, _, names in scopes)) - functions
    unbound = set()
    for k, line in enumerate(lines):
        if FUNC.match(line):
            continue
        reads = [name for name in re.findall(r'(?<![\w.])(__safeDI_\w+)(?!\w)(?!: )', line) if name in values]
        if not reads:
            continue
        bound = set(root).union(*(names for start, end, names in scopes if start < k < end))
        unbound |= set(name for name in reads if name not in bound)
    return unbound


ZERO_ARGUMENT_WRAPPER = re.compile(r'(\b(?:Sendable)?(?:(?:Erased)?Instantiator|LazilyInstantiated)<[^\n]*>) \{\n *(__safeDI_\w+)\(\)\n *\}')


def comparable_as_walk(text):
    """`text` laid out as `NodeRecordsChecks.comparableWithHomesRestored` lays out the walk it is compared with: each
    local function moved out to mock()'s level, none marked `@Sendable nonisolated` there, a wrapper whose closure only
    calls a function handed it, and each body's functions in order before its statements. A rewrite that writes a
    function where the walk declares it, nested, then reads as the walk's text does."""
    joined = '\n'.join(line for part in hoisted_parts(text.split('\n'), 8) for line in part)
    joined = joined.replace('\n        @Sendable nonisolated func ', '\n        func ')
    joined = ZERO_ARGUMENT_WRAPPER.sub(r'\1(\2)', joined)
    lines, functions, statements = [], [], []
    for part in hoisted_parts(joined.split('\n'), 8):
        if len(part) > 1:
            functions.append(part)
        elif part[0].startswith('        '):
            statements += part
        else:
            lines += [x for f in sorted(functions, key='\n'.join) for x in f] + statements + part
            functions, statements = [], []
    lines += [x for f in sorted(functions, key='\n'.join) for x in f] + statements
    return '\n'.join(lines)

def rewritten(text, walk):
    used = []
    E68_RECORDS[:] = [text]
    for name, rewrite in REWRITES:
        del ALSO_USED[:]
        result = rewrite(text, walk)
        if result != text and name != '3':
            used.append(name)
        text = result
        for also in sorted(set(ALSO_USED)):
            used.append(also)
    return text, used


def compare(records_path, walk_path):
    records = open(records_path).read()
    walk = open(walk_path).read()
    if records == walk:
        # byte-identical texts are equal as they are; the rewrites expect the records' form, and one (1+2 with a fill body
        # the mock hoists, 2.4.7 gen3 seeds 10, 13 and 60) moves text on the records' side only
        return [], None
    DROPPED_24.clear()
    E23_RECORDS[0] = records
    del E11_BEFORE[:]
    try:
        SIGNATURE_ENTRIES.clear()
        check_signatures(records, walk)
        # the rewrites read each generated value where its function is handed it, so records that read one their
        # scope does not bind would have it read as some other binding's: they are refused before any rewrite
        unbound = unbound_reads(records)
        if unbound: raise SystemExit('the records read %s, which no scope around the read binds' % ', '.join(sorted(unbound)))
        text, used = rewritten(records, walk)
        used = sorted(set(SIGNATURE_ENTRIES)) + used
    except (Exception, SystemExit) as error:  # a shape no rewrite expects, or one a rewrite refuses, fails closed
        # names the line of this script that failed, so a reader that exits is a finding with a place, never a verdict
        frame = traceback.extract_tb(error.__traceback__)[-1]
        return used_none, 'rewrite failed at %s line %d (%s): %r' % (os.path.basename(frame.filename), frame.lineno, frame.name, error)
    text = resolve_ambiguous_plain(text, walk, used)
    if text != walk:
        # entry 11 into caller: read only where the texts still differ
        del ALSO_USED[:]
        moved = e11_into_caller(text)
        if moved != text:
            used += sorted(set(ALSO_USED))
            text = moved
    if text != walk and comparable_as_walk(text) == walk:
        # a rewrite that writes a function nested where the walk, laid out for comparing, has it moved out
        text = walk
    if text != walk and e20_received(text) == e20_received(walk):
        # entry 20 with a loop member's `_received` function, read only where the texts still differ
        used.append('20 received')
        text = walk
    if text != walk:
        # entry 63 is read last, and only where the texts still differ, so a pair equal without it stays so
        ours_63, theirs_63 = e63(text, walk)
        if ours_63 == theirs_63:
            used.append('63')
            text = walk
    if text == walk:
        held = sorted(set(name for name in used if name in AWAITING_CELLS and not AWAITING_CELLS[name]))
        if held and not IGNORE_HOLDS:
            return used, 'held: the texts match after rewrite (entries: %s), but no value cell is named for: %s' % (
                ', '.join(used), ', '.join(held))
        return used, None
    ours = text.split('\n')
    theirs = walk.split('\n')
    for number in range(max(len(ours), len(theirs))):
        left = ours[number] if number < len(ours) else '<end of text>'
        right = theirs[number] if number < len(theirs) else '<end of text>'
        if left != right:
            return used, 'line %d differs after rewrite (entries: %s)\n  records: %s\n  walk:    %s' % (
                number + 1, ', '.join(used) or 'none', left, right)
    return used, 'texts differ'



def resolve_ambiguous_plain(text, walk, used):
    """Entry 24 drops a function's marker where the walk declares a function of that name at that depth plain, but
    the walk can declare one plain at one place and @Sendable at another, as a cycle's member built again beneath a
    @Sendable function is: there the walk's line at the same place decides, and a function whose marker entry 24
    dropped keeps it where the walk's line does. A function the records declare plain is never marked."""
    if '24' not in used:
        return text
    theirs = walk.split('\n')
    lines = text.split('\n')
    for number, line in enumerate(lines):
        declared = FUNC.match(line)
        if not declared or declared.group(2) != 'func ':
            continue
        # entry 21 may since have named it after its binding's type (`__safeDI_t6Builder_` as `__safeDI_t6Builder_T6`)
        depth, named = len(declared.group(1)), stem(declared.group(3))
        if not any(dropped_depth == depth and (named == dropped or named.startswith(dropped + '_')) for dropped_depth, dropped in DROPPED_24):
            continue
        kept = declared.group(1) + '@Sendable nonisolated ' + line[len(declared.group(1)):]
        if number < len(theirs) and theirs[number] == kept:
            lines[number] = kept
    return '\n'.join(lines)


used_none = []
# Lead, 2026-11-28 04:25Z: an entry approved on the condition that its values are equal counts as unclassified
# until the tests that compare those values are named. Each entry here lists those tests; an empty list holds
# every pair the entry is used on, which then prints "held" and not the words a gate reads as equal.
AWAITING_CELLS = {
    # entry 11 nested (lead, 12-01 08:21Z; corpus seed 3207): the cell compares values, identities and creation order,
    # the override of the nested place read there and the other path's read on its own
    '11 nested': ['SafeDIToolNodeRecordsMockCycleWalkTests/mock_buildsTheWalksValues_whenFunctionNamedApartAtRootIsCalledOnlyByFunctionOfItsOwnLabel'],
    # entry 70 (checks lead, 12-01): an argument made optional at a call where the walk hands the same name; fills'
    # three tests compile and run the value oracle on the lazy cycle inside a fill
    '70': [
        'SafeDIToolPublicMockTests/generate_passesParameterToFunctionLazyCycleClosesOnInsideFill_whenCycleThroughInstantiatorsHoldsOnlyPublicMockCallThatReceivesLabel',
        'SafeDIToolPublicMockTests/generate_passesParameterToFunctionLazyCycleClosesOnInsideFill_whenOnlyPublicMockCallInCycleReceivesLabel',
        'SafeDIToolPublicMockTests/generate_passesEachPublicMockCallInsideFillsWhatItsCallerHolds_whenOneCallerIsBuiltBeforeLabelAndAnotherAfter',
    ],
    # entry 20 with a loop member's `_received` function: the closure is the function of its one call
    '20 received': [
        'SafeDIToolNodeRecordsMockCycleWalkTests/mock_buildsTheWalksValues_whenLoopMemberOnCycleTakesParameterStepDeclaresAgain',
    ],
    # a fill body written in place where the walk shares `__safeDI_fillBody_` (lead, 11-30): the cell compares values,
    # identities and creation order of the memo test's shape, a call reached beneath two places of one mock root
    '65': ['SafeDIToolMockSharedCallTests/mock_buildsWalksValuesInWalksOrder_whenRecordsWriteFillBodyInPlaceThatWalkShares', 'SafeDIToolMockSharedCallTests/mock_buildsWalksValuesInWalksOrder_whenRecordsWriteFillBodyReadingMocksBuilderInPlace'],
    # entry 35 (lead, 11-29 00:08Z): the kinds integrator's cells at 466783634, the values and the creation order
    '35': [
        'SafeDIToolNodeRecordsMockCycleWalkTests/mock_buildsTheWalksValues_whenFunctionReadsInstanceOfNearestLazyWrapperOfLabelItReceivesByValue',
        'SafeDIToolNodeRecordsMockCycleWalkTests/mock_buildsEagerSiblingBeforeReadingNearestLazyWrapperAsProductionDoes_whenFunctionReceivesItsLabelByValue',
    ],
    # in a mock; the test is on claude/mock-cycle-twin-parameters a2858a1a4 (merge request 1128-0436)
    # in a mock (lead, 11-28 08:00Z): the cells passed compiled on Swift 6.2 (container), 6.3 (at 8db8a9616) and
    # 6.4.2 (the whole suite of df8fd3968), coordinator 17:24Z
    '24': [
        'SafeDIToolNodeRecordsMockCycleWalkTests/mock_buildsTheWalksValues_whenFunctionOnNoCycleEntersCycleAtSendableFunction',
        'SafeDIToolNodeRecordsMockCycleWalkTests/mock_buildsTheWalksValues_whenTypeOnCycleIsBuiltBeneathPlainFunctionAndBeneathSendableFunction',
    ],
    # the one-function pin form (lead, 11-28 10:58Z): its cells are F5's, this test and its sibling, which
    # passed compiled on Swift 6.4.2 in the whole suite of df8fd3968 (coordinator 17:25Z)
    '25': ['SafeDIToolNodeRecordsMockOverrideNotParentFieldTests/mock_readsEveryOverride_whenRequiredReceiveAbovePlacePinsLabelNamedApart',
           # the form for a caller whose call sees no sibling declaring the receive, beside a call that sees one
           'SafeDIToolNodeRecordsMockOverrideNotParentFieldTests/mock_passesNilFromCallerBesideNoDeclaration_whenPinnedReceiveIsBuiltBesidePromotedChildAndBesideNoDeclaration'],
    # one builder function for several properties of one type (lead, 11-28 08:00Z): the cell (20 properties
    # of one type with shuffled labels, compiled and value-compared, plus seed 1080) is not named yet
    '28': [],
    # one function serving a call with a configuration and one without (lead, 11-28 08:00Z); the cell is on
    # claude/mock-kinds-integration-facts-wip at 8db8a9616
    '27': ['SafeDIToolNodeRecordsMockCycleWalkTests/mock_buildsTheWalksValues_whenTypeBuiltAlongEdgeConfigurationsLeaveOutAndByRootTakesDefaultValuedParameter'],
    # a function handed nothing, declared at mock()'s level where the walk nests it (lead, 11-28 10:55Z); the
    # cell is on claude/mock-kinds-integration-facts-wip at e8b8f7cc0 (one function read from two parents)
    '30': ['SafeDIToolNodeRecordsMockCycleTests/mock_readsEachParentsOverride_whenFunctionThatCapturesOnlyMocksParameterIsReadFromTwoParents',
           # the function whose captures became parameters, under a @Sendable parent (lead, 11-28 22:16Z)
           'SafeDIToolNodeRecordsMockSendableTests/mock_buildsTheWalksValues_whenFunctionThatSendableParentDeclaresTakesItsCapturesAsParameters'],
    # the second is entry 25's extension's cell (lead, 11-28 10:58Z), the alias pair
    '18': [
        'SafeDIToolNodeRecordsMockCycleWalkTests/mock_buildsTheWalksValues_whenEveryCallPassesNilForLabelBuiltAfterTheCycle',
        'SafeDIToolLazyCycleNearestDeclarationTests/generate_createsAliasOfParameterLabel_whenDeclaringScopeIsBuiltAsLabel',
    ],
    # a function handed, under its label's own name, the label its block binds, where the walk's copy captures it
    # (entry 68, proposed by lane 3, 12-01): the drawn graph that shows it, values, identities and creation order. Since
    # 12-01 the records refuse that graph (`onlyIfAvailableAnsweredApart`), so the cell lays nothing out and shows the
    # entry nowhere until the entered places carry each call's only-if-available answers; its value oracle stays.
    '68': ['SafeDIToolNodeRecordsMockDrawnRenameValueTests/mock_keepsTheWalksText_whenDrawnScreensCyclePlaceIsEnteredByCallsThatMayAnswerTheRenameApart'],
    '26': ['SafeDIToolMockKindsLazyCycleValueTests/mock_buildsWalksValues_whenCycleClosingCallPassesValueMockTakesUnderNameApartFromItsLabel'],
    '21 per function': [
        'SafeDIToolNodeRecordsMockCycleWalkTests/mock_buildsTheWalksValues_whenTwoBodiesNameOneVariantsFunctionApart',
        'SafeDIToolNodeRecordsMockCycleWalkTests/mock_buildsTheWalksValues_whenTheBodyThatNamesAVariantsFunctionApartIsReadBeforeTheOneThatKeepsItsName',
    ],
    # a constant built in place in the mocked type's own re-entry states its type (lead, 11-29 10:34Z): the probe
    # compares the values of the type built again
    '36': ['SafeDIToolPublicMockSelfRecursiveTests/generate_holdsTheRootEnumInTheCaseThatBuildsTheMockedTypeAgain_whenATypeThePublicMockBuildsInstantiatesTheMockedType'],
    # two variants of one node; the test is on claude/mock-cycle-twin-parameters f4a868ce0, and the mock writer
    # reports its recorded text holds both functions of one name and one return type (04:39Z)
    '21 two variants': ['SafeDIToolNodeRecordsMockCycleWalkTests/mock_buildsTheWalksValues_whenOneNodeIsBuiltByBuildersBeneathItsLabelHeldLazilyAndByValue'],
    # one function a cycle's member keeps beneath a SendableInstantiator (lead, 11-30 14:25Z): the two cells compare
    # the walks' values and the order of every creation, compiled on Swift 6.2
    '61': [
        'SafeDIToolMockKindsCycleValueTests/mock_buildsWalksValues_whenEvenTypesOfFiveTypeCycleHoldSendableInstantiators',
        'SafeDIToolMockKindsCycleValueTests/mock_buildsWalksValues_whenEvenTypesOfSixTypeCycleHoldSendableInstantiators',
    ],
    # a cycle's function written in the mock root's body, where the walk nests it (lead, 11-30 16:19Z): Hub and
    # seeds 1147, 2316, 3502, 3, 16 and 77, values, identities and creation order compiled on Swift 6.2
    '63': [
        'SafeDIToolGraphFuzzerNestedCycleFunctionTests/mock_laysOutRootsBuildingWalksValues_whenCycleFunctionWalkNestsIsWrittenInMockRootsBody',
        'SafeDIToolNodeRecordsMockSharedSlotTests/mock_laysOutRootWhoseCycleMemberIsBuiltTwoWays_whenTwoMockedCyclesShareAType',
    ],
    # one function per family for a child of a @Sendable node with another parent (lead, 11-29 15:44Z): the cell
    # compares the values of both families' children, with an override at each depth beneath each parent
    '41': ['SafeDIToolNodeRecordsMockSendableTests/mock_handsEachFamilysFunctionItsParentsConfiguration_whenChildOfSendableNodeHasAnotherParent'],
}
IGNORE_HOLDS = False

def main():
    global IGNORE_HOLDS
    arguments = sys.argv[1:]
    if arguments and arguments[0] == '--ignore-holds':  # the self-test's: it tests the rewrites, not the holds
        IGNORE_HOLDS = True
        arguments = arguments[1:]
    if len(arguments) == 2 and arguments[0] == '--pairs':
        counts = collections.Counter()
        failures = 0
        held = 0
        total = 0
        for line in open(arguments[1]).read().splitlines():
            if not line.strip():
                continue
            records_path, walk_path = line.split('\t')
            total += 1
            used, failure = compare(records_path, walk_path)
            if failure is None:
                for name in used:
                    counts[name] += 1
            else:
                failures += 1
                held += failure.startswith('held: ')
                print('%s: %s' % (records_path, failure))
        for name in [name for name, _ in REWRITES] + ['10', '13', '17', '21 per function', '21 two variants', '23', '24', '27', '30', '57', '61', '63', '70', '73', '11 into caller']:
            print('entry %s: used on %d pairs' % (name, counts[name]))
        print('held for a value cell: %d pairs' % held)
        print('%d of %d pairs equal after rewrite' % (total - failures, total))
        sys.exit(1 if failures else 0)
    elif len(arguments) == 2:
        used, failure = compare(arguments[0], arguments[1])
        if failure is None:
            print('equal after rewrite (entries: %s)' % (', '.join(used) or 'none'))
            sys.exit(0)
        else:
            print(failure)
            sys.exit(1)
    else:
        print(__doc__)
        sys.exit(2)


if __name__ == '__main__':
    # a chain of functions nests as deep as the tree
    sys.setrecursionlimit(1000000)
    threading.stack_size(1024 * 1024 * 1024)
    # sys.exit in a thread ends only the thread, so the thread hands its status back
    status = [1]

    def run():
        try:
            main()
            status[0] = 0
        except SystemExit as stop:
            status[0] = stop.code if isinstance(stop.code, int) else 1

    thread = threading.Thread(target=run)
    thread.start()
    thread.join()
    sys.exit(status[0])
