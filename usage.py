#!/usr/bin/env python3
"""Print one JSON sample of CPU and memory usage for the bar widget."""
import json
import time


def read_cpu():
    with open("/proc/stat", encoding="utf-8") as f:
        parts = f.readline().split()
    vals = [int(x) for x in parts[1:]]
    idle = vals[3] + vals[4]
    return idle, sum(vals)


def mem_percent():
    data = {}
    with open("/proc/meminfo", encoding="utf-8") as f:
        for line in f:
            key, value, *_ = line.split()
            data[key.rstrip(":")] = int(value)
    total = data["MemTotal"]
    available = data["MemAvailable"]
    if total <= 0:
        return 0
    return round(100 * (total - available) / total)


idle1, total1 = read_cpu()
time.sleep(0.2)
idle2, total2 = read_cpu()
delta_total = total2 - total1
delta_idle = idle2 - idle1
cpu = 0 if delta_total <= 0 else max(0, min(100, round(100 * (1 - delta_idle / delta_total))))
print(json.dumps({"cpu": cpu, "mem": mem_percent()}, separators=(",", ":")))
