"""Run an end-to-end framed UART echo check."""

import argparse
from binascii import crc_hqx
from struct import pack

import serial


def encode_echo(sequence: int, payload: bytes) -> bytes:
    if len(payload) > 1500:
        raise ValueError("payload exceeds 1500 bytes")
    body = pack(">BBHH", 1, 1, sequence, len(payload)) + payload
    return b"\xA5\x5A" + body + pack(">H", crc_hqx(body, 0xFFFF))


def expect_echo(port: serial.Serial, sequence: int, payload: bytes) -> None:
    request = encode_echo(sequence, payload)
    port.write(request)
    reply = port.read(len(request))
    if reply != request:
        raise SystemExit(
            f"Sequence {sequence}: expected {len(request)} bytes, "
            f"received {len(reply)}; reply did not match"
        )
    print(f"PASS sequence {sequence}: echoed {len(payload)} payload bytes")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("port", help="Serial device, for example /dev/ttyAMA0")
    args = parser.parse_args()

    with serial.Serial(args.port, 115200, timeout=1, write_timeout=1) as port:
        port.reset_input_buffer()
        expect_echo(port, 1, b"Meow")

        request = encode_echo(2, b"bad CRC")
        port.write(request[:-1] + bytes([request[-1] ^ 1]))
        if port.read(1):
            raise SystemExit("Bad-CRC request received a reply")
        print("PASS: bad CRC produced no reply")

        expect_echo(port, 3, b"\x00\xA5\x5A\xFF")


if __name__ == "__main__":
    main()
