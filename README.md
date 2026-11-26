# FPGA Network Packet Filter

A SystemVerilog project for a configurable, stateless IPv4 packet filter on a Cyclone V FPGA. A Raspberry Pi 5 will send packets over UART, configure rules, and verify the FPGA's decisions and forwarded bytes.

**Status:** Repository scaffold. The packet filter, host commands, simulator regression, and board build are planned. See [PROJECT_PLAN.md](PROJECT_PLAN.md) for milestones and acceptance criteria.

## Planned v1 behavior

- Accept raw IPv4 packets up to 1500 bytes with a 20-byte IPv4 header and unfragmented TCP or UDP payloads.
- Match protocol, source and destination IP addresses, and source and destination ports against eight runtime-configurable rules. Each field can be wildcarded.
- Use the action of the lowest-index matching rule or the configured default when there is no match. The initial default is DROP. Invalid or unsupported packets always drop.
- Return accepted packet bytes unchanged and report the decision, winning rule, and packet statistics to the host.

The host sends one framed request at a time over UART. The FPGA buffers the packet, parses and validates its headers, evaluates the rule table, and returns a correlated response. The packet core uses a byte-wide ready/valid stream with start-of-packet and end-of-packet markers.

## Repository layout

| Path | Purpose |
| --- | --- |
| `rtl/` | SystemVerilog top, shared types, interfaces, buffers, parser, filtering, and monitoring |
| `verification/` | Unit and integration benches, assertions, and regression support |
| `host/` | Raspberry Pi transport, traffic generation, rule management, and reference model |
| `fpga/` | Quartus project files and board constraints |
| `docs/` | Interface specification, architecture, verification, and benchmarks |
| `scripts/` | Build and development scripts |
| `.github/workflows/` | CI workflows |

## Development setup

From the repository root, create the host environment and install the planned host dependencies:

```sh
python -m venv .venv
# Linux / Raspberry Pi
. .venv/bin/activate
python -m pip install -r requirements.txt
```

In Windows PowerShell, activate the environment with `.\.venv\Scripts\Activate.ps1`, then run the same pip command.

For FPGA development, use Quartus Prime with support for the board's Cyclone V device and a SystemVerilog simulator such as ModelSim or Questa. The Quartus build will require the exact board and device, oscillator frequency, pin assignments, and clock constraint. The planned UART configuration is 115200 baud, 8N1. Confirm the board's GPIO voltage compatibility and a shared ground before wiring it to the Pi.

Run `make help` to see the scaffold's available targets. `rtl/top.sv` reserves the top-level module name for board bring-up. The host frame format will be finalized in `docs/interface_spec.md` before framing code is added.
