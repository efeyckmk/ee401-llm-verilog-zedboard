import random, hashlib, struct, sys, os
M32 = 0xffffffff
def clamp(v, lo, hi): return max(lo, min(hi, v))
def s(v, w): return v - (1 << w) if v >> (w - 1) else v

class Bench:
    ins = []; outs = []
    def run(self, n, seed):
        self.rng = random.Random(seed); self.reset_state(); rows = []
        for i in range(n):
            x = self.stim(i)
            o, m = self.step(x)
            rows.append((x, o, m))
        return rows

class Hazard(Bench):
    name = "pipeline_hazard"
    ins = [("reset",1),("id_ex_rs",5),("id_ex_rt",5),("ex_mem_rd",5),("mem_wb_rd",5),("ex_mem_regwrite",1),("mem_wb_regwrite",1),("ex_mem_memread",1)]
    outs = [("forward_a",2),("forward_b",2),("stall",1)]
    def reset_state(self): pass
    def stim(self, i):
        r = self.rng; pool = [0,0,1,2,3,31,r.randrange(32)]
        return dict(reset=int(r.random()<0.05), id_ex_rs=r.choice(pool), id_ex_rt=r.choice(pool), ex_mem_rd=r.choice(pool), mem_wb_rd=r.choice(pool),
                    ex_mem_regwrite=r.randrange(2), mem_wb_regwrite=r.randrange(2), ex_mem_memread=r.randrange(2))
    def step(self, x):
        def fwd(rg):
            if x["ex_mem_regwrite"] and x["ex_mem_rd"] != 0 and x["ex_mem_rd"] == rg: return 1
            if x["mem_wb_regwrite"] and x["mem_wb_rd"] != 0 and x["mem_wb_rd"] == rg: return 2
            return 0
        st = int(x["ex_mem_memread"] and x["ex_mem_rd"] != 0 and (x["ex_mem_rd"] == x["id_ex_rs"] or x["ex_mem_rd"] == x["id_ex_rt"]))
        o = dict(forward_a=fwd(x["id_ex_rs"]), forward_b=fwd(x["id_ex_rt"]), stall=st)
        if x["reset"]: o = dict(forward_a=0, forward_b=0, stall=0)
        return o, {}

class Pid(Bench):
    name = "pid_controller"
    ins = [("reset",1),("setpoint",16),("measured",16)]
    outs = [("control",16)]
    def reset_state(self): self.integ = 0; self.ep = 0; self.c = 0
    def stim(self, i):
        r = self.rng
        while True:
            m = r.randint(-32768, 32767) if r.random() < 0.5 else r.randint(-400, 400)
            e = r.choice([r.randint(-16000, 16000), r.randint(-600, 600), r.choice([-16000, 16000, 0, -1, 1])])
            sp = m + e
            if -32768 <= sp <= 32767: break
        return dict(reset=int(i < 2 or r.random() < 0.003), setpoint=sp & 0xffff, measured=m & 0xffff)
    def step(self, x):
        if x["reset"]: self.integ = 0; self.ep = 0; self.c = 0
        else:
            e = s(x["setpoint"], 16) - s(x["measured"], 16)
            self.integ = clamp(self.integ + e, -8192, 8191)
            self.c = clamp(((1024 * e) >> 8) + ((16 * self.integ) >> 8) + ((256 * (e - self.ep)) >> 8), -2048, 2047)
            self.ep = e
        return dict(control=self.c & 0xffff), {}

def crc8(crc, b):
    crc ^= b
    for _ in range(8): crc = ((crc >> 1) ^ 0x8C) if crc & 1 else crc >> 1
    return crc
c = 0
for ch in b"123456789": c = crc8(c, ch)
assert c == 0xA1

class Crc(Bench):
    name = "crc"
    ins = [("reset",1),("byte_valid",1),("byte_in",8),("last_byte",1)]
    outs = [("crc_valid",1),("crc_out",8)]
    def reset_state(self):
        self.crc = 0; self.fresh = True; self.valid = 0; self.out = 0; self.pend = None
        self.q = []; self.msgs = [list(b"123456789")]
    def stim(self, i):
        r = self.rng
        if i < 2 or r.random() < 0.002: self.q = []; return dict(reset=1, byte_valid=r.randrange(2), byte_in=r.randrange(256), last_byte=r.randrange(2))
        if not self.q:
            msg = self.msgs.pop(0) if self.msgs else [r.randrange(256) for _ in range(r.choice([1, 1, 2, 3, 9, 20]))]
            b2b = r.random() < 0.5
            for k, b in enumerate(msg):
                if not b2b:
                    self.q += [None] * r.choice([0, 0, 1, 3])
                self.q.append((b, int(k == len(msg) - 1)))
            self.q += [None] * r.choice([1, 1, 2, 5])
        t = self.q.pop(0)
        if t is None: return dict(reset=0, byte_valid=0, byte_in=r.randrange(256), last_byte=r.randrange(2))
        return dict(reset=0, byte_valid=1, byte_in=t[0], last_byte=t[1])
    def step(self, x):
        if x["reset"]:
            self.crc = 0; self.fresh = True; self.valid = 0; self.out = 0; self.pend = None
        else:
            if self.pend is not None:
                self.out = self.pend; self.valid = 1; self.pend = None
            if x["byte_valid"]:
                if self.fresh: self.crc = 0; self.valid = 0 if self.valid and True else self.valid
                self.valid = 0 if self.fresh else self.valid
                self.crc = crc8(self.crc, x["byte_in"]); self.fresh = False
                if x["last_byte"]: self.pend = self.crc; self.fresh = True
        return dict(crc_valid=self.valid, crc_out=self.out), ({} if self.valid else {"crc_out": 0})

class Vent(Bench):
    name = "ventilation"
    ins = [("reset",1),("temperature",8),("humidity",8)]
    outs = [("fan_speed",2),("heater",1),("vent",1)]
    OUT = {"HUMID": (2,0,1), "HEAT": (0,1,0), "NOMINAL": (1,0,0), "HOT": (2,0,1)}
    def reset_state(self): self.st = "NOMINAL"; self.hist = []; self.hold = 0; self.cur = (20, 50)
    def target(self, t, h):
        if h > 70: return "HUMID"
        if t < 15 or h < 30: return "HEAT"
        if t <= 28: return "NOMINAL"
        return "HOT"
    def stim(self, i):
        r = self.rng
        if self.hold == 0:
            self.cur = (r.choice([0, 10, 14, 15, 16, 27, 28, 29, 40, 255, r.randrange(256)]), r.choice([0, 29, 30, 31, 50, 69, 70, 71, 100, 255, r.randrange(256)]))
            self.hold = r.choice([1, 1, 2, 2, 3, 3, 4, 6])
        self.hold -= 1
        return dict(reset=int(i < 2 or r.random() < 0.004), temperature=self.cur[0], humidity=self.cur[1])
    def step(self, x):
        if x["reset"]: self.st = "NOMINAL"; self.hist = []
        else:
            t = self.target(x["temperature"], x["humidity"])
            if t == self.st: self.hist = []
            else:
                if self.hist and self.hist[-1] != t: self.hist = []
                self.hist.append(t)
                if len(self.hist) == 3: self.st = t; self.hist = []
        f, h, v = self.OUT[self.st]
        return dict(fan_speed=f, heater=h, vent=v), {}

class Auto(Bench):
    name = "autopilot"
    ins = [("reset",1),("cur_alt",16),("trg_alt",16),("eng0_tmp",12),("eng1_tmp",12)]
    outs = [("eng0_pow",4),("eng1_pow",4),("disengage",1)]
    def reset_state(self): self.p = [0, 0]; self.sd = [False, False]; self.cnt = 0; self.dis = 0; self.mode = 0; self.left = 0
    def stim(self, i):
        r = self.rng
        if self.left == 0: self.mode = r.choice([0, 0, 1, 2, 3]); self.left = r.choice([5, 30, 99, 100, 101, 102, 150])
        self.left -= 1
        cur = r.randrange(65536)
        if self.mode == 0: trg = clamp(cur + r.randint(-520, 520), 0, 65535)
        elif self.mode == 1: trg = clamp(cur + r.choice([-1, 1]) * r.randint(501, 4000), 0, 65535)
        elif self.mode == 2: trg = r.randrange(65536)
        else: trg = clamp(cur + r.randint(-40, 40), 0, 65535)
        if abs(trg - cur) <= 500 and self.mode == 1: cur = 30000; trg = 31000
        tmp = lambda: r.choice([0, 1599, 1600, 1600, 900]) if r.random() > 0.004 else r.choice([1601, 4095])
        return dict(reset=int(i < 2 or r.random() < 0.004), cur_alt=cur, trg_alt=trg, eng0_tmp=tmp(), eng1_tmp=tmp())
    def step(self, x):
        if x["reset"]: self.p = [0, 0]; self.sd = [False, False]; self.cnt = 0; self.dis = 0
        else:
            err = x["trg_alt"] - x["cur_alt"]; d = err >> 4
            for k, t in enumerate((x["eng0_tmp"], x["eng1_tmp"])):
                if t > 1600: self.sd[k] = True
            both = not self.sd[0] and not self.sd[1]
            share = int(d / 2) if both else d
            for k in range(2):
                self.p[k] = 0 if self.sd[k] else clamp(self.p[k] + share, 0, 15)
            self.cnt = self.cnt + 1 if abs(err) > 500 else 0
            if self.cnt > 100: self.dis = 1
        return dict(eng0_pow=self.p[0], eng1_pow=self.p[1], disengage=self.dis), {}

K = [int(v, 16) for v in """428a2f98 71374491 b5c0fbcf e9b5dba5 3956c25b 59f111f1 923f82a4 ab1c5ed5 d807aa98 12835b01 243185be 550c7dc3 72be5d74 80deb1fe 9bdc06a7 c19bf174 e49b69c1 efbe4786 0fc19dc6 240ca1cc 2de92c6f 4a7484aa 5cb0a9dc 76f988da 983e5152 a831c66d b00327c8 bf597fc7 c6e00bf3 d5a79147 06ca6351 14292967 27b70a85 2e1b2138 4d2c6dfc 53380d13 650a7354 766a0abb 81c2c92e 92722c85 a2bfe8a1 a81a664b c24b8b70 c76c51a3 d192e819 d6990624 f40e3585 106aa070 19a4c116 1e376c08 2748774c 34b0bcb5 391c0cb3 4ed8aa4a 5b9cca4f 682e6ff3 748f82ee 78a5636f 84c87814 8cc70208 90befffa a4506ceb bef9a3f7 c67178f2""".split()]
IV = [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19]
rotr = lambda v, n: ((v >> n) | (v << (32 - n))) & M32
def sha_round(v, t, w):
    a, b, c, d, e, f, g, h = v
    t1 = (h + (rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)) + ((e & f) ^ (~e & g & M32)) + K[t] + w) & M32
    t2 = ((rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)) + ((a & b) ^ (a & c) ^ (b & c))) & M32
    return [(t1 + t2) & M32, a, b, c, (d + t1) & M32, e, f, g]
def schedule(block):
    w = list(struct.unpack(">16I", block))
    for t in range(16, 64):
        s0 = rotr(w[t-15], 7) ^ rotr(w[t-15], 18) ^ (w[t-15] >> 3); s1 = rotr(w[t-2], 17) ^ rotr(w[t-2], 19) ^ (w[t-2] >> 10)
        w.append((w[t-16] + s0 + w[t-7] + s1) & M32)
    return w
blk = b"abc" + b"\x80" + b"\x00" * 52 + struct.pack(">Q", 24)
v = IV[:]
for t, w in enumerate(schedule(blk)): v = sha_round(v, t, w)
assert b"".join(struct.pack(">I", (x + y) & M32) for x, y in zip(IV, v)) == hashlib.sha256(b"abc").digest()

class Sha(Bench):
    name = "sha256_compress"
    ins = [("reset",1),("start",1),("round_idx",6),("w_value",32),("input_valid",1)]
    outs = [("busy",1),("done",1)] + [(f"hash{i}",32) for i in range(8)]
    def reset_state(self):
        self.v = IV[:]; self.busy = 0; self.done = 0; self.ph = 0; self.lat = None; self.just = False
        self.plan = [(t, w) for t, w in enumerate(schedule(blk))]; self.full = True
    def stim(self, i):
        r = self.rng
        if i < 2: return dict(reset=1, start=1, round_idx=5, w_value=7, input_valid=1)
        if self.full:
            if self.busy or self.just or not self.plan:
                if not self.plan and not self.busy: self.full = False
                return dict(reset=0, start=r.randrange(2) if self.busy else 0, round_idx=r.randrange(64), w_value=r.getrandbits(32), input_valid=r.randrange(2) if self.busy else 0)
            t, w = self.plan.pop(0)
            return dict(reset=0, start=1, round_idx=t, w_value=w, input_valid=1)
        if self.just: return dict(reset=0, start=0, round_idx=r.randrange(64), w_value=r.getrandbits(32), input_valid=r.randrange(2))
        return dict(reset=int(r.random() < 0.003), start=int(r.random() < 0.7), round_idx=r.randrange(64), w_value=r.getrandbits(32), input_valid=int(r.random() < 0.7))
    def step(self, x):
        self.just = False
        if x["reset"]: self.v = IV[:]; self.busy = 0; self.done = 0; self.ph = 0; self.lat = None
        else:
            self.done = 0
            if self.busy:
                self.ph += 1
                if self.ph == 3:
                    self.v = sha_round(self.v, *self.lat); self.busy = 0; self.done = 1; self.just = True
            elif x["start"] and x["input_valid"]:
                self.busy = 1; self.ph = 0; self.lat = (x["round_idx"], x["w_value"])
        o = dict(busy=self.busy, done=self.done); o.update({f"hash{i}": self.v[i] for i in range(8)})
        return o, {}

class Traffic(Bench):
    name = "traffic"
    ins = [("reset",1),("east_sensor",1),("west_sensor",1),("north_sensor",1),("south_sensor",1),("emergency",1)]
    outs = [(f"{d}_{c}",1) for c in ("green","yellow","red") for d in ("east","west","north","south")]
    def reset_state(self): self.ph = "G"; self.pair = 0; self.n = 0; self.seen = False; self.sens = [0]*4; self.hold = 0; self.em = 0
    def stim(self, i):
        r = self.rng
        if self.hold == 0:
            self.sens = r.choice([[0,0,0,0],[1,0,0,0],[0,0,1,0],[0,1,0,1],[1,1,1,1],[r.randrange(2) for _ in range(4)]]); self.hold = r.choice([1,2,3,5,9,14,25,40])
        self.hold -= 1
        if self.em == 0 and r.random() < 0.012: self.em = r.choice([1, 2])
        e = int(self.em > 0); self.em = max(0, self.em - 1)
        return dict(reset=int(i < 2 or r.random() < 0.002), east_sensor=self.sens[0], west_sensor=self.sens[1], north_sensor=self.sens[2], south_sensor=self.sens[3], emergency=e)
    def begin_green(self, pair, w):
        self.pair = pair; self.n = 0; self.seen = False
        self.ph = "Y" if (w[1 - pair] and not w[pair]) else "G"
    def step(self, x):
        w = [x["east_sensor"] | x["west_sensor"], x["north_sensor"] | x["south_sensor"]]
        if x["reset"]: self.ph = "G"; self.pair = 0; self.n = 0; self.seen = False
        elif x["emergency"] and self.ph != "R": self.ph = "R"; self.n = 0
        else:
            self.n += 1
            if self.ph == "R":
                if self.n == 5: self.begin_green(0, w)
            elif self.ph == "Y":
                if self.n == 3: self.begin_green(1 - self.pair, w)
            else:
                cond = w[1 - self.pair] and not w[self.pair]
                if cond: self.seen = True
                if (self.seen and self.n >= 8) or self.n == 20: self.ph = "Y"; self.n = 0
        col = {"G": "green", "Y": "yellow"}
        o = {k: 0 for k, _ in self.outs}
        for p, dirs in enumerate((("east", "west"), ("north", "south"))):
            c = "red" if (self.ph == "R" or p != self.pair) else col[self.ph]
            for dname in dirs: o[f"{dname}_{c}"] = 1
        return o, {}

ALL = [Hazard, Pid, Crc, Vent, Auto, Sha, Traffic]

def emit(cls, n, seed, outdir):
    b = cls(); rows = b.run(n, seed)
    iw = sum(w for _, w in b.ins); ow = sum(w for _, w in b.outs)
    def pack(d, ports, dflt=0):
        v = 0
        for name, w in ports: v = (v << w) | (d.get(name, dflt) & ((1 << w) - 1))
        return v
    with open(f"{outdir}/{b.name}.vec", "w") as f:
        for x, o, m in rows:
            mask = {name: (1 << w) - 1 for name, w in b.outs}; mask.update(m)
            f.write(f"{pack(x, b.ins):x} {pack(o, b.outs):x} {pack(mask, b.outs):x}\n")
    conns = [".clk(clk)"]; pos = iw
    for name, w in b.ins: pos -= w; conns.append(f".{name}(in[{pos + w - 1}:{pos}])")
    pos = ow
    for name, w in b.outs: pos -= w; conns.append(f".{name}(out[{pos + w - 1}:{pos}])")
    open(f"{outdir}/{b.name}_tb.v", "w").write(f"""`timescale 1ns/1ps
module tb;
reg clk = 0; reg [{iw-1}:0] in; wire [{ow-1}:0] out; reg [{ow-1}:0] ex, mk;
TopModule dut({", ".join(conns)});
integer f, r, n, err;
initial begin
  n = 0; err = 0; f = $fopen("{outdir}/{b.name}.vec", "r");
  while (!$feof(f)) begin
    r = $fscanf(f, "%h %h %h\\n", in, ex, mk);
    #1 clk = 1; #1;
    if (((out ^ ex) & mk) !== 0) begin err = err + 1; if (err <= 3) $display("MISMATCH cycle %0d in=%h out=%h exp=%h mask=%h", n, in, out, ex, mk); end
    #1 clk = 0; #1; n = n + 1;
  end
  $display("RESULT {b.name} cycles=%0d errors=%0d", n, err); $finish;
end
endmodule
""")
    return b.name

if __name__ == "__main__":
    for cls in ALL:
        print(emit(cls, int(sys.argv[1]), int(sys.argv[2]), sys.argv[3]))
