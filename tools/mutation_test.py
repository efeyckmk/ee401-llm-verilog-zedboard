import os, re, shutil, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STUDENT = "--student-tb" in sys.argv
TB = os.path.join(ROOT, "verification", "student_tb", "tb") if STUDENT else os.path.join(ROOT, "verification", "tb")
MUTANTS = [
    ("pipeline_hazard", "student_designs/my_pipeline_hazard.v", "ex_mem_regwrite && ex_mem_rd != 0", "ex_mem_regwrite"),
    ("pid_controller", "student_designs/my_pid_controller.v", "if (next_integral > 8191)\n            next_integral = 8191;", "if (next_integral > 8190)\n            next_integral = 8190;"),
    ("crc", "student_designs/my_crc.v", "8'h8C", "8'h8D"),
    ("ventilation", "student_designs/my_ventilation.v", "humidity > 70", "humidity >= 70"),
    ("autopilot", "student_designs/my_autopilot.v", "count == 100", "count == 99"),
    ("autopilot", "student_designs/my_autopilot.v", "eng0_tmp > 1600", "eng0_tmp >= 1600"),
    ("traffic", "llm_designs/chatgpt/chatgpt_traffic.v", "(&count[2:0])", "(&count[2:1])"),
    ("traffic", "llm_designs/chatgpt/chatgpt_traffic.v", "if (count[2]) begin", "if (count[2] & count[0]) begin"),
    ("sha256_compress", "llm_designs/chatgpt/chatgpt_sha256_compress.v", "{hash4[5:0],  hash4[31:6]}", "{hash4[6:0],  hash4[31:7]}"),
    ("enc_8b10b", "llm_designs/chatgpt/chatgpt_enc_8b10b.v", "(x == 5'd17) |", "(x == 5'd16) |"),
]
if STUDENT:
    MUTANTS.append(("bayer_demosaic", "llm_designs/chatgpt/chatgpt_bayer_demosaic.v", "cross_sum[9:2]", "cross_sum[8:1]"))
    MUTANTS.append(("matrix_inverse", "llm_designs/chatgpt/chatgpt_matrix_inverse.v", "div_negative <= mem_rdata[W-1] ^ prev_sign;", "div_negative <= mem_rdata[W-1];"))

def run(design, src):
    work = os.path.join(ROOT, "tools", "mutation_work")
    shutil.rmtree(work, ignore_errors=True)
    os.makedirs(work)
    with open(os.path.join(work, "dut.v"), "w") as f:
        f.write(src)
    tb = os.path.join(TB, f"tb_{design}.v" if STUDENT else f"{design}_tb.v")
    r = subprocess.run(f'iverilog -g2005 -o sim.vvp "{tb}" dut.v && vvp -n sim.vvp', shell=True, cwd=work, capture_output=True, text=True)
    m = re.search(r"errors ?= ?(\d+)", r.stdout)
    first = re.search(r"(?:MISMATCH|ERR) cycle (\d+)", r.stdout)
    return (int(m.group(1)) if m else None), (first.group(1) if first else "-")

if not os.path.isdir(TB):
    sys.exit("Run verification/run_all.py once first, so that verification/tb exists.")
for design, path, old, new in MUTANTS:
    src = open(os.path.join(ROOT, path)).read()
    if old not in src:
        sys.exit(f"{path}: text to change not found")
    e0, _ = run(design, src)
    e1, first = run(design, src.replace(old, new, 1))
    print(f"{design:16} original={e0} mutant={e1} first_error_cycle={first}")
