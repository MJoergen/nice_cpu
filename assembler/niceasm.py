#!/usr/bin/env python3
"""niceasm - a simple assembler for the NICE processor.

Implements the assembler syntax in doc/ISA.md section 10 and writes the .bin
object format of section 10.4: one line per word, "AAAAAAAA WWWWWWWW".

Usage: niceasm.py [--long] [-o output.bin] input.nasm

Pass 0 collects and checks the .EQU definitions, pass 1 assigns addresses to
labels, pass 2 emits the words. The size of every statement depends only on
its operand modes and on its constants without a label, which depend only on
.EQU definitions, so passes 1 and 2 agree on sizes. An instruction that has a
quick form, ISA.md section 5.4, is written in it, but with --long or [L].
"""

from __future__ import annotations

import argparse
import bisect
import os
import re
import sys
from typing import Dict, Iterator, List, Optional, Set, Tuple

MASK = 0xFFFFFFFF

ALU, SHIFT, CTRL, PSEUDO, REMOVED = range(5)

# name: (class, opcode or control command, number of operands). A PSEUDO
# instruction has no opcode: instruction() expands it (ISA.md section 10.1).
# A REMOVED one is an error, and stays a word that cannot be a label.
MNEMONICS: Dict[str, Tuple[int, int, int]] = {
    "MOVE": (ALU, 0x0, 2), "SUB": (ALU, 0x1, 3), "MDBL": (ALU, 0x2, 3),
    "ADD": (ALU, 0x3, 3), "DBL": (ALU, 0x4, 2), "DEC": (ALU, 0x5, 2),
    "NOT": (ALU, 0x6, 2), "NOR": (ALU, 0x7, 3), "IAND": (ALU, 0x8, 3),
    "NAND": (ALU, 0x9, 3), "XOR": (ALU, 0xA, 3), "IOR": (ALU, 0xB, 3),
    "XNOR": (ALU, 0xC, 3), "AND": (ALU, 0xD, 3), "ONE": (ALU, 0xE, 1),
    "OR": (ALU, 0xF, 3),

    "0<0": (SHIFT, 0x0, 3), "0<1": (SHIFT, 0x1, 3), "0<C": (SHIFT, 0x2, 3),
    "C<0": (SHIFT, 0x3, 3), "C<1": (SHIFT, 0x4, 3), "C<C": (SHIFT, 0x5, 3),
    "<<<": (SHIFT, 0x6, 3), "C<<": (SHIFT, 0x7, 3), "0>0": (SHIFT, 0x8, 3),
    "1>0": (SHIFT, 0x9, 3), "C>0": (SHIFT, 0xA, 3), "0>C": (SHIFT, 0xB, 3),
    "1>C": (SHIFT, 0xC, 3), "C>C": (SHIFT, 0xD, 3), ">>>": (SHIFT, 0xE, 3),
    ">>C": (SHIFT, 0xF, 3),
    "SHL": (SHIFT, 0x0, 3), "ROL": (SHIFT, 0x6, 3), "BPL": (SHIFT, 0x7, 3),
    "SHR": (SHIFT, 0x8, 3), "ROR": (SHIFT, 0xE, 3), "BPR": (SHIFT, 0xF, 3),

    "HALT": (CTRL, 0x00, 0),
    "RTI": (REMOVED, 0, 0), "INT": (REMOVED, 0, 1), "WAIT": (REMOVED, 0, 0),

    "CALL": (PSEUDO, 0, 1), "RET": (PSEUDO, 0, 0), "JMP": (PSEUDO, 0, 1),
    "CMP": (PSEUDO, 0, 2), "TST": (PSEUDO, 0, 1), "PUSH": (PSEUDO, 0, 1),
    "POP": (PSEUDO, 0, 1), "CLR": (PSEUDO, 0, 1), "NOP": (PSEUDO, 0, 0),
    "JMPR": (PSEUDO, 0, 1),
}

# The one-word jumps and call (ISA.md section 5.3): their control command.
# With an address, each is one word with the distance in bits 20..0.
SHORT: Dict[str, int] = {"JMP": 0x04, "JMPR": 0x05, "CALL": 0x06}
REACH = 1 << 20  # the distance is -REACH to REACH - 1

# The pseudo-instructions that are one instruction (ISA.md section 10.1):
# the mnemonic and its operands, where {0} and {1} are those of the line.
PSEUDO_ONE: Dict[str, Tuple[str, List[str]]] = {
    "JMP": ("MOVE", ["R15", "{0}"]),
    "CMP": ("SUB[M]", ["R0", "{0}", "{1}"]),
    "TST": ("MOVE[M]", ["R0", "{0}"]),
    "PUSH": ("MOVE", ["@--R13", "{0}"]),
    "POP": ("MOVE", ["{0}", "@R13++"]),
    "CLR": ("MOVE", ["{0}", "R0"]),
    "NOP": ("MOVE", ["R0", "R0"]),
}

DIRECTIVES = {".EQU", ".ORG", ".DAT", ".BLK", ".RES", ".ALIGN", ".ASCII_L", ".ASCII_B"}

# The flag that each SEL of 0 to 7 tests (ISA.md section 3).
CONDITION_FLAGS = ["1", "X", "C", "Z", "N", "V", "F0", "F1"]
# The names that SR bits 30 and 31 had while NICE had interrupts: E and I,
# and M, the 2004 name of E. Old source keeps assembling.
CONDITION_ALIASES = {"E": "F0", "M": "F0", "I": "F1"}

IDENT = re.compile(r"[A-Za-z_][A-Za-z0-9_.]*$")
IDENT_IN_TEXT = re.compile(r"(?<![A-Za-z0-9_.])[A-Za-z_][A-Za-z0-9_.]*")
REGISTER = re.compile(r"R(\d{1,2})$", re.IGNORECASE)
REGISTER_LIKE = re.compile(r"R\d+$", re.IGNORECASE)  # reserved, never a symbol
NUMBER = re.compile(r"0x[0-9a-f]+$|0b[01]+$|[0-9]+$", re.IGNORECASE)
TOKEN = re.compile(r"""'[^']*'|"[^"]*"|[^\s,;'"][^\s,;]*""")
QUOTES = ("'", '"')
QUOTED = re.compile(r"'[^']*'|\"[^\"]*\"")  # a string, which no expression may hold
# An anonymous label reference: ':' and a run of '-' or of '+' (ISA.md 10.2).
ANON_REF = re.compile(r":(-+|\++)")


class AsmError(Exception):
    pass


# The quick instructions (ISA.md section 5.4): the command, and the word of
# the instruction that it stands for, with R0 in the place of each register.
# The register fields are the shifts of Rx and Ry in that word, None where
# it has no Ry. The shift has its opcode and M bit in the quick word.
Q_MOVE, Q_CMP, Q_STORE, Q_LOAD, Q_LOADM, Q_TEST = range(8, 14)
Q_ADD, Q_AND, Q_STOREX, Q_LOADX, Q_SHIFT = range(16, 21)
QUICK: Dict[int, Tuple[int, int, Optional[int]]] = {
    Q_MOVE: (0x30 << 7, 14, None),                     # MOVE Rx, c
    Q_CMP: (1 << 25 | 0x1 << 21 | 0x30, 7, None),      # SUB[M] R0, Rx, c
    Q_STORE: (0x70 << 14, 7, None),                    # MOVE @c, Rx
    Q_LOAD: (0x70 << 7, 14, None),                     # MOVE Rx, @c
    Q_LOADM: (1 << 25 | 0x70 << 7, 14, None),          # MOVE[M] Rx, @c
    Q_TEST: (1 << 25 | 0xD << 21 | 0x30, 7, None),     # AND[M] R0, Rx, c
    Q_ADD: (0x3 << 21 | 0x30, 14, 7),                  # ADD Rx, Ry, c
    Q_AND: (0xD << 21 | 0x30, 14, 7),                  # AND Rx, Ry, c
    Q_STOREX: (0x70 << 14, 7, 14),                     # MOVE @c[Ry], Rx
    Q_LOADX: (0x70 << 7, 14, 7),                       # MOVE Rx, @c[Ry]
    Q_SHIFT: (0x08000000 | 0x30, 14, 7),               # SHL Rx, Ry, n
}


def signed(v: int) -> int:
    """The 32-bit word v as a signed number."""
    return v - (MASK + 1) if v >> 31 else v


def long_form(word: int) -> Optional[Tuple[int, int]]:
    """The instruction word and the constant of the instruction that the
    quick instruction word stands for, or None if it is not a quick one."""
    if word >> 26 & 3 != 3:
        return None
    cmd = word >> 21 & 0x1F
    if cmd not in QUICK:
        return None
    iw, rx, ry = QUICK[cmd]
    iw |= word & 0xF0000000 | (word >> 17 & 0xF) << rx
    if ry is None:
        return iw, ((word & 0x1FFFF ^ 0x10000) - 0x10000) & MASK
    iw |= (word >> 13 & 0xF) << ry
    if cmd == Q_SHIFT:
        return iw | (word >> 8 & 1) << 25 | (word >> 9 & 0xF) << 21, word & 0xFF
    return iw, ((word & 0x1FFF ^ 0x1000) - 0x1000) & MASK


def quick_form(iw: int, c: int) -> Optional[int]:
    """The quick instruction word that the assembler writes for the
    instruction word iw with the one constant c, or None if it has none
    (ISA.md section 10.1). Of two with the same effect it is the one with
    one register."""
    dest, s0, s1 = iw >> 14 & 0x7F, iw >> 7 & 0x7F, iw & 0x7F
    if dest == 0x0F:  # a jump, which a long call counts as two words
        return None
    cond = iw & 0xF0000000
    kind = iw & 0x0FE00000  # the class, C, M, and the opcode
    v = signed(c)

    def one(cmd: int, rx: int) -> Optional[int]:
        if not -0x10000 <= v < 0x10000:
            return None
        return cond | 0x0C000000 | cmd << 21 | (rx & 0xF) << 17 | v & 0x1FFFF

    def two(cmd: int, rx: int, ry: int, v: int) -> Optional[int]:
        if not -0x1000 <= v < 0x1000:
            return None
        return cond | 0x0C000000 | cmd << 21 | (rx & 0xF) << 17 | (ry & 0xF) << 13 | v & 0x1FFF

    if iw >> 26 & 3 == 2:
        if dest < 0x10 and s0 < 0x10 and s1 == 0x30 and c < 0x100:
            return (cond | 0x0C000000 | Q_SHIFT << 21 | dest << 17 | s0 << 13
                    | (iw >> 21 & 0xF) << 9 | (iw >> 25 & 1) << 8 | c)
    elif kind in (0, 1 << 25) and s1 == 0:  # MOVE
        load = kind == 0 and s0 >> 4 == 7
        if dest < 0x10 and s0 == 0x30 and kind == 0:
            return one(Q_MOVE, dest)
        if dest < 0x10 and s0 == 0x70:
            return one(Q_LOADM if kind else Q_LOAD, dest)
        if dest < 0x10 and load:
            return two(Q_LOADX, dest, s0, v)
        if dest == 0x70 and s0 < 0x10 and kind == 0:
            return one(Q_STORE, s0)
        if dest >> 4 == 7 and s0 < 0x10 and kind == 0:
            return two(Q_STOREX, s0, dest, v)
    elif s0 < 0x10 and s1 == 0x30:
        if kind == 1 << 25 | 0x1 << 21 and dest == 0:
            return one(Q_CMP, s0)
        if kind == 1 << 25 | 0xD << 21 and dest == 0:
            return one(Q_TEST, s0)
        if kind == 0x3 << 21 and dest < 0x10:
            return two(Q_ADD, dest, s0, v)
        if kind == 0x1 << 21 and dest < 0x10:  # SUB, as an ADD of -c
            return two(Q_ADD, dest, s0, -v)
        if kind == 0xD << 21 and dest < 0x10:
            return two(Q_AND, dest, s0, v)
    return None


class Assembler:
    def __init__(self, long: bool = False) -> None:
        self.long = long                               # write no quick instruction
        self.saw_label = False                         # term() has read a label
        self.equs: Dict[str, str] = {}                 # name -> replacement text
        self.bad_equs: Set[str] = set()                # .EQU names with a reported error
        self.labels: Dict[str, int] = {}               # name -> address
        self.defined_on: Dict[str, int] = {}           # label or .EQU name -> line number
        self.words: Dict[int, Tuple[int, int]] = {}    # address -> (word, line number)
        # .BLK, .RES, and .ALIGN: (address, count, line number, False for .RES)
        self.blocks: List[Tuple[int, int, int, bool]] = []
        self.pc = 0
        self.pass_no = 0
        self.line_no = 0
        self.equ_cache: Dict[str, int] = {}            # .EQU values in pass 0
        self.early_labels: Dict[str, int] = {}         # label name -> first line, from pass 0
        self.anon_lines: List[int] = []                # lines with an anonymous label, from pass 0
        self.anon_addr: Dict[int, int] = {}            # line number -> address, from pass 1
        self.must_know: Optional[str] = None  # set while evaluating a .ORG, .BLK, .RES, or .ALIGN argument
        self.warnings: List[Tuple[int, str]] = []      # (line number, message), from pass 1

    # -- Symbols and expressions -------------------------------------------

    def resolve(self, text: str) -> str:
        """Follows .EQU names until reaching text that is not one. Loops
        cannot occur: check_equs() marks a name in every loop as bad."""
        while text in self.equs and text not in self.bad_equs:
            text = self.equs[text]
        return text

    def deps(self, name: str) -> List[str]:
        """The good .EQU names that the value of .EQU name mentions."""
        return [d for d in IDENT_IN_TEXT.findall(self.equs[name])
                if d in self.equs and d not in self.bad_equs]

    def register(self, text: str) -> Optional[int]:
        """Register number 0..15 if text (after .EQU) names one, else None."""
        m = REGISTER.match(self.resolve(text))
        if m and int(m.group(1)) <= 15:
            return int(m.group(1))
        return None

    def check_name(self, name: str) -> None:
        """Checks that name can be defined as a label or an .EQU name."""
        if not IDENT.match(name):
            raise AsmError(f"bad symbol name '{name}'")
        if name in self.defined_on:
            raise AsmError(f"symbol '{name}' is already defined on line {self.defined_on[name]}")
        if REGISTER_LIKE.match(name):
            if self.register(name) is not None:
                raise AsmError(f"'{name}' is a register name, not a symbol")
            raise AsmError(f"'{name}' looks like a register and cannot be a symbol "
                           f"(the registers are R0 to R15)")
        if name.upper() in MNEMONICS:
            if MNEMONICS[name.upper()][0] == REMOVED:
                raise AsmError(f"'{name}' is a reserved word and cannot be a symbol")
            raise AsmError(f"'{name}' is a mnemonic and cannot be a symbol")

    def anon(self, t: str) -> int:
        """The address of an anonymous label reference, which value() has
        rewritten from ':-' or ':++' to ':<1:' or ':>2:'. A label on the line
        of the reference counts as above it."""
        n = int(t[2:-1])
        shown = ":" + ("-" if t[1] == "<" else "+") * n
        if self.pass_no == 0:
            raise AsmError(f"'{shown}': an anonymous label cannot be used in an .EQU value")
        i = bisect.bisect_right(self.anon_lines, self.line_no)
        if t[1] == "<":
            if n > i:
                if i == 0:
                    raise AsmError(f"'{shown}': no anonymous label above")
                raise AsmError(f"'{shown}': only {i} anonymous label{'' if i == 1 else 's'} above")
            line = self.anon_lines[i - n]
        else:
            below = len(self.anon_lines) - i
            if n > below:
                if below == 0:
                    raise AsmError(f"'{shown}': no anonymous label below")
                raise AsmError(f"'{shown}': only {below} anonymous "
                               f"label{'' if below == 1 else 's'} below")
            line = self.anon_lines[i + n - 1]
        if line in self.anon_addr:
            return self.anon_addr[line]
        if self.must_know:
            raise AsmError(f"'{shown}' must be defined before the {self.must_know}")
        return 0  # pass 1: a label further down, not needed yet

    def term(self, t: str, done: Dict[str, int]) -> int:
        if t[:1] == ":":
            self.saw_label = True
            return self.anon(t)
        if t[:1] in QUOTES:
            raise AsmError(f"a string ({t}) is only allowed after .ASCII_L and .ASCII_B")
        if t[:1].isdigit():
            if not NUMBER.match(t):
                raise AsmError(f"bad number '{t}'")
            if t[:2].lower() == "0x":
                v = int(t[2:], 16)
            elif t[:2].lower() == "0b":
                v = int(t[2:], 2)
            else:
                v = int(t, 10)
            if v > MASK:
                raise AsmError(f"number too large: '{t}'")
            return v
        if not IDENT.match(t):
            raise AsmError(f"expected a number or a symbol at '{t}'")
        if REGISTER_LIKE.match(t):
            if self.register(t) is not None:
                raise AsmError(f"'{t}' is a register where a number is expected")
            raise AsmError(f"'{t}' is not a register (the registers are R0 to R15)")
        if t in self.bad_equs:
            return 0  # its definition has already been reported
        if t in self.equs:
            return done[t] if t in done else self.equ_value(t)
        self.saw_label = True
        if t in self.labels:
            return self.labels[t]
        if self.must_know:
            raise AsmError(f"'{t}' must be defined before the {self.must_know}")
        if self.pass_no == 2:
            raise AsmError(f"undefined symbol '{t}'")
        return 0  # pass 0 or 1: value not needed yet

    def check_number(self, name: str) -> None:
        """Checks that .EQU name stands for a number, not a register or operand."""
        if self.register(name) is not None:
            raise AsmError(f"'{name}' is a register where a number is expected")
        s = self.resolve(name)
        if s.startswith(("@", "--")) or s.endswith(("++", "--")) or "[" in s:
            raise AsmError(f"'{name}' stands for the operand '{s}', not a number")

    def equ_value(self, name: str) -> int:
        """The value of .EQU name. Evaluates the names it depends on first,
        with an explicit stack, so a long chain cannot exhaust Python's. In
        pass 0 no label is known yet, so values are kept for check_equs()."""
        done: Dict[str, int] = self.equ_cache if self.pass_no == 0 else {}
        checked: Set[str] = set()
        stack = [name]
        while stack:
            n = stack[-1]
            if n not in done and n not in checked:
                self.check_number(n)  # before its dependencies, so an error names n
                checked.add(n)
            todo = [d for d in self.deps(n) if d not in done]
            if todo:
                stack += todo
                continue
            stack.pop()
            if n not in done:
                done[n] = self.value(self.equs[n], done)
        return done[name]

    def value(self, text: str, done: Optional[Dict[str, int]] = None) -> int:
        """expr := ['-'|'+'] product {('+'|'-') product},
        product := term {'*' term}, not yet wrapped modulo 2^32.
        done holds .EQU values that are already known. A string is reported
        first, whole, so that a ':' in it is not taken for an anonymous
        label reference. Such a reference is a term, taken out next, as its
        signs are not operators. A ':' inside a term, as in 'a:b', is left
        to term(), which reports the term."""
        q = QUOTED.search(text)
        if q:
            raise AsmError(f"a string ({q.group()}) is only allowed after .ASCII_L and .ASCII_B")
        refs: List["re.Match[str]"] = []
        for m in re.finditer(":", text):
            if m.start() and text[m.start() - 1] not in "+-*":
                continue
            ref = ANON_REF.match(text, m.start())
            if not ref:
                raise AsmError(f"bad anonymous label reference in '{text}', expected "
                               f"':-' or ':+'")
            if text[ref.end():ref.end() + 1] not in ("", "+", "-", "*"):
                raise AsmError(f"'{ref.group()}' is followed by '{text[ref.end():]}': its "
                               f"signs are all part of it, so write an offset before it, "
                               f"as in '{text[ref.end():]}+{ref.group()}'")
            refs.append(ref)
        for ref in reversed(refs):
            text = (text[:ref.start()] + (":<" if ref.group(1)[0] == "-" else ":>")
                    + str(len(ref.group(1))) + ":" + text[ref.end():])
        parts = re.split(r"([+-])", text)
        if parts[0] == "":       # leading sign
            parts = parts[1:]
        else:
            parts = ["+"] + parts
        if len(parts) % 2 or "" in parts:
            raise AsmError(f"bad expression '{text}'")
        acc = 0
        for op, product in zip(parts[0::2], parts[1::2]):
            terms = product.split("*")
            if "" in terms:
                raise AsmError(f"bad expression '{text}'")
            v = 1
            for t in terms:
                v *= self.term(t, done or {})
            acc = acc + v if op == "+" else acc - v
        return acc

    def expr(self, text: str) -> int:
        """An expression, wrapped modulo 2^32."""
        return self.value(text) & MASK

    def known(self, text: str, directive: str) -> int:
        """The unwrapped value of an expression whose symbols are all defined
        on earlier lines, so that it has the same value in pass 1 and 2."""
        self.must_know = directive
        try:
            return self.value(text)
        finally:
            self.must_know = None

    def check_equs(self) -> List[Tuple[int, str]]:
        """Checks every .EQU value, each after the .EQU names it uses. Returns
        (line number, message) for each bad one and marks it as bad, so that
        its uses do not report it again. A depth-first search with an explicit
        stack, so a long chain cannot exhaust Python's."""
        errors: List[Tuple[int, str]] = []
        state: Dict[str, bool] = {}  # name -> True once checked, False while checking

        def fail(name: str, msg: str) -> None:
            self.bad_equs.add(name)
            errors.append((self.defined_on[name], msg))

        for root in self.equs:
            if root in state:
                continue
            state[root] = False
            stack = [root]
            while stack:
                name = stack[-1]
                if name not in self.bad_equs:
                    deps = self.deps(name)
                    if any(state.get(d) is False for d in deps):
                        fail(name, f"'{name}': .EQU definitions form a loop")
                    else:
                        todo = [d for d in deps if d not in state]
                        if todo:
                            state[todo[0]] = False
                            stack.append(todo[0])
                            continue
                        value = self.equs[name]
                        try:  # any operand will do, as a destination or a source
                            try:
                                self.operand(value, True)
                            except AsmError:
                                self.operand(value, False)
                        except AsmError as e:
                            fail(name, str(e))
                state[name] = True
                stack.pop()
        return errors

    def check_equ_symbols(self) -> List[Tuple[int, str]]:
        """Checks, once every label is known, that each good .EQU value names
        only defined symbols, whether the name is used or not (ISA.md
        section 10.3). Marks a bad one, so that its uses do not report it
        again."""
        errors: List[Tuple[int, str]] = []
        for name, value in self.equs.items():
            if name in self.bad_equs:
                continue
            try:
                try:
                    self.operand(value, True)
                except AsmError:
                    self.operand(value, False)
            except AsmError as e:
                errors.append((self.defined_on[name], str(e)))
        for line_no, _ in errors:
            self.bad_equs.update(n for n in self.equs if self.defined_on[n] == line_no)
        return errors

    # -- Operands ----------------------------------------------------------

    def base_register(self, name: str) -> Optional[int]:
        """Like register(), for the name in --Rx, Rx++ and Rx--. An .EQU name
        there must stand for a register."""
        reg = self.register(name)
        if reg is None and name in self.equs and name not in self.bad_equs:
            raise AsmError(f"'{name}' stands for '{self.resolve(name)}', not a register")
        return reg

    def operand(self, tok: str, is_dest: bool) -> Tuple[int, Optional[int]]:
        """Returns (7-bit field, constant or None). See ISA.md section 4.
        An .EQU name may stand for the whole operand or for the part after @."""
        text = self.resolve(tok)
        indirect = text.startswith("@")
        p = self.resolve(text[1:]) if indirect else text
        hi = 0x40 if indirect else 0x00
        full = "@" + p if indirect else p
        shown = f"'{tok}'" if full == tok else f"'{tok}' (= '{full}')"
        if indirect and p.startswith("@"):
            raise AsmError(f"{shown}: there is only one level of '@'")

        if p.startswith("--"):                          # --Rx
            reg = self.base_register(p[2:])
            if reg is not None:
                if is_dest and not indirect:
                    raise AsmError(f"{shown}: pre-decrement is not a destination mode, use Rx--")
                return hi | 0x10 | reg, None

        if len(p) > 2 and p[-2:] in ("++", "--"):       # Rx++ and Rx--
            reg = self.base_register(p[:-2])
            if reg is not None:
                if p[-1] == "+":
                    return hi | 0x20 | reg, None
                if not is_dest or indirect:
                    raise AsmError(f"{shown}: post-decrement is only a direct destination mode")
                return 0x10 | reg, None

        reg = self.register(p)                          # Rx
        if reg is not None:
            return hi | reg, None

        reg = 0                                         # c and c[Rx]
        if p.endswith("]") and "[" in p:
            p, _, inner = p[:-1].rpartition("[")
            index = self.register(inner)
            if index is None:
                raise AsmError(f"{shown}: '{inner}' is not a register")
            reg = index
        elif "[" in p:
            raise AsmError(f"{shown}: bad index, expected c[Rx]")
        if not p:
            raise AsmError(f"{shown}: missing constant")
        return hi | 0x30 | reg, self.expr(p)

    def is_constant(self, tok: str) -> bool:
        """True if tok, after .EQU, can be a constant that a product could
        continue: not a keyword, a string, a register, or another mode."""
        if self.is_keyword(tok):
            return False
        t = self.resolve(tok)
        return not (t[:1] in QUOTES or t.startswith(("@", "--")) or t.endswith(("++", "--"))
                    or "[" in t or self.register(t) is not None)

    def looks_like_operand(self, tok: str) -> bool:
        """True if tok can only be an operand, not a mnemonic."""
        tok = self.resolve(tok)
        return (tok[:1] in ("@", "-", "'", '"') or tok[:1].isdigit() or "[" in tok
                or tok.endswith(("++", "--")) or self.register(tok) is not None)

    # -- Output ------------------------------------------------------------

    def emit(self, word: int, line_no: int) -> None:
        if self.pass_no == 2:
            if self.pc in self.words:
                raise AsmError(f"address 0x{self.pc:08x} is already used by line "
                               f"{self.words[self.pc][1]}")
            self.words[self.pc] = (word & MASK, line_no)
        self.pc = (self.pc + 1) & MASK

    def check_blocks(self) -> List[Tuple[int, str]]:
        """Finds .BLK, .RES, and .ALIGN ranges that overlap each other or another
        word. Returns (line number, message) for each, reported on the later line."""
        errors: List[Tuple[int, str]] = []
        addrs = sorted(self.words)
        end = 0
        prev_line = 0
        for start, count, line_no, _ in sorted(self.blocks):
            if start < end:
                errors.append((max(line_no, prev_line),
                               f"address 0x{start:08x} is already used by line "
                               f"{min(line_no, prev_line)}"))
            if start + count > end:
                end, prev_line = start + count, line_no
            i = bisect.bisect_left(addrs, start)
            if i < len(addrs) and addrs[i] < start + count:
                other = self.words[addrs[i]][1]
                errors.append((max(line_no, other),
                               f"address 0x{addrs[i]:08x} is already used by line "
                               f"{min(line_no, other)}"))
        return errors

    def output(self) -> Iterator[Tuple[int, int]]:
        """Yields (address, word) in address order, with .BLK and .ALIGN ranges expanded.
        .RES ranges are not in the output."""
        runs = [(a, 1, w) for a, (w, _) in self.words.items()]
        runs += [(a, n, 0) for a, n, _, zeros in self.blocks if zeros]
        for start, count, word in sorted(runs):
            for addr in range(start, start + count):
                yield addr, word

    # -- Statements --------------------------------------------------------

    def directive(self, d: str, args: List[str], line_no: int) -> None:
        if d == ".ORG":
            if len(args) != 1:
                raise AsmError(".ORG takes one address")
            self.pc = self.known(args[0], ".ORG") & MASK
        elif d == ".DAT":
            if not args:
                raise AsmError(".DAT takes at least one value")
            for a in args:
                self.emit(self.expr(a), line_no)
        elif d in (".BLK", ".RES"):
            if len(args) != 1:
                raise AsmError(f"{d} takes one count")
            n = self.known(args[0], d)
            if n < 0:
                raise AsmError(f"{d} count {n} is negative")
            if self.pc + n > MASK + 1:
                raise AsmError(f"{d} of {n} words at 0x{self.pc:08x} runs past "
                               f"address 0xffffffff")
            if self.pass_no == 2 and n:
                self.blocks.append((self.pc, n, line_no, d == ".BLK"))
            self.pc = (self.pc + n) & MASK
        elif d == ".ALIGN":
            if len(args) != 1:
                raise AsmError(".ALIGN takes one count")
            n = self.known(args[0], ".ALIGN")
            if n < 1:
                raise AsmError(f".ALIGN count {n} is not 1 or more")
            pad = -self.pc % n
            if self.pc + pad > MASK + 1:
                raise AsmError(f".ALIGN {n} at 0x{self.pc:08x} runs past address 0xffffffff")
            if self.pass_no == 2 and pad:
                self.blocks.append((self.pc, pad, line_no, True))
            self.pc = (self.pc + pad) & MASK
        elif d in (".ASCII_L", ".ASCII_B"):
            if len(args) > 1 and args[0][:1] in QUOTES and args[1][:1] in QUOTES:
                raise AsmError(f"{d} takes one string, got {len(args)}")
            if len(args) > 1 and args[0][:1] in QUOTES:
                q = args[0][0]
                other = "'" if q == '"' else '"'
                raise AsmError(f"text after the string {args[0]}: to put {q} in a string, "
                               f"quote the string with {other}")
            if len(args) != 1 or args[0][:1] not in QUOTES:
                raise AsmError(f"{d} takes one quoted string")
            data = args[0][1:-1].encode("latin-1")
            if d == ".ASCII_L":
                for c in data + b"\0":
                    self.emit(c, line_no)
            else:
                for i in range(0, len(data), 4):
                    self.emit(int.from_bytes(data[i:i + 4], "little"), line_no)
        else:
            raise AsmError(f"'{d}' is not allowed here")

    def instruction(self, cond: int, mtok: str, args: List[str], line_no: int) -> None:
        m = re.match(r"([^\[]+)(?:\[(.*)\])?$", mtok)
        if not m or m.group(1).upper() not in MNEMONICS:
            if mtok.split("[")[0].upper() in MNEMONICS:
                raise AsmError(f"'{mtok}': bad modifier, expected [M], [C], [L], or a mix such as [CM]")
            raise AsmError(f"unknown mnemonic '{mtok}'")
        name = m.group(1).upper()
        cls, opcode, nops = MNEMONICS[name]
        if cls == REMOVED:
            raise AsmError(f"{name}: NICE has no interrupts (ISA.md section 7)")

        if args and args[0].startswith("["):
            if m.group(2) is None:
                raise AsmError(f"'{mtok} {args[0]}': write the modifier without a space, "
                               f"as {mtok}{args[0]}")
            both = m.group(2) + args[0].strip("[]")
            if both and len(set(both.upper())) == len(both) and set(both.upper()) <= set("MCL"):
                raise AsmError(f"'{mtok} {args[0]}': write all modifiers in one bracket, "
                               f"as {m.group(1)}[{both}]")
            raise AsmError(f"'{mtok} {args[0]}': write each modifier once, in one bracket "
                           f"after the mnemonic")
        mods = (m.group(2) or "").upper()
        if m.group(2) is not None and (not mods or len(set(mods)) != len(mods)
                                       or set(mods) - set("MCL")):
            raise AsmError(f"'{mtok}': bad modifier")
        if mods and cls in (CTRL, PSEUDO):
            raise AsmError(f"{name} takes no modifiers")
        if "C" in mods and cls != ALU:
            raise AsmError("[C] is only allowed on ALU instructions")
        if len(args) != nops:
            raise AsmError(f"{name} takes {nops} operand{'' if nops == 1 else 's'}, "
                           f"got {len(args)}")

        if cls == PSEUDO:  # the idioms of ISA.md section 9
            if name in SHORT:
                code, target = self.operand(args[0], False)
                if code == 0x30 and target is not None:  # an address: one word
                    d = (target - self.pc - 1) & MASK  # from the next instruction
                    if self.pass_no == 2 and REACH <= d <= MASK - REACH:
                        dist = d - (MASK + 1) if d > MASK // 2 else d
                        raise AsmError(f"{name}: '{args[0]}' is out of reach, {dist} words "
                                       f"from the next instruction, where the reach is "
                                       f"{-REACH} to {REACH - 1}")
                    self.emit(cond << 28 | 0x0C000000 | SHORT[name] << 21 | d & 0x1FFFFF,
                              line_no)
                    return
                if name == "JMPR":
                    raise AsmError(f"JMPR takes an address, not '{args[0]}'")
            if name in PSEUDO_ONE:
                mnemonic, pattern = PSEUDO_ONE[name]
                self.instruction(cond, mnemonic, [p.format(*args) for p in pattern], line_no)
            elif name == "CALL":
                _, c = self.operand(args[0], False)
                n = 1 if c is None else 2  # the size of the MOVE in words
                self.instruction(cond, "ADD", ["@--R13", str(n), "R15"], line_no)
                self.instruction(cond, "MOVE", ["R15", args[0]], line_no)
            else:  # RET
                self.instruction(cond, "MOVE", ["R15", "@R13++"], line_no)
            return

        iw = cond << 28
        if cls == CTRL:
            iw |= 0x0C000000 | opcode << 21
            self.emit(iw, line_no)
            return

        self.saw_label = False
        ops = [self.operand(a, i == 0) for i, a in enumerate(args)]
        ops += [(0, None)] * (3 - len(ops))  # unused fields are R0
        if cls == SHIFT:
            iw |= 0x08000000
        iw |= ("C" in mods) << 26 | ("M" in mods) << 25 | opcode << 21
        iw |= ops[0][0] << 14 | ops[1][0] << 7 | ops[2][0]
        consts = [c for _, c in ops if c is not None]  # in field order dest, s0, s1
        # The quick form, where no label is in the constant, so that the size
        # is the same in each pass (ISA.md section 10.1)
        if len(consts) == 1 and not (self.long or self.saw_label or "L" in mods):
            quick = quick_form(iw, consts[0])
            if quick is not None:
                self.emit(quick, line_no)
                return
        self.emit(iw, line_no)
        for c in consts:
            self.emit(c, line_no)

    @staticmethod
    def tokenize(text: str) -> Tuple[List[str], List[bool], bool]:
        """Splits at whitespace and single commas. A comment starts with ';'
        or '*'. A quoted string is one token, quotes kept. Returns the tokens,
        for each whether a comma comes before it, and whether a comment that
        starts with '*' ends the line."""
        tokens: List[str] = []
        commas: List[bool] = []
        text = text.rstrip("\r\n")
        pos = 0
        comma = False  # a comma since the last token
        while True:
            while pos < len(text) and text[pos].isspace():
                pos += 1
            if pos == len(text) or text[pos] in ";*":
                break
            if text[pos] == ",":
                if not tokens:
                    raise AsmError("unexpected ',' at the start of the line")
                if comma:
                    raise AsmError("two commas with no operand between them")
                comma = True
                pos += 1
                continue
            m = TOKEN.match(text, pos)
            if not m:
                if text[pos] in QUOTES:
                    raise AsmError(f"unterminated string {text[pos:]}")
                raise AsmError(f"unexpected character '{text[pos]}'")
            tokens.append(m.group())
            commas.append(comma)
            pos = m.end()
            comma = False
        if comma:
            raise AsmError("',' at the end of the line has no operand after it")
        return tokens, commas, text[pos:pos + 1] == "*"

    @staticmethod
    def check_commas(tokens: List[str], commas: List[bool], first_arg: int) -> None:
        """A comma may only come between two operands, which start at first_arg."""
        for i in range(1, min(first_arg + 1, len(tokens))):
            if commas[i]:
                raise AsmError(f"',' after '{tokens[i - 1]}': a comma only separates operands")

    @staticmethod
    def joins(left: str, right: str) -> bool:
        """Whether two words are parts of one expression: a '+', '-', or
        '*' ends the left one, or a '+' or '-' starts the right one. A
        string is never part of one."""
        if left[:1] in QUOTES or right[:1] in QUOTES:
            return False
        return left[-1] in "+-*" or right[0] in "+-"

    @classmethod
    def operands(cls, words: List[str], commas: List[bool], one: bool) -> List[str]:
        """The operands of a line from its words after the mnemonic or
        directive, and for each word whether a comma comes before it
        (ISA.md section 10.1). If a comma separates them, an operand runs
        to the next comma, and its words are joined. An instruction or
        directive that takes one operand takes all of its words as that
        operand. Otherwise each word is an operand, as before. Words are
        joined only where an operator stands between them, so that a word
        that is not part of an expression stays an operand of its own,
        and a wrong count is reported as such."""
        if any(commas[1:]):
            groups: List[List[str]] = []
            for word, comma in zip(words, commas):
                if comma or not groups:
                    groups.append([word])
                else:
                    groups[-1].append(word)
            for g in groups:
                for a, b in zip(g, g[1:]):
                    if not cls.joins(a, b):
                        raise AsmError(f"no comma between '{a}' and '{b}': on a line with "
                                       f"commas, only commas separate the operands")
            return ["".join(g) for g in groups]
        if one and len(words) > 1 and all(cls.joins(a, b) for a, b in zip(words, words[1:])):
            return ["".join(words)]
        return words

    @staticmethod
    def strip_colon(name: str) -> str:
        """Drops the ':' that may end a label. '::' keeps it, so that it is
        an error, not the anonymous label ':'."""
        return name[:-1] if len(name) > 1 and name.endswith(":") and name != "::" else name

    @staticmethod
    def is_keyword(tok: str) -> bool:
        return (tok.startswith("?") or tok.upper() in DIRECTIVES
                or tok.split("[")[0].upper() in MNEMONICS)

    def define_label(self, name: str) -> None:
        if self.pass_no == 1 and name == ":":
            self.anon_addr[self.line_no] = self.pc
        elif self.pass_no == 1:
            self.check_name(name)
            self.labels[name] = self.pc
            self.defined_on[name] = self.line_no

    def line(self, text: str, line_no: int) -> None:
        self.line_no = line_no
        try:
            tok, commas, star = self.tokenize(text)
        except AsmError:
            if self.pass_no == 0:
                return  # reported in pass 1
            raise
        if not tok:
            return
        if self.pass_no == 1 and star and len(tok) >= 2 and self.is_constant(tok[-1]):
            self.warnings.append((line_no, f"'*' after '{tok[-1]}' starts a comment; "
                                           f"a product has no spaces, as in '4*x'"))

        if len(tok) >= 2 and tok[1].upper() == ".EQU":  # handled before pass 1
            if self.pass_no == 0:
                self.check_commas(tok, commas, 2)
                if len(tok) < 3 or len(self.operands(tok[2:], commas[2:], True)) != 1:
                    raise AsmError(".EQU takes one value")
                if tok[0] == ":":
                    raise AsmError("an anonymous label cannot be an .EQU name")
                name = self.strip_colon(tok[0])
                if name in self.early_labels:
                    raise AsmError(f"symbol '{name}' is already defined on line "
                                   f"{self.early_labels[name]}")
                self.check_name(name)
                self.equs[name] = "".join(tok[2:])
                self.defined_on[name] = line_no
            return
        if self.pass_no == 0:
            # Note labels, so that an .EQU of the same name further down is
            # reported on the .EQU line. Pass 1 checks and defines them.
            if (not self.is_keyword(tok[0]) and not tok[0].startswith(".")
                    and (len(tok) == 1 or self.is_keyword(tok[1]))):
                if tok[0] == ":":
                    self.anon_lines.append(line_no)
                else:
                    self.early_labels.setdefault(self.strip_colon(tok[0]), line_no)
            return
        all_tok = list(tok)

        # A label is a first word that is not a condition, mnemonic, or directive.
        label = None
        if not self.is_keyword(tok[0]):
            if tok[0].startswith("."):
                raise AsmError(f"unknown directive '{tok[0]}'")
            if len(tok) > 1 and not self.is_keyword(tok[1]):
                if tok[1].startswith("."):
                    raise AsmError(f"unknown directive '{tok[1]}'")
                if self.looks_like_operand(tok[1]):
                    raise AsmError(f"unknown mnemonic '{tok[0]}'")
                raise AsmError(f"unknown mnemonic '{tok[1]}' "
                               f"('{tok[0]}' is read as a label)")
            if (self.pass_no == 1 and len(tok) == 1 and text[:1] in (" ", "\t")
                    and not tok[0].endswith(":")):
                self.warnings.append((line_no, f"'{tok[0]}' alone on an indented line is read "
                                               f"as a label; write '{tok[0]}:' if one is meant"))
            label = self.strip_colon(tok.pop(0))
        if not tok:
            if label is not None:
                self.define_label(label)
            return

        cond = 0
        has_cond = tok[0].startswith("?")
        if has_cond:
            c = tok.pop(0)
            m = re.match(r"\?(!?)([A-Za-z0-9]+)$", c)
            flag = m.group(2).upper() if m else ""
            flag = CONDITION_ALIASES.get(flag, flag)
            if not m or flag not in CONDITION_FLAGS:
                raise AsmError(f"bad condition '{c}'")
            cond = (m.group(1) == "!") << 3 | CONDITION_FLAGS.index(flag)
            if not tok:
                raise AsmError("condition without an instruction")
        first = len(all_tok) - len(tok)
        self.check_commas(all_tok, commas, first + 1)
        # A modifier after a space is left to instruction(), which says so.
        if tok[1:] and not tok[1].startswith("["):
            if tok[0].startswith("."):
                one = tok[0].upper() in (".ORG", ".BLK", ".RES", ".ALIGN")
            else:
                one = MNEMONICS.get(tok[0].split("[")[0].upper(), (0, 0, 0))[2] == 1
            tok[1:] = self.operands(tok[1:], commas[first + 1:], one)

        if tok[0].startswith("."):
            d = tok[0].upper()
            if has_cond:
                raise AsmError("a directive cannot have a condition")
            if d == ".EQU":
                raise AsmError(".EQU needs a name")
            if d in (".ORG", ".ALIGN"):  # a label on the line names the new address
                self.directive(d, tok[1:], line_no)
                if label is not None:
                    self.define_label(label)
                return
            if label is not None:
                self.define_label(label)
            self.directive(d, tok[1:], line_no)
        else:
            if label is not None:
                self.define_label(label)
            self.instruction(cond, tok[0], tok[1:], line_no)

    def run(self, lines: List[str], name: str) -> List[str]:
        """Assembles lines. Returns a list of error messages."""
        errors: List[Tuple[int, str]] = []
        for self.pass_no in (0, 1, 2):
            if self.pass_no == 2:
                if errors:
                    break  # pass 2 would only repeat pass 1's errors
                errors += self.check_equ_symbols()
            self.pc = 0
            for n, text in enumerate(lines, 1):
                try:
                    self.line(text, n)
                except AsmError as e:
                    errors.append((n, str(e)))
            if self.pass_no == 0:
                errors += self.check_equs()
        if not errors:
            errors += self.check_blocks()
        errors.sort(key=lambda e: e[0])
        return [f"{name}:{n}: error: {msg}" for n, msg in errors]


def main() -> None:
    ap = argparse.ArgumentParser(description="Assembler for the NICE processor.")
    ap.add_argument("input", help="assembly source (.nasm)")
    ap.add_argument("-o", dest="output",
                    help="output file (default: input with .bin extension)")
    ap.add_argument("--symbols", metavar="FILE",
                    help="also write the labels to FILE, one 'address name' line each")
    ap.add_argument("--long", action="store_true",
                    help="write no quick instruction: each constant is a word of its own")
    args = ap.parse_args()

    out = args.output or os.path.splitext(args.input)[0] + ".bin"
    try:
        with open(args.input, encoding="latin-1") as f:
            lines = f.readlines()
        if os.path.exists(out) and os.path.samefile(out, args.input):
            sys.exit(f"{args.input}: the output file would overwrite the input; use -o")
        if args.symbols:
            for other, what in ((args.input, "input"), (out, "output")):
                if (os.path.realpath(args.symbols) == os.path.realpath(other)
                        or (os.path.exists(args.symbols) and os.path.exists(other)
                            and os.path.samefile(args.symbols, other))):
                    sys.exit(f"{args.symbols}: the symbols file would overwrite the {what}")
    except OSError as e:
        sys.exit(f"{e.filename}: {e.strerror}")
    if lines and lines[0].startswith("\xef\xbb\xbf"):  # UTF-8 byte order mark
        lines[0] = lines[0][3:]

    asm = Assembler(args.long)
    errors = asm.run(lines, args.input)
    for n, msg in asm.warnings:
        print(f"{args.input}:{n}: warning: {msg}", file=sys.stderr)
    if errors:
        for msg in errors:
            print(msg, file=sys.stderr)
        print(f"{len(errors)} error{'' if len(errors) == 1 else 's'}", file=sys.stderr)
        sys.exit(1)

    try:
        if args.symbols:  # open it first, so that a bad path writes nothing
            sym = open(args.symbols, "w", newline="")
        with open(out, "w", newline="") as f:
            for addr, word in asm.output():
                f.write(f"{addr:08x} {word:08x}\n")
        if args.symbols:
            with sym:
                for name, addr in sorted(asm.labels.items(), key=lambda kv: (kv[1], kv[0])):
                    sym.write(f"{addr:08x} {name}\n")
    except OSError as e:
        sys.exit(f"{e.filename}: {e.strerror}")


if __name__ == "__main__":
    main()
