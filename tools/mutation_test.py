import os, re, shutil, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TB = os.path.join(ROOT, "verification", "tb")
MUTANTS = [
    ("pipeline_hazard", "student_designs/manual_pipeline_hazard.v", "ex_mem_regwrite && ex_mem_rd != 0 && ex_mem_rd == id_ex_rs", "ex_mem_regwrite && ex_mem_rd == id_ex_rs"),
    ("pid_controller", "student_designs/manual_pid_controller.v", "(integ_sum > 32'sd8191) ? 32'sd8191", "(integ_sum > 32'sd8190) ? 32'sd8190"),
    ("crc", "student_designs/manual_crc.v", "8'h8C", "8'h8D"),
    ("ventilation", "student_designs/manual_ventilation.v", "humidity > 70", "humidity >= 70"),
    ("autopilot", "student_designs/manual_autopilot.v", "count == 100", "count == 99"),
    ("autopilot", "student_designs/manual_autopilot.v", "if (eng0_tmp > 1600)", "if (eng0_tmp >= 1600)"),
    ("traffic", "student_designs/manual_traffic.v", "count >= 8", "count >= 7"),
    ("traffic", "student_designs/manual_traffic.v", "if (count == 5)", "if (count == 6)"),
    ("sha256_compress", "student_designs/manual_sha256_compress.v", "{e[5:0], e[31:6]}", "{e[6:0], e[31:7]}"),
    ("enc_8b10b", "llm_designs/chatgpt/chatgpt_enc_8b10b.v", "(x == 5'd17) |", "(x == 5'd16) |"),
]

def run(design, src):
    work = os.path.join(ROOT, "tools", "mutation_work")
    shutil.rmtree(work, ignore_errors=True)
    os.makedirs(work)
    with open(os.path.join(work, "dut.v"), "w") as f:
        f.write(src)
    tb = os.path.join(TB, design + "_tb.v")
    r = subprocess.run(f'iverilog -g2005 -o sim.vvp "{tb}" dut.v && vvp -n sim.vvp', shell=True, cwd=work, capture_output=True, text=True)
    m = re.search(r"errors=(\d+)", r.stdout)
    first = re.search(r"MISMATCH cycle (\d+)", r.stdout)
    return (int(m.group(1)) if m else None), (first.group(1) if first else "-")

if not os.path.isdir(TB):
    sys.exit("Run verification/run_all.py once first, so that verification/tb exists.")
for design, path, old, new in MUTANTS:
    src = open(os.path.join(ROOT, path)).read()
    e0, _ = run(design, src)
    e1, first = run(design, src.replace(old, new, 1))
    print(f"{design:16} original={e0} mutant={e1} first_error_cycle={first}")
