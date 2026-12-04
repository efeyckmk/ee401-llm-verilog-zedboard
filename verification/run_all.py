"""
Run every LLM / manual design in a folder against the reference models.

Usage (from this folder):
    python run_all.py <codes_folder> [--tool xsim|iverilog] [--cycles 250000]

File names must look like  <who>_<design>.v  or  <who>_<design>.sv
    e.g. chatgpt_crc.v, gemini_traffic.v, claude_pid_controller.v, manual_crc.v
Writes results.csv next to this script.
"""
import argparse, csv, os, re, shutil, subprocess, sys, time
from pathlib import Path
import golden, golden2

HERE = Path(__file__).resolve().parent
EXACT = golden.ALL + golden2.CYCLE_EXACT
DESIGNS = {cls.name: cls for cls in EXACT}
PROTO = {k: v() for k, v in golden2.PROTOCOL.items()}
ORDER = ["pipeline_hazard", "crc", "ventilation", "pid_controller", "autopilot", "traffic",
         "sha256_compress", "enc_8b10b", "bayer_demosaic", "matrix_inverse"]

def sh(cmd, cwd, timeout=1800):
    try:
        p = subprocess.run(cmd, cwd=cwd, shell=True, capture_output=True, text=True, timeout=timeout)
        return p.returncode, p.stdout + p.stderr
    except subprocess.TimeoutExpired:
        return -1, "TIMEOUT"

def tool_available(t):
    return shutil.which("xvlog" if t == "xsim" else "iverilog") is not None

def run_xsim(tb, dut, work):
    sv = "--sv " if dut.suffix == ".sv" else ""
    rc, out = sh(f'xvlog "{tb}"', work)
    if rc: return "COMPILE_ERROR", out
    rc, out = sh(f'xvlog {sv}"{dut}"', work)
    if rc: return "COMPILE_ERROR", out
    rc, out = sh("xelab -debug off --timescale 1ns/1ps tb -s snap", work)
    if rc: return "COMPILE_ERROR", out
    rc, out = sh("xsim snap -R", work)
    return ("OK" if ("RESULT" in out or "DONE" in out) else "SIM_ERROR"), out

def run_iverilog(tb, dut, work):
    std = "-g2012" if dut.suffix == ".sv" else "-g2005"
    rc, out = sh(f'iverilog {std} -o sim.vvp "{tb}" "{dut}"', work)
    if rc: return "COMPILE_ERROR", out
    rc, out = sh("vvp -n sim.vvp", work)
    return ("OK" if ("RESULT" in out or "DONE" in out) else "SIM_ERROR"), out

SV_PATTERNS = {"logic": r"\blogic\b", "always_ff": r"\balways_ff\b", "always_comb": r"\balways_comb\b",
               "typedef": r"\btypedef\b", "enum": r"\benum\b", "int": r"\bint\b", "bit": r"\bbit\b",
               "unique/priority": r"\b(unique|priority)\b", "'0/'1 fill": r"[^\w']'[01]\b", "++/--": r"\+\+|--(?!-)",
               "+=": r"[-+*/|&^]=(?!=)", "struct": r"\bstruct\b", "interface": r"\binterface\b"}

def strict_2005(dut, work):
    src = re.sub(r"//.*|/\*.*?\*/", "", Path(dut).read_text(errors="ignore"), flags=re.S)
    found = [k for k, p in SV_PATTERNS.items() if re.search(p, src)]
    return "yes" if not found else "no: " + ", ".join(found)

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("codes")
    ap.add_argument("--tool", choices=["xsim", "iverilog"])
    ap.add_argument("--cycles", type=int, default=250000)
    ap.add_argument("--seed", type=int, default=77)
    a = ap.parse_args()
    tool = a.tool or ("iverilog" if tool_available("iverilog") else "xsim")
    if not tool_available(tool):
        sys.exit(f"{tool} not found on PATH. For xsim, run this from the Vivado command prompt "
                 f"(or call C:\\Xilinx\\2025.1\\Vivado\\settings64.bat first).")
    tbdir = HERE / "tb"; tbdir.mkdir(exist_ok=True)
    for cls in EXACT:
        golden.emit(cls, a.cycles, a.seed, tbdir.as_posix())
    for p in PROTO.values():
        p.emit(a.seed, tbdir.as_posix())
    for t in tbdir.glob("*_tb.v"):
        t.write_text("".join(l for l in t.read_text().splitlines(True) if not l.startswith("`timescale")))
    files = sorted(p for p in Path(a.codes).iterdir() if p.suffix in (".v", ".sv"))
    rows = []
    for f in files:
        m = re.match(r"([A-Za-z0-9]+)_(.+)$", f.stem)
        who, design = (m.group(1), m.group(2)) if m else ("?", f.stem)
        row = dict(model=who, design=design, file=f.name, language="SystemVerilog" if f.suffix == ".sv" else "Verilog")
        work = HERE / "work" / f.stem; work.mkdir(parents=True, exist_ok=True)
        if (work / "out.txt").exists(): (work / "out.txt").unlink()
        row["verilog2005_ok"] = strict_2005(f.resolve(), work)
        src = f.read_text(errors="ignore")
        mm = re.search(r"^\s*module\s+(\w+)", src, flags=re.M)
        row["module_name"] = mm.group(1) if mm else "?"
        dut = f.resolve()
        if mm and mm.group(1) != "TopModule":
            # harness adaptation only: the LLM file itself is not changed
            dut = (work / ("dut" + f.suffix)).resolve()
            dut.write_text(re.sub(r"\bmodule\s+" + mm.group(1) + r"\b", "module TopModule", src, count=1))
        if design not in DESIGNS and design not in PROTO:
            row.update(status="NO_TESTBENCH_YET", cycles="", errors="", seconds="")
            print(f"{f.name:40s} no testbench yet"); rows.append(row); continue
        tb = (tbdir / f"{design}_tb.v").resolve()
        t0 = time.time()
        st, out = (run_xsim if tool == "xsim" else run_iverilog)(tb, dut, work)
        (work / "log.txt").write_text(out)
        r = re.search(r"RESULT \S+ cycles=(\d+) errors=(\d+)", out)
        if design in PROTO:
            d = re.search(r"DONE \S+ (cycles=(\d+)|timeout)", out)
            if st in ("OK", "SIM_ERROR") and d and (work / "out.txt").exists():
                st, err, msg = PROTO[design].check(work / "out.txt")
                row.update(cycles=d.group(2) or "timeout", errors=err, protocol_first_error=msg)
            else:
                row.update(cycles="", errors="")
        elif st == "OK" and r:
            cyc, err = int(r.group(1)), int(r.group(2))
            st = "PASS" if err == 0 else "FAIL"
            row.update(cycles=cyc, errors=err)
        else:
            row.update(cycles="", errors="")
        row.update(status=st, seconds=round(time.time() - t0, 1))
        first = re.search(r"MISMATCH.*", out)
        row["first_mismatch"] = row.pop("protocol_first_error", "") or (first.group(0)[:160] if first else "")
        if st == "COMPILE_ERROR":
            err_line = next((l for l in out.splitlines() if re.search(r"error|ERROR", l)), "")
            row["first_mismatch"] = err_line.strip()[:160]
        print(f"{f.name:40s} {st:14s} errors={row['errors']}")
        rows.append(row)
    rows.sort(key=lambda r: (ORDER.index(r["design"]) if r["design"] in ORDER else 99, r["model"]))
    keys = ["model", "design", "file", "module_name", "language", "verilog2005_ok", "status", "cycles", "errors", "seconds", "first_mismatch"]
    with open(HERE / "results.csv", "w", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=keys, extrasaction="ignore"); w.writeheader(); w.writerows(rows)
    print(f"\nwrote {HERE / 'results.csv'}  (tool: {tool}; logs in work/<file>/log.txt)")

if __name__ == "__main__":
    main()
