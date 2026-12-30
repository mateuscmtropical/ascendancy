# Reprodução exata dos três modelos no teste de autoria

O teste cria temporários e compara SHA-256 **dos bytes** com o GLB comitado. Não foi alterado e não há tolerância extra. Com a seleção automática da biblioteca matemática local, a arqueira reproduzia, mas a assassina e a maga não; os detalhes e diferenças em floats próximos de zero estão [preservados](QA-ambiente.md#testes-python-offline-além-do-gut-do-jogo).

Em Linux x86_64 na CPU interna, versão **3.12.16**, **NumPy 2.3.5**, **Pillow 13.0.0**, OpenBLAS 0.3.30: o mesmo gerador da assassina, sem nenhuma alteração, produziu SHA-256 `c815f5f387a97de8cef72914e84116ae4a3e80e9b314e10f127c65ac8c4210c3` com perfil Sandybridge e **`2e73527505103f085ed7830658619bf8bf8acc4d65f6a56ef153075293da8e43` com Haswell**. A última é exatamente a impressão digital da versão do jogo. A seleção efetiva dos dois kernels da biblioteca foi confirmada em runtime, via threadpoolctl. Nenhum desses nomes é modelo de GPU.

## Comando que passou para os três de uma vez

Em um único processo, e com a mesma configuração herdada por todos os geradores chamados pelo teste, execute a partir da raiz de seu checkout:

```sh
OPENBLAS_CORETYPE=Haswell OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 \
  python -m unittest discover -v -s tools_src/tests
```

**9/9, 15,143 s, exit 0**, inclusive as três subprovas de regeneração bit a bit. A máquina tinha afinidade de um núcleo nessa execução. O check estrutural separado tinha passado **10/10**. Isso resolve a reprodução neste ambiente compatível, sem editar teste, GLB, matrizes, source, parâmetros da biblioteca do jogo ou o próprio jogo. Não se recomenda forçar uma ISA incompatível em hardware que não a suporte. Não prova que todas as versões de todas as bibliotecas, o kernel automático ou todas as CPUs produzem exatamente os mesmos bits. Não mede qualidade visual, VRAM ou FPS.
