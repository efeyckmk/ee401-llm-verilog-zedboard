# Digital Hardware Design and Implementation on ZedBoard

EE 401 graduation project, Özyeğin University, Fall 2026
Student: Efe Ayçakmak · Supervisor: Prof. İlker Hamzaoğlu

This repository contains everything needed to repeat the experiments of the progress report. Ten digital circuits were specified in natural language, designed by three LLMs (ChatGPT, Gemini and Claude) and by the student, verified in simulation against Python reference models, implemented with Vivado on the Zynq-7020 and tested on a ZedBoard.

## Contents

| Folder | Content |
|---|---|
| `specs/` | Master prompt and the ten design specifications, exactly as sent to the LLMs |
| `llm_designs/` | The 30 LLM designs exactly as returned (first answer, no edits). `chatgpt_without_master_prompt/` is an excluded first run without the master prompt |
| `student_designs/` | Seven designs written by the student with LLM assistance |
| `verification/` | Python reference models (`golden.py`, `golden2.py`), test runner (`run_all.py`), Vivado implementation script (`vivado_ppa.tcl`) and `calistir.bat` |
| `board_test/` | ZedBoard test packages: `random_inputs/` (LFSR stimulus, 28 LLM designs), `protocol_inputs/` (valid frames and matrices for Bayer and matrix inverse) and `student_designs/` |
| `tools/` | `mutation_test.py`, which inserts one line errors into passing designs and checks that the testbenches detect them |
| `results/` | Raw result files: `llm_simulation_results.csv`, `llm_ppa_results.csv`, `board_random_*.csv` (28 LLM designs, LFSR inputs), `board_protocol_*.csv` (Bayer and matrix with valid inputs), `student_*.csv`, `mutation_test.csv` and `board_photos/` (PASS and FAIL examples) |

## Notes on the designs

* LLM designs were generated with ChatGPT (GPT-6.2, high), Gemini (Neon, high) and Claude (Opus 5.5, high), memory off, one new chat per problem.
* For `matrix_inverse` the Gemini and Claude designs come from the second answer in the same chat (first answer: technical error for Gemini, stopped after more than 20 minutes for Claude).
* The student designs were written with LLM assistance and are reported as a separate category, not as an expert baseline.
* The reference models, testbench generator, board harness and scripts were developed with the help of an AI coding assistant and validated as described in the report (known check values, independent implementations, mutation test).

## Requirements

* Windows PC with Vivado 2025.1 (ML Standard Edition is enough for the XC7Z020)
* Python 3 (standard library only)
* Optional: Icarus Verilog for a second simulator and for the mutation test
* ZedBoard with its power supply and a micro USB cable on the PROG connector

## How to run

### 1. Simulation

```
call C:\Xilinx\2025.1\Vivado\settings64.bat
cd verification
python run_all.py ..\llm_designs\chatgpt --tool xsim
```

Use any design folder instead of `..\llm_designs\chatgpt`. The script generates the vector files and testbenches in `verification/tb`, simulates every `.v` file in the folder and writes `verification/results.csv`. A design passes with `errors=0`. The first mismatches of a failing design are in `verification/work/<design>/log.txt`. `--tool iverilog` uses Icarus Verilog instead of xsim. Every run overwrites `results.csv`.

### 2. Implementation (LUT, FF, Fmax)

```
vivado -mode batch -source vivado_ppa.tcl -tclargs ../llm_designs/chatgpt
```

The script runs out of context synthesis, place and route with a 10 ns clock for every design and writes `ppa_results.csv` into the design folder. Fmax = 1000 / (10 − WNS) MHz.

### 3. Board test

In `board_test/random_inputs/` (or one of the other two folders):

1. `kart_1_derle.bat` builds one bitstream per design in Vivado batch mode. Each bitstream contains the design, a 64 bit LFSR that drives its inputs, a 32 bit signature register and the expected signature from simulation.
2. `kart_2_yukle.bat` programs the bitstreams one after another, prints the expected LED pattern and asks for the result (`p` or `f`).

LEDs: LD0 test finished, LD1 pass, LD2 fail, LD3 clock running, LD7 to LD4 last hex digit of the signature. BTNC restarts the test. One test takes 2^20 cycles (10.5 ms at 100 MHz).

### 4. Mutation test

After running step 1 once (so that `verification/tb` exists):

```
python tools/mutation_test.py
```

Every line of the output must show `original=0` and a nonzero `mutant` count.

## Results (summary)

| | ChatGPT | Gemini | Claude | Student |
|---|---|---|---|---|
| Simulation | 10/10 | 10/10 | 8/10 | 7/7 |
| Board equal to simulation | 10/10 | 10/10 | 8/8 | 7/7 |

Claude's `traffic` misses the entry skip rule after an emergency and its `enc_8b10b` registers the output one cycle early. With random inputs two designs differ from simulation on the board (Gemini `matrix_inverse`: out of range array access for singular matrices; Claude `bayer_demosaic`: counter not cleared by reset). Both match simulation with valid inputs. Details are in the report.
