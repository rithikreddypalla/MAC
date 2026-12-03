# Pipelined Booth-Wallace MAC Unit

![HDL](https://img.shields.io/badge/HDL-Verilog-blue)
![Simulator](https://img.shields.io/badge/sim-Icarus%20Verilog-orange)
![Verification](https://img.shields.io/badge/verified-all%2065536%20input%20pairs-brightgreen)

A 3-stage pipelined multiply-accumulate (MAC) unit in Verilog. It multiplies two signed 8-bit numbers with radix-4 Booth encoding, reduces the partial products with a carry-save (Wallace) tree and adds the product into a 32-bit accumulator, accepting a new operand pair on every clock cycle. It is the compute element of the [4x4 systolic array](https://github.com/rithikreddypalla/systolic-array).

## Features

- Signed 8-bit operands, 32-bit accumulator
- **Radix-4 Booth encoding** halves the number of partial products, from 8 to 4
- **Carry-save addition** (two 3:2 compressor levels) reduces four partial products to two without carry propagation
- **3 pipeline registers** with one new operand pair accepted every cycle
- Asynchronous active-high reset that clears the pipeline and the accumulator
- Verified against a software model, including an exhaustive run over every possible input pair

## Architecture

```mermaid
flowchart LR
    IN["a, b<br/>8-bit signed"] --> R1(["input<br/>register"])
    R1 --> BM["Booth multiples<br/>a, -a, 2a, -2a"]
    BM --> R2(["PPG<br/>register"])
    R2 --> PPG["Partial product<br/>generator<br/>4 products"]
    PPG --> CSA1["CSA 3:2"]
    CSA1 --> CSA2["CSA 3:2"]
    CSA2 --> ADD["32-bit adder"]
    ADD --> ACC["accumulate<br/>adder"]
    ACC --> R3(["accumulator<br/>register"])
    R3 --> OUT["result<br/>32-bit"]
    R3 -->|feedback| ACC
```

| Stage | Registered at the end of the stage | Logic after the register |
|---|---|---|
| 1 | Operands `a` and `b` | Sign extension, negation and doubling of `a` to form `a`, `-a`, `2a`, `-2a` |
| 2 | The four Booth multiples and `b` | Partial products, two CSA levels, product adder, accumulate adder |
| 3 | Accumulator | Drives `result` |

The product of an operand pair is visible in `result` after three clock edges. The accumulator keeps adding, so `result` is the running sum of all products since reset.

### Radix-4 Booth encoding

The multiplier `b` is read in overlapping groups of three bits, which select one of five multiples of `a` for each of the four partial products. Each selected multiple is shifted by 0, 2, 4 or 6 bits using wiring only.

| Bits (b[2i+1], b[2i], b[2i-1]) | Partial product |
|---|---|
| 000, 111 | 0 |
| 001, 010 | +a |
| 011 | +2a |
| 100 | -2a |
| 101, 110 | -a |

### Carry-save reduction

Four partial products are compressed to three, then to two, using 3:2 carry-save adders (a bitwise XOR for the sum and a majority function for the carry). A single 32-bit adder then merges the last two terms, so no long carry chain is needed before the reduction is complete.

## Interface

| Port | Width | Direction | Description |
|---|---|---|---|
| `clk` | 1 | in | Clock |
| `rst` | 1 | in | Asynchronous reset, clears all registers and the accumulator |
| `a` | 8 | in | Signed operand |
| `b` | 8 | in | Signed operand, used as the Booth multiplier |
| `result` | 32 | out | Running sum of `a * b` since reset |

## Getting started

**Requirements:** Icarus Verilog (tested with version 12) and optionally GTKWave.

```bash
git clone https://github.com/rithikreddypalla/MAC.git
cd MAC
make test          # directed tests with edge cases, about a second
make exhaustive    # all 65536 operand pairs, about two minutes
make wave          # open the waveform from the directed test
```

Expected output of `make test`:

```
=============================================
  Total checked : 17
  Passed        : 17
  Failed        : 0
=============================================
ALL TESTS PASSED
```

### Verification

| Test | Purpose |
|---|---|
| [mac_tb.v](mac_tb.v) | Reads operand pairs from [inputs.txt](inputs.txt), tracks the pipeline latency and compares every cycle with a running software sum. Covers zero, the signed extremes (-128 and 127), sign combinations, back-to-back operands and a mid-stream reset. |
| [mac_exhaustive_tb.v](mac_exhaustive_tb.v) | Streams all 256 x 256 signed operand pairs on consecutive cycles and checks the accumulator on every cycle, which verifies the multiplier for every input and the pipeline at full throughput. |

## Repository layout

```
.
├── mac.v                  Top level, wires the pipeline together
├── adder.v                Full adder, 16 and 32-bit adders, partial product generator, CSA
├── register.v             Pipeline registers with asynchronous reset
├── sla.v                  Wired sign-extension and shift of the Booth multiples
├── mac_tb.v               Directed self-checking testbench
├── mac_exhaustive_tb.v    Exhaustive self-checking testbench
├── inputs.txt             Test vectors for mac_tb.v
└── Makefile
```

`register.v` still contains `wallace_register_*` and `accumulator_register` modules from an earlier, deeper pipeline. The current design does not use them.

## Limitations and ideas

- Both the product adder and the accumulate adder are ripple-carry and sit in series in the second stage, so they set the critical path. Replacing them with carry-lookahead or prefix adders, or adding a pipeline register between them, would raise the clock rate.
- The accumulator is 32 bits wide and wraps on overflow. It can sum about 131,000 worst-case products before overflowing.
- There is no valid or enable input, so the unit accumulates every cycle. Feed zeros to hold the value, or reset to start a new sum.
- Operands are signed only.
