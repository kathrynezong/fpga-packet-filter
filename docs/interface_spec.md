# UART framed echo v1

UART runs at 115200 baud, 8N1. The host sends one request and waits for its response before sending another.

| Field | Bytes | Value |
|---|---:|---|
| Magic | 2 | `A5 5A` |
| Version | 1 | `01` |
| Opcode | 1 | `01` (ECHO) |
| Sequence | 2 | Host-chosen request ID, big-endian |
| Length | 2 | Payload length from 0 to 1500, big-endian |
| Payload | Length | Arbitrary bytes |
| CRC | 2 | CRC-16/IBM-3740, big-endian |

The CRC covers version through the last payload byte. Use polynomial `0x1021`, initial value `0xFFFF`, no reflection and no final XOR. The check value for ASCII `123456789` is `0x29B1`.

A valid ECHO request receives an identical frame, including its sequence ID. Direction distinguishes requests from responses. The FPGA discards unsupported versions, opcodes, oversized lengths, UART framing errors, and CRC mismatches silently. An incomplete frame expires after a 10 ms inter-byte gap. After rejection or expiry, the receiver searches for the next magic pair. Magic appearing inside a valid payload is ordinary data. The FPGA ignores incoming bytes while transmitting its reply.

Run `python3 host/uart_frame_echo.py /dev/ttyAMA0` on the Pi after programming the framed build. The script sends a valid request, a bad-CRC request, and a second valid request to check recovery.
