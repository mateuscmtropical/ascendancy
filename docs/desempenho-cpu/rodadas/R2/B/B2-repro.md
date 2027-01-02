# Reproduzir a sonda B2 (fora da árvore de testes)
Use checkouts separados de R1 e R2, o mesmo Godot e cache de importação equivalentes. Na cópia de medição, salve B2-sonda.gd.txt como tests/qa_cpu_series/b-r2.gd. Crie tests/qa_cpu_series/b-r2.tscn com:
```
[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://tests/qa_cpu_series/b-r2.gd" id="1"]
[node name="Bench" type="Node"]
script = ExtResource("1")
```
Para registrar o fluxo de vértices no Dummy, crie tests/qa_cpu_series/b-r2-stream.gd: concatene B2-emissor.gd.txt e a função _draw() até o final do spell_ribbon.gd da **própria revisão**, substituindo somente a obtenção de ImmediateMesh (`var strip: ImmediateMesh = mesh as ImmediateMesh`) por `var strip := mesh_test`. Os timings da trilha são do ImmediateMesh de produção; o emissor serve apenas como verificação adicional e não entra no cronômetro. Execute A–B–B–A, HOME/XDG separados e sem carga concorrente: `taskset -c 4-8 godot --headless --render-thread safe --audio-driver Dummy --path . res://tests/qa_cpu_series/b-r2.tscn`. Compare B_R2_SIG antes dos tempos B_R2_DUR (µs). Não use o ensaio como ganho global ou critério R3/R2.
