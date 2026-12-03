---
name: skill-learning
description: Guardar o que foi aprendido, atualizando a skill certa ou criando uma nova. Use antes de todo PR, quando um bug ou lentidão teve a causa achada, quando uma técnica deu certo (ou errado) com número medido, quando o usuário corrigiu o jeito de trabalhar, ou quando ele pedir para atualizar/criar skill.
---

# Aprender e guardar

Conhecimento que só está na conversa se perde. Antes de fechar uma entrega, passe por aqui.

## 1. Levantar o que se aprendeu
Olhe o que foi feito (`git log origin/main..HEAD`, medidas, correções do usuário) e responda:
- Qual **causa** surpreendeu? (o sintoma enganava)
- Que **técnica** resolveu, e com que número antes/depois?
- O que foi **tentado e piorou**? Vale tanto quanto o que deu certo.
- Que **comando ou ferramenta** foi montado na hora e vai servir de novo?
- O que o **usuário corrigiu** ou recusou?

Nada disso? Não escreva nada. Skill cheia de óbvio deixa de ser lida.

## 2. Decidir onde fica
Primeiro procure (`grep -ril <assunto> .claude/skills CLAUDE.md`): atualizar vem antes de criar.

| O que é | Onde |
|---|---|
| Como fazer um tipo de trabalho (técnica, armadilha, comando) | a skill do assunto |
| Assunto que nenhuma skill cobre e que vai se repetir | skill nova |
| Como o jogo está montado hoje (pasta, cena, pipeline) | `CLAUDE.md` |
| Gosto, decisão ou estado que é só do usuário | memória privada, nunca o repositório (ele é público) |
| Erro que uma máquina consegue pegar | teste ou verificação automática; a skill só aponta para ele |

## 3. Escrever
- Formato: **sintoma → causa → o que fazer → medida**, com o arquivo do projeto que serve de exemplo. Uma ou duas linhas cada.
- Só o que foi verificado. Suspeita vai escrita como suspeita, ou não vai.
- Número com a condição em que foi medido; nunca de memória.
- Corrija ou apague a linha que ficou velha, em vez de somar outra que a contradiz.
- Skill até ~120 linhas; passou disso, o detalhe vai para `references/` e a skill aponta.
- Ferramenta reaproveitável vai em `scripts/` da skill, sem caminho da máquina de ninguém, e testada de lá.
- Repositório público: nada de nome, e-mail, cidade real, caminho pessoal, chave ou material de terceiros sem licença.

Skill nova: `.claude/skills/<nome-em-inglês>/SKILL.md`, com `name` igual à pasta e `description` dizendo **o que faz e quando usar** (é só isso que se lê para decidir carregá-la). Depois, uma linha na tabela "Qual skill carregar" do `CLAUDE.md`.

## 4. Conferir e entregar
```
python .claude/skills/skill-learning/scripts/check_skills.py
```
Confere cabeçalho, presença na tabela do `CLAUDE.md` e se os arquivos citados ainda existem. Zero aviso antes do commit. A mudança de skill vai no mesmo PR da entrega que a ensinou. No fim, diga ao usuário em uma linha o que foi guardado e onde.
