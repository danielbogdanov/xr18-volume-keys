"""Find X AIR mixers on the local network by broadcasting the OSC /xinfo query."""

import re
import socket
import subprocess
import time

PORT = 10024
QUERY = b"/xinfo\x00\x00"


def broadcast_addresses() -> list[str]:
    output = subprocess.run(["ifconfig"], capture_output=True, text=True).stdout
    return re.findall(r"broadcast (\S+)", output)


def main() -> None:
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.setsockopt(socket.SOL_SOCKET, socket.SO_BROADCAST, 1)
    sock.bind(("", 0))
    sock.settimeout(0.2)
    for address in broadcast_addresses():
        sock.sendto(QUERY, (address, PORT))

    found: dict[str, list[str]] = {}
    deadline = time.time() + 3
    while time.time() < deadline:
        try:
            data, (host, _) = sock.recvfrom(1024)
        except socket.timeout:
            continue
        found[host] = [part.decode(errors="replace") for part in data.split(b"\x00") if part][2:]

    if not found:
        print("No mixer answered. Is it on this network?")
    for host, info in found.items():
        print(host, *info)


if __name__ == "__main__":
    main()
