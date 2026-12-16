# UART Receiver in Verilog

A standalone, FSM-based UART receiver implemented in Verilog HDL and simulated with Xilinx ISE / ISim.

## Overview

The receiver accepts an asynchronous serial UART stream and reconstructs an 8-bit parallel byte. It supports the standard **8N1** frame format: one LOW start bit, eight data bits sent least-significant bit first, no parity bit, and one HIGH stop bit.

## Design configuration

| Parameter | Design default | Testbench override |
|---|---:|---:|
| FPGA clock | 25 MHz | 25 MHz |
| Target baud rate | 9600 baud | Accelerated simulation |
| CLKS_PER_BIT | 2604 | 16 |
| Data width | 8 bits | 8 bits |
| Frame format | 8N1 | 8N1 |
| Bit order | LSB first | LSB first |

The default timing value is calculated as:

~~~text
25,000,000 / 9,600 = 2604.16...
~~~

The RTL uses 2604 clock cycles per bit, corresponding to approximately 9600.61 baud with a 25 MHz clock.

For faster simulation, the testbench overrides CLKS_PER_BIT to 16. With a 40 ns clock period, this gives 640 ns per bit. **This is a simulation acceleration setting, not the 9600-baud hardware configuration.**

## UART frame format

| Field | Value |
|---|---|
| Idle line | HIGH |
| Start bit | LOW |
| Data | 8 bits, LSB first |
| Parity | None |
| Stop bit | HIGH |

## Architecture

The design is contained in one top-level module, UART_rx, and is organised into these functional blocks:

1. **Two-flip-flop synchronizer** — synchronizes the external RX input to the FPGA clock domain and reduces the risk of metastability propagating into the internal logic.
2. **Falling-edge detector** — detects the HIGH-to-LOW transition that marks a possible start bit.
3. **Four-state FSM** — controls IDLE, START, DATA, and STOP.
4. **Baud counter** — times the half-bit start validation interval and the full-bit data/stop sampling intervals.
5. **Bit counter** — tracks data positions D0 through D7.
6. **Receive register** — stores each sampled bit in its corresponding bit position.
7. **Output control** — publishes a byte after a valid stop bit, pulses rx_done, or pulses framing_error when the sampled stop bit is LOW.

~~~mermaid
flowchart TD
    A[RX input] --> B[Two-flip-flop synchronizer]
    B --> C[Falling-edge detector]
    C --> D[FSM controller]
    D --> E[Baud counter]
    D --> F[Bit counter]
    E --> G[8-bit receive register]
    F --> G
    G --> H[Stop-bit validation and output control]
    H --> I[rx_data, rx_done, framing_error]
~~~

## Module interface

| Signal | Direction | Description |
|---|---|---|
| clk | Input | 25 MHz FPGA system clock |
| rst | Input | Active-high asynchronous reset |
| rx | Input | Incoming UART serial data |
| rx_data[7:0] | Output | Most recently received valid byte |
| rx_done | Output | One-clock-cycle pulse when a valid byte is received |
| framing_error | Output | One-clock-cycle pulse if the sampled stop bit is LOW |

## Repository structure

~~~text
UART-Receiver-Verilog/
├── rtl/
│   └── UART_rx.v
├── testbench/
│   └── UART_rx_tb.v
├── simulation/
│   └── uart_rx_first_test.png
├── .gitignore
└── README.md
~~~

## Simulation

The included basic testbench drives one valid UART frame containing 8'h55 (binary 01010101) into the receiver. The frame consists of a LOW start bit, eight data bits transmitted LSB first, and a HIGH stop bit.

**Observed in ISim:**

~~~text
BYTE RECEIVED = 55
FINAL RX DATA = 55
FRAMING ERROR = 0
~~~

The waveform shows the receiver moving through its FSM states, counting data-bit positions, assembling rx_shift_reg, and asserting rx_done for one 25 MHz clock period (40 ns).

![UART RX first ISim simulation](simulation/uart_rx_first_test.png)

### How to run in Xilinx ISE / ISim

1. Add rtl/UART_rx.v as a Verilog design source.
2. Add testbench/UART_rx_tb.v as a simulation source.
3. Set UART_rx_tb as the simulation top module.
4. Run Behavioral Simulation.
5. Run the simulation until the testbench finishes.
6. Inspect rx, rx_data, rx_done, and framing_error.
7. To inspect internal operation, add uut.state, uut.baud_counter, uut.bit_counter, and uut.rx_shift_reg to the waveform.

## Verification status

- [x] Standalone RTL implementation.
- [x] First valid-frame simulation: 8'h55 received as 8'h55.
- [x] rx_done one-clock-cycle pulse observed.
- [x] framing_error remained LOW for the valid frame.
- [ ] Additional data patterns (8'hAA, 8'h00, 8'hFF).
- [ ] Invalid stop-bit / framing-error test.
- [ ] Back-to-back frame test.
- [ ] Reset-during-reception test.
- [ ] FPGA hardware validation.

This repository contains the standalone UART receiver only. The UART transmitter is maintained in a separate repository. A combined TX/RX transceiver will be developed and documented as a separate project after the standalone blocks are further verified.

## Tools

- Verilog HDL
- Xilinx ISE
- ISim

## Notes

- The baud counter is 12 bits wide, suitable for the configured CLKS_PER_BIT = 2604 and the testbench override of 16.
- If CLKS_PER_BIT is configured above the 12-bit counter range, the counter width must be increased or parameterized accordingly.
- The current simulation demonstrates a basic valid frame; additional corner-case verification is still pending.
