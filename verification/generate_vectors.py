"""Generate reproducible raw IPv4 packets and independent rule decisions."""
import random
import struct
import sys


def generate(output):
    rng = random.Random(20261214)
    rules = ((2, True, 6, 443), (4, False, 17, None), (7, True, None, 53))
    for _ in range(2000):
        protocol = rng.choice((6, 17))
        port = rng.choice((53, 80, 443, rng.randrange(65536)))
        payload = rng.randbytes(rng.randrange(33))
        if protocol == 6:
            transport = struct.pack("!HHIIBBHHH", 1234, port, 0, 0, 0x50, 0, 0, 0, 0)
        else:
            transport = struct.pack("!HHHH", 1234, port, 8 + len(payload), 0)
        ip = struct.pack("!BBHHHBBHII", 0x45, 0, 20 + len(transport) + len(payload),
                         0, 0, 64, protocol, 0, rng.getrandbits(32), rng.getrandbits(32))
        packet = ip + transport + payload
        malformed = rng.randrange(5) == 0
        if malformed:
            packet = packet[:-1]
        winner, passed = -1, False
        if not malformed:
            for index, action, match_protocol, match_port in rules:
                if match_protocol in (None, protocol) and match_port in (None, port):
                    winner, passed = index, action
                    break
        print(len(packet), int(malformed), int(passed), winner,
              " ".join(f"{byte:02x}" for byte in packet), file=output)


if __name__ == "__main__":
    with open(sys.argv[1], "w", encoding="ascii") as vectors:
        generate(vectors)
