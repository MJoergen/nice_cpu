#!/usr/bin/env python3
"""Checks the rule of ABI.md for .ALIGN 2 in assembly written by hand.

Usage: alignrule.py FILE...
       alignrule.py --test

The rule (runtime/ABI.md): .ALIGN 2 stands on a line of its own before
each label of code that nothing falls into, an entry, and before each
label that a JMPR jumps back to, the head of a loop, and nowhere else.
Nothing falls into a label when the statement before it is a jump, a
return, or a HALT without a condition, or data, or when it is the first
of the file. Labels at the same address count as one, and the .ALIGN
stands before the first of them.

A routine added without its .ALIGN 2 moves the parity of nothing after
it, as the next one has its own, so no run shows it: this check does.
It prints a line for each departure, FILE:LINE: LABEL: what is wrong,
and exits with status 1 if there is one. --test checks the check on
sources with one departure each.
"""

import os
import re
import sys
from typing import List, NamedTuple, Optional, Set, Tuple

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "assembler"))
import niceasm  # noqa: E402
import nicefmt  # noqa: E402


class Statement(NamedTuple):
    """An instruction or a directive that takes words, with the labels at
    its address, each with its line, and whether an .ALIGN stands before
    them, or among or after them, where it must not."""
    labels: List[Tuple[str, int]]
    cond: str
    op: str
    ops: str
    line: int
    aligned: bool
    late: bool


def parse(source: str) -> List[Statement]:
    out: List[Statement] = []
    labels: List[Tuple[str, int]] = []
    aligned = late = False
    for number, raw in enumerate(source.split("\n"), 1):
        text = raw.strip()
        if not text or text[0] in ";*":
            continue
        code, _ = nicefmt.split_comment(raw)
        word, rest = nicefmt.first_word(code)
        label = None
        if word is not None and not nicefmt.is_keyword(word):
            label = word
            word, rest = nicefmt.first_word(rest)
        cond = ""
        if word is not None and word.startswith("?"):
            cond = word
            word, rest = nicefmt.first_word(rest)
        op = (word or "").upper()
        if op == ".EQU":
            continue  # a name for a value, at no address
        if label is not None:
            labels.append((label, number))
        if op == ".ALIGN":
            aligned, late = True, bool(labels)
        elif op:
            out.append(Statement(labels, cond, op.split("[")[0], rest.strip(), number, aligned, late))
            labels, aligned, late = [], False, False
    return out


def ends(st: Statement) -> bool:
    """Whether nothing falls from st into the statement after it."""
    if st.op in niceasm.DIRECTIVES:
        return True
    return not st.cond and (st.op in ("JMP", "JMPR", "RET", "HALT") or st.op == "MOVE" and st.ops.upper().startswith("R15,"))


def loop_heads(statements: List[Statement]) -> Set[int]:
    """The statements that a JMPR jumps back to, or jumps to itself."""
    anonymous = [k for k, st in enumerate(statements) for name, _ in st.labels if name == ":"]
    named = {name: k for k, st in enumerate(statements) for name, _ in st.labels if name != ":"}
    heads: Set[int] = set()
    for k, st in enumerate(statements):
        if st.op != "JMPR":
            continue
        target: Optional[int] = None
        if re.fullmatch(r":-+", st.ops):
            above = [a for a in anonymous if a <= k]
            back = len(st.ops) - 1
            target = above[-back] if back <= len(above) else None
        else:
            target = named.get(st.ops)
        if target is not None and target <= k:
            heads.add(target)
    return heads


def check(name: str, source: str) -> Tuple[int, List[str]]:
    """The number of .ALIGN 2 that the rule asks for and source has, and a
    line for each departure from the rule."""
    statements = parse(source)
    heads = loop_heads(statements)
    count = 0
    lines: List[str] = []
    for k, st in enumerate(statements):
        if not st.labels:
            if st.aligned:
                lines.append(f"{name}:{st.line}: .ALIGN before a statement without a label")
            continue
        label, number = st.labels[0]
        where = f"{name}:{number}: {label}"
        code = st.op not in niceasm.DIRECTIVES
        entry = code and (k == 0 or ends(statements[k - 1]))
        wanted = entry or k in heads
        if st.late:
            lines.append(f"{where}: the label stands before its .ALIGN, at the address before the padding")
        elif wanted and not st.aligned:
            lines.append(f"{where}: no .ALIGN 2 before {'an entry, which nothing falls into' if entry else 'the head of a loop'}")
        elif st.aligned and not wanted:
            lines.append(f"{where}: .ALIGN before {'a label that code falls into' if code else 'data'}")
        elif st.aligned:
            count += 1
    return count, lines


GOOD = """
                .ALIGN  2
entry           MOVE    R1, 5           ; an entry: the first of the file
                .ALIGN  2
:               SUB[M]  R1, R1, 1       ; a loop head, by ':-'
        ?!Z     JMPR    :-
        ?C      JMPR    tail            ; a jump forward makes no head
joined          MOVE    R2, 1           ; code falls into it
        ?Z      RET                     ; a return with a condition
LIMIT           .EQU    3               ; a name at no address
tail            ADD     R2, R2, 1       ; so code falls into this one too
        ?Z      JMPR    :+
:               JMP     joined          ; and into this one, by ':+': a JMP back makes no head
                .ALIGN  2
second                                  ; two labels at one address
alias           MOVE    R3, @value
                .ALIGN  2
head            SUB[M]  R3, R3, 1       ; a loop head, by name
                .ALIGN  2
:               ADD     R4, R4, 1       ; a loop head, by ':--'
                .ALIGN  2
:               ADD     R4, R4, 2       ; a loop head, by ':-'
        ?C      JMPR    :-
        ?V      JMPR    :--
        ?!Z     JMPR    head
                RET
value           .DAT    7               ; data
                .ALIGN  2
last            HALT                    ; an entry, after data
"""


def test() -> None:
    def expect(what: str, source: str, start: str, message: str) -> None:
        """The one departure of source is message, at the first line that
        starts with start. The line's label goes before the message."""
        number = 1 + [line.startswith(start) for line in source.split("\n")].index(True)
        label = "" if start[0] == " " else start.split()[0] + ": "
        want = [f"t:{number}: {label}{message}"]
        got = check("t", source)[1]
        if got != want:
            sys.exit(f"FAIL alignrule: {what}: {got}, not {want}")

    count, lines = check("t", GOOD)
    if lines or count != 7:
        sys.exit(f"FAIL alignrule: the good source: {count} .ALIGN 2, {lines}")
    align = "                .ALIGN  2\n"

    def without(start: str) -> str:
        """GOOD without the .ALIGN 2 before the line that starts with start."""
        assert GOOD.count(align + start) == 1, start
        return GOOD.replace(align + start, start)

    def with_align(start: str) -> str:
        assert GOOD.count("\n" + start) == 1, start
        return GOOD.replace("\n" + start, "\n" + align + start)

    entry, head = "no .ALIGN 2 before an entry, which nothing falls into", "no .ALIGN 2 before the head of a loop"
    falls, late = ".ALIGN before a label that code falls into", "the label stands before its .ALIGN, at the address before the padding"
    expect("an entry at the start", without("entry "), "entry ", entry)
    expect("a loop head by ':-'", without(":               SUB[M]  R1"), ":               SUB[M]  R1", head)
    expect("an entry after a jump", without("second"), "second", entry)
    expect("a loop head by name", without("head "), "head ", head)
    expect("a loop head by ':--'", without(":               ADD     R4, R4, 1"), ":               ADD     R4, R4, 1", head)
    expect("a loop head by ':-', the nearest of three", without(":               ADD     R4, R4, 2"),
           ":               ADD     R4, R4, 2", head)
    expect("an entry after data", without("last "), "last ", entry)
    expect("a label that code falls into", with_align("joined "), "joined ", falls)
    expect("a label after a return with a condition and an .EQU", with_align("tail "), "tail ", falls)
    expect("a label that a jump forward names", with_align(":               JMP "), ":               JMP ", falls)
    expect("data", with_align("value "), "value ", ".ALIGN before data")
    expect("a label before its .ALIGN", GOOD.replace(align + "second", "second\n" + align.rstrip("\n")), "second", late)
    expect("a label on the line of its .ALIGN",
           GOOD.replace(align + "head            SUB[M]", "head            .ALIGN  2\n                SUB[M]"), "head ", late)
    expect("an .ALIGN before no label", GOOD.replace("joined          MOVE    R2, 1", align + "                MOVE    R2, 1"),
           "                MOVE    R2, 1", ".ALIGN before a statement without a label")
    expect("a JMPR without a condition ends", align + "a               JMPR    a\nb               RET\n", "b ", entry)
    expect("a jump through R15 ends", align + "a               MOVE    R15, R1\nb               RET\n", "b ", entry)
    expect("a return ends", align + "a               RET\nb               RET\n", "b ", entry)
    expect("a HALT ends", align + "a               HALT\nb               RET\n", "b ", entry)
    expect("a jump with a condition does not", align + "a       ?Z      JMP     a\n" + align + "b               RET\n", "b ", falls)
    print("PASS alignrule --test (20 cases)")


def main() -> None:
    args = sys.argv[1:]
    if args == ["--test"]:
        test()
        return
    if not args or args[0].startswith("-"):
        sys.exit(__doc__)
    total = 0
    departures: List[str] = []
    for path in args:
        with open(path, encoding="utf-8") as f:
            count, lines = check(path, f.read())
        total += count
        departures += lines
    if departures:
        print("\n".join(departures))
        sys.exit(f"FAIL alignrule: {len(departures)} departures from the rule of .ALIGN 2 (runtime/ABI.md)")
    print(f"PASS alignrule ({total} .ALIGN 2 in {len(args)} files)")


if __name__ == "__main__":
    main()
