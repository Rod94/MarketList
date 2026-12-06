# AGENTS.md — Instruções para implementação e revisão com agente de desenvolvimento

Este repositório contém o aplicativo de supermercado Flutter/Dart. O usuário quer um aplicativo estável **e** quer aprender como foi construído. Preserve simplicidade, segurança dos dados e explicabilidade.

## 1. Leia antes de implementar

1. `docs/SPEC.md` — regras e critérios de produto.
2. `docs/DESIGN.md` — experiências, acessibilidade e fluxos aprovados.
3. `docs/ARCHITECTURE.md` — organização das responsabilidades, banco e stack proposta.
4. `docs/DECISIONS.md` — decisões aprovadas, propostas técnicas e dúvidas abertas.
5. `docs/TESTING.md` — testes, prioridades e resultados esperados.
6. `docs/TASKS.md` — tarefa atual e portões de qualidade.

**Hierarquia:** comportamento aprovado em `SPEC.md` e decisões aprovadas em `DECISIONS.md` prevalecem sobre código pré-existente e propostas. Se houver inconsistência, explicar o conflito antes de escolher; não inventar requisito.

## 2. Escopo e progresso

- Execute **uma tarefa pequena do `TASKS.md` por vez**; evite implementar fases inteiras não solicitadas.
- Antes de modificar arquivos, informe brevemente: tarefa, arquivos relevantes, critérios de aceite e testes previstos.
- Não substitua o projeto por um template genérico. Não adicione login, nuvem, publicidade, métricas, código de barras ou fluxo de marca obrigatória.
- Não refatore arquivos não relacionados sem justificativa técnica.
- Priorize o Android no MVP, evitando acoplamento desnecessário que atrapalhe o iOS.
- Ao concluir, atualize `TASKS.md` com status real (feito, pendente, bloqueado), sem falsificar progresso.

## 3. Estilo arquitetural

- Flutter/Dart, organização por funcionalidades; MVVM enxuto como ponto de partida.
- Widgets só exibem interface e encaminham ações; **nada de SQL em widgets**.
- Regras de dinheiro e estados de compra devem ser funções/classes puras, testáveis sem Flutter.
- Repositórios protegem invariantes de gravação, inclusive a imutabilidade de listas finalizadas.
- `ChangeNotifier`/`Provider` são propostas iniciais; usar com clareza, sem gerar abstrações desnecessárias.
- Nomes expressivos; métodos curtos quando fizer sentido; manter código formatado e sem duplicação desnecessária.
- Evite `utils.dart` ou serviços genéricos que acumulam funções sem relação. Extraia abstrações só quando houver ganho claro.
- Comentários devem explicar **por quê**, invariantes e escolhas inesperadas, não repetir o que o código já mostra.

## 4. Regras de negócio inegociáveis

- Quantidade planejada é opcional (`null` ≠ 1).
- Um produto aceita várias entradas de compra com preços diferentes, sem exigir marca.
- Entradas são **quantidade × preço unitário** ou **valor total direto sem quantidade**.
- Converter preços para **inteiros em centavos** antes de calcular; proibir cálculos monetários de domínio baseados em `double`.
- O total oficial só muda **após confirmar e persistir** a operação; prévias digitadas não entram na soma.
- Alterar uma entrada substitui o valor, sem duplicá-la; remover entrada/item desconta somente seu subtotal.
- Na compra ativa, itens sem preço são priorizados no topo e itens com preço ficam abaixo, mantendo a ordem original (`sortOrder`) dentro de cada grupo; `Todos`/`A comprar` e busca são filtros visuais e não recalculam o universo somado.
- Orçamento é opcional e nunca bloqueia.
- A finalização **sempre** exibe confirmação com total, pendências, parciais, orçamento opcional e valor opcional do caixa.
- Persistir separadamente total calculado e valor cobrado no caixa; nunca forçar sua igualdade.
- Finalizada significa somente leitura no fluxo normal **e no repositório**.
- Offline é obrigatório; não exigir conta ou rede para a jornada principal.

## 5. Banco, integridade e estabilidade

- SQLite com migrações versionadas, chaves estrangeiras habilitadas e consultas parametrizadas.
- Atualizações compostas e finalização em **transações atômicas**.
- Proteger contra toque duplo e operações concorrentes; evitar duplicar entradas e finalizar duas vezes.
- Não declarar sucesso visual antes da confirmação de gravação.
- Se persistência falhar, preservar inputs do usuário e mostrar erro compreensível.
- Nunca limpar/recriar banco para "consertar" uma migração sem autorização explícita. Dados existentes são prioritários.
- Em fase inicial, investigar como impedir operações em listas finalizadas também no nível de repositório.
- Não incluir segredos, chaves de assinatura nem bancos reais do usuário no controle de versão.

## 6. Design e UX

- Dark AMOLED com fundo principal **`#000000`**; tokens centralizados, legibilidade adequada.
- Light mode equivalente sem alterar lógica.
- Interface compacta; nome, quantidade e preço juntos no formulário de inclusão rápida.
- Barra de total visível durante rolagem; controles importantes acessíveis com teclado aberto.
- Ações comuns atingíveis com uma mão; ícones nunca são a única forma de comunicar status.
- Histórico simples, somente leitura e adequado a consultar preços de meses anteriores.
- Nada de efeitos, animações ou cards decorativos que atrapalhem cadastro rápido.

## 7. Testes: obrigatório relatar evidência real

- Requisitos e IDs de teste vêm do `docs/TESTING.md`.
- Adotar **RED → GREEN → REFACTOR** para regras de domínio quando aplicável.
- Antes de marcar uma tarefa como concluída, executar testes aplicáveis e regressão relacionada.
- Comandos típicos (após instalar/gerar o projeto):

```bash
dart format .
flutter analyze
flutter test
flutter test integration_test
flutter build apk
```

- Não presumir que todos os comandos funcionam no ambiente; verifique pré-requisitos.
- Especificar exatamente **quais comandos rodaram**, resultados, testes que não puderam rodar e o motivo. Não alegar build/APK/testes bem-sucedidos sem execução.
- Testes de widget devem verificar fluxos críticos; testes reais de teclado/contraste/offline em Android quando disponíveis.
- Não corrigir testes mudando resultados esperados para caber no bug; conferir os requisitos primeiro.

## 8. Didática nas entregas

A profundidade da explicação deve acompanhar o tipo de entrega:

- **Tarefas simples** (infraestrutura, setup, documentação pontual ou ajustes triviais): entregar relatório curto e objetivo com o que foi feito, arquivos alterados e resultados reais de verificação.
- **Conclusão de funcionalidade principal ou fechamento de fase**: além do diff e dos testes, produzir explicação didática completa em português claro cobrindo:
  1. **Problema resolvido** e benefício para quem faz compras.
  2. **Arquivos alterados** e motivo de cada um.
  3. **Caminho dos dados** (ex.: toque → ViewModel → repositório → SQLite → atualização de UI).
  4. **Conceitos Dart/Flutter** introduzidos, com comparações a C# quando ajudarem.
  5. **Como testar manualmente** a funcionalidade no dispositivo.
  6. **Resumo dos testes executados**, bugs corrigidos e limitações reais.
  7. **Um exercício curto opcional** para o usuário praticar sem risco de quebrar o projeto principal.

Didática não deve significar encher o código com comentários óbvios. Explique fora do código quando for mais claro.

## 9. Decisões abertas e alterações de escopo

- Consulte `docs/DECISIONS.md` antes de escolher validação de preço zero, quantidade não confirmada, duplicatas, exclusão histórica e duração do desfazer.
- Se uma decisão não bloquear a tarefa, registre-a como pendente e siga com a parte já definida.
- Se bloquear, apresente a menor pergunta necessária, alternativas e impacto técnico; não assumir silenciosamente.
- Se alteração implicar migração, descrever risco, testes e compatibilidade com bancos anteriores.

## 10. Controle de versão

- Nunca commitar diretamente na branch `main`.
- Ao iniciar uma nova fase ou bloco de melhorias, criar uma branch a partir da `main` (ex.: `fase-X-nome-curto` ou `feat/nome-curto`).
- Fazer commits atômicos a cada tarefa validada pelos testes.
- Nunca fazer merge na `main` automaticamente; aguardar validação manual do usuário.

## 11. Modelo da resposta ao concluir uma tarefa

```text
Tarefa: F?-?? — ...
Entregue: ...
Arquivos alterados: ...
Explicação do código: ... (curta em tarefas simples; completa conforme a seção 8 em funcionalidades principais ou fechamento de fase)
Testes executados: [comando, resultado real]
Testes não executados / limitações: ...
Como validar no Android: ...
Documentos atualizados: ...
Próxima tarefa pequena sugerida: ...
```

**Regra de ouro:** não basta funcionar uma vez: precisa preservar dados, ter comportamento compreensível, passar nos testes definidos e permanecer simples de manter.

## Armadilhas Conhecidas (Gotchas)

<!-- Registrar aqui, em uma linha por item, qualquer erro recorrente de ambiente, sintaxe ou padrão descoberto durante o projeto. -->
