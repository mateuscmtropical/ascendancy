"""Offline acceptance tests for the gate; these do not benchmark a GPU."""
import json
import os
from pathlib import Path
import sys
import tempfile
import time
import unittest
from kaggle_forward_probe import proof_ok, run_guarded

GOOD = {'method':'forward_plus','driver':'vulkan','adapter':'NVIDIA Tesla T4','display':'X11',
        'presented':24,'size':[1920,1080],'rg':[[1,0,0,1],[0,1,1,0]]}

class Proof(unittest.TestCase):
    def test_expected_real_shape(self):
        self.assertTrue(proof_ok(GOOD))
        self.assertTrue(proof_ok(dict(GOOD,adapter='Tesla T4',vendor='NVIDIA Corporation')))

    def test_refuse_software_opengl_dummy_and_wrong_size(self):
        for key,bad in [('adapter','llvmpipe'),('adapter','NVIDIA A100'),('driver','opengl3'),
                        ('method','mobile'),('display','headless'),('size',[1280,720]),('presented',3)]:
            with self.subTest(key=key,bad=bad):
                self.assertFalse(proof_ok(dict(GOOD,**{key:bad})))

    def test_black_unchanged_and_invalid_samples_rejected(self):
        for bad in [[[0]*4]*2,[GOOD['rg'][0]]*2, [[1,float('nan'),0,1],[0,1,1,0]],
                    [[1,-.5,0,1],[0,1,1,0]], [[0,1]], [], None]:
            with self.subTest(bad=bad):
                self.assertFalse(proof_ok(dict(GOOD,rg=bad)))

    def test_protocol(self):
        marker = "print(" + repr('ASC_GPU_PROOF '+json.dumps(GOOD)) + ",flush=True)"
        for expr,ok in [(marker,True),(marker+';'+marker,False),
                        ('print("Using Device … NVIDIA T4")',False),(marker+';raise SystemExit(1)',False)]:
            with tempfile.TemporaryDirectory() as d:
                def run():
                    return run_guarded([sys.executable,'-c',expr],os.environ,Path(d)/'out',2)
                if ok:
                    self.assertEqual(run(),GOOD)
                else:
                    with self.assertRaises(RuntimeError):
                        run()

    def test_fail_first_vulkan_error_without_newline(self):
        start = time.monotonic()
        with tempfile.TemporaryDirectory() as d:
            with self.assertRaisesRegex(RuntimeError,'imediata'):
                run_guarded([sys.executable,'-c',
                             "import os,time;os.write(1,b'VkRes');time.sleep(.03);os.write(1,b'ult error -13');time.sleep(20)"],
                            os.environ,Path(d)/'out',6)
        self.assertLess(time.monotonic()-start,2)

    def test_timeout_without_logs(self):
        start = time.monotonic()
        with tempfile.TemporaryDirectory() as d:
            with self.assertRaisesRegex(RuntimeError,'tempo esgotado'):
                run_guarded([sys.executable,'-c','import time; time.sleep(20)'],
                            os.environ,Path(d)/'out',.2)
        self.assertLess(time.monotonic()-start,2)

if __name__ == '__main__':
    unittest.main()
