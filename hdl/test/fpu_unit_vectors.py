#!/usr/bin/env python3
"""The vectors of tb_fpu_unit: every operation of src/fpu_unit.vhd on
every operand, or every pair of operands, of a small format, with the
results of emulator/test/fpu_model.py.

The format has 4 bits of exponent and 3 of fraction, 8 bits in all, and
the short one 3 and 2. That has subnormals, overflow, every distance
between exponents that a shift of the unit collapses, and every special
value, in 256 values. An integer of 8 bits can overflow it, which no
64-bit integer does in binary64, so the conversions of an integer keep
the overflow flag of the rounding, which the model's from_int drops. The model's Format computes each result exactly
with fractions, as it does for binary64.

With --wide COUNT, the format is binary64 and the short one binary32,
as in the FPU, and each operation takes COUNT random operands, or pairs,
drawn so that the special values, the subnormals, the largest and the
smallest exponents, and operands of close exponents come often. After
them come the sweeps: the unit shifts its accumulator by any distance in
a cycle, and the width of the format decides the shifters, so every
distance of each shift comes once at this width.

- The alignment of ADD and SUB: 1 and a smaller value at every
  distance, with one bit set where it makes the sum or the difference a
  tie, and one more bit below it, each in turn, which the result then
  hangs on. That bit is shifted out, or stays in the accumulator.
  Then the distances past the precision, up to past the width.
- The normalization: ITOF and UTOF of an integer with its top bit at
  each place, and SUB of two values that differ first at each bit.
- The conversions to an integer and INTEGRAL: a value of each exponent
  from below 0 to the width.
- A subnormal result: SCALE2 of a value to each distance below the
  smallest normal exponent.

After the sweeps come the products. The unit multiplies by a part of B
in each step, 27 bits in the FPU, and the width of the format decides
the parts and the sums, so MUL, and MULERR on the product it leaves,
take:

- 1 + 2^-j times 1 + 2^-k, for every j and k of the fraction: the bit
  2^-(j + k) of the product comes from one bit of each operand. It is
  in the result, or it makes the product a tie, or it is the only bit
  below the tie's, which is then MULERR's error.
- A product that is a tie but for one bit below it, at each place, both
  ways around: the rounding hangs on that bit, and a product of random
  operands has many bits there. Such a product below 2, which the unit
  shifts left by a bit, and one of 2 or more, which it does not.
- All ones times all ones, a carry through every place, and with one
  bit of 0 at each place of either operand.
- A random A times 1 + 2^-k, for every k.

A line is

    OP RND SHORT A B K RESULT FLAGS

OP and RND are the positions of the operation and the rounding mode in
t_fpu_op and t_fpu_rnd of src/fpu_pkg.vhd, SHORT 1 for a result rounded
to the short format and given in the main one, K the scale of OP_SCALE2,
in decimal, A, B, and RESULT hex digits, and FLAGS the flags of the model,
in decimal. With SHORT, ADD, SUB, MUL, DIV, and SQRT round their exact
result once, to the short format: the S bit of DEVICES.md §11.3. Those
results are the model's too, of its class Short, at both widths.

MULERR comes twice for a pair: once after another operation, and once
after MUL of the same pair, where tb_fpu_unit starts it with KEEP, as
XMUL of the FPU does, so that the unit takes the product it has.

With --odd, the format has 3 bits of exponent and 4 of fraction, 8 bits
in all, and only DIV, FMOD, and SQRT run, on every pair and every
operand. The unit takes two steps of DIV or SQRT in a cycle, and a step
more first where their number is odd, which the parity of the precision
decides. The precision of this format is 5 bits, odd as the 53 of
binary64, where that of the format above is 4. So DIV takes the step
more here, as in the FPU, and SQRT there. FMOD has DIV's divisor, which
is twice B where DIV takes the step more.

    fpu_unit_vectors.py [--wide COUNT [--seed S] | --odd] FILE"""

from __future__ import annotations

import argparse
import os
import random
import sys
from fractions import Fraction
from typing import Iterator, List, Tuple

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "emulator", "test"))

from fpu_model import DIVZERO, INVALID, Format, Short, floor_log2, pow2, trunc  # noqa: E402

# The order of t_fpu_op and t_fpu_rnd.
OPS = ["ADD", "SUB", "MUL", "MULERR", "DIV", "SQRT", "FMOD", "TOSHORT", "FROMSHORT",
       "INTEGRAL", "ITOF", "UTOF", "FTOI", "FTOU", "FTOW", "SCALE2", "GETEXP", "GETMANT",
       "ILOGB"]
RNDS = ["EVEN", "TRUNC", "FLOOR", "CEIL", "AWAY"]
HOW = {"EVEN": "even", "TRUNC": "trunc", "FLOOR": "floor", "CEIL": "ceil", "AWAY": "away"}

F = Format(4, 3)
S = Format(3, 2)
FS = Short(F, S)  # F, with each result rounded once to S: the S bit
W = F.width
SCALES: List[int] = list(range(-20, 21))

Line = Tuple[str, str, int, int, int, int, int, int]


def fmod(y: int, x: int) -> Tuple[int, int]:
    """The model's fmod, of format F."""
    if F.is_nan(y) or F.is_nan(x):
        return F.nan(y, x)
    if F.is_inf(y) or F.is_zero(x):
        return F.qnan, INVALID
    if F.is_inf(x) or F.is_zero(y):
        return y, 0
    vy, vx = F.value(y), F.value(x)
    return F.round(vy - trunc(vy / vx) * vx, zero_neg=F.is_neg(y))


def scale2(y: int, k: int) -> Tuple[int, int]:
    if F.is_nan(y):
        return F.nan(y)
    if F.is_inf(y) or F.is_zero(y):
        return y, 0
    return F.round(F.value(y) * pow2(k))


def getexp(a: int) -> Tuple[int, int]:
    if F.is_nan(a):
        return F.nan(a)
    if F.is_zero(a):
        return F.sign | F.inf, DIVZERO
    if F.is_inf(a):
        return F.inf, 0
    return F.from_int(floor_log2(abs(F.value(a)))), 0


def getmant(a: int) -> Tuple[int, int]:
    if F.is_nan(a):
        return F.nan(a)
    if not F.is_finite(a) or F.is_zero(a):
        return a, 0
    x = F.value(a)
    return F.round(x * pow2(-floor_log2(abs(x))))


def signed(a: int, bits: int) -> int:
    return a - (1 << bits) if a >> (bits - 1) else a


def to_int(a: int, bits: int, is_signed: bool) -> Tuple[int, int]:
    i, f = F.to_int(a, bits, is_signed)
    return i & F.mask, f


def operand(r: random.Random) -> int:
    """A random value of F, often a special one or near a limit."""
    kind = r.randrange(10)
    sign = F.sign if r.randrange(2) else 0
    if kind == 0:
        return sign | r.choice([0, F.inf, F.qnan, F.inf | 1, F.max_finite, 1,
                                F.inf | r.randrange(1, 1 << F.fbits)])
    if kind == 1:
        return sign | r.randrange(1 << F.fbits)  # a subnormal
    if kind == 2:
        e = r.choice([1, 2, (1 << F.ebits) - 2, (1 << F.ebits) - 3, F.bias, F.bias + 1])
        return sign | e << F.fbits | r.randrange(1 << F.fbits)
    if kind == 3:
        # Few bits set, so that sums and products are often exact or ties.
        e = r.randrange(1, (1 << F.ebits) - 1)
        frac = (r.randrange(1 << 8) << (F.fbits - 8)) if F.fbits > 8 else 0
        return sign | e << F.fbits | frac
    if kind == 4:
        e = F.bias + r.randrange(-70, 70)
        return sign | e << F.fbits | r.randrange(1 << F.fbits)
    return r.randrange(1 << W)


def near(r: random.Random, a: int) -> int:
    """A value of an exponent close to that of a, for cancellations."""
    if not F.is_finite(a) or r.randrange(2):
        return operand(r)
    e = max(0, min((1 << F.ebits) - 2, (a >> F.fbits & ((1 << F.ebits) - 1)) + r.randrange(-3, 4)))
    frac = (a & ((1 << F.fbits) - 1)) ^ r.randrange(1 << r.randrange(1, F.fbits + 1))
    return (r.randrange(2) * F.sign) | e << F.fbits | frac


def pairs(r: random.Random, count: int) -> Iterator[Tuple[int, int]]:
    for _ in range(count):
        a = operand(r)
        yield a, near(r, a)


def vectors(wide: int, seed: int) -> Iterator[Line]:
    rand = random.Random(seed)
    if wide:
        values = [operand(rand) for _ in range(wide)] + list(range(256))
        pair_list = list(pairs(rand, wide))
    else:
        values = list(range(1 << W))
        pair_list = [(a, b) for a in values for b in values]
    for a, b in pair_list:
        for op, fn, short in (("ADD", F.add, FS.add), ("SUB", F.sub, FS.sub), ("MUL", F.mul, FS.mul),
                              ("DIV", F.div, FS.div), ("FMOD", fmod, None)):
            yield (op, "EVEN", 0, a, b, 0, *fn(a, b))
            if short is not None:
                yield (op, "EVEN", 1, a, b, 0, *short(a, b))
        # MULERR is defined for finite operands whose product is finite.
        if F.is_finite(a) and F.is_finite(b):
            p = F.mul(a, b)[0]
            if F.is_finite(p):
                yield ("MULERR", "EVEN", 0, a, b, 0, *F.fma(a, b, F.neg(p)))
                # Again after MUL, which tb_fpu_unit starts with KEEP.
                yield ("MUL", "EVEN", 0, a, b, 0, *F.mul(a, b))
                yield ("MULERR", "EVEN", 0, a, b, 0, *F.fma(a, b, F.neg(p)))
    for a in values:
        yield ("SQRT", "EVEN", 0, a, 0, 0, *F.sqrt(a))
        yield ("SQRT", "EVEN", 1, a, 0, 0, *FS.sqrt(a))
        yield ("SQRT", "TRUNC", 0, a, 0, 0, *F.sqrt(a, toward_zero=True))
        yield ("TOSHORT", "EVEN", 0, a, 0, 0, *S.convert(a, F))
        for rnd in RNDS:
            yield ("INTEGRAL", rnd, 0, a, 0, 0, *F.to_integral(a, HOW[rnd]))
        # The model's from_int drops the overflow flag, as no 64-bit integer
        # overflows binary64. Integers of 8 bits overflow this format.
        yield ("ITOF", "EVEN", 0, a, 0, 0, *F.round(Fraction(signed(a, W))))
        yield ("UTOF", "EVEN", 0, a, 0, 0, *F.round(Fraction(a)))
        yield ("FTOI", "EVEN", 0, a, 0, 0, *to_int(a, W, True))
        yield ("FTOU", "EVEN", 0, a, 0, 0, *to_int(a, W, False))
        yield ("FTOW", "EVEN", 0, a, 0, 0, *to_int(a, W // 2, True))
        for k in (rand.sample(range(-2100, 2101), 4) + [-1, 0, 1] if wide else SCALES):
            yield ("SCALE2", "EVEN", 0, a, 0, k, *scale2(a, k))
        yield ("GETEXP", "EVEN", 0, a, 0, 0, *getexp(a))
        yield ("GETMANT", "EVEN", 0, a, 0, 0, *getmant(a))
        if F.is_finite(a) and not F.is_zero(a):
            e = floor_log2(abs(F.value(a)))
            yield "ILOGB", "EVEN", 0, a, 0, 0, e & F.mask, 0
    shorts = [rand.randrange(1 << S.width) for _ in range(wide)] if wide else range(1 << S.width)
    for w in shorts:
        yield ("FROMSHORT", "EVEN", 0, w, 0, 0, *F.convert(w, S))
    if wide:
        yield from sweeps(rand)
        yield from products(rand)


def sweeps(rand: random.Random) -> Iterator[Line]:
    """Every distance of each shift of the unit's accumulator, at the
    width of the format F."""
    fb, p = F.fbits, F.fbits + 1
    one = F.bias << fb

    def val(e: int, frac: int) -> int:
        return (F.bias + e) << fb | frac

    def some(e: int) -> int:
        return val(e, rand.getrandbits(fb))

    # The alignment. Bit k of the fraction of 2^-d has the weight
    # 2^-(d + fb - k). With 1 as the other operand, half a unit in the
    # last place of the sum is 2^-p, and of the difference, which is below
    # 1, 2^-(p + 1): the bit g has that weight, or the top bit has it and
    # g is none. A bit k below it decides the rounding.
    for half in (p, p + 1):
        for d in range(1, half + 1):
            g = d + fb - half
            if g < 0:
                continue
            for k in range(min(g, fb)):
                b = val(-d, (1 << g if g < fb else 0) | 1 << k)
                x, y = (one, b) if k & 1 else (b, one)
                yield ("ADD", "EVEN", 0, x, y, 0, *F.add(x, y))
                yield ("SUB", "EVEN", 0, x, y, 0, *F.sub(x, y))
    for d in range(p + 2, W + 4):
        for a in (one, one | 1):
            b = some(-d)
            yield ("ADD", "EVEN", 0, a, b, 0, *F.add(a, b))
            yield ("SUB", "EVEN", 0, a, b, 0, *F.sub(a, b))
    # The normalization.
    for k in range(W):
        i = 1 << k | rand.getrandbits(k)
        yield ("ITOF", "EVEN", 0, i, 0, 0, *F.round(Fraction(signed(i, W))))
        yield ("UTOF", "EVEN", 0, i, 0, 0, *F.round(Fraction(i)))
    for k in range(fb):
        a = some(0) | 1 << k
        b = a ^ 1 << k ^ rand.getrandbits(k)
        yield ("SUB", "EVEN", 0, a, b, 0, *F.sub(a, b))
    # The conversions to an integer, and INTEGRAL.
    for e in range(-2, W + 1):
        for a in (some(e), some(e) | F.sign):
            yield ("FTOI", "EVEN", 0, a, 0, 0, *to_int(a, W, True))
            yield ("FTOU", "EVEN", 0, a, 0, 0, *to_int(a, W, False))
            yield ("FTOW", "EVEN", 0, a, 0, 0, *to_int(a, W // 2, True))
            for rnd in RNDS:
                yield ("INTEGRAL", rnd, 0, a, 0, 0, *F.to_integral(a, HOW[rnd]))
    # A subnormal result.
    for d in range(1, p + 3):
        a = some(0)
        yield ("SCALE2", "EVEN", 0, a, 0, F.emin - d, *scale2(a, F.emin - d))


def products(rand: random.Random) -> Iterator[Line]:
    """The multiplier at the width of the format F: each bit of A times
    each bit of B, each bit of a product alone below a tie, and operands
    of all ones."""
    fb = F.fbits
    one = F.bias << fb
    ones = one | ((1 << fb) - 1)

    def both(a: int, b: int) -> Iterator[Line]:
        # MUL, and MULERR on the product it leaves, with KEEP.
        p, f = F.mul(a, b)
        yield ("MUL", "EVEN", 0, a, b, 0, p, f)
        yield ("MULERR", "EVEN", 0, a, b, 0, *F.fma(a, b, F.neg(p)))

    # Bit j of the fraction of A and bit k of that of B alone give one
    # bit of the product, of the weight 2^(j + k - 2 fb).
    for j in range(fb):
        for k in range(fb):
            yield from both(one | 1 << j, one | 1 << k)
    # A tie with bit t of the product alone below it, and the last
    # place of the result 0, so that the rounding hangs on bit t. In a
    # product below 2, the tie is bit fb - 1 and the last place bit fb.
    for t in range(fb - 1):
        if t == 0:
            a, b = one | 1, one | 1 << (fb - 1) | 1
        elif t == 1:
            a, b = one | 2, one | 3 << (fb - 2) | 1
        else:
            a, b = one | 1 << (t - 1), one | 1 << (fb - t) | 2
        yield from both(a, b)
        yield from both(b, a)
    # In a product of 2 or more they are a bit higher. A is random and
    # odd, and B the significand that gives those low bits of the
    # product, where it has its top bit and the product is that large.
    m = 1 << (fb + 2)
    for t in range(fb):
        while True:
            sa = 1 << fb | rand.getrandbits(fb) | 1
            sb = (1 << fb | 1 << t) * pow(sa, -1, m) % m
            if sb >> fb == 1 and sa * sb >> (2 * fb + 1):
                break
        a, b = one | sa & (1 << fb) - 1, one | sb & (1 << fb) - 1
        yield from both(a, b)
        yield from both(b, a)
    yield from both(ones, ones)
    for k in range(fb):
        yield from both(ones, ones ^ 1 << k)
        yield from both(ones ^ 1 << k, ones)
    for k in range(fb):
        yield from both(one | rand.getrandbits(fb), one | 1 << k)


def steps() -> Iterator[Line]:
    """DIV, FMOD, and SQRT, which take two steps in a cycle, on every
    pair and every operand of the format."""
    values = list(range(1 << W))
    for a in values:
        for b in values:
            yield ("DIV", "EVEN", 0, a, b, 0, *F.div(a, b))
            yield ("DIV", "EVEN", 1, a, b, 0, *FS.div(a, b))
            yield ("FMOD", "EVEN", 0, a, b, 0, *fmod(a, b))
    for a in values:
        yield ("SQRT", "EVEN", 0, a, 0, 0, *F.sqrt(a))
        yield ("SQRT", "EVEN", 1, a, 0, 0, *FS.sqrt(a))
        yield ("SQRT", "TRUNC", 0, a, 0, 0, *F.sqrt(a, toward_zero=True))


def main() -> None:
    global F, S, FS, W
    ap = argparse.ArgumentParser(description="the vectors of tb_fpu_unit")
    ap.add_argument("--wide", type=int, default=0, metavar="COUNT")
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--odd", action="store_true", help="DIV, FMOD, and SQRT of a format with an odd precision")
    ap.add_argument("file")
    args = ap.parse_args()
    if args.wide and args.odd:
        ap.error("--wide and --odd do not go together")
    if args.wide:
        F, S = Format(11, 52), Format(8, 23)
    elif args.odd:
        F, S = Format(3, 4), Format(3, 2)
    if args.wide or args.odd:
        FS = Short(F, S)
        W = F.width
    digits = (W + 3) // 4
    lines: List[str] = []
    for op, rnd, sh, a, b, k, r, f in (steps() if args.odd else vectors(args.wide, args.seed)):
        lines.append(f"{OPS.index(op)} {RNDS.index(rnd)} {sh} {a:0{digits}X} {b:0{digits}X} {k} "
                     f"{r:0{digits}X} {f}")
    with open(args.file, "w") as out:
        out.write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
