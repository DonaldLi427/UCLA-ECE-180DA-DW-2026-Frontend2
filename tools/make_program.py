import sys

def r(f7, rs2, rs1, f3, rd, op=0x33):
    return (f7 << 25) | (rs2 << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | op

def i(imm, rs1, f3, rd, op=0x13):
    return ((imm & 0xfff) << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | op

def s(imm, rs2, rs1, f3, op=0x23):
    imm &= 0xfff
    return ((imm >> 5) << 25) | (rs2 << 20) | (rs1 << 15) | (f3 << 12) | ((imm & 31) << 7) | op

def b(imm, rs2, rs1, f3, op=0x63):
    imm &= 0x1fff
    return (((imm >> 12) & 1) << 31) | (((imm >> 5) & 0x3f) << 25) | (rs2 << 20) | (rs1 << 15) | (f3 << 12) | (((imm >> 1) & 0xf) << 8) | (((imm >> 11) & 1) << 7) | op

def u(imm, rd, op):
    return (imm & 0xfffff000) | (rd << 7) | op

def j(imm, rd, op=0x6f):
    imm &= 0x1fffff
    return (((imm >> 20) & 1) << 31) | (((imm >> 1) & 0x3ff) << 21) | (((imm >> 11) & 1) << 20) | (((imm >> 12) & 0xff) << 12) | (rd << 7) | op

HALT = 0x0000007f

prog = {}
def at(addr, word):
    prog[addr] = word

at(0x00, i(0, 0, 0, 1))
at(0x04, i(20, 0, 0, 2))
at(0x08, i(0, 0, 0, 3))
at(0x0c, r(0, 1, 3, 0, 3))
at(0x10, i(1, 1, 0, 1))
at(0x14, b(0x0c - 0x14, 2, 1, 4))
at(0x18, i(3, 0, 0, 4))
at(0x1c, i(0, 0, 0, 5))
at(0x20, i(1, 5, 0, 5))
at(0x24, r(0, 4, 5, 4, 6))
at(0x28, b(0x20 - 0x28, 4, 5, 1))
at(0x2c, i(-1, 4, 0, 4))
at(0x30, b(0x1c - 0x30, 0, 4, 1))
at(0x34, j(0x68 - 0x34, 10))
at(0x38, s(0, 3, 0, 2))
at(0x3c, i(0, 0, 2, 7, 0x03))
at(0x40, u(0x12345000, 8, 0x37))
at(0x44, u(0, 9, 0x17))
at(0x48, i(0x300, 3, 1, 11, 0x73))
at(0x4c, b(0x58 - 0x4c, 0, 0, 0))
at(0x50, i(99, 0, 0, 12))
at(0x54, i(98, 0, 0, 13))
at(0x58, i(5, 0, 0, 0))
at(0x5c, j(0x68 - 0x5c, 10))
at(0x60, r(0, 6, 3, 0, 14))
at(0x64, HALT)
at(0x68, i(1, 15, 0, 15))
at(0x6c, i(2, 15, 1, 16))
at(0x70, i(0, 10, 0, 0, 0x67))

def sx(v, bits):
    v &= (1 << bits) - 1
    return v - (1 << bits) if v >> (bits - 1) else v

def run():
    x = [0] * 32
    pc = 0
    trace = []
    for _ in range(10000):
        inst = prog.get(pc, 0)
        trace.append(pc)
        op = inst & 0x7f
        rd = (inst >> 7) & 31
        f3 = (inst >> 12) & 7
        rs1 = (inst >> 15) & 31
        rs2 = (inst >> 20) & 31
        f7 = inst >> 25
        a = x[rs1]
        c = x[rs2]
        nxt = pc + 4
        val = None
        if inst == HALT:
            return trace
        if op == 0x13:
            imm = sx(inst >> 20, 12)
            if f3 == 0: val = a + imm
            elif f3 == 1: val = a << (imm & 31)
            elif f3 == 4: val = a ^ imm
            else: raise Exception("op-imm")
        elif op == 0x33:
            if f3 == 0: val = a - c if f7 == 0x20 else a + c
            elif f3 == 4: val = a ^ c
            else: raise Exception("op")
        elif op == 0x63:
            imm = sx(((inst >> 31) << 12) | (((inst >> 7) & 1) << 11) | (((inst >> 25) & 0x3f) << 5) | (((inst >> 8) & 0xf) << 1), 13)
            sa, sc = sx(a, 32), sx(c, 32)
            t = {0: a == c, 1: a != c, 4: sa < sc, 5: sa >= sc}[f3]
            if t: nxt = pc + imm
        elif op == 0x6f:
            imm = sx(((inst >> 31) << 20) | (((inst >> 12) & 0xff) << 12) | (((inst >> 20) & 1) << 11) | (((inst >> 21) & 0x3ff) << 1), 21)
            val = pc + 4
            nxt = pc + imm
        elif op == 0x67:
            val = pc + 4
            nxt = (a + sx(inst >> 20, 12)) & ~1
        elif op == 0x37:
            val = inst & 0xfffff000
        elif op == 0x17:
            val = pc + (inst & 0xfffff000)
        elif op == 0x03 or op == 0x73:
            val = 0
        elif op == 0x23:
            pass
        else:
            raise Exception("unknown %08x at %x" % (inst, pc))
        if val is not None and rd != 0:
            x[rd] = val & 0xffffffff
        pc = nxt & 0xffffffff
    raise Exception("no halt")

trace = run()
with open(sys.argv[1], "w") as f:
    for k in range(256):
        f.write("%08x\n" % prog.get(4 * k, 0))
with open(sys.argv[2], "w") as f:
    for p in trace:
        f.write("%08x\n" % p)
print("program words:", len(prog), " dynamic instructions (including halt):", len(trace))
