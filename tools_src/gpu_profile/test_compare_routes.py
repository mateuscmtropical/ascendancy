"""Cargas artificiais só verificam estatística e recusas, nunca desempenho do jogo."""
import unittest
from compare_routes import compare, metrics, relative

def sample(t):
    return dict(v=1,stage='mata',seed=7,adapter='Tesla T4',vendor='NVIDIA',method='forward_plus',
                driver='vulkan',size=[1920,1080],scale_3d=1,msaa_3d=0,ssaa=0,taa=True,max_fps=0,vsync=0,
                start_pos=[0,1,2],stop_pos=[0,1,2],start_camera='a',stop_camera='b',ticks=144,
                end_primitives=10,end_draws=2,end_node_count=3,
                wall_us=[t]*144,simulation_us=[t + (i%2)*10 for i in range(144)],gpu_ms=[.8]*144,draw_cpu_ms=[.1]*144,engine_vram_bytes=[2**20])

class Compare(unittest.TestCase):
    def test_abba_and_signs(self):
        ds=compare([{'mata':sample(t)} for t in (20000,10000,10000,20000)])['mata']['métricas']
        self.assertEqual(ds['FPS médio']['ganho_pct'],100)
        self.assertEqual(ds['p95 de quadro (ms)']['ganho_pct'],50)
        self.assertEqual(ds['p50 de quadro (ms)']['pares_pct'],[50,50])
        self.assertIsNone(ds['quadros >50 ms/1.000']['ganho_pct'])
    def test_tail(self):
        r=sample(10000)
        r['wall_us'][-3:]=[35000,51000,80000]
        m=metrics(r)
        self.assertEqual(m['p99 de quadro (ms)'],51)
        self.assertEqual(m['quadros >50 ms/1.000'],2000/144)
        self.assertEqual(m['quadros >16,67 ms/1.000'],3000/144)
        self.assertLess(relative(50,51,True),0)
    def test_fake_fixed_step(self):
        t=sample(10000)
        t['wall_us']=[15000,20000]*72
        t['simulation_us']=[1000000/60]*144
        with self.assertRaises(ValueError):metrics(t)
    def test_driver_and_quality_mismatch(self):
        for key,bad in [('driver','opengl3'),('size',[1280,720]),('scale_3d',.75),('seed',13),('taa',False)]:
            with self.subTest(key=key),self.assertRaises(ValueError):
                compare([{'s':sample(10000)}]*3+[{'s':dict(sample(10000),**{key:bad})}])
    def test_short_sample_bad_duration_and_absent_clock(self):
        for bad in [[],[20000]*119,[10000]*143+[float('nan')],[10000]*143+[0]]:
            with self.assertRaises(ValueError): metrics(dict(sample(10000),wall_us=bad))
        m=metrics(dict(sample(10000),gpu_ms=[0]*144,engine_vram_bytes=[0]))
        self.assertIsNone(m['GPU de desenho p50 (ms)'])
        self.assertIsNone(m['pico amostrado Godot (MiB)'])
