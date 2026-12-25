#!/usr/bin/env python3
"""Print one JSON sample of system usage for the bar widget.

CPU and memory are always sampled. Name any of temp, gpu, disk, net, load and
swap as arguments to add them; one this machine can't report is null.
"""
import argparse
import glob
import json
import os
import subprocess
import time

ROOT = ""  # Prefix for /proc and /sys, so tests can point at a fixture.
EXTRAS = ("temp", "gpu", "disk", "net", "load", "swap")
CPU_SENSORS = ("coretemp", "k10temp", "zenpower", "cpu_thermal")
CPU_LABELS = ("Package id 0", "Tdie", "Tctl")
CPU_ZONES = ("x86_pkg_temp", "cpu-thermal", "cpu_thermal", "soc_thermal")


def read(path):
    with open(ROOT + path, encoding="utf-8") as f:
        return f.read().strip()


def find(pattern):
    return sorted(p[len(ROOT):] for p in glob.glob(ROOT + pattern))


def percent(part, whole):
    return 0 if whole <= 0 else max(0, min(100, round(100 * part / whole)))


def cpu_times():
    vals = [int(x) for x in read("/proc/stat").splitlines()[0].split()[1:]]
    return vals[3] + vals[4], sum(vals)


def cpu_percent():
    idle1, total1 = cpu_times()
    time.sleep(0.2)
    idle2, total2 = cpu_times()
    total = total2 - total1
    return percent(total - (idle2 - idle1), total)


def meminfo():
    data = {}
    for line in read("/proc/meminfo").splitlines():
        key, value, *_ = line.split()
        data[key.rstrip(":")] = int(value)
    return data


def mem_percent():
    data = meminfo()
    return percent(data["MemTotal"] - data["MemAvailable"], data["MemTotal"])


def swap_percent():
    data = meminfo()
    if data["SwapTotal"] <= 0:
        return None
    return percent(data["SwapTotal"] - data["SwapFree"], data["SwapTotal"])


def temp_celsius():
    for hwmon in find("/sys/class/hwmon/hwmon*"):
        try:
            if read(hwmon + "/name") not in CPU_SENSORS:
                continue
        except OSError:
            continue
        inputs = find(hwmon + "/temp*_input")
        labels = {}
        for path in inputs:
            try:
                labels[read(path.replace("_input", "_label"))] = path
            except OSError:
                pass
        wanted = [labels[name] for name in CPU_LABELS if name in labels]
        for path in wanted + inputs:
            try:
                return round(int(read(path)) / 1000)
            except (OSError, ValueError):
                pass
    for zone in find("/sys/class/thermal/thermal_zone*"):
        try:
            if read(zone + "/type") in CPU_ZONES:
                return round(int(read(zone + "/temp")) / 1000)
        except (OSError, ValueError):
            pass
    return None


def nvidia_percent():
    """Ask nvidia-smi, but never wake a laptop GPU that is powered down."""
    for vendor in find("/sys/bus/pci/drivers/nvidia/*/vendor"):
        try:
            if read(os.path.dirname(vendor) + "/power/runtime_status") == "suspended":
                return 0
        except OSError:
            pass
        out = subprocess.run(
            ["nvidia-smi", "--query-gpu=utilization.gpu", "--format=csv,noheader,nounits"],
            capture_output=True, text=True, timeout=2, check=True).stdout
        return max(int(line) for line in out.split())
    return None


def gpu_percent():
    busy = []
    for path in find("/sys/class/drm/card*/device/gpu_busy_percent"):
        try:
            busy.append(int(read(path)))
        except (OSError, ValueError):
            pass
    return max(busy) if busy else nvidia_percent()


def disk_percent(path):
    fs = os.statvfs(path)
    used = fs.f_blocks - fs.f_bfree
    return percent(used, used + fs.f_bavail)


def default_interface():
    routes = []
    for line in read("/proc/net/route").splitlines()[1:]:
        cols = line.split()
        if cols[1] == "00000000" and cols[7] == "00000000":
            routes.append((int(cols[6]), cols[0]))
    if not routes:
        for line in read("/proc/net/ipv6_route").splitlines():
            cols = line.split()
            if cols[0] == "0" * 32 and cols[1] == "00" and cols[9] != "lo":
                routes.append((int(cols[5], 16), cols[9]))
    return min(routes)[1] if routes else None


def net_counters():
    """Total bytes so far; the widget turns two samples into a speed."""
    name = default_interface()
    if not name:
        return None
    stats = "/sys/class/net/" + name + "/statistics/"
    return {"iface": name, "rx": int(read(stats + "rx_bytes")),
            "tx": int(read(stats + "tx_bytes")), "at": time.monotonic()}


def load_average():
    return float(read("/proc/loadavg").split()[0])


def attempt(sampler, *args):
    """One missing or odd sensor must not take the other readings with it."""
    try:
        return sampler(*args)
    except (OSError, ValueError, KeyError, IndexError, subprocess.SubprocessError):
        return None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("extras", nargs="*", metavar="metric", help=", ".join(EXTRAS))
    parser.add_argument("--disk-path", default="/")
    args = parser.parse_args()
    samplers = {
        "temp": (temp_celsius,), "gpu": (gpu_percent,), "disk": (disk_percent, args.disk_path),
        "net": (net_counters,), "load": (load_average,), "swap": (swap_percent,),
    }
    sample = {"cpu": cpu_percent(), "mem": mem_percent()}
    for name in args.extras:
        if name in samplers:
            sample[name] = attempt(*samplers[name])
    print(json.dumps(sample, separators=(",", ":")))


if __name__ == "__main__":
    main()
