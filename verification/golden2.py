"""Reference models for enc_8b10b (cycle-exact), bayer_demosaic and matrix_inverse (protocol checkers)."""
import random
from fractions import Fraction
import golden

# ---------------- 8b/10b ----------------
# RD- encodings; RD+ is the complement for unbalanced codes and for the special balanced pairs.
T5 = ["100111", "011101", "101101", "110001", "110101", "101001", "011001", "111000",
      "111001", "100101", "010101", "110100", "001101", "101100", "011100", "010111",
      "011011", "100011", "010011", "110010", "001011", "101010", "011010", "111010",
      "110011", "100110", "010110", "110110", "001110", "101110", "011110", "101011"]
T3 = ["1011", "1001", "0101", "1100", "1101", "1010", "0110", "1110"]
A7 = "0111"
KCODES = {(28, 0): "0011110100", (28, 1): "0011111001", (28, 2): "0011110101", (28, 3): "0011110011",
          (28, 4): "0011110010", (28, 5): "0011111010", (28, 6): "0011110110", (28, 7): "0011111000",
          (23, 7): "1110101000", (27, 7): "1101101000", (29, 7): "1011101000", (30, 7): "0111101000"}
comp = lambda b: "".join("1" if c == "0" else "0" for c in b)

def sub(code_rdm, rd, special=False):
    ones = code_rdm.count("1"); n = len(code_rdm)
    if 2 * ones == n and not special: return code_rdm, rd
    word = code_rdm if rd < 0 else comp(code_rdm)
    o = word.count("1")
    return word, (rd if 2 * o == n else (1 if 2 * o > n else -1))

def enc(byte, k, rd):
    x, y = byte & 31, byte >> 5
    if k:
        if (x, y) not in KCODES: return None, rd
        w = KCODES[(x, y)] if rd < 0 else comp(KCODES[(x, y)])
        o = w[:6].count("1"); rd1 = rd if o == 3 else (1 if o > 3 else -1)
        o = w[6:].count("1"); rd2 = rd1 if o == 2 else (1 if o > 2 else -1)
        return w, rd2
    a, rd = sub(T5[x], rd, special=(x == 7))
    if y == 7 and ((rd < 0 and x in (17, 18, 20)) or (rd > 0 and x in (11, 13, 14))):
        b, rd = sub(A7, rd)
    else:
        b, rd = sub(T3[y], rd, special=(y == 3))
    return a + b, rd

def _selfcheck():
    assert enc(0x00, 0, -1)[0] == "100111" + "0100"
    assert enc(0xBC, 1, -1)[0] == "0011111010"
    stream, rd, rng = "", -1, random.Random(5)
    for i in range(200000):
        k = rng.random() < 0.1
        b = rng.choice([x | (y << 5) for (x, y) in KCODES]) if k else rng.randrange(256)
        w, rd2 = enc(b, k, rd)
        o = w.count("1"); assert o in (4, 5, 6), (b, k, w)
        d = (1 if rd > 0 else -1) + (o - 5)
        assert rd2 == (rd if o == 5 else (1 if o > 5 else -1)), (b, k, w, rd)
        if not (k and (b & 31) != 28 and (b >> 5) == 7): stream += w
        rd = rd2
    import re
    assert not re.search("0{6,}|1{6,}", stream), "run length > 5"
_selfcheck()

class Enc8b10b(golden.Bench):
    name = "enc_8b10b"
    ins = [("reset", 1), ("data_valid", 1), ("data_in", 8), ("is_k_char", 1)]
    outs = [("code_valid", 1), ("code_out", 10), ("disparity_err", 1)]
    def reset_state(self): self.rd = -1; self.pend = None; self.o = dict(code_valid=0, code_out=0, disparity_err=0); self.burst = 0
    def stim(self, i):
        r = self.rng
        if i < 2 or r.random() < 0.002: return dict(reset=1, data_valid=r.randrange(2), data_in=r.randrange(256), is_k_char=r.randrange(2))
        if self.burst <= 0: self.burst = r.choice([1, 2, 5, 20, 60]); self.p = r.choice([1.0, 1.0, 0.7, 0.3])
        self.burst -= 1
        dv = int(r.random() < self.p)
        kk = r.random()
        if kk < 0.12: k = 1; b = r.choice([x | (y << 5) for (x, y) in KCODES])
        elif kk < 0.16: k = 1; b = r.randrange(256)
        else:
            k = 0; b = r.choice([r.randrange(256), r.choice([17, 18, 20, 11, 13, 14]) | (7 << 5), 7 | (r.randrange(8) << 5), r.randrange(32) | (3 << 5)])
        return dict(reset=0, data_valid=dv, data_in=b, is_k_char=k)
    def step(self, x):
        if x["reset"]:
            self.rd = -1; self.pend = None; self.o = dict(code_valid=0, code_out=0, disparity_err=0)
        else:
            if self.pend is not None:
                b, k = self.pend
                w, rd2 = enc(b, k, self.rd)
                if w is None: self.o = dict(code_valid=1, code_out=0, disparity_err=1)
                else: self.o = dict(code_valid=1, code_out=(int(w[6:], 2) << 6) | int(w[:6], 2), disparity_err=0); self.rd = rd2
            else:
                self.o = dict(code_valid=0, code_out=0, disparity_err=0)
            self.pend = (x["data_in"], x["is_k_char"]) if x["data_valid"] else None
        m = {} if (self.o["code_valid"] and not self.o["disparity_err"]) else {"code_out": 0}
        return dict(self.o), m

# ---------------- Bayer demosaic ----------------
def bayer_ref(img):
    H = W = 64
    def px(r, c):
        r = 1 if r < 0 else (62 if r > 63 else r); c = 1 if c < 0 else (62 if c > 63 else c)
        return img[r][c]
    a4 = lambda a, b, c, d: (a + b + c + d + 2) >> 2
    a2 = lambda a, b: (a + b + 1) >> 1
    out = []
    for r in range(H):
        for c in range(W):
            p = px(r, c); lr = (px(r, c - 1), px(r, c + 1)); ud = (px(r - 1, c), px(r + 1, c))
            dg = (px(r - 1, c - 1), px(r - 1, c + 1), px(r + 1, c - 1), px(r + 1, c + 1))
            if r % 2 == 0 and c % 2 == 0: out.append((p, a4(*lr, *ud), a4(*dg)))
            elif r % 2 == 0: out.append((a2(*lr), p, a2(*ud)))
            elif c % 2 == 0: out.append((a2(*ud), p, a2(*lr)))
            else: out.append((a4(*dg), a4(*lr, *ud), p))
    return out

def _bayer_crosscheck():
    import numpy as np
    rng = np.random.default_rng(3); img = rng.integers(0, 256, (64, 64))
    P = np.pad(img, 1, mode="reflect")
    s = lambda dr, dc: P[1 + dr:65 + dr, 1 + dc:65 + dc]
    lrud = (s(0, -1) + s(0, 1) + s(-1, 0) + s(1, 0) + 2) >> 2; dg = (s(-1, -1) + s(-1, 1) + s(1, -1) + s(1, 1) + 2) >> 2
    lr = (s(0, -1) + s(0, 1) + 1) >> 1; ud = (s(-1, 0) + s(1, 0) + 1) >> 1
    R, G, B = np.zeros_like(img), np.zeros_like(img), np.zeros_like(img)
    ee = np.zeros((64, 64), bool); ee[0::2, 0::2] = True; eo = np.zeros_like(ee); eo[0::2, 1::2] = True
    oe = np.zeros_like(ee); oe[1::2, 0::2] = True; oo = np.zeros_like(ee); oo[1::2, 1::2] = True
    R[ee], G[ee], B[ee] = img[ee], lrud[ee], dg[ee]
    R[eo], G[eo], B[eo] = lr[eo], img[eo], ud[eo]
    R[oe], G[oe], B[oe] = ud[oe], img[oe], lr[oe]
    R[oo], G[oo], B[oo] = dg[oo], lrud[oo], img[oo]
    ref = bayer_ref(img.tolist())
    assert ref == list(zip(R.flatten().tolist(), G.flatten().tolist(), B.flatten().tolist()))
try: _bayer_crosscheck()
except ImportError: pass

class Bayer:
    name = "bayer_demosaic"
    def emit(self, seed, outdir):
        rng = random.Random(seed)
        frames = [[[rng.randrange(256) for _ in range(64)] for _ in range(64)],
                  [[(r * 4 + c * 3) & 255 for c in range(64)] for r in range(64)],
                  [[rng.choice([0, 255]) for _ in range(64)] for _ in range(64)]]
        lines = []
        cyc = 0; self.frames = []
        def put(rst, fs, pv, p): lines.append(f"{rst:x} {fs:x} {pv:x} {p:02x}")
        for _ in range(4): put(1, 0, 0, rng.randrange(256))
        for _ in range(3): put(0, 0, 0, rng.randrange(256))
        for img in frames:
            put(0, 1, 0, rng.randrange(256))
            first = len(lines)
            for r in range(64):
                for c in range(64): put(0, 0, 1, img[r][c])
            self.frames.append((first, img))
            for _ in range(320): put(0, 0, 0, rng.randrange(256))
        open(f"{outdir}/bayer_demosaic.stim", "w").write("\n".join(lines) + "\n")
        open(f"{outdir}/bayer_demosaic_tb.v", "w").write(f"""`timescale 1ns/1ps
module tb;
reg clk = 0, reset, frame_start, pixel_valid; reg [7:0] pixel; reg [3:0] a, b, c; reg [7:0] d;
wire rgb_valid; wire [7:0] r, g, bb;
TopModule dut(.clk(clk), .reset(reset), .pixel_valid(pixel_valid), .pixel(pixel), .frame_start(frame_start), .rgb_valid(rgb_valid), .r(r), .g(g), .b(bb));
integer f, o, n, k;
initial begin
  n = 0; f = $fopen("{outdir}/bayer_demosaic.stim", "r"); o = $fopen("out.txt", "w");
  while (!$feof(f)) begin
    k = $fscanf(f, "%h %h %h %h\\n", a, b, c, d); reset = a[0]; frame_start = b[0]; pixel_valid = c[0]; pixel = d;
    #1 clk = 1; #1;
    if (rgb_valid !== 1'b0) $fdisplay(o, "%0d %b %h %h %h", n, rgb_valid, r, g, bb);
    #1 clk = 0; #1; n = n + 1;
  end
  $fclose(o); $display("DONE bayer_demosaic cycles=%0d", n); $finish;
end
endmodule
""")
    def check(self, outfile):
        ev = []
        for ln in open(outfile):
            p = ln.split()
            if p[1] != "1": return "FAIL", 1, f"rgb_valid is X/Z at cycle {p[0]}"
            ev.append((int(p[0]), tuple(int(v, 16) if all(ch in "0123456789abcdefABCDEF" for ch in v) else -1 for v in p[2:5])))
        errs, first = 0, ""
        idx = 0
        for fi, (start, img) in enumerate(self.frames):
            ref = bayer_ref(img); last_pix = start + 4095
            got = ev[idx:idx + 4096]; idx += 4096
            if len(got) < 4096:
                return "FAIL", errs + 4096 - len(got), first or f"frame {fi}: only {len(got)} of 4096 results"
            for k, (cyc, rgb) in enumerate(got):
                rr, cc = divmod(k, 64); need = start + min(rr + 1, 63) * 64 + min(cc + 1, 63)
                bad = None
                if rgb != ref[k]: bad = f"frame {fi} pixel ({rr},{cc}) cycle {cyc}: got rgb={rgb} exp={ref[k]}"
                elif cyc < need: bad = f"frame {fi} pixel ({rr},{cc}) emitted at cycle {cyc} before its window was received (cycle {need})"
                elif cyc > last_pix + 200: bad = f"frame {fi} pixel ({rr},{cc}) emitted {cyc - last_pix} cycles after the last pixel (limit 200)"
                if bad: errs += 1; first = first or bad
        if idx < len(ev): errs += len(ev) - idx; first = first or f"{len(ev) - idx} extra results"
        return ("PASS" if errs == 0 else "FAIL"), errs, first

# ---------------- Matrix inverse ----------------
def inv_exact(M):
    n = len(M); A = [[Fraction(v) for v in row] + [Fraction(int(i == j)) for j in range(n)] for i, row in enumerate(M)]
    for c in range(n):
        p = next(r for r in range(c, n) if A[r][c] != 0); A[c], A[p] = A[p], A[c]
        pv = A[c][c]; A[c] = [v / pv for v in A[c]]
        for r in range(n):
            if r != c and A[r][c] != 0:
                f = A[r][c]; A[r] = [a - f * b for a, b in zip(A[r], A[c])]
    return [row[n:] for row in A]

def trunc(q):
    v = q.numerator // q.denominator
    return v + 1 if (v < 0 and v * q.denominator != q.numerator) else v

class MatInv:
    name = "matrix_inverse"
    def make(self, rng):
        mats = []
        def ok(M):
            try: inv = inv_exact(M)
            except StopIteration: return None
            out = [[trunc(65536 * v) for v in row] for row in inv]
            return out if all(-32768 <= v <= 32767 for row in out for v in row) else None
        fixed = [[[256]], [[-512]], [[64]], [[256, 0], [0, 256]], [[0, 256], [256, 0]], [[384, 128], [-256, 640]],
                 [[256 * (i == j) for j in range(10)] for i in range(10)]]
        for M in fixed:
            o = ok(M); assert o is not None, M; mats.append((M, o))
        sizes = [1, 2, 2, 3, 3, 3, 4, 4, 5, 5, 6, 7, 8, 9, 10, 10, 3, 4, 6, 10]
        for t, n in enumerate(sizes):
            while True:
                if t % 3 == 0:
                    M = [[rng.randint(-900, 900) for _ in range(n)] for _ in range(n)]
                else:
                    M = [[(rng.choice([-1, 1]) * rng.randint(200 * n + 100, 200 * n + 4000)) if i == j else rng.randint(-200, 200) for j in range(n)] for i in range(n)]
                o = ok(M)
                if o is not None: mats.append((M, o)); break
        return mats
    def emit(self, seed, outdir):
        rng = random.Random(seed)
        self.mats = self.make(rng)
        items = []
        for i, (M, o) in enumerate(self.mats):
            items.append((M, o, 0, rng.randint(1, 3)))
            if i in (5, 14):
                A = [[rng.randint(-400, 400) + (600 if r == c else 0) for c in range(4)] for r in range(4)]
                items.append((A, None, rng.choice([1, 7, 40]), 1))
        self.items = items
        with open(f"{outdir}/matrix_inverse.stim", "w") as f:
            for M, o, abort, gap in items:
                n = len(M); f.write(f"{n:x} {abort:x} {gap:x} " + " ".join(f"{v & 0xffff:04x}" for row in M for v in row) + "\n")
        open(f"{outdir}/matrix_inverse_tb.v", "w").write(f"""`timescale 1ns/1ps
module tb;
reg clk = 0, reset = 1, in_valid = 0; reg signed [15:0] in_data = 0;
wire out_valid; wire signed [15:0] out_data;
TopModule dut(.clk(clk), .reset(reset), .in_valid(in_valid), .in_data(in_data), .out_valid(out_valid), .out_data(out_data));
integer f, o, n, k, nn, ab, gp, i, w, cnt;
reg [15:0] el [0:99];
task tick; begin #1 clk = 1; #1; if (out_valid !== 1'b0) $fdisplay(o, "O %0d %b %h", n, out_valid, out_data); #1 clk = 0; #1; n = n + 1; end endtask
initial begin
  n = 0; f = $fopen("{outdir}/matrix_inverse.stim", "r"); o = $fopen("out.txt", "w");
  repeat (4) tick; reset = 0; repeat (2) tick;
  k = $fscanf(f, "%h %h %h", nn, ab, gp);
  while (k == 3) begin
    for (i = 0; i < nn * nn; i = i + 1) k = $fscanf(f, "%h", el[i]);
    $fdisplay(o, "S %0d", n);
    for (i = 0; i < nn * nn; i = i + 1) begin in_valid = 1; in_data = el[i]; tick; end
    in_valid = 0; in_data = 16'hxxxx;
    $fdisplay(o, "E %0d", n - 1);
    if (ab != 0) begin
      repeat (ab) tick; reset = 1; tick; reset = 0; $fdisplay(o, "R %0d", n - 1); repeat (3) tick;
    end else begin
      w = 0; while (out_valid !== 1'b1 && w < 1000100) begin tick; w = w + 1; end
      if (out_valid !== 1'b1) begin $fdisplay(o, "T %0d", n); $fclose(o); $display("DONE matrix_inverse timeout"); $finish; end
      cnt = 0; while (out_valid === 1'b1 && cnt < nn * nn + 50) begin tick; cnt = cnt + 1; end
      repeat (gp) tick;
    end
    k = $fscanf(f, "%h %h %h", nn, ab, gp);
  end
  repeat (20) tick;
  $fclose(o); $display("DONE matrix_inverse cycles=%0d", n); $finish;
end
endmodule
""")
    def check(self, outfile):
        ev = [ln.split() for ln in open(outfile)]
        errs, first = 0, ""
        def bad(msg):
            nonlocal errs, first
            errs += 1; first = first or msg
        j = 0; mi = 0
        outs_seen = []
        cur = None
        for e in ev:
            if e[0] == "S": cur = {"start": int(e[1]), "outs": []}; outs_seen.append(cur)
            elif e[0] == "E": cur["end"] = int(e[1])
            elif e[0] == "R": cur["reset"] = int(e[1])
            elif e[0] == "T": cur["timeout"] = True
            elif e[0] == "O":
                if e[2] != "1": bad(f"out_valid is X/Z at cycle {e[1]}"); continue
                v = int(e[3], 16) if all(ch in "0123456789abcdef" for ch in e[3].lower()) else None
                if cur is None: bad(f"out_valid high before any input (cycle {e[1]})"); continue
                cur["outs"].append((int(e[1]), v))
        if len(outs_seen) != len(self.items):
            return "FAIL", errs + 1, first or f"testbench stopped after {len(outs_seen)} of {len(self.items)} matrices"
        for k, ((M, o, abort, gap), rec) in enumerate(zip(self.items, outs_seen)):
            n = len(M)
            if rec.get("timeout"): return "FAIL", errs + 1, first or f"matrix {k} (n={n}): no output within 1,000,000 cycles"
            outs = rec["outs"]
            early = [c for c, _ in outs if c <= rec["end"]]
            if early: bad(f"matrix {k}: out_valid high while the input was still arriving (cycle {early[0]})")
            if abort:
                if any(c > rec["end"] for c, _ in outs): bad(f"matrix {k}: output produced although reset was asserted during the computation")
                continue
            if len(outs) != n * n: bad(f"matrix {k} (n={n}): out_valid high for {len(outs)} cycles, expected {n * n}"); continue
            cyc = [c for c, _ in outs]
            if cyc != list(range(cyc[0], cyc[0] + n * n)): bad(f"matrix {k} (n={n}): out_valid not consecutive")
            if cyc[0] - rec["end"] > 1000000: bad(f"matrix {k}: first output after {cyc[0] - rec['end']} cycles")
            exp = [v & 0xffff for row in o for v in row]
            for idx, ((c, v), x) in enumerate(zip(outs, exp)):
                if v != x:
                    sv = None if v is None else (v - 65536 if v >= 32768 else v); sx = x - 65536 if x >= 32768 else x
                    bad(f"matrix {k} (n={n}) element ({idx // n},{idx % n}): got {sv} exp {sx} (raw Q8.8)")
        return ("PASS" if errs == 0 else "FAIL"), errs, first

CYCLE_EXACT = [Enc8b10b]
PROTOCOL = {"bayer_demosaic": Bayer, "matrix_inverse": MatInv}
