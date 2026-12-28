#!/usr/bin/env python3
"""Internet speed test for SystemMonitor.qml, with the servers of speed.cloudflare.com.

One JSON object per line: {"phase": "down" | "up" | "done", "down": Mbps, "up": Mbps},
or {"error": "..."} and exit code 1. Uses as much data as the connection can carry in 2 x SECONDS.
"""
import http.client, json, os, socket, struct, sys, threading, time

HOST = "speed.cloudflare.com"
SECONDS = 6  # for each direction
WARM_UP = 1.5  # not counted: the connections are still speeding up
CONNECTIONS = 4
REQUEST = 25_000_000  # bytes
CHUNK = bytes(65536)


class Worker(threading.Thread):
    def __init__(self, upload):
        super().__init__(daemon=True)
        self.upload = upload
        self.bytes = 0
        self.error = None
        self.sock = None
        self.start()

    def count(self):
        """Bytes really transferred. Sent bytes count once acknowledged, not when they enter a buffer."""
        if self.upload and self.sock:
            try:
                info = self.sock.getsockopt(socket.IPPROTO_TCP, socket.TCP_INFO, 192)
                self.bytes = max(self.bytes, struct.unpack_from("Q", info, 120)[0])  # tcpi_bytes_acked
            except (OSError, struct.error):
                pass
        return self.bytes

    def run(self):
        try:
            c = http.client.HTTPSConnection(HOST, timeout=5)
            c.connect()
            self.sock = c.sock
            while True:
                if self.upload:
                    c.putrequest("POST", "/__up")
                    c.putheader("Content-Type", "application/octet-stream")
                    c.putheader("Content-Length", str(REQUEST))
                    c.putheader("User-Agent", "speedtest")
                    c.endheaders()
                    left = REQUEST
                    while left:
                        part = CHUNK[:left]
                        c.send(part)
                        left -= len(part)
                    self.check(c.getresponse()).read()
                else:
                    c.request("GET", f"/__down?bytes={REQUEST}", headers={"User-Agent": "speedtest"})
                    r = self.check(c.getresponse())
                    while data := r.read1(262144):
                        self.bytes += len(data)
        except (OSError, http.client.HTTPException) as e:
            self.error = str(e) or type(e).__name__

    @staticmethod
    def check(response):
        if response.status != 200:
            raise http.client.HTTPException(f"HTTP {response.status}")
        return response


def say(**line):
    print(json.dumps(line), flush=True)


def fail(message):
    say(error=message)
    os._exit(1)


def measure(upload, report):
    workers = [Worker(upload) for _ in range(CONNECTIONS)]
    begin = time.monotonic()
    samples = [(begin, 0)]
    first = None
    while True:
        time.sleep(0.2)
        now, total = time.monotonic(), sum(w.count() for w in workers)
        samples.append((now, total))
        error = next((w.error for w in workers if w.error), None)
        if error:  # with fewer connections the result would be too low
            fail(error)
        if first is None and now - begin >= WARM_UP:
            first = (now, total)
        if now - begin >= SECONDS:
            break
        old = samples[max(0, len(samples) - 6)]  # the last second
        report(8e-6 * (total - old[1]) / (now - old[0]))
    if total == first[1]:
        fail("No data")
    for w in workers:  # frees the line for the next measure
        try:
            w.sock.shutdown(socket.SHUT_RDWR)
        except (OSError, AttributeError):
            pass
    return round(8e-6 * (total - first[1]) / (now - first[0]), 1)


def main():
    down = measure(False, lambda x: say(phase="down", down=round(x, 1), up=0))
    say(phase="up", down=down, up=0)
    up = measure(True, lambda x: say(phase="up", down=down, up=round(x, 1)))
    say(phase="done", down=down, up=up)
    sys.stdout.flush()
    os._exit(0)  # without waiting for the connections


if __name__ == "__main__":
    main()
