"""Run with: python3 -m unittest discover tests"""
import os
import sys
import tempfile
import unittest
from unittest import mock

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
import usage


class UsageTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        patcher = mock.patch.object(usage, "ROOT", tmp.name)
        patcher.start()
        self.addCleanup(patcher.stop)

    def put(self, path, text):
        full = usage.ROOT + path
        os.makedirs(os.path.dirname(full), exist_ok=True)
        with open(full, "w", encoding="utf-8") as f:
            f.write(text + "\n")

    def test_temp_prefers_the_package_over_cores_and_other_chips(self):
        self.put("/sys/class/hwmon/hwmon0/name", "nvme")
        self.put("/sys/class/hwmon/hwmon0/temp1_input", "30000")
        self.put("/sys/class/hwmon/hwmon1/name", "coretemp")
        self.put("/sys/class/hwmon/hwmon1/temp1_input", "71600")
        self.put("/sys/class/hwmon/hwmon1/temp1_label", "Package id 0")
        self.put("/sys/class/hwmon/hwmon1/temp10_input", "50000")
        self.assertEqual(usage.temp_celsius(), 72)

    def test_temp_falls_back_to_a_thermal_zone(self):
        self.put("/sys/class/thermal/thermal_zone0/type", "cpu-thermal")
        self.put("/sys/class/thermal/thermal_zone0/temp", "48000")
        self.assertEqual(usage.temp_celsius(), 48)

    def test_nothing_to_read_is_null(self):
        for sampler in (usage.temp_celsius, usage.gpu_percent, usage.net_counters,
                        usage.load_average, usage.swap_percent):
            self.assertIsNone(usage.attempt(sampler), sampler.__name__)

    def test_amd_gpu_takes_the_busiest_card(self):
        self.put("/sys/class/drm/card0/device/gpu_busy_percent", "3")
        self.put("/sys/class/drm/card1/device/gpu_busy_percent", "64")
        self.assertEqual(usage.gpu_percent(), 64)

    def test_nvidia_reads_nvidia_smi(self):
        self.put("/sys/bus/pci/drivers/nvidia/0000:01:00.0/vendor", "0x10de")
        self.put("/sys/bus/pci/drivers/nvidia/0000:01:00.0/power/runtime_status", "active")
        with mock.patch.object(usage.subprocess, "run", return_value=mock.Mock(stdout="17\n")):
            self.assertEqual(usage.gpu_percent(), 17)

    def test_nvidia_asleep_is_left_asleep(self):
        self.put("/sys/bus/pci/drivers/nvidia/0000:01:00.0/vendor", "0x10de")
        self.put("/sys/bus/pci/drivers/nvidia/0000:01:00.0/power/runtime_status", "suspended")
        with mock.patch.object(usage.subprocess, "run") as run:
            self.assertEqual(usage.gpu_percent(), 0)
            run.assert_not_called()

    def test_net_follows_the_lowest_metric_default_route(self):
        self.put("/proc/net/route", "Iface Destination Gateway Flags RefCnt Use Metric Mask\n"
                 "wlan0 00000000 01 3 0 0 600 00000000\neth0 00000000 01 3 0 0 100 00000000")
        self.put("/sys/class/net/eth0/statistics/rx_bytes", "5000")
        self.put("/sys/class/net/eth0/statistics/tx_bytes", "700")
        net = usage.net_counters()
        self.assertEqual((net["iface"], net["rx"], net["tx"]), ("eth0", 5000, 700))

    def test_swap(self):
        self.put("/proc/meminfo", "SwapTotal: 1000 kB\nSwapFree: 750 kB")
        self.assertEqual(usage.swap_percent(), 25)
        self.put("/proc/meminfo", "SwapTotal: 0 kB\nSwapFree: 0 kB")
        self.assertIsNone(usage.swap_percent())


if __name__ == "__main__":
    unittest.main()
