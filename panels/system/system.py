#!/usr/bin/env python3
"""Numbers for SystemMonitor.qml.

system.py             one JSON object per line, every 2 seconds, until stopped
system.py stop ID     asks an application to quit; ID is the "id" of a process below
"""
import ctypes, glob, json, os, re, signal, subprocess, sys, threading, time

EVERY = 2  # seconds
PING_HOST = "1.1.1.1"
ROWS = 5
# Stopping one of these would end the session or break the desktop
PROTECTED = {"Hyprland", "quickshell", "qs", "systemd", "dbus-broker", "dbus-broker-launch", "dbus-daemon",
             "pipewire", "pipewire-pulse", "wireplumber", "Xwayland", "sddm", "sddm-helper", "start-hyprland"}
INTERPRETER = re.compile(r"^(python|node|bash|zsh|sh$|ruby|perl|bun|deno)")

TICKS = os.sysconf("SC_CLK_TCK")
PAGE = os.sysconf("SC_PAGE_SIZE")
CPUS = os.cpu_count()


def read(path):
    try:
        with open(path, errors="replace") as f:
            return f.read().strip()
    except OSError:
        return ""


def number(path):
    try:
        return int(read(path))
    except ValueError:
        return None


def sensor(chip, kind, *labels):
    """First hwmon value of this chip with one of these labels (no label: the first one)."""
    for h in glob.glob("/sys/class/hwmon/hwmon*"):
        if read(h + "/name") != chip:
            continue
        for path in sorted(glob.glob(f"{h}/{kind}*_input")):
            if not labels or read(path.replace("_input", "_label")) in labels:
                return number(path)
    return None


def celsius(value):
    return None if value is None else round(value / 1000)


# --- GPU -------------------------------------------------------------------

def die_with_parent():
    ctypes.CDLL(None).prctl(1, signal.SIGTERM)  # PR_SET_PDEATHSIG


class Gpu:
    """nvidia-smi is slow to start, so one stays open. Never started on a sleeping card: it would wake it."""

    def __init__(self):
        self.device = next((d for d in glob.glob("/sys/bus/pci/devices/*")
                            if read(d + "/vendor") == "0x10de" and read(d + "/class").startswith("0x03")), None)
        self.name = ""
        for path in glob.glob("/proc/driver/nvidia/gpus/*/information"):
            m = re.search(r"Model:\s*(.+)", read(path))
            if m:
                self.name = re.sub(r"NVIDIA |GeForce | Laptop GPU", "", m[1]).strip()
        self.process = None
        self.temp = self.load = None

    def follow(self, process):
        for line in process.stdout:
            try:
                temp, load = line.split(",")
                self.temp, self.load = round(float(temp)), round(float(load))
            except ValueError:
                pass
        self.temp = self.load = None

    def sample(self):
        asleep = bool(self.device) and read(self.device + "/power/runtime_status") != "active"
        if self.device and not asleep and self.process is None:
            try:
                self.process = subprocess.Popen(
                    ["nvidia-smi", "--query-gpu=temperature.gpu,utilization.gpu",
                     "--format=csv,noheader,nounits", "-l", str(EVERY)],
                    stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, preexec_fn=die_with_parent)
                threading.Thread(target=self.follow, args=(self.process,), daemon=True).start()
            except OSError:
                self.process = False
        temp = self.temp if self.temp is not None else celsius(sensor("dell_ddv", "temp", "Video"))
        return {"name": self.name, "asleep": asleep, "temp": temp, "load": self.load,
                "fan": sensor("dell_ddv", "fan", "Video Fan")}


# --- Network ---------------------------------------------------------------

class Ping:
    def __init__(self):
        self.ms = None
        self.known = False
        threading.Thread(target=self.loop, daemon=True).start()

    def loop(self):
        while True:
            out = subprocess.run(["ping", "-n", "-c1", "-W1", PING_HOST], capture_output=True, text=True,
                                 env={**os.environ, "LC_ALL": "C"}).stdout
            m = re.search(r"time=([\d.]+)", out)
            self.ms = float(m[1]) if m else None
            self.known = True
            time.sleep(EVERY)


def traffic():
    """Interface of the default route, bytes received, bytes sent."""
    routes = [l.split() for l in read("/proc/net/route").split("\n")[1:]]
    routes = [r for r in routes if len(r) > 7 and r[1] == "00000000" and r[7] == "00000000"]
    if not routes:
        return None, 0, 0
    name = min(routes, key=lambda r: int(r[6]))[0]
    stats = f"/sys/class/net/{name}/statistics/"
    return name, number(stats + "rx_bytes") or 0, number(stats + "tx_bytes") or 0


# --- Processes -------------------------------------------------------------

def processes():
    found = {}
    for pid in filter(str.isdigit, os.listdir("/proc")):
        stat = read(f"/proc/{pid}/stat")
        if not stat:
            continue
        comm = stat[stat.index("(") + 1:stat.rindex(")")]
        f = stat[stat.rindex(")") + 2:].split()
        pid, ppid = int(pid), int(f[1])
        if pid == 2 or ppid == 2:  # kernel
            continue
        try:
            exe = os.readlink(f"/proc/{pid}/exe").removesuffix(" (deleted)")
        except OSError:
            exe = ""
        found[pid] = {"ppid": ppid, "comm": comm, "exe": exe, "ticks": int(f[11]) + int(f[12]),
                      "start": f[19], "rss": int(f[21]) * PAGE}
    return found


def display_name(pid, p):
    name = os.path.basename(p["exe"]) or p["comm"]
    if re.fullmatch(r"[\d.]+", name) or name.startswith("electron"):  # e.g. claude/versions/2.1.358
        return p["comm"]
    if INTERPRETER.match(name):  # the script says more than "python3"
        args = read(f"/proc/{pid}/cmdline").split("\0")[1:]
        script = args[0] if args and args[0] and not args[0].startswith("-") else ""
        return os.path.basename(script) or name
    return name


def memory(pid, rss):
    """Shared memory counted once; only allowed for our own processes."""
    m = re.search(r"^Pss:\s+(\d+)", read(f"/proc/{pid}/smaps_rollup"), re.M)
    return int(m[1]) * 1024 if m else rss


def applications(now, before, seconds):
    """A process and its children running the same program are one application."""
    groups = {}
    for pid, p in now.items():
        root = pid
        while p["exe"] and now.get(now[root]["ppid"], {}).get("exe") == p["exe"]:
            root = now[root]["ppid"]
        old = before.get(pid)
        used = p["ticks"] - old["ticks"] if old and old["start"] == p["start"] else 0
        g = groups.setdefault(root, {"ticks": 0, "rss": 0, "pids": []})
        g["ticks"] += used
        g["rss"] += p["rss"]
        g["pids"].append(pid)

    def rows(key, count):
        return sorted(groups, key=lambda r: groups[r][key], reverse=True)[:count]

    def describe(root):
        p, g = now[root], groups[root]
        if "pss" not in g:
            g["pss"] = sum(memory(pid, now[pid]["rss"]) for pid in g["pids"])
        name = display_name(root, p)
        try:
            mine = os.stat(f"/proc/{root}").st_uid == os.getuid()
        except OSError:
            mine = False
        return {"id": f"{root}:{p['start']}", "name": name,
                "cpu": round(100 * g["ticks"] / TICKS / seconds / CPUS, 1),
                "mem": g["pss"], "canStop": mine and name not in PROTECTED and p["comm"] not in PROTECTED}

    by_memory = sorted(map(describe, rows("rss", ROWS * 2)), key=lambda a: a["mem"], reverse=True)[:ROWS]
    return {"cpu": [describe(r) for r in rows("ticks", ROWS)], "mem": by_memory}


def stop(ident):
    pid, start = ident.split(":")
    p = processes().get(int(pid))
    if not p or p["start"] != start:  # already gone, or the number now belongs to another process
        return
    if p["comm"] in PROTECTED or display_name(int(pid), p) in PROTECTED:
        sys.exit("Protected")
    os.kill(int(pid), signal.SIGTERM)


# --- Everything ------------------------------------------------------------

def cpu_times():
    t = [int(x) for x in read("/proc/stat").split("\n")[0].split()[1:9]]
    return sum(t), t[3] + t[4]  # total, idle


def power():
    """Watts drawn from the battery, None when plugged in."""
    for b in glob.glob("/sys/class/power_supply/BAT*"):
        if read(b + "/status") != "Discharging":
            continue
        watts = number(b + "/power_now")
        if watts is None:
            watts = (number(b + "/current_now") or 0) * (number(b + "/voltage_now") or 0) / 1e6
        return round(watts / 1e6)
    return None


def main():
    m = re.search(r"model name.*?(i\d-\w+|Ryzen \d \w+|Ultra \d \w+)", read("/proc/cpuinfo"))
    cpu_name = m[1] if m else ""
    gpu, ping = Gpu(), Ping()
    last = (time.monotonic(), cpu_times(), traffic(), processes())
    wait = 0.4  # the first numbers come quickly
    while True:
        time.sleep(wait)
        wait = EVERY
        this = (time.monotonic(), cpu_times(), traffic(), processes())
        seconds = this[0] - last[0]
        total, idle = (this[1][i] - last[1][i] for i in (0, 1))
        same = this[2][0] is not None and this[2][0] == last[2][0]
        down, up = (max(0, this[2][i] - last[2][i]) / seconds if same else 0 for i in (1, 2))
        info = dict(re.findall(r"^(\w+):\s+(\d+)", read("/proc/meminfo"), re.M))
        mem_total = int(info["MemTotal"]) * 1024
        disk = os.statvfs(os.path.expanduser("~"))
        disk_used = (disk.f_blocks - disk.f_bfree) * disk.f_frsize
        print(json.dumps({
            "uptime": float(read("/proc/uptime").split()[0]),
            "watts": power(),
            "cpu": {"name": cpu_name, "temp": celsius(sensor("coretemp", "temp", "Package id 0")),
                    "load": round(100 * (1 - idle / total)) if total else 0,
                    "fan": sensor("dell_ddv", "fan", "CPU Fan")},
            "gpu": gpu.sample(),
            "mem": {"used": mem_total - int(info["MemAvailable"]) * 1024, "total": mem_total},
            "disk": {"used": disk_used, "total": disk_used + disk.f_bavail * disk.f_frsize,
                     "temp": celsius(sensor("nvme", "temp", "Composite"))},
            "net": {"online": not ping.known or ping.ms is not None, "ping": ping.ms, "down": down, "up": up},
            "apps": applications(this[3], last[3], seconds),
        }), flush=True)
        last = this


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "stop":
        stop(sys.argv[2])
    else:
        main()
