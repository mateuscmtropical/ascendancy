import tempfile
from pathlib import Path
import sys
import unittest
from run_abba import parse_row,summarize_driver,guard_render

class Runner(unittest.TestCase):
    def test_device_level_and_idle(self):
        a='GPU-abc, Tesla T4, %d, 15360, 21'
        b='GPU-def, Tesla T4, %d, 15360, 0'
        rows=[parse_row(fmt%v,t) for fmt,values in [(a,[40,50,3500,4200]),(b,[10,10,12,13])]
              for t,v in enumerate(values)]
        summary=summarize_driver(rows,2,4)
        self.assertEqual(summary['GPU-abc']['idle_mib'],45)
        self.assertEqual(summary['GPU-abc']['peak_mib'],4200)
        self.assertEqual(summary['GPU-def']['delta_idle_mib'],3)
        with self.assertRaises(ValueError):summarize_driver(rows,1,4)
    def test_guard_records_exit(self):
        import os
        with tempfile.TemporaryDirectory() as d:
            log=Path(d)/'x.log'
            good=guard_render([sys.executable,'-c','print("complete")'],os.environ,log,2)
            self.assertEqual(good,dict(rc=0,reason=None))
            bad=guard_render([sys.executable,'-c','raise SystemExit(7)'],os.environ,log,2)
            self.assertEqual(bad['rc'],7)
            early=guard_render([sys.executable,'-c','print("VkResult error -13",flush=True);import time;time.sleep(20)'],os.environ,log,4)
            self.assertNotEqual(early['rc'],0)
            self.assertIn('primeiro',early['reason'])
if __name__=='__main__':unittest.main()
