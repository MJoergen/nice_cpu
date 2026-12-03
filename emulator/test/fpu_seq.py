"""The sequences of the functions of phase 2 of the FPU, DEVICES.md §11.3.

Each function is a program in a small part of Python, which follows the
C code it is taken from operation by operation, in the order C gives
them. Where a program orders C's tests otherwise, to make the common
path short, its comment says so: the tests and the arithmetic are C's,
and so are the bits of the result. compile_program() turns it into the
steps that the FPU runs, and fpu_model.py runs those steps. The steps
are the reference: the emulator's table and the VHDL's ROM are checked
against listing().

A step is the text of a command of §11.3, such as "MUL" or "PICK 2", or
one of the steps that only the sequences have:

    K name      pushes the constant name of CONSTANTS
    PUT n       pops X, and writes it in place of the value n below the
                new X: PUT 0 replaces the new X
    JZ label    pops X, and jumps to label if X is zero
    JMP label   jumps to label
    POLE        an infinite result of finite operands is a division by
                zero, not an overflow
    KX table    pops X, and pushes entry n of the table of TABLES, where
                n is the low 6 bits of the bits of X: the program pushes
                2^52 + n, whose low bits are n
    label:      a place to jump to

The program's values live on the FPU's stack, in a frame above the
operands: a variable has a slot, PICK reads it and PUT writes it, and an
expression computes on top of the frame. The functions of the program
that the function calls, such as sin_k, are inlined, each with a frame
of its own that ends when it returns. A variable that is first given a
value by a statement of its function's own body, not in an if, gets its
slot there: the slot of a variable that no later statement mentions,
or a new one on top. Such slots on top are dropped after the statement. A parameter given a constant is
that constant where the callee tests it, so that `if iy == 0` costs no
step. A return of a call of a function of the program is a tail call:
the caller's variables are dead, so the callee's frame is the caller's,
its variables take the caller's slots, and its returns leave the
caller as well.

The steps are kept few where that is cheap. The two results of xmul
stay where XMUL pushes them, if both variables are new. `v = abs(v)`
of the variable on top is ABS alone, and so for the other commands of
one operand and for `v = -v`. `a, b = b, a` of the two variables on top
is SWAP. A test `v == 0.0` or `v != 0.0` is JZ on v itself, with no
CMP. The operands of SUB, DIV, and the other commands whose operands
have an order are pushed in that order, where the other order would
need a SWAP, if the frame has room for the value more that this may
take: a first pass finds the most values that the frame holds, and
the second pass takes no more. A jump to a JMP goes where that goes,
and the steps that nothing reaches are left out.

The program may use: assignments, also of a tuple from a call; if, elif,
and else; return; + - * / and unary -; comparisons, also as values,
-1 for true and 0 for false, as CMP gives them; and, or, and not in a
test; and the calls abs, sqrt, nearest, trunc, getexp, getmant, chop,
itof, band (the command AND), scale2 (SCALE2), fmax and fmin (MAX and
MIN), xmul (XMUL), whose two results go to a tuple, nan(), the
canonical NaN, pole(), the step POLE, and the name of a table of TABLES,
the step KX, whose argument is 2^52 + n for entry n.
A name that is not a variable is a constant, and H(0x...) is the value
whose high word that is and whose low word is 0, so that a test of
fdlibm's high word ix, such as ix < 0x3e500000, is the test of the value
|x| < H(0x3e500000). Arithmetic on constants alone is folded, as C does,
which gives the same bits as the operation, and so is band of two
constants.
"""

# The sources. The programs of SOURCE follow C code of others, operation
# by operation and with its constants, as their comments say: fdlibm's
# e_log.c and e_exp.c; FreeBSD's e_log2.c, k_log.h, and e_pow.c; and
# musl's __sin.c, __cos.c, __tan.c, __rem_pio2.c, __rem_pio2_large.c,
# sin.c, cos.c, tan.c, atan.c, asin.c, acos.c, atan2.c, log10.c, and
# hypot.c, of musl 1.2.5.
# The two tables that this file writes, emulator/src/fpu_seq.zig and
# hdl/src/fpu_seq_pkg.vhd, are these programs as steps, and point here.
# The notices of that code follow.
#
# fdlibm's e_log.c, FreeBSD's e_log2.c and k_log.h, and musl's __sin.c,
# __cos.c, __rem_pio2.c, __rem_pio2_large.c, asin.c, acos.c, atan2.c, and
# log10.c, which musl has from FreeBSD:
#
#     ====================================================
#     Copyright (C) 1993 by Sun Microsystems, Inc. All rights reserved.
#
#     Developed at SunSoft, a Sun Microsystems, Inc. business.
#     Permission to use, copy, modify, and distribute this
#     software is freely granted, provided that this notice
#     is preserved.
#     ====================================================
#
# __rem_pio2.c adds "Optimized by Bruce D. Evans." musl's sin.c, cos.c,
# tan.c, and atan.c have the same notice with "Developed at SunPro".
#
# fdlibm's e_exp.c and FreeBSD's e_pow.c:
#
#     ====================================================
#     Copyright (C) 2004 by Sun Microsystems, Inc. All rights reserved.
#
#     Permission to use, copy, modify, and distribute this
#     software is freely granted, provided that this notice
#     is preserved.
#     ====================================================
#
# musl's __tan.c:
#
#     ====================================================
#     Copyright 2004 Sun Microsystems, Inc.  All Rights Reserved.
#
#     Permission to use, copy, modify, and distribute this
#     software is freely granted, provided that this notice
#     is preserved.
#     ====================================================
#
# musl's hypot.c has no notice of its own. musl as a whole, and so
# hypot.c and what musl changed in the files above, is under this
# license:
#
#     Copyright © 2005-2020 Rich Felker, et al.
#
#     Permission is hereby granted, free of charge, to any person obtaining
#     a copy of this software and associated documentation files (the
#     "Software"), to deal in the Software without restriction, including
#     without limitation the rights to use, copy, modify, merge, publish,
#     distribute, sublicense, and/or sell copies of the Software, and to
#     permit persons to whom the Software is furnished to do so, subject to
#     the following conditions:
#
#     The above copyright notice and this permission notice shall be
#     included in all copies or substantial portions of the Software.
#
#     THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
#     EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
#     MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.
#     IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY
#     CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT,
#     TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE
#     SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

from __future__ import annotations

import ast
import struct
from typing import Dict, List, Optional, Sequence, Tuple, Union


def bits(v: float) -> int:
    return int(struct.unpack("<Q", struct.pack("<d", v))[0])


def value(b: int) -> float:
    return float(struct.unpack("<d", struct.pack("<Q", b))[0])


# The constants of the sequences, by name. Most are the coefficients of
# the C code, which give their values as decimal: the double nearest each.
CONSTANTS: Dict[str, int] = {
    "nan": 0x7FF8000000000000,
    # __sin.c
    "S1": bits(-1.66666666666666324348e-01),
    "S2": bits(8.33333333332248946124e-03),
    "S3": bits(-1.98412698298579493134e-04),
    "S4": bits(2.75573137070700676789e-06),
    "S5": bits(-2.50507602534068634195e-08),
    "S6": bits(1.58969099521155010221e-10),
    # __cos.c
    "C1": bits(4.16666666666666019037e-02),
    "C2": bits(-1.38888888888741095749e-03),
    "C3": bits(2.48015872894767294178e-05),
    "C4": bits(-2.75573143513906633035e-07),
    "C5": bits(2.08757232129817482790e-09),
    "C6": bits(-1.13596475577881948265e-11),
    # __tan.c
    "T0": bits(3.33333333333334091986e-01),
    "T1": bits(1.33333333333201242699e-01),
    "T2": bits(5.39682539762260521377e-02),
    "T3": bits(2.18694882948595424599e-02),
    "T4": bits(8.86323982359930005737e-03),
    "T5": bits(3.59207910759131235356e-03),
    "T6": bits(1.45620945432529025516e-03),
    "T7": bits(5.88041240820264096874e-04),
    "T8": bits(2.46463134818469906812e-04),
    "T9": bits(7.81794442939557092300e-05),
    "T10": bits(7.14072491382608190305e-05),
    "T11": bits(-1.85586374855275456654e-05),
    "T12": bits(2.59073051863633712884e-05),
    "pio4": bits(7.85398163397448278999e-01),
    "pio4lo": bits(3.06161699786838301793e-17),
    # __rem_pio2.c
    "invpio2": bits(6.36619772367581382433e-01),
    "pio2_1": bits(1.57079632673412561417e00),
    "pio2_1t": bits(6.07710050650619224932e-11),
    "pio2_2": bits(6.07710050630396597660e-11),
    "pio2_2t": bits(2.02226624879595063154e-21),
    "pio2_3": bits(2.02226624871116645580e-21),
    "pio2_3t": bits(8.47842766036889956997e-32),
    # atan.c; atanhi[1] and atanlo[1] are pio4 and pio4lo
    "atanhi0": bits(4.63647609000806093515e-01),
    "atanhi2": bits(9.82793723247329054082e-01),
    "atanlo0": bits(2.26987774529616870924e-17),
    "atanlo2": bits(1.39033110312309984516e-17),
    "aT0": bits(3.33333333333329318027e-01),
    "aT1": bits(-1.99999999998764832476e-01),
    "aT2": bits(1.42857142725034663711e-01),
    "aT3": bits(-1.11111104054623557880e-01),
    "aT4": bits(9.09088713343650656196e-02),
    "aT5": bits(-7.69187620504482999495e-02),
    "aT6": bits(6.66107313738753120669e-02),
    "aT7": bits(-5.83357013379057348645e-02),
    "aT8": bits(4.97687799461593236017e-02),
    "aT9": bits(-3.65315727442169155270e-02),
    "aT10": bits(1.62858201153657823623e-02),
    # asin.c and acos.c; atanhi[3] and atanlo[3] are pio2_hi and pio2_lo
    "pio2_hi": bits(1.57079632679489655800e00),
    "pio2_lo": bits(6.12323399573676603587e-17),
    "pS0": bits(1.66666666666666657415e-01),
    "pS1": bits(-3.25565818622400915405e-01),
    "pS2": bits(2.01212532134862925881e-01),
    "pS3": bits(-4.00555345006794114027e-02),
    "pS4": bits(7.91534994289814532176e-04),
    "pS5": bits(3.47933107596021167570e-05),
    "qS1": bits(-2.40339491173441421878e00),
    "qS2": bits(2.02094576023350569471e00),
    "qS3": bits(-6.88283971605453293030e-01),
    "qS4": bits(7.70381505559019352791e-02),
    # 0x1p-120f, which C adds to raise the inexact flag
    "tiny": bits(2.0**-120),
    # atan2.c
    "pi": bits(3.1415926535897931160e00),
    "pi_lo": bits(1.2246467991473531772e-16),
    # fdlibm's e_log.c and e_exp.c
    "ln2_hi": bits(6.93147180369123816490e-01),
    "ln2_lo": bits(1.90821492927058770002e-10),
    "Lg1": bits(6.666666666666735130e-01),
    "Lg2": bits(3.999999999940941908e-01),
    "Lg3": bits(2.857142874366239149e-01),
    "Lg4": bits(2.222219843214978396e-01),
    "Lg5": bits(1.818357216161805012e-01),
    "Lg6": bits(1.531383769920937332e-01),
    "Lg7": bits(1.479819860511658591e-01),
    "o_threshold": bits(7.09782712893383973096e02),
    "u_threshold": bits(-7.45133219101941108420e02),
    "invln2": bits(1.44269504088896338700e00),
    "P1": bits(1.66666666666666019037e-01),
    "P2": bits(-2.77777777770155933842e-03),
    "P3": bits(6.61375632143793436117e-05),
    "P4": bits(-1.65339022054652515390e-06),
    "P5": bits(4.13813679705723846039e-08),
    # FreeBSD's e_log2.c
    "ivln2hi": bits(1.44269504072144627571e00),
    "ivln2lo": bits(1.67517131648865118353e-10),
    # musl's log10.c
    "ivln10hi": bits(4.34294481878168880939e-01),
    "ivln10lo": bits(2.50829467116452752298e-11),
    "log10_2hi": bits(3.01029995663611771306e-01),
    "log10_2lo": bits(3.69423907715893078616e-13),
    # FreeBSD's e_pow.c; its P1 to P5 are e_exp.c's. Its thrd, ivln2,
    # ivln2_h, and ivln2_l are those of the series that POW leaves out.
    "dp_h1": bits(5.84962487220764160156e-01),
    "dp_l1": bits(1.35003920212974897128e-08),
    "pL1": bits(5.99999999999994648725e-01),
    "pL2": bits(4.28571428578550184252e-01),
    "pL3": bits(3.33333329818377432918e-01),
    "pL4": bits(2.72728123808534006489e-01),
    "pL5": bits(2.30660745775561754067e-01),
    "pL6": bits(2.06975017800338417784e-01),
    "lg2": bits(6.93147180559945286227e-01),
    "lg2_h": bits(6.93147182464599609375e-01),
    "lg2_l": bits(-1.90465429995776804525e-09),
    "ovt": bits(8.0085662595372944372e-17),
    "cp": bits(9.61796693925975554329e-01),
    "cp_h": bits(9.61796700954437255859e-01),
    "cp_l": bits(-7.02846165095275826516e-09),
}

# The constants that the C code writes as hex, against their decimal.
assert CONSTANTS["pio4"] == 0x3FE921FB54442D18
assert CONSTANTS["pio2_1"] == 0x3FF921FB54400000
assert CONSTANTS["pio2_3t"] == 0x397B839A252049C1
assert CONSTANTS["atanhi0"] == 0x3FDDAC670561BB4F
assert CONSTANTS["atanlo2"] == 0x3C7007887AF0CBBD
assert CONSTANTS["aT10"] == 0x3F90AD3AE322DA11
assert CONSTANTS["pio2_lo"] == 0x3C91A62633145C07
assert CONSTANTS["qS4"] == 0x3FB3B8C5B12E9282
assert CONSTANTS["pi_lo"] == 0x3CA1A62633145C07
assert CONSTANTS["ln2_hi"] == 0x3FE62E42FEE00000
assert CONSTANTS["ln2_lo"] == 0x3DEA39EF35793C76
assert CONSTANTS["Lg1"] == 0x3FE5555555555593
assert CONSTANTS["Lg7"] == 0x3FC2F112DF3E5244
assert CONSTANTS["o_threshold"] == 0x40862E42FEFA39EF
assert CONSTANTS["u_threshold"] == 0xC0874910D52D3051
assert CONSTANTS["invln2"] == 0x3FF71547652B82FE
assert CONSTANTS["P5"] == 0x3E66376972BEA4D0
assert CONSTANTS["ivln2hi"] == 0x3FF7154765200000
assert CONSTANTS["ivln2lo"] == 0x3DE705FC2EEFA200
assert CONSTANTS["ivln10hi"] == 0x3FDBCB7B15200000
assert CONSTANTS["ivln10lo"] == 0x3DBB9438CA9AADD5
assert CONSTANTS["log10_2hi"] == 0x3FD34413509F6000
assert CONSTANTS["log10_2lo"] == 0x3D59FEF311F12B36
assert CONSTANTS["dp_h1"] == 0x3FE2B80340000000
assert CONSTANTS["dp_l1"] == 0x3E4CFDEB43CFD006
assert CONSTANTS["pL1"] == 0x3FE3333333333303
assert CONSTANTS["pL6"] == 0x3FCA7E284A454EEF
assert CONSTANTS["lg2"] == 0x3FE62E42FEFA39EF
assert CONSTANTS["lg2_h"] == 0x3FE62E4300000000
assert CONSTANTS["lg2_l"] == 0xBE205C610CA86C39
assert CONSTANTS["cp"] == 0x3FEEC709DC3A03FD
assert CONSTANTS["cp_h"] == 0x3FEEC709E0000000
assert CONSTANTS["cp_l"] == 0xBE3E2FE0145B01F5

# The tables of the step KX, by name: their entries, each a binary64
# value. ipio2 is the first 49 entries of musl's ipio2 of
# __rem_pio2_large.c, the bits of 2/pi 24 at a time, with two zeros
# before them, so that entry jv + k is musl's f[k] for the jv of an
# argument and jx = 2: the bits of 2/pi that the reduction of the largest
# binary64 value needs, 24 * (41 + 9) of them after the point.
TABLES: Dict[str, List[int]] = {
    "ipio2": [bits(float(d)) for d in [0, 0] + [
        0xA2F983, 0x6E4E44, 0x1529FC, 0x2757D1, 0xF534DD, 0xC0DB62,
        0x95993C, 0x439041, 0xFE5163, 0xABDEBB, 0xC561B7, 0x246E3A,
        0x424DD2, 0xE00649, 0x2EEA09, 0xD1921C, 0xFE1DEB, 0x1CB129,
        0xA73EE8, 0x8235F5, 0x2EBB44, 0x84E99C, 0x7026B4, 0x5F7E41,
        0x3991D6, 0x398353, 0x39F49C, 0x845F8B, 0xBDF928, 0x3B1FF8,
        0x97FFDE, 0x05980F, 0xEF2F11, 0x8B5A0A, 0x6D1F6D, 0x367ECF,
        0x27CB09, 0xB74F46, 0x3F669E, 0x5FEA2D, 0x7527BA, 0xC7EBE5,
        0xF17B3D, 0x0739F7, 0x8A5292, 0xEA6BFB, 0x5FB11F, 0x8D5D08,
        0x560330,
    ]],
}

# The programs. The names of the functions of §11.3 are in capitals; the
# others are the helpers they call.
SOURCE = '''
def sin_k(x, y, iy):
    # musl's __sin.c
    z = x*x
    w = z*z
    r = S2 + z*(S3 + z*S4) + z*w*(S5 + z*S6)
    v = z*x
    if iy == 0:
        return x + v*(S1 + z*r)
    return x - ((z*(0.5*y - v*r) - y) - v*S1)


def cos_k(x, y):
    # musl's __cos.c
    z = x*x
    w = z*z
    r = z*(C1 + z*(C2 + z*C3)) + w*w*(C4 + z*(C5 + z*C6))
    hz = 0.5*z
    w = 1.0 - hz
    return w + (((1.0 - w) - hz) + (z*r - x*y))


def tan_k(x, y, odd):
    # musl's __tan.c; big and neg stand for big and sign, and z, s, and
    # y for w0, a0, and a
    big = abs(x) >= H(0x3FE59428)
    neg = x < 0.0
    if big:
        if neg:
            x = -x
            y = -y
        x = (pio4 - x) + (pio4lo - y)
        y = 0.0
    z = x*x
    w = z*z
    r = T1 + w*(T3 + w*(T5 + w*(T7 + w*(T9 + w*T11))))
    v = z*(T2 + w*(T4 + w*(T6 + w*(T8 + w*(T10 + w*T12)))))
    s = z*x
    r = y + z*(s*(r + v) + y) + s*T0
    w = x + r
    if big:
        s = 1.0 - 2.0*odd
        v = s - 2.0*(x + (r - w*w/(w + s)))
        if neg:
            return -v
        return v
    if odd == 0:
        return w
    z = chop(w)
    v = r - (z - x)
    y = -1.0/w
    s = chop(y)
    return s + y*(1.0 + s*z + s*v)


def trig_large(x, f, z):
    # SIN, COS, and TAN for f = 0, 1, and 2 of a finite |x| from 2^20 pi/2
    # on: musl's __rem_pio2.c and __rem_pio2_large.c, with jk = 7 and so
    # without its recomputation, for the whole number n and y0 + y1 =
    # x - n pi/2, and then the kernels as sin.c, cos.c, and tan.c call
    # them. x is t0 + t1 2^-24 + t2 2^-48 times 2^e0; musl's q[k] is
    # t0 f[k+2] + t1 f[k+1] + t2 f[k], with f[k] the entry jv + k of
    # ipio2. Its digits iq[0] to iq[6] are p0, p1, and p2, each two
    # digits, and d6; and in place of musl's PIo2 and its sums, the
    # fraction they make is added up exactly as a pair, s + e, which
    # XMUL then multiplies by pi/2
    e0 = getexp(x) - 23.0
    z = scale2(z, -e0)
    t0 = trunc(z)
    z = (z - t0)*16777216.0
    t1 = trunc(z)
    t2 = (z - t1)*16777216.0
    b = fmax(trunc((e0 - 3.0)/24.0), 0.0) + 4503599627370496.0
    z = t0*ipio2(b + 9.0) + t1*ipio2(b + 8.0) + t2*ipio2(b + 7.0)
    d0 = z - 16777216.0*trunc(z*5.9604644775390625e-08)
    z = t0*ipio2(b + 8.0) + t1*ipio2(b + 7.0) + t2*ipio2(b + 6.0) + trunc(z*5.9604644775390625e-08)
    p0 = d0 + 16777216.0*(z - 16777216.0*trunc(z*5.9604644775390625e-08))
    z = t0*ipio2(b + 7.0) + t1*ipio2(b + 6.0) + t2*ipio2(b + 5.0) + trunc(z*5.9604644775390625e-08)
    d2 = z - 16777216.0*trunc(z*5.9604644775390625e-08)
    z = t0*ipio2(b + 6.0) + t1*ipio2(b + 5.0) + t2*ipio2(b + 4.0) + trunc(z*5.9604644775390625e-08)
    p1 = d2 + 16777216.0*(z - 16777216.0*trunc(z*5.9604644775390625e-08))
    z = t0*ipio2(b + 5.0) + t1*ipio2(b + 4.0) + t2*ipio2(b + 3.0) + trunc(z*5.9604644775390625e-08)
    d4 = z - 16777216.0*trunc(z*5.9604644775390625e-08)
    z = t0*ipio2(b + 4.0) + t1*ipio2(b + 3.0) + t2*ipio2(b + 2.0) + trunc(z*5.9604644775390625e-08)
    p2 = d4 + 16777216.0*(z - 16777216.0*trunc(z*5.9604644775390625e-08))
    z = t0*ipio2(b + 3.0) + t1*ipio2(b + 2.0) + t2*ipio2(b + 1.0) + trunc(z*5.9604644775390625e-08)
    d6 = z - 16777216.0*trunc(z*5.9604644775390625e-08)
    z = t0*ipio2(b + 2.0) + t1*ipio2(b + 1.0) + t2*ipio2(b) + trunc(z*5.9604644775390625e-08)
    q0 = getexp(x) - 23.0 - 24.0*(b - 4503599627370496.0) - 24.0
    z = scale2(z, q0)
    z = z - 8.0*trunc(z*0.125)
    n = trunc(z)
    z = z - n
    # musl's case of q0 = 0 is that of q0 > 0, as d6 is below 2^24
    ih = 0.0
    if q0 >= 0.0:
        n = n + trunc(scale2(d6, q0 - 24.0))
        d6 = d6 - scale2(trunc(scale2(d6, q0 - 24.0)), 24.0 - q0)
        ih = trunc(scale2(d6, q0 - 23.0))
    elif z >= 0.5:
        ih = 2.0
    # musl's 1 - the fraction, in its digits without a branch: each part
    # from the lowest is its complement, 2^48 - 1 - itself, and the carry
    # k from below, which is 1 while the parts below are all 0. So the
    # last k is 1 only for a fraction of 0, and 1 - k is musl's carry.
    k = 0.0
    if ih > 0.0:
        n = n + 1.0
        p0 = 281474976710656.0 - p0
        k = trunc(p0*3.552713678800501e-15)
        p0 = p0 - 281474976710656.0*k
        p1 = (281474976710656.0 - p1) - (1.0 - k)
        k = trunc(p1*3.552713678800501e-15)
        p1 = p1 - 281474976710656.0*k
        p2 = (281474976710656.0 - p2) - (1.0 - k)
        k = trunc(p2*3.552713678800501e-15)
        p2 = p2 - 281474976710656.0*k
        d6 = (16777216.0 - d6) - (1.0 - k)
        k = trunc(d6*5.9604644775390625e-08)
        d6 = d6 - 16777216.0*k
        # musl's masks of the bits of n for q0 = 1 and 2
        if q0 > 0.0:
            d6 = d6 - scale2(trunc(scale2(d6, q0 - 24.0)), 24.0 - q0)
        if ih == 2.0:
            z = (1.0 - z) - scale2(1.0 - k, q0)
    lo = scale2(p0, q0 - 168.0)
    a = scale2(p1, q0 - 120.0)
    s = a + lo
    e = lo - (s - a)
    a = scale2(p2, q0 - 72.0)
    w = a + s
    e = e + (s - (w - a))
    a = scale2(d6, q0 - 24.0)
    s = a + w
    e = e + (w - (s - a))
    w = z + s
    e = e + (s - (w - z))
    s = w + e
    e = e - (s - w)
    if ih > 0.0:
        s = -s
        e = -e
    if x < 0.0:
        n = -n
        s = -s
        e = -e
    hi, lo = xmul(s, pio2_hi)
    lo = lo + (s*pio2_lo + e*pio2_hi)
    y0 = hi + lo
    y1 = lo - (y0 - hi)
    if f == 2.0:
        return tan_k(y0, y1, band(n, 1.0))
    # The switch of sin.c and cos.c, with each kernel once: cos of n is
    # sin of n + 1, an odd n takes cos_k, and n from 2 negates
    n = n + f
    r = 0.0
    if band(n, 1.0) == 0.0:
        r = sin_k(y0, y1, 1)
    else:
        r = cos_k(y0, y1)
    if band(n, 2.0) != 0.0:
        return -r
    return r


def rem_sub(x, n, m, c, ct):
    # A case of musl's __rem_pio2.c for an x above 0, up to 9 pi/4: x
    # less n pi/2 in its two parts, c and ct. n and m are constants, and
    # so is the n AND m that it returns.
    r = x - c
    y0 = r - ct
    return band(n, m), y0, (r - y0) - ct


def rem_add(x, n, m, c, ct):
    # The same for an x below 0, and its n below 0, where C adds.
    r = x + c
    y0 = r + ct
    return band(n, m), y0, (r - y0) + ct


def rem_pio2(x, ax, m):
    # musl's __rem_pio2.c for |x| < 2^20 pi/2, with ax for |x|: the
    # whole number n AND m, for the m that the caller takes of it, and
    # y0 + y1 = x - n pi/2. Its tests are nested as C nests them, and
    # its goto to the medium case is the end of an if.
    if ax < H(0x400f6a7b):
        if not (ax >= H(0x3ff921fb) and ax < H(0x3ff921fc) or ax >= H(0x400921fb) and ax < H(0x400921fc)):
            if ax < H(0x4002d97d):
                if x > 0.0:
                    return rem_sub(x, 1.0, m, pio2_1, pio2_1t)
                return rem_add(x, -1.0, m, pio2_1, pio2_1t)
            if x > 0.0:
                return rem_sub(x, 2.0, m, 2*pio2_1, 2*pio2_1t)
            return rem_add(x, -2.0, m, 2*pio2_1, 2*pio2_1t)
    elif ax < H(0x401c463c):
        if ax < H(0x4015fdbd):
            if not (ax >= H(0x4012d97c) and ax < H(0x4012d97d)):
                if x > 0.0:
                    return rem_sub(x, 3.0, m, 3*pio2_1, 3*pio2_1t)
                return rem_add(x, -3.0, m, 3*pio2_1, 3*pio2_1t)
        elif not (ax >= H(0x401921fb) and ax < H(0x401921fc)):
            if x > 0.0:
                return rem_sub(x, 4.0, m, 4*pio2_1, 4*pio2_1t)
            return rem_add(x, -4.0, m, 4*pio2_1, 4*pio2_1t)
    # The medium case. fn is rint(x / (pi/2)), which C computes by adding
    # and subtracting 1.5 * 2^52, the same as NEAREST. The exponents of x
    # and y0 differ by ex - ey, from their fields in C, which GETEXP gives
    # as well: y0 is never subnormal here, and a zero y0 makes both large.
    fn = nearest(x*invpio2)
    r = x - fn*pio2_1
    w = fn*pio2_1t
    if r - w < -pio4:
        fn = fn - 1.0
        r = x - fn*pio2_1
        w = fn*pio2_1t
    elif r - w > pio4:
        fn = fn + 1.0
        r = x - fn*pio2_1
        w = fn*pio2_1t
    y0 = r - w
    if getexp(x) - getexp(y0) > 16.0:
        t = r
        w = fn*pio2_2
        r = t - w
        w = fn*pio2_2t - ((t - r) - w)
        y0 = r - w
        if getexp(x) - getexp(y0) > 49.0:
            t = r
            w = fn*pio2_3
            r = t - w
            w = fn*pio2_3t - ((t - r) - w)
            y0 = r - w
    return band(fn, m), y0, (r - y0) - w


def SIN(x):
    # musl's sin.c. C tests for an infinite x before it reduces. Here
    # that test follows the one for a huge x, which alone it can hold
    # for, and so in COS and TAN.
    ax = abs(x)
    if ax < H(0x3fe921fc):
        if ax < H(0x3e500000):
            return x
        return sin_k(x, 0.0, 0)
    if ax >= H(0x413921fb):
        if ax >= H(0x7ff00000):
            return nan()
        return trig_large(x, 0.0, ax)
    n, y0, y1 = rem_pio2(x, ax, 3.0)
    if n == 0.0:
        return sin_k(y0, y1, 1)
    if n == 1.0:
        return cos_k(y0, y1)
    if n == 2.0:
        return -sin_k(y0, y1, 1)
    return -cos_k(y0, y1)


def COS(x):
    # musl's cos.c
    ax = abs(x)
    if ax < H(0x3fe921fc):
        if ax < H(0x3e46a09e):
            return 1.0
        return cos_k(x, 0.0)
    if ax >= H(0x413921fb):
        if ax >= H(0x7ff00000):
            return nan()
        return trig_large(x, 1.0, ax)
    n, y0, y1 = rem_pio2(x, ax, 3.0)
    if n == 0.0:
        return cos_k(y0, y1)
    if n == 1.0:
        return -sin_k(y0, y1, 1)
    if n == 2.0:
        return -cos_k(y0, y1)
    return sin_k(y0, y1, 1)


def TAN(x):
    # musl's tan.c
    ax = abs(x)
    if ax < H(0x3fe921fc):
        if ax < H(0x3e400000):
            return x
        return tan_k(x, 0.0, 0)
    if ax >= H(0x413921fb):
        if ax >= H(0x7ff00000):
            return nan()
        return trig_large(x, 2.0, ax)
    n, y0, y1 = rem_pio2(x, ax, 1.0)
    return tan_k(y0, y1, n)

def atan_k(x):
    # musl's atan.c. id is red, hi, and lo: red is 0 where id < 0, and
    # hi and lo are atanhi[id] and atanlo[id] where not
    if abs(x) >= H(0x44100000):
        if x < 0.0:
            return -(pio2_hi + tiny)
        return pio2_hi + tiny
    neg = x < 0.0
    if abs(x) < H(0x3fdc0000):
        if abs(x) < H(0x3e400000):
            return x
        red = 0.0
    else:
        red = 1.0
        x = abs(x)
        if x < H(0x3ff30000):
            if x < H(0x3fe60000):
                hi = atanhi0
                lo = atanlo0
                x = (2.0*x - 1.0)/(2.0 + x)
            else:
                hi = pio4
                lo = pio4lo
                x = (x - 1.0)/(x + 1.0)
        elif x < H(0x40038000):
            hi = atanhi2
            lo = atanlo2
            x = (x - 1.5)/(1.0 + 1.5*x)
        else:
            hi = pio2_hi
            lo = pio2_lo
            x = -1.0/x
    z = x*x
    w = z*z
    s1 = z*(aT0 + w*(aT2 + w*(aT4 + w*(aT6 + w*(aT8 + w*aT10)))))
    s2 = w*(aT1 + w*(aT3 + w*(aT5 + w*(aT7 + w*aT9))))
    if red == 0.0:
        return x - x*(s1 + s2)
    z = hi - ((x*(s1 + s2) - lo) - x)
    if neg:
        return -z
    return z


def asin_r(z):
    # R of musl's asin.c and acos.c
    p = z*(pS0 + z*(pS1 + z*(pS2 + z*(pS3 + z*(pS4 + z*pS5)))))
    q = 1.0 + z*(qS1 + z*(qS2 + z*(qS3 + z*qS4)))
    return p/q


def ASIN(x):
    # musl's asin.c; 0/(x-x) is nan()
    if abs(x) >= 1.0:
        if abs(x) == 1.0:
            return x*pio2_hi + tiny
        return nan()
    if abs(x) < 0.5:
        if abs(x) < H(0x3e500000) and abs(x) >= H(0x00100000):
            return x
        return x + x*asin_r(x*x)
    neg = x < 0.0
    z = (1.0 - abs(x))*0.5
    s = sqrt(z)
    r = asin_r(z)
    if abs(x) >= H(0x3fef3333):
        x = pio2_hi - (2.0*(s + s*r) - pio2_lo)
    else:
        f = chop(s)
        c = (z - f*f)/(s + f)
        x = 0.5*pio2_hi - ((2.0*s*r - (pio2_lo - 2.0*c)) - (0.5*pio2_hi - 2.0*f))
    if neg:
        return -x
    return x


def ACOS(x):
    # musl's acos.c; 0/(x-x) is nan()
    if abs(x) >= 1.0:
        if abs(x) == 1.0:
            if x < 0.0:
                return 2.0*pio2_hi + tiny
            return 0.0
        return nan()
    if abs(x) < 0.5:
        if abs(x) < H(0x3c600001):
            return pio2_hi + tiny
        return pio2_hi - (x - (pio2_lo - x*asin_r(x*x)))
    if x < 0.0:
        z = (1.0 + x)*0.5
        s = sqrt(z)
        w = asin_r(z)*s - pio2_lo
        return 2.0*(pio2_hi - (s + w))
    z = (1.0 - x)*0.5
    s = sqrt(z)
    df = chop(s)
    c = (z - df*df)/(s + df)
    w = asin_r(z)*s + c
    return 2.0*(df + w)


def ATAN(x):
    return atan_k(x)


def ATAN2(y, x):
    # musl's atan2.c. Its m is the signs of y and x, which x < 0.0 and
    # y < 0.0 test where they are not zero, and 1.0/x < 0.0 where they
    # are. A test of the high words, such as ix + (64 << 20) < iy, is one
    # of itof(chop(abs(x))), which is the high word times 2^32, exactly.
    # musl's atan(y) for x = 1 is left out: the general path gives the
    # same bits there, as atan(y) is -atan(-y) and y/1 is y.
    if y == 0.0:
        if x < 0.0 or 1.0/x < 0.0:
            if 1.0/y < 0.0:
                return -pi
            return pi
        return y
    if x == 0.0:
        if y < 0.0:
            return -pi/2
        return pi/2
    if abs(x) == H(0x7ff00000):
        if abs(y) == H(0x7ff00000):
            if x < 0.0:
                if y < 0.0:
                    return -3*pi/4
                return 3*pi/4
            if y < 0.0:
                return -pi/4
            return pi/4
        if x < 0.0:
            if y < 0.0:
                return -pi
            return pi
        if y < 0.0:
            return -0.0
        return 0.0
    if itof(chop(abs(x))) + 288230376151711744.0 < itof(chop(abs(y))) or abs(y) == H(0x7ff00000):
        if y < 0.0:
            return -pi/2
        return pi/2
    if x < 0.0 and itof(chop(abs(y))) + 288230376151711744.0 < itof(chop(abs(x))):
        z = 0.0
    else:
        z = atan_k(abs(y/x))
    if x < 0.0:
        if y < 0.0:
            return (z - pi_lo) - pi
        return pi - (z - pi_lo)
    if y < 0.0:
        return -z
    return z


def log_red(x, t):
    # The reduction of the logarithms: k and x' with x = 2^k x', where x'
    # is from about sqrt(2)/2 to sqrt(2). C takes the high word's
    # exponent, and halves x' if its fraction bits are t or more, after
    # it scales a subnormal x by 2^54. GETEXP and GETMANT give the same
    # k and x' for a subnormal x without it.
    m = getmant(x)
    if m >= t:
        return getexp(x) + 1.0, 0.5*m
    return getexp(x), m


def log1p_k(f):
    # k_log1p of FreeBSD's k_log.h, with its t1, t2, R, and hfsq in the
    # expression
    s = f/(2.0 + f)
    z = s*s
    w = z*z
    return s*(0.5*f*f + (z*(Lg1 + w*(Lg3 + w*(Lg5 + w*Lg7))) + w*(Lg2 + w*(Lg4 + w*Lg6))))


def LN(x):
    # fdlibm's e_log.c. Its tests of the fraction bits hx of x, which
    # are of x', are of the value x': hx < 3 after adding 2 is x' from
    # H(0x3feffffe) to H(0x3ff00001), and i | j > 0 is x' from the
    # fractions 0x6147a to 0x6b851, which is x' >= H(0x3ff6147a) or
    # x' < H(0x3fe6b852) where x' is halved.
    if x <= 0.0:
        if x == 0.0:
            pole()
            return -H(0x7ff00000)
        return nan()
    if x == H(0x7ff00000):
        return x
    k, x = log_red(x, H(0x3ff6a09c))
    f = x - 1.0
    if x >= H(0x3feffffe) and x < H(0x3ff00001):
        if f == 0.0:
            if k == 0.0:
                return 0.0
            return k*ln2_hi + k*ln2_lo
        r = f*f*(0.5 - 0.33333333333333333*f)
        if k == 0.0:
            return f - r
        return k*ln2_hi - ((r - k*ln2_lo) - f)
    s = f/(2.0 + f)
    z = s*s
    w = z*z
    t1 = w*(Lg2 + w*(Lg4 + w*Lg6))
    t2 = z*(Lg1 + w*(Lg3 + w*(Lg5 + w*Lg7)))
    r = t2 + t1
    if x >= H(0x3ff6147a) or x < H(0x3fe6b852):
        hfsq = 0.5*f*f
        if k == 0.0:
            return f - (hfsq - s*(hfsq + r))
        return k*ln2_hi - ((hfsq - (s*(hfsq + r) + k*ln2_lo)) - f)
    if k == 0.0:
        return f - s*(f - r)
    return k*ln2_hi - ((s*(f - r) - k*ln2_lo) - f)


def LOG2(x):
    # FreeBSD's e_log2.c and k_log.h. Its log2(1) = +0 is left out, as
    # the general path gives +0 there too.
    if x <= 0.0:
        if x == 0.0:
            pole()
            return -H(0x7ff00000)
        return nan()
    if x == H(0x7ff00000):
        return x
    k, x = log_red(x, H(0x3ff6a09c))
    f = x - 1.0
    hfsq = 0.5*f*f
    r = log1p_k(f)
    hi = chop(f - hfsq)
    lo = (f - hi) - hfsq + r
    val_hi = hi*ivln2hi
    val_lo = (lo + hi)*ivln2lo + lo*ivln2hi
    w = k + val_hi
    val_lo = val_lo + ((k - w) + val_hi)
    return val_lo + w


def LOG10(x):
    # musl's log10.c, which reduces x at the fraction 0x6a09e, not at
    # 0x6a09c as the others do. Its log10(1) = +0 is left out, as the
    # general path gives +0 there too, and s*(hfsq+R) is log1p_k(f).
    if x <= 0.0:
        if x == 0.0:
            pole()
            return -H(0x7ff00000)
        return nan()
    if x == H(0x7ff00000):
        return x
    k, x = log_red(x, H(0x3ff6a09e))
    f = x - 1.0
    hfsq = 0.5*f*f
    hi = chop(f - hfsq)
    lo = f - hi - hfsq + log1p_k(f)
    val_hi = hi*ivln10hi
    y = k*log10_2hi
    val_lo = k*log10_2lo + (lo + hi)*ivln10lo + lo*ivln10hi
    w = y + val_hi
    val_lo = val_lo + ((y - w) + val_hi)
    return val_lo + w


def EXP(x):
    # fdlibm's e_exp.c. ln2HI[xsb] and halF[xsb] of a negative x are
    # -ln2_hi and -0.5, which are added where C subtracts them. C's
    # change of y's exponent by k is SCALE2, exact as C's is, and the
    # one rounding of y*twom1000 where k < -1021.
    if abs(x) >= H(0x40862e42):
        if abs(x) == H(0x7ff00000):
            if x > 0.0:
                return x
            return 0.0
        if x > o_threshold:
            return H(0x7ff00000)
        if x < u_threshold:
            return 0.0
    if abs(x) >= H(0x3fd62e43):
        if abs(x) < H(0x3ff0a2b2):
            if x < 0.0:
                hi = x + ln2_hi
                lo = -ln2_lo
                k = -1.0
            else:
                hi = x - ln2_hi
                lo = ln2_lo
                k = 1.0
        else:
            if x < 0.0:
                k = trunc(invln2*x - 0.5)
            else:
                k = trunc(invln2*x + 0.5)
            hi = x - k*ln2_hi
            lo = k*ln2_lo
        x = hi - lo
    elif abs(x) < H(0x3e300000):
        return 1.0 + x
    else:
        k = 0.0
    t = x*x
    c = x - t*(P1 + t*(P2 + t*(P3 + t*(P4 + t*P5))))
    if k == 0.0:
        return 1.0 - ((x*c)/(c - 2.0) - x)
    return scale2(1.0 - ((lo - (x*c)/(2.0 - c)) - hi), k)

def pow_log(ax):
    # The log2 of ax of FreeBSD's e_pow.c, as t1 + t2, which C computes
    # this way where |y| is at most 2^31, and POW for every y. GETEXP
    # and GETMANT give its n and ax, as they give the
    # k and x' of the logarithms. Its k is 0 or 1, bp[k] is 1 + 0.5*k,
    # and dp_h[k] and dp_l[k] are (bp - 1)*2*dp_h1 and (bp - 1)*2*dp_l1,
    # which are +0 for k = 0, as C's are. C's first t_h, which it makes
    # from the bits of ax, is chop(chop(ax) + bp), as that sum is exact.
    # The values that C gives a name it has used are named anew, s2_h,
    # t_h3, u_h, and v_l, so that the first ones' slots are free.
    n = getexp(ax)
    ax = getmant(ax)
    if ax >= H(0x3ffbb67a):
        n = n + 1.0
        ax = 0.5*ax
    bp = 1.0 - 0.5*(ax >= H(0x3ff3988f))
    u = ax - bp
    v = 1.0/(ax + bp)
    ss = u*v
    s_h = chop(ss)
    t_h = chop(chop(ax) + bp)
    s_l = v*((u - s_h*t_h) - s_h*(ax - (t_h - bp)))
    s2 = ss*ss
    r = s2*s2*(pL1 + s2*(pL2 + s2*(pL3 + s2*(pL4 + s2*(pL5 + s2*pL6))))) + s_l*(s_h + ss)
    s2_h = s_h*s_h
    t_h3 = chop(3.0 + s2_h + r)
    u_h = s_h*t_h3
    v_l = s_l*t_h3 + (r - ((t_h3 - 3.0) - s2_h))*ss
    p_h = chop(u_h + v_l)
    p_l = v_l - (p_h - u_h)
    z_h = cp_h*p_h
    z_l = cp_l*p_h + p_l*cp + (bp - 1.0)*(2.0*dp_l1)
    t1 = chop(((z_h + z_l) + (bp - 1.0)*(2.0*dp_h1)) + n)
    return t1, z_l - (((t1 - n) - (bp - 1.0)*(2.0*dp_h1)) - z_h)


def pow_exp2(p_h, p_l):
    # 2^(p_h + p_l), the end of FreeBSD's e_pow.c. Its n, the nearest
    # whole number to z with halves away from 0, which it finds in the
    # bits of z where |z| > 0.5 by the high word, is trunc(z + 0.5)
    # there, or trunc(z - 0.5) for a negative z: z + 0.5 rounds only
    # where it is a power of two or more, and then not to the next
    # whole number. Its change of z's exponent by n is SCALE2, exact as
    # C's is, and the one rounding of scalbn for a subnormal result.
    z = p_l + p_h
    if z >= 1024.0:
        if z > 1024.0:
            return H(0x7ff00000)
        if p_l + ovt > z - p_h:
            return H(0x7ff00000)
    elif z <= -1075.0:
        if z < -1075.0:
            return 0.0
        if p_l <= z - p_h:
            return 0.0
    n = 0.0
    if abs(z) >= H(0x3fe00001):
        if z < 0.0:
            n = trunc(z - 0.5)
        else:
            n = trunc(z + 0.5)
        p_h = p_h - n
    t = chop(p_l + p_h)
    u = t*lg2_h
    v = (p_l - (t - p_h))*lg2 + t*lg2_l
    z = u + v
    w = v - (z - u)
    t = z*z
    t1 = z - t*(P1 + t*(P2 + t*(P3 + t*(P4 + t*P5))))
    return scale2(1.0 - (((z*t1)/(t1 - 2.0) - (w + z*w)) - z), n)


def pow_sign(x, y):
    # C's s, for a y that is a whole number where x < 0: -1 for an odd
    # y there, and 1 if not.
    if x < 0.0 and 0.5*y != trunc(0.5*y):
        return -1.0
    return 1.0


def POW2(y):
    # FreeBSD's pow(2, y). Its tests of x are left out, as 2 passes
    # them, and so are its shortcuts for y of +-1 and 2, which the
    # general path gives exactly too. Its log2 of 2 is t1 = 1 and
    # t2 = +0, so p_h is y1 and p_l is y - y1.
    if y == 0.5:
        return sqrt(2.0)
    if abs(y) >= H(0x41e00001):
        if y > 0.0:
            return H(0x7ff00000)
        return 0.0
    y1 = chop(y)
    return pow_exp2(y1, y - y1)


def POW(x, y):
    # FreeBSD's e_pow.c, which is fdlibm's with fixes, with C's x and y
    # as Y and X: x^y. Its yisint is found where it is used: y is a
    # whole number where y == trunc(y), and odd where 0.5*y is not. The
    # sign of x is tested as x < 0 or 1/x < 0, which holds for -0.
    #
    # One part of C's code is left out. Where |y| is above 2^31 and x is
    # within 2^-20 of 1, C takes log2(x) from a short series, and counts
    # on the product ivln2_h*t to be exact: "t has 20 trailing zeros",
    # "ivln2_h has 21 sig. bits". But ivln2_h, 0x3FF7154760000000, has
    # 24, so the product rounds where t has more than 29, and the result
    # is up to some 700 ulp off. pow_log, which C takes for every other
    # y, is within the bound of POW there too, so it is taken here for
    # every y that the tests before it let through.
    if y == 0.0:
        return 1.0
    if x == 1.0:
        return 1.0
    if abs(y) == H(0x7ff00000):
        if abs(x) == 1.0:
            return 1.0
        if abs(x) >= 1.0:
            if y > 0.0:
                return y
            return 0.0
        if y < 0.0:
            return -y
        return 0.0
    if y == 1.0:
        return x
    if y == -1.0:
        if x == 0.0:
            pole()
        return 1.0/x
    if y == 2.0:
        return x*x
    if y == 0.5:
        if x > 0.0 or 1.0/x > 0.0:
            return sqrt(x)
    if abs(x) == H(0x7ff00000) or x == 0.0 or abs(x) == 1.0:
        if x < 0.0 or 1.0/x < 0.0:
            if x == -1.0 and y != trunc(y):
                return nan()
            if y == trunc(y) and 0.5*y != trunc(0.5*y):
                if y < 0.0:
                    if x == 0.0:
                        pole()
                    return -(1.0/abs(x))
                return -abs(x)
        if y < 0.0:
            if x == 0.0:
                pole()
            return 1.0/abs(x)
        return abs(x)
    if x < 0.0 and y != trunc(y):
        return nan()
    if abs(y) >= H(0x41e00001):
        if abs(y) >= H(0x43f00001):
            if abs(x) < 1.0:
                if y < 0.0:
                    return H(0x7ff00000)
                return 0.0
            if y > 0.0:
                return H(0x7ff00000)
            return 0.0
        if abs(x) < H(0x3fefffff):
            if y < 0.0:
                return pow_sign(x, y)*H(0x7ff00000)
            return pow_sign(x, y)*0.0
        if abs(x) >= H(0x3ff00001):
            if y > 0.0:
                return pow_sign(x, y)*H(0x7ff00000)
            return pow_sign(x, y)*0.0
    t1, t2 = pow_log(abs(x))
    return pow_exp2(chop(y)*t1, (y - chop(y))*t1 + y*t2)*pow_sign(x, y)


def hypot_k(a, b):
    # The end of musl's hypot.c. Its sq is XMUL: musl's Dekker product
    # is exact here, and so is the error of XMUL.
    hx, lx = xmul(a, a)
    hy, ly = xmul(b, b)
    return sqrt(ly + lx + hy + hx)


def HYPOT(x, y):
    # musl's hypot.c. C arranges |x| >= |y| by exchanging them, and so
    # do the steps. C tests the operands in this order: y is infinite,
    # x is infinite or y is zero, the exponents are more than 64 apart,
    # and then the range of x and of y, for the scale z. The tests here
    # are the same, in the order that is shortest for the operands in
    # the middle: the range first, where an x below 2^511 is finite and
    # a y from 2^-450 is not zero, and where z is 1, so that no step
    # multiplies by it. An infinite y makes x infinite. C's test
    # ex - ey > 64 of the exponent fields is one of GETEXP, with -1023
    # for a subnormal's field of 0. It takes two commands of the unit,
    # so a product comes first: if y 2^64 >= x, which is exact or
    # infinite, then x < 2^(ey + 65), and the test fails.
    x = abs(x)
    y = abs(y)
    if x < y:
        x, y = y, x
    if x >= H(0x5fe00000):
        if x == H(0x7ff00000):
            return x
        if y == 0.0:
            return x
        if y*18446744073709551616.0 < x and getexp(x) - fmax(getexp(y), -1023.0) > 64.0:
            return x + y
        x = x*H(0x14300000)
        y = y*H(0x14300000)
        x = hypot_k(x, y)
        return H(0x6bb00000)*x
    if y < H(0x23d00000):
        if y == 0.0:
            return x
        if y*18446744073709551616.0 < x and getexp(x) - fmax(getexp(y), -1023.0) > 64.0:
            return x + y
        x = x*H(0x6bb00000)
        y = y*H(0x6bb00000)
        x = hypot_k(x, y)
        return H(0x14300000)*x
    if y*18446744073709551616.0 < x and getexp(x) - fmax(getexp(y), -1023.0) > 64.0:
        return x + y
    return hypot_k(x, y)
'''


# The functions of §11.3 that have a sequence: their number, and the
# number of operands they pop.
FUNCTIONS: Dict[str, Tuple[int, int]] = {
    "SIN": (0x40, 1),
    "COS": (0x41, 1),
    "TAN": (0x42, 1),
    "ASIN": (0x43, 1),
    "ACOS": (0x44, 1),
    "ATAN": (0x45, 1),
    "ATAN2": (0x46, 2),
    "LN": (0x48, 1),
    "LOG2": (0x49, 1),
    "LOG10": (0x4A, 1),
    "EXP": (0x4C, 1),
    "POW2": (0x4D, 1),
    "POW": (0x4E, 2),
    "HYPOT": (0x4F, 2),
}

# The calls that are one command, and the operands they take.
COMMAND_CALLS: Dict[str, Tuple[str, int]] = {
    "abs": ("ABS", 1),
    "sqrt": ("SQRT", 1),
    "nearest": ("NEAREST", 1),
    "trunc": ("TRUNC", 1),
    "getexp": ("GETEXP", 1),
    "chop": ("CHOP", 1),
    "itof": ("ITOF", 1),
    "getmant": ("GETMANT", 1),
    "band": ("AND", 2),
    "scale2": ("SCALE2", 2),
    "fmax": ("MAX", 2),
    "fmin": ("MIN", 2),
}

# The calls of two operands whose order does not matter.
SYMMETRIC = ("AND", "MAX", "MIN")

BINOPS = {ast.Add: "ADD", ast.Sub: "SUB", ast.Mult: "MUL", ast.Div: "DIV"}

# CMP's mask for each comparison: bit 0 for <, bit 1 for =, bit 2 for >.
MASKS = {ast.Lt: 1, ast.Eq: 2, ast.Gt: 4, ast.LtE: 3, ast.GtE: 6, ast.NotEq: 5}


class CompileError(Exception):
    pass


# A variable's place: a slot of the frame, counted from the frame's
# base, or a constant that a parameter was given.
Place = Union[int, float]


class Frame:
    """The variables of one function of the program as it is inlined:
    their places, the slots its results go to, the label after it, and
    the depth to which its return drops the stack."""

    def __init__(
        self, places: Dict[str, Place], results: List[int], end: str, base: int, later: List[str], stmts: Sequence[ast.stmt],
        exit_base: Optional[int] = None, exit_end: Optional[str] = None,
    ) -> None:
        self.places = places
        self.results = results
        self.end = end
        self.base = base
        self.later = later
        self.stmts = stmts
        # Where a return leaves to: in a tail call, the caller's.
        self.exit_base = base if exit_base is None else exit_base
        self.exit_end = end if exit_end is None else exit_end

    def dead(self, node: ast.stmt, keep: List[str]) -> Optional[Tuple[int, str]]:
        """A slot of the frame's own, and its variable, which no
        statement after node, of the function's own body, mentions:
        the deepest such."""
        if not any(node is s for s in self.stmts):
            return None
        rest = self.stmts[[id(s) for s in self.stmts].index(id(node)) + 1:]
        mentioned = {sub.id for s in rest for sub in ast.walk(s) if isinstance(sub, ast.Name)}
        free = [
            (p, n) for n, p in self.places.items()
            if isinstance(p, int) and p >= self.base and n not in mentioned and n not in keep
        ]
        if not free:
            return None
        return min(free)


def assigned(body: Sequence[ast.stmt]) -> List[str]:
    """The names that the statements assign, in order, once each."""
    out: List[str] = []
    for node in body:
        for sub in ast.walk(node):
            if isinstance(sub, ast.Name) and isinstance(sub.ctx, ast.Store) and sub.id not in out:
                out.append(sub.id)
    return out


def late(body: Sequence[ast.stmt]) -> List[str]:
    """The names that an assignment of the function's own body assigns
    first, not one in an if. Such a name gets its slot there, a dead
    variable's or one on top of the frame, so that the frame holds it
    only from there on."""
    seen: List[str] = []
    out: List[str] = []
    for node in body:
        names = assigned([node])
        if isinstance(node, ast.Assign):
            out.extend(n for n in names if n not in seen)
        seen.extend(n for n in names if n not in seen)
    return out


# Comparisons with the operands exchanged: CMP's mask with bits 0 and 2
# exchanged.
def mirror(mask: int) -> int:
    return (mask & 2) | (mask & 1) << 2 | (mask & 4) >> 2


class Compiler:
    def __init__(self, source: str) -> None:
        tree = ast.parse(source)
        self.defs: Dict[str, ast.FunctionDef] = {}
        for node in tree.body:
            if not isinstance(node, ast.FunctionDef):
                raise CompileError("only functions at the top")
            self.defs[node.name] = node
        self.steps: List[str] = []
        # The depth of the frame before each step, and the most it holds.
        self.depths: List[int] = []
        self.most = 0
        self.depth = 0
        self.reachable = True
        self.count = 0
        self.constants: Dict[str, int] = dict(CONSTANTS)
        # The most values the frame may hold, for the choices that take
        # a value more to save a step; None takes none of them.
        self.limit: Optional[int] = None

    # The steps, and the depth of the stack above the base of the frame.

    def emit(self, step: str, delta: int) -> None:
        if self.reachable:
            self.steps.append(step)
            self.depths.append(self.depth)
            self.depth += delta
            self.most = max(self.most, self.depth)

    def label(self) -> str:
        self.count += 1
        return f"L{self.count}"

    def place(self, name: str) -> None:
        self.steps.append(name + ":")
        self.depths.append(self.depth)
        self.reachable = True

    def jump(self, label: str) -> None:
        self.emit("JMP " + label, 0)
        self.reachable = False

    # Constants.

    def constant(self, node: ast.expr) -> Optional[float]:
        """The value of an expression of constants alone, as C folds it,
        or None."""
        if isinstance(node, ast.Constant) and isinstance(node.value, (int, float)):
            return float(node.value)
        if isinstance(node, ast.Name) and node.id in CONSTANTS:
            return value(CONSTANTS[node.id])
        if isinstance(node, ast.UnaryOp) and isinstance(node.op, ast.USub):
            v = self.constant(node.operand)
            return None if v is None else -v
        if isinstance(node, ast.BinOp) and type(node.op) in BINOPS:
            a = self.constant(node.left)
            b = self.constant(node.right)
            if a is None or b is None:
                return None
            if isinstance(node.op, ast.Add):
                return a + b
            if isinstance(node.op, ast.Sub):
                return a - b
            if isinstance(node.op, ast.Mult):
                return a * b
            return a / b
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id == "H":
            arg = node.args[0]
            assert isinstance(arg, ast.Constant) and isinstance(arg.value, int)
            return value(arg.value << 32)
        return None

    def push_constant(self, v: float, name: str) -> None:
        """Pushes the constant v, by the name of a constant with its
        bits, or by name, which then names it."""
        b = bits(v)
        if self.constants.get(name) != b:
            same = next((n for n, c in self.constants.items() if c == b), None)
            if same is None:
                if name in self.constants:
                    raise CompileError(f"two constants named {name}")
                self.constants[name] = b
            else:
                name = same
        self.emit("K " + name, 1)

    @staticmethod
    def const_name(node: ast.expr) -> str:
        """The name of a constant expression: its text, or for H(h),
        H and the 8 hex digits of h."""
        if isinstance(node, ast.Name):
            return node.id
        if isinstance(node, ast.UnaryOp) and isinstance(node.op, ast.USub):
            return "-" + Compiler.const_name(node.operand)
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id == "H":
            arg = node.args[0]
            assert isinstance(arg, ast.Constant) and isinstance(arg.value, int)
            return f"H{arg.value:08X}"
        return ast.unparse(node).replace(" ", "")

    # Expressions.

    def need(self, node: ast.expr, frame: Frame) -> int:
        """The values on the stack that computing node takes at most."""
        if self.constant(node) is not None or isinstance(node, ast.Name):
            return 1
        if isinstance(node, ast.UnaryOp):
            return self.need(node.operand, frame)
        if isinstance(node, (ast.BinOp, ast.Compare)):
            left = node.left
            right = node.right if isinstance(node, ast.BinOp) else node.comparators[0]
            a, b = self.need(left, frame), self.need(right, frame)
            return a + 1 if a == b else max(a, b)
        if isinstance(node, ast.Call):
            if isinstance(node.func, ast.Name) and node.func.id in self.defs:
                return 99
            n = [self.need(a, frame) for a in node.args]
            return max((v + i for i, v in enumerate(n)), default=1)
        return 99

    def pair(self, left: ast.expr, right: ast.expr, frame: Frame, ordered: bool = False) -> bool:
        """Pushes the values of two operands, the one that needs more
        first, and says whether they are in the other order: right as Y
        and left as X. For an operation that is ordered, the other
        order costs a SWAP, so they go in order where the frame has the
        room for the value more."""
        a, b = self.need(left, frame), self.need(right, frame)
        if b > a and ordered and self.limit is not None and self.depth + 1 + b <= self.limit:
            self.expr(left, frame)
            self.expr(right, frame)
            return False
        if b > a:
            self.expr(right, frame)
            self.expr(left, frame)
            return True
        self.expr(left, frame)
        self.expr(right, frame)
        return False

    def expr(self, node: ast.expr, frame: Frame) -> None:
        """Pushes the value of node."""
        v = self.constant(node)
        if v is not None:
            self.push_constant(v, self.const_name(node))
            return
        if isinstance(node, ast.Name):
            p = frame.places.get(node.id)
            if p is None:
                raise CompileError(f"unknown name {node.id}")
            if isinstance(p, float):
                self.push_constant(p, repr(p))
            else:
                self.emit(f"PICK {self.depth - 1 - p}", 1)
            return
        if isinstance(node, ast.BinOp) and type(node.op) in BINOPS:
            op = BINOPS[type(node.op)]
            if self.pair(node.left, node.right, frame, op in ("SUB", "DIV")) and op in ("SUB", "DIV"):
                self.emit("SWAP", 0)
            self.emit(op, -1)
            return
        if isinstance(node, ast.UnaryOp) and isinstance(node.op, ast.USub):
            self.expr(node.operand, frame)
            self.emit("NEG", 0)
            return
        if isinstance(node, ast.Compare):
            if len(node.ops) != 1 or type(node.ops[0]) not in MASKS:
                raise CompileError("one comparison at a time")
            mask = MASKS[type(node.ops[0])]
            if self.pair(node.left, node.comparators[0], frame):
                mask = mirror(mask)
            self.emit(f"CMP {mask}", -1)
            return
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Name):
            name = node.func.id
            if name == "nan":
                self.emit("K nan", 1)
                return
            if name == "band" and len(node.args) == 2:
                a, b = self.static_value(node.args[0], frame), self.static_value(node.args[1], frame)
                if a is not None and b is not None:
                    # Two constants, each a whole number that fits a
                    # signed word, of which AND gives this.
                    if a != int(a) or b != int(b) or not -2**31 <= a < 2**31 or not -2**31 <= b < 2**31:
                        raise CompileError("band of constants that are not words")
                    v = float(int(a) & int(b))
                    self.push_constant(v, repr(v))
                    return
            if name in COMMAND_CALLS:
                cmd, n = COMMAND_CALLS[name]
                if len(node.args) != n:
                    raise CompileError(f"{name} takes {n}")
                if n == 2:
                    if self.pair(node.args[0], node.args[1], frame, cmd not in SYMMETRIC) and cmd not in SYMMETRIC:
                        self.emit("SWAP", 0)
                else:
                    self.expr(node.args[0], frame)
                self.emit(cmd, 1 - n)
                return
            if name in self.defs:
                self.call(node, frame, None)
                return
            if name in TABLES:
                if len(node.args) != 1:
                    raise CompileError(f"{name} takes 1")
                self.expr(node.args[0], frame)
                self.emit("KX " + name, 0)
                return
        raise CompileError(f"cannot compile {ast.dump(node)}")

    def static(self, node: ast.expr, frame: Frame) -> Optional[bool]:
        """The truth of a test that is known when compiling, or None."""
        if isinstance(node, ast.Compare) and len(node.ops) == 1:
            a = self.static_value(node.left, frame)
            b = self.static_value(node.comparators[0], frame)
            if a is None or b is None:
                return None
            ops = {
                ast.Lt: a < b, ast.Eq: a == b, ast.Gt: a > b,
                ast.LtE: a <= b, ast.GtE: a >= b, ast.NotEq: a != b,
            }
            return ops[type(node.ops[0])]
        return None

    def static_value(self, node: ast.expr, frame: Frame) -> Optional[float]:
        if isinstance(node, ast.Name):
            p = frame.places.get(node.id)
            if isinstance(p, float):
                return p
        return self.constant(node)

    def zero_test(self, node: ast.expr, frame: Frame) -> Optional[Tuple[ast.expr, bool]]:
        """For a test v == 0.0 or v != 0.0, v and whether it is ==. JZ
        tests v itself: a zero of either sign, and no NaN, as CMP 2."""
        if not isinstance(node, ast.Compare) or len(node.ops) != 1:
            return None
        if not isinstance(node.ops[0], (ast.Eq, ast.NotEq)):
            return None
        left, right = node.left, node.comparators[0]
        a, b = self.static_value(left, frame), self.static_value(right, frame)
        if a is None and b is not None and b == 0.0:
            return left, isinstance(node.ops[0], ast.Eq)
        if b is None and a is not None and a == 0.0:
            return right, isinstance(node.ops[0], ast.Eq)
        return None

    def test(self, node: ast.expr, frame: Frame, false: str) -> None:
        """Goes on if node holds, and jumps to false if not."""
        if isinstance(node, ast.BoolOp) and isinstance(node.op, ast.And):
            for v in node.values:
                self.test(v, frame, false)
            return
        if isinstance(node, ast.BoolOp) and isinstance(node.op, ast.Or):
            true = self.label()
            for v in node.values[:-1]:
                nxt = self.label()
                self.test(v, frame, nxt)
                self.jump(true)
                self.place(nxt)
            self.test(node.values[-1], frame, false)
            self.place(true)
            return
        if isinstance(node, ast.UnaryOp) and isinstance(node.op, ast.Not):
            true = self.label()
            self.test(node.operand, frame, true)
            self.jump(false)
            self.place(true)
            return
        zero = self.zero_test(node, frame)
        if zero is not None:
            self.expr(zero[0], frame)
            if zero[1]:
                true = self.label()
                self.emit("JZ " + true, -1)
                self.jump(false)
                self.place(true)
            else:
                self.emit("JZ " + false, -1)
            return
        self.expr(node, frame)
        self.emit("JZ " + false, -1)

    # Statements.

    def put(self, slot: int) -> None:
        """Pops X into slot."""
        self.emit(f"PUT {self.depth - 2 - slot}", -1)

    def slot(self, frame: Frame, name: str) -> int:
        p = frame.places.get(name)
        if not isinstance(p, int):
            raise CompileError(f"{name} has no slot")
        return p

    def body(self, stmts: Sequence[ast.stmt], frame: Frame) -> None:
        for s in stmts:
            self.statement(s, frame)
            if stmts is frame.stmts and self.reachable:
                self.trim(s, frame)

    def trim(self, node: ast.stmt, frame: Frame) -> None:
        """Drops the slots on top of the frame whose variables no
        statement after node, of the function's own body, mentions."""
        rest = frame.stmts[[id(s) for s in frame.stmts].index(id(node)) + 1:]
        mentioned = {sub.id for s in rest for sub in ast.walk(s) if isinstance(sub, ast.Name)}
        drop = 0
        while True:
            slot = self.depth - 1 - drop
            names = [n for n, p in frame.places.items() if p == slot and isinstance(p, int)]
            if slot < frame.base or not names or any(n in mentioned for n in names):
                break
            drop += 1
            for n in names:
                del frame.places[n]
        if drop:
            self.emit(f"DROP {drop}", -drop)

    def leave(self, frame: Frame) -> None:
        """Drops the frame of the function, and jumps past it."""
        extra = self.depth - frame.exit_base
        if extra > 0:
            self.emit(f"DROP {extra}", -extra)
        self.jump(frame.exit_end)

    def statement(self, node: ast.stmt, frame: Frame) -> None:
        if not self.reachable:
            return
        if isinstance(node, ast.Expr) and isinstance(node.value, ast.Constant):
            return
        if isinstance(node, ast.Expr) and isinstance(node.value, ast.Call):
            call = node.value
            if isinstance(call.func, ast.Name) and call.func.id == "pole":
                self.emit("POLE", 0)
                return
        if isinstance(node, ast.Assign) and len(node.targets) == 1:
            target = node.targets[0]
            value_node = node.value
            names = [target] if isinstance(target, ast.Name) else target.elts if isinstance(target, ast.Tuple) else []
            if isinstance(target, ast.Tuple) and isinstance(value_node, ast.Tuple):
                # a, b = b, a of the two variables on top: SWAP.
                to = [e.id for e in names if isinstance(e, ast.Name)]
                of = [e.id for e in value_node.elts if isinstance(e, ast.Name)]
                if len(names) != 2 or len(value_node.elts) != 2 or len(to) != 2 or to != of[::-1]:
                    raise CompileError("a tuple that is not an exchange of two variables")
                if sorted(self.slot(frame, n) for n in to) != [self.depth - 2, self.depth - 1]:
                    raise CompileError("an exchange of two variables that are not on top")
                self.emit("SWAP", 0)
                return
            new = [e.id for e in names if isinstance(e, ast.Name) and e.id in frame.later and e.id not in frame.places]
            reused: Dict[str, str] = {}
            if self.is_xmul(value_node) and len(names) == 2 and len(new) == 2:
                # Both results are new: they stay where XMUL pushes them.
                assert isinstance(value_node, ast.Call)
                self.pair(value_node.args[0], value_node.args[1], frame)
                self.emit("XMUL", 0)
                frame.places[new[0]] = self.depth - 2
                frame.places[new[1]] = self.depth - 1
                return
            for name in new:
                # The slot of a variable that is dead after this
                # statement, which the statement may still read.
                found = frame.dead(node, [e.id for e in names if isinstance(e, ast.Name)] + list(reused.values()))
                if found is not None:
                    frame.places[name] = found[0]
                    reused[name] = found[1]
            self.assign(node, [n for n in new if n not in reused], frame)
            for name in reused.values():
                del frame.places[name]
            return
        if isinstance(node, ast.If):
            known = self.static(node.test, frame)
            if known is not None:
                self.body(node.body if known else node.orelse, frame)
                return
            other = self.label()
            end = self.label()
            zero = self.zero_test(node.test, frame)
            first, second = node.body, node.orelse
            if zero is not None and zero[1]:
                # v == 0.0: JZ jumps to the body, and the else part
                # comes first.
                self.expr(zero[0], frame)
                self.emit("JZ " + other, -1)
                first, second = node.orelse, node.body
            else:
                self.test(node.test, frame, other)
            depth = self.depth
            self.body(first, frame)
            after, reach = self.depth, self.reachable
            self.jump(end)
            self.place(other)
            self.depth = depth
            self.body(second, frame)
            if reach and self.reachable and after != self.depth:
                raise CompileError("the branches end at different depths")
            if reach and not self.reachable:
                self.depth = after
            reach = reach or self.reachable
            self.place(end)
            self.reachable = reach
            return
        if isinstance(node, ast.Return) and node.value is not None:
            v = node.value
            if isinstance(v, ast.Call) and isinstance(v.func, ast.Name) and v.func.id in self.defs:
                # A tail call: its results go to this function's.
                self.call(v, frame, frame.results, tail=True)
                if self.reachable:
                    self.leave(frame)
                return
            values = v.elts if isinstance(v, ast.Tuple) else [v]
            if len(values) != len(frame.results):
                raise CompileError("a return of the wrong number of values")
            for e in values:
                self.expr(e, frame)
            for slot in reversed(frame.results):
                self.put(slot)
            self.leave(frame)
            return
        raise CompileError(f"cannot compile {ast.dump(node)}")

    def assign(self, node: ast.Assign, new: List[str], frame: Frame) -> None:
        """An assignment, which gives the names of new a slot on top."""
        target = node.targets[0]
        value_node = node.value
        names = [target] if isinstance(target, ast.Name) else target.elts if isinstance(target, ast.Tuple) else []
        if isinstance(target, ast.Name) and new and not self.is_call(value_node):
            # The value stays where it is pushed, as the new slot.
            self.expr(value_node, frame)
            frame.places[target.id] = self.depth - 1
            return
        for name in new:
            self.emit("DUP" if self.depth > 0 else "K nan", 1)
            frame.places[name] = self.depth - 1
        slots = [self.slot(frame, e.id) for e in names if isinstance(e, ast.Name)]
        if (
            isinstance(value_node, ast.Call)
            and isinstance(value_node.func, ast.Name)
            and value_node.func.id == "xmul"
            and len(value_node.args) == 2
            and len(slots) == 2
        ):
            # The product and its error, the command XMUL.
            self.pair(value_node.args[0], value_node.args[1], frame)
            self.emit("XMUL", 0)
            self.put(slots[1])
            self.put(slots[0])
            return
        if self.is_call(value_node):
            assert isinstance(value_node, ast.Call)
            self.call(value_node, frame, slots)
            return
        if len(slots) == 1:
            if slots[0] == self.depth - 1 and isinstance(target, ast.Name):
                # v = op(v) of the value on top: the command alone.
                v = value_node
                if (
                    isinstance(v, ast.Call) and isinstance(v.func, ast.Name) and v.func.id in COMMAND_CALLS
                    and COMMAND_CALLS[v.func.id][1] == 1 and len(v.args) == 1
                    and isinstance(v.args[0], ast.Name) and v.args[0].id == target.id
                ):
                    self.emit(COMMAND_CALLS[v.func.id][0], 0)
                    return
                if (
                    isinstance(v, ast.UnaryOp) and isinstance(v.op, ast.USub)
                    and isinstance(v.operand, ast.Name) and v.operand.id == target.id
                ):
                    self.emit("NEG", 0)
                    return
            self.expr(value_node, frame)
            self.put(slots[0])
            return
        raise CompileError(f"cannot compile {ast.dump(node)}")

    @staticmethod
    def is_xmul(node: ast.expr) -> bool:
        return (
            isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id == "xmul"
            and len(node.args) == 2
        )

    def is_call(self, node: ast.expr) -> bool:
        """Whether node is a call of a function of the program."""
        return isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id in self.defs

    def call(self, node: ast.Call, frame: Frame, targets: Optional[List[int]], tail: bool = False) -> None:
        """Inlines a function of the program. Its results go to the
        slots of targets, or, if None, its one result to the top. In a
        tail call the caller's variables are dead, so a parameter may
        take the slot of its argument even if the callee writes it."""
        assert isinstance(node.func, ast.Name)
        fn = self.defs[node.func.id]
        params = [a.arg for a in fn.args.args]
        if len(params) != len(node.args):
            raise CompileError(f"{fn.name} takes {len(params)}")
        if targets is None:
            self.emit("DUP" if self.depth > 0 else "K nan", 1)
            targets = [self.depth - 1]
        base = self.depth
        written = assigned(fn.body)
        places: Dict[str, Place] = {}
        for name, arg in zip(params, node.args):
            c = self.static_value(arg, frame)
            if c is not None and name not in written:
                places[name] = c
            elif (
                isinstance(arg, ast.Name)
                and (tail or name not in written)
                and isinstance(frame.places.get(arg.id), int)
                and frame.places[arg.id] not in places.values()
            ):
                places[name] = frame.places[arg.id]
            else:
                self.expr(arg, frame)
                places[name] = self.depth - 1
        later = late(fn.body)
        free: List[int] = []
        if tail:
            # The caller's variables are dead, so its slots that no
            # parameter took are free: the callee's variables take them.
            taken = [v for v in places.values() if isinstance(v, int)]
            free = [slot for slot in range(frame.base, base) if slot not in taken]
        for name in written:
            if name not in places and name not in later:
                if free:
                    places[name] = free.pop(0)
                else:
                    self.emit("DUP", 1)
                    places[name] = self.depth - 1
        # The rest stay in the frame as the slots of no variable, which
        # a later variable of the callee may take.
        for slot in free:
            places[f"(free {slot})"] = slot
        end = self.label()
        if tail:
            # Its returns leave the caller too, and its frame is the
            # caller's.
            self.body(fn.body, Frame(places, targets, end, frame.base, later, fn.body, frame.exit_base, frame.exit_end))
            if self.reachable:
                raise CompileError(f"{fn.name} can end without a return")
            self.depth = base
            return
        self.body(fn.body, Frame(places, targets, end, base, later, fn.body))
        if self.reachable:
            raise CompileError(f"{fn.name} can end without a return")
        self.place(end)
        self.depth = base


def tidy(steps: List[str], depths: List[int]) -> Tuple[List[str], List[int]]:
    """The steps with their jumps tidied, and the depth before each: a
    jump to a JMP goes where that goes, the steps that nothing reaches
    are left out, and so are a JMP to the step after it and the labels
    that nothing jumps to. It repeats until nothing changes."""
    steps, depths = list(steps), list(depths)

    def target(label: str) -> int:
        """The index of the step at label, past the labels there."""
        i = steps.index(label + ":")
        while i < len(steps) and steps[i].endswith(":"):
            i += 1
        return i

    while True:
        before = list(steps)
        # A jump to a JMP, but for a loop of them.
        for i, s in enumerate(steps):
            parts = s.split()
            if parts[0] not in ("JMP", "JZ"):
                continue
            label = parts[1]
            seen = {label}
            while True:
                t = target(label)
                if t == len(steps) or not steps[t].startswith("JMP ") or steps[t].split()[1] in seen:
                    break
                label = steps[t].split()[1]
                seen.add(label)
            steps[i] = f"{parts[0]} {label}"
        # The steps after a JMP, up to a label that a jump names.
        used = {s.split()[1] for s in steps if s.split()[0] in ("JMP", "JZ")}
        keep: List[int] = []
        live = True
        for i, s in enumerate(steps):
            if s.endswith(":"):
                if s[:-1] in used:
                    live = True
                    keep.append(i)
            elif live:
                keep.append(i)
                live = not s.startswith("JMP ")
        steps = [steps[i] for i in keep]
        depths = [depths[i] for i in keep]
        # A JMP to the step after it.
        keep = []
        for i, s in enumerate(steps):
            j = i + 1
            while j < len(steps) and steps[j].endswith(":"):
                j += 1
            if not s.startswith("JMP ") or s.split()[1] + ":" not in steps[i + 1:j]:
                keep.append(i)
        steps = [steps[i] for i in keep]
        depths = [depths[i] for i in keep]
        if steps == before:
            return steps, depths


def compile_program(name: str, compiler: Optional[Compiler] = None) -> List[str]:
    """The steps of the function name of §11.3. A first pass, with no
    limit, finds the most values that the frame holds. The pass that
    counts may push operands in their order, a value more, where that
    saves a SWAP, up to a limit: the largest with which the frame holds
    no more than in the first pass, so that k of §11.3 is the least
    that the program needs."""
    c = compiler or Compiler(SOURCE)
    first = Compiler(SOURCE)
    compile_pass(name, first)
    limit = first.most
    while True:
        trial = Compiler(SOURCE)
        trial.limit = limit
        compile_pass(name, trial)
        if trial.most <= first.most:
            break
        limit -= 1
    c.limit = limit
    compile_pass(name, c)
    c.steps, c.depths = tidy(c.steps, c.depths)
    return c.steps


def compile_pass(name: str, c: Compiler) -> None:
    """One pass of the compiler: the steps of the function name of
    §11.3, with its operands in the first slots of the frame: Y and X,
    or X. The steps end with the result in the place of the deepest
    operand, and nothing above it."""
    fn = c.defs[name]
    params = [a.arg for a in fn.args.args]
    c.depth = len(params)
    c.most = c.depth
    written = assigned(fn.body)
    later = late(fn.body)
    places: Dict[str, Place] = {p: i for i, p in enumerate(params)}
    for v in written:
        if v in places or v in later:
            continue
        c.emit("DUP", 1)
        places[v] = c.depth - 1
    end = c.label()
    c.body(fn.body, Frame(places, [0], end, 1, later, fn.body))
    if c.reachable:
        raise CompileError(f"{name} can end without a return")
    c.place(end)


def constants_used(steps: List[str], compiler: Compiler) -> Dict[str, int]:
    out: Dict[str, int] = {}
    for s in steps:
        if s.startswith("K "):
            out[s[2:]] = compiler.constants[s[2:]]
        elif s.startswith("KX "):
            # The whole table, in order, so that its entries follow
            # each other in the table of constants.
            for i, b in enumerate(TABLES[s[3:]]):
                out[f"{s[3:]}[{i}]"] = b
    return out


class Program:
    """A function's steps, with its labels resolved and its constants."""

    def __init__(self, name: str) -> None:
        c = Compiler(SOURCE)
        self.name = name
        self.steps = compile_program(name, c)
        self.constants = constants_used(self.steps, c)
        # The most values the frame holds: the k of §11.3, with the operands.
        self.most = c.most
        self.code: List[str] = []
        self.depths: List[int] = []
        self.targets: Dict[str, int] = {}
        for s, d in zip(self.steps, c.depths):
            if s.endswith(":"):
                self.targets[s[:-1]] = len(self.code)
            else:
                self.code.append(s)
                self.depths.append(d)


PROGRAMS: Dict[str, Program] = {name: Program(name) for name in FUNCTIONS}


def listing() -> str:
    """The steps of every function, and the constants they use."""
    lines = []
    for name, prog in PROGRAMS.items():
        num, pops = FUNCTIONS[name]
        lines.append(f"{name} 0x{num:02X} pops {pops}, {len(prog.code)} steps")
        lines.extend("  " + s if not s.endswith(":") else s for s in prog.steps)
    used: Dict[str, int] = {}
    for prog in PROGRAMS.values():
        used.update(prog.constants)
    lines.append("constants")
    lines.extend(f"  {n} {b:016X}" for n, b in used.items())
    return "\n".join(lines) + "\n"


def constant_names() -> Tuple[List[str], Dict[str, int]]:
    """The names of the constants of every program, in the order they are
    first used, and their bits. The tables come first, each from a
    multiple of 64, so that src/fpu.vhd indexes one with the 6 bits of
    KX in the low bits of the address, with no sum."""
    names: List[str] = []
    used: Dict[str, int] = {}
    for t, entries in TABLES.items():
        assert len(names) % 64 == 0 and len(entries) <= 64, f"table {t} at {len(names)}"
        names.extend(f"{t}[{i}]" for i in range(len(entries)))
        used.update({f"{t}[{i}]": b for i, b in enumerate(entries)})
    for prog in PROGRAMS.values():
        names.extend(n for n in prog.constants if n not in names)
        used.update(prog.constants)
    return names, used


def zig() -> str:
    """src/fpu_seq.zig: the steps of each function, and the constants, as
    the emulator runs them. A step is an operation and a number: the
    command word for a command, the index of the constant for K, n for
    PUT, the index of the step for JZ and JMP, and the index of the
    table's first entry for KX."""
    names, used = constant_names()
    out = [
        "// The sequences of the FPU's functions, DEVICES.md §11.3. Written by",
        "// test/fpu_seq.py --zig from its programs; make test checks that it is",
        "// current. Do not edit.",
        "//",
        "// The programs follow C code of fdlibm, FreeBSD, and musl, whose notices",
        "// are in the header of test/fpu_seq.py.",
        "",
        "pub const Op = enum { cmd, k, put, jz, jmp, pole, kx };",
        "pub const Step = struct { op: Op, n: u32 };",
        "pub const Program = struct { num: u8, pops: u2, steps: []const Step };",
        "",
        "pub const constants = [_]u64{",
    ]
    out.extend(f"    0x{used[n]:016X}, // {n}" for n in names)
    out.append("};")
    from fpu_model import NUMBERS  # here, as the model imports this module

    for name, prog in PROGRAMS.items():
        out.append("")
        out.append(f"const {name.lower()}_steps = [_]Step{{")
        for step in prog.code:
            parts = step.split()
            if parts[0] == "K":
                out.append(f"    .{{ .op = .k, .n = {names.index(parts[1])} }}, // {parts[1]}")
            elif parts[0] == "KX":
                out.append(f"    .{{ .op = .kx, .n = {names.index(parts[1] + '[0]')} }}, // {parts[1]}")
            elif parts[0] == "PUT":
                out.append(f"    .{{ .op = .put, .n = {parts[1]} }},")
            elif parts[0] in ("JZ", "JMP"):
                out.append(f"    .{{ .op = .{parts[0].lower()}, .n = {prog.targets[parts[1]]} }},")
            elif parts[0] == "POLE":
                out.append("    .{ .op = .pole, .n = 0 },")
            else:
                n = int(parts[1]) if len(parts) > 1 else 0
                out.append(f"    .{{ .op = .cmd, .n = 0x{NUMBERS[parts[0]] | n << 8:04X} }}, // {step}")
        out.append("};")
    out.append("")
    out.append("pub const programs = [_]Program{")
    for name in PROGRAMS:
        num, pops = FUNCTIONS[name]
        out.append(f"    .{{ .num = 0x{num:02X}, .pops = {pops}, .steps = &{name.lower()}_steps }},")
    out.append("};")
    return "\n".join(out) + "\n"


# The operations of a step in src/fpu_seq_pkg.vhd, bits 19..17.
VHDL_OPS = {"cmd": 0, "K": 1, "PUT": 2, "JZ": 3, "JMP": 4, "POLE": 5, "END": 6, "KX": 7}

# The commands that the arithmetic unit of src/fpu.vhd computes from
# their operands as they are, each with how many it pops. A step of one
# has bit 13 set, and bit 12 for two operands, and src/fpu.vhd starts the
# unit for it at once. An address of a step uses those bits too, so they
# add one bit to the width of the ROM.
VHDL_UNIT = {
    "ADD": 2, "SUB": 2, "MUL": 2, "DIV": 2, "XMUL": 2, "SQRT": 1, "TRUNC": 1, "NEAREST": 1,
    "ITOF": 1, "GETEXP": 1, "GETMANT": 1,
}


def vhdl(rotate: int = 0) -> str:
    """hdl/src/fpu_seq_pkg.vhd: the steps of every function in one ROM,
    each program followed by END, and the constants, as src/fpu.vhd runs
    them. A step is its operation in bits 19..17 and a number in bits
    16..0: the command word for a command, the index of the constant for
    K, n for PUT, the address of the step for JZ and JMP, and the index
    of the table's first entry for KX. A command's n is below 16, and
    bits 13 and 12 are those of VHDL_UNIT. The table of constants has a power
    of two of entries, so that the low bits of any step index it. rotate
    moves the first that many programs to the end of the ROM, which
    changes the addresses and nothing that the FPU does: the variants of
    make timing-spread UNIT=fpu."""
    from fpu_model import NUMBERS  # here, as the model imports this module

    names, used = constant_names()
    kbits = max(1, (len(names) - 1).bit_length())
    bases: Dict[str, int] = {}
    steps: List[str] = []
    base = 0
    order = list(PROGRAMS.items())
    k = rotate % len(order)
    for name, prog in order[k:] + order[:k]:
        bases[name] = base
        num, _ = FUNCTIONS[name]
        for i, step in enumerate(prog.code):
            parts = step.split()
            if parts[0] == "K":
                op, n = "K", names.index(parts[1])
            elif parts[0] == "KX":
                op, n = "KX", names.index(parts[1] + "[0]")
            elif parts[0] == "PUT":
                op, n = "PUT", int(parts[1])
            elif parts[0] in ("JZ", "JMP"):
                op, n = parts[0], base + prog.targets[parts[1]]
            elif parts[0] == "POLE":
                op, n = "POLE", 0
            else:
                arg = int(parts[1]) if len(parts) > 1 else 0
                if arg >= 16:
                    raise CompileError(f"{name}: {step} has an n of 16 or more")
                unit = {0: 0, 1: 2, 2: 3}[VHDL_UNIT.get(parts[0], 0)]
                op, n = "cmd", NUMBERS[parts[0]] | arg << 8 | unit << 12
            head = f"-- {name} 0x{num:02X}" if i == 0 else ""
            if head:
                steps.append(head)
            steps.append(f'X"{VHDL_OPS[op] << 17 | n:05X}", -- {base + i}: {step}')
        steps.append(f'X"{VHDL_OPS["END"] << 17:05X}", -- {base + len(prog.code)}: END')
        base += len(prog.code) + 1
    steps[-1] = steps[-1].replace(",", " ", 1)
    count = base
    out = [
        "-- The sequences of the FPU's functions, DEVICES.md §11.3, for",
        "-- src/fpu.vhd. Written by emulator/test/fpu_seq.py --vhdl from its",
        "-- programs; make test checks that it is current. Do not edit.",
        "--",
        "-- The programs follow C code of fdlibm, FreeBSD, and musl, whose",
        "-- notices are in the header of emulator/test/fpu_seq.py.",
        "--",
        "-- A step is its operation in bits 19..17 and a number in bits 16..0:",
        "-- the command word for a command, the index of the constant for K,",
        "-- n for PUT, the address of the step for JZ and JMP, and the index",
        "-- of the table's first entry for KX. END ends the program. The table",
        "-- of constants has 2^C_SEQ_KBITS entries, so that the low bits of",
        "-- any step index it. A command's n is in bits 11..8. Bit 13 is set",
        "-- for a command that the arithmetic unit computes from its operands",
        "-- as they are, and bit 12 if it has two: src/fpu.vhd starts the",
        "-- unit for such a step at once.",
        "",
        "library ieee;",
        "   use ieee.std_logic_1164.all;",
        "",
        "package fpu_seq_pkg is",
        "",
    ]
    for op, v in VHDL_OPS.items():
        out.append(f'   constant C_SEQ_{op.upper():<4} : std_logic_vector(2 downto 0) := "{v:03b}";')
    out += [
        "",
        f"   constant C_SEQ_KBITS : natural := {kbits};",
        "",
        "   type t_seq_steps is array (natural range <>) of std_logic_vector(19 downto 0);",
        "   type t_seq_consts is array (natural range <>) of std_logic_vector(63 downto 0);",
        "",
        f"   constant C_SEQ_CONSTS : t_seq_consts(0 to {2 ** kbits - 1}) := (",
    ]
    rows = [f'X"{used[n]:016X}", -- {i}: {n}' for i, n in enumerate(names)]
    rows += [f'X"{0:016X}", -- {i}: unused' for i in range(len(names), 2**kbits)]
    rows[-1] = rows[-1].replace(",", " ", 1)
    out.extend("      " + r for r in rows)
    out += ["   );", "", f"   constant C_SEQ_STEPS : t_seq_steps(0 to {count - 1}) := ("]
    out.extend("      " + s for s in steps)
    out += [
        "   );",
        "",
        "   -- The operands a function pops, 1 or 2, or 0 for a number that is",
        "   -- not a function, and the address of its first step.",
        "   function seq_pops (num : std_logic_vector(7 downto 0)) return natural;",
        "",
        "   function seq_base (num : std_logic_vector(7 downto 0)) return natural;",
        "",
        "end package fpu_seq_pkg;",
        "",
        "package body fpu_seq_pkg is",
        "",
        "   function seq_pops (num : std_logic_vector(7 downto 0)) return natural is",
        "   begin",
        "      case num is",
    ]
    for name, (num, pops) in FUNCTIONS.items():
        out.append(f'         when X"{num:02X}" => return {pops}; -- {name}')
    out += [
        "         when others => return 0;",
        "      end case;",
        "   end function seq_pops;",
        "",
        "   function seq_base (num : std_logic_vector(7 downto 0)) return natural is",
        "   begin",
        "      case num is",
    ]
    for name, (num, _) in FUNCTIONS.items():
        out.append(f'         when X"{num:02X}" => return {bases[name]}; -- {name}')
    out += [
        "         when others => return 0;",
        "      end case;",
        "   end function seq_base;",
        "",
        "end package body fpu_seq_pkg;",
    ]
    return "\n".join(out) + "\n"


if __name__ == "__main__":
    import sys

    if sys.argv[1:] == ["--zig"]:
        print(zig(), end="")
    elif sys.argv[1:] == ["--vhdl"]:
        print(vhdl(), end="")
    elif sys.argv[1:2] == ["--vhdl"] and sys.argv[2:3] == ["--rotate"] and len(sys.argv) == 4:
        print(vhdl(int(sys.argv[3])), end="")
    else:
        print(listing(), end="")
