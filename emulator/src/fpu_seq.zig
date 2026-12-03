// The sequences of the FPU's functions, DEVICES.md §11.3. Written by
// test/fpu_seq.py --zig from its programs; make test checks that it is
// current. Do not edit.
//
// The programs follow C code of fdlibm, FreeBSD, and musl, whose notices
// are in the header of test/fpu_seq.py.

pub const Op = enum { cmd, k, put, jz, jmp, pole, kx };
pub const Step = struct { op: Op, n: u32 };
pub const Program = struct { num: u8, pops: u2, steps: []const Step };

pub const constants = [_]u64{
    0x0000000000000000, // ipio2[0]
    0x0000000000000000, // ipio2[1]
    0x41645F3060000000, // ipio2[2]
    0x415B939100000000, // ipio2[3]
    0x413529FC00000000, // ipio2[4]
    0x4143ABE880000000, // ipio2[5]
    0x416EA69BA0000000, // ipio2[6]
    0x41681B6C40000000, // ipio2[7]
    0x4162B32780000000, // ipio2[8]
    0x4150E41040000000, // ipio2[9]
    0x416FCA2C60000000, // ipio2[10]
    0x41657BD760000000, // ipio2[11]
    0x4168AC36E0000000, // ipio2[12]
    0x4142371D00000000, // ipio2[13]
    0x4150937480000000, // ipio2[14]
    0x416C00C920000000, // ipio2[15]
    0x4147750480000000, // ipio2[16]
    0x416A324380000000, // ipio2[17]
    0x416FC3BD60000000, // ipio2[18]
    0x413CB12900000000, // ipio2[19]
    0x4164E7DD00000000, // ipio2[20]
    0x416046BEA0000000, // ipio2[21]
    0x41475DA200000000, // ipio2[22]
    0x41609D3380000000, // ipio2[23]
    0x415C09AD00000000, // ipio2[24]
    0x4157DF9040000000, // ipio2[25]
    0x414CC8EB00000000, // ipio2[26]
    0x414CC1A980000000, // ipio2[27]
    0x414CFA4E00000000, // ipio2[28]
    0x41608BF160000000, // ipio2[29]
    0x4167BF2500000000, // ipio2[30]
    0x414D8FFC00000000, // ipio2[31]
    0x4162FFFBC0000000, // ipio2[32]
    0x4116603C00000000, // ipio2[33]
    0x416DE5E220000000, // ipio2[34]
    0x41616B4140000000, // ipio2[35]
    0x415B47DB40000000, // ipio2[36]
    0x414B3F6780000000, // ipio2[37]
    0x4143E58480000000, // ipio2[38]
    0x4166E9E8C0000000, // ipio2[39]
    0x414FB34F00000000, // ipio2[40]
    0x4157FA8B40000000, // ipio2[41]
    0x415D49EE80000000, // ipio2[42]
    0x4168FD7CA0000000, // ipio2[43]
    0x416E2F67A0000000, // ipio2[44]
    0x411CE7DC00000000, // ipio2[45]
    0x41614A5240000000, // ipio2[46]
    0x416D4D7F60000000, // ipio2[47]
    0x4157EC47C0000000, // ipio2[48]
    0x4161ABA100000000, // ipio2[49]
    0x415580CC00000000, // ipio2[50]
    0x3FE921FC00000000, // H3FE921FC
    0x3E50000000000000, // H3E500000
    0x3DE5D93A5ACFD57C, // S6
    0xBE5AE5E68A2B9CEB, // S5
    0x3EC71DE357B1FE7D, // S4
    0xBF2A01A019C161D5, // S3
    0x3F8111111110F8A6, // S2
    0xBFC5555555555549, // S1
    0x413921FB00000000, // H413921FB
    0x7FF0000000000000, // H7FF00000
    0x7FF8000000000000, // nan
    0x4037000000000000, // 23.0
    0x4170000000000000, // 16777216.0
    0x4008000000000000, // 3.0
    0x4038000000000000, // 24.0
    0x0000000000000000, // 0.0
    0x4330000000000000, // 4503599627370496.0
    0x4022000000000000, // 9.0
    0x4020000000000000, // 8.0
    0x401C000000000000, // 7.0
    0x3E70000000000000, // 5.960464477539063e-08
    0x4018000000000000, // 6.0
    0x4014000000000000, // 5.0
    0x4010000000000000, // 4.0
    0x4000000000000000, // 2.0
    0x3FF0000000000000, // 1.0
    0x3FC0000000000000, // 0.125
    0x3FE0000000000000, // 0.5
    0x42F0000000000000, // 281474976710656.0
    0x3CF0000000000000, // 3.552713678800501e-15
    0x4065000000000000, // 168.0
    0x405E000000000000, // 120.0
    0x4052000000000000, // 72.0
    0x3FF921FB54442D18, // pio2_hi
    0x3C91A62633145C07, // pio2_lo
    0xBDA8FAE9BE8838D4, // C6
    0x3E21EE9EBDB4B1C4, // C5
    0xBE927E4F809C52AD, // C4
    0x3EFA01A019CB1590, // C3
    0xBF56C16C16C15177, // C2
    0x3FA555555555554C, // C1
    0x400F6A7B00000000, // H400F6A7B
    0x3FF921FB00000000, // H3FF921FB
    0x3FF921FC00000000, // H3FF921FC
    0x400921FB00000000, // H400921FB
    0x400921FC00000000, // H400921FC
    0x4002D97D00000000, // H4002D97D
    0x3FF921FB54400000, // pio2_1
    0x3DD0B4611A626331, // pio2_1t
    0x400921FB54400000, // 3.1415926534682512
    0x3DE0B4611A626331, // 1.2154201013012384e-10
    0x401C463C00000000, // H401C463C
    0x4015FDBD00000000, // H4015FDBD
    0x4012D97C00000000, // H4012D97C
    0x4012D97D00000000, // H4012D97D
    0x4012D97C7F300000, // 4.712388980202377
    0x3DE90E91A79394CA, // 1.8231301519518578e-10
    0x401921FB00000000, // H401921FB
    0x401921FC00000000, // H401921FC
    0x401921FB54400000, // 6.2831853069365025
    0x3DF0B4611A626331, // 2.430840202602477e-10
    0x3FE45F306DC9C883, // invpio2
    0xBFE921FB54442D18, // -pio4
    0x3FE921FB54442D18, // pio4
    0x4030000000000000, // 16.0
    0x3DD0B4611A600000, // pio2_2
    0x3BA3198A2E037073, // pio2_2t
    0x4048800000000000, // 49.0
    0x3BA3198A2E000000, // pio2_3
    0x397B839A252049C1, // pio2_3t
    0x3E46A09E00000000, // H3E46A09E
    0x3E40000000000000, // H3E400000
    0x3FE5942800000000, // H3FE59428
    0x3C81A62633145C07, // pio4lo
    0xBEF375CBDB605373, // T11
    0x3F147E88A03792A6, // T9
    0x3F4344D8F2F26501, // T7
    0x3F6D6D22C9560328, // T5
    0x3F9664F48406D637, // T3
    0x3FC111111110FE7A, // T1
    0x3EFB2A7074BF7AD4, // T12
    0x3F12B80F32F0A7E9, // T10
    0x3F3026F71A8D1068, // T8
    0x3F57DBC8FEE08315, // T6
    0x3F8226E3E96E8493, // T4
    0x3FABA1BA1BB341FE, // T2
    0x3FD5555555555563, // T0
    0xBFF0000000000000, // -1.0
    0x3870000000000000, // tiny
    0x0010000000000000, // H00100000
    0x3F023DE10DFDF709, // pS5
    0x3F49EFE07501B288, // pS4
    0xBFA48228B5688F3B, // pS3
    0x3FC9C1550E884455, // pS2
    0xBFD4D61203EB6F7D, // pS1
    0x3FC5555555555555, // pS0
    0x3FB3B8C5B12E9282, // qS4
    0xBFE6066C1B8D0159, // qS3
    0x40002AE59C598AC8, // qS2
    0xC0033A271C8A2D4B, // qS1
    0x3FEF333300000000, // H3FEF3333
    0x400921FB54442D18, // pi
    0x3C60000100000000, // H3C600001
    0x4410000000000000, // H44100000
    0xBFF921FB54442D18, // -pio2_hi+tiny
    0x3FDC000000000000, // H3FDC0000
    0x3FF3000000000000, // H3FF30000
    0x3FE6000000000000, // H3FE60000
    0x3FDDAC670561BB4F, // atanhi0
    0x3C7A2B7F222F65E2, // atanlo0
    0x4003800000000000, // H40038000
    0x3FEF730BD281F69B, // atanhi2
    0x3C7007887AF0CBBD, // atanlo2
    0x3FF8000000000000, // 1.5
    0x3F90AD3AE322DA11, // aT10
    0x3FA97B4B24760DEB, // aT8
    0x3FB10D66A0D03D51, // aT6
    0x3FB745CDC54C206E, // aT4
    0x3FC24924920083FF, // aT2
    0x3FD555555555550D, // aT0
    0xBFA2B4442C6A6C2F, // aT9
    0xBFADDE2D52DEFD9A, // aT7
    0xBFB3B0F2AF749A6D, // aT5
    0xBFBC71C6FE231671, // aT3
    0xBFC999999998EBC4, // aT1
    0xC00921FB54442D18, // -pi
    0xBFF921FB54442D18, // -pi/2
    0xC002D97C7F3321D2, // -3*pi/4
    0x4002D97C7F3321D2, // 3*pi/4
    0xBFE921FB54442D18, // -pi/4
    0x8000000000000000, // -0.0
    0x4390000000000000, // 2.8823037615171174e+17
    0x3CA1A62633145C07, // pi_lo
    0xFFF0000000000000, // -H7FF00000
    0x3FF6A09C00000000, // 1.4142112731933594
    0x3FEFFFFE00000000, // H3FEFFFFE
    0x3FF0000100000000, // H3FF00001
    0x3FE62E42FEE00000, // ln2_hi
    0x3DEA39EF35793C76, // ln2_lo
    0x3FD5555555555555, // 0.3333333333333333
    0x3FC39A09D078C69F, // Lg6
    0x3FCC71C51D8E78AF, // Lg4
    0x3FD999999997FA04, // Lg2
    0x3FC2F112DF3E5244, // Lg7
    0x3FC7466496CB03DE, // Lg5
    0x3FD2492494229359, // Lg3
    0x3FE5555555555593, // Lg1
    0x3FF6147A00000000, // H3FF6147A
    0x3FE6B85200000000, // H3FE6B852
    0x3FF7154765200000, // ivln2hi
    0x3DE705FC2EEFA200, // ivln2lo
    0x3FF6A09E00000000, // 1.4142131805419922
    0x3FDBCB7B15200000, // ivln10hi
    0x3FD34413509F6000, // log10_2hi
    0x3D59FEF311F12B36, // log10_2lo
    0x3DBB9438CA9AADD5, // ivln10lo
    0x40862E4200000000, // H40862E42
    0x40862E42FEFA39EF, // o_threshold
    0xC0874910D52D3051, // u_threshold
    0x3FD62E4300000000, // H3FD62E43
    0x3FF0A2B200000000, // H3FF0A2B2
    0xBDEA39EF35793C76, // -ln2_lo
    0x3FF71547652B82FE, // invln2
    0x3E30000000000000, // H3E300000
    0x3E66376972BEA4D0, // P5
    0xBEBBBD41C5D26BF1, // P4
    0x3F11566AAF25DE2C, // P3
    0xBF66C16C16BEBD93, // P2
    0x3FC555555555553E, // P1
    0x41E0000100000000, // H41E00001
    0x4090000000000000, // 1024.0
    0x3C971547652B82FE, // ovt
    0xC090CC0000000000, // -1075.0
    0x3FE0000100000000, // H3FE00001
    0x3FE62E4300000000, // lg2_h
    0x3FE62E42FEFA39EF, // lg2
    0xBE205C610CA86C39, // lg2_l
    0x43F0000100000000, // H43F00001
    0x3FEFFFFF00000000, // H3FEFFFFF
    0x3FFBB67A00000000, // H3FFBB67A
    0x3FF3988F00000000, // H3FF3988F
    0x3FCA7E284A454EEF, // pL6
    0x3FCD864A93C9DB65, // pL5
    0x3FD17460A91D4101, // pL4
    0x3FD55555518F264D, // pL3
    0x3FDB6DB6DB6FABFF, // pL2
    0x3FE3333333333303, // pL1
    0x3FEEC709E0000000, // cp_h
    0xBE3E2FE0145B01F5, // cp_l
    0x3FEEC709DC3A03FD, // cp
    0x3E5CFDEB43CFD006, // 2.0*dp_l1
    0x3FF2B80340000000, // 2.0*dp_h1
    0x5FE0000000000000, // H5FE00000
    0x43F0000000000000, // 1.8446744073709552e+19
    0xC08FF80000000000, // -1023.0
    0x4050000000000000, // 64.0
    0x1430000000000000, // H14300000
    0x6BB0000000000000, // H6BB00000
    0x23D0000000000000, // H23D00000
};

const sin_steps = [_]Step{
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 51 }, // H3FE921FC
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 56 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 52 }, // H3E500000
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 14 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 1400 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 53 }, // S6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 54 }, // S5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 55 }, // S4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 56 }, // S3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 57 }, // S2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 58 }, // S1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 1400 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 59 }, // H413921FB
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 814 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 60 }, // H7FF00000
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 68 },
    .{ .op = .k, .n = 61 }, // nan
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 1400 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .k, .n = 62 }, // 23.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 64 }, // 3.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x0018 }, // MAX
    .{ .op = .k, .n = 67 }, // 4503599627370496.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 68 }, // 9.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 69 }, // 8.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 70 }, // 7.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 69 }, // 8.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 70 }, // 7.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 72 }, // 6.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 70 }, // 7.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 72 }, // 6.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 73 }, // 5.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 72 }, // 6.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 73 }, // 5.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 74 }, // 4.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 6 },
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 73 }, // 5.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 74 }, // 4.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 64 }, // 3.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 6 },
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 74 }, // 4.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 64 }, // 3.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 7 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 64 }, // 3.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 7 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 8 },
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .k, .n = 62 }, // 23.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 67 }, // 4503599627370496.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 7 },
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .put, .n = 8 },
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .k, .n = 77 }, // 0.125
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 69 }, // 8.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 8 },
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 6 },
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 8 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 444 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 6 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0A06 }, // PICK 10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 62 }, // 23.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 5 },
    .{ .op = .jmp, .n = 450 },
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 450 },
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .put, .n = 5 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 563 },
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 6 },
    .{ .op = .k, .n = 79 }, // 281474976710656.0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 80 }, // 3.552713678800501e-15
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 79 }, // 281474976710656.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 3 },
    .{ .op = .k, .n = 79 }, // 281474976710656.0
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 80 }, // 3.552713678800501e-15
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 79 }, // 281474976710656.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .k, .n = 79 }, // 281474976710656.0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 80 }, // 3.552713678800501e-15
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 79 }, // 281474976710656.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 549 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0A06 }, // PICK 10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 563 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 8 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 81 }, // 168.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 82 }, // 120.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .k, .n = 83 }, // 72.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0B06 }, // PICK 11
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 650 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .cmd, .n = 0x0A06 }, // PICK 10
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 661 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 7 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 84 }, // pio2_hi
    .{ .op = .cmd, .n = 0x001E }, // XMUL
    .{ .op = .put, .n = 6 },
    .{ .op = .put, .n = 9 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 85 }, // pio2_lo
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 84 }, // pio2_hi
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0503 }, // DROP 5
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0060 }, // AND
    .{ .op = .jz, .n = 753 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 86 }, // C6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 87 }, // C5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 88 }, // C4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 89 }, // C3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 90 }, // C2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 91 }, // C1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
    .{ .op = .jmp, .n = 801 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 53 }, // S6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 54 }, // S5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 55 }, // S4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 56 }, // S3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 57 }, // S2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 58 }, // S1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0060 }, // AND
    .{ .op = .jz, .n = 810 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
    .{ .op = .jmp, .n = 1400 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
    .{ .op = .jmp, .n = 1400 },
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 92 }, // H400F6A7B
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 927 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 93 }, // H3FF921FB
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 830 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 94 }, // H3FF921FC
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 830 },
    .{ .op = .jmp, .n = 1037 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 95 }, // H400921FB
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 839 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 96 }, // H400921FC
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 839 },
    .{ .op = .jmp, .n = 1037 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 97 }, // H4002D97D
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 885 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 866 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 98 }, // pio2_1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 99 }, // pio2_1t
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 99 }, // pio2_1t
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1170 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 98 }, // pio2_1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 99 }, // pio2_1t
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 64 }, // 3.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 99 }, // pio2_1t
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1170 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 908 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 100 }, // 3.1415926534682512
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 101 }, // 1.2154201013012384e-10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 101 }, // 1.2154201013012384e-10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1170 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 100 }, // 3.1415926534682512
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 101 }, // 1.2154201013012384e-10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 101 }, // 1.2154201013012384e-10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1170 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 102 }, // H401C463C
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 1037 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 103 }, // H4015FDBD
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 986 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 104 }, // H4012D97C
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 944 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 105 }, // H4012D97D
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 944 },
    .{ .op = .jmp, .n = 1037 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 967 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 106 }, // 4.712388980202377
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 107 }, // 1.8231301519518578e-10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 64 }, // 3.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 107 }, // 1.8231301519518578e-10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1170 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 106 }, // 4.712388980202377
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 107 }, // 1.8231301519518578e-10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 107 }, // 1.8231301519518578e-10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1170 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 108 }, // H401921FB
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 995 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 109 }, // H401921FC
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 995 },
    .{ .op = .jmp, .n = 1037 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 1018 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 110 }, // 6.2831853069365025
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 111 }, // 2.430840202602477e-10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 111 }, // 2.430840202602477e-10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1170 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 110 }, // 6.2831853069365025
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 111 }, // 2.430840202602477e-10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 111 }, // 2.430840202602477e-10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1170 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 112 }, // invpio2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0023 }, // NEAREST
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 98 }, // pio2_1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 99 }, // pio2_1t
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 113 }, // -pio4
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 1070 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 98 }, // pio2_1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 99 }, // pio2_1t
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 0 },
    .{ .op = .jmp, .n = 1090 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 114 }, // pio4
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 1090 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 98 }, // pio2_1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 99 }, // pio2_1t
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 115 }, // 16.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 1157 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 116 }, // pio2_2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 117 }, // pio2_2t
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 118 }, // 49.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 1157 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 119 }, // pio2_3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 120 }, // pio2_3t
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 64 }, // 3.0
    .{ .op = .cmd, .n = 0x0060 }, // AND
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 7 },
    .{ .op = .put, .n = 7 },
    .{ .op = .put, .n = 7 },
    .{ .op = .cmd, .n = 0x0503 }, // DROP 5
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .jz, .n = 1173 },
    .{ .op = .jmp, .n = 1223 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 53 }, // S6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 54 }, // S5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 55 }, // S4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 56 }, // S3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 57 }, // S2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 58 }, // S1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0503 }, // DROP 5
    .{ .op = .jmp, .n = 1400 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 1284 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 86 }, // C6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 87 }, // C5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 88 }, // C4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 89 }, // C3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 90 }, // C2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 91 }, // C1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 6 },
    .{ .op = .cmd, .n = 0x0603 }, // DROP 6
    .{ .op = .jmp, .n = 1400 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 1341 },
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 53 }, // S6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 54 }, // S5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 55 }, // S4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 56 }, // S3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 57 }, // S2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 58 }, // S1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 1400 },
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 86 }, // C6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 87 }, // C5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 88 }, // C4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 89 }, // C3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 90 }, // C2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 91 }, // C1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
};

const cos_steps = [_]Step{
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 51 }, // H3FE921FC
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 71 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 121 }, // H3E46A09E
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 14 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 1417 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 86 }, // C6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 87 }, // C5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 88 }, // C4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 89 }, // C3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 90 }, // C2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 91 }, // C1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
    .{ .op = .jmp, .n = 1417 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 59 }, // H413921FB
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 831 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 60 }, // H7FF00000
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 83 },
    .{ .op = .k, .n = 61 }, // nan
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 1417 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .k, .n = 62 }, // 23.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 64 }, // 3.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x0018 }, // MAX
    .{ .op = .k, .n = 67 }, // 4503599627370496.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 68 }, // 9.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 69 }, // 8.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 70 }, // 7.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 69 }, // 8.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 70 }, // 7.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 72 }, // 6.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 70 }, // 7.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 72 }, // 6.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 73 }, // 5.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 72 }, // 6.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 73 }, // 5.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 74 }, // 4.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 73 }, // 5.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 74 }, // 4.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 64 }, // 3.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 74 }, // 4.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 64 }, // 3.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 6 },
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 64 }, // 3.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 6 },
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0A06 }, // PICK 10
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 7 },
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .k, .n = 62 }, // 23.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .k, .n = 67 }, // 4503599627370496.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 8 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .put, .n = 7 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 77 }, // 0.125
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 69 }, // 8.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 7 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 6 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 7 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 461 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 6 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0A06 }, // PICK 10
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0B06 }, // PICK 11
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .k, .n = 62 }, // 23.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 5 },
    .{ .op = .jmp, .n = 467 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 467 },
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .put, .n = 5 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 580 },
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 6 },
    .{ .op = .k, .n = 79 }, // 281474976710656.0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 80 }, // 3.552713678800501e-15
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 79 }, // 281474976710656.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 3 },
    .{ .op = .k, .n = 79 }, // 281474976710656.0
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 80 }, // 3.552713678800501e-15
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 79 }, // 281474976710656.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .k, .n = 79 }, // 281474976710656.0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 80 }, // 3.552713678800501e-15
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 79 }, // 281474976710656.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 566 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0A06 }, // PICK 10
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0B06 }, // PICK 11
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 580 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0A06 }, // PICK 10
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 7 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .k, .n = 81 }, // 168.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .k, .n = 82 }, // 120.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0A06 }, // PICK 10
    .{ .op = .k, .n = 83 }, // 72.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0A06 }, // PICK 10
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0A06 }, // PICK 10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 667 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .cmd, .n = 0x0A06 }, // PICK 10
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 678 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 7 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 84 }, // pio2_hi
    .{ .op = .cmd, .n = 0x001E }, // XMUL
    .{ .op = .put, .n = 6 },
    .{ .op = .put, .n = 9 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 85 }, // pio2_lo
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 84 }, // pio2_hi
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0503 }, // DROP 5
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0060 }, // AND
    .{ .op = .jz, .n = 770 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 86 }, // C6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 87 }, // C5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 88 }, // C4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 89 }, // C3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 90 }, // C2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 91 }, // C1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
    .{ .op = .jmp, .n = 818 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 53 }, // S6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 54 }, // S5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 55 }, // S4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 56 }, // S3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 57 }, // S2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 58 }, // S1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0060 }, // AND
    .{ .op = .jz, .n = 827 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
    .{ .op = .jmp, .n = 1417 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
    .{ .op = .jmp, .n = 1417 },
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 92 }, // H400F6A7B
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 944 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 93 }, // H3FF921FB
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 847 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 94 }, // H3FF921FC
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 847 },
    .{ .op = .jmp, .n = 1054 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 95 }, // H400921FB
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 856 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 96 }, // H400921FC
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 856 },
    .{ .op = .jmp, .n = 1054 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 97 }, // H4002D97D
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 902 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 883 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 98 }, // pio2_1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 99 }, // pio2_1t
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 99 }, // pio2_1t
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1187 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 98 }, // pio2_1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 99 }, // pio2_1t
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 64 }, // 3.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 99 }, // pio2_1t
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1187 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 925 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 100 }, // 3.1415926534682512
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 101 }, // 1.2154201013012384e-10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 101 }, // 1.2154201013012384e-10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1187 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 100 }, // 3.1415926534682512
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 101 }, // 1.2154201013012384e-10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 101 }, // 1.2154201013012384e-10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1187 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 102 }, // H401C463C
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 1054 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 103 }, // H4015FDBD
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 1003 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 104 }, // H4012D97C
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 961 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 105 }, // H4012D97D
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 961 },
    .{ .op = .jmp, .n = 1054 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 984 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 106 }, // 4.712388980202377
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 107 }, // 1.8231301519518578e-10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 64 }, // 3.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 107 }, // 1.8231301519518578e-10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1187 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 106 }, // 4.712388980202377
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 107 }, // 1.8231301519518578e-10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 107 }, // 1.8231301519518578e-10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1187 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 108 }, // H401921FB
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 1012 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 109 }, // H401921FC
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 1012 },
    .{ .op = .jmp, .n = 1054 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 1035 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 110 }, // 6.2831853069365025
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 111 }, // 2.430840202602477e-10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 111 }, // 2.430840202602477e-10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1187 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 110 }, // 6.2831853069365025
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 111 }, // 2.430840202602477e-10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 111 }, // 2.430840202602477e-10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1187 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 112 }, // invpio2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0023 }, // NEAREST
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 98 }, // pio2_1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 99 }, // pio2_1t
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 113 }, // -pio4
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 1087 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 98 }, // pio2_1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 99 }, // pio2_1t
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 0 },
    .{ .op = .jmp, .n = 1107 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 114 }, // pio4
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 1107 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 98 }, // pio2_1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 99 }, // pio2_1t
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 115 }, // 16.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 1174 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 116 }, // pio2_2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 117 }, // pio2_2t
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 118 }, // 49.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 1174 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 119 }, // pio2_3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 120 }, // pio2_3t
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 64 }, // 3.0
    .{ .op = .cmd, .n = 0x0060 }, // AND
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 7 },
    .{ .op = .put, .n = 7 },
    .{ .op = .put, .n = 7 },
    .{ .op = .cmd, .n = 0x0503 }, // DROP 5
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .jz, .n = 1190 },
    .{ .op = .jmp, .n = 1247 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 86 }, // C6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 87 }, // C5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 88 }, // C4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 89 }, // C3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 90 }, // C2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 91 }, // C1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 6 },
    .{ .op = .cmd, .n = 0x0603 }, // DROP 6
    .{ .op = .jmp, .n = 1417 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 1304 },
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 53 }, // S6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 54 }, // S5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 55 }, // S4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 56 }, // S3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 57 }, // S2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 58 }, // S1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 1417 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 1368 },
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 86 }, // C6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 87 }, // C5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 88 }, // C4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 89 }, // C3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 90 }, // C2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 91 }, // C1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 1417 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 53 }, // S6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 54 }, // S5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 55 }, // S4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 56 }, // S3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 57 }, // S2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 58 }, // S1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0503 }, // DROP 5
};

const tan_steps = [_]Step{
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 51 }, // H3FE921FC
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 155 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 122 }, // H3E400000
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 14 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 1498 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 123 }, // H3FE59428
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .jz, .n = 43 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .jz, .n = 33 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 1 },
    .{ .op = .k, .n = 114 }, // pio4
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 124 }, // pio4lo
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 125 }, // T11
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 126 }, // T9
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 127 }, // T7
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 128 }, // T5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 129 }, // T3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 130 }, // T1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 131 }, // T12
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 132 }, // T10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 133 }, // T8
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 134 }, // T6
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 135 }, // T4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 136 }, // T2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 137 }, // T0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .jz, .n = 151 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0A06 }, // PICK 10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .jz, .n = 147 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 8 },
    .{ .op = .cmd, .n = 0x0803 }, // DROP 8
    .{ .op = .jmp, .n = 1498 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .put, .n = 8 },
    .{ .op = .cmd, .n = 0x0803 }, // DROP 8
    .{ .op = .jmp, .n = 1498 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .put, .n = 8 },
    .{ .op = .cmd, .n = 0x0803 }, // DROP 8
    .{ .op = .jmp, .n = 1498 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 59 }, // H413921FB
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 967 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 60 }, // H7FF00000
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 167 },
    .{ .op = .k, .n = 61 }, // nan
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 1498 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .k, .n = 62 }, // 23.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 64 }, // 3.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x0018 }, // MAX
    .{ .op = .k, .n = 67 }, // 4503599627370496.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 68 }, // 9.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 69 }, // 8.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 70 }, // 7.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 69 }, // 8.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 70 }, // 7.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 72 }, // 6.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 70 }, // 7.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 72 }, // 6.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 73 }, // 5.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 72 }, // 6.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 73 }, // 5.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 74 }, // 4.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 6 },
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 73 }, // 5.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 74 }, // 4.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 64 }, // 3.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 6 },
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 74 }, // 4.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 64 }, // 3.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 7 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 64 }, // 3.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 7 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .kx, .n = 0 }, // ipio2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 8 },
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .k, .n = 62 }, // 23.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 67 }, // 4503599627370496.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 7 },
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .put, .n = 8 },
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .k, .n = 77 }, // 0.125
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 69 }, // 8.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 8 },
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 6 },
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 8 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 543 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 6 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0A06 }, // PICK 10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 62 }, // 23.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 5 },
    .{ .op = .jmp, .n = 549 },
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 549 },
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .put, .n = 5 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 662 },
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 6 },
    .{ .op = .k, .n = 79 }, // 281474976710656.0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 80 }, // 3.552713678800501e-15
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 79 }, // 281474976710656.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 3 },
    .{ .op = .k, .n = 79 }, // 281474976710656.0
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 80 }, // 3.552713678800501e-15
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 79 }, // 281474976710656.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .k, .n = 79 }, // 281474976710656.0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 80 }, // 3.552713678800501e-15
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 79 }, // 281474976710656.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 71 }, // 5.960464477539063e-08
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 63 }, // 16777216.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 648 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0A06 }, // PICK 10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 662 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 8 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 81 }, // 168.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .k, .n = 82 }, // 120.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .k, .n = 83 }, // 72.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .k, .n = 65 }, // 24.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0B06 }, // PICK 11
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 749 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .cmd, .n = 0x0A06 }, // PICK 10
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 760 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 7 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 84 }, // pio2_hi
    .{ .op = .cmd, .n = 0x001E }, // XMUL
    .{ .op = .put, .n = 6 },
    .{ .op = .put, .n = 9 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 85 }, // pio2_lo
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 84 }, // pio2_hi
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0503 }, // DROP 5
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0060 }, // AND
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 123 }, // H3FE59428
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .jz, .n = 818 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .jz, .n = 808 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 4 },
    .{ .op = .k, .n = 114 }, // pio4
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 124 }, // pio4lo
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 125 }, // T11
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 126 }, // T9
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 127 }, // T7
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 128 }, // T5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 129 }, // T3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 130 }, // T1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 131 }, // T12
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 132 }, // T10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 133 }, // T8
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 134 }, // T6
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 135 }, // T4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 136 }, // T2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0A06 }, // PICK 10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0A06 }, // PICK 10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 137 }, // T0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .jz, .n = 928 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0004 }, // SWAP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0004 }, // SWAP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .jz, .n = 924 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 10 },
    .{ .op = .cmd, .n = 0x0A03 }, // DROP 10
    .{ .op = .jmp, .n = 1498 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .put, .n = 10 },
    .{ .op = .cmd, .n = 0x0A03 }, // DROP 10
    .{ .op = .jmp, .n = 1498 },
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .jz, .n = 931 },
    .{ .op = .jmp, .n = 935 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .put, .n = 10 },
    .{ .op = .cmd, .n = 0x0A03 }, // DROP 10
    .{ .op = .jmp, .n = 1498 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x001F }, // CHOP
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0A06 }, // PICK 10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .k, .n = 138 }, // -1.0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .put, .n = 9 },
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .cmd, .n = 0x001F }, // CHOP
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0A06 }, // PICK 10
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 10 },
    .{ .op = .cmd, .n = 0x0A03 }, // DROP 10
    .{ .op = .jmp, .n = 1498 },
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 92 }, // H400F6A7B
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 1080 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 93 }, // H3FF921FB
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 983 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 94 }, // H3FF921FC
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 983 },
    .{ .op = .jmp, .n = 1190 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 95 }, // H400921FB
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 992 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 96 }, // H400921FC
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 992 },
    .{ .op = .jmp, .n = 1190 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 97 }, // H4002D97D
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 1038 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 1019 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 98 }, // pio2_1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 99 }, // pio2_1t
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 99 }, // pio2_1t
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1323 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 98 }, // pio2_1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 99 }, // pio2_1t
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 99 }, // pio2_1t
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1323 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 1061 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 100 }, // 3.1415926534682512
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 101 }, // 1.2154201013012384e-10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 101 }, // 1.2154201013012384e-10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1323 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 100 }, // 3.1415926534682512
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 101 }, // 1.2154201013012384e-10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 101 }, // 1.2154201013012384e-10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1323 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 102 }, // H401C463C
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 1190 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 103 }, // H4015FDBD
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 1139 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 104 }, // H4012D97C
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 1097 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 105 }, // H4012D97D
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 1097 },
    .{ .op = .jmp, .n = 1190 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 1120 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 106 }, // 4.712388980202377
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 107 }, // 1.8231301519518578e-10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 107 }, // 1.8231301519518578e-10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1323 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 106 }, // 4.712388980202377
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 107 }, // 1.8231301519518578e-10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 107 }, // 1.8231301519518578e-10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1323 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 108 }, // H401921FB
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 1148 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 109 }, // H401921FC
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 1148 },
    .{ .op = .jmp, .n = 1190 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 1171 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 110 }, // 6.2831853069365025
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 111 }, // 2.430840202602477e-10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 111 }, // 2.430840202602477e-10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1323 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 110 }, // 6.2831853069365025
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 111 }, // 2.430840202602477e-10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 111 }, // 2.430840202602477e-10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 1323 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 112 }, // invpio2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0023 }, // NEAREST
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 98 }, // pio2_1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 99 }, // pio2_1t
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 113 }, // -pio4
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 1223 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 98 }, // pio2_1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 99 }, // pio2_1t
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 0 },
    .{ .op = .jmp, .n = 1243 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 114 }, // pio4
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 1243 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 98 }, // pio2_1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 99 }, // pio2_1t
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 115 }, // 16.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 1310 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 116 }, // pio2_2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 117 }, // pio2_2t
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 118 }, // 49.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 1310 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 119 }, // pio2_3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 120 }, // pio2_3t
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0060 }, // AND
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 7 },
    .{ .op = .put, .n = 7 },
    .{ .op = .put, .n = 7 },
    .{ .op = .cmd, .n = 0x0503 }, // DROP 5
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 123 }, // H3FE59428
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .jz, .n = 1350 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .jz, .n = 1340 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 2 },
    .{ .op = .k, .n = 114 }, // pio4
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 124 }, // pio4lo
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 125 }, // T11
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 126 }, // T9
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 127 }, // T7
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 128 }, // T5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 129 }, // T3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 130 }, // T1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 131 }, // T12
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 132 }, // T10
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 133 }, // T8
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 134 }, // T6
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 135 }, // T4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 136 }, // T2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 137 }, // T0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .jz, .n = 1460 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0B06 }, // PICK 11
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0004 }, // SWAP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0004 }, // SWAP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .jz, .n = 1456 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 10 },
    .{ .op = .cmd, .n = 0x0A03 }, // DROP 10
    .{ .op = .jmp, .n = 1498 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .put, .n = 10 },
    .{ .op = .cmd, .n = 0x0A03 }, // DROP 10
    .{ .op = .jmp, .n = 1498 },
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .jz, .n = 1463 },
    .{ .op = .jmp, .n = 1467 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .put, .n = 10 },
    .{ .op = .cmd, .n = 0x0A03 }, // DROP 10
    .{ .op = .jmp, .n = 1498 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x001F }, // CHOP
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0A06 }, // PICK 10
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 1 },
    .{ .op = .k, .n = 138 }, // -1.0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .put, .n = 7 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x001F }, // CHOP
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 10 },
    .{ .op = .cmd, .n = 0x0A03 }, // DROP 10
};

const asin_steps = [_]Step{
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 24 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 20 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 84 }, // pio2_hi
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 139 }, // tiny
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 221 },
    .{ .op = .k, .n = 61 }, // nan
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 221 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 100 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 52 }, // H3E500000
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 43 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 140 }, // H00100000
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 43 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 221 },
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 141 }, // pS5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 142 }, // pS4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 143 }, // pS3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 144 }, // pS2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 145 }, // pS1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 146 }, // pS0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 147 }, // qS4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 148 }, // qS3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 149 }, // qS2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 150 }, // qS1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 221 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0014 }, // SQRT
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 141 }, // pS5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 142 }, // pS4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 143 }, // pS3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 144 }, // pS2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 145 }, // pS1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 146 }, // pS0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 147 }, // qS4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 148 }, // qS3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 149 }, // qS2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 150 }, // qS1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 151 }, // H3FEF3333
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 175 },
    .{ .op = .k, .n = 84 }, // pio2_hi
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 85 }, // pio2_lo
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 6 },
    .{ .op = .jmp, .n = 210 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x001F }, // CHOP
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .put, .n = 4 },
    .{ .op = .k, .n = 114 }, // pio4
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 85 }, // pio2_lo
    .{ .op = .cmd, .n = 0x0004 }, // SWAP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 114 }, // pio4
    .{ .op = .cmd, .n = 0x0004 }, // SWAP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 6 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .jz, .n = 218 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 221 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .put, .n = 0 },
};

const acos_steps = [_]Step{
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 29 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 25 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 21 },
    .{ .op = .k, .n = 152 }, // pi
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 260 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 260 },
    .{ .op = .k, .n = 61 }, // nan
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 260 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 107 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 153 }, // H3C600001
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 43 },
    .{ .op = .k, .n = 84 }, // pio2_hi
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 260 },
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 141 }, // pS5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 142 }, // pS4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 143 }, // pS3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 144 }, // pS2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 145 }, // pS1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 146 }, // pS0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 147 }, // qS4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 148 }, // qS3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 149 }, // qS2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 150 }, // qS1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 85 }, // pio2_lo
    .{ .op = .cmd, .n = 0x0004 }, // SWAP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0004 }, // SWAP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 84 }, // pio2_hi
    .{ .op = .cmd, .n = 0x0004 }, // SWAP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 260 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 181 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0014 }, // SQRT
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 141 }, // pS5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 142 }, // pS4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 143 }, // pS3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 144 }, // pS2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 145 }, // pS1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 146 }, // pS0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 147 }, // qS4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 148 }, // qS3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 149 }, // qS2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 150 }, // qS1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 85 }, // pio2_lo
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .k, .n = 84 }, // pio2_hi
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 260 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0014 }, // SQRT
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x001F }, // CHOP
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 141 }, // pS5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 142 }, // pS4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 143 }, // pS3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 144 }, // pS2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 145 }, // pS1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 146 }, // pS0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .k, .n = 147 }, // qS4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 148 }, // qS3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 149 }, // qS2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 150 }, // qS1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
};

const atan_steps = [_]Step{
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 154 }, // H44100000
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 20 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 16 },
    .{ .op = .k, .n = 155 }, // -pio2_hi+tiny
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 195 },
    .{ .op = .k, .n = 84 }, // pio2_hi
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 195 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 156 }, // H3FDC0000
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 40 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 122 }, // H3E400000
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 37 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
    .{ .op = .jmp, .n = 195 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 3 },
    .{ .op = .jmp, .n = 108 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 157 }, // H3FF30000
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 81 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 158 }, // H3FE60000
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 68 },
    .{ .op = .k, .n = 159 }, // atanhi0
    .{ .op = .put, .n = 2 },
    .{ .op = .k, .n = 160 }, // atanlo0
    .{ .op = .put, .n = 1 },
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .put, .n = 4 },
    .{ .op = .jmp, .n = 108 },
    .{ .op = .k, .n = 114 }, // pio4
    .{ .op = .put, .n = 2 },
    .{ .op = .k, .n = 124 }, // pio4lo
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .put, .n = 4 },
    .{ .op = .jmp, .n = 108 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 161 }, // H40038000
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 100 },
    .{ .op = .k, .n = 162 }, // atanhi2
    .{ .op = .put, .n = 2 },
    .{ .op = .k, .n = 163 }, // atanlo2
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 164 }, // 1.5
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 164 }, // 1.5
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .put, .n = 4 },
    .{ .op = .jmp, .n = 108 },
    .{ .op = .k, .n = 84 }, // pio2_hi
    .{ .op = .put, .n = 2 },
    .{ .op = .k, .n = 85 }, // pio2_lo
    .{ .op = .put, .n = 1 },
    .{ .op = .k, .n = 138 }, // -1.0
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 165 }, // aT10
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 166 }, // aT8
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 167 }, // aT6
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 168 }, // aT4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 169 }, // aT2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 170 }, // aT0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 171 }, // aT9
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 172 }, // aT7
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 173 }, // aT5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 174 }, // aT3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 175 }, // aT1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .jz, .n = 160 },
    .{ .op = .jmp, .n = 171 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0004 }, // SWAP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 7 },
    .{ .op = .cmd, .n = 0x0703 }, // DROP 7
    .{ .op = .jmp, .n = 195 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0004 }, // SWAP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .jz, .n = 192 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0503 }, // DROP 5
    .{ .op = .jmp, .n = 195 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0503 }, // DROP 5
};

const atan2_steps = [_]Step{
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .jz, .n = 4 },
    .{ .op = .jmp, .n = 33 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 9 },
    .{ .op = .jmp, .n = 15 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 29 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 25 },
    .{ .op = .k, .n = 176 }, // -pi
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 398 },
    .{ .op = .k, .n = 152 }, // pi
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 398 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 398 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .jz, .n = 36 },
    .{ .op = .jmp, .n = 48 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 44 },
    .{ .op = .k, .n = 177 }, // -pi/2
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 398 },
    .{ .op = .k, .n = 84 }, // pio2_hi
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 398 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 60 }, // H7FF00000
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 114 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 60 }, // H7FF00000
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 86 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 74 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 70 },
    .{ .op = .k, .n = 178 }, // -3*pi/4
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 398 },
    .{ .op = .k, .n = 179 }, // 3*pi/4
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 398 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 82 },
    .{ .op = .k, .n = 180 }, // -pi/4
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 398 },
    .{ .op = .k, .n = 114 }, // pio4
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 398 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 102 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 98 },
    .{ .op = .k, .n = 176 }, // -pi
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 398 },
    .{ .op = .k, .n = 152 }, // pi
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 398 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 110 },
    .{ .op = .k, .n = 181 }, // -0.0
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 398 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 398 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .cmd, .n = 0x001F }, // CHOP
    .{ .op = .cmd, .n = 0x0028 }, // ITOF
    .{ .op = .k, .n = 182 }, // 2.8823037615171174e+17
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .cmd, .n = 0x001F }, // CHOP
    .{ .op = .cmd, .n = 0x0028 }, // ITOF
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 127 },
    .{ .op = .jmp, .n = 132 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 60 }, // H7FF00000
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 144 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 140 },
    .{ .op = .k, .n = 177 }, // -pi/2
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 398 },
    .{ .op = .k, .n = 84 }, // pio2_hi
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 398 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 163 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .cmd, .n = 0x001F }, // CHOP
    .{ .op = .cmd, .n = 0x0028 }, // ITOF
    .{ .op = .k, .n = 182 }, // 2.8823037615171174e+17
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .cmd, .n = 0x001F }, // CHOP
    .{ .op = .cmd, .n = 0x0028 }, // ITOF
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 163 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 0 },
    .{ .op = .jmp, .n = 362 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 154 }, // H44100000
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 187 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 183 },
    .{ .op = .k, .n = 177 }, // -pi/2
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
    .{ .op = .jmp, .n = 362 },
    .{ .op = .k, .n = 84 }, // pio2_hi
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
    .{ .op = .jmp, .n = 362 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 156 }, // H3FDC0000
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 207 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 122 }, // H3E400000
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 204 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0503 }, // DROP 5
    .{ .op = .jmp, .n = 362 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 3 },
    .{ .op = .jmp, .n = 275 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 157 }, // H3FF30000
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 248 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 158 }, // H3FE60000
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 235 },
    .{ .op = .k, .n = 159 }, // atanhi0
    .{ .op = .put, .n = 2 },
    .{ .op = .k, .n = 160 }, // atanlo0
    .{ .op = .put, .n = 1 },
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .put, .n = 4 },
    .{ .op = .jmp, .n = 275 },
    .{ .op = .k, .n = 114 }, // pio4
    .{ .op = .put, .n = 2 },
    .{ .op = .k, .n = 124 }, // pio4lo
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .put, .n = 4 },
    .{ .op = .jmp, .n = 275 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 161 }, // H40038000
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 267 },
    .{ .op = .k, .n = 162 }, // atanhi2
    .{ .op = .put, .n = 2 },
    .{ .op = .k, .n = 163 }, // atanlo2
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 164 }, // 1.5
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 164 }, // 1.5
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .put, .n = 4 },
    .{ .op = .jmp, .n = 275 },
    .{ .op = .k, .n = 84 }, // pio2_hi
    .{ .op = .put, .n = 2 },
    .{ .op = .k, .n = 85 }, // pio2_lo
    .{ .op = .put, .n = 1 },
    .{ .op = .k, .n = 138 }, // -1.0
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 165 }, // aT10
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 166 }, // aT8
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 167 }, // aT6
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 168 }, // aT4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 169 }, // aT2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 170 }, // aT0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 171 }, // aT9
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 172 }, // aT7
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 173 }, // aT5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 174 }, // aT3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 175 }, // aT1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .jz, .n = 327 },
    .{ .op = .jmp, .n = 338 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0004 }, // SWAP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 8 },
    .{ .op = .cmd, .n = 0x0803 }, // DROP 8
    .{ .op = .jmp, .n = 362 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0004 }, // SWAP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .jz, .n = 359 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 6 },
    .{ .op = .cmd, .n = 0x0603 }, // DROP 6
    .{ .op = .jmp, .n = 362 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .put, .n = 6 },
    .{ .op = .cmd, .n = 0x0603 }, // DROP 6
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 386 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 378 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 183 }, // pi_lo
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 152 }, // pi
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 398 },
    .{ .op = .k, .n = 152 }, // pi
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 183 }, // pi_lo
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 398 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 395 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 398 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
};

const ln_steps = [_]Step{
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x031C }, // CMP 3
    .{ .op = .jz, .n = 18 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .jz, .n = 9 },
    .{ .op = .jmp, .n = 14 },
    .{ .op = .pole, .n = 0 },
    .{ .op = .k, .n = 184 }, // -H7FF00000
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 237 },
    .{ .op = .k, .n = 61 }, // nan
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 237 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 60 }, // H7FF00000
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 26 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .jmp, .n = 237 },
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x003D }, // GETMANT
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 185 }, // 1.4142112731933594
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 44 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 5 },
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 50 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .put, .n = 5 },
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 186 }, // H3FEFFFFE
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 114 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 187 }, // H3FF00001
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 114 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .jz, .n = 64 },
    .{ .op = .jmp, .n = 81 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .jz, .n = 67 },
    .{ .op = .jmp, .n = 71 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
    .{ .op = .jmp, .n = 237 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 188 }, // ln2_hi
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 189 }, // ln2_lo
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
    .{ .op = .jmp, .n = 237 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .k, .n = 190 }, // 0.3333333333333333
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .jz, .n = 94 },
    .{ .op = .jmp, .n = 100 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
    .{ .op = .jmp, .n = 237 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 188 }, // ln2_hi
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 189 }, // ln2_lo
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
    .{ .op = .jmp, .n = 237 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 191 }, // Lg6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 192 }, // Lg4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 193 }, // Lg2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 194 }, // Lg7
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 195 }, // Lg5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 196 }, // Lg3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 197 }, // Lg1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 7 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 198 }, // H3FF6147A
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 162 },
    .{ .op = .jmp, .n = 166 },
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 199 }, // H3FE6B852
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 207 },
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .jz, .n = 175 },
    .{ .op = .jmp, .n = 187 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0503 }, // DROP 5
    .{ .op = .jmp, .n = 237 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 188 }, // ln2_hi
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 189 }, // ln2_lo
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0503 }, // DROP 5
    .{ .op = .jmp, .n = 237 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .jz, .n = 210 },
    .{ .op = .jmp, .n = 220 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0503 }, // DROP 5
    .{ .op = .jmp, .n = 237 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 188 }, // ln2_hi
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 189 }, // ln2_lo
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0503 }, // DROP 5
};

const log2_steps = [_]Step{
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x031C }, // CMP 3
    .{ .op = .jz, .n = 14 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .jz, .n = 7 },
    .{ .op = .jmp, .n = 11 },
    .{ .op = .pole, .n = 0 },
    .{ .op = .k, .n = 184 }, // -H7FF00000
    .{ .op = .put, .n = 0 },
    .{ .op = .jmp, .n = 145 },
    .{ .op = .k, .n = 61 }, // nan
    .{ .op = .put, .n = 0 },
    .{ .op = .jmp, .n = 145 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 60 }, // H7FF00000
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 21 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .put, .n = 0 },
    .{ .op = .jmp, .n = 145 },
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x003D }, // GETMANT
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 185 }, // 1.4142112731933594
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 39 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 3 },
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 45 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .put, .n = 3 },
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 194 }, // Lg7
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 195 }, // Lg5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 196 }, // Lg3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 197 }, // Lg1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 191 }, // Lg6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 192 }, // Lg4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 193 }, // Lg2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x001F }, // CHOP
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 200 }, // ivln2hi
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 201 }, // ivln2lo
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 200 }, // ivln2hi
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
};

const log10_steps = [_]Step{
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x031C }, // CMP 3
    .{ .op = .jz, .n = 14 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .jz, .n = 7 },
    .{ .op = .jmp, .n = 11 },
    .{ .op = .pole, .n = 0 },
    .{ .op = .k, .n = 184 }, // -H7FF00000
    .{ .op = .put, .n = 0 },
    .{ .op = .jmp, .n = 152 },
    .{ .op = .k, .n = 61 }, // nan
    .{ .op = .put, .n = 0 },
    .{ .op = .jmp, .n = 152 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 60 }, // H7FF00000
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 21 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .put, .n = 0 },
    .{ .op = .jmp, .n = 152 },
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x003D }, // GETMANT
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 202 }, // 1.4142131805419922
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 39 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 3 },
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 45 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .put, .n = 3 },
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x001F }, // CHOP
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 194 }, // Lg7
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 195 }, // Lg5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 196 }, // Lg3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 197 }, // Lg1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 191 }, // Lg6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 192 }, // Lg4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 193 }, // Lg2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 203 }, // ivln10hi
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 204 }, // log10_2hi
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 205 }, // log10_2lo
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .k, .n = 206 }, // ivln10lo
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 203 }, // ivln10hi
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0203 }, // DROP 2
};

const exp_steps = [_]Step{
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 207 }, // H40862E42
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 41 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 60 }, // H7FF00000
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 25 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 21 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 182 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 182 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 208 }, // o_threshold
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 33 },
    .{ .op = .k, .n = 60 }, // H7FF00000
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 182 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 209 }, // u_threshold
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 41 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 182 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 210 }, // H3FD62E43
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 107 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 211 }, // H3FF0A2B2
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 73 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 64 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 188 }, // ln2_hi
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 2 },
    .{ .op = .k, .n = 212 }, // -ln2_lo
    .{ .op = .put, .n = 1 },
    .{ .op = .k, .n = 138 }, // -1.0
    .{ .op = .put, .n = 0 },
    .{ .op = .jmp, .n = 102 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 188 }, // ln2_hi
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .k, .n = 189 }, // ln2_lo
    .{ .op = .put, .n = 1 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .put, .n = 0 },
    .{ .op = .jmp, .n = 102 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 85 },
    .{ .op = .k, .n = 213 }, // invln2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 0 },
    .{ .op = .jmp, .n = 92 },
    .{ .op = .k, .n = 213 }, // invln2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 188 }, // ln2_hi
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 2 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 189 }, // ln2_lo
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 3 },
    .{ .op = .jmp, .n = 120 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 214 }, // H3E300000
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 118 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 182 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 215 }, // P5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 216 }, // P4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 217 }, // P3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 218 }, // P2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 219 }, // P1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .jz, .n = 148 },
    .{ .op = .jmp, .n = 163 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0004 }, // SWAP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
    .{ .op = .jmp, .n = 182 },
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0004 }, // SWAP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0004 }, // SWAP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
};

const pow2_steps = [_]Step{
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 8 },
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0014 }, // SQRT
    .{ .op = .put, .n = 0 },
    .{ .op = .jmp, .n = 180 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 220 }, // H41E00001
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 23 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 20 },
    .{ .op = .k, .n = 60 }, // H7FF00000
    .{ .op = .put, .n = 0 },
    .{ .op = .jmp, .n = 180 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 0 },
    .{ .op = .jmp, .n = 180 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x001F }, // CHOP
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 221 }, // 1024.0
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 55 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 221 }, // 1024.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 43 },
    .{ .op = .k, .n = 60 }, // H7FF00000
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 180 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 222 }, // ovt
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 77 },
    .{ .op = .k, .n = 60 }, // H7FF00000
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 180 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 223 }, // -1075.0
    .{ .op = .cmd, .n = 0x031C }, // CMP 3
    .{ .op = .jz, .n = 77 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 223 }, // -1075.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 67 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 180 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 77 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 180 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 224 }, // H3FE00001
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 102 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 93 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 0 },
    .{ .op = .jmp, .n = 98 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x001F }, // CHOP
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 225 }, // lg2_h
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 226 }, // lg2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 227 }, // lg2_l
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 215 }, // P5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 216 }, // P4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 217 }, // P3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 218 }, // P2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 219 }, // P1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
};

const pow_steps = [_]Step{
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .jz, .n = 3 },
    .{ .op = .jmp, .n = 7 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 15 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 60 }, // H7FF00000
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 59 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 29 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 46 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 42 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 55 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 67 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 138 }, // -1.0
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 81 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .jz, .n = 74 },
    .{ .op = .jmp, .n = 75 },
    .{ .op = .pole, .n = 0 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 91 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 111 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 100 },
    .{ .op = .jmp, .n = 106 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 111 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0014 }, // SQRT
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 60 }, // H7FF00000
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 117 },
    .{ .op = .jmp, .n = 124 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .jz, .n = 124 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 204 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 129 },
    .{ .op = .jmp, .n = 135 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 184 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 138 }, // -1.0
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 148 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x051C }, // CMP 5
    .{ .op = .jz, .n = 148 },
    .{ .op = .k, .n = 61 }, // nan
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 184 },
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x051C }, // CMP 5
    .{ .op = .jz, .n = 184 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 178 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .jz, .n = 169 },
    .{ .op = .jmp, .n = 170 },
    .{ .op = .pole, .n = 0 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .cmd, .n = 0x0015 }, // NEG
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 199 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .jz, .n = 191 },
    .{ .op = .jmp, .n = 192 },
    .{ .op = .pole, .n = 0 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 217 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x051C }, // CMP 5
    .{ .op = .jz, .n = 217 },
    .{ .op = .k, .n = 61 }, // nan
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 220 }, // H41E00001
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 370 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 228 }, // H43F00001
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 256 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 244 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 240 },
    .{ .op = .k, .n = 60 }, // H7FF00000
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 252 },
    .{ .op = .k, .n = 60 }, // H7FF00000
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 229 }, // H3FEFFFFF
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 313 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 289 },
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 282 },
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x051C }, // CMP 5
    .{ .op = .jz, .n = 282 },
    .{ .op = .k, .n = 138 }, // -1.0
    .{ .op = .put, .n = 0 },
    .{ .op = .jmp, .n = 284 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .put, .n = 0 },
    .{ .op = .k, .n = 60 }, // H7FF00000
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 306 },
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x051C }, // CMP 5
    .{ .op = .jz, .n = 306 },
    .{ .op = .k, .n = 138 }, // -1.0
    .{ .op = .put, .n = 0 },
    .{ .op = .jmp, .n = 308 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .put, .n = 0 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 187 }, // H3FF00001
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 370 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 346 },
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 339 },
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x051C }, // CMP 5
    .{ .op = .jz, .n = 339 },
    .{ .op = .k, .n = 138 }, // -1.0
    .{ .op = .put, .n = 0 },
    .{ .op = .jmp, .n = 341 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .put, .n = 0 },
    .{ .op = .k, .n = 60 }, // H7FF00000
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 363 },
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x051C }, // CMP 5
    .{ .op = .jz, .n = 363 },
    .{ .op = .k, .n = 138 }, // -1.0
    .{ .op = .put, .n = 0 },
    .{ .op = .jmp, .n = 365 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .put, .n = 0 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 748 },
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x003D }, // GETMANT
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 230 }, // H3FFBB67A
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 391 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 0 },
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 1 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 231 }, // H3FF3988F
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x001F }, // CHOP
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x001F }, // CHOP
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x001F }, // CHOP
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0906 }, // PICK 9
    .{ .op = .cmd, .n = 0x0004 }, // SWAP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 7 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 232 }, // pL6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 233 }, // pL5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 234 }, // pL4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 235 }, // pL3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 236 }, // pL2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 237 }, // pL1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0806 }, // PICK 8
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 2 },
    .{ .op = .k, .n = 64 }, // 3.0
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x001F }, // CHOP
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 64 }, // 3.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0004 }, // SWAP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 7 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x001F }, // CHOP
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 6 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .k, .n = 238 }, // cp_h
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 239 }, // cp_l
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 240 }, // cp
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 241 }, // 2.0*dp_l1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 242 }, // 2.0*dp_h1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x001F }, // CHOP
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 242 }, // 2.0*dp_h1
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 6 },
    .{ .op = .put, .n = 6 },
    .{ .op = .cmd, .n = 0x0503 }, // DROP 5
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x001F }, // CHOP
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x001F }, // CHOP
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 221 }, // 1024.0
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 601 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 221 }, // 1024.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 589 },
    .{ .op = .k, .n = 60 }, // H7FF00000
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 726 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 222 }, // ovt
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 623 },
    .{ .op = .k, .n = 60 }, // H7FF00000
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 726 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 223 }, // -1075.0
    .{ .op = .cmd, .n = 0x031C }, // CMP 3
    .{ .op = .jz, .n = 623 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 223 }, // -1075.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 613 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 726 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 623 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
    .{ .op = .jmp, .n = 726 },
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .k, .n = 224 }, // H3FE00001
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 648 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 639 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 0 },
    .{ .op = .jmp, .n = 644 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x001F }, // CHOP
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 225 }, // lg2_h
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0706 }, // PICK 7
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 226 }, // lg2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .k, .n = 227 }, // lg2_l
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 215 }, // P5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 216 }, // P4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 217 }, // P3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 218 }, // P2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 219 }, // P1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .k, .n = 75 }, // 2.0
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0013 }, // DIV
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0038 }, // SCALE2
    .{ .op = .put, .n = 4 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
    .{ .op = .cmd, .n = 0x0002 }, // DUP
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .k, .n = 66 }, // 0.0
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 743 },
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0506 }, // PICK 5
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .k, .n = 78 }, // 0.5
    .{ .op = .cmd, .n = 0x0606 }, // PICK 6
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0022 }, // TRUNC
    .{ .op = .cmd, .n = 0x051C }, // CMP 5
    .{ .op = .jz, .n = 743 },
    .{ .op = .k, .n = 138 }, // -1.0
    .{ .op = .put, .n = 0 },
    .{ .op = .jmp, .n = 745 },
    .{ .op = .k, .n = 76 }, // 1.0
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 3 },
    .{ .op = .cmd, .n = 0x0303 }, // DROP 3
};

const hypot_steps = [_]Step{
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0016 }, // ABS
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 9 },
    .{ .op = .cmd, .n = 0x0004 }, // SWAP
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 243 }, // H5FE00000
    .{ .op = .cmd, .n = 0x061C }, // CMP 6
    .{ .op = .jz, .n = 80 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 60 }, // H7FF00000
    .{ .op = .cmd, .n = 0x021C }, // CMP 2
    .{ .op = .jz, .n = 21 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 181 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .jz, .n = 24 },
    .{ .op = .jmp, .n = 28 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 181 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 244 }, // 1.8446744073709552e+19
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 50 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .k, .n = 245 }, // -1023.0
    .{ .op = .cmd, .n = 0x0018 }, // MAX
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 246 }, // 64.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 50 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 181 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 247 }, // H14300000
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 247 }, // H14300000
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x001E }, // XMUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x001E }, // XMUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0014 }, // SQRT
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
    .{ .op = .k, .n = 248 }, // H6BB00000
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 181 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 249 }, // H23D00000
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 143 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .jz, .n = 87 },
    .{ .op = .jmp, .n = 91 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 181 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 244 }, // 1.8446744073709552e+19
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 113 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .k, .n = 245 }, // -1023.0
    .{ .op = .cmd, .n = 0x0018 }, // MAX
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 246 }, // 64.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 113 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 181 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .k, .n = 248 }, // H6BB00000
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 248 }, // H6BB00000
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 0 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x001E }, // XMUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x001E }, // XMUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0014 }, // SQRT
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0403 }, // DROP 4
    .{ .op = .k, .n = 247 }, // H14300000
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 181 },
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .k, .n = 244 }, // 1.8446744073709552e+19
    .{ .op = .cmd, .n = 0x0012 }, // MUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x011C }, // CMP 1
    .{ .op = .jz, .n = 165 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x003C }, // GETEXP
    .{ .op = .k, .n = 245 }, // -1023.0
    .{ .op = .cmd, .n = 0x0018 }, // MAX
    .{ .op = .cmd, .n = 0x0011 }, // SUB
    .{ .op = .k, .n = 246 }, // 64.0
    .{ .op = .cmd, .n = 0x041C }, // CMP 4
    .{ .op = .jz, .n = 165 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .put, .n = 1 },
    .{ .op = .cmd, .n = 0x0103 }, // DROP 1
    .{ .op = .jmp, .n = 181 },
    .{ .op = .cmd, .n = 0x0106 }, // PICK 1
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x001E }, // XMUL
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x001E }, // XMUL
    .{ .op = .cmd, .n = 0x0006 }, // PICK 0
    .{ .op = .cmd, .n = 0x0306 }, // PICK 3
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0206 }, // PICK 2
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0406 }, // PICK 4
    .{ .op = .cmd, .n = 0x0010 }, // ADD
    .{ .op = .cmd, .n = 0x0014 }, // SQRT
    .{ .op = .put, .n = 5 },
    .{ .op = .cmd, .n = 0x0503 }, // DROP 5
};

pub const programs = [_]Program{
    .{ .num = 0x40, .pops = 1, .steps = &sin_steps },
    .{ .num = 0x41, .pops = 1, .steps = &cos_steps },
    .{ .num = 0x42, .pops = 1, .steps = &tan_steps },
    .{ .num = 0x43, .pops = 1, .steps = &asin_steps },
    .{ .num = 0x44, .pops = 1, .steps = &acos_steps },
    .{ .num = 0x45, .pops = 1, .steps = &atan_steps },
    .{ .num = 0x46, .pops = 2, .steps = &atan2_steps },
    .{ .num = 0x48, .pops = 1, .steps = &ln_steps },
    .{ .num = 0x49, .pops = 1, .steps = &log2_steps },
    .{ .num = 0x4A, .pops = 1, .steps = &log10_steps },
    .{ .num = 0x4C, .pops = 1, .steps = &exp_steps },
    .{ .num = 0x4D, .pops = 1, .steps = &pow2_steps },
    .{ .num = 0x4E, .pops = 2, .steps = &pow_steps },
    .{ .num = 0x4F, .pops = 2, .steps = &hypot_steps },
};
