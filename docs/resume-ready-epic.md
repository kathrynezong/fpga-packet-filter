# Resume-ready FPGA packet filter

The first resume-ready packet-filter milestone is a repeatable simulation demo
that feeds raw IPv4 UDP and TCP packets into the RTL and reports correct
pass/drop decisions for configurable rules, including malformed packets.
A separate board milestone earns a claim about Cyclone V or Raspberry Pi
hardware validation.

| Task | Acceptance check | Status |
| --- | --- | --- |
| Transport baseline | UART echo and framed echo regressions pass, including CRC rejection and timeout recovery | Passed in ModelSim |
| IPv4 parser | Extract network-order addresses and ports, reject unsupported and malformed packets, and recover for the next packet | Passed in ModelSim |
| Rule classifier | Eight configurable slots, field wildcards, lowest-index priority, configurable default, and forced drop on parser errors | Passed in ModelSim |
| End-to-end simulation | Drive raw bytes through parsing and classification, compare decisions with a Python reference under directed and seeded traffic | Passed in ModelSim, including 2,000 reference vectors |
| Board demo | Integrate classification with framed UART, program the DE1-SoC, and record host results and Quartus timing/utilization | Pending |

Record the commands and observed results alongside each completed gate. Claim
only the milestones demonstrated by those results.

## Simulation evidence

Run `./verification/run.ps1` with Python 3.9+ and ModelSim on PATH. The
classifier testbench streams raw IPv4 bytes, including injected pauses, and
checks validity, pass/drop, and winning rule. The directed tests include
overlapping rules, invalid UDP lengths, fragmentation, truncation, oversized
input, invalid TCP data offset, and recovery. The seeded regression compares
2,000 additional packets with the Python model.

This is a classifier simulation milestone. The board top currently runs the
framed UART echo. Returning accepted bytes, configuring rules over UART,
physical bring-up, and timing/utilization measurements belong to the board demo.
