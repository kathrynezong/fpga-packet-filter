# FPGA Network Packet Filter

A SystemVerilog project targeting a configurable, stateless IPv4 packet filter on the DE1-SoC's Cyclone V FPGA. A Raspberry Pi 5 will send packets over UART, configure rules, and verify the FPGA's decisions and forwarded bytes once the board integration is complete.

## Project status

- **Verified in ModelSim** — UART byte echo and CRC-checked framed echo, including invalid-frame rejection and recovery.
- **Verified in ModelSim** — IPv4 TCP/UDP classification with eight configurable, masked rules, lowest-index priority, configurable default, and forced drop for malformed packets. The regression includes 2,000 seeded packets checked against a Python rule model.
- **Next milestone** — Connect the classifier and its configuration interface to the board's framed UART transport, return accepted bytes, and verify the demo on the DE1-SoC with a Raspberry Pi.

See the [resume-ready epic](docs/resume-ready-epic.md) for the simulation and hardware acceptance criteria.

### Run the simulation regression

On Windows with Python 3.9+ and ModelSim's `vlib`, `vlog` and `vsim` on PATH, run from the repository root:

```powershell
.\verification\run.ps1
```

The runner compiles the RTL and runs the byte echo, board-top byte echo,
framed echo, and packet classifier benches. It generates deterministic packet
vectors in the ignored `sim_build/` directory.

## Packet classification and board integration

- Accept raw IPv4 packets up to 1500 bytes with a 20-byte IPv4 header and unfragmented TCP or UDP payloads.
- Match protocol, source and destination IP addresses, and source and destination ports against eight runtime-configurable rules. Each field can be wildcarded.
- Use the action of the lowest-index matching rule or the configured default when there is no match. The initial default is DROP. Invalid or unsupported packets always drop.
- The planned board integration will return accepted packet bytes unchanged and report the decision, winning rule, and packet statistics to the host.

The planned host protocol sends one framed request at a time over UART. The FPGA will buffer each packet, parse and validate its headers, evaluate the rule table, and return a response tied to the request. The planned packet interface uses a byte-wide ready/valid stream with start-of-packet and end-of-packet markers.

## Repository layout

| Path | Purpose |
| --- | --- |
| `rtl/` | SystemVerilog top level, UART transport, IPv4 parser, and rule classifier |
| `verification/unit/` | UART, top-level, and packet classification testbenches |
| `verification/run.ps1` | ModelSim regression runner |
| `fpga/` | Quartus project files and board constraints |

## Development setup

To prepare the Raspberry Pi host environment, run the following from the repository root.

```sh
python -m venv .venv
# Linux / Raspberry Pi
. .venv/bin/activate
python -m pip install -r requirements.txt
```

In Windows PowerShell, activate the environment with `.\.venv\Scripts\Activate.ps1`, then run the same pip command.

For FPGA development, use Quartus Prime with Cyclone V support and a SystemVerilog simulator such as ModelSim or Questa. The Quartus project targets the DE1-SoC. The UART byte echo uses 115200 baud, 8N1. Confirm the board's GPIO voltage compatibility and a shared ground before wiring it to the Pi.
